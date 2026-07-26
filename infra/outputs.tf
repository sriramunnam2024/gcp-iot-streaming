output "project_id" {
  description = "GCP project ID."
  value       = var.project_id
}

output "region" {
  description = "Primary region (London)."
  value       = var.region
}

output "pubsub_topic_sensor_events" {
  description = "Main sensor events topic."
  value       = google_pubsub_topic.sensor_events.name
}

output "pubsub_subscription_sensor_events" {
  description = "Pull subscription for sensor events (with DLQ)."
  value       = google_pubsub_subscription.sensor_events.name
}

output "pubsub_topic_sensor_events_dlq" {
  description = "Dead-letter topic for failed sensor messages."
  value       = google_pubsub_topic.sensor_events_dlq.name
}

output "pubsub_topic_alerts" {
  description = "Anomaly alerts topic."
  value       = google_pubsub_topic.alerts.name
}

output "bq_dataset" {
  description = "BigQuery dataset ID."
  value       = google_bigquery_dataset.iot.dataset_id
}

output "bq_table_sensor_readings" {
  description = "Fully qualified sensor readings table."
  value       = "${var.project_id}.${google_bigquery_dataset.iot.dataset_id}.${google_bigquery_table.sensor_readings.table_id}"
}

output "bq_table_device_metrics_1m" {
  description = "Fully qualified 1-min metrics table."
  value       = "${var.project_id}.${google_bigquery_dataset.iot.dataset_id}.${google_bigquery_table.device_metrics_1m.table_id}"
}

output "dataflow_bucket" {
  description = "GCS bucket for Dataflow staging/temp."
  value       = google_storage_bucket.dataflow.name
}

output "dataflow_service_account" {
  description = "Service account email for Dataflow workers."
  value       = google_service_account.dataflow.email
}

output "dataflow_defaults" {
  description = "Cost-safe Dataflow Streaming launch defaults (max 1 worker)."
  value       = local.dataflow_defaults
}
