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

# ---------------------------------------------------------------------------
# 4. Twitch Discovery Image (exact 300x200 px, 3:2 ratio)
# ---------------------------------------------------------------------------
$d300 = New-Object System.Drawing.Bitmap(300, 200, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g3 = [System.Drawing.Graphics]::FromImage($d300)
$g3.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g3.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g3.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

$bg3 = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0,0,300,200)),
    [System.Drawing.Color]::FromArgb(255, 20, 24, 38),
    [System.Drawing.Color]::FromArgb(255, 10, 12, 20), 30)
$g3.FillRectangle($bg3, 0, 0, 300, 200)
$bg3.Dispose()

$bPen3 = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 245, 200, 66), 2)
$g3.DrawRectangle($bPen3, 4, 4, 292, 192)
$bPen3.Dispose()

$f3Title = New-Object System.Drawing.Font($mcFamily, 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$f3Sub   = New-Object System.Drawing.Font($mcFamily, 10, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$f3Tiny  = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

$g3.DrawString("1.16.1 AA TRACKER", $f3Title, [System.Drawing.Brushes]::Black, 151, 17, $sfCenter)
$g3.DrawString("1.16.1 AA TRACKER", $f3Title, $yelBrush, 150, 16, $sfCenter)
$g3.DrawString("Live Advancements & Shulkers", $f3Sub, [System.Drawing.Brushes]::Black, 151, 41, $sfCenter)
$g3.DrawString("Live Advancements & Shulkers", $f3Sub, $aquaB, 150, 40, $sfCenter)

$frDone3 = Load-Bmp (Join-Path $Gui "frame_hud_complete.png")
$frInc3  = Load-Bmp (Join-Path $Gui "frame_hud_incomplete.png")
$icons3  = @(
    @{ p="items\grass_block.png"; done=$true },
    @{ p="items\elytra.png"; done=$true },
    @{ p="items\beacon.png"; done=$true },
    @{ p="items\trident.png"; done=$false },
    @{ p="items\shulker_box.png"; done=$false },
    @{ p="items\enchanting_table.png"; done=$false },
    @{ p="biomes\crimson_forest.png"; done=$false },
    @{ p="mobs\ender_dragon.png"; done=$true }
)
for ($i = 0; $i -lt $icons3.Count; $i++) {
    $col = $i % 4; $row = [Math]::Floor($i / 4)
    $ix = 30 + $col * 64; $iy = 62 + $row * 56
    $fr = if ($icons3[$i].done) { $frDone3 } else { $frInc3 }
    $g3.DrawImage($fr, (New-Object System.Drawing.Rectangle($ix, $iy, 48, 48)))
    $sp = Load-Bmp (Join-Path $Sprites $icons3[$i].p)
    $g3.DrawImage($sp, (New-Object System.Drawing.Rectangle(($ix + 8), ($iy + 8), 32, 32)))
    $sp.Dispose()
}
$frDone3.Dispose(); $frInc3.Dispose()
$g3.DrawString("Not an official Minecraft product (Mojang/Microsoft).", $f3Tiny, $grayB, 150, 179, $sfCenter)

$d300.Save((Join-Path $StoreDir "discovery_300x200.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$g3.Dispose(); $d300.Dispose(); $f3Title.Dispose(); $f3Sub.Dispose(); $f3Tiny.Dispose()

# ---------------------------------------------------------------------------
# 5. Twitch Store Screenshot (exact 1024x768 px, 4:3 ratio) — Clean Live UI Showcase
# ---------------------------------------------------------------------------
$sc = New-Object System.Drawing.Bitmap(1024, 768, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gs = [System.Drawing.Graphics]::FromImage($sc)
$gs.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gs.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gs.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

$bgS = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0,0,1024,768)),
    [System.Drawing.Color]::FromArgb(255, 16, 20, 30),
    [System.Drawing.Color]::FromArgb(255, 8, 10, 16), 35)
$gs.FillRectangle($bgS, 0, 0, 1024, 768)
$bgS.Dispose()

# Draw crisp Minecraft beveled window mock of the real tracker at 1024x768
$winX = 48; $winY = 54; $winW = 928; $winH = 668
$tabNames = @("Overview", "Advancements", "Inventory", "WR & Splits")
$tabIcons = @("items\grass_block.png", "items\enchanting_table.png", "items\chest.png", "items\elytra.png")
$guiBg    = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 198, 198, 198))
$tabInact = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 139, 139, 139))
$darkText = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 38, 38, 38))
$fTab     = New-Object System.Drawing.Font($mcFamily, 14, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fHdr     = New-Object System.Drawing.Font($mcFamily, 18, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fIgt     = New-Object System.Drawing.Font($mcFamily, 26, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fLbl     = New-Object System.Drawing.Font($mcFamily, 11, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$blackPen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 3)

for ($t = 0; $t -lt 4; $t++) {
    $tx = $winX + 16 + $t * 195
    $ty = if ($t -eq 0) { $winY - 38 } else { $winY - 34 }
    $th = if ($t -eq 0) { 42 } else { 36 }
    $gs.FillRectangle($(if ($t -eq 0) { $guiBg } else { $tabInact }), $tx, $ty, 186, $th)
    $gs.DrawRectangle($blackPen, $tx, $ty, 186, $th)
    $ti = Load-Bmp (Join-Path $Sprites $tabIcons[$t])
    $gs.DrawImage($ti, (New-Object System.Drawing.Rectangle(($tx + 12), ($ty + 8), 22, 22)))
    $ti.Dispose()
    $gs.DrawString($tabNames[$t], $fTab, $(if ($t -eq 0) { $darkText } else { $whiteB }), ($tx + 42), ($ty + 11))
}

# Main beveled #C6C6C6 window body
$gs.FillRectangle($guiBg, $winX, $winY, $winW, $winH)
$gs.DrawRectangle($blackPen, $winX, $winY, $winW, $winH)
$gs.DrawString("All Advancements 1.16.1  -  Live Tracker", $fHdr, $darkText, ($winX + 18), ($winY + 14))

# Recessed HUD bar
$hudBg = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 24, 26, 32))
$gs.FillRectangle($hudBg, ($winX + 16), ($winY + 46), ($winW - 32), 82)
$gs.DrawRectangle($blackPen, ($winX + 16), ($winY + 46), ($winW - 32), 82)
Draw-ShadowText $gs "1:18:42" $fIgt $whiteB ($winX + 30) ($winY + 56) 2
Draw-ShadowText $gs "RTA 1:21:05 | WR 2:05:48 | Elytra 0:34:12 | Fishkill 0:41:09" $fTab $aquaB ($winX + 174) ($winY + 64) 2

# XP bar
$xpTrack = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 32, 43, 24))
$gs.FillRectangle($xpTrack, ($winX + 30), ($winY + 98), ($winW - 150), 16)
$gs.FillRectangle($greenB, ($winX + 30), ($winY + 98), [int](($winW - 150) * 0.72), 16)
$gs.DrawRectangle($blackPen, ($winX + 30), ($winY + 98), ($winW - 150), 16)
Draw-ShadowText $gs "58 / 80" $fTab $greenB ($winX + $winW - 108) ($winY + 97) 2
$xpTrack.Dispose()

# Recessed dark End-sky inner canvas
$gs.FillRectangle($hudBg, ($winX + 16), ($winY + 142), ($winW - 32), 494)
$gs.DrawRectangle($blackPen, ($winX + 16), ($winY + 142), ($winW - 32), 494)

# Section 1: Key Pickups (7 tiles)
Draw-ShadowText $gs "AA Key Pickups (Pinnable On-Screen HUD)" $fTab $yelBrush ($winX + 32) ($winY + 158) 2
$frDoneS = Load-Bmp (Join-Path $Gui "frame_hud_complete.png")
$frIncS  = Load-Bmp (Join-Path $Gui "frame_hud_incomplete.png")
$pickupsS = @(
    @{ p="items\gold_block.png"; l="Beacon"; s="164 / 164"; d=$true },
    @{ p="items\ancient_debris.png"; l="Debris"; s="16 / 16"; d=$true },
    @{ p="items\wither_skeleton_skull.png"; l="Skulls"; s="3 / 3"; d=$true },
    @{ p="items\nautilus_shell.png"; l="Shells"; s="8 / 8"; d=$true },
    @{ p="items\trident.png"; l="Trident"; s="Obtained"; d=$true },
    @{ p="items\enchanted_golden_apple.png"; l="God Apple"; s="Obtained"; d=$true },
    @{ p="items\bee_nest.png"; l="Hives"; s="2 Collected"; d=$false }
)
for ($i = 0; $i -lt $pickupsS.Count; $i++) {
    $px = $winX + 38 + $i * 124; $py = $winY + 188
    $gs.DrawImage($(if ($pickupsS[$i].d) { $frDoneS } else { $frIncS }), (New-Object System.Drawing.Rectangle($px, $py, 72, 72)))
    $sp = Load-Bmp (Join-Path $Sprites $pickupsS[$i].p)
    $gs.DrawImage($sp, (New-Object System.Drawing.Rectangle(($px + 12), ($py + 12), 48, 48)))
    $sp.Dispose()
    $gs.DrawString($pickupsS[$i].l, $fLbl, $whiteB, ($px + 36), ($py + 76), $sfCenter)
    $gs.DrawString($pickupsS[$i].s, $fLbl, $(if ($pickupsS[$i].d) { $yelBrush } else { $grayB }), ($px + 36), ($py + 92), $sfCenter)
}

# Section 2: Biomes, Monsters & Advancements Preview Row (9 tiles)
Draw-ShadowText $gs "Biomes (47), Monsters (33), Animals (19), Cats (11) & Foods (39)" $fTab $yelBrush ($winX + 32) ($winY + 326) 2
$gridS = @(
    @{ p="biomes\plains.png"; l="Plains"; d=$true },
    @{ p="biomes\crimson_forest.png"; l="Crimson"; d=$true },
    @{ p="biomes\warped_forest.png"; l="Warped"; d=$true },
    @{ p="biomes\soul_sand_valley.png"; l="Soul Sand"; d=$true },
    @{ p="biomes\basalt_deltas.png"; l="Basalt"; d=$true },
    @{ p="biomes\deep_frozen_ocean.png"; l="DF Ocean"; d=$false },
    @{ p="mobs\ender_dragon.png"; l="Dragon"; d=$true },
    @{ p="mobs\wither.png"; l="Wither"; d=$true },
    @{ p="mobs\elder_guardian.png"; l="Guardian"; d=$false },
    @{ p="mobs\ravager.png"; l="Ravager"; d=$false },
    @{ p="mobs\creeper.png"; l="Creeper"; d=$true },
    @{ p="mobs\shulker.png"; l="Shulker"; d=$true },
    @{ p="animals\bee.png"; l="Bee"; d=$true },
    @{ p="animals\fox.png"; l="Fox"; d=$true },
    @{ p="animals\strider.png"; l="Strider"; d=$true },
    @{ p="cats\calico.png"; l="Calico"; d=$true },
    @{ p="items\enchanting_table.png"; l="Enchanter"; d=$true },
    @{ p="items\shulker_box.png"; l="Shulkers"; d=$true }
)
for ($i = 0; $i -lt $gridS.Count; $i++) {
    $col = $i % 9; $row = [Math]::Floor($i / 9)
    $gx = $winX + 36 + $col * 96; $gy = $winY + 358 + $row * 108
    $gs.DrawImage($(if ($gridS[$i].d) { $frDoneS } else { $frIncS }), (New-Object System.Drawing.Rectangle($gx, $gy, 68, 68)))
    $sp = Load-Bmp (Join-Path $Sprites $gridS[$i].p)
    $gs.DrawImage($sp, (New-Object System.Drawing.Rectangle(($gx + 10), ($gy + 10), 48, 48)))
    $sp.Dispose()
    $gs.DrawString($gridS[$i].l, $fLbl, $whiteB, ($gx + 34), ($gy + 72), $sfCenter)
}
$frDoneS.Dispose(); $frIncS.Dispose()

# Footer disclaimer inside window
$gs.DrawString("Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.", $fSmall, $darkText, ($winX + $winW / 2), ($winY + $winH - 22), $sfCenter)

$sc.Save((Join-Path $StoreDir "screenshot_1024x768.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$gs.Dispose(); $sc.Dispose()
$guiBg.Dispose(); $tabInact.Dispose(); $darkText.Dispose(); $hudBg.Dispose()
$fTab.Dispose(); $fHdr.Dispose(); $fIgt.Dispose(); $fLbl.Dispose(); $blackPen.Dispose()
$fTitle.Dispose(); $fSub.Dispose(); $fTag.Dispose(); $fSmall.Dispose()
$yelBrush.Dispose(); $aquaB.Dispose(); $greenB.Dispose(); $grayB.Dispose()
$pillBg.Dispose(); $pillPen.Dispose(); $sfCenter.Dispose(); $pfc.Dispose()

Write-Host "Generated 100% copyright-clean Twitch Console store images in $StoreDir" -ForegroundColor Green
Get-ChildItem $StoreDir | ForEach-Object { Write-Host ("  " + $_.Name + " (" + [math]::Round($_.Length/1KB,1) + " KB)") }
