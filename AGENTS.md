# gcp-iot-streaming

You are working in the **GCP IoT Streaming** demo project.

Before coding, read `PROJECT_PLAN.md` and follow it.

Priorities:
- Real-time path: simulator → Pub/Sub → Dataflow Streaming (1 worker) → BigQuery
- Demo-only cost: cancel Dataflow after every demo; never leave streaming on overnight
- Prefer small footprints; no Composer / always-on VMs

When the user opens a new chat, greet them with a short welcome that summarizes the project plan (goal, architecture one-liner, dataset, cost guards, next phase) and ask which phase to start.
