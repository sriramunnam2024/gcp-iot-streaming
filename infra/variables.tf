variable "project_id" {
  description = "GCP project ID for the IoT streaming demo."
  type        = string
}

variable "region" {
  description = "Primary region. London = europe-west2."
  type        = string
  default     = "europe-west2"
}

variable "bq_location" {
  description = "BigQuery dataset location. Defaults to London regional."
  type        = string
  default     = "europe-west2"
}

variable "name_prefix" {
  description = "Prefix for resource names (topics, buckets, SA)."
  type        = string
  default     = "iot"
}

variable "labels" {
  description = "Labels applied to supported resources."
  type        = map(string)
  default = {
    project    = "gcp-iot-streaming"
    mode       = "demo"
    managed_by = "terraform"
  }
}

variable "enable_budget" {
  description = "Create a $10 billing budget alert (requires billing_account_id)."
  type        = bool
  default     = false
}

variable "billing_account_id" {
  description = "Billing account ID (XXXXXX-XXXXXX-XXXXXX). Required if enable_budget=true."
  type        = string
  default     = ""
}

variable "budget_amount_usd" {
  description = "Monthly budget threshold in USD (cost guard)."
  type        = number
  default     = 10
}

variable "budget_notification_email" {
  description = "Optional email for budget threshold notifications."
  type        = string
  default     = ""
}
