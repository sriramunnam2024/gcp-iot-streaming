# Launch cost-safe demo session (PowerShell).
# Usage: .\scripts\demo_up.ps1 [-Publish 60]

param(
    [string]$ProjectId = "gcp-iot-streaming-20260726",
    [int]$Publish = 0
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

Write-Host "=== demo_up (project=$ProjectId) ==="
Write-Host "Ensuring Looker views exist..."
bash "$Root\scripts\create_looker_views.sh" $ProjectId

Write-Host ""
Write-Host "Launching Dataflow (1 worker)..."
& "$Root\scripts\launch_streaming.ps1" -ProjectId $ProjectId

if ($Publish -gt 0) {
    Write-Host ""
    Write-Host "Publishing $Publish synthetic messages..."
    $Py = Join-Path $Root ".venv\Scripts\python.exe"
    if (-not (Test-Path $Py)) { throw "Simulator venv not found at .venv" }
    & $Py "$Root\simulator\publish.py" --project $ProjectId --limit $Publish --rate 2
}

Write-Host ""
Write-Host "Demo is up. When finished: .\scripts\demo_down.ps1"
Write-Host "Looker setup: docs\looker_studio.md"
