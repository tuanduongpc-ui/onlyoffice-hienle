# Tai va cai phan mem thong dung, luon lay ban moi nhat tu trang chinh hang
# Cach dung: irm https://tuanduongpc.com/i/tool | iex
# May tinh Tuan Duong - https://github.com/tuanduongpc-ui/onlyoffice-hienle
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/tool.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
$env:TD_MENU = 'tool'     # noi quay lai khi bam M

$Agent   = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36'
$Is64    = [Environment]::Is64BitOperatingSystem
$Folder  = Join-Path ([Environment]::GetFolderPath('Desktop')) 'PhanMem-TuanDuong'
$Work    = Join-Path $env:TEMP ('td_tool_' + [Guid]::NewGuid().ToString('N'))

$EvExe = 'EVKey32.exe'; if ($Is64) { $EvExe = 'EVKey64.exe' }
if ("$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -ErrorAction SilentlyContinue).PROCESSOR_ARCHITECTURE)" -eq 'ARM64') { $EvExe = 'EVKeyArm64.exe' }

# Url: thu lan luot tu tren xuong. Tim: mau link can tim tren trang Page, dung khi hang khong co link ban moi nhat co dinh.
# Ky: ten nguoi ky so du kien. Winget: du phong khi tai thang khong duoc.
$Apps = @(
    [pscustomobject]@{ Name = 'Zalo'; File = 'ZaloSetup.exe'; Arg = '/S'; Ky = 'VNG|Zalo'; Reg = '^Zalo( |$)'; Winget = 'VNGCorp.Zalo'; Page = 'https://zalo.me/pc'
        Url = @('https://zalo.me/download/zalo-pc?utm=90000'); Note = '' }
    [pscustomobject]@{ Name = 'Google Chrome'; File = 'GoogleChrome.msi'; Arg = ''; Ky = 'Google'; Reg = '^Google Chrome$'; Winget = 'Google.Chrome'; Page = 'https://www.google.com/chrome/'
        Url = @($(if ($Is64) { 'https://dl.google.com/chrome/install/googlechromestandaloneenterprise64.msi' } else { 'https://dl.google.com/chrome/install/googlechromestandaloneenterprise.msi' })); Note = 'tieng Viet'; Vi = $true }
    [pscustomobject]@{ Name = 'Zoom'; File = 'ZoomInstaller.msi'; Arg = ''; Ky = 'Zoom'; Reg = '^Zoom( Workplace)?( \(|$)'; Winget = 'Zoom.Zoom'; Page = 'https://zoom.us/download'
        Url = @($(if ($Is64) { 'https://zoom.us/client/latest/ZoomInstallerFull.msi?archType=x64' } else { 'https://zoom.us/client/latest/ZoomInstallerFull.msi' })); Note = '' }
    [pscustomobject]@{ Name = 'TreeSize Free'; File = 'TreeSizeFreeSetup.exe'; Arg = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'; Ky = 'JAM Software'; Reg = '^TreeSize Free'; Winget = 'JAMSoftware.TreeSize.Free'; Page = 'https://www.jam-software.com/treesize_free'
        Url = @($(if ($Is64) { 'https://downloads.jam-software.de/treesize_free/TreeSizeFreeSetup.exe' } else { 'https://downloads.jam-software.de/treesize_free/TreeSizeFreeSetup_x86.exe' })); Note = 'free ca nhan' }
    [pscustomobject]@{ Name = 'WinRAR'; File = 'WinRAR-Setup.exe'; Arg = '-s1'; Ky = 'win\.rar|RARLAB'; Reg = '^WinRAR'; Winget = 'RARLab.WinRAR'; Page = 'https://www.rarlab.com/download.htm'
        Tim = $(if ($Is64) { '/rar/winrar-x64-(\d+)\.exe' } else { '' }); Url = @(); Note = 'dung thu 40 ngay' }
    [pscustomobject]@{ Name = 'Coc Coc'; File = 'CocCocSetup.exe'; Arg = '/silent /install'; Ky = 'Coc ?Coc|C\u1ED1c C\u1ED1c|C\u1ED0C C\u1ED0C'; Reg = '^(Coc ?Coc|C\u1ED1c C\u1ED1c|CocCoc)'; Winget = ''; Page = 'https://coccoc.com/download'
        Url = @($(if ($Is64) { 'https://files.coccoc.com/browser/x64/coccoc_standalone_vi.exe'; 'https://files2.coccoc.com/browser/x64/coccoc_vi_machine.exe'; 'https://files.coccoc.com/browser/x64/coccoc_standalone_en.exe' })); Note = '' }
    [pscustomobject]@{ Name = 'UltraViewer'; File = 'UltraViewer_setup_vi.exe'; Arg = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'; Ky = 'DUC ?FABULOUS|ULTRALAB|UltraViewer'; Reg = '^UltraViewer'; Winget = 'DucFabulous.UltraViewer'; Page = 'https://www.ultraviewer.net/vi/download.html'
        Tim = 'https://dl2\.ultraviewer\.net/UltraViewer_setup_(\d+(?:\.\d+){1,2})_vi\.exe'; Url = @('https://www.ultraviewer.net/vi/UltraViewer_setup_6.6_vi.exe'); Note = '' }
    # Van: dau van tay chung chi cua tac gia (chung chi tu tao nen Windows khong tu tin). Link nay luon la ban moi nhat
    [pscustomobject]@{ Name = 'EVKey'; File = 'EVKey.zip'; Van = 'C4E3FD8A564EECAC05A551EB5E06D6703A12E233'; Ky = 'LamQuangMinh'; Thu = 'EvKey'; Exe = $EvExe; Page = 'https://evkeyvn.com/'
        Url = 'https://github.com/lamquangminh/EVKey/releases/download/Release/EVKey.zip'; Note = 'chay cung Windows' }
    # Kho: goi zip chay khong can cai; link va ma SHA-256 ban moi nhat lay tu kho winget cua Microsoft, Url / Sha la ban du phong
    [pscustomobject]@{ Name = 'Update Time'; File = 'UpdateTime.zip'; Kho = 'manifests/s/sordum/UpdateTime'; Id = 'sordum.UpdateTime'; Host = 'www.sordum.org'
        Thu = 'UpdateTime'; Exe = $(if ($Is64) { 'UpdateTime_x64.exe' } else { 'UpdateTime.exe' }); Page = 'https://www.sordum.org/downloads/?st-update-time'
        Url = 'https://www.sordum.org/files/download/update-time/UpdateTime.zip'; Sha = 'BC0719862B441F34B4E54B120986DAC324C32D68D38E4EB9A8BDD36E3ED6F855'; Khoi = '/U /W:360'; Note = 'chay cung Windows' }
    # Chay: ban portable, tai ve chay luon, tat di thi tu xoa. Tim: so phien ban va ma SHA-256 trong bang cua hang; Ver / Sha la ban du phong
    [pscustomobject]@{ Name = 'CPU-Z'; Chay = 'cpuz_x{0}.exe'; Ky = 'CPUID|Microsoft Windows Hardware Compatibility Publisher'; Tim = 'cpu-z_(\d+(?:\.\d+)+)-en\.zip\s*:\s*([0-9A-Fa-f]{64})'; Page = 'https://www.cpuid.com/softwares/cpu-z.html'
        Url = 'https://download.cpuid.com/cpu-z/cpu-z_{0}-en.zip'; Ver = '3.02.1'; Sha = 'EED42DAB7B8BD8A9B27AB7AEDF4AB14D313BD6C9BBEED370B2EB0555B34FAF18'; Note = '' }
    [pscustomobject]@{ Name = 'HWMonitor'; Chay = 'HWMonitor_x{0}.exe'; Ky = 'CPUID|Microsoft Windows Hardware Compatibility Publisher'; Tim = 'hwmonitor_(\d+(?:\.\d+)+)\.zip\s*:\s*([0-9A-Fa-f]{64})'; Page = 'https://www.cpuid.com/softwares/hwmonitor.html'
        Url = 'https://download.cpuid.com/hwmonitor/hwmonitor_{0}.zip'; Ver = '1.69'; Sha = '496EF0AC85ACBBB659B683B20603A8962AE6CB016F90DBE6ADBEC11A8EC41982'; Note = 'nhiet do' }
    # Trang: lay so ban moi nhat trong link tai cua trang hang. Hoi: canh bao truoc khi chay, vi chuong trinh sua thang o cung
    [pscustomobject]@{ Name = 'DiskGenius Free'; Chay = 'DiskGenius.exe'; Ky = 'Yizhishu|Eassos'; Trang = 'DGEng(\d{6,})_x64\.zip'; Page = 'https://www.diskgenius.com/download.php'
        Url = 'https://www.diskgenius.com/dyna_download/?software=DGEng{0}_x{1}.zip'; Ver = '6301909'; Hoi = $true; Note = 'chia o' }
    [pscustomobject]@{ Name = 'Hard Disk Sentinel'; Chay = 'HDSentinel.exe'; Ky = 'Janos Mathe|H\.D\.S\.'; Trang = 'Portable\s+v(\d+(?:\.\d+)+)'; Page = 'https://www.hdsentinel.com/download.php'
        Url = 'https://www.hdsentinel.com/hdsentinel_pro_portable.zip'; Ver = '6.40'; Note = 'suc khoe o cung'; Nhac = 'Thoat bang File > Exit de tu xoa.'; Hien = $true }
    # Goi: ten file zip. Hang khong ky so, nen doi chieu ma SHA-256 trong kho winget cua Microsoft; Sha la ban du phong (32-bit, 64-bit)
    [pscustomobject]@{ Name = 'BatteryInfoView'; Chay = 'BatteryInfoView.exe'; Goi = 'manifests/n/NirSoft/BatteryInfoView'; Id = 'NirSoft.BatteryInfoView'; Page = 'https://www.nirsoft.net/utils/battery_information_view.html'
        Url = $(if ($Is64) { 'https://www.nirsoft.net/utils/batteryinfoview-x64.zip' } else { 'https://www.nirsoft.net/utils/batteryinfoview.zip' }); Ver = '1.27'
        Sha = $(if ($Is64) { 'A01A2DFAE2B136ADE4EFE88B36993256B6121DB0F797A827C2B8EEA16105246F' } else { 'BE98EE432621656CE6041C962964C3E27E998CABD25B535F1102523110538AF7' }); Note = 'chai pin' }
    [pscustomobject]@{ Name = 'Test ban phim'; Lenh = 'phim.ps1'; Mo = $true; Page = 'https://tuanduongpc.com/i/phim'; Note = '' }
    # Thanh phan Windows, cai bang DISM (Windows 11 tu 26H1 dung bo cai rieng cua Microsoft, xem Install-Net35)
    [pscustomobject]@{ Name = '.NET Framework 3.5'; Net35 = $true; Ky = 'O=Microsoft Corporation'; Page = 'https://learn.microsoft.com/dotnet/framework/install/dotnet-35-windows-11'; Note = '' }
    # Odt: ma san pham trong bo cai Office cua Microsoft (Office Deployment Tool), xem Install-Office. Chi cai, khong kich hoat thay
    [pscustomobject]@{ Name = 'Office Home and Business 2024'; Odt = 'HomeBusiness2024Retail'; File = 'setup.exe'; Ky = 'O=Microsoft Corporation'; Page = 'https://setup.office.com/'
        Url = @('https://officecdn.microsoft.com/pr/wsus/setup.exe'); Note = 'can key' }
    # Lenh: file .ps1 cua bo cong cu, chay trong cua so rieng, xep cuoi de khong tranh nhau voi bo cai khac
    [pscustomobject]@{ Name = 'ONLYOFFICE'; Lenh = 'office.ps1'; Reg = '^ONLYOFFICE'; Page = 'https://www.onlyoffice.com/download-desktop.aspx'; Note = 'kem bo HienLe' }
    [pscustomobject]@{ Name = 'Tinh chinh ONLYOFFICE da cai san'; Lenh = 'cai.ps1'; Can = $true; Reg = '^ONLYOFFICE'; Page = 'https://www.onlyoffice.com/download-desktop.aspx'; Note = '' }
)

function Get-ErrWhy([string]$Text) {
    # Thong bao loi tieng Anh cua Windows / .NET -> nguyen nhan va cach xu ly
    switch -Regex ($Text) {
        'chi con trong \d+ GB'  { return 'O dia gan day. Don bot (dung TreeSize Free de xem thu muc nao nang) roi chay lai.' }
        '\(404\)'                { return 'Hang da go hoac doi link nay. Tai goi tu trang ho tro cua hang.' }
        '\((401|403)\)'          { return 'May chu tu choi cho tai. Thu lai sau, hoac tai tu trang ho tro cua hang.' }
        '\((429|5\d\d)\)'        { return 'May chu dang qua tai hoac bao tri. Cho vai phut roi thu lai.' }
        'could not be resolved|No such host|name or service not known|0x80072EE7|0x8024402C' { return 'Khong tim thay may chu: mat mang hoac loi DNS. Kiem tra mang roi thu lai.' }
        'Unable to connect|actively refused|unreachable|0x80072EFD|0x80072EE2' { return 'Khong ket noi duoc: mang yeu, tuong lua hoac phan mem diet virus chan.' }
        'timed out|timeout'      { return 'Mang qua cham hoac may chu khong tra loi. Thu lai.' }
        'connection was (closed|aborted)|forcibly closed|transport connection|was aborted' { return 'Mang bi ngat giua chung. Thu lai.' }
        'SSL|TLS|trust relationship|secure channel' { return 'Khong mo duoc ket noi bao mat. Kiem tra ngay gio cua may, roi thu lai.' }
        'not enough (space|disk)|disk is full|0x80070070' { return 'O dia het cho trong. Don bot roi chay lai.' }
        'used by another process' { return 'File dang bi phan mem khac giu (thuong la phan mem diet virus). Khoi dong lai may roi chay lai.' }
        'virus|unwanted software|0x800700E1' { return 'Phan mem diet virus chan file nay. Khong tat diet virus voi file tai ngoai trang cua hang.' }
        'Access .*denied|UnauthorizedAccess|0x80070005' { return 'Windows khong cho ghi. Mo PowerShell bang quyen Administrator, hoac kiem tra phan mem diet virus.' }
        '0x80070422|service cannot be started' { return 'Dich vu Windows Update dang bi tat. Mo services.msc, bat lai Windows Update roi thu lai.' }
        '0x8024500C|0x8024002E|0x80240438' { return 'Windows Update dang bi chan bang chinh sach. Chay: irm https://tuanduongpc.com/i/update | iex, chon 2 de khoi phuc.' }
        '0x8024[0-9A-Fa-f]{4}'   { return 'Windows Update gap loi. Khoi dong lai may roi thu lai.' }
        '^\s*LOI: '              { return 'Loi ngoai du kien. Chup man hinh nay de kiem tra.' }
    }
    return ''
}

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    if ($Color -match '^(Yellow|Red)$') { $w = Get-ErrWhy $Text; if ($w) { Write-Host "        Giai thich: $w" -ForegroundColor Cyan } }
}
function Why([string]$Text) { Write-Host "        Giai thich: $Text" -ForegroundColor Cyan }

function Open-Window([string]$File, [string]$Title, [string]$Pre = '') {
    # Chay mot file .ps1 cua bo cong cu trong cua so rieng. Loi mang thi bao ro, khong tat cua so ngay
    $url = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/$File"
    $cmd = "`$env:TD_CHILD='1'; `$env:TD_MENU=`$null; $Pre`$Host.UI.RawUI.WindowTitle='$Title'; [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; " +
        "`$s=`$null; try { `$s = irm '$url' } catch { }; if (`$s) { `$s | iex } else { Write-Host 'Khong tai duoc cong cu. Kiem tra mang roi chon lai o menu chinh.' -ForegroundColor Yellow; [void](Read-Host 'Bam Enter de dong') }"
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`""
}

function Get-C2R {
    # Office doi moi (Click-to-Run) dang co tren may
    $x = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    $v = "$($x.VersionToReport)"; if (-not $v) { $v = 'da co' }
    return [pscustomobject]@{ Id = @("$($x.ProductReleaseIds)".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }); Ver = $v; Bit = $(if ("$($x.Platform)" -eq 'x86') { '32' } elseif ("$($x.Platform)") { '64' } else { '' }) }
}

function Get-Installed($App) {
    # Phien ban dang co tren may, rong neu chua cai
    if ($App.Net35) {
        $x = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5' -ErrorAction SilentlyContinue
        if ($x -and $x.Install -eq 1) { return "$($x.Version)" } else { return '' }
    }
    if ($App.Chay -or $App.Mo) { return '' }
    if ($App.Odt) { $c = Get-C2R; if ($c.Id -contains $App.Odt) { return $c.Ver } else { return '' } }
    if ($App.Kho -or $App.Van) {
        $x = @(Get-ChildItem -LiteralPath (Join-Path $env:ProgramFiles $App.Thu) -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $App.Exe })[0]
        if (-not $x) { return '' }
        $v = "$($x.VersionInfo.FileVersion)".Trim(); if ($v) { return $v } else { return 'da co' }
    }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        foreach ($x in @(Get-ItemProperty $k -ErrorAction SilentlyContinue)) {
            if ("$($x.DisplayName)" -match $App.Reg) { if ($x.DisplayVersion) { return "$($x.DisplayVersion)" } else { return 'da co' } }
        }
    }
    return ''
}

function Save-File([string]$Url, [string]$Path) {
    $q = [Net.WebRequest]::Create($Url); $q.UserAgent = $Agent; $q.Timeout = 30000; $q.ReadWriteTimeout = 60000; $q.AllowAutoRedirect = $true
    $r = $q.GetResponse()
    try {
        if ($r.ResponseUri.Scheme -ne 'https') { throw 'May chu chuyen sang ket noi khong ma hoa, khong tai.' }
        $all = [long]$r.ContentLength; $in = $r.GetResponseStream(); $out = [IO.File]::Create($Path)
        try {
            $buf = New-Object byte[] 262144; $sum = 0L; $last = -10
            while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                $out.Write($buf, 0, $n); $sum += $n
                if ($all -gt 0) { $p = [int][math]::Floor(100 * $sum / $all); if ($p -ge $last + 10) { $last = $p - $p % 10; Write-Host "`r     Dang tai $last% cua $([math]::Round($all / 1MB)) MB   " -NoNewline } }
            }
        } finally { $out.Close(); $in.Close() }
        Write-Host ''
        if ($all -gt 0 -and $sum -ne $all) { throw 'The connection was closed: file tai ve bi thieu.' }
    } finally { $r.Close() }
}

function Test-File($App, [string]$Path) {
    # Dung loai file va co chu ky so hop le moi dung
    $b = New-Object byte[] 4; $f = [IO.File]::OpenRead($Path); try { [void]$f.Read($b, 0, 4) } finally { $f.Close() }
    $h = [BitConverter]::ToString($b)
    if ($App.File -like '*.msi') { $ok = $h -eq 'D0-CF-11-E0' } else { $ok = $h -like '4D-5A*' }
    if (-not $ok) { Log '     File tai ve khong phai bo cai.' 'Yellow'; Why 'trang cua hang tra ve mot trang web thay vi bo cai, co the hang vua doi link.'; return $false }
    $s = Get-AuthenticodeSignature -LiteralPath $Path
    if ("$($s.Status)" -ne 'Valid') { Log "     Chu ky so khong hop le ($($s.Status)), khong dung file nay." 'Red'; Why 'file tai bi loi hoac khong phai ban goc. Kiem tra ngay gio cua may roi thu lai.'; return $false }
    $who = "$($s.SignerCertificate.Subject)"; $name = [regex]::Match($who, 'CN="?([^",]+)').Groups[1].Value
    if ($who -match $App.Ky) { Log "     Chu ky so hop le: $name"; return $true }
    Log "     File co chu ky hop le nhung nguoi ky la: $name" 'Yellow'
    return ("$(Read-Host '     Van dung file nay? Go C roi Enter de dong y, Enter de bo qua')".Trim() -eq 'C')
}

function Find-Url($App) {
    # Doc trang tai cua hang, lay link co so phien ban lon nhat
    if (-not $App.Tim) { return }
    try {
        $html = "$((Invoke-WebRequest $App.Page -UseBasicParsing -UserAgent $Agent -TimeoutSec 30).Content)"
        $m = @([regex]::Matches($html, $App.Tim) | Sort-Object { [version]('0.' + $_.Groups[1].Value) } -Descending)
        if ($m.Count) { return "$((New-Object Uri (New-Object Uri $App.Page), $m[0].Value).AbsoluteUri)" }
        Log '     Khong thay link bo cai tren trang cua hang.' 'Yellow'
    } catch { Log "     Khong doc duoc trang cua hang: $($_.Exception.Message)" 'Yellow' }
}

function Test-Van($App, [string]$Dir) {
    # Moi file chay phai con nguyen chu ky va dung chung chi cua tac gia. Chung chi tu tao: Windows bao UnknownError / NotTrusted, file bi sua bao HashMismatch
    $la = ''
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -File | Where-Object { $_.Extension -in '.exe', '.dll' })) {
        $s = Get-AuthenticodeSignature -LiteralPath $f.FullName
        if ("$($s.Status)" -notin 'Valid', 'UnknownError', 'NotTrusted' -or -not $s.SignerCertificate) {
            Log "     $($f.Name): chu ky so khong hop le ($($s.Status)), khong dung goi nay." 'Red'; Why 'file tai bi loi hoac da bi sua. Thu tai lai, neu van bao vay thi khong cai.'; return $false
        }
        if ("$($s.SignerCertificate.Thumbprint)" -ne $App.Van) { $la = "$($s.SignerCertificate.Subject)" }
    }
    if (-not $la) { Log "     Chu ky so dung cua tac gia: $($App.Ky)"; return $true }
    Log "     File ky bang chung chi khac voi ban tool da biet: $la" 'Yellow'; Why 'tac gia co the vua doi chung chi, nhung cung co the la file gia. Chua chac thi bo qua.'
    return ("$(Read-Host '     Van dung goi nay? Go C roi Enter de dong y, Enter de bo qua')".Trim() -eq 'C')
}

function Get-ZipApp($App, [string]$Dir) {
    # Tai goi zip, doi chieu ma SHA-256, giai nen. Tra ve thu muc chua chuong trinh, rong neu khong duoc
    $url = $App.Url; $sha = $App.Sha
    if ($App.Kho) { try {
        $v = @(Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$($App.Kho)" -TimeoutSec 20 -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { "$($_.name)" -match '^\d+(\.\d+)+$' } | Sort-Object { [version]$_.name } -Descending)[0].name
        if ($v) {
            $y = "$((Invoke-WebRequest "https://raw.githubusercontent.com/microsoft/winget-pkgs/master/$($App.Kho)/$v/$($App.Id).installer.yaml" -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop).Content)"
            $u = [regex]::Match($y, 'InstallerUrl:\s*(\S+)').Groups[1].Value; $h = [regex]::Match($y, 'InstallerSha256:\s*([0-9A-Fa-f]{64})').Groups[1].Value
            if ($h -and $u -match ('^https://' + [regex]::Escape($App.Host) + '/')) { $url = $u; $sha = $h; Log "     Ban moi nhat: $v" }
        }
    } catch { Log '     Khong hoi duoc ban moi nhat, dung ban da ghi san trong tool.' } }
    [void](New-Item -ItemType Directory -Path $Dir -Force); [void](New-Item -ItemType Directory -Path $Work -Force)
    $zip = Join-Path $Work $App.File; $tmp = Join-Path $Work ($App.Thu + '_zip')
    try { Save-File $url $zip } catch { Write-Host ''; $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }; Log "     Tai loi: $m" 'Yellow'; return '' }
    if ($App.Kho -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha) {
        Log '     File tai ve khong khop ma SHA-256, khong dung.' 'Yellow'; Why 'trang cua hang chan tai tu dong, hoac hang vua ra ban moi hon ma kho cua Microsoft chua cap nhat.'
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue; return ''
    }
    if ($App.Kho) { Log '     Ma SHA-256 khop voi kho cua Microsoft.' }
    Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
    $exe = @(Get-ChildItem -LiteralPath $tmp -Recurse -File | Where-Object { $_.Name -eq $App.Exe })[0]
    if (-not $exe) { Log "     Khong thay $($App.Exe) trong goi." 'Yellow'; Why 'hang da doi ten file ben trong goi.'; return '' }
    if ($App.Van -and -not (Test-Van $App $exe.DirectoryName)) { return '' }
    $to = Join-Path $Dir $App.Thu; [void](New-Item -ItemType Directory -Path $to -Force)
    foreach ($f in @(Get-ChildItem -LiteralPath $exe.DirectoryName)) {
        if ($f.Extension -eq '.ini' -and (Test-Path -LiteralPath (Join-Path $to $f.Name))) { continue }   # giu cai dat cu
        Copy-Item -LiteralPath $f.FullName -Destination $to -Recurse -Force
    }
    return $to
}

function Get-App($App, [string]$Dir) {
    # Tra ve duong dan bo cai, rong neu khong tai duoc
    if ($App.Kho -or $App.Van) { return (Get-ZipApp $App $Dir) }
    if ($App.Chay) { return (Get-Portable $App (Join-Path $Dir $App.Name)) }
    [void](New-Item -ItemType Directory -Path $Dir -Force)
    $path = Join-Path $Dir $App.File
    foreach ($u in @(@(Find-Url $App) + @($App.Url) | Where-Object { $_ })) {
        try { Save-File $u $path; if (Test-File $App $path) { return $path } }
        catch { Write-Host ''; $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }; Log "     Tai loi: $m" 'Yellow' }
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    }
    return ''
}

function Set-ChromeVi {
    # Bo cai Chrome dung chung cho moi ngon ngu, mac dinh theo Windows. Dat rieng tieng Viet bang intl.app_locale trong file Local State
    # (khong dung chinh sach ApplicationLocaleValue vi Chrome se hien dong 'do to chuc cua ban quan ly')
    if (@(Get-Process chrome -ErrorAction SilentlyContinue).Count) { Why 'Chrome dang mo nen chua doi duoc ngon ngu. Dong het cua so Chrome roi chay lai muc nay.'; return 'chua doi sang tieng Viet vi Chrome dang mo' }
    try {
        # Tai khoan dang ngoi may co the khac tai khoan quan tri vua nhap
        $base = $env:LOCALAPPDATA
        try {
            $sid = "$(@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | ForEach-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid })[0])"
            if ($sid -and $sid -ne "$([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)") {
                $home2 = "$((Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" -ErrorAction Stop).ProfileImagePath)"
                if ($home2) { $base = Join-Path $home2 'AppData\Local' }
            }
        } catch {}
        $dir = Join-Path $base 'Google\Chrome\User Data'; $file = Join-Path $dir 'Local State'
        $utf = New-Object Text.UTF8Encoding($false)
        $old = ''; if (Test-Path -LiteralPath $file) { $old = [IO.File]::ReadAllText($file, $utf).Trim() }
        # Sua dung mot cho trong JSON, khong ghi lai ca file de giu nguyen du lieu khac cua Chrome
        if (-not $old -or $old -match '^\{\s*\}$') { $new = '{"intl":{"app_locale":"vi"}}' }
        elseif ($old -match '"app_locale"\s*:\s*"[^"]*"') { $new = ([regex]'"app_locale"\s*:\s*"[^"]*"').Replace($old, '"app_locale":"vi"', 1) }
        elseif ($old -match '"intl"\s*:\s*\{\s*\}') { $new = ([regex]'"intl"\s*:\s*\{\s*\}').Replace($old, '"intl":{"app_locale":"vi"}', 1) }
        elseif ($old -match '"intl"\s*:\s*\{') { $new = ([regex]'"intl"\s*:\s*\{').Replace($old, '"intl":{"app_locale":"vi",', 1) }
        elseif ($old[0] -eq '{') { $new = '{"intl":{"app_locale":"vi"},' + $old.Substring(1) }
        else { return 'chua doi duoc sang tieng Viet (file cai dat cua Chrome bi hong)' }
        if ($new -ne $old) {
            [void](New-Item -ItemType Directory -Path $dir -Force)
            if ($old) { Copy-Item -LiteralPath $file -Destination "$file.tuanduong.bak" -Force }
            [IO.File]::WriteAllText($file, $new, $utf)
        }
        # Cho tai khoan khac tren may, mo Chrome lan dau
        $k = 'HKLM:\SOFTWARE\WOW6432Node\Google\Update\ClientState\{8A69D345-D564-463C-AFF1-A69D9E530F96}'
        if (Test-Path $k) { [void](New-ItemProperty -Path $k -Name 'lang' -Value 'vi' -PropertyType String -Force) }
        return 'giao dien tieng Viet'
    } catch { Why "khong ghi duoc cai dat ngon ngu: $($_.Exception.Message)"; return 'chua doi duoc sang tieng Viet' }
}

function Invoke-Dism([string]$Source) {
    # Chay thang trong cua so nay de thay phan tram. Tra ve ma loi dang 0x....
    $sys = 'System32'; if ($Is64 -and -not [Environment]::Is64BitProcess) { $sys = 'Sysnative' }
    $opt = '/Online', '/Enable-Feature', '/FeatureName:NetFx3', '/All', '/NoRestart', '/English'
    if ($Source) { $opt += '/LimitAccess', "/Source:`"$Source`"" }
    $p = Start-Process "$env:SystemRoot\$sys\Dism.exe" -ArgumentList $opt -NoNewWindow -PassThru
    $null = $p.Handle; $p.WaitForExit()
    return ('0x{0:X8}' -f $p.ExitCode)
}

function Install-Net35($App) {
    $have = Get-Installed $App; if ($have) { return "Da co san $have, khong can cai" }
    if ([Environment]::OSVersion.Version.Build -ge 27965) {
        # Tu Windows 11 26H1, .NET 3.5 khong con la thanh phan Windows
        Log '     Windows ban nay dung bo cai rieng cua Microsoft.'
        [void](New-Item -ItemType Directory -Path $Work -Force); $f = Join-Path $Work 'net35.bin'
        Save-File 'https://go.microsoft.com/fwlink/?LinkID=2337635' $f
        $b = New-Object byte[] 4; $h = [IO.File]::OpenRead($f); try { [void]$h.Read($b, 0, 4) } finally { $h.Close() }
        $ext = 'exe'; if ([BitConverter]::ToString($b) -eq 'D0-CF-11-E0') { $ext = 'msi' }
        $g = Join-Path $Work "net35.$ext"; Move-Item -LiteralPath $f -Destination $g -Force
        if (-not (Test-File ([pscustomobject]@{ File = "net35.$ext"; Ky = $App.Ky }) $g)) { Start-Process $App.Page; return 'Chua cai, da mo trang cua Microsoft' }
        Log '     Dang cai...'
        if ($ext -eq 'msi') { $p = Start-Process "$env:SystemRoot\System32\msiexec.exe" -ArgumentList "/i `"$g`" /qn /norestart" -PassThru } else { $p = Start-Process $g -ArgumentList '/quiet', '/norestart' -PassThru }
        $null = $p.Handle; $p.WaitForExit()
        if ($p.ExitCode -in 0, 3010, 1641) { $t = 'Da cai .NET 3.5'; if ($p.ExitCode) { $t += ', can khoi dong lai may' }; return $t }
        Why 'bo cai cua Microsoft chi dung cho dung phien ban Windows ghi tren trang tai. Da mo trang do de ban xem.'; Start-Process $App.Page
        return "Cai khong thanh cong (ma $($p.ExitCode))"
    }
    $code = ''
    # USB hoac ISO cai Windows dang cam san thi lay tu do, chi mat vai phut
    $src = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.Root 'sources\sxs' } | Where-Object { Test-Path (Join-Path $_ '*netfx3*.cab') -ErrorAction SilentlyContinue })[0]
    if ($src) { Log "     Thay bo cai Windows o $src, lay tu do cho nhanh."; $code = Invoke-Dism $src; if ($code -notin '0x00000000', '0x00000BC2') { Log "     USB/ISO khac phien ban Windows tren may (ma $code), chuyen sang tai online." 'Yellow' } }
    if ($code -notin '0x00000000', '0x00000BC2') {
        # Nhieu may bi tat cac dich vu tai ve, khien Windows tai rat lau hoac bao loi. Bat tam, xong tra lai nhu cu
        $off = @(foreach ($n in 'wuauserv', 'BITS', 'DoSvc', 'cryptsvc') { $w = Get-CimInstance Win32_Service -Filter "Name='$n'" -ErrorAction SilentlyContinue; if ($w -and $w.StartMode -eq 'Disabled') { $n } })
        foreach ($n in $off) {
            # DoSvc khong cho Set-Service sua, phai sua registry
            try { Set-Service $n -StartupType Manual -ErrorAction Stop } catch { Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$n" -Name Start -Value 3 -ErrorAction SilentlyContinue }
            Start-Service $n -ErrorAction SilentlyContinue
        }
        if ($off.Count) { Log "     Bat tam dich vu dang bi tat: $($off -join ', ')." }
        Log '     Dang tai va cai tu Microsoft (khoang 70 MB). Phan tram co the dung lau mot cho, dung tat cua so.'
        try { $code = Invoke-Dism '' }
        finally { foreach ($n in $off) { Stop-Service $n -Force -ErrorAction SilentlyContinue; try { Set-Service $n -StartupType Disabled -ErrorAction Stop } catch { Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$n" -Name Start -Value 4 -ErrorAction SilentlyContinue } } }
    }
    if ($code -eq '0x00000000') { return 'Da cai .NET 3.5' }
    if ($code -eq '0x00000BC2') { return 'Da cai .NET 3.5, can khoi dong lai may' }
    switch -Regex ($code) {
        '800F0906|80072EE7|80072EFD|80072EE2|8024402C|800F0950' { Why 'khong tai duoc file tu Microsoft. Kiem tra mang, roi chay lai.' }
        '800F0954|800F0907|8024002E|8024500C' { Why 'may dang bi chinh sach chan tai tu Windows Update. May ca nhan: chay i/update chon muc khoi phuc. May cong ty: hoi quan tri mang.' }
        '800F081F' { Why 'khong tim thay file nguon hop voi Windows nay. Cam USB cai Windows dung phien ban roi chay lai.' }
        '80070422' { Why 'dich vu Windows Update dang bi tat. Mo services.msc bat lai Windows Update roi chay lai.' }
        '80070005' { Why 'Windows khong cho ghi. Tam khoi dong lai may roi chay lai.' }
        default { Why 'khoi dong lai may roi thu lai, hoac cam USB cai Windows dung phien ban de tool lay file tu do.' }
    }
    return "Cai khong thanh cong (ma $code)"
}

function Set-Ini([string]$File, [string]$Section, [string]$Key, [string]$Value) {
    # Ham cua Windows: chi sua dung khoa do, giu nguyen phan con lai va kieu chu cua file
    if (-not ('TuanDuong.Ini' -as [type])) { Add-Type -Namespace TuanDuong -Name Ini -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool WritePrivateProfileString(string s, string k, string v, string f);' }
    if (-not [TuanDuong.Ini]::WritePrivateProfileString($Section, $Key, $Value, $File)) { throw "Khong ghi duoc $File" }
}

function Set-AutoRun($App, [string]$Exe) {
    # Chay ngam bang tai khoan SYSTEM khi mo may va khi dang nhap: khong hoi Yes / No, tai khoan thuong van chinh duoc gio.
    # Khong dung dich vu cua hang (/SI): co nguoi bao no khong chay sau khi Tat may roi mo lai (Fast Startup)
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <Triggers><BootTrigger><Enabled>true</Enabled></BootTrigger><LogonTrigger><Enabled>true</Enabled></LogonTrigger></Triggers>
  <Principals><Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <ExecutionTimeLimit>PT10M</ExecutionTimeLimit>
  </Settings>
  <Actions Context="Author"><Exec><Command>"$([Security.SecurityElement]::Escape($Exe))"</Command><Arguments>$($App.Khoi)</Arguments></Exec></Actions>
</Task>
"@
    try { [void](Register-ScheduledTask -TaskName "TuanDuong - $($App.Name)" -Xml $xml -Force -ErrorAction Stop); return $true }
    catch { Log "     Khong tao duoc lich khoi dong: $($_.Exception.Message)" 'Yellow'; return $false }
}

function Install-EVKey($App) {
    $cu = ''
    foreach ($p in @(Get-Process EVKey64, EVKey32, EVKeyArm64 -ErrorAction SilentlyContinue)) { Log '     Dong EVKey dang chay.'; $cu = "$($p.Path)"; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; [void]$p.WaitForExit(5000) }
    $dir = @(Get-ZipApp $App $env:ProgramFiles)[-1]
    if (-not $dir) { if ($cu) { Start-Process $cu }; Start-Process $App.Page; Why 'chua tai duoc EVKey, da mo trang chinh hang de ban tai tay.'; return 'Chua cai, da mo trang tai' }
    $exe = Join-Path $dir $App.Exe; $thieu = @()

    # Bieu tuong ngoai Desktop. Bit 0x20 o byte 21 cua file .lnk = Run as administrator
    try {
        $lnk = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'EVKey.lnk'
        $k = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk); $k.TargetPath = $exe; $k.WorkingDirectory = $dir; $k.Save()
        $b = [IO.File]::ReadAllBytes($lnk); $b[21] = $b[21] -bor 0x20; [IO.File]::WriteAllBytes($lnk, $b)
    } catch { Log "     Khong tao duoc bieu tuong: $($_.Exception.Message)" 'Yellow'; $thieu += 'bieu tuong Desktop' }

    # Bat hai o 'Khoi dong cung Windows' va 'Khoi dong bang quyen Admin' trong cai dat EVKey
    try { foreach ($n in 'AutoStart', 'RAdmin') { Set-Ini (Join-Path $dir 'setting.ini') 'setting' $n '1' } }
    catch { Log "     Khong ghi duoc cai dat EVKey: $($_.Exception.Message)" 'Yellow'; $thieu += 'cai dat EVKey' }

    # Muc khoi dong cu tro toi EVKey o thu muc khac se lam chay hai ban
    foreach ($r in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') {
        $x = Get-ItemProperty $r -ErrorAction SilentlyContinue
        if ($x) { foreach ($v in @($x.PSObject.Properties | Where-Object { "$($_.Value)" -match '\\EVKey(64|32|Arm64)?\.exe' })) { Remove-ItemProperty $r -Name $v.Name -ErrorAction SilentlyContinue; Log "     Da go muc khoi dong EVKey cu: $($v.Value)" } }
    }

    # Tac vu cung ten voi tac vu EVKey tu tao, nen tat / bat trong EVKey van dung. Chay cho moi tai khoan dang nhap, khong hoi Yes / No
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <Triggers><LogonTrigger><Enabled>true</Enabled></LogonTrigger></Triggers>
  <Principals><Principal id="Author"><GroupId>S-1-5-32-545</GroupId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>true</StartWhenAvailable>
    <IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Priority>5</Priority>
  </Settings>
  <Actions Context="Author"><Exec><Command>"$([Security.SecurityElement]::Escape($exe))"</Command><Arguments>-ft -sl</Arguments></Exec></Actions>
</Task>
"@
    try { [void](Register-ScheduledTask -TaskName 'EVKey - Vietnamese Keyboard' -Xml $xml -Force -ErrorAction Stop) }
    catch { Log "     Khong tao duoc tac vu khoi dong: $($_.Exception.Message)" 'Yellow'; $thieu += 'khoi dong cung Windows' }

    if (@(Get-Process UniKeyNT, UniKey -ErrorAction SilentlyContinue).Count) { Log '     UniKey dang chay cung luc.' 'Yellow'; Why 'hai bo go chay cung luc se go sai dau. Tat UniKey va bo tich khoi dong cung Windows trong UniKey.' }
    Start-Process $exe -WorkingDirectory $dir
    if ($thieu.Count) { return "Cai chua du, con thieu: $($thieu -join ', ')" }
    return 'Da cai, da mo EVKey bang quyen admin, co bieu tuong Desktop va tu chay cung Windows'
}

function New-OfficeXml($App, [string]$File, [string]$Bit, [string[]]$Go, [bool]$GoMsi) {
    # Hoi ngon ngu roi ghi file cau hinh cho bo cai cua Microsoft
    $en = "$(Read-Host '     Ngon ngu Office: Enter = tieng Viet (kem tieng Anh), E = chi tieng Anh')".Trim() -eq 'E'
    $l = '<Language ID="en-us" />'; if (-not $en) { $l = '<Language ID="vi-vn" />' + $l }
    $x = "<Configuration><Add OfficeClientEdition=`"$Bit`" Channel=`"Current`"><Product ID=`"$($App.Odt)`">$l</Product></Add>"
    if ($Go.Count) { $x += '<Remove>' + (@($Go | ForEach-Object { "<Product ID=`"$_`" />" }) -join '') + '</Remove>' }
    if ($GoMsi) { $x += '<RemoveMSI />' }
    [IO.File]::WriteAllText($File, $x + '<Updates Enabled="TRUE" /><Display Level="Full" /></Configuration>')
}
function Test-Disk([string]$Path, [int]$Gb) {
    $d = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Path)); $f = [math]::Floor($d.AvailableFreeSpace / 1GB)
    if ($f -lt $Gb) { throw "o $($d.Name) chi con trong $f GB, can it nhat $Gb GB" }
}

function Install-Office($App) {
    $have = Get-Installed $App; if ($have) { return "Da co san $have, khong can cai" }
    Test-Disk "$env:SystemDrive\" 10
    $c = Get-C2R
    # Visio, Project mua rieng dung chung duoc nen giu lai. Bo Office khac phai go, neu khong hai bo tranh nhau ban quyen
    $go = @($c.Id | Where-Object { $_ -notmatch '^(Visio|Project)' }); $giu = @($c.Id | Where-Object { $_ -match '^(Visio|Project)' })
    $msi = @(foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Office1*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Office1*') {
        Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { "$($_.PSChildName)" -match '^Office1[2456]\.' -and $_.DisplayName } | ForEach-Object { "$($_.DisplayName)" } })
    if ($go.Count -or $msi.Count) {
        Log "     May dang co Office khac: $(@($go + $msi) -join ', ')" 'Yellow'
        Why 'phai go bo cu moi cai duoc 2024. File Word, Excel van con. Ban Office kem theo may (OEM) hoac Microsoft 365 da mua thi nho kiem tra tai khoan Microsoft truoc, vi go xong co the phai dang nhap lai moi dung lai duoc.'
        if ($msi.Count) { Why 'bo cu doi 2016 tro ve truoc se bi go het, gom ca Visio va Project cung doi.' }
        if ("$(Read-Host '     Go bo cu va cai Office 2024? Go C roi Enter de dong y, Enter de bo qua')".Trim() -ne 'C') { return 'Chua cai, giu nguyen Office dang co' }
    }
    $mo = @(Get-Process winword, excel, powerpnt, outlook, onenote, msaccess, visio, winproj -ErrorAction SilentlyContinue)
    if ($mo.Count) { Log '     Word, Excel, Outlook hoac phan mem Office khac dang mo.' 'Yellow'; [void](Read-Host '     Luu file va dong lai, roi bam Enter') }
    $bit = '32'; if ($Is64) { $bit = '64' }; if ($giu.Count -and $c.Bit) { $bit = $c.Bit }      # phai cung 32 / 64 bit voi Visio, Project dang co
    $dir = Join-Path $Work 'office'; $exe = @(Get-App $App $dir)[-1]
    if (-not $exe) { Start-Process $App.Page; Why 'khong tai duoc bo cai, da mo trang cua Microsoft: dang nhap roi tai Office tu do.'; return 'Chua cai, da mo trang tai' }
    $xml = Join-Path $dir 'cauhinh.xml'; New-OfficeXml $App $xml $bit $go ($msi.Count -gt 0)
    Log '     Dang tai va cai tu Microsoft (vai GB, tuy mang co the 10 - 60 phut). Theo doi o cua so Office, dung tat cua so nay.'
    $p = Start-Process $exe -ArgumentList '/configure', "`"$xml`"" -PassThru; $null = $p.Handle; $p.WaitForExit()
    Start-Sleep -Seconds 3
    if (Get-Installed $App) {
        Why 'kich hoat: mo Word, dang nhap tai khoan Microsoft da gan key. Key moi chua dung thi nhap truoc o https://setup.office.com. Key chi gan duoc vao mot tai khoan, nen dung tai khoan cua khach.'
        $t = 'Da cai'; if ($p.ExitCode -in 3010, 1641) { $t += ', can khoi dong lai may' }; return $t
    }
    switch ($p.ExitCode) {
        17002 { Why 'viec cai bi huy, hoac co phan mem Office dang mo. Dong het Word, Excel, Outlook roi chay lai.' }
        17004 { Why 'bo cai khong nhan cau hinh hoac chu ky file. Kiem tra ngay gio cua may roi chay lai.' }
        default { Why 'thuong do mang ngat giua chung, dang co phan mem khac cai dat, hoac Office cu go chua sach. Khoi dong lai may roi chay lai.' }
    }
    return "Cai khong thanh cong (ma $($p.ExitCode))"
}

function Save-Office($App) {
    # Tai tron bo ve Desktop de chep vao USB, cai duoc cho nhieu may
    $dir = Join-Path $Folder 'Office2024'; Test-Disk $Folder 8
    $exe = @(Get-App $App $dir)[-1]; if (-not $exe) { return '' }
    $bit = '32'; if ($Is64) { $bit = '64' }
    $xml = Join-Path $dir 'cauhinh.xml'; New-OfficeXml $App $xml $bit @() $false
    [IO.File]::WriteAllText((Join-Path $dir 'Cai Office 2024.cmd'), "@echo off`r`necho Go Office cu trong Control Panel truoc khi cai.`r`npause`r`ncd /d `"%~dp0`"`r`nsetup.exe /configure cauhinh.xml`r`nif errorlevel 1 echo Cai khong thanh cong, ma loi %errorlevel%. Bam chuot phai vao file nay, chon Run as administrator.`r`npause`r`n")
    Log '     Dang tai tron bo tu Microsoft (vai GB), dung tat cua so.'
    $p = Start-Process $exe -ArgumentList '/download', "`"$xml`"" -WorkingDirectory $dir -PassThru; $null = $p.Handle
    $gb = { [math]::Round((@(Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue) | Measure-Object Length -Sum).Sum / 1GB, 2) }
    while (-not $p.WaitForExit(5000)) { Write-Host "`r     Da tai $(& $gb) GB   " -NoNewline }
    Write-Host "`r     Da tai $(& $gb) GB   "
    if ($p.ExitCode) { Log "     Bo tai cua Microsoft bao loi (ma $($p.ExitCode))." 'Yellow'; Why 'thuong do mang ngat giua chung. Chay lai, phan da tai se duoc dung tiep.'; return '' }
    Log '     Chep ca thu muc Office2024 vao USB, tren may can cai chay file Cai Office 2024.cmd bang Run as administrator.' 'White'
    return $dir
}

function Get-Portable($App, [string]$Dir) {
    # Tai ban portable, kiem tra roi giai nen vao $Dir. Tra ve file chay, rong neu khong duoc
    if ($EvExe -eq 'EVKeyArm64.exe') { Why 'may nay dung chip ARM, can ban ARM64 rieng tren trang cua hang.'; return '' }
    $ver = $App.Ver; $sha = $App.Sha; $script:Doc = $false; $doi = ''; if ($Is64) { $doi = '64' } else { $doi = '86' }
    if ($App.Trang) { try {
        $t = "$((Invoke-WebRequest $App.Page -UseBasicParsing -UserAgent $Agent -TimeoutSec 20 -ErrorAction Stop).Content)"
        $m = @([regex]::Matches($t, $App.Trang) | Sort-Object { $k = $_.Groups[1].Value; if ($k -match '\.') { [version]$k } else { [long]$k } } -Descending)[0]
        if ($m) { $ver = $m.Groups[1].Value; Log "     Ban moi nhat: $($ver -replace '^(\d)(\d)(\d)(\d{4})$', '$1.$2.$3.$4')" }
    } catch { Log '     Khong hoi duoc ban moi nhat, dung ban da ghi san trong tool.' } }
    elseif ($App.Goi) { try {
        $v = @(Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$($App.Goi)" -TimeoutSec 20 -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { "$($_.name)" -match '^\d+(\.\d+)+$' } | Sort-Object { [version]$_.name } -Descending)[0].name
        $t = (Invoke-WebRequest "https://raw.githubusercontent.com/microsoft/winget-pkgs/master/$($App.Goi)/$v/$($App.Id).installer.yaml" -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop).Content; if ($t -is [byte[]]) { $t = [Text.Encoding]::UTF8.GetString($t) }
        $m = [regex]::Match($t, 'InstallerUrl:\s*' + [regex]::Escape($App.Url) + '\s+InstallerSha256:\s*([0-9A-Fa-f]{64})')
        if ($v -and $m.Success) { $ver = $v; $sha = $m.Groups[1].Value; Log "     Ban moi nhat: $ver" }
    } catch { Log '     Khong hoi duoc ban moi nhat, dung ma da ghi san trong tool.' } }
    else { try {
        $t = Invoke-WebRequest 'https://download.cpuid.com/checksum.txt' -UseBasicParsing -UserAgent $Agent -TimeoutSec 20 -ErrorAction Stop
        $t = $t.Content; if ($t -is [byte[]]) { $t = [Text.Encoding]::ASCII.GetString($t) }
        $m = @([regex]::Matches("$t", $App.Tim) | Sort-Object { [version]$_.Groups[1].Value } -Descending)[0]
        if ($m) { $ver = $m.Groups[1].Value; $sha = $m.Groups[2].Value; Log "     Ban moi nhat: $ver" }
    } catch { Log '     Khong hoi duoc ban moi nhat, dung ban da ghi san trong tool.' } }
    [void](New-Item -ItemType Directory -Path $Work -Force); $zip = Join-Path $Work "$($App.Name).zip"; $tmp = Join-Path $Work "$($App.Name)_zip"
    try { Save-File ($App.Url -f $ver, $doi) $zip } catch { Write-Host ''; $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }; Log "     Tai loi: $m" 'Yellow'; return '' }
    if ($App.Goi -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha) { Log '     File tai ve khong khop ma SHA-256 trong kho cua Microsoft, khong dung.' 'Yellow'; Why 'thuong do hang vua ra ban moi ma kho chua cap nhat. Thu lai sau vai ngay.'; return '' }
    if ($sha -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha) { Log '     File tai ve khong khop ma SHA-256 cua hang, khong dung.' 'Red'; Why 'file tai bi loi, hoac file tren trang da bi thay. Dung tai tay, thu lai sau.'; $script:Doc = $true; return '' }
    $b = New-Object byte[] 2; $h = [IO.File]::OpenRead($zip); try { [void]$h.Read($b, 0, 2) } finally { $h.Close() }
    if ($b[0] -ne 0x50 -or $b[1] -ne 0x4B) { Log '     File tai ve khong phai goi zip.' 'Yellow'; Why 'trang cua hang tra ve mot trang web thay vi goi tai, co the hang vua doi link.'; return '' }
    Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
    $la = 0
    # Thang 4/2026 trang cpuid.com tung bi hack: file chay van that nhung kem mot DLL doc. Vi vay moi file chuong trinh deu phai co chu ky cua hang
    foreach ($f in @(Get-ChildItem -LiteralPath $tmp -Recurse -File -Force)) {
        $b = New-Object byte[] 2; $h = [IO.File]::OpenRead($f.FullName); try { [void]$h.Read($b, 0, 2) } finally { $h.Close() }
        if ($f.Extension -notin '.exe', '.dll', '.sys' -and -not ($b[0] -eq 0x4D -and $b[1] -eq 0x5A)) { continue }
        $k = Get-AuthenticodeSignature -LiteralPath $f.FullName
        if ($App.Goi -and "$($k.Status)" -in 'Valid', 'NotSigned') { continue }      # ma SHA-256 cua ca goi da khop
        # Hang khong cho ma SHA-256: file chinh phai do hang ky, file bi sua sau khi ky thi chan, thu vien di kem khong ky thi chi dem
        if ($App.Trang -and $f.Name -ne $App.Chay) {
            if ("$($k.Status)" -eq 'Valid') { continue }
            if ("$($k.Status)" -eq 'NotSigned') { $la++; continue }
            # Chuong trinh phu co chu ky khong hop le (het han, khong ro nguon): bo rieng file do, chuong trinh chinh van chay
            if ($f.Extension -eq '.exe') { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; Log "     Bo file phu $($f.Name) ($($k.Status))."; continue }
            if ("$($k.Status)" -ne 'HashMismatch') { $la++; continue }
        }
        if ("$($k.Status)" -ne 'Valid' -or "$($k.SignerCertificate.Subject)" -notmatch $App.Ky) { Log "     $($f.Name) khong co chu ky hop le cua hang ($($k.Status)), khong chay." 'Red'; Why 'goi tai ve co the da bi cai them ma doc. Dung tai tay, thu lai sau vai ngay.'; $script:Doc = $true; return '' }
    }
    if ($App.Trang) { Log "     $($App.Chay) co chu ky so hop le cua hang." } elseif ($App.Goi) { Log '     Ma SHA-256 khop voi kho cua Microsoft.' } else { Log "     Ma SHA-256 va chu ky so hop le." }
    $bit = '32'; if ($Is64) { $bit = '64' }
    $ds = @(Get-ChildItem -LiteralPath $tmp -Recurse -File -Filter '*.exe')
    $exe = @(@($ds | Where-Object { $_.Name -eq ($App.Chay -f $bit) }) + @($ds | Where-Object { $_.Name -match "$bit\.exe`$" }) + $(if ($ds.Count -eq 1) { $ds }) | Where-Object { $_ })[0]
    if (-not $exe) { Log "     Khong thay $($App.Chay -f $bit) trong goi." 'Yellow'; Why 'hang da doi ten file ben trong goi.'; return '' }
    [void](New-Item -ItemType Directory -Path $Dir -Force)
    foreach ($f in @(Get-ChildItem -LiteralPath $exe.DirectoryName)) { Copy-Item -LiteralPath $f.FullName -Destination $Dir -Recurse -Force }
    $script:BanChay = $ver -replace '^(\d)(\d)(\d)(\d{4})$', '$1.$2.$3.$4'
    return (Join-Path $Dir $exe.Name)
}

function Test-CuaSo([string]$Exe, [int]$Ma) {
    # Chuong trinh da co cua so lon hien tren man hinh chua (cua so an, icon goc man hinh thi khong tinh)
    if (-not ('TuanDuong.CuaSo' -as [type])) {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TuanDuong {
  public static class CuaSo {
    delegate bool Goi(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct O { public int A, B, C, D; }
    [DllImport("user32.dll")] static extern bool EnumWindows(Goi g, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out O o);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    public static bool Co(int[] ds) {
      bool co = false;
      EnumWindows(delegate(IntPtr h, IntPtr l) {
        uint p; O o; GetWindowThreadProcessId(h, out p);
        if (Array.IndexOf(ds, (int)p) >= 0 && IsWindowVisible(h) && !IsIconic(h) && GetWindowRect(h, out o) && o.C - o.A > 450 && o.D - o.B > 300) { co = true; return false; }
        return true;
      }, IntPtr.Zero);
      return co;
    }
  }
}
'@
    }
    $id = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Id -eq $Ma -or $_.Path -eq $Exe } | ForEach-Object { [int]$_.Id })
    return ($id.Count -gt 0 -and [TuanDuong.CuaSo]::Co([int[]]$id))
}

function Show-CuaSo([string]$Exe, $P) {
    # HDSentinel co luc chi nam o goc man hinh. Mo lai file .exe khi no dang chay thi no tu hien cua so chinh
    for ($i = 1; $i -le 20; $i++) {
        Start-Sleep -Seconds 2
        if ($P.HasExited) { return }
        $co = $false; try { $co = Test-CuaSo $Exe $P.Id } catch { if ($i -eq 4) { Start-Process $Exe -WorkingDirectory (Split-Path $Exe); return } }
        if ($co) { return }
        if ($i -in 4, 10, 16) { Start-Process $Exe -WorkingDirectory (Split-Path $Exe) }
    }
}

function Start-Portable($App) {
    if ($App.Hoi) {
        Log '     Sua thang o cung: sao luu, cam sac, tat BitLocker truoc.' 'Yellow'
        if ("$(Read-Host '     C = chay, Enter = bo qua')".Trim() -ne 'C') { return 'Khong chay, ban da bo qua' }
    }
    # Thu muc con sot lai tu lan truoc (may tat ngang), khong co gi dang chay ben trong thi xoa duoc
    $run = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Path)" } | Where-Object { $_ })
    foreach ($d in @(Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter 'td_chay_*' -ErrorAction SilentlyContinue)) {
        if (-not @($run | Where-Object { $_.StartsWith($d.FullName, 'OrdinalIgnoreCase') }).Count) { Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    }
    $id = 'td_chay_' + [Guid]::NewGuid().ToString('N'); $dir = Join-Path $env:TEMP $id
    $exe = @(Get-Portable $App $dir)[-1]
    if (-not $exe) {
        if ($script:Doc) { return 'Khong chay: goi tai ve khong an toan' }
        Start-Process $App.Page; Why 'da mo trang chinh hang de ban tai tay.'; return 'Chua chay, da mo trang tai'
    }
    $p = Start-Process $exe -WorkingDirectory $dir -PassThru
    if ($App.Nhac) { Log "     $($App.Nhac)" 'Yellow' }
    # Mot cua so an doi chuong trinh tat roi xoa. RunOnce xoa giup neu may tat ngang luc chuong trinh con mo
    $ro = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
    try { if (-not (Test-Path $ro)) { [void](New-Item $ro -Force) }; Set-ItemProperty $ro -Name $id -Value "cmd.exe /c rd /s /q `"$dir`"" -ErrorAction Stop } catch { }
    $q = $dir.Replace("'", "''")
    $cmd = "Wait-Process -Id $($p.Id) -ErrorAction SilentlyContinue; while (@(Get-Process -ErrorAction SilentlyContinue | Where-Object { `$_.Path -and `$_.Path.StartsWith('$q', 'OrdinalIgnoreCase') }).Count) { Start-Sleep -Seconds 2 }; for (`$i = 0; `$i -lt 60 -and (Test-Path -LiteralPath '$q'); `$i++) { Start-Sleep -Seconds 2; Remove-Item -LiteralPath '$q' -Recurse -Force -ErrorAction SilentlyContinue }; Remove-Item (Join-Path `$env:SystemRoot 'Temp\cpuz*') -Recurse -Force -ErrorAction SilentlyContinue; " +
        "if (-not (Test-Path -LiteralPath '$q')) { Remove-ItemProperty '$ro' -Name '$id' -ErrorAction SilentlyContinue }"
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -WindowStyle Hidden -WorkingDirectory "$env:SystemRoot" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`""
    if ($App.Hien) { Show-CuaSo $exe $p }
    return "Da mo $($App.Name) $($script:BanChay), tat chuong trinh thi tu xoa"
}

function Install-App($App) {
    if ($App.Chay) { return (Start-Portable $App) }
    if ($App.Odt) { return (Install-Office $App) }
    if ($App.Van) { return (Install-EVKey $App) }
    if ($App.Net35) { return (Install-Net35 $App) }
    if ($App.Lenh) {
        if ($App.Can -and -not (Get-Installed $App)) { Why 'may chua co ONLYOFFICE. Tich muc ONLYOFFICE (cai moi), muc do da gom ca phan tinh chinh.'; return 'Chua lam: may chua co ONLYOFFICE' }
        Open-Window $App.Lenh "$($App.Name) - May tinh Tuan Duong"
        if ($App.Mo) { return "Da mo $($App.Name)" }
        return 'Da mo cua so rieng, xem ket qua trong cua so do'
    }
    if ($App.Kho) {
        $dir = @(Get-ZipApp $App $env:ProgramFiles)[-1]
        if (-not $dir -and (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            Log '     Thu lai bang winget cua Microsoft...'
            $to = Join-Path $env:ProgramFiles $App.Thu
            & winget.exe install --id $App.Id -e --source winget --silent --location $to --accept-package-agreements --accept-source-agreements | Out-Host
            $x = @(Get-ChildItem -LiteralPath $to -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $App.Exe })[0]
            if ($x) { $dir = $x.DirectoryName }
        }
        if (-not $dir) { Start-Process $App.Page; Why 'khong tai tu dong duoc, da mo trang chinh hang de ban tai tay.'; return 'Chua cai, da mo trang tai' }
        $exe = Join-Path $dir $App.Exe; $icon = ''
        try {
            $k = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) "$($App.Name).lnk"))
            $k.TargetPath = $exe; $k.WorkingDirectory = $dir; $k.Save(); $icon = ' va tao bieu tuong ngoai Desktop'
        } catch { Log "     Khong tao duoc bieu tuong ngoai Desktop. Mo file: $exe" 'Yellow' }
        $chay = ''
        if ($App.Khoi) { if (@(Set-AutoRun $App $exe)[-1]) { $chay = ', tu chay cung Windows' } else { $chay = ', CHUA dat duoc tu chay cung Windows' } }
        Start-Process $exe
        return "Da cai, da mo chuong trinh$icon$chay"
    }
    $path = @(Get-App $App $Work)[-1]
    if ($path) {
        Log '     Dang cai...'
        if ($App.File -like '*.msi') { $p = Start-Process "$env:SystemRoot\System32\msiexec.exe" -ArgumentList "/i `"$path`" /qn /norestart" -PassThru }
        elseif ($App.Arg) { $p = Start-Process $path -ArgumentList $App.Arg -PassThru } else { $p = Start-Process $path -PassThru }
        $null = $p.Handle
        if (-not $p.WaitForExit(15 * 60000)) { Why 'bo cai chay qua 15 phut, co the dang cho mot cua so an. Khoi dong lai may roi thu lai.'; return 'Cai qua lau, chua ro ket qua' }
        $code = $p.ExitCode; Start-Sleep -Seconds 2
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($code -eq 0) { return 'Da cai' }
        if ($code -in 3010, 1641) { return 'Da cai, can khoi dong lai may' }
        $now = Get-Installed $App
        switch ($code) {
            1602 { Why 'viec cai bi huy giua chung.' }
            1603 { if ($now) { Why "may dang co $($App.Name) $now, thuong la ban bang hoac moi hon nen bo cai khong ghi de." } else { Why 'bo cai gap loi nang. Dong phan mem do neu dang mo, khoi dong lai may roi thu lai.' } }
            1618 { Why 'dang co phan mem khac cai dat. Cho cai xong roi chay lai.' }
            1638 { Why 'may da co phien ban khac cua phan mem nay.' }
            default { Why 'bo cai cua hang bao loi rieng. Khoi dong lai may roi thu lai.' }
        }
        if ($now) { return "Giu ban dang co $now (ma $code)" }
        return "Cai khong thanh cong (ma $code)"
    }
    if ($App.Winget -and (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        Log '     Thu lai bang winget cua Microsoft...'
        & winget.exe install --id $App.Winget -e --source winget --silent --accept-package-agreements --accept-source-agreements | Out-Host
        if ($LASTEXITCODE -eq 0) { return 'Da cai (qua winget)' }
    }
    Start-Process $App.Page
    Why 'khong tai tu dong duoc, da mo trang chinh hang de ban tai tay.'
    return 'Chua cai, da mo trang tai'
}

function Show-Picker($List) {
    # Cua so tich chon. Tra ve $null neu khong mo duoc cua so
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        $f = New-Object Windows.Forms.Form
        $f.Text = 'Tai phan mem - May tinh Tuan Duong'; $f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false
        $f.Font = New-Object Drawing.Font('Segoe UI', 11); $f.ClientSize = New-Object Drawing.Size(720, (130 + 32 * $List.Count)); $f.TopMost = $true
        $l = New-Object Windows.Forms.Label; $l.Text = 'Tich phan mem can cai (luon lay ban moi nhat tu trang chinh hang):'; $l.AutoSize = $true; $l.Location = New-Object Drawing.Point(20, 16); $f.Controls.Add($l)
        $box = @(); $y = 50
        foreach ($a in $List) {
            $c = New-Object Windows.Forms.CheckBox; $c.Text = $a.Text; $c.Location = New-Object Drawing.Point(28, $y); $c.Size = New-Object Drawing.Size(670, 30); $c.AutoEllipsis = $true; $f.Controls.Add($c); $box += $c; $y += 32
        }
        $x = 20
        foreach ($b in @(@('Tai va cai dat', 'OK', 170), @('Chi tai ve Desktop', 'Yes', 180), @('Tinh chinh Windows', 'Retry', 180), @('Thoat', 'Cancel', 110))) {
            $k = New-Object Windows.Forms.Button; $k.Text = $b[0]; $k.DialogResult = $b[1]; $k.Location = New-Object Drawing.Point($x, ($y + 16)); $k.Size = New-Object Drawing.Size($b[2], 40); $f.Controls.Add($k); $x += $b[2] + 14
        }
        $ans = "$($f.ShowDialog())"
        $pick = @(for ($i = 0; $i -lt $List.Count; $i++) { if ($box[$i].Checked) { $List[$i].App } })
        $f.Dispose()
        $do = ''; if ($ans -eq 'OK') { $do = 'cai' } elseif ($ans -eq 'Yes') { $do = 'tai' } elseif ($ans -eq 'Retry') { $do = 'win' }
        return [pscustomobject]@{ Do = $do; Items = $pick }
    } catch { Log "Khong mo duoc bang chon: $($_.Exception.Message)" 'Yellow'; return $null }
}

function Main {
    Write-Host ''
    Write-Host '=== TAI PHAN MEM - May tinh Tuan Duong ===' -ForegroundColor Cyan
    if ([Environment]::OSVersion.Version.Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $list = @(foreach ($a in $Apps) {
        $v = Get-Installed $a; $t = $a.Name; if ($a.Chay -or $a.Mo) { $t += '  -  portable' } elseif ($a.Can) { if (-not $v) { $t += '  -  may chua co ONLYOFFICE' } } elseif ($v) { $t += "  -  dang co $v" } else { $t += '  -  chua cai' }; if ($a.Note) { $t += "  ($($a.Note))" }
        [pscustomobject]@{ App = $a; Text = $t }
    })
    $r = Show-Picker $list
    if (-not $r) {
        # Khong co cua so: chon bang so
        for ($i = 0; $i -lt $list.Count; $i++) { Write-Host "  $($i + 1) = $($list[$i].Text)" }
        Write-Host '  0 = Tat ca'
        Write-Host '  W = Tinh chinh Windows 10 / 11 sau khi cai'
        $s = "$(Read-Host 'Go so can chon, cach nhau dau phay (vd 1,3). Enter = thoat')"
        $n = @([regex]::Matches($s, '\d+') | ForEach-Object { [int]$_.Value })
        if ($n -contains 0) { $n = @(1..$list.Count) }
        $pick = @(for ($i = 0; $i -lt $list.Count; $i++) { if ($n -contains ($i + 1)) { $list[$i].App } })
        $do = ''; if ($s.Trim() -eq 'W') { $do = 'win' } elseif ($pick.Count) { $do = 'cai'; if ("$(Read-Host 'Enter = tai va cai dat, T = chi tai ve Desktop')".Trim() -eq 'T') { $do = 'tai' } }
        $r = [pscustomobject]@{ Do = $do; Items = $pick }
    }
    if (-not $r.Do) { Log 'Khong cai gi.'; return }
    if ($r.Do -eq 'win') { $script:Next = "$(Invoke-RestMethod "$RawUrl/tinhchinh.ps1" -TimeoutSec 60 -ErrorAction Stop)"; return }
    if (-not @($r.Items).Count) { Log 'Chua tich phan mem nao. Bam M de quay lai menu.' 'Yellow'; return }

    if (@($r.Items | Where-Object { $_.Lenh -eq 'office.ps1' }).Count) { $r.Items = @($r.Items | Where-Object { $_.Lenh -ne 'cai.ps1' }) }      # cai moi da gom ca tinh chinh
    $done = @()
    try {
        foreach ($a in $r.Items) {
            Write-Host ''; Log "  $($a.Name)" 'White'
            try {
                if ($r.Do -eq 'tai' -and ($a.Lenh -or $a.Net35)) { Why 'muc nay chi cai truc tiep. Chon Tai va cai dat.'; $t = 'Khong co ban tai ve rieng' }
                elseif ($r.Do -eq 'tai') {
                    if ($a.Odt) { $p = @(Save-Office $a)[-1] } else { $p = @(Get-App $a $Folder)[-1] }
                    if ($p) { $t = 'Da tai' } elseif ($a.Chay -and $script:Doc) { $t = 'Khong tai: goi tren trang khong an toan' } else { Start-Process $a.Page; Why 'khong tai tu dong duoc, da mo trang chinh hang de ban tai tay.'; $t = 'Chua tai duoc, da mo trang tai' }
                } else { $t = @(Install-App $a)[-1]; if ($t -like 'Da cai*' -and -not $a.Net35) { $v = Get-Installed $a; if ($v -and $v -ne 'da co') { $t += ", phien ban $v" } }; if ($a.Vi -and (Get-Installed $a)) { $t += ", $(@(Set-ChromeVi)[-1])" } }
            } catch { $t = "Loi: $($_.Exception.Message)"; Log "     $t" 'Yellow' }
            $c = 'Yellow'; if ($t -like 'Da *') { $c = 'Green' }
            Write-Host "     => $t" -ForegroundColor $c
            $done += [pscustomobject]@{ Name = $a.Name; Text = $t; Color = $c }
        }
    } finally { Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan
    foreach ($x in $done) { Write-Host "  - $($x.Name): $($x.Text)" -ForegroundColor $x.Color }
    if ($r.Do -eq 'tai' -and @($done | Where-Object { $_.Text -eq 'Da tai' }).Count) { Log "File nam trong: $Folder" 'Cyan'; Start-Process explorer.exe -ArgumentList "`"$Folder`"" }
}

function Wait-End {
    # Tra ve noi dung lenh ban dau neu nguoi dung muon quay lai menu, rong neu tat cua so
    while ($true) {
        Write-Host ''
        Write-Host '  M roi Enter = quay lai menu' -ForegroundColor Cyan
        Write-Host '  Enter       = tat cua so' -ForegroundColor Cyan
        $a = "$(Read-Host '  Chon')".Trim()
        if (-not $a) { return '' }
        if ($a -ne 'M') { continue }
        try { return "$(Invoke-RestMethod "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/$env:TD_MENU.ps1" -TimeoutSec 60 -ErrorAction Stop)" }
        catch { Write-Host '  Khong tai lai duoc menu. Kiem tra mang roi bam M lan nua.' -ForegroundColor Yellow }
    }
}

$script:Next = ''
try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
if ($script:Next) { Clear-Host; $script:Next | Invoke-Expression; return }      # muc Tinh chinh Windows tu lo phan ket thuc
$again = Wait-End
if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
