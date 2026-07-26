# Staging / temp bucket for Dataflow (created now so Phase 4 can launch quickly).

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket" "dataflow" {
  name                        = "${var.project_id}-${var.name_prefix}-dataflow-${random_id.bucket_suffix.hex}"
  project                     = var.project_id
  location                    = var.region
  force_destroy               = true
  uniform_bucket_level_access = true
  labels                      = local.labels

  # Demo data — expire staging objects after 7 days.
  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.apis]
}
