# OnlyOffice HienLe - cai dat tu dong bang 1 lenh PowerShell
# Cach dung (mo PowerShell, dan lenh sau roi Enter):
#   irm https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/cai.ps1 | iex
# May tinh Tuan Duong - https://github.com/tuanduongpc-ui/onlyoffice-hienle

$ErrorActionPreference = "Stop"
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/cai.ps1"
$ZipUrl  = "https://github.com/tuanduongpc-ui/onlyoffice-hienle/releases/latest/download/OnlyOffice-HienLe.zip"

try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "irm '$SelfUrl' | iex"
    Start-Process powershell.exe -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd)
    return
}

Write-Host "=== OnlyOffice HienLe - May tinh Tuan Duong ===" -ForegroundColor Cyan
$work = Join-Path $env:TEMP ("OnlyOfficeHienLe_" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $zip = Join-Path $work "OnlyOffice-HienLe.zip"
    Write-Host "Dang tai bo cai moi nhat..."
    $wc = New-Object System.Net.WebClient
    $wc.DownloadFile($ZipUrl, $zip)
    Expand-Archive -Path $zip -DestinationPath $work -Force
    $inst = Get-ChildItem -Path $work -Recurse -Filter "install.ps1" | Select-Object -First 1
    if (-not $inst) { throw "Khong tim thay install.ps1 trong goi tai ve." }

    Write-Host "Dong ONLYOFFICE dang mo (nho luu file truoc)..."
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "*\ONLYOFFICE\DesktopEditors\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst.FullName
    Write-Host ""
    Write-Host "XONG. Mo lai ONLYOFFICE de dung." -ForegroundColor Green
} catch {
    Write-Host ("LOI: " + $_.Exception.Message) -ForegroundColor Red
} finally {
    Remove-Item -Path $work -Recurse -Force -ErrorAction SilentlyContinue
}
Read-Host "Bam Enter de dong cua so"
# HienLe-END
