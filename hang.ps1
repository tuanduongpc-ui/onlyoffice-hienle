# Tu dong cai driver theo hang may: HP, Lenovo, ASUS, MSI, Gigabyte, Acer (Dell se chuyen sang dell.ps1)
# May tinh Tuan Duong
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://tuanduongpc.com/i/hang | iex
#
# HP      : HP Image Assistant, cong cu chinh thuc cua HP
# Lenovo  : catalog cua Lenovo System Update, doc bang module LSUClient 1.8.2 (giay phep MIT, kem trong lib/)
# ASUS    : du lieu ho tro chinh thuc cua ASUS, kiem tra ma bam SHA-256
# MSI, Gigabyte, Acer: website khong cho cong cu tu dong lay danh sach, nen file mo dung trang,
#           ban tai goi can dung, file tu giai nen va cai driver khop voi may.
# Khong tu cap nhat BIOS / firmware.

& {
$Raw     = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$is32on64 = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $isAdmin -or $is32on64) {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    if ($is32on64) { $ps = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" }
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $pre = ''; if ("$env:TD_ONLY" -eq 'audio') { $pre = "`$env:TD_ONLY='audio'; " }
    $cmd = $pre + "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$Raw/hang.ps1' | iex"
    try { Start-Process $ps -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd) -ErrorAction Stop }
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if ("$env:TD_MENU" -notmatch '^(dell|hang|driver|update)$') { $env:TD_MENU = 'hang' }     # noi quay lai khi bam M
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::DefaultConnectionLimit = 16     # mac dinh Windows chi cho 2 ket noi moi may chu

$Agent   = 'TuanDuong-Driver-Tool/1.0 (+https://tuanduongpc.com)'
$Build   = [Environment]::OSVersion.Version.Build
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
$Desktop = [Environment]::GetFolderPath('Desktop')
$LogFile = Join-Path $Desktop "Hang-NhatKy-$Stamp.txt"
$Report  = Join-Path $Desktop "Hang-BaoCao-$Stamp.html"
$Work    = Join-Path $env:SystemRoot ('Temp\hang_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$LsuHash = '1b111c9f531363fd61b0608ecb015450732f5c9c6a95c2391c193227f462d1e6'
$Catalog = 'irm https://tuanduongpc.com/i/driver | iex'
$script:NeedReboot = $false
$Only = "$env:TD_ONLY"; $env:TD_ONLY = $null          # 'audio' = chi xu ly am thanh
$script:Extra = ''; $script:Links = ''; $script:HpOs = 'Windows'
$AmThanhHang = 'Waves|MaxxAudio|Dolby|\bDTS\b|Nahimic|Bang ?& ?Olufsen|\bB&O\b|Harman|JBL|Sound ?Blaster|SmartAmp|Sonic Studio|Sonic Suite'
$MaAmThanh   = '^(HDAUDIO|INTELAUDIO)\\FUNC_01&VEN_(?!8086|10DE|1002|1AEC)|^(SNDW|SOUNDWIRE)\\'
$MaTouchpad  = '^(ACPI|HID)\\(VEN_)?(DLL0|DELL&DEV_0|DELL0|DLL&DEV_0|SYN|ALP|ETD|ELAN|CRQ|CIRQ|GXTP|GDIX|MSFT0001|ASUE|ASUP|FTCS|PIXA)|PNP0C50|PNP0F[01]|UP:000D_U:0005'
$MaTieng     = '^(HDAUDIO|INTELAUDIO|SNDW|SOUNDWIRE)\\|&CC_040[13]|&CC_0480|USB\\Class_01'
function Test-ChinhHang($Dev) {
    # Audio va touchpad bat buoc dung driver cua hang, khong lay tu Microsoft Catalog
    return ($Dev.Class -match '^(MEDIA|AudioProcessingObject|Mouse)$' -or @(@($Dev.Ids) + @($Dev.Id) | Where-Object { $_ -match $MaTieng -or $_ -match $MaTouchpad }).Count -gt 0)
}
function Test-OemAudio {
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)) {
        if ("$($x.DeviceClass)" -notmatch '^(MEDIA|SOFTWARECOMPONENT|AUDIOPROCESSINGOBJECT)$') { continue }
        if ("$($x.DeviceName) $($x.DriverProviderName) $($x.Manufacturer)" -match $AmThanhHang) { return $true }
    }
    return $false
}
$script:Done = New-Object System.Collections.ArrayList   # ket qua tung goi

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
function Add-Result([string]$Name, [string]$Version, [string]$Result) { [void]$script:Done.Add([pscustomobject]@{ Name = $Name; Version = $Version; Result = $Result }); $t = Get-Why $Result; if ($t) { Log "        Giai thich: $t" 'Cyan' } }

function Read-Choice([string]$Keys, [string]$Default) {
    # Tra ve so thu tu phim da bam; het 30 giay thi chon mac dinh
    & choice.exe /C $Keys /N /T 30 /D $Default /M "  Chon (tu chon $Default sau 30 giay): "
    return $LASTEXITCODE
}

function Save-Url([string]$Url, [string]$File) {
    for ($try = 1; $try -le 3; $try++) {
        try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent; $w.DownloadFile($Url, $File); return }
        catch { if ($try -eq 3) { throw }; Start-Sleep -Seconds (3 * $try) }
    }
}
function Test-Sha256([string]$File, [string]$Want) { return ($Want -match '^[0-9A-Fa-f]{64}$' -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Want) }
function Test-Signed([string]$File, [string]$Owner) {
    $s = Get-AuthenticodeSignature -LiteralPath $File
    return ("$($s.Status)" -eq 'Valid' -and $s.SignerCertificate -and $s.SignerCertificate.Subject -match $Owner)
}

# ---------- Thiet bi ----------
function Get-Device {
    $codes = 1, 10, 18, 28, 31, 37, 39, 52
    $drv = @{}
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop)) { if ($x.DeviceID) { $drv[$x.DeviceID] = $x } }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        $code = [int]$d.ConfigManagerErrorCode
        if ($code -eq 45 -or $code -eq 22) { continue }
        $ids = @(@($d.HardwareID) + @($d.CompatibleID) | Where-Object { $_ })
        if ($ids.Count -eq 0) { continue }
        $x = $drv["$($d.PNPDeviceID)"]
        $name = $d.Name; if (-not $name) { $name = 'Thiet bi khong xac dinh' }
        $date = [datetime]::MinValue; if ($x.DriverDate) { $date = ([datetime]$x.DriverDate).Date }
        [pscustomobject]@{
            Name = $name; Id = $d.PNPDeviceID; Code = $code; Class = "$($d.PNPClass)"; Ids = $ids; Version = "$($x.DriverVersion)"; Date = $date
            Inbox = ("$($x.DriverProviderName)" -eq 'Microsoft')
            Missing = (($codes -contains $code) -or ($d.Service -eq 'BasicDisplay' -and $d.PNPDeviceID -like 'PCI\*'))
        }
    }
}

function Get-MatchId($Ids) {
    # Bo ma qua chung chung (chi co lop thiet bi)
    @($Ids | Where-Object { ($_ -match '\\' -or $_ -match '^\*') -and $_ -notmatch '^(ROOT|SW|USBSTOR|STORAGE)\\' -and ($_ -notmatch '^(PCI|USB|HDAUDIO|INTELAUDIO)\\' -or $_ -match 'DEV_|PID_') })
}

function Get-Inf([string]$Path) {
    $txt = [IO.File]::ReadAllText($Path)
    if ($txt.IndexOf([char]0) -ge 0) { $txt = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($Path)) }
    $date = [datetime]::MinValue; $ver = ''
    $m = [regex]::Match($txt, '(?im)^\s*DriverVer\s*=\s*(\d{1,2})[/-](\d{1,2})[/-](\d{4})\s*(?:,\s*([\d.]+))?')
    if ($m.Success) { try { $date = New-Object datetime ([int]$m.Groups[3].Value), ([int]$m.Groups[1].Value), ([int]$m.Groups[2].Value) } catch {}; $ver = $m.Groups[4].Value }
    $arch = 'NTamd64'; if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $arch = 'NTarm64' } elseif ($env:PROCESSOR_ARCHITECTURE -eq 'x86') { $arch = 'NTx86' }
    [pscustomobject]@{ Path = $Path; Name = [IO.Path]::GetFileName($Path); Text = $txt; Date = $date; Version = $ver; Fit = ($txt -match $arch) }
}

function Test-InfFor($Inf, $Dev) {
    if (-not $Inf.Fit) { return $false }
    $ids = @(Get-MatchId $Dev.Ids)
    # Khong cho driver touchpad nhan SMBus cua chipset Intel / AMD
    if ($ids.Count -and $ids[0] -match '^PCI\\VEN_(8086|1022|1002)&' -and $Inf.Text -match 'Synaptics|\bAlps|AlpsAlpine|\bELAN\b|Elantech|UltraNav') { return $false }
    foreach ($id in $ids) { if ($Inf.Text -match ('(?i)(?<![\w\\*])' + [regex]::Escape($id) + '(?![\w&])')) { return $true } }
    return $false
}

function Install-FromDir([string]$Dir, $Devices, [bool]$Update) {
    # Cai moi INF khop voi thiet bi con thieu; neu Update thi ca thiet bi dang co driver cu hon. Tra ve so INF da cai.
    $infs = @(Get-ChildItem -LiteralPath $Dir -Recurse -Filter *.inf -ErrorAction SilentlyContinue | ForEach-Object { try { Get-Inf $_.FullName } catch {} })
    $used = @{}; $n = 0
    foreach ($d in $Devices) {
        if (-not $d.Missing -and -not $Update) { continue }
        if (-not $d.Missing -and $d.Class -match '^(Firmware|HDC|SCSIAdapter|DiskDrive|Volume)$') { continue }
        foreach ($i in $infs) {
            if ($used.ContainsKey($i.Name + $i.Version) -or -not (Test-InfFor $i $d)) { continue }
            if (-not $d.Missing -and $i.Date -le $d.Date) { continue }
            $used[$i.Name + $i.Version] = 1
            Log "     Cai $($i.Name) $($i.Version) cho $($d.Name)"
            $out = (& pnputil.exe /add-driver $i.Path /install | Out-String).Trim(); $rc = $LASTEXITCODE
            try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
            if ($rc -eq 3010) { $script:NeedReboot = $true }
            if ($rc -eq 0 -or $rc -eq 3010 -or $rc -eq 259) { $n++ }
        }
    }
    return $n
}

function New-RestorePoint {
    Log 'Tao diem khoi phuc he thong...'
    try { Checkpoint-Computer -Description 'Truoc khi cai driver hang' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Log '  Xong.' }
    catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow'; Log '  Giai thich: Thuong do System Protection dang tat. Khong anh huong viec cai driver.' 'Cyan' }
}

function Show-Picker($List, [string]$Title, [string]$WebUrl) {
    # Bang chon goi. Tra ve Items = cac goi da tich (rong neu dong bang); loi thi tra ve $null de dung menu chu.
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        [Windows.Forms.Application]::EnableVisualStyles()
        $f = New-Object Windows.Forms.Form
        $f.Text = $Title; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
        $f.Font = New-Object Drawing.Font('Segoe UI', 10)
        $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $f.Size = New-Object Drawing.Size([math]::Min(1100, $area.Width - 20), [math]::Min(760, $area.Height - 20))

        $lv = New-Object Windows.Forms.ListView
        $lv.Dock = 'Fill'; $lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true; $lv.ShowGroups = $true; $lv.HideSelection = $false
        $w = $f.ClientSize.Width - 30
        foreach ($c in @(@('Goi', 0.42), @('Phien ban', 0.14), @('Ngay', 0.09), @('MB', 0.06), @('Tinh trang', 0.28))) { [void]$lv.Columns.Add($c[0], [int]($w * $c[1])) }
        $groups = @{}
        foreach ($p in $List) {
            if (-not $groups.ContainsKey($p.Group)) { $g = New-Object Windows.Forms.ListViewGroup($p.Group, $p.Group); [void]$lv.Groups.Add($g); $groups[$p.Group] = $g }
            $i = New-Object Windows.Forms.ListViewItem($p.Name)
            $d = ''; if ($p.Date -gt [datetime]::MinValue) { $d = $p.Date.ToString('dd/MM/yyyy') }
            foreach ($t in $p.Version, $d, $(if ($p.Size) { [math]::Max(1, [math]::Round($p.Size / 1MB)) } else { '?' }), $p.Note) { [void]$i.SubItems.Add("$t") }
            $i.Group = $groups[$p.Group]; $i.Tag = $p; $i.Checked = $p.Tick
            if ($p.Tick) { $i.ForeColor = [Drawing.Color]::Firebrick } elseif ($p.Note -eq 'Chi tai thu cong') { $i.ForeColor = [Drawing.Color]::Gray }
            [void]$lv.Items.Add($i)
        }

        $top = New-Object Windows.Forms.Label
        $top.Dock = 'Top'; $top.Height = 34; $top.TextAlign = 'MiddleLeft'; $top.Padding = New-Object Windows.Forms.Padding(8, 0, 0, 0)
        $top.Text = 'Tich goi can cai roi bam Cai dat. Goi mau do la goi nen cai, da tich san.'

        $bar = New-Object Windows.Forms.FlowLayoutPanel
        $bar.Dock = 'Bottom'; $bar.Height = 54; $bar.FlowDirection = 'RightToLeft'; $bar.Padding = New-Object Windows.Forms.Padding(6)
        $mk = { param($text, $width) $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.Width = $width; $b.Height = 36; $b }
        $ok = & $mk 'Cai dat' 130; $ok.DialogResult = 'OK'
        $no = & $mk 'Khong cai, xem bao cao' 190; $no.DialogResult = 'Cancel'
        $rec = & $mk 'Tich goi nen cai' 150
        $none = & $mk 'Bo tich het' 120
        $rec.Add_Click({ foreach ($i in $lv.Items) { $i.Checked = $i.Tag.Tick } })
        $none.Add_Click({ foreach ($i in $lv.Items) { $i.Checked = $false } })
        $web = & $mk 'Mo trang HP' 120
        $web.Add_Click({ Start-Process $WebUrl })
        $bar.Controls.AddRange([Windows.Forms.Control[]]@($ok, $no, $rec, $none, $web))

        $f.Controls.Add($lv); $f.Controls.Add($top); $f.Controls.Add($bar)
        $f.AcceptButton = $ok; $f.CancelButton = $no
        $f.Add_Shown({ $f.Activate() })
        $ans = $f.ShowDialog()
        $sel = @(); if ("$ans" -eq 'OK') { $sel = @(foreach ($i in $lv.Items) { if ($i.Checked -and $i.Tag.Note -ne 'Chi tai thu cong') { $i.Tag } }) }
        $f.Dispose()
        return [pscustomobject]@{ Items = $sel; Go = ("$ans" -eq 'OK') }
    } catch { Log "Khong mo duoc bang chon: $($_.Exception.Message)" 'Yellow'; return $null }
}

function Confirm-Bios($P) {
    # Cap nhat BIOS loi co the lam may khong khoi dong: chi cho cai khi cam sac, BitLocker tat va nguoi dung xac nhan. Tra ve ly do neu khong cai.
    if ("$([Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)" -eq 'Offline') { return 'Chua cam sac, khong cap nhat BIOS' }
    try { $v = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -Filter "DriveLetter='$env:SystemDrive'" -ErrorAction Stop; if ($v.ProtectionStatus -eq 1) { return 'BitLocker dang bat, hay tam dung BitLocker roi cap nhat BIOS' } } catch {}
    $own = New-Object Windows.Forms.Form; $own.TopMost = $true      # de hop thoai nam tren cua so PowerShell
    $m = "Cap nhat BIOS $($P.Version)?`n`nPhai cam sac, khong tat may trong luc cap nhat. BIOS se duoc nap khi khoi dong lai."
    if ("$([Windows.Forms.MessageBox]::Show($own, $m, 'Cap nhat BIOS', 'YesNo', 'Warning', 'Button2'))" -ne 'Yes') { return 'Khong cap nhat BIOS theo lua chon' }
    return ''
}

function Get-LinkTable($All, $Result) {
    # Link tai truc tiep, chia theo nhom
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $all = @($All)
    $html = "<h2 id='tai'>Link tai tu HP: $($all.Count) goi moi nhat cua dong may nay</h2><p>Bam ten goi de tai thang tu ftp.hp.com, tai xong mo file .exe de cai.</p>`n"
    $groups = @($all | Group-Object Group | Sort-Object Name)
    $html += '<p>' + (@(for ($i = 0; $i -lt $groups.Count; $i++) { "<a href='#n$i'>$(& $e $groups[$i].Name)</a> ($($groups[$i].Count))" }) -join ' &middot; ') + "</p>`n"
    for ($i = 0; $i -lt $groups.Count; $i++) {
        $html += "<h3 id='n$i'>$(& $e $groups[$i].Name)</h3><table><tr><th>Goi</th><th>Phien ban</th><th>Ngay</th><th>Dung luong</th><th>Windows</th><th>Tinh trang</th></tr>`n"
        foreach ($p in @($groups[$i].Group | Sort-Object Name)) {
            $st = $p.Note; if ($Result[$p.Id]) { $st = $Result[$p.Id] }
            $cls = ''; if ($st -like 'Da cai*') { $cls = 'ok' } elseif ($Result[$p.Id] -or $p.Tick) { $cls = 'bad' }
            $d = ''; if ($p.Date -gt [datetime]::MinValue) { $d = $p.Date.ToString('dd/MM/yyyy') }
            $size = "$([math]::Round($p.Size / 1MB)) MB"; if ($p.Size -lt 1MB) { $size = '< 1 MB' }; if (-not $p.Size) { $size = '' }
            $more = ''; if ($p.Info) { $more = " - <a href='$(& $e $p.Info)'>ghi chu cua HP</a>" }
            $html += "<tr><td><a href='$(& $e $p.Url)'>$(& $e $p.Name)</a><br><small>$(& $e $p.Kind)$more</small></td><td>$(& $e $p.Version)</td><td>$d</td><td>$size</td><td>$(& $e $p.Os)</td><td class='$cls'>$(& $e $st)</td></tr>`n"
        }
        $html += "</table>`n"
    }
    return $html
}

# ---------- HP: bang chon goi ----------
# Catalog cua HP Image Assistant: ref/platformList.cab (cac dong may) va ref/<ma>/<ma>_64_<windows>.<ban>.cab (cac goi SoftPaq).
# Moi goi co file .cva ghi ma phan cung va lenh cai im lang.
$HpRef = 'https://hpia.hpcloud.hp.com/ref'
$HpFtp = 'https://ftp.hp.com/pub/softpaq'
$HpKy  = 'O="?(HP Inc|Hewlett)'

function Read-HpCab([string]$Url) {
    $cab = Join-Path $Work ([guid]::NewGuid().ToString('N') + '.cab'); $dir = "$cab.d"
    Save-Url $Url $cab
    if (-not (Test-Signed $cab $HpKy)) { throw 'Catalog tai ve khong co chu ky hop le cua HP.' }
    [void](New-Item -ItemType Directory -Path $dir -Force)
    & expand.exe $cab '-F:*' $dir | Out-Null
    $x = New-Object System.Xml.XmlDocument; $x.XmlResolver = $null
    $x.Load(@(Get-ChildItem -LiteralPath $dir -Recurse -File)[0].FullName)
    return ,$x
}
function Get-Kid($Node, [string]$Name) { $n = $Node.SelectSingleNode("*[local-name()='$Name']"); if ($n) { return $n.InnerText.Trim() }; return '' }

function Get-HpCatalog([string]$Board) {
    # Tra ve $null neu HP khong co catalog cho dong may (thuong la may pho thong)
    $id = $Board.ToLowerInvariant()
    $list = Read-HpCab "$HpRef/platformList.cab"
    $plat = @($list.SelectNodes("//*[local-name()='Platform']") | Where-Object { (Get-Kid $_ 'SystemID') -eq $id })
    if ($plat.Count -eq 0) { return $null }
    $is11 = ($Build -ge 22000)
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $mine = "$($cv.DisplayVersion)"; if (-not $mine) { $mine = "$($cv.ReleaseId)" }
    $rank = { param($v) if ($v -match '^(\d\d)H(\d)') { [int]$matches[1] * 100 + 6 * [int]$matches[2] } elseif ($v -match '^\d{4}$') { [int]$v } else { 0 } }
    $me = & $rank $mine
    # Dung ban Windows truoc, roi ban gan nhat ma HP ho tro
    $os = @(foreach ($p in $plat) { foreach ($o in $p.SelectNodes("*[local-name()='OS']")) {
        $rel = Get-Kid $o 'OSReleaseIdFilename'; if ($rel -notmatch '^\w{4}$') { continue }
        [pscustomobject]@{ Rel = $rel.ToLowerInvariant(); Eleven = ((Get-Kid $o 'IsWindows11') -eq 'true'); Far = [math]::Abs((& $rank $rel) - $me) }
    } })
    $os = @($os | Sort-Object @{ E = { [int]($_.Eleven -ne $is11) } }, Far)
    $tried = @{}
    foreach ($o in $os) {
        $n = '10.0'; if ($o.Eleven) { $n = '11.0' }
        $u = "$HpRef/$id/${id}_64_$n.$($o.Rel).cab"
        if ($tried.ContainsKey($u)) { continue }; $tried[$u] = 1
        try { $x = Read-HpCab $u } catch { if ("$($_.Exception.Message)" -match '404') { continue }; throw }
        $script:HpOs = "Windows $(if ($o.Eleven) { '11' } else { '10' })"
        Log "Catalog HP cho $($script:HpOs) $($o.Rel.ToUpperInvariant())"
        if ($o.Eleven -ne $is11) { Log 'HP khong ho tro dong may nay cho Windows dang dung, danh sach la cua ban Windows khac.' 'Yellow' }
        return ,$x
    }
    return $null
}

function Get-HpGroup([string]$Category) {
    if ($Category -match '^BIOS') { return 'BIOS' }
    if ($Category -match 'Audio') { return 'Audio' }
    if ($Category -match 'Chipset|Enabling') { return 'Chipset' }
    if ($Category -match 'Keyboard|Mouse|Input') { return 'Mouse, Keyboard & Input Devices' }
    if ($Category -match 'Network|Modem|Communications') { return 'Network, Ethernet & Wireless' }
    if ($Category -match 'Graphics|Video|Display') { return 'Video' }
    return ''
}

function Get-HpList($Catalog) {
    $all = @(foreach ($u in $Catalog.SelectNodes("//*[local-name()='Solutions']/*[local-name()='UpdateInfo']")) {
        $id = (Get-Kid $u 'Id').ToLowerInvariant(); $cat = Get-Kid $u 'Category'
        if ($id -notmatch '^sp\d+$' -or $cat -notmatch '^(Driver|BIOS|Firmware)') { continue }
        $url = (Get-Kid $u 'Url') -replace '^https?://', ''
        if ($url -notmatch '^ftp\.(ext\.)?hp\.com/pub/softpaq/(sp[\d-]+/sp\d+)\.exe$') { continue }
        $base = "$HpFtp/$($matches[2])"
        $type = 'DRVR'; $kind = 'Driver'; if ($cat -match '^BIOS') { $type = 'BIOS'; $kind = 'BIOS' } elseif ($cat -match '^Firmware') { $type = 'FRMW'; $kind = 'Firmware' }
        $date = [datetime]::MinValue; [void][datetime]::TryParse((Get-Kid $u 'DateReleased'), [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$date)
        $size = 0L; [void][long]::TryParse((Get-Kid $u 'Size'), [ref]$size)
        [pscustomobject]@{ Type = $type; Kind = "$kind $id"; Group = (Get-HpGroup $cat); Category = $cat; Name = (Get-Kid $u 'Name'); Id = $id; Version = (Get-Kid $u 'Version'); Date = $date; Size = $size
            Sha256 = (Get-Kid $u 'SHA256'); Os = $script:HpOs; Url = "$base.exe"; Cva = "$base.cva"; Info = "$base.html"; Note = ''; Tick = $false; Keys = @(); Silent = ''; File = '' }
    })
    $seen = @{}
    $all | Sort-Object Date -Descending | Where-Object { $k = $_.Category + '|' + $_.Name; -not $seen.ContainsKey($k) -and ($seen[$k] = 1) }
}

function Save-Many($Jobs) {
    # Tai song song: moi viec co Url, File. Tra ve danh sach File tai duoc.
    $pool = [runspacefactory]::CreateRunspacePool(1, 8); $pool.Open()
    try {
        $run = @(foreach ($j in $Jobs) {
            $ps = [powershell]::Create(); $ps.RunspacePool = $pool
            [void]$ps.AddScript({
                param($Url, $File, $Agent)
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
                for ($i = 0; $i -lt 3; $i++) {
                    try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent; $w.DownloadFile($Url, $File); return 'OK' }
                    catch { $e = $_.Exception.Message; if ($e -match '404') { return $e }; Start-Sleep -Seconds 2 }
                }
                return $e
            }.ToString()).AddArgument($j.Url).AddArgument($j.File).AddArgument($Agent)
            [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Job = $j }
        })
        $n = 0
        foreach ($x in $run) {
            $r = ''; try { $r = "$(@($x.PS.EndInvoke($x.Handle))[0])" } catch { $r = $_.Exception.Message }
            $x.PS.Dispose(); $n++
            if ($x.Job.Name) { if ($r -eq 'OK') { Log "  [$n/$($run.Count)] Da tai $($x.Job.Name)" } else { Log "  [$n/$($run.Count)] Tai loi $($x.Job.Name): $r" 'Yellow' } }
            if ($r -eq 'OK') { $x.Job.File }
        }
    } finally { $pool.Close() }
}

function Read-HpCva($List) {
    # Lay ma phan cung va lenh cai im lang tu file .cva cua tung goi
    $dir = Join-Path $Work 'cva'; [void](New-Item -ItemType Directory -Path $dir -Force)
    [void]@(Save-Many @($List | ForEach-Object { [pscustomobject]@{ Url = $_.Cva; File = (Join-Path $dir "$($_.Id).cva"); Name = '' } }))
    $miss = 0
    foreach ($p in $List) {
        $f = Join-Path $dir "$($p.Id).cva"
        if (-not (Test-Path -LiteralPath $f)) { $miss++; continue }
        $sec = ''; $keys = @{}
        foreach ($l in [IO.File]::ReadAllLines($f)) {
            $l = $l.Trim()
            if ($l -match '^\[(.+)\]$') { $sec = $matches[1]; continue }
            if ($sec -eq 'Devices' -and $l -match '^([^=;]+\\[^=]+|\*[^=]+)=') { $keys[$matches[1].Trim().ToUpperInvariant()] = 1 }
            elseif ($sec -eq 'Install Execution' -and $l -match '^SilentInstall\s*=\s*(.+)$') { $p.Silent = $matches[1].Trim() }
        }
        $p.Keys = @($keys.Keys | Where-Object { $_ -notmatch '^(PCI|USB|HDAUDIO|INTELAUDIO)\\' -or $_ -match 'DEV_|PID_' })
    }
    if ($miss) { Log "  $miss goi khong co file mo ta." }
}

function Get-IdSet($Dev) {
    # Moi ma cua thiet bi va cac dang rut gon theo dau & (goi HP thuong chi ghi VEN va DEV)
    $set = @{}
    foreach ($id in @(Get-MatchId $Dev.Ids)) {
        $t = ''
        foreach ($part in $id.ToUpperInvariant() -split '&') { if ($t) { $t += '&' }; $t += $part; $set[$t] = 1 }
    }
    return $set
}
function Get-HpMatch($List, $Devices) {
    foreach ($d in $Devices) {
        $set = Get-IdSet $d
        foreach ($p in $List) { foreach ($k in $p.Keys) { if ($set.ContainsKey($k)) { [pscustomobject]@{ Device = $d; Package = $p }; break } } }
    }
}
function ConvertTo-Ver([string]$Text) {
    $m = [regex]::Match($Text, '\d+(\.\d+){1,3}'); $v = $null
    if ($m.Success -and [version]::TryParse($m.Value, [ref]$v)) { return $v }
    return $null
}

function Set-HpAdvice($List, $Devices) {
    $hit = @{}; foreach ($h in @(Get-HpMatch $List $Devices)) { if (-not $hit[$h.Package.Id]) { $hit[$h.Package.Id] = @() }; $hit[$h.Package.Id] += $h.Device }
    $have = "$((Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion)"
    foreach ($p in $List) {
        $dev = @($hit[$p.Id] | Where-Object { $_ }); $new = ConvertTo-Ver $p.Version
        if ($p.Type -eq 'BIOS') {
            $x = ConvertTo-Ver $have
            if ($x -and $new -and $new -gt $x) { $p.Note = "Co ban moi, dang dung $have" } else { $p.Note = 'Khong thay ban moi hon' }
            continue
        }
        if ($dev.Count -eq 0) { if ($p.Keys.Count) { $p.Note = 'May khong co thiet bi nay' }; continue }
        $lack = @($dev | Where-Object { $_.Missing })
        if ($lack.Count) { $p.Note = "THIEU DRIVER ($($lack.Count) thiet bi)"; $p.Tick = $true; if (-not $p.Group) { $p.Group = 'Khac (may dang thieu)' }; continue }
        if ($p.Type -eq 'DRVR' -and @($dev | Where-Object { $_.Inbox -and $_.Id -match $MaAmThanh }).Count) { $p.Note = 'NEN CAI, audio dang dung driver chung cua Windows'; $p.Tick = $true; continue }
        if (@($dev | Where-Object { $_.Inbox -and $_.Class -match '^(Net|MEDIA|Display|Bluetooth)$' }).Count) { $p.Note = 'Dang dung driver co san cua Windows'; continue }
        $old = @($dev | Where-Object { -not $_.Inbox } | ForEach-Object { ConvertTo-Ver $_.Version } | Where-Object { $_ -and $new -and $new -gt $_ -and $new.Major -le $_.Major + 60 })
        if ($old.Count) { $p.Note = "Co the co ban moi, dang dung $($old[0])" } else { $p.Note = 'Da co driver' }
    }
}

function Start-HpSave($List) {
    # Tai ngam theo thu tu cai; tai xong thi kiem ma bam va giai nen luon, de luc cai khoi phai cho
    $pool = [runspacefactory]::CreateRunspacePool(1, 4); $pool.Open()
    $run = @(foreach ($p in $List) {
        $ps = [powershell]::Create(); $ps.RunspacePool = $pool
        [void]$ps.AddScript({
            param($Url, $File, $Agent, $Sha, $Dir)
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
            $e = ''; $ok = $false
            for ($i = 0; $i -lt 8 -and -not $ok; $i++) {
                try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent; $w.DownloadFile($Url, $File); $ok = $true }
                catch { $e = $_.Exception.Message; if ($e -match '404') { return $e }; Start-Sleep -Seconds 2 }
            }
            if (-not $ok) { return $e }
            try {
                if ($Sha -notmatch '^[0-9A-Fa-f]{64}$' -or (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Sha) { return 'OK' }
                [void](New-Item -ItemType Directory -Path $Dir -Force)
                $x = Start-Process -FilePath $File -ArgumentList '/s', '/e', '/f', "`"$Dir`"" -PassThru -WindowStyle Hidden; $null = $x.Handle
                if ($x.WaitForExit(10 * 60000) -and $x.ExitCode -eq 0 -and @(Get-ChildItem -LiteralPath $Dir).Count) { return 'BUNG' }
            } catch { }
            return 'OK'
        }.ToString()).AddArgument($p.Url).AddArgument($p.File).AddArgument($Agent).AddArgument($p.Sha256).AddArgument((Join-Path $Work $p.Id))
        [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); P = $p; Xong = $false }
    })
    return [pscustomobject]@{ Pool = $pool; Run = $run; Dem = 0 }
}

function Wait-HpSave($Tai, [string]$Id) {
    foreach ($x in $Tai.Run) {
        if ($x.Xong -or ($Id -and $x.P.Id -ne $Id)) { continue }
        if (-not $x.Handle.IsCompleted) { Log "  Cho tai $($x.P.Name)..." }
        $r = ''; try { $r = "$(@($x.PS.EndInvoke($x.Handle))[0])" } catch { $r = $_.Exception.Message }
        $x.PS.Dispose(); $x.Xong = $true; $Tai.Dem++
        if ($r -eq 'BUNG') { $script:Bung[$x.P.Id] = 1 }
        if ($r -in 'OK', 'BUNG') { Log "  [$($Tai.Dem)/$($Tai.Run.Count)] Da tai $($x.P.Name)" } else { Log "  [$($Tai.Dem)/$($Tai.Run.Count)] Tai loi $($x.P.Name): $r" 'Yellow' }
    }
}

function Get-HpPriority($P) {
    if ($P.Type -eq 'BIOS') { return 9 }
    switch ($P.Group) { 'Video' { return 0 } 'Chipset' { return 1 } 'Audio' { return 2 } 'Mouse, Keyboard & Input Devices' { return 4 } 'Network, Ethernet & Wireless' { return 6 } default { return 5 } }
}

function Test-HpVgaIntel($P) { return ($P.Type -eq 'DRVR' -and $P.Group -eq 'Video' -and $P.Name -match 'Intel' -and $P.Name -notmatch 'NVIDIA|AMD|Radeon') }

function Install-HpPackage($P) { return (Complete-HpPackage @(Start-HpPackage $P)[-1]) }

function Start-HpPackage($P) {
    # Kiem tra, giai nen va chay lenh cai cua goi, khong cho xong
    Log "  $($P.Name) $($P.Version) ($($P.Id))" 'White'
    $hong = { param($l) [pscustomobject]@{ P = $P; Loi = $l; Proc = $null; Dir = '' } }
    if (-not (Test-Path -LiteralPath $P.File)) { return (& $hong 'Khong tai duoc') }
    $san = $script:Bung.ContainsKey($P.Id)      # da kiem ma bam va giai nen san luc tai
    if (-not $san -and -not (Test-Sha256 $P.File $P.Sha256)) { Log '     Ma bam khong khop, bo qua.' 'Red'; return (& $hong 'Ma bam khong khop, khong cai') }
    $dir = Join-Path $Work $P.Id; [void](New-Item -ItemType Directory -Path $dir -Force)
    if (-not $san) { foreach ($a in @('/s', '/e', '/f', "`"$dir`""), @('-s', '-e', "-f`"$dir`"")) {
        $x = Start-Process -FilePath $P.File -ArgumentList $a -PassThru -WindowStyle Hidden
        if (-not $x.WaitForExit(10 * 60000)) { try { $x.Kill() } catch {} }
        for ($i = 0; $i -lt 5 -and @(Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue).Count -eq 0; $i++) { Start-Sleep -Seconds 1 }
        if (@(Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue).Count) { break }
    } }
    if (@(Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue).Count -eq 0) { Log '     => Khong giai nen duoc goi.' 'Yellow'; return (& $hong 'Khong giai nen duoc') }

    $x = $null
    # Chi chay lenh don, tro toi file nam trong goi (hoac msiexec)
    $m = [regex]::Match($P.Silent, '^(?:"([^"]+)"|(\S+))\s*(.*)$'); $exe = $m.Groups[1].Value + $m.Groups[2].Value
    if ($m.Success -and $P.Silent -notmatch '[&|<>^%]' -and $exe -notmatch '\.\.|:|^[\\/]') {
        $path = Join-Path $dir $exe; $arg = $m.Groups[3].Value
        if ($exe -match '^msiexec(\.exe)?$') { $path = "$env:SystemRoot\System32\msiexec.exe" }
        elseif ($path -match '\.(cmd|bat)$') { $arg = "/d /c `"`"$path`" $arg`""; $path = "$env:SystemRoot\System32\cmd.exe" }
        if (Test-Path -LiteralPath $path) {
            $o = @{ FilePath = $path; WorkingDirectory = $dir; PassThru = $true; WindowStyle = 'Hidden' }; if ($arg) { $o.ArgumentList = $arg }
            $x = Start-Process @o; $null = $x.Handle
        }
    }
    return [pscustomobject]@{ P = $P; Loi = ''; Proc = $x; Dir = $dir }
}

function Complete-HpPackage($Chay) {
    # Cho goi cai xong, thieu thi dua thang INF vao Windows
    if ($Chay.Loi) { return $Chay.Loi }
    $P = $Chay.P; $x = $Chay.Proc; $dir = $Chay.Dir
    $res = 'Goi khong co lenh cai tu dong'
    if ($x) {
            if (-not $x.WaitForExit(20 * 60000)) { $script:NeedReboot = $true; Log '     Qua 20 phut chua xong, chuyen goi khac.' 'Yellow'; return 'Cai qua lau, chua ro ket qua' }
            $code = $x.ExitCode
            if ($code -eq 0) { $res = 'Da cai' } elseif ($code -in 3010, 1641) { $res = 'Da cai, can khoi dong lai'; $script:NeedReboot = $true } else { $res = "Goi bao ma $code" }
            if ($P.Type -eq 'BIOS') { $script:NeedReboot = $true }
    }
    if ($P.Type -eq 'DRVR') {
        # Thiet bi van thieu thi dua thang INF trong goi HP vao Windows
        & pnputil.exe /scan-devices | Out-Null; Start-Sleep -Seconds 3
        $lack = @(Get-HpMatch @($P) @(Get-Device | Where-Object { $_.Missing }) | ForEach-Object { $_.Device })
        if ($lack.Count -or $res -like 'Goi khong co*') {
            if (Install-FromDir $dir $(if ($lack.Count) { $lack } else { @(Get-Device) }) ($lack.Count -eq 0)) { $res = 'Da cai' }
        }
    }
    Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
    if ($res -like 'Da cai*') { Log "     => $res" 'Green' } else { Log "     => $res" 'Yellow' }
    return $res
}

function Install-HpList($Todo, $Result, [switch]$Diem) {
    $todo = @($Todo | Sort-Object @{ E = { Get-HpPriority $_ } }, Name)
    $mb = [math]::Round((($todo | Measure-Object Size -Sum).Sum) / 1MB)
    $free = [math]::Round((Get-PSDrive ($env:SystemRoot.Substring(0, 1))).Free / 1MB)
    if ($free -lt $mb * 3 + 1000) { Log "O dia con $free MB, can khoang $($mb * 3 + 1000) MB. Hay don bot roi chay lai." 'Red'; return }
    Log "Dang tai $($todo.Count) goi, khoang $mb MB, tai xong goi nao cai goi do..." 'Cyan'
    foreach ($p in $todo) { $p.File = Join-Path $Work "$($p.Id).exe" }
    $script:Bung = @{}; $tai = Start-HpSave $todo
    try {
    if ($Diem) { New-RestorePoint }
    Log 'Dang cai, man hinh co the nhay va mang co the ngat vai giay...' 'Cyan'
    # VGA Intel cai lau: cho chay ngam song song. VGA roi, mang, BIOS thi cho no xong
    $vga = @($todo | Where-Object { Test-HpVgaIntel $_ } | Select-Object -First 1); $ngam = $null; $lai = @()
    $cho = { param($q) (Get-HpPriority $q) -eq 0 -or (Get-HpPriority $q) -ge 5 -or $q.Name -match 'WLAN|Wireless|Bluetooth|Ethernet|WWAN|Dock|Firmware' }
    if ($vga.Count -and @($todo | Where-Object { $_.Id -ne $vga[0].Id -and -not (& $cho $_) }).Count) {
        $con = @($todo | Where-Object { $_.Id -ne $vga[0].Id })
        $todo = @($vga) + @($con | Where-Object { -not (& $cho $_) }) + @($con | Where-Object { & $cho $_ })
    } else { $vga = @() }
    $ghi = { param($q, $r) $Result[$q.Id] = $r; Add-Result $q.Name $q.Version $r; Remove-Item -LiteralPath $q.File -Force -ErrorAction SilentlyContinue }
    $xongVga = {
        Log "  Cho $($ngam.P.Name) cai xong..." 'Cyan'
        $r = @(Complete-HpPackage $ngam)[-1]
        if ($r -like 'Goi bao ma*') { Log '     Cai lai rieng goi nay...' 'Cyan'; $script:Bung.Remove($ngam.P.Id); $r = @(Install-HpPackage $ngam.P)[-1] }
        & $ghi $ngam.P $r
        foreach ($q in $lai) { Log '  Cai lai goi bi ban luc nay...' 'Cyan'; $script:Bung.Remove($q.Id); & $ghi $q @(Install-HpPackage $q)[-1] }
    }
    foreach ($p in $todo) {
        if ($vga.Count -and $p.Id -eq $vga[0].Id) {
            Wait-HpSave $tai $p.Id; $ngam = @(Start-HpPackage $p)[-1]
            if ($ngam.Loi) { & $ghi $p $ngam.Loi; $ngam = $null } else { Log '     Dang cai ngam, cai tiep goi khac...' 'Cyan' }
            continue
        }
        if ($ngam -and (& $cho $p)) { . $xongVga; $ngam = $null; $lai = @() }
        # Driver mang lam ngat mang: cho tai xong het roi moi cai
        if ((Get-HpPriority $p) -ge 6 -or $p.Name -match 'WLAN|Wireless|Bluetooth|Ethernet|WWAN|Dock') { Wait-HpSave $tai } else { Wait-HpSave $tai $p.Id }
        $r = @(Install-HpPackage $p)[-1]
        if ($ngam -and $r -like 'Goi bao ma*') { Log '     Co the do VGA dang cai, lat nua cai lai.' 'Yellow'; $lai += $p; continue }
        & $ghi $p $r
    }
    if ($ngam) { . $xongVga; $ngam = $null; $lai = @() }
    } finally { try { $tai.Pool.Close() } catch {} }
}

function Invoke-HpPick([string]$Board, [string]$Model, $Devices) {
    # Tra ve $true neu da xu ly, $false neu HP khong co catalog cho dong may
    if ($Board -notmatch '^[0-9A-Fa-f]{4}$') { return $false }
    Log "Dang tai catalog HP cho ma may $Board..."
    $cat = Get-HpCatalog $Board
    if (-not $cat) { Log 'HP khong co catalog cho dong may nay (thuong gap o may pho thong nhu Pavilion, Victus, OMEN).' 'Yellow'; return $false }
    $list = @(Get-HpList $cat)
    if ($list.Count -eq 0) { throw 'Catalog HP khong co goi nao doc duoc.' }
    Log "Catalog co $($list.Count) goi. Dang doc ma phan cung cua tung goi..."
    Read-HpCva $list
    Set-HpAdvice $list $Devices
    $show = @($list | Where-Object { $_.Group } | Sort-Object Group, Name)
    $known = @(Get-HpMatch $list @($Devices | Where-Object { $_.Missing }) | ForEach-Object { $_.Device.Id })
    foreach ($d in @($Devices | Where-Object { $_.Missing -and $known -notcontains $_.Id })) { Log "  HP khong co goi cho: $($d.Name)  $($d.Id)" 'Yellow' }

    Log "Mo bang chon $($show.Count) goi HP. Tich goi can cai roi bam Cai dat..." 'Cyan'
    $box = @(Show-Picker $show "Driver HP - $Model" 'https://support.hp.com/drivers')[-1]
    $go = $false      # co cho cai hay chi xem
    if ($box) { $todo = @($box.Items); $go = $box.Go }
    else {
        Write-Host "  1 = Cai $(@($show | Where-Object { $_.Tick }).Count) goi may dang thieu"; Write-Host '  2 = Chi xem danh sach, khong cai'
        $todo = @(); if ((Read-Choice '12' '1') -eq 1) { $go = $true; $todo = @($show | Where-Object { $_.Tick }) }
    }
    $script:Extra = 'khong'; if ($go) { $script:Extra = 'bosung' }      # HP khong co thi bu tu Microsoft Catalog, tru audio va touchpad
    $result = @{}
    foreach ($p in @($todo | Where-Object { $_.Type -eq 'BIOS' })) {
        $why = Confirm-Bios $p
        if ($why) { Log "$($p.Name): $why" 'Yellow'; $result[$p.Id] = $why; Add-Result $p.Name $p.Version $why; $todo = @($todo | Where-Object { $_.Id -ne $p.Id }) }
    }
    if ($todo.Count) {
        Install-HpList $todo $result -Diem
        # Thiet bi moi hien ra sau khi cai (vd. chip am thanh): cai tiep goi HP khop
        & pnputil.exe /scan-devices | Out-Null; Start-Sleep -Seconds 4
        $had = @{}; foreach ($d in $Devices) { $had[$d.Id] = 1 }
        $seen = @{}
        $more = @(Get-HpMatch $list @(Get-Device | Where-Object { $_.Missing -and -not $had.ContainsKey($_.Id) }) | ForEach-Object { $_.Package } | Where-Object { $_.Type -eq 'DRVR' -and -not $result.ContainsKey($_.Id) -and -not $seen.ContainsKey($_.Id) -and ($seen[$_.Id] = 1) })
        if ($more.Count) { Log 'Co thiet bi moi hien ra, cai them goi HP...' 'Cyan'; Install-HpList $more $result }
    } elseif ($script:Done.Count -eq 0) { Add-Result 'HP' '' 'Chi xem, chua cai' }
    try { $script:Links = Get-LinkTable $show $result } catch { Log "Khong lap duoc danh sach link: $($_.Exception.Message)" 'Yellow' }
    return $true
}

# ---------- HP ----------
function Invoke-Hp {
    # Tra ve $true neu da xu ly xong, $false neu may khong duoc ho tro
    Log 'Dang tai HP Image Assistant tu HP...'
    $cab = Join-Path $Work 'HPIAMsg.cab'; $dir = Join-Path $Work 'msg'; $app = Join-Path $Work 'hpia'; $rep = Join-Path $Work 'report'; $sp = Join-Path $Work 'softpaq'
    foreach ($x in $dir, $app, $rep, $sp) { [void](New-Item -ItemType Directory -Path $x -Force) }
    Save-Url 'https://hpia.hpcloud.hp.com/HPIAMsg.cab' $cab
    & expand.exe $cab '-F:*' $dir | Out-Null
    $x = New-Object System.Xml.XmlDocument; $x.XmlResolver = $null
    $x.Load(@(Get-ChildItem -LiteralPath $dir -Recurse -File)[0].FullName)
    $url = "$($x.SelectSingleNode("//*[local-name()='HPIALatest']/*[local-name()='SoftpaqURL']").InnerText)".Trim() -replace '^http:', 'https:'
    if ($url -notmatch '^https://([\w-]+\.)*hp\.com/') { throw "Duong dan HP la: $url" }
    $exe = Join-Path $Work 'hpia-setup.exe'
    Save-Url $url $exe
    if (-not (Test-Signed $exe 'O="?(HP Inc|Hewlett)')) { throw 'Cong cu tai ve khong co chu ky hop le cua HP.' }
    $p = Start-Process -FilePath $exe -ArgumentList '/s', '/e', '/f', "`"$app`"" -PassThru -Wait -WindowStyle Hidden
    $tool = Join-Path $app 'HPImageAssistant.exe'
    for ($i = 0; $i -lt 10 -and -not (Test-Path -LiteralPath $tool); $i++) { Start-Sleep -Seconds 1 }
    if (-not (Test-Path -LiteralPath $tool)) { throw 'Khong giai nen duoc HP Image Assistant.' }

    Write-Host ''
    Write-Host '  1 = Cai driver HP de xuat cho may nay (con thieu va co ban moi)'
    Write-Host '  2 = Chi xem danh sach, khong cai'
    $install = ((Read-Choice '12' '1') -eq 1)
    if (-not $install) { $script:Extra = 'khong' }
    $action = 'List'; if ($install) { $action = 'Install'; New-RestorePoint }
    Log 'HP Image Assistant dang quet may, co the mat vai phut...' 'Cyan'
    $a = '/Operation:Analyze', '/Category:Drivers', '/Selection:All', "/Action:$action", '/Noninteractive', "/ReportFolder:`"$rep`"", "/SoftpaqDownloadFolder:`"$sp`""
    $p = Start-Process -FilePath $tool -ArgumentList $a -WorkingDirectory $app -PassThru -Wait
    $code = $p.ExitCode
    Log "HP Image Assistant ket thuc, ma $code"
    if ($code -eq 4096 -or $code -eq 16386) { Log 'HP Image Assistant khong ho tro dong may hoac ban Windows nay (thuong gap o may pho thong nhu Pavilion, Victus).' 'Yellow'; return $false }
    if ($code -in 4097, 4098, 4099, 4102, 4103, 8192, 8193, 8194, 8195, 8196, 8197, 8198, 8199) { Log 'HP Image Assistant gap loi mang hoac loi chay.' 'Yellow'; return $false }
    $msg = 'Da chay xong, xem bao cao cua HP'
    if ($code -eq 256 -or $code -eq 257) { $msg = 'Driver da moi, HP khong de xuat gi them' }
    elseif ($code -eq 3010) { $msg = 'Da cai, can khoi dong lai'; $script:NeedReboot = $true }
    elseif ($code -eq 3020) { $msg = 'Co goi cai khong thanh cong, xem bao cao cua HP' }
    elseif (-not $install) { $msg = 'Chi xem, chua cai' }
    Add-Result 'HP Image Assistant' '' $msg
    foreach ($f in @(Get-ChildItem -LiteralPath $rep -Recurse -File -Include *.html, *.htm -ErrorAction SilentlyContinue)) {
        $to = Join-Path $Desktop "HP-BaoCao-$Stamp$($f.Extension)"
        try { Copy-Item -LiteralPath $f.FullName -Destination $to -Force; Log "Bao cao cua HP: $to"; break } catch {}
    }
    return $true
}

# ---------- Lenovo ----------
function Invoke-Lenovo([string]$Model) {
    $zip = Join-Path $Work 'lsu.zip'
    Save-Url "$Raw/lib/LSUClient-1.8.2.zip" $zip
    if (-not (Test-Sha256 $zip $LsuHash)) { throw 'Module LSUClient khong khop ma bam.' }
    Expand-Archive -LiteralPath $zip -DestinationPath $Work -Force
    Import-Module (Join-Path $Work 'LSUClient\LSUClient.psd1') -Force -ErrorAction Stop
    Log "Dang tra catalog Lenovo cho dong may $Model, co the mat vai phut..." 'Cyan'
    try { $all = @(Get-LSUpdate -Model $Model -ScratchDirectory $Work -ErrorAction Stop -WarningAction SilentlyContinue) }
    catch { Log "Lenovo khong co catalog cho dong may nay: $($_.Exception.Message)" 'Yellow'; return $false }
    $skip = 'BIOS|UEFI|Firmware'
    $list = @($all | Where-Object { "$($_.Type)" -eq 'Driver' -and "$($_.Category) $($_.Title)" -notmatch $skip })
    if ($Only -eq 'audio') { $list = @($list | Where-Object { "$($_.Category) $($_.Title)" -match 'Audio|Sound|Dolby' }) }
    $auto = @($list | Where-Object { $_.Installer.Unattended -and $_.RebootType -ne 1 -and $_.RebootType -ne 4 })
    $bios = @($all | Where-Object { "$($_.Type) $($_.Category) $($_.Title)" -match $skip })
    Log "Lenovo de xuat $($list.Count) goi driver:" 'White'
    foreach ($u in $list) { $t = ''; if ($auto -notcontains $u) { $t = '  (phai cai tay)' }; Log "  - $($u.Title) $($u.Version)$t" }
    if ($bios.Count) { Log "Co $($bios.Count) ban BIOS / firmware moi, khong tu cap nhat." 'Yellow' }
    if ($list.Count -eq 0) { Add-Result 'Lenovo' '' 'Driver da moi, Lenovo khong de xuat gi them'; return $true }

    Write-Host ''
    Write-Host '  1 = Cai cac driver tren'
    Write-Host '  2 = Chi xem danh sach, khong cai'
    if ($Only -ne 'audio' -and (Read-Choice '12' '1') -ne 1) { $script:Extra = 'khong'; foreach ($u in $list) { Add-Result $u.Title "$($u.Version)" 'Co ban moi, chua cai' }; return $true }
    New-RestorePoint
    $store = Join-Path $Work 'pkg'; [void](New-Item -ItemType Directory -Path $store -Force)
    # Card mang cai sau cung vi se ngat mang; tai het truoc khi cai
    $auto = @($auto | Sort-Object @{ E = { [int]("$($_.Category) $($_.Title)" -match 'Network|Wireless|WLAN|LAN|WiFi|Wi-Fi') } }, Title)
    $ready = @(foreach ($u in $auto) {
        Log "  Tai $($u.Title)..."
        try { Save-LSUpdate -Package $u -Path $store -ErrorAction Stop } catch { Log "     Tai loi: $($_.Exception.Message)" 'Yellow'; Add-Result $u.Title "$($u.Version)" 'Khong tai duoc'; continue }
        $bad = $false
        foreach ($f in @($u.Files | Where-Object { "$($_.Kind)" -eq 'Installer' })) {
            $path = Join-Path (Join-Path $store $u.ID) $f.Name
            if (-not (Test-Path -LiteralPath $path) -or -not (Test-Sha256 $path "$($f.Checksum)")) { $bad = $true }
        }
        if ($bad) { Log '     Ma bam khong khop, bo qua.' 'Red'; Add-Result $u.Title "$($u.Version)" 'Ma bam khong khop, khong cai'; continue }
        $u
    })
    foreach ($u in $ready) {
        Log "  Cai $($u.Title) $($u.Version)" 'White'
        try {
            $r = Install-LSUpdate -Package $u -Path $store -ErrorAction Stop
            if ($r.Success) {
                $t = 'Da cai'; if ("$($r.PendingAction)" -match 'REBOOT|SHUTDOWN') { $script:NeedReboot = $true; $t = 'Da cai, can khoi dong lai' }
                Log "     => $t" 'Green'
            } else { $t = "Cai khong thanh cong ($($r.FailureReason) $($r.ExitCode))"; Log "     => $t" 'Yellow' }
        } catch { $t = "Loi: $($_.Exception.Message)"; Log "     => $t" 'Yellow' }
        Add-Result $u.Title "$($u.Version)" $t
    }
    foreach ($u in @($list | Where-Object { $auto -notcontains $_ })) { Add-Result $u.Title "$($u.Version)" 'Phai cai tay tu trang Lenovo' }
    return $true
}

# ---------- ASUS ----------
function ConvertFrom-BigJson([string]$Text) {
    # ConvertFrom-Json cua Windows PowerShell gioi han khoang 2 MB
    try { return ($Text | ConvertFrom-Json -ErrorAction Stop) } catch {
        Add-Type -AssemblyName System.Web.Extensions
        $j = New-Object System.Web.Script.Serialization.JavaScriptSerializer; $j.MaxJsonLength = [int]::MaxValue
        return $j.DeserializeObject($Text)
    }
}

function Get-AsusPackage([string]$Model) {
    $os = 45; if ($Build -ge 22000) { $os = 52 }
    $m = [uri]::EscapeDataString($Model)
    foreach ($url in "https://www.asus.com/support/webapi/ProductV2/GetPDDrivers?website=global&model=$m&pdhashedid=&pdid=&cpu=&osid=$os",
                     "https://rog.asus.com/support/webapi/product/GetPDDrivers?website=global&model=$m&cpu=$m&osid=$os") {
        try { $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = $Agent; $data = ConvertFrom-BigJson $w.DownloadString($url) } catch { Log "  ASUS: $($_.Exception.Message)" 'Yellow'; continue }
        $out = @(foreach ($g in @($data.Result.Obj)) {
            foreach ($f in @($g.Files)) {
                if (-not $f -or "$($f.sha256)" -notmatch '^[0-9A-Fa-f]{64}$' -or "$($g.Name) $($f.Title)" -match 'BIOS|Firmware|Utilit|Armoury|MyASUS') { continue }
                $u = "$($f.DownloadUrl.Global)"; if ($u -like '/*') { $u = "https://dlcdnets.asus.com$u" }
                if ($u -notmatch '^https://([\w-]+\.)*asus\.com/') { continue }
                $rel = [datetime]::MinValue; [void][datetime]::TryParseExact("$($f.ReleaseDate)", 'yyyy/MM/dd', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$rel)
                $inf = [datetime]::MinValue; [void][datetime]::TryParseExact("$($f.INFDate)", 'MM-dd-yyyy', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$inf)
                $arg = ''; $e = "$($f.ExeModule)" -split '%%', 2; if ($e.Count -eq 2) { $arg = $e[1].Trim() }
                [pscustomobject]@{ Category = "$($g.Name)"; Title = ("$($f.Title)" -replace '<[^>]+>', ' ').Trim(); Version = "$($f.Version)"; Url = $u; Sha256 = "$($f.sha256)"; Released = $rel; InfDate = $inf; Args = $arg; Size = "$($f.FileSize)"
                    Ids = @($f.HardwareInfoList | ForEach-Object { "$($_.hardwareid)".ToUpperInvariant() } | Where-Object { $_ }); File = '' }
            }
        })
        if ($out.Count) { return $out }
    }
}

function Get-DeviceTopic($Dev) {
    # Nhom driver can tim cho thiet bi, dung khi ASUS khong ghi Hardware ID (bo mach chu)
    $s = $Dev.Ids -join ' '
    if ($s -match 'CC_0200') { return 'LAN' }
    if ($s -match 'CC_0280') { return 'Wireless|WLAN|Wi-?Fi' }
    if ($s -match 'Class_E0&SubClass_01') { return 'Bluetooth|\bBT\b' }
    if ($s -match 'CC_0403|HDAUDIO\\|INTELAUDIO\\') { return 'Audio' }
    if ($s -match 'CC_0300|CC_0302|CC_0380') { return 'VGA|Graphics' }
    return 'Chipset'
}

function Select-Asus($Devices, $Packages) {
    foreach ($d in $Devices) {
        $ids = @{}; foreach ($i in $d.Ids) { $ids[$i.ToUpperInvariant()] = 1 }
        $hit = @($Packages | Where-Object { $p = $_; @($p.Ids | Where-Object { $ids.ContainsKey($_) }).Count } | Sort-Object InfDate, Released -Descending)
        if ($hit.Count) {
            $p = $hit[0]
            $need = $d.Missing -or ($Only -eq 'audio' -and -not (Test-OemAudio)) -or ($p.InfDate -gt $d.Date.AddDays(1) -and $d.Class -notmatch '^(Firmware|HDC|SCSIAdapter)$')
            if ($need) { [pscustomobject]@{ Device = $d; Package = $p } }
            continue
        }
        if (-not $d.Missing) { continue }
        # Bo mach chu: lay ban moi nhat cua dung nhom va dung hang chip, sau do doi chieu INF
        $topic = Get-DeviceTopic $d; $brand = ''
        $s = $d.Ids -join ' '
        if ($s -match 'VEN_10EC|VID_0BDA') { $brand = 'Realtek|RTK|RTL' } elseif ($s -match 'VEN_8086|VID_8087|INT\w{4}') { $brand = 'Intel' } elseif ($s -match 'VEN_1022|VEN_1002|AMDI') { $brand = 'AMD' } elseif ($s -match 'VEN_14C3|VID_0E8D') { $brand = 'MediaTek|MTK' }
        $c = @($Packages | Where-Object { $_.Ids.Count -eq 0 -and "$($_.Category) $($_.Title)" -match $topic -and (-not $brand -or "$($_.Title) $($_.Url)" -match $brand) } | Sort-Object Released -Descending)
        # Nhom Chipset co nhieu goi khac nhau (INF, ME, Serial IO...), thu moi loai mot ban moi nhat
        $kinds = @{}
        foreach ($p in $c) {
            $k = ($p.Title -replace '[\d.()]+', '' -replace '\bv\b', '' -replace '\s+', ' ').ToLowerInvariant()
            if ($kinds.ContainsKey($k) -or $kinds.Count -ge 6) { continue }
            $kinds[$k] = 1
            [pscustomobject]@{ Device = $d; Package = $p }
            if ($topic -ne 'Chipset') { break }
        }
    }
}

function Invoke-Asus([string]$Model, $Devices) {
    Log "Dang tra driver ASUS cho $Model..." 'Cyan'
    $packages = @(Get-AsusPackage $Model)
    if ($packages.Count -eq 0) { Log 'ASUS khong tra ve goi nao co ma bam cho dong may nay.' 'Yellow'; return $false }
    if ($Only -eq 'audio') { $packages = @($packages | Where-Object { "$($_.Category) $($_.Title)" -match 'Audio|Dolby|DTS' }); $Devices = @($Devices | Where-Object { $_.Id -match $MaAmThanh }) }
    $plan = @(Select-Asus $Devices $packages)
    $miss = @($plan | Where-Object { $_.Device.Missing }); $old = @($plan | Where-Object { -not $_.Device.Missing })
    Log "ASUS co $($packages.Count) goi, dung duoc cho may nay:" 'White'
    foreach ($x in $plan) { $t = 'cap nhat'; if ($x.Device.Missing) { $t = 'con thieu' }; Log "  - $($x.Device.Name) ($t): $($x.Package.Title) $($x.Package.Version) [$($x.Package.Size)]" }
    if ($plan.Count -eq 0) { Add-Result 'ASUS' '' 'Khong co goi nao can cai them'; return $true }
    Write-Host ''
    Write-Host "  1 = Chi cai driver con thieu ($($miss.Count))"
    Write-Host "  2 = Cai driver con thieu + cap nhat driver cu ($($old.Count))"
    Write-Host '  3 = Chi xem danh sach, khong cai'
    if ($Only -eq 'audio') { $mode = 2 } else { $mode = Read-Choice '123' '1' }
    if ($mode -eq 3) { $script:Extra = 'khong' }
    if ($mode -eq 2) { $pick = $plan } elseif ($mode -eq 1) { $pick = $miss } else { $pick = @() }
    $seen = @{}
    $todo = @($pick | ForEach-Object { $_.Package } | Where-Object { -not $seen.ContainsKey($_.Sha256) -and ($seen[$_.Sha256] = 1) } |
        Sort-Object @{ E = { if ($_.Category -match 'Chipset') { 0 } elseif ("$($_.Category) $($_.Title)" -match 'Network|LAN|Wireless|Wi-?Fi') { 2 } else { 1 } } }, Title)
    foreach ($x in $plan) { if (-not $seen.ContainsKey($x.Package.Sha256)) { $seen[$x.Package.Sha256] = 1; Add-Result $x.Package.Title $x.Package.Version 'Co ban moi, chua cai' } }
    if ($todo.Count -eq 0) { return $true }
    New-RestorePoint
    $i = 0
    foreach ($p in $todo) {
        $i++; $ext = [IO.Path]::GetExtension(([uri]$p.Url).AbsolutePath).ToLowerInvariant()
        $p.File = Join-Path $Work ("asus$i$ext")
        Log "  [$i/$($todo.Count)] Tai $($p.Title) [$($p.Size)]..."
        try { Save-Url $p.Url $p.File } catch { Log "     Tai loi: $($_.Exception.Message)" 'Yellow' }
    }
    foreach ($p in $todo) {
        Log "  $($p.Title) $($p.Version)" 'White'
        $t = ''
        if (-not (Test-Path -LiteralPath $p.File)) { $t = 'Khong tai duoc' }
        elseif (-not (Test-Sha256 $p.File $p.Sha256)) { $t = 'Ma bam khong khop, khong cai' }
        elseif ($p.File -like '*.zip') {
            $dir = "$($p.File).dir"
            try { Expand-Archive -LiteralPath $p.File -DestinationPath $dir -Force; $n = Install-FromDir $dir @(Get-Device) ($mode -eq 2) } catch { $n = 0; Log "     Loi: $($_.Exception.Message)" 'Yellow' }
            if ($n) { $t = 'Da cai' } else { $t = 'Khong co driver khop voi thiet bi can cai' }
            Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
        }
        elseif ($p.File -like '*.exe' -and $p.Args) {
            $proc = Start-Process -FilePath $p.File -ArgumentList $p.Args -PassThru -WindowStyle Hidden; $null = $proc.Handle
            if (-not $proc.WaitForExit(30 * 60000)) { $t = 'Cai qua lau, chua ro ket qua'; $script:NeedReboot = $true }
            elseif ($proc.ExitCode -eq 0) { $t = 'Da cai' } elseif ($proc.ExitCode -eq 3010) { $t = 'Da cai, can khoi dong lai'; $script:NeedReboot = $true } else { $t = "Cai khong thanh cong (ma $($proc.ExitCode))" }
        }
        else { $t = 'Goi nay phai cai tay tu trang ASUS' }
        $c = 'Yellow'; if ($t -like 'Da cai*') { $c = 'Green' }
        Log "     => $t" $c; Add-Result $p.Title $p.Version $t
        Remove-Item -LiteralPath $p.File -Force -ErrorAction SilentlyContinue
    }
    return $true
}

# ---------- Ban tu dong: mo trang hang, tu cai goi da tai ----------
function Get-DownloadFolder {
    try { $p = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}'; if ($p) { return [Environment]::ExpandEnvironmentVariables($p) } } catch {}
    return (Join-Path $env:USERPROFILE 'Downloads')
}

function Install-Downloaded($File, $Devices) {
    $name = $File.Name
    Log "  $name" 'White'
    $dir = Join-Path $Work ('tay_' + [guid]::NewGuid().ToString('N').Substring(0, 6))
    $setup = $null
    if ($File.Extension -eq '.zip') {
        try { Expand-Archive -LiteralPath $File.FullName -DestinationPath $dir -Force } catch { Log "     Khong giai nen duoc: $($_.Exception.Message)" 'Yellow'; Add-Result $name '' 'Khong giai nen duoc'; return }
        foreach ($z in @(Get-ChildItem -LiteralPath $dir -Recurse -Filter *.zip)) { try { Expand-Archive -LiteralPath $z.FullName -DestinationPath "$($z.FullName).dir" -Force } catch {} }
        $n = Install-FromDir $dir $Devices $true
        if ($n) { Log '     => Da cai' 'Green'; Add-Result $name '' 'Da cai'; return }
        $setup = @(Get-ChildItem -LiteralPath $dir -Recurse -File | Where-Object { $_.Name -match '^(setup|install|.*setup|.*installer).*\.exe$' } | Sort-Object { $_.FullName.Length })[0]
    } else { $setup = $File }
    if (-not $setup) { Log '     => Khong co driver khop, hoac driver dang dung da moi hon.' 'Yellow'; Add-Result $name '' 'Khong co driver khop hoac driver dang dung da moi hon'; return }
    $sig = Get-AuthenticodeSignature -LiteralPath $setup.FullName
    if ("$($sig.Status)" -ne 'Valid') { Log '     => Trinh cai dat khong co chu ky so hop le, khong chay.' 'Yellow'; Add-Result $name '' 'Khong co chu ky so hop le, khong chay'; return }
    $who = [regex]::Match($sig.SignerCertificate.Subject, 'O="?([^",]+)').Groups[1].Value
    Write-Host "     Goi nay dung trinh cai dat rieng $($setup.Name), ky boi $who. Mo de cai? [C = Co, K = Khong]"
    if ((Read-Choice 'CK' 'K') -ne 1) { Add-Result $name '' 'Bo qua theo lua chon'; return }
    $p = Start-Process -FilePath $setup.FullName -WorkingDirectory $setup.DirectoryName -PassThru -Wait
    Log "     Trinh cai dat ket thuc, ma $($p.ExitCode)"
    if ($p.ExitCode -eq 3010) { $script:NeedReboot = $true }
    Add-Result $name '' $(if ($p.ExitCode -eq 0) { 'Da chay trinh cai dat' } else { "Da chay trinh cai dat (ma $($p.ExitCode))" })
}

function Invoke-Manual([string]$Maker, [string]$Url, [string]$Search, $Devices) {
    $miss = @($Devices | Where-Object { $_.Missing })
    Write-Host ''
    Write-Host "  1 = Tu dong: lay driver con thieu tu Microsoft Update Catalog, tru audio va touchpad (nen thu truoc)"
    Write-Host "  2 = Lay driver tu trang $($Maker): ban tai goi can dung, file tu cai (dung cho audio, touchpad)"
    Write-Host '  3 = Thoat'
    $m = Read-Choice '123' '1'
    if ($m -eq 1) { return 'bosungwifi' }
    if ($m -ne 2) { return '' }
    New-RestorePoint
    $from = Get-DownloadFolder; $start = Get-Date; $seen = @{}
    try { Set-Clipboard -Value $Search } catch {}
    Log "Mo trang ho tro ${Maker}: $Url" 'Cyan'
    Write-Host "  Tu khoa '$Search' da duoc chep san, dan (Ctrl+V) vao o tim kiem neu trang hoi."
    Write-Host "  Tai cac goi driver can dung (file .zip) vao thu muc: $from"
    foreach ($d in $miss) { Write-Host "    Dang thieu: $($d.Name)  $($d.Id)" -ForegroundColor Yellow }
    Start-Process explorer.exe -ArgumentList "`"$Url`""     # mo trinh duyet bang quyen thuong, khong phai quyen quan tri
    while ($true) {
        $a = Read-Host '  Tai xong thi bam Enter de cai, hoac go X roi Enter de ket thuc'
        $new = @(Get-ChildItem -LiteralPath $from -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(zip|exe)$' -and ($_.CreationTime -ge $start -or $_.LastWriteTime -ge $start) -and -not $seen.ContainsKey($_.FullName) })
        foreach ($f in $new) { $seen[$f.FullName] = 1; Install-Downloaded $f @(Get-Device) }
        if ("$a".Trim() -match '^[xX]$') { break }
        if ($new.Count -eq 0) { Write-Host '  Chua thay file .zip hoac .exe moi trong thu muc tai ve.' -ForegroundColor Yellow }
        $left = @(Get-Device | Where-Object { $_.Missing })
        Write-Host "  Con thieu $($left.Count) thiet bi."
        if ($new.Count -and $left.Count -eq 0) { break }
    }
    return 'xong'
}

# ---------- Bao cao ----------
function Write-Report($Before, $After, [string]$Maker, [string]$Model, [string]$Serial, [string]$Url) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $rows = ''
    foreach ($r in $script:Done) { $c = 'bad'; if ($r.Result -match '^(Da cai|Driver da moi|Khong co goi nao can|Da chay)') { $c = 'ok' }; $rows += "<tr><td>$(& $e $r.Name)</td><td>$(& $e $r.Version)</td><td class='$c'>$(& $e $r.Result)<br><small>$(& $e (Get-Why $r.Result))</small></td></tr>`n" }
    $now = @{}; foreach ($d in $After) { $now[$d.Id] = $d }
    $dev = ''
    foreach ($d in $Before) {
        $n = $now[$d.Id]
        if (-not $d.Missing -and (-not $n -or $n.Version -eq $d.Version)) { continue }
        $c = 'ok'; $t = 'Da co driver'; if ($n -and $n.Missing) { $c = 'bad'; $t = "Con thieu (ma $($n.Code): $(Get-CodeWhy $n.Code))" } elseif (-not $d.Missing) { $t = 'Da cap nhat' }
        $dev += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td><td>$(& $e $d.Version) &rarr; $(& $e $n.Version)</td><td class='$c'>$t</td></tr>`n"
    }
    if (-not $dev) { $dev = "<tr><td colspan='3'>Khong co thay doi, khong thiet bi nao thieu driver.</td></tr>" }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Bao cao driver $Maker</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:1000px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Bao cao driver $Maker</h1><p>May tinh Tuan Duong - $(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>
<p>May: $(& $e $Model)<br>So se-ri: $(& $e $Serial)<br>Windows build: $Build<br><a href="$(& $e $Url)">Trang ho tro $Maker</a></p>
<h2>Goi driver</h2><table><tr><th>Goi</th><th>Phien ban</th><th>Ket qua</th></tr>
$rows</table><h2>Thiet bi</h2><table><tr><th>Thiet bi</th><th>Phien ban</th><th>Trang thai</th></tr>
$dev</table>$($script:Links)</body></html>
"@
    [IO.File]::WriteAllText($Report, $html, [Text.Encoding]::UTF8)
}

function Get-Maker($Cs, $Bb) {
    # Uu tien hang ghi tren may; may lap rap thi xem hang bo mach chu
    foreach ($s in "$($Cs.Manufacturer)", "$($Bb.Manufacturer)") {
        if ($s -match 'Dell|Alienware') { return 'Dell' }
        if ($s -match '^\s*HP\b|Hewlett') { return 'HP' }
        if ($s -match 'Lenovo') { return 'Lenovo' }
        if ($s -match 'ASUS') { return 'ASUS' }
        if ($s -match 'Micro-?Star|\bMSI\b') { return 'MSI' }
        if ($s -match 'Gigabyte|AORUS') { return 'Gigabyte' }
        if ($s -match '^\s*(Acer|Gateway|Packard Bell)') { return 'Acer' }
    }
    return ''
}

# ================= CHAY =================
function Main {
    Write-Host ''
    Log '=== DRIVER CHINH HANG THEO HANG MAY - May tinh Tuan Duong ===' 'Cyan'
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return '' }
    $cs = Get-CimInstance Win32_ComputerSystem; $bb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS
    $maker = Get-Maker $cs $bb
    $serial = "$($bios.SerialNumber)".Trim(); $model = "$($cs.Model)".Trim(); $board = "$($bb.Product)".Trim()
    $laptop = ([int]$cs.PCSystemType -eq 2)
    Log "May: $($cs.Manufacturer) $model | Bo mach: $($bb.Manufacturer) $board | Hang: $maker | Windows build $Build"
    if ($maker -eq 'Dell') { Log 'May Dell, chuyen sang cong cu rieng cho Dell.'; return 'dell' }
    if (-not $maker) { Log 'Chua ho tro hang nay, chuyen sang Microsoft Update Catalog.' 'Yellow'; return 'driver' }

    $url = ''; $search = $model
    switch ($maker) {
        'HP'       { $url = 'https://support.hp.com/drivers'; $search = $serial }
        'Lenovo'   { $mt = $model.Substring(0, [math]::Min(4, $model.Length)); $url = "https://pcsupport.lenovo.com/products/$([uri]::EscapeDataString($mt.ToLowerInvariant()))"; $search = $mt }
        'ASUS'     { $url = 'https://www.asus.com/support/download-center/'
                     # Laptop: BIOS dang "FA507NV.316"; bo mach chu: ten bo mach
                     if ($laptop) { $search = ("$($bios.SMBIOSBIOSVersion)" -split '\.')[0] } else { $search = $board } }
        'MSI'      { if ($laptop) { $kind = 'Laptop'; $n = $model } else { $kind = 'Motherboard'; $n = $board }
                     $search = ($n -replace '\(MS-\w+\)', '').Trim()
                     $url = "https://www.msi.com/$kind/$([uri]::EscapeDataString(($search -replace '\s+', '-')))/support#driver" }
        'Gigabyte' { if (-not $laptop) { $search = $board }; $url = 'https://www.gigabyte.com/us/Support/Consumer/Download' }
        'Acer'     { $search = $serial; $url = 'https://www.acer.com/us-en/support/drivers-and-manuals' }
    }

    $before = @(Get-Device)
    $miss = @($before | Where-Object { $_.Missing })
    Log "Thiet bi thieu hoac loi driver: $($miss.Count)" 'White'
    foreach ($d in $miss) { Log "  - $($d.Name)  $($d.Id)"; Log "      Ma loi $($d.Code): $(Get-CodeWhy $d.Code)" }

    [void](New-Item -ItemType Directory -Path $Work -Force)
    $next = ''
    try {
        $ok = $false
        try {
            if ($maker -eq 'HP' -and $Only -ne 'audio') {
                try { $ok = @(Invoke-HpPick $board $model $before)[-1] }
                catch { Log "Khong dung duoc bang chon HP ($($_.Exception.Message)), chuyen sang HP Image Assistant." 'Yellow'; $ok = @(Invoke-Hp)[-1] }
            }
            elseif ($maker -eq 'Lenovo') { $ok = @(Invoke-Lenovo $model)[-1] }
            elseif ($maker -eq 'ASUS') { $ok = @(Invoke-Asus $search $before)[-1] }
            else { Log "$maker khong cung cap danh sach driver cho cong cu tu dong." 'Yellow' }
        } catch { Log "Khong dung duoc nguon cua ${maker}: $($_.Exception.Message)" 'Yellow' }
        if ($ok -ne $true -and $Only -eq 'audio') { return 'audioapp' }
        if ($ok -ne $true) {
            $next = "$(@(Invoke-Manual $maker $url $search $before)[-1])"
            if ($next -ne 'xong') { return $next }
        }
        & pnputil.exe /scan-devices | Out-Null
        Start-Sleep -Seconds 3
        $after = @(Get-Device)
        Write-Report $before $after $maker "$model $board" $serial $url
        $left = @($after | Where-Object { $_.Missing })
        Write-Host ''
        $own = @($left | Where-Object { Test-ChinhHang $_ })
        if ($left.Count) { Log "Con $($left.Count) thiet bi chua co driver:" 'Yellow'; foreach ($d in $left) { Log "  - $($d.Name)  $($d.Id)" 'Yellow'; Log "      Ma loi $($d.Code): $(Get-CodeWhy $d.Code)" } } else { Log 'HOAN TAT: khong con thiet bi nao thieu driver.' 'Green' }
        if ($own.Count) { Log 'Audio va touchpad chi lay driver cua hang, khong lay tu Microsoft Catalog.' 'Yellow' }
        if ($script:Extra -eq 'bosung' -and $left.Count -le $own.Count) { $script:Extra = 'khong' }
        if (-not $Only -and $script:Extra -ne 'khong') { $t = 'Chuyen sang kiem tra Wi-Fi, Bluetooth va phan mem audio...'; if ($left.Count -gt $own.Count) { $t = 'Chuyen sang Microsoft Update Catalog cho phan con lai...' }; Log $t 'Cyan' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de dung driver moi.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
    } finally {
        Remove-Module LSUClient -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($Only -eq 'audio') { return 'audioapp' }
    if ($script:Extra -eq 'khong') { return '' }
    if ($script:Extra -eq 'bosung') { return 'bosung' }
    return 'bosungwifi'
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

$go = ''
try { $go = "$(@(Main)[-1])" } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
if ($go -eq 'dell' -or $go -eq 'driver') { if ($Only -and $go -eq 'dell') { $env:TD_ONLY = $Only }; Invoke-RestMethod "$Raw/$go.ps1" | Invoke-Expression }
elseif ($go -match '^(bosung|bosungwifi|audioapp)$') { $env:TD_MODE = $go; Invoke-RestMethod "$Raw/driver.ps1" | Invoke-Expression }
else {
    $again = Wait-End
    if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
}
# HienLe-END
