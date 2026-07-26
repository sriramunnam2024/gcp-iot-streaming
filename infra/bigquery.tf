# Phase 2 — BigQuery dataset + tables aligned with the sensor JSON schema.

resource "google_bigquery_dataset" "iot" {
  dataset_id                 = local.bq_dataset_id
  project                    = var.project_id
  location                   = var.bq_location
  description                = "IoT sensor streaming demo (London)."
  delete_contents_on_destroy = true
  labels                     = local.labels

  depends_on = [google_project_service.apis]
}

resource "google_bigquery_table" "sensor_readings" {
  dataset_id          = google_bigquery_dataset.iot.dataset_id
  table_id            = local.bq_table_readings
  project             = var.project_id
  description         = "Raw / enriched IoT sensor readings from Dataflow."
  deletion_protection = false
  labels              = local.labels

  time_partitioning {
    type  = "DAY"
    field = "event_ts"
  }

  clustering = ["device_id"]

  schema = jsonencode([
    {
      name = "device_id"
      type = "STRING"
      mode = "REQUIRED"
    },
    {
      name = "event_ts"
      type = "TIMESTAMP"
      mode = "REQUIRED"
    },
    {
      name = "ingest_ts"
      type = "TIMESTAMP"
      mode = "NULLABLE"
    },
    {
      name = "temp"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "humidity"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "co"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "smoke"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "light"
      type = "BOOLEAN"
      mode = "NULLABLE"
    },
    {
      name = "motion"
      type = "BOOLEAN"
      mode = "NULLABLE"
    },
    {
      name        = "anomaly"
      type        = "BOOLEAN"
      mode        = "NULLABLE"
      description = "Threshold anomaly flag from Dataflow (Phase 5)."
    },
    {
      name        = "anomaly_reasons"
      type        = "STRING"
      mode        = "REPEATED"
      description = "Which thresholds fired, if any."
    },
    {
      name = "raw_json"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name        = "site"
      type        = "STRING"
      mode        = "NULLABLE"
      description = "Enriched site label from device metadata."
    },
    {
      name        = "device_type"
      type        = "STRING"
      mode        = "NULLABLE"
      description = "Enriched device type from device metadata."
    }
  ])
}

resource "google_bigquery_table" "device_metrics_1m" {
  dataset_id          = google_bigquery_dataset.iot.dataset_id
  table_id            = local.bq_table_metrics
  project             = var.project_id
  description         = "1-minute window aggregates per device (Phase 5)."
  deletion_protection = false
  labels              = local.labels

  time_partitioning {
    type  = "DAY"
    field = "window_start"
  }

  clustering = ["device_id"]

  schema = jsonencode([
    {
      name = "device_id"
      type = "STRING"
      mode = "REQUIRED"
    },
    {
      name = "window_start"
      type = "TIMESTAMP"
      mode = "REQUIRED"
    },
    {
      name = "window_end"
      type = "TIMESTAMP"
      mode = "REQUIRED"
    },
    {
      name = "reading_count"
      type = "INTEGER"
      mode = "NULLABLE"
    },
    {
      name = "avg_temp"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "avg_humidity"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "avg_co"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "avg_smoke"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "max_temp"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "max_co"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "max_smoke"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "anomaly_count"
      type = "INTEGER"
      mode = "NULLABLE"
    }
  ])
}
