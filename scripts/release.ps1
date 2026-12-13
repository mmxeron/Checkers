param(
    [switch]$NoBump,
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'

$pubspecPath = Join-Path $PSScriptRoot '..\pubspec.yaml'
$pubspecContent = Get-Content -Path $pubspecPath -Raw

if ($pubspecContent -notmatch '(?m)^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$') {
    throw 'Could not parse version line (expected X.Y.Z+N) in pubspec.yaml.'
}

$major = [int]$Matches[1]
$minor = [int]$Matches[2]
$patch = [int]$Matches[3]
$build = [int]$Matches[4]

$oldVersion = "$major.$minor.$patch"

if (-not $NoBump) {
    $patch += 1
    $build += 1
    $newSemver = "$major.$minor.$patch"
    $newPubspecVersion = "$newSemver+$build"
    $updatedContent = $pubspecContent -replace '(?m)^version:\s*\d+\.\d+\.\d+\+\d+\s*$', "version: $newPubspecVersion"
    Set-Content -Path $pubspecPath -Value $updatedContent -NoNewline
    Write-Host "Version bumped: v$oldVersion -> v$newSemver (Android versionCode: $build)" -ForegroundColor Green
} else {
    $newSemver = $oldVersion
    Write-Host "Keeping current version: v$newSemver (Android versionCode: $build)" -ForegroundColor Yellow
}

if (-not $SkipTests) {
    Write-Host 'Running flutter analyze...' -ForegroundColor Cyan
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'flutter analyze failed.' }

    Write-Host 'Running flutter test...' -ForegroundColor Cyan
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'flutter test failed.' }
}

$keyPropsPath = Join-Path $PSScriptRoot '..\android\key.properties'
if (-not (Test-Path $keyPropsPath)) {
    Write-Warning 'android/key.properties not found! Build will be signed with debug key (not accepted by Google Play Store).'
}

Write-Host "Building Android App Bundle (.aab) for v$newSemver..." -ForegroundColor Cyan
flutter build appbundle --release
if ($LASTEXITCODE -ne 0) { throw 'flutter build appbundle failed.' }

Write-Host "Building Android APK (.apk) for v$newSemver..." -ForegroundColor Cyan
flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw 'flutter build apk failed.' }

$distDir = Join-Path $PSScriptRoot '..\dist'
New-Item -ItemType Directory -Force -Path $distDir | Out-Null

$aabSrc = Join-Path $PSScriptRoot '..\build\app\outputs\bundle\release\app-release.aab'
$apkSrc = Join-Path $PSScriptRoot '..\build\app\outputs\flutter-apk\app-release.apk'

$aabDest = Join-Path $distDir "checkers-v$newSemver.aab"
$apkDest = Join-Path $distDir "checkers-v$newSemver.apk"

Copy-Item -Path $aabSrc -Destination $aabDest -Force
Copy-Item -Path $apkSrc -Destination $apkDest -Force

Write-Host ''
Write-Host "Release v$newSemver (versionCode $build) ready in dist/:" -ForegroundColor Green
Write-Host "  AAB (Google Play): $aabDest"
Write-Host "  APK (Direct Test): $apkDest"
