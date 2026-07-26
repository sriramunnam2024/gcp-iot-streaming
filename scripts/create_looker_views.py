"""Create Looker-friendly BigQuery views (avoids broken bq CLI)."""

from __future__ import annotations

import argparse
import sys

from google.cloud import bigquery


def views_sql(project_id: str) -> list[str]:
    return [
        f"""
        CREATE OR REPLACE VIEW `{project_id}.iot.v_recent_readings` AS
        SELECT
          device_id, site, event_ts, ingest_ts,
          temp, humidity, co, smoke, light, motion,
          anomaly, anomaly_reasons
        FROM `{project_id}.iot.sensor_readings`
        WHERE event_ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 24 HOUR)
        """,
        f"""
        CREATE OR REPLACE VIEW `{project_id}.iot.v_anomalies` AS
        SELECT
          device_id, site, event_ts, temp, co, smoke, anomaly_reasons
        FROM `{project_id}.iot.sensor_readings`
        WHERE anomaly = TRUE
          AND event_ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY)
        """,
        f"""
        CREATE OR REPLACE VIEW `{project_id}.iot.v_device_metrics_1m` AS
        SELECT
          device_id, window_start, window_end, reading_count,
          avg_temp, avg_humidity, avg_co, avg_smoke,
          max_temp, max_co, max_smoke, anomaly_count
        FROM `{project_id}.iot.device_metrics_1m`
        WHERE window_start >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 24 HOUR)
        """,
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", default="gcp-iot-streaming-20260726")
    args = parser.parse_args()

    client = bigquery.Client(project=args.project)
    print(f"Creating Looker views in project {args.project}...")
    job_config = bigquery.QueryJobConfig(labels={"datacloud": "cursor"})
    for sql in views_sql(args.project):
        client.query(sql, job_config=job_config).result()

    print("Views ready:")
    for name in ("v_recent_readings", "v_anomalies", "v_device_metrics_1m"):
        print(f"  {args.project}.iot.{name}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001 — surface ADC / API errors clearly
        print(f"Failed: {exc}", file=sys.stderr)
        print(
            "Fallback: paste sql/looker_views.sql into BigQuery Console → Compose new query → Run.",
            file=sys.stderr,
        )
        raise SystemExit(1) from exc
