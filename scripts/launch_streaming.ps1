# Launch cost-safe Dataflow Streaming job (Phase 4).
# Cancel after every demo — do not leave streaming on overnight.
#
# Usage (from repo root, PowerShell):
#   .\scripts\launch_streaming.ps1
#   .\scripts\launch_streaming.ps1 -ProjectId gcp-iot-streaming-20260726

param(
    [string]$ProjectId = "gcp-iot-streaming-20260726",
    [string]$Region = "europe-west2",
    [string]$Subscription = "iot-sensor-events-sub",
    [string]$Dataset = "iot",
    [string]$Table = "sensor_readings",
    [string]$Bucket = "",
    [string]$ServiceAccount = "",
    [string]$JobName = ""
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

if (-not $Bucket) {
    $Bucket = (terraform -chdir="$Root\infra" output -raw dataflow_bucket)
}
if (-not $ServiceAccount) {
    $ServiceAccount = (terraform -chdir="$Root\infra" output -raw dataflow_service_account)
}
if (-not $JobName) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $JobName = "iot-sensor-streaming-$stamp"
}

$Python = Join-Path $Root "pipelines\.venv\Scripts\python.exe"
if (-not (Test-Path $Python)) {
    $Python = Join-Path $Root ".venv\Scripts\python.exe"
}
if (-not (Test-Path $Python)) {
    throw "No venv found. Create pipelines\.venv and: pip install -r pipelines\requirements.txt"
}

$subPath = "projects/$ProjectId/subscriptions/$Subscription"
$tableSpec = "${ProjectId}:${Dataset}.${Table}"
$metricsSpec = "${ProjectId}:${Dataset}.device_metrics_1m"
$alertsTopic = "projects/$ProjectId/topics/iot-alerts"
$staging = "gs://$Bucket/staging"
$temp = "gs://$Bucket/temp"

Write-Host "Launching Dataflow job '$JobName' in $Region (max 1 worker)..."
Write-Host "  subscription: $subPath"
Write-Host "  readings:     $tableSpec"
Write-Host "  metrics:      $metricsSpec"
Write-Host "  alerts:       $alertsTopic"
Write-Host "  worker SA:    $ServiceAccount"

& $Python "$Root\pipelines\sensor_streaming.py" `
    --runner=DataflowRunner `
    --project=$ProjectId `
    --region=$Region `
    --job_name=$JobName `
    --staging_location=$staging `
    --temp_location=$temp `
    --service_account_email=$ServiceAccount `
    --streaming `
    --enable_streaming_engine `
    --max_num_workers=1 `
    --num_workers=1 `
    --worker_machine_type=n1-standard-1 `
    --experiments=use_runner_v2 `
    --input_subscription=$subPath `
    --output_table=$tableSpec `
    --metrics_table=$metricsSpec `
    --alerts_topic=$alertsTopic

Write-Host ""
Write-Host "Job submitted. Monitor: https://console.cloud.google.com/dataflow/jobs/$Region?project=$ProjectId"
Write-Host "When demo ends, cancel with JOB_ID: ./scripts/cancel_streaming.sh"
