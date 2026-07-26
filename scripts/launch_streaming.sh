#!/usr/bin/env bash
# Launch cost-safe Dataflow Streaming job (Phase 4).
# Cancel after every demo — do not leave streaming on overnight.
#
# Usage (from repo root, Git Bash):
#   ./scripts/launch_streaming.sh
#   ./scripts/launch_streaming.sh --project gcp-iot-streaming-20260726

set -euo pipefail

PROJECT_ID="gcp-iot-streaming-20260726"
REGION="europe-west2"
SUBSCRIPTION="iot-sensor-events-sub"
DATASET="iot"
TABLE="sensor_readings"
BUCKET=""
SERVICE_ACCOUNT=""
JOB_NAME=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ID="$2"; shift 2 ;;
    --region) REGION="$2"; shift 2 ;;
    --subscription) SUBSCRIPTION="$2"; shift 2 ;;
    --dataset) DATASET="$2"; shift 2 ;;
    --table) TABLE="$2"; shift 2 ;;
    --bucket) BUCKET="$2"; shift 2 ;;
    --service-account) SERVICE_ACCOUNT="$2"; shift 2 ;;
    --job-name) JOB_NAME="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,8p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -z "$BUCKET" ]]; then
  BUCKET="$(terraform -chdir="$ROOT/infra" output -raw dataflow_bucket)"
fi
if [[ -z "$SERVICE_ACCOUNT" ]]; then
  SERVICE_ACCOUNT="$(terraform -chdir="$ROOT/infra" output -raw dataflow_service_account)"
fi
if [[ -z "$JOB_NAME" ]]; then
  JOB_NAME="iot-sensor-streaming-$(date +%Y%m%d-%H%M%S)"
fi

# Prefer pipelines venv; support Windows (Git Bash) and Unix layouts.
if [[ -x "$ROOT/pipelines/.venv/Scripts/python.exe" ]]; then
  PYTHON="$ROOT/pipelines/.venv/Scripts/python.exe"
elif [[ -x "$ROOT/pipelines/.venv/bin/python" ]]; then
  PYTHON="$ROOT/pipelines/.venv/bin/python"
elif [[ -x "$ROOT/.venv/Scripts/python.exe" ]]; then
  PYTHON="$ROOT/.venv/Scripts/python.exe"
elif [[ -x "$ROOT/.venv/bin/python" ]]; then
  PYTHON="$ROOT/.venv/bin/python"
else
  echo "No venv found. Create pipelines/.venv and: pip install -r pipelines/requirements.txt" >&2
  exit 1
fi

SUB_PATH="projects/${PROJECT_ID}/subscriptions/${SUBSCRIPTION}"
TABLE_SPEC="${PROJECT_ID}:${DATASET}.${TABLE}"
METRICS_SPEC="${PROJECT_ID}:${DATASET}.device_metrics_1m"
ALERTS_TOPIC="projects/${PROJECT_ID}/topics/iot-alerts"
STAGING="gs://${BUCKET}/staging"
TEMP="gs://${BUCKET}/temp"

echo "Launching Dataflow job '${JOB_NAME}' in ${REGION} (max 1 worker)..."
echo "  subscription: ${SUB_PATH}"
echo "  readings:     ${TABLE_SPEC}"
echo "  metrics:      ${METRICS_SPEC}"
echo "  alerts:       ${ALERTS_TOPIC}"
echo "  worker SA:    ${SERVICE_ACCOUNT}"

"$PYTHON" "$ROOT/pipelines/sensor_streaming.py" \
  --runner=DataflowRunner \
  --project="$PROJECT_ID" \
  --region="$REGION" \
  --job_name="$JOB_NAME" \
  --staging_location="$STAGING" \
  --temp_location="$TEMP" \
  --service_account_email="$SERVICE_ACCOUNT" \
  --streaming \
  --enable_streaming_engine \
  --max_num_workers=1 \
  --num_workers=1 \
  --worker_machine_type=n1-standard-1 \
  --experiments=use_runner_v2 \
  --input_subscription="$SUB_PATH" \
  --output_table="$TABLE_SPEC" \
  --metrics_table="$METRICS_SPEC" \
  --alerts_topic="$ALERTS_TOPIC"

echo
echo "Job submitted. Monitor: https://console.cloud.google.com/dataflow/jobs/${REGION}?project=${PROJECT_ID}"
echo "When demo ends, cancel with JOB_ID: ./scripts/cancel_streaming.sh"
