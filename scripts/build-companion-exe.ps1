$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $Root "dist\companion-win-x64"
$ExeDest = Join-Path $Root "dist\McAaCompanion.exe"

if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
Write-Host "Publishing standalone single-file Windows McAaCompanion.exe (zero .NET install required)..." -ForegroundColor Cyan

dotnet publish (Join-Path $Root "companion\McAaCompanion.csproj") `
    -c Release `
    -r win-x64 `
    --self-contained true `
    -p:PublishSingleFile=true `
    -p:IncludeNativeLibrariesForSelfExtract=true `
    -p:EnableCompressionInSingleFile=true `
    -p:DebugType=none `
    -o $OutDir

if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Copy-Item (Join-Path $OutDir "McAaCompanion.exe") -Destination $ExeDest -Force
Remove-Item $OutDir -Recurse -Force

$sizeMb = [math]::Round((Get-Item $ExeDest).Length / 1MB, 1)
Write-Host "Built standalone streamer app: $ExeDest ($sizeMb MB)" -ForegroundColor Green
Write-Host "Streamers simply double-click McAaCompanion.exe and paste their 1-Click Setup Code once!" -ForegroundColor Cyan
