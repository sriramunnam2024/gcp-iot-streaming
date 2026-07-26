#!/usr/bin/env bash
# Cancel the streaming Dataflow job (cost guard — run after every demo).
#
# Usage (from repo root, Git Bash):
#   ./scripts/cancel_streaming.sh
#   ./scripts/cancel_streaming.sh --job-name iot-sensor-streaming-20260726-120000

set -euo pipefail

PROJECT_ID="gcp-iot-streaming-20260726"
REGION="europe-west2"
JOB_NAME=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ID="$2"; shift 2 ;;
    --region) REGION="$2"; shift 2 ;;
    --job-name) JOB_NAME="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,7p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "$JOB_NAME" ]]; then
  echo "Listing running Dataflow jobs in ${REGION}..."
  gcloud dataflow jobs list \
    --project="$PROJECT_ID" \
    --region="$REGION" \
    --status=active \
    --format="table(id,name,state,type)"

  read -r -p "Enter job NAME (or ID) to cancel: " JOB_NAME
  if [[ -z "$JOB_NAME" ]]; then
    echo "No job specified." >&2
    exit 1
  fi
fi

echo "Cancelling job '${JOB_NAME}'..."
if gcloud dataflow jobs cancel "$JOB_NAME" --project="$PROJECT_ID" --region="$REGION"; then
  echo "Cancel requested. Confirm in Console that the job is Cancelling/Cancelled."
else
  echo >&2
  echo "CLI cancel failed (often IAM or wrong id)." >&2
  echo "Stop billing now via Console:" >&2
  echo "  https://console.cloud.google.com/dataflow/jobs/${REGION}?project=${PROJECT_ID}" >&2
  echo "Open the job → Stop job → Cancel." >&2
  echo >&2
  echo "Or retry with the JOB_ID from the list (not only the name), e.g.:" >&2
  echo "  gcloud dataflow jobs cancel JOB_ID --project=${PROJECT_ID} --region=${REGION}" >&2
  exit 1
fi
