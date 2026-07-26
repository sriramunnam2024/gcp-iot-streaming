# gcp-iot-streaming

Demo-only **real-time IoT** pipeline on Google Cloud:

**Simulator → Pub/Sub → Dataflow Streaming (1 worker) → BigQuery (+ alerts) → Looker Studio**

Region: **London (`europe-west2`)**. Tear down Dataflow after every demo.

## Docs

| Doc | What it’s for |
|-----|----------------|
| [PROJECT_PLAN.md](./PROJECT_PLAN.md) | Goal, architecture, dataset, roadmap |
| [docs/DEMO.md](./docs/DEMO.md) | How to run a live demo |
| [docs/COST.md](./docs/COST.md) | What costs money + guards |
| [docs/looker_studio.md](./docs/looker_studio.md) | Looker report **IoT_Data** |

## Quick demo

```bash
./scripts/demo_up.sh
# second terminal: publish 60 msgs (see docs/DEMO.md)
# refresh Looker Studio report IoT_Data
./scripts/demo_down.sh    # ALWAYS — cancel Dataflow
```

## Stack

| Piece | Resource |
|-------|----------|
| Ingress | `iot-sensor-events` (+ DLQ) |
| Process | Apache Beam 2.75 on Dataflow |
| Storage | `iot.sensor_readings`, `iot.device_metrics_1m` |
| Alerts | `iot-alerts` |
| Dashboard | Looker Studio (free) — not Looker Cloud core |

## Cost (short version)

- **Dataflow = the bill** while streaming is Running  
- Looker Studio = free; BigQuery chart queries = pennies  
- Details: [docs/COST.md](./docs/COST.md)
