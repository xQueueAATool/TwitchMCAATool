param(
    [int]$Port = 5177,
    [double]$Speed = 1.0
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

Write-Host "Building solution..." -ForegroundColor Cyan
dotnet build (Join-Path $Root "McAa116Extension.sln") -v minimal

Write-Host "Starting EBS on http://localhost:$Port ..." -ForegroundColor Green
$env:PORT = "$Port"
$ebsProc = Start-Process -FilePath "dotnet" `
    -ArgumentList "run --no-build --project `"$(Join-Path $Root 'ebs\McAaEbs.csproj')`"" `
    -WorkingDirectory $Root `
    -PassThru

Start-Sleep -Seconds 2
Write-Host ""
Write-Host "Open the Twitch Extension Local Preview in your browser:" -ForegroundColor Yellow
Write-Host "  http://localhost:$Port/local_preview.html" -ForegroundColor White
Write-Host ""
Write-Host "Starting 1.16.1 AA Demo Simulator Companion (Ctrl+C to stop both)..." -ForegroundColor Green

try {
    & dotnet run --no-build --project (Join-Path $Root "companion\McAaCompanion.csproj") -- `
        --demo `
        --speed $Speed `
        --ebs "ws://localhost:$Port/ws/companion" `
        --channel "demo-channel" `
        --token "local-dev-token"
}
finally {
    if ($ebsProc -and -not $ebsProc.HasExited) {
        Write-Host "Stopping EBS..." -ForegroundColor Yellow
        Stop-Process -Id $ebsProc.Id -Force
    }
}
