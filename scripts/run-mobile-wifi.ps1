# ==============================================================================
# Auto-detects local IPv4 and launches Flutter User App targeting local Backend
# Usage:
#   .\scripts\run-mobile-wifi.ps1
#   .\scripts\run-mobile-wifi.ps1 -d <device-id>
# ==============================================================================

$ErrorActionPreference = "Stop"

# Auto-detect active IPv4 address connected to default gateway
$activeConfig = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null } | Select-Object -First 1
$ip = $null

if ($activeConfig -and $activeConfig.IPv4Address) {
    $ip = $activeConfig.IPv4Address.IPAddress
}

if (-not $ip) {
    Write-Host "[!] Could not automatically detect active LAN IPv4. Falling back to localhost." -ForegroundColor Yellow
    $ip = "localhost"
} else {
    Write-Host "`n========================================================" -ForegroundColor Cyan
    Write-Host " [NET] Active Wi-Fi / LAN IPv4 Detected: $ip" -ForegroundColor Green
    Write-Host " [NET] Backend API Target: http://${ip}:5200/api" -ForegroundColor Cyan
    Write-Host "========================================================`n" -ForegroundColor Cyan
}

Push-Location "frontend/user_app"
try {
    flutter run --dart-define="API_BASE_URL=http://${ip}:5200/api" @args
} finally {
    Pop-Location
}
