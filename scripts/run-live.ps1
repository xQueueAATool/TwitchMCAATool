param(
    [string]$EbsWsUrl = "ws://localhost:5177/ws/companion",
    [string]$Channel = "demo-channel",
    [string]$Token = "local-dev-token",
    [string]$World = "",
    [string]$Saves = "",
    [string]$Category = "rsg"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

$argsList = @(
    "run", "--project", (Join-Path $Root "companion\McAaCompanion.csproj"), "--",
    "--ebs", $EbsWsUrl,
    "--channel", $Channel,
    "--token", $Token,
    "--category", $Category
)

if ($World) { $argsList += @("--world", $World) }
if ($Saves) { $argsList += @("--saves", $Saves) }

Write-Host "Starting LIVE 1.16.1 SRC-Legal Companion Watcher..." -ForegroundColor Green
& dotnet @argsList
