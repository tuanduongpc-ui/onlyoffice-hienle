# Tu dong cai driver con thieu cho Windows 10 / 11 - May tinh Tuan Duong
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://tuanduongpc.com/i/driver | iex
# Noi dung giong TuDongCapNhatDriver.bat - sua mot file thi sua ca file kia.

& {
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/driver.ps1"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$is32on64 = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $env:DRV_TEST -and (-not $isAdmin -or $is32on64)) {
    # PowerShell 32-bit khong thay pnputil, nen luon mo lai ban 64-bit
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    if ($is32on64) { $ps = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" }
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$SelfUrl' | iex"
    try { Start-Process $ps -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd) -ErrorAction Stop }
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red }
    return
}
$env:SELF = $null

# ---------------------------------------------------------------------------
#  Tu dong cai driver con thieu - Windows 10 / 11
#  Buoc 1: thu muc "Drivers" canh file nay (neu co, dung khi may chua co mang)
#  Buoc 2: Windows Update
#  Buoc 3: Microsoft Update Catalog, tra theo Hardware ID
#  Buoc 4: phan con thieu -> cong cu / trang ho tro chinh hang
# ---------------------------------------------------------------------------

# ===== TUY CHINH =====
$MaxTai      = 8       # so goi Catalog tai thu toi da cho moi thiet bi
$TaoDiemKhoiPhuc = $true
# =====================

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Catalog = 'https://www.catalog.update.microsoft.com'
$Build   = [Environment]::OSVersion.Version.Build
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
$Desktop = [Environment]::GetFolderPath('Desktop')
$LogFile = Join-Path $Desktop "Driver-NhatKy-$Stamp.txt"
$Report  = Join-Path $Desktop "Driver-BaoCao-$Stamp.html"
$Work    = Join-Path $env:SystemRoot ('Temp\drv_' + [guid]::NewGuid().ToString('N'))
$script:NeedReboot = $false
$script:Source     = @{}   # PNPDeviceID -> nguon da cai
$script:TriedFiles = @{}   # goi da tai -> thu muc giai nen

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    try { Add-Content -LiteralPath $LogFile -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) -Encoding UTF8 } catch {}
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
    $txt = [IO.File]::ReadAllText($Path)
    if ($txt.IndexOf([char]0) -ge 0) { $txt = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($Path)) }
    return $txt
}

function Test-InfMatch([string]$Path, $Ids) {
    $txt = Get-InfText $Path
    switch ($env:PROCESSOR_ARCHITECTURE) {
        'AMD64' { if ($txt -notmatch 'NTamd64') { return $false } }
        'ARM64' { if ($txt -notmatch 'NTarm64') { return $false } }
        default { if ($txt -match 'NTamd64|NTarm' -and $txt -notmatch 'NTx86') { return $false } }
    }
    foreach ($id in $Ids) {
        if ($txt -match ('(?i)(?<![\w\\*])' + [regex]::Escape($id) + '(?![\w&])')) { return $true }
    }
    return $false
}

function Install-Inf([string]$Path) {
    $out = (& pnputil.exe /add-driver $Path /install | Out-String).Trim()
    $rc  = $LASTEXITCODE
    try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
    if ($rc -eq 3010 -or $rc -eq 1641) { $script:NeedReboot = $true }
    return ($rc -eq 0 -or $rc -eq 259 -or $rc -eq 3010 -or $rc -eq 1641)
}

function Test-Fixed([string]$DeviceId) {
    Start-Sleep -Seconds 3
    return (@(Get-MissingDevice | Where-Object { $_.Id -eq $DeviceId }).Count -eq 0)
}

function Install-FromFolder($Dev, [string]$Folder, [string]$SourceName) {
    $any = $false
    foreach ($inf in @(Get-ChildItem -LiteralPath $Folder -Recurse -Filter *.inf -ErrorAction SilentlyContinue)) {
        $ok = $false
        try { $ok = Test-InfMatch $inf.FullName $Dev.Ids } catch {}
        if (-not $ok) { continue }
        Log "     Cai $($inf.Name)"
        if (Install-Inf $inf.FullName) { $any = $true }
    }
    if ($any -and (Test-Fixed $Dev.Id)) {
        $script:Source[$Dev.Id] = $SourceName
        Log "     => DA NHAN DRIVER" 'Green'
        return $true
    }
    return $false
}

# ---------- Windows Update ----------
function Invoke-WindowsUpdateDriver([bool]$All) {
    try {
        $session  = New-Object -ComObject Microsoft.Update.Session
        $searcher = $session.CreateUpdateSearcher()
        $searcher.ServerSelection = 2     # may chu Windows Update cua Microsoft
        $found = $searcher.Search("IsInstalled=0 and Type='Driver'").Updates
        $want = @{}
        foreach ($d in @(Get-MissingDevice)) { foreach ($i in $d.Ids) { $want[$i.ToUpperInvariant()] = 1 } }
        $list = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $found) {
            if ("$($u.DriverClass) $($u.Title)" -match 'Firmware|BIOS') { Log "  Bo qua firmware/BIOS: $($u.Title)"; continue }
            if (-not $All -and -not $want.ContainsKey("$($u.DriverHardwareID)".ToUpperInvariant())) { continue }
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            [void]$list.Add($u)
            Log "  + $($u.Title)"
        }
        if ($list.Count -eq 0) { Log '  Khong co driver phu hop.'; return }
        Log "  Dang tai $($list.Count) driver..."
        $dl = $session.CreateUpdateDownloader(); $dl.Updates = $list; [void]$dl.Download()
        $ready = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $list) { if ($u.IsDownloaded) { [void]$ready.Add($u) } }
        if ($ready.Count -eq 0) { Log '  Tai khong thanh cong.' 'Yellow'; return }
        Log '  Dang cai...'
        $ins = $session.CreateUpdateInstaller(); $ins.Updates = $ready
        $res = $ins.Install()
        if ($res.RebootRequired) { $script:NeedReboot = $true }
        for ($i = 0; $i -lt $ready.Count; $i++) {
            $rc = $res.GetUpdateResult($i).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { Log "  OK   $($ready.Item($i).Title)" 'Green' }
            else { Log "  LOI  $($ready.Item($i).Title)" 'Yellow' }
        }
    } catch {
        Log "  Windows Update khong dung duoc ($($_.Exception.Message.Trim())). Chuyen sang Catalog." 'Yellow'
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

function Search-Catalog([string]$Id) {
    $url = $Catalog + '/Search.aspx?q=' + [uri]::EscapeDataString($Id)
    for ($try = 1; $try -le 3; $try++) {
        try {
            $html = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60 -Headers @{ 'Accept-Language' = 'en-US' } -ErrorAction Stop).Content
            return @(ConvertFrom-CatalogHtml $html)
        } catch {
            if ($try -eq 3) { Log "     Catalog loi: $($_.Exception.Message)" 'Yellow' } else { Start-Sleep -Seconds (3 * $try) }
        }
    }
    return @()
}

function Get-CatalogFile([string]$Guid) {
    $json = '[{"size":0,"updateID":"' + $Guid + '","uidInfo":"' + $Guid + '"}]'
    $html = (Invoke-WebRequest -Uri "$Catalog/DownloadDialog.aspx" -Method Post -Body @{ updateIDs = $json } -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop).Content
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
    if ($u.Host -notmatch '(^|\.)(windowsupdate\.com|microsoft\.com)$') { Log "     Bo qua may chu la: $($u.Host)" 'Yellow'; return $null }
    if ($u.AbsolutePath -notmatch '\.cab$') { return $null }
    $dir = Join-Path $Work ([guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $dir -Force)
    $cab = "$dir.cab"
    Invoke-WebRequest -Uri $File.Url -OutFile $cab -UseBasicParsing -TimeoutSec 3600 -ErrorAction Stop
    if (-not (Test-FileHash $cab $File)) { Log '     Ma bam khong khop, bo goi nay.' 'Yellow'; Remove-Item -LiteralPath $cab -Force; return $null }
    & expand.exe '-F:*' $cab $dir | Out-Null
    Remove-Item -LiteralPath $cab -Force -ErrorAction SilentlyContinue
    $script:TriedFiles[$File.Url] = $dir
    return $dir
}

function Install-FromCatalog($Dev) {
    Log "  [$($Dev.Name)]  $($Dev.Id)" 'White'
    if (@($Dev.Ids).Count -eq 0) { Log '     Khong co Hardware ID de tra.' 'Yellow'; return }
    $done = @{}; $left = $MaxTai
    foreach ($id in @(Get-SearchId $Dev)) {
        $items = @(Search-Catalog $id | Where-Object { -not $done.ContainsKey($_.Guid) })
        Log "     Tra $id : $($items.Count) goi phu hop"
        foreach ($c in @(Select-Candidate $items)) {
            if ($left -le 0) { return }
            $left--; $done[$c.Guid] = 1
            Log "     Tai $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
            try {
                foreach ($f in @(Get-CatalogFile $c.Guid)) {
                    $dir = Get-CatalogPackage $f
                    if ($dir -and (Install-FromFolder $Dev $dir 'Microsoft Update Catalog')) { return }
                }
            } catch { Log "     Loi: $($_.Exception.Message)" 'Yellow' }
        }
    }
    Log '     => Chua co driver khop tren Catalog' 'Yellow'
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
        [pscustomobject]@{ Name = $name; Id = $d.PNPDeviceID; Code = [int]$d.ConfigManagerErrorCode; Ids = $ids; Kind = $kind }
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

function Update-WirelessDevice($Dev) {
    # Tra ve chuoi ket qua de ghi bao cao
    $cur = Get-DriverInfo $Dev.Id
    Log "  [$($Dev.Kind)] $($Dev.Name)" 'White'
    Log "     Dang dung: $($cur.Text)"
    if (-not (Wait-Internet)) { Log '     Mat mang, chua kiem tra duoc.' 'Yellow'; return 'Mat mang, chua kiem tra duoc' }

    $seen = @{}
    $items = @(foreach ($id in @(Get-SearchId $Dev)) {
        foreach ($c in @(Search-Catalog $id)) { if ($c.Main -and -not $seen.ContainsKey($c.Guid)) { $seen[$c.Guid] = 1; $c } }
    })
    if ($items.Count -eq 0) { Log '     Catalog khong co driver phu hop.' 'Yellow'; return 'Catalog khong co driver phu hop' }
    $new = @($items | Where-Object { Test-Newer $_.Date $_.Version $cur })
    Log "     Catalog: $($items.Count) goi phu hop, $($new.Count) goi moi hon"

    $failed = $false
    foreach ($c in @(Select-Candidate $new)) {
        Log "     Tai $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
        try {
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
                Start-Sleep -Seconds 5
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
    if ($failed) { Log '     => Chua cap nhat duoc, xem nhat ky.' 'Yellow'; return 'Chua cap nhat duoc' }
    if ($new.Count) { Log '     => Windows giu ban dang dung vi khong co ban moi hon hop voi thiet bi.' 'Green'; return 'Khong co ban moi hon hop voi thiet bi' }
    Log '     => Dang la ban moi nhat.' 'Green'
    return 'Dang la ban moi nhat'
}

function Invoke-WirelessUpdate($Cs, $Bios) {
    # Bluetooth truoc, Wi-Fi sau vi cai Wi-Fi se ngat mang
    $devs = @(Get-WirelessDevice | Sort-Object Kind)
    if ($devs.Count -eq 0) { Log 'Khong tim thay thiet bi Wi-Fi hay Bluetooth nao.' 'Yellow'; return }
    if (-not (Test-Internet)) { Log 'KHONG CO INTERNET (hoac trang Catalog bi chan). Hay ket noi mang roi chay lai.' 'Red'; return }
    New-RestorePoint
    Log 'Cap nhat Wi-Fi va Bluetooth tu Microsoft Update Catalog' 'Cyan'
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $rows = ''
    foreach ($d in $devs) {
        $old = (Get-DriverInfo $d.Id).Text
        $res = Update-WirelessDevice $d
        $cls = 'ok'; if ($res -match 'loi|Chua|chua|khong co driver') { $cls = 'bad' }
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td><td class='$cls'>$(& $e $res)</td><td>Truoc: $(& $e $old)<br>Sau: $(& $e (Get-DriverInfo $d.Id).Text)</td></tr>`n"
    }
    Save-Report $rows 'Phien ban' $Cs $Bios
    Write-Host ''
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
        if ($LASTEXITCODE -eq 0) { Log "  Da cai $id. Mo tu menu Start de quet driver." 'Green' } else { Log "  Khong cai duoc $id (ma $LASTEXITCODE)" 'Yellow' }
    }
}

# ---------- Bao cao ----------
function Write-Report($Before, $After, $Cs, $Bios, $Oem) {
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
            if ($q) { $links += "<a href='$Catalog/Search.aspx?q=$([uri]::EscapeDataString($q))'>Catalog</a>" }
            $st = "<td class='bad'>Con thieu (ma $($left[$d.Id].Code))</td><td>$($links -join '<br>')</td>"
        } else {
            $src = $script:Source[$d.Id]; if (-not $src) { $src = 'Windows Update / tu nhan' }
            $st = "<td class='ok'>Da co driver</td><td>$(& $e $src)</td>"
        }
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td>$st</tr>`n"
    }
    if (-not $rows) { $rows = "<tr><td colspan='3'>Khong phat hien thiet bi nao thieu driver.</td></tr>" }
    Save-Report $rows 'Nguon' $Cs $Bios
}

function Save-Report([string]$Rows, [string]$LastHead, $Cs, $Bios) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Bao cao driver</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:960px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Bao cao driver</h1><p>May tinh Tuan Duong - $(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>
<p>May: $(& $e "$($Cs.Manufacturer) $($Cs.Model)")<br>So se-ri: $(& $e $Bios.SerialNumber)<br>Windows build: $Build</p>
<table><tr><th>Thiet bi</th><th>Ket qua</th><th>$LastHead</th></tr>
$rows</table></body></html>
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
    catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow' }
}

# ================= CHAY =================
function Main {
    Write-Host ''
    Log '=== TU DONG CAI DRIVER CON THIEU - May tinh Tuan Duong ===' 'Cyan'
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $cs = Get-CimInstance Win32_ComputerSystem; $bios = Get-CimInstance Win32_BIOS; $bb = Get-CimInstance Win32_BaseBoard
    $oem = Get-OemInfo "$($cs.Manufacturer) $($bb.Manufacturer)"
    Log "May: $($cs.Manufacturer) $($cs.Model) | Windows build $Build | $env:PROCESSOR_ARCHITECTURE"

    $before = @(Get-MissingDevice)
    Log "Phat hien $($before.Count) thiet bi thieu hoac loi driver:" 'White'
    foreach ($d in $before) { Log "  - $($d.Name) (ma $($d.Code))  $($d.Id)" }

    Write-Host ''
    Write-Host '  1 = Chi cai driver con thieu (tu chon sau 15 giay)'
    Write-Host '  2 = Cai driver con thieu + cap nhat moi driver Windows Update de xuat'
    Write-Host '  3 = Cap nhat driver Wi-Fi va Bluetooth moi nhat tu Microsoft Update Catalog'
    & choice.exe /C 123 /N /T 15 /D 1 /M '  Chon 1, 2 hoac 3: '
    $mode = $LASTEXITCODE
    $all = ($mode -eq 2)
    if ($before.Count -eq 0 -and $mode -ne 2 -and $mode -ne 3) { Log 'May da du driver, khong can cai them.' 'Green'; return }

    [void](New-Item -ItemType Directory -Path $Work -Force)
    try {
        if ($mode -eq 3) { Invoke-WirelessUpdate $cs $bios; return }

        New-RestorePoint

        # Ban chay bang lenh irm khong co file .bat nen khong co thu muc di kem
        $local = $null
        if ($env:SELF) { $local = Join-Path (Split-Path -Parent $env:SELF) 'Drivers' }
        if ($local -and (Test-Path -LiteralPath $local)) {
            Log "[1/4] Thu muc Drivers canh file" 'Cyan'
            foreach ($d in $before) { Log "  [$($d.Name)]" 'White'; [void](Install-FromFolder $d $local 'Thu muc Drivers') }
            if (@(Get-MissingDevice).Count -lt $before.Count) { Start-Sleep -Seconds 15 }   # cho card mang ket noi
        } else { Log '[1/4] Khong co thu muc Drivers, bo qua.' 'Cyan' }

        if (-not (Test-Internet)) {
            Log 'KHONG CO INTERNET (hoac trang Catalog bi chan).' 'Red'
            Log 'Cam dien thoai bat chia se mang qua USB, hoac chep driver mang da giai nen vao thu muc "Drivers" canh file TuDongCapNhatDriver.bat, roi chay lai.' 'Yellow'
        } else {
            Log '[2/4] Windows Update' 'Cyan'
            Invoke-WindowsUpdateDriver $all
            & pnputil.exe /scan-devices | Out-Null

            Log '[3/4] Microsoft Update Catalog' 'Cyan'
            # Cai chipset/bus co the lam lo ra thiet bi moi nen lap toi da 3 vong
            $seen = @{}
            for ($round = 1; $round -le 3; $round++) {
                $todo = @(Get-MissingDevice | Where-Object { -not $seen.ContainsKey($_.Id) })
                if ($todo.Count -eq 0) { break }
                foreach ($d in $todo) { $seen[$d.Id] = 1; Install-FromCatalog $d }
                & pnputil.exe /scan-devices | Out-Null
                Start-Sleep -Seconds 5
            }
        }

        $after = @(Get-MissingDevice)
        Log '[4/4] Nguon chinh hang cho phan con thieu' 'Cyan'
        if ($after.Count) { Install-OfficialTool $after $oem } else { Log '  Khong con thiet bi nao thieu.' }
        Write-Report $before $after $cs $bios $oem

        Write-Host ''
        if ($after.Count) { Log "Con $($after.Count) thiet bi chua co driver, xem lien ket chinh hang trong bao cao." 'Yellow' }
        else { Log 'HOAN TAT: da du driver.' 'Green' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de driver hoat dong, sau do nen chay lai file mot lan.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
    } finally {
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if (-not $env:DRV_TEST) {
    try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
}
if (-not $env:DRV_TEST) { [void](Read-Host "Bam Enter de dong") }
}
# HienLe-END
