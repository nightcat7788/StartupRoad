param(
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
# Preserve the signing identity used by the 3.6.2 installation, including its saves.
$passPath = Join-Path $repoRoot '.tools\android\startuproad-release-local.pass'
$keystorePath = Join-Path $repoRoot '.tools\android\startuproad-release-local.keystore'
if (-not (Test-Path -LiteralPath $keystorePath) -and -not (Test-Path -LiteralPath $passPath)) {
    $passPath = Join-Path $repoRoot '.tools\android\startuproad-release-local.txt'
    $keystorePath = Join-Path $repoRoot '.tools\android\startuproad-release-local-v2.keystore'
}
$buildScript = Join-Path $repoRoot 'godot_v2\build_release.ps1'

if (-not (Test-Path $passPath)) {
    throw "Local Android password file not found: $passPath"
}
if (-not (Test-Path $keystorePath)) {
    throw "Local Android keystore not found: $keystorePath"
}
$password = [System.IO.File]::ReadAllText($passPath, [System.Text.Encoding]::UTF8).Trim()
if (-not $password) {
    throw 'Local Android password file is empty.'
}

$env:ZGC_ANDROID_KEY_PASS = $password
try {
    & $buildScript -Configuration Release -Platform Android -SkipTests:$SkipTests `
        -AndroidKeystorePath $keystorePath
    $buildExit = $LASTEXITCODE
} finally {
    Remove-Item Env:ZGC_ANDROID_KEY_PASS -ErrorAction SilentlyContinue
}
exit $buildExit
