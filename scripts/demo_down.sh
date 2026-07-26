#!/usr/bin/env bash
# demo_down — tear down streaming after a demo (cost guard).
#
# Cancels ALL active Dataflow jobs in the demo region for this project.
# Usage:
#   ./scripts/demo_down.sh
#   ./scripts/demo_down.sh --project gcp-iot-streaming-20260726

set -euo pipefail

PROJECT_ID="gcp-iot-streaming-20260726"
REGION="europe-west2"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ID="$2"; shift 2 ;;
    --region) REGION="$2"; shift 2 ;;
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

echo "=== demo_down (project=${PROJECT_ID}, region=${REGION}) ==="
echo "Active Dataflow jobs:"
gcloud dataflow jobs list \
  --project="$PROJECT_ID" \
  --region="$REGION" \
  --status=active \
  --format="table(id,name,state,type)"

JOB_IDS="$(gcloud dataflow jobs list \
  --project="$PROJECT_ID" \
  --region="$REGION" \
  --status=active \
  --format='value(id)')"

if [[ -z "${JOB_IDS}" ]]; then
  echo "No active jobs. Nothing to cancel."
  exit 0
fi

FAILED=0
while IFS= read -r JOB_ID; do
  [[ -z "$JOB_ID" ]] && continue
  echo "Cancelling JOB_ID=${JOB_ID}..."
  if gcloud dataflow jobs cancel "$JOB_ID" --project="$PROJECT_ID" --region="$REGION"; then
    echo "  cancel requested."
  else
    echo "  FAILED — cancel in Console:" >&2
    echo "  https://console.cloud.google.com/dataflow/jobs/${REGION}/${JOB_ID}?project=${PROJECT_ID}" >&2
    FAILED=1
  fi
done <<< "$JOB_IDS"

echo
if [[ "$FAILED" -eq 0 ]]; then
  echo "Teardown requested. Confirm jobs are Cancelled (0 workers) before walking away."
else
  echo "Some cancels failed — stop remaining jobs in Console to avoid overnight charges." >&2
  exit 1
fi
