param(
    [int]$Port = 8080,
    [string]$ApiUrl = "http://localhost:5000/api"
)

$ErrorActionPreference = "Stop"
$appDir = Join-Path $PSScriptRoot "..\app"
Set-Location $appDir

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: Flutter SDK is not installed or not on PATH." -ForegroundColor Red
    Write-Host "Install Flutter from: https://docs.flutter.dev/get-started/install/windows" -ForegroundColor Yellow
    Write-Host "Then reopen PowerShell and run this script again." -ForegroundColor Yellow
    exit 1
}

if (-not (Test-Path "web\favicon.png")) {
    Write-Host "Generating missing Flutter platform boilerplate (preserving your custom configs)..." -ForegroundColor Cyan
    flutter create . --org com.localtransit --platforms=android,ios,web
}

Write-Host "Fetching Flutter packages..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Launching NammaTransit Web at http://localhost:$Port ..." -ForegroundColor Green
flutter run -d chrome --web-port $Port --dart-define=API_BASE_URL=$ApiUrl
