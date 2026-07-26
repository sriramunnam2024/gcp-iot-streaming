locals {
  labels = merge(var.labels, {
    region = var.region
  })

  # Cost-safe Dataflow Streaming defaults (consumed by pipelines / demo scripts).
  # Do not leave a streaming job running overnight — cancel after every demo.
  dataflow_defaults = {
    region                  = var.region
    max_num_workers         = 1
    num_workers             = 1
    machine_type            = "n1-standard-1"
    enable_streaming_engine = true
    experiments             = ["enable_stackdriver_agent_metrics"]
  }

  topic_sensor_events = "${var.name_prefix}-sensor-events"
  topic_sensor_dlq    = "${var.name_prefix}-sensor-events-dlq"
  topic_alerts        = "${var.name_prefix}-alerts"

  bq_dataset_id     = "iot"
  bq_table_readings = "sensor_readings"
  bq_table_metrics  = "device_metrics_1m"

  dataflow_sa_id = "${var.name_prefix}-dataflow"
}
