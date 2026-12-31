# Cai driver may in tu trang hang: Canon, HP, Epson, Pantum, Brother, Samsung - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/inan | iex   (hoac bam Cai driver may in trong menu 7)
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/inan.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
if ("$env:TD_MENU" -notin 'tool', 'mayin') { $env:TD_MENU = 'inan' }     # noi quay lai khi bam M

function Log([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }
function Why([string]$Text) { Write-Host "        Giai thich: $Text" -ForegroundColor Cyan }

$Agent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36'
$Work  = Join-Path $env:SystemRoot ('Temp\td_in_' + [guid]::NewGuid().ToString('N'))      # chi admin ghi duoc
$Sys   = Join-Path "$env:SystemRoot" 'System32'
$Arch  = "$env:PROCESSOR_ARCHITECTURE"; $ProgressPreference = 'SilentlyContinue'

# ---------- Cac hang ----------
# Ky: nguoi ky hop le. Web: ten mien chinh hang, de biet file nguoi dung tai co dung tu hang khong
$Hang = @{
    'HP'      = @{ Ky = 'HP Inc|Hewlett[- ]Packard|Microsoft Windows Hardware'; Web = 'hp\.com';                       Trang = 'https://support.hp.com/us-en/drivers/printers' }
    'Samsung' = @{ Ky = 'Samsung|HP Inc|Hewlett[- ]Packard|Microsoft Windows Hardware'; Web = 'hp\.com|samsung\.com';  Trang = 'https://support.hp.com/us-en/drivers/printers' }
    'Canon'   = @{ Ky = 'Canon|Microsoft Windows Hardware'; Web = 'canon|c-wss\.com|canon\.com|canon-asia\.com';      Trang = 'https://vn.canon/vi/support/download' }
    'Epson'   = @{ Ky = 'Epson|Microsoft Windows Hardware'; Web = 'epson\.(com|net|com\.vn|co\.jp|com\.sg|eu)';       Trang = 'https://www.epson.com.vn/search?q={0}' }
    'Brother' = @{ Ky = 'Brother|Microsoft Windows Hardware'; Web = 'brother\.(com|com\.vn|co\.jp)';                 Trang = 'https://support.brother.com/g/b/midlink.aspx?c=vn&lang=en&content=dl' }
    'Pantum'  = @{ Ky = 'Pantum|Zhuhai|Seine|Microsoft Windows Hardware'; Web = 'pantum\.(com|cn)';                   Trang = 'https://global.pantum.com/search/download-driver/?s={0}' }
}
$MaUsb = @{ '03F0' = 'HP'; '04A9' = 'Canon'; '04B8' = 'Epson'; '04F9' = 'Brother'; '04E8' = 'Samsung'; '232B' = 'Pantum' }
# Driver dung chung cua HP, ban co chu ky Microsoft nen cai khong bi hoi. Chi cho may hieu PCL
$HpChung = @('https://ftp.hp.com/pub/softlib/software13/printers/UPD/upd-pcl6-win10-x64-8.2.0.26778.zip', 'https://ftp.hp.com/pub/softlib/software13/printers/UPD/upd-pcl6-x64-7.9.0.26347.zip')
$Hp1020  = 'https://ftp.hp.com/pub/softlib/software12/COL22237/bi-101596-3/lj1018_1020_1022-HB-pnp-win64-en.exe'
$SsChung = 'https://ftp.hp.com/pub/softlib/software13/printers/SS/SL-M3370FD/SamsungUniversalPrintDriver3_V3.00.16.0101.01.exe'

function Get-HangMay([string]$T) {
    # Tach hang va ma may tu ten bat ky, vd CANONLBP2900, HEWLETT-PACKARDHP_LASERJET_P2055DN, Brother HL-L2321D series
    $t = $T.Replace('_', ' ').Trim(); $h = ''
    foreach ($k in 'Samsung', 'Canon', 'Epson', 'Brother', 'Pantum') { if ($t -match $k) { $h = $k; break } }
    if (-not $h -and $t -match 'Hewlett|\bHP|LaserJet|DeskJet|OfficeJet|Smart ?Tank|Ink ?Tank') { $h = 'HP' }
    $s = $t -replace '(?i)Hewlett-?Packard|Samsung|Canon|Seiko|Epson|Brother|Pantum', ' ' -replace '(?i)^(\s*HP)+(?=[\s_])', ' '
    $m = [regex]::Match($s, '(?i)(?<![A-Z0-9])(?:(?:HL|DCP|MFC|FAX|SL|SCX|CLP|CLX|ML|LBP|MF|TS|TR|MG|MP|IP|IX|GM?|E|WF|ET|XP|BP|CP|CM|BM|LQ|PLQ)-?)?[A-Z]{0,2}\d{3,5}[A-Z]{0,4}(?![A-Z0-9])')
    $ma = $m.Value.ToUpper(); if (-not $ma) { $ma = [regex]::Match($s, '(?i)[A-Z]{0,5}-?\d{3,5}[A-Z]{0,4}').Value.ToUpper() }
    return [pscustomobject]@{ Hang = $h; Ma = $ma; Ten = ($t -replace '(?i)^(Hewlett-?Packard ?HP|HPHP)', 'HP' -replace '(?i)^(Samsung|Canon|Epson|Brother|Pantum)(?=\S)', '$1 ' -replace '\s+', ' ') }
}

function Get-MayIn {
    # May in USB dang cam. USBPRINT la may da duoc nhan la may in, USB\VID la may Windows chua biet la gi
    $all = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop); $co = @(Get-Printer -ErrorAction SilentlyContinue)
    $ds = @(foreach ($d in $all) {
        if ("$($d.PNPDeviceID)" -notlike 'USBPRINT\*') { continue }
        $g = "$($d.PNPDeviceID)".Split('\'); $x = Get-HangMay $g[1]; $cong = [regex]::Match($g[-1], 'USB\d{3}$', 'IgnoreCase').Value.ToUpper()
        $p = @($co | Where-Object { $cong -and $_.PortName -eq $cong })[0]
        [pscustomobject]@{ Hang = $x.Hang; Ma = $x.Ma; Ten = $x.Ten; Id = "$($d.PNPDeviceID)"; Ids = @(@($d.HardwareID) + @($d.CompatibleID) | Where-Object { $_ }); Loi = [int]$d.ConfigManagerErrorCode; Cong = $cong; Ip = ''; In = $(if ($p) { $p.Name } else { '' }) }
    })
    if ($ds.Count) { return $ds }
    foreach ($d in $all) {
        $m = [regex]::Match("$($d.PNPDeviceID)", '^USB\\VID_([0-9A-F]{4})', 'IgnoreCase'); if (-not $m.Success) { continue }
        $h = $MaUsb[$m.Groups[1].Value.ToUpper()]; if (-not $h -or ("$(@($d.CompatibleID) -join ' ')" -notmatch 'Class_07')) { continue }
        $x = Get-HangMay "$h $($d.Name)"
        [pscustomobject]@{ Hang = $h; Ma = $x.Ma; Ten = "$h $($d.Name)"; Id = "$($d.PNPDeviceID)"; Ids = @(); Loi = [int]$d.ConfigManagerErrorCode; Cong = ''; Ip = ''; In = '' }
        break
    }
}

function Test-Cong([string]$Ip, [int]$Port) { $t = New-Object Net.Sockets.TcpClient; try { return ($t.ConnectAsync($Ip, $Port).Wait(3000) -and $t.Connected) } catch { return $false } finally { $t.Dispose() } }
function Get-TenSnmp([string]$Ip, [int]$Port = 161) {
    # Hoi ten may in mang bang SNMP (hrDeviceDescr)
    $oid = [byte[]](0x2B, 6, 1, 2, 1, 0x19, 3, 2, 1, 3, 1)
    [byte[]]$goi = [byte[]](0x30, 0x2C, 2, 1, 0, 4, 6) + [Text.Encoding]::ASCII.GetBytes('public') + [byte[]](0xA0, 0x1F, 2, 4, 1, 2, 3, 4, 2, 1, 0, 2, 1, 0, 0x30, 0x11, 0x30, 0x0F, 6, 0x0B) + $oid + [byte[]](5, 0)
    $u = New-Object Net.Sockets.UdpClient
    try {
        $u.Client.ReceiveTimeout = 2500; $u.Connect($Ip, $Port); [void]$u.Send($goi, $goi.Length)
        $e = New-Object Net.IPEndPoint ([Net.IPAddress]::Any), 0; $r = $u.Receive([ref]$e)
        $i = [BitConverter]::ToString($r).IndexOf([BitConverter]::ToString($oid)); if ($i -lt 0) { return '' }
        $i = [int]($i / 3) + $oid.Length; if ($r[$i] -ne 4 -or $r[$i + 1] -ge 128) { return '' }
        return ([Text.Encoding]::ASCII.GetString($r, $i + 2, $r[$i + 1]) -replace '[^\x20-\x7E]', '').Trim()
    } catch { return '' } finally { $u.Close() }
}

# ---------- Tai, kiem tra, cai ----------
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
function Get-Goi([string]$Url, [string]$Ten) {
    [void](New-Item -ItemType Directory -Path $Work -Force); $f = Join-Path $Work $Ten
    Log "     Tai tu: $(([uri]$Url).Host)"
    try { Save-File $Url $f; return $f } catch { Write-Host ''; $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }; Log "     Tai loi: $m" 'Yellow'; Why 'mang chap chon, hoac hang vua doi link.'; return '' }
}
function Test-Ky([string]$Path, [string]$H, [bool]$TuHang) {
    # File chay phai co chu ky cua hang. Driver cu cua hang co khi khong ky: chi cho qua khi tai dung tu trang hang va nguoi dung dong y
    $s = Get-AuthenticodeSignature -LiteralPath $Path; $ai = "$($s.SignerCertificate.Subject)"; $ten = [regex]::Match($ai, 'CN="?([^",]+)').Groups[1].Value
    if ("$($s.Status)" -eq 'Valid' -and $ai -match $Hang[$H].Ky) { Log "     Chu ky so hop le: $ten"; return $true }
    if ("$($s.Status)" -eq 'HashMismatch') { Log '     File bi hong hoac bi sua sau khi hang ky, khong dung.' 'Red'; return $false }
    if ("$($s.Status)" -eq 'Valid') { Log "     File ky boi: $ten, khong phai ten $H." 'Yellow' } else { Log '     File khong co chu ky so hop le.' 'Yellow' }
    if (-not $TuHang) { Log '     Khong ro file tai tu dau, khong cai.' 'Red'; Why 'nhieu trang driver gia mao kem ma doc. Hay tai tu trang hang ma tool da mo.'; return $false }
    Why 'file tai dung tu may chu cua hang, bo cai doi cu thuong khong co chu ky.'
    return ("$(Read-Host '     Van cai? Go C roi Enter de dong y, Enter de bo qua')".Trim().ToUpper() -eq 'C')
}
function Run-Cai([string]$File, [string]$Goi) {
    Log "     Dang mo bo cai. $Goi" 'White'
    $p = Start-Process $File -WorkingDirectory (Split-Path -Parent $File) -PassThru; $null = $p.Handle; $p.WaitForExit()
    # Bo cai kieu tu giai nen (Canon, HP cu): thoat ngay, de lai thu muc co Setup.exe
    $s = @(Get-ChildItem -LiteralPath (Split-Path -Parent $File) -Recurse -Depth 5 -File -Filter 'setup.exe' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $File -and $_.CreationTime -ge $script:Luc } | Sort-Object { $_.FullName.Split('\').Count }, { $_.FullName -notmatch $(if ([Environment]::Is64BitOperatingSystem) { 'x64|64' } else { '32|x86' }) })[0]
    if ($s) { Log "     Goi vua giai nen, chay tiep: $($s.Name)"; $p = Start-Process $s.FullName -WorkingDirectory $s.DirectoryName -PassThru; $null = $p.Handle; $p.WaitForExit() }
}
function Test-Inf([string]$Path, $Ids) {
    $b = [IO.File]::ReadAllBytes($Path); $t = [Text.Encoding]::Default.GetString($b); if ($t.IndexOf([char]0) -ge 0) { $t = [Text.Encoding]::Unicode.GetString($b) }
    if ($t -notmatch '(?im)^\s*Class\s*=\s*"?Printer\b' -or $t -notmatch $(if ($Arch -eq 'AMD64') { 'NTamd64' } else { 'NTx86' })) { return $false }
    if ($null -eq $Ids) { return $true }
    foreach ($i in $Ids) { if ($t -match ('(?i)(?<![\w\\])' + [regex]::Escape($i) + '(?![\w&])')) { return $true } }
    return $false
}
function Add-Inf([string]$Path) {
    $o = (& (Join-Path $Sys 'pnputil.exe') /add-driver $Path /install | Out-String).Trim(); $c = $LASTEXITCODE
    if ($c -in 0, 259, 3010, 1641) { if ($c -in 3010, 1641) { $script:KhoiDong = $true }; return $true }
    Log "     Windows khong nhan goi driver (ma $c)." 'Yellow'; Why (@($o -split "`r?`n" | Where-Object { $_ })[-1]); return $false
}

function Install-HpChung($M) {
    # USB: chi cai khi ma cua may co trong goi. Mang: tao cong IP roi them may in
    if ($Arch -ne 'AMD64') { Log '     Goi dung chung cua HP trong tool chi co ban 64-bit.' 'Yellow'; return $false }
    if ($M.Id -and "$($M.Ids -join ' ')" -notmatch 'PCL|PDL') { Log '     May nay khong hieu ngon ngu PCL, khong dung duoc driver chung cua HP.'; return $false }
    $z = ''; foreach ($u in $HpChung) { $z = @(Get-Goi $u 'hp_upd.zip')[-1]; if ($z) { break } }; if (-not $z) { return $false }
    $d = Join-Path $Work 'hp_upd'; Expand-Archive -LiteralPath $z -DestinationPath $d -Force
    $ids = $null; if ($M.Id) { $ids = $M.Ids }
    $inf = @(Get-ChildItem -LiteralPath $d -Recurse -File -Filter '*.inf' | Where-Object { Test-Inf $_.FullName $ids })[0]
    if (-not $inf) { Log '     Driver chung cua HP khong co ma cua may nay.' 'Yellow'; return $false }
    $cat = @(Get-ChildItem -LiteralPath $inf.DirectoryName -File -Filter '*.cat')
    if (-not $cat.Count -or @($cat | Where-Object { $k = Get-AuthenticodeSignature -LiteralPath $_.FullName; "$($k.Status)" -ne 'Valid' -or "$($k.SignerCertificate.Subject)" -notmatch $Hang['HP'].Ky }).Count) { Log '     Goi khong co chu ky hop le cua HP / Microsoft, khong cai.' 'Red'; return $false }
    if (-not @(Add-Inf $inf.FullName)[-1]) { return $false }
    if ($M.Id) { return $true }
    $ten = 'HP Universal Printing PCL 6'; Add-PrinterDriver -Name $ten -ErrorAction Stop
    $c = "IP_$($M.Ip)"; if (-not @(Get-PrinterPort -Name $c -ErrorAction SilentlyContinue).Count) { Add-PrinterPort -Name $c -PrinterHostAddress $M.Ip -ErrorAction Stop }
    $n = "$($M.Ten) ($($M.Ip))" -replace '[\\,!]', ' '; if (@(Get-Printer -Name $n -ErrorAction SilentlyContinue).Count) { Set-Printer -Name $n -DriverName $ten -PortName $c -ErrorAction Stop } else { Add-Printer -Name $n -DriverName $ten -PortName $c -ErrorAction Stop }
    $M.In = $n; return $true
}
function Find-Pantum([string]$Ma) {
    # Trang Pantum liet ke file tai truc tiep. Lay file Windows cua dung ma may
    try { $h = (Invoke-WebRequest ('https://global.pantum.com/search/download-driver/?s=' + [uri]::EscapeDataString($Ma)) -UseBasicParsing -UserAgent $Agent -TimeoutSec 30 -ErrorAction Stop).Content } catch { Log "     Trang Pantum loi: $($_.Exception.Message)" 'Yellow'; return '' }
    $cu = 0; $goc = $Ma -replace '(?<=\d)[A-Z]+$', ''
    $ds = @(foreach ($m in [regex]::Matches($h, '(?i)href="(https://drivers\.pantum\.com/[^"]+)"')) {
        $chu = [Net.WebUtility]::HtmlDecode(($h.Substring($cu, $m.Index - $cu) -replace '(?s)<(script|style).*?</\1>', ' ' -replace '<[^>]*>', ' ')); $cu = $m.Index + $m.Length
        $chu = $chu.Substring([math]::Max(0, $chu.Length - 400)); $u = [Net.WebUtility]::HtmlDecode($m.Groups[1].Value)
        if ($u -notmatch '(?i)windows' -or $u -notmatch '(?i)\.(exe|zip)$') { continue }
        $plus = ($chu -match "(?i)$goc\w*\s*PLUS"); $dung = ($chu -match "(?i)(?<![A-Z0-9])$([regex]::Escape($Ma))(?![A-Z0-9])")
        [pscustomobject]@{ Url = $u; Diem = 2 * [int]$dung - 3 * [int]$plus }
    })
    $x = @($ds | Sort-Object Diem -Descending)[0]; if ($x -and $x.Diem -gt 0) { return $x.Url } else { return '' }
}

function Install-TuDong($M) {
    # Tra ve $true neu da chay xong bo cai cua hang
    $usb = 'Lam theo huong dan tren man hinh; bo cai hoi thi chon USB.'; if ($M.Ip) { $usb = "Lam theo huong dan tren man hinh; bo cai hoi thi chon mang (network) va nhap IP $($M.Ip)." }
    $u = ''
    switch ($M.Hang) {
        'HP' {
            if ($M.Ma -match '^(1018|1020|1022)[A-Z]*$' -and $M.Ten -notmatch 'Tank|MFP') { if ($Arch -ne 'AMD64') { return $false }; $u = $Hp1020 }
            else { return (@(Install-HpChung $M)[-1] -eq $true) }
        }
        'Samsung' { $u = $SsChung }
        'Pantum'  { if ($M.Ma) { $u = @(Find-Pantum $M.Ma)[-1] } }
    }
    if (-not $u) { return $false }
    $f = @(Get-Goi $u ([uri]::UnescapeDataString(([uri]$u).Segments[-1]) -replace '[^\w.-]', '_'))[-1]
    if (-not $f) { return $false }
    if ($f -like '*.zip') { $d = Join-Path $Work 'goi'; Expand-Archive -LiteralPath $f -DestinationPath $d -Force; $f = "$(@(Get-ChildItem -LiteralPath $d -Recurse -File -Filter '*.exe' | Sort-Object { $_.Name -notmatch 'setup|install' })[0].FullName)"; if (-not $f) { return $false } }
    if (@(Test-Ky $f $M.Hang $true)[-1] -ne $true) { return $false }
    Run-Cai $f $usb; return $true
}

# ---------- Trang hang: nguoi dung bam tai, tool nhan file va cai ----------
function Get-Trang($M) {
    if ($M.Hang -eq 'Canon' -and $M.Ma -match '2900') { return 'https://asia.canon/en/support/0100278201' }
    if ($M.Hang -eq 'Brother' -and $M.Ma) {
        $os = '10013'; if ([Environment]::OSVersion.Version.Build -ge 22000) { $os = '10068' } elseif ($Arch -eq 'x86') { $os = '10012' }
        $k = ($M.Ma -replace '[^A-Za-z0-9]', '').ToLower()
        foreach ($d in '_as', '_us_eu_as', '_us_as', '_eu_as', '_all') {
            $u = "https://support.brother.com/g/b/downloadlist.aspx?c=vn&lang=en&prod=$k$d&os=$os"
            try { $h = (Invoke-WebRequest $u -UseBasicParsing -UserAgent $Agent -TimeoutSec 15 -ErrorAction Stop).Content; if ((($h -replace '(?s).*?<title>(.*?)</title>.*', '$1') -replace '[^A-Za-z0-9]', '') -match $k) { return $u } } catch { }
        }
    }
    return ($Hang[$M.Hang].Trang -f [uri]::EscapeDataString($M.Ma))
}
function Get-ThuMucTai {
    # Thu muc Downloads cua nguoi dang dung may, ke ca khi cua so nay chay bang tai khoan quan tri khac
    try {
        $sid = "$(@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | ForEach-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid })[0])"
        $v = "$((Get-ItemProperty "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders" -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}')"
        if ($v -and (Test-Path -LiteralPath $v)) { return $v }
    } catch { }
    return (Join-Path $env:USERPROFILE 'Downloads')
}
function Wait-Tai([string]$Dir) {
    # Cho file moi tai xong. Enter = bo qua
    $co = @{}; foreach ($f in @(Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue)) { $co[$f.FullName] = $f.LastWriteTime }
    $cu = @{}
    for ($n = 0; $n -lt 900; $n++) {
        foreach ($f in @(Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.exe', '.zip', '.msi' })) {
            if ($co.ContainsKey($f.FullName) -and $co[$f.FullName] -eq $f.LastWriteTime) { continue }
            if ($f.Length -gt 0 -and $cu[$f.FullName] -eq $f.Length) { try { $h = [IO.File]::Open($f.FullName, 'Open', 'Read', 'None'); $h.Close(); return $f.FullName } catch { } }
            $cu[$f.FullName] = $f.Length
        }
        try { while ([Console]::KeyAvailable) { if ([Console]::ReadKey($true).Key -eq 'Enter') { return '' } } } catch { }
        Start-Sleep -Seconds 2
    }
    return ''
}
function Install-TuTrang($M) {
    $u = @(Get-Trang $M)[-1]; $dir = Get-ThuMucTai
    try { Set-Clipboard $M.Ma } catch { }
    Log "     Da mo trang $($M.Hang): $u" 'White'
    Log "     1. Tim may $($M.Ma) (da chep san, bam Ctrl+V de dan), chon dung ban Windows"
    Log '     2. Bam tai goi co chu Driver, dong y dieu khoan cua hang neu co'
    Log "     3. Luu vao $dir. Tool tu nhan file va cai tiep."
    Start-Process $u
    Log '     Dang cho file tai ve... (bam Enter o day neu muon bo qua)' 'Cyan'
    while ($true) {
        $f = @(Wait-Tai $dir)[-1]; if (-not $f) { return $false }
        Log "     Thay file: $(Split-Path -Leaf $f)" 'Green'
        if ("$(Read-Host '     Enter = cai file nay, K = khong phai, cho file khac')".Trim().ToUpper() -ne 'K') { break }
    }
    $goc = ''; try { $goc = [regex]::Match("$(Get-Content -LiteralPath $f -Stream Zone.Identifier -ErrorAction Stop | Out-String)", 'HostUrl=(\S+)').Groups[1].Value } catch { }
    $tu = $false; try { if ($goc) { $may = ([uri]$goc).Host; $tu = ($may -match "(^|\.)(?:$($Hang[$M.Hang].Web))$") -or ($M.Hang -eq 'Canon' -and $may -match '(^|\.)canon$'); Log "     Nguon tai: $may" } } catch { }
    if ($f -like '*.zip') {
        $d = Join-Path (Split-Path -Parent $f) ([IO.Path]::GetFileNameWithoutExtension($f)); Expand-Archive -LiteralPath $f -DestinationPath $d -Force
        $x = @(Get-ChildItem -LiteralPath $d -Recurse -File -Filter '*.exe' | Where-Object { $_.Name -match 'setup|install' })[0]
        if (-not $x) {
            $i = @(Get-ChildItem -LiteralPath $d -Recurse -File -Filter '*.inf' | Where-Object { Test-Inf $_.FullName $null })[0]; if (-not $i) { Log '     Trong goi khong co bo cai cho ban Windows nay.' 'Yellow'; return $false }
            return (@(Add-Inf $i.FullName)[-1] -eq $true)      # Windows tu kiem tra chu ky driver
        }
        $f = $x.FullName
    }
    if (@(Test-Ky $f $M.Hang $tu)[-1] -ne $true) { return $false }
    if ($f -like '*.msi') { $p = Start-Process (Join-Path $Sys 'msiexec.exe') -ArgumentList '/i', "`"$f`"" -PassThru; $null = $p.Handle; $p.WaitForExit() } else { Run-Cai $f 'Lam theo huong dan tren man hinh.' }
    return $true
}

# ---------- Ket qua ----------
function Test-Xong($M, $Truoc) {
    # Cho may in hien ra trong Windows
    if ($M.Id) { [void](& (Join-Path $Sys 'pnputil.exe') /scan-devices) }
    for ($i = 0; $i -lt 10; $i++) {
        $ds = @(Get-Printer -ErrorAction SilentlyContinue)
        $x = @($ds | Where-Object { ($M.In -and $_.Name -eq $M.In) -or ($M.Cong -and $_.PortName -eq $M.Cong) -or ($Truoc -notcontains $_.Name -and "$($_.Name) $($_.DriverName)" -notmatch 'PDF|XPS|OneNote|Fax') })[0]
        if ($x) { return "$($x.Name)" }
        Start-Sleep -Seconds 2
    }
    return ''
}

function Main {
    Write-Host ''
    Write-Host '=== CAI DRIVER MAY IN TU TRANG HANG - May tinh Tuan Duong ===' -ForegroundColor Cyan
    Log 'Canon, HP, Epson, Pantum, Brother, Samsung'
    if ([Environment]::OSVersion.Version.Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $script:KhoiDong = $false; $script:Luc = Get-Date
    try { if ("$((Get-Service Spooler -ErrorAction Stop).Status)" -ne 'Running') { Start-Service Spooler -ErrorAction Stop } } catch { Log 'Dich vu in Print Spooler khong chay duoc.' 'Red'; Why 'quay lai menu Sua loi may in, chay muc 7E hoac Khoi phuc 3 file Spooler truoc.'; return }
    $wpp = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\WPP' -ErrorAction SilentlyContinue
    if ($wpp -and $wpp.WindowsProtectedPrintMode -eq 1) { Log 'Windows dang bat che do in bao ve, che do nay chan moi driver cua hang.' 'Yellow'; Why 'quay lai menu Sua loi may in, chay muc Khong cai duoc driver may in, khoi dong lai roi vao day.'; return }

    $ds = @(Get-MayIn); Write-Host ''
    if ($ds.Count) { Log 'May in USB dang cam:' 'Cyan'; for ($i = 0; $i -lt $ds.Count; $i++) { $m = $ds[$i]; $t = 'CHUA CO DRIVER'; if ($m.In) { $t = "da cai: $($m.In)" } elseif ($m.Loi -eq 0) { $t = 'chua thay may in trong Windows' }; Log "  $($i + 1) = $($m.Ten)   [$t]" 'White' } }
    else { Log 'Khong thay may in USB nao dang cam va bat nguon.' 'Yellow' }
    Log '  I = may in mang, nhap dia chi IP'
    Log '  G = go ten may (chua cam may in cung duoc)'
    $c = "$(Read-Host 'Chon, Enter = thoat')".Trim().ToUpper(); if (-not $c) { return }
    if ($c -match '^\d+$' -and [int]$c -ge 1 -and [int]$c -le $ds.Count) { $m = $ds[[int]$c - 1] }
    elseif ($c -in 'I', 'G') {
        $ip = ''; $ten = ''
        if ($c -eq 'I') {
            $ip = "$(Read-Host '  Dia chi IP cua may in (vd 192.168.1.50)')".Trim(); if ($ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { Log 'Dia chi IP khong dung.' 'Yellow'; return }
            if (-not (Test-Cong $ip 9100) -and -not (Test-Cong $ip 631)) { Log "  Khong ket noi duoc toi may in $ip." 'Yellow'; Why 'may in chua bat, sai IP, hoac khac lop mang. In trang cau hinh (Network Configuration) tren may in de xem IP.'; return }
            $ten = @(Get-TenSnmp $ip)[-1]; if ($ten) { Log "  May in tra loi: $ten" 'Green' }
        }
        if (-not $ten) { $ten = "$(Read-Host '  Ten may, gom ca hang (vd Canon LBP2900, Brother HL-L2321D)')".Trim() }
        $x = Get-HangMay $ten; $m = [pscustomobject]@{ Hang = $x.Hang; Ma = $x.Ma; Ten = $x.Ten; Id = ''; Ids = @(); Loi = 0; Cong = ''; Ip = $ip; In = '' }
    } else { Log 'Lua chon khong dung.' 'Yellow'; return }
    if (-not $m.Hang) { Log "Chua ho tro hang cua may '$($m.Ten)'." 'Yellow'; Why 'tool chi co Canon, HP, Epson, Pantum, Brother, Samsung. Go lai ten may kem ten hang neu nhan nham.'; return }
    if (-not $m.Ma) { $m.Ma = "$(Read-Host '  Chua doc duoc ma may. Go ma may (vd L3210)')".Trim().ToUpper(); if (-not $m.Ma) { return }; $m.Ten = "$($m.Hang) $($m.Ma)" }

    Write-Host ''; Log "$($m.Hang) $($m.Ma)" 'Cyan'
    $truoc = @(Get-Printer -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    $ok = $false
    # Driver chung cua HP can biet may co hieu PCL khong, nen chi tu dong khi may dang cam hoac co IP
    if ($m.Hang -in 'Samsung', 'Pantum' -or ($m.Hang -eq 'HP' -and ($m.Id -or $m.Ip -or $m.Ma -match '^(1018|1020|1022)'))) {
        try { $ok = (@(Install-TuDong $m)[-1] -eq $true) } catch { Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        if (-not $ok) { Log '     Khong cai tu dong duoc, chuyen sang trang hang.' 'Yellow' }
    }
    if (-not $ok) { try { $ok = (@(Install-TuTrang $m)[-1] -eq $true) } catch { Log "     Loi: $($_.Exception.Message)" 'Yellow' } }

    Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan
    if (-not $ok) { Log '  Chua cai driver.' 'Yellow'; return }
    $in = ''; if ($m.Id -or $m.Ip) { $in = @(Test-Xong $m $truoc)[-1] }
    if ($in) {
        Log "  Da co may in: $in" 'Green'
        if ("$(Read-Host '  T = in trang thu, Enter = thoi')".Trim().ToUpper() -eq 'T') {
            try { $w = @(Get-CimInstance Win32_Printer -ErrorAction Stop | Where-Object { $_.Name -eq $in })[0]; [void](Invoke-CimMethod -InputObject $w -MethodName PrintTestPage -ErrorAction Stop); Log '  Da gui trang thu.' 'Green' } catch { Log "  Khong gui duoc trang thu: $($_.Exception.Message)" 'Yellow' }
            if ($m.Hang -eq 'HP' -and $m.Ip) { Why 'neu may in ra ky tu la thi may nay khong hieu PCL: chay lai, chon G va lay driver rieng tren trang HP.' }
        }
    } elseif ($m.Id -or $m.Ip) { Log '  Bo cai da chay nhung chua thay may in trong Windows.' 'Yellow'; Why 'rut cap USB cam lai, hoac khoi dong lai may. Van khong co thi chay muc Khong cai duoc driver may in o menu Sua loi may in.' }
    else { Log '  Da chay xong bo cai. Cam cap USB va bat may in de Windows nhan.' 'Green' }
    if ($script:KhoiDong) { Log '  Khoi dong lai may de hoan tat.' 'Yellow' }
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
Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
$again = Wait-End
if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
