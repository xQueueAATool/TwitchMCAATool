$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Root = Split-Path -Parent $PSScriptRoot
$ExtDir = Join-Path $Root "extension"
$Sprites = Join-Path $ExtDir "assets\sprites"
$Gui = Join-Path $ExtDir "assets\gui"
$StoreDir = Join-Path $Root "dist\store"
New-Item -ItemType Directory -Path $StoreDir -Force | Out-Null

# Load open-licensed Monocraft.otf font via PrivateFontCollection
$pfc = New-Object System.Drawing.Text.PrivateFontCollection
$pfc.AddFontFile((Join-Path $ExtDir "assets\fonts\Monocraft.otf"))
$mcFamily = $pfc.Families[0]

function Load-Bmp([string]$path) {
    return [System.Drawing.Bitmap]::FromFile($path)
}

function Draw-ShadowText($g, [string]$text, $font, $brush, [float]$x, [float]$y, [float]$off = 2) {
    $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, ($x + $off), ($y + $off))
    $g.DrawString($text, $font, $brush, $x, $y)
}

# ---------------------------------------------------------------------------
# 1. Extension Icon (100x100 PNG) — Clean AA 1.16.1 Gold Frame + Grass & Beacon
# ---------------------------------------------------------------------------
$icon = New-Object System.Drawing.Bitmap(100, 100, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($icon)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::SingleBitPerPixelGridFit

# Deep End-sky gradient background
$bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0,0,100,100)),
    [System.Drawing.Color]::FromArgb(255, 22, 26, 38),
    [System.Drawing.Color]::FromArgb(255, 10, 12, 20), 45)
$g.FillRectangle($bgBrush, 0, 0, 100, 100)
$bgBrush.Dispose()

# Tiny subtle stars
$starBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(140, 210, 235, 255))
foreach ($pt in @(@(10,12),@(86,16),@(16,84),@(88,80),@(50,6),@(92,46),@(8,48))) {
    $g.FillRectangle($starBrush, $pt[0], $pt[1], 2, 2)
}
$starBrush.Dispose()

# Beveled outer border
$penBlack = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 2)
$penGold  = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 245, 200, 66), 2)
$g.DrawRectangle($penGold, 3, 3, 94, 94)
$g.DrawRectangle($penBlack, 1, 1, 98, 98)

# Golden Challenge Frame centered
$frameBmp = Load-Bmp (Join-Path $Gui "frame_challenge_complete.png")
$g.DrawImage($frameBmp, (New-Object System.Drawing.Rectangle(14, 6, 72, 72)))
$frameBmp.Dispose()

# Crisp 3D Grass Block inside frame
$grassBmp = Load-Bmp (Join-Path $Sprites "items\grass_block.png")
$g.DrawImage($grassBmp, (New-Object System.Drawing.Rectangle(26, 18, 48, 48)))
$grassBmp.Dispose()

# Bold "AA 1.16" badge along bottom
$fIcon = New-Object System.Drawing.Font($mcFamily, 10.5, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$yelBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 255, 85))
$sfCenter = New-Object System.Drawing.StringFormat
$sfCenter.Alignment = [System.Drawing.StringAlignment]::Center
$g.DrawString("AA 1.16.1", $fIcon, [System.Drawing.Brushes]::Black, 51, 80, $sfCenter)
$g.DrawString("AA 1.16.1", $fIcon, $yelBrush, 50, 79, $sfCenter)

$icon.Save((Join-Path $StoreDir "extension_icon_100x100.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $icon.Dispose(); $fIcon.Dispose(); $penBlack.Dispose(); $penGold.Dispose()

# ---------------------------------------------------------------------------
# 2. Taskbar Icon (24x24 PNG)
# ---------------------------------------------------------------------------
$tb = New-Object System.Drawing.Bitmap(24, 24, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gt = [System.Drawing.Graphics]::FromImage($tb)
$gt.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gt.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gb = Load-Bmp (Join-Path $Sprites "items\grass_block.png")
$gt.DrawImage($gb, (New-Object System.Drawing.Rectangle(0, 0, 24, 24)))
$gb.Dispose()
$tb.Save((Join-Path $StoreDir "taskbar_icon_24x24.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$gt.Dispose(); $tb.Dispose()

# ---------------------------------------------------------------------------
# 3. Discovery Image (1200x480 PNG) — Authentic Open-Licensed Tracker Showcase
# ---------------------------------------------------------------------------
$disc = New-Object System.Drawing.Bitmap(1200, 480, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gd = [System.Drawing.Graphics]::FromImage($disc)
$gd.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gd.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gd.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

$bg2 = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0,0,1200,480)),
    [System.Drawing.Color]::FromArgb(255, 18, 22, 34),
    [System.Drawing.Color]::FromArgb(255, 9, 11, 18), 25)
$gd.FillRectangle($bg2, 0, 0, 1200, 480)
$bg2.Dispose()

# Subtle pixel grid + stars
$gridPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(14, 255, 255, 255), 1)
for ($x = 0; $x -lt 1200; $x += 40) { $gd.DrawLine($gridPen, $x, 0, $x, 480) }
for ($y = 0; $y -lt 480; $y += 40) { $gd.DrawLine($gridPen, 0, $y, 1200, $y) }
$gridPen.Dispose()

$rng = New-Object System.Random(1161)
$sbStar = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(120, 220, 240, 255))
for ($i = 0; $i -lt 70; $i++) {
    $sx = $rng.Next(10, 1190); $sy = $rng.Next(10, 470); $sz = if ($i % 3 -eq 0) { 3 } else { 2 }
    $gd.FillRectangle($sbStar, $sx, $sy, $sz, $sz)
}
$sbStar.Dispose()

# Outer dark beveled frame
$framePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 68, 76, 98), 4)
$gd.DrawRectangle($framePen, 16, 16, 1168, 448)
$framePen.Dispose()

# Left Column: Title, Subtitle, Feature Badges
$fTitle = New-Object System.Drawing.Font($mcFamily, 33, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fSub   = New-Object System.Drawing.Font($mcFamily, 14.5, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fTag   = New-Object System.Drawing.Font($mcFamily, 14, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fSmall = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$whiteB = [System.Drawing.Brushes]::White
$aquaB  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 85, 255, 255))
$greenB = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 128, 255, 32))
$grayB  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 170, 178, 194))

Draw-ShadowText $gd "1.16.1 ALL ADVANCEMENTS" $fTitle $yelBrush 64 62 3
Draw-ShadowText $gd "LIVE SPEEDRUN TRACKER" $fTitle $whiteB 64 114 3
Draw-ShadowText $gd "Interactive Twitch Overlay, Panel & Mobile Companion" $fSub $aquaB 66 174 2

# Feature pills
$pillBg = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 32, 36, 48))
$pillPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 88, 96, 118), 2)
$features = @(
    "80 Advancements + Biomes, Mobs, Cats & Foods",
    "Live Inventory & Shulker Box Inspector",
    "First Elytra & Exact Fishkill Splits + WR Pace",
    "Spoiler-Free Stream Delay Sync (100% SRC-Legal)"
)
for ($i = 0; $i -lt $features.Count; $i++) {
    $py = 224 + $i * 44
    $gd.FillRectangle($pillBg, 64, $py, 565, 34)
    $gd.DrawRectangle($pillPen, 64, $py, 565, 34)
    $gd.FillRectangle($greenB, 74, ($py + 12), 10, 10)
    Draw-ShadowText $gd $features[$i] $fTag $whiteB 96 ($py + 8) 2
}

# Non-affiliation disclaimer cleanly along bottom
$gd.DrawString("Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.", $fSmall, $grayB, 64, 424)

# Right Column: Authentic Minecraft-Style Framed Icon Showcase Grid (4x3)
$hudFrameInc = Load-Bmp (Join-Path $Gui "frame_hud_incomplete.png")
$hudFrameDone = Load-Bmp (Join-Path $Gui "frame_hud_complete.png")
$showcase = @(
    @{ p="items\beacon.png"; done=$true },
    @{ p="items\elytra.png"; done=$true },
    @{ p="items\trident.png"; done=$true },
    @{ p="items\enchanted_golden_apple.png"; done=$true },
    @{ p="items\enchanting_table.png"; done=$false },
    @{ p="items\ancient_debris.png"; done=$false },
    @{ p="items\wither_skeleton_skull.png"; done=$false },
    @{ p="items\shulker_box.png"; done=$false },
    @{ p="biomes\crimson_forest.png"; done=$false },
    @{ p="biomes\warped_forest.png"; done=$false },
    @{ p="biomes\soul_sand_valley.png"; done=$false },
    @{ p="mobs\ender_dragon.png"; done=$true }
)
$panelBg = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 28, 30, 38))
$gd.FillRectangle($panelBg, 676, 56, 468, 368)
$gd.DrawRectangle($pillPen, 676, 56, 468, 368)
$panelBg.Dispose()

for ($i = 0; $i -lt $showcase.Count; $i++) {
    $col = $i % 4; $row = [Math]::Floor($i / 4)
    $fx = 704 + $col * 108; $fy = 82 + $row * 108
    $fr = if ($showcase[$i].done) { $hudFrameDone } else { $hudFrameInc }
    $gd.DrawImage($fr, (New-Object System.Drawing.Rectangle($fx, $fy, 88, 88)))
    $sp = Load-Bmp (Join-Path $Sprites $showcase[$i].p)
    $gd.DrawImage($sp, (New-Object System.Drawing.Rectangle(($fx + 16), ($fy + 16), 56, 56)))
    $sp.Dispose()
}
$hudFrameInc.Dispose(); $hudFrameDone.Dispose()

$disc.Save((Join-Path $StoreDir "discovery_1200x480.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$gd.Dispose(); $disc.Dispose()
$fTitle.Dispose(); $fSub.Dispose(); $fTag.Dispose(); $fSmall.Dispose()
$yelBrush.Dispose(); $aquaB.Dispose(); $greenB.Dispose(); $grayB.Dispose()
$pillBg.Dispose(); $pillPen.Dispose(); $sfCenter.Dispose(); $pfc.Dispose()

Write-Host "Generated 100% copyright-clean Twitch Console store images in $StoreDir" -ForegroundColor Green
Get-ChildItem $StoreDir | ForEach-Object { Write-Host ("  " + $_.Name + " (" + [math]::Round($_.Length/1KB,1) + " KB)") }
