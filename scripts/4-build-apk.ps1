param(
    [string]$ApiUrl = ""
)

$ErrorActionPreference = "Stop"
$appDir = Join-Path $PSScriptRoot "..\app"
Set-Location $appDir

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: Flutter SDK is not installed or not on PATH." -ForegroundColor Red
    Write-Host "Install Flutter from: https://docs.flutter.dev/get-started/install/windows" -ForegroundColor Yellow
    exit 1
}

if ([string]::IsNullOrWhiteSpace($ApiUrl)) {
    $ipObj = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.InterfaceAlias -notmatch "Loopback|vEthernet" -and $_.IPAddress -notlike "169.254.*" } |
        Select-Object -First 1
    if ($ipObj) {
        $ApiUrl = "http://$($ipObj.IPAddress):5000/api"
        Write-Host "Auto-detected PC IPv4 for APK: $ApiUrl" -ForegroundColor Cyan
    } else {
        $ApiUrl = "http://10.0.2.2:5000/api"
        Write-Host "Defaulting APK API URL to: $ApiUrl" -ForegroundColor Yellow
    }
}

if (-not (Test-Path "android\gradlew.bat")) {
    Write-Host "Generating missing Android Gradle wrapper (preserving AndroidManifest.xml and build.gradle)..." -ForegroundColor Cyan
    flutter create . --org com.localtransit --platforms=android
}

Write-Host "Fetching Flutter packages..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Building Release APK with API_BASE_URL=$ApiUrl ..." -ForegroundColor Green
flutter build apk --release --dart-define=API_BASE_URL=$ApiUrl
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$apkPath = Join-Path $appDir "build\app\outputs\flutter-apk\app-release.apk"
Write-Host ""
Write-Host "APK built successfully!" -ForegroundColor Green
Write-Host "Location: $apkPath" -ForegroundColor Green
Write-Host "Copy this APK to your Android phone and tap it to install." -ForegroundColor Yellow
