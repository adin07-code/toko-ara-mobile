param(
    [string]$Message = ""
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "=== 1. Verifikasi Flutter Analyze & Test ===" -ForegroundColor Cyan
flutter analyze
if ($LASTEXITCODE -ne 0) {
    Write-Host "Analyze gagal! Push dibatalkan." -ForegroundColor Red
    exit 1
}

flutter test
if ($LASTEXITCODE -ne 0) {
    Write-Host "Test gagal! Push dibatalkan." -ForegroundColor Red
    exit 1
}

Write-Host "=== 2. Commit & Push Otomatis ke GitHub (adin07-code/toko-ara-mobile) ===" -ForegroundColor Cyan
git add -A
$changes = git status --porcelain
if ([string]::IsNullOrWhiteSpace($changes)) {
    Write-Host "Tidak ada perubahan lokal baru. Memastikan branch sinkron dengan origin/main..." -ForegroundColor Yellow
} else {
    if ([string]::IsNullOrWhiteSpace($Message)) {
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm"
        $Message = "chore: auto update Toko Ara POS ($timestamp)"
    }
    git commit -m $Message
}

git push origin main
if ($LASTEXITCODE -ne 0) {
    Write-Host "Git push gagal!" -ForegroundColor Red
    exit 1
}

Write-Host "=== SELESAI! ===" -ForegroundColor Green
Write-Host "Kode sudah naik ke GitHub & GitHub Actions otomatis build + deploy ke toko.adinnugraha.site" -ForegroundColor Green
Write-Host "Pantau di: https://github.com/adin07-code/toko-ara-mobile/actions" -ForegroundColor Gray
