param(
    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',
    [switch]$SkipTests,
    [switch]$CreateZip,
    [string]$SignCertThumbprint = ''
)

$ErrorActionPreference = 'Stop'
$projectDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $projectDir

$godotCandidates = @()
if ($env:GODOT_BIN) {
    $godotCandidates += $env:GODOT_BIN
}
$godotCandidates += @(
    (Join-Path $repoRoot '.tools\godot\Godot_v4.3-stable_win64_console.exe'),
    (Join-Path $repoRoot '.tools\godot\Godot_v4.3-stable_win64.exe'),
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
    Write-Error "Godot 4.3 executable not found (checked GODOT_BIN, $repoRoot\.tools\godot\, and C:\YQwork\zgcv2\.tools\godot\)"
    exit 1
}
Write-Host ">>> Using Godot binary: $godot" -ForegroundColor Cyan

# Sync local cached 4.3.stable templates to %APPDATA%\Godot\export_templates\4.3.stable if present
$localTpl = Join-Path $repoRoot '.tools\godot-export-templates\4.3.stable'
if (-not (Test-Path $localTpl)) {
    $fallbackTpl = 'C:\YQwork\zgcv2\.tools\godot-export-templates\4.3.stable'
    if (Test-Path $fallbackTpl) { $localTpl = $fallbackTpl }
}
$appdataTpl = Join-Path $env:APPDATA 'Godot\export_templates\4.3.stable'
$reqTpl = if ($Configuration -eq 'Release') { 'windows_release_x86_64.exe' } else { 'windows_debug_x86_64.exe' }
if ((Test-Path $localTpl) -and (-not (Test-Path (Join-Path $appdataTpl $reqTpl)))) {
    Write-Host ">>> Syncing Godot 4.3.stable export templates to APPDATA..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $appdataTpl -Force | Out-Null
    Copy-Item -Path (Join-Path $localTpl '*') -Destination $appdataTpl -Force
}

if (-not (Test-Path (Join-Path $appdataTpl $reqTpl))) {
    Write-Error "Missing Godot 4.3.stable export template: $appdataTpl\$reqTpl"
    exit 1
}

if (-not $SkipTests) {
    $validatorScript = Join-Path $repoRoot 'tools\validate_data.py'
    if (Test-Path $validatorScript) {
        Write-Host ">>> Running JSON data integrity validator..." -ForegroundColor Cyan
        & python $validatorScript
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Data validation failed. Aborting build."
            exit 1
        }
    }
    Write-Host ">>> Running automated test suites before packaging..." -ForegroundColor Cyan
    & (Join-Path $projectDir 'run_all_tests.ps1')
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Pre-export tests failed. Aborting build."
        exit 1
    }
}

# Ensure Godot resource import cache is up to date (including newly added app_icon.png)
Write-Host ">>> Importing/verifying project assets..." -ForegroundColor Cyan
$importOut = & $godot --headless --path $projectDir --import 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host ($importOut | Out-String)
    Write-Error "Godot --import failed with exit code $LASTEXITCODE"
    exit 1
}

if ($Configuration -eq 'Release') {
    $preset = 'Windows Desktop'
    $exportFlag = '--export-release'
    $outDir = Join-Path $projectDir 'builds\win64'
    $outExe = Join-Path $outDir 'StartupRoad.exe'
} else {
    $preset = 'Windows Desktop (Debug Console)'
    $exportFlag = '--export-debug'
    $outDir = Join-Path $projectDir 'builds\win64_debug'
    $outExe = Join-Path $outDir 'StartupRoad_debug.exe'
}

if (Test-Path $outDir) {
    Remove-Item -Path $outDir -Recurse -Force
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
$appName = 'Startup Road'
$appVersion = '2.0.0'
$appDesc = 'Startup Road (1984-2026 Tech Business Simulation)'
if ($projText -match 'config/name="([^"]+)"') { $appName = $Matches[1] }
if ($projText -match 'config/version="([^"]+)"') { $appVersion = $Matches[1] }
if ($projText -match 'config/description="([^"]+)"') { $appDesc = $Matches[1] }
$peVersion = if ($appVersion -match '^\d+\.\d+\.\d+$') { "$appVersion.0" } else { '2.0.0.0' }

# Stamp Windows native .ico & PE version metadata via rcedit if available (safe with embed_pck=false)
$rceditCandidates = @(
    (Join-Path $repoRoot '.tools\rcedit\rcedit-x64.exe'),
    'C:\YQwork\zgcv2\.tools\rcedit\rcedit-x64.exe'
)
$rcedit = $null
foreach ($rcCand in $rceditCandidates) {
    if ($rcCand -and (Test-Path $rcCand)) {
        $rcedit = $rcCand
        break
    }
}
if (-not $rcedit) {
    $cmd = Get-Command rcedit-x64.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { $cmd = Get-Command rcedit.exe -ErrorAction SilentlyContinue }
    if ($cmd) { $rcedit = $cmd.Source }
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
        --set-version-string "CompanyName" "Startup Road Studio" `
        --set-version-string "LegalCopyright" "Copyright (c) 2026 Startup Road Studio"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "rcedit exited with code $LASTEXITCODE"
        exit 1
    }
} else {
    Write-Host ">>> Note: rcedit not found under .tools\rcedit\rcedit-x64.exe (skipping PE icon stamp; runtime window icon still active)." -ForegroundColor Yellow
}

if ($SignCertThumbprint) {
    $signtool = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if (-not $signtool) {
        Write-Error "SignCertThumbprint provided, but signtool.exe was not found on PATH."
        exit 1
    }
    Write-Host ">>> Code-signing $outExe with SHA256 certificate ($SignCertThumbprint)..." -ForegroundColor Cyan
    & $signtool.Source sign /sha1 $SignCertThumbprint /fd SHA256 /tr 'http://timestamp.digicert.com' /td SHA256 $outExe
    if ($LASTEXITCODE -ne 0) {
        Write-Error "signtool failed with exit code $LASTEXITCODE"
        exit 1
    }
}

# Copy third-party open-source license notices into distribution folder before hashing/zipping
$licenseSrc = Join-Path $repoRoot 'THIRD_PARTY_LICENSES.txt'
if (Test-Path $licenseSrc) {
    Copy-Item -Force -Path $licenseSrc -Destination (Join-Path $outDir 'THIRD_PARTY_LICENSES.txt')
}

$shaOutPath = Join-Path $outDir 'SHA256SUMS.txt'
$shaLines = @()
Get-ChildItem -Path $outDir -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object Name | ForEach-Object {
    $h = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $shaLines += "$h  $($_.Name)"
}
[System.IO.File]::WriteAllText($shaOutPath, ($shaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host ">>> Wrote SHA256 manifest: $shaOutPath" -ForegroundColor Cyan

$pckPath = [System.IO.Path]::ChangeExtension($outExe, '.pck')
Write-Host ">>> Build artifacts:" -ForegroundColor Green
Get-ChildItem $outDir | Select-Object Name, @{Name='MB';Expression={[Math]::Round($_.Length / 1MB, 2)}} | Format-Table -AutoSize

if ($CreateZip) {
    $zipName = if ($Configuration -eq 'Release') { "StartupRoad_v$appVersion`_win64.zip" } else { "StartupRoad_v$appVersion`_win64_debug.zip" }
    $buildsRoot = Split-Path -Parent $outDir
    $zipPath = Join-Path $buildsRoot $zipName
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
    Write-Host ">>> Creating distribution archive -> $zipPath ..." -ForegroundColor Cyan
    $zipped = $false
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        try {
            if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
            Compress-Archive -Path (Join-Path $outDir '*') -DestinationPath $zipPath -CompressionLevel Optimal -ErrorAction Stop
            $zipped = $true
            break
        } catch {
            if ($attempt -ge 8) { throw }
            Write-Warning "Compress-Archive attempt $attempt hit transient file lock (e.g. AV scan after rcedit); retrying in 3s..."
            Start-Sleep -Seconds 3
        }
    }
    if (-not $zipped) {
        Write-Error "Failed to create archive: $zipPath"
        exit 1
    }
    $zipInfo = Get-Item $zipPath
    $zipHash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $zipShaPath = Join-Path $buildsRoot 'SHA256SUMS.txt'
    $zipShaLines = @()
    Get-ChildItem -Path $buildsRoot -Filter '*.zip' -File | Sort-Object Name | ForEach-Object {
        $zh = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $zipShaLines += "$zh  $($_.Name)"
    }
    [System.IO.File]::WriteAllText($zipShaPath, ($zipShaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("    Archive ready: {0} ({1:N2} MB, sha256={2})" -f $zipInfo.FullName, ($zipInfo.Length / 1MB), $zipHash) -ForegroundColor Green
    Write-Host "    Archive SHA256 manifest: $zipShaPath" -ForegroundColor Cyan
}

Write-Host "BUILD COMPLETE." -ForegroundColor Cyan
exit 0
