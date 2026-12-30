# Tinh chinh Windows 10 / 11 sau khi cai - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/tinhchinh | iex   (hoac bam nut Tinh chinh Windows trong i/tool)
# Gia tri cu duoc luu lai truoc khi sua, chon Hoan tac de tra ve nhu cu
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/tinhchinh.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
if ("$env:TD_MENU" -ne 'tool') { $env:TD_MENU = 'tinhchinh' }     # noi quay lai khi bam M

$Build = [Environment]::OSVersion.Version.Build
$Mine  = 'HKLM\SOFTWARE\TuanDuongPC\TinhChinh'
$script:UserRoot = ''      # rong = HKCU cua chinh cua so nay
$script:Undo = New-Object System.Collections.ArrayList

function Log([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }
function Why([string]$Text) { Write-Host "        Giai thich: $Text" -ForegroundColor Cyan }

# ---------- Doc / ghi registry ----------
function Split-Reg([string]$Path) {
    $i = $Path.IndexOf('\'); $h = $Path.Substring(0, $i); $sub = $Path.Substring($i + 1)
    if ($h -eq 'HKCU' -and $script:UserRoot) { $h = 'HKU'; $sub = "$($script:UserRoot)\$sub" }
    $hive = switch ($h) { 'HKLM' { 'LocalMachine' } 'HKCU' { 'CurrentUser' } 'HKU' { 'Users' } }
    $view = 'Registry32'; if ([Environment]::Is64BitOperatingSystem) { $view = 'Registry64' }
    return [pscustomobject]@{ Root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view); Sub = $sub }
}
function Test-Key([string]$Path) {
    $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub); if ($k) { $k.Close(); return $true } else { return $false }
}
function Read-Reg([string]$Path, [string]$Name) {
    # Tra ve $null neu khong co gia tri nay
    $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub); if (-not $k) { return $null }
    try {
        if (@($k.GetValueNames()) -notcontains $Name) { return $null }
        return [pscustomobject]@{ Kind = "$($k.GetValueKind($Name))"; Value = $k.GetValue($Name, $null, 'DoNotExpandEnvironmentNames') }
    } finally { $k.Close() }
}
function Write-Reg([string]$Path, [string]$Name, [string]$Kind, $Value) {
    $r = Split-Reg $Path; $k = $r.Root.CreateSubKey($r.Sub)
    try { if ($Kind -eq 'Binary') { $Value = [byte[]]$Value } elseif ($Kind -eq 'DWord') { $Value = [int]$Value } elseif ($Kind -eq 'QWord') { $Value = [long]$Value } elseif ($Kind -eq 'MultiString') { $Value = [string[]]@($Value) }; $k.SetValue($Name, $Value, $Kind) } finally { $k.Close() }
}
function Remove-Reg([string]$Path, [string]$Name) {
    $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub, $true); if (-not $k) { return }
    try { $k.DeleteValue($Name, $false) } finally { $k.Close() }
}
function Remove-EmptyKey([string]$Path) {
    # Chi xoa khoa khi khong con gi ben trong. Tra ve $true neu da xoa
    $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub); if (-not $k) { return $true }
    $n = $k.ValueCount + $k.SubKeyCount; $k.Close()
    if ($n) { return $false }
    $r.Root.DeleteSubKey($r.Sub, $false); return $true
}
function Test-Same($Old, [string]$Kind, $Value) {
    if (-not $Old) { return $false }
    if ($Kind -eq 'Binary') { return (@($Old.Value) -join ',') -eq (@($Value) -join ',') }
    return "$($Old.Value)" -eq "$Value"
}

# ---------- Sao luu ----------
function Read-Backup {
    $b = Read-Reg $Mine 'Backup'; if (-not $b) { return @() }
    return @("$($b.Value)" | ConvertFrom-Json | ForEach-Object { $_ })
}
function Add-Undo($Entry) {
    # Giu gia tri goc dau tien, chay nhieu lan khong ghi de. Luu ngay truoc khi sua, de mat dien giua chung van hoan tac duoc
    foreach ($x in $script:Undo) { if ($x.T -eq $Entry.T -and $x.P -eq $Entry.P -and $x.N -eq $Entry.N) { return } }
    [void]$script:Undo.Add($Entry)
    Write-Reg $Mine 'Backup' 'String' (ConvertTo-Json -InputObject @($script:Undo) -Depth 4 -Compress)
}
function Set-Tweak([string]$Path, [string]$Name, [string]$Kind, $Value) {
    $old = Read-Reg $Path $Name
    if (Test-Same $old $Kind $Value) { return }
    # Ghi nho nhung khoa chua co, de khi hoan tac xoa luon khoa rong
    $new = @(); $p = $Path; while ($p.Split('\').Count -gt 2 -and -not (Test-Key $p)) { $new += $p; $p = $p.Substring(0, $p.LastIndexOf('\')) }
    $e = [pscustomobject]@{ T = 'R'; P = $Path; N = $Name; H = [bool]$old; K = ''; V = $null; New = $new }
    if ($old) { $e.K = $old.Kind; $e.V = $old.Value; if ($old.Kind -eq 'Binary') { $e.V = @($old.Value | ForEach-Object { [int]$_ }) } }
    Add-Undo $e
    Write-Reg $Path $Name $Kind $Value
}
function Get-Power([string]$Sub, [string]$Id) {
    $ErrorActionPreference = 'Continue'      # PowerShell 5.1 coi dong loi cua powercfg la loi dung han
    $t = "$(& powercfg.exe /qh SCHEME_CURRENT $Sub $Id 2>$null)"
    $m = @([regex]::Matches($t, '0x([0-9a-fA-F]{8})') | ForEach-Object { [Convert]::ToInt64($_.Groups[1].Value, 16) })
    if ($m.Count -lt 2) { return $null }
    return @($m[-2], $m[-1])      # hai so cuoi: cam sac, dung pin
}
function Set-Power([string]$Sub, [string]$Id, $Ac, $Dc) {
    $old = Get-Power $Sub $Id
    if (-not $old) { return }     # may khong co muc nay (vd. may ban khong co nap gap)
    if ($old[0] -eq $Ac -and $old[1] -eq $Dc) { return }
    Add-Undo ([pscustomobject]@{ T = 'P'; P = $Sub; N = $Id; H = $true; K = ''; V = @($old); New = @() })
    & powercfg.exe /setacvalueindex SCHEME_CURRENT $Sub $Id $Ac | Out-Null
    & powercfg.exe /setdcvalueindex SCHEME_CURRENT $Sub $Id $Dc | Out-Null
}

# ---------- Danh sach tinh chinh ----------
$Cv  = 'HKCU\Software\Microsoft\Windows\CurrentVersion'
$Dsk = 'HKCU\Control Panel\Desktop'
$Cls = 'HKLM\SOFTWARE\Classes'
$Bat = 'e73a048d-bf27-4f12-9731-8b2076e8891f'
$Btn = '4f971e89-eebd-4455-a8de-9e59040e7347'

function Get-PhotoReg {
    $dll = '%ProgramFiles%\Windows Photo Viewer\PhotoViewer.dll'
    $run = "%SystemRoot%\System32\rundll32.exe `"$dll`", ImageView_Fullscreen %1"; $drop = '{FFE2A43C-56B9-4bf5-9A79-CC6D4285608A}'
    $app = "$Cls\Applications\photoviewer.dll\shell"
    ,@("$app\open", 'MuiVerb', 'String', '@photoviewer.dll,-3043')
    ,@("$app\open\command", '', 'ExpandString', $run)
    ,@("$app\open\DropTarget", 'Clsid', 'String', $drop)
    ,@("$app\print", 'NeverDefault', 'String', '')
    ,@("$app\print\command", '', 'ExpandString', $run)
    ,@("$app\print\DropTarget", 'Clsid', 'String', '{60fd46de-f830-4894-a628-6fa81bc0190d}')
    foreach ($t in @(@('Bitmap', 'imageres.dll,-70', '-3056', 0), @('JFIF', 'imageres.dll,-72', '-3055', 1), @('Jpeg', 'imageres.dll,-72', '-3055', 1), @('Gif', 'imageres.dll,-83', '-3057', 0), @('Png', 'imageres.dll,-71', '-3057', 0), @('Wdp', 'wmphoto.dll,-400', '', 1))) {
        $k = "$Cls\PhotoViewer.FileAssoc.$($t[0])"
        ,@($k, 'ImageOptionFlags', 'DWord', 1)
        if ($t[2]) { ,@($k, 'FriendlyTypeName', 'ExpandString', "@$dll,$($t[2])") }
        if ($t[3]) { ,@($k, 'EditFlags', 'DWord', 65536); ,@("$k\shell\open", 'MuiVerb', 'ExpandString', "@$dll,-3043") }
        ,@("$k\DefaultIcon", '', 'ExpandString', "%SystemRoot%\System32\$($t[1])")
        ,@("$k\shell\open\command", '', 'ExpandString', $run)
        ,@("$k\shell\open\DropTarget", 'Clsid', 'String', $drop)
    }
    $cap = 'HKLM\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities'
    ,@($cap, 'ApplicationDescription', 'ExpandString', "@$dll,-3069")
    ,@($cap, 'ApplicationName', 'ExpandString', "@$dll,-3009")
    foreach ($a in 'cr2=Tiff', 'tif=Tiff', 'tiff=Tiff', 'jpg=Jpeg', 'jpe=Jpeg', 'jpeg=Jpeg', 'jfif=JFIF', 'bmp=Bitmap', 'dib=Bitmap', 'png=Png', 'gif=Gif', 'wdp=Wdp', 'jxr=Wdp') {
        $n = $a.Split('='); ,@("$cap\FileAssociations", ".$($n[0])", 'String', "PhotoViewer.FileAssoc.$($n[1])")
    }
    ,@('HKLM\SOFTWARE\RegisteredApplications', 'Windows Photo Viewer', 'String', 'Software\Microsoft\Windows Photo Viewer\Capabilities')
}

function Get-ServiceReg {
    foreach ($s in 'Fax', 'ClickToRunSvc', 'DPS', 'UltraViewService') {
        $k = "HKLM\SYSTEM\CurrentControlSet\Services\$s"
        if (Test-Key $k) { ,@($k, 'Start', 'DWord', 3) }      # chi sua dich vu dang co tren may
    }
}

function Get-Tweak {
    # Ten; Tich = nen dung; Reg = gia tri registry; Pin = thiet lap nguon (nhom, ma, cam sac, dung pin)
    [pscustomobject]@{ Ten = 'Tat hieu ung dong, menu mo nhanh hon'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cv\Explorer\VisualEffects", 'VisualFXSetting', 'DWord', 3)
        ,@($Dsk, 'UserPreferencesMask', 'Binary', @(0x9c, 0x32, 0x07, 0x80, 0x10, 0, 0, 0))
        ,@("$Dsk\WindowMetrics", 'MinAnimate', 'String', '0')
        ,@("$Cv\Explorer\Advanced", 'TaskbarAnimations', 'DWord', 0)
        ,@($Dsk, 'MenuShowDelay', 'String', '0')) }
    [pscustomobject]@{ Ten = 'Hien This PC, thu muc nguoi dung, Network, Control Panel, Thung rac ngoai Desktop'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        foreach ($m in 'ClassicStartMenu', 'NewStartPanel') { foreach ($g in '{59031a47-3f72-44a7-89c5-5595fe6b30ee}', '{20D04FE0-3AEA-1069-A2D8-08002B30309D}', '{645FF040-5081-101B-9F08-00AA002F954E}', '{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}', '{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}') { ,@("$Cv\Explorer\HideDesktopIcons\$m", $g, 'DWord', 0) } }
        ,@('HKCU\Software\Microsoft\Windows\Shell\Bags\1\Desktop', 'FFlags', 'DWord', 1075839525)) }
    [pscustomobject]@{ Ten = 'An o tim kiem va nut People tren thanh taskbar'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cv\Search", 'SearchboxTaskbarMode', 'DWord', 0)
        ,@('HKCU\Software\Policies\Microsoft\Windows\Explorer', 'HidePeopleBar', 'DWord', 1)
        ,@('HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer', 'HidePeopleBar', 'DWord', 1)) }
    [pscustomobject]@{ Ten = 'Tat goi y, quang cao va tu cai ung dung rac'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cv\UserProfileEngagement", 'ScoobeSystemSettingEnabled', 'DWord', 0)
        ,@("$Cv\ContentDeliveryManager", 'SubscribedContent-338389Enabled', 'DWord', 0)
        ,@("$Cv\ContentDeliveryManager", 'SilentInstalledAppsEnabled', 'DWord', 0)) }
    [pscustomobject]@{ Ten = 'Tat ung dung Store chay nen'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cv\BackgroundAccessApplications", 'GlobalUserDisabled', 'DWord', 1)
        ,@("$Cv\Search", 'BackgroundAppGlobalToggle', 'DWord', 0)) }
    [pscustomobject]@{ Ten = 'Control Panel hien bieu tuong nho'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cv\Explorer\ControlPanel", 'AllItemsIconView', 'DWord', 1)
        ,@("$Cv\Explorer\ControlPanel", 'StartupPage', 'DWord', 1)) }
    [pscustomobject]@{ Ten = 'Bat lai Windows Photo Viewer de xem anh'; Tich = $true; Tz = ''; Pin = @(); Reg = @(Get-PhotoReg) }
    [pscustomobject]@{ Ten = 'Them Copy To / Move To vao menu chuot phai'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@("$Cls\AllFilesystemObjects\shellex\ContextMenuHandlers\Copy To", '', 'String', '{C2FBB630-2971-11D1-A18C-00C04FD75D13}')
        ,@("$Cls\AllFilesystemObjects\shellex\ContextMenuHandlers\Move To", '', 'String', '{C2FBB631-2971-11D1-A18C-00C04FD75D13}')) }
    if ($Build -ge 22000) {
        [pscustomobject]@{ Ten = 'Windows 11: menu chuot phai kieu cu (hien du)'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
            ,@('HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32', '', 'String', '')) }
    }
    [pscustomobject]@{ Ten = 'Tat canh bao day o dia, tim shortcut hong va hoi tim ung dung tren mang'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        foreach ($n in 'NoLowDiskSpaceChecks', 'LinkResolveIgnoreLinkInfo', 'NoResolveSearch', 'NoResolveTrack', 'NoInternetOpenWith') { ,@("$Cv\Policies\Explorer", $n, 'DWord', 1) }) }
    [pscustomobject]@{ Ten = 'Mui gio Viet Nam (UTC+7), ngay dd/MM/yyyy, so kieu 1.234,56'; Tich = $true; Tz = 'SE Asia Standard Time'; Pin = @(); Reg = @(
        ,@('HKCU\Control Panel\International', 'sDecimal', 'String', ',')
        ,@('HKCU\Control Panel\International', 'sThousand', 'String', '.')
        ,@('HKCU\Control Panel\International', 'sShortDate', 'String', 'dd/MM/yyyy')) }
    [pscustomobject]@{ Ten = 'Fax, Office ClickToRun, chan doan loi, UltraView: chi chay khi can'; Tich = $true; Tz = ''; Pin = @(); Reg = @(Get-ServiceReg) }
    [pscustomobject]@{ Ten = 'Khong gui ban cap nhat Windows cho may khac qua mang'; Tich = $true; Tz = ''; Pin = @(); Reg = @(
        ,@('HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config', 'DODownloadMode', 'DWord', 0)
        ,@('HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization', 'DODownloadMode', 'DWord', 0)) }
    [pscustomobject]@{ Ten = 'Khong tu ngu (Sleep)'; Tich = $true; Tz = ''; Reg = @(); Pin = @(,@('238c9fa8-0aad-41ed-83f4-97be242c8f20', '29f6c1db-86da-48c5-9fdb-f2b67b1f44da', 0, 0)) }
    # Windows doi khi bo qua muc pin yeu (vd. dang mo toan man hinh), nen co them lich tu kiem tra: xem Install-PinTask
    [pscustomobject]@{ Ten = 'Pin laptop: 25% hien bang nhac cam sac, 23% tu ngu dong (ke ca full screen)'; Tich = $true; Cu = $true; Tz = ''; Reg = @(); Pin = @(
        ,@($Bat, '8183ba9a-e910-48da-8769-14ae6dc1170a', 23, 23)
        ,@($Bat, '9a66d8d7-4ff7-4ef9-b5a2-5a326ca2a469', 20, 20)
        ,@($Bat, 'd8742dcb-3e6a-4b3c-b3fe-374623cdcf06', 0, 2)
        ,@($Bat, '637ea02f-bbcb-4015-8e2c-a1c7b9c0b546', 0, 2)) }
    [pscustomobject]@{ Ten = 'Gap may hoac bam nut nguon = tat may han (nho luu bai truoc khi gap)'; Tich = $true; Tz = ''; Reg = @(); Pin = @(
        ,@($Btn, '5ca83367-6e45-459f-a27b-476b1d01c936', 3, 3)
        ,@($Btn, '7648efa3-dd9c-4e3e-b566-50f929386280', 3, 3)) }
    [pscustomobject]@{ Ten = 'May ban phim Nhat: phim thua canh Space, Shift, Backspace thanh phim thuong'; Tich = $false; Tz = ''; Pin = @(); Reg = @(
        ,@('HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout', 'Scancode Map', 'Binary', @(0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0x0e, 0, 0x7d, 0, 0x39, 0, 0x79, 0, 0x39, 0, 0x7b, 0, 0x36, 0, 0x73, 0, 0, 0, 0, 0))) }
    [pscustomobject]@{ Ten = 'CAN THAN: tat may nhanh, ep dong ung dung (mat bai chua luu)'; Tich = $false; Tz = ''; Pin = @(); Reg = @(
        ,@($Dsk, 'AutoEndTasks', 'String', '1')
        ,@($Dsk, 'HungAppTimeout', 'String', '1000')
        ,@($Dsk, 'WaitToKillAppTimeout', 'String', '2000')
        ,@($Dsk, 'LowLevelHooksTimeout', 'String', '1000')
        ,@('HKLM\SYSTEM\CurrentControlSet\Control', 'WaitToKillServiceTimeout', 'String', '1000')) }
    [pscustomobject]@{ Ten = 'CAN THAN: tat tu dong cap nhat Windows (chi cap nhat khi bam tay)'; Tich = $false; Tz = ''; Pin = @(); Reg = @(
        ,@('HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU', 'NoAutoUpdate', 'DWord', 1)) }
    [pscustomobject]@{ Ten = 'KHONG NEN: tat hoi quyen quan tri UAC (virus de chiem may hon)'; Tich = $false; Tz = ''; Pin = @(); Reg = @(
        ,@('HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System', 'EnableLUA', 'DWord', 0)) }
}

$PinTask = 'TuanDuong - Giu pin tren 20'
function Test-Pin { try { return [bool]@(Get-CimInstance Win32_Battery -ErrorAction Stop).Count } catch { return $false } }

function Install-PinTask {
    # 2 phut kiem tra mot lan bang tai khoan SYSTEM: khong hien cua so dong lenh nen khong lam van khoi full screen, khong danh thuc may dang ngu.
    # Dung phan tram pin chung cua ca may, vi may hai vien pin co the het mot vien truoc
    if (-not (Test-Pin)) { return $true }      # may ban
    try {
        $h = Read-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'
        if ($h -and [int]$h.Value -eq 0) {
            & powercfg.exe /hibernate on | Out-Null
            if ($LASTEXITCODE) { Log '     Khong bat duoc ngu dong (Hibernate).' 'Yellow'; Why 'may khong ho tro ngu dong, hoac o C het cho trong.'; return $false }
            Add-Undo ([pscustomobject]@{ T = 'N'; P = 'Hibernate'; N = ''; H = $true; K = ''; V = $null; New = @() })
        }
        $new = -not (Get-ScheduledTask -TaskName $PinTask -ErrorAction SilentlyContinue)
        # Bang thong bao gui bang WTSSendMessage: tu SYSTEM hien len man hinh nguoi dung, nam tren cung, co ca tren Windows Home.
        # Con 23% ma Windows chua tu ngu dong: bao truoc 60 giay roi xem lai, cam sac kip thi thoi. Khong dung dau nhay kep trong doan nay
        $run = @'
Add-Type -AssemblyName System.Windows.Forms
function P { $p = [Windows.Forms.SystemInformation]::PowerStatus; if ($p.PowerLineStatus -eq 'Offline') { [math]::Round(100 * $p.BatteryLifePercent) } else { 999 } }
function M($t, $s) { try { $w = Add-Type -PassThru -Namespace TD -Name W -MemberDefinition ('[DllImport(~kernel32.dll~)] public static extern int WTSGetActiveConsoleSessionId(); [DllImport(~wtsapi32.dll~, CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool WTSSendMessageW(IntPtr h, int i, string a, int al, string b, int bl, int y, int t, out int r, bool w);'.Replace('~', [string][char]34)); $a = [regex]::Unescape('PIN Y\u1EBEU - M\u00E1y t\u00EDnh Tu\u1EA5n D\u01B0\u01A1ng'); $b = [regex]::Unescape($t); $r = 0; [void]$w::WTSSendMessageW([IntPtr]::Zero, $w::WTSGetActiveConsoleSessionId(), $a, 2 * $a.Length, $b, 2 * $b.Length, 0x50030, $s, [ref]$r, $false) } catch { } }
$n = P
if ($n -le 23) { M ('H\u1EBET PIN: c\u00F2n {0}%.\n\nC\u1EAEM S\u1EA0C NGAY. M\u00E1y s\u1EBD t\u1EF1 ng\u1EE7 \u0111\u00F4ng sau 60 gi\u00E2y.' -f $n) 55; Start-Sleep -Seconds 60; if ((P) -le 23) { & $env:SystemRoot\System32\shutdown.exe /h } }
elseif ($n -le 25) { M ('Pin y\u1EBFu: c\u00F2n {0}%.\n\nH\u00E3y c\u1EAFm s\u1EA1c ngay. C\u00F2n 23% m\u00E1y s\u1EBD t\u1EF1 ng\u1EE7 \u0111\u00F4ng.' -f $n) 110 }
'@
        $run = ($run -split "\r?\n" | Where-Object { $_ }) -join '; ' -replace '; elseif', ' elseif'
        $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>May tinh Tuan Duong: dang dung pin va con 25% thi nhac cam sac, 23% tro xuong thi ngu dong</Description></RegistrationInfo>
  <Triggers><TimeTrigger><Repetition><Interval>PT2M</Interval><StopAtDurationEnd>false</StopAtDurationEnd></Repetition><StartBoundary>2025-01-01T00:00:00</StartBoundary><Enabled>true</Enabled></TimeTrigger></Triggers>
  <Principals><Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>false</StartWhenAvailable>
    <WakeToRun>false</WakeToRun>
    <ExecutionTimeLimit>PT5M</ExecutionTimeLimit>
    <Priority>7</Priority>
  </Settings>
  <Actions Context="Author"><Exec><Command>$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe</Command><Arguments>$([Security.SecurityElement]::Escape("-NoProfile -NonInteractive -WindowStyle Hidden -Command `"$run`""))</Arguments></Exec></Actions>
</Task>
"@
        [void](Register-ScheduledTask -TaskName $PinTask -Xml $xml -Force -ErrorAction Stop)
        if ($new) { Add-Undo ([pscustomobject]@{ T = 'X'; P = $PinTask; N = ''; H = $true; K = ''; V = $null; New = @() }) }
        return $true
    } catch { Log "     Khong tao duoc lich kiem tra pin: $($_.Exception.Message)" 'Yellow'; return $false }
}

function Test-Tweak($T) {
    # Muc nay da ap dung day du tren may chua
    if ($T.Tz -and "$([TimeZoneInfo]::Local.Id)" -ne $T.Tz) { return $false }
    foreach ($r in $T.Reg) { if (-not (Test-Same (Read-Reg $r[0] $r[1]) $r[2] $r[3])) { return $false } }
    if ($T.Cu -and (Test-Pin) -and "$((Get-ScheduledTask -TaskName $PinTask -ErrorAction SilentlyContinue).Description)" -notmatch '25%') { return $false }
    $seen = 0
    foreach ($p in $T.Pin) { $o = Get-Power $p[0] $p[1]; if ($o) { $seen++; if ($o[0] -ne $p[2] -or $o[1] -ne $p[3]) { return $false } } }
    return [bool]($T.Tz -or @($T.Reg).Count -or $seen)
}

function Stop-OldSleep {
    # File Sleep.exe cu tao tac vu MTTD_Task: 5 phut kiem tra pin mot lan va danh thuc may dang ngu. Tat di, Hoan tac se bat lai
    try {
        $k = Get-ScheduledTask -TaskName 'MTTD_Task' -ErrorAction SilentlyContinue
        if (-not $k -or "$($k.State)" -eq 'Disabled' -or "$(@($k.Actions)[0].Arguments)" -notmatch 'sleep\.vbs') { return }
        [void](Disable-ScheduledTask -TaskName 'MTTD_Task' -ErrorAction Stop)
        Add-Undo ([pscustomobject]@{ T = 'S'; P = 'MTTD_Task'; N = ''; H = $true; K = ''; V = $null; New = @() })
        Log '     Da tat tac vu Sleep.exe cu (MTTD_Task) vi no danh thuc may 5 phut mot lan.'
    } catch { Log "     Khong tat duoc tac vu Sleep.exe cu: $($_.Exception.Message)" 'Yellow' }
}

function Set-Item1($T) {
    # Tra ve so gia tri khong ghi duoc
    $bad = 0
    if ($T.Tz) {
        $now = "$([TimeZoneInfo]::Local.Id)"
        if ($now -ne $T.Tz) { Add-Undo ([pscustomobject]@{ T = 'Z'; P = ''; N = ''; H = $true; K = ''; V = $now; New = @() }); & tzutil.exe /s $T.Tz | Out-Null; if ($LASTEXITCODE) { $bad++ } }
    }
    foreach ($r in $T.Reg) { try { Set-Tweak $r[0] $r[1] $r[2] $r[3] } catch { $bad++; Log "     Khong ghi duoc $($r[0])\$($r[1])" 'Yellow'; Why 'Windows hoac phan mem diet virus bao ve muc nay, hoac may cong ty dang quan ly.' } }
    foreach ($p in $T.Pin) { Set-Power $p[0] $p[1] $p[2] $p[3] }
    if ($T.Cu) { Stop-OldSleep; if (-not (Install-PinTask)) { $bad++ } }
    return $bad
}

function Restart-Shell {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 6; $i++) { Start-Sleep -Seconds 1; if (Get-Process explorer -ErrorAction SilentlyContinue) { return } }
    Start-Process explorer.exe
}

function Undo-All {
    $list = @(Read-Backup)
    if (-not $list.Count) { Log 'Chua co lan tinh chinh nao de hoan tac.' 'Yellow'; return }
    $bad = @()
    for ($i = $list.Count - 1; $i -ge 0; $i--) {      # lam nguoc thu tu
        $x = $list[$i]
        try {
            if ($x.T -eq 'Z') { & tzutil.exe /s $x.V | Out-Null }
            elseif ($x.T -eq 'P') { & powercfg.exe /setacvalueindex SCHEME_CURRENT $x.P $x.N @($x.V)[0] | Out-Null; & powercfg.exe /setdcvalueindex SCHEME_CURRENT $x.P $x.N @($x.V)[1] | Out-Null }
            elseif ($x.T -eq 'S') { [void](Enable-ScheduledTask -TaskName $x.P -ErrorAction Stop) }
            elseif ($x.T -eq 'X') { if (Get-ScheduledTask -TaskName $x.P -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $x.P -Confirm:$false -ErrorAction Stop } }
            elseif ($x.T -eq 'N') { & powercfg.exe /hibernate off | Out-Null }
            elseif ($x.H) { Write-Reg $x.P $x.N $x.K $x.V }
            else { Remove-Reg $x.P $x.N; foreach ($k in @($x.New)) { if ($k -and -not (Remove-EmptyKey $k)) { break } } }
        } catch { $bad = @($x) + $bad; Log "  Khong tra lai duoc $($x.P)\$($x.N): $($_.Exception.Message)" 'Yellow' }
    }
    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
    if ($bad.Count) { Write-Reg $Mine 'Backup' 'String' (ConvertTo-Json -InputObject @($bad) -Depth 4 -Compress) } else { Remove-Reg $Mine 'Backup' }
    Restart-Shell
    Log "Da tra lai $($list.Count - $bad.Count)/$($list.Count) thiet lap nhu truoc khi tinh chinh. Khoi dong lai may de co hieu luc day du." 'Green'
}

function Show-Picker($List, [bool]$HasUndo) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        [Windows.Forms.Application]::EnableVisualStyles()
        $f = New-Object Windows.Forms.Form
        $f.Text = 'Tinh chinh Windows - May tinh Tuan Duong'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
        $f.Font = New-Object Drawing.Font('Segoe UI', 10)
        $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $f.Size = New-Object Drawing.Size([math]::Min(900, $area.Width - 20), [math]::Min(790, $area.Height - 20))
        $p = New-Object Windows.Forms.FlowLayoutPanel; $p.Dock = 'Fill'; $p.FlowDirection = 'TopDown'; $p.WrapContents = $false; $p.AutoScroll = $true; $p.Padding = New-Object Windows.Forms.Padding(16, 6, 0, 0)
        $box = @()
        foreach ($t in $List) {
            $c = New-Object Windows.Forms.CheckBox; $c.Text = $t.Text; $c.Checked = $t.Tick; $c.AutoSize = $true
            if ($t.Tweak.Ten -match '^(CAN THAN|KHONG NEN)') { $c.ForeColor = [Drawing.Color]::Firebrick }
            $p.Controls.Add($c); $box += $c
        }
        $top = New-Object Windows.Forms.Label; $top.Dock = 'Top'; $top.Height = 34; $top.TextAlign = 'MiddleLeft'; $top.Padding = New-Object Windows.Forms.Padding(12, 0, 0, 0)
        $top.Text = 'Tich muc can ap dung. Gia tri cu duoc luu lai, bam Hoan tac de tra ve nhu cu.'
        $bar = New-Object Windows.Forms.FlowLayoutPanel; $bar.Dock = 'Bottom'; $bar.Height = 56; $bar.FlowDirection = 'RightToLeft'; $bar.Padding = New-Object Windows.Forms.Padding(6)
        $mk = { param($text, $width) $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.Width = $width; $b.Height = 36; $b }
        $ok = & $mk 'Ap dung' 120; $ok.DialogResult = 'OK'
        $no = & $mk 'Thoat' 90; $no.DialogResult = 'Cancel'
        $un = & $mk 'Hoan tac tat ca' 150; $un.DialogResult = 'Retry'; $un.Enabled = $HasUndo
        $rec = & $mk 'Tich muc nen dung' 160; $rec.Add_Click({ for ($i = 0; $i -lt $box.Count; $i++) { $box[$i].Checked = $List[$i].Tweak.Tich } })
        $none = & $mk 'Bo tich het' 110; $none.Add_Click({ foreach ($c in $box) { $c.Checked = $false } })
        $bar.Controls.AddRange([Windows.Forms.Control[]]@($ok, $no, $rec, $none, $un))
        $f.Controls.Add($p); $f.Controls.Add($top); $f.Controls.Add($bar)
        $f.AcceptButton = $ok; $f.CancelButton = $no
        $ans = "$($f.ShowDialog())"
        $sel = @(for ($i = 0; $i -lt $box.Count; $i++) { if ($box[$i].Checked) { $List[$i].Tweak } })
        $f.Dispose()
        $do = ''; if ($ans -eq 'OK') { $do = 'ap' } elseif ($ans -eq 'Retry') { $do = 'undo' }
        return [pscustomobject]@{ Do = $do; Items = $sel }
    } catch { Log "Khong mo duoc bang chon: $($_.Exception.Message)" 'Yellow'; return $null }
}

function Main {
    Write-Host ''
    Write-Host '=== TINH CHINH WINDOWS 10 / 11 - May tinh Tuan Duong ===' -ForegroundColor Cyan
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    # Neu cua so nay chay bang tai khoan quan tri khac, van phai sua cho nguoi dang dung may
    try {
        $me = "$([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)"
        $sid = "$(@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | ForEach-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid })[0])"
        if ($sid -and $sid -ne $me) { $script:UserRoot = $sid; Log 'Ap dung cho tai khoan dang dang nhap, khong phai tai khoan quan tri vua nhap.' }
    } catch {}
    foreach ($x in @(Read-Backup)) { [void]$script:Undo.Add($x) }

    $list = @(foreach ($t in @(Get-Tweak)) {
        $on = $false; try { $on = Test-Tweak $t } catch {}
        $s = $t.Ten; if ($on) { $s += '  -  da co' }
        [pscustomobject]@{ Tweak = $t; Text = $s; Tick = $t.Tich }
    })
    $r = Show-Picker $list ($script:Undo.Count -gt 0)
    if (-not $r) {
        for ($i = 0; $i -lt $list.Count; $i++) { $m = ' '; if ($list[$i].Tick) { $m = '*' }; Write-Host ('  {0,2} {1} {2}' -f ($i + 1), $m, $list[$i].Text) }
        $s = "$(Read-Host 'Go so can chon, cach nhau dau phay. A = cac muc co dau *, H = hoan tac, Enter = thoat')".Trim()
        $do = ''; $pick = @()
        if ($s -eq 'H') { $do = 'undo' }
        elseif ($s -eq 'A') { $do = 'ap'; $pick = @($list | Where-Object { $_.Tick } | ForEach-Object { $_.Tweak }) }
        else { $n = @([regex]::Matches($s, '\d+') | ForEach-Object { [int]$_.Value }); $pick = @(for ($i = 0; $i -lt $list.Count; $i++) { if ($n -contains ($i + 1)) { $list[$i].Tweak } }); if ($pick.Count) { $do = 'ap' } }
        $r = [pscustomobject]@{ Do = $do; Items = $pick }
    }
    if ($r.Do -eq 'undo') { Undo-All; return }
    if (-not $r.Do) { Log 'Khong thay doi gi.'; return }
    if (-not @($r.Items).Count) { Log 'Chua tich muc nao. Bam M de quay lai menu.' 'Yellow'; return }

    Write-Host ''
    $err = 0
    foreach ($t in $r.Items) {
        try { $b = @(Set-Item1 $t)[-1] } catch { $b = 1; Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        if ($b) { $err++; Log "  [!] $($t.Ten) (thieu $b gia tri)" 'Yellow' } else { Log "  [x] $($t.Ten)" 'Green' }
    }
    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null      # khong co lenh nay thi thiet lap pin chua chay
    Restart-Shell
    Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan
    Log "  Xong $(@($r.Items).Count - $err)/$(@($r.Items).Count) muc. Khoi dong lai may de co hieu luc day du." 'Green'
    if (@($r.Items | Where-Object { $_.Ten -match 'Photo Viewer' }).Count) { Log '  Xem anh: chuot phai vao anh > Open with > Windows Photo Viewer, tich Always.' }
    Log '  Muon tra ve nhu cu: chay lai lenh nay roi chon Hoan tac.'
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
        try { return "$(Invoke-RestMethod "$RawUrl/$env:TD_MENU.ps1" -TimeoutSec 60 -ErrorAction Stop)" }
        catch { Write-Host '  Khong tai lai duoc menu. Kiem tra mang roi bam M lan nua.' -ForegroundColor Yellow }
    }
}

try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red'; Why 'loi ngoai du kien. Chup man hinh nay de kiem tra.' }
$again = Wait-End
if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
