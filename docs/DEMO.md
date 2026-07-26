# Demo runbook

End-to-end live demo for the GCP IoT streaming portfolio project.

**Project:** `gcp-iot-streaming-20260726`  
**Region:** `europe-west2` (London)

## Architecture (one liner)

Simulator → Pub/Sub (`iot-sensor-events`) → Dataflow (1 worker) → BigQuery (`iot.*`) + Pub/Sub alerts → Looker Studio **IoT_Data**.

## Before you start

```bash
gcloud config get-value project   # should be gcp-iot-streaming-20260726
gcloud auth application-default set-quota-project gcp-iot-streaming-20260726
```

Confirm **no** active Dataflow jobs (or cancel leftovers):

```bash
./scripts/demo_down.sh
```

## 15–30 minute demo

### 1. Bring the stream up
```bash
./scripts/demo_up.sh
```
Wait until the Dataflow job is **Running** in Console (`europe-west2`).

### 2. Publish sensor traffic (second terminal)
```bash
./.venv/Scripts/python.exe simulator/publish.py \
  --project gcp-iot-streaming-20260726 \
  --limit 60 \
  --rate 2
```

### 3. Show the pieces
| Layer | Where to look |
|-------|----------------|
| Pub/Sub | Topic `iot-sensor-events` / pull `iot-sensor-events-sub` |
| Dataflow | Job graph: Read → parse → BQ / alerts / 1-min metrics |
| BigQuery | `iot.sensor_readings`, `iot.device_metrics_1m`, anomaly rows |
| Alerts | `gcloud pubsub subscriptions pull iot-alerts-sub --limit=5 --format=json` |
| Looker | Report **IoT_Data** — refresh after ~1–2 minutes |

Useful queries:

```sql
SELECT device_id, temp, co, smoke, anomaly, anomaly_reasons, ingest_ts
FROM `gcp-iot-streaming-20260726.iot.sensor_readings`
ORDER BY ingest_ts DESC
LIMIT 20;

SELECT * FROM `gcp-iot-streaming-20260726.iot.device_metrics_1m`
ORDER BY window_start DESC
LIMIT 20;
```

### 4. Tear down (mandatory)
```bash
./scripts/demo_down.sh
```
Prefer **JOB_ID** if prompted. Confirm Console shows **Canceled** and **0 workers**.

## Talking points

- Real-time path with cost guards: max 1 worker, Streaming Engine, cancel after demo
- Schema validation + device enrichment + threshold anomalies
- 1-minute window aggregates per device
- Dead-letter topic for bad deliveries
- Looker Studio is free; no Looker (Cloud core) instance

## Repo map

| Path | Role |
|------|------|
| `infra/` | Terraform (APIs, Pub/Sub, BQ, GCS, Dataflow SA) |
| `simulator/` | Synthetic / CSV → Pub/Sub |
| `pipelines/sensor_streaming.py` | Beam streaming job |
| `scripts/demo_up.sh` / `demo_down.sh` | Session start / stop |
| `docs/looker_studio.md` | Dashboard notes |
| `docs/COST.md` | Cost model |
