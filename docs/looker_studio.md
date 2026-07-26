# Looker Studio setup (Phase 6)

**Cost:** Looker Studio is free ([lookerstudio.google.com](https://lookerstudio.google.com/)).
Do **not** create a Looker (Google Cloud core) instance or subscribe to Looker Studio Pro.
You only pay BigQuery for queries when the report opens or refreshes (pennies with these views).
Dataflow is still the main cost — always `./scripts/demo_down.sh` after a live demo.

## One-time: create views

```bash
./scripts/create_looker_views.sh
```

(Uses the Python BigQuery client — avoids the broken Windows `bq` CLI.)

| View | Use in charts |
|------|----------------|
| `iot.v_recent_readings` | live temp/humidity/co/smoke (last 24h) |
| `iot.v_anomalies` | anomaly table / scorecard (last 7d) |
| `iot.v_device_metrics_1m` | 1-min trend lines (last 24h) |

## Report built: `IoT_Data`

Saved in Looker Studio as **IoT_Data**, connected to project
`gcp-iot-streaming-20260726` / dataset `iot`.

### Data sources added
- `v_anomalies`
- `v_device_metrics_1m`
- `v_recent_readings`

### Charts in place
| Chart | Data source | Setup |
|-------|-------------|--------|
| Scorecard | `v_anomalies` | Metric: Record Count |
| Time series | `v_anomalies` (or readings) | `event_ts` × `temp`, breakdown `device_id` |
| Table | `v_anomalies` | `device_id`, `event_ts`, `site`, `anomaly_reasons`, `temp`, `co`, `smoke` |

### Optional next charts (when you have energy)
1. **Time series** from `v_device_metrics_1m`: `window_start` × `avg_temp`, breakdown `device_id`
2. Same source, second metric: `anomaly_count`
3. Time series from `v_recent_readings` for fuller temp history (not only anomaly rows)

## Create / recreate a report

1. Open [Looker Studio](https://lookerstudio.google.com/) → **Create** → **Report**
2. **Google BigQuery** → `gcp-iot-streaming-20260726` → `iot` → add the three views
3. **Insert** charts as in the table above
4. Prefer manual refresh during demos (less BigQuery usage)

## Live demo tip

```bash
./scripts/demo_up.sh          # start Dataflow (1 worker)
# publish traffic, wait 1–2 min, refresh Looker
./scripts/demo_down.sh        # ALWAYS cancel Dataflow when done
```

Views only show recent windows. If charts say “No data”, run a short publish
session with Dataflow up, then refresh the report.
