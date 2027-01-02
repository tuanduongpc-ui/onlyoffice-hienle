# Sua loi may in: chia se qua mang, may in USB, Print Spooler - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/mayin | iex   (hoac chon so 7 trong i/driver)
# Gia tri cu duoc luu lai truoc khi sua, bam Hoan tac de tra ve nhu cu
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/mayin.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
if ("$env:TD_MENU" -ne 'tool') { $env:TD_MENU = 'mayin' }     # noi quay lai khi bam M

$Build = [Environment]::OSVersion.Version.Build
$Ubr   = 0; try { $Ubr = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).UBR } catch {}
$Mine  = 'HKLM\SOFTWARE\TuanDuongPC\MayIn'
$Luu   = Join-Path "$env:ProgramData" 'TuanDuongPC\MayIn'
$Sys   = Join-Path "$env:SystemRoot" 'System32'; if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { $Sys = Join-Path "$env:SystemRoot" 'Sysnative' }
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
# ---------- Cac viec sua ----------
$Pol = 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers'
$Prn = 'HKLM\SYSTEM\CurrentControlSet\Control\Print'
$Ws  = 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'

function Run-Exe([string]$Exe, [string[]]$Arg) {
    # PowerShell 5.1 coi dong chu tren luong loi cua lenh ngoai la loi dung han, nen tra ve ma thoat
    $ErrorActionPreference = 'Continue'; & $Exe @Arg 2>&1 | Out-Null; return $LASTEXITCODE
}
function Get-SubKey([string]$Path) { $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub); if (-not $k) { return @() }; try { return @($k.GetSubKeyNames()) } finally { $k.Close() } }
function New-Undo([string]$Type, [string]$Path, [string]$Name, $Value) { Add-Undo ([pscustomobject]@{ T = $Type; P = $Path; N = $Name; H = $true; K = ''; V = $Value; New = @() }) }

function Get-Loi {
    # Cot: T = may tram (may di in nho), C = may chu (may cam may in), 2 = ca hai. Giam: co ha muc bao mat
    # Viec: ten cac ham Do-... chay lan luot
    [pscustomobject]@{ Ma = 'Operation could not be completed'; Cot = 'T'; Giam = $false; Viec = @('Rpc'); Ghi = 'khi ket noi may in chia se'
        Vi = 'tu Windows 11 22H2, may tram tim may in qua RPC over TCP, may chu chi nghe Named Pipes nen khong ket noi duoc.'; Kia = 'Ket noi lai may in. Neu thong bao co kem ma (0x0000011b, 0x00000bcb, 0x00000709...) ma van loi thi tich them dung ma do, 0x0000011b phai chay tren may chu.' }
    [pscustomobject]@{ Ma = '0x0000007c'; Cot = 'T'; Giam = $false; Viec = @('Driver'); Ghi = ''
        Vi = 'hai may lech ban cap nhat Windows (loi co tu ban va 10/2021, Microsoft da sua o ban sau), hoac driver may in lech nhau.'; Kia = 'Cap nhat Windows cho ca hai may roi ket noi lai.' }
    [pscustomobject]@{ Ma = '0x00000bc4'; Cot = 'T'; Giam = $false; Viec = @('Rpc'); Ghi = ''
        Vi = 'Windows 11 22H2 tro len tim may in qua RPC over TCP, may kia chi nghe Named Pipes nen bao khong thay may in.'; Kia = 'Neu may chu la Windows 11 22H2 tro len: chay muc 0x00000709 tren may chu.' }
    [pscustomobject]@{ Ma = '0x00004005'; Cot = 'T'; Giam = $true; Viec = @('Khach'); Ghi = ''
        Vi = 'Windows 11 24H2 chan dang nhap khach (Guest) va bat buoc ky SMB, nen khong vao duoc may chu khong dat mat khau.'; Kia = 'Cach an toan hon: dat mat khau cho mot tai khoan tren may chu, roi dang nhap bang tai khoan do khi mo \\TEN-MAY-CHU.' }
    [pscustomobject]@{ Ma = '0x0000007E'; Cot = 'T'; Giam = $false; Viec = @('Bidi', 'Driver'); Ghi = 'chay ca tren may chu'
        Vi = 'driver may in tren may chu tro toi mot file khong co (khoa BIDI trong CopyFiles, hay gap o driver HP).'; Kia = 'BAT BUOC chay muc nay tren MAY CHU, vi khoa BIDI nam o do.' }
    [pscustomobject]@{ Ma = '0x0000011b'; Cot = 'C'; Giam = $true; Viec = @('Rieng'); Ghi = ''
        Vi = 'may chu da co ban va bat buoc ma hoa RPC (CVE-2021-1678) con may tram chua co hoac khong dap ung.'; Kia = 'Cach an toan hon: cap nhat Windows ca hai may roi bam Hoan tac.' }
    [pscustomobject]@{ Ma = '0x00000bcb'; Cot = 'C'; Giam = $true; Viec = @('CaiDriver', 'Driver'); Ghi = 'chay ca tren may tram'
        Vi = 'may tram can tai driver tu may chu nhung bi chan, tu 8/2021 chi quan tri vien moi duoc cai.'; Kia = 'Chay ca tren MAY TRAM. In duoc roi thi bam Hoan tac tren may tram de bat lai bao ve. Van loi thi cai driver cua hang len may tram truoc.' }
    [pscustomobject]@{ Ma = '0x000006d9'; Cot = 'C'; Giam = $false; Viec = @('TuongLua', 'Mang'); Ghi = ''
        Vi = 'dich vu Windows Firewall dang tat nen Windows khong mo duoc quyen chia se may in.'; Kia = '' }
    [pscustomobject]@{ Ma = '0x00000057'; Cot = 'C'; Giam = $false; Viec = @('Driver'); Ghi = 'chay ca tren may tram'
        Vi = 'goi driver may in bi hong hoac thieu file trong kho driver cua Windows.'; Kia = 'Chay tren may dang bao loi, sau do cai lai driver ban moi cua hang.' }
    [pscustomobject]@{ Ma = '0x000003E3'; Cot = 'C'; Giam = $false; Viec = @('Driver'); Ghi = 'chay ca tren may tram'
        Vi = 'viec cai driver tu may chu bi ngat giua chung, thuong do driver khong hop hoac hai may lech 32 / 64-bit.'; Kia = 'Cai driver cua hang len may tram truoc, roi moi ket noi toi may in chia se.' }
    [pscustomobject]@{ Ma = '0x00000709'; Cot = '2'; Giam = $false; Viec = @('Rpc', 'Nghe', 'Mang'); Ghi = ''
        Vi = 'hai may khong cung cach noi chuyen RPC (Windows 11 22H2 doi tu Named Pipes sang TCP).'; Kia = 'Chay muc nay tren CA HAI may.' }
    [pscustomobject]@{ Ma = '0x00000012'; Cot = '2'; Giam = $false; Viec = @('Driver'); Ghi = ''
        Vi = 'thuong do Print Spooler bi ket hoac driver hai may khong khop. Ma nay Microsoft khong co huong dan rieng.'; Kia = 'Dung cung mot ban driver tren ca hai may.' }
    [pscustomobject]@{ Ma = 'Policy In Effect'; Cot = '2'; Giam = $true; Viec = @('ChinhSach'); Ghi = ''
        Vi = 'co chinh sach Point and Print chan ket noi, hoac driver doi cu khong dong goi kieu moi (Package-aware).'; Kia = 'Van loi thi cai driver moi cua hang len may tram truoc.' }
    [pscustomobject]@{ Ma = '0x00000006'; Cot = '2'; Giam = $false; Viec = @('Mang', 'Driver'); Ghi = ''
        Vi = 'ket noi toi may in cu khong con dung, hoac hai may khong thay nhau trong mang.'; Kia = 'Xoa may in mang cu tren may tram roi ket noi lai.' }
    # M = may in cam thang vao may nay
    [pscustomobject]@{ Ma = 'Print Spooler khong bat / mat cong in'; Cot = 'M'; Giam = $false; Viec = @('CauHinh'); Ghi = ''
        Vi = 'cau hinh dich vu, quyen, hoac cong in mac dinh bi phan mem don may hay virus lam sai.'; Kia = 'Van khong bat duoc: bam Khoi phuc Spooler de kiem tra ca 3 file.' }
    [pscustomobject]@{ Ma = 'Canon 2900: Communication Error'; Cot = 'M'; Giam = $false; Viec = @('Canon'); Ghi = ''
        Vi = 'driver Canon gui lenh sang cong USB cu, tat giao tiep hai chieu, hoac cap / nguon may in co van de.'; Kia = 'Van loi: rut cap USB cam sang lo khac o phia sau may, khong qua bo chia USB, bat lai may in roi chay lai muc nay.' }
    [pscustomobject]@{ Ma = 'Khong cai duoc driver may in'; Cot = 'M'; Giam = $false; Viec = @('MoCai', 'Driver', 'QuetLai'); Ghi = ''
        Vi = 'che do in bao ve cua Windows 11, chinh sach chan cai thiet bi, dich vu bi tat, hoac driver cu bi hong con sot lai.'; Kia = 'Gio chay lai bo cai driver cua hang: dung ban 64-bit cho Windows 64-bit, chuot phai > Run as administrator, chi cam cap USB khi bo cai yeu cau.' }
    [pscustomobject]@{ Ma = '0x709 khi dat may in mac dinh'; Cot = 'M'; Giam = $false; Viec = @('MacDinh'); Ghi = ''
        Vi = 'gia tri may in mac dinh trong registry bi hong, bi khoa quyen, hoac Windows dang tu quan ly may in mac dinh.'; Kia = 'Loi 0x709 khi KET NOI may in mang thi dung muc 0x00000709 o cot Ca 2 may.' }
    [pscustomobject]@{ Ma = 'Nhan lenh nhung khong in'; Cot = 'M'; Giam = $false; Viec = @('KhongIn'); Ghi = 'xoa lenh dang cho'
        Vi = 'may in dang tam dung / Offline, sai cong, hoac mot lenh in loi chan cac lenh sau.'; Kia = 'In thu mot trang. Van khong in: tat may in 30 giay, kiem tra giay, muc va den bao loi tren may in.' }
}

function Do-Rpc { Set-Tweak "$Pol\RPC" 'RpcUseNamedPipeProtocol' 'DWord' 1; Log '     Da cho may nay ket noi may in qua Named Pipes.' }
function Do-Nghe {
    Set-Tweak "$Pol\RPC" 'RpcProtocols' 'DWord' 7; Log '     Da cho may nay nhan ket noi in qua ca Named Pipes va TCP.'
    $x = Read-Reg $Pol 'RegisterSpoolerRemoteRpcEndPoint'
    if ($x -and [int]$x.Value -eq 2) { Set-Tweak $Pol 'RegisterSpoolerRemoteRpcEndPoint' 'DWord' 1; Log '     Da go chinh sach cam may khac ket noi toi Print Spooler.' }
}
function Do-Rieng { Set-Tweak $Prn 'RpcAuthnLevelPrivacyEnabled' 'DWord' 0; Log '     Da tat bat buoc ma hoa RPC cua may in.' }
function Do-CaiDriver { Set-Tweak "$Pol\PointAndPrint" 'RestrictDriverInstallationToAdministrators' 'DWord' 0; Log '     Da cho phep cai driver tu may chu ma khong can quan tri vien.' }
function Do-Khach {
    Set-Tweak 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation' 'AllowInsecureGuestAuth' 'DWord' 1
    Set-Tweak $Ws 'AllowInsecureGuestAuth' 'DWord' 1
    if ($Build -ge 26100) { Set-Tweak $Ws 'RequireSecuritySignature' 'DWord' 0 }
    $script:CanKhoiDong = $true; Log '     Da cho phep vao may chu bang tai khoan khach.'
}
function Do-Bidi {
    # Sao luu ra file .reg truoc khi xoa
    $goc = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Print\Printers'; $n = 0
    foreach ($m in @(Get-SubKey $goc)) {
        $k = "$goc\$m\CopyFiles\BIDI"; if (-not (Test-Key $k)) { continue }
        [void](New-Item -ItemType Directory -Path $Luu -Force); $f = Join-Path $Luu ("bidi_{0}_{1}.reg" -f (Get-Date -Format 'yyyyMMdd_HHmmss'), $n)
        if ((Run-Exe 'reg.exe' @('export', $k, $f, '/y')) -or -not (Test-Path -LiteralPath $f)) { throw "khong sao luu duoc khoa BIDI cua may in $m" }
        New-Undo 'G' $f '' ''
        if (Run-Exe 'reg.exe' @('delete', $k, '/f')) { throw "khong xoa duoc khoa BIDI cua may in $m" }
        Log "     Da xoa khoa BIDI cua may in: $m"; $n++
    }
    if (-not $n) { Log '     May nay khong co khoa BIDI nao can xoa.' }
}
function Do-Driver {
    # Chi xoa driver ma file goc khong con va khong may in nao dang dung
    try { $dung = @(Get-Printer -ErrorAction Stop | ForEach-Object { $_.DriverName }); $all = @(Get-PrinterDriver -ErrorAction Stop) } catch { Log "     Khong doc duoc danh sach driver may in: $($_.Exception.Message)" 'Yellow'; return }
    $n = 0
    foreach ($d in $all) {
        if (-not $d.InfPath -or (Test-Path -LiteralPath $d.InfPath)) { continue }
        if ($dung -contains $d.Name) { Log "     Driver bi thieu file nhung dang co may in dung: $($d.Name)" 'Yellow'; Why 'xoa may in nay roi cai lai bang driver moi cua hang.'; $n++; continue }
        try { Remove-PrinterDriver -Name $d.Name -ErrorAction Stop; Log "     Da xoa driver hong: $($d.Name)" } catch { Log "     Khong xoa duoc driver hong $($d.Name): $($_.Exception.Message)" 'Yellow' }
        $n++
    }
    if (-not $n) { Log '     Khong thay driver may in nao bi thieu file.' }
}
function Set-Dv([string]$Name, [string]$Start) {
    # Bat dich vu, nho kieu khoi dong cu de hoan tac
    $s = Get-Service $Name -ErrorAction SilentlyContinue; if (-not $s) { throw "may khong co dich vu $Name" }
    if ("$($s.StartType)" -eq 'Disabled') {
        New-Undo 'V' $Name '' 'Disabled'
        try { Set-Service $Name -StartupType $Start -ErrorAction Stop } catch { $v = 2; if ($Start -eq 'Manual') { $v = 3 }; Write-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$Name" 'Start' 'DWord' $v; $script:CanKhoiDong = $true }
    }
    if ("$($s.Status)" -ne 'Running') { Start-Service $Name -ErrorAction Stop; Log "     Da bat dich vu $Name." }
}
function Do-TuongLua { Set-Dv 'BFE' 'Automatic'; Set-Dv 'MpsSvc' 'Automatic' }
function Do-Mang {
    foreach ($n in 'LanmanServer', 'LanmanWorkstation') { Set-Dv $n 'Automatic' }
    foreach ($n in 'fdPHost', 'FDResPub') { try { Set-Dv $n 'Manual' } catch { Log "     $($_.Exception.Message)" 'Yellow' } }
    # Chi mo chia se cho mang Private / Domain, khong mo cho mang cong cong
    try {
        $all = @(Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' -ErrorAction Stop | Where-Object { "$($_.Profile)" -match 'Private|Domain' })
        $rieng = @($all | Where-Object { "$($_.Profile)" -notmatch 'Public|Any' }); if (@($rieng | Where-Object { "$($_.Profile)" -match 'Private' }).Count) { $all = $rieng }
        $r = @($all | Where-Object { "$($_.Enabled)" -eq 'False' })
        foreach ($x in $r) { New-Undo 'W' $x.Name '' ''; Enable-NetFirewallRule -Name $x.Name -ErrorAction Stop }
        if ($r.Count) { Log '     Da mo File and Printer Sharing trong tuong lua cho mang Private.' }
    } catch { Log "     Khong mo duoc muc chia se trong tuong lua: $($_.Exception.Message)" 'Yellow' }
    try { if (@(Get-NetConnectionProfile -ErrorAction Stop | Where-Object { "$($_.NetworkCategory)" -eq 'Public' }).Count) { Log '     Mang hien tai dang de Public nen may khac khong thay may nay.' 'Yellow'; Why 'neu la mang cua minh: Settings > Network > chon mang > Private network.' } } catch {}
}
function Do-ChinhSach {
    $mien = $false; try { $mien = [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain } catch {}
    if ($mien) { Why 'may nay thuoc mang cong ty (domain), chinh sach do quan tri mang dat. Nho quan tri mang mo, tool khong tu go.'; throw 'may thuoc domain, khong go chinh sach' }
    $n = 0
    foreach ($h in 'HKLM', 'HKCU') {
        $k = "$h\SOFTWARE\Policies\Microsoft\Windows NT\Printers"
        foreach ($v in @("$k\PointAndPrint", 'Restricted'), @("$k\PointAndPrint", 'TrustedServers'), @("$k\PointAndPrint", 'InForest'), @("$k\PackagePointAndPrint", 'PackagePointAndPrintOnly'), @("$k\PackagePointAndPrint", 'PackagePointAndPrintServerList')) {
            $x = Read-Reg $v[0] $v[1]; if ($x -and [int]$x.Value -ne 0) { Set-Tweak $v[0] $v[1] 'DWord' 0; $n++; Log "     Da go chinh sach $($v[1]) ($h)." }
        }
    }
    $k = "$Prn\Providers\LanMan Print Services\Servers"; $x = Read-Reg $k 'AddPrinterDrivers'
    if ($x -and [int]$x.Value -ne 0) { Set-Tweak $k 'AddPrinterDrivers' 'DWord' 0; $n++; Log '     Da go chinh sach cam nguoi dung cai driver may in.' }
    if (-not $n) { Log '     May nay khong co chinh sach nao chan may in.' 'Yellow'; Why 'loi nay thuong do driver doi cu. Cai driver moi cua hang len may tram truoc, roi ket noi lai.' }
}

# ---------- May in cam thang vao may nay ----------
$Usb = "$Prn\Monitors\USB Monitor"
function Test-Mien { try { return [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain } catch { return $false } }
function Remove-Tweak([string]$Path, [string]$Name) {
    $old = Read-Reg $Path $Name; if (-not $old) { return }
    Add-Undo ([pscustomobject]@{ T = 'R'; P = $Path; N = $Name; H = $true; K = $old.Kind; V = $old.Value; New = @() }); Remove-Reg $Path $Name
}
function Get-UsbIn {
    # May in USB dang cam va bat. Ten cong nam o cuoi InstanceId: USBPRINT\CANONLBP2900\7&xxxx&0&USB001
    @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { "$($_.InstanceId)" -like 'USBPRINT\*' } | ForEach-Object {
        $m = [regex]::Match("$($_.InstanceId)", '^USBPRINT\\([^\\]+)\\.*?(USB\d{3})$'); if ($m.Success) { [pscustomobject]@{ May = $m.Groups[1].Value; Cong = $m.Groups[2].Value.ToUpper(); Id = "$($_.InstanceId)" } }
    })
}
function Get-Rut([string]$T) { return ($T -replace '[^A-Za-z0-9]', '').ToUpper() }
function Set-CongUsb($In) {
    # Doi may in sang dung cong ma no dang cam. Tra ve: dung / doi / khong
    $ds = @(Get-UsbIn); if (-not $ds.Count) { return 'khong' }
    $so = [regex]::Match("$($In.DriverName) $($In.Name)", '\d{3,}').Value
    $dv = @($ds | Where-Object { $so -and (Get-Rut $_.May).Contains($so) }); if (-not $dv.Count -and $ds.Count -eq 1) { $dv = $ds }
    if (-not $dv.Count) { return 'khong' }
    if (@($dv | Where-Object { $_.Cong -eq "$($In.PortName)" }).Count) { return 'dung' }
    if (@(Get-PrinterPort -ErrorAction Stop | ForEach-Object { $_.Name }) -notcontains $dv[0].Cong) { return 'khong' }
    $cu = "$($In.PortName)"; New-Undo 'Q' $In.Name '' $cu
    Set-Printer -Name $In.Name -PortName $dv[0].Cong -ErrorAction Stop
    Log "     $($In.Name): doi cong $cu -> $($dv[0].Cong)" 'Green'; return 'doi'
}
function Get-InThat {
    # Bo may in ao va may in mang chia se
    @(Get-Printer -ErrorAction Stop | Where-Object { "$($_.Type)" -ne 'Connection' -and "$($_.DriverName) $($_.Name)" -notmatch 'PDF|XPS|OneNote|Fax|Send To|AnyDesk|TeamViewer|UltraViewer' -and "$($_.PortName)" -notmatch '^(PORTPROMPT:|nul:|FILE:|SHRFAX:)$' })
}
function Find-Wmi([string]$Name) { return @(Get-CimInstance Win32_Printer -ErrorAction Stop | Where-Object { $_.Name -eq $Name })[0] }

function Do-Canon {
    $in = @(Get-InThat | Where-Object { "$($_.DriverName) $($_.Name)" -match 'LBP' })
    if (-not $in.Count) {
        Start-Process 'https://asia.canon/en/support/0100278201'; Why 'da mo trang driver LBP2900 cua Canon. Tai ve, giai nen, chay Setup.exe, chi cam cap USB khi bo cai yeu cau. Khong cai duoc thi chay muc Khong cai duoc driver may in.'
        throw 'may nay chua cai driver Canon LBP'
    }
    foreach ($d in @(Get-Service -ErrorAction SilentlyContinue | Where-Object { "$($_.DisplayName)" -match 'Canon.*(Bidi|LBP|CAPT)' })) { try { Set-Dv $d.Name 'Automatic' } catch { Log "     Khong bat duoc dich vu $($d.DisplayName): $($_.Exception.Message)" 'Yellow' } }
    foreach ($p in $in) {
        try {
            $w = Find-Wmi $p.Name
            if ($w -and -not $w.EnableBIDI) { Set-CimInstance -InputObject $w -Property @{ EnableBIDI = $true } -ErrorAction Stop; New-Undo 'B' $p.Name '' ''; Log "     $($p.Name): da bat giao tiep hai chieu." }
        } catch { Log "     $($p.Name): khong bat duoc giao tiep hai chieu: $($_.Exception.Message)" 'Yellow'; Why 'tu tich o Printer properties > Ports > Enable bidirectional support.' }
        Get-PrintJob -PrinterName $p.Name -ErrorAction SilentlyContinue | Remove-PrintJob -ErrorAction SilentlyContinue
    }
    if (-not @(Get-UsbIn).Count) { Why 'cap USB long / hong, may in chua bat nguon, hoac cam qua bo chia USB. Kiem tra roi chay lai.'; throw 'Windows khong thay may in USB nao dang cam' }
    $kq = @($in | ForEach-Object { @(Set-CongUsb $_)[-1] })
    if ($kq -contains 'doi') { return }
    # Cong da dung ma van loi: xoa danh sach cong USB cu de Windows tao lai
    if (Test-Key "$Usb\UsbPortList") {
        [void](New-Item -ItemType Directory -Path $Luu -Force); $f = Join-Path $Luu ('usbmon_{0}.reg' -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
        if ((Run-Exe 'reg.exe' @('export', $Usb, $f, '/y')) -or -not (Test-Path -LiteralPath $f)) { throw 'khong sao luu duoc danh sach cong USB' }
        New-Undo 'G' $f '' ''
        Stop-Service Spooler -Force -ErrorAction Stop
        $xoa = Run-Exe 'reg.exe' @('delete', "$Usb\UsbPortList", '/f')
        Start-Service Spooler -ErrorAction Stop
        if ($xoa) { throw 'khong xoa duoc danh sach cong USB cu' }
        Log '     Da xoa danh sach cong USB cu.'
    }
    foreach ($u in @(Get-UsbIn)) { try { Disable-PnpDevice -InstanceId $u.Id -Confirm:$false -ErrorAction Stop } catch {}; try { Enable-PnpDevice -InstanceId $u.Id -Confirm:$false -ErrorAction Stop } catch {} }
    [void](Run-Exe (Join-Path $Sys 'pnputil.exe') @('/scan-devices')); Start-Sleep -Seconds 5
    $kq = @($in | ForEach-Object { @(Set-CongUsb $_)[-1] })
    if ($kq -contains 'dung' -or $kq -contains 'doi') { Log '     Windows da nhan lai cong USB cua may in.' 'Green'; return }
    Why 'rut cap USB, cho 10 giay, cam lai roi chay lai muc nay. Khong duoc thi bam Hoan tac.'; throw 'chua thay cong USB cua may in'
}

function Do-MoCai {
    $k = "$Pol\WPP"; $w = Read-Reg $k 'WindowsProtectedPrintMode'
    $c = @(foreach ($n in 'DenyUnspecified', 'DenyDeviceClasses', 'DenyDeviceIDs', 'DenyRemovableDevices') { $x = Read-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Restrictions' $n; if ($x -and [int]$x.Value) { $n } })
    $a = Read-Reg "$Prn\Providers\LanMan Print Services\Servers" 'AddPrinterDrivers'
    $co = ($w -and [int]$w.Value) -or $c.Count -or ($a -and [int]$a.Value)
    if ($co -and (Test-Mien)) { Why 'may nay thuoc mang cong ty (domain), chinh sach do quan tri mang dat. Nho quan tri mang mo.'; throw 'chinh sach cong ty dang chan cai driver may in' }
    if ($w -and [int]$w.Value) {
        Set-Tweak $k 'WindowsProtectedPrintMode' 'DWord' 0; $g = Read-Reg $k 'WindowsProtectedPrintGroupPolicyState'; if ($g -and [int]$g.Value) { Set-Tweak $k 'WindowsProtectedPrintGroupPolicyState' 'DWord' 0 }
        $script:CanKhoiDong = $true; Log '     Da tat che do in bao ve (Windows protected print mode), che do nay chan moi driver cua hang. Co giam bao mat, bam Hoan tac de bat lai.' 'Yellow'
    }
    foreach ($n in $c) { Set-Tweak 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Restrictions' $n 'DWord' 0; Log "     Da go chinh sach chan cai thiet bi: $n." }
    if ($a -and [int]$a.Value) { Set-Tweak "$Prn\Providers\LanMan Print Services\Servers" 'AddPrinterDrivers' 'DWord' 0; Log '     Da go chinh sach cam cai driver may in.' }
    foreach ($n in 'CryptSvc', 'DeviceInstall', 'DsmSvc', 'PrintNotify', 'msiserver') { try { $s = Get-Service $n -ErrorAction SilentlyContinue; if ($s -and "$($s.StartType)" -eq 'Disabled') { Set-Dv $n 'Manual' } } catch { Log "     $($_.Exception.Message)" 'Yellow' } }
    if (-not $co) { Log '     Khong co chinh sach nao chan cai driver.' }
    try { $o = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop).FreeSpace; if ($null -ne $o -and $o -lt 1GB) { Log '     O dia he thong con duoi 1 GB, bo cai driver co the loi.' 'Yellow' } } catch {}
}
function Do-QuetLai {
    # Go thiet bi may in dang bao loi de Windows nhan lai tu dau
    foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { "$($_.InstanceId)" -like 'USBPRINT\*' -and "$($_.Status)" -ne 'OK' })) {
        if (Run-Exe (Join-Path $Sys 'pnputil.exe') @('/remove-device', "$($d.InstanceId)")) { Log "     Khong go duoc thiet bi loi: $($d.FriendlyName)" 'Yellow' } else { Log "     Da go thiet bi loi de nhan lai: $($d.FriendlyName)" }
    }
    [void](Run-Exe (Join-Path $Sys 'pnputil.exe') @('/scan-devices')); Log '     Da cho Windows quet lai thiet bi.'
}

function Do-MacDinh {
    $cv = 'HKCU\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; $k = "$cv\Windows"
    $ds = @(Get-Printer -ErrorAction Stop); if (-not $ds.Count) { throw 'may nay chua co may in nao' }
    Write-Host ''; for ($i = 0; $i -lt $ds.Count; $i++) { Write-Host "       $($i + 1) = $($ds[$i].Name)" }
    $c = "$(Read-Host '     Go so may in muon dat lam mac dinh, Enter = bo qua')".Trim()
    if ($c -notmatch '^\d+$' -or [int]$c -lt 1 -or [int]$c -gt $ds.Count) { throw 'chua chon may in' }
    $ten = $ds[[int]$c - 1].Name
    try { Write-Reg $k 'TD_Thu' 'String' '1'; Remove-Reg $k 'TD_Thu' }
    catch {      # khoa bi mat quyen ghi: tra lai quyen cho chinh nguoi dung do
        $x = Split-Reg $k; $sid = $script:UserRoot; if (-not $sid) { $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
        $h = $x.Root.OpenSubKey($x.Sub, 'ReadWriteSubTree', [Security.AccessControl.RegistryRights]'ReadPermissions, ChangePermissions'); if (-not $h) { throw 'khong mo duoc khoa may in mac dinh' }
        try { $q = $h.GetAccessControl('Access'); foreach ($n in $sid, 'S-1-5-32-544') { $q.SetAccessRule((New-Object Security.AccessControl.RegistryAccessRule((New-Object Security.Principal.SecurityIdentifier($n)), 'FullControl', 'ContainerInherit', 'None', 'Allow'))) }; $h.SetAccessControl($q) } finally { $h.Close() }
        Log '     Da tra lai quyen ghi cho khoa may in mac dinh.'
    }
    foreach ($n in 'Device', 'UserSelectedDefault') { Remove-Tweak $k $n }
    Set-Tweak $k 'LegacyDefaultPrinterMode' 'DWord' 1      # khong de Windows tu doi may in mac dinh
    $ok = $false
    if (-not $script:UserRoot) { try { $r = Invoke-CimMethod -InputObject (Find-Wmi $ten) -MethodName SetDefaultPrinter -ErrorAction Stop; $ok = ("$($r.ReturnValue)" -eq '0') } catch {} }
    if (-not $ok) {      # cach du phong: ghi thang nhu Windows van ghi
        $v = Read-Reg "$cv\Devices" $ten; $cong = 'winspool,Ne00:'; if ($v) { $cong = "$($v.Value)" }
        Set-Tweak $k 'Device' 'String' "$ten,$cong"
    }
    $d = Read-Reg $k 'Device'; if (-not $d -or "$($d.Value)" -notlike "$($ten.Replace('[', '`['))*") { throw "Windows khong nhan $ten lam may in mac dinh" }
    Log "     May in mac dinh: $ten" 'Green'
}

function Test-Tcp([string]$Ip, [int]$Port) { $t = New-Object Net.Sockets.TcpClient; try { return ($t.ConnectAsync($Ip, $Port).Wait(3000) -and $t.Connected) } catch { return $false } finally { $t.Dispose() } }
function Do-KhongIn {
    $script:XoaLenh = $true; $loi = 0
    $ds = @(Get-InThat); if (-not $ds.Count) { throw 'may nay khong co may in nao cai truc tiep (may in chia se thi chay muc nay tren may chu)' }
    foreach ($p in $ds) {
        Log "     $($p.Name)  (cong $($p.PortName))" 'White'
        try {
            $w = Find-Wmi $p.Name
            if ($w -and $w.WorkOffline) { Set-CimInstance -InputObject $w -Property @{ WorkOffline = $false } -ErrorAction Stop; Log '       Da bo che do Use Printer Offline.' 'Green' }
            if ("$($p.PrinterStatus)" -match 'Paused') { [void](Invoke-CimMethod -InputObject $w -MethodName Resume -ErrorAction Stop); Log '       Da bo tam dung (Pause Printing).' 'Green' }
        } catch { $loi++; Log "       Khong doi duoc trang thai: $($_.Exception.Message)" 'Yellow' }
        $o = "HKLM\SYSTEM\CurrentControlSet\Hardware Profiles\Current\System\CurrentControlSet\Control\Print\Printers\$($p.Name)"; $x = Read-Reg $o 'PrinterOnLine'
        if ($x -and [int]$x.Value -eq 0) { Set-Tweak $o 'PrinterOnLine' 'DWord' 1; Log '       Da go trang thai Offline con sot trong registry.' 'Green' }
        if ("$($p.PortName)" -match '^USB\d+$') {
            $u = @(Get-UsbIn)
            if (-not $u.Count) { $loi++; Log '       Windows khong thay may in USB nao dang cam.' 'Yellow'; Why 'bat nguon may in, cam lai cap USB truc tiep vao may, khong qua bo chia.' }
            else { switch (@(Set-CongUsb $p)[-1]) { 'dung' { Log '       Dung cong USB.' } 'khong' { Log '       May in nay hien khong cam vao may.' 'Yellow' } } }
        } elseif ("$($p.PortName)" -match '^WSD') { Log '       Cong WSD hay mat ket noi.' 'Yellow'; Why 'nen them lai may in bang dia chi IP: Add printer > Add a printer using an IP address.' }
        else {
            $c = @(Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $p.PortName })[0]
            if ($c -and $c.HostAddress) {
                $so = 9100; if ($c.PortNumber) { $so = [int]$c.PortNumber }
                if (Test-Tcp $c.HostAddress $so) { Log "       Ket noi duoc toi $($c.HostAddress)." }
                else { $loi++; Log "       Khong ket noi duoc toi $($c.HostAddress):$so" 'Yellow'; Why 'may in tat, mat mang, hoac da doi dia chi IP. In trang cau hinh tren may in de xem IP, sua o Printer properties > Ports > Configure Port.' }
                if ($c.SNMPEnabled) { try { Set-CimInstance -InputObject $c -Property @{ SNMPEnabled = $false } -ErrorAction Stop; New-Undo 'M' $c.Name '' ''; Log '       Da tat SNMP Status, muc nay hay lam Windows bao Offline sai.' 'Green' } catch { Log "       Khong tat duoc SNMP Status: $($_.Exception.Message)" 'Yellow' } }
            }
        }
    }
    if ($loi) { throw 'co may in chua san sang, xem dong mau vang' }
}

function Restart-Spooler([bool]$XoaLenh) {
    if ($script:CanKhoiDong -and -not (Get-Service Spooler -ErrorAction SilentlyContinue)) { Log '  Khoi dong lai may roi Print Spooler se tu chay.' 'Yellow'; return $true }
    try {
        $s = Get-Service Spooler -ErrorAction Stop
        if ("$($s.StartType)" -eq 'Disabled') { New-Undo 'V' 'Spooler' '' 'Disabled'; Set-Service Spooler -StartupType Automatic -ErrorAction Stop }
        Stop-Service Spooler -Force -ErrorAction Stop
        if ($XoaLenh) { Get-ChildItem -LiteralPath (Join-Path $Sys 'spool\PRINTERS') -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue; Log '  Da xoa cac lenh in dang ket.' }
        Start-Service Spooler -ErrorAction Stop; Start-Sleep -Seconds 2
        if ("$((Get-Service Spooler).Status)" -ne 'Running') { throw 'dich vu tu tat ngay sau khi bat' }
        Log '  Print Spooler dang chay.' 'Green'; return $true
    } catch { Log "  Print Spooler khong chay duoc: $($_.Exception.Message)" 'Red'; Why 'file Spooler hoac driver may in bi hong. Bam Khoi phuc Spooler; van loi thi go driver may in vua cai gan day.'; return $false }
}

# ---------- 3 file Spooler tu may chu Microsoft ----------
$Files = 'spoolsv.exe', 'localspl.dll', 'win32spl.dll'
function Get-Ver([string]$Path) { try { $v = (Get-Item -LiteralPath $Path -ErrorAction Stop).VersionInfo; return "$($v.FileMajorPart).$($v.FileMinorPart).$($v.FileBuildPart).$($v.FilePrivatePart)" } catch { return '' } }
function Test-Sign([string]$Path) {
    # File Windows ky bang catalog: chi hop le khi dung la file cua ban cap nhat da cai tren may nay
    try { $s = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop; return ("$($s.Status)" -eq 'Valid' -and "$($s.SignerCertificate.Subject)" -match 'O=Microsoft Corporation') } catch { return $false }
}
function Get-Goc([string]$Name) {
    # Bang tra Winbindex (m417z) cho biet ma file cua tung ban cap nhat; ban than file nam tren may chu symbol cua Microsoft.
    # Chon ban moi nhat khong moi hon may nay
    $w = New-Object Net.WebClient; try { $b = $w.DownloadData("https://raw.githubusercontent.com/m417z/winbindex/gh-pages/data/by_filename_compressed/$Name.json.gz") } finally { $w.Dispose() }
    $g = New-Object IO.Compression.GZipStream((New-Object IO.MemoryStream(, $b)), [IO.Compression.CompressionMode]::Decompress)
    $rd = New-Object IO.StreamReader($g); $j = $rd.ReadToEnd() | ConvertFrom-Json; $rd.Dispose()
    $may = 332; if ([Environment]::Is64BitOperatingSystem) { $may = 34404 }
    if ("$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -ErrorAction SilentlyContinue).PROCESSOR_ARCHITECTURE)" -eq 'ARM64') { $may = 43620 }
    $all = @(foreach ($p in $j.PSObject.Properties) {
        $i = $p.Value.fileInfo; if (-not $i -or $i.machineType -ne $may -or -not $i.timestamp -or -not $i.virtualSize) { continue }
        $m = [regex]::Match("$($i.version)", '^10\.0\.(\d+)\.(\d+)'); if (-not $m.Success) { continue }
        [pscustomobject]@{ Name = $Name; Build = [int]$m.Groups[1].Value; Rev = [int]$m.Groups[2].Value; Sha = $p.Name; Size = $i.size; Lech = $false; Ts = [long]$i.timestamp; Vs = [long]$i.virtualSize
            Url = 'https://msdl.microsoft.com/download/symbols/{0}/{1:X8}{2:x}/{0}' -f $Name, [long]$i.timestamp, [long]$i.virtualSize }
    })
    # 19045 dung file 19041, 22631 dung 22621, 26200 / 26300 dung 26100
    $goc = @($all | Where-Object { $_.Build -le $Build } | Sort-Object Build -Descending)[0]
    if (-not $goc -or ($Build - $goc.Build) -gt 250) { return $null }
    return @($all | Where-Object { $_.Build -eq $goc.Build -and $_.Rev -le $Ubr } | Sort-Object Rev -Descending)[0]
}
function Test-Pe([string]$Path, $G) {
    # Dau thoi gian va kich thuoc trong PE la khoa ma may chu symbol dung de cap file
    $b = [IO.File]::ReadAllBytes($Path); if ($b.Length -ne $G.Size -or $b.Length -lt 1024) { return $false }
    $o = [BitConverter]::ToInt32($b, 0x3C); if ($o -lt 64 -or $o + 0x54 -gt $b.Length -or [BitConverter]::ToUInt32($b, $o) -ne 0x4550) { return $false }
    return ([BitConverter]::ToUInt32($b, $o + 8) -eq $G.Ts -and [BitConverter]::ToUInt32($b, $o + 0x50) -eq $G.Vs)
}
function Save-Goc($G, [string]$To) {
    # Dung ma bam thi nhan ngay. Lech ma bam van nhan neu dung phien ban va chu ky Microsoft hop le tren may nay
    $loi = ''
    for ($i = 0; $i -lt 3; $i++) {
        if ($i) { Start-Sleep -Seconds 2 }
        $w = New-Object Net.WebClient
        try { $w.DownloadFile($G.Url, $To) } catch { $loi = $_.Exception.Message; if ($_.Exception.InnerException) { $loi = $_.Exception.InnerException.Message }; continue } finally { $w.Dispose() }
        if ((Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash -eq $G.Sha) { return }
        if ((Get-Ver $To) -eq "10.0.$($G.Build).$($G.Rev)" -and (Test-Sign $To)) { $G.Sha = (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash; return }
        # May chu Microsoft giu ban co ma bam khac bang tra (bang tra lay tu goi cap nhat): dung dung luong, dung dau PE, dung nhanh Windows thi nhan
        $v = [regex]::Match((Get-Ver $To), '^10\.0\.(\d+)\.(\d+)$')
        if ($v.Success -and [int]$v.Groups[1].Value -eq $G.Build -and (Test-Pe $To $G)) { $G.Rev = [int]$v.Groups[2].Value; $G.Lech = $true; $G.Sha = (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash; return }
        $loi = "file tai ve khong dung ban (nhan $((Get-Item -LiteralPath $To).Length) byte, can $($G.Size) byte)"
        Remove-Item -LiteralPath $To -Force
    }
    throw $loi
}
function Find-TrongMay([string]$Name, [string]$Ma = '', [switch]$ChiSxs) {
    # Ban goc co san trong may: file dang dung, hoac kho WinSxS cua Windows. Chi lay file con dung chu ky Microsoft
    # Ma: lay dung file trung ma SHA-256 nay truoc. ChiSxs: bo qua file dang dung trong System32
    $ds = @(); if (-not $ChiSxs) { $ds = @(Join-Path $Sys $Name) }; $a = 'x86'; if ([Environment]::Is64BitOperatingSystem) { $a = 'a??64' }
    $ds += @(Get-ChildItem -Path (Join-Path "$env:SystemRoot" "WinSxS\${a}_microsoft-windows-p*") -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName $Name } | Where-Object { Test-Path -LiteralPath $_ } | Sort-Object { $q = Get-Ver $_; if ($q) { [version]$q } else { [version]'0.0' } } -Descending)
    if ($Ma) { $ds = @($ds | Where-Object { (Test-Path -LiteralPath $_) -and (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash -eq $Ma }) + $ds }
    foreach ($f in $ds) {
        if (-not (Test-Path -LiteralPath $f) -or -not ((Test-Sign $f) -or ($Ma -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $Ma))) { continue }
        $v = @("$(Get-Ver $f)".Split('.')); if ($v.Count -lt 4) { continue }
        return [pscustomobject]@{ Name = $Name; Build = [int]$v[2]; Rev = [int]$v[3]; Sha = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash; Size = 0; Url = ''; File = $f }
    }
}
function Get-Bo([string]$Dir, [switch]$KhoiPhuc) {
    # Lay du 3 file vao thu muc, $null neu thieu mot file
    # Tai ve: tai tu Microsoft, khong duoc moi lay trong may. KhoiPhuc: WinSxS trung ma truoc, khong co moi tai
    [void](New-Item -ItemType Directory -Path $Dir -Force); $ds = @()
    foreach ($n in $Files) {
        $to = Join-Path $Dir $n; $ly = 'chua co ban nay trong bang tra'; $g = $null; $k = $null
        try { $g = @(Get-Goc $n)[-1] } catch { $ly = $_.Exception.Message; if ($_.Exception.InnerException) { $ly = $_.Exception.InnerException.Message } }
        if ($KhoiPhuc) { $k = @(Find-TrongMay $n "$($g.Sha)" -ChiSxs)[-1]; if (-not $k) { Log "  ${n}: WinSxS khong co ban trung ma, tai tu Microsoft..." } }
        if (-not $k -and $g) {
            try { Save-Goc $g $to; $ds += $g; Log "  [x] $n  $($g.Build).$($g.Rev)  tai tu Microsoft" 'Green'; continue }
            catch { $ly = $_.Exception.Message; if ($_.Exception.InnerException) { $ly = $_.Exception.InnerException.Message } }
        }
        if (-not $k) { Log "  ${n}: $ly. Lay ban goc co san trong Windows..."; $k = @(Find-TrongMay $n)[-1] }
        if (-not $k) { Log "  ${n}: khong lay duoc" 'Red'; Why 'khong tai duoc, va file trong may cung khong con dung chu ky Microsoft. Chay DISM /Online /Cleanup-Image /RestoreHealth, khoi dong lai roi thu lai.'; return $null }
        try { Copy-Item -LiteralPath $k.File -Destination $to -Force -ErrorAction Stop } catch { Log "  ${n}: khong chep duoc: $($_.Exception.Message)" 'Red'; return $null }
        $noi = 'WinSxS'; if ($k.File -eq (Join-Path $Sys $n)) { $noi = 'System32' }
        $ds += $k; Log "  [x] $n  $($k.Build).$($k.Rev)  ban goc trong $noi, trung ma" 'Green'
    }
    return $ds
}
function Save-Spooler {
    $dir = Join-Path ([Environment]::GetFolderPath('Desktop')) "Spooler-$Build.$Ubr"
    Log "Lay 3 file Spooler dung cho Windows $Build.$Ubr..." 'Cyan'
    $ds = @(Get-Bo $dir | Where-Object { $_ })
    if ($ds.Count -ne 3) { Log 'Chua lay du 3 file.' 'Yellow'; return }
    Log "Da du 3 file. File nam trong: $dir" 'Green'
    if (@($ds | Where-Object { $_.Lech }).Count) { Log '  Chep tay: dung Print Spooler, sao luu 3 file cu trong System32 roi moi chep de.' 'White' }
    Start-Process explorer.exe "`"$dir`""
}
function Restore-Spooler {
    Log 'Kiem tra cau hinh Print Spooler...' 'Cyan'
    try { Do-CauHinh } catch { Log "     Chua sua het cau hinh: $($_.Exception.Message)" 'Yellow' }
    Log "Kiem tra 3 file Spooler tren Windows $Build.$Ubr..." 'Cyan'
    foreach ($n in $Files) { Log "  Windows tu sua $n (sfc), co the mat 1-2 phut..."; [void](Run-Exe (Join-Path $Sys 'sfc.exe') @("/scanfile=$(Join-Path "$env:SystemRoot\System32" $n)")) }
    $xau = @($Files | Where-Object { -not (Test-Sign (Join-Path $Sys $_)) })
    $tam = Join-Path $env:TEMP "TuanDuong-Spooler-$PID"
    Log 'Lay ban goc de doi chieu...' 'Cyan'
    $ds = @(Get-Bo $tam -KhoiPhuc | Where-Object { $_ })
    try {
        if ($ds.Count -ne 3) {
            if (-not $xau.Count) { Log 'Ca 3 file tren may deu nguyen ven, dung chu ky Microsoft. Khong can thay.' 'Green'; [void]@(Restart-Spooler $false); return }
            Log "File hong: $($xau -join ', '). Chua thay duoc vi khong tai du ban goc." 'Red'; Why 'chay lenh nay roi thu lai: DISM /Online /Cleanup-Image /RestoreHealth'; return
        }
        $thay = @()
        foreach ($g in $ds) {
            $cu = Join-Path $Sys $g.Name; $moi = Join-Path $tam $g.Name; $h = ''; if (Test-Path -LiteralPath $cu) { $h = (Get-FileHash -LiteralPath $cu -Algorithm SHA256).Hash }
            if ($h -eq $g.Sha) { Log "  $($g.Name): giong ban goc cua Microsoft." 'Green'; continue }
            # File dang dung con chu ky Microsoft va khong cu hon ban goc: khong thay, tranh ha cap hoac tron ban
            $v = $null; try { $v = [version](Get-Ver $cu) } catch {}
            if ($xau -notcontains $g.Name -and $v -and $v -ge [version]"10.0.$($g.Build).$($g.Rev)") { Log "  $($g.Name): file tren may $v con dung chu ky Microsoft, giu nguyen." 'Green'; continue }
            Log "  $($g.Name): $(Get-Ver $cu) -> 10.0.$($g.Build).$($g.Rev), can thay." 'Yellow'; $thay += $g
        }
        if (-not $thay.Count) { Log 'Khong co file nao can thay.' 'Green'; [void]@(Restart-Spooler $false); return }
        Set-Files $thay $tam
    } finally { Remove-Item -LiteralPath $tam -Recurse -Force -ErrorAction SilentlyContinue }
}
function Set-Files($List, [string]$Tu) {
    # Doi cho file cu sang thu muc sao luu roi moi chep file moi. Spooler khong chay duoc thi tra lai het
    $bk = Join-Path $Luu ('Spooler_' + (Get-Date -Format 'yyyyMMdd_HHmmss')); [void](New-Item -ItemType Directory -Path $bk -Force); $xong = @()
    $loi = ''
    try {
        Stop-Service Spooler -Force -ErrorAction Stop
        foreach ($g in $List) {
            $f = Join-Path $Sys $g.Name; $b = Join-Path $bk $g.Name
            if (Test-Path -LiteralPath $f) {
                [void](Run-Exe (Join-Path $Sys 'takeown.exe') @('/f', $f, '/a')); [void](Run-Exe (Join-Path $Sys 'icacls.exe') @($f, '/grant', '*S-1-5-32-544:F'))
                Move-Item -LiteralPath $f -Destination $b -Force -ErrorAction Stop
            }
            $xong += $g.Name
            Copy-Item -LiteralPath (Join-Path $Tu $g.Name) -Destination $f -Force -ErrorAction Stop
            # Quyen nhu file goc: TrustedInstaller so huu, quan tri va nguoi dung chi doc
            [void](Run-Exe (Join-Path $Sys 'icacls.exe') @($f, '/inheritance:r', '/grant', '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464:F', '*S-1-5-32-544:RX', '*S-1-5-18:RX', '*S-1-5-32-545:RX', '*S-1-15-2-1:RX', '*S-1-15-2-2:RX'))
            [void](Run-Exe (Join-Path $Sys 'icacls.exe') @($f, '/setowner', '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'))
        }
    } catch { $loi = $_.Exception.Message }
    if (-not $loi -and @(Restart-Spooler $false)[-1]) { Log "Da khoi phuc: $($xong -join ', '). File cu cat trong $bk" 'Green'; return }
    if ($loi) { Log "  Khong thay duoc file: $loi" 'Red' }
    Log '  Tra lai file cu...' 'Yellow'; Stop-Service Spooler -Force -ErrorAction SilentlyContinue
    foreach ($n in $xong) {
        $f = Join-Path $Sys $n; $b = Join-Path $bk $n; if (-not (Test-Path -LiteralPath $b)) { continue }
        if (Test-Path -LiteralPath $f) { [void](Run-Exe (Join-Path $Sys 'takeown.exe') @('/f', $f, '/a')); [void](Run-Exe (Join-Path $Sys 'icacls.exe') @($f, '/grant', '*S-1-5-32-544:F')); Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
        try { Copy-Item -LiteralPath $b -Destination $f -Force -ErrorAction Stop } catch { Log "  KHONG tra lai duoc $n. File cu nam trong $bk" 'Red' }
    }
    Start-Service Spooler -ErrorAction SilentlyContinue
    Why 'file dang bi phan mem khac giu, hoac phan mem diet virus chan. Khoi dong lai may roi thu lai.'
}

# ---------- Hoan tac ----------
function Test-Quyen($B) {
    # Quyen cua dich vu con dung: quan tri toan quyen, SYSTEM dieu khien duoc, khong co dong cam
    try {
        $d = New-Object Security.AccessControl.RawSecurityDescriptor([byte[]]$B, 0); $ad = $false; $sy = $false
        foreach ($a in $d.DiscretionaryAcl) {
            if ("$($a.AceType)" -match 'Denied') { return $false }
            if ("$($a.SecurityIdentifier)" -eq 'S-1-5-32-544' -and ($a.AccessMask -band 0xF01FF) -eq 0xF01FF) { $ad = $true }
            if ("$($a.SecurityIdentifier)" -eq 'S-1-5-18' -and ($a.AccessMask -band 0x201FD) -eq 0x201FD) { $sy = $true }
        }
        return ($ad -and $sy)
    } catch { return $false }
}
function Do-CauHinh {
    # Dua cau hinh Print Spooler ve chuan Windows. Chi sua cho thieu hoac sai, khong dung toi may in, driver, cong rieng cua hang
    $n = 0; $dv = 0; $S = 'HKLM\SYSTEM\CurrentControlSet\Services'; $P = "$S\Spooler"; $mat = -not (Get-Service Spooler -ErrorAction SilentlyContinue)
    $dat = { param($k, $t, $loai, $v, $ten) if (-not (Test-Same (Read-Reg $k $t) $loai $v)) { Set-Tweak $k $t $loai $v; Log "     Da sua: $ten" 'Green'; 1 } else { 0 } }

    # 1. Dich vu
    $x = Read-Reg $P 'ImagePath'; if (-not $x -or "$($x.Value)" -notmatch '^"?(%SystemRoot%|%windir%|[A-Za-z]:\\Windows)\\System32\\spoolsv\.exe"?$') { $dv += & $dat $P 'ImagePath' 'ExpandString' '%SystemRoot%\System32\spoolsv.exe' 'duong dan spoolsv.exe' }
    $x = Read-Reg $P 'Type'; if (-not $x -or [int]$x.Value -notin 16, 272) { $dv += & $dat $P 'Type' 'DWord' 272 'kieu dich vu' }
    $dv += & $dat $P 'Start' 'DWord' 2 'tu chay khi mo may'
    $dv += & $dat $P 'ObjectName' 'String' 'LocalSystem' 'tai khoan chay dich vu'
    if (-not (Read-Reg $P 'ErrorControl')) { $dv += & $dat $P 'ErrorControl' 'DWord' 1 'cach bao loi' }
    if (-not (Read-Reg $P 'Group')) { $dv += & $dat $P 'Group' 'String' 'SpoolerGroup' 'nhom dich vu' }
    if (-not (Read-Reg $P 'ServiceSidType')) { $dv += & $dat $P 'ServiceSidType' 'DWord' 1 'ma dich vu' }
    if (-not (Read-Reg $P 'DisplayName')) { $dv += & $dat $P 'DisplayName' 'String' '@%systemroot%\system32\spoolsv.exe,-1' 'ten dich vu' }
    if (-not (Read-Reg $P 'FailureActions')) { $dv += & $dat $P 'FailureActions' 'Binary' @(16, 14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 20, 0, 0, 0, 1, 0, 0, 0, 136, 19, 0, 0, 1, 0, 0, 0, 136, 19, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) 'tu bat lai khi loi' }
    $x = Read-Reg $P 'RequiredPrivileges'; $co = @(); if ($x) { $co = @($x.Value | Where-Object { $_ }) }
    $can = 'SeTcbPrivilege', 'SeImpersonatePrivilege', 'SeAuditPrivilege', 'SeChangeNotifyPrivilege', 'SeAssignPrimaryTokenPrivilege', 'SeLoadDriverPrivilege'
    $th = @($can | Where-Object { $co -notcontains $_ }); if ($th.Count) { $dv += & $dat $P 'RequiredPrivileges' 'MultiString' @($co + $th) 'dac quyen cua dich vu' }
    # Dich vu phu thuoc: du RPCSS va http, bo ten khong con ton tai (phan mem da go de lai, gay loi 1068)
    $x = Read-Reg $P 'DependOnService'; $co = @(); if ($x) { $co = @($x.Value | Where-Object { $_ -and $_ -notin 'RPCSS', 'http' -and (Test-Key "$S\$_") }) }
    $du = @('RPCSS'); if (Test-Key "$S\HTTP") { $du += 'http' } else { Log '     Windows thieu dich vu HTTP, tam bo khoi danh sach can co.' 'Yellow' }
    $x2 = @(); if ($x) { $x2 = @($x.Value) }
    if ((@($x2 | Sort-Object) -join '|') -ne (@($du + $co | Sort-Object) -join '|')) { $dv += & $dat $P 'DependOnService' 'MultiString' @($du + $co) 'dich vu can co truoc' }
    foreach ($d in @(@('RpcSs', 2), @('HTTP', 3))) { $x = Read-Reg "$S\$($d[0])" 'Start'; if ($x -and [int]$x.Value -eq 4) { $n += & $dat "$S\$($d[0])" 'Start' 'DWord' $d[1] "bat lai dich vu $($d[0])"; $k = 'demand'; if ($d[1] -eq 2) { $k = 'auto' }; if (Run-Exe (Join-Path $Sys 'sc.exe') @('config', $d[0], 'start=', $k)) { $script:CanKhoiDong = $true } } }
    $x = Read-Reg "$P\Security" 'Security'
    if (-not $x -or -not (Test-Quyen $x.Value)) {
        $sd = [byte[]]@(1, 0, 20, 128, 120, 0, 0, 0, 132, 0, 0, 0, 20, 0, 0, 0, 48, 0, 0, 0, 2, 0, 28, 0, 1, 0, 0, 0, 2, 128, 20, 0, 255, 1, 15, 0, 1, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 2, 0, 72, 0, 3, 0, 0, 0, 0, 0, 20, 0, 141, 1, 2, 0, 1, 1, 0, 0, 0, 0, 0, 5, 11, 0, 0, 0, 0, 0, 24, 0, 255, 1, 15, 0, 1, 2, 0, 0, 0, 0, 0, 5, 32, 0, 0, 0, 32, 2, 0, 0, 0, 0, 20, 0, 253, 1, 2, 0, 1, 1, 0, 0, 0, 0, 0, 5, 18, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 5, 18, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 5, 18, 0, 0, 0); $n += & $dat "$P\Security" 'Security' 'Binary' $sd 'quyen dieu khien dich vu'
        if (-not $mat) { $dl = 'D:(A;;CCLCSWLOCRRC;;;AU)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWRPWPDTLOCRRC;;;SY)'; if (Run-Exe (Join-Path $Sys 'sc.exe') @('sdset', 'Spooler', $dl)) { $script:CanKhoiDong = $true } }
    }
    if ($dv -and -not $mat) {      # bao ngay cho Windows biet, khong phai cho khoi dong lai
        if (Run-Exe (Join-Path $Sys 'sc.exe') @('config', 'Spooler', 'binPath=', '%SystemRoot%\System32\spoolsv.exe', 'start=', 'auto', 'depend=', (@($du + $co) -join '/'), 'obj=', 'LocalSystem')) { $script:CanKhoiDong = $true }
    }
    if ($mat) { $script:CanKhoiDong = $true; Log '     Dich vu Print Spooler da bi xoa, vua tao lai: PHAI khoi dong lai may.' 'Yellow' }

    # 2. Cong in mac dinh: chi them khi Windows co san file cua cong do
    $ap = 'APMon.dll'; if (-not (Test-Path -LiteralPath (Join-Path $Sys $ap))) { $ap = 'WSDMon.dll' }
    foreach ($m in @(@('Local Port', 'localspl.dll', 1), @('Standard TCP/IP Port', 'tcpmon.dll', 1), @('USB Monitor', 'usbmon.dll', 1), @('WSD Port', $ap, 0), @('IppMon', 'IPPMon.dll', 0), @('Appmon', 'AppMon.dll', 0), @('Microsoft Shared Fax Monitor', 'FXSMON.DLL', 0))) {
        if (-not (Test-Path -LiteralPath (Join-Path $Sys $m[1]))) { if ($m[2]) { Log "     Thieu file $($m[1]) cua cong $($m[0]). Chay: sfc /scannow" 'Yellow' }; continue }
        $k = "$Prn\Monitors\$($m[0])"; $x = Read-Reg $k 'Driver'
        if (-not $x -or ($m[2] -and "$($x.Value)" -ne $m[1])) { $n += & $dat $k 'Driver' 'String' $m[1] "cong in $($m[0])" }
        if ($m[1] -eq 'tcpmon.dll') { foreach ($q in @(@('StatusUpdateEnabled', 1), @('StatusUpdateInterval', 10), @('LprAckTimeout', 180))) { if (-not (Read-Reg "$k\Ports" $q[0])) { $n += & $dat "$k\Ports" $q[0] 'DWord' $q[1] "cong in TCP/IP: $($q[0])" } } }
    }
    foreach ($k in @(Get-SubKey "$Prn\Monitors")) {
        $x = Read-Reg "$Prn\Monitors\$k" 'Driver'; if (-not $x) { continue }; $f = "$($x.Value)"; if ($f -notmatch '[\\/]') { $f = Join-Path $Sys $f }
        if (-not (Test-Path -LiteralPath $f)) { Log "     Cong in '$k' mat file $($x.Value). Cai lai driver cua may in do." 'Yellow' }
    }

    # 3. Ket noi may in mang va bo xu ly lenh in
    foreach ($m in @(@('LanMan Print Services', 'win32spl.dll', 'LanMan Print Services'), @('Internet Print Provider', 'inetpp.dll', 'HTTP Print Services'))) {
        if (-not (Test-Path -LiteralPath (Join-Path $Sys $m[1]))) { continue }
        $n += & $dat "$Prn\Providers\$($m[0])" 'Name' 'String' $m[1] "ket noi in $($m[0])"
        if (-not (Read-Reg "$Prn\Providers\$($m[0])" 'DisplayName')) { $n += & $dat "$Prn\Providers\$($m[0])" 'DisplayName' 'String' $m[2] "ten ket noi in $($m[0])" }
    }
    $x = Read-Reg "$Prn\Providers" 'order'; $co = @(); if ($x) { $co = @($x.Value | Where-Object { $_ }) }
    $th = @('LanMan Print Services', 'Internet Print Provider' | Where-Object { $co -notcontains $_ -and (Test-Key "$Prn\Providers\$_") }); if ($th.Count) { $n += & $dat "$Prn\Providers" 'order' 'MultiString' @($th + $co) 'thu tu ket noi in' }
    $mt = @('Windows NT x86', 'W32X86'); if ([Environment]::Is64BitOperatingSystem) { $mt = @('Windows x64', 'x64') }
    if ("$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -ErrorAction SilentlyContinue).PROCESSOR_ARCHITECTURE)" -eq 'ARM64') { $mt = @('Windows ARM64', 'ARM64') }
    $k = "$Prn\Environments\$($mt[0])"; if (-not (Read-Reg $k 'Directory')) { $n += & $dat $k 'Directory' 'String' $mt[1] 'thu muc driver' }
    $n += & $dat "$k\Print Processors\winprint" 'Driver' 'String' 'winprint.dll' 'bo xu ly lenh in winprint'
    if (-not (Test-Path -LiteralPath (Join-Path $Sys "spool\prtprocs\$($mt[1])\winprint.dll"))) { Log '     Thieu file winprint.dll. Chay: sfc /scannow' 'Yellow' }

    # 4. Thu muc chua lenh in
    $x = Read-Reg "$Prn\Printers" 'DefaultSpoolDirectory'; $f = Join-Path "$env:SystemRoot" 'system32\spool\PRINTERS'; $ok = $false
    if ($x -and "$($x.Value)" -ne $f) { $ok = Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables("$($x.Value)")) }
    if (-not $ok) {
        $n += & $dat "$Prn\Printers" 'DefaultSpoolDirectory' 'String' $f 'thu muc chua lenh in'
        $t = Join-Path $Sys 'spool\PRINTERS'; if (-not (Test-Path -LiteralPath $t)) { [void](New-Item -ItemType Directory -Path $t -Force); $n++; Log '     Da tao lai thu muc spool\PRINTERS.' 'Green' }
    }
    if ($n + $dv) { Log "     Da dua $($n + $dv) thiet lap ve chuan Windows." } else { Log '     Cau hinh Print Spooler dang dung chuan, khong phai sua.' }
}
function Undo-All {
    $list = @(Read-Backup)
    if (-not $list.Count) { Log 'Chua co lan sua nao de hoan tac.' 'Yellow'; return }
    $bad = @()
    for ($i = $list.Count - 1; $i -ge 0; $i--) {      # lam nguoc thu tu
        $x = $list[$i]
        try {
            if ($x.T -eq 'V') { try { Set-Service $x.P -StartupType Disabled -ErrorAction Stop } catch { Write-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$($x.P)" 'Start' 'DWord' 4 } }
            elseif ($x.T -eq 'W') { Disable-NetFirewallRule -Name $x.P -ErrorAction Stop }
            elseif ($x.T -eq 'G') { if (Run-Exe 'reg.exe' @('import', $x.P)) { throw 'khong nap lai duoc file .reg' } }
            elseif ($x.T -eq 'Q') { Set-Printer -Name $x.P -PortName $x.V -ErrorAction Stop }
            elseif ($x.T -eq 'B') { Set-CimInstance -InputObject (Find-Wmi $x.P) -Property @{ EnableBIDI = $false } -ErrorAction Stop }
            elseif ($x.T -eq 'M') { Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction Stop | Where-Object { $_.Name -eq $x.P } | Set-CimInstance -Property @{ SNMPEnabled = $true } -ErrorAction Stop }
            elseif ($x.H) { Write-Reg $x.P $x.N $x.K $x.V }
            else { Remove-Reg $x.P $x.N; foreach ($k in @($x.New)) { if ($k -and -not (Remove-EmptyKey $k)) { break } } }
        } catch { $bad = @($x) + $bad; Log "  Khong tra lai duoc $($x.P) $($x.N): $($_.Exception.Message)" 'Yellow' }
    }
    if ($bad.Count) { Write-Reg $Mine 'Backup' 'String' (ConvertTo-Json -InputObject @($bad) -Depth 4 -Compress) } else { Remove-Reg $Mine 'Backup' }
    if (@($list | Where-Object { $_.T -eq 'V' -and $_.P -eq 'Spooler' }).Count) { Log '  Print Spooler tra ve trang thai tat nhu cu.' } else { [void]@(Restart-Spooler $false) }
    if (@($list | Where-Object { $_.P -match 'Services\\Spooler' }).Count) { Log '  Khoi dong lai may de cau hinh dich vu cu co hieu luc.' 'Yellow' }
    Log "Da tra lai $($list.Count - $bad.Count)/$($list.Count) thiet lap nhu truoc khi sua." 'Green'
}

# ---------- Bang chon ----------
$TenCot = @{ 'T' = 'MAY TRAM (may di in nho)'; 'C' = 'MAY CHU (may cam may in)'; '2' = 'CA 2 MAY'; 'M' = 'MAY IN CAM THANG VAO MAY NAY' }
function Get-Nhan($L) { $s = $L.Ma; if ($L.Ghi) { $s += "  ($($L.Ghi))" }; if ($L.Giam) { $s += '  (giam bao mat)' }; return $s }
function Show-Picker($List, [bool]$HasUndo) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        [Windows.Forms.Application]::EnableVisualStyles()
        $f = New-Object Windows.Forms.Form
        $f.Text = 'Sua loi may in - May tinh Tuan Duong'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true; $f.Font = New-Object Drawing.Font('Segoe UI', 10)
        $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $f.Size = New-Object Drawing.Size([math]::Min(1160, $area.Width - 20), [math]::Min(580, $area.Height - 20))
        $tb = New-Object Windows.Forms.TableLayoutPanel; $tb.Dock = 'Fill'; $tb.ColumnCount = 3; $tb.RowCount = 2; [void]$tb.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 100))); [void]$tb.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 96))); $tb.Padding = New-Object Windows.Forms.Padding(8, 0, 8, 0)
        $tip = New-Object Windows.Forms.ToolTip; $box = @(); $cot = 0
        foreach ($c in 'T', 'C', '2', 'M') {
            if ($c -ne 'M') { [void]$tb.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 33.3))) }
            $gb = New-Object Windows.Forms.GroupBox; $gb.Text = $TenCot[$c]; $gb.Dock = 'Fill'
            $p = New-Object Windows.Forms.FlowLayoutPanel; $p.Dock = 'Fill'; $p.FlowDirection = 'TopDown'; $p.WrapContents = $false; $p.AutoScroll = $true; if ($c -eq 'M') { $p.FlowDirection = 'LeftToRight'; $p.WrapContents = $true }
            foreach ($l in @($List | Where-Object { $_.Cot -eq $c })) {
                $k = New-Object Windows.Forms.CheckBox; $k.Text = Get-Nhan $l; $k.AutoSize = $true; $k.Tag = $l; if ($l.Giam) { $k.ForeColor = [Drawing.Color]::Firebrick }
                $tip.SetToolTip($k, "Nguyen nhan: $($l.Vi)"); $p.Controls.Add($k); $box += $k
            }
            $gb.Controls.Add($p); if ($c -eq 'M') { $tb.Controls.Add($gb, 0, 1); $tb.SetColumnSpan($gb, 3) } else { $tb.Controls.Add($gb, $cot, 0); $cot++ }
        }
        $top = New-Object Windows.Forms.Label; $top.Dock = 'Top'; $top.Height = 34; $top.TextAlign = 'MiddleLeft'; $top.Padding = New-Object Windows.Forms.Padding(12, 0, 0, 0)
        $top.Text = 'Tich dung ma loi dang gap. Muc mau do co giam bao mat, chi dung khi can. Gia tri cu duoc luu de hoan tac.'
        $xoa = New-Object Windows.Forms.CheckBox; $xoa.Dock = 'Bottom'; $xoa.Height = 32; $xoa.Padding = New-Object Windows.Forms.Padding(16, 0, 0, 0); $xoa.Text = 'Xoa cac lenh in dang ket'
        $bar = New-Object Windows.Forms.FlowLayoutPanel; $bar.Dock = 'Bottom'; $bar.Height = 56; $bar.FlowDirection = 'RightToLeft'; $bar.Padding = New-Object Windows.Forms.Padding(6)
        $mk = { param($text, $width, $kq) $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.Width = $width; $b.Height = 36; $b.DialogResult = $kq; $b }
        $ok = & $mk 'Sua loi da tich' 150 'OK'; $no = & $mk 'Thoat' 90 'Cancel'
        $kp = & $mk 'Khoi phuc Spooler (3 file + cau hinh)' 280 'Yes'; $ta = & $mk 'Tai 3 file Spooler ve Desktop' 230 'No'; $un = & $mk 'Hoan tac' 110 'Retry'; $un.Enabled = $HasUndo; $dr = & $mk 'Cai driver may in' 170 'Ignore'
        $bar.Controls.AddRange([Windows.Forms.Control[]]@($ok, $no, $kp, $ta, $un, $dr))
        $f.Controls.Add($tb); $f.Controls.Add($top); $f.Controls.Add($xoa); $f.Controls.Add($bar); $f.CancelButton = $no
        $ans = "$($f.ShowDialog())"
        $sel = @($box | Where-Object { $_.Checked } | ForEach-Object { $_.Tag }); $x = [bool]$xoa.Checked; $f.Dispose()
        $do = switch ($ans) { 'OK' { 'sua' } 'Yes' { 'khoiphuc' } 'No' { 'tai' } 'Ignore' { 'driver' } 'Retry' { 'undo' } default { '' } }
        return [pscustomobject]@{ Do = $do; Items = $sel; Xoa = $x }
    } catch { Log "Khong mo duoc bang chon: $($_.Exception.Message)" 'Yellow'; return $null }
}

function Show-May {
    Write-Host ''; Write-Host 'THONG TIN MAY NAY (de so voi may kia):' -ForegroundColor Cyan
    Log "  Ten may: $env:COMPUTERNAME   Windows: $Build.$Ubr"
    $sid = ''; try { $sid = "$(@(Get-LocalUser -ErrorAction Stop)[0].SID.AccountDomainSid)" } catch {}
    if ($sid) { Log "  SID    : $sid"; if ($Build -ge 26100) { Why 'hai may Windows 11 24H2 / 25H2 co SID GIONG NHAU (ghost khong chay Sysprep) se bi Windows chan chia se, sua cac muc tren khong het. Phai chay Sysprep hoac cai lai mot may.' } }
}

function Main {
    Write-Host ''
    Write-Host '=== SUA LOI MAY IN - May tinh Tuan Duong ===' -ForegroundColor Cyan
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    try {      # cua so chay bang tai khoan quan tri khac thi van doc chinh sach cua nguoi dang dung may
        $me = "$([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)"
        $sid = "$(@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | ForEach-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid })[0])"
        if ($sid -and $sid -ne $me) { $script:UserRoot = $sid }
    } catch {}
    foreach ($x in @(Read-Backup)) { [void]$script:Undo.Add($x) }
    $script:CanKhoiDong = $false; $script:XoaLenh = $false
    $list = @(Get-Loi)
    $r = Show-Picker $list ($script:Undo.Count -gt 0)
    if (-not $r) {
        $c = ''; for ($i = 0; $i -lt $list.Count; $i++) { if ($list[$i].Cot -ne $c) { $c = $list[$i].Cot; Log "  $($TenCot[$c])" 'Cyan' }; Write-Host ('  {0,2} = {1}' -f ($i + 1), (Get-Nhan $list[$i])) }
        Log '  X  = Xoa lenh in ket      T = Tai 3 file Spooler ve Desktop      K = Khoi phuc Spooler (3 file + cau hinh)      H = Hoan tac' 'Cyan'
        Log '  D  = Cai driver may in tu trang hang (Canon, HP, Epson, Pantum, Brother, Samsung)' 'Cyan'
        $s = "$(Read-Host 'Go so ma loi, cach nhau dau phay, hoac X / T / K / H / D. Enter = thoat')".Trim().ToUpper()
        $n = @([regex]::Matches($s, '\d+') | ForEach-Object { [int]$_.Value }); $pick = @(for ($i = 0; $i -lt $list.Count; $i++) { if ($n -contains ($i + 1)) { $list[$i] } })
        $do = ''; if ($s -match 'D') { $do = 'driver' } elseif ($s -match 'H') { $do = 'undo' } elseif ($s -match 'T') { $do = 'tai' } elseif ($s -match 'K') { $do = 'khoiphuc' } elseif ($pick.Count -or $s -match 'X') { $do = 'sua' }
        $r = [pscustomobject]@{ Do = $do; Items = $pick; Xoa = ($s -match 'X') }
    }
    Write-Host ''
    if ($r.Do -eq 'driver') { $script:Sang = 'inan'; return }
    if ($r.Do -eq 'undo') { Undo-All; return }
    if ($r.Do -eq 'tai') { Save-Spooler; return }
    if ($r.Do -eq 'khoiphuc') { Restore-Spooler; if ($script:CanKhoiDong) { Log 'Khoi dong lai may de co hieu luc.' 'Yellow' }; return }
    if (-not $r.Do) { Log 'Khong thay doi gi.'; return }
    if (-not @($r.Items).Count -and -not $r.Xoa) { Log 'Chua tich ma loi nao. Bam M de quay lai menu.' 'Yellow'; return }

    $da = @{}; $err = 0
    foreach ($l in $r.Items) {
        Log "$($l.Ma)" 'Cyan'; Why $l.Vi; $bad = 0
        foreach ($v in $l.Viec) {
            if ($da.ContainsKey($v)) { if ($da[$v]) { $bad++ }; continue }      # nhieu ma loi dung chung mot viec
            $da[$v] = $false
            try { & "Do-$v" } catch { $da[$v] = $true; $bad++; Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        }
        if ($bad) { $err++; Log '  [!] Chua lam du' 'Yellow' } else { Log '  [x] Da kiem tra va xu ly' 'Green' }
        if ($l.Kia) { Log "     $($l.Kia)" 'White' }
        Write-Host ''
    }
    if (-not @(Restart-Spooler ([bool]($r.Xoa -or $script:XoaLenh)))[-1]) { $err++ }
    Show-May
    Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan
    if ($err) { Log '  Co muc chua lam duoc, xem dong mau vang o tren.' 'Yellow' } else { Log '  Da xu ly xong tren may nay. Thu in lai, chu y dong huong dan o tung ma loi.' 'Green' }
    if ($script:CanKhoiDong) { Log '  Khoi dong lai may de co hieu luc.' 'Yellow' }
    if (@($r.Items | Where-Object { $_.Giam }).Count) { Log '  Muc da chon co giam bao mat. Khong can nua thi chay lai va bam Hoan tac.' 'Yellow' }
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
$again = ''
if ($script:Sang) {
    try { $again = "$(Invoke-RestMethod "$RawUrl/$script:Sang.ps1" -TimeoutSec 60 -ErrorAction Stop)" } catch { Log 'Khong tai duoc cong cu cai driver may in.' 'Yellow'; Why 'kiem tra mang roi thu lai.' }
    $script:Sang = ''
}
if (-not $again) { $again = Wait-End }
if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
