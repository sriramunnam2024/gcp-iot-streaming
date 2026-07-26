# Welcome — GCP IoT Streaming

**Demo-only learning project** (tear down after each session).

### Goal
Build a real-time IoT sensor pipeline: simulate devices → Pub/Sub → Dataflow Streaming → BigQuery (+ optional alerts), run a short live demo, then tear everything down.

### Architecture
```
Sensor simulator (Kaggle CSV → JSON)
 │
 ▼
Pub/Sub iot-sensor-events (+ DLQ)
 │
 ▼
Dataflow Streaming (1 worker)
 validate → enrich → anomaly flags → optional 1-min windows
 │
 ├─► BigQuery iot.sensor_readings
 ├─► BigQuery iot.device_metrics_1m
 └─► Pub/Sub iot-alerts → Looker Studio (optional)
```

### Dataset
**Primary:** [Environmental Sensor Telemetry](https://www.kaggle.com/datasets/garystafford/environmental-sensor-data-132k) (~405k rows, 3 devices)  
**Fallback:** Python synthetic generator with the same JSON schema (`device_id`, `ts`, `temp`, `humidity`, `co`, `smoke`, `light`, `motion`).

### Cost guards (critical)
- `max_num_workers=1`, smallest machine type, Streaming Engine on
- Run Dataflow **only during the demo** (15–30 min), then cancel
- Budget alert at **$10**
- No Composer, no always-on VMs
- Target: ~$0.50–1 per 30-min demo

### Roadmap
| Phase | Work | Done when |
|-------|------|-----------|
| 1 | Repo skeleton, GCP project, enable APIs | APIs ready |
| 2 | Pub/Sub topics + BQ dataset/tables DDL | Schema exists |
| 3 | Simulator: CSV/JSON → Pub/Sub at low rate | Messages flowing |
| 4 | Dataflow streaming: parse → validate → BQ | Live rows in BQ |
| 5 | 1-min windows + anomaly alerts | Metrics + alerts |
| 6 | Looker Studio + `demo_up` / `demo_down` | Portfolio demo |
| 7 | Docs + cost notes | Ready to show |

Which phase should we start? **Recommend Phase 1–2** (skeleton + Pub/Sub/BQ schema).
