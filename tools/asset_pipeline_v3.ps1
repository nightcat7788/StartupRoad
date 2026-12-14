<#
.SYNOPSIS
    Startup Road v3.0 reusable sprite-sheet slicer & studio alpha-matting pipeline.
    Slices uniform Cols x Rows grids generated on a flat solid chroma background
    (auto-sampled from cell corners — works cleanly with #FF00FF magenta or any flat studio key),
    removes background via border-seeded flood-fill + anti-aliased edge despill,
    tight-crops each object, and renders centered square 32-bit ARGB PNGs.
#>
param(
    [Parameter(Mandatory = $true)][string]$SheetPath,
    [Parameter(Mandatory = $true)][int]$Cols,
    [Parameter(Mandatory = $true)][int]$Rows,
    [Parameter(Mandatory = $true)][int]$OutSize,
    [Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$OutputPaths,
    [double]$KeyThreshold = 92.0,
    [double]$FeatherWidth = 38.0,
    [double]$MarginRatio = 0.08,
    [int]$CellInsetPx = 0,
    [switch]$AlignBottom
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $SheetPath)) {
    throw "Sheet not found: $SheetPath"
}
$expected = $Cols * $Rows
if ($OutputPaths.Count -gt $expected) {
    throw "OutputPaths count ($($OutputPaths.Count)) exceeds grid cells ($expected)."
}

# Compile fast C# LockBits pixel processor once per session for millisecond-speed keying & despill
if (-not ('ZgcAssetMatting' -as [type])) {
    Add-Type -ReferencedAssemblies 'System.Drawing' -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class ZgcAssetMatting
{
    public static void ProcessCell(
        Bitmap src,
        Rectangle cellRect,
        int outSize,
        double keyThreshold,
        double featherWidth,
        double marginRatio,
        bool alignBottom,
        string outPath)
    {
        int w = cellRect.Width;
        int h = cellRect.Height;
        using (Bitmap cell = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        {
            using (Graphics g = Graphics.FromImage(cell))
            {
                g.DrawImage(src, new Rectangle(0, 0, w, h), cellRect, GraphicsUnit.Pixel);
            }

            BitmapData bd = cell.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            int stride = bd.Stride;
            byte[] buf = new byte[stride * h];
            Marshal.Copy(bd.Scan0, buf, 0, buf.Length);

            // Sample cell border corners to detect exact background key color (usually #FF00FF)
            long sumR = 0, sumG = 0, sumB = 0;
            int samples = 0;
            int pad = Math.Max(2, Math.Min(w, h) / 40);
            int[] xs = { pad, w - 1 - pad };
            int[] ys = { pad, h - 1 - pad };
            foreach (int sy in ys)
            {
                foreach (int sx in xs)
                {
                    int idx = sy * stride + sx * 4;
                    sumB += buf[idx];
                    sumG += buf[idx + 1];
                    sumR += buf[idx + 2];
                    samples++;
                }
            }
            double kR = (double)sumR / samples;
            double kG = (double)sumG / samples;
            double kB = (double)sumB / samples;
            bool isMagentaKey = (kR > 170 && kB > 170 && kG < 110);

            bool[] bg = new bool[w * h];
            Queue<int> q = new Queue<int>();
            double hardDist = keyThreshold + featherWidth;

            Func<int, int, double> colorDist = (px, py) =>
            {
                int idx = py * stride + px * 4;
                double dr = buf[idx + 2] - kR;
                double dg = buf[idx + 1] - kG;
                double db = buf[idx] - kB;
                return Math.Sqrt(dr * dr + dg * dg + db * db);
            };

            // Seed BFS flood-fill from all 4 outer edges of the cell
            for (int x = 0; x < w; x++)
            {
                foreach (int y in new int[] { 0, h - 1 })
                {
                    int p = y * w + x;
                    if (!bg[p] && colorDist(x, y) <= hardDist) { bg[p] = true; q.Enqueue(p); }
                }
            }
            for (int y = 0; y < h; y++)
            {
                foreach (int x in new int[] { 0, w - 1 })
                {
                    int p = y * w + x;
                    if (!bg[p] && colorDist(x, y) <= hardDist) { bg[p] = true; q.Enqueue(p); }
                }
            }

            int[] dx = { -1, 1, 0, 0 };
            int[] dy = { 0, 0, -1, 1 };
            while (q.Count > 0)
            {
                int cur = q.Dequeue();
                int cx = cur % w;
                int cy = cur / w;
                for (int d = 0; d < 4; d++)
                {
                    int nx = cx + dx[d];
                    int ny = cy + dy[d];
                    if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
                    int np = ny * w + nx;
                    if (bg[np]) continue;
                    if (colorDist(nx, ny) <= hardDist)
                    {
                        bg[np] = true;
                        q.Enqueue(np);
                    }
                }
            }

            // Apply alpha + soft feather + magenta edge despill
            int minX = w, minY = h, maxX = -1, maxY = -1;
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    int p = y * w + x;
                    int idx = y * stride + x * 4;
                    double dist = colorDist(x, y);
                    byte a = 255;
                    if (bg[p])
                    {
                        if (dist <= keyThreshold)
                        {
                            a = 0;
                        }
                        else
                        {
                            double t = Math.Max(0.0, Math.Min(1.0, (dist - keyThreshold) / Math.Max(1.0, featherWidth)));
                            a = (byte)Math.Round(t * 255.0);
                        }
                    }
                    else if (isMagentaKey)
                    {
                        // Catch enclosed magenta holes (e.g. inside gear rings or handles)
                        int r = buf[idx + 2], g = buf[idx + 1], b = buf[idx];
                        if (dist <= keyThreshold * 0.78 && r > 180 && b > 180 && g < 90)
                        {
                            a = 0;
                        }
                    }

                    // Strong magenta spill suppression on border & semi-transparent pixels
                    if (a > 0 && isMagentaKey)
                    {
                        int r = buf[idx + 2], g = buf[idx + 1], b = buf[idx];
                        int minRB = Math.Min(r, b);
                        if (minRB > g + 8 && (a < 254 || dist < hardDist * 1.85))
                        {
                            int excess = minRB - g;
                            buf[idx + 2] = (byte)Math.Max(0, r - (int)(excess * 0.92));
                            buf[idx] = (byte)Math.Max(0, b - (int)(excess * 0.92));
                        }
                    }

                    buf[idx + 3] = a;
                }
            }

            // 2-pass edge defringe: strip 1px magenta-contaminated fringe and pull clean RGB from interior neighbors
            if (isMagentaKey)
            {
                byte[] alphaCopy = new byte[w * h];
                for (int p = 0; p < w * h; p++) alphaCopy[p] = buf[(p / w) * stride + (p % w) * 4 + 3];
                for (int y = 1; y < h - 1; y++)
                {
                    for (int x = 1; x < w - 1; x++)
                    {
                        int idx = y * stride + x * 4;
                        byte a = alphaCopy[y * w + x];
                        if (a == 0) continue;
                        bool nearTrans = false;
                        for (int oy = -1; oy <= 1; oy++)
                        {
                            for (int ox = -1; ox <= 1; ox++)
                            {
                                if (alphaCopy[(y + oy) * w + (x + ox)] < 40) nearTrans = true;
                            }
                        }
                        if (nearTrans)
                        {
                            if (a < 180)
                            {
                                buf[idx + 3] = 0;
                                continue;
                            }
                            buf[idx + 3] = (byte)Math.Min((int)a, 185);
                            int r = buf[idx + 2], g = buf[idx + 1], b = buf[idx];
                            int minRB = Math.Min(r, b);
                            if (minRB > g + 4)
                            {
                                int ex = minRB - g;
                                buf[idx + 2] = (byte)Math.Max(0, r - ex);
                                buf[idx] = (byte)Math.Max(0, b - ex);
                            }
                            int sr = 0, sg = 0, sb = 0, cnt = 0;
                            for (int oy = -2; oy <= 2; oy++)
                            {
                                int ny = y + oy;
                                if (ny < 0 || ny >= h) continue;
                                for (int ox = -2; ox <= 2; ox++)
                                {
                                    int nx = x + ox;
                                    if (nx < 0 || nx >= w) continue;
                                    if (alphaCopy[ny * w + nx] == 255)
                                    {
                                        int nidx = ny * stride + nx * 4;
                                        int nr = buf[nidx + 2], ng = buf[nidx + 1], nb = buf[nidx];
                                        if (Math.Min(nr, nb) <= ng + 18)
                                        {
                                            sr += nr; sg += ng; sb += nb; cnt++;
                                        }
                                    }
                                }
                            }
                            if (cnt > 0)
                            {
                                buf[idx + 2] = (byte)((buf[idx + 2] + (sr / cnt) * 2) / 3);
                                buf[idx + 1] = (byte)((buf[idx + 1] + (sg / cnt) * 2) / 3);
                                buf[idx]     = (byte)((buf[idx]     + (sb / cnt) * 2) / 3);
                            }
                        }
                    }
                }
            }

            // Recompute tight bounding box after defringe
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    if (buf[y * stride + x * 4 + 3] > 24)
                    {
                        if (x < minX) minX = x;
                        if (y < minY) minY = y;
                        if (x > maxX) maxX = x;
                        if (y > maxY) maxY = y;
                    }
                }
            }

            Marshal.Copy(buf, 0, bd.Scan0, buf.Length);
            cell.UnlockBits(bd);

            if (maxX <= minX || maxY <= minY)
            {
                minX = 0; minY = 0; maxX = w - 1; maxY = h - 1;
            }
            int bw = maxX - minX + 1;
            int bh = maxY - minY + 1;

            using (Bitmap outBmp = new Bitmap(outSize, outSize, PixelFormat.Format32bppArgb))
            {
                using (Graphics g = Graphics.FromImage(outBmp))
                {
                    g.Clear(Color.Transparent);
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    g.CompositingQuality = CompositingQuality.HighQuality;

                    double availW = outSize * (1.0 - 2.0 * marginRatio);
                    double availH = outSize * (alignBottom ? (1.0 - marginRatio) : (1.0 - 2.0 * marginRatio));
                    double scale = Math.Min(availW / bw, availH / bh);
                    int dw = Math.Max(1, (int)Math.Round(bw * scale));
                    int dh = Math.Max(1, (int)Math.Round(bh * scale));
                    int ox = (outSize - dw) / 2;
                    int oy = alignBottom ? (outSize - dh) : ((outSize - dh) / 2);
                    g.DrawImage(cell, new Rectangle(ox, oy, dw, dh), new Rectangle(minX, minY, bw, bh), GraphicsUnit.Pixel);
                }
                string dir = System.IO.Path.GetDirectoryName(outPath);
                if (!string.IsNullOrEmpty(dir)) System.IO.Directory.CreateDirectory(dir);
                outBmp.Save(outPath, ImageFormat.Png);
            }
        }
    }
}
'@
}

$sheet = [System.Drawing.Bitmap]::FromFile($SheetPath)
try {
    $cellW = [math]::Floor($sheet.Width / $Cols)
    $cellH = [math]::Floor($sheet.Height / $Rows)
    for ($i = 0; $i -lt $OutputPaths.Count; $i++) {
        $outP = $OutputPaths[$i]
        if ([string]::IsNullOrWhiteSpace($outP)) { continue }
        $c = $i % $Cols
        $r = [math]::Floor($i / $Cols)
        $ins = [math]::Max(0, $CellInsetPx)
        $rect = New-Object System.Drawing.Rectangle ($c * $cellW + $ins), ($r * $cellH + $ins), ($cellW - 2 * $ins), ($cellH - 2 * $ins)
        [ZgcAssetMatting]::ProcessCell($sheet, $rect, $OutSize, $KeyThreshold, $FeatherWidth, $MarginRatio, [bool]$AlignBottom, $outP)
    }
    Write-Output "SLICED $($OutputPaths.Count) assets (${OutSize}x${OutSize}) from $SheetPath"
} finally {
    $sheet.Dispose()
}
