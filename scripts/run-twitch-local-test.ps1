param(
    [int]$HttpPort = 5177,
    [int]$HttpsPort = 5178,
    [string]$ClientId = "",
    [string]$ExtensionSecret = "",
    [string]$ChannelId = "demo-channel",
    [switch]$LiveMinecraft
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

Write-Host "Ensuring local ASP.NET Core HTTPS dev certificate is trusted for Twitch Local Test..." -ForegroundColor Cyan
dotnet dev-certs https --trust | Out-Null

Write-Host "Building solution..." -ForegroundColor Cyan
dotnet build (Join-Path $Root "McAa116Extension.sln") -v minimal

$env:PORT = "$HttpPort"
$env:HTTPS_PORT = "$HttpsPort"
if ($ClientId) { $env:TWITCH_EXT_CLIENT_ID = $ClientId }
if ($ExtensionSecret) { $env:TWITCH_EXT_SECRET = $ExtensionSecret }

Write-Host ""
Write-Host "Starting EBS for Twitch Local Test:" -ForegroundColor Green
Write-Host "  Testing Base URI (paste into Twitch Console -> Asset Hosting): https://localhost:$HttpsPort/" -ForegroundColor Yellow
Write-Host "  Local Preview URL:                                             http://localhost:$HttpPort/local_preview.html" -ForegroundColor White
Write-Host ""

$ebsProc = Start-Process -FilePath "dotnet" `
    -ArgumentList "run --no-build --project `"$(Join-Path $Root 'ebs\McAaEbs.csproj')`"" `
    -WorkingDirectory $Root `
    -PassThru

Start-Sleep -Seconds 2

try {
    $compArgs = @(
        "run", "--no-build", "--project", (Join-Path $Root "companion\McAaCompanion.csproj"), "--",
        "--ebs", "ws://localhost:$HttpPort/ws/companion",
        "--channel", $ChannelId,
        "--token", "local-dev-token"
    )
    if (-not $LiveMinecraft) { $compArgs += "--demo" }
    & dotnet @compArgs
}
finally {
    if ($ebsProc -and -not $ebsProc.HasExited) {
        Stop-Process -Id $ebsProc.Id -Force
    }
}
