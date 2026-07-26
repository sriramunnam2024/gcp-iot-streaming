"""Streaming IoT pipeline: Pub/Sub → validate/enrich/anomaly → BigQuery (+ alerts).

Phase 4: parse JSON, validate schema, enrich device metadata, write readings.
Phase 5: threshold anomalies, 1-min window metrics, Pub/Sub alerts.

Cost-safe defaults: 1 worker, Streaming Engine, n1-standard-1.
Cancel the Dataflow job after every demo — do not leave streaming on overnight.
"""

from __future__ import annotations

import json
import logging
from datetime import datetime, timezone
from typing import Any, Iterable, Optional

import apache_beam as beam
from apache_beam.io.gcp.pubsub import ReadFromPubSub, WriteToPubSub
from apache_beam.options.pipeline_options import (
    PipelineOptions,
    SetupOptions,
    StandardOptions,
    WorkerOptions,
)
from apache_beam.transforms import DoFn, ParDo
from apache_beam.transforms.window import FixedWindows
from apache_beam.utils.timestamp import Timestamp

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Static enrichment for the three Kaggle devices.
DEVICE_METADATA = {
    "b8:27:eb:bf:9d:51": {"site": "lab-a", "device_type": "env-sensor"},
    "00:0f:00:70:91:0a": {"site": "lab-b", "device_type": "env-sensor"},
    "1c:bf:ce:15:ec:4d": {"site": "lab-c", "device_type": "env-sensor"},
}

# Thresholds tuned so synthetic spikes (~5%) fire alerts in demos.
THRESHOLDS = {
    "temp": 35.0,
    "co": 0.04,
    "smoke": 0.08,
}

READINGS_SCHEMA = {
    "fields": [
        {"name": "device_id", "type": "STRING", "mode": "REQUIRED"},
        {"name": "event_ts", "type": "TIMESTAMP", "mode": "REQUIRED"},
        {"name": "ingest_ts", "type": "TIMESTAMP", "mode": "NULLABLE"},
        {"name": "temp", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "humidity", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "co", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "smoke", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "light", "type": "BOOLEAN", "mode": "NULLABLE"},
        {"name": "motion", "type": "BOOLEAN", "mode": "NULLABLE"},
        {"name": "anomaly", "type": "BOOLEAN", "mode": "NULLABLE"},
        {"name": "anomaly_reasons", "type": "STRING", "mode": "REPEATED"},
        {"name": "raw_json", "type": "STRING", "mode": "NULLABLE"},
        {"name": "site", "type": "STRING", "mode": "NULLABLE"},
        {"name": "device_type", "type": "STRING", "mode": "NULLABLE"},
    ]
}

METRICS_SCHEMA = {
    "fields": [
        {"name": "device_id", "type": "STRING", "mode": "REQUIRED"},
        {"name": "window_start", "type": "TIMESTAMP", "mode": "REQUIRED"},
        {"name": "window_end", "type": "TIMESTAMP", "mode": "REQUIRED"},
        {"name": "reading_count", "type": "INTEGER", "mode": "NULLABLE"},
        {"name": "avg_temp", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "avg_humidity", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "avg_co", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "avg_smoke", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "max_temp", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "max_co", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "max_smoke", "type": "FLOAT", "mode": "NULLABLE"},
        {"name": "anomaly_count", "type": "INTEGER", "mode": "NULLABLE"},
    ]
}


def _get(payload: dict[str, Any], *keys: str) -> Any:
    """Case-insensitive key lookup (handles Temp/temp etc.)."""
    lower_map = {str(k).lower(): v for k, v in payload.items()}
    for key in keys:
        if key.lower() in lower_map:
            return lower_map[key.lower()]
    return None


def _as_bool(value: Any) -> Optional[bool]:
    if value is None:
        return None
    if isinstance(value, bool):
        return value
    return str(value).strip().lower() in {"1", "true", "t", "yes", "y"}


def _as_float(value: Any) -> Optional[float]:
    if value is None or value == "":
        return None
    return float(value)


def _as_ts(value: Any) -> datetime:
    if value is None:
        return datetime.now(timezone.utc)
    if isinstance(value, (int, float)):
        return datetime.fromtimestamp(float(value), tz=timezone.utc)
    return datetime.fromisoformat(str(value).replace("Z", "+00:00"))


def detect_anomalies(temp: Optional[float], co: Optional[float], smoke: Optional[float]) -> list[str]:
    reasons: list[str] = []
    if temp is not None and temp > THRESHOLDS["temp"]:
        reasons.append(f"temp>{THRESHOLDS['temp']}")
    if co is not None and co > THRESHOLDS["co"]:
        reasons.append(f"co>{THRESHOLDS['co']}")
    if smoke is not None and smoke > THRESHOLDS["smoke"]:
        reasons.append(f"smoke>{THRESHOLDS['smoke']}")
    return reasons


class ParseValidateEnrichFn(DoFn):
    """Parse Pub/Sub JSON, validate, enrich, and flag threshold anomalies."""

    def process(self, element: bytes):
        raw = element.decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw)
        except json.JSONDecodeError as exc:
            logger.warning("Dropping invalid JSON: %s (%s)", raw[:200], exc)
            return

        if not isinstance(payload, dict):
            logger.warning("Dropping non-object payload: %s", type(payload))
            return

        device_id = _get(payload, "device_id", "device")
        if not device_id:
            logger.warning("Dropping message without device_id: %s", raw[:200])
            return

        try:
            event_ts = _as_ts(_get(payload, "ts", "event_ts", "timestamp"))
            temp = _as_float(_get(payload, "temp", "temperature"))
            humidity = _as_float(_get(payload, "humidity"))
            co = _as_float(_get(payload, "co"))
            smoke = _as_float(_get(payload, "smoke"))
        except (TypeError, ValueError) as exc:
            logger.warning("Dropping message with bad numeric/ts fields: %s (%s)", raw[:200], exc)
            return

        reasons = detect_anomalies(temp, co, smoke)
        meta = DEVICE_METADATA.get(str(device_id), {})
        row = {
            "device_id": str(device_id),
            "event_ts": event_ts.isoformat(),
            "ingest_ts": datetime.now(timezone.utc).isoformat(),
            "temp": temp,
            "humidity": humidity,
            "co": co,
            "smoke": smoke,
            "light": _as_bool(_get(payload, "light")),
            "motion": _as_bool(_get(payload, "motion")),
            "anomaly": bool(reasons),
            "anomaly_reasons": reasons,
            "raw_json": raw,
            "site": meta.get("site"),
            "device_type": meta.get("device_type"),
            "_event_epoch": event_ts.timestamp(),
        }
        yield row


class AddEventTimestampFn(DoFn):
    """Attach event-time timestamps for windowing."""

    def process(self, row: dict[str, Any]):
        epoch = row.get("_event_epoch")
        if epoch is None:
            epoch = datetime.now(timezone.utc).timestamp()
        clean = {k: v for k, v in row.items() if not k.startswith("_")}
        yield beam.window.TimestampedValue(clean, Timestamp.of(float(epoch)))


class MetricsCombineFn(beam.CombineFn):
    """Per-device aggregates for a 1-minute window."""

    def create_accumulator(self):
        return {
            "count": 0,
            "sum_temp": 0.0,
            "n_temp": 0,
            "sum_humidity": 0.0,
            "n_humidity": 0,
            "sum_co": 0.0,
            "n_co": 0,
            "sum_smoke": 0.0,
            "n_smoke": 0,
            "max_temp": None,
            "max_co": None,
            "max_smoke": None,
            "anomaly_count": 0,
        }

    def add_input(self, acc, row: dict[str, Any]):
        acc["count"] += 1
        if row.get("anomaly"):
            acc["anomaly_count"] += 1

        for field, sum_key, n_key, max_key in (
            ("temp", "sum_temp", "n_temp", "max_temp"),
            ("humidity", "sum_humidity", "n_humidity", None),
            ("co", "sum_co", "n_co", "max_co"),
            ("smoke", "sum_smoke", "n_smoke", "max_smoke"),
        ):
            value = row.get(field)
            if value is None:
                continue
            acc[sum_key] += float(value)
            acc[n_key] += 1
            if max_key is not None:
                current = acc[max_key]
                acc[max_key] = float(value) if current is None else max(current, float(value))
        return acc

    def merge_accumulators(self, accumulators: Iterable[dict[str, Any]]):
        merged = self.create_accumulator()
        for acc in accumulators:
            merged["count"] += acc["count"]
            merged["anomaly_count"] += acc["anomaly_count"]
            for sum_key, n_key in (
                ("sum_temp", "n_temp"),
                ("sum_humidity", "n_humidity"),
                ("sum_co", "n_co"),
                ("sum_smoke", "n_smoke"),
            ):
                merged[sum_key] += acc[sum_key]
                merged[n_key] += acc[n_key]
            for max_key in ("max_temp", "max_co", "max_smoke"):
                left, right = merged[max_key], acc[max_key]
                if right is None:
                    continue
                merged[max_key] = right if left is None else max(left, right)
        return merged

    def extract_output(self, acc):
        def avg(sum_key: str, n_key: str) -> Optional[float]:
            n = acc[n_key]
            return (acc[sum_key] / n) if n else None

        return {
            "reading_count": acc["count"],
            "avg_temp": avg("sum_temp", "n_temp"),
            "avg_humidity": avg("sum_humidity", "n_humidity"),
            "avg_co": avg("sum_co", "n_co"),
            "avg_smoke": avg("sum_smoke", "n_smoke"),
            "max_temp": acc["max_temp"],
            "max_co": acc["max_co"],
            "max_smoke": acc["max_smoke"],
            "anomaly_count": acc["anomaly_count"],
        }


class FormatMetricsFn(DoFn):
    def process(self, element, window=DoFn.WindowParam):
        device_id, metrics = element
        yield {
            "device_id": device_id,
            "window_start": window.start.to_utc_datetime().replace(tzinfo=timezone.utc).isoformat(),
            "window_end": window.end.to_utc_datetime().replace(tzinfo=timezone.utc).isoformat(),
            **metrics,
        }


class FormatAlertFn(DoFn):
    def process(self, row: dict[str, Any]):
        alert = {
            "device_id": row["device_id"],
            "event_ts": row["event_ts"],
            "site": row.get("site"),
            "temp": row.get("temp"),
            "co": row.get("co"),
            "smoke": row.get("smoke"),
            "anomaly_reasons": row.get("anomaly_reasons", []),
            "thresholds": THRESHOLDS,
        }
        yield json.dumps(alert, separators=(",", ":")).encode("utf-8")


class SensorStreamingOptions(PipelineOptions):
    @classmethod
    def _add_argparse_args(cls, parser):
        parser.add_argument(
            "--input_subscription",
            required=True,
            help="projects/<project>/subscriptions/<subscription>",
        )
        parser.add_argument(
            "--output_table",
            required=True,
            help="Readings table: project:dataset.table",
        )
        parser.add_argument(
            "--metrics_table",
            required=True,
            help="1-min metrics table: project:dataset.table",
        )
        parser.add_argument(
            "--alerts_topic",
            required=True,
            help="projects/<project>/topics/<alerts-topic>",
        )


def normalize_table_spec(table: str) -> str:
    """Beam WriteToBigQuery prefers project:dataset.table."""
    if ":" in table:
        return table
    parts = table.split(".")
    if len(parts) != 3:
        raise ValueError(f"Expected project.dataset.table, got: {table}")
    return f"{parts[0]}:{parts[1]}.{parts[2]}"


def run(argv: Optional[list[str]] = None) -> None:
    options = SensorStreamingOptions(argv)
    options.view_as(SetupOptions).save_main_session = True

    standard = options.view_as(StandardOptions)
    if not standard.streaming:
        standard.streaming = True

    worker = options.view_as(WorkerOptions)

    # Cost guards (PROJECT_PLAN).
    if worker.max_num_workers is None:
        worker.max_num_workers = 1
    if worker.num_workers is None:
        worker.num_workers = 1
    if not worker.machine_type:
        worker.machine_type = "n1-standard-1"

    readings_table = normalize_table_spec(options.output_table)
    metrics_table = normalize_table_spec(options.metrics_table)

    with beam.Pipeline(options=options) as pipeline:
        rows = (
            pipeline
            | "ReadPubSub" >> ReadFromPubSub(subscription=options.input_subscription)
            | "ParseValidateEnrich" >> ParDo(ParseValidateEnrichFn())
        )

        # Branch 1: raw / enriched readings (with anomaly flags).
        _ = (
            rows
            | "DropInternalFields"
            >> beam.Map(lambda r: {k: v for k, v in r.items() if not k.startswith("_")})
            | "WriteReadings"
            >> beam.io.WriteToBigQuery(
                table=readings_table,
                schema=READINGS_SCHEMA,
                write_disposition=beam.io.BigQueryDisposition.WRITE_APPEND,
                create_disposition=beam.io.BigQueryDisposition.CREATE_NEVER,
                method=beam.io.WriteToBigQuery.Method.STREAMING_INSERTS,
            )
        )

        # Branch 2: anomaly alerts → Pub/Sub.
        _ = (
            rows
            | "FilterAnomalies" >> beam.Filter(lambda r: r.get("anomaly"))
            | "FormatAlerts" >> ParDo(FormatAlertFn())
            | "WriteAlerts" >> WriteToPubSub(topic=options.alerts_topic)
        )

        # Branch 3: 1-minute per-device metrics → BigQuery.
        _ = (
            rows
            | "AddEventTimestamps" >> ParDo(AddEventTimestampFn())
            | "Window1m" >> beam.WindowInto(FixedWindows(60))
            | "KeyByDevice" >> beam.Map(lambda r: (r["device_id"], r))
            | "CombineMetrics" >> beam.CombinePerKey(MetricsCombineFn())
            | "FormatMetrics" >> ParDo(FormatMetricsFn())
            | "WriteMetrics"
            >> beam.io.WriteToBigQuery(
                table=metrics_table,
                schema=METRICS_SCHEMA,
                write_disposition=beam.io.BigQueryDisposition.WRITE_APPEND,
                create_disposition=beam.io.BigQueryDisposition.CREATE_NEVER,
                method=beam.io.WriteToBigQuery.Method.STREAMING_INSERTS,
            )
        )


if __name__ == "__main__":
    run()
