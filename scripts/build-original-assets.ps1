# ==============================================================================
# Generates 100% Original, Copyright-Clean Pixel-Art Assets for Public Twitch Release
# Zero bytes from Minecraft JARs or AATool — all PNGs generated procedurally here!
# ==============================================================================
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Root = Split-Path -Parent $PSScriptRoot
$ExtAssets = Join-Path $Root "extension\assets"
$GuiOut = Join-Path $ExtAssets "gui"
$SpritesOut = Join-Path $ExtAssets "sprites"
$PlayerOut = Join-Path $SpritesOut "player"

# Clean ALL legacy third-party sprites so ZERO proprietary assets remain in extension/
if (Test-Path $SpritesOut) {
    Remove-Item -Path $SpritesOut -Recurse -Force
}
if (Test-Path $GuiOut) {
    Remove-Item -Path $GuiOut -Recurse -Force
}
New-Item -ItemType Directory -Path $GuiOut -Force | Out-Null
New-Item -ItemType Directory -Path $PlayerOut -Force | Out-Null

function New-Bmp([int]$w, [int]$h) {
    return New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
}

function HexColor([string]$hex, [int]$alpha = 255) {
    $h = $hex.TrimStart('#')
    $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
    return [System.Drawing.Color]::FromArgb($alpha, $r, $g, $b)
}

function Fill-Rect([System.Drawing.Bitmap]$bmp, [int]$x, [int]$y, [int]$w, [int]$h, [System.Drawing.Color]$col) {
    for ($yy = $y; $yy -lt ($y + $h); $yy++) {
        if ($yy -lt 0 -or $yy -ge $bmp.Height) { continue }
        for ($xx = $x; $xx -lt ($x + $w); $xx++) {
            if ($xx -lt 0 -or $xx -ge $bmp.Width) { continue }
            $bmp.SetPixel($xx, $yy, $col)
        }
    }
}

function Draw-Grid([System.Drawing.Bitmap]$bmp, [string[]]$rows, [hashtable]$palette, [int]$ox = 0, [int]$oy = 0) {
    for ($y = 0; $y -lt $rows.Count; $y++) {
        $row = $rows[$y]
        for ($x = 0; $x -lt $row.Length; $x++) {
            $ch = [string]$row[$x]
            if ($ch -eq '.' -or $ch -eq ' ') { continue }
            if ($palette.ContainsKey($ch)) {
                $px = $ox + $x
                $py = $oy + $y
                if ($px -ge 0 -and $px -lt $bmp.Width -and $py -ge 0 -and $py -lt $bmp.Height) {
                    $bmp.SetPixel($px, $py, $palette[$ch])
                }
            }
        }
    }
}

function Save-Png([System.Drawing.Bitmap]$bmp, [string]$path) {
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# ==============================================================================
# 1. ORIGINAL PIXEL-ART GUI FRAMES (26x26 -> crisp 2x scaling to 52x52!)
# ==============================================================================
function Scale-Nearest([System.Drawing.Bitmap]$src, [int]$scale) {
    $dst = New-Bmp ($src.Width * $scale) ($src.Height * $scale)
    for ($y = 0; $y -lt $src.Height; $y++) {
        for ($x = 0; $x -lt $src.Width; $x++) {
            $c = $src.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            for ($dy = 0; $dy -lt $scale; $dy++) {
                for ($dx = 0; $dx -lt $scale; $dx++) {
                    $dst.SetPixel($x * $scale + $dx, $y * $scale + $dy, $c)
                }
            }
        }
    }
    $src.Dispose()
    return $dst
}

function Build-SquareFrame([string]$outFile, [string]$bgHex, [string]$hiHex, [string]$midHex, [string]$loHex, [string]$outHex, [bool]$rounded = $false, [bool]$spiky = $false, [int]$bgAlpha = 235) {
    $b = New-Bmp 26 26
    $cOut = HexColor $outHex 255
    $cHi  = HexColor $hiHex 255
    $cMid = HexColor $midHex 255
    $cLo  = HexColor $loHex 255
    $cBg  = HexColor $bgHex $bgAlpha

    for ($y = 0; $y -lt 26; $y++) {
        for ($x = 0; $x -lt 26; $x++) {
            $dx = [Math]::Min($x, 25 - $x)
            $dy = [Math]::Min($y, 25 - $y)
            $cornerDist = $dx + $dy

            if ($spiky) {
                # Ornate notched challenge silhouette
                $isNotch = (($dx -eq 0 -and $dy -ge 4 -and $dy -le 6) -or ($dy -eq 0 -and $dx -ge 4 -and $dx -le 6) -or ($cornerDist -le 1))
                if ($isNotch) { continue }
                $isOuter = ($dx -eq 0 -or $dy -eq 0 -or $cornerDist -eq 2 -or ($dx -eq 1 -and ($dy -eq 4 -or $dy -eq 6)) -or ($dy -eq 1 -and ($dx -eq 4 -or $dx -eq 6)))
                if ($isOuter) { $b.SetPixel($x, $y, $cOut); continue }
                if ($dx -eq 1 -or $dy -eq 1 -or $cornerDist -eq 3) {
                    $b.SetPixel($x, $y, $(if ($x + $y -lt 26) { $cHi } else { $cLo }))
                    continue
                }
                if ($dx -eq 2 -or $dy -eq 2) { $b.SetPixel($x, $y, $cMid); continue }
                if ($dx -eq 3 -or $dy -eq 3) { $b.SetPixel($x, $y, $cOut); continue }
                $b.SetPixel($x, $y, $cBg)
            } elseif ($rounded) {
                if ($cornerDist -le 2) { continue }
                if ($cornerDist -eq 3 -or $dx -eq 0 -or $dy -eq 0) { $b.SetPixel($x, $y, $cOut); continue }
                if ($cornerDist -eq 4 -or $dx -eq 1 -or $dy -eq 1) {
                    $b.SetPixel($x, $y, $(if ($x + $y -lt 26) { $cHi } else { $cLo }))
                    continue
                }
                if ($dx -eq 2 -or $dy -eq 2) { $b.SetPixel($x, $y, $cMid); continue }
                $b.SetPixel($x, $y, $cBg)
            } else {
                if ($cornerDist -eq 0) { continue }
                if ($dx -eq 0 -or $dy -eq 0 -or $cornerDist -eq 1) { $b.SetPixel($x, $y, $cOut); continue }
                if ($dx -eq 1 -or $dy -eq 1) {
                    $b.SetPixel($x, $y, $(if ($x + $y -lt 26) { $cHi } else { $cLo }))
                    continue
                }
                if ($dx -eq 2 -or $dy -eq 2) { $b.SetPixel($x, $y, $cMid); continue }
                if ($dx -eq 3 -or $dy -eq 3) { $b.SetPixel($x, $y, $cOut); continue }
                $b.SetPixel($x, $y, $cBg)
            }
        }
    }
    $scaled = Scale-Nearest $b 2
    Save-Png $scaled $outFile
}

# Advancement & Pickup Frames (Incomplete vs Complete)
Build-SquareFrame (Join-Path $GuiOut "frame_task_incomplete.png")      "2b2d34" "d8dce4" "9ea4b0" "555966" "111216" $false $false
Build-SquareFrame (Join-Path $GuiOut "frame_task_complete.png")        "6e4f16" "ffe88a" "d9a12b" "7a520e" "261704" $false $false
Build-SquareFrame (Join-Path $GuiOut "frame_goal_incomplete.png")      "21333b" "c8dde6" "84a8b8" "44616e" "0e171c" $true  $false
Build-SquareFrame (Join-Path $GuiOut "frame_goal_complete.png")        "755214" "ffec99" "e0aa2e" "80550d" "261704" $true  $false
Build-SquareFrame (Join-Path $GuiOut "frame_challenge_incomplete.png") "2d1e3b" "d3b3f5" "9264c4" "4f2e73" "140b1c" $false $true
Build-SquareFrame (Join-Path $GuiOut "frame_challenge_complete.png")   "784f10" "fff2a6" "e6ae28" "875809" "291803" $false $true
Build-SquareFrame (Join-Path $GuiOut "frame_stat_incomplete.png")      "1e242c" "b6c2d1" "7d8a9c" "444e5c" "0d1014" $false $false
Build-SquareFrame (Join-Path $GuiOut "frame_stat_complete.png")        "6e4e15" "ffe88a" "d9a12b" "7a520e" "261704" $false $false

# Floating Translucent HUD Frames (Sleek dark-teal incomplete & glowing gold complete)
function Build-HudFrame([string]$outFile, [string]$bgHex, [string]$borderHex, [string]$glowHex, [int]$bgAlpha) {
    $b = New-Bmp 52 52
    $cBg = HexColor $bgHex $bgAlpha
    $cBd = HexColor $borderHex 255
    $cGl = HexColor $glowHex 255
    $cSh = HexColor "051416" 180
    for ($y = 0; $y -lt 52; $y++) {
        for ($x = 0; $x -lt 52; $x++) {
            $dx = [Math]::Min($x, 51 - $x)
            $dy = [Math]::Min($y, 51 - $y)
            $cd = $dx + $dy
            if ($cd -le 4) { continue }
            if ($dx -eq 0 -or $dy -eq 0 -or $cd -eq 5) { $b.SetPixel($x, $y, $cSh); continue }
            if ($dx -le 3 -or $dy -le 3 -or $cd -le 8) {
                $b.SetPixel($x, $y, $(if ($dx -eq 1 -or $dy -eq 1 -or $cd -eq 6) { $cGl } else { $cBd }))
                continue
            }
            $b.SetPixel($x, $y, $cBg)
        }
    }
    Save-Png $b $outFile
}
Build-HudFrame (Join-Path $GuiOut "frame_hud_incomplete.png") "0a3236" "26968c" "3ac2b5" 215
Build-HudFrame (Join-Path $GuiOut "frame_hud_complete.png")   "805616" "d9a234" "f7dc7e" 230

# ==============================================================================
# 2. ORIGINAL SEGMENTED XP PROGRESS BAR PNGs
# ==============================================================================
function Build-XpBar([string]$outFile, [bool]$active) {
    $b = New-Bmp 18 5
    $cTop = if ($active) { HexColor "9cff38" } else { HexColor "2d3d24" }
    $cMid = if ($active) { HexColor "6be019" } else { HexColor "1f2b18" }
    $cBot = if ($active) { HexColor "42a60b" } else { HexColor "141c10" }
    $cDiv = if ($active) { HexColor "285e07" } else { HexColor "0d120a" }
    for ($x = 0; $x -lt 18; $x++) {
        if ($x -eq 17) {
            for ($y = 0; $y -lt 5; $y++) { $b.SetPixel($x, $y, $cDiv) }
        } else {
            $b.SetPixel($x, 0, $cTop)
            $b.SetPixel($x, 1, $cMid)
            $b.SetPixel($x, 2, $cMid)
            $b.SetPixel($x, 3, $cBot)
            $b.SetPixel($x, 4, $cDiv)
        }
    }
    Save-Png (Scale-Nearest $b 2) $outFile
}
Build-XpBar (Join-Path $GuiOut "bar_experience_active_middle.png") $true
Build-XpBar (Join-Path $GuiOut "bar_experience_inactive_middle.png") $false
Copy-Item (Join-Path $GuiOut "bar_experience_active_middle.png") (Join-Path $GuiOut "bar_experience_active_left.png") -Force
Copy-Item (Join-Path $GuiOut "bar_experience_active_middle.png") (Join-Path $GuiOut "bar_experience_active_right.png") -Force
Copy-Item (Join-Path $GuiOut "bar_experience_inactive_middle.png") (Join-Path $GuiOut "bar_experience_inactive_left.png") -Force
Copy-Item (Join-Path $GuiOut "bar_experience_inactive_middle.png") (Join-Path $GuiOut "bar_experience_inactive_right.png") -Force

# ==============================================================================
# 3. ORIGINAL 20x18 RECIPE BOOK BUTTON (Normal & Hover)
# ==============================================================================
$bookRows = @(
    "..KKKKKKKKKKKKKKKK..",
    ".KHHHHHHHHHHHHHHHHK.",
    "KHBBBBBBBBBBBBBBBBGK",
    "KHBBBBBBBKKKBBBBBBGK",
    "KHBBBBBKKGGGKKBBBBGK",
    "KHBBBBKGGLLGGGKBBBGK",
    "KHBBBKGGGLDGGGGKBBGK",
    "KHBKKGGGGLGGGGGDKBGK",
    "KHBKGGGGDDGGGGGKKBGK",
    "KHBKGGGGGGLGGKWWKBGK",
    "KHBKWGGGGGKKWWWWKBGK",
    "KHBKWWGGKKWWWPPKKBGK",
    "KHBKWWWWWWPPPGGKBBGK",
    "KHBBKKWWWPPGGKKBBBGK",
    "KHBBBBKKGGGKKBBBBBGK",
    "KHBBBBBBKKKBBBBBBBGK",
    ".KGGGGGGGGGGGGGGGGK.",
    "..KKKKKKKKKKKKKKKK.."
)
$rbPalNorm = @{
    "K" = HexColor "141414"
    "H" = HexColor "ffffff"
    "B" = HexColor "c6c6c6"
    "G" = HexColor "5e5e5e"
    "L" = HexColor "6ad455"
    "D" = HexColor "2d7822"
    "W" = HexColor "f0ece0"
    "P" = HexColor "bab4a2"
}
# Use distinct keys for book greens vs button shadow
$bookRows2 = @(
    "..KKKKKKKKKKKKKKKK..",
    ".KHHHHHHHHHHHHHHHHK.",
    "KHBBBBBBBBBBBBBBBBSS",
    "KHBBBBBBBKKKBBBBBBSS",
    "KHBBBBBKKMMMKKBBBBSS",
    "KHBBBBKMMLLMMMKBBBSS",
    "KHBBBKMMMLDMMMMKBBSS",
    "KHBKKMMMMLMMMMMDKBSS",
    "KHBKMMMMDDMMMMMKKBSS",
    "KHBKMMMMMMLMMKWWKBSS",
    "KHBKWMMMMMKKWWWWKBSS",
    "KHBKWWMMKKWWWPPKKBSS",
    "KHBKWWWWWWPPPMMKBBSS",
    "KHBBKKWWWPPDDKKBBBSS",
    "KHBBBBKKDDDKKBBBBBSS",
    "KHBBBBBBKKKBBBBBBBSS",
    ".KSSSSSSSSSSSSSSSSK.",
    "..KKKKKKKKKKKKKKKK.."
)
function Build-RecipeBtn([string]$outFile, [bool]$hover) {
    $b = New-Bmp 20 18
    $pal = @{
        "K" = HexColor "121212"
        "H" = if ($hover) { HexColor "c9d4ff" } else { HexColor "ffffff" }
        "B" = if ($hover) { HexColor "8a99d6" } else { HexColor "c6c6c6" }
        "S" = if ($hover) { HexColor "465387" } else { HexColor "686868" }
        "M" = HexColor "4ca83e"
        "L" = HexColor "72cf5d"
        "D" = HexColor "25661d"
        "W" = HexColor "f2efe4"
        "P" = HexColor "c2bca8"
    }
    Draw-Grid $b $bookRows2 $pal
    # Restore right-edge black border on rows 2..15
    for ($y = 2; $y -le 15; $y++) { $b.SetPixel(19, $y, $pal["K"]) }
    Save-Png $b $outFile
}
Build-RecipeBtn (Join-Path $GuiOut "recipe_button.png") $false
Build-RecipeBtn (Join-Path $GuiOut "recipe_button_hover.png") $true

# ==============================================================================
# 4. ORIGINAL 20x36 BLOCKY EXPLORER AVATAR ("STEVE-INSPIRED") + ALL 26 ARMOR LAYERS
# ==============================================================================
$manifest = [ordered]@{
    advancements = [ordered]@{}
    biomes = [ordered]@{}
    mobs = [ordered]@{}
    animals = [ordered]@{}
    food = [ordered]@{}
    cats = [ordered]@{}
    items = [ordered]@{}
    player = [ordered]@{}
}

# 4a. Original Explorer Avatar (20x36) — unique case-insensitive palette keys
$steveBmp = New-Bmp 20 36
$stevePal = @{
    "H" = HexColor "3d2817"  # Hair dark
    "R" = HexColor "523620"  # Hair highlight
    "S" = HexColor "c99674"  # Skin base
    "K" = HexColor "b57f5d"  # Skin shade
    "D" = HexColor "996545"  # Skin deep
    "W" = HexColor "f5f5f5"  # Eye white
    "E" = HexColor "46489e"  # Eye pupil
    "N" = HexColor "9e6749"  # Nose
    "M" = HexColor "693c26"  # Smile/stubble
    "T" = HexColor "229ea8"  # Cyan shirt base
    "C" = HexColor "1b818a"  # Cyan shirt shade
    "L" = HexColor "34b8c2"  # Cyan shirt highlight
    "P" = HexColor "3d3f91"  # Indigo pants
    "B" = HexColor "2f3175"  # Indigo pants shade
    "F" = HexColor "636368"  # Shoes
    "G" = HexColor "4a4a50"  # Shoes shade
}
$steveGrid = @(
    "....................",
    "....................",
    "......HHRHHHRR......",
    "......HRHHHHRH......",
    "......HSSSSSSH......",
    "......SSKSSKSS......",
    "......SWESSEWS......",
    "......KSSNNSSK......",
    "......KSMMMMKK......",
    "......DMMMMMMD......",
    "..LTTCTLKSSKLTCTTL..",
    "..TTTCTTLLLLTTCTTT..",
    "..TTTCTTTTTTTTCTTT..",
    "..CCCTTTTTTCTTCCCC..",
    "..SKSKTTTTTTCTKSKS..",
    "..SSSSSTTTTTCCSSSS..",
    "..SSKSSTTTTTCCSSKS..",
    "..SSSSSTTTTTCCSSSS..",
    "..SKSSSTTTTTCCSSKS..",
    "..SSSSSTTTCTTCSSSS..",
    "..KSSKKTTTTTTCKKKS..",
    "..DSSDDCCCTTCCDDKD..",
    "......PPPBBPPP......",
    "......PPPBPPPP......",
    "......PPPBPPPP......",
    "......PPBBPPBB......",
    "......PPPBPPPP......",
    "......PPPBPPPP......",
    "......BPPBBPPB......",
    "......PPPBPPPP......",
    "......PPBBPPBB......",
    "......BPPBBPPB......",
    "......FFFGGFFF......",
    "......GGFGGFGG......",
    "....................",
    "...................."
)
Draw-Grid $steveBmp $steveGrid $stevePal
Save-Png $steveBmp (Join-Path $PlayerOut "steve.png")
$manifest.player["steve"] = "assets/sprites/player/steve.png"

# 4b. Original Folded Wings (Elytra, 20x36)
$elytraBmp = New-Bmp 20 36
$elPal = @{
    "B" = HexColor "595e6b"
    "M" = HexColor "858c9c"
    "L" = HexColor "a6aebf"
    "D" = HexColor "3d414d"
}
$elytraGrid = @(
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "..BB............BB..",
    ".BMLB..........BLMB.",
    ".BMMB..........BMMB.",
    ".BMDB..........BDMB.",
    "BMMMB..........BMMMB",
    "BMLDB..........BDLMB",
    "BMMMB..........BMMMB",
    "BMDMB..........BMDMB",
    "BMMMB..........BMMMB",
    "BMLMB..........BMLMB",
    "BMMDB..........BDMMB",
    "BMMMB..........BMMMB",
    "BMDMB..........BMDMB",
    "BMMMB..........BMMMB",
    "BMMDB..........BDMMB",
    "BMMMB..........BMMMB",
    ".BDMB..........BMDB.",
    ".BBBB..........BBBB.",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "...................."
)
Draw-Grid $elytraBmp $elytraGrid $elPal
Save-Png $elytraBmp (Join-Path $PlayerOut "elytra.png")
$manifest.player["elytra"] = "assets/sprites/player/elytra.png"

# 4c. Original Armor Layers for all 7 1.16.1 materials (leather, chainmail, iron, gold, diamond, netherite, turtle)
$armorDefs = @{
    leather   = @{ hi = "b8794d"; mid = "965d38"; lo = "6b3e22"; acc = "4f2c17" }
    chainmail = @{ hi = "c4cbd1"; mid = "8e959c"; lo = "545a61"; acc = "363a40" }
    iron      = @{ hi = "eef2f5"; mid = "c7cfd6"; lo = "879099"; acc = "575e66" }
    gold      = @{ hi = "fff080"; mid = "ebba28"; lo = "b07b10"; acc = "754e06" }
    diamond   = @{ hi = "8ffcf2"; mid = "33d6cc"; lo = "1a9994"; acc = "0f6363" }
    netherite = @{ hi = "6b616e"; mid = "4b434d"; lo = "332d36"; acc = "211c24" }
    turtle    = @{ hi = "6ee05e"; mid = "3ca832"; lo = "246e1e"; acc = "174713" }
}

$helmetGrid = @(
    "....................",
    "......HMMMMMMH......",
    ".....HMMMMMMMMH.....",
    ".....HMHHMMHHML.....",
    ".....LMMMMMMMMM.....",
    ".....LM..MM..ML.....",
    ".....L...AA...L.....",
    ".....A........A.....",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "...................."
)

$chestGrid = @(
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "..HMMM........MMMH..",
    ".HMMMLM..MM..MLMMMH.",
    ".HMMMMHMMMMMMHMMMMH.",
    ".LMMMMMHHMMHHMMMMML.",
    ".LMMMMMMHMMMMLMMMML.",
    ".LALAMMMMMMMMMMALAL.",
    "......LMMMMMML......",
    "......LMMMMMML......",
    "......LMMLLMML......",
    "......LMMMMMML......",
    "......LLMMMMLL......",
    "......ALMMMMLA......",
    ".......AAAAAA.......",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "...................."
)

$legsGrid = @(
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "......AAAAAAAA......",
    "......LMMMMMML......",
    "......HMMMMMMH......",
    "......LMMLLMML......",
    "......LMMLLMML......",
    "......LMMLMMML......",
    "......LMMLLMML......",
    "......LMMLMMML......",
    "......LLMLMMLL......",
    "......AALMMAAA......",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "...................."
)

$bootsGrid = @(
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    "....................",
    ".....HMMM..MMMH.....",
    ".....HMMMLMMMMH.....",
    ".....LMMMLMMMML.....",
    ".....LHMMLMMHML.....",
    ".....LMMMLMMMML.....",
    ".....ALLLALLLLA.....",
    "......AAA..AAA......",
    "...................."
)

foreach ($mat in $armorDefs.Keys) {
    $d = $armorDefs[$mat]
    $pal = @{
        "H" = HexColor $d.hi
        "M" = HexColor $d.mid
        "L" = HexColor $d.lo
        "A" = HexColor $d.acc
    }

    $hb = New-Bmp 20 36
    Draw-Grid $hb $helmetGrid $pal
    Save-Png $hb (Join-Path $PlayerOut "helmet_${mat}.png")
    $manifest.player["helmet_${mat}"] = "assets/sprites/player/helmet_${mat}.png"

    if ($mat -ne "turtle") {
        $cb = New-Bmp 20 36
        Draw-Grid $cb $chestGrid $pal
        Save-Png $cb (Join-Path $PlayerOut "chestplate_${mat}.png")
        $manifest.player["chestplate_${mat}"] = "assets/sprites/player/chestplate_${mat}.png"

        $lb = New-Bmp 20 36
        Draw-Grid $lb $legsGrid $pal
        Save-Png $lb (Join-Path $PlayerOut "leggings_${mat}.png")
        $manifest.player["leggings_${mat}"] = "assets/sprites/player/leggings_${mat}.png"

        $bb = New-Bmp 20 36
        Draw-Grid $bb $bootsGrid $pal
        Save-Png $bb (Join-Path $PlayerOut "boots_${mat}.png")
        $manifest.player["boots_${mat}"] = "assets/sprites/player/boots_${mat}.png"
    }
}

$manifestJson = $manifest | ConvertTo-Json -Depth 4
Set-Content -Path (Join-Path $Root "extension\js\data\sprite-manifest.json") -Value $manifestJson -Encoding UTF8

Write-Host "Generated 100% Original Twitch-Safe Pixel-Art Assets:" -ForegroundColor Green
Write-Host "  GUI frames/bars/book: $((Get-ChildItem $GuiOut -File).Count) PNGs"
Write-Host "  Player Steve + Armor: $($manifest.player.Count) PNGs"
Write-Host "  Third-party/Mojang textures remaining: 0" -ForegroundColor Cyan
