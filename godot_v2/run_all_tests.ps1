param(
    [int]$TimeoutSec = 30
)

$ErrorActionPreference = 'Continue'
$godot = Join-Path $PSScriptRoot '..\.tools\godot\Godot_v4.3-stable_win64_console.exe'
if (-not (Test-Path $godot)) {
    $godot = Join-Path $PSScriptRoot '..\.tools\godot\Godot_v4.3-stable_win64.exe'
}
if (-not (Test-Path $godot)) {
    Write-Error "Godot 4.3 executable not found under ..\.tools\godot\"
    exit 1
}

$suites = @(
    @{ Name = 'run_tests';      Script = 'res://tests/run_tests.gd';      Timeout = $TimeoutSec },
    @{ Name = 'deep_qa_suite';  Script = 'res://tests/deep_qa_suite.gd';  Timeout = [Math]::Max($TimeoutSec, 45) },
    @{ Name = 'ui_smoke_test';  Script = 'res://tests/ui_smoke_test.gd';  Timeout = $TimeoutSec },
    @{ Name = 'deep_ui_e2e';    Script = 'res://tests/deep_ui_e2e.gd';    Timeout = $TimeoutSec },
    @{ Name = 'audio_suite';    Script = 'res://tests/audio_suite.gd';    Timeout = $TimeoutSec }
)

$allOk = $true
foreach ($s in $suites) {
    Write-Host ">>> Running $($s.Name) ..."
    $out = & $godot --headless --quit-after ($s.Timeout * 60) --path $PSScriptRoot -s $s.Script 2>&1
    $code = $LASTEXITCODE
    $text = ($out | Out-String)
    $hasSentinel = $text.Contains('[SUITE_COMPLETE]')
    $hasScriptErr = $text.Contains('SCRIPT ERROR') -or $text.Contains('Parse Error')
    if ($code -ne 0 -or -not $hasSentinel -or $hasScriptErr) {
        Write-Host "[FAIL] $($s.Name) (exit=$code sentinel=$hasSentinel scriptErr=$hasScriptErr)" -ForegroundColor Red
        Write-Host $text
        $allOk = $false
    } else {
        $summary = ($out | Where-Object { $_ -match 'RESULTS:|\[PASS\]' } | Select-Object -Last 1)
        Write-Host "[PASS] $($s.Name): $summary" -ForegroundColor Green
    }
}

if (-not $allOk) {
    exit 1
}
Write-Host "ALL 5 GODOT V2 TEST SUITES VERIFIED CLEANLY." -ForegroundColor Cyan
exit 0
