#!/usr/bin/env bash
# demo_up — start a cost-safe streaming demo session.
#
# Usage (Git Bash, repo root):
#   ./scripts/demo_up.sh
#   ./scripts/demo_up.sh --publish 60
#
# Cost: Dataflow is the main bill. Looker Studio is free; BQ view queries are pennies.
# Always run ./scripts/demo_down.sh when finished.

set -euo pipefail

PROJECT_ID="gcp-iot-streaming-20260726"
PUBLISH_LIMIT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ID="$2"; shift 2 ;;
    --publish) PUBLISH_LIMIT="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,10p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "=== demo_up (project=${PROJECT_ID}) ==="
echo "Ensuring Looker views exist..."
bash "$ROOT/scripts/create_looker_views.sh" "$PROJECT_ID"

echo
echo "Launching Dataflow (1 worker)..."
if [[ "$PUBLISH_LIMIT" -gt 0 ]]; then
  # Background submit so we can publish traffic in this same session.
  bash "$ROOT/scripts/launch_streaming.sh" --project "$PROJECT_ID" &
  LAUNCH_PID=$!
  echo "Submit started (pid=${LAUNCH_PID}). Wait ~2–5 min for job Running in Console."
  echo "Publishing ${PUBLISH_LIMIT} synthetic messages in 30s..."
  sleep 30
  if [[ -x "$ROOT/.venv/Scripts/python.exe" ]]; then
    PY="$ROOT/.venv/Scripts/python.exe"
  elif [[ -x "$ROOT/.venv/bin/python" ]]; then
    PY="$ROOT/.venv/bin/python"
  else
    echo "Simulator venv not found; skip publish." >&2
    exit 1
  fi
  "$PY" "$ROOT/simulator/publish.py" --project "$PROJECT_ID" --limit "$PUBLISH_LIMIT" --rate 2
  echo
  echo "Publish done. Leave the launch process running until demo_down."
else
  bash "$ROOT/scripts/launch_streaming.sh" --project "$PROJECT_ID"
fi

echo
echo "Demo checklist:"
echo "  1. Dataflow job Running (europe-west2)"
echo "  2. Publish traffic if needed:"
echo "     ./.venv/Scripts/python.exe simulator/publish.py --project ${PROJECT_ID} --limit 60 --rate 2"
echo "  3. Looker Studio → docs/looker_studio.md"
echo "  4. ALWAYS tear down: ./scripts/demo_down.sh"
