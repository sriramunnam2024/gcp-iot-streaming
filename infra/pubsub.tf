# Phase 2 — Pub/Sub topics: sensor events (+ DLQ) and optional alerts.

resource "google_pubsub_topic" "sensor_events" {
  name    = local.topic_sensor_events
  project = var.project_id
  labels  = local.labels

  depends_on = [google_project_service.apis]
}

resource "google_pubsub_topic" "sensor_events_dlq" {
  name    = local.topic_sensor_dlq
  project = var.project_id
  labels  = local.labels

  depends_on = [google_project_service.apis]
}

resource "google_pubsub_topic" "alerts" {
  name    = local.topic_alerts
  project = var.project_id
  labels  = local.labels

  depends_on = [google_project_service.apis]
}

# Pull subscription for Dataflow / local consumers of sensor events.
resource "google_pubsub_subscription" "sensor_events" {
  name    = "${local.topic_sensor_events}-sub"
  topic   = google_pubsub_topic.sensor_events.name
  project = var.project_id
  labels  = local.labels

  ack_deadline_seconds       = 60
  message_retention_duration = "604800s" # 7 days
  retain_acked_messages      = false
  enable_message_ordering    = false

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.sensor_events_dlq.id
    max_delivery_attempts = 5
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  expiration_policy {
    ttl = "" # never expire (demo-friendly; delete via terraform destroy)
  }
}

# DLQ subscription for inspection during demos.
resource "google_pubsub_subscription" "sensor_events_dlq" {
  name    = "${local.topic_sensor_dlq}-sub"
  topic   = google_pubsub_topic.sensor_events_dlq.name
  project = var.project_id
  labels  = local.labels

  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }
}

# Alerts subscription (Phase 5 consumers / Looker optional).
resource "google_pubsub_subscription" "alerts" {
  name    = "${local.topic_alerts}-sub"
  topic   = google_pubsub_topic.alerts.name
  project = var.project_id
  labels  = local.labels

  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }
}

# Allow the Pub/Sub service agent to publish failed messages to the DLQ topic.
resource "google_pubsub_topic_iam_member" "dlq_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.sensor_events_dlq.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

# Allow the Pub/Sub service agent to ack/forward from the main subscription for DLQ.
resource "google_pubsub_subscription_iam_member" "dlq_subscriber" {
  project      = var.project_id
  subscription = google_pubsub_subscription.sensor_events.name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

data "google_project" "current" {
  project_id = var.project_id

  depends_on = [google_project_service.apis]
}
