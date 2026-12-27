param(
    [switch]$Seed
)

$ErrorActionPreference = "Stop"
$backendDir = Join-Path $PSScriptRoot "..\backend"
Set-Location $backendDir

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: Node.js is not installed or not on PATH." -ForegroundColor Red
    exit 1
}

if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created backend/.env from .env.example" -ForegroundColor Yellow
}

if (-not (Test-Path "node_modules")) {
    Write-Host "Installing backend npm packages..." -ForegroundColor Cyan
    npm install
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if ($Seed) {
    Write-Host "Seeding Bengaluru sample data into MongoDB..." -ForegroundColor Cyan
    npm run seed
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "Starting NammaTransit API at http://localhost:5000 ..." -ForegroundColor Green
Write-Host "Health check: http://localhost:5000/api/health" -ForegroundColor Green
npm start
