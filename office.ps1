# Cai ONLYOFFICE Desktop Editors + bo HienLe + loi tat Word / Excel / Power Point ra Desktop
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/office.ps1 | iex
# May tinh Tuan Duong - https://github.com/tuanduongpc-ui/onlyoffice-hienle

$ErrorActionPreference = "Stop"
$SelfUrl   = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/office.ps1"
$HienLeZip = "https://github.com/tuanduongpc-ui/onlyoffice-hienle/releases/latest/download/OnlyOffice-HienLe.zip"
$OOBase    = "https://github.com/ONLYOFFICE/DesktopEditors/releases/latest/download/"

try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    Start-Process powershell.exe -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", "irm '$SelfUrl' | iex")
    return
}

function Find-OOExe {
    foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $root) { continue }
        $p = Join-Path $root "ONLYOFFICE\DesktopEditors\DesktopEditors.exe"
        if (Test-Path $p) { return $p }
    }
    return $null
}

Write-Host "=== ONLYOFFICE + HienLe - May tinh Tuan Duong ===" -ForegroundColor Cyan
$work = Join-Path $env:TEMP ("OOSetup_" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $wc = New-Object System.Net.WebClient

    # 1. Cai ONLYOFFICE neu may chua co
    $exe = Find-OOExe
    if ($exe) {
        Write-Host "[1/4] May da co ONLYOFFICE - bo qua buoc cai."
    } else {
        $arch = "x86"
        if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64" -or $env:PROCESSOR_ARCHITEW6432 -eq "ARM64") { $arch = "arm64" } elseif ([Environment]::Is64BitOperatingSystem) { $arch = "x64" }
        $setup = Join-Path $work "DesktopEditors_$arch.exe"
        Write-Host "[1/4] Dang tai ONLYOFFICE ($arch, khoang 300-400 MB, vui long cho)..."
        $wc.DownloadFile($OOBase + "DesktopEditors_$arch.exe", $setup)
        Write-Host "      Dang cai ONLYOFFICE..."
        $p = Start-Process -FilePath $setup -ArgumentList "/VERYSILENT /NORESTART /SUPPRESSMSGBOXES /SP-" -Wait -PassThru
        $exe = Find-OOExe
        if (-not $exe) { throw "Cai ONLYOFFICE khong thanh cong (ma loi $($p.ExitCode))." }
        Write-Host "      Da cai xong ONLYOFFICE." -ForegroundColor Green
    }

    # 2. Cai bo HienLe (Hien le, can giua, Tuy chon dan, =VND, Viet hoa, tu cap nhat)
    Write-Host "[2/4] Dang cai bo HienLe..."
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "*\ONLYOFFICE\DesktopEditors\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    $zip = Join-Path $work "OnlyOffice-HienLe.zip"
    $wc.DownloadFile($HienLeZip, $zip)
    Expand-Archive -Path $zip -DestinationPath (Join-Path $work "hl") -Force
    $inst = Get-ChildItem -Path (Join-Path $work "hl") -Recurse -Filter "install.ps1" | Select-Object -First 1
    if ($inst) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst.FullName }
    else { Write-Host "      Khong tim thay install.ps1 - bo qua HienLe." -ForegroundColor Yellow }

    # 3. Chuyen giao dien ONLYOFFICE sang tieng Viet (cho tai khoan dang chay lenh)
    Write-Host "[3/4] Chuyen ONLYOFFICE sang tieng Viet..."
    try {
        $reg = "HKCU:\Software\ONLYOFFICE\DesktopEditors"
        if (-not (Test-Path $reg)) { New-Item -Path $reg -Force | Out-Null }
        Set-ItemProperty -Path $reg -Name "locale" -Value "vi-VN" -Type String
        # --keeplang luu ngon ngu vao cai dat cua ONLYOFFICE; mo an roi tat
        $pp = Start-Process -FilePath $exe -ArgumentList "--keeplang=vi-VN" -WindowStyle Hidden -PassThru
        Start-Sleep -Seconds 8
        Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "*\ONLYOFFICE\DesktopEditors\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
        Write-Host "      Da dat tieng Viet."
    } catch { Write-Host ("      Khong dat duoc tieng Viet: " + $_.Exception.Message) -ForegroundColor Yellow }

    # 4. Loi tat ra Desktop (cho moi tai khoan tren may)
    Write-Host "[4/4] Tao loi tat Word, Excel, Power Point ra Desktop..."
    $desk = [Environment]::GetFolderPath("CommonDesktopDirectory")
    $sh = New-Object -ComObject WScript.Shell
    # Bieu tuong lay tu DesktopEditors.exe: 14 = Van ban, 15 = Bang tinh, 16 = Trinh chieu
    foreach ($s in @(
        @{ Name = "Word";        Arg = "--new:word";  Icon = 14; Desc = "Van ban moi (ONLYOFFICE)" },
        @{ Name = "Excel";       Arg = "--new:cell";  Icon = 15; Desc = "Bang tinh moi (ONLYOFFICE)" },
        @{ Name = "Power Point"; Arg = "--new:slide"; Icon = 16; Desc = "Trinh chieu moi (ONLYOFFICE)" }
    )) {
        $lnk = $sh.CreateShortcut((Join-Path $desk ($s.Name + ".lnk")))
        $lnk.TargetPath = $exe
        $lnk.Arguments = $s.Arg
        $lnk.WorkingDirectory = Split-Path $exe -Parent
        $lnk.IconLocation = "$exe,$($s.Icon)"
        $lnk.Description = $s.Desc
        $lnk.Save()
        Write-Host ("      + " + $s.Name)
    }

    Write-Host ""
    Write-Host "XONG. Tren Desktop da co Word, Excel, Power Point (mo bang ONLYOFFICE)." -ForegroundColor Green
} catch {
    Write-Host ("LOI: " + $_.Exception.Message) -ForegroundColor Red
} finally {
    Remove-Item -Path $work -Recurse -Force -ErrorAction SilentlyContinue
}
Read-Host "Bam Enter de dong cua so"
# HienLe-END
