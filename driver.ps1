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
#  Tự động cài driver còn thiếu - Windows 10 / 11
#  Bước 1: thư mục "Drivers" cạnh file này (nếu có, dùng khi máy chưa có mạng)
#  Bước 2: Windows Update
#  Bước 3: Microsoft Update Catalog, tra theo Hardware ID
#  Bước 4: phần còn thiếu -> công cụ / trang hỗ trợ chính hãng
# ---------------------------------------------------------------------------

# ===== TÙY CHỈNH =====
$MaxTai      = 8       # số gói Catalog tải thử tối đa cho mỗi thiết bị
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
$script:Source     = @{}   # PNPDeviceID -> nguồn đã cài
$script:TriedFiles = @{}   # gói đã tải -> thư mục giải nén

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    try { Add-Content -LiteralPath $LogFile -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) -Encoding UTF8 } catch {}
}

# ---------- Quét thiết bị ----------
function Get-MissingDevice {
    # Mã lỗi Device Manager liên quan tới driver. Bỏ qua 22 (bị tắt), 45 (đã rút), 14 (chờ khởi động lại).
    $codes = 1, 10, 18, 28, 31, 37, 39, 52
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        $code  = [int]$d.ConfigManagerErrorCode
        $basic = ($d.Service -eq 'BasicDisplay' -and $d.PNPDeviceID -like 'PCI\*')
        if (($codes -notcontains $code) -and -not $basic) { continue }
        $name = $d.Name
        if (-not $name) { $name = 'Thiết bị không xác định' }
        [pscustomobject]@{
            Name = $name
            Id   = $d.PNPDeviceID
            Code = $code
            Ids  = @(Get-UsableId (@($d.HardwareID) + @($d.CompatibleID)))
        }
    }
}

function Get-UsableId($List) {
    # Loại ID quá chung chung (chỉ có lớp thiết bị) để không cài nhầm driver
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
    # Từ ID cụ thể nhất tới tổng quát, bỏ bản có REV/CC vì Catalog hiếm khi khớp
    $q = @($Dev.Ids | Where-Object { $_ -notmatch '&REV_|&CC_' })
    if ($q.Count -eq 0) { $q = @($Dev.Ids) }
    $q | Select-Object -First 4
}

# ---------- INF ----------
function Test-InfMatch([string]$Path, $Ids) {
    $txt = [IO.File]::ReadAllText($Path)
    if ($txt.IndexOf([char]0) -ge 0) { $txt = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($Path)) }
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
        Log "     Cài $($inf.Name)"
        if (Install-Inf $inf.FullName) { $any = $true }
    }
    if ($any -and (Test-Fixed $Dev.Id)) {
        $script:Source[$Dev.Id] = $SourceName
        Log "     => ĐÃ NHẬN DRIVER" 'Green'
        return $true
    }
    return $false
}

# ---------- Windows Update ----------
function Invoke-WindowsUpdateDriver([bool]$All) {
    try {
        $session  = New-Object -ComObject Microsoft.Update.Session
        $searcher = $session.CreateUpdateSearcher()
        $searcher.ServerSelection = 2     # máy chủ Windows Update của Microsoft
        $found = $searcher.Search("IsInstalled=0 and Type='Driver'").Updates
        $want = @{}
        foreach ($d in @(Get-MissingDevice)) { foreach ($i in $d.Ids) { $want[$i.ToUpperInvariant()] = 1 } }
        $list = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $found) {
            if ("$($u.DriverClass) $($u.Title)" -match 'Firmware|BIOS') { Log "  Bỏ qua firmware/BIOS: $($u.Title)"; continue }
            if (-not $All -and -not $want.ContainsKey("$($u.DriverHardwareID)".ToUpperInvariant())) { continue }
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            [void]$list.Add($u)
            Log "  + $($u.Title)"
        }
        if ($list.Count -eq 0) { Log '  Không có driver phù hợp.'; return }
        Log "  Đang tải $($list.Count) driver..."
        $dl = $session.CreateUpdateDownloader(); $dl.Updates = $list; [void]$dl.Download()
        $ready = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $list) { if ($u.IsDownloaded) { [void]$ready.Add($u) } }
        if ($ready.Count -eq 0) { Log '  Tải không thành công.' 'Yellow'; return }
        Log '  Đang cài...'
        $ins = $session.CreateUpdateInstaller(); $ins.Updates = $ready
        $res = $ins.Install()
        if ($res.RebootRequired) { $script:NeedReboot = $true }
        for ($i = 0; $i -lt $ready.Count; $i++) {
            $rc = $res.GetUpdateResult($i).ResultCode
            if ($rc -eq 2 -or $rc -eq 3) { Log "  OK   $($ready.Item($i).Title)" 'Green' }
            else { Log "  LỖI  $($ready.Item($i).Title)" 'Yellow' }
        }
    } catch {
        Log "  Windows Update không dùng được ($($_.Exception.Message.Trim())). Chuyển sang Catalog." 'Yellow'
    }
}

# ---------- Microsoft Update Catalog ----------
function Get-ProductRank([string]$Products) {
    # Build tối thiểu gần nhất mà máy này đáp ứng; -1 = không dành cho máy này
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
    # Mới nhất, đúng phiên bản Windows trước; tối đa 3 gói trùng phiên bản (x64/ARM/x86 khác nhau)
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
            if ($try -eq 3) { Log "     Catalog lỗi: $($_.Exception.Message)" 'Yellow' } else { Start-Sleep -Seconds (3 * $try) }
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
    # Trả về thư mục đã giải nén; chỉ nhận file từ máy chủ Microsoft và đúng mã băm Catalog công bố
    if ($script:TriedFiles.ContainsKey($File.Url)) { return $script:TriedFiles[$File.Url] }
    $script:TriedFiles[$File.Url] = $null
    $u = [uri]$File.Url
    if ($u.Host -notmatch '(^|\.)(windowsupdate\.com|microsoft\.com)$') { Log "     Bỏ qua máy chủ lạ: $($u.Host)" 'Yellow'; return $null }
    if ($u.AbsolutePath -notmatch '\.cab$') { return $null }
    $dir = Join-Path $Work ([guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $dir -Force)
    $cab = "$dir.cab"
    Invoke-WebRequest -Uri $File.Url -OutFile $cab -UseBasicParsing -TimeoutSec 3600 -ErrorAction Stop
    if (-not (Test-FileHash $cab $File)) { Log '     Mã băm không khớp, bỏ gói này.' 'Yellow'; Remove-Item -LiteralPath $cab -Force; return $null }
    & expand.exe '-F:*' $cab $dir | Out-Null
    Remove-Item -LiteralPath $cab -Force -ErrorAction SilentlyContinue
    $script:TriedFiles[$File.Url] = $dir
    return $dir
}

function Install-FromCatalog($Dev) {
    Log "  [$($Dev.Name)]  $($Dev.Id)" 'White'
    if (@($Dev.Ids).Count -eq 0) { Log '     Không có Hardware ID để tra.' 'Yellow'; return }
    $done = @{}; $left = $MaxTai
    foreach ($id in @(Get-SearchId $Dev)) {
        $items = @(Search-Catalog $id | Where-Object { -not $done.ContainsKey($_.Guid) })
        Log "     Tra $id : $($items.Count) gói phù hợp"
        foreach ($c in @(Select-Candidate $items)) {
            if ($left -le 0) { return }
            $left--; $done[$c.Guid] = 1
            Log "     Tải $($c.Title) - $($c.Date.ToString('dd/MM/yyyy'))"
            try {
                foreach ($f in @(Get-CatalogFile $c.Guid)) {
                    $dir = Get-CatalogPackage $f
                    if ($dir -and (Install-FromFolder $Dev $dir 'Microsoft Update Catalog')) { return }
                }
            } catch { Log "     Lỗi: $($_.Exception.Message)" 'Yellow' }
        }
    }
    Log '     => Chưa có driver khớp trên Catalog' 'Yellow'
}

# ---------- Nguồn chính hãng ----------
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
        @('VID_03F0|VID_04E8',           'HP / Samsung (máy in)', 'https://support.hp.com/drivers'),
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
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { Log '  Máy không có winget, dùng liên kết trong báo cáo.'; return }
    foreach ($id in $tools) {
        Write-Host "  Cài công cụ chính hãng $id ? [C = Có, K = Không, tự chọn K sau 30 giây] " -ForegroundColor Cyan -NoNewline
        & choice.exe /C CK /N /T 30 /D K
        if ($LASTEXITCODE -ne 1) { continue }
        & winget.exe install -e --id $id --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -eq 0) { Log "  Đã cài $id. Mở từ menu Start để quét driver." 'Green' } else { Log "  Không cài được $id (mã $LASTEXITCODE)" 'Yellow' }
    }
}

# ---------- Báo cáo ----------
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
            if ($Oem) { $links += "<a href='$($Oem.Url)'>Hỗ trợ $($Oem.Name)</a>" }
            $q = @(Get-SearchId $d) | Where-Object { $_ -notlike '[*]*' } | Select-Object -Last 1
            if ($q) { $links += "<a href='$Catalog/Search.aspx?q=$([uri]::EscapeDataString($q))'>Catalog</a>" }
            $st = "<td class='bad'>Còn thiếu (mã $($left[$d.Id].Code))</td><td>$($links -join '<br>')</td>"
        } else {
            $src = $script:Source[$d.Id]; if (-not $src) { $src = 'Windows Update / tự nhận' }
            $st = "<td class='ok'>Đã có driver</td><td>$(& $e $src)</td>"
        }
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td>$st</tr>`n"
    }
    if (-not $rows) { $rows = "<tr><td colspan='3'>Không phát hiện thiết bị nào thiếu driver.</td></tr>" }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Báo cáo driver</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:960px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Báo cáo driver</h1><p>Máy tính Tuấn Dương - $(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>
<p>Máy: $(& $e "$($Cs.Manufacturer) $($Cs.Model)")<br>Số sê-ri: $(& $e $Bios.SerialNumber)<br>Windows build: $Build</p>
<table><tr><th>Thiết bị</th><th>Kết quả</th><th>Nguồn</th></tr>
$rows</table></body></html>
"@
    [IO.File]::WriteAllText($Report, $html, [Text.Encoding]::UTF8)
}

function Test-Internet {
    try { [void](Invoke-WebRequest -Uri "$Catalog/Home.aspx" -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop); return $true } catch { return $false }
}

# ================= CHẠY =================
function Main {
    Write-Host ''
    Log '=== TỰ ĐỘNG CÀI DRIVER CÒN THIẾU - Máy tính Tuấn Dương ===' 'Cyan'
    if ($Build -lt 10240) { Log 'Chỉ hỗ trợ Windows 10 và 11.' 'Red'; return }
    $cs = Get-CimInstance Win32_ComputerSystem; $bios = Get-CimInstance Win32_BIOS; $bb = Get-CimInstance Win32_BaseBoard
    $oem = Get-OemInfo "$($cs.Manufacturer) $($bb.Manufacturer)"
    Log "Máy: $($cs.Manufacturer) $($cs.Model) | Windows build $Build | $env:PROCESSOR_ARCHITECTURE"

    $before = @(Get-MissingDevice)
    Log "Phát hiện $($before.Count) thiết bị thiếu hoặc lỗi driver:" 'White'
    foreach ($d in $before) { Log "  - $($d.Name) (mã $($d.Code))  $($d.Id)" }

    Write-Host ''
    Write-Host '  1 = Chỉ cài driver còn thiếu (tự chọn sau 15 giây)'
    Write-Host '  2 = Cài driver còn thiếu + cập nhật mọi driver Windows Update đề xuất'
    & choice.exe /C 12 /N /T 15 /D 1 /M '  Chọn 1 hoặc 2: '
    $all = ($LASTEXITCODE -eq 2)
    if ($before.Count -eq 0 -and -not $all) { Log 'Máy đã đủ driver, không cần cài thêm.' 'Green'; return }

    [void](New-Item -ItemType Directory -Path $Work -Force)
    try {
        if ($TaoDiemKhoiPhuc) {
            Log 'Tạo điểm khôi phục hệ thống...'
            try { Checkpoint-Computer -Description 'Truoc khi cai driver' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Log '  Xong.' }
            catch { Log "  Không tạo được, vẫn tiếp tục: $($_.Exception.Message)" 'Yellow' }
        }

        # Bản chạy bằng lệnh irm không có file .bat nên không có thư mục đi kèm
        $local = $null
        if ($env:SELF) { $local = Join-Path (Split-Path -Parent $env:SELF) 'Drivers' }
        if ($local -and (Test-Path -LiteralPath $local)) {
            Log "[1/4] Thư mục Drivers cạnh file" 'Cyan'
            foreach ($d in $before) { Log "  [$($d.Name)]" 'White'; [void](Install-FromFolder $d $local 'Thư mục Drivers') }
            if (@(Get-MissingDevice).Count -lt $before.Count) { Start-Sleep -Seconds 15 }   # chờ card mạng kết nối
        } else { Log '[1/4] Không có thư mục Drivers, bỏ qua.' 'Cyan' }

        if (-not (Test-Internet)) {
            Log 'KHÔNG CÓ INTERNET (hoặc trang Catalog bị chặn).' 'Red'
            Log 'Cắm điện thoại bật chia sẻ mạng qua USB, hoặc chép driver mạng đã giải nén vào thư mục "Drivers" cạnh file TuDongCapNhatDriver.bat, rồi chạy lại.' 'Yellow'
        } else {
            Log '[2/4] Windows Update' 'Cyan'
            Invoke-WindowsUpdateDriver $all
            & pnputil.exe /scan-devices | Out-Null

            Log '[3/4] Microsoft Update Catalog' 'Cyan'
            # Cài chipset/bus có thể làm lộ ra thiết bị mới nên lặp tối đa 3 vòng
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
        Log '[4/4] Nguồn chính hãng cho phần còn thiếu' 'Cyan'
        if ($after.Count) { Install-OfficialTool $after $oem } else { Log '  Không còn thiết bị nào thiếu.' }
        Write-Report $before $after $cs $bios $oem

        Write-Host ''
        if ($after.Count) { Log "Còn $($after.Count) thiết bị chưa có driver, xem liên kết chính hãng trong báo cáo." 'Yellow' }
        else { Log 'HOÀN TẤT: đã đủ driver.' 'Green' }
        if ($script:NeedReboot) { Log 'Cần KHỞI ĐỘNG LẠI máy để driver hoạt động, sau đó nên chạy lại file một lần.' 'Yellow' }
        Log "Báo cáo: $Report"
        Start-Process $Report
    } finally {
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if (-not $env:DRV_TEST) {
    try { Main } catch { Log "LỖI: $($_.Exception.Message) (dòng $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
}
if (-not $env:DRV_TEST) { [void](Read-Host "Bam Enter de dong") }
}
# HienLe-END
