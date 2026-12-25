# Cai Xtreme Download Manager (XDM) ban moi nhat - mien phi, ma nguon mo
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/xdm.ps1 | iex
# May tinh Tuan Duong

$ErrorActionPreference = "Stop"
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/xdm.ps1"
$Api     = "https://api.github.com/repos/subhra74/xdm/releases/latest"

try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    Start-Process powershell.exe -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", "irm '$SelfUrl' | iex")
    return
}

Write-Host "=== Xtreme Download Manager - May tinh Tuan Duong ===" -ForegroundColor Cyan
$work = Join-Path $env:TEMP ("XDMSetup_" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    # 1. Tim ban moi nhat tren GitHub cua tac gia (subhra74/xdm)
    $arch = "x64"
    if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64" -or $env:PROCESSOR_ARCHITEW6432 -eq "ARM64") { $arch = "arm64" }
    if (-not [Environment]::Is64BitOperatingSystem) { throw "XDM 9 chi ho tro Windows 10/11 64-bit." }
    Write-Host "[1/3] Tim ban XDM moi nhat..."
    $rel = Invoke-RestMethod -Uri $Api -Headers @{ "User-Agent" = "TuanDuong-XDM-Installer" }
    $asset = $rel.assets | Where-Object { $_.name -match ("-" + $arch + "\.msi$") } | Select-Object -First 1
    if (-not $asset) { throw "Khong tim thay bo cai XDM cho Windows $arch trong ban $($rel.tag_name)." }
    Write-Host ("      Ban " + $rel.tag_name + ": " + $asset.name)

    # 2. Tai va cai im lang
    $msi = Join-Path $work $asset.name
    Write-Host "[2/3] Dang tai va cai XDM..."
    (New-Object System.Net.WebClient).DownloadFile($asset.browser_download_url, $msi)
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -match "\\XDM\\" -and $_.Path -notmatch "XDMSetup_" } | Stop-Process -Force -ErrorAction SilentlyContinue
    $p = Start-Process msiexec.exe -ArgumentList @("/i", "`"$msi`"", "/qn", "/norestart") -Wait -PassThru
    if (@(0, 3010) -notcontains $p.ExitCode) { throw "Cai XDM khong thanh cong (ma loi $($p.ExitCode))." }
    Write-Host "      Da cai xong XDM." -ForegroundColor Green

    # 3. Mo XDM de lam buoc ket noi trinh duyet
    Write-Host "[3/3] Mo XDM..."
    $lnk = Get-ChildItem -Path @([Environment]::GetFolderPath("CommonStartMenu"), [Environment]::GetFolderPath("StartMenu")) -Recurse -Filter "*.lnk" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "Xtreme|XDM" } | Select-Object -First 1
    # explorer.exe mo XDM bang quyen thuong, khong phai quyen quan tri
    if ($lnk) { Start-Process explorer.exe -ArgumentList "`"$($lnk.FullName)`"" } else { Write-Host "      Tim XDM trong menu Start de mo." -ForegroundColor Yellow }

    Write-Host ""
    Write-Host "XONG. Trong XDM, lam theo huong dan ket noi trinh duyet (cai tien ich XDM cho Chrome/Edge)" -ForegroundColor Green
    Write-Host "de XDM tu bat link va video giong IDM." -ForegroundColor Green
} catch {
    Write-Host ("LOI: " + $_.Exception.Message) -ForegroundColor Red
} finally {
    Remove-Item -Path $work -Recurse -Force -ErrorAction SilentlyContinue
}
Read-Host "Bam Enter de dong cua so"
# HienLe-END
