param(
    [int]$TimeoutSec = 180,
    [string]$ShotDir = "",
    [switch]$DisplayCheck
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
    (Join-Path $PSScriptRoot '..\.tools\godot\Godot_v4.3-stable_win64.exe')
)
foreach ($cmdName in @('Godot_v4.3-stable_win64_console.exe', 'godot4.exe', 'godot.exe')) {
    $cmdHit = Get-Command $cmdName -ErrorAction SilentlyContinue
    if ($cmdHit) { $godotCandidates += $cmdHit.Source }
}
$godot = $null
foreach ($cand in $godotCandidates) {
    if ($cand -and (Test-Path $cand)) {
        $godot = $cand
        break
    }
}
if (-not $godot) {
    Write-Error "Godot 4.3 executable not found (checked GODOT_BIN, ..\.tools\godot\, and PATH)"
    exit 1
}

function Remove-IsolatedDir([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return }
    try { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue } catch {}
    if (Test-Path -LiteralPath $Path) {
        # The console wrapper exits a moment before its child lets go of its shader cache files, and on a long
        # %TEMP% path those files sit past MAX_PATH where Remove-Item cannot reach: mirror an empty folder over it
        # with robocopy (long-path aware), then remove the emptied shell. Retry a few times for the file locks.
        $empty = Join-Path ([System.IO.Path]::GetTempPath()) ('StartupRoad_empty_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        [void](New-Item -ItemType Directory -Force -Path $empty)
        for ($i = 0; $i -lt 6 -and (Test-Path -LiteralPath $Path); $i++) {
            & robocopy $empty $Path /MIR /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
            try { Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue } catch {}
            if (Test-Path -LiteralPath $Path) { Start-Sleep -Milliseconds 400 }
        }
        try { Remove-Item -LiteralPath $empty -Force -ErrorAction SilentlyContinue } catch {}
    }
}

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $godot
# --audio-driver Dummy：探针只测渲染，不需要真实音频设备。
# 隔离 %APPDATA% 后 Godot 找不到本机音频设备配置，会去打开默认输出端点；
# 在没有可用输出设备（无扬声器 / 端点被占用）的机器上 WASAPI 初始化失败并打印
# "ERROR: WASAPI: init_output_device error."，而下方门禁把任何 ERROR 行都判为失败，
# 于是在这些机器上渲染门禁会假失败。Dummy 驱动让探针与音频硬件彻底解耦。
$psi.Arguments = "--audio-driver Dummy --rendering-driver opengl3 --quit-after $($TimeoutSec * 60) --path `"$PSScriptRoot`" -s res://tests/render_probe.gd"
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.CreateNoWindow = $true
$psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
$psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
# NOTE: ProcessStartInfo.EnvironmentVariables is lazily initialized in .NET Framework:
# the FIRST property access returns $null, so a direct index assignment throws
# "Cannot index into a null array" and the child silently inherits the REAL %APPDATA%
# (overwriting the player's own autosave). Read it into a local first, then read again
# to obtain the actual dictionary before assigning.
$envVars = $psi.EnvironmentVariables
if ($null -eq $envVars) { $envVars = $psi.EnvironmentVariables }
if ($ShotDir) {
    $envVars['ZGC_SHOT_DIR'] = $ShotDir
}
# Save isolation. The probe renders for real, so the headless guard in _perform_autosave does not apply:
# without this, every run would overwrite the player's rolling autosave under the real user:// folder.
# NOTE: this file MUST keep its UTF-8 BOM. Windows PowerShell 5.1 reads a BOM-less .ps1 as ANSI/GBK, and a
# CJK comment whose last bytes mis-pair then swallows the NEXT statement. That is exactly how the
# ZGC_DISABLE_AUTO_QUALITY line further down silently stopped running until the BOM was added.
# Sweep isolated profiles left behind by an interrupted run (older than a day).
Get-ChildItem -Path ([System.IO.Path]::GetTempPath()) -Directory -Filter 'StartupRoad_rp_*' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } |
    ForEach-Object { Remove-IsolatedDir $_.FullName }
$probeAppData = Join-Path ([System.IO.Path]::GetTempPath()) ("StartupRoad_rp_" + [guid]::NewGuid().ToString("N").Substring(0, 12))
[void](New-Item -ItemType Directory -Force -Path $probeAppData)
# Godot creates user://shader_cache at startup; when the folder cannot be created it prints an ERROR line,
# and the gate below treats any ERROR as a failure. Pre-create the project's user dir in the isolated APPDATA.
$projCfg = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'project.godot') -Raw -Encoding UTF8
if ($projCfg -match 'config/name="([^"]+)"') {
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $probeAppData ('Godot\app_userdata\' + $Matches[1])))
}
$envVars['APPDATA'] = $probeAppData
# 关闭自动画质降档：探针截取 1920×1080 图像，GPU 回读会把帧率拉低，
# 触发降档会让探针在"非配置画质"下测量，PERF_GATE 与截图结论都会失真。
$envVars['ZGC_DISABLE_AUTO_QUALITY'] = '1'
$envVars['ZGC_DUMMY_AUDIO'] = '1'
$envVars['ZGC_DISPLAY_CHECK'] = if ($DisplayCheck) { '1' } else { '0' }
if ($DisplayCheck) { $psi.Arguments += ' --windowed --disable-vsync' }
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
# The console wrapper exits a moment before its child lets go of the shader cache files: the helper retries.
Remove-IsolatedDir $probeAppData
$text = ($stdout + "`n" + $stderr)

Write-Host $text

$hasPass = $text -match '(?m)^\[PASS\] Captured all ([1-9]\d*) real OpenGL screenshots cleanly\.'
if ($hasPass) { $shotCount = $Matches[1] }
$hasGate = $text.Contains('[PERF_GATE_OK]')
$hasLayoutOk = $text.Contains('[LAYOUT_OK]')
$hasErr = ($text -match '(?m)(SCRIPT ERROR|Parse Error|SHADER ERROR|USER ERROR|^\s*ERROR:|\bERROR:\s)')
if ($DisplayCheck) {
    if ($code -ne 0 -or $timedOut -or $hasErr -or -not $text.Contains('[DISPLAY_OK]')) {
        Write-Host "[FAIL] Display checks failed (exit=$code)." -ForegroundColor Red
        exit 1
    }
    exit 0
}
if ($code -ne 0 -or $timedOut -or -not $hasPass -or -not $hasGate -or -not $hasLayoutOk -or $hasErr) {
    Write-Host "[FAIL] render_probe (exit=$code timeout=$timedOut pass=$hasPass perf_gate=$hasGate layout=$hasLayoutOk err=$hasErr)" -ForegroundColor Red
    exit 1
}
Write-Host "[PASS] render_probe: $shotCount screenshots captured, perf-baseline budgets and layout gate satisfied." -ForegroundColor Green
exit 0
