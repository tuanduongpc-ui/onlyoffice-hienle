# Sua loi chia se thu muc qua mang LAN - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/lan | iex   (hoac chon so 8 trong i/driver)
# Gia tri cu duoc luu lai truoc khi sua, bam Hoan tac de tra ve nhu cu
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/lan.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
if ("$env:TD_MENU" -ne 'tool') { $env:TD_MENU = 'lan' }     # noi quay lai khi bam M

$Build = [Environment]::OSVersion.Version.Build
$Ubr   = 0; try { $Ubr = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).UBR } catch {}
$Mine  = 'HKLM\SOFTWARE\TuanDuongPC\Lan'
$Luu   = Join-Path "$env:ProgramData" 'TuanDuongPC\Lan'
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
# ---------- Ham dung chung voi mayin.ps1 ----------
$Ws  = 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
function Run-Exe([string]$Exe, [string[]]$Arg) {
    # PowerShell 5.1 coi dong chu tren luong loi cua lenh ngoai la loi dung han, nen tra ve ma thoat
    $ErrorActionPreference = 'Continue'; & $Exe @Arg 2>&1 | Out-Null; return $LASTEXITCODE
}
function Get-SubKey([string]$Path) { $r = Split-Reg $Path; $k = $r.Root.OpenSubKey($r.Sub); if (-not $k) { return @() }; try { return @($k.GetSubKeyNames()) } finally { $k.Close() } }
function New-Undo([string]$Type, [string]$Path, [string]$Name, $Value) { Add-Undo ([pscustomobject]@{ T = $Type; P = $Path; N = $Name; H = $true; K = ''; V = $Value; New = @() }) }
function Test-Mien { try { return [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain } catch { return $false } }
function Test-Tcp([string]$Ip, [int]$Port) { $t = New-Object Net.Sockets.TcpClient; try { return ($t.ConnectAsync($Ip, $Port).Wait(3000) -and $t.Connected) } catch { return $false } finally { $t.Dispose() } }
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
function Do-Khach {
    Set-Tweak 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation' 'AllowInsecureGuestAuth' 'DWord' 1
    Set-Tweak $Ws 'AllowInsecureGuestAuth' 'DWord' 1
    if ($Build -ge 26100) { Set-Tweak $Ws 'RequireSecuritySignature' 'DWord' 0 }
    $script:CanKhoiDong = $true; Log '     Da cho phep vao may chu bang tai khoan khach.'
}

function Get-Loi {
    # Cot: T = may truy cap, C = may chia se, 2 = ca hai. Giam: co ha muc bao mat
    [pscustomobject]@{ Ma = "An extended error has occurred"; Cot = 'T'; Giam = $true; Viec = @('NhoCu', 'KySmb'); Ghi = ''
        Vi = 'Windows 11 24H2 bat buoc ky SMB ma may / NAS kia khong ho tro, hoac Windows con nho tai khoan cu da sai.'; Kia = 'Van loi: may kia khong dat mat khau thi chay them muc 0x800704f8. May ghost thi so SID o cuoi bang ket qua.' }
    [pscustomobject]@{ Ma = "0x800704f8 - can't access this shared folder"; Cot = 'T'; Giam = $true; Viec = @('Khach'); Ghi = ''
        Vi = 'Windows chan vao thu muc chia se khong co mat khau (dang nhap khach).'; Kia = 'Cach an toan hon: tao tai khoan chia se co mat khau tren may chia se, roi dung muc Nho tai khoan o cot nay.' }
    [pscustomobject]@{ Ma = 'Nho tai khoan de vao may chia se'; Cot = 'T'; Giam = $false; Viec = @('NhoCu', 'DangNhap'); Ghi = ''
        Vi = 'luu san ten va mat khau cua may chia se, lan sau vao khong hoi nua.'; Kia = '' }
    [pscustomobject]@{ Ma = 'Blank Password Restriction'; Cot = 'C'; Giam = $true; Viec = @('Trong'); Ghi = ''
        Vi = 'tai khoan tren may chia se khong dat mat khau, Windows khong cho dung tai khoan do qua mang.'; Kia = 'Cach an toan hon: dat mat khau cho tai khoan do, hoac tao tai khoan chia se rieng.' }
    [pscustomobject]@{ Ma = 'You do not have permission to access'; Cot = 'C'; Giam = $false; Viec = @('Mang', 'RiengTu', 'Quyen'); Ghi = ''
        Vi = 'thu muc chia se chua cap quyen cho nguoi truy cap (quyen Share hoac quyen Security cua thu muc).'; Kia = 'Van loi: may truy cap dang xuat Windows roi dang nhap lai, de Windows bo ket noi cu.' }
    [pscustomobject]@{ Ma = 'This account is currently disabled'; Cot = 'C'; Giam = $true; Viec = @('Guest'); Ghi = ''
        Vi = 'may truy cap dang vao bang tai khoan Guest, ma Guest tren may chia se dang bi tat.'; Kia = 'May truy cap la Windows 10 / 11 thi chay them muc 0x800704f8. Cach an toan hon: tao tai khoan chia se co mat khau.' }
    [pscustomobject]@{ Ma = 'Tao tai khoan chia se co mat khau'; Cot = 'C'; Giam = $false; Viec = @('Mang', 'RiengTu', 'TaiKhoan'); Ghi = 'nen dung'
        Vi = 'cach an toan nhat, tranh duoc cac loi Blank Password, account disabled va 0x800704f8.'; Kia = 'Sang may truy cap chay muc Nho tai khoan de vao may chia se.' }
    [pscustomobject]@{ Ma = '0x80070035 - The network path was not found'; Cot = '2'; Giam = $false; Viec = @('TuongLua', 'Mang', 'TimMay', 'RiengTu', 'KiemTra'); Ghi = ''
        Vi = 'may nay khong toi duoc may kia: sai ten, khac mang, mang de Public, tuong lua chan, hoac dich vu chia se bi tat.'; Kia = 'Chay muc nay tren CA HAI may.' }
}

function Get-May {
    # Hoi ten may chia se mot lan, dung lai cho cac muc sau
    if ($null -eq $script:May) { $script:May = "$(Read-Host '     Ten hoac dia chi IP cua may chia se (vd 192.168.1.10), Enter = bo qua')".Trim().TrimStart('\').Split('\')[0] }
    if ($script:May -and $script:May -notmatch '^[\w.-]+$') { $script:May = $null; throw 'ten may khong hop le' }
    return $script:May
}

# ---------- May truy cap ----------
function Do-NhoCu {
    $m = Get-May; if (-not $m) { Log '     Khong nhap ten may, bo qua buoc xoa tai khoan da nho.'; return }
    $n = 0
    foreach ($x in @([regex]::Matches("$(& cmdkey.exe /list | Out-String)", 'Domain:target=(\S+)') | ForEach-Object { $_.Groups[1].Value })) {
        if ($x -ne $m -and $x -notlike "$m.*") { continue }
        if (Run-Exe 'cmdkey.exe' @("/delete:$x")) { Log "     Khong xoa duoc tai khoan da nho cho $x" 'Yellow' } else { $n++; Log "     Da xoa tai khoan cu Windows nho cho $x." }
    }
    if (-not $n) { Log "     Windows khong nho tai khoan nao cho $m." }
    [void](Run-Exe 'net.exe' @('use', "\\$m\IPC`$", '/delete', '/y'))
}
function Do-KySmb {
    $x = Read-Reg $Ws 'RequireSecuritySignature'
    if ($Build -ge 26100 -or ($x -and [int]$x.Value)) { Set-Tweak $Ws 'RequireSecuritySignature' 'DWord' 0; $script:CanKhoiDong = $true; Log '     Da bo bat buoc ky SMB o may nay.' }
    else { Log '     May nay khong bat buoc ky SMB, khong can sua.' }
}
function Do-DangNhap {
    if ($script:UserRoot) { throw 'cua so nay chay bang tai khoan quan tri khac nen khong luu duoc cho ban. Vao Control Panel > Credential Manager > Windows Credentials de them tay' }
    $m = Get-May; if (-not $m) { throw 'chua nhap ten may chia se' }
    $u = "$(Read-Host '     Ten tai khoan tren may chia se (vd chiase)')".Trim(); if (-not $u -or $u -match '[\s"/\[\]:;|=,+*?<>]') { throw 'ten tai khoan trong hoac khong hop le' }
    if (-not $u.Contains('\')) { $u = "$m\$u" }
    Log '     Go mat khau roi Enter (Windows khong hien chu khi go):'
    & cmdkey.exe "/add:$m" "/user:$u" /pass | Out-Host
    if ($LASTEXITCODE) { throw 'Windows khong luu duoc tai khoan' }
    New-Undo 'K' $m '' ''; Log "     Da nho tai khoan $u. Mo thu: \\$m" 'Green'
}

# ---------- May chia se ----------
function Do-Trong { Set-Tweak 'HKLM\SYSTEM\CurrentControlSet\Control\Lsa' 'LimitBlankPasswordUse' 'DWord' 0; Log '     Da cho phep tai khoan khong mat khau dang nhap qua mang.' }

function Get-Ten([string]$Sid) { try { return (New-Object Security.Principal.SecurityIdentifier($Sid)).Translate([Security.Principal.NTAccount]).Value } catch { return 'Everyone' } }
function Test-HeThong([string]$Path) {
    # Khong doi quyen Security cua o dia goc va thu muc he thong
    $p = $Path.TrimEnd('\'); if ($p -match '^[A-Za-z]:$') { return $true }
    foreach ($x in $env:SystemRoot, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData) { if ($x -and ($p -eq $x -or $p -like "$x\*")) { return $true } }
    return ($p -eq "$env:SystemDrive\Users")
}
function Grant-Share([string]$Ai) {
    # Cap quyen vao thu muc dang chia se. $Ai rong = hoi
    $ds = @(Get-SmbShare -Special $false -ErrorAction Stop | Where-Object { "$($_.ShareType)" -eq 'FileSystemDirectory' -and $_.Name -ne 'print$' })
    if (-not $ds.Count) { Why 'chuot phai vao thu muc > Properties > Sharing > Advanced Sharing > tich Share this folder, roi chay lai muc nay.'; throw 'may nay chua chia se thu muc nao' }
    Write-Host ''; for ($i = 0; $i -lt $ds.Count; $i++) { Write-Host "       $($i + 1) = $($ds[$i].Name)   ($($ds[$i].Path))" }
    $n = @([regex]::Matches("$(Read-Host '     Go so thu muc can cap quyen, cach nhau dau phay. Enter = bo qua')", '\d+') | ForEach-Object { [int]$_.Value } | Where-Object { $_ -ge 1 -and $_ -le $ds.Count })
    if (-not $n.Count) { throw 'chua chon thu muc nao' }
    if (-not $Ai) { $Ai = "$(Read-Host '     Cap cho tai khoan nao? Enter = moi nguoi vao duoc may nay (Everyone)')".Trim() }
    if ($Ai) { $u = @(Get-LocalUser -ErrorAction Stop | Where-Object { $_.Name -eq $Ai })[0]; if (-not $u) { throw "may nay khong co tai khoan $Ai" }; $sid = "$($u.SID)"; $ten = "$env:COMPUTERNAME\$($u.Name)" }
    else { $sid = 'S-1-1-0'; $ten = Get-Ten $sid }
    $sua = ("$(Read-Host '     Cho phep: Enter = chi xem, S = xem va sua / xoa')".Trim().ToUpper() -eq 'S')
    $loi = 0
    foreach ($k in $n) {
        $s = $ds[$k - 1]
        try {
            New-Undo 'S' $s.Name '' "$($s.SecurityDescriptor)"
            $q = 'Read'; if ($sua) { $q = 'Change' }
            [void](Unblock-SmbShareAccess -Name $s.Name -AccountName $ten -Force -ErrorAction SilentlyContinue)
            [void](Grant-SmbShareAccess -Name $s.Name -AccountName $ten -AccessRight $q -Force -ErrorAction Stop)
            if (Test-HeThong $s.Path) { Log "     $($s.Name): da cap quyen Share. Giu nguyen quyen Security vi day la o dia goc hoac thu muc he thong." 'Yellow'; continue }
            New-Undo 'F' $s.Path '' (Get-Acl -LiteralPath $s.Path -ErrorAction Stop).GetSecurityDescriptorSddlForm('Access')
            $r = 'RX'; if ($sua) { $r = 'M' }
            if (Run-Exe (Join-Path $Sys 'icacls.exe') @($s.Path, '/grant', "*${sid}:(OI)(CI)$r", '/C', '/Q')) { throw 'khong doi duoc quyen Security cua mot so file' }
            Log "     $($s.Name): da cap quyen cho $ten." 'Green'
        } catch { $loi++; Log "     $($s.Name): $($_.Exception.Message)" 'Yellow' }
    }
    if ($loi) { throw 'co thu muc chua cap duoc quyen' }
}
function Do-Quyen { Grant-Share '' }

function Read-CamMang {
    # Danh sach tai khoan bi cam vao qua mang (Deny access to this computer from the network)
    $f = Join-Path $env:TEMP "td_quyen_$PID.inf"
    try {
        if ((Run-Exe (Join-Path $Sys 'secedit.exe') @('/export', '/cfg', $f, '/areas', 'USER_RIGHTS', '/quiet')) -or -not (Test-Path -LiteralPath $f)) { throw 'khong doc duoc chinh sach dang nhap qua mang' }
        return [regex]::Match([IO.File]::ReadAllText($f), '(?m)^SeDenyNetworkLogonRight\s*=\s*([^\r\n]*)').Groups[1].Value.Trim()
    } finally { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
}
function Set-CamMang([string]$Ds) {
    $f = Join-Path $env:TEMP "td_quyen_$PID.inf"; $db = Join-Path $env:TEMP "td_quyen_$PID.sdb"
    try {
        [IO.File]::WriteAllText($f, "[Unicode]`r`nUnicode=yes`r`n[Version]`r`nsignature=`"`$CHICAGO`$`"`r`nRevision=1`r`n[Privilege Rights]`r`nSeDenyNetworkLogonRight = $Ds`r`n", [Text.Encoding]::Unicode)
        if (Run-Exe (Join-Path $Sys 'secedit.exe') @('/configure', '/db', $db, '/cfg', $f, '/areas', 'USER_RIGHTS', '/quiet')) { throw 'khong ghi duoc chinh sach dang nhap qua mang' }
    } finally { Remove-Item -LiteralPath $f, $db -Force -ErrorAction SilentlyContinue }
}
function Do-Guest {
    $g = @(Get-LocalUser -ErrorAction Stop | Where-Object { "$($_.SID)" -like '*-501' })[0]; if (-not $g) { throw 'may khong co tai khoan Guest' }
    if ($g.Enabled) { Log '     Tai khoan Guest dang bat san.' } else { New-Undo 'A' $g.Name '' ''; Enable-LocalUser -Name $g.Name -ErrorAction Stop; Log '     Da bat tai khoan Guest (chi dung de vao qua mang).' }
    $cu = @(Read-CamMang)[-1]; $ds = @("$cu".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $con = @($ds | Where-Object { $_ -ne $g.Name -and $_ -ne "*$($g.SID)" -and $_ -ne '*S-1-5-32-546' })
    if ($con.Count -ne $ds.Count) { New-Undo 'D' 'SeDenyNetworkLogonRight' '' "$cu"; Set-CamMang ($con -join ','); Log '     Da bo Guest khoi danh sach cam vao qua mang.' }
}
function Do-TaiKhoan {
    $u = "$(Read-Host '     Ten tai khoan chia se, Enter = chiase')".Trim(); if (-not $u) { $u = 'chiase' }
    if ($u -notmatch '^[A-Za-z0-9._-]{1,20}$') { throw 'ten chi gom chu khong dau, so, dau cham, gach, toi da 20 ky tu' }
    if (@(Get-LocalUser -ErrorAction Stop | Where-Object { $_.Name -eq $u }).Count) { Log "     Tai khoan $u da co, dung lai va giu nguyen mat khau." }
    else {
        $a = Read-Host '     Dat mat khau' -AsSecureString; $b = Read-Host '     Go lai mat khau' -AsSecureString
        $x = (New-Object Net.NetworkCredential('', $a)).Password
        if (-not $x) { throw 'mat khau khong duoc de trong' }
        if ($x -cne (New-Object Net.NetworkCredential('', $b)).Password) { throw 'hai lan go mat khau khong giong nhau' }
        # Khong cho vao nhom Users nen khong hien o man hinh dang nhap, chi dung de vao qua mang
        [void](New-LocalUser -Name $u -Password $a -PasswordNeverExpires -AccountNeverExpires -Description 'Chi dung de vao thu muc chia se' -ErrorAction Stop)
        New-Undo 'U' $u '' ''; Log "     Da tao tai khoan $u." 'Green'
    }
    Grant-Share $u
}

# ---------- 0x80070035 ----------
function Do-TimMay {
    foreach ($n in 'fdPHost', 'FDResPub') { try { $s = Get-Service $n -ErrorAction Stop; if ("$($s.StartType)" -ne 'Automatic') { New-Undo 'V' $n '' "$($s.StartType)"; Set-Service $n -StartupType Automatic -ErrorAction Stop } } catch { Log "     $($_.Exception.Message)" 'Yellow' } }
    foreach ($n in 'SSDPSRV', 'upnphost', 'lmhosts') { try { Set-Dv $n 'Manual' } catch { Log "     $($_.Exception.Message)" 'Yellow' } }
    try {
        $r = @(Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' -ErrorAction Stop | Where-Object { "$($_.Profile)" -match 'Private' -and "$($_.Profile)" -notmatch 'Public|Any' -and "$($_.Enabled)" -eq 'False' })
        foreach ($x in $r) { New-Undo 'W' $x.Name '' ''; Enable-NetFirewallRule -Name $x.Name -ErrorAction Stop }
        if ($r.Count) { Log '     Da mo Network Discovery trong tuong lua cho mang Private.' }
    } catch { Log "     Khong mo duoc Network Discovery: $($_.Exception.Message)" 'Yellow' }
    # Card mang bi bo tich Client for Microsoft Networks / File and Printer Sharing
    try {
        foreach ($x in @(Get-NetAdapterBinding -ErrorAction Stop | Where-Object { $_.ComponentID -in 'ms_msclient', 'ms_server' -and -not $_.Enabled })) {
            New-Undo 'E' $x.Name $x.ComponentID ''; Enable-NetAdapterBinding -Name $x.Name -ComponentID $x.ComponentID -ErrorAction Stop; Log "     Card $($x.Name): da tich lai $($x.DisplayName)."
        }
    } catch { Log "     Khong kiem tra duoc card mang: $($_.Exception.Message)" 'Yellow' }
    $k = 'HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces'; $nb = 0
    foreach ($i in @(Get-SubKey $k)) { $x = Read-Reg "$k\$i" 'NetbiosOptions'; if ($x -and [int]$x.Value -eq 2) { Set-Tweak "$k\$i" 'NetbiosOptions' 'DWord' 0; $nb++ } }
    if ($nb) { $script:CanKhoiDong = $true; Log '     Da bat lai NetBIOS de tim may theo ten.' }
    $x = Read-Reg 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'SMB2'
    if ($x -and [int]$x.Value -eq 0) { Set-Tweak 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'SMB2' 'DWord' 1; $script:CanKhoiDong = $true; Log '     Da bat lai SMB2 / SMB3.' }
}
function Do-RiengTu {
    foreach ($p in @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object { "$($_.NetworkCategory)" -eq 'Public' })) {
        if ("$(Read-Host "     Mang '$($p.Name)' dang de Public. Day la mang nha / cua hang cua ban? C = doi sang Private, Enter = giu nguyen")".Trim().ToUpper() -ne 'C') { Log '     Giu nguyen Public, may khac se khong vao duoc may nay.' 'Yellow'; continue }
        New-Undo 'P' "$($p.InterfaceAlias)" '' ''; Set-NetConnectionProfile -InterfaceAlias $p.InterfaceAlias -NetworkCategory Private -ErrorAction Stop; Log "     Da doi mang '$($p.Name)' sang Private." 'Green'
    }
}
function Do-KiemTra {
    $m = Get-May; if (-not $m) { Log '     Khong nhap ten may nen khong thu ket noi (dung neu may nay la may chia se).'; return }
    $ip = ''; try { $ip = "$(@([Net.Dns]::GetHostAddresses($m) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0])" } catch {}
    if (-not $ip) { Why "may nay khong tim ra ten $m. Kiem tra ten, hoac dung dia chi IP: tren may chia se go ipconfig, xem dong IPv4 Address."; throw "khong tim thay may $m" }
    if (Test-Tcp $ip 445) { Log "     Ket noi duoc toi $m ($ip), cong 445 mo. Mo thu: \\$ip" 'Green'; return }
    $cung = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { "$($_.IPAddress)".Split('.')[0..2] -join '.' -eq ($ip.Split('.')[0..2] -join '.') }).Count
    if (-not $cung) { Why "hai may khac lop mang (may kia la $ip). Cho ca hai vao cung mot modem / Wi-Fi, khong dung Wi-Fi khach." }
    else { Why 'may kia dang tat / ngu, mang de Public, tuong lua hoac phan mem diet virus chan. Chay muc nay tren may kia. May hoac NAS rat cu chi co SMB1 thi nen nang cap.' }
    throw "khong ket noi duoc toi $m ($ip) cong 445"
}

# ---------- Hoan tac ----------
function Undo-All {
    $list = @(Read-Backup)
    if (-not $list.Count) { Log 'Chua co lan sua nao de hoan tac.' 'Yellow'; return }
    $bad = @()
    for ($i = $list.Count - 1; $i -ge 0; $i--) {      # lam nguoc thu tu
        $x = $list[$i]
        try {
            switch -CaseSensitive ("$($x.T)") {
                'V' { try { Set-Service $x.P -StartupType $x.V -ErrorAction Stop } catch { if ($x.V -ne 'Disabled') { throw }; Write-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$($x.P)" 'Start' 'DWord' 4 } }
                'W' { Disable-NetFirewallRule -Name $x.P -ErrorAction Stop }
                'K' { [void](Run-Exe 'cmdkey.exe' @("/delete:$($x.P)")) }
                'S' { if (@(Get-SmbShare -Name $x.P -ErrorAction SilentlyContinue).Count) { [void](Set-SmbShare -Name $x.P -SecurityDescriptor $x.V -Force -ErrorAction Stop) } }
                'F' { if (Test-Path -LiteralPath $x.P) { $d = New-Object Security.AccessControl.DirectorySecurity; $d.SetSecurityDescriptorSddlForm($x.V, 'Access'); [IO.Directory]::SetAccessControl($x.P, $d) } }
                'A' { Disable-LocalUser -Name $x.P -ErrorAction Stop }
                'D' { Set-CamMang "$($x.V)" }
                'U' { if (@(Get-LocalUser -ErrorAction Stop | Where-Object { $_.Name -eq $x.P }).Count) { Remove-LocalUser -Name $x.P -ErrorAction Stop } }
                'E' { Disable-NetAdapterBinding -Name $x.P -ComponentID $x.N -ErrorAction Stop }
                'P' { Set-NetConnectionProfile -InterfaceAlias $x.P -NetworkCategory Public -ErrorAction Stop }
                default { if ($x.H) { Write-Reg $x.P $x.N $x.K $x.V } else { Remove-Reg $x.P $x.N; foreach ($k in @($x.New)) { if ($k -and -not (Remove-EmptyKey $k)) { break } } } }
            }
        } catch { $bad = @($x) + $bad; Log "  Khong tra lai duoc $($x.P) $($x.N): $($_.Exception.Message)" 'Yellow' }
    }
    if ($bad.Count) { Write-Reg $Mine 'Backup' 'String' (ConvertTo-Json -InputObject @($bad) -Depth 4 -Compress) } else { Remove-Reg $Mine 'Backup' }
    Log "Da tra lai $($list.Count - $bad.Count)/$($list.Count) thiet lap nhu truoc khi sua. Khoi dong lai may de co hieu luc day du." 'Green'
}

# ---------- Bang chon ----------
$TenCot = @{ 'T' = 'MAY TRUY CAP (may bao loi)'; 'C' = 'MAY CHIA SE (may chua thu muc)'; '2' = 'CA 2 MAY' }
function Get-Nhan($L) { $s = $L.Ma; if ($L.Ghi) { $s += "  ($($L.Ghi))" }; if ($L.Giam) { $s += '  (giam bao mat)' }; return $s }
function Show-Picker($List, [bool]$HasUndo) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        [Windows.Forms.Application]::EnableVisualStyles()
        $f = New-Object Windows.Forms.Form
        $f.Text = 'Sua loi chia se mang LAN - May tinh Tuan Duong'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true; $f.Font = New-Object Drawing.Font('Segoe UI', 10)
        $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $f.Size = New-Object Drawing.Size([math]::Min(1220, $area.Width - 20), [math]::Min(360, $area.Height - 20))
        $tb = New-Object Windows.Forms.TableLayoutPanel; $tb.Dock = 'Fill'; $tb.ColumnCount = 3; $tb.RowCount = 1; $tb.Padding = New-Object Windows.Forms.Padding(8, 0, 8, 0)
        $tip = New-Object Windows.Forms.ToolTip; $box = @(); $cot = 0
        foreach ($c in 'T', 'C', '2') {
            [void]$tb.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 33.3)))
            $gb = New-Object Windows.Forms.GroupBox; $gb.Text = $TenCot[$c]; $gb.Dock = 'Fill'
            $p = New-Object Windows.Forms.FlowLayoutPanel; $p.Dock = 'Fill'; $p.FlowDirection = 'TopDown'; $p.WrapContents = $false; $p.AutoScroll = $true
            foreach ($l in @($List | Where-Object { $_.Cot -eq $c })) {
                $k = New-Object Windows.Forms.CheckBox; $k.Text = Get-Nhan $l; $k.AutoSize = $true; $k.Tag = $l; if ($l.Giam) { $k.ForeColor = [Drawing.Color]::Firebrick }
                $tip.SetToolTip($k, "Nguyen nhan: $($l.Vi)"); $p.Controls.Add($k); $box += $k
            }
            $gb.Controls.Add($p); $tb.Controls.Add($gb, $cot, 0); $cot++
        }
        $top = New-Object Windows.Forms.Label; $top.Dock = 'Top'; $top.Height = 34; $top.TextAlign = 'MiddleLeft'; $top.Padding = New-Object Windows.Forms.Padding(12, 0, 0, 0)
        $top.Text = 'Tich dung loi dang gap. Muc mau do co giam bao mat, chi dung trong mang nha / cua hang. Tool se hoi them o cua so den.'
        $bar = New-Object Windows.Forms.FlowLayoutPanel; $bar.Dock = 'Bottom'; $bar.Height = 56; $bar.FlowDirection = 'RightToLeft'; $bar.Padding = New-Object Windows.Forms.Padding(6)
        $mk = { param($text, $width, $kq) $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.Width = $width; $b.Height = 36; $b.DialogResult = $kq; $b }
        $ok = & $mk 'Sua loi da tich' 150 'OK'; $no = & $mk 'Thoat' 90 'Cancel'; $un = & $mk 'Hoan tac' 110 'Retry'; $un.Enabled = $HasUndo
        $bar.Controls.AddRange([Windows.Forms.Control[]]@($ok, $no, $un))
        $f.Controls.Add($tb); $f.Controls.Add($top); $f.Controls.Add($bar); $f.CancelButton = $no
        $ans = "$($f.ShowDialog())"
        $sel = @($box | Where-Object { $_.Checked } | ForEach-Object { $_.Tag }); $f.Dispose()
        $do = switch ($ans) { 'OK' { 'sua' } 'Retry' { 'undo' } default { '' } }
        return [pscustomobject]@{ Do = $do; Items = $sel }
    } catch { Log "Khong mo duoc bang chon: $($_.Exception.Message)" 'Yellow'; return $null }
}

function Show-May {
    Write-Host ''; Write-Host 'THONG TIN MAY NAY (de so voi may kia):' -ForegroundColor Cyan
    Log "  Ten may: $env:COMPUTERNAME   Windows: $Build.$Ubr"
    try { Log "  Dia chi: $((@(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop | Where-Object { "$($_.IPAddress)" -notmatch '^(127|169\.254)\.' } | ForEach-Object { "\\$($_.IPAddress)" })) -join '   ')" } catch {}
    $sid = ''; try { $sid = "$(@(Get-LocalUser -ErrorAction Stop)[0].SID.AccountDomainSid)" } catch {}
    if ($sid) { Log "  SID    : $sid"; if ($Build -ge 26100) { Why 'hai may Windows 11 24H2 / 25H2 co SID GIONG NHAU (ghost khong chay Sysprep) se bi Windows chan chia se, sua cac muc tren khong het. Phai chay Sysprep hoac cai lai mot may.' } }
}

function Main {
    Write-Host ''
    Write-Host '=== SUA LOI CHIA SE MANG LAN - May tinh Tuan Duong ===' -ForegroundColor Cyan
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    try {
        $me = "$([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)"
        $sid = "$(@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | ForEach-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid })[0])"
        if ($sid -and $sid -ne $me) { $script:UserRoot = $sid }
    } catch {}
    foreach ($x in @(Read-Backup)) { [void]$script:Undo.Add($x) }
    $script:CanKhoiDong = $false; $script:May = $null
    $list = @(Get-Loi)
    $r = Show-Picker $list ($script:Undo.Count -gt 0)
    if (-not $r) {
        $c = ''; for ($i = 0; $i -lt $list.Count; $i++) { if ($list[$i].Cot -ne $c) { $c = $list[$i].Cot; Log "  $($TenCot[$c])" 'Cyan' }; Write-Host ('  {0,2} = {1}' -f ($i + 1), (Get-Nhan $list[$i])) }
        $s = "$(Read-Host 'Go so loi, cach nhau dau phay. H = hoan tac, Enter = thoat')".Trim().ToUpper()
        $n = @([regex]::Matches($s, '\d+') | ForEach-Object { [int]$_.Value }); $pick = @(for ($i = 0; $i -lt $list.Count; $i++) { if ($n -contains ($i + 1)) { $list[$i] } })
        $do = ''; if ($s -match 'H') { $do = 'undo' } elseif ($pick.Count) { $do = 'sua' }
        $r = [pscustomobject]@{ Do = $do; Items = $pick }
    }
    Write-Host ''
    if ($r.Do -eq 'undo') { Undo-All; return }
    if (-not $r.Do) { Log 'Khong thay doi gi.'; return }
    if (-not @($r.Items).Count) { Log 'Chua tich loi nao. Bam M de quay lai menu.' 'Yellow'; return }

    $mien = Test-Mien; $da = @{}; $err = 0
    foreach ($l in $r.Items) {
        Log "$($l.Ma)" 'Cyan'; Why $l.Vi; $bad = 0
        if ($l.Giam -and $mien) { $err++; Log '  [!] Bo qua: may nay thuoc mang cong ty (domain).' 'Yellow'; Why 'chinh sach bao mat do quan tri mang dat, nho quan tri mang xu ly.'; Write-Host ''; continue }
        foreach ($v in $l.Viec) {
            if ($da.ContainsKey($v)) { if ($da[$v]) { $bad++ }; continue }      # nhieu loi dung chung mot viec
            $da[$v] = $false
            try { & "Do-$v" } catch { $da[$v] = $true; $bad++; Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        }
        if ($bad) { $err++; Log '  [!] Chua lam du' 'Yellow' } else { Log '  [x] Da kiem tra va xu ly' 'Green' }
        if ($l.Kia) { Log "     $($l.Kia)" 'White' }
        Write-Host ''
    }
    Show-May
    Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan
    if ($err) { Log '  Co muc chua lam duoc, xem dong mau vang o tren.' 'Yellow' } else { Log '  Da xu ly xong tren may nay. Thu mo lai thu muc chia se.' 'Green' }
    if ($script:CanKhoiDong) { Log '  Khoi dong lai may de co hieu luc.' 'Yellow' }
    if (-not $mien -and @($r.Items | Where-Object { $_.Giam }).Count) { Log '  Muc da chon co giam bao mat. Khong can nua thi chay lai va bam Hoan tac.' 'Yellow' }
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
