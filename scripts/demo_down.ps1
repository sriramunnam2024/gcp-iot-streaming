# Tear down streaming after a demo (PowerShell). Cancels all active jobs.
param(
    [string]$ProjectId = "gcp-iot-streaming-20260726",
    [string]$Region = "europe-west2"
)

$ErrorActionPreference = "Stop"

Write-Host "=== demo_down (project=$ProjectId, region=$Region) ==="
gcloud dataflow jobs list --project=$ProjectId --region=$Region --status=active --format="table(id,name,state,type)"

$jobIds = gcloud dataflow jobs list --project=$ProjectId --region=$Region --status=active --format="value(id)"
if (-not $jobIds) {
    Write-Host "No active jobs. Nothing to cancel."
    exit 0
}

$failed = $false
foreach ($jobId in ($jobIds -split "`n" | Where-Object { $_.Trim() -ne "" })) {
    Write-Host "Cancelling JOB_ID=$jobId..."
    gcloud dataflow jobs cancel $jobId --project=$ProjectId --region=$Region
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAILED — cancel in Console: https://console.cloud.google.com/dataflow/jobs/$Region/$jobId`?project=$ProjectId"
        $failed = $true
    }
}

if ($failed) { exit 1 }
Write-Host "Teardown requested. Confirm jobs are Cancelled (0 workers) before walking away."
