param(
    [int]$TimeoutSec = 45
)

$ErrorActionPreference = 'Continue'
$repoRoot = Split-Path -Parent $PSScriptRoot
$validatorScript = Join-Path $repoRoot 'tools\validate_data.py'
if (Test-Path $validatorScript) {
    Write-Host ">>> Running JSON data integrity validator ..."
    $valOut = & python $validatorScript 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] validate_data.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($valOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] validate_data: $($valOut | Select-Object -Last 1)" -ForegroundColor Green
}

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

function Invoke-GodotWithTimeout {
    param(
        [string]$ExePath,
        [string]$Arguments,
        [int]$WallTimeoutSec
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ExePath
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    $exited = $proc.WaitForExit($WallTimeoutSec * 1000)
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
    $exitCode = if ($timedOut) { 124 } else { $proc.ExitCode }
    $proc.Dispose()
    return @{
        ExitCode = $exitCode
        TimedOut = $timedOut
        Text     = ($stdout + "`n" + $stderr)
    }
}

$suites = @(
    @{ Name = 'run_tests';        Script = 'res://tests/run_tests.gd';        Timeout = $TimeoutSec },
    @{ Name = 'deep_qa_suite';    Script = 'res://tests/deep_qa_suite.gd';    Timeout = [Math]::Max($TimeoutSec, 60) },
    @{ Name = 'ui_smoke_test';    Script = 'res://tests/ui_smoke_test.gd';    Timeout = $TimeoutSec },
    @{ Name = 'deep_ui_e2e';      Script = 'res://tests/deep_ui_e2e.gd';      Timeout = [Math]::Max($TimeoutSec, 60) },
    @{ Name = 'audio_suite';      Script = 'res://tests/audio_suite.gd';      Timeout = $TimeoutSec },
    @{ Name = 'stage2_anim_test'; Script = 'res://tests/stage2_anim_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'stage3_sim_test';  Script = 'res://tests/stage3_sim_test.gd';  Timeout = $TimeoutSec },
    @{ Name = 'compile_shaders';  Script = 'res://tests/compile_shaders.gd';  Timeout = $TimeoutSec }
)

$errPattern = '(?m)(SCRIPT ERROR|Parse Error|SHADER ERROR|USER ERROR|^\s*ERROR:|\bERROR:\s)'
$allOk = $true
$totalPassed = 0
foreach ($s in $suites) {
    Write-Host ">>> Running $($s.Name) ..."
    $argStr = "--headless --quit-after $($s.Timeout * 60) --path `"$PSScriptRoot`" -s $($s.Script)"
    $res = Invoke-GodotWithTimeout -ExePath $godot -Arguments $argStr -WallTimeoutSec $s.Timeout
    $code = $res.ExitCode
    $text = $res.Text
    $hasSentinel = $text.Contains('[SUITE_COMPLETE]')
    $hasErr = ($text -match $errPattern)
    $hasLeak = $text.Contains('ObjectDB instances leaked')
    if ($code -ne 0 -or $res.TimedOut -or -not $hasSentinel -or $hasErr -or $hasLeak) {
        Write-Host "[FAIL] $($s.Name) (exit=$code timeout=$($res.TimedOut) sentinel=$hasSentinel err=$hasErr leak=$hasLeak)" -ForegroundColor Red
        Write-Host $text
        $allOk = $false
    } else {
        $lines = $text -split "`r?`n"
        $summary = ($lines | Where-Object { $_ -match 'RESULTS:|\[PASS\]' } | Select-Object -Last 1)
        if ($summary -match 'passed=(\d+)') {
            $totalPassed += [int]$Matches[1]
        }
        Write-Host "[PASS] $($s.Name): $summary" -ForegroundColor Green
    }
}

$baselineFile = Join-Path $PSScriptRoot 'perf-baseline.json'
if (Test-Path $baselineFile) {
    $baseline = Get-Content -Path $baselineFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $minAsserts = [int]$baseline.budgets.min_automated_assertions
    if ($totalPassed -lt $minAsserts) {
        Write-Host "[FAIL] Assertion budget gate: total_passed=$totalPassed < min_automated_assertions=$minAsserts (perf-baseline.json)" -ForegroundColor Red
        $allOk = $false
    } else {
        Write-Host "[PASS] Assertion budget gate: total_passed=$totalPassed >= $minAsserts (perf-baseline.json)" -ForegroundColor Green
    }
}

if (-not $allOk) {
    exit 1
}
Write-Host "ALL $($suites.Count) GODOT V2 TEST SUITES VERIFIED CLEANLY." -ForegroundColor Cyan
exit 0
