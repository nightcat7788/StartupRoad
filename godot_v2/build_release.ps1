param(
    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',
    [ValidateSet('Windows', 'Android', 'macOS', 'All')]
    [string]$Platform = 'Windows',
    [ValidateSet('Standalone', 'Steam', 'Both')]
    [string]$Target = 'Standalone',
    [int]$SteamAppId = 0,
    [switch]$SkipTests,
    [switch]$CreateZip,
    [string]$SignCertThumbprint = '',
    [string]$SignCertPfxPath = '',
    [string]$SignCertPfxPass = '',
    [string]$MacSignP12Path = '',
    [string]$MacSignP12Pass = '',
    [string]$MacNotaryApiKeyPath = '',
    [switch]$RequireStoreSigning,
    [string]$AndroidKeystorePath = '',
    [string]$AndroidKeyAlias = 'startuproad',
    [string]$AndroidKeyPass = '',
    [ValidateSet('Apk', 'Aab')]
    [string]$AndroidFormat = 'Apk'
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
    (Join-Path $repoRoot '.tools\godot\Godot_v4.3-stable_win64.exe')
)
$godot = $null
foreach ($cand in $godotCandidates) {
    if ($cand -and (Test-Path $cand)) {
        $godot = $cand
        break
    }
}
if (-not $godot) {
    Write-Error "Godot 4.3 executable not found (checked GODOT_BIN and $repoRoot\.tools\godot\)"
    exit 1
}
Write-Host ">>> Using Godot binary: $godot" -ForegroundColor Cyan

# Sync local cached 4.3.stable templates to %APPDATA%\Godot\export_templates\4.3.stable if present
$localTpl = Join-Path $repoRoot '.tools\godot-export-templates\4.3.stable'
$appdataTpl = Join-Path $env:APPDATA 'Godot\export_templates\4.3.stable'
$buildWin = ($Platform -eq 'Windows' -or $Platform -eq 'All')
$buildAnd = ($Platform -eq 'Android' -or $Platform -eq 'All')
$buildMac = ($Platform -eq 'macOS' -or $Platform -eq 'All')
$reqTpls = @()
if ($buildWin) {
    $reqTpls += if ($Configuration -eq 'Release') { 'windows_release_x86_64.exe' } else { 'windows_debug_x86_64.exe' }
}
if ($buildAnd) {
    $reqTpls += if ($Configuration -eq 'Release') { 'android_release.apk' } else { 'android_debug.apk' }
}
if ($buildMac) {
    $reqTpls += 'macos.zip'
}
$needSync = $false
foreach ($rt in $reqTpls) {
    if (-not (Test-Path (Join-Path $appdataTpl $rt))) { $needSync = $true; break }
}
if ((Test-Path $localTpl) -and $needSync) {
    Write-Host ">>> Syncing Godot 4.3.stable export templates to APPDATA..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $appdataTpl -Force | Out-Null
    Copy-Item -Path (Join-Path $localTpl '*') -Destination $appdataTpl -Force
}
foreach ($rt in $reqTpls) {
    if (-not (Test-Path (Join-Path $appdataTpl $rt))) {
        Write-Error "Missing Godot 4.3.stable export template: $appdataTpl\$rt"
        exit 1
    }
}

# Ensure Godot resource import cache is up to date before tests & export (handles newly added PNG/assets on fresh checkouts)
Write-Host ">>> Importing/verifying project assets..." -ForegroundColor Cyan
$importOut = & $godot --headless --path $projectDir --import 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host ($importOut | Out-String)
    Write-Error "Godot --import failed with exit code $LASTEXITCODE"
    exit 1
}

if (-not $SkipTests) {
    Write-Host ">>> Running automated test suites (includes validate_data.py) before packaging..." -ForegroundColor Cyan
    & (Join-Path $projectDir 'run_all_tests.ps1')
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Pre-export tests failed. Aborting build."
        exit 1
    }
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
$exportFlag = if ($Configuration -eq 'Release') { '--export-release' } else { '--export-debug' }
$buildsRoot = Join-Path $projectDir 'builds'
$licenseSrc = Join-Path $repoRoot 'THIRD_PARTY_LICENSES.txt'
$fontLicenseSrc = Join-Path $projectDir 'assets\fonts\LICENSE-OFL-1.1.txt'

if ($buildWin) {
    if ($Configuration -eq 'Release') {
        $preset = 'Windows Desktop'
        $outDir = Join-Path $projectDir 'builds\win64'
        $exeName = 'StartupRoad.exe'
    } else {
        $preset = 'Windows Desktop (Debug Console)'
        $outDir = Join-Path $projectDir 'builds\win64_debug'
        $exeName = 'StartupRoad_debug.exe'
    }

    if ($Target -eq 'Steam') {
        $outDir = Join-Path $projectDir 'builds\win64_steam'
    }
    $outExe = Join-Path $outDir $exeName
    if (Test-Path $outDir) {
        Remove-Item -Path $outDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    Write-Host ">>> Exporting [$preset] -> $outExe ..." -ForegroundColor Cyan
    & $godot --headless --path $projectDir $exportFlag $preset $outExe
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Godot Windows export failed with exit code $LASTEXITCODE"
        exit 1
    }
    if (-not (Test-Path $outExe)) {
        Write-Error "Export succeeded but output binary was not created: $outExe"
        exit 1
    }

    # Stamp Windows native .ico & PE version metadata via rcedit if available (safe with embed_pck=false)
    $rceditCandidates = @(
        (Join-Path $repoRoot '.tools\rcedit\rcedit-x64.exe')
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

    if (-not $SignCertThumbprint -and $env:ZGC_WIN_SIGN_THUMBPRINT) { $SignCertThumbprint = $env:ZGC_WIN_SIGN_THUMBPRINT }
    if (-not $SignCertPfxPath -and $env:ZGC_WIN_SIGN_PFX) { $SignCertPfxPath = $env:ZGC_WIN_SIGN_PFX }
    if (-not $SignCertPfxPass -and $env:ZGC_WIN_SIGN_PASS) { $SignCertPfxPass = $env:ZGC_WIN_SIGN_PASS }
    if ($SignCertThumbprint -or $SignCertPfxPath) {
        $signtool = Get-Command signtool.exe -ErrorAction SilentlyContinue
        if (-not $signtool) {
            Write-Error "Windows signing configured, but signtool.exe was not found on PATH."
            exit 1
        }
        if ($SignCertPfxPath) {
            if ($RequireStoreSigning) {
                Write-Error "RequireStoreSigning disallows signtool PFX /p on argv; configure SignCertThumbprint / ZGC_WIN_SIGN_THUMBPRINT in the certificate store instead."
                exit 1
            }
            Write-Warning "signtool PFX mode passes /p on argv; prefer certificate store thumbprint (/sha1) in shared CI environments."
            Write-Host ">>> Code-signing $outExe with PFX certificate ($SignCertPfxPath)..." -ForegroundColor Cyan
            & $signtool.Source sign /f $SignCertPfxPath /p $SignCertPfxPass /fd SHA256 /tr 'http://timestamp.digicert.com' /td SHA256 $outExe
        } else {
            Write-Host ">>> Code-signing $outExe with SHA256 certificate ($SignCertThumbprint)..." -ForegroundColor Cyan
            & $signtool.Source sign /sha1 $SignCertThumbprint /fd SHA256 /tr 'http://timestamp.digicert.com' /td SHA256 $outExe
        }
        if ($LASTEXITCODE -ne 0) {
            Write-Error "signtool failed with exit code $LASTEXITCODE"
            exit 1
        }
    } elseif ($RequireStoreSigning) {
        Write-Error "RequireStoreSigning set for Windows, but neither SignCertThumbprint/ZGC_WIN_SIGN_THUMBPRINT nor SignCertPfxPath/ZGC_WIN_SIGN_PFX is provided."
        exit 1
    }

    if (Test-Path $licenseSrc) {
        Copy-Item -Force -Path $licenseSrc -Destination (Join-Path $outDir 'THIRD_PARTY_LICENSES.txt')
    }
    if (Test-Path $fontLicenseSrc) {
        Copy-Item -Force -Path $fontLicenseSrc -Destination (Join-Path $outDir 'LICENSE-OFL-1.1.txt')
    }
    if ($Target -eq 'Steam' -and $SteamAppId -gt 0) {
        [System.IO.File]::WriteAllText((Join-Path $outDir 'steam_appid.txt'), "$SteamAppId", [System.Text.Encoding]::ASCII)
    }

    $shaOutPath = Join-Path $outDir 'SHA256SUMS.txt'
    $shaLines = @()
    Get-ChildItem -Path $outDir -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object Name | ForEach-Object {
        $h = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $shaLines += "$h  $($_.Name)"
    }
    [System.IO.File]::WriteAllText($shaOutPath, ($shaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ">>> Wrote SHA256 manifest: $shaOutPath" -ForegroundColor Cyan
    Write-Host ">>> Windows build artifacts:" -ForegroundColor Green
    Get-ChildItem $outDir | Select-Object Name, @{Name='MB';Expression={[Math]::Round($_.Length / 1MB, 2)}} | Format-Table -AutoSize

    if ($CreateZip) {
        $zipName = if ($Configuration -eq 'Release') { "StartupRoad_v$appVersion`_win64.zip" } else { "StartupRoad_v$appVersion`_win64_debug.zip" }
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
        Write-Host ("    Archive ready: {0} ({1:N2} MB, sha256={2})" -f $zipInfo.FullName, ($zipInfo.Length / 1MB), $zipHash) -ForegroundColor Green
    }
}

if ($buildAnd) {
    $andSub = if ($Configuration -eq 'Release') { 'android' } else { 'android_debug' }
    $andDir = Join-Path $buildsRoot $andSub
    $isAab = ($AndroidFormat -eq 'Aab')
    $pkgExt = if ($isAab) { 'aab' } else { 'apk' }
    $outPkgName = if ($Configuration -eq 'Release') { "StartupRoad_v$appVersion`_android.$pkgExt" } else { "StartupRoad_v$appVersion`_android_debug.$pkgExt" }
    $signedPkg = Join-Path $andDir $outPkgName

    if ($isAab) {
        $gradleBuildDir = Join-Path $projectDir 'android\build'
        $gradleBuildFile = Join-Path $gradleBuildDir 'build.gradle'
        if (-not (Test-Path $gradleBuildFile)) {
            Write-Error "Android AAB Gradle preflight failed: missing '$gradleBuildFile'. Install the Godot 4.3 Android Build Template (Project -> Install Android Build Template, or unpack android_source.zip into godot_v2\android\build) before exporting AAB."
            exit 1
        }
    }

    if (Test-Path $andDir) { Remove-Item -Path $andDir -Recurse -Force }
    New-Item -ItemType Directory -Path $andDir -Force | Out-Null

    # Locate JDK 17 (keytool/jarsigner) and Android SDK build-tools (zipalign/apksigner)
    $jdkCandidates = @($env:JAVA_HOME, (Join-Path $repoRoot '.tools\android\jdk17'))
    $jdkHome = $null
    foreach ($jc in $jdkCandidates) {
        if ($jc -and (Test-Path (Join-Path $jc 'bin\keytool.exe'))) { $jdkHome = $jc; break }
    }
    if (-not $jdkHome) {
        $ktCmd = Get-Command keytool.exe -ErrorAction SilentlyContinue
        if ($ktCmd) { $jdkHome = Split-Path -Parent (Split-Path -Parent $ktCmd.Source) }
    }
    if (-not $jdkHome) {
        Write-Error "JDK 17 (keytool.exe) not found (checked JAVA_HOME, .tools\android\jdk17, PATH)."
        exit 1
    }

    $sdkCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $repoRoot '.tools\android\sdk'), "$env:LOCALAPPDATA\Android\Sdk")
    $sdkHome = $null
    $btDir = $null
    foreach ($sc in $sdkCandidates) {
        if ($sc -and (Test-Path (Join-Path $sc 'build-tools'))) {
            $verDir = Get-ChildItem (Join-Path $sc 'build-tools') -Directory | Sort-Object Name -Descending | Select-Object -First 1
            if ($verDir -and (Test-Path (Join-Path $verDir.FullName 'apksigner.bat'))) {
                $sdkHome = $sc
                $btDir = $verDir.FullName
                break
            }
        }
    }
    if (-not $btDir) {
        Write-Error "Android build-tools (apksigner.bat / zipalign.exe) not found (checked ANDROID_HOME, .tools\android\sdk)."
        exit 1
    }

    # Back up global editor_settings-4.3.tres before temporarily setting headless Java/Android SDK paths
    $godotCfgDir = Join-Path $env:APPDATA 'Godot'
    New-Item -ItemType Directory -Path $godotCfgDir -Force | Out-Null
    $editorSettings = Join-Path $godotCfgDir 'editor_settings-4.3.tres'
    $editorSettingsHadOrig = Test-Path -LiteralPath $editorSettings
    $editorSettingsBackup = if ($editorSettingsHadOrig) { [System.IO.File]::ReadAllText($editorSettings, [System.Text.Encoding]::UTF8) } else { $null }
    $jdkFwd = ($jdkHome -replace '\\', '/')
    $sdkFwd = ($sdkHome -replace '\\', '/')
    $jdkEsc = $jdkFwd.Replace('$', '$$')
    $sdkEsc = $sdkFwd.Replace('$', '$$')
    try {
    if (-not $editorSettingsHadOrig) {
        $esBody = "[gd_resource type=`"EditorSettings`" format=3]`n`n[resource]`nexport/android/java_sdk_path = `"$jdkFwd`"`nexport/android/android_sdk_path = `"$sdkFwd`"`n"
        [System.IO.File]::WriteAllText($editorSettings, $esBody, (New-Object System.Text.UTF8Encoding($false)))
    } else {
        $esText = $editorSettingsBackup
        if ($esText -match '(?m)^export/android/java_sdk_path\s*=.*$') {
            $esText = [regex]::Replace($esText, '(?m)^export/android/java_sdk_path\s*=.*$', "export/android/java_sdk_path = `"$jdkEsc`"")
        } else {
            $esText = $esText.TrimEnd() + "`nexport/android/java_sdk_path = `"$jdkFwd`"`n"
        }
        if ($esText -match '(?m)^export/android/android_sdk_path\s*=.*$') {
            $esText = [regex]::Replace($esText, '(?m)^export/android/android_sdk_path\s*=.*$', "export/android/android_sdk_path = `"$sdkEsc`"")
        } else {
            $esText = $esText.TrimEnd() + "`nexport/android/android_sdk_path = `"$sdkFwd`"`n"
        }
        [System.IO.File]::WriteAllText($editorSettings, $esText, (New-Object System.Text.UTF8Encoding($false)))
    }

    $env:JAVA_HOME = $jdkHome
    $env:ANDROID_HOME = $sdkHome
    $env:ANDROID_SDK_ROOT = $sdkHome
    $env:PATH = "$(Join-Path $jdkHome 'bin');$env:PATH"
    $keytool = Join-Path $jdkHome 'bin\keytool.exe'
    $jarsigner = Join-Path $jdkHome 'bin\jarsigner.exe'
    $zipalign = Join-Path $btDir 'zipalign.exe'
    $apksigner = Join-Path $btDir 'apksigner.bat'

    if (-not $AndroidKeyPass) {
        $AndroidKeyPass = $env:ZGC_ANDROID_KEY_PASS
    }
    if (-not $AndroidKeyPass) {
        Write-Error "Android signing password required: pass -AndroidKeyPass or set ZGC_ANDROID_KEY_PASS."
        exit 1
    }

    $ksPath = $AndroidKeystorePath
    if ($RequireStoreSigning -and (-not $ksPath -or -not (Test-Path -LiteralPath $ksPath))) {
        Write-Error "RequireStoreSigning set for Android, but -AndroidKeystorePath '$ksPath' is missing or does not exist."
        exit 1
    }
    if (-not $ksPath) {
        $ksDir = Join-Path $repoRoot '.tools\android'
        New-Item -ItemType Directory -Path $ksDir -Force | Out-Null
        $ksPath = Join-Path $ksDir 'startuproad-release.keystore'
    }
    if (-not (Test-Path $ksPath)) {
        Write-Host ">>> Generating local Android signing keystore: $ksPath ..." -ForegroundColor Cyan
        $env:ZGC_SIGN_PASS_INTERNAL = $AndroidKeyPass
        try {
            & $keytool -genkeypair -v -keystore $ksPath -storetype PKCS12 -alias $AndroidKeyAlias `
                -keyalg RSA -keysize 2048 -validity 10000 `
                -storepass:env ZGC_SIGN_PASS_INTERNAL -keypass:env ZGC_SIGN_PASS_INTERNAL `
                -dname "CN=Startup Road Studio, OU=Games, O=Startup Road, L=Beijing, ST=Beijing, C=CN"
            $ktExitCode = $LASTEXITCODE
        } finally {
            Remove-Item Env:ZGC_SIGN_PASS_INTERNAL -ErrorAction SilentlyContinue
        }
        if ($ktExitCode -ne 0) {
            Write-Error "keytool failed with exit code $ktExitCode"
            exit 1
        }
    }

    if ($isAab) {
        if (-not (Test-Path $jarsigner)) {
            Write-Error "jarsigner.exe not found under JDK '$jdkHome\bin'."
            exit 1
        }
        $rawAab = Join-Path $andDir 'StartupRoad_raw.aab'
        Write-Host ">>> Exporting [Android (Google Play AAB)] -> $rawAab ..." -ForegroundColor Cyan
        & $godot --headless --path $projectDir $exportFlag 'Android (Google Play AAB)' $rawAab
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Godot Android AAB export failed with exit code $LASTEXITCODE"
            exit 1
        }
        if (-not (Test-Path $rawAab)) {
            Write-Error "Android AAB export succeeded but AAB was not created: $rawAab"
            exit 1
        }

        Write-Host ">>> Signing Android AAB via jarsigner (SHA256withRSA / SHA-256)..." -ForegroundColor Cyan
        $env:ZGC_SIGN_PASS_INTERNAL = $AndroidKeyPass
        try {
            & $jarsigner -sigalg SHA256withRSA -digestalg SHA-256 `
                -keystore $ksPath -storepass:env ZGC_SIGN_PASS_INTERNAL -keypass:env ZGC_SIGN_PASS_INTERNAL `
                -signedjar $signedPkg $rawAab $AndroidKeyAlias
            $jarExitCode = $LASTEXITCODE
        } finally {
            Remove-Item Env:ZGC_SIGN_PASS_INTERNAL -ErrorAction SilentlyContinue
        }
        if ($jarExitCode -ne 0) {
            Write-Error "jarsigner failed with exit code $jarExitCode"
            exit 1
        }

        Write-Host ">>> Verifying Android AAB signature..." -ForegroundColor Cyan
        $signedVerifyOut = (& $jarsigner -verify -certs $signedPkg 2>&1) | Out-String
        Write-Host $signedVerifyOut
        if ($LASTEXITCODE -ne 0 -or $signedVerifyOut -notmatch 'jar verified\.' -or $signedVerifyOut -match 'jar is unsigned') {
            Write-Error "jarsigner verify failed or AAB is unsigned (exit=$LASTEXITCODE)."
            exit 1
        }
        Remove-Item -Path $rawAab -Force -ErrorAction SilentlyContinue
    } else {
        $unsignedApk = Join-Path $andDir 'StartupRoad_unsigned.apk'
        $alignedApk = Join-Path $andDir 'StartupRoad_aligned.apk'
        Write-Host ">>> Exporting [Android] -> $unsignedApk ..." -ForegroundColor Cyan
        & $godot --headless --path $projectDir $exportFlag 'Android' $unsignedApk
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Godot Android export failed with exit code $LASTEXITCODE"
            exit 1
        }
        if (-not (Test-Path $unsignedApk)) {
            Write-Error "Android export succeeded but APK was not created: $unsignedApk"
            exit 1
        }

        Write-Host ">>> Running zipalign (4-byte page alignment for native libs)..." -ForegroundColor Cyan
        & $zipalign -p -f 4 $unsignedApk $alignedApk
        if ($LASTEXITCODE -ne 0) {
            Write-Error "zipalign failed with exit code $LASTEXITCODE"
            exit 1
        }

        Write-Host ">>> Signing Android APK via apksigner (v1+v2+v3)..." -ForegroundColor Cyan
        $env:ZGC_SIGN_PASS_INTERNAL = $AndroidKeyPass
        try {
            & $apksigner sign --ks $ksPath --ks-key-alias $AndroidKeyAlias `
                --ks-pass env:ZGC_SIGN_PASS_INTERNAL --key-pass env:ZGC_SIGN_PASS_INTERNAL `
                --out $signedPkg $alignedApk
            $signExitCode = $LASTEXITCODE
        } finally {
            Remove-Item Env:ZGC_SIGN_PASS_INTERNAL -ErrorAction SilentlyContinue
        }
        if ($signExitCode -ne 0) {
            Write-Error "apksigner sign failed with exit code $signExitCode"
            exit 1
        }

        Write-Host ">>> Verifying Android APK signature..." -ForegroundColor Cyan
        & $apksigner verify --print-certs $signedPkg
        if ($LASTEXITCODE -ne 0) {
            Write-Error "apksigner verify failed with exit code $LASTEXITCODE"
            exit 1
        }
        Remove-Item -Path $unsignedApk, $alignedApk, "$signedPkg.idsig" -Force -ErrorAction SilentlyContinue
    }
    } finally {
        if ($editorSettingsHadOrig) {
            [System.IO.File]::WriteAllText($editorSettings, $editorSettingsBackup, (New-Object System.Text.UTF8Encoding($false)))
        } elseif (Test-Path -LiteralPath $editorSettings) {
            Remove-Item -LiteralPath $editorSettings -Force -ErrorAction SilentlyContinue
        }
    }

    if (Test-Path $licenseSrc) {
        Copy-Item -Force -Path $licenseSrc -Destination (Join-Path $andDir 'THIRD_PARTY_LICENSES.txt')
    }
    if (Test-Path $fontLicenseSrc) {
        Copy-Item -Force -Path $fontLicenseSrc -Destination (Join-Path $andDir 'LICENSE-OFL-1.1.txt')
    }

    $andShaPath = Join-Path $andDir 'SHA256SUMS.txt'
    $andShaLines = @()
    Get-ChildItem -Path $andDir -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object Name | ForEach-Object {
        $ah = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $andShaLines += "$ah  $($_.Name)"
    }
    [System.IO.File]::WriteAllText($andShaPath, ($andShaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))

    $rootPkgPath = Join-Path $buildsRoot $outPkgName
    Copy-Item -Force -Path $signedPkg -Destination $rootPkgPath
    $pkgInfo = Get-Item $rootPkgPath
    $pkgHash = (Get-FileHash -Path $rootPkgPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $pkgLabel = if ($isAab) { 'Android AAB' } else { 'Android APK' }
    Write-Host ("    {0} ready: {1} ({2:N2} MB, sha256={3})" -f $pkgLabel, $pkgInfo.FullName, ($pkgInfo.Length / 1MB), $pkgHash) -ForegroundColor Green
}

if ($buildMac) {
    $macSub = if ($Configuration -eq 'Release') { 'macos' } else { 'macos_debug' }
    $macDir = Join-Path $buildsRoot $macSub
    $macZipName = if ($Configuration -eq 'Release') { "StartupRoad_v$appVersion`_macos.zip" } else { "StartupRoad_v$appVersion`_macos_debug.zip" }
    $macZip = Join-Path $macDir $macZipName

    if (Test-Path $macDir) { Remove-Item -Path $macDir -Recurse -Force }
    New-Item -ItemType Directory -Path $macDir -Force | Out-Null

    Write-Host ">>> Exporting [macOS] (Universal arm64 + x86_64) -> $macZip ..." -ForegroundColor Cyan
    & $godot --headless --path $projectDir $exportFlag 'macOS' $macZip
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Godot macOS export failed with exit code $LASTEXITCODE"
        exit 1
    }
    if (-not (Test-Path $macZip)) {
        Write-Error "macOS export succeeded but archive was not created: $macZip"
        exit 1
    }

    # Godot 4.3 built-in lipo/code-sign may produce a zero-byte executable on Windows.
    # Export unsigned, then ad-hoc sign the valid Universal app with portable rcodesign.
    $rcodesignCandidates = @($env:RCODESIGN_BIN, (Join-Path $repoRoot '.tools\apple-codesign-0.29.0-x86_64-pc-windows-msvc\rcodesign.exe'))
    $rcodesign = $null
    foreach ($rc in $rcodesignCandidates) {
        if ($rc -and (Test-Path $rc)) { $rcodesign = $rc; break }
    }
    if (-not $rcodesign) {
        Write-Error "rcodesign not found. Set RCODESIGN_BIN or install apple-codesign 0.29.0 under .tools."
        exit 1
    }
    if (-not $MacSignP12Path -and $env:ZGC_MAC_SIGN_P12) { $MacSignP12Path = $env:ZGC_MAC_SIGN_P12 }
    if (-not $MacSignP12Pass -and $env:ZGC_MAC_SIGN_PASS) { $MacSignP12Pass = $env:ZGC_MAC_SIGN_PASS }
    if (-not $MacNotaryApiKeyPath -and $env:ZGC_MAC_NOTARY_API_KEY) { $MacNotaryApiKeyPath = $env:ZGC_MAC_NOTARY_API_KEY }
    if ($RequireStoreSigning -and (-not $MacSignP12Path -or -not $MacNotaryApiKeyPath)) {
        Write-Error "RequireStoreSigning set for macOS, but ZGC_MAC_SIGN_P12 and ZGC_MAC_NOTARY_API_KEY must both be provided."
        exit 1
    }
    $macSignScript = Join-Path $repoRoot 'tools\sign_macos_release.py'
    $macSignArgs = @('--zip', $macZip, '--rcodesign', $rcodesign)
    if ($MacSignP12Path) {
        $macSignArgs += @('--p12', $MacSignP12Path)
        if ($MacSignP12Pass) { $env:ZGC_MAC_SIGN_PASS_INTERNAL = $MacSignP12Pass }
    }
    if ($MacNotaryApiKeyPath) {
        $macSignArgs += @('--notary-api-key', $MacNotaryApiKeyPath)
    }
    Write-Host ">>> Signing macOS Universal app via rcodesign..." -ForegroundColor Cyan
    try {
        & python $macSignScript @macSignArgs
        $macExit = $LASTEXITCODE
    } finally {
        Remove-Item Env:ZGC_MAC_SIGN_PASS_INTERNAL -ErrorAction SilentlyContinue
    }
    if ($macExit -ne 0) {
        Write-Error "macOS rcodesign failed with exit code $macExit"
        exit 1
    }
    if (Test-Path $licenseSrc) {
        Copy-Item -Force -Path $licenseSrc -Destination (Join-Path $macDir 'THIRD_PARTY_LICENSES.txt')
    }
    if (Test-Path $fontLicenseSrc) {
        Copy-Item -Force -Path $fontLicenseSrc -Destination (Join-Path $macDir 'LICENSE-OFL-1.1.txt')
    }

    $macShaPath = Join-Path $macDir 'SHA256SUMS.txt'
    $macShaLines = @()
    Get-ChildItem -Path $macDir -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object Name | ForEach-Object {
        $mh = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $macShaLines += "$mh  $($_.Name)"
    }
    [System.IO.File]::WriteAllText($macShaPath, ($macShaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))

    $rootMacZip = Join-Path $buildsRoot $macZipName
    Copy-Item -Force -Path $macZip -Destination $rootMacZip
    $macInfo = Get-Item $rootMacZip
    $macHash = (Get-FileHash -Path $rootMacZip -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host ("    macOS Universal ZIP ready: {0} ({1:N2} MB, sha256={2})" -f $macInfo.FullName, ($macInfo.Length / 1MB), $macHash) -ForegroundColor Green
}

# Refresh root builds\SHA256SUMS.txt covering all top-level release packages (*.zip, *.apk, and *.aab)
$topPkgs = Get-ChildItem -Path $buildsRoot -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.zip', '.apk', '.aab') } | Sort-Object Name
if ($topPkgs) {
    $zipShaPath = Join-Path $buildsRoot 'SHA256SUMS.txt'
    $zipShaLines = @()
    foreach ($tp in $topPkgs) {
        $zh = (Get-FileHash -Path $tp.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $zipShaLines += "$zh  $($tp.Name)"
    }
    [System.IO.File]::WriteAllText($zipShaPath, ($zipShaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ">>> Updated release manifest: $zipShaPath" -ForegroundColor Cyan
}

if ($buildWin -and ($Target -eq 'Steam' -or $Target -eq 'Both')) {
    $steamOut = Join-Path $projectDir 'builds\win64_steam'
    if ($Target -eq 'Both') {
        if (Test-Path $steamOut) { Remove-Item -Path $steamOut -Recurse -Force }
        Copy-Item -Path $outDir -Destination $steamOut -Recurse -Force
        if ($SteamAppId -gt 0) {
            [System.IO.File]::WriteAllText((Join-Path $steamOut 'steam_appid.txt'), "$SteamAppId", [System.Text.Encoding]::ASCII)
            $steamShaLines = @()
            Get-ChildItem -Path $steamOut -File | Where-Object { $_.Name -ne 'SHA256SUMS.txt' } | Sort-Object Name | ForEach-Object {
                $sh = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
                $steamShaLines += "$sh  $($_.Name)"
            }
            [System.IO.File]::WriteAllText((Join-Path $steamOut 'SHA256SUMS.txt'), ($steamShaLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
        }
    }
    Write-Host ">>> Steamworks build track ready at: $steamOut" -ForegroundColor Green
}

Write-Host "BUILD COMPLETE." -ForegroundColor Cyan
exit 0
