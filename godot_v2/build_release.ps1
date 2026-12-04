param(
    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',
    [switch]$SkipTests,
    [switch]$CreateZip
)

$ErrorActionPreference = 'Stop'
$projectDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $projectDir

$godot = Join-Path $repoRoot '.tools\godot\Godot_v4.3-stable_win64_console.exe'
if (-not (Test-Path $godot)) {
    $godot = Join-Path $repoRoot '.tools\godot\Godot_v4.3-stable_win64.exe'
}
if (-not (Test-Path $godot)) {
    Write-Error "Godot 4.3 executable not found under $repoRoot\.tools\godot\"
    exit 1
}

# Sync local cached 4.3.stable templates to %APPDATA%\Godot\export_templates\4.3.stable if present
$localTpl = Join-Path $repoRoot '.tools\godot-export-templates\4.3.stable'
$appdataTpl = Join-Path $env:APPDATA 'Godot\export_templates\4.3.stable'
if ((Test-Path $localTpl) -and (-not (Test-Path (Join-Path $appdataTpl 'windows_release_x86_64.exe')))) {
    Write-Host ">>> Syncing Godot 4.3.stable export templates to APPDATA..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $appdataTpl -Force | Out-Null
    Copy-Item -Path (Join-Path $localTpl '*') -Destination $appdataTpl -Force
}

$reqTpl = if ($Configuration -eq 'Release') { 'windows_release_x86_64.exe' } else { 'windows_debug_x86_64.exe' }
if (-not (Test-Path (Join-Path $appdataTpl $reqTpl))) {
    Write-Error "Missing Godot 4.3.stable export template: $appdataTpl\$reqTpl"
    exit 1
}

if (-not $SkipTests) {
    Write-Host ">>> Running automated test suites before packaging..." -ForegroundColor Cyan
    & (Join-Path $projectDir 'run_all_tests.ps1')
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Pre-export tests failed. Aborting build."
        exit 1
    }
}

# Ensure Godot resource import cache is up to date (including newly added app_icon.png)
Write-Host ">>> Importing/verifying project assets..." -ForegroundColor Cyan
& $godot --headless --path $projectDir --import 2>&1 | Out-Null

if ($Configuration -eq 'Release') {
    $preset = 'Windows Desktop'
    $exportFlag = '--export-release'
    $outDir = Join-Path $projectDir 'builds\win64'
    $outExe = Join-Path $outDir 'ZGC_Chronicles_v2.exe'
} else {
    $preset = 'Windows Desktop (Debug Console)'
    $exportFlag = '--export-debug'
    $outDir = Join-Path $projectDir 'builds\win64_debug'
    $outExe = Join-Path $outDir 'ZGC_Chronicles_v2_debug.exe'
}

New-Item -ItemType Directory -Path $outDir -Force | Out-Null
Write-Host ">>> Exporting [$preset] -> $outExe ..." -ForegroundColor Cyan
& $godot --headless --path $projectDir $exportFlag $preset $outExe
if ($LASTEXITCODE -ne 0) {
    Write-Error "Godot export failed with exit code $LASTEXITCODE"
    exit 1
}

if (-not (Test-Path $outExe)) {
    Write-Error "Export succeeded but output binary was not created: $outExe"
    exit 1
}

# Read single-source product metadata as UTF-8 from project.godot (safe under PowerShell 5.1 without BOM)
$projText = [System.IO.File]::ReadAllText((Join-Path $projectDir 'project.godot'), [System.Text.Encoding]::UTF8)
$appName = 'ZGC Chronicles'
$appVersion = '2.0.0'
$appDesc = 'Zhongguancun Tech Business Simulation (1984-2026)'
if ($projText -match 'config/name="([^"]+)"') { $appName = $Matches[1] }
if ($projText -match 'config/version="([^"]+)"') { $appVersion = $Matches[1] }
if ($projText -match 'config/description="([^"]+)"') { $appDesc = $Matches[1] }
$peVersion = if ($appVersion -match '^\d+\.\d+\.\d+$') { "$appVersion.0" } else { '2.0.0.0' }

# Stamp Windows native .ico & PE version metadata via rcedit if available (safe with embed_pck=false)
$rcedit = Join-Path $repoRoot '.tools\rcedit\rcedit-x64.exe'
if (-not (Test-Path $rcedit)) {
    $cmd = Get-Command rcedit-x64.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { $cmd = Get-Command rcedit.exe -ErrorAction SilentlyContinue }
    if ($cmd) { $rcedit = $cmd.Source } else { $rcedit = $null }
}
$icoPath = Join-Path $projectDir 'assets\branding\app_icon.ico'
if ($rcedit -and (Test-Path $icoPath)) {
    Write-Host ">>> Applying native Windows icon & PE metadata via rcedit..." -ForegroundColor Cyan
    & $rcedit $outExe `
        --set-icon $icoPath `
        --set-file-version $peVersion `
        --set-product-version $peVersion `
        --set-version-string "ProductName" $appName `
        --set-version-string "FileDescription" $appDesc `
        --set-version-string "CompanyName" "Zhongguancun V2 Studio" `
        --set-version-string "LegalCopyright" "Copyright (c) 2026 Zhongguancun V2 Studio"
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "rcedit exited with code $LASTEXITCODE"
    }
} else {
    Write-Host ">>> Note: rcedit not found under .tools\rcedit\rcedit-x64.exe (skipping PE icon stamp; runtime window icon still active)." -ForegroundColor Yellow
}

$pckPath = [System.IO.Path]::ChangeExtension($outExe, '.pck')
Write-Host ">>> Build artifacts:" -ForegroundColor Green
Get-ChildItem $outDir | Select-Object Name, @{Name='MB';Expression={[Math]::Round($_.Length / 1MB, 2)}} | Format-Table -AutoSize

if ($CreateZip) {
    $zipName = if ($Configuration -eq 'Release') { "ZGC_Chronicles_v$appVersion`_win64.zip" } else { "ZGC_Chronicles_v$appVersion`_win64_debug.zip" }
    $zipPath = Join-Path (Split-Path -Parent $outDir) $zipName
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
    Write-Host ">>> Creating distribution archive -> $zipPath ..." -ForegroundColor Cyan
    Compress-Archive -Path (Join-Path $outDir '*') -DestinationPath $zipPath -CompressionLevel Optimal
    $zipInfo = Get-Item $zipPath
    Write-Host ("    Archive ready: {0} ({1:N2} MB)" -f $zipInfo.FullName, ($zipInfo.Length / 1MB)) -ForegroundColor Green
}

Write-Host "BUILD COMPLETE." -ForegroundColor Cyan
exit 0
