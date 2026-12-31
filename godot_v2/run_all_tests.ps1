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

# CI / local test-suite parity guard (anti "all-green illusion"):
# The local runner's $suites and ci.yml's suite list must be exactly equal,
# otherwise a green CI is a lie. Same guard implementation as the CI guards job.
$parityScript = Join-Path $repoRoot 'tools\check_ci_suite_parity.py'
if (-not (Test-Path $parityScript)) {
    Write-Host "[FAIL] check_ci_suite_parity.py missing - the suite-parity guard cannot run" -ForegroundColor Red
    exit 1
}
Write-Host ">>> Running CI/local test-suite parity guard ..."
$parityOut = & python $parityScript 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "[FAIL] check_ci_suite_parity.py (exit=$LASTEXITCODE)" -ForegroundColor Red
    Write-Host ($parityOut | Out-String)
    exit 1
}
Write-Host "[PASS] check_ci_suite_parity: $($parityOut | Select-Object -Last 1)" -ForegroundColor Green

# core 分层与写入纪律守卫（棘轮制）：Godot 在 --import 期做静态成员解析，
# 潜伏的循环依赖在 CI 里不会报错，本守卫是唯一能在合并前发现「新引入的环」的手段。
$checkCoreScript = Join-Path $repoRoot 'tools\check_core_architecture.py'
if (Test-Path $checkCoreScript) {
    Write-Host ">>> Running core layering & write-discipline guard ..."
    $coreOut = & python $checkCoreScript $PSScriptRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_core_architecture.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($coreOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_core_architecture: $($coreOut | Select-Object -Last 1)" -ForegroundColor Green
}

# 数字字面量漂移守卫：本次重构唯一能防住「顺手把 0.06 改成 0.08」的护栏。
# 字面量既不是依赖边也不是写入形态，改它不触发任何其它检查。
$checkNumericScript = Join-Path $repoRoot 'tools\check_numeric_drift.py'
if (Test-Path $checkNumericScript) {
    Write-Host ">>> Running numeric-literal drift guard ..."
    $numOut = & python $checkNumericScript $PSScriptRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_numeric_drift.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($numOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_numeric_drift: $($numOut | Select-Object -Last 1)" -ForegroundColor Green
}

# 转发体纯净度守卫：防止 facade 转发层「被偷偷加逻辑」而变成第二个实现。
$checkFacadeScript = Join-Path $repoRoot 'tools\check_facade_purity.py'
if (Test-Path $checkFacadeScript) {
    Write-Host ">>> Running facade-purity guard ..."
    $facadeOut = & python $checkFacadeScript $PSScriptRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_facade_purity.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($facadeOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_facade_purity: $($facadeOut | Select-Object -Last 1)" -ForegroundColor Green
}

# 预加载/类名唯一性/继承白名单守卫：preload 是依赖图上看不见的影子依赖通道。
$checkPreloadScript = Join-Path $repoRoot 'tools\check_preload_policy.py'
if (Test-Path $checkPreloadScript) {
    Write-Host ">>> Running preload/class-name/extends policy guard ..."
    $preloadOut = & python $checkPreloadScript $PSScriptRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_preload_policy.py (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($preloadOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_preload_policy: $($preloadOut | Select-Object -Last 1)" -ForegroundColor Green
}

# 基准值守卫：守住「preview 本身算对」——复用型配对的一致性断言天生恒绿，
# 这是覆盖该固有盲区的唯一手段（详见 docs/PREVIEW_REUSE_REGISTRY.md §0）。
# Fresh source ZIPs intentionally exclude .godot. Import before every Godot-backed
# guard so global class_name types exist when the golden probe is parsed.
Write-Host ">>> Syncing Godot asset import cache (--import) ..."
$importResult = Invoke-GodotWithTimeout -ExePath $godot -Arguments "--headless --path `"$PSScriptRoot`" --import" -WallTimeoutSec 45
if ($importResult.ExitCode -ne 0) {
    Write-Host "[FAIL] Godot --import (exit=$($importResult.ExitCode) timeout=$($importResult.TimedOut))" -ForegroundColor Red
    Write-Host $importResult.Text
    exit 1
}

$checkGoldenScript = Join-Path $repoRoot 'tools\gen_baseline_values.py'
if (Test-Path $checkGoldenScript) {
    Write-Host ">>> Running golden-value baseline guard ..."
    $goldenOut = & python $checkGoldenScript $PSScriptRoot --check 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] gen_baseline_values.py --check (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($goldenOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] gen_baseline_values: $($goldenOut | Select-Object -Last 1)" -ForegroundColor Green
}

# Known-probe-failure ratchet self-check. CI runs this in the guards job, so a
# probe baseline that drifts from the probe's real output only turns red after a
# push. That is exactly the feedback the ratchet needs most: it decides which
# probe failures are allowed through. Keep it local too.
$checkProbeScript = Join-Path $repoRoot 'tools\check_probe_ratchet.py'
if (Test-Path $checkProbeScript) {
    Write-Host ">>> Running known-probe-failure ratchet self-check ..."
    $probeOut = & python $checkProbeScript --self-check 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] check_probe_ratchet.py --self-check (exit=$LASTEXITCODE)" -ForegroundColor Red
        Write-Host ($probeOut | Out-String)
        exit 1
    }
    Write-Host "[PASS] check_probe_ratchet: $($probeOut | Select-Object -Last 1)" -ForegroundColor Green
}

$suites = @(
    @{ Name = 'run_tests';        Script = 'res://tests/run_tests.gd';        Timeout = $TimeoutSec },
    @{ Name = 'deep_qa_suite';    Script = 'res://tests/deep_qa_suite.gd';    Timeout = [Math]::Max($TimeoutSec, 150) },
    @{ Name = 'ui_smoke_test';    Script = 'res://tests/ui_smoke_test.gd';    Timeout = $TimeoutSec },
    @{ Name = 'deep_ui_e2e';      Script = 'res://tests/deep_ui_e2e.gd';      Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'office_layout_test'; Script = 'res://tests/office_layout_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'mobile_panels_test'; Script = 'res://tests/mobile_panels_test.gd'; Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'audio_suite';      Script = 'res://tests/audio_suite.gd';      Timeout = $TimeoutSec },
    @{ Name = 'stage2_anim_test'; Script = 'res://tests/stage2_anim_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'stage3_sim_test';  Script = 'res://tests/stage3_sim_test.gd';  Timeout = $TimeoutSec },
    @{ Name = 'p1_regression';    Script = 'res://tests/p1_regression.gd';    Timeout = $TimeoutSec },
    @{ Name = 'acquisition_balance_test'; Script = 'res://tests/acquisition_balance_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'rival_economy_test'; Script = 'res://tests/rival_economy_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'notice_budget_test'; Script = 'res://tests/notice_budget_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'v37_systems_test';   Script = 'res://tests/v37_systems_test.gd';   Timeout = $TimeoutSec },
    @{ Name = 'preview_execute_consistency'; Script = 'res://tests/preview_execute_consistency_test.gd'; Timeout = [Math]::Max($TimeoutSec, 90) },
    @{ Name = 'cash_contract_test'; Script = 'res://tests/cash_contract_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'v38_iteration_test'; Script = 'res://tests/v38_iteration_test.gd'; Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'v400_empire_test'; Script = 'res://tests/v400_empire_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'v400_map_test'; Script = 'res://tests/v400_map_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'v400_product_test'; Script = 'res://tests/v400_product_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'commercial_vertical_test'; Script = 'res://tests/commercial_vertical_test.gd'; Timeout = $TimeoutSec },
    @{ Name = 'grade_distribution'; Script = 'res://tests/grade_distribution_probe.gd'; Timeout = [Math]::Max($TimeoutSec, 180) },
    @{ Name = 'dominance_probe';   Script = 'res://tests/dominance_probe.gd';   Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'route_divergence_probe'; Script = 'res://tests/route_divergence_probe.gd'; Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'midgame_density_probe'; Script = 'res://tests/midgame_density_probe.gd'; Timeout = [Math]::Max($TimeoutSec, 120) },
    @{ Name = 'compile_shaders';  Script = 'res://tests/compile_shaders.gd';  Timeout = $TimeoutSec }
)

$allOk = $true
$totalPassed = 0

# Single-suite verdict: shared with CI via tools/ci_suite_verdict.py.
#
# Why it must be shared: this repo repeatedly hit the "same probe passes locally
# but is blocked in CI" defect (TR13: two entry points each carrying their own
# copy of the decision logic, which then drifted). Collapsing "what counts as a
# crash-class failure", "what counts as an assertion-class failure" and "when
# the known-failure ratchet may be consulted" into ONE place is the only cure.
#
# Verdict rules (identical in CI and locally):
#   - Crash class (timeout / missing sentinel / script error / object leak)
#     always blocks; the ratchet has no authority to wave it through.
#   - STALE_BASELINE (exit 0 while the suite's known-failure baseline is still
#     non-empty) always blocks: fixed probes must be removed from the allowlist.
#   - Assertion class (non-zero exit and the suite is in the known-failure
#     baseline) is delegated to the ratchet: registered legacy economy debt
#     warns but does not block; any NEW failure blocks.
$verdictScript = Join-Path $repoRoot 'tools\ci_suite_verdict.py'
foreach ($s in $suites) {
    Write-Host ">>> Running $($s.Name) ..."
    $argStr = "--headless --quit-after $($s.Timeout * 60) --path `"$PSScriptRoot`" -s $($s.Script)"
    $res = Invoke-GodotWithTimeout -ExePath $godot -Arguments $argStr -WallTimeoutSec $s.Timeout
    $code = $res.ExitCode
    $text = $res.Text

    # Suite identity = script basename, so it matches the CI side exactly
    # (ci.yml uses `basename ${suite} .gd`). The ratchet baseline is keyed by
    # script name, not by the display Name above.
    $suiteKey = [System.IO.Path]::GetFileNameWithoutExtension($s.Script)
    $verdictArgs = @($verdictScript, '--suite', $suiteKey, '--exit-code', "$code")
    if ($res.TimedOut) { $verdictArgs += '--timed-out' }
    $env:SUITE_OUT = $text
    $verdictOut = & python @verdictArgs 2>&1
    Remove-Item Env:/SUITE_OUT -ErrorAction SilentlyContinue
    $v = ''
    $reason = ''
    $assertions = 0
    foreach ($vline in $verdictOut) {
        if ($vline -match '^VERDICT=(.+)$') { $v = $Matches[1].Trim() }
        elseif ($vline -match '^VERDICT_REASON=(.+)$') { $reason = $Matches[1].Trim() }
        elseif ($vline -match '^ASSERTIONS=(\d+)$') { $assertions = [int]$Matches[1] }
    }

    if ($v -eq 'PASS') {
        Write-Host "[PASS] $($s.Name): $reason (assertions=$assertions)" -ForegroundColor Green
        $totalPassed += $assertions
    } elseif ($v -eq 'KNOWN_FAIL') {
        Write-Host "[KNOWN-FAIL] $($s.Name): $reason (assertions=$assertions)" -ForegroundColor Yellow
        $totalPassed += $assertions
    } else {
        Write-Host "[FAIL] $($s.Name): $reason (exit=$code timeout=$($res.TimedOut))" -ForegroundColor Red
        Write-Host $text
        $allOk = $false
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
