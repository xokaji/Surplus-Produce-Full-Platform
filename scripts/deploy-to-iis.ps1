# ==============================================================================
# Surplify - Deploy to IIS Production Script
# Run this script in an Elevated (Run as Administrator) PowerShell window.
# ==============================================================================

param (
    [string]$SourcePublishDir = "$PSScriptRoot\..\publish",
    [string]$SourceWebUiDir   = "$PSScriptRoot\..\frontend\admin-app\dist",
    [string]$TargetApiDir     = "C:\inetpub\wwwroot\WebAPI",
    [string]$TargetUiDir      = "C:\inetpub\wwwroot\WebUI"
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
Write-Host "`n[1/5] Stopping IIS (iisreset /stop)..." -ForegroundColor Yellow
iisreset /stop

# 3. Deploy WebAPI
Write-Host "`n[2/5] Deploying WebAPI to $TargetApiDir..." -ForegroundColor Yellow
if (-not (Test-Path $TargetApiDir)) {
    New-Item -ItemType Directory -Path $TargetApiDir -Force | Out-Null
}

# Use Robocopy to safely mirror binaries while EXCLUDING Uploads/ and serviceAccountKey.json
# /E = copy subdirectories including empty ones
# /XD = exclude directories (preserves existing uploads and logs)
# /XF = exclude files (preserves existing serviceAccountKey.json)
# /R:2 /W:2 = retry twice if needed
$resolvedApiSource = (Resolve-Path $SourcePublishDir).Path
Write-Host "  Copying from: $resolvedApiSource"
robocopy $resolvedApiSource $TargetApiDir /E /XD "Uploads" "logs" /XF "serviceAccountKey.json" /R:2 /W:2 | Out-Null

# Ensure serviceAccountKey.json exists in target if missing
if (-not (Test-Path "$TargetApiDir\serviceAccountKey.json") -and (Test-Path "$PSScriptRoot\..\backend\WebApi\SurplusPlatformApi\serviceAccountKey.json")) {
    Copy-Item "$PSScriptRoot\..\backend\WebApi\SurplusPlatformApi\serviceAccountKey.json" "$TargetApiDir\" -Force
    Write-Host "  [+] Seeded serviceAccountKey.json to $TargetApiDir" -ForegroundColor Green
}

# 4. Deploy WebUI (React Admin)
Write-Host "`n[3/5] Deploying React Admin SPA to $TargetUiDir..." -ForegroundColor Yellow
if (-not (Test-Path $TargetUiDir)) {
    New-Item -ItemType Directory -Path $TargetUiDir -Force | Out-Null
}

$resolvedUiSource = (Resolve-Path $SourceWebUiDir).Path
Write-Host "  Copying from: $resolvedUiSource"
robocopy $resolvedUiSource $TargetUiDir /E /R:2 /W:2 | Out-Null

# 5. Set NTFS Permissions for IIS
Write-Host "`n[4/5] Setting folder permissions for IIS_IUSRS and IUSR..." -ForegroundColor Yellow
icacls "$TargetApiDir" /grant "IIS_IUSRS:(OI)(CI)F" /grant "IUSR:(OI)(CI)F" /T /Q | Out-Null
icacls "$TargetUiDir"  /grant "IIS_IUSRS:(OI)(CI)R" /grant "IUSR:(OI)(CI)R" /T /Q | Out-Null

# 6. Start IIS
Write-Host "`n[5/5] Starting IIS (iisreset /start)..." -ForegroundColor Yellow
iisreset /start

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "   Deployment to IIS Completed Successfully!              " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "Web API:        http://localhost/WebAPI" -ForegroundColor Cyan
Write-Host "Swagger UI:     http://localhost/WebAPI/swagger" -ForegroundColor Cyan
Write-Host "Admin Web:      http://localhost/WebUI" -ForegroundColor Cyan
Write-Host "Cloudflare API: https://api.surplify.dpdns.org/api" -ForegroundColor Cyan
