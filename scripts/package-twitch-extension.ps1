$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$ExtDir = Join-Path $Root "extension"
$SharedJson = Join-Path $Root "shared\aa-1.16.1-data.json"
$ExtJson = Join-Path $ExtDir "js\data\aa-1.16.1-data.json"
$DistDir = Join-Path $Root "dist"
$ZipPath = Join-Path $DistDir "mc-aa-1161-twitch-extension.zip"

# Keep catalog JSON strictly synchronized
Copy-Item -Path $SharedJson -Destination $ExtJson -Force

New-Item -ItemType Directory -Path $DistDir -Force | Out-Null
if (Test-Path $ZipPath) { Remove-Item $ZipPath -Force }

# Package only Twitch Extension assets (exclude local_preview.html & preview-app.js)
$StageDir = Join-Path $DistDir "_stage"
if (Test-Path $StageDir) { Remove-Item $StageDir -Recurse -Force }
Copy-Item -Path $ExtDir -Destination $StageDir -Recurse -Force
Remove-Item (Join-Path $StageDir "local_preview.html") -ErrorAction SilentlyContinue
Remove-Item (Join-Path $StageDir "js\preview-app.js") -ErrorAction SilentlyContinue
Remove-Item (Join-Path $StageDir "item_gallery.html") -ErrorAction SilentlyContinue
Remove-Item (Join-Path $StageDir "js\gallery-app.js") -ErrorAction SilentlyContinue

Compress-Archive -Path (Join-Path $StageDir "*") -DestinationPath $ZipPath -Force
Remove-Item $StageDir -Recurse -Force

$sizeKb = [math]::Round((Get-Item $ZipPath).Length / 1KB, 1)
Write-Host "Packaged Twitch Extension bundle: $ZipPath ($sizeKb KB)" -ForegroundColor Green
Write-Host "Upload this ZIP under Twitch Developer Console -> Extension -> Files -> Upload Assets." -ForegroundColor Cyan
