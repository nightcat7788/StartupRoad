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

# user:// isolation. Headless suites never write the autosave, but a few cases drop test files into user://
# (determinism round-trip save, intro-seen flag). Point every child process at a fresh empty APPDATA so the
# runner never writes into the player's real save folder. Leftover dirs from an aborted run are swept after a day.
# NOTE: keep these comment lines ASCII-only. Windows PowerShell 5.1 reads BOM-less UTF-8 .ps1 as ANSI/GBK,
# and a comment ending in a mis-paired CJK byte swallows the NEXT line (the statement below never runs).
Get-ChildItem -Path ([System.IO.Path]::GetTempPath()) -Directory -Filter 'StartupRoad_ta_*' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } |
    ForEach-Object { Remove-IsolatedDir $_.FullName }
$testAppData = Join-Path ([System.IO.Path]::GetTempPath()) ("StartupRoad_ta_" + [guid]::NewGuid().ToString("N").Substring(0, 12))
[void](New-Item -ItemType Directory -Force -Path $testAppData)
# Godot creates user://shader_cache at startup; when the folder cannot be created it prints an ERROR line,
# and the gate below treats any ERROR as a failure. Pre-create the project's user dir in the isolated APPDATA.
$projCfgForTest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'project.godot') -Raw -Encoding UTF8
if ($projCfgForTest -match 'config/name="([^"]+)"') {
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $testAppData ('Godot\app_userdata\' + $Matches[1])))
}

function Remove-TestAppData {
    Remove-IsolatedDir $testAppData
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
    # NOTE: ProcessStartInfo.EnvironmentVariables is lazily initialized in .NET Framework:
    # the FIRST property access returns $null, so a direct index assignment throws
    # "Cannot index into a null array" and the child silently inherits the REAL %APPDATA%
    # (writing into the player's own save folder). Read it into a local first, then read again
    # to obtain the actual dictionary before assigning.
    $envVars = $psi.EnvironmentVariables
    if ($null -eq $envVars) { $envVars = $psi.EnvironmentVariables }
    $envVars['APPDATA'] = $testAppData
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

$checkUiScript = Join-Path $repoRoot 'tools\check_ui_tokens.py'
if (Test-Path $checkUiScript) {
    Write-Host ">>> Running Design System V2.8 UI token & typography guard ..."
    $uiOut = & python $checkUiScript 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_ui_tokens.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($uiOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_ui_tokens: $($uiOut | Select-Object -Last 1)" -ForegroundColor Green
}

$checkInhScript = Join-Path $repoRoot 'tools\check_inheritance_inversion.py'
if (Test-Path $checkInhScript) {
    Write-Host ">>> Running inheritance-inversion guard ..."
    $inhOut = & python $checkInhScript $PSScriptRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_inheritance_inversion.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($inhOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_inheritance_inversion: $($inhOut | Select-Object -Last 1)" -ForegroundColor Green
}

Write-Host ">>> Syncing Godot asset import cache (--import) ..."
[void](Invoke-GodotWithTimeout -ExePath $godot -Arguments "--headless --path `"$PSScriptRoot`" --import" -WallTimeoutSec 45)

$suites = @(
    @{ Name = 'run_tests';        Script = 'res://tests/run_tests.gd';        Timeout = $TimeoutSec },
    @{ Name = 'deep_qa_suite';    Script = 'res://tests/deep_qa_suite.gd';    Timeout = [Math]::Max($TimeoutSec, 60) },
    @{ Name = 'ui_smoke_test';    Script = 'res://tests/ui_smoke_test.gd';    Timeout = $TimeoutSec },
    @{ Name = 'deep_ui_e2e';      Script = 'res://tests/deep_ui_e2e.gd';      Timeout = [Math]::Max($TimeoutSec, 60) },
    @{ Name = 'office_layout_test'; Script = 'res://tests/office_layout_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'mobile_panels_test'; Script = 'res://tests/mobile_panels_test.gd'; Timeout = [Math]::Max($TimeoutSec, 60) },
    @{ Name = 'audio_suite';      Script = 'res://tests/audio_suite.gd';      Timeout = $TimeoutSec },
    @{ Name = 'stage2_anim_test'; Script = 'res://tests/stage2_anim_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'stage3_sim_test';  Script = 'res://tests/stage3_sim_test.gd';  Timeout = $TimeoutSec },
    @{ Name = 'p1_regression';    Script = 'res://tests/p1_regression.gd';    Timeout = $TimeoutSec },
    @{ Name = 'acquisition_balance_test'; Script = 'res://tests/acquisition_balance_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'rival_economy_test'; Script = 'res://tests/rival_economy_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'notice_budget_test'; Script = 'res://tests/notice_budget_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'v37_systems_test';   Script = 'res://tests/v37_systems_test.gd';   Timeout = $TimeoutSec },
    @{ Name = 'v38_iteration_test'; Script = 'res://tests/v38_iteration_test.gd'; Timeout = [Math]::Max($TimeoutSec, 60) },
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

Remove-TestAppData
if (-not $allOk) {
    exit 1
}
Write-Host "ALL $($suites.Count) GODOT V2 TEST SUITES VERIFIED CLEANLY." -ForegroundColor Cyan
exit 0
