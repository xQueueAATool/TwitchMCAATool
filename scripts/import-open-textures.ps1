param(
    [string]$PpZip = (Join-Path $env:TEMP "pixel_perfection_legacy.zip"),
    [string]$PpUrl = "https://cdn.modrinth.com/data/6w3F4SEu/versions/YxHsJGh7/Pixel%20Perfection%20Legacy%2026.4-104.0.zip",
    [string]$FtZip = (Join-Path $env:TEMP "fresh_textures.zip"),
    [string]$FtUrl = "https://cdn.modrinth.com/data/p6DhaYT0/versions/sowuwNhS/Fresh%20Textures%20v2.0.3.zip",
    [string]$VpZip = (Join-Path $env:TEMP "vanilla_plus.zip"),
    [string]$VpUrl = "https://cdn.modrinth.com/data/iOf04ekT/versions/VjxQjPIX/Vanilla%2B%C2%A77%20%5B26.1%20-%204.6%5D.zip",
    [string]$McJarForDedup = "C:\Users\pasca\Desktop\MultiMC\libraries\com\mojang\minecraft\1.16.1\minecraft-1.16.1-client.jar"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
Add-Type -AssemblyName System.Drawing, System.IO.Compression, System.IO.Compression.FileSystem

$Root = Split-Path -Parent $PSScriptRoot
$ExtDir = Join-Path $Root "extension"
$GuiOut = Join-Path $ExtDir "assets\gui"
$SpritesOut = Join-Path $ExtDir "assets\sprites"
$CatalogPath = Join-Path $Root "shared\aa-1.16.1-data.json"

# 1. Start from 100% original vanilla-palette GUI frames, XP bar, Recipe Book button, and Steve + 26 Armor/Elytra layers
& (Join-Path $PSScriptRoot "build-original-assets.ps1")

# 2. Ensure open-licensed packs are cached in %TEMP%
if (-not (Test-Path $PpZip)) {
    Write-Host "Downloading Pixel Perfection Legacy (CC-BY-4.0 / CC-BY-SA-4.0)..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $PpUrl -OutFile $PpZip -UseBasicParsing -Headers @{ "User-Agent" = "mc-aa-116-ext/1.0" }
}
if (-not (Test-Path $FtZip)) {
    Write-Host "Downloading Fresh Textures v2.0.3 (CC-BY-SA-4.0)..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $FtUrl -OutFile $FtZip -UseBasicParsing -Headers @{ "User-Agent" = "mc-aa-116-ext/1.0" }
}
if (-not (Test-Path $VpZip)) {
    Write-Host "Downloading Vanilla-Plus v4.6 (CC-BY-SA-4.0)..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $VpUrl -OutFile $VpZip -UseBasicParsing -Headers @{ "User-Agent" = "mc-aa-116-ext/1.0" }
}

# Build SHA-256 exclusion table + exact 1.16.1 survival item ID allowlist from local Minecraft JAR (filenames ONLY, zero assets copied!)
$mcHashes = @{}
$valid116Items = New-Object System.Collections.Generic.HashSet[string]
if (Test-Path $McJarForDedup) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $mcZ = [System.IO.Compression.ZipFile]::OpenRead($McJarForDedup)
    try {
        foreach ($e in $mcZ.Entries) {
            if ($e.FullName -like "assets/minecraft/textures/*.png") {
                $s = $e.Open(); $mcHashes[$e.FullName] = [BitConverter]::ToString($sha.ComputeHash($s)); $s.Dispose()
            } elseif ($e.FullName -match '^assets/minecraft/models/item/[^/]+\.json$') {
                $id = [System.IO.Path]::GetFileNameWithoutExtension($e.Name)
                if ($id -notmatch '_spawn_egg$|^(template_banner|barrier|structure_void|structure_block|jigsaw|debug_stick|knowledge_book|command_block|repeating_command_block|chain_command_block|command_block_minecart)$') {
                    [void]$valid116Items.Add($id)
                }
            }
        }
    } finally { $mcZ.Dispose(); $sha.Dispose() }
    foreach ($sp in @("ominous_banner","nether_portal","salmon_stats")) { [void]$valid116Items.Add($sp) }
}

$itemsDir = Join-Path $SpritesOut "items"
$catsDir = Join-Path $SpritesOut "cats"
$mobsDir = Join-Path $SpritesOut "mobs"
$animalsDir = Join-Path $SpritesOut "animals"
$biomesDir = Join-Path $SpritesOut "biomes"
foreach ($d in @($itemsDir, $catsDir, $mobsDir, $animalsDir, $biomesDir)) {
    if (Test-Path $d) { Remove-Item -Path (Join-Path $d "*.png") -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $d -Force | Out-Null
}

# 3. C# pixel-art 3D isometric cube + shulker + chest + cat composer
$csCode = @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;

public static class OpenTexBuilder {
    public static string EntrySha256(ZipArchiveEntry e) {
        using (var sha = SHA256.Create())
        using (var s = e.Open()) {
            return BitConverter.ToString(sha.ComputeHash(s));
        }
    }
    public static Bitmap LoadRaw(ZipArchive zip, string path) {
        var e = zip.GetEntry(path);
        if (e == null) return null;
        using (var s = e.Open())
        using (var ms = new MemoryStream()) {
            s.CopyTo(ms);
            ms.Position = 0;
            using (var tmp = new Bitmap(ms)) { return new Bitmap(tmp); }
        }
    }
    public static Bitmap LoadFirstSquare(ZipArchive zip, string path) {
        var raw = LoadRaw(zip, path);
        if (raw == null) return null;
        int side = Math.Min(raw.Width, raw.Height);
        if (raw.Width == raw.Height) return raw;
        var sq = raw.Clone(new Rectangle(0, 0, side, side), PixelFormat.Format32bppArgb);
        raw.Dispose();
        return sq;
    }
    public static Color Tint(Color c, double r, double g, double b) {
        return Color.FromArgb(c.A,
            Math.Min(255, Math.Max(0, (int)Math.Round(c.R * r))),
            Math.Min(255, Math.Max(0, (int)Math.Round(c.G * g))),
            Math.Min(255, Math.Max(0, (int)Math.Round(c.B * b))));
    }
    public static void Blit(Bitmap dst, Bitmap src, int sx, int sy, int w, int h, int dx, int dy, double tr, double tg, double tb) {
        if (dst == null || src == null) return;
        for (int yy = 0; yy < h; yy++) {
            int srcY = sy + yy, dstY = dy + yy;
            if (srcY < 0 || srcY >= src.Height || dstY < 0 || dstY >= dst.Height) continue;
            for (int xx = 0; xx < w; xx++) {
                int srcX = sx + xx, dstX = dx + xx;
                if (srcX < 0 || srcX >= src.Width || dstX < 0 || dstX >= dst.Width) continue;
                var sp = src.GetPixel(srcX, srcY);
                if (sp.A == 0) continue;
                int sr = Math.Min(255, Math.Max(0, (int)Math.Round(sp.R * tr)));
                int sg = Math.Min(255, Math.Max(0, (int)Math.Round(sp.G * tg)));
                int sb = Math.Min(255, Math.Max(0, (int)Math.Round(sp.B * tb)));
                if (sp.A == 255) { dst.SetPixel(dstX, dstY, Color.FromArgb(255, sr, sg, sb)); }
                else {
                    var dp = dst.GetPixel(dstX, dstY);
                    double sa = sp.A / 255.0, da = dp.A / 255.0, oa = sa + da * (1.0 - sa);
                    if (oa > 0) {
                        int orr = Math.Min(255, (int)Math.Round((sr * sa + dp.R * da * (1.0 - sa)) / oa));
                        int og  = Math.Min(255, (int)Math.Round((sg * sa + dp.G * da * (1.0 - sa)) / oa));
                        int ob  = Math.Min(255, (int)Math.Round((sb * sa + dp.B * da * (1.0 - sa)) / oa));
                        dst.SetPixel(dstX, dstY, Color.FromArgb(Math.Min(255, (int)Math.Round(oa * 255.0)), orr, og, ob));
                    }
                }
            }
        }
    }
    public static Bitmap RenderIsoCube(Bitmap top, Bitmap left, Bitmap right,
        double topR, double topG, double topB,
        double sideR, double sideG, double sideB,
        int insetPx) {
        return RenderIsoBox(top, left, right, topR, topG, topB, sideR, sideG, sideB, insetPx, 1.0);
    }
    public static Bitmap RenderIsoBox(Bitmap top, Bitmap left, Bitmap right,
        double topR, double topG, double topB,
        double sideR, double sideG, double sideB,
        int insetPx, double heightFrac) {
        // Authentic Minecraft 30-deg/45-deg orthographic cube on crisp 48x48 canvas!
        const int size = 48;
        const double cx = 24.0, W = 20.0, H = 10.0, fullS = 24.0;
        double S = Math.Max(3.0, Math.Round(fullS * heightFrac));
        double topY = Math.Floor((size - (2.0 * H + S)) * 0.5);
        var dst = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        for (int y = 0; y < size; y++) {
            for (int x = 0; x < size; x++) {
                double dx = (x + 0.5) - cx, dy = (y + 0.5) - topY;
                double u = (dy / H + dx / W) * 0.5, v = (dy / H - dx / W) * 0.5;
                if (u >= 0 && u < 1 && v >= 0 && v < 1 && top != null) {
                    int w = Math.Max(1, top.Width - insetPx * 2), h = Math.Max(1, top.Height - insetPx * 2);
                    var c = top.GetPixel(insetPx + Math.Min(w - 1, (int)(u * w)), insetPx + Math.Min(h - 1, (int)(v * h)));
                    if (c.A > 10) dst.SetPixel(x, y, Tint(c, topR, topG, topB));
                    continue;
                }
                if (x >= (int)(cx - W) && x < (int)cx && left != null) {
                    double lu = ((x + 0.5) - (cx - W)) / W;
                    double yTop = topY + H + lu * H;
                    double lv = ((y + 0.5) - yTop) / S;
                    if (lv >= 0 && lv < 1) {
                        int w = Math.Max(1, left.Width - insetPx * 2);
                        double texV = heightFrac < 0.99 ? (1.0 - heightFrac + lv * heightFrac) : lv;
                        int sy = Math.Min(left.Height - 1, Math.Max(0, (int)(texV * left.Height)));
                        var c = left.GetPixel(insetPx + Math.Min(w - 1, (int)(lu * w)), sy);
                        if (c.A > 10) dst.SetPixel(x, y, Tint(c, sideR * 0.78, sideG * 0.78, sideB * 0.78));
                    }
                    continue;
                }
                if (x >= (int)cx && x < (int)(cx + W) && right != null) {
                    double ru = ((x + 0.5) - cx) / W;
                    double yTop = topY + 2.0 * H - ru * H;
                    double rv = ((y + 0.5) - yTop) / S;
                    if (rv >= 0 && rv < 1) {
                        int w = Math.Max(1, right.Width - insetPx * 2);
                        double texV = heightFrac < 0.99 ? (1.0 - heightFrac + rv * heightFrac) : rv;
                        int sy = Math.Min(right.Height - 1, Math.Max(0, (int)(texV * right.Height)));
                        var c = right.GetPixel(insetPx + Math.Min(w - 1, (int)(ru * w)), sy);
                        if (c.A > 10) dst.SetPixel(x, y, Tint(c, sideR * 0.56, sideG * 0.56, sideB * 0.56));
                    }
                }
            }
        }
        return dst;
    }
    public static Bitmap RenderShieldSprite(Bitmap shieldAtlas) {
        // Crop 12x22 oak+iron face from (1,1) and center with crisp 3D side bevel in 32x32!
        var dst = new Bitmap(32, 32, PixelFormat.Format32bppArgb);
        for (int y = 0; y < 22; y++) {
            for (int x = 0; x < 12; x++) {
                var c = shieldAtlas.GetPixel(1 + x, 1 + y);
                if (c.A == 0) continue;
                dst.SetPixel(11 + x, 5 + y, c);
            }
            var edge = shieldAtlas.GetPixel(1, 1 + y);
            if (edge.A > 0) {
                dst.SetPixel(9, 5 + y, Tint(edge, 0.55, 0.55, 0.55));
                dst.SetPixel(10, 5 + y, Tint(edge, 0.74, 0.74, 0.74));
            }
        }
        return dst;
    }
    public static Bitmap RenderShulkerIso(Bitmap tex) {
        var top = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        var side = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        Blit(top, tex, 16, 0, 16, 16, 0, 0, 1, 1, 1);
        Blit(side, tex, 0, 16, 16, 12, 0, 0, 1, 1, 1);
        Blit(side, tex, 0, 44, 16, 8, 0, 8, 1, 1, 1);
        var iso = RenderIsoCube(top, side, side, 1, 1, 1, 1, 1, 1, 0);
        top.Dispose(); side.Dispose();
        return iso;
    }
    public static Bitmap RenderChestIso(Bitmap tex) {
        var top = new Bitmap(14, 14, PixelFormat.Format32bppArgb);
        var front = new Bitmap(14, 14, PixelFormat.Format32bppArgb);
        var side = new Bitmap(14, 14, PixelFormat.Format32bppArgb);
        Blit(top, tex, 14, 0, 14, 14, 0, 0, 1, 1, 1);
        Blit(front, tex, 14, 14, 14, 5, 0, 0, 1, 1, 1);
        Blit(front, tex, 14, 33, 14, 9, 0, 5, 1, 1, 1);
        Blit(front, tex, 1, 1, 2, 4, 6, 3, 1, 1, 1);
        Blit(side, tex, 0, 14, 14, 5, 0, 0, 1, 1, 1);
        Blit(side, tex, 0, 33, 14, 9, 0, 5, 1, 1, 1);
        var iso = RenderIsoCube(top, front, side, 1, 1, 1, 1, 1, 1, 0);
        top.Dispose(); front.Dispose(); side.Dispose();
        return iso;
    }
    public static Bitmap ComposeTintOverlay(Bitmap baseBmp, Bitmap overlayBmp, double tr, double tg, double tb) {
        var dst = new Bitmap(baseBmp.Width, baseBmp.Height, PixelFormat.Format32bppArgb);
        Blit(dst, baseBmp, 0, 0, baseBmp.Width, baseBmp.Height, 0, 0, tr, tg, tb);
        if (overlayBmp != null) Blit(dst, overlayBmp, 0, 0, overlayBmp.Width, overlayBmp.Height, 0, 0, 1, 1, 1);
        return dst;
    }
    public static Bitmap RenderCatFace(Bitmap catTex) {
        // Crisp, 100% symmetric 5x5 Minecraft cat face (ears + 5x4 head + 3x2 snout) scaled 3x onto 16x16!
        var mini = new Bitmap(5, 5, PixelFormat.Format32bppArgb);
        // Sample symmetric ear colors from ear boxes (2,11)/(1,11) & (8,11)/(7,11), falling back to forehead corners
        Color leftEar = catTex.GetPixel(2, 11);
        if (leftEar.A < 20) leftEar = catTex.GetPixel(1, 11);
        if (leftEar.A < 20) leftEar = catTex.GetPixel(5, 4);
        Color rightEar = catTex.GetPixel(8, 11);
        if (rightEar.A < 20) rightEar = catTex.GetPixel(7, 11);
        if (rightEar.A < 20) rightEar = catTex.GetPixel(9, 4);
        mini.SetPixel(0, 0, leftEar);
        mini.SetPixel(4, 0, rightEar);
        // 5x4 front head face (forehead, upper cheeks, eyes, lower cheeks)
        Blit(mini, catTex, 5, 4, 5, 4, 0, 1, 1, 1, 1);
        // 3x2 snout/muzzle centered at bottom of face
        Blit(mini, catTex, 2, 25, 3, 2, 1, 3, 1, 1, 1);

        var face = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        for (int y = 0; y < 5; y++) {
            for (int x = 0; x < 5; x++) {
                var c = mini.GetPixel(x, y);
                if (c.A == 0) continue;
                int bx = x * 3 + 1;
                int by = y * 3 + 1;
                for (int dy = 0; dy < 3; dy++)
                    for (int dx = 0; dx < 3; dx++)
                        if (bx + dx < 16 && by + dy < 16)
                            face.SetPixel(bx + dx, by + dy, c);
            }
        }
        // Subtle darker outer-top pixel on each ear tip so the triangular ear silhouette reads crisply
        face.SetPixel(1, 1, Color.FromArgb(0, 0, 0, 0));
        face.SetPixel(3, 1, Tint(leftEar, 0.78, 0.78, 0.78));
        face.SetPixel(15, 1, Color.FromArgb(0, 0, 0, 0));
        face.SetPixel(13, 1, Tint(rightEar, 0.78, 0.78, 0.78));
        mini.Dispose();
        return face;
    }
    public static double[,] NewZBuf() {
        var z = new double[48, 48];
        for (int y = 0; y < 48; y++)
            for (int x = 0; x < 48; x++)
                z[x, y] = -1e9;
        return z;
    }
    public static void PaintIsoCuboid(Bitmap dst, double[,] zbuf,
        double x0, double x1, double y0, double y1, double z0, double z1,
        Bitmap topTex, Bitmap leftTex, Bitmap rightTex) {
        // Exact orthographic Z-buffered 3D Minecraft model cuboid in 0..16 block coordinates on 48x48 canvas!
        const int size = 48;
        const double cx = 24.0, W = 20.0, H = 10.0, fullS = 24.0, topY = 2.0;
        double nx0 = x0 / 16.0, nx1 = x1 / 16.0;
        double ny0 = y0 / 16.0, ny1 = y1 / 16.0;
        double nz0 = z0 / 16.0, nz1 = z1 / 16.0;
        for (int py = 0; py < size; py++) {
            for (int px = 0; px < size; px++) {
                // 1. Top face (ny = ny1)
                if (topTex != null) {
                    double dx = ((px + 0.5) - cx) / W;
                    double dy = ((py + 0.5) - (topY + (1.0 - ny1) * fullS)) / H;
                    double nx = (dy + dx) * 0.5, nz = (dy - dx) * 0.5;
                    if (nx >= nx0 && nx < nx1 && nz >= nz0 && nz < nz1) {
                        double depth = nx + ny1 + nz + 0.0002;
                        if (depth > zbuf[px, py]) {
                            int tx = Math.Min(topTex.Width - 1, Math.Max(0, (int)(nx * topTex.Width)));
                            int ty = Math.Min(topTex.Height - 1, Math.Max(0, (int)(nz * topTex.Height)));
                            var c = topTex.GetPixel(tx, ty);
                            if (c.A > 10) { zbuf[px, py] = depth; dst.SetPixel(px, py, c); }
                        }
                    }
                }
                // 2. Front-Left face (nz = nz1)
                if (leftTex != null) {
                    double nx = ((px + 0.5) - cx) / W + nz1;
                    if (nx >= nx0 && nx < nx1) {
                        double yTop = topY + (nx + nz1) * H;
                        double ny = 1.0 - ((py + 0.5) - yTop) / fullS;
                        if (ny >= ny0 && ny < ny1) {
                            double depth = nx + ny + nz1;
                            if (depth > zbuf[px, py]) {
                                int tx = Math.Min(leftTex.Width - 1, Math.Max(0, (int)(nx * leftTex.Width)));
                                int ty = Math.Min(leftTex.Height - 1, Math.Max(0, (int)((1.0 - ny) * leftTex.Height)));
                                var c = leftTex.GetPixel(tx, ty);
                                if (c.A > 10) { zbuf[px, py] = depth; dst.SetPixel(px, py, Tint(c, 0.78, 0.78, 0.78)); }
                            }
                        }
                    }
                }
                // 3. Front-Right face (nx = nx1)
                if (rightTex != null) {
                    double nz = nx1 - ((px + 0.5) - cx) / W;
                    if (nz >= nz0 && nz < nz1) {
                        double yTop = topY + (nx1 + nz) * H;
                        double ny = 1.0 - ((py + 0.5) - yTop) / fullS;
                        if (ny >= ny0 && ny < ny1) {
                            double depth = nx1 + ny + nz;
                            if (depth > zbuf[px, py]) {
                                int tx = Math.Min(rightTex.Width - 1, Math.Max(0, (int)((1.0 - nz) * rightTex.Width)));
                                int ty = Math.Min(rightTex.Height - 1, Math.Max(0, (int)((1.0 - ny) * rightTex.Height)));
                                var c = rightTex.GetPixel(tx, ty);
                                if (c.A > 10) { zbuf[px, py] = depth; dst.SetPixel(px, py, Tint(c, 0.56, 0.56, 0.56)); }
                            }
                        }
                    }
                }
            }
        }
    }
    public static Bitmap RenderIsoAnvil(Bitmap bodyTex, Bitmap topTex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 2, 14, 0, 4, 2, 14, bodyTex, bodyTex, bodyTex);
        PaintIsoCuboid(dst, z, 3, 13, 4, 5, 4, 12, bodyTex, bodyTex, bodyTex);
        PaintIsoCuboid(dst, z, 4, 12, 5, 10, 6, 10, bodyTex, bodyTex, bodyTex);
        PaintIsoCuboid(dst, z, 0, 16, 10, 16, 3, 13, topTex, bodyTex, bodyTex);
        return dst;
    }
    public static Bitmap RenderIsoFence(Bitmap tex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 6, 10, 0, 16, 0, 4, tex, tex, tex);
        PaintIsoCuboid(dst, z, 6, 10, 0, 16, 12, 16, tex, tex, tex);
        PaintIsoCuboid(dst, z, 7, 9, 6, 9, 4, 12, tex, tex, tex);
        PaintIsoCuboid(dst, z, 7, 9, 12, 15, 4, 12, tex, tex, tex);
        return dst;
    }
    public static Bitmap RenderIsoFenceGate(Bitmap tex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 6, 10, 5, 16, 0, 2, tex, tex, tex);
        PaintIsoCuboid(dst, z, 6, 10, 5, 16, 14, 16, tex, tex, tex);
        PaintIsoCuboid(dst, z, 6, 10, 6, 15, 6, 10, tex, tex, tex);
        PaintIsoCuboid(dst, z, 7, 9, 6, 9, 2, 14, tex, tex, tex);
        PaintIsoCuboid(dst, z, 7, 9, 12, 15, 2, 14, tex, tex, tex);
        return dst;
    }
    public static Bitmap RenderIsoStairs(Bitmap topTex, Bitmap sideTex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 0, 16, 0, 8, 0, 16, topTex, sideTex, sideTex);
        PaintIsoCuboid(dst, z, 0, 8, 8, 16, 0, 16, topTex, sideTex, sideTex);
        return dst;
    }
    public static Bitmap RenderIsoWall(Bitmap tex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 5, 11, 0, 13, 0, 16, tex, tex, tex);
        PaintIsoCuboid(dst, z, 4, 12, 0, 16, 4, 12, tex, tex, tex);
        return dst;
    }
    public static Bitmap RenderIsoButton(Bitmap tex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 5, 11, 5, 9, 4, 12, tex, tex, tex);
        return dst;
    }
    public static Bitmap RenderEntityHeadIso(Bitmap tex) {
        var top = new Bitmap(8, 8, PixelFormat.Format32bppArgb);
        var front = new Bitmap(8, 8, PixelFormat.Format32bppArgb);
        var side = new Bitmap(8, 8, PixelFormat.Format32bppArgb);
        Blit(top, tex, 8, 0, 8, 8, 0, 0, 1, 1, 1);
        Blit(front, tex, 8, 8, 8, 8, 0, 0, 1, 1, 1);
        Blit(side, tex, 0, 8, 8, 8, 0, 0, 1, 1, 1);
        var iso = RenderIsoCube(top, front, side, 1, 1, 1, 1, 1, 1, 0);
        top.Dispose(); front.Dispose(); side.Dispose();
        return iso;
    }
    public static Bitmap RenderConduitIso(Bitmap tex) {
        var top = new Bitmap(6, 6, PixelFormat.Format32bppArgb);
        var side = new Bitmap(6, 6, PixelFormat.Format32bppArgb);
        Blit(top, tex, 6, 0, 6, 6, 0, 0, 1, 1, 1);
        Blit(side, tex, 6, 6, 6, 6, 0, 0, 1, 1, 1);
        var iso = RenderIsoCube(top, side, side, 1, 1, 1, 1, 1, 1, 0);
        // Glowing turquoise Heart of the Sea center on 48x48 cube
        for (int y = 20; y <= 27; y++)
            for (int x = 20; x <= 27; x++)
                iso.SetPixel(x, y, (x >= 22 && x <= 25 && y >= 22 && y <= 25) ? Color.FromArgb(255, 195, 255, 255) : Color.FromArgb(255, 56, 218, 224));
        top.Dispose(); side.Dispose();
        return iso;
    }
    public static Bitmap TintTridentTeal(Bitmap src) {
        var dst = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb);
        for (int y = 0; y < src.Height; y++) {
            for (int x = 0; x < src.Width; x++) {
                var c = src.GetPixel(x, y);
                if (c.A == 0) continue;
                int spread = Math.Max(c.R, Math.Max(c.G, c.B)) - Math.Min(c.R, Math.Min(c.G, c.B));
                if (spread < 28 && c.R > 120) {
                    // Turn white/silver prongs into iconic vanilla turquoise/sea-green!
                    double lum = (c.R + c.G + c.B) / (3.0 * 255.0);
                    int r = Math.Min(255, (int)Math.Round(lum * 115));
                    int g = Math.Min(255, (int)Math.Round(lum * 245));
                    int b = Math.Min(255, (int)Math.Round(lum * 228));
                    dst.SetPixel(x, y, Color.FromArgb(c.A, r, g, b));
                } else {
                    // Boost teal saturation slightly on handle too
                    dst.SetPixel(x, y, Tint(c, 0.85, 1.12, 1.08));
                }
            }
        }
        return dst;
    }
    public static Bitmap StripGreySmoke(Bitmap src) {
        var dst = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb);
        for (int y = 0; y < src.Height; y++) {
            for (int x = 0; x < src.Width; x++) {
                var c = src.GetPixel(x, y);
                if (c.A == 0) continue;
                int spread = Math.Max(c.R, Math.Max(c.G, c.B)) - Math.Min(c.R, Math.Min(c.G, c.B));
                if (spread < 18 && c.R < 220) continue; // Strip neutral grey smoke artifact
                dst.SetPixel(x, y, c);
            }
        }
        return dst;
    }
    public static Bitmap DrawPixelGrid(string[] rows, System.Collections.Hashtable pal) {
        int h = rows.Length, w = rows[0].Length;
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < rows[y].Length; x++) {
                string ch = rows[y][x].ToString();
                if (ch == "." || ch == " ") continue;
                if (pal.ContainsKey(ch)) bmp.SetPixel(x, y, (Color)pal[ch]);
            }
        }
        return bmp;
    }
    public static Bitmap FitCanvas32(Bitmap src) {
        // Trim transparent margins, then crisp nearest-neighbor scale into 28x28 centered on 32x32!
        int minX = src.Width, minY = src.Height, maxX = -1, maxY = -1;
        for (int y = 0; y < src.Height; y++)
            for (int x = 0; x < src.Width; x++)
                if (src.GetPixel(x, y).A > 10) {
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
        if (maxX < minX) return new Bitmap(32, 32, PixelFormat.Format32bppArgb);
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        double scale = Math.Min(28.0 / cw, 28.0 / ch);
        int dw = Math.Max(1, (int)Math.Round(cw * scale));
        int dh = Math.Max(1, (int)Math.Round(ch * scale));
        int ox = (32 - dw) / 2, oy = (32 - dh) / 2;
        var dst = new Bitmap(32, 32, PixelFormat.Format32bppArgb);
        for (int y = 0; y < dh; y++) {
            int sy = minY + Math.Min(ch - 1, (int)((y + 0.5) / scale));
            for (int x = 0; x < dw; x++) {
                int sx = minX + Math.Min(cw - 1, (int)((x + 0.5) / scale));
                var c = src.GetPixel(sx, sy);
                if (c.A > 10) dst.SetPixel(ox + x, oy + y, c);
            }
        }
        return dst;
    }
    public static Bitmap RenderSimpleFace(Bitmap tex, int sx, int sy, int sw, int sh, Bitmap overlay, int ox, int oy, int ox2, int oy2) {
        var mini = new Bitmap(sw, sh, PixelFormat.Format32bppArgb);
        Blit(mini, tex, sx, sy, sw, sh, 0, 0, 1, 1, 1);
        if (overlay != null) {
            if (ox >= 0) Blit(mini, overlay, ox, oy, sw, sh, 0, 0, 1, 1, 1);
            if (ox2 >= 0) Blit(mini, overlay, ox2, oy2, sw, sh, 0, 0, 1, 1, 1);
        }
        var outBmp = FitCanvas32(mini);
        mini.Dispose();
        return outBmp;
    }
    public static Bitmap RenderPiglinFace(Bitmap tex) {
        var mini = new Bitmap(12, 8, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 8, 8, 10, 8, 1, 0, 1, 1, 1);   // 10x8 piglin head
        Blit(mini, tex, 32, 2, 4, 4, 4, 4, 1, 1, 1);   // snout
        Blit(mini, tex, 52, 7, 1, 5, 0, 2, 1, 1, 1);   // left floppy ear
        Blit(mini, tex, 40, 7, 1, 5, 11, 2, 1, 1, 1);  // right floppy ear
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderIllagerFace(Bitmap tex, bool goldCollar, bool witchHat) {
        int h = witchHat ? 17 : (goldCollar ? 12 : 11);
        int yOff = witchHat ? 6 : 0;
        var mini = new Bitmap(10, h, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 8, 8, 8, 10, 1, yOff, 1, 1, 1);     // 8x10 villager/illager head
        Blit(mini, tex, 26, 2, 2, 4, 4, yOff + 7, 1, 1, 1); // iconic long nose
        if (goldCollar) {
            Color gold = Color.FromArgb(255, 240, 198, 48);
            Color dark = Color.FromArgb(255, 42, 46, 54);
            for (int x = 1; x <= 8; x++) {
                mini.SetPixel(x, 10, dark);
                mini.SetPixel(x, 11, (x == 1 || x == 8 || x == 4 || x == 5) ? gold : dark);
            }
        }
        if (witchHat) {
            Blit(mini, tex, 10, 74, 10, 2, 0, 4, 1, 1, 1); // wide hat brim
            Blit(mini, tex, 7, 83, 7, 4, 2, 0, 1, 1, 1);   // tall pointed hat crown
            // Crisp green/purple witch hat band if brim is dark
            for (int x = 2; x <= 7; x++) mini.SetPixel(x, 3, Color.FromArgb(255, 68, 138, 62));
        }
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderSlimeFace(Bitmap tex) {
        // PP slime is 128x64 (2x vanilla): inner core face at (12,44,12,12), translucent outer at (16,16,16,16)
        int s = Math.Max(1, tex.Width / 64);
        var mini = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        // Bright classic vanilla slime green backdrop + textured inner face!
        for (int y = 0; y < 16; y++)
            for (int x = 0; x < 16; x++) {
                var o = tex.GetPixel(Math.Min(tex.Width - 1, 8 * s + (x * 8 * s) / 16), Math.Min(tex.Height - 1, 8 * s + (y * 8 * s) / 16));
                int r = Math.Min(255, (int)(o.R * 0.65 + 48));
                int g = Math.Min(255, (int)(o.G * 1.15 + 72));
                int b = Math.Min(255, (int)(o.B * 0.45 + 24));
                mini.SetPixel(x, y, Color.FromArgb(255, r, g, b));
            }
        for (int y = 0; y < 12; y++)
            for (int x = 0; x < 12; x++) {
                var c = tex.GetPixel(Math.Min(tex.Width - 1, 6 * s + (x * 6 * s) / 12), Math.Min(tex.Height - 1, 22 * s + (y * 6 * s) / 12));
                if (c.A > 20) mini.SetPixel(2 + x, 2 + y, c);
            }
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderMagmaFace(Bitmap tex) {
        // Compose fiery Magma Cube 8-slice stack directly from magmacube.png (dark crust + glowing lava eyes & crack!)
        int s = Math.Max(1, tex.Width / 64);
        var mini = new Bitmap(8, 8, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 8 * s, 8 * s, 8, 8, 0, 0, 1, 1, 1);
        // Sample dark crust & bright magma core from texture
        for (int y = 0; y < 8; y++) {
            for (int x = 0; x < 8; x++) {
                var c = tex.GetPixel(Math.Min(tex.Width - 1, (8 + x) * s), Math.Min(tex.Height - 1, (8 + y) * s));
                mini.SetPixel(x, y, Tint(c, 0.72, 0.58, 0.52));
            }
        }
        // Iconic glowing orange-yellow magma eyes (row 3) and glowing magma slit (row 5)
        Color yel = Color.FromArgb(255, 255, 232, 66);
        Color org = Color.FromArgb(255, 235, 118, 18);
        Color red = Color.FromArgb(255, 184, 46, 12);
        mini.SetPixel(1, 3, org); mini.SetPixel(2, 3, yel);
        mini.SetPixel(5, 3, yel); mini.SetPixel(6, 3, org);
        for (int x = 1; x <= 6; x++) mini.SetPixel(x, 5, (x >= 2 && x <= 5) ? org : red);
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderShulkerFace(Bitmap tex) {
        var mini = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 16, 16, 16, 6, 0, 0, 1, 1, 1);   // purple top lid
        Blit(mini, tex, 16, 46, 16, 6, 0, 10, 1, 1, 1);  // purple bottom base
        for (int y = 6; y < 10; y++)
            for (int x = 1; x < 15; x++)
                mini.SetPixel(x, y, Color.FromArgb(255, 42, 22, 48)); // dark interior gap
        Blit(mini, tex, 6, 58, 6, 6, 5, 5, 1, 1, 1);     // peeking Shulker head!
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderWitherFace(Bitmap tex) {
        // Iconic 3-headed Wither Boss (large center head + two side heads!)
        var mini = new Bitmap(18, 10, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 38, 6, 6, 6, 0, 2, 0.88, 0.88, 0.88);   // left side head
        Blit(mini, tex, 38, 6, 6, 6, 12, 2, 0.88, 0.88, 0.88);  // right side head
        Blit(mini, tex, 8, 8, 8, 8, 5, 1, 1, 1, 1);             // center main head
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderGuardianFace(Bitmap tex) {
        var mini = new Bitmap(12, 12, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 16, 16, 12, 12, 0, 0, 1, 1, 1);  // Guardian front face with eye socket
        Blit(mini, tex, 9, 1, 2, 2, 5, 5, 1, 1, 1);      // Iconic cyclops eye!
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderDragonFace(Bitmap tex, Bitmap eyes) {
        var mini = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 128, 46, 16, 16, 0, 0, 1, 1, 1);
        if (eyes != null) Blit(mini, eyes, 128, 46, 16, 16, 0, 0, 1, 1, 1);
        Blit(mini, tex, 192, 60, 12, 5, 2, 10, 1, 1, 1); // dragon snout nostrils
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderHoglinFace(Bitmap tex) {
        // PP hoglin/zoglin 128x64: head face at (79,8,16,17) + tusks tucked beside cheeks!
        var mini = new Bitmap(18, 17, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 79, 8, 16, 17, 1, 0, 1, 1, 1);
        Blit(mini, tex, 2, 14, 2, 7, 0, 9, 1, 1, 1);   // left ivory tusk
        Blit(mini, tex, 11, 14, 2, 7, 16, 9, 1, 1, 1); // right ivory tusk
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderPhantomFace(Bitmap tex, Bitmap eyes) {
        var mini = new Bitmap(13, 9, PixelFormat.Format32bppArgb);
        // Dark midnight-blue Phantom body + wings silhouette behind its pale skull face & glowing green eyes!
        Color wingD = Color.FromArgb(255, 42, 58, 96);
        Color wingM = Color.FromArgb(255, 62, 84, 134);
        for (int y = 2; y <= 6; y++)
            for (int x = 0; x < 13; x++)
                mini.SetPixel(x, y, (x < 3 || x > 9) ? wingD : wingM);
        for (int x = 2; x <= 10; x++) mini.SetPixel(x, 1, wingD);
        Blit(mini, tex, 5, 5, 7, 3, 3, 3, 1, 1, 1);
        if (eyes != null) Blit(mini, eyes, 5, 5, 7, 3, 3, 3, 1, 1, 1);
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderRavagerFace(Bitmap tex) {
        // Ravager 128x128: front face (16,16,16,20) + jaw/horns
        var mini = new Bitmap(20, 20, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 16, 16, 16, 20, 2, 0, 1, 1, 1);
        Blit(mini, tex, 76, 58, 2, 9, 0, 2, 1, 1, 1);  // left curved horn
        Blit(mini, tex, 76, 58, 2, 9, 18, 2, 1, 1, 1); // right curved horn
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderSilverfishFace(Bitmap tex) {
        var mini = new Bitmap(10, 8, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 6, 18, 8, 6, 1, 1, 0.85, 0.85, 0.85); // bristles halo
        Blit(mini, tex, 2, 6, 4, 3, 3, 3, 1, 1, 1);           // head front
        mini.SetPixel(3, 4, Color.FromArgb(255, 22, 22, 26));
        mini.SetPixel(6, 4, Color.FromArgb(255, 22, 22, 26));
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderEndermiteFace(Bitmap tex) {
        var mini = new Bitmap(8, 6, PixelFormat.Format32bppArgb);
        Blit(mini, tex, 2, 7, 6, 4, 1, 1, 0.9, 0.9, 0.9);
        Blit(mini, tex, 2, 2, 4, 3, 2, 2, 1, 1, 1);
        mini.SetPixel(3, 3, Color.FromArgb(255, 220, 32, 85)); // glowing magenta-red eye
        mini.SetPixel(4, 3, Color.FromArgb(255, 220, 32, 85));
        var outBmp = FitCanvas32(mini); mini.Dispose(); return outBmp;
    }
    public static Bitmap RenderBannerSprite(Color cloth, Color trim) {
        var dst = new Bitmap(16, 16, PixelFormat.Format32bppArgb);
        Color wood = Color.FromArgb(255, 148, 104, 52);
        Color woodD = Color.FromArgb(255, 98, 66, 30);
        Color border = Color.FromArgb(255, 24, 26, 30);
        for (int x = 3; x <= 12; x++) dst.SetPixel(x, 1, (x == 3 || x == 12) ? woodD : wood);
        for (int y = 2; y <= 12; y++) {
            for (int x = 4; x <= 11; x++) {
                if (x == 4 || x == 11 || y == 12) dst.SetPixel(x, y, border);
                else if (y == 2 || y == 11) dst.SetPixel(x, y, trim);
                else dst.SetPixel(x, y, (x == 5 || x == 10) ? Tint(cloth, 0.86, 0.86, 0.86) : cloth);
            }
        }
        for (int y = 13; y <= 15; y++) { dst.SetPixel(7, y, wood); dst.SetPixel(8, y, woodD); }
        return dst;
    }
    public static Bitmap MakeTintedGrassSide(Bitmap dirtSide, Bitmap grassOverlay, double r, double g, double b) {
        var dst = new Bitmap(dirtSide.Width, dirtSide.Height, PixelFormat.Format32bppArgb);
        Blit(dst, dirtSide, 0, 0, dirtSide.Width, dirtSide.Height, 0, 0, 1, 1, 1);
        if (grassOverlay != null) Blit(dst, grassOverlay, 0, 0, grassOverlay.Width, grassOverlay.Height, 0, 0, r, g, b);
        return dst;
    }
    public static void BlitFeatureOnTop(Bitmap dst, Bitmap feat, int centerX, int bottomY, int targetSize, double tr, double tg, double tb) {
        if (feat == null) return;
        int minX = feat.Width, minY = feat.Height, maxX = -1, maxY = -1;
        for (int y = 0; y < feat.Height; y++)
            for (int x = 0; x < feat.Width; x++)
                if (feat.GetPixel(x, y).A > 20) {
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
        if (maxX < minX) return;
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        double sc = Math.Min((double)targetSize / cw, (double)targetSize / ch);
        int dw = Math.Max(1, (int)Math.Round(cw * sc));
        int dh = Math.Max(1, (int)Math.Round(ch * sc));
        int ox = centerX - dw / 2;
        int oy = Math.Max(1, bottomY - dh);
        for (int y = 0; y < dh; y++) {
            int sy = minY + Math.Min(ch - 1, (int)((y + 0.5) / sc));
            for (int x = 0; x < dw; x++) {
                int sx = minX + Math.Min(cw - 1, (int)((x + 0.5) / sc));
                var c = feat.GetPixel(sx, sy);
                if (c.A <= 20) continue;
                int dx = ox + x, dy = oy + y;
                if (dx < 0 || dx >= dst.Width || dy < 0 || dy >= dst.Height) continue;
                dst.SetPixel(dx, dy, Tint(c, tr, tg, tb));
            }
        }
    }
    public static Bitmap RenderBiomeBlock(Bitmap topTex, Bitmap sideTex, Bitmap baseTex, string style, Bitmap featTex, double featR, double featG, double featB) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        if (style == "hill") {
            Bitmap bTop = baseTex != null ? baseTex : topTex;
            Bitmap bSide = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 7, 0, 16, topTex, sideTex, sideTex);
            PaintIsoCuboid(dst, z, 0, 10, 7, 13, 0, 10, topTex, sideTex, sideTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 24, 22, featR, featG, featB);
        } else if (style == "plateau") {
            Bitmap bSide = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 6, 0, 16, bSide, bSide, bSide);
            PaintIsoCuboid(dst, z, 1, 15, 6, 12, 1, 15, topTex, sideTex, sideTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 24, 22, featR, featG, featB);
        } else if (style == "mountain") {
            Bitmap bSide = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 7, 0, 16, bSide, bSide, bSide);
            PaintIsoCuboid(dst, z, 1, 12, 7, 12, 1, 12, topTex, sideTex, sideTex);
            PaintIsoCuboid(dst, z, 2, 9, 12, 16, 2, 9, topTex, topTex, topTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 21, 20, featR, featG, featB);
        } else if (style == "ocean") {
            Bitmap bed = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 5, 0, 16, bed, bed, bed);
            PaintIsoCuboid(dst, z, 0, 16, 5, 13, 0, 16, topTex, topTex, topTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 24, 22, featR, featG, featB);
        } else if (style == "iceberg") {
            Bitmap ice = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 8, 0, 16, topTex, topTex, topTex);
            PaintIsoCuboid(dst, z, 2, 12, 8, 13, 2, 12, ice, ice, ice);
            PaintIsoCuboid(dst, z, 4, 10, 13, 16, 4, 10, sideTex, sideTex, sideTex);
        } else if (style == "basalt") {
            Bitmap blk = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 6, 0, 16, blk, blk, blk);
            PaintIsoCuboid(dst, z, 1, 7, 6, 16, 1, 7, topTex, sideTex, sideTex);
            PaintIsoCuboid(dst, z, 9, 15, 6, 13, 2, 8, topTex, sideTex, sideTex);
            PaintIsoCuboid(dst, z, 4, 10, 6, 11, 9, 15, topTex, sideTex, sideTex);
        } else if (style == "shore") {
            Bitmap water = baseTex != null ? baseTex : sideTex;
            PaintIsoCuboid(dst, z, 0, 16, 0, 8, 0, 16, water, water, water);
            PaintIsoCuboid(dst, z, 0, 9, 0, 12, 0, 16, topTex, sideTex, sideTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 19, 25, 20, featR, featG, featB);
        } else if (style == "flat_feat") {
            PaintIsoCuboid(dst, z, 0, 16, 0, 9, 0, 16, topTex, sideTex, sideTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 26, 25, featR, featG, featB);
        } else {
            // Pure full 3D biome cube
            PaintIsoCuboid(dst, z, 0, 16, 0, 14, 0, 16, topTex, sideTex, sideTex);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 22, 20, featR, featG, featB);
        }
        return dst;
    }
    public static Bitmap RenderMesaBiome(Bitmap layer1, Bitmap layer2, Bitmap layer3, Bitmap topCap, bool stepped, Bitmap featTex) {
        var dst = new Bitmap(48, 48, PixelFormat.Format32bppArgb);
        var z = NewZBuf();
        PaintIsoCuboid(dst, z, 0, 16, 0, 4, 0, 16, layer1, layer1, layer1);
        PaintIsoCuboid(dst, z, 0, 16, 4, 8, 0, 16, layer2, layer2, layer2);
        if (stepped) {
            PaintIsoCuboid(dst, z, 1, 14, 8, 12, 1, 14, layer3, layer3, layer3);
            if (topCap != null) PaintIsoCuboid(dst, z, 1, 14, 12, 14, 1, 14, topCap, topCap, topCap);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 22, 22, 1, 1, 1);
        } else {
            PaintIsoCuboid(dst, z, 0, 16, 8, 13, 0, 16, topCap != null ? topCap : layer3, layer3, layer3);
            if (featTex != null) BlitFeatureOnTop(dst, featTex, 24, 23, 22, 1, 1, 1);
        }
        return dst;
    }
}
'@
Add-Type -TypeDefinition $csCode -ReferencedAssemblies System.Drawing, System.IO.Compression

# Preserve our original vanilla-palette Steve + 26 Armor layers generated in step 1!
$existingManifest = Get-Content (Join-Path $ExtDir "js\data\sprite-manifest.json") -Raw | ConvertFrom-Json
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
foreach ($p in $existingManifest.player.PSObject.Properties) {
    $manifest.player[$p.Name] = $p.Value
}

$ppArchive = [System.IO.Compression.ZipFile]::OpenRead($PpZip)
$ftArchive = [System.IO.Compression.ZipFile]::OpenRead($FtZip)
$vpArchive = [System.IO.Compression.ZipFile]::OpenRead($VpZip)

# Filter out post-1.16.1 items/blocks so the gallery & bundle stay focused on Minecraft 1.16.1
$post116Regex = '(copper|deepslate|amethyst|sculk|mud_|packed_mud|mangrove|cherry_|bamboo_mosaic|bamboo_planks|bamboo_raft|bamboo_block|bamboo_door|bamboo_trapdoor|bamboo_fence|bamboo_sign|bamboo_button|waxed_|oxidized_|weathered_|exposed_|tuff|calcite|dripstone|azalea|glow_lichen|hanging_roots|spore_blossom|powder_snow|axolotl|tadpole|frog|goat_horn|echo_shard|disc_fragment|recovery_compass|brush|pottery_sherd|armor_trim|smithing_template|sniffer|pitcher|torchflower|trial_key|breeze|mace|heavy_core|bundle|spyglass|tinted_glass|lightning_rod|candle|pale_oak|resin|creaking|armadillo|wolf_armor|wind_charge|ominous_bottle|crafter|vault|decorated_pot|chiseled_bookshelf|hanging_sign|calibrated_sculk|pink_petals|leaf_litter|wildflowers|firefly|dry_grass|cactus_flower|glow_ink|glow_berries|glow_item_frame|raw_iron|raw_gold|spear|ochre_froglight|pearlescent_froglight|verdant_froglight|reinforced_deepslate|muddy_mangrove|small_dripleaf|big_dripleaf|rooted_dirt|moss_block|moss_carpet|smooth_basalt|cobbled_deepslate|infested_deepslate|music_disc_(otherside|5|relic|creator|precipice|lava_chicken|tears))'

function Is-SafeEntry([System.IO.Compression.ZipArchiveEntry]$entry) {
    if (-not $entry) { return $false }
    if ($mcHashes.ContainsKey($entry.FullName)) {
        if ([OpenTexBuilder]::EntrySha256($entry) -eq $mcHashes[$entry.FullName]) { return $false }
    }
    return $true
}

try {
    # Index block textures from BOTH packs (Fresh Textures preferred for vanilla-faithful look, Pixel Perfection Legacy fallback!)
    # Match ONLY direct children of textures/block/ (no OptiFine subdirectories!), skip numbered CTM variants & post-1.16.1
    $ftBlocks = @{}
    foreach ($ent in $ftArchive.Entries) {
        if ($ent.FullName -match '^assets/minecraft/textures/block/[^/]+\.png$' -and (Is-SafeEntry $ent)) {
            $bn = [System.IO.Path]::GetFileNameWithoutExtension($ent.Name)
            if ($bn -match '\d+$' -or $bn -match $post116Regex) { continue }
            $ftBlocks[$bn] = $ent.FullName
        }
    }
    $ppBlocks = @{}
    foreach ($ent in $ppArchive.Entries) {
        if ($ent.FullName -match '^assets/minecraft/textures/block/[^/]+\.png$' -and (Is-SafeEntry $ent)) {
            $bn = [System.IO.Path]::GetFileNameWithoutExtension($ent.Name)
            if ($bn -match '\d+$' -or $bn -match $post116Regex) { continue }
            $ppBlocks[$bn] = $ent.FullName
        }
    }

    function Pick-BlockTex([string[]]$candidates) {
        foreach ($c in $candidates) {
            if ($ftBlocks.ContainsKey($c)) { return [OpenTexBuilder]::LoadFirstSquare($ftArchive, $ftBlocks[$c]) }
        }
        foreach ($c in $candidates) {
            if ($ppBlocks.ContainsKey($c)) { return [OpenTexBuilder]::LoadFirstSquare($ppArchive, $ppBlocks[$c]) }
        }
        return $null
    }

    # A. Import base items from Pixel Perfection Legacy (CC-BY-4.0 / CC-BY-SA-4.0)
    $ppItemCount = 0
    foreach ($ent in $ppArchive.Entries) {
        if ($ent.FullName -notmatch '^assets/minecraft/textures/item/[^/]+\.png$') { continue }
        $rawName = [System.IO.Path]::GetFileNameWithoutExtension($ent.Name)
        if ($rawName -eq "crossbow_standby") { $rawName = "crossbow" }
        elseif ($rawName -match '^\d+$|_spawn_egg$|^empty_armor_slot_|_overlay$|_pulling_\d+$|^crossbow_arrow$|^crossbow_firework$|_cast$|_tip$|_base$|_e$|_s$|_emissive$|_old$|_alt$') { continue }
        if ($rawName -match '^clock_(\d+)$') { if ($Matches[1] -ne '00') { continue }; $rawName = 'clock' }
        if ($rawName -match '^compass_(\d+)$') { if ($Matches[1] -ne '16') { continue }; $rawName = 'compass' }
        if ($rawName -in @('broken_elytra','filled_map_markings','barrier','structure_void','command_block_minecart','knowledge_book') -or $rawName -match $post116Regex) { continue }
        if (-not (Is-SafeEntry $ent)) { continue }

        $bmp = [OpenTexBuilder]::LoadFirstSquare($ppArchive, $ent.FullName)
        if ($bmp) {
            if ($rawName -match '^leather_(helmet|chestplate|leggings|boots)$') {
                $ov = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/${rawName}_overlay.png")
                $t = [OpenTexBuilder]::ComposeTintOverlay($bmp, $ov, 0.63, 0.40, 0.25)
                $bmp.Dispose(); if ($ov) { $ov.Dispose() }; $bmp = $t
            } elseif ($rawName -in @("potion","splash_potion","lingering_potion")) {
                $ov = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/potion_overlay.png")
                $t = [OpenTexBuilder]::ComposeTintOverlay($ov, $bmp, 0.28, 0.56, 0.96)
                $bmp.Dispose(); if ($ov) { $ov.Dispose() }; $bmp = $t
            }
            $bmp.Save((Join-Path $itemsDir "$rawName.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            $manifest.items["minecraft:$rawName"] = "assets/sprites/items/$rawName.png"
            $ppItemCount++
        }
    }

    # B. Overlay VANILLA-FAITHFUL items from Fresh Textures v2.0.3 (CC-BY-SA-4.0) ON TOP!
    # Note: skip *_0/_1/_2/_3 eating-animation bitten frames so foods stay whole & unbitten!
    $ftItemCount = 0
    foreach ($ent in $ftArchive.Entries) {
        if ($ent.FullName -notmatch '^assets/minecraft/textures/item/[^/]+\.png$') { continue }
        $rawName = [System.IO.Path]::GetFileNameWithoutExtension($ent.Name)
        if ($rawName -eq "crossbow_standby") { $rawName = "crossbow" }
        elseif ($rawName -match '^\d+$|_spawn_egg$|_(0|1|2|3)$|^empty_armor_slot_|_overlay$|_pulling_\d+$|^crossbow_arrow$|^crossbow_firework$|_cast$|_tip$|_base$|_e$|_s$|_emissive$|_old$|_alt$') { continue }
        if ($rawName -match '^clock_(\d+)$') { if ($Matches[1] -ne '00') { continue }; $rawName = 'clock' }
        if ($rawName -match '^compass_(\d+)$') { if ($Matches[1] -ne '16') { continue }; $rawName = 'compass' }
        if ($rawName -in @('broken_elytra','filled_map_markings','barrier','structure_void','command_block_minecart','knowledge_book') -or $rawName -match $post116Regex) { continue }
        if (-not (Is-SafeEntry $ent)) { continue }

        $bmp = [OpenTexBuilder]::LoadFirstSquare($ftArchive, $ent.FullName)
        if ($bmp) {
            if ($rawName -match '^leather_(helmet|chestplate|leggings|boots)$') {
                $ov = [OpenTexBuilder]::LoadFirstSquare($ftArchive, "assets/minecraft/textures/item/${rawName}_overlay.png")
                $t = [OpenTexBuilder]::ComposeTintOverlay($bmp, $ov, 0.63, 0.40, 0.25)
                $bmp.Dispose(); if ($ov) { $ov.Dispose() }; $bmp = $t
            } elseif ($rawName -in @("potion","splash_potion","lingering_potion")) {
                $ov = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/potion_overlay.png")
                if ($ov) {
                    $t = [OpenTexBuilder]::ComposeTintOverlay($ov, $bmp, 0.28, 0.56, 0.96)
                    $bmp.Dispose(); $ov.Dispose(); $bmp = $t
                }
            }
            $bmp.Save((Join-Path $itemsDir "$rawName.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            $manifest.items["minecraft:$rawName"] = "assets/sprites/items/$rawName.png"
            $ftItemCount++
        }
    }

    # B2. Overlay curated VANILLA-EXACT items from Vanilla-Plus v4.6 (CC-BY-SA-4.0) ON TOP!
    # Visually verified vanilla-faithful tools (all 30), all 16 beds, diamond/netherite armor, buckets, ingots/gems, bow, campfire, saddle
    $vpAllowRegex = '^(wooden|stone|iron|golden|diamond|netherite)_(pickaxe|axe|shovel|hoe)$|_bed$|^(diamond|netherite)_(helmet|chestplate|leggings|boots)$|^(bucket|water_bucket|lava_bucket|milk_bucket|cod_bucket|salmon_bucket|pufferfish_bucket|tropical_fish_bucket|bow|coal|charcoal|diamond|emerald|gold_ingot|iron_ingot|netherite_ingot|netherite_scrap|lapis_lazuli|saddle|campfire|soul_campfire|snowball|bone_meal|leather|dried_kelp|diamond_horse_armor|flower_pot|item_frame)$'
    $vpItemCount = 0
    foreach ($ent in $vpArchive.Entries) {
        if ($ent.FullName -notmatch '^assets/minecraft/textures/item/[^/]+\.png$') { continue }
        $rawName = [System.IO.Path]::GetFileNameWithoutExtension($ent.Name)
        if ($rawName -notmatch $vpAllowRegex -or $rawName -match $post116Regex) { continue }
        if (-not (Is-SafeEntry $ent)) { continue }
        $bmp = [OpenTexBuilder]::LoadFirstSquare($vpArchive, $ent.FullName)
        if ($bmp) {
            $bmp.Save((Join-Path $itemsDir "$rawName.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            $manifest.items["minecraft:$rawName"] = "assets/sprites/items/$rawName.png"
            $vpItemCount++
        }
    }

    # Enchanted Golden Apple from unbitten golden_apple with subtle purple sheen
    $ga = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/golden_apple.png")
    if ($ga) {
        $ega = [OpenTexBuilder]::ComposeTintOverlay($ga, $null, 1.0, 0.88, 1.18)
        $ega.Save((Join-Path $itemsDir "enchanted_golden_apple.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:enchanted_golden_apple"] = "assets/sprites/items/enchanted_golden_apple.png"
        $ega.Dispose(); $ga.Dispose()
    }
    # Tipped arrow
    $taBase = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/tipped_arrow_base.png")
    $taHead = [OpenTexBuilder]::LoadFirstSquare($ppArchive, "assets/minecraft/textures/item/tipped_arrow_head.png")
    if ($taBase -and $taHead) {
        $ta = [OpenTexBuilder]::ComposeTintOverlay($taHead, $taBase, 0.72, 0.35, 0.96)
        $ta.Save((Join-Path $itemsDir "tipped_arrow.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:tipped_arrow"] = "assets/sprites/items/tipped_arrow.png"
        $ta.Dispose(); $taBase.Dispose(); $taHead.Dispose()
    }
    if ($manifest.items.Contains("minecraft:salmon")) {
        $manifest.items["minecraft:salmon_stats"] = $manifest.items["minecraft:salmon"]
    }

    # C. All 17 3D Isometric Shulker Boxes + Chests from Pixel Perfection Legacy
    $shulkerColors = @("","white","orange","magenta","light_blue","yellow","lime","pink","gray","light_gray","cyan","purple","blue","brown","green","red","black")
    foreach ($sc in $shulkerColors) {
        $texName = if ($sc -eq "") { "shulker.png" } else { "shulker_${sc}.png" }
        $itemKey = if ($sc -eq "") { "shulker_box" } else { "${sc}_shulker_box" }
        $stex = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/shulker/$texName")
        if ($stex) {
            $iso = [OpenTexBuilder]::RenderShulkerIso($stex)
            $iso.Save((Join-Path $itemsDir "$itemKey.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $manifest.items["minecraft:$itemKey"] = "assets/sprites/items/$itemKey.png"
            $iso.Dispose(); $stex.Dispose()
        }
    }
    foreach ($ch in @(@{ id="chest"; file="normal.png" }, @{ id="trapped_chest"; file="trapped.png" }, @{ id="ender_chest"; file="ender.png" })) {
        $ctex = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/chest/$($ch.file)")
        if ($ctex) {
            $iso = [OpenTexBuilder]::RenderChestIso($ctex)
            $iso.Save((Join-Path $itemsDir "$($ch.id).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $manifest.items["minecraft:$($ch.id)"] = "assets/sprites/items/$($ch.id).png"
            $iso.Dispose(); $ctex.Dispose()
        }
    }

    # D. Render 3D Isometric Voxel Cubes, 3D Trapdoors, 3D Slabs, 3D Carpets, 3D Pressure Plates & Flat Blocks
    $greenBlocks = @("oak_leaves","spruce_leaves","birch_leaves","jungle_leaves","acacia_leaves","dark_oak_leaves","vine","lily_pad","fern","large_fern","short_grass","tall_grass")
    $flatRegex = '(torch|sapling|rail|flower|tulip|poppy|dandelion|orchid|allium|bluet|daisy|cornflower|lily|rose|peony|lilac|sunflower|mushroom$|fungus$|roots$|sprouts$|vines$|vine$|ladder|cobweb|bars$|chain$|seagrass|kelp|fern|grass$|coral$|coral_fan$|lever|tripwire|pane$|(?<!trap)door$|bush$|(melon|pumpkin)_stem$|lantern|campfire|brewing_stand|cauldron|hopper|anvil|lectern|stonecutter|grindstone|bell|end_rod|scaffolding|spawner|dragon_egg|bamboo|sugar_cane)'

    $trapdoorSideMap = @{
        "oak_trapdoor" = "oak_planks"; "spruce_trapdoor" = "spruce_planks"; "birch_trapdoor" = "birch_planks";
        "jungle_trapdoor" = "jungle_planks"; "acacia_trapdoor" = "acacia_planks"; "dark_oak_trapdoor" = "dark_oak_planks";
        "crimson_trapdoor" = "crimson_planks"; "warped_trapdoor" = "warped_planks"; "iron_trapdoor" = "iron_block"
    }

    $blockNames = New-Object System.Collections.Generic.HashSet[string]
    foreach ($bn in ($ftBlocks.Keys + $ppBlocks.Keys)) {
        if ($bn -match $post116Regex -or $bn -match '_e$|_s$|_emissive$|_old$|_stage\d+$|_age\d+$|destroy_stage|debug|structure|jigsaw|command_block|frosted_ice|water_|lava_|fire_|portal|overlay|moist|occupied|lit$|_on$|_powered$|_inverted$|_open$|_locked$|_conditional$|_save$|_load$|_data$|_corner$') { continue }
        $base = $bn -replace '_(top|bottom|side|front|back|end)$', ''
        if (-not [string]::IsNullOrWhiteSpace($base) -and $base -notmatch '\d+$') { [void]$blockNames.Add($base) }
    }
    foreach ($extra in @("grass_block","grass_path","podzol","mycelium","tnt","cactus","bee_nest","beehive","ancient_debris","crafting_table","furnace","blast_furnace","smoker","bookshelf","pumpkin","carved_pumpkin","jack_o_lantern","melon","hay_block","lodestone","respawn_anchor","target","smithing_table","cartography_table","fletching_table","loom","barrel","composter","jukebox","note_block","dispenser","dropper","observer","piston","sticky_piston","dried_kelp_block","bone_block","basalt","polished_basalt","quartz_block","quartz_pillar","purpur_pillar","end_portal_frame","grass","oak_trapdoor","spruce_trapdoor","birch_trapdoor","jungle_trapdoor","acacia_trapdoor","dark_oak_trapdoor","crimson_trapdoor","warped_trapdoor","iron_trapdoor")) {
        [void]$blockNames.Add($extra)
    }

    $blockCount = 0
    foreach ($bname in $blockNames) {
        if ($manifest.items.Contains("minecraft:$bname")) { continue }

        if ($bname -match $flatRegex) {
            $lookup = if ($bname -eq "grass") { @("short_grass","grass") } else { @($bname, "${bname}_top", "${bname}_front", "${bname}_side") }
            $fb = Pick-BlockTex $lookup
            if ($fb) {
                if ($bname -in $greenBlocks -or $bname -eq "grass") {
                    $t = [OpenTexBuilder]::ComposeTintOverlay($fb, $null, 0.48, 0.78, 0.34)
                    $fb.Dispose(); $fb = $t
                }
                $fb.Save((Join-Path $itemsDir "$bname.png"), [System.Drawing.Imaging.ImageFormat]::Png)
                $fb.Dispose()
                $manifest.items["minecraft:$bname"] = "assets/sprites/items/$bname.png"
                $blockCount++
            }
            continue
        }

        $isTrapdoor = ($bname -match '_trapdoor$')
        $topName = if ($bname -eq "grass_path") { @("dirt_path_top","grass_path_top") }
                   elseif ($bname -eq "bookshelf") { @("oak_planks") }
                   elseif ($bname -eq "carved_pumpkin" -or $bname -eq "jack_o_lantern") { @("pumpkin_top") }
                   elseif ($isTrapdoor) { @($bname) }
                   else { @("${bname}_top", "${bname}_end", $bname) }
        $leftName = if ($bname -eq "grass_path") { @("dirt_path_side","grass_path_side") }
                    elseif ($bname -eq "carved_pumpkin") { @("carved_pumpkin") }
                    elseif ($bname -eq "jack_o_lantern") { @("jack_o_lantern") }
                    elseif ($isTrapdoor -and $trapdoorSideMap.ContainsKey($bname)) { @($trapdoorSideMap[$bname], $bname) }
                    else { @("${bname}_front", "${bname}_side", $bname) }
        $rightName = if ($bname -eq "grass_path") { @("dirt_path_side","grass_path_side") }
                     elseif ($bname -eq "carved_pumpkin" -or $bname -eq "jack_o_lantern") { @("pumpkin_side") }
                     elseif ($isTrapdoor -and $trapdoorSideMap.ContainsKey($bname)) { @($trapdoorSideMap[$bname], $bname) }
                     else { @("${bname}_side", "${bname}_front", $bname) }

        $tBmp = Pick-BlockTex $topName
        $lBmp = Pick-BlockTex $leftName
        $rBmp = Pick-BlockTex $rightName
        if (-not $tBmp) { $tBmp = if ($lBmp) { $lBmp } else { $rBmp } }
        if (-not $lBmp) { $lBmp = $tBmp }
        if (-not $rBmp) { $rBmp = $lBmp }
        if (-not $tBmp) { continue }

        if ($bname -eq "grass_block") {
            $gOv = Pick-BlockTex @("grass_block_side_overlay")
            if ($gOv -and $lBmp) {
                $comp = New-Object System.Drawing.Bitmap($lBmp.Width, $lBmp.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                [OpenTexBuilder]::Blit($comp, $lBmp, 0, 0, $lBmp.Width, $lBmp.Height, 0, 0, 1, 1, 1)
                [OpenTexBuilder]::Blit($comp, $gOv, 0, 0, $gOv.Width, $gOv.Height, 0, 0, 0.48, 0.78, 0.34)
                $lBmp.Dispose(); if ($rBmp -and $rBmp -ne $lBmp) { $rBmp.Dispose() }
                $lBmp = $comp; $rBmp = $comp
                $gOv.Dispose()
            }
        }

        $topR = 1.0; $topG = 1.0; $topB = 1.0; $sideR = 1.0; $sideG = 1.0; $sideB = 1.0
        if ($bname -eq "grass_block") { $topR = 0.48; $topG = 0.78; $topB = 0.34 }
        elseif ($bname -in $greenBlocks) { $topR = 0.48; $topG = 0.78; $topB = 0.34; $sideR = 0.48; $sideG = 0.78; $sideB = 0.34 }
        $inset = if ($bname -eq "cactus") { 1 } else { 0 }
        $heightFrac = if ($isTrapdoor) { 0.22 } elseif ($bname -eq "grass_path") { 0.94 } else { 1.0 }

        $iso = [OpenTexBuilder]::RenderIsoBox($tBmp, $lBmp, $rBmp, $topR, $topG, $topB, $sideR, $sideG, $sideB, $inset, $heightFrac)
        $iso.Save((Join-Path $itemsDir "$bname.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $iso.Dispose()
        $manifest.items["minecraft:$bname"] = "assets/sprites/items/$bname.png"
        $blockCount++

        if ($tBmp) { $tBmp.Dispose() }
        if ($lBmp -and $lBmp -ne $tBmp) { $lBmp.Dispose() }
        if ($rBmp -and $rBmp -ne $tBmp -and $rBmp -ne $lBmp) { $rBmp.Dispose() }
    }

    # D2. True 3D Half-Height Slabs (heightFrac = 0.50), Thin 3D Carpets & Pressure Plates (heightFrac = 0.14)!
    $slabDefs = [ordered]@{
        "oak_slab" = @("oak_planks"); "spruce_slab" = @("spruce_planks"); "birch_slab" = @("birch_planks");
        "jungle_slab" = @("jungle_planks"); "acacia_slab" = @("acacia_planks"); "dark_oak_slab" = @("dark_oak_planks");
        "crimson_slab" = @("crimson_planks"); "warped_slab" = @("warped_planks"); "petrified_oak_slab" = @("oak_planks");
        "stone_slab" = @("stone"); "smooth_stone_slab" = @("smooth_stone","smooth_stone_slab_side");
        "cobblestone_slab" = @("cobblestone"); "mossy_cobblestone_slab" = @("mossy_cobblestone");
        "stone_brick_slab" = @("stone_bricks"); "mossy_stone_brick_slab" = @("mossy_stone_bricks");
        "granite_slab" = @("granite"); "polished_granite_slab" = @("polished_granite");
        "diorite_slab" = @("diorite"); "polished_diorite_slab" = @("polished_diorite");
        "andesite_slab" = @("andesite"); "polished_andesite_slab" = @("polished_andesite");
        "sandstone_slab" = @("sandstone_top","sandstone"); "cut_sandstone_slab" = @("sandstone_top","cut_sandstone"); "smooth_sandstone_slab" = @("sandstone_top","sandstone_top");
        "red_sandstone_slab" = @("red_sandstone_top","red_sandstone"); "cut_red_sandstone_slab" = @("red_sandstone_top","cut_red_sandstone"); "smooth_red_sandstone_slab" = @("red_sandstone_top","red_sandstone_top");
        "brick_slab" = @("bricks"); "nether_brick_slab" = @("nether_bricks"); "red_nether_brick_slab" = @("red_nether_bricks");
        "blackstone_slab" = @("blackstone_top","blackstone"); "polished_blackstone_slab" = @("polished_blackstone"); "polished_blackstone_brick_slab" = @("polished_blackstone_bricks");
        "quartz_slab" = @("quartz_block_top","quartz_block_side"); "smooth_quartz_slab" = @("quartz_block_bottom","quartz_block_bottom");
        "purpur_slab" = @("purpur_block"); "prismarine_slab" = @("prismarine"); "prismarine_brick_slab" = @("prismarine_bricks"); "dark_prismarine_slab" = @("dark_prismarine");
        "end_stone_brick_slab" = @("end_stone_bricks")
    }
    foreach ($kv in $slabDefs.GetEnumerator()) {
        $topTex = Pick-BlockTex @($kv.Value[0])
        $sideTex = if ($kv.Value.Count -gt 1) { Pick-BlockTex @($kv.Value[1], $kv.Value[0]) } else { $topTex }
        if ($topTex) {
            if (-not $sideTex) { $sideTex = $topTex }
            $iso = [OpenTexBuilder]::RenderIsoBox($topTex, $sideTex, $sideTex, 1, 1, 1, 1, 1, 1, 0, 0.50)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
            $topTex.Dispose()
            if ($sideTex -and $sideTex -ne $topTex) { $sideTex.Dispose() }
        }
    }
    foreach ($col in @("white","orange","magenta","light_blue","yellow","lime","pink","gray","light_gray","cyan","purple","blue","brown","green","red","black")) {
        $wTex = Pick-BlockTex @("${col}_wool")
        if ($wTex) {
            $iso = [OpenTexBuilder]::RenderIsoBox($wTex, $wTex, $wTex, 1, 1, 1, 1, 1, 1, 0, 0.14)
            $iso.Save((Join-Path $itemsDir "${col}_carpet.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose()
            $manifest.items["minecraft:${col}_carpet"] = "assets/sprites/items/${col}_carpet.png"
            $blockCount++
            $wTex.Dispose()
        }
    }
    $plateDefs = [ordered]@{
        "oak_pressure_plate" = "oak_planks"; "spruce_pressure_plate" = "spruce_planks"; "birch_pressure_plate" = "birch_planks";
        "jungle_pressure_plate" = "jungle_planks"; "acacia_pressure_plate" = "acacia_planks"; "dark_oak_pressure_plate" = "dark_oak_planks";
        "crimson_pressure_plate" = "crimson_planks"; "warped_pressure_plate" = "warped_planks";
        "stone_pressure_plate" = "stone"; "polished_blackstone_pressure_plate" = "polished_blackstone";
        "light_weighted_pressure_plate" = "gold_block"; "heavy_weighted_pressure_plate" = "iron_block"
    }
    foreach ($kv in $plateDefs.GetEnumerator()) {
        $pTex = Pick-BlockTex @($kv.Value)
        if ($pTex) {
            $iso = [OpenTexBuilder]::RenderIsoBox($pTex, $pTex, $pTex, 1, 1, 1, 1, 1, 1, 1, 0.14)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
            $pTex.Dispose()
        }
    }

    # D3. True 3D Voxel Models: Fences, Fence Gates, Stairs, Walls, Buttons & All-Bark Wood/Hyphae!
    $fenceDefs = [ordered]@{
        "oak_fence" = "oak_planks"; "spruce_fence" = "spruce_planks"; "birch_fence" = "birch_planks";
        "jungle_fence" = "jungle_planks"; "acacia_fence" = "acacia_planks"; "dark_oak_fence" = "dark_oak_planks";
        "crimson_fence" = "crimson_planks"; "warped_fence" = "warped_planks"; "nether_brick_fence" = "nether_bricks"
    }
    foreach ($kv in $fenceDefs.GetEnumerator()) {
        $tx = Pick-BlockTex @($kv.Value)
        if ($tx) {
            $iso = [OpenTexBuilder]::RenderIsoFence($tx)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose(); $tx.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
        }
    }
    foreach ($w in @("oak","spruce","birch","jungle","acacia","dark_oak","crimson","warped")) {
        $tx = Pick-BlockTex @("${w}_planks")
        if ($tx) {
            $iso = [OpenTexBuilder]::RenderIsoFenceGate($tx)
            $iso.Save((Join-Path $itemsDir "${w}_fence_gate.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose()
            $manifest.items["minecraft:${w}_fence_gate"] = "assets/sprites/items/${w}_fence_gate.png"
            $btn = [OpenTexBuilder]::RenderIsoButton($tx)
            $btn.Save((Join-Path $itemsDir "${w}_button.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $btn.Dispose(); $tx.Dispose()
            $manifest.items["minecraft:${w}_button"] = "assets/sprites/items/${w}_button.png"
            $blockCount += 2
        }
    }
    foreach ($kv in @{ "stone_button" = "stone"; "polished_blackstone_button" = "polished_blackstone" }.GetEnumerator()) {
        $tx = Pick-BlockTex @($kv.Value)
        if ($tx) {
            $btn = [OpenTexBuilder]::RenderIsoButton($tx)
            $btn.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $btn.Dispose(); $tx.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
        }
    }
    $stairDefs = [ordered]@{
        "oak_stairs" = @("oak_planks"); "spruce_stairs" = @("spruce_planks"); "birch_stairs" = @("birch_planks");
        "jungle_stairs" = @("jungle_planks"); "acacia_stairs" = @("acacia_planks"); "dark_oak_stairs" = @("dark_oak_planks");
        "crimson_stairs" = @("crimson_planks"); "warped_stairs" = @("warped_planks");
        "stone_stairs" = @("stone"); "cobblestone_stairs" = @("cobblestone"); "mossy_cobblestone_stairs" = @("mossy_cobblestone");
        "stone_brick_stairs" = @("stone_bricks"); "mossy_stone_brick_stairs" = @("mossy_stone_bricks");
        "granite_stairs" = @("granite"); "polished_granite_stairs" = @("polished_granite");
        "diorite_stairs" = @("diorite"); "polished_diorite_stairs" = @("polished_diorite");
        "andesite_stairs" = @("andesite"); "polished_andesite_stairs" = @("polished_andesite");
        "sandstone_stairs" = @("sandstone_top","sandstone"); "smooth_sandstone_stairs" = @("sandstone_top");
        "red_sandstone_stairs" = @("red_sandstone_top","red_sandstone"); "smooth_red_sandstone_stairs" = @("red_sandstone_top");
        "brick_stairs" = @("bricks"); "nether_brick_stairs" = @("nether_bricks"); "red_nether_brick_stairs" = @("red_nether_bricks");
        "blackstone_stairs" = @("blackstone_top","blackstone"); "polished_blackstone_stairs" = @("polished_blackstone"); "polished_blackstone_brick_stairs" = @("polished_blackstone_bricks");
        "quartz_stairs" = @("quartz_block_top","quartz_block_side"); "smooth_quartz_stairs" = @("quartz_block_bottom");
        "purpur_stairs" = @("purpur_block"); "prismarine_stairs" = @("prismarine"); "prismarine_brick_stairs" = @("prismarine_bricks"); "dark_prismarine_stairs" = @("dark_prismarine");
        "end_stone_brick_stairs" = @("end_stone_bricks")
    }
    foreach ($kv in $stairDefs.GetEnumerator()) {
        $topT = Pick-BlockTex @($kv.Value[0])
        $sideT = if ($kv.Value.Count -gt 1) { Pick-BlockTex @($kv.Value[1], $kv.Value[0]) } else { $topT }
        if ($topT) {
            if (-not $sideT) { $sideT = $topT }
            $iso = [OpenTexBuilder]::RenderIsoStairs($topT, $sideT)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
            $topT.Dispose(); if ($sideT -and $sideT -ne $topT) { $sideT.Dispose() }
        }
    }
    $wallDefs = [ordered]@{
        "cobblestone_wall" = "cobblestone"; "mossy_cobblestone_wall" = "mossy_cobblestone";
        "stone_brick_wall" = "stone_bricks"; "mossy_stone_brick_wall" = "mossy_stone_bricks";
        "granite_wall" = "granite"; "diorite_wall" = "diorite"; "andesite_wall" = "andesite";
        "sandstone_wall" = "sandstone"; "red_sandstone_wall" = "red_sandstone"; "brick_wall" = "bricks";
        "nether_brick_wall" = "nether_bricks"; "red_nether_brick_wall" = "red_nether_bricks";
        "blackstone_wall" = "blackstone"; "polished_blackstone_wall" = "polished_blackstone"; "polished_blackstone_brick_wall" = "polished_blackstone_bricks";
        "prismarine_wall" = "prismarine"; "end_stone_brick_wall" = "end_stone_bricks"
    }
    foreach ($kv in $wallDefs.GetEnumerator()) {
        $tx = Pick-BlockTex @($kv.Value)
        if ($tx) {
            $iso = [OpenTexBuilder]::RenderIsoWall($tx)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose(); $tx.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
        }
    }
    $barkDefs = [ordered]@{
        "oak_wood" = "oak_log"; "stripped_oak_wood" = "stripped_oak_log";
        "spruce_wood" = "spruce_log"; "stripped_spruce_wood" = "stripped_spruce_log";
        "birch_wood" = "birch_log"; "stripped_birch_wood" = "stripped_birch_log";
        "jungle_wood" = "jungle_log"; "stripped_jungle_wood" = "stripped_jungle_log";
        "acacia_wood" = "acacia_log"; "stripped_acacia_wood" = "stripped_acacia_log";
        "dark_oak_wood" = "dark_oak_log"; "stripped_dark_oak_wood" = "stripped_dark_oak_log";
        "crimson_hyphae" = "crimson_stem"; "stripped_crimson_hyphae" = "stripped_crimson_stem";
        "warped_hyphae" = "warped_stem"; "stripped_warped_hyphae" = "stripped_warped_stem"
    }
    foreach ($kv in $barkDefs.GetEnumerator()) {
        $tx = Pick-BlockTex @($kv.Value)
        if ($tx) {
            $iso = [OpenTexBuilder]::RenderIsoCube($tx, $tx, $tx, 1, 1, 1, 1, 1, 1, 0)
            $iso.Save((Join-Path $itemsDir "$($kv.Key).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $iso.Dispose(); $tx.Dispose()
            $manifest.items["minecraft:$($kv.Key)"] = "assets/sprites/items/$($kv.Key).png"
            $blockCount++
        }
    }

    # Infested stone aliases (visually identical to base stone blocks in Minecraft)
    $variantMap = @{
        "infested_stone" = "stone"; "infested_cobblestone" = "cobblestone";
        "infested_stone_bricks" = "stone_bricks"; "infested_mossy_stone_bricks" = "mossy_stone_bricks";
        "infested_cracked_stone_bricks" = "cracked_stone_bricks"; "infested_chiseled_stone_bricks" = "chiseled_stone_bricks"
    }
    foreach ($kv in $variantMap.GetEnumerator()) {
        if (-not $manifest.items.Contains("minecraft:$($kv.Key)") -and $manifest.items.Contains("minecraft:$($kv.Value)")) {
            $manifest.items["minecraft:$($kv.Key)"] = $manifest.items["minecraft:$($kv.Value)"]
        }
    }

    # E. All 11 Cats from Pixel Perfection Legacy
    foreach ($cid in @("tabby","black","red","siamese","british_shorthair","calico","persian","ragdoll","white","jellie","all_black")) {
        $ctex = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/cat/cat_${cid}.png")
        if (-not $ctex) { $ctex = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/cat/${cid}.png") }
        if ($ctex) {
            $cf = [OpenTexBuilder]::RenderCatFace($ctex)
            $cf.Save((Join-Path $catsDir "$cid.png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $manifest.cats["textures/entity/cat/${cid}.png"] = "assets/sprites/cats/$cid.png"
            $cf.Dispose(); $ctex.Dispose()
        }
    }

    # E2. Vanilla-Color-Accurate Fixes & Entity-Based Icons (Skulls, Dragon Head, Shield, Conduit, Trident, Enchanting Table, Beacon, Totem, Blaze Rod, Respawn Anchor, Chest, God Apple, Anvil, Lectern, Banner, Portal)
    function Hx([string]$hex, [int]$a = 255) {
        $h = $hex.TrimStart('#')
        return [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($h.Substring(0,2),16), [Convert]::ToInt32($h.Substring(2,2),16), [Convert]::ToInt32($h.Substring(4,2),16))
    }

    # 1. Mob Skulls & Heads (3D isometric cubes from Pixel Perfection Legacy entity textures!)
    foreach ($hd in @(
        @{ id = "wither_skeleton_skull"; path = "assets/minecraft/textures/entity/skeleton/wither_skeleton.png" },
        @{ id = "skeleton_skull";        path = "assets/minecraft/textures/entity/skeleton/skeleton.png" },
        @{ id = "zombie_head";           path = "assets/minecraft/textures/entity/zombie/zombie.png" },
        @{ id = "creeper_head";          path = "assets/minecraft/textures/entity/creeper/creeper.png" }
    )) {
        $et = [OpenTexBuilder]::LoadRaw($ppArchive, $hd.path)
        if ($et) {
            $iso = [OpenTexBuilder]::RenderEntityHeadIso($et)
            $iso.Save((Join-Path $itemsDir "$($hd.id).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $manifest.items["minecraft:$($hd.id)"] = "assets/sprites/items/$($hd.id).png"
            $iso.Dispose(); $et.Dispose()
        }
    }
    # Conduit (3D isometric cube from Fresh Textures entity/conduit/base.png + glowing cyan core)
    $condTex = [OpenTexBuilder]::LoadRaw($ftArchive, "assets/minecraft/textures/entity/conduit/base.png")
    if (-not $condTex) { $condTex = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/conduit/base.png") }
    if ($condTex) {
        $iso = [OpenTexBuilder]::RenderConduitIso($condTex)
        $iso.Save((Join-Path $itemsDir "conduit.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:conduit"] = "assets/sprites/items/conduit.png"
        $iso.Dispose(); $condTex.Dispose()
    }

    # 2. Trident -> authentic vanilla blue-green / turquoise prongs!
    $tridPath = Join-Path $itemsDir "trident.png"
    if (Test-Path $tridPath) {
        $tb = [System.Drawing.Bitmap]::FromFile($tridPath)
        $teal = [OpenTexBuilder]::TintTridentTeal($tb)
        $tb.Dispose()
        $teal.Save($tridPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $teal.Dispose()
    }

    # 3. Blaze Rod -> strip grey smoke artifact!
    $brPath = Join-Path $itemsDir "blaze_rod.png"
    if (Test-Path $brPath) {
        $bb = [System.Drawing.Bitmap]::FromFile($brPath)
        $cleanBr = [OpenTexBuilder]::StripGreySmoke($bb)
        $bb.Dispose()
        $cleanBr.Save($brPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $cleanBr.Dispose()
    }

    # 4. Golden Apple & Enchanted Golden Apple -> identical bright vanilla golden-yellow apple (CSS adds purple enchanted bg/glow!)
    $gaPath = Join-Path $itemsDir "golden_apple.png"
    if (Test-Path $gaPath) {
        $gb = [System.Drawing.Bitmap]::FromFile($gaPath)
        $brightGa = [OpenTexBuilder]::ComposeTintOverlay($gb, $null, 1.15, 1.12, 0.72)
        $gb.Dispose()
        $brightGa.Save($gaPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $brightGa.Save((Join-Path $itemsDir "enchanted_golden_apple.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:enchanted_golden_apple"] = "assets/sprites/items/enchanted_golden_apple.png"
        $brightGa.Dispose()
    }

    # 5. Warm Vanilla Oak Chest (instead of charcoal-dark chest)
    $chTop = [OpenTexBuilder]::DrawPixelGrid(@(
        "KKKKKKKKKKKKKK",
        "KOOOOOOOOOOOOK",
        "KOLLLLLLLLLLOK",
        "KOLOOOOOOOOLOK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KOLLLLLLLLLLOK",
        "KOOOOOOOOOOOOK",
        "KKKKKKKKKKKKKK"
    ), @{ K=Hx "3b220c"; O=Hx "b87928"; L=Hx "d99b42"; D=Hx "8a5617" })
    $chSide = [OpenTexBuilder]::DrawPixelGrid(@(
        "KKKKKKKKKKKKKK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KKKKKKKKKKKKKK",
        "KOOOOOSSOOOOOK",
        "KOOOOOSWOOOOOK",
        "KOOOOOSSOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KKKKKKKKKKKKKK"
    ), @{ K=Hx "3b220c"; O=Hx "b87928"; D=Hx "8a5617"; S=Hx "c2c8d1"; W=Hx "ffffff" })
    $chPlain = [OpenTexBuilder]::DrawPixelGrid(@(
        "KKKKKKKKKKKKKK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KKKKKKKKKKKKKK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KOOOOOOOOOOOOK",
        "KODDDDDDDDDDOK",
        "KOOOOOOOOOOOOK",
        "KKKKKKKKKKKKKK"
    ), @{ K=Hx "3b220c"; O=Hx "b87928"; D=Hx "8a5617" })
    $chIso = [OpenTexBuilder]::RenderIsoCube($chTop, $chSide, $chPlain, 1, 1, 1, 1, 1, 1, 0)
    $chIso.Save((Join-Path $itemsDir "chest.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:chest"] = "assets/sprites/items/chest.png"
    $chIso.Dispose(); $chTop.Dispose(); $chSide.Dispose(); $chPlain.Dispose()

    # 6. Vanilla-Colored 3/4-Height 3D Enchanting Table (deep obsidian + crimson cloth + cyan diamonds + open book!)
    $etTop = [OpenTexBuilder]::DrawPixelGrid(@(
        "OODDOOOOOOOODDOO",
        "OODDOOOOOOOODDOO",
        "OORRRRRRRRRRRROO",
        "OORRRRRRRRRRRROO",
        "OORRRBBBBBBBRROO",
        "OORRRBPWWWPBRROO",
        "OORRRBPWPPWBRROO",
        "OORRRBPWWWPBRROO",
        "OORRRBBBBBBBRROO",
        "OORRRRRRRRRRRROO",
        "OORRRRRRRRRRRROO",
        "OORRRRRRRRRRRROO",
        "OORRRRRRRRRRRROO",
        "OORRRRRRRRRRRROO",
        "OODDOOOOOOOODDOO",
        "OODDOOOOOOOODDOO"
    ), @{ O=Hx "160d24"; D=Hx "4ef2e8"; R=Hx "c41f25"; B=Hx "7d4b26"; W=Hx "f5f0dc"; P=Hx "d4cbb0" })
    $etSide = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        "................",
        "................",
        "................",
        "OODDRRRRRRRRDDOO",
        "OODDRRCCCCRRDDOO",
        "OOOOOORRRROOOOOO",
        "OOOOOORCCROOOOOO",
        "OOOOOOOOOOOOOOOP",
        "OOOPOOOOOOOOOOOO",
        "OOOOOOOOOOOPOOOO",
        "OOOOOOOPOOOOOOOO",
        "OOOPOOOOOOOOOOOO",
        "OOOOOOOOOOOOOOOP",
        "OOOOOOOPOOOOOOOO",
        "OOOOOOOOOOOOOOOO"
    ), @{ O=Hx "160d24"; P=Hx "2f1c45"; D=Hx "4ef2e8"; R=Hx "c41f25"; C=Hx "8c1419" })
    $etIso = [OpenTexBuilder]::RenderIsoBox($etTop, $etSide, $etSide, 1, 1, 1, 1, 1, 1, 0, 0.75)
    $etIso.Save((Join-Path $itemsDir "enchanting_table.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:enchanting_table"] = "assets/sprites/items/enchanting_table.png"
    $etIso.Dispose(); $etTop.Dispose(); $etSide.Dispose()

    # 7. Vanilla-Colored 3D Beacon (luminous cyan glass cube + glowing icy-white core + obsidian base!)
    $bcTop = [OpenTexBuilder]::DrawPixelGrid(@(
        "GGGGGGGGGGGGGGGG",
        "GLLCCCCCCCCCCLLG",
        "GLCCBBBBBBBBCCLG",
        "GLCBWWWWWWWWBCLG",
        "GLCBWCCCCCCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCCCCCCWBCLG",
        "GLCBWWWWWWWWBCLG",
        "GLCCBBBBBBBBCCLG",
        "GLLCCCCCCCCCCLLG",
        "GGGGGGGGGGGGGGGG"
    ), @{ G=Hx "b5f5ff"; L=Hx "7ce6fa"; C=Hx "38c5e8"; B=Hx "1f9ec4"; W=Hx "e6fdff" })
    $bcSide = [OpenTexBuilder]::DrawPixelGrid(@(
        "GGGGGGGGGGGGGGGG",
        "GLLCCCCCCCCCCLLG",
        "GLCCBBBBBBBBCCLG",
        "GLCBWWWWWWWWBCLG",
        "GLCBWCCCCCCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCWWWWCWBCLG",
        "GLCBWCCCCCCWBCLG",
        "GLCBWWWWWWWWBCLG",
        "GLCCBBBBBBBBCCLG",
        "GGOOOOOOOOOOOOGG",
        "GOOOPOOOOOPOOOOG",
        "GOOOOOOOOOOOOOOG",
        "GGGGGGGGGGGGGGGG"
    ), @{ G=Hx "a6f0ff"; L=Hx "6cdcf5"; C=Hx "30b8db"; B=Hx "1b8db3"; W=Hx "e0fcff"; O=Hx "160d24"; P=Hx "352052" })
    $bcIso = [OpenTexBuilder]::RenderIsoCube($bcTop, $bcSide, $bcSide, 1, 1, 1, 1, 1, 1, 0)
    $bcIso.Save((Join-Path $itemsDir "beacon.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:beacon"] = "assets/sprites/items/beacon.png"
    $bcIso.Dispose(); $bcTop.Dispose(); $bcSide.Dispose()

    # 8. Vanilla-Colored 3D Respawn Anchor (deep dark obsidian + radiant gold charged top + crisp purple portal eyes)
    $raTop = [OpenTexBuilder]::DrawPixelGrid(@(
        "OOOOOOOOOOOOOOOO",
        "OOPOOOOOOOOOOPOO",
        "OOYYYYYYYYYYYYOO",
        "OOYGGGGGGGGGGYOO",
        "OOYGYYYYYYYYGYOO",
        "OOYGYWWWWWWYGYOO",
        "OOYGYWYWWYWYGYOO",
        "OOYGYWYYYYWYGYOO",
        "OOYGYWYYYYWYGYOO",
        "OOYGYWYWWYWYGYOO",
        "OOYGYWWWWWWYGYOO",
        "OOYGYYYYYYYYGYOO",
        "OOYGGGGGGGGGGYOO",
        "OOYYYYYYYYYYYYOO",
        "OOPOOOOOOOOOOPOO",
        "OOOOOOOOOOOOOOOO"
    ), @{ O=Hx "120b1f"; P=Hx "5b21b6"; Y=Hx "f5bd1f"; G=Hx "c9840c"; W=Hx "fff49e" })
    $raSide = [OpenTexBuilder]::DrawPixelGrid(@(
        "OOOOOOOOOOOOOOOO",
        "OOLLLLLLLLLLLLOO",
        "OOLOOOOOOOOOOLOO",
        "OOLOOMMMMMMOOLOO",
        "OOLOMPPPPPPMLOOO",
        "OOLOMPWWWWPMOLOO",
        "OOLOMPWWWWPMOLOO",
        "OOLOMPPPPPPMLOOO",
        "OOLOOMMMMMMOOLOO",
        "OOLOOOOOOOOOOLOO",
        "OOLLLLLLLLLLLLOO",
        "OOPOOOOOOOOOOPOO",
        "OOOOOOQOOOOQOOOO",
        "OOQOOOOOOOOOOOQO",
        "OOOOQOOOOOOQOOOO",
        "OOOOOOOOOOOOOOOO"
    ), @{ O=Hx "120b1f"; L=Hx "2f1c47"; Q=Hx "4c1d95"; M=Hx "7e22ce"; P=Hx "a855f7"; W=Hx "f0d0ff" })
    $raIso = [OpenTexBuilder]::RenderIsoCube($raTop, $raSide, $raSide, 1, 1, 1, 1, 1, 1, 0)
    $raIso.Save((Join-Path $itemsDir "respawn_anchor.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:respawn_anchor"] = "assets/sprites/items/respawn_anchor.png"
    $raIso.Dispose(); $raTop.Dispose(); $raSide.Dispose()

    # 9. Refined Vanilla Totem of Undying, Vanilla-Plus Real Shield, Vanilla Rotten Flesh, Dragon Head, Banner, Anvil, Lectern
    $totemBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        ".....KKKKKK.....",
        "....KHHGGHHK....",
        "....KGBBBBGK....",
        "....KGEGGEGK....",
        "..KKKGGGGGGKKK..",
        ".KHHKGBGGBGKHHK.",
        ".KGAKGGGGGGKAGK.",
        "..KKKGBBBBGKKK..",
        "....KGAGGAGK....",
        "....KGGHHGGK....",
        "....KGAGGAGK....",
        ".....KGGGGK.....",
        "......KGGK......",
        ".......KK.......",
        "................"
    ), @{ K=Hx "734a06"; A=Hx "b57910"; B=Hx "cc8f16"; G=Hx "f2c22e"; H=Hx "fff085"; E=Hx "2be854" })
    $totemBmp.Save((Join-Path $itemsDir "totem_of_undying.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:totem_of_undying"] = "assets/sprites/items/totem_of_undying.png"
    $totemBmp.Dispose()

    $vpShield = [OpenTexBuilder]::LoadRaw($vpArchive, "assets/minecraft/textures/entity/shield_base_nopattern.png")
    if ($vpShield) {
        $shieldBmp = [OpenTexBuilder]::RenderShieldSprite($vpShield)
        $shieldBmp.Save((Join-Path $itemsDir "shield.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:shield"] = "assets/sprites/items/shield.png"
        $shieldBmp.Dispose(); $vpShield.Dispose()
    }

    # Painterly vanilla-style Rotten Flesh (organic tattered hanging flesh cut, terracotta shading, sinew marbling & earthy olive rot)
    $rfBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        "......DDDD......",
        "....DDLLMMRD....",
        "...DLLBBLLMRD...",
        "...DLBMMLMGGD...",
        "..DDMMLLGGOGD...",
        "..DMLMMGGOMRD...",
        "..DMMLLMBMDDD...",
        "..DRMMMLLMDD....",
        "...DRDDLMGGD....",
        "....DD.DGOGD....",
        ".......DMRD.....",
        ".......DRD......",
        "........DD......",
        "................",
        "................"
    ), @{ D=Hx "541e11"; R=Hx "782b18"; M=Hx "9c3d22"; L=Hx "bd5732"; B=Hx "d99b73"; G=Hx "5e7d2e"; O=Hx "83a642" })
    $rfBmp.Save((Join-Path $itemsDir "rotten_flesh.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:rotten_flesh"] = "assets/sprites/items/rotten_flesh.png"
    $rfBmp.Dispose()

    $dragonBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        "...HH......HH...",
        "...HH......HH...",
        "..KDDDDDDDDDDK..",
        "..KDCCCCCCCCDK..",
        "..KDCKCCCCKCDK..",
        "..KDMPCCCCPMDK..",
        "..KDMMCCCCMMDK..",
        "..KDCCCCCCCCDK..",
        "...KDDCCCCDDK...",
        "...KDCKCCKCDK...",
        "...KDCCCCCCDK...",
        "....KDDDDDDK....",
        ".....KKKKKK.....",
        "................",
        "................"
    ), @{ K=Hx "0d0b12"; D=Hx "1e1b26"; C=Hx "302c3b"; H=Hx "6a6578"; M=Hx "d946ef"; P=Hx "f5b8ff" })
    $dragonBmp.Save((Join-Path $itemsDir "dragon_head.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:dragon_head"] = "assets/sprites/items/dragon_head.png"
    $dragonBmp.Dispose()

    # Unmistakable Pillager Raid Captain Ominous Banner (oak crossbar + cyan/grey/charcoal Pillager face + pole)
    $bannerBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        "..WWWWWWWWWWWW..",
        "...KCCCCCCCCK...",
        "...KCLGGGGCLK...",
        "...KBBBBBBBBK...",
        "...KWEGBBGEWK...",
        "...KGGDDDDGGK...",
        "...KCGDDDDGCK...",
        "...KBBDDDDDBK...",
        "...KCLGGGGCLK...",
        "...KBBBBBBBBK...",
        "...KCCCCCCCCK...",
        "...KKKKKKKKKK...",
        ".......WW.......",
        ".......WW.......",
        ".......WW......."
    ), @{ K=Hx "14171c"; W=Hx "9c6f38"; C=Hx "2eb8b0"; L=Hx "c2ccd4"; G=Hx "8a949e"; D=Hx "525b63"; B=Hx "232830"; E=Hx "2de09d" })
    $bannerBmp.Save((Join-Path $itemsDir "ominous_banner.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:ominous_banner"] = "assets/sprites/items/ominous_banner.png"
    $bannerBmp.Dispose()

    # All 16 colored survival banners
    $bannerCols = [ordered]@{
        "white" = @("f2f4f7","d4d9e0"); "orange" = @("f27f24","c75f12"); "magenta" = @("c74ebd","993491"); "light_blue" = @("58b4e8","3a8ec2");
        "yellow" = @("f5d236","c9a51c"); "lime" = @("7cc92c","589c19"); "pink" = @("f28db0","cc668a"); "gray" = @("4d5259","32363b");
        "light_gray" = @("9ea3a8","777c82"); "cyan" = @("1a949c","116c73"); "purple" = @("8632bd","611f8f"); "blue" = @("394bb3","243285");
        "brown" = @("7d4f2c","59361c"); "green" = @("557322","3b5214"); "red" = @("b52b26","871c18"); "black" = @("222429","121417")
    }
    foreach ($kv in $bannerCols.GetEnumerator()) {
        $bSpr = [OpenTexBuilder]::RenderBannerSprite((Hx $kv.Value[0]), (Hx $kv.Value[1]))
        $bSpr.Save((Join-Path $itemsDir "$($kv.Key)_banner.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $bSpr.Dispose()
        $manifest.items["minecraft:$($kv.Key)_banner"] = "assets/sprites/items/$($kv.Key)_banner.png"
    }

    $portalBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "..OOOOOOOOOOOO..",
        ".OOOPOOOOOOPOOO.",
        ".OOPPPPPPPPPPOO.",
        ".OOPMMLLLLMMPOO.",
        ".OOPMLWWWWLMPOO.",
        ".OOPMLWLLWLMPOO.",
        ".OOPMLWWWWLMPOO.",
        ".OOPMMLLLLMMPOO.",
        ".OOPMLWWWWLMPOO.",
        ".OOPMLWLLWLMPOO.",
        ".OOPMLWWWWLMPOO.",
        ".OOPMMLLLLMMPOO.",
        ".OOPPPPPPPPPPOO.",
        ".OOOPOOOOOOPOOO.",
        "..OOOOOOOOOOOO..",
        "................"
    ), @{ O=Hx "1a1026"; P=Hx "6b1fa8"; M=Hx "9333ea"; L=Hx "c084fc"; W=Hx "f0d4ff" })
    $portalBmp.Save((Join-Path $itemsDir "nether_portal.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:nether_portal"] = "assets/sprites/items/nether_portal.png"
    $portalBmp.Dispose()

    # True 3D Isometric Dark-Iron Anvils (anvil, chipped_anvil, damaged_anvil) from Fresh Textures!
    $anvBody = Pick-BlockTex @("anvil","iron_block")
    foreach ($an in @(@{ id="anvil"; top="anvil_top" }, @{ id="chipped_anvil"; top="chipped_anvil_top" }, @{ id="damaged_anvil"; top="damaged_anvil_top" })) {
        $anvTop = Pick-BlockTex @($an.top, "anvil_top", "anvil")
        if ($anvBody -and $anvTop) {
            $isoA = [OpenTexBuilder]::RenderIsoAnvil($anvBody, $anvTop)
            $isoA.Save((Join-Path $itemsDir "$($an.id).png"), [System.Drawing.Imaging.ImageFormat]::Png)
            $manifest.items["minecraft:$($an.id)"] = "assets/sprites/items/$($an.id).png"
            $isoA.Dispose(); $anvTop.Dispose()
        }
    }
    if ($anvBody) { $anvBody.Dispose() }

    $lecternBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "................",
        "...KKKKKKKKKK...",
        "..KLLWWWWWWLLK..",
        "..KLWWPWWPWWLK..",
        "..KLWWWWWWWWLK..",
        "..KLLLLLLLLLLK..",
        "...KKDDDDDDKK...",
        ".....KLLLLK.....",
        ".....KLDDLK.....",
        ".....KLDDLK.....",
        "....KKLLLLKK....",
        "...KLLLLLLLLK...",
        "..KDDDDDDDDDDK..",
        "..KKKKKKKKKKKK..",
        "................",
        "................"
    ), @{ K=Hx "3d2814"; L=Hx "c9a263"; D=Hx "8f6938"; W=Hx "f5f0dc"; P=Hx "cfc5a7" })
    $lecternBmp.Save((Join-Path $itemsDir "lectern.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $manifest.items["minecraft:lectern"] = "assets/sprites/items/lectern.png"
    $lecternBmp.Dispose()

    # Player head from our original vanilla Steve face
    $stevePath = Join-Path $SpritesOut "player\steve.png"
    if (Test-Path $stevePath) {
        $sb = [System.Drawing.Bitmap]::FromFile($stevePath)
        $ph = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        for ($y = 0; $y -lt 8; $y++) {
            for ($x = 0; $x -lt 8; $x++) {
                $c = $sb.GetPixel(6 + $x, 2 + $y)
                $ph.SetPixel($x * 2, $y * 2, $c); $ph.SetPixel($x * 2 + 1, $y * 2, $c)
                $ph.SetPixel($x * 2, $y * 2 + 1, $c); $ph.SetPixel($x * 2 + 1, $y * 2 + 1, $c)
            }
        }
        $ph.Save((Join-Path $itemsDir "player_head.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.items["minecraft:player_head"] = "assets/sprites/items/player_head.png"
        $ph.Dispose(); $sb.Dispose()
    }

    # E3. ALL 33 Hostile Mobs & ALL 19 Breedable Animals (Pixel Perfection Legacy primary for serious vanilla faces, SHA-256 verified!)
    function Pick-EntityTex([string[]]$relPaths) {
        foreach ($rp in $relPaths) {
            $full = "assets/minecraft/textures/entity/$rp"
            $e = $ppArchive.GetEntry($full)
            if ($e -and (Is-SafeEntry $e)) { return [OpenTexBuilder]::LoadRaw($ppArchive, $full) }
        }
        foreach ($rp in $relPaths) {
            $full = "assets/minecraft/textures/entity/$rp"
            $e = $vpArchive.GetEntry($full)
            if ($e -and (Is-SafeEntry $e)) { return [OpenTexBuilder]::LoadRaw($vpArchive, $full) }
        }
        return $null
    }

    function Save-Mob([string]$id, [System.Drawing.Bitmap]$bmp) {
        if (-not $bmp) { return }
        $bmp.Save((Join-Path $mobsDir "$id.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.mobs["minecraft:$id"] = "assets/sprites/mobs/$id.png"
        $bmp.Dispose()
    }
    function Save-Animal([string]$id, [System.Drawing.Bitmap]$bmp) {
        if (-not $bmp) { return }
        $bmp.Save((Join-Path $animalsDir "$id.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.animals["minecraft:$id"] = "assets/sprites/animals/$id.png"
        $bmp.Dispose()
    }

    # --- 33 Hostile Mobs (Monsters Hunted) ---
    foreach ($sm in @(
        @{ id="creeper";         p=@("creeper/creeper.png");         r=@(8,8,8,8); ov=$null; ox=-1; oy=-1; ox2=-1; oy2=-1 },
        @{ id="zombie";          p=@("zombie/zombie.png");           r=@(8,8,8,8); ov=$null; ox=-1; oy=-1; ox2=-1; oy2=-1 },
        @{ id="skeleton";        p=@("skeleton/skeleton.png");       r=@(8,8,8,8); ov=$null; ox=-1; oy=-1; ox2=-1; oy2=-1 },
        @{ id="husk";            p=@("zombie/husk.png");             r=@(8,8,8,8); ov=@("zombie/husk.png"); ox=40; oy=8; ox2=-1; oy2=-1 },
        @{ id="drowned";         p=@("zombie/drowned.png");          r=@(8,8,8,8); ov=@("zombie/drowned_outer_layer.png"); ox=8; oy=8; ox2=40; oy2=8 },
        @{ id="stray";           p=@("skeleton/stray.png");          r=@(8,8,8,8); ov=@("skeleton/stray_overlay.png"); ox=8; oy=8; ox2=40; oy2=8 },
        @{ id="spider";          p=@("spider/spider.png");           r=@(40,12,8,8); ov=@("spider/spider_eyes.png"); ox=40; oy=12; ox2=-1; oy2=-1 },
        @{ id="enderman";        p=@("enderman/enderman.png");       r=@(8,8,8,8); ov=@("enderman/enderman_eyes.png"); ox=8; oy=8; ox2=-1; oy2=-1 },
        @{ id="wither_skeleton"; p=@("skeleton/wither_skeleton.png"); r=@(8,8,8,8); ov=$null; ox=-1; oy=-1; ox2=-1; oy2=-1 }
    )) {
        $bt = Pick-EntityTex $sm.p
        $ot = if ($sm.ov) { Pick-EntityTex $sm.ov } else { $null }
        if ($bt) {
            Save-Mob $sm.id ([OpenTexBuilder]::RenderSimpleFace($bt, $sm.r[0], $sm.r[1], $sm.r[2], $sm.r[3], $ot, $sm.ox, $sm.oy, $sm.ox2, $sm.oy2))
            $bt.Dispose(); if ($ot) { $ot.Dispose() }
        }
    }
    # Cave Spider -> distinct deep vanilla ocean-teal body + glowing red eyes!
    $csB = Pick-EntityTex @("spider/cave_spider.png")
    $csE = Pick-EntityTex @("spider/spider_eyes.png")
    if ($csB) {
        $mini = New-Object System.Drawing.Bitmap(8, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($mini, $csB, 40, 12, 8, 8, 0, 0, 0.40, 0.92, 1.05)
        if ($csE) { [OpenTexBuilder]::Blit($mini, $csE, 40, 12, 8, 8, 0, 0, 1, 1, 1) }
        Save-Mob "cave_spider" ([OpenTexBuilder]::FitCanvas32($mini))
        $mini.Dispose(); $csB.Dispose(); if ($csE) { $csE.Dispose() }
    }
    # Blaze -> iconic fiery golden-yellow Blaze head with glowing white-yellow eyes!
    $blazeBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        "OYYYYYYO",
        "YGGGGGGY",
        "YGLYYLGY",
        "YOKWWKOY",
        "YOWYYWOY",
        "OOGGGGOO",
        "ODDDDDDO",
        "OOODDOOO"
    ), @{ O=Hx "b54809"; D=Hx "8a2f06"; G=Hx "f5a316"; Y=Hx "ffd438"; L=Hx "ffeb7a"; K=Hx "3b1704"; W=Hx "fff9d6" })
    Save-Mob "blaze" ([OpenTexBuilder]::FitCanvas32($blazeBmp)); $blazeBmp.Dispose()

    $t = Pick-EntityTex @("ghast/ghast.png")
    if ($t) {
        $gs = [Math]::Max(1, [int]($t.Width / 64))
        Save-Mob "ghast" ([OpenTexBuilder]::RenderSimpleFace($t, (16 * $gs), (16 * $gs), (16 * $gs), (16 * $gs), $null, -1, -1, -1, -1))
        $t.Dispose()
    }
    $t = Pick-EntityTex @("illager/vex.png")
    if ($t) {
        if ($t.Width -le 32) { Save-Mob "vex" ([OpenTexBuilder]::RenderSimpleFace($t, 5, 5, 5, 5, $null, -1, -1, -1, -1)) }
        else { Save-Mob "vex" ([OpenTexBuilder]::RenderSimpleFace($t, 8, 8, 8, 8, $null, -1, -1, -1, -1)) }
        $t.Dispose()
    }
    $t = Pick-EntityTex @("slime/slime.png"); if ($t) { Save-Mob "slime" ([OpenTexBuilder]::RenderSlimeFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("slime/magmacube.png"); if ($t) { Save-Mob "magma_cube" ([OpenTexBuilder]::RenderMagmaFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("piglin/piglin.png"); if ($t) { Save-Mob "piglin" ([OpenTexBuilder]::RenderPiglinFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("piglin/zombified_piglin.png"); if ($t) { Save-Mob "zombified_piglin" ([OpenTexBuilder]::RenderPiglinFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("hoglin/hoglin.png"); if ($t) { Save-Mob "hoglin" ([OpenTexBuilder]::RenderHoglinFace($t)); Save-Animal "hoglin" ([OpenTexBuilder]::RenderHoglinFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("hoglin/zoglin.png"); if ($t) { Save-Mob "zoglin" ([OpenTexBuilder]::RenderHoglinFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("silverfish/silverfish.png"); if ($t) { Save-Mob "silverfish" ([OpenTexBuilder]::RenderSilverfishFace($t)); $t.Dispose() }
    # Ender Dragon -> crisp charcoal-black dragon face with glowing magenta eyes & silver horns!
    $edPath = Join-Path $itemsDir "dragon_head.png"
    if (Test-Path $edPath) {
        $edB = [System.Drawing.Bitmap]::FromFile($edPath)
        Save-Mob "ender_dragon" ([OpenTexBuilder]::FitCanvas32($edB)); $edB.Dispose()
    }
    $t = Pick-EntityTex @("endermite/endermite.png","endermite.png"); if ($t) { Save-Mob "endermite" ([OpenTexBuilder]::RenderEndermiteFace($t)); $t.Dispose() }
    # Shulker -> Vanilla-Plus's crisp purple shell + yellow peeking face!
    $t = [OpenTexBuilder]::LoadRaw($vpArchive, "assets/minecraft/textures/entity/shulker/shulker.png")
    if (-not $t) { $t = Pick-EntityTex @("shulker/shulker.png") }
    if ($t) { Save-Mob "shulker" ([OpenTexBuilder]::RenderShulkerFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("wither/wither.png"); if ($t) { Save-Mob "wither" ([OpenTexBuilder]::RenderWitherFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("phantom/phantom.png"); $te = Pick-EntityTex @("phantom/phantom_eyes.png")
    if ($t) { Save-Mob "phantom" ([OpenTexBuilder]::RenderPhantomFace($t, $te)); $t.Dispose(); if ($te) { $te.Dispose() } }
    $t = Pick-EntityTex @("guardian/guardian.png"); if ($t) { Save-Mob "guardian" ([OpenTexBuilder]::RenderGuardianFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("guardian/guardian_elder.png"); if ($t) { Save-Mob "elder_guardian" ([OpenTexBuilder]::RenderGuardianFace($t)); $t.Dispose() }
    $t = Pick-EntityTex @("zombie_villager/zombie_villager.png"); if ($t) { Save-Mob "zombie_villager" ([OpenTexBuilder]::RenderIllagerFace($t, $false, $false)); $t.Dispose() }
    $t = Pick-EntityTex @("witch/witch.png"); if ($t) { Save-Mob "witch" ([OpenTexBuilder]::RenderIllagerFace($t, $false, $true)); $t.Dispose() }
    $t = Pick-EntityTex @("illager/pillager.png"); if ($t) { Save-Mob "pillager" ([OpenTexBuilder]::RenderIllagerFace($t, $false, $false)); $t.Dispose() }
    $t = Pick-EntityTex @("illager/vindicator.png"); if ($t) { Save-Mob "vindicator" ([OpenTexBuilder]::RenderIllagerFace($t, $false, $false)); $t.Dispose() }
    $t = Pick-EntityTex @("illager/evoker.png"); if ($t) { Save-Mob "evoker" ([OpenTexBuilder]::RenderIllagerFace($t, $true, $false)); $t.Dispose() }
    $t = Pick-EntityTex @("illager/ravager.png"); if ($t) { Save-Mob "ravager" ([OpenTexBuilder]::RenderRavagerFace($t)); $t.Dispose() }

    # --- 19 Breedable Animals (Two by Two) ---
    $t = Pick-EntityTex @("pig/pig_temperate.png","pig/pig.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(8, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 8, 8, 8, 8, 0, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 17, 17, 4, 3, 2, 4, 1, 1, 1)
        Save-Animal "pig" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    $t = Pick-EntityTex @("sheep/sheep.png"); $tf = Pick-EntityTex @("sheep/sheep_fur.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(8, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        if ($tf) { [OpenTexBuilder]::Blit($m, $tf, 7, 7, 8, 8, 0, 0, 1, 1, 1) }
        [OpenTexBuilder]::Blit($m, $t, 8, 8, 6, 6, 1, 1, 1, 1, 1)
        Save-Animal "sheep" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose(); if ($tf) { $tf.Dispose() }
    }
    $t = Pick-EntityTex @("chicken/chicken_temperate.png","chicken/chicken.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(6, 7, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 3, 3, 4, 6, 1, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 16, 2, 4, 2, 1, 3, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 16, 6, 2, 2, 2, 5, 1, 1, 1)
        Save-Animal "chicken" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    foreach ($cw in @(@{ id="cow"; p=@("cow/cow_temperate.png","cow/cow.png") }, @{ id="mooshroom"; p=@("cow/mooshroom_red.png") })) {
        $t = Pick-EntityTex $cw.p
        if ($t) {
            $m = New-Object System.Drawing.Bitmap(10, 9, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            [OpenTexBuilder]::Blit($m, $t, 6, 6, 8, 8, 1, 1, 1, 1, 1)
            [OpenTexBuilder]::Blit($m, $t, 23, 1, 1, 3, 0, 0, 1, 1, 1)
            [OpenTexBuilder]::Blit($m, $t, 23, 1, 1, 3, 9, 0, 1, 1, 1)
            Save-Animal $cw.id ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
        }
    }
    $t = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/cat/cat_tabby.png")
    if ($t) { $cf = [OpenTexBuilder]::RenderCatFace($t); Save-Animal "cat" ([OpenTexBuilder]::FitCanvas32($cf)); $cf.Dispose(); $t.Dispose() }
    $t = [OpenTexBuilder]::LoadRaw($ppArchive, "assets/minecraft/textures/entity/cat/ocelot.png")
    if ($t) { $cf = [OpenTexBuilder]::RenderCatFace($t); Save-Animal "ocelot" ([OpenTexBuilder]::FitCanvas32($cf)); $cf.Dispose(); $t.Dispose() }
    $t = Pick-EntityTex @("wolf/wolf.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(6, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 17, 15, 2, 2, 0, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 17, 15, 2, 2, 4, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 4, 4, 6, 6, 0, 2, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 4, 14, 3, 3, 1, 5, 1, 1, 1)
        Save-Animal "wolf" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    $t = Pick-EntityTex @("fox/fox.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(8, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 9, 2, 2, 2, 0, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 16, 2, 2, 2, 6, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 7, 11, 8, 6, 0, 2, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 9, 21, 4, 2, 2, 6, 1, 1, 1)
        Save-Animal "fox" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    $t = Pick-EntityTex @("rabbit/rabbit_brown.png","rabbit/brown.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(10, 12, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 5, 16, 2, 5, 1, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 10, 16, 2, 5, 7, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 3, 20, 10, 6, 0, 5, 1, 1, 1)
        Save-Animal "rabbit" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    # Bee -> bright iconic golden-yellow & dark-brown striped Minecraft Bee with cute blue-glint eyes!
    $beeBmp = [OpenTexBuilder]::DrawPixelGrid(@(
        ".K...K.",
        ".K...K.",
        "YYYYYYY",
        "YGYYYGY",
        "KCYGYCK",
        "KKYYYKK",
        "KKYYYKK",
        "YGGGGGY",
        "BBBBBBB"
    ), @{ Y=Hx "f5c22c"; G=Hx "d99918"; B=Hx "543814"; K=Hx "1c1712"; C=Hx "47d1e8" })
    Save-Animal "bee" ([OpenTexBuilder]::FitCanvas32($beeBmp)); $beeBmp.Dispose()
    foreach ($eq in @(@{ id="horse"; p=@("horse/horse_brown.png"); earH=3 }, @{ id="donkey"; p=@("horse/donkey.png"); earH=5 }, @{ id="mule"; p=@("horse/mule.png"); earH=5 })) {
        $t = Pick-EntityTex $eq.p
        if ($t) {
            $m = New-Object System.Drawing.Bitmap(7, 11, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            [OpenTexBuilder]::Blit($m, $t, 20, 17, 2, $eq.earH, 0, (5 - $eq.earH), 1, 1, 1)
            [OpenTexBuilder]::Blit($m, $t, 20, 17, 2, $eq.earH, 5, (5 - $eq.earH), 1, 1, 1)
            [OpenTexBuilder]::Blit($m, $t, 7, 20, 7, 5, 0, 3, 1, 1, 1)
            [OpenTexBuilder]::Blit($m, $t, 5, 30, 5, 4, 1, 7, 1, 1, 1)
            Save-Animal $eq.id ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
        }
    }
    $t = Pick-EntityTex @("llama/llama_creamy.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(8, 12, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 19, 2, 2, 3, 0, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 19, 2, 2, 3, 6, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 6, 20, 8, 9, 0, 3, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 9, 9, 4, 4, 2, 6, 1, 1, 1)
        Save-Animal "llama" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    $t = Pick-EntityTex @("panda/panda.png")
    if ($t) {
        $m = New-Object System.Drawing.Bitmap(15, 13, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        [OpenTexBuilder]::Blit($m, $t, 54, 7, 4, 4, 0, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 54, 7, 4, 4, 11, 0, 1, 1, 1)
        [OpenTexBuilder]::Blit($m, $t, 10, 16, 13, 10, 1, 3, 1, 1, 1)
        Save-Animal "panda" ([OpenTexBuilder]::FitCanvas32($m)); $m.Dispose(); $t.Dispose()
    }
    $t = Pick-EntityTex @("turtle/turtle.png")
    if ($t) { Save-Animal "turtle" ([OpenTexBuilder]::RenderSimpleFace($t, 9, 6, 6, 5, $null, -1, -1, -1, -1)); $t.Dispose() }
    $t = Pick-EntityTex @("strider/strider.png")
    if ($t) { Save-Animal "strider" ([OpenTexBuilder]::RenderSimpleFace($t, 16, 16, 16, 14, $null, -1, -1, -1, -1)); $t.Dispose() }

    # E3b. ALL 47 Textured 3D Minecraft Biome Dioramas (42 Overworld + 5 Nether) from Open-Licensed Textures!
    function Pick-AnyBlockTex([string[]]$names) {
        foreach ($n in $names) {
            $p = "assets/minecraft/textures/block/$n.png"
            $e = $ftArchive.GetEntry($p)
            if ($e -and (Is-SafeEntry $e)) { return [OpenTexBuilder]::LoadFirstSquare($ftArchive, $p) }
        }
        foreach ($n in $names) {
            $p = "assets/minecraft/textures/block/$n.png"
            $e = $ppArchive.GetEntry($p)
            if ($e -and (Is-SafeEntry $e)) { return [OpenTexBuilder]::LoadFirstSquare($ppArchive, $p) }
        }
        return $null
    }
    function Tint-Copy([System.Drawing.Bitmap]$src, [double]$r, [double]$g, [double]$b) {
        return [OpenTexBuilder]::ComposeTintOverlay($src, $null, $r, $g, $b)
    }
    function Save-Biome([string]$id, [System.Drawing.Bitmap]$bmp) {
        if (-not $bmp) { return }
        $bmp.Save((Join-Path $biomesDir "$id.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $manifest.biomes["minecraft:$id"] = "assets/sprites/biomes/$id.png"
        $bmp.Dispose()
    }

    # Pre-load reusable biome terrain & feature textures
    $bTex = @{}
    foreach ($tn in @(
        'grass_block_top','grass_block_side','grass_block_side_overlay','grass_block_snow','snow','dirt','coarse_dirt',
        'sand','sandstone','red_sand','stone','emerald_ore','gravel','podzol_top','podzol_side','mycelium_top','mycelium_side',
        'terracotta','orange_terracotta','red_terracotta','yellow_terracotta','ice','packed_ice','blue_ice',
        'netherrack','crimson_nylium','crimson_nylium_side','warped_nylium','warped_nylium_side','soul_sand','basalt_top','basalt_side','blackstone',
        'prismarine','dark_prismarine','water_still','birch_log','melon_top','melon_side','cactus_side',
        'oak_sapling','birch_sapling','dark_oak_sapling','spruce_sapling','acacia_sapling','jungle_sapling',
        'dead_bush','poppy','blue_orchid','red_mushroom','brown_mushroom',
        'crimson_fungus','warped_fungus','soul_fire_0','fire_0','kelp','brain_coral','sugar_cane','sweet_berry_bush_stage3'
    )) {
        $bTex[$tn] = Pick-AnyBlockTex @($tn)
    }
    $bambooItemPath = Join-Path $itemsDir "bamboo.png"
    $bBamboo = if (Test-Path $bambooItemPath) { [System.Drawing.Bitmap]::FromFile($bambooItemPath) } else { Pick-AnyBlockTex @('bamboo_stalk') }
    $bMelon  = [OpenTexBuilder]::RenderIsoCube($bTex['melon_top'], $bTex['melon_side'], $bTex['melon_side'], 1, 1, 1, 1, 1, 1, 0)

    # Helper to make biome-tinted grass top & side pair
    function Make-GrassPair([double]$r, [double]$g, [double]$b) {
        $top = Tint-Copy $bTex['grass_block_top'] $r $g $b
        $side = [OpenTexBuilder]::MakeTintedGrassSide($bTex['grass_block_side'], $bTex['grass_block_side_overlay'], $r, $g, $b)
        return @($top, $side)
    }
    $gPlains = Make-GrassPair 0.56 0.84 0.36
    $gForest = Make-GrassPair 0.46 0.76 0.33
    $gBirch  = Make-GrassPair 0.54 0.82 0.42
    $gDark   = Make-GrassPair 0.32 0.56 0.24
    $gSwamp  = Make-GrassPair 0.44 0.52 0.28
    $gTaiga  = Make-GrassPair 0.44 0.68 0.48
    $gSavan  = Make-GrassPair 0.78 0.74 0.34
    $gJungle = Make-GrassPair 0.34 0.88 0.22

    $wWarm   = Tint-Copy $bTex['water_still'] 0.28 0.88 0.96
    $wLuke   = Tint-Copy $bTex['water_still'] 0.26 0.72 0.95
    $wDeepL  = Tint-Copy $bTex['water_still'] 0.14 0.44 0.76
    $wCold   = Tint-Copy $bTex['water_still'] 0.24 0.38 0.88
    $wDeepC  = Tint-Copy $bTex['water_still'] 0.12 0.20 0.56
    $wRiver  = Tint-Copy $bTex['water_still'] 0.26 0.52 0.92
    $wArctic = Tint-Copy $bTex['water_still'] 0.22 0.38 0.78
    $bCactus = [OpenTexBuilder]::RenderIsoCube($bTex['cactus_side'], $bTex['cactus_side'], $bTex['cactus_side'], 1, 1, 1, 1, 1, 1, 1)

    # --- 5 Nether Biomes (Hot Tourist Destinations) ---
    Save-Biome "nether_wastes"     ([OpenTexBuilder]::RenderBiomeBlock($bTex['netherrack'], $bTex['netherrack'], $null, "flat_feat", $bTex['fire_0'], 1, 1, 1))
    Save-Biome "crimson_forest"    ([OpenTexBuilder]::RenderBiomeBlock($bTex['crimson_nylium'], $bTex['crimson_nylium_side'], $null, "flat_feat", $bTex['crimson_fungus'], 1, 1, 1))
    Save-Biome "warped_forest"     ([OpenTexBuilder]::RenderBiomeBlock($bTex['warped_nylium'], $bTex['warped_nylium_side'], $null, "flat_feat", $bTex['warped_fungus'], 1, 1, 1))
    Save-Biome "basalt_deltas"     ([OpenTexBuilder]::RenderBiomeBlock($bTex['basalt_top'], $bTex['basalt_side'], $bTex['blackstone'], "basalt", $null, 1, 1, 1))
    Save-Biome "soul_sand_valley"  ([OpenTexBuilder]::RenderBiomeBlock($bTex['soul_sand'], $bTex['soul_sand'], $null, "flat_feat", $bTex['soul_fire_0'], 1, 1, 1))

    # --- 42 Overworld Biomes (Adventuring Time) ---
    Save-Biome "plains"                  ([OpenTexBuilder]::RenderBiomeBlock($gPlains[0], $gPlains[1], $null, "flat_feat", $bTex['poppy'], 1, 1, 1))
    Save-Biome "forest"                  ([OpenTexBuilder]::RenderBiomeBlock($gForest[0], $gForest[1], $null, "flat_feat", $bTex['oak_sapling'], 1, 1, 1))
    Save-Biome "wooded_hills"            ([OpenTexBuilder]::RenderBiomeBlock($gForest[0], $gForest[1], $null, "hill", $bTex['oak_sapling'], 1, 1, 1))
    Save-Biome "birch_forest"            ([OpenTexBuilder]::RenderBiomeBlock($gBirch[0],  $bTex['birch_log'], $null, "flat_feat", $bTex['birch_sapling'], 1, 1, 1))
    Save-Biome "birch_forest_hills"      ([OpenTexBuilder]::RenderBiomeBlock($gBirch[0],  $bTex['birch_log'], $null, "hill", $bTex['birch_sapling'], 1, 1, 1))
    Save-Biome "dark_forest"             ([OpenTexBuilder]::RenderBiomeBlock($gDark[0],   $gDark[1],   $null, "flat_feat", $bTex['dark_oak_sapling'], 1, 1, 1))
    Save-Biome "swamp"                   ([OpenTexBuilder]::RenderBiomeBlock($gSwamp[0],  $gSwamp[1],  $null, "flat_feat", $bTex['blue_orchid'], 1, 1, 1))
    Save-Biome "taiga"                   ([OpenTexBuilder]::RenderBiomeBlock($gTaiga[0],  $gTaiga[1],  $null, "flat_feat", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "taiga_hills"             ([OpenTexBuilder]::RenderBiomeBlock($gTaiga[0],  $gTaiga[1],  $null, "hill", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "giant_tree_taiga"        ([OpenTexBuilder]::RenderBiomeBlock($bTex['podzol_top'], $bTex['podzol_side'], $null, "flat_feat", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "giant_tree_taiga_hills"  ([OpenTexBuilder]::RenderBiomeBlock($bTex['podzol_top'], $bTex['podzol_side'], $null, "hill", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "snowy_taiga"             ([OpenTexBuilder]::RenderBiomeBlock($bTex['snow'], $bTex['grass_block_snow'], $null, "flat_feat", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "snowy_taiga_hills"       ([OpenTexBuilder]::RenderBiomeBlock($bTex['snow'], $bTex['grass_block_snow'], $null, "hill", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "snowy_tundra"            ([OpenTexBuilder]::RenderBiomeBlock($bTex['snow'], $bTex['grass_block_snow'], $null, "cube", $null, 1, 1, 1))
    Save-Biome "snowy_mountains"         ([OpenTexBuilder]::RenderBiomeBlock($bTex['snow'], $bTex['grass_block_snow'], $bTex['stone'], "mountain", $null, 1, 1, 1))
    Save-Biome "snowy_beach"             ([OpenTexBuilder]::RenderBiomeBlock($bTex['snow'], $bTex['sand'], $null, "cube", $null, 1, 1, 1))
    Save-Biome "frozen_river"            ([OpenTexBuilder]::RenderBiomeBlock($bTex['ice'], $bTex['ice'], $wRiver, "ocean", $null, 1, 1, 1))
    Save-Biome "river"                   ([OpenTexBuilder]::RenderBiomeBlock($wRiver, $wRiver, $bTex['sand'], "ocean", $bTex['sugar_cane'], 0.65, 0.92, 0.45))
    Save-Biome "desert"                  ([OpenTexBuilder]::RenderBiomeBlock($bTex['sand'], $bTex['sand'], $null, "flat_feat", $bCactus, 1, 1, 1))
    Save-Biome "desert_hills"            ([OpenTexBuilder]::RenderBiomeBlock($bTex['sand'], $bTex['sandstone'], $null, "hill", $bTex['dead_bush'], 1, 1, 1))
    Save-Biome "savanna"                 ([OpenTexBuilder]::RenderBiomeBlock($gSavan[0], $gSavan[1], $null, "flat_feat", $bTex['acacia_sapling'], 1, 1, 1))
    Save-Biome "savanna_plateau"         ([OpenTexBuilder]::RenderBiomeBlock($gSavan[0], $gSavan[1], $bTex['stone'], "plateau", $bTex['acacia_sapling'], 1, 1, 1))
    Save-Biome "jungle"                  ([OpenTexBuilder]::RenderBiomeBlock($gJungle[0], $gJungle[1], $null, "flat_feat", $bTex['jungle_sapling'], 1, 1, 1))
    Save-Biome "jungle_edge"             ([OpenTexBuilder]::RenderBiomeBlock($gJungle[0], $gJungle[1], $null, "flat_feat", $bMelon, 1, 1, 1))
    Save-Biome "jungle_hills"            ([OpenTexBuilder]::RenderBiomeBlock($gJungle[0], $gJungle[1], $null, "hill", $bTex['jungle_sapling'], 1, 1, 1))
    Save-Biome "bamboo_jungle"           ([OpenTexBuilder]::RenderBiomeBlock($gJungle[0], $gJungle[1], $null, "flat_feat", $bBamboo, 1, 1, 1))
    Save-Biome "bamboo_jungle_hills"     ([OpenTexBuilder]::RenderBiomeBlock($gJungle[0], $gJungle[1], $null, "hill", $bBamboo, 1, 1, 1))
    Save-Biome "stone_shore"             ([OpenTexBuilder]::RenderBiomeBlock($bTex['stone'], $bTex['stone'], $wCold, "shore", $null, 1, 1, 1))
    Save-Biome "mountains"               ([OpenTexBuilder]::RenderBiomeBlock($bTex['stone'], $bTex['emerald_ore'], $bTex['stone'], "mountain", $null, 1, 1, 1))
    Save-Biome "wooded_mountains"        ([OpenTexBuilder]::RenderBiomeBlock($gTaiga[0], $gTaiga[1], $bTex['stone'], "mountain", $bTex['spruce_sapling'], 1, 1, 1))
    Save-Biome "badlands"                ([OpenTexBuilder]::RenderMesaBiome($bTex['red_terracotta'], $bTex['orange_terracotta'], $bTex['terracotta'], $bTex['red_sand'], $false, $bTex['dead_bush']))
    Save-Biome "badlands_plateau"        ([OpenTexBuilder]::RenderMesaBiome($bTex['red_terracotta'], $bTex['orange_terracotta'], $bTex['yellow_terracotta'], $bTex['terracotta'], $true, $null))
    Save-Biome "wooded_badlands_plateau" ([OpenTexBuilder]::RenderMesaBiome($bTex['red_terracotta'], $bTex['orange_terracotta'], $bTex['terracotta'], $bTex['coarse_dirt'], $true, $bTex['oak_sapling']))
    Save-Biome "mushroom_fields"         ([OpenTexBuilder]::RenderBiomeBlock($bTex['mycelium_top'], $bTex['mycelium_side'], $null, "flat_feat", $bTex['red_mushroom'], 1, 1, 1))
    Save-Biome "mushroom_field_shore"    ([OpenTexBuilder]::RenderBiomeBlock($bTex['mycelium_top'], $bTex['mycelium_side'], $wCold, "shore", $bTex['brown_mushroom'], 1, 1, 1))
    Save-Biome "beach"                   ([OpenTexBuilder]::RenderBiomeBlock($bTex['sand'], $bTex['sand'], $wLuke, "shore", $bTex['sugar_cane'], 0.65, 0.92, 0.45))
    Save-Biome "warm_ocean"              ([OpenTexBuilder]::RenderBiomeBlock($wWarm, $wWarm, $bTex['sand'], "ocean", $bTex['brain_coral'], 1, 1, 1))
    Save-Biome "lukewarm_ocean"          ([OpenTexBuilder]::RenderBiomeBlock($wLuke, $wLuke, $bTex['sand'], "ocean", $bTex['kelp'], 0.55, 0.90, 0.40))
    Save-Biome "deep_lukewarm_ocean"     ([OpenTexBuilder]::RenderBiomeBlock($wDeepL, $wDeepL, $bTex['prismarine'], "ocean", $null, 1, 1, 1))
    Save-Biome "cold_ocean"              ([OpenTexBuilder]::RenderBiomeBlock($wCold, $wCold, $bTex['gravel'], "ocean", $bTex['kelp'], 0.45, 0.78, 0.42))
    Save-Biome "deep_cold_ocean"         ([OpenTexBuilder]::RenderBiomeBlock($wDeepC, $wDeepC, $bTex['dark_prismarine'], "ocean", $null, 1, 1, 1))
    Save-Biome "deep_frozen_ocean"       ([OpenTexBuilder]::RenderBiomeBlock($wArctic, $bTex['blue_ice'], $bTex['packed_ice'], "iceberg", $null, 1, 1, 1))

    # Clean up temporary biome bitmaps
    foreach ($v in $bTex.Values) { if ($v) { $v.Dispose() } }
    foreach ($pair in @($gPlains,$gForest,$gBirch,$gDark,$gSwamp,$gTaiga,$gSavan,$gJungle)) { $pair[0].Dispose(); $pair[1].Dispose() }
    foreach ($wb in @($wWarm,$wLuke,$wDeepL,$wCold,$wDeepC,$wRiver,$wArctic,$bCactus,$bBamboo,$bMelon)) { if ($wb) { $wb.Dispose() } }

    # E4. Prune $manifest.items and $itemsDir strictly to exact 1.16.1 survival item IDs (zero fake/modded/internal pack textures!)
    if ($valid116Items.Count -gt 0) {
        foreach ($k in @($manifest.items.Keys)) {
            $slug = $k -replace '^minecraft:', ''
            if (-not $valid116Items.Contains($slug)) {
                $manifest.items.Remove($k)
            }
        }
        $referencedFiles = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($val in $manifest.items.Values) {
            [void]$referencedFiles.Add([System.IO.Path]::GetFileName(($val -split '\?')[0]))
        }
        foreach ($f in (Get-ChildItem $itemsDir -Filter "*.png")) {
            if (-not $referencedFiles.Contains($f.Name)) { Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue }
        }
    }

    # F. Map advancements & foods onto the combined vanilla-faithful sprites!
    $catalog = Get-Content $CatalogPath -Raw | ConvertFrom-Json
    foreach ($adv in $catalog.advancements) {
        $iconKey = "minecraft:$($adv.icon)"
        if ($manifest.items.Contains($iconKey)) {
            $manifest.advancements[$adv.id] = $manifest.items[$iconKey]
        }
    }
    $abd = $catalog.advancements | Where-Object { $_.id -eq "minecraft:husbandry/balanced_diet" }
    foreach ($food in $abd.criteria) {
        $fk = "minecraft:$($food.id)"
        if ($manifest.items.Contains($fk)) {
            $manifest.food[$food.id] = $manifest.items[$fk]
        }
    }
} finally {
    $ppArchive.Dispose()
    $ftArchive.Dispose()
    $vpArchive.Dispose()
}

# Append ?v=<timestamp> cache-buster to every manifest URL so updated PNGs reload immediately on F5!
$ver = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
foreach ($grpName in @("advancements","biomes","mobs","animals","food","cats","items","player")) {
    $grp = $manifest[$grpName]
    foreach ($k in @($grp.Keys)) {
        $baseUrl = ($grp[$k] -split '\?')[0]
        $grp[$k] = "${baseUrl}?v=${ver}"
    }
}

$manifestJson = $manifest | ConvertTo-Json -Depth 4
Set-Content -Path (Join-Path $ExtDir "js\data\sprite-manifest.json") -Value $manifestJson -Encoding UTF8

Write-Host "Built Vanilla-Faithful Open-Licensed Sprite Set (Vanilla-Plus + Fresh Textures + Pixel Perfection Legacy + Original):" -ForegroundColor Green
Write-Host "  Total Items & 3D Blocks: $($manifest.items.Count) (Vanilla-Plus: $vpItemCount, Fresh Textures: $ftItemCount, Pixel Perfection: $ppItemCount, 3D/Flat blocks: $blockCount, cache v=$ver)"
Write-Host "  Advancements mapped:     $($manifest.advancements.Count) / 80"
Write-Host "  Foods mapped:            $($manifest.food.Count) / 39"
Write-Host "  Cats mapped:             $($manifest.cats.Count) / 11"
Write-Host "  Vanilla-Palette Steve:   $($manifest.player.Count) / 27 (100% original)"
