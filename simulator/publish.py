"""Publish IoT sensor readings to Pub/Sub at a low demo-friendly rate.

Modes:
  --mode synthetic  Generate realistic readings (default; no CSV needed)
  --mode csv        Replay a Kaggle-style CSV (ts,device,co,humidity,...)

Example:
  python publish.py --project gcp-iot-streaming-20260726 --limit 30 --rate 2
"""

from __future__ import annotations

import argparse
import csv
import json
import random
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

from google.cloud import pubsub_v1

# Device IDs from the Environmental Sensor Telemetry dataset.
DEFAULT_DEVICES = (
    "b8:27:eb:bf:9d:51",
    "00:0f:00:70:91:0a",
    "1c:bf:ce:15:ec:4d",
)

DEFAULT_TOPIC = "iot-sensor-events"


def parse_bool(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    return str(value).strip().lower() in {"1", "true", "t", "yes", "y"}


def normalize_row(row: dict[str, Any]) -> dict[str, Any]:
    """Map CSV / synthetic fields to the project JSON schema."""
    device_id = row.get("device_id") or row.get("device")
    ts_raw = row.get("ts")
    try:
        ts = float(ts_raw)
    except (TypeError, ValueError):
        ts = datetime.now(timezone.utc).timestamp()

    return {
        "device_id": str(device_id),
        "ts": ts,
        "temp": float(row["temp"]),
        "humidity": float(row["humidity"]),
        "co": float(row["co"]),
        "smoke": float(row["smoke"]),
        "light": parse_bool(row.get("light", False)),
        "motion": parse_bool(row.get("motion", False)),
    }


def iter_csv(path: Path) -> Iterator[dict[str, Any]]:
    with path.open(newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        required = {"temp", "humidity", "co", "smoke"}
        if not reader.fieldnames:
            raise ValueError(f"CSV has no header: {path}")
        fields = set(reader.fieldnames)
        if not required.issubset(fields):
            missing = sorted(required - fields)
            raise ValueError(f"CSV missing columns {missing}. Found: {reader.fieldnames}")
        if "device" not in fields and "device_id" not in fields:
            raise ValueError("CSV needs a 'device' or 'device_id' column")
        for row in reader:
            yield normalize_row(row)


def iter_synthetic(devices: tuple[str, ...] = DEFAULT_DEVICES) -> Iterator[dict[str, Any]]:
    """Endless synthetic generator matching the Kaggle schema ranges."""
    # Rough baselines per device for variety.
    baselines = {
        devices[0]: {"temp": 22.0, "humidity": 50.0, "co": 0.005, "smoke": 0.02},
        devices[1]: {"temp": 27.0, "humidity": 45.0, "co": 0.008, "smoke": 0.03},
        devices[2]: {"temp": 31.0, "humidity": 55.0, "co": 0.006, "smoke": 0.025},
    }
    while True:
        device_id = random.choice(devices)
        base = baselines[device_id]
        # Occasional spike so Phase 5 anomaly demos have something to catch.
        spike = random.random() < 0.05
        yield normalize_row(
            {
                "device_id": device_id,
                "ts": datetime.now(timezone.utc).timestamp(),
                "temp": base["temp"] + random.uniform(-1.5, 1.5) + (12.0 if spike else 0.0),
                "humidity": max(5.0, min(95.0, base["humidity"] + random.uniform(-5, 5))),
                "co": max(0.0, base["co"] + random.uniform(-0.002, 0.002) + (0.05 if spike else 0.0)),
                "smoke": max(0.0, base["smoke"] + random.uniform(-0.005, 0.005) + (0.08 if spike else 0.0)),
                "light": random.random() < 0.35,
                "motion": random.random() < 0.08,
            }
        )


def publish_messages(
    *,
    project_id: str,
    topic_id: str,
    rows: Iterator[dict[str, Any]],
    rate: float,
    limit: int | None,
) -> int:
    publisher = pubsub_v1.PublisherClient()
    topic_path = publisher.topic_path(project_id, topic_id)
    interval = 1.0 / rate if rate > 0 else 0.0
    published = 0

    print(f"Publishing to {topic_path} at ~{rate} msg/s (limit={limit or 'none'})")
    try:
        for payload in rows:
            if limit is not None and published >= limit:
                break
            data = json.dumps(payload, separators=(",", ":")).encode("utf-8")
            future = publisher.publish(
                topic_path,
                data,
                device_id=str(payload["device_id"]),
            )
            message_id = future.result(timeout=30)
            published += 1
            if published == 1 or published % 10 == 0:
                print(f"  [{published}] message_id={message_id} device={payload['device_id']} temp={payload['temp']:.1f}")
            if interval:
                time.sleep(interval)
    except KeyboardInterrupt:
        print("\nStopped by user.")

    print(f"Done. Published {published} message(s).")
    return published


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, help="GCP project ID")
    parser.add_argument("--topic", default=DEFAULT_TOPIC, help=f"Pub/Sub topic (default: {DEFAULT_TOPIC})")
    parser.add_argument(
        "--mode",
        choices=("synthetic", "csv"),
        default="synthetic",
        help="synthetic (default) or csv replay",
    )
    parser.add_argument(
        "--csv",
        type=Path,
        default=Path("data/raw/iot_telemetry_data.csv"),
        help="CSV path when --mode csv",
    )
    parser.add_argument("--rate", type=float, default=2.0, help="Messages per second (default: 2)")
    parser.add_argument("--limit", type=int, default=30, help="Max messages (default: 30; 0 = unlimited)")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.rate < 0:
        print("--rate must be >= 0", file=sys.stderr)
        return 2

    limit = None if args.limit == 0 else args.limit

    if args.mode == "csv":
        if not args.csv.is_file():
            print(f"CSV not found: {args.csv}", file=sys.stderr)
            print("Place the Kaggle file there, or use --mode synthetic.", file=sys.stderr)
            return 1
        rows: Iterator[dict[str, Any]] = iter_csv(args.csv)
        print(f"Replaying CSV: {args.csv}")
    else:
        rows = iter_synthetic()
        print("Using synthetic generator (Kaggle schema).")

    publish_messages(
        project_id=args.project,
        topic_id=args.topic,
        rows=rows,
        rate=args.rate,
        limit=limit,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
