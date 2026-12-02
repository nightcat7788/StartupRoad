$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$csharp = @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class ArtSlicer {
    public static void SaveFullPng(string srcPath, string dstPath, int targetW, int targetH) {
        Directory.CreateDirectory(Path.GetDirectoryName(dstPath));
        using (var src = new Bitmap(srcPath))
        using (var dst = new Bitmap(targetW, targetH, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(dst)) {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.SmoothingMode = SmoothingMode.HighQuality;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(src, 0, 0, targetW, targetH);
            }
            dst.Save(dstPath, ImageFormat.Png);
        }
    }

    public static void SliceGridTransparent(string srcPath, string outDir, string[] names, int cols, int rows, int outW, int outH, int bgMin, int chromaMax) {
        Directory.CreateDirectory(outDir);
        using (var sheet = new Bitmap(srcPath)) {
            int cw = sheet.Width / cols;
            int ch = sheet.Height / rows;
            int idx = 0;
            for (int r = 0; r < rows; r++) {
                for (int c = 0; c < cols; c++) {
                    if (idx >= names.Length) return;
                    Rectangle rect = new Rectangle(c * cw, r * ch, cw, ch);
                    using (var cell = new Bitmap(cw, ch, PixelFormat.Format32bppArgb)) {
                        using (var g = Graphics.FromImage(cell)) {
                            g.DrawImage(sheet, new Rectangle(0, 0, cw, ch), rect, GraphicsUnit.Pixel);
                        }
                        RemoveOuterWhiteBg(cell, bgMin, chromaMax);
                        using (var fitted = FitCenteredTransparent(cell, outW, outH, 0.05f)) {
                            fitted.Save(Path.Combine(outDir, names[idx] + ".png"), ImageFormat.Png);
                        }
                    }
                    idx++;
                }
            }
        }
    }

    public static void SliceBanners(string srcPath, string outDir, string[] names, int cols, int rows, int insetPx, int outW, int outH) {
        Directory.CreateDirectory(outDir);
        using (var sheet = new Bitmap(srcPath)) {
            int cw = sheet.Width / cols;
            int ch = sheet.Height / rows;
            int idx = 0;
            for (int r = 0; r < rows; r++) {
                for (int c = 0; c < cols; c++) {
                    if (idx >= names.Length) return;
                    int x = c * cw + insetPx;
                    int y = r * ch + insetPx;
                    int w = Math.Max(32, cw - insetPx * 2);
                    int h = Math.Max(32, ch - insetPx * 2);
                    // Center-crop to target aspect ratio cleanly
                    float srcAspect = (float)w / (float)h;
                    float dstAspect = (float)outW / (float)outH;
                    int sx = x, sy = y, sw = w, sh = h;
                    if (srcAspect > dstAspect) {
                        sw = (int)Math.Round(h * dstAspect);
                        sx = x + (w - sw) / 2;
                    } else {
                        sh = (int)Math.Round(w / dstAspect);
                        sy = y + (h - sh) / 2;
                    }
                    using (var dst = new Bitmap(outW, outH, PixelFormat.Format32bppArgb)) {
                        using (var g = Graphics.FromImage(dst)) {
                            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                            g.SmoothingMode = SmoothingMode.HighQuality;
                            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                            g.DrawImage(sheet, new Rectangle(0, 0, outW, outH), new Rectangle(sx, sy, sw, sh), GraphicsUnit.Pixel);
                        }
                        dst.Save(Path.Combine(outDir, names[idx] + ".png"), ImageFormat.Png);
                    }
                    idx++;
                }
            }
        }
    }

    public static void SlicePortraits(string srcPath, string outDir, string[] names, int cols, int rows, int insetPx, int outSize) {
        Directory.CreateDirectory(outDir);
        using (var sheet = new Bitmap(srcPath)) {
            int cw = sheet.Width / cols;
            int ch = sheet.Height / rows;
            int idx = 0;
            for (int r = 0; r < rows; r++) {
                for (int c = 0; c < cols; c++) {
                    if (idx >= names.Length) return;
                    int x = c * cw + insetPx;
                    int y = r * ch + insetPx;
                    int w = Math.Max(16, cw - insetPx * 2);
                    int h = Math.Max(16, ch - insetPx * 2);
                    int sq = Math.Min(w, h);
                    int sx = x + (w - sq) / 2;
                    int sy = y + Math.Max(0, (h - sq) / 3);
                    using (var dst = new Bitmap(outSize, outSize, PixelFormat.Format32bppArgb)) {
                        using (var g = Graphics.FromImage(dst)) {
                            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                            g.SmoothingMode = SmoothingMode.HighQuality;
                            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                            g.DrawImage(sheet, new Rectangle(0, 0, outSize, outSize), new Rectangle(sx, sy, sq, sq), GraphicsUnit.Pixel);
                        }
                        dst.Save(Path.Combine(outDir, names[idx] + ".png"), ImageFormat.Png);
                    }
                    idx++;
                }
            }
        }
    }

    private static void RemoveOuterWhiteBg(Bitmap bmp, int bgMin, int chromaMax) {
        int w = bmp.Width, h = bmp.Height;
        var rect = new Rectangle(0, 0, w, h);
        var data = bmp.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        int stride = data.Stride;
        byte[] buf = new byte[stride * h];
        Marshal.Copy(data.Scan0, buf, 0, buf.Length);

        bool[] bg = new bool[w * h];
        var q = new Queue<int>();

        Func<int, int, bool> isWhite = (int x, int y) => {
            int o = y * stride + x * 4;
            int b = buf[o], g = buf[o + 1], r = buf[o + 2];
            int mx = Math.Max(r, Math.Max(g, b));
            int mn = Math.Min(r, Math.Min(g, b));
            return mn >= bgMin && (mx - mn) <= chromaMax;
        };

        Action<int, int> tryPush = (int x, int y) => {
            int k = y * w + x;
            if (!bg[k] && isWhite(x, y)) {
                bg[k] = true;
                q.Enqueue(k);
            }
        };

        for (int x = 0; x < w; x++) { tryPush(x, 0); tryPush(x, h - 1); }
        for (int y = 0; y < h; y++) { tryPush(0, y); tryPush(w - 1, y); }

        int[] dx = { 1, -1, 0, 0 };
        int[] dy = { 0, 0, 1, -1 };
        while (q.Count > 0) {
            int cur = q.Dequeue();
            int cx = cur % w, cy = cur / w;
            for (int d = 0; d < 4; d++) {
                int nx = cx + dx[d], ny = cy + dy[d];
                if (nx >= 0 && nx < w && ny >= 0 && ny < h) tryPush(nx, ny);
            }
        }

        // Apply transparent alpha to bg + soft feather on immediate white-halo boundary pixels
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int k = y * w + x;
                int o = y * stride + x * 4;
                if (bg[k]) {
                    buf[o + 3] = 0;
                } else {
                    bool adjBg = false;
                    for (int d = 0; d < 4; d++) {
                        int nx = x + dx[d], ny = y + dy[d];
                        if (nx >= 0 && nx < w && ny >= 0 && ny < h && bg[ny * w + nx]) { adjBg = true; break; }
                    }
                    if (adjBg) {
                        int b = buf[o], g = buf[o + 1], r = buf[o + 2];
                        int mn = Math.Min(r, Math.Min(g, b));
                        int mx = Math.Max(r, Math.Max(g, b));
                        if (mn >= bgMin - 35 && (mx - mn) <= chromaMax + 14) {
                            float t = (float)(mn - (bgMin - 35)) / 42.0f;
                            int alpha = (int)Math.Max(0, Math.Min(255, (1.0f - t) * 230.0f));
                            buf[o + 3] = (byte)alpha;
                        }
                    }
                }
            }
        }
        Marshal.Copy(buf, 0, data.Scan0, buf.Length);
        bmp.UnlockBits(data);
    }

    private static Bitmap FitCenteredTransparent(Bitmap src, int outW, int outH, float padFrac) {
        int w = src.Width, h = src.Height;
        var rect = new Rectangle(0, 0, w, h);
        var data = src.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        int stride = data.Stride;
        byte[] buf = new byte[stride * h];
        Marshal.Copy(data.Scan0, buf, 0, buf.Length);
        src.UnlockBits(data);

        int minX = w, minY = h, maxX = -1, maxY = -1;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                if (buf[y * stride + x * 4 + 3] > 28) {
                    if (x < minX) minX = x;
                    if (y < minY) minY = y;
                    if (x > maxX) maxX = x;
                    if (y > maxY) maxY = y;
                }
            }
        }
        if (maxX < minX || maxY < minY) { minX = 0; minY = 0; maxX = w - 1; maxY = h - 1; }
        int cw = maxX - minX + 1;
        int ch = maxY - minY + 1;

        var dst = new Bitmap(outW, outH, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(dst)) {
            g.Clear(Color.Transparent);
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            float availW = outW * (1.0f - padFrac * 2.0f);
            float availH = outH * (1.0f - padFrac * 2.0f);
            float sc = Math.Min(availW / cw, availH / ch);
            int dw = Math.Max(1, (int)Math.Round(cw * sc));
            int dh = Math.Max(1, (int)Math.Round(ch * sc));
            int dx = (outW - dw) / 2;
            int dy = (outH - dh) / 2;
            g.DrawImage(src, new Rectangle(dx, dy, dw, dh), new Rectangle(minX, minY, cw, ch), GraphicsUnit.Pixel);
        }
        return dst;
    }
}
"@

Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing

$brain = 'C:\Users\FLY\.gemini\antigravity\brain\e5bb9a3c-63c7-49b1-97c5-f345673f9ab5'
$artRoot = 'C:\YQwork\zgcv2\godot_v2\assets\art'

# 1. 8 栋中关村 2.5D 大厦透明 PNG (320x320)
$bldgNames = @(
    'bldg_shop', 'bldg_office', 'bldg_software', 'bldg_lab',
    'bldg_factory', 'bldg_twintower', 'bldg_plaza', 'bldg_monument'
)
[ArtSlicer]::SliceGridTransparent(
    (Join-Path $brain 'isometric_buildings_spritesheet_1796243721916.jpg'),
    (Join-Path $artRoot 'buildings'),
    $bldgNames, 4, 2, 320, 320, 232, 24
)

# 2. 公司内部 2.5D 现代商业插画全景底图 (1366x768)
[ArtSlicer]::SaveFullPng(
    (Join-Path $brain 'hq_floor_cutaway_1796243725587.jpg'),
    (Join-Path $artRoot 'office\office_hq_bg.png'),
    1366, 768
)

# 3. 16 大软硬件品类透明产品图 (192x192, 按 categories.json 精确 category_id 命名)
$catNames = @(
    'cat_0', 'cat_1', 'cat_2', 'cat_3',
    'cat_4', 'cat_5', 'cat_6', 'cat_7',
    'cat_8', 'cat_9', 'cat_10', 'cat_11',
    'cat_12', 'cat_13', 'cat_15', 'cat_16'
)
[ArtSlicer]::SliceGridTransparent(
    (Join-Path $brain 'product_icon_atlas_4x4_notext_1796243746346.jpg'),
    (Join-Path $artRoot 'products'),
    $catNames, 4, 4, 192, 192, 232, 24
)

# 4. 5 档主角头像 + 7 张传奇人物头像 (来自 Sheet A, 内缩 14px 绝无白缝)
$sheetANames = @(
    'protag_heir', 'protag_speculator', 'protag_tsinghua', 'protag_researcher',
    'protag_comeback', 'staff_00', 'staff_01', 'staff_02',
    'staff_03', 'staff_04', 'staff_05', 'staff_06'
)
[ArtSlicer]::SlicePortraits(
    (Join-Path $brain 'character_portrait_sheet_4x3_1796243726488.jpg'),
    (Join-Path $artRoot 'portraits'),
    $sheetANames, 4, 3, 14, 224
)

# 5. 12 张中关村团队精英头像 (来自 Sheet B)
$sheetBNames = @(
    'staff_07', 'staff_08', 'staff_09', 'staff_10',
    'staff_11', 'staff_12', 'staff_13', 'staff_14',
    'staff_15', 'staff_16', 'staff_17', 'staff_18'
)
[ArtSlicer]::SlicePortraits(
    (Join-Path $brain 'staff_portraits_4x3_sheet_seamless_1796243765898.jpg'),
    (Join-Path $artRoot 'portraits'),
    $sheetBNames, 4, 3, 16, 224
)

# 6. 4 款 2000-2026 现代高阶科技品类透明产品图 (cat_17..20)
$modernCatSrc = Join-Path $brain 'tech_icons_2x2_atlas_clean_1796244821366.jpg'
if (Test-Path $modernCatSrc) {
    [ArtSlicer]::SliceGridTransparent(
        $modernCatSrc,
        (Join-Path $artRoot 'products'),
        @('cat_17', 'cat_18', 'cat_19', 'cat_20'),
        2, 2, 192, 192, 232, 24
    )
}

# 7. 全新 16:9 主标题商业全景主视觉 (1366x768) + 开场历史长卷 (1376x768)
$keyArtSrc = Join-Path $brain 'zgc_tycoon_key_art_polished_1796246585981.jpg'
if (Test-Path $keyArtSrc) {
    [ArtSlicer]::SaveFullPng($keyArtSrc, (Join-Path $artRoot 'title_key_art_v2.png'), 1366, 768)
}
$introScrollSrc = Join-Path $brain 'zhongguancun_43_year_chronicle_scroll_v3_1796247367435.jpg'
if (Test-Path $introScrollSrc) {
    [ArtSlicer]::SaveFullPng($introScrollSrc, (Join-Path $artRoot 'intro_scroll_v2.png'), 1376, 768)
}

# 8. 总部 Lv.1 创业起步间 + Lv.3 旗舰云端总部全景剖面 (1366x768)
$tier1Src = Join-Path $brain 'zgc_tier1_startup_loft_1796246559940.jpg'
if (Test-Path $tier1Src) {
    [ArtSlicer]::SaveFullPng($tier1Src, (Join-Path $artRoot 'office\office_tier1_bg.png'), 1366, 768)
}
$tier3Src = Join-Path $brain 'tier3_flagship_penthouse_hq_1796246560233.jpg'
if (Test-Path $tier3Src) {
    [ArtSlicer]::SaveFullPng($tier3Src, (Join-Path $artRoot 'office\office_tier3_bg.png'), 1366, 768)
}

# 9. 4 栋新增特色 2.5D 地标建筑 (总建筑库扩充至 12 栋, 320x320 透明 PNG)
$extraBldgSrc = Join-Path $brain 'zgc_buildings_2x2_sheet_1796246560009.jpg'
if (Test-Path $extraBldgSrc) {
    [ArtSlicer]::SliceGridTransparent(
        $extraBldgSrc,
        (Join-Path $artRoot 'buildings'),
        @('bldg_university', 'bldg_electronics_mart', 'bldg_bank_hq', 'bldg_ai_campus'),
        2, 2, 320, 320, 232, 24
    )
}

# 10. 4 枚等轴测城市街景与公园道具 (192x192 透明 PNG)
$propsSrc = Join-Path $brain 'city_props_2x2_sheet_1796246559651.jpg'
if (Test-Path $propsSrc) {
    [ArtSlicer]::SliceGridTransparent(
        $propsSrc,
        (Join-Path $artRoot 'props'),
        @('prop_tree_green', 'prop_tree_ginkgo', 'prop_fountain', 'prop_shuttle'),
        2, 2, 192, 192, 232, 24
    )
}

# 11. 4 幅中关村历史纪元横向编辑插画横幅 (760x220)
$bannersSrc = Join-Path $brain 'zgc_4_eras_2x2_banner_clean_1796246582768.jpg'
if (Test-Path $bannersSrc) {
    [ArtSlicer]::SliceBanners(
        $bannersSrc,
        (Join-Path $artRoot 'banners'),
        @('era_1980s', 'era_1990s', 'era_2000s', 'era_2020s'),
        2, 2, 12, 760, 220
    )
}

$count = (Get-ChildItem -Path $artRoot -Include '*.png' -Recurse | Measure-Object).Count
Write-Output "ART_PIPELINE_DONE: total_pngs=$count"
