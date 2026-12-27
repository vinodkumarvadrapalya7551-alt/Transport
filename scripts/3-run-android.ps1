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
        Write-Host "Auto-detected PC IPv4: $($ipObj.IPAddress)" -ForegroundColor Cyan
    } else {
        $ApiUrl = "http://10.0.2.2:5000/api"
        Write-Host "Could not detect Wi-Fi IP; defaulting to Android Emulator URL: $ApiUrl" -ForegroundColor Yellow
    }
}

Write-Host "Using Backend API URL: $ApiUrl" -ForegroundColor Green
Write-Host "Ensure your Android phone is connected via USB Debugging and on the same Wi-Fi network." -ForegroundColor Yellow

if (-not (Test-Path "android\gradlew.bat")) {
    Write-Host "Generating missing Android Gradle wrapper (preserving AndroidManifest.xml and build.gradle)..." -ForegroundColor Cyan
    flutter create . --org com.localtransit --platforms=android
}

flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

flutter run --dart-define=API_BASE_URL=$ApiUrl
