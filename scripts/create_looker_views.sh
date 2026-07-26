#!/usr/bin/env bash
# Create / refresh BigQuery views used by Looker Studio.
# Uses Python client (Cloud SDK `bq` is often broken on Windows with absl conflicts).
set -euo pipefail

PROJECT_ID="${1:-gcp-iot-streaming-20260726}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -x "$ROOT/pipelines/.venv/Scripts/python.exe" ]]; then
  PY="$ROOT/pipelines/.venv/Scripts/python.exe"
elif [[ -x "$ROOT/.venv/Scripts/python.exe" ]]; then
  PY="$ROOT/.venv/Scripts/python.exe"
elif [[ -x "$ROOT/pipelines/.venv/bin/python" ]]; then
  PY="$ROOT/pipelines/.venv/bin/python"
elif [[ -x "$ROOT/.venv/bin/python" ]]; then
  PY="$ROOT/.venv/bin/python"
else
  echo "No project venv found." >&2
  exit 1
fi

# Ensure bigquery client is available (pipelines venv already has it via Beam).
"$PY" -c "import google.cloud.bigquery" 2>/dev/null || \
  "$PY" -m pip install --trusted-host pypi.org --trusted-host files.pythonhosted.org "google-cloud-bigquery>=3.0.0"

exec "$PY" "$ROOT/scripts/create_looker_views.py" --project "$PROJECT_ID"
