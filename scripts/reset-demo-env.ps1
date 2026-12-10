# ==============================================================================
# Surplify - 1-Click Live Demo Environment Reset & IIS Warmup Script
# Resets PostgreSQL (SurplusSystem) to a spotless demo state centered around
# either KDU Ratmalana (for Viva Day) or Thorayaya, Kurunegala (for Home Rehearsal),
# and warms up IIS WebAPI + FastAPI ML so zero cold-start delay happens on stage.
#
# Usage:
#   .\scripts\reset-demo-env.ps1                         # Defaults to KDU Ratmalana
#   .\scripts\reset-demo-env.ps1 -Location kdu           # KDU Ratmalana (6.8190, 79.8920)
#   .\scripts\reset-demo-env.ps1 -Location kurunegala    # Thorayaya, Kurunegala (7.5128, 80.4186)
# ==============================================================================

param (
    [ValidateSet("kdu", "kurunegala")]
    [string]$Location = "kdu",
    [string]$DbPassword = $env:PGPASSWORD
)

$ErrorActionPreference = "Stop"

# Auto-read local Postgres password from appsettings.json if not provided via env/param
if (-not $DbPassword) {
    $appSettingsPath = Join-Path $PSScriptRoot "..\backend\WebApi\SurplusPlatformApi\appsettings.json"
    if (Test-Path $appSettingsPath) {
        $cfg = Get-Content $appSettingsPath -Raw | ConvertFrom-Json
        if ($cfg.ConnectionStrings.SurplusDb -match "Password=([^;]+)") {
            $DbPassword = $Matches[1]
        }
    }
}

$psql = "E:\POST\bin\psql.exe"
if (-not (Test-Path $psql)) {
    $psql = (Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
}
if (-not $psql) { $psql = "psql" }

if ($Location -eq "kurunegala") {
    $sqlPath = Join-Path $PSScriptRoot "demo_seed_kurunegala.sql"
    $label   = "Thorayaya, Kurunegala (7.5128, 80.4186)"
} else {
    $sqlPath = Join-Path $PSScriptRoot "demo_seed_kdu.sql"
    $label   = "KDU Ratmalana Campus (6.8190, 79.8920)"
}

$env:PGPASSWORD = $DbPassword

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host "  Surplify Live Demo Reset -> $label" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

Write-Host "[1/3] Resetting SurplusSystem database using $(Split-Path $sqlPath -Leaf)..." -ForegroundColor Yellow
& $psql -U postgres -h localhost -p 5432 -d SurplusSystem -v ON_ERROR_STOP=1 -f $sqlPath | Out-Null
Write-Host "  [+] Database seeded cleanly!" -ForegroundColor Green

Write-Host "`n[2/3] Verifying seeded record counts..." -ForegroundColor Yellow
@'
SELECT
  (SELECT count(*) FROM "Users") AS users,
  (SELECT count(*) FROM "SellerStores" WHERE "Status" = 'Approved') AS approved_stores,
  (SELECT count(*) FROM "SellerStores" WHERE "Status" = 'Pending') AS pending_stores,
  (SELECT count(*) FROM "DriverProfiles" WHERE "Status" = 'Approved' AND "IsAvailable" = true) AS online_drivers,
  (SELECT count(*) FROM "Produces" WHERE "IsDeleted" = false AND "ExpiryDate" > NOW()) AS active_produce,
  (SELECT count(*) FROM "Produces" WHERE "IsDeleted" = false AND "ExpiryDate" <= NOW()) AS expired_for_garbage_tab,
  (SELECT count(*) FROM "Orders" WHERE "Status" = 'Completed') AS completed_orders;
'@ | & $psql -U postgres -h localhost -p 5432 -d SurplusSystem

Write-Host "`n[3/3] Warming up IIS Production Services (WebAPI, ML, WebUI)..." -ForegroundColor Yellow
$endpoints = @(
    @{ Name = "IIS WebAPI Health";   Url = "https://api.surplify.dpdns.org/api/health" },
    @{ Name = "IIS Produce Catalog"; Url = "https://api.surplify.dpdns.org/api/produce" },
    @{ Name = "IIS ML FastAPI";      Url = "http://localhost:8000/health" },
    @{ Name = "IIS Admin WebUI";     Url = "http://localhost/WebUI" }
)

foreach ($ep in $endpoints) {
    try {
        $r = Invoke-WebRequest -Uri $ep.Url -TimeoutSec 12 -UseBasicParsing
        Write-Host ("  [OK] {0,-22} -> HTTP {1} ({2})" -f $ep.Name, $r.StatusCode, $ep.Url) -ForegroundColor Green
    } catch {
        Write-Host ("  [!!] {0,-22} -> FAILED: {1}" -f $ep.Name, $_.Exception.Message) -ForegroundColor Red
    }
}

Write-Host "`nDemo environment ($Location) is READY!" -ForegroundColor Cyan
Write-Host "  Seller (Primary): kamal.seller@surplify.lk    / Demo@1234" -ForegroundColor White
Write-Host "  Buyer  (Primary): nadeeka.buyer@surplify.lk   / Demo@1234" -ForegroundColor White
Write-Host "  Driver (Primary): sunil.driver@surplify.lk    / Demo@1234" -ForegroundColor White
Write-Host "  Admin  (Portal) : admin@surplify.lk           / Admin@1234 (or admin@admin.com)" -ForegroundColor White
Write-Host "  Pending KYC     : dilshan.pending@surplify.lk / Demo@1234`n" -ForegroundColor Gray
