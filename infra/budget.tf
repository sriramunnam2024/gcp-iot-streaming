# Optional $10 budget alert (PROJECT_PLAN cost guard). Off by default.

resource "google_billing_budget" "demo" {
  count = var.enable_budget ? 1 : 0

  provider = google-beta

  billing_account = var.billing_account_id
  display_name    = "${var.name_prefix}-streaming-demo-budget"

  budget_filter {
    projects = ["projects/${data.google_project.current.number}"]
  }

  amount {
    specified_amount {
      currency_code = "USD"
      units         = tostring(var.budget_amount_usd)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }

  threshold_rules {
    threshold_percent = 0.9
  }

  threshold_rules {
    threshold_percent = 1.0
  }

  dynamic "all_updates_rule" {
    for_each = var.budget_notification_email != "" ? [1] : []
    content {
      monitoring_notification_channels = [
        google_monitoring_notification_channel.budget_email[0].id,
      ]
      disable_default_iam_recipients = false
    }
  }

  depends_on = [google_project_service.billingbudgets]
}

resource "google_monitoring_notification_channel" "budget_email" {
  count = var.enable_budget && var.budget_notification_email != "" ? 1 : 0

  display_name = "${var.name_prefix}-budget-email"
  type         = "email"
  labels = {
    email_address = var.budget_notification_email
  }
}
