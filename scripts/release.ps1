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

$oldVersion = "$major.$minor.$patch+$build"

if (-not $NoBump) {
    $patch += 1
    $build += 1
    $newVersion = "$major.$minor.$patch+$build"
    $updatedContent = $pubspecContent -replace '(?m)^version:\s*\d+\.\d+\.\d+\+\d+\s*$', "version: $newVersion"
    Set-Content -Path $pubspecPath -Value $updatedContent -NoNewline
    Write-Host "Version bumped: $oldVersion -> $newVersion" -ForegroundColor Green
} else {
    $newVersion = $oldVersion
    Write-Host "Keeping current version: $newVersion" -ForegroundColor Yellow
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

Write-Host "Building Android App Bundle (.aab) for v$newVersion..." -ForegroundColor Cyan
flutter build appbundle --release
if ($LASTEXITCODE -ne 0) { throw 'flutter build appbundle failed.' }

Write-Host "Building Android APK (.apk) for v$newVersion..." -ForegroundColor Cyan
flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw 'flutter build apk failed.' }

$distDir = Join-Path $PSScriptRoot '..\dist'
New-Item -ItemType Directory -Force -Path $distDir | Out-Null

$aabSrc = Join-Path $PSScriptRoot '..\build\app\outputs\bundle\release\app-release.aab'
$apkSrc = Join-Path $PSScriptRoot '..\build\app\outputs\flutter-apk\app-release.apk'

$aabDest = Join-Path $distDir "checkers-v$newVersion.aab"
$apkDest = Join-Path $distDir "checkers-v$newVersion.apk"

Copy-Item -Path $aabSrc -Destination $aabDest -Force
Copy-Item -Path $apkSrc -Destination $apkDest -Force

Write-Host ''
Write-Host "Release v$newVersion ready in dist/:" -ForegroundColor Green
Write-Host "  AAB (Google Play): $aabDest"
Write-Host "  APK (Direct Test): $apkDest"
