# Cau hinh Windows Update: chi cho phep driver va Microsoft Store - May tinh Tuan Duong
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://tuanduongpc.com/i/update | iex
#
# Cach lam: dung chinh sach "Specify source service for specific classes of Windows Updates" cua Microsoft.
#   Driver                      -> lay tu Windows Update
#   Ban va, ban nang cap, khac  -> lay tu may chu noi bo khong ton tai, nen khong bao gio co
# Gia tri cu duoc sao luu, chon 2 trong menu de khoi phuc.

& {
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/update.ps1"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$is32on64 = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $isAdmin -or $is32on64) {
    # PowerShell 32-bit ghi nham nhanh registry, nen luon mo lai ban 64-bit
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    if ($is32on64) { $ps = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" }
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$SelfUrl' | iex"
    try { Start-Process $ps -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd) -ErrorAction Stop }
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}

$env:TD_MENU = 'update'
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
        '^\s*LOI: '              { return 'Loi ngoai du kien. Chup man hinh nay de kiem tra.' }
    }
    return ''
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

$WU     = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$AU     = "$WU\AU"
$UX     = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
$Store  = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore'
$Search = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'
$Serv   = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Servicing'
$Mine   = 'HKLM:\SOFTWARE\TuanDuongPC\WindowsUpdate'
$Fake   = 'http://localhost:8530'

function Get-RegValue([string]$Path, [string]$Name) {
    $k = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if (-not $k -or $k.GetValueNames() -notcontains $Name) { return $null }
    [pscustomobject]@{ Value = $k.GetValue($Name); Kind = "$($k.GetValueKind($Name))" }
}
function Set-RegValue([string]$Path, [string]$Name, $Value, [string]$Kind) {
    if (-not (Test-Path -LiteralPath $Path)) { [void](New-Item -Path $Path -Force -ErrorAction Stop) }
    [void](New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Kind -Force -ErrorAction Stop)
}
function Remove-RegValue([string]$Path, [string]$Name) {
    if (Get-RegValue $Path $Name) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop }
}

function Get-WindowsInfo {
    $k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $product = 'Windows 10'; if ([int]$k.CurrentBuildNumber -ge 22000) { $product = 'Windows 11' }
    [pscustomobject]@{ Product = $product; Build = [int]$k.CurrentBuildNumber; Ubr = [int]$k.UBR; Version = "$($k.DisplayVersion)"; Home = ("$($k.EditionID)" -like 'Core*'); Domain = [bool](Get-CimInstance Win32_ComputerSystem).PartOfDomain }
}

function Get-Plan($Info) {
    # Moi dong: nhanh, ten, gia tri, kieu. Gia tri $null = xoa.
    $p = @(
        # Driver tu Windows Update (0), con lai tu may chu khong ton tai (1)
        ,@($WU, 'WUServer', $Fake, 'String')
        ,@($WU, 'WUStatusServer', $Fake, 'String')
        ,@($WU, 'SetPolicyDrivenUpdateSourceForDriverUpdates', 0, 'DWord')
        ,@($WU, 'SetPolicyDrivenUpdateSourceForQualityUpdates', 1, 'DWord')
        ,@($WU, 'SetPolicyDrivenUpdateSourceForFeatureUpdates', 1, 'DWord')
        ,@($WU, 'SetPolicyDrivenUpdateSourceForOtherUpdates', 1, 'DWord')
        ,@($AU, 'UseWUServer', 1, 'DWord')
        ,@($AU, 'UseUpdateClassPolicySource', 1, 'DWord')
        ,@($AU, 'NoAutoRebootWithLoggedOnUsers', 1, 'DWord')
        # Lop chan thu hai cho ban nang cap
        ,@($WU, 'TargetReleaseVersion', 1, 'DWord')
        ,@($WU, 'ProductVersion', $Info.Product, 'String')
        ,@($WU, 'TargetReleaseVersionInfo', $Info.Version, 'String')
        # Go cac thiet lap se chan driver hoac Store
        ,@($WU, 'ExcludeWUDriversInQualityUpdate', $null, '')
        ,@($WU, 'DoNotConnectToWindowsUpdateInternetLocations', $null, '')
        ,@($WU, 'DisableWindowsUpdateAccess', $null, '')
        ,@($WU, 'SetDisableUXWUAccess', $null, '')
        ,@($AU, 'NoAutoUpdate', $null, '')
        ,@($Search, 'SearchOrderConfig', 1, 'DWord')
        ,@($Store, 'AutoDownload', 4, 'DWord')
        ,@($Store, 'RemoveWindowsStore', $null, '')
        ,@($Store, 'DisableStoreApps', $null, '')
        # .NET 3.5, goi ngon ngu: lay thang tu Microsoft
        ,@($Serv, 'RepairContentServerSource', 2, 'DWord')
    )
    if ($Info.Home) {
        # Ban Home co the khong nghe chinh sach tren, nen tam dung them 10 nam
        $a = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        $b = (Get-Date).ToUniversalTime().AddYears(10).ToString('yyyy-MM-ddTHH:mm:ssZ')
        $p += ,@($UX, 'FlightSettingsMaxPauseDays', 3650, 'DWord')
        $p += ,@($UX, 'PauseUpdatesStartTime', $a, 'String')
        $p += ,@($UX, 'PauseUpdatesExpiryTime', $b, 'String')
        foreach ($t in 'Feature', 'Quality') {
            $p += ,@($UX, "Pause${t}UpdatesStartTime", $a, 'String')
            $p += ,@($UX, "Pause${t}UpdatesEndTime", $b, 'String')
        }
    }
    return $p
}

function Restart-Update([switch]$ClearDownload) {
    Write-Host 'Khoi dong lai dich vu Windows Update...'
    foreach ($s in 'wuauserv', 'BITS') {
        $w = Get-CimInstance Win32_Service -Filter "Name='$s'"
        if ($w -and $w.StartMode -eq 'Disabled') { Set-Service $s -StartupType Manual -ErrorAction SilentlyContinue; Write-Host "  Da bat lai dich vu $s (driver va Store can dich vu nay)." }
    }
    Stop-Service wuauserv, BITS -Force -ErrorAction SilentlyContinue
    if ($ClearDownload) {
        # Xoa ban va da tai san nhung chua cai
        Remove-Item "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
    }
    Start-Service wuauserv -ErrorAction SilentlyContinue
}

function Show-State($Info) {
    $v = { param($p, $n) $x = Get-RegValue $p $n; if ($x) { $x.Value } }
    $on = ((& $v $WU 'WUServer') -eq $Fake -and (& $v $AU 'UseWUServer') -eq 1 -and (& $v $AU 'UseUpdateClassPolicySource') -eq 1)
    Write-Host ''
    Write-Host "$($Info.Product) $($Info.Version) (build $($Info.Build).$($Info.Ubr))"
    foreach ($r in @(@('Driver', 'Driver'), @('Ban va bao mat', 'Quality'), @('Ban nang cap Windows', 'Feature'), @('Office va san pham khac', 'Other'))) {
        $block = $on -and (& $v $WU "SetPolicyDrivenUpdateSourceFor$($r[1])Updates") -eq 1
        if ($r[1] -eq 'Driver' -and (& $v $WU 'ExcludeWUDriversInQualityUpdate') -eq 1) { $block = $true }
        $text = 'CHO PHEP'; $color = 'Green'; if ($block) { $text = 'CHAN'; $color = 'Yellow' }
        Write-Host ('  {0,-26}{1}' -f $r[0], $text) -ForegroundColor $color
    }
    if ((& $v $AU 'NoAutoUpdate') -eq 1) { Write-Host '  (Tu dong cap nhat dang TAT, chi co khi bam kiem tra bang tay)' -ForegroundColor Yellow }
    $st = 'CHO PHEP'; if ((& $v $Store 'RemoveWindowsStore') -eq 1 -or (& $v $WU 'DoNotConnectToWindowsUpdateInternetLocations') -eq 1) { $st = 'BI CHAN boi thiet lap khac' }
    Write-Host ('  {0,-26}{1}' -f 'Microsoft Store', $st) -ForegroundColor Green
}

function Enable-DriverOnly($Info) {
    if ($Info.Domain) { Write-Host 'May thuoc domain cong ty: cap nhat do quan tri vien quan ly, khong thay doi.' -ForegroundColor Red; return }
    $cur = Get-RegValue $WU 'WUServer'
    if ($cur -and $cur.Value -and $cur.Value -ne $Fake) { Write-Host "May dang dung may chu cap nhat rieng ($($cur.Value)), khong thay doi." -ForegroundColor Red; return }
    if ($Info.Build -lt 19041 -or ($Info.Build -le 19043 -and $Info.Ubr -lt 1202)) {
        Write-Host 'Can Windows 10 ban 21H2 tro len hoac Windows 11. Ban Windows nay chua ho tro tach rieng driver, khong thay doi.' -ForegroundColor Red; return
    }
    $plan = Get-Plan $Info
    if (-not (Get-RegValue $Mine 'Backup')) {
        $bk = @(foreach ($x in $plan) {
            $o = Get-RegValue $x[0] $x[1]
            if ($o) { [pscustomobject]@{ P = $x[0]; N = $x[1]; Has = $true; V = $o.Value; K = $o.Kind } }
            else { [pscustomobject]@{ P = $x[0]; N = $x[1]; Has = $false; V = $null; K = '' } }
        })
        Set-RegValue $Mine 'Backup' (ConvertTo-Json -InputObject $bk -Compress) 'String'
    }
    foreach ($x in $plan) {
        if ($null -eq $x[2]) { Remove-RegValue $x[0] $x[1] } else { Set-RegValue $x[0] $x[1] $x[2] $x[3] }
    }
    # Van cap nhat du lieu virus cho Microsoft Defender, tai thang tu Microsoft
    try {
        if (-not (Get-RegValue $Mine 'DefenderOrder')) { Set-RegValue $Mine 'DefenderOrder' "$((Get-MpPreference -ErrorAction Stop).SignatureFallbackOrder)" 'String' }
        Set-MpPreference -SignatureFallbackOrder 'MMPC|MicrosoftUpdateServer' -ErrorAction Stop
    } catch { Write-Host '  Bo qua Microsoft Defender (co the may dung phan mem diet virus khac).' }
    Restart-Update -ClearDownload
    Show-State $Info
    Write-Host ''
    Write-Host 'XONG. Khoi dong lai may de ap dung day du.' -ForegroundColor Green
    Write-Host 'Trang Windows Update co the bao loi khi kiem tra: do la phan ban va dang bi chan.'
    if ($Info.Home) { Write-Host 'Windows Home: driver co the khong tu ve. Dung lenh: irm https://tuanduongpc.com/i/driver | iex' -ForegroundColor Yellow }
    Write-Host 'LUU Y: may khong con nhan ban va bao mat. Nen chay lai file nay, chon 2, de cap nhat dinh ky.' -ForegroundColor Yellow
}

function Restore-Update($Info) {
    $b = Get-RegValue $Mine 'Backup'
    if (-not $b) { Write-Host 'May nay chua tung duoc cau hinh bang cong cu nay, khong co gi de khoi phuc.' -ForegroundColor Yellow; return }
    $list = ConvertFrom-Json $b.Value
    foreach ($x in $list) {
        if ($x.Has) { Set-RegValue $x.P $x.N $x.V $x.K } else { Remove-RegValue $x.P $x.N }
    }
    $d = Get-RegValue $Mine 'DefenderOrder'
    if ($d -and $d.Value) { try { Set-MpPreference -SignatureFallbackOrder $d.Value -ErrorAction Stop } catch {} }
    Remove-RegValue $Mine 'Backup'; Remove-RegValue $Mine 'DefenderOrder'
    Restart-Update
    Show-State $Info
    Write-Host ''
    Write-Host 'DA KHOI PHUC thiet lap cu. Khoi dong lai may, roi vao Settings > Windows Update > Check for updates.' -ForegroundColor Green
}

try {
    Write-Host '=== CAU HINH WINDOWS UPDATE - May tinh Tuan Duong ===' -ForegroundColor Cyan
    $info = Get-WindowsInfo
    Write-Host ''
    Write-Host '  1 = Chi cho phep driver va Microsoft Store (chan ban va bao mat, ban nang cap)'
    Write-Host '  2 = Khoi phuc thiet lap truoc khi chan'
    Write-Host '  3 = Xem trang thai hien tai'
    & choice.exe /C 123 /N /M '  Chon 1, 2 hoac 3: '
    $pick = $LASTEXITCODE
    if ($pick -eq 1) { Enable-DriverOnly $info } elseif ($pick -eq 2) { Restore-Update $info } elseif ($pick -eq 3) { Show-State $info }
} catch {
    $m = "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))"
    Write-Host $m -ForegroundColor Red
    Write-Host "Giai thich: $(Get-ErrWhy $m)" -ForegroundColor Cyan
}
$again = Wait-End
    if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
# HienLe-END
