-- Looker Studio–friendly views (small scans = low BigQuery cost).
-- Apply: bash scripts/create_looker_views.sh

CREATE OR REPLACE VIEW `gcp-iot-streaming-20260726.iot.v_recent_readings` AS
SELECT
  device_id,
  site,
  event_ts,
  ingest_ts,
  temp,
  humidity,
  co,
  smoke,
  light,
  motion,
  anomaly,
  anomaly_reasons
FROM `gcp-iot-streaming-20260726.iot.sensor_readings`
WHERE event_ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 24 HOUR);

CREATE OR REPLACE VIEW `gcp-iot-streaming-20260726.iot.v_anomalies` AS
SELECT
  device_id,
  site,
  event_ts,
  temp,
  co,
  smoke,
  anomaly_reasons
FROM `gcp-iot-streaming-20260726.iot.sensor_readings`
WHERE anomaly = TRUE
  AND event_ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY);

CREATE OR REPLACE VIEW `gcp-iot-streaming-20260726.iot.v_device_metrics_1m` AS
SELECT
  device_id,
  window_start,
  window_end,
  reading_count,
  avg_temp,
  avg_humidity,
  avg_co,
  avg_smoke,
  max_temp,
  max_co,
  max_smoke,
  anomaly_count
FROM `gcp-iot-streaming-20260726.iot.device_metrics_1m`
WHERE window_start >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 24 HOUR);
