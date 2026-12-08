param(
    [int]$TimeoutSec = 180,
    [string]$ShotDir = ""
)

# render_probe 需要真实 OpenGL3 上下文（headless 无渲染目标，截图全黑），
# 所以本脚本刻意不加 --headless；perf-baseline.json 的三项预算由它唯一把关。

$ErrorActionPreference = 'Continue'

$godotCandidates = @()
if ($env:GODOT_BIN) {
    $godotCandidates += $env:GODOT_BIN
}
$godotCandidates += @(
    (Join-Path $PSScriptRoot '..\.tools\godot\Godot_v4.3-stable_win64_console.exe'),
    (Join-Path $PSScriptRoot '..\.tools\godot\Godot_v4.3-stable_win64.exe'),
    'C:\YQwork\zgcv2\.tools\godot\Godot_v4.3-stable_win64_console.exe',
    'C:\YQwork\zgcv2\.tools\godot\Godot_v4.3-stable_win64.exe'
)
$godot = $null
foreach ($cand in $godotCandidates) {
    if ($cand -and (Test-Path $cand)) {
        $godot = $cand
        break
    }
}
if (-not $godot) {
    Write-Error "Godot 4.3 executable not found (checked GODOT_BIN, ..\.tools\godot\, and C:\YQwork\zgcv2\.tools\godot\)"
    exit 1
}

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $godot
$psi.Arguments = "--rendering-driver opengl3 --quit-after $($TimeoutSec * 60) --path `"$PSScriptRoot`" -s res://tests/render_probe.gd"
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.CreateNoWindow = $true
$psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
$psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
if ($ShotDir) {
    $psi.EnvironmentVariables['ZGC_SHOT_DIR'] = $ShotDir
}
$proc = New-Object System.Diagnostics.Process
$proc.StartInfo = $psi
[void]$proc.Start()
$outTask = $proc.StandardOutput.ReadToEndAsync()
$errTask = $proc.StandardError.ReadToEndAsync()
$exited = $proc.WaitForExit($TimeoutSec * 1000)
$timedOut = $false
if (-not $exited) {
    $timedOut = $true
    try { $proc.Kill() } catch {}
    [void]$proc.WaitForExit(3000)
}
$stdout = ''
$stderr = ''
try { $stdout = $outTask.GetAwaiter().GetResult() } catch {}
try { $stderr = $errTask.GetAwaiter().GetResult() } catch {}
$code = if ($timedOut) { 124 } else { $proc.ExitCode }
$proc.Dispose()
$text = ($stdout + "`n" + $stderr)

Write-Host $text

$hasPass = $text.Contains('[PASS] Captured all 23')
$hasGate = $text.Contains('[PERF_GATE_OK]')
$hasLayoutOk = $text.Contains('[LAYOUT_OK]')
$hasErr = ($text -match '(?m)(SCRIPT ERROR|Parse Error|SHADER ERROR|USER ERROR|^\s*ERROR:|\bERROR:\s)')
if ($code -ne 0 -or $timedOut -or -not $hasPass -or -not $hasGate -or -not $hasLayoutOk -or $hasErr) {
    Write-Host "[FAIL] render_probe (exit=$code timeout=$timedOut pass=$hasPass perf_gate=$hasGate layout=$hasLayoutOk err=$hasErr)" -ForegroundColor Red
    exit 1
}
Write-Host "[PASS] render_probe: 23 screenshots captured, perf-baseline budgets and layout gate satisfied." -ForegroundColor Green
exit 0
