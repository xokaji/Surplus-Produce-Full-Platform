# ==============================================================================
# Surplify - Deploy to IIS Production Script
# Run this script in an Elevated (Run as Administrator) PowerShell window.
# ==============================================================================

param (
    [string]$SourcePublishDir = "$PSScriptRoot\..\publish",
    [string]$SourceWebUiDir   = "$PSScriptRoot\..\frontend\admin-app\dist",
    [string]$SourceMlDir      = "$PSScriptRoot\..\ml\ml-services",
    [string]$TargetApiDir     = "C:\inetpub\wwwroot\WebAPI",
    [string]$TargetUiDir      = "C:\inetpub\wwwroot\WebUI",
    [string]$TargetMlDir      = "C:\inetpub\wwwroot\ML",
    [switch]$SkipApi          = $false,
    [switch]$SkipUi           = $false,
    [switch]$SkipMl           = $false
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "         Surplify IIS Production Deployment               " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Check Administrator Privileges
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "[ERROR] This script must be run as Administrator!" -ForegroundColor Red
    Write-Host "Please right-click PowerShell and select 'Run as Administrator'." -ForegroundColor Yellow
    exit 1
}

# 2. Stop IIS to unlock binaries
Write-Host "`n[1/6] Stopping IIS (iisreset /stop)..." -ForegroundColor Yellow
iisreset /stop

# 3. Deploy WebAPI
if (-not $SkipApi) {
    Write-Host "`n[2/6] Deploying WebAPI to $TargetApiDir..." -ForegroundColor Yellow
    if (-not (Test-Path $TargetApiDir)) {
        New-Item -ItemType Directory -Path $TargetApiDir -Force | Out-Null
    }

    # Use Robocopy to safely mirror binaries while EXCLUDING Uploads/ and serviceAccountKey.json
    $resolvedApiSource = (Resolve-Path $SourcePublishDir).Path
    Write-Host "  Copying from: $resolvedApiSource"
    robocopy $resolvedApiSource $TargetApiDir /E /XD "Uploads" "logs" /XF "serviceAccountKey.json" /R:2 /W:2 | Out-Null

    # Ensure serviceAccountKey.json exists in target if missing
    if (-not (Test-Path "$TargetApiDir\serviceAccountKey.json") -and (Test-Path "$PSScriptRoot\..\backend\WebApi\SurplusPlatformApi\serviceAccountKey.json")) {
        Copy-Item "$PSScriptRoot\..\backend\WebApi\SurplusPlatformApi\serviceAccountKey.json" "$TargetApiDir\" -Force
        Write-Host "  [+] Seeded serviceAccountKey.json to $TargetApiDir" -ForegroundColor Green
    }

    icacls "$TargetApiDir" /grant "IIS_IUSRS:(OI)(CI)F" /grant "IUSR:(OI)(CI)F" /T /Q | Out-Null
    Write-Host "  [+] WebAPI deployment completed." -ForegroundColor Green
} else {
    Write-Host "`n[2/6] Skipping WebAPI deployment (-SkipApi specified)." -ForegroundColor Gray
}

# 4. Deploy WebUI (React Admin)
if (-not $SkipUi) {
    Write-Host "`n[3/6] Deploying React Admin SPA to $TargetUiDir..." -ForegroundColor Yellow
    if (-not (Test-Path $TargetUiDir)) {
        New-Item -ItemType Directory -Path $TargetUiDir -Force | Out-Null
    }

    $resolvedUiSource = (Resolve-Path $SourceWebUiDir).Path
    Write-Host "  Copying from: $resolvedUiSource"
    robocopy $resolvedUiSource $TargetUiDir /E /R:2 /W:2 | Out-Null

    icacls "$TargetUiDir"  /grant "IIS_IUSRS:(OI)(CI)R" /grant "IUSR:(OI)(CI)R" /T /Q | Out-Null
    Write-Host "  [+] WebUI deployment completed." -ForegroundColor Green
} else {
    Write-Host "`n[3/6] Skipping WebUI deployment (-SkipUi specified)." -ForegroundColor Gray
}

# 5. Deploy ML Services (FastAPI + httpPlatformHandler)
if (-not $SkipMl) {
    Write-Host "`n[4/6] Deploying ML Services to $TargetMlDir..." -ForegroundColor Yellow
    if (-not (Test-Path $TargetMlDir)) {
        New-Item -ItemType Directory -Path $TargetMlDir -Force | Out-Null
    }

    $resolvedMlSource = (Resolve-Path $SourceMlDir).Path
    Write-Host "  Copying from: $resolvedMlSource"
    # Copy api/, models/, web.config, requirements.txt, while excluding venv, logs, pycache, data, notebooks
    robocopy $resolvedMlSource $TargetMlDir /E /XD ".venv" "venv" "__pycache__" "notebooks" "data" "logs" /XF "*.pyc" /R:2 /W:2 | Out-Null

    # Ensure logs directory exists for uvicorn stdout logs
    if (-not (Test-Path "$TargetMlDir\logs")) {
        New-Item -ItemType Directory -Path "$TargetMlDir\logs" -Force | Out-Null
    }

    # Ensure python venv exists
    if (-not (Test-Path "$TargetMlDir\.venv\Scripts\python.exe")) {
        Write-Host "  [+] Creating Python virtual environment in $TargetMlDir\.venv..." -ForegroundColor Cyan
        python -m venv "$TargetMlDir\.venv"
        & "$TargetMlDir\.venv\Scripts\python.exe" -m pip install --upgrade pip
        & "$TargetMlDir\.venv\Scripts\python.exe" -m pip install -r "$TargetMlDir\requirements.txt"
    }

    icacls "$TargetMlDir" /grant "IIS_IUSRS:(OI)(CI)F" /grant "IUSR:(OI)(CI)F" /T /Q | Out-Null
    Write-Host "  [+] ML Services deployment completed." -ForegroundColor Green
} else {
    Write-Host "`n[4/6] Skipping ML Services deployment (-SkipMl specified)." -ForegroundColor Gray
}

# 6. Verify and set general IIS permissions
Write-Host "`n[5/6] Finalizing permissions..." -ForegroundColor Yellow
if (Test-Path $TargetApiDir) { icacls "$TargetApiDir" /grant "IIS_IUSRS:(OI)(CI)F" /grant "IUSR:(OI)(CI)F" /T /Q | Out-Null }
if (Test-Path $TargetUiDir)  { icacls "$TargetUiDir"  /grant "IIS_IUSRS:(OI)(CI)R" /grant "IUSR:(OI)(CI)R" /T /Q | Out-Null }
if (Test-Path $TargetMlDir)  { icacls "$TargetMlDir"  /grant "IIS_IUSRS:(OI)(CI)F" /grant "IUSR:(OI)(CI)F" /T /Q | Out-Null }

# 7. Start IIS
Write-Host "`n[6/6] Starting IIS (iisreset /start)..." -ForegroundColor Yellow
iisreset /start

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "   Deployment to IIS Completed Successfully!              " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "Web API:        http://localhost/WebAPI" -ForegroundColor Cyan
Write-Host "Swagger UI:     http://localhost/WebAPI/swagger" -ForegroundColor Cyan
Write-Host "Admin Web:      http://localhost/WebUI" -ForegroundColor Cyan
Write-Host "ML Service:     http://localhost/ML" -ForegroundColor Cyan
Write-Host "ML Health:      http://localhost/ML/health" -ForegroundColor Cyan
Write-Host "ML Docs:        http://localhost/ML/docs" -ForegroundColor Cyan
Write-Host "Cloudflare API: https://api.surplify.dpdns.org/api" -ForegroundColor Cyan
