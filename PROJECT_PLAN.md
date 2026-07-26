# GCP IoT Streaming — Project Plan

**Mode:** Demo-only → tear down after each session  
**Target cost:** ~$0.50–1 per 30-min demo (cancel Dataflow when done)

## Goal

Real-time IoT sensor pipeline: simulate devices → Pub/Sub → Dataflow Streaming → BigQuery (+ optional alerts), with a short live demo and full teardown.

## Architecture

```
Sensor simulator (replay Kaggle CSV as JSON)
        │
        ▼
Pub/Sub  iot-sensor-events  (+ DLQ)
        │
        ▼
Dataflow Streaming (1 worker only)
  - validate schema
  - enrich device metadata
  - threshold anomaly flags
  - optional 1-min window aggregates
        │
        ├─► BigQuery  iot.sensor_readings
        ├─► BigQuery  iot.device_metrics_1m
        └─► Pub/Sub   iot-alerts
                │
                ▼
        Looker Studio (optional)
```

## Dataset

- **Primary:** [Environmental Sensor Telemetry](https://www.kaggle.com/datasets/garystafford/environmental-sensor-data-132k) (~405k rows, 3 devices)
- **Fallback:** Python synthetic generator with the same JSON schema

Example payload:

```json
{
  "device_id": "b8:27:eb:...",
  "ts": 1594419195.29,
  "temp": 31.8,
  "humidity": 55.1,
  "co": 0.006,
  "smoke": 0.024,
  "light": true,
  "motion": false
}
```

## Cost guards (non-negotiable)

- `max_num_workers=1`, smallest machine type
- Streaming Engine on
- Run Dataflow **only during the demo** (15–30 min), then cancel
- Budget alert at **$10**
- No Composer, no always-on VMs

## Roadmap

| Phase | Work | Done when | Status |
|-------|------|-----------|--------|
| 1 | Repo skeleton, GCP project, enable APIs | APIs ready | Done |
| 2 | Pub/Sub topics + BQ dataset/tables DDL | Schema exists | Done |
| 3 | Simulator: CSV/JSON → Pub/Sub at low rate | Messages flowing | Done |
| 4 | Dataflow streaming: parse → validate → BQ | Live rows in BQ | Done |
| 5 | 1-min windows + anomaly alerts | Metrics + alerts | Done |
| 6 | Looker Studio + `demo_up` / `demo_down` | Portfolio demo | Done |
| 7 | Docs + cost notes | Ready to show | Done |

**Ready to show:** follow [docs/DEMO.md](./docs/DEMO.md) and [docs/COST.md](./docs/COST.md).

## Suggested folder layout

```
gcp-iot-streaming/
├── PROJECT_PLAN.md          ← this file
├── README.md
├── docs/
├── infra/                   # Terraform or gcloud scripts
├── simulator/               # publish to Pub/Sub
├── pipelines/               # Apache Beam / Dataflow
├── sql/                     # BigQuery DDL
└── scripts/                 # demo_up / demo_down
```

## First message to start building

> Implement Phase 1–2: project skeleton, Pub/Sub topic names, BigQuery DDL, and cost-safe Dataflow defaults.
