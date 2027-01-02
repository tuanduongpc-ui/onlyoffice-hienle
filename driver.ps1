# Tu dong cai driver con thieu cho Windows 10 / 11 - May tinh Tuan Duong
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://tuanduongpc.com/i/driver | iex
# Khong co TD_MODE: hien menu chinh, moi muc mo mot cua so rieng.
# Phan cai driver giong TuDongCapNhatDriver.bat (file do giu menu rieng, dung khi khong co mang) - sua mot file thi sua ca file kia.

& {
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/driver.ps1"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$is32on64 = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $env:DRV_TEST -and (-not $isAdmin -or $is32on64)) {
    # PowerShell 32-bit khong thay pnputil, nen luon mo lai ban 64-bit
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    if ($is32on64) { $ps = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" }
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $pre = ''; if ("$env:TD_MODE" -match '^[a-z]+$') { $pre = "`$env:TD_MODE='$env:TD_MODE'; " }
    $cmd = $pre + "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$SelfUrl' | iex"
    try { Start-Process $ps -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd) -ErrorAction Stop }
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
$env:SELF = $null

# ---------------------------------------------------------------------------
#  Tu dong cai driver con thieu - Windows 10 / 11
#  Buoc 1: thu muc "Drivers" canh file nay (neu co, dung khi may chua co mang)
#  Buoc 2: Microsoft Update Catalog, tra theo Hardware ID, tai song song
#  Buoc 3: Windows Update, chi chay khi van con thiet bi thieu driver
#  Buoc 4: phan con thieu -> cong cu / trang ho tro chinh hang
# ---------------------------------------------------------------------------

# ===== TUY CHINH =====
$MaxTai      = 8       # so goi Catalog tai thu toi da cho moi thiet bi
$SoLuong     = 6       # so ket noi tra cuu / tai cung luc
$TaoDiemKhoiPhuc = $true
# =====================

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if ("$env:TD_MENU" -notmatch '^(dell|hang|driver|update)$') { $env:TD_MENU = 'driver' }     # noi quay lai khi bam M
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Catalog = 'https://www.catalog.update.microsoft.com'
$MayChu  = '(^|\.)(windowsupdate\.com|microsoft\.com)$'
$Build   = [Environment]::OSVersion.Version.Build
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
$Desktop = [Environment]::GetFolderPath('Desktop')
$LogFile = Join-Path $Desktop "Driver-NhatKy-$Stamp.txt"
$Report  = Join-Path $Desktop "Driver-BaoCao-$Stamp.html"
$Work    = Join-Path $env:SystemRoot ('Temp\drv_' + [guid]::NewGuid().ToString('N'))
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
# Che do goi tu file khac: thieu (cai driver thieu + Wi-Fi, Bluetooth, audio), tatca (muc 3 cua menu: thieu + cap nhat driver dang co + audio cua hang), bosung (chi bu tu Catalog, tru audio va touchpad), bosungwifi (nhu bosung, them Wi-Fi/Bluetooth moi nhat va phan mem audio), wifi, audio (chuyen sang hang truoc), audioapp, them (Wi-Fi + Bluetooth + audio). Rong = hien menu chinh.
$CheDo = "$env:TD_MODE"; $env:TD_MODE = $null
$ChinhHang = ($CheDo -match '^bosung')      # audio va touchpad bat buoc lay cua hang
$script:Next = ''; $script:Restored = $false
$script:AudioRieng = ''      # che do tatca tren may Dell, Lenovo, ASUS: chip am thanh de danh cho buoc audio cua hang o cuoi
# Thanh phan am thanh rieng cua hang: may co cac thanh phan nay thi khong thay driver bang ban Realtek chung
$AmThanhHang = 'Waves|MaxxAudio|Dolby|\bDTS\b|Nahimic|Bang ?& ?Olufsen|\bB&O\b|Harman|JBL|Sound ?Blaster|SmartAmp|Sonic Studio|Sonic Suite'
$MaAmThanh   = '^(HDAUDIO|INTELAUDIO)\\FUNC_01&VEN_(?!8086|10DE|1002|1AEC)|^(SNDW|SOUNDWIRE)\\'
# Che do bosung (goi tu i/dell, i/hang): thiet bi audio va touchpad thi bo qua
$MaTouchpad  = '^(ACPI|HID)\\(VEN_)?(DLL0|DELL&DEV_0|DELL0|DLL&DEV_0|SYN|ALP|ETD|ELAN|CRQ|CIRQ|GXTP|GDIX|MSFT0001|ASUE|ASUP|FTCS|PIXA)|PNP0C50|PNP0F[01]|UP:000D_U:0005'
$MaTieng     = '^(HDAUDIO|INTELAUDIO|SNDW|SOUNDWIRE)\\|&CC_040[13]|&CC_0480|USB\\Class_01'
$script:NeedReboot = $false
# Driver touchpad khop ma SMBus cua chipset Intel/AMD (PCI\VEN_xxxx&DEV_xxxx&CC_0C05) cu the hon driver chipset,
# nen Windows hay cai nham, vi du SMBus Intel thanh "ThinkPad UltraNav driver".
$HangTouchpad = 'Synaptics|\bAlps|AlpsAlpine|\bELAN\b|Elantech|UltraNav|Broadcom'
$MaChipset    = '^PCI\\VEN_(8086|1022|1002)&'
$script:ChanTouchpad = $true   # tat khi may dung la laptop co touchpad cua cac hang nay
$script:Source     = @{}   # PNPDeviceID -> nguon da cai
$script:Html       = @{}   # trang tra cuu da tai san
$script:Dialog     = @{}   # trang lien ket tai da lay san
$script:Cab        = @{}   # goi da tai san
$script:InfText    = @{}   # noi dung INF da doc
[Net.ServicePointManager]::DefaultConnectionLimit = 16
$script:TriedFiles = @{}   # goi da tai -> thu muc giai nen

function Get-ErrWhy([string]$Text) {
    # Thong bao loi tieng Anh cua Windows / .NET -> nguyen nhan va cach xu ly
    switch -Regex ($Text) {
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
        '^\s*LOI: '              { return 'Loi ngoai du kien. Chup man hinh nay, kem file nhat ky ngoai Desktop, de kiem tra.' }
    }
    return ''
}

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    try { Add-Content -LiteralPath $LogFile -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) -Encoding UTF8 } catch {}
    if ($Color -match '^(Yellow|Red)$') { $w = Get-ErrWhy $Text; if ($w) { Log "        Giai thich: $w" 'Cyan' } }
}

# ---------- Quet thiet bi ----------
function Get-MissingDevice {
    # Ma loi Device Manager lien quan toi driver. Bo qua 22 (bi tat), 45 (da rut), 14 (cho khoi dong lai).
    $codes = 1, 10, 18, 28, 31, 37, 39, 52
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        $code  = [int]$d.ConfigManagerErrorCode
        $basic = ($d.Service -eq 'BasicDisplay' -and $d.PNPDeviceID -like 'PCI\*')
        if (($codes -notcontains $code) -and -not $basic) { continue }
        $name = $d.Name
        if (-not $name) { $name = 'Thiet bi khong xac dinh' }
        [pscustomobject]@{
            Name = $name
            Id   = $d.PNPDeviceID
            Code = $code
            Hang = ($script:AudioRieng -and $d.PNPDeviceID -match $MaAmThanh) -or ($ChinhHang -and ($d.PNPClass -match '^(MEDIA|AudioProcessingObject|Mouse)$' -or @(@($d.HardwareID) + @($d.CompatibleID) + @($d.PNPDeviceID) | Where-Object { $_ -match $MaTieng -or $_ -match $MaTouchpad }).Count -gt 0))
            Ids  = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID)))
        }
    }
}

function Get-UsableId($List) {
    # Loai ID qua chung chung (chi co lop thiet bi) de khong cai nham driver
    $seen = @{}
    foreach ($id in $List) {
        if (-not $id) { continue }
        if ($id -match '^(PCI|USB|HDAUDIO|INTELAUDIO)\\' -and $id -notmatch 'DEV_|PID_') { continue }
        if ($id -match '^(ROOT|SW|USBSTOR|STORAGE)\\') { continue }
        if ($id -notmatch '\\' -and $id -notmatch '^\*') { continue }
        $k = $id.ToUpperInvariant()
        if (-not $seen.ContainsKey($k)) { $seen[$k] = 1; $id }
    }
}

function Get-SearchId($Dev) {
    # Tu ID cu the nhat toi tong quat, bo ban co REV/CC vi Catalog hiem khi khop
    $q = @($Dev.Ids | Where-Object { $_ -notmatch '&REV_|&CC_' })
    if ($q.Count -eq 0) { $q = @($Dev.Ids) }
    $q | Select-Object -First 4
}

# ---------- INF ----------
function Get-InfText([string]$Path) {
    if ($script:InfText.ContainsKey($Path)) { return $script:InfText[$Path] }
    $txt = [IO.File]::ReadAllText($Path)
    if ($txt.IndexOf([char]0) -ge 0) { $txt = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($Path)) }
    $script:InfText[$Path] = $txt
    return $txt
}

function Test-InfMatch([string]$Path, $Ids) {
    $txt = Get-InfText $Path
    switch ($env:PROCESSOR_ARCHITECTURE) {
        'AMD64' { if ($txt -notmatch 'NTamd64') { return $false } }
        'ARM64' { if ($txt -notmatch 'NTarm64') { return $false } }
        default { if ($txt -match 'NTamd64|NTarm' -and $txt -notmatch 'NTx86') { return $false } }
    }
    if ($ChinhHang -and $txt -match '(?im)^\s*Class\s*=\s*"?(MEDIA|Mouse|AudioProcessingObject)\b') { return $false }
    if ($script:ChanTouchpad -and @($Ids).Count -and @($Ids)[0] -match $MaChipset -and $txt -match $HangTouchpad) { return $false }
    foreach ($id in $Ids) {
        if ($txt -match ('(?i)(?<![\w\\*])' + [regex]::Escape($id) + '(?![\w&])')) { return $true }
    }
    return $false
}

function Install-Inf([string]$Path) {
    if (-not $script:Restored) { $script:Restored = $true; New-RestorePoint }   # chi tao khi that su sap cai
    $out = (& pnputil.exe /add-driver $Path /install | Out-String).Trim()
    $rc  = $LASTEXITCODE
    try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
    if ($rc -eq 3010 -or $rc -eq 1641) { $script:NeedReboot = $true }
    return ($rc -eq 0 -or $rc -eq 259 -or $rc -eq 3010 -or $rc -eq 1641)
}

function Test-Fixed([string]$DeviceId) {
    for ($i = 0; $i -lt 4; $i++) {
        Start-Sleep -Seconds 1
        if (@(Get-MissingDevice | Where-Object { $_.Id -eq $DeviceId }).Count -eq 0) { return $true }
    }
    return $false
}

function Install-FromFolder($Dev, [string]$Folder, [string]$SourceName) {
    # Trung ten INF (thu muc Drivers chua nhieu dong may) thi chi cai ban moi nhat
    $pick = @{}
    foreach ($inf in @(Get-ChildItem -LiteralPath $Folder -Recurse -Filter *.inf -ErrorAction SilentlyContinue)) {
        $ok = $false
        try { $ok = Test-InfMatch $inf.FullName $Dev.Ids } catch {}
        if (-not $ok) { continue }
        $date = [datetime]::MinValue; $v = Get-InfVersion $inf.FullName
        if ($v) { $date = $v.Date }
        if (-not $pick.ContainsKey($inf.Name) -or $pick[$inf.Name].Date -lt $date) { $pick[$inf.Name] = [pscustomobject]@{ File = $inf; Date = $date } }
    }
    $any = $false
    foreach ($x in $pick.Values) {
        Log "     Cai $($x.File.Name)"
        if (Install-Inf $x.File.FullName) { $any = $true } else { Log '     Windows tu choi goi nay (thuong do chu ky so hoac sai ban Windows), thu goi khac.' 'Yellow' }
    }
    if ($any -and (Test-Fixed $Dev.Id)) {
        $script:Source[$Dev.Id] = $SourceName
        Log "     => DA NHAN DRIVER" 'Green'
        return $true
    }
    if ($any) { Log '     Goi da cai nhung thiet bi van bao loi, thu goi khac.' 'Yellow' }
    return $false
}

# ---------- Windows Update ----------
function Invoke-WindowsUpdateDriver([switch]$Audio) {
    try {
        $session  = New-Object -ComObject Microsoft.Update.Session
        $searcher = $session.CreateUpdateSearcher()
        $searcher.ServerSelection = 2     # may chu Windows Update cua Microsoft
        $found = $searcher.Search("IsInstalled=0 and Type='Driver'").Updates
        $want = @{}
        if ($Audio) { $src = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -match $MaAmThanh } | ForEach-Object { [pscustomobject]@{ Ids = @(Get-UsableId (@($_.HardwareID) + @($_.CompatibleID))) } }) } else { $src = @(Get-MissingDevice) }
        foreach ($d in $src) { foreach ($i in $d.Ids) { $want[$i.ToUpperInvariant()] = 1 } }
        $list = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $found) {
            if ("$($u.DriverClass) $($u.Title)" -match 'Firmware|BIOS') { Log "  Bo qua firmware/BIOS: $($u.Title)"; continue }
            if (-not $want.ContainsKey("$($u.DriverHardwareID)".ToUpperInvariant())) { continue }
            if ($script:ChanTouchpad -and "$($u.DriverHardwareID)" -match $MaChipset -and "$($u.Title) $($u.DriverProvider) $($u.DriverModel)" -match $HangTouchpad) { Log "  Bo qua driver touchpad nhan nham SMBus: $($u.Title)"; continue }
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            [void]$list.Add($u)
            Log "  + $($u.Title)"
        }
        if ($list.Count -eq 0) { Log '  Khong co driver phu hop.'; return }
        Log "  Dang tai $($list.Count) driver..."
        $dl = $session.CreateUpdateDownloader(); $dl.Updates = $list; [void]$dl.Download()
        $ready = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $list) { if ($u.IsDownloaded) { [void]$ready.Add($u) } }
        if ($ready.Count -eq 0) { Log '  Tai khong thanh cong.' 'Yellow'; Log '  Giai thich: mang bi ngat hoac Windows Update dang ban. Khoi dong lai may roi thu lai.' 'Cyan'; return }
        if (-not $script:Restored) { $script:Restored = $true; New-RestorePoint }
        Log '  Dang cai...'
        $ins = $session.CreateUpdateInstaller(); $ins.Updates = $ready
        $res = $ins.Install()
        if ($res.RebootRequired) { $script:NeedReboot = $true }
        for ($i = 0; $i -lt $ready.Count; $i++) {
            $rc = $res.GetUpdateResult($i).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { Log "  OK   $($ready.Item($i).Title)" 'Green' }
            else { Log "  LOI  $($ready.Item($i).Title)" 'Yellow'; Log '       Giai thich: Windows Update khong cai duoc goi nay. Khoi dong lai may roi thu lai.' 'Cyan' }
        }
    } catch {
        Log "  Windows Update khong dung duoc: $($_.Exception.Message.Trim())" 'Yellow'
    }
}

# ---------- Microsoft Update Catalog ----------
function Get-ProductRank([string]$Products) {
    # Build toi thieu gan nhat ma may nay dap ung; -1 = khong danh cho may nay
    $map = @{ '1507'=10240;'1511'=10586;'1607'=14393;'1703'=15063;'1709'=16299;'1803'=17134;'1809'=17763;'1903'=18362;'1909'=18363
              '2004'=19041;'20H2'=19042;'21H1'=19043;'21H2'=19044;'22H2'=19045 }
    $map11 = @{ '21H2'=22000;'22H2'=22621;'23H2'=22631;'24H2'=26100;'25H2'=26200;'26H1'=28000;'26H2'=26300 }
    $best = -1; $hit = $false
    foreach ($m in [regex]::Matches($Products, 'Windows (10|11)([^W]*)')) {
        $hit = $true
        $min = 10240; $t = $map
        if ($m.Groups[1].Value -eq '11') { $min = 22000; $t = $map11 }
        $v = [regex]::Match($m.Groups[2].Value, 'version (\w+)').Groups[1].Value
        if ($v -and $t.ContainsKey($v)) { $min = $t[$v] }
        elseif ($m.Groups[2].Value -match 'Vibranium') { $min = 19041 }
        if ($min -le $Build -and $min -gt $best) { $best = $min }
    }
    if ($hit) { return $best }
    if ($Products -match 'Windows (7|8)') { return 7000 }
    return 0
}

function ConvertFrom-CatalogHtml([string]$Html) {
    $rows = [regex]::Matches($Html, '(?s)<tr[^>]*id="([0-9a-f\-]{36})_R\d+".*?</tr>')
    foreach ($r in $rows) {
        $c = @([regex]::Matches($r.Value, '(?s)<td[^>]*>(.*?)</td>') | ForEach-Object {
            ([Net.WebUtility]::HtmlDecode(($_.Groups[1].Value -replace '<[^>]+>', ' ')) -replace '\s+', ' ').Trim() })
        if ($c.Count -lt 6) { continue }
        if ("$($c[3])" -notmatch 'Driver' -or "$($c[1]) $($c[3])" -match 'Firmware|BIOS') { continue }
        $rank = Get-ProductRank $c[2]
        if ($rank -lt 0) { continue }
        $date = [datetime]::MinValue
        [void][datetime]::TryParseExact($c[4], 'M/d/yyyy', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$date)
        $main = 1
        if ($c[1] -match 'Extension|SoftwareComponent|Software Component|AudioProcessingObject') { $main = 0 }
        [pscustomobject]@{ Guid = $r.Groups[1].Value; Title = $c[1]; Version = $c[5]; Date = $date; Rank = $rank; Main = $main }
    }
}

function Select-Candidate($Items) {
    # Moi nhat, dung phien ban Windows truoc; toi da 3 goi trung phien ban (x64/ARM/x86 khac nhau)
    $n = @{}
    @($Items | Sort-Object Main, Date, Rank -Descending | Where-Object {
        $k = $_.Title + '|' + $_.Version
        $n[$k] = 1 + [int]$n[$k]
        $n[$k] -le 3
    }) | Select-Object -First $MaxTai
}

# ---------- Tai song song ----------
function Invoke-Parallel($Jobs, [scriptblock]$Action) {
    # Tra ve tung cap Job + Result; viec nao loi thi Result rong, buoc sau se tu lam lai tuan tu
    if (@($Jobs).Count -eq 0) { return }
    $pool = [runspacefactory]::CreateRunspacePool(1, $SoLuong); $pool.Open()
    try {
        $run = @(foreach ($j in $Jobs) {
            $ps = [powershell]::Create(); $ps.RunspacePool = $pool
            [void]$ps.AddScript($Action.ToString()).AddArgument($j)
            [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Job = $j }
        })
        foreach ($x in $run) {
            $out = $null
            try { $out = @($x.PS.EndInvoke($x.Handle))[0] } catch {}
            $x.PS.Dispose()
            [pscustomobject]@{ Job = $x.Job; Result = $out }
        }
    } finally { $pool.Close() }
}

function Get-SearchUrl([string]$Id) { return ($Catalog + '/Search.aspx?q=' + [uri]::EscapeDataString($Id)) }

function Start-SearchAhead($Devices) {
    $urls = @{}
    foreach ($d in $Devices) { foreach ($id in @(Get-SearchId $d)) { $u = Get-SearchUrl $id; if (-not $script:Html.ContainsKey($u)) { $urls[$u] = 1 } } }
    if ($urls.Count -eq 0) { return }
    Log "  Dang tra cuu $($urls.Count) ma thiet bi..."
    Invoke-Parallel @($urls.Keys) {
        param($u)
        $ErrorActionPreference = 'Stop'
        $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8
        $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'
        $w.Headers['Accept-Language'] = 'en-US'
        $w.DownloadString($u)
    } | ForEach-Object { if ($_.Result) { $script:Html[$_.Job] = "$($_.Result)" } }
}

function Start-DownloadAhead($Candidates) {
    $jobs = @{}
    foreach ($c in $Candidates) {
        if ($c -and -not $script:Dialog.ContainsKey($c.Guid)) {
            $jobs[$c.Guid] = [pscustomobject]@{ Guid = $c.Guid; Url = "$Catalog/DownloadDialog.aspx"; Cab = (Join-Path $Work ('pre_' + $c.Guid + '.cab')); Dir = (Join-Path $Work ('bung_' + $c.Guid)); Hosts = $MayChu }
        }
    }
    if ($jobs.Count -eq 0) { return }
    Log "  Dang tai song song $($jobs.Count) goi driver..."
    Invoke-Parallel @($jobs.Values) {
        param($j)
        $ErrorActionPreference = 'Stop'
        $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8
        $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'
        $w.Headers['Content-Type'] = 'application/x-www-form-urlencoded'
        $json = '[{"size":0,"updateID":"' + $j.Guid + '","uidInfo":"' + $j.Guid + '"}]'
        $html = $w.UploadString($j.Url, 'updateIDs=' + [uri]::EscapeDataString($json))
        $url = [regex]::Match($html, "files\[\d+\]\.url\s*=\s*'([^']+\.cab)'").Groups[1].Value
        $ok = $false; $bung = $false
        if ($url -and ([uri]$url).Host -match $j.Hosts) {
            try { (New-Object Net.WebClient).DownloadFile($url, $j.Cab); $ok = $true } catch {}
        }
        if ($ok) {
            # Kiem ma bam va giai nen san; khong khop thi de buoc sau kiem lai va bo
            try {
                $i = [regex]::Match($html, "files\[(\d+)\]\.url\s*=\s*'" + [regex]::Escape($url) + "'").Groups[1].Value
                $alg = 'SHA256'; $want = [regex]::Match($html, "files\[$i\]\.sha256\s*=\s*'([^']*)'").Groups[1].Value
                if (-not $want) { $alg = 'SHA1'; $want = [regex]::Match($html, "files\[$i\]\.digest\s*=\s*'([^']*)'").Groups[1].Value }
                $s = [IO.File]::OpenRead($j.Cab); $h = [Security.Cryptography.HashAlgorithm]::Create($alg)
                try { $have = [Convert]::ToBase64String($h.ComputeHash($s)) } finally { $s.Close() }
                if ($want -and $have -ceq $want) {
                    [void](New-Item -ItemType Directory -Path $j.Dir -Force)
                    & expand.exe '-F:*' $j.Cab $j.Dir | Out-Null
                    if ($LASTEXITCODE -eq 0) { $bung = $true; Remove-Item -LiteralPath $j.Cab -Force }
                }
            } catch {}
        }
        [pscustomobject]@{ Html = $html; Url = $url; Ok = $ok; Bung = $bung }
    } | ForEach-Object {
        if ($_.Result) {
            $script:Dialog[$_.Job.Guid] = $_.Result.Html
            if ($_.Result.Bung) { if (-not $script:TriedFiles.ContainsKey($_.Result.Url)) { $script:TriedFiles[$_.Result.Url] = $_.Job.Dir } }
            elseif ($_.Result.Ok) { $script:Cab[$_.Result.Url] = $_.Job.Cab }
        }
    }
}

function Search-Catalog([string]$Id) {
    $list = @(Get-CatalogResult $Id)
    if ($script:ChanTouchpad -and $Id -match $MaChipset) { $list = @($list | Where-Object { $_.Title -notmatch $HangTouchpad }) }
    return $list
}

function Get-CatalogResult([string]$Id) {
    $url = Get-SearchUrl $Id
    if ($script:Html.ContainsKey($url)) { return @(ConvertFrom-CatalogHtml $script:Html[$url]) }
    for ($try = 1; $try -le 3; $try++) {
        try {
            $html = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60 -Headers @{ 'Accept-Language' = 'en-US' } -ErrorAction Stop).Content
            $script:Html[$url] = $html
            return @(ConvertFrom-CatalogHtml $html)
        } catch {
            if ($try -eq 3) { Log "     Catalog loi: $($_.Exception.Message)" 'Yellow' } else { Start-Sleep -Seconds (3 * $try) }
        }
    }
    return @()
}

function Get-CatalogFile([string]$Guid) {
    $json = '[{"size":0,"updateID":"' + $Guid + '","uidInfo":"' + $Guid + '"}]'
    $html = $script:Dialog[$Guid]
    if (-not $html) { $html = (Invoke-WebRequest -Uri "$Catalog/DownloadDialog.aspx" -Method Post -Body @{ updateIDs = $json } -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop).Content }
    foreach ($m in [regex]::Matches($html, "files\[(\d+)\]\.url\s*=\s*'([^']+)'")) {
        $i = $m.Groups[1].Value
        [pscustomobject]@{
            Url    = $m.Groups[2].Value
            Sha256 = [regex]::Match($html, "files\[$i\]\.sha256\s*=\s*'([^']*)'").Groups[1].Value
            Sha1   = [regex]::Match($html, "files\[$i\]\.digest\s*=\s*'([^']*)'").Groups[1].Value
        }
    }
}

function Test-FileHash([string]$Path, $File) {
    $alg = 'SHA256'; $want = $File.Sha256
    if (-not $want) { $alg = 'SHA1'; $want = $File.Sha1 }
    if (-not $want) { return $false }
    $hex = (Get-FileHash -LiteralPath $Path -Algorithm $alg).Hash
    $b = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
    return ([Convert]::ToBase64String($b) -ceq $want)
}

function Get-CatalogPackage($File) {
    # Tra ve thu muc da giai nen; chi nhan file tu may chu Microsoft va dung ma bam Catalog cong bo
    if ($script:TriedFiles.ContainsKey($File.Url)) { return $script:TriedFiles[$File.Url] }
    $script:TriedFiles[$File.Url] = $null
    $u = [uri]$File.Url
    if ($u.Host -notmatch $MayChu) { Log "     Bo qua may chu la: $($u.Host)" 'Yellow'; return $null }
    if ($u.AbsolutePath -notmatch '\.cab$') { return $null }
    $dir = Join-Path $Work ([guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $dir -Force)
    $cab = "$dir.cab"
    if ($script:Cab.ContainsKey($File.Url)) { Move-Item -LiteralPath $script:Cab[$File.Url] -Destination $cab -Force }
    else { (New-Object Net.WebClient).DownloadFile($File.Url, $cab) }
    if (-not (Test-FileHash $cab $File)) { Log '     Ma bam khong khop, bo goi nay.' 'Yellow'; Remove-Item -LiteralPath $cab -Force; return $null }
    & expand.exe '-F:*' $cab $dir | Out-Null
    Remove-Item -LiteralPath $cab -Force -ErrorAction SilentlyContinue
    $script:TriedFiles[$File.Url] = $dir
    return $dir
}

function Install-Together($Pairs) {
    # Cai cung luc goi dau tien cua nhieu thiet bi (toi da 4). Tra ve thiet bi van con loi de cai rieng tung cai
    $jobs = @{}; $own = @{}
    foreach ($x in $Pairs) {
        try { $files = @(Get-CatalogFile $x.Guid) } catch { continue }
        foreach ($f in $files) {
            $dir = $script:TriedFiles[$f.Url]
            if (-not $dir) { continue }
            foreach ($inf in @(Get-ChildItem -LiteralPath $dir -Recurse -Filter *.inf)) {
                try { if (-not (Test-InfMatch $inf.FullName $x.Dev.Ids)) { continue } } catch { continue }
                $jobs[$inf.FullName] = $inf.Name; $own[$x.Dev.Id] = 1
            }
        }
    }
    if ($own.Count -lt 2) { return @($Pairs | ForEach-Object { $_.Dev }) }
    if (-not $script:Restored) { $script:Restored = $true; New-RestorePoint }
    Log "  Dang cai cung luc $($jobs.Count) driver cho $($own.Count) thiet bi..." 'Cyan'
    $cho = New-Object Collections.Queue; foreach ($k in @($jobs.Keys | Sort-Object)) { $cho.Enqueue($k) }
    $chay = @(); $n = 0; $het = (Get-Date).AddMinutes(20)
    while (($cho.Count -or $chay.Count) -and (Get-Date) -lt $het) {
        while ($cho.Count -and $chay.Count -lt 4) {
            $k = $cho.Dequeue(); $n++; $out = Join-Path $Work "pnp_$n.txt"
            try {
                $q = Start-Process -FilePath pnputil.exe -ArgumentList '/add-driver', "`"$k`"", '/install' -PassThru -NoNewWindow -RedirectStandardOutput $out
                $null = $q.Handle; $chay += [pscustomobject]@{ Proc = $q; Inf = $k; Out = $out }
            } catch {}
        }
        Start-Sleep -Milliseconds 300
        foreach ($y in @($chay | Where-Object { $_.Proc.HasExited })) {
            $rc = $y.Proc.ExitCode
            try { Add-Content -LiteralPath $LogFile -Value (Get-Content -LiteralPath $y.Out -Raw) -Encoding UTF8 } catch {}
            if ($rc -eq 3010 -or $rc -eq 1641) { $script:NeedReboot = $true }
            if ($rc -in 0, 259, 3010, 1641) { Log "     Xong $($jobs[$y.Inf])" } else { Log "     $($jobs[$y.Inf]) chua duoc, lat nua cai rieng (ma $rc)" }
        }
        $chay = @($chay | Where-Object { -not $_.Proc.HasExited })
    }
    Start-Sleep -Seconds 2
    $loi = @{}; foreach ($d in @(Get-MissingDevice)) { $loi[$d.Id] = 1 }
    foreach ($x in $Pairs) {
        if ($own.ContainsKey($x.Dev.Id) -and -not $loi.ContainsKey($x.Dev.Id)) {
            $script:Source[$x.Dev.Id] = 'Microsoft Update Catalog'
            Log "  [$($x.Dev.Name)] => DA NHAN DRIVER" 'Green'
        } else { $x.Dev }
    }
}

function Install-FromCatalog($Dev) {
    Log "  [$($Dev.Name)]  $($Dev.Id)" 'White'
    if (@($Dev.Ids).Count -eq 0) { Log '     Khong co Hardware ID de tra.' 'Yellow'; Log '     Giai thich: Windows khong doc duoc ma phan cung. Cai Chipset truoc, khoi dong lai; van vay thi co the linh kien hong hoac long cap.' 'Cyan'; return }
    $done = @{}; $left = $MaxTai
    foreach ($id in @(Get-SearchId $Dev)) {
        $items = @(Search-Catalog $id | Where-Object { -not $done.ContainsKey($_.Guid) })
        Log "     Tra $id : $($items.Count) goi phu hop"
        foreach ($c in @(Select-Candidate $items)) {
            if ($left -le 0) { return }
            $left--; $done[$c.Guid] = 1
            Log "     Thu $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
            try {
                foreach ($f in @(Get-CatalogFile $c.Guid)) {
                    $dir = Get-CatalogPackage $f
                    if ($dir -and (Install-FromFolder $Dev $dir 'Microsoft Update Catalog')) { return }
                }
            } catch { Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        }
    }
    Log '     => Chua co driver khop tren Catalog' 'Yellow'
    Log '        Giai thich: Microsoft khong co goi cho ma phan cung nay, hoac goi khong hop ban Windows. Tai tu trang ho tro cua hang.' 'Cyan'
}

# ---------- SMBus chipset bi nhan nham thanh touchpad ----------
function Test-RealTouchpad {
    # Laptop co touchpad / TrackPoint Synaptics, Alps, ELAN that thi driver SMBus cua hang do la dung
    if ([int](Get-CimInstance Win32_ComputerSystem).PCSystemType -ne 2 -and -not @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count) { return $false }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        if ($d.PNPClass -ne 'Mouse' -and $d.PNPClass -ne 'HIDClass') { continue }
        if ($d.PNPDeviceID -match '^ACPI\\(VEN_)?(SYN|ALP|ETD|ELAN|LEN)') { return $true }
    }
    return $false
}

function Get-WrongSmbus {
    if (-not $script:ChanTouchpad) { return }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        if ($d.PNPDeviceID -notmatch $MaChipset -or (@($d.HardwareID) -join ' ') -notmatch '&CC_0C05') { continue }
        $info = @(Get-PnpDeviceProperty -InstanceId $d.PNPDeviceID -KeyName 'DEVPKEY_Device_DriverProvider', 'DEVPKEY_Device_DriverDesc' -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Data)" }) -join ' '
        if ("$info $($d.Name)" -notmatch $HangTouchpad) { continue }
        [pscustomobject]@{ Name = $d.Name; Id = $d.PNPDeviceID; Code = [int]$d.ConfigManagerErrorCode; Ids = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID))) }
    }
}

function Find-ChipsetInf($Dev) {
    # Tim INF chipset dung hang truoc khi go driver sai, de khong bo may o trang thai thieu driver
    $local = $null
    if ($env:SELF) { $local = Join-Path (Split-Path -Parent $env:SELF) 'Drivers' }
    if ($local -and (Test-Path -LiteralPath $local)) {
        foreach ($inf in @(Get-ChildItem -LiteralPath $local -Recurse -Filter *.inf)) { if (Test-InfMatch $inf.FullName $Dev.Ids) { return $inf.FullName } }
    }
    $seen = @{}
    $items = @(foreach ($id in @(Get-SearchId $Dev)) { foreach ($c in @(Search-Catalog $id)) { if (-not $seen.ContainsKey($c.Guid)) { $seen[$c.Guid] = 1; $c } } })
    # Goi ghi ro SMBus trong ten thu truoc
    $pick = @(Select-Candidate @($items | Where-Object { $_.Title -match 'SMBus' })) + @(Select-Candidate @($items | Where-Object { $_.Title -notmatch 'SMBus' }))
    foreach ($c in @($pick | Select-Object -First $MaxTai)) {
        Log "     Thu $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
        try {
            foreach ($f in @(Get-CatalogFile $c.Guid)) {
                $dir = Get-CatalogPackage $f
                if (-not $dir) { continue }
                foreach ($inf in @(Get-ChildItem -LiteralPath $dir -Recurse -Filter *.inf)) { if (Test-InfMatch $inf.FullName $Dev.Ids) { return $inf.FullName } }
            }
        } catch { Log "     Loi: $($_.Exception.Message)" 'Yellow' }
    }
    return $null
}

function Test-ChipsetSmbus {
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) { if ($d.PNPDeviceID -match $MaChipset -and (@($d.HardwareID) -join ' ') -match '&CC_0C05') { return $true } }
    return $false
}

function Start-HideWrongUpdate {
    # An goi touchpad tren Windows Update, neu khong Windows se tu cai lai. Chay ngam vi tim kiem mat vai phut.
    Start-Job -ArgumentList $MaChipset, $HangTouchpad -ScriptBlock {
        param($Id, $Brand)
        try {
            $searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
            $searcher.ServerSelection = 2
            for ($i = 0; $i -lt 3; $i++) {
                $n = 0
                foreach ($u in $searcher.Search("IsInstalled=0 and Type='Driver' and IsHidden=0").Updates) {
                    if ("$($u.DriverHardwareID)" -match $Id -and "$($u.Title) $($u.DriverProvider) $($u.DriverModel)" -match $Brand) { $u.IsHidden = $true; $n++; "Da an: $($u.Title)" }
                }
                if ($n -eq 0) { break }   # an goi nay thi goi cu hon co the hien ra, nen tim lai
            }
        } catch { "Khong an duoc: $($_.Exception.Message.Trim())" }
    }
}

function Complete-HideWrongUpdate($Job) {
    if (-not $Job) { return }
    Log 'An driver touchpad nham tren Windows Update (cho toi da 5 phut)...' 'Cyan'
    [void](Wait-Job $Job -Timeout 300)
    $out = @(Receive-Job $Job -ErrorAction SilentlyContinue)
    if ($Job.State -eq 'Running') { Log '  Chua xong, lan sau chay lai file de an tiep.' 'Yellow' }
    elseif ($out.Count -eq 0) { Log '  Khong co goi nao can an.' }
    foreach ($x in $out) { Log "  $x" }
    Remove-Job $Job -Force -ErrorAction SilentlyContinue
}

function Repair-Smbus($Devices) {
    foreach ($d in $Devices) {
        Log "  [$($d.Name)]  $($d.Id)" 'White'
        $inf = Find-ChipsetInf $d
        if (-not $inf) { Log '     Khong tim thay driver chipset dung, giu nguyen.' 'Yellow'; continue }
        [void](Install-Inf $inf)
        # Go moi goi touchpad khop SMBus nay khoi kho driver
        $devId = [regex]::Match($d.Id, '^PCI\\VEN_\w{4}&DEV_\w{4}').Value
        foreach ($o in @(Get-ChildItem -Path (Join-Path $env:SystemRoot 'INF') -Filter 'oem*.inf' -ErrorAction SilentlyContinue)) {
            $txt = Get-InfText $o.FullName
            if ($txt -notmatch $HangTouchpad -or $txt -notmatch [regex]::Escape($devId)) { continue }
            Log "     Go driver nham $($o.Name)"
            $out = (& pnputil.exe /delete-driver $o.Name /uninstall /force | Out-String).Trim()
            if ($LASTEXITCODE -eq 3010) { $script:NeedReboot = $true }
            try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
        }
        & pnputil.exe /scan-devices | Out-Null
        [void](Install-Inf $inf)
        Start-Sleep -Seconds 2
        if (@(Get-WrongSmbus | Where-Object { $_.Id -eq $d.Id }).Count) { Log '     => Van bi nham. Khoi dong lai may roi chay lai file.' 'Yellow'; $script:NeedReboot = $true }
        else { $script:Source[$d.Id] = 'Da thay driver touchpad bang driver chipset'; Log '     => DA SUA, dang dung driver chipset' 'Green' }
    }
}

# ---------- Lua chon 3: Wi-Fi va Bluetooth ----------
function Get-WirelessDevice {
    $wifiIds = @{}
    try {
        # 1 = WirelessLan, 9 = Native 802.11
        foreach ($a in @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { 1, 9 -contains [int]$_.NdisPhysicalMedium })) { $wifiIds["$($a.PnPDeviceID)"] = 1 }
    } catch {}
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        if ($d.PNPDeviceID -match '^(BTH|SWD\\|SW\\|ROOT\\|\{)') { continue }   # thiet bi ao, tai nghe / chuot da ghep noi
        if ([int]$d.ConfigManagerErrorCode -eq 45) { continue }
        $raw = (@($d.HardwareID) + @($d.CompatibleID)) -join ' '
        $kind = ''
        if ($d.PNPClass -eq 'Bluetooth' -or $raw -match 'USB\\Class_E0&SubClass_01&Prot_01') { $kind = 'Bluetooth' }
        elseif ($wifiIds.ContainsKey("$($d.PNPDeviceID)") -or $raw -match 'CC_0280' -or
                ($d.PNPClass -eq 'Net' -and $d.Name -match 'Wi-?Fi|Wireless|WLAN|802\.11')) { $kind = 'Wi-Fi' }
        if (-not $kind) { continue }
        $ids = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID)) | Where-Object { $_ -match 'VEN_|VID_' })
        if ($ids.Count -eq 0) { continue }
        $name = $d.Name; if (-not $name) { $name = "Thiet bi $kind" }
        [pscustomobject]@{ Name = $name; Id = $d.PNPDeviceID; Code = [int]$d.ConfigManagerErrorCode; Ids = $ids; Kind = $kind; Order = [int]($kind -eq 'Wi-Fi') }
    }
}

function Limit-Id($Dev) {
    # Windows xep driver khop ma cu the hon len tren. Driver chi khop ma chung hon ma dang dung
    # se khong bao gio duoc chon, nen bo qua luon cho khoi tai phi.
    $m = "$((Get-PnpDeviceProperty -InstanceId $Dev.Id -KeyName 'DEVPKEY_Device_MatchingDeviceId' -ErrorAction SilentlyContinue).Data)"
    for ($i = 0; $m -and $i -lt $Dev.Ids.Count; $i++) {
        if ($Dev.Ids[$i] -eq $m) { $Dev.Ids = @($Dev.Ids[0..$i]); break }
    }
    return $Dev
}

function Get-UpdatableDevice {
    # Lua chon 2: thiet bi dang chay driver cua hang, cong voi mang / am thanh / man hinh dang dung driver co san.
    # Bo qua firmware, BIOS va bo dieu khien o cung (cap nhat loi co the lam may khong khoi dong duoc).
    $inf = @{}
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop)) { if ($x.DeviceID) { $inf[$x.DeviceID] = "$($x.InfName)" } }
    $seen = @{}; $keepAudio = Test-OemAudio
    if ($keepAudio) { Log '  May co am thanh rieng cua hang (MaxxAudio, Dolby...), giu nguyen driver audio.' }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        $cls = "$($d.PNPClass)"
        if (($keepAudio -or $script:AudioRieng) -and $d.PNPDeviceID -match $MaAmThanh) { continue }
        if (@(@($d.HardwareID) + @($d.CompatibleID) + @($d.PNPDeviceID) | Where-Object { $_ -match $MaTouchpad }).Count) { continue }      # touchpad dang chay thi giu ban cua hang
        if ([int]$d.ConfigManagerErrorCode -ne 0) { continue }
        if ($d.PNPDeviceID -match '^(BTH|SWD\\|SW\\|ROOT\\|USBSTOR\\|SCSI\\|STORAGE\\|DISPLAY\\|USBPRINT\\|\{)') { continue }
        if ($cls -match '^(Firmware|HDC|SCSIAdapter|DiskDrive|Volume|SoftwareComponent|SoftwareDevice|Extension|Printer|PrintQueue|Monitor|Processor)$') { continue }
        if ($inf["$($d.PNPDeviceID)"] -notlike 'oem*.inf' -and $cls -notmatch '^(Net|MEDIA|Display|Bluetooth)$') { continue }
        $ids = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID)))
        if ($ids.Count -eq 0 -or $seen.ContainsKey($ids[0])) { continue }
        $seen[$ids[0]] = 1
        $order = 0; if ($cls -eq 'Bluetooth') { $order = 1 } elseif ($cls -eq 'Net') { $order = 2 }
        [pscustomobject]@{ Name = $d.Name; Id = $d.PNPDeviceID; Code = 0; Ids = $ids; Kind = $cls; Order = $order }
    }
}

function Get-DriverInfo([string]$DeviceId) {
    $ver = ''; $date = [datetime]::MinValue
    foreach ($x in @(Get-PnpDeviceProperty -InstanceId $DeviceId -KeyName 'DEVPKEY_Device_DriverVersion', 'DEVPKEY_Device_DriverDate' -ErrorAction SilentlyContinue)) {
        if (-not $x.Data) { continue }
        if ($x.KeyName -like '*Version') { $ver = "$($x.Data)" } else { $date = ([datetime]$x.Data).Date }
    }
    $text = 'chua co driver'
    if ($ver) { $text = "$ver ($($date.ToString('dd/MM/yyyy')))" }
    [pscustomobject]@{ Version = $ver; Date = $date; Text = $text }
}

function Test-Newer([datetime]$Date, [string]$Version, $Current) {
    # Giong cach Windows so sanh: ngay driver truoc, so phien ban sau
    if (-not $Current.Version) { return $true }
    if ($Version -eq $Current.Version) { return $false }
    if ($Date -ne $Current.Date) { return ($Date -gt $Current.Date) }
    try { return ([version]$Version -gt [version]$Current.Version) } catch { return $false }
}

function Get-InfVersion([string]$Path) {
    $m = [regex]::Match((Get-InfText $Path), '(?im)^\s*DriverVer\s*=\s*(\d{1,2})[/-](\d{1,2})[/-](\d{4})\s*(?:,\s*([\d.]+))?')
    if (-not $m.Success) { return $null }
    try { $d = New-Object datetime ([int]$m.Groups[3].Value), ([int]$m.Groups[1].Value), ([int]$m.Groups[2].Value) } catch { return $null }
    [pscustomobject]@{ Date = $d; Version = $m.Groups[4].Value }
}

function Wait-Internet {
    # Cai driver Wi-Fi lam mang ngat vai giay
    for ($i = 0; $i -lt 12; $i++) { if (Test-Internet) { return $true }; Start-Sleep -Seconds 5 }
    return $false
}

function Get-UpdateCandidate($Dev) {
    $seen = @{}
    foreach ($id in @(Get-SearchId $Dev)) {
        foreach ($c in @(Search-Catalog $id)) { if ($c.Main -and -not $seen.ContainsKey($c.Guid)) { $seen[$c.Guid] = 1; $c } }
    }
}

function Update-Device($Dev) {
    # Tra ve chuoi ket qua de ghi bao cao
    $cur = Get-DriverInfo $Dev.Id
    Log "  [$($Dev.Kind)] $($Dev.Name)" 'White'
    Log "     Dang dung: $($cur.Text)"
    $items = @(Get-UpdateCandidate $Dev)
    if ($items.Count -eq 0) { Log '     Catalog khong co driver rieng cho thiet bi nay, giu nguyen.'; return 'Catalog khong co driver rieng, giu nguyen' }
    $new = @($items | Where-Object { Test-Newer $_.Date $_.Version $cur })
    Log "     Catalog: $($items.Count) goi phu hop, $($new.Count) goi moi hon"

    $failed = $false
    foreach ($c in @(Select-Candidate $new)) {
        Log "     Thu $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
        try {
            if (-not $script:Dialog.ContainsKey($c.Guid) -and -not (Wait-Internet)) { Log '     Mat mang.' 'Yellow'; return 'Mat mang, chua cap nhat duoc' }
            foreach ($f in @(Get-CatalogFile $c.Guid)) {
                $dir = Get-CatalogPackage $f
                if (-not $dir) { continue }
                $rebootBefore = $script:NeedReboot; $script:NeedReboot = $false; $tried = $false
                foreach ($inf in @(Get-ChildItem -LiteralPath $dir -Recurse -Filter *.inf)) {
                    if (-not (Test-InfMatch $inf.FullName $Dev.Ids)) { continue }
                    $v = Get-InfVersion $inf.FullName
                    if (-not $v -or -not (Test-Newer $v.Date $v.Version $cur)) { continue }
                    Log "     Cai $($inf.Name) $($v.Version)"
                    $tried = $true
                    if (-not (Install-Inf $inf.FullName)) { $failed = $true }
                }
                $wantReboot = $script:NeedReboot
                $script:NeedReboot = ($rebootBefore -or $wantReboot)
                if (-not $tried) { continue }
                Start-Sleep -Seconds 2
                $now = Get-DriverInfo $Dev.Id
                if ($now.Version -and $now.Version -ne $cur.Version) {
                    Log "     => DA CAP NHAT: $($now.Text)" 'Green'
                    $err = @(Get-MissingDevice | Where-Object { $_.Id -eq $Dev.Id })
                    if ($err.Count) {
                        Log "     CANH BAO: thiet bi bao loi ma $($err[0].Code). Khoi dong lai may; neu van loi, vao Device Manager > Properties > Driver > Roll Back Driver." 'Yellow'
                        return "Da cap nhat nhung bao loi ma $($err[0].Code)"
                    }
                    return 'Da cap nhat'
                }
                if ($wantReboot) { Log '     => Da cai, can khoi dong lai de dung ban moi' 'Green'; return 'Da cai, can khoi dong lai' }
            }
        } catch { $failed = $true; Log "     Loi: $($_.Exception.Message)" 'Yellow' }
    }
    if ($failed) { Log '     => Chua cap nhat duoc, xem nhat ky.' 'Yellow'; Log '        Giai thich: goi moi khong hop may hoac Windows giu ban cu. Driver dang co van dung binh thuong.' 'Cyan'; return 'Chua cap nhat duoc' }
    if ($new.Count) { Log '     => Windows giu ban dang dung vi khong co ban moi hon hop voi thiet bi.' 'Green'; return 'Khong co ban moi hon hop voi thiet bi' }
    Log '     => Dang la ban moi nhat phu hop voi may.' 'Green'
    return 'Dang la ban moi nhat phu hop'
}

function Update-DeviceList($Devices) {
    # Tra cuu va tai song song truoc, cai lan luot sau; card mang cai cuoi vi se ngat mang. Tra ve cac dong bao cao.
    $devs = @($Devices | Sort-Object Order, Name | ForEach-Object { Limit-Id $_ })
    Start-SearchAhead $devs
    $old = @{}
    $first = @(foreach ($d in $devs) {
        $cur = Get-DriverInfo $d.Id; $old[$d.Id] = $cur
        Select-Candidate @(Get-UpdateCandidate $d | Where-Object { Test-Newer $_.Date $_.Version $cur }) | Select-Object -First 1
    })
    Start-DownloadAhead $first
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    foreach ($d in $devs) {
        $res = Update-Device $d
        $now = Get-DriverInfo $d.Id
        if ($res -match '^(Dang la|Catalog khong)' -and $now.Version -ne $old[$d.Id].Version) { $res = 'Da cap nhat' }
        $cls = 'ok'; if ($res -match 'loi|chua|Chua') { $cls = 'bad' }
        "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td><td class='$cls'>$(& $e $res)</td><td>Truoc: $(& $e $old[$d.Id].Text)<br>Sau: $(& $e $now.Text)</td></tr>`n"
    }
}

# ---------- Am thanh cua hang ----------
function Test-OemAudio {
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)) {
        if ("$($x.DeviceClass)" -notmatch '^(MEDIA|SOFTWARECOMPONENT|AUDIOPROCESSINGOBJECT)$') { continue }
        if ("$($x.DeviceName) $($x.DriverProviderName) $($x.Manufacturer)" -match $AmThanhHang) { return $true }
    }
    return $false
}

function Get-InboxAudio {
    # Chip am thanh dang chay driver co san cua Windows (High Definition Audio Device)
    $prov = @{}
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop)) { if ($x.DeviceID) { $prov[$x.DeviceID] = "$($x.DriverProviderName)" } }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        if ($d.PNPDeviceID -notmatch $MaAmThanh -or [int]$d.ConfigManagerErrorCode -ne 0 -or $prov["$($d.PNPDeviceID)"] -ne 'Microsoft') { continue }
        [pscustomobject]@{ Name = $d.Name; Id = $d.PNPDeviceID; Code = 0; Ids = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID))); Kind = 'Audio'; Order = 0 }
    }
}

function Get-AudioApp {
    # Driver tu ghi ung dung Store di kem bang dong SoftwareID=pfn://... trong file INF
    $ids = @{}
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        if ([int]$d.ConfigManagerErrorCode -eq 45) { continue }
        foreach ($i in @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID)))) { $ids[$i.ToUpperInvariant()] = 1 }
    }
    $seen = @{}
    foreach ($f in @(Get-ChildItem -Path (Join-Path $env:SystemRoot 'INF') -Filter 'oem*.inf' -ErrorAction SilentlyContinue)) {
        $txt = Get-InfText $f.FullName
        if ($txt -notmatch 'pfn://' -or $txt -notmatch 'audio|sound|waves|dolby|nahimic|\bDTS') { continue }
        $hit = $false
        foreach ($m in [regex]::Matches($txt, '(?im)^\s*[^;=\r\n]+=\s*[^,;\r\n]+,\s*(.+?)\s*(?:;.*)?$')) {
            foreach ($p in $m.Groups[1].Value -split ',') { if ($ids.ContainsKey($p.Trim().ToUpperInvariant())) { $hit = $true; break } }
            if ($hit) { break }
        }
        if (-not $hit) { continue }
        foreach ($m in [regex]::Matches($txt, '(?im)^\s*SoftwareID\s*=\s*"?pfn://([^"\s;]+)')) {
            $pfn = [regex]::Replace($m.Groups[1].Value, '%([^%]+)%', { param($k) [regex]::Match($txt, '(?im)^\s*' + [regex]::Escape($k.Groups[1].Value) + '\s*=\s*"?([^"\r\n;]+)').Groups[1].Value.Trim() })
            if ($pfn -match '^[\w.-]+_[a-z0-9]{13}$' -and -not $seen.ContainsKey($pfn)) { $seen[$pfn] = 1; $pfn }
        }
    }
    # Driver Realtek doi moi khong ghi ung dung trong INF: dung Realtek Audio Console
    if (@($seen.Keys | Where-Object { $_ -match 'Realtek' }).Count -eq 0 -and (Get-Service RtkAudioUniversalService -ErrorAction SilentlyContinue)) { 'id:9P2B8MCSVPLN' }
}

function Install-AudioApp {
    # Tra ve cac dong bao cao
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $row = { param($n, $r, $c) "<tr><td>$(& $e $n)</td><td class='$c'>$(& $e $r)</td><td>Microsoft Store</td></tr>`n" }
    $apps = @(Get-AudioApp)
    if ($apps.Count -eq 0) { Log '  Driver audio cua may nay khong khai bao ung dung quan ly nao.'; return }
    $have = @(); try { $have = @(Get-AppxPackage -AllUsers -ErrorAction Stop) } catch { try { $have = @(Get-AppxPackage) } catch {} }
    foreach ($a in $apps) {
        $id = ''; $name = $a
        try {
            if ($a -like 'id:*') { $id = $a.Substring(3); $name = 'Realtek Audio Control'; $a = "$(@($have | Where-Object { $_.Name -like '*RealtekAudioControl*' })[0].PackageFamilyName)" }
            else {
                $u = "https://displaycatalog.mp.microsoft.com/v7.0/products/lookup?alternateId=PackageFamilyName&Value=$([uri]::EscapeDataString($a))&market=US&languages=en-US&fieldsTemplate=InstallAgent"
                $p = @((Invoke-RestMethod -Uri $u -TimeoutSec 60 -ErrorAction Stop).Products)[0]
                if ($p) { $id = "$($p.ProductId)"; $name = "$(@($p.LocalizedProperties)[0].ProductTitle)" }
            }
        } catch {}
        if ($a -and @($have | Where-Object { $_.PackageFamilyName -eq $a }).Count) { Log "  $name`: da co san" 'Green'; & $row $name 'Da co san' 'ok'; continue }
        if ($id -notmatch '^[0-9A-Z]{12}$') { Log "  $name`: khong tim thay tren Microsoft Store" 'Yellow'; & $row $name 'Khong tim thay tren Microsoft Store' 'bad'; continue }
        Log "  Cai $name..." 'White'
        $ok = $false
        if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
            $out = (& winget.exe install --id $id --exact --source msstore --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-String).Trim()
            $ok = ($LASTEXITCODE -eq 0)
            try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
        }
        if ($ok) { Log '     => Da cai' 'Green'; & $row $name 'Da cai' 'ok' }
        else {
            Log '     => Khong cai tu dong duoc, mo Microsoft Store de ban bam Get / Install.' 'Yellow'; Log '        Giai thich: winget loi, thuong do Microsoft Store chua cap nhat hoac chua dang nhap. Bam Get / Install trong cua so Store vua mo.' 'Cyan'
            try { Start-Process explorer.exe -ArgumentList "ms-windows-store://pdp/?ProductId=$id" } catch {}
            & $row $name 'Chua cai duoc tu dong, da mo Microsoft Store' 'bad'
        }
    }
}

function Invoke-Extra([bool]$Wireless, [bool]$Audio, [bool]$Deep) {
    # Tra ve HTML bao cao cho phan Wi-Fi, Bluetooth va audio
    if ($Wireless) {
        Log 'Cap nhat Wi-Fi va Bluetooth moi nhat tu Microsoft Update Catalog' 'Cyan'
        $w = @(Get-WirelessDevice)
        if ($w.Count) { '<h2>Wi-Fi va Bluetooth</h2>' + (Get-ReportTable (@(Update-DeviceList $w) -join '') 'Phien ban') } else { Log '  May khong co Wi-Fi hay Bluetooth.' }
        if (-not (Wait-Internet)) { Log '  Mat mang, bo qua cac buoc sau.' 'Yellow'; return }
    }
    if ($Audio) {
        Log 'Driver va phan mem quan ly audio' 'Cyan'
        $own = ($ChinhHang -or $CheDo -eq 'audioapp')      # cong cu cua hang goi: chi cai phan mem, khong thay driver audio
        if ($Deep -and -not $own -and -not (Test-OemAudio)) {
            # Goi mo rong am thanh cua hang (MaxxAudio, Dolby...) chi Windows Update moi chon dung theo tung may
            Log '  Tim driver am thanh rieng cua hang qua Windows Update (co the mat vai phut)...'
            Invoke-WindowsUpdateDriver -Audio
            & pnputil.exe /scan-devices | Out-Null
            Start-Sleep -Seconds 3
            if (@(Get-MissingDevice | Where-Object { $_.Id -like 'SWC\*' }).Count) { Invoke-WindowsUpdateDriver }
        }
        $b = @(); if (-not $own) { $b = @(Get-InboxAudio) }
        elseif (@(Get-InboxAudio).Count) { Log '  Am thanh dang dung driver co san cua Windows. Hay tai driver audio tu trang ho tro cua hang.' 'Yellow' }
        if ($b.Count) { Log '  Am thanh dang dung driver co san cua Windows, lay driver cua hang chip.'; '<h2>Driver audio</h2>' + (Get-ReportTable (@(Update-DeviceList $b) -join '') 'Phien ban') }
        $n = @(Get-MissingDevice).Count
        if ($b.Count -and $n) { Install-Round $CatalogRound | Out-Null }   # thanh phan am thanh moi hien ra
        $r = @(Install-AudioApp) -join ''
        if ($r) { '<h2>Phan mem audio</h2>' + (Get-ReportTable $r 'Nguon') }
    }
}

function Invoke-ExtraOnly($Cs, $Bios, [bool]$Wireless, [bool]$Audio) {
    if (-not (Test-Internet)) { Log 'KHONG CO INTERNET (hoac trang Catalog bi chan). Hay ket noi mang roi chay lai.' 'Red'; return }
    $body = @(Invoke-Extra $Wireless $Audio (-not $Wireless)) -join ''
    if (-not $body) { $body = '<p>Khong co gi can cai them.</p>' }
    Save-Report $body $Cs $Bios
    Write-Host ''
    Log 'XONG.' 'Green'
    if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de dung driver moi.' 'Yellow' }
    Log "Bao cao: $Report"
    Start-Process $Report
}

# ---------- Nguon chinh hang ----------
function Get-OemInfo([string]$Maker) {
    $t = @(
        @('Dell|Alienware',   'Dell',     'https://www.dell.com/support/home/',              'Dell.CommandUpdate'),
        @('\bHP\b|Hewlett',       'HP',       'https://support.hp.com/drivers',                  'HP.ImageAssistant'),
        @('Lenovo',           'Lenovo',   'https://pcsupport.lenovo.com/',                   'Lenovo.SystemUpdate'),
        @('ASUS',             'ASUS',     'https://www.asus.com/support/download-center/',   ''),
        @('Acer|Gateway',     'Acer',     'https://www.acer.com/support',                    ''),
        @('Micro-Star|MSI',   'MSI',      'https://www.msi.com/support/download',            ''),
        @('Gigabyte|AORUS',   'Gigabyte', 'https://www.gigabyte.com/Support',                ''),
        @('ASRock',           'ASRock',   'https://www.asrock.com/support/index.asp',        '')
    )
    foreach ($r in $t) { if ($Maker -match $r[0]) { return [pscustomobject]@{ Name = $r[1]; Url = $r[2]; Winget = $r[3] } } }
    return $null
}

function Get-ChipVendor($Dev) {
    $s = (@($Dev.Id) + @($Dev.Ids)) -join ' '
    $t = @(
        @('VEN_8086|VID_8087|VID_8086|ACPI\\(VEN_)?INT', 'Intel',   'https://www.intel.com/content/www/us/en/support/detect.html'),
        @('VEN_10DE',                    'NVIDIA',   'https://www.nvidia.com/en-us/drivers/'),
        @('VEN_1002|VEN_1022|ACPI\\(VEN_)?AMD', 'AMD', 'https://www.amd.com/en/support/download/drivers.html'),
        @('VEN_10EC|VID_0BDA',           'Realtek',  'https://www.realtek.com/Download/Index'),
        @('VID_03F0|VID_04E8',           'HP / Samsung (may in)', 'https://support.hp.com/drivers'),
        @('VID_04A9',                    'Canon',    'https://asia.canon/'),
        @('VID_04B8',                    'Epson',    'https://epson.com/support'),
        @('VID_04F9',                    'Brother',  'https://support.brother.com/')
    )
    foreach ($r in $t) { if ($s -match $r[0]) { return [pscustomobject]@{ Name = $r[1]; Url = $r[2] } } }
    return $null
}

function Install-OfficialTool($Missing, $Oem) {
    $tools = @()
    if ($Oem -and $Oem.Winget) { $tools += $Oem.Winget }
    if (@($Missing | Where-Object { $v = Get-ChipVendor $_; $v -and $v.Name -eq 'Intel' }).Count) { $tools += 'Intel.IntelDriverAndSupportAssistant' }
    if ($tools.Count -eq 0) { return }
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { Log '  May khong co winget, dung lien ket trong bao cao.'; return }
    foreach ($id in $tools) {
        Write-Host "  Cai cong cu chinh hang $id ? [C = Co, K = Khong, tu chon K sau 30 giay] " -ForegroundColor Cyan -NoNewline
        & choice.exe /C CK /N /T 30 /D K
        if ($LASTEXITCODE -ne 1) { continue }
        & winget.exe install -e --id $id --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -eq 0) { Log "  Da cai $id. Mo tu menu Start de quet driver." 'Green' } else { Log "  Khong cai duoc $id (ma $LASTEXITCODE)" 'Yellow'; Log '  Giai thich: winget loi hoac mat mang. Tai cong cu tu trang ho tro cua hang, link trong bao cao.' 'Cyan' }
    }
}

# ---------- Bao cao ----------
function Write-Report($Before, $After, $Cs, $Bios, $Oem, [string]$Updated, [string]$Extra) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $left = @{}; foreach ($d in $After) { $left[$d.Id] = $d }
    $rows = ''
    $all = @($Before) + @($After | Where-Object { $a = $_; -not @($Before | Where-Object { $_.Id -eq $a.Id }).Count })
    foreach ($d in $all) {
        if ($left.ContainsKey($d.Id)) {
            $links = @()
            $v = Get-ChipVendor $d
            if ($v) { $links += "<a href='$($v.Url)'>$(& $e $v.Name)</a>" }
            if ($Oem) { $links += "<a href='$($Oem.Url)'>Ho tro $($Oem.Name)</a>" }
            $q = @(Get-SearchId $d) | Where-Object { $_ -notlike '[*]*' } | Select-Object -Last 1
            if ($q -and -not $d.Hang) { $links += "<a href='$Catalog/Search.aspx?q=$([uri]::EscapeDataString($q))'>Catalog</a>" }
            $st = "<td class='bad'>Con thieu (ma $($left[$d.Id].Code): $(& $e (Get-CodeWhy $left[$d.Id].Code)))</td><td>$($links -join '<br>')</td>"
        } else {
            $src = $script:Source[$d.Id]; if (-not $src) { $src = 'Windows Update / tu nhan' }
            $st = "<td class='ok'>Da co driver</td><td>$(& $e $src)</td>"
        }
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td>$st</tr>`n"
    }
    if (-not $rows) { $rows = "<tr><td colspan='3'>Khong phat hien thiet bi nao thieu driver.</td></tr>" }
    $body = Get-ReportTable $rows 'Nguon'
    if ($Updated) { $body += '<h2>Cap nhat driver dang co</h2>' + (Get-ReportTable $Updated 'Phien ban') }
    Save-Report ($body + $Extra) $Cs $Bios
}

# ---------- Giai thich loi ----------
function Get-CodeWhy($Code) {
    # Y nghia ma loi trong Device Manager
    switch ([int]$Code) {
        0  { return 'dang dung driver man hinh co ban cua Windows, chua co driver cua hang' }
        1  { return 'thiet bi chua duoc cau hinh dung, driver thieu hoac hong' }
        10 { return 'thiet bi khong khoi dong duoc, thuong do sai driver; cung co the do phan cung' }
        18 { return 'can cai lai driver' }
        28 { return 'chua cai driver' }
        31 { return 'Windows khong nap duoc driver, can cai driver khac' }
        37 { return 'driver khoi dong bi loi, can cai lai' }
        39 { return 'file driver hong hoac thieu, can cai lai' }
        52 { return 'Windows khong xac minh duoc chu ky so cua driver' }
    }
    return ''
}

function Get-Why([string]$Text) {
    # Ket qua cai -> nguyen nhan va cach xu ly; rong neu khong phai loi
    switch -Regex ($Text) {
        '^Khong tai duoc'        { return 'Mang yeu, bi ngat giua chung, hoac may chu cua hang chan. Kiem tra mang roi chay lai, hoac tai theo link trong bao cao.' }
        '^Ma bam'                { return 'File tai ve bi thieu hoac khong dung ban goc. Chay lai de tai lai.' }
        '^Chu ky|^Khong co chu ky' { return 'File khong co chu ky hop le cua hang, co the tai chua het. Kiem tra ngay gio cua may, roi chay lai.' }
        '^Khong giai nen'        { return 'File tai bi loi, het dung luong o dia, hoac phan mem diet virus chan. Kiem tra roi chay lai.' }
        '^Cai qua lau'           { return 'Bo cai co the dang cho mot cua so an. Khoi dong lai may roi chay lai lenh.' }
        '\(ma 1\)'               { return 'Bo cai cua hang gap loi. Khoi dong lai may roi thu lai. Van loi thi tai goi ve, mo file de xem thong bao chi tiet.' }
        '\(ma 3\)'               { return 'May dang co ban bang hoac moi hon goi nay. Khong can cai lai, tru khi muon dung dung ban cua hang.' }
        '\(ma 4\)'               { return 'Goi nay can mot goi khac cai truoc (thuong la Chipset hoac driver chinh). Cai xong cac goi kia, khoi dong lai roi cai lai goi nay.' }
        '\(ma 5\)'               { return 'Goi khong danh cho may nay hoac ban Windows nay, hoac may khong co linh kien do. Bo qua duoc neu thiet bi da chay.' }
        'ma 1602\b'              { return 'Viec cai bi huy giua chung.' }
        'ma 1603\b'              { return 'Bo cai gap loi nang. Khoi dong lai may roi thu lai.' }
        'ma 1618\b'              { return 'Dang co phan mem khac cai dat. Cho cai xong roi chay lai.' }
        'ma 1638\b'              { return 'May da co phien ban khac cua phan mem nay.' }
        'ma -?\d+'               { return 'Bo cai cua hang bao loi rieng. Khoi dong lai roi thu lai; van loi thi tai goi ve, mo file de xem thong bao.' }
        '^(Cai khong thanh cong|Loi:)' { return 'Bo cai cua hang gap loi. Khoi dong lai may roi thu lai; van loi thi tai goi tu trang ho tro cua hang.' }
        '^Mat mang'              { return 'Cam lai mang roi chay lai.' }
        '^Khong co driver khop'  { return 'Goi khong chua ma phan cung cua thiet bi dang can, hoac driver dang dung da moi hon.' }
        '^Goi khong co lenh'     { return 'Hang khong ho tro cai tu dong goi nay. Tai ve va mo file de cai tay.' }
        '^Da mo Microsoft Store' { return 'winget khong cai duoc. Bam Get / Install trong cua so Store vua mo.' }
    }
    return ''
}

function Get-ReportTable([string]$Rows, [string]$LastHead) {
    return "<table><tr><th>Thiet bi</th><th>Ket qua</th><th>$LastHead</th></tr>`n$Rows</table>"
}

function Save-Report([string]$Body, $Cs, $Bios) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Bao cao driver</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:960px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Bao cao driver</h1><p>May tinh Tuan Duong - $(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>
<p>May: $(& $e "$($Cs.Manufacturer) $($Cs.Model)")<br>So se-ri: $(& $e $Bios.SerialNumber)<br>Windows build: $Build</p>
$Body</body></html>
"@
    [IO.File]::WriteAllText($Report, $html, [Text.Encoding]::UTF8)
}

function Test-Internet {
    try { [void](Invoke-WebRequest -Uri "$Catalog/Home.aspx" -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop); return $true } catch { return $false }
}

function New-RestorePoint {
    if (-not $TaoDiemKhoiPhuc) { return }
    Log 'Tao diem khoi phuc he thong...'
    try { Checkpoint-Computer -Description 'Truoc khi cai driver' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Log '  Xong.' }
    catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow'; Log '  Giai thich: Thuong do System Protection dang tat. Khong anh huong viec cai driver.' 'Cyan' }
}

function Install-Round([scriptblock]$Action) {
    # Cai chipset/bus co the lam lo ra thiet bi moi nen lap toi da 3 vong
    $seen = @{}
    for ($round = 1; $round -le 3; $round++) {
        $todo = @(Get-MissingDevice | Where-Object { -not $seen.ContainsKey($_.Id) -and -not $_.Hang })
        if ($todo.Count -eq 0) { return }
        foreach ($d in $todo) { $seen[$d.Id] = 1 }
        & $Action $todo
        & pnputil.exe /scan-devices | Out-Null
        Start-Sleep -Seconds 3
    }
}

$CatalogRound = {
    param($todo)
    Start-SearchAhead $todo
    $dau = @(foreach ($d in $todo) {
        foreach ($id in @(Get-SearchId $d)) {
            $c = @(Select-Candidate @(Search-Catalog $id))
            if ($c.Count) { [pscustomobject]@{ Dev = $d; Guid = $c[0].Guid; Goi = $c[0] }; break }
        }
    })
    Start-DownloadAhead @($dau | ForEach-Object { $_.Goi })
    $con = @{}; foreach ($d in $todo) { $con[$d.Id] = 1 }
    if ($dau.Count -gt 1) {
        foreach ($x in $dau) { $con.Remove($x.Dev.Id) }
        foreach ($d in @(Install-Together $dau)) { $con[$d.Id] = 1 }
        if ($con.Count -and -not (Test-Internet)) { [void](Wait-Internet) }     # vua cai card mang
    }
    foreach ($d in $todo) { if ($con.ContainsKey($d.Id)) { Install-FromCatalog $d } }
}

# ================= CHAY =================
function Get-AudioMaker($Cs, $Bb) {
    # Hang co nguon driver audio rieng: lay o do truoc, roi moi cai ung dung Store
    foreach ($s in "$($Cs.Manufacturer)", "$($Bb.Manufacturer)") {
        if ($s -match 'Dell|Alienware') { return 'dell' }
        if ($s -match 'Lenovo|ASUS') { return 'hang' }
        if ($s -match '^\s*HP\b|Hewlett|Acer|Micro-?Star|\bMSI\b|Gigabyte') { return '' }
    }
    return ''
}

function Main {
    Write-Host ''
    Log '=== TU DONG CAI DRIVER CON THIEU - May tinh Tuan Duong ===' 'Cyan'
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $cs = Get-CimInstance Win32_ComputerSystem; $bios = Get-CimInstance Win32_BIOS; $bb = Get-CimInstance Win32_BaseBoard
    $oem = Get-OemInfo "$($cs.Manufacturer) $($bb.Manufacturer)"
    Log "May: $($cs.Manufacturer) $($cs.Model) | Windows build $Build | $env:PROCESSOR_ARCHITECTURE"

    if ($CheDo -match '^(wifi|audio|audioapp|them)$') {
        if ($CheDo -eq 'audio') {
            $script:Next = Get-AudioMaker $cs $bb
            if ($script:Next) { return }
        }
        [void](New-Item -ItemType Directory -Path $Work -Force)
        try { Invoke-ExtraOnly $cs $bios ($CheDo -match '^(wifi|them)$') ($CheDo -ne 'wifi') } finally { Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue }
        return
    }

    if ($CheDo -eq 'tatca') { $script:AudioRieng = Get-AudioMaker $cs $bb }
    $before = @(Get-MissingDevice)
    Log "Phat hien $($before.Count) thiet bi thieu hoac loi driver:" 'White'
    foreach ($d in $before) { Log "  - $($d.Name)  $($d.Id)"; Log "      Ma loi $($d.Code): $(Get-CodeWhy $d.Code)" }

    $script:ChanTouchpad = -not (Test-RealTouchpad)
    $wrong = @()
    if ($ChinhHang) { $script:ChanTouchpad = $true } else { $wrong = @(Get-WrongSmbus) }     # bosung: cam moi goi touchpad cua Catalog, khong dung toi driver dang co
    foreach ($d in $wrong) { Log "  - NHAN NHAM: SMBus cua chipset dang dung driver touchpad '$($d.Name)'" 'Yellow' }

    $codec = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -match $MaAmThanh }).Count
    $mode = 1; if ($CheDo -eq 'tatca') { $mode = 2 }
    $all = ($mode -eq 2)

    [void](New-Item -ItemType Directory -Path $Work -Force)
    try {
        # Ban chay bang lenh irm khong co file .bat nen khong co thu muc di kem
        $local = $null
        if ($env:SELF) { $local = Join-Path (Split-Path -Parent $env:SELF) 'Drivers' }
        if ($local -and (Test-Path -LiteralPath $local)) {
            Log '[1/4] Thu muc Drivers canh file' 'Cyan'
            Install-Round { param($todo) foreach ($d in $todo) { Log "  [$($d.Name)]" 'White'; [void](Install-FromFolder $d $local 'Thu muc Drivers') } }
        } else { Log '[1/4] Khong co thu muc Drivers, bo qua.' 'Cyan' }

        $updated = ''; $extra = ''; $hide = $null
        $need = @(Get-MissingDevice).Count
        $net = Test-Internet
        if (-not $net -and $need -ne $before.Count) { $net = Wait-Internet }   # vua cai card mang, cho ket noi
        if (-not $net -and $need -eq 0) {
            Log 'Da du driver. Khong co mang nen chua kiem tra Wi-Fi, Bluetooth va audio.' 'Green'
        } elseif (-not $net) {
            Log 'KHONG CO INTERNET (hoac trang Catalog bi chan).' 'Red'
            Log 'Cam dien thoai bat chia se mang qua USB, hoac chep driver mang da giai nen vao thu muc "Drivers" canh file TuDongCapNhatDriver.bat, roi chay lai.' 'Yellow'
        } else {
            if (-not $ChinhHang -and $script:ChanTouchpad -and ($need -or $wrong.Count) -and (Test-ChipsetSmbus)) { $hide = Start-HideWrongUpdate }
            if ($wrong.Count) {
                Log 'Sua SMBus bi nhan nham thanh touchpad' 'Cyan'
                Repair-Smbus $wrong
                $need = @(Get-MissingDevice).Count
            }
            Log '[2/4] Microsoft Update Catalog' 'Cyan'
            if ($need) { Install-Round $CatalogRound }
            if ($ChinhHang) { Log '[3/4] Bo qua Windows Update, vi co the cai de driver audio va touchpad cua hang.' 'Cyan' }
            elseif (@(Get-MissingDevice | Where-Object { -not $_.Hang }).Count) {
                Log '[3/4] Windows Update cho phan con thieu (co the mat vai phut)' 'Cyan'
                Invoke-WindowsUpdateDriver
                & pnputil.exe /scan-devices | Out-Null
            } else { Log '[3/4] Khong con thiet bi thieu, bo qua Windows Update.' 'Cyan' }
            if ($all) {
                Log 'Cap nhat cac driver dang co tu Catalog' 'Cyan'
                $updated = @(Update-DeviceList @(Get-UpdatableDevice)) -join ''
                [void](Wait-Internet)
            }
            if ($CheDo -ne 'bosung') {
            $extra = @(Invoke-Extra (-not $all) (-not $script:AudioRieng) $all) -join ''   # tatca da gom Wi-Fi va Bluetooth
            $am = Get-AudioMaker $cs $bb
            if ($script:AudioRieng) { $script:Next = $script:AudioRieng }
            elseif ($CheDo -match '^(thieu|tatca|bosungwifi)$' -and $am -and -not $codec -and @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -match $MaAmThanh }).Count) {
                # Chip am thanh vua hien ra sau khi cai driver Intel: quay lai lay driver audio cua hang
                Log 'Chip am thanh vua hien ra, se lay driver audio cua hang.' 'Cyan'; $script:Next = $am
            } elseif ($am -and -not (Test-OemAudio)) { Log 'May nay co the co am thanh rieng cua hang (MaxxAudio, Dolby...). De cai, chay: irm https://tuanduongpc.com/i/audio | iex' 'Yellow' }
            }
        }

        Complete-HideWrongUpdate $hide
        $after = @(Get-MissingDevice)
        Log '[4/4] Nguon chinh hang cho phan con thieu' 'Cyan'
        if ($script:AudioRieng) { $con = @($after | Where-Object { -not $_.Hang }); if ($con.Count) { Install-OfficialTool $con $oem } else { Log '  Ngoai am thanh, khong con thiet bi nao thieu.' } }
        elseif ($ChinhHang) { foreach ($d in @($after | Where-Object { $_.Hang })) { Log "  $($d.Name): audio hoac touchpad, chi lay ban chinh hang. Khoi dong lai may roi quay lai menu, hoac tai tu trang ho tro cua hang." 'Yellow' } }
        elseif ($after.Count) { Install-OfficialTool $after $oem } else { Log '  Khong con thiet bi nao thieu.' }
        Write-Report @($before + @($wrong | Where-Object { $script:Source.ContainsKey($_.Id) -and @($before | ForEach-Object { $_.Id }) -notcontains $_.Id })) $after $cs $bios $oem $updated $extra

        Write-Host ''
        if ($after.Count) { Log "Con $($after.Count) thiet bi chua co driver, xem lien ket chinh hang trong bao cao." 'Yellow' }
        else { Log 'HOAN TAT: da du driver.' 'Green' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de driver hoat dong, sau do nen chay lai file mot lan.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
        if ($script:Next) { Write-Host ''; Log 'Buoc cuoi: driver va phan mem audio chinh hang.' 'Cyan' }
    } finally {
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Open-Window([string]$File, [string]$Title, [string]$Pre = '') {
    # Chay mot file .ps1 cua bo cong cu trong cua so rieng. Loi mang thi bao ro, khong tat cua so ngay
    $url = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/$File"
    $cmd = "`$env:TD_CHILD='1'; `$env:TD_MENU=`$null; $Pre`$Host.UI.RawUI.WindowTitle='$Title'; [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; " +
        "`$s=`$null; try { `$s = irm '$url' } catch { }; if (`$s) { `$s | iex } else { Write-Host 'Khong tai duoc cong cu. Kiem tra mang roi chon lai o menu chinh.' -ForegroundColor Yellow; [void](Read-Host 'Bam Enter de dong') }"
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`""
}

function Show-Menu {
    # Menu chinh: khong tu dong, luon o lai de chon tiep muc khac
    $Muc = @(
        @('update.ps1',    'Cau hinh Windows Update (chi cho driver va Store)', ''),
        @('hang.ps1',      'Cai driver chinh hang: may tinh (Dell, HP, Lenovo, ASUS...) hoac may in (Canon, HP, Epson...)', ''),
        @('driver.ps1',    'Cai va cap nhat driver tu dong: driver thieu, driver dang co, Wi-Fi, Bluetooth, audio', "`$env:TD_MODE='tatca'; "),
        @('wifi.ps1',      'Chi cap nhat Wi-Fi va Bluetooth, hoac tao goi driver Wi-Fi vao USB', ''),
        @('tinhchinh.ps1', 'Tinh chinh Windows 10 / 11 sau khi cai', ''),
        @('tool.ps1',      'Cai phan mem (Zalo, Chrome, Zoom, WinRAR, ONLYOFFICE...)', ''),
        @('mayin.ps1',     'Sua loi may in (cai driver may in: muc 2)', ''),
        @('lan.ps1',       'Sua loi chia se thu muc qua mang LAN (0x80070035, 0x800704f8, khong co quyen truy cap)', ''),
        @('bitlocker.ps1', 'Tat BitLocker / ma hoa tat ca o dia (ke ca khi dang ma hoa do)', ''),
        @('test.ps1',      'Kiem tra suc khoe may: o cung, pin, VGA, nhat ky loi, file dump (xuat bao cao)', '')
    )
    $tin = ''
    while ($true) {
        Clear-Host
        Write-Host ''
        Write-Host '=== BO CONG CU MAY TINH TUAN DUONG ===' -ForegroundColor Cyan
        Write-Host ''
        for ($i = 0; $i -lt $Muc.Count; $i++) { Write-Host "  $($i + 1) = $($Muc[$i][1])" }
        Write-Host '  0 = Thoat'
        Write-Host ''
        if ($tin) { Write-Host "  $tin" -ForegroundColor Green }
        $a = "$(Read-Host '  Go so roi Enter')".Trim()
        if ($a -eq '0') { return }
        if ($a -notmatch '^([1-9]|10)$') { $tin = ''; continue }
        $m = $Muc[[int]$a - 1]
        if ($a -eq '2') {
            Write-Host ''
            Write-Host '  Enter = driver may tinh      P = driver may in      0 = quay lai' -ForegroundColor Cyan
            $b = "$(Read-Host '  Chon')".Trim()
            if ($b -eq 'P') { $m = @('inan.ps1', 'Cai driver may in (Canon, HP, Epson, Pantum, Brother, Samsung)', '') } elseif ($b) { $tin = ''; continue }
        }
        if ($a -eq '4') {
            Write-Host ''
            Write-Host '  Enter = cap nhat may nay      G = tao goi driver Wi-Fi vao USB (cho may chua co mang)      0 = quay lai' -ForegroundColor Cyan
            $b = "$(Read-Host '  Chon')".Trim()
            if ($b -eq 'G') { $m = @('goiwifi.ps1', 'Tao goi driver Wi-Fi vao USB', '') } elseif ($b) { $tin = ''; continue }
        }
        try { Open-Window $m[0] $m[1] $m[2]; $tin = "Da mo muc $a trong cua so rieng. Co the chon tiep muc khac." }
        catch { $tin = "Khong mo duoc cua so moi: $($_.Exception.Message)" }
        if ($a -in '2', '3', '4' -and $m[0] -notmatch '^(inan|goiwifi)') { $tin += ' Nen doi xong moi cai driver muc khac.' }
    }
}

function Wait-End {
    # Tra ve noi dung lenh ban dau neu nguoi dung muon quay lai menu, rong neu tat cua so
    if ($env:TD_CHILD -and $env:TD_MENU -eq 'driver') { Write-Host ''; [void](Read-Host '  Xong. Bam Enter de dong cua so nay (menu chinh van mo)'); return '' }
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

if (-not $env:DRV_TEST -and -not $CheDo) {
    Show-Menu
    if ($Host.Name -eq 'ConsoleHost') { exit }
    return
}
if (-not $env:DRV_TEST) {
    try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
}
if (-not $env:DRV_TEST) {
    if ($script:Next) { $env:TD_ONLY = 'audio'; irm "$RawUrl/$($script:Next).ps1" | iex }
    else {
        $again = Wait-End
        if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
    }
}
}
# HienLe-END
