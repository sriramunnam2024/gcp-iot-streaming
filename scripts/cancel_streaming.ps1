# Cancel the streaming Dataflow job (cost guard — run after every demo).
#
# Usage:
#   .\scripts\cancel_streaming.ps1
#   .\scripts\cancel_streaming.ps1 -JobName iot-sensor-streaming-20260726-120000

param(
    [string]$ProjectId = "gcp-iot-streaming-20260726",
    [string]$Region = "europe-west2",
    [string]$JobName = ""
)

$ErrorActionPreference = "Stop"

if (-not $JobName) {
    Write-Host "Listing running Dataflow jobs in $Region..."
    gcloud dataflow jobs list `
        --project=$ProjectId `
        --region=$Region `
        --status=active `
        --format="table(id,name,state,type)"

    $JobName = Read-Host "Enter job NAME (or ID) to cancel"
    if (-not $JobName) {
        throw "No job specified."
    }
}

Write-Host "Cancelling job '$JobName'..."
gcloud dataflow jobs cancel $JobName --project=$ProjectId --region=$Region
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "CLI cancel failed (often IAM or wrong id)."
    Write-Host "Stop billing now via Console:"
    Write-Host "  https://console.cloud.google.com/dataflow/jobs/$Region`?project=$ProjectId"
    Write-Host "Open the job → Stop job → Cancel."
    Write-Host ""
    Write-Host "Or retry with the JOB_ID from the list (not only the name)."
    exit 1
}
Write-Host "Cancel requested. Confirm in Console that the job is Cancelling/Cancelled."
