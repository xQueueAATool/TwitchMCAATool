$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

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

# Package only Twitch Extension assets with POSIX forward slashes (required by Twitch CDN!)
$excludeRel = @(
    "local_preview.html",
    "js/preview-app.js",
    "item_gallery.html",
    "js/gallery-app.js",
    "obs_overlay.html",
    "js/obs-app.js"
)

$baseLen = $ExtDir.TrimEnd('\','/').Length + 1
$zip = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
$fileCount = 0
try {
    foreach ($f in (Get-ChildItem -Path $ExtDir -Recurse -File)) {
        $rel = $f.FullName.Substring($baseLen).Replace('\', '/')
        if ($rel -in $excludeRel) { continue }
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal)
        $fileCount++
    }
} finally {
    $zip.Dispose()
}

$sizeKb = [math]::Round((Get-Item $ZipPath).Length / 1KB, 1)
Write-Host "Packaged Twitch Extension bundle (POSIX paths, $fileCount files): $ZipPath ($sizeKb KB)" -ForegroundColor Green
Write-Host "Upload this ZIP under Twitch Developer Console -> Extension -> Files -> Upload Assets." -ForegroundColor Cyan
