# Tu dong cai / cap nhat driver chinh hang cho may Dell - May tinh Tuan Duong
# Cach dung (mo PowerShell, dan lenh roi Enter):
#   irm https://tuanduongpc.com/i/dell | iex
#
# Nguon: catalog driver chinh thuc cua Dell (downloads.dell.com), dung nguon ma Dell Command Update su dung.
# Moi goi deu duoc kiem tra ma bam SHA-256 trong catalog va chu ky so cua Dell truoc khi cai.
# Khong tu cap nhat BIOS / firmware, chi bao khi co ban moi.

& {
$SelfUrl = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/dell.ps1"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$is32on64 = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $isAdmin -or $is32on64) {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    if ($is32on64) { $ps = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" }
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $pre = ''; if ("$env:TD_ONLY" -eq 'audio') { $pre = "`$env:TD_ONLY='audio'; " }
    $cmd = $pre + "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$SelfUrl' | iex"
    try { Start-Process $ps -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $cmd) -ErrorAction Stop }
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}

# ===== TUY CHINH =====
$SoLuong  = 5      # so goi tai cung luc (goi Dell kha nang, co goi gan 1 GB)
$PhutCho  = 30     # thoi gian cho toi da cho moi goi khi cai
# =====================

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if ("$env:TD_MENU" -notmatch '^(dell|hang|driver|update)$') { $env:TD_MENU = 'dell' }     # noi quay lai khi bam M
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::DefaultConnectionLimit = 16

$Dell    = 'https://downloads.dell.com'
$Agent   = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'
$Build   = [Environment]::OSVersion.Version.Build
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
$Desktop = [Environment]::GetFolderPath('Desktop')
$LogFile = Join-Path $Desktop "Dell-NhatKy-$Stamp.txt"
$Report  = Join-Path $Desktop "Dell-BaoCao-$Stamp.html"
$Work    = Join-Path $env:SystemRoot ('Temp\dell_' + [guid]::NewGuid().ToString('N'))
$Mark    = 'HKLM:\SOFTWARE\TuanDuongPC\Dell'
$script:NeedReboot = $false
$Only = "$env:TD_ONLY"; $env:TD_ONLY = $null          # 'audio' = chi xu ly am thanh
$script:Extra = ''
$script:Found = New-Object System.Collections.ArrayList
if ($Only -eq 'audio') { $script:Extra = 'audioapp' }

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

# ---------- Tai va kiem tra ----------
function Get-DellUrl([string]$Path) {
    if (-not $Path -or $Path -match '\.\.|:|^[\\/]') { throw "Duong dan catalog khong hop le: $Path" }
    return "$Dell/$Path"
}

function Save-Url([string]$Url, [string]$File) {
    for ($try = 1; $try -le 3; $try++) {
        try {
            $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent
            $w.DownloadFile($Url, $File); return
        } catch { if ($try -eq 3) { throw }; Start-Sleep -Seconds (3 * $try) }
    }
}

function Test-Sha256([string]$File, [string]$Want) {
    return ($Want -match '^[0-9A-Fa-f]{64}$' -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Want)
}

function Test-DellSigned([string]$File) {
    $s = Get-AuthenticodeSignature -LiteralPath $File
    return ("$($s.Status)" -eq 'Valid' -and $s.SignerCertificate -and $s.SignerCertificate.Subject -match '(^|,\s*)O="?Dell (Technologies )?Inc\.?"?(,|$)')
}

function Read-CabXml([string]$Cab) {
    $dir = "$Cab.dir"
    [void](New-Item -ItemType Directory -Path $dir -Force)
    & expand.exe $Cab '-F:*' $dir | Out-Null
    $f = @(Get-ChildItem -LiteralPath $dir -Recurse -File | Sort-Object Length -Descending)
    if ($f.Count -eq 0) { throw 'Khong giai nen duoc catalog Dell.' }
    $x = New-Object System.Xml.XmlDocument; $x.XmlResolver = $null
    $x.Load($f[0].FullName)
    return ,$x
}

# ---------- Doc catalog ----------
function Get-Node($Node, [string]$Path) {
    # Bo qua namespace cua Dell: 'A/B' -> con A, con B
    $q = './' + ((($Path -split '/') | ForEach-Object { "*[local-name()='$_']" }) -join '/')
    return ,@($Node.SelectNodes($q))
}
function Get-Text($Node, [string]$Path) {
    $n = Get-Node $Node $Path
    if ($n.Count) { return $n[0].InnerText.Trim() }
    return ''
}
function Get-Sha256($Node) {
    foreach ($h in (Get-Node $Node 'Cryptography/Hash')) { if ($h.GetAttribute('algorithm') -eq 'SHA256') { return $h.InnerText.Trim() } }
    return ''
}

function Get-ModelCatalog([string]$Sku) {
    $cab = Join-Path $Work 'index.cab'
    Save-Url "$Dell/catalog/CatalogIndexPC.cab" $cab
    if (-not (Test-DellSigned $cab)) { throw 'Catalog tai ve khong co chu ky hop le cua Dell, dung lai de an toan.' }
    $index = Read-CabXml $cab
    foreach ($g in (Get-Node $index.DocumentElement 'GroupManifest')) {
        $hit = $false
        foreach ($m in (Get-Node $g 'SupportedSystems/Brand/Model')) { if ($m.GetAttribute('systemID') -eq $Sku) { $hit = $true } }
        if (-not $hit) { continue }
        $i = (Get-Node $g 'ManifestInformation')[0]
        $mcab = Join-Path $Work 'model.cab'
        Save-Url (Get-DellUrl $i.GetAttribute('path')) $mcab
        if (-not (Test-Sha256 $mcab (Get-Sha256 $i))) { throw 'Catalog cua dong may khong khop ma bam, dung lai.' }
        return ,(Read-CabXml $mcab)
    }
    return $null
}

function Get-DeviceId($Device) {
    # Chuyen ma trong catalog Dell thanh Hardware ID cua Windows
    foreach ($p in (Get-Node $Device 'PCIInfo')) {
        $v = $p.GetAttribute('vendorID'); $d = $p.GetAttribute('deviceID'); $sv = $p.GetAttribute('subVendorID'); $sd = $p.GetAttribute('subDeviceID')
        if (-not $v -or -not $d) { continue }
        if ($sv -and $sd) {
            "PCI\VEN_$v&DEV_$d&SUBSYS_$sd$sv"
            # Am thanh HD ghi nguoc: hang truoc, ma may sau
            "HDAUDIO\FUNC_01&VEN_$v&DEV_$d&SUBSYS_$sv$sd"
            "INTELAUDIO\FUNC_01&VEN_$v&DEV_$d&SUBSYS_$sv$sd"
            # Am thanh SoundWire tren may doi moi: khoa rieng, xem Get-DeviceKey
            "SOUNDWIRE:${v}:${d}:$sd$sv"
        } else {
            "PCI\VEN_$v&DEV_$d"
            "HDAUDIO\FUNC_01&VEN_$v&DEV_$d"
            "INTELAUDIO\FUNC_01&VEN_$v&DEV_$d"
        }
    }
    foreach ($p in (Get-Node $Device 'PnPInfo')) {
        $v = Get-Text $p 'PNPID'; $d = Get-Text $p 'PnPProductID'
        if ($v -and $d) { "USB\VID_$v&PID_$d" }
    }
    foreach ($p in (Get-Node $Device 'Generic')) { $p.InnerText.Trim() }
}

function Get-DellPackage($Catalog) {
    $arch = 'x64'
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $arch = 'arm64' } elseif (-not [Environment]::Is64BitOperatingSystem) { $arch = 'x86' }
    $win = 'Windows 10'; if ($Build -ge 22000) { $win = 'Windows 11' }
    foreach ($c in (Get-Node $Catalog.DocumentElement 'SoftwareComponent')) {
        $type = ''; $t = Get-Node $c 'ComponentType'
        if ($t.Count) { $type = $t[0].GetAttribute('value') }
        # APAC = ung dung; chi lay phan mem quan ly am thanh (MaxxAudio, Dolby, Realtek Console...)
        if ($type -ne 'DRVR' -and $type -ne 'BIOS' -and -not ($type -eq 'APAC' -and (Get-Text $c 'Category/Display') -match 'Audio')) { continue }
        $fit = 0
        foreach ($o in (Get-Node $c 'SupportedOperatingSystems/OperatingSystem')) {
            if ($o.GetAttribute('osArch') -ne $arch) { continue }
            $n = Get-Text $o 'Display'
            if ($n -like "$win*") { $fit = 2 } elseif ($fit -lt 1 -and $win -eq 'Windows 11' -and $n -like 'Windows 10*') { $fit = 1 }
        }
        if ($type -ne 'BIOS' -and $fit -eq 0) { continue }
        $date = [datetime]::MinValue
        [void][datetime]::TryParse($c.GetAttribute('dateTime'), [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$date)
        $url = ''; $info = Get-Node $c 'ImportantInfo'
        if ($info.Count) { $url = $info[0].GetAttribute('URL') }
        if ($url -notmatch '^https?://www\.dell\.com/') { $url = 'https://www.dell.com/support/home/' }

        # Goi DCH ghi phien ban tung INF; goi doi cu dung chung phien ban goi
        $infs = @()
        if ($type -eq 'DRVR') {
            $dch = Get-Node $c 'SupportedDCHDevices/Device'
            if ($dch.Count) {
                $infs = @(foreach ($d in $dch) {
                    $k = $d.GetAttribute('infType')
                    if ($k -ne 'base' -and $k -ne 'component') { continue }
                    [pscustomobject]@{ Kind = $k; Version = $d.GetAttribute('version'); Ids = @(Get-DeviceId $d) }
                })
            } else {
                $infs = @(foreach ($d in (Get-Node $c 'SupportedDevices/Device')) { [pscustomobject]@{ Kind = 'legacy'; Version = $c.GetAttribute('vendorVersion'); Ids = @(Get-DeviceId $d) } })
            }
        }
        [pscustomobject]@{
            Type = $type; Id = $c.GetAttribute('releaseID'); Name = (Get-Text $c 'Name/Display'); Category = (Get-Text $c 'Category/Display')
            Version = $c.GetAttribute('vendorVersion'); DellVersion = $c.GetAttribute('dellVersion'); Date = $date; Fit = $fit
            Path = $c.GetAttribute('path'); Size = [long]('0' + $c.GetAttribute('size')); Sha256 = (Get-Sha256 $c); Info = $url; Infs = $infs
        }
    }
}

# ---------- Thiet bi tren may ----------
function Get-Device {
    $codes = 1, 10, 18, 28, 31, 37, 39, 52
    $drv = @{}
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop)) { if ($x.DeviceID) { $drv[$x.DeviceID] = $x } }
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
        $code = [int]$d.ConfigManagerErrorCode
        if ($code -eq 45 -or $code -eq 22) { continue }
        $x = $drv["$($d.PNPDeviceID)"]
        $ids = @(@($d.HardwareID) + @($d.CompatibleID) | Where-Object { $_ })
        if ($ids.Count -eq 0) { continue }
        $name = $d.Name; if (-not $name) { $name = 'Thiet bi khong xac dinh' }
        [pscustomobject]@{
            Name = $name; Id = $d.PNPDeviceID; Code = $code; Class = "$($d.PNPClass)"; Ids = $ids
            Missing = (($codes -contains $code) -or ($d.Service -eq 'BasicDisplay' -and $d.PNPDeviceID -like 'PCI\*'))
            Version = "$($x.DriverVersion)"; Inbox = ("$($x.DriverProviderName)" -eq 'Microsoft')
        }
    }
}

function ConvertTo-Version([string]$Text) {
    $v = $null
    if ([version]::TryParse($Text.Trim(), [ref]$v)) { return $v }
    return $null
}

function Get-Marked([string]$Id) {
    # Mot so goi ghi phien ban khac cach danh so cua driver, nen nho goi da cai de khong cai lap lai
    try { return [bool](Get-ItemProperty -Path $Mark -Name $Id -ErrorAction Stop) } catch { return $false }
}

function Get-DeviceKey($Ids) {
    $keys = @{}
    foreach ($id in $Ids) {
        $keys[$id.ToUpperInvariant()] = 1
        $m = [regex]::Match($id, '^USB\\VID_\w{4}&PID_\w{4}', 'IgnoreCase')
        if ($m.Success) { $keys[$m.Value.ToUpperInvariant()] = 1 }
        # SNDW\CLASS_01&MAN_025D&PART_0711&...&SUBSYS_0C111028 hoac SOUNDWIRE\SDCA_06&MAN_025D&FUNC_1318&...
        $m = [regex]::Match($id, '^(?:SNDW|SOUNDWIRE)\\.*MAN_(\w{4})&(?:PART|FUNC)_(\w{4}).*SUBSYS_?(\w{8})', 'IgnoreCase')
        if ($m.Success) { $keys[("SOUNDWIRE:{0}:{1}:{2}" -f $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value).ToUpperInvariant()] = 1 }
    }
    return $keys
}

function Select-Package($Devices, $Packages) {
    # Lap bang tra: Hardware ID -> goi
    $map = @{}
    foreach ($p in $Packages) {
        if ($p.Type -ne 'DRVR' -or $p.Sha256 -notmatch '^[0-9A-Fa-f]{64}$' -or $p.Path -notmatch '\.exe$') { continue }
        foreach ($i in $p.Infs) {
            foreach ($id in $i.Ids) {
                $k = $id.ToUpperInvariant()
                if (-not $map.ContainsKey($k)) { $map[$k] = New-Object System.Collections.ArrayList }
                [void]$map[$k].Add([pscustomobject]@{ Package = $p; Inf = $i })
            }
        }
    }
    foreach ($d in $Devices) {
        $keys = Get-DeviceKey $d.Ids
        $hits = @(foreach ($k in $keys.Keys) { if ($map.ContainsKey($k)) { $map[$k] } })
        if (-not $d.Missing) { $hits = @($hits | Where-Object { $_.Package.Fit -eq 2 -and $_.Inf.Kind -ne 'component' -and $_.Package.Category -notmatch 'Storage|SATA|Serial ATA|RAID' }) }
        if ($hits.Count -eq 0) { continue }
        # Ban moi nhat: dung Windows truoc, roi phien ban INF, roi ngay phat hanh
        $best = @($hits | Sort-Object @{ E = { $_.Package.Fit } }, @{ E = { $v = ConvertTo-Version $_.Inf.Version; if ($v) { $v } else { [version]'0.0' } } }, @{ E = { $_.Package.Date } } -Descending)[0]
        $need = $d.Missing
        if (-not $need) {
            if (Get-Marked $best.Package.Id) { $need = $false }
            elseif ($d.Inbox) { $need = ($d.Class -match '^(Net|MEDIA|Display|Bluetooth)$') }
            else {
                $have = ConvertTo-Version $d.Version; $want = ConvertTo-Version $best.Inf.Version
                $need = ($have -and $want -and $want -gt $have)
            }
        }
        [pscustomobject]@{ Device = $d; Package = $best.Package; NewVersion = $best.Inf.Version; Need = [bool]$need }
    }
}

# ---------- Am thanh ----------
function Get-AudioApp($Devices, $Packages) {
    # Phan mem am thanh Dell cung cap cho dung dong may nay, moi loai lay ban moi nhat
    $ids = @($Devices | Where-Object { $_.Class -eq 'MEDIA' -or ($_.Ids -join ' ') -match 'HDAUDIO\\|INTELAUDIO\\|SNDW\\|SOUNDWIRE\\' } | ForEach-Object { $_.Ids; $_.Name }) -join ' '
    $store = @()
    try { $store = @(Get-AppxPackage -AllUsers -ErrorAction Stop | ForEach-Object { "$($_.Name)" }) } catch { try { $store = @(Get-AppxPackage | ForEach-Object { "$($_.Name)" }) } catch {} }
    $seen = @{}
    foreach ($p in @($Packages | Where-Object { $_.Type -eq 'APAC' -and ($_.Web -or $_.Sha256 -match '^[0-9A-Fa-f]{64}$') -and $_.Path -match '\.exe$' } | Sort-Object Fit, Date -Descending)) {
        $kind = ''
        foreach ($k in 'Maxx', 'Waves', 'Dolby', 'Realtek', 'Cirrus', 'Nahimic') { if ($p.Name -match $k) { $kind = $k; break } }
        if ($kind -eq 'Waves') { $kind = 'Maxx' }
        if (-not $kind) { $kind = $p.Name }
        if ($seen.ContainsKey($kind)) { continue }
        $seen[$kind] = 1
        # May dung chip Cirrus Logic khong ho tro MaxxAudio
        if ($kind -eq 'Maxx' -and $ids -match 'VEN_1013|Cirrus' -and $ids -notmatch 'VEN_10EC|MAN_025D|Realtek') { continue }
        $have = @($store | Where-Object { $_ -match $kind }).Count -gt 0 -or (Get-Marked $p.Id)
        [pscustomobject]@{ Package = $p; Installed = $have; Block = $false }
    }
}

function Test-Optimizer {
    # Dell dan khong cai Waves chung voi Dell Optimizer (kbdoc 000183947)
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        if (@(Get-ItemProperty -Path $k -ErrorAction SilentlyContinue | Where-Object { "$($_.DisplayName)" -match '^Dell ?Optimizer' }).Count) { return $true }
    }
    try { if (@(Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { "$($_.Name)" -match 'DellOptimizer' }).Count) { return $true } } catch {}
    return $false
}

function Get-StoreId([string]$Dir) {
    # Mot so goi cua Dell chi dan sang Microsoft Store: tim ma ung dung trong goi
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -lt 30MB })) {
        $b = [IO.File]::ReadAllBytes($f.FullName)
        foreach ($t in [Text.Encoding]::ASCII.GetString($b), [Text.Encoding]::Unicode.GetString($b)) {
            $m = [regex]::Match($t, '(?:ProductId=|/detail/|/p/[\w-]+/)(9[0-9A-Z]{11})(?![0-9A-Z])', 'IgnoreCase')
            if ($m.Success) { return $m.Groups[1].Value.ToUpperInvariant() }
        }
    }
    return ''
}

function Install-AudioApp($P) {
    Log "  $($P.Name) $($P.Version)" 'White'
    $bad = Test-Package $P
    if ($bad) { return $bad }
    $dir = Join-Path $Work ($P.Id + '_app')
    try {
        $x = Start-Process -FilePath $P.File -ArgumentList '/s', "/e=`"$dir`"" -PassThru -WindowStyle Hidden
        [void]$x.WaitForExit(5 * 60000)
    } catch {}
    $id = ''
    if ((Test-Path -LiteralPath $dir) -and -not @(Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(appx|appxbundle|msix|msixbundle)$' }).Count) { $id = Get-StoreId $dir }
    if (-not $id) { return (Install-Package $P) }

    Log "     Ung dung nay nam tren Microsoft Store (ma $id)"
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
        & winget.exe install --id $id --source msstore --silent --accept-package-agreements --accept-source-agreements | Out-Host
        if ($LASTEXITCODE -eq 0) { Set-Marked $P.Id; Log '     => Da cai' 'Green'; return 'Da cai tu Microsoft Store' }
        Log "     winget khong cai duoc (ma $LASTEXITCODE), mo Microsoft Store." 'Yellow'; Log '     Giai thich: winget loi, thuong do Microsoft Store chua cap nhat hoac chua dang nhap. Bam Get / Install trong cua so Store vua mo.' 'Cyan'
    }
    Start-Process explorer.exe -ArgumentList "ms-windows-store://pdp/?ProductId=$id"
    return 'Da mo Microsoft Store, bam Install / Cai dat de hoan tat'
}

function Get-Priority($P) {
    # Thu tu uu tien: VGA, chipset, audio, chuot va ban phim, mang, roi cac loai khac
    $c = "$($P.Category)"; $n = "$($P.Name)"
    if ($P.Type -eq 'BIOS') { return 9 }      # BIOS luon cai sau cung
    if ($P.Type -eq 'APAC') { return 3 }      # phan mem am thanh, ngay sau driver audio
    if ($c -match 'Video|Graphics|Display' -or $n -match 'Graphics Driver') { return 0 }
    if ($c -match 'Chipset') { return 1 }
    if ($c -match 'Audio') { return 2 }
    if ($c -match 'Mouse|Keyboard|Input' -or $n -match 'Touchpad|Keyboard|Mouse') { return 4 }
    if ($c -match 'Network|Modem|Communications|Wireless' -or $n -match 'Wi-?Fi|Bluetooth|Ethernet|WLAN') { return 5 }
    return 6
}

function Wait-Dell {
    # Cai driver mang co the lam ngat mang vai giay
    for ($i = 0; $i -lt 12; $i++) {
        try { $q = [Net.WebRequest]::Create("$Dell/catalog/CatalogIndexPC.cab"); $q.Method = 'HEAD'; $q.UserAgent = $Agent; $q.Timeout = 10000; $q.GetResponse().Close(); return $true } catch { Start-Sleep -Seconds 5 }
    }
    return $false
}

function Get-NewBios($Packages) {
    $have = "$((Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion)"
    $b = @($Packages | Where-Object { $_.Type -eq 'BIOS' } | Sort-Object Date -Descending)
    if ($b.Count -eq 0 -or -not $have) { return $null }
    $x = ConvertTo-Version $have; $y = ConvertTo-Version $b[0].DellVersion
    if ($x -and $y) { $newer = ($y -gt $x) } else { $newer = ("$have" -match '^A\d+$' -and $b[0].DellVersion -match '^A\d+$' -and [int]$b[0].DellVersion.Substring(1) -gt [int]$have.Substring(1)) }
    if ($newer) { return [pscustomobject]@{ Have = $have; New = $b[0].DellVersion; Info = $b[0].Info } }
    return $null
}

# ---------- Tai song song va cai ----------
function Start-Save($Packages) {
    # Bat dau tai ngam theo dung thu tu cai. Goi nao tai xong thi cai duoc ngay, khong cho tai het
    $pool = [runspacefactory]::CreateRunspacePool(1, $SoLuong); $pool.Open()
    $run = @(foreach ($p in $Packages) {
        $p | Add-Member -NotePropertyName File -NotePropertyValue (Join-Path $Work ($p.Id + '.exe')) -Force
        $ps = [powershell]::Create(); $ps.RunspacePool = $pool
        [void]$ps.AddScript({
            param($Url, $File, $Agent, $Url2)
            for ($i = 0; $i -lt 8; $i++) {
                try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent; $u = $Url; if ($Url2 -and $i % 2) { $u = $Url2 }; $w.DownloadFile($u, $File); return 'OK' } catch { $e = $_.Exception.Message; if ($i -and $e -match '404') { return $e }; Start-Sleep -Seconds 3 }
            }
            return $e
        }.ToString()).AddArgument($(if ($p.Web) { $p.Url } else { Get-DellUrl $p.Path })).AddArgument($p.File).AddArgument($Agent).AddArgument($(if ($p.Web) { Get-DellUrl $p.Path } else { '' }))
        [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Package = $p; Xong = $false }
    })
    return [pscustomobject]@{ Pool = $pool; Run = $run; Dem = 0 }
}

function Wait-Save($Tai, [string]$Id) {
    # Cho tai xong mot goi, hoac tat ca neu khong ghi Id
    foreach ($x in $Tai.Run) {
        if ($x.Xong -or ($Id -and $x.Package.Id -ne $Id)) { continue }
        if (-not $x.Handle.IsCompleted) { Log "  Cho tai $($x.Package.Name)..." }
        $r = ''; try { $r = "$(@($x.PS.EndInvoke($x.Handle))[0])" } catch { $r = $_.Exception.Message }
        $x.PS.Dispose(); $x.Xong = $true; $Tai.Dem++
        if ($r -eq 'OK') { Log "  [$($Tai.Dem)/$($Tai.Run.Count)] Da tai $($x.Package.Name)" } else { Log "  [$($Tai.Dem)/$($Tai.Run.Count)] Tai loi $($x.Package.Name): $r" 'Yellow' }
    }
}

function Stop-Save($Tai) { if ($Tai) { try { $Tai.Pool.Close() } catch {} } }

function Save-Package($Packages) { $tai = Start-Save $Packages; try { Wait-Save $tai } finally { Stop-Save $tai } }

function Set-Marked([string]$Id) {
    try { if (-not (Test-Path $Mark)) { [void](New-Item -Path $Mark -Force) }; [void](New-ItemProperty -Path $Mark -Name $Id -Value (Get-Date -Format 'yyyy-MM-dd') -Force) } catch {}
}

function Test-Package($P) {
    # Tra ve ly do neu khong duoc cai, rong neu hop le
    if (-not (Test-Path -LiteralPath $P.File)) { return 'Khong tai duoc' }
    # Goi lay tu trang web Dell co the khong kem ma bam, khi do dua vao chu ky so cua Dell o buoc sau
    if (-not ($P.Web -and -not $P.Sha256) -and -not (Test-Sha256 $P.File $P.Sha256)) { Log '     Ma bam khong khop, bo qua.' 'Red'; return 'Ma bam khong khop, khong cai' }
    if (-not (Test-DellSigned $P.File)) { Log '     Khong co chu ky hop le cua Dell, bo qua.' 'Red'; return 'Chu ky khong hop le, khong cai' }
    return ''
}

function Test-VgaIntel($P) { return ($P.Type -eq 'DRVR' -and "$($P.Category) $($P.Name)" -match 'Video|Graphics|Display' -and $P.Name -match 'Intel' -and $P.Name -notmatch 'NVIDIA|AMD|Radeon') }

function Start-Package($P, [switch]$Force) {
    # Kiem tra va chay goi, khong cho xong. Loi = ly do khong chay duoc
    if ($P.Type -ne 'APAC' -or $P.Category -notmatch 'Audio') { Log "  $($P.Name) $($P.Version)" 'White' }
    $bad = Test-Package $P
    if ($bad) { return [pscustomobject]@{ P = $P; Loi = $bad; Proc = $null; Log = '' } }
    $log = Join-Path $Work ($P.Id + '.log')
    $opt = @('/s', "/l=`"$log`""); if ($Force) { $opt += '/f' }
    $proc = Start-Process -FilePath $P.File -ArgumentList $opt -PassThru -WindowStyle Hidden
    $null = $proc.Handle     # can de doc duoc ma thoat
    return [pscustomobject]@{ P = $P; Loi = ''; Proc = $proc; Log = $log }
}

function Install-Package($P, [switch]$Force) { return (Complete-Package @(Start-Package $P -Force:$Force)[-1]) }

function Complete-Package($Chay) {
    # Cho goi cai xong va doc ket qua
    if ($Chay.Loi) { return $Chay.Loi }
    $P = $Chay.P; $proc = $Chay.Proc; $log = $Chay.Log
    if (-not $proc.WaitForExit($PhutCho * 60000)) { Log "     Qua $PhutCho phut chua xong, chuyen goi khac." 'Yellow'; $script:NeedReboot = $true; return 'Cai qua lau, chua ro ket qua' }
    $code = $proc.ExitCode
    if (Test-Path -LiteralPath $log) { try { Add-Content -LiteralPath $LogFile -Value (Get-Content -LiteralPath $log -Raw) -Encoding UTF8 } catch {} }
    if ($code -eq 0 -or $code -eq 2 -or $code -eq 6) {
        Set-Marked $P.Id
        if ($code -ne 0) { $script:NeedReboot = $true; Log '     => Da cai, can khoi dong lai' 'Green'; return 'Da cai, can khoi dong lai' }
        Log '     => Da cai' 'Green'; return 'Da cai'
    }
    $why = 'Cai khong thanh cong'
    if ($code -eq 3) { $why = 'Goi tu choi cai: da co ban bang hoac moi hon' } elseif ($code -eq 5) { $why = 'Goi tu choi cai: khong danh cho may hoac Windows nay' } elseif ($code -eq 4) { $why = 'Thieu phan mem can cai truoc' }
    Log "     => $why (ma $code)" 'Yellow'
    return "$why (ma $code)"
}

# ---------- Bao cao ----------
$MaTouchpad  = '^(ACPI|HID)\\(VEN_)?(DLL0|DELL&DEV_0|DELL0|DLL&DEV_0|SYN|ALP|ETD|ELAN|CRQ|CIRQ|GXTP|GDIX|MSFT0001)|PNP0C50|PNP0F[01]|UP:000D_U:0005'
$MaTieng     = '^(HDAUDIO|INTELAUDIO|SNDW|SOUNDWIRE)\\|&CC_040[13]|&CC_0480|USB\\Class_01'
$MaCodec     = '^(HDAUDIO|INTELAUDIO)\\FUNC_01&VEN_(?!8086|10DE|1002|1AEC)|^(SNDW|SOUNDWIRE)\\'     # chip am thanh cua may, khong tinh am thanh HDMI
$NhomKhac = 'Khac (ControlVault, van tay...)'      # driver ngoai 6 nhom, chi hien khi may dang thieu dung driver do; rieng ControlVault luon hien

function Test-DellOnly($Dev) {
    # Audio va touchpad bat buoc dung driver Dell; thiet bi khac Dell khong co thi duoc lay tu Microsoft Catalog
    return ($Dev.Class -match '^(MEDIA|AudioProcessingObject|Mouse)$' -or @(@($Dev.Ids) + @($Dev.Id) | Where-Object { $_ -match $MaTieng -or $_ -match $MaTouchpad }).Count -gt 0)
}

function Get-DellGroup([string]$Category, [string]$Name, [string]$Type) {
    # 6 nhom giong trang ho tro cua Dell; rong = khong hien (dock, ung dung khac...)
    if ($Type -eq 'BIOS' -or $Category -match 'BIOS') { return 'BIOS' }
    if ($Category -match 'Dock') { return '' }
    if ($Category -match 'Audio') { return 'Audio' }
    if ($Category -match 'Chipset') { return 'Chipset' }
    if ($Category -match 'Mouse|Keyboard|Input|Touch') { return 'Mouse, Keyboard & Input Devices' }
    if ($Category -match 'Network|Modem|Communications|Wireless|Ethernet') { return 'Network, Ethernet & Wireless' }
    if ($Category -match 'Video|Graphics') { return 'Video' }
    if ($Type -eq 'DRVR') { return $NhomKhac }
    return ''
}

function Get-ExtraPackage([string]$Model) {
    # Goi co tren trang ho tro cua Dell nhung catalog tu dong khong co (vd. Intel Chipset, NVIDIA MX250). Danh sach: lib/dell-bosung.json
    $num = @([regex]::Matches($Model, '(?<!\d)\d{4}(?!\d)') | ForEach-Object { $_.Value })
    if ($num.Count -eq 0 -or $Model -match 'Rugged') { return }
    $family = ''; foreach ($f in 'Vostro', 'OptiPlex', 'Latitude', 'Precision', 'XPS', 'Inspiron', 'ChengMing') { if ($Model -match $f) { $family = $f; break } }
    if (-not $family -and $Model -match '\bG\d{1,2}\b') { $family = 'G' }
    if (-not $family) { return }
    try { $json = Invoke-RestMethod -Uri "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/lib/dell-bosung.json" -TimeoutSec 60 -ErrorAction Stop }
    catch { Log "Khong tai duoc danh sach bo sung: $($_.Exception.Message)" 'Yellow'; return }
    if ($json -is [string]) { $json = $json | ConvertFrom-Json }
    $script:BoSung = $json
    # May da doi chieu voi trang Dell thi $x.Web ghi goi do danh cho Windows nao (rong = khong ro); chi lay dung cac goi trang Dell dang liet ke
    $key = "$family $($num[-1])"; $win = 'Windows 10'; if ($Build -ge 22000) { $win = 'Windows 11' }
    $web = @($json | Where-Object { $_.Web -and $null -ne $_.Web.$key -and ($_.Web.$key -eq '' -or $_.Web.$key -match $win) })
    if ($web.Count) { $json = $web }
    foreach ($x in $json) {
        if ($x.Path -notmatch '^FOLDER\d+M/\d+/[\w.\-]+\.exe$' -or $x.Type -eq 'BIOS') { continue }
        if (@($x.Models.$family) -notcontains $num[-1]) { continue }
        # Cung so may nhung khac kieu (vd. OptiPlex 7090 va 7090 Ultra) dung goi khac nhau
        if ($x.May -and $x.May.$key -and $Model -notmatch $x.May.$key) { continue }
        $kind = 'Driver'; if ($x.Type -eq 'APAC') { $kind = 'Ung dung' } elseif ($x.Type -eq 'FRMW') { $kind = 'Firmware' }
        $os = $x.Os; if ($web.Count) { $os = $x.Web.$key }
        [pscustomobject]@{ Type = $x.Type; Kind = $kind; Group = (Get-DellGroup $x.Category $x.Name $x.Type); Category = $x.Category; Name = $x.Name; Id = $x.Id; Path = $x.Path; Sha256 = "$($x.Sha256)"
            Fit = 0; Note = ''; Tick = $false; Version = $x.Version; Date = [datetime]::ParseExact($x.Date, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture); Size = [long]$x.Size; Os = $os; Site = [bool]$web.Count
            Url = "https://dl.dell.com/$($x.Path)"; Info = "https://www.dell.com/support/home/en-us/drivers/driversdetails?driverid=$($x.Id)"; Web = $true }
    }
}

function Get-DellList($Catalog, $Plan, $Apps, $Extra) {
    # Goi moi nhat trong catalog cua dong may, thuoc 6 nhom tren
    $all = @(foreach ($c in (Get-Node $Catalog.DocumentElement 'SoftwareComponent')) {
        try { $url = [uri]::EscapeUriString((Get-DellUrl $c.GetAttribute('path'))) } catch { continue }
        $type = ''; $t = Get-Node $c 'ComponentType'; if ($t.Count) { $type = $t[0].GetAttribute('value') }
        $kind = switch ($type) { 'DRVR' { 'Driver' } 'BIOS' { 'BIOS' } 'FRMW' { 'Firmware' } 'APAC' { 'Ung dung' } 'APP' { 'Ung dung' } default { $type } }
        $cat = Get-Text $c 'Category/Display'; $name = Get-Text $c 'Name/Display'
        $group = Get-DellGroup $cat $name $type
        if (-not $group) { continue }
        $date = [datetime]::MinValue
        [void][datetime]::TryParse($c.GetAttribute('dateTime'), [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$date)
        $os = @($(foreach ($o in (Get-Node $c 'SupportedOperatingSystems/OperatingSystem')) { [regex]::Match((Get-Text $o 'Display'), 'Windows \d+').Value }) | Where-Object { $_ } | Sort-Object -Unique) -join ', '
        $info = ''; $n = Get-Node $c 'ImportantInfo'; if ($n.Count) { $info = $n[0].GetAttribute('URL') }
        if ($info -notmatch '^https?://www\.dell\.com/') { $info = '' }
        [pscustomobject]@{ Type = $type; Kind = $kind; Group = $group; Category = $cat; Name = $name; Id = $c.GetAttribute('releaseID'); Path = $c.GetAttribute('path'); Sha256 = (Get-Sha256 $c); Fit = 0; Note = ''; Tick = $false; Version = $c.GetAttribute('vendorVersion'); Date = $date; Size = [long]('0' + $c.GetAttribute('size')); Os = $os; Url = $url; Info = $info; Web = $false; Site = $false }
    })
    $ids = @{}; foreach ($p in $all) { $ids[$p.Id] = 1 }
    $site = @{}; foreach ($x in $Extra) { if ($x -and $x.Site) { $site[$x.Id] = 1 } }
    $all += @($Extra | Where-Object { $_ -and -not $ids.ContainsKey($_.Id) })
    # Moi ten goi chi giu ban moi nhat; uu tien ban ho tro dung Windows dang dung, de khong hien nham ban chi danh cho Windows khac
    $win = 'Windows 10'; if ($Build -ge 22000) { $win = 'Windows 11' }
    # Goi da khop ma phan cung voi may thi giu dung goi do
    $keep = @{}; foreach ($x in @($Plan) + @($Apps)) { if ($x) { $keep[$x.Package.Id] = 1 } }
    $seen = @{}
    foreach ($p in $all) { $p.Fit = [int]($p.Os -eq '' -or $p.Os -match $win) }
    # Trang Dell co khi liet ke vai goi trung ten cho linh kien khac nhau (vd. 2 loai card mang Realtek): giu ca, tru khi da biet dung goi nao khop
    $count = @{}; foreach ($p in $all) { if ($site.ContainsKey($p.Id)) { $k = $p.Group + '|' + $p.Name; $count[$k] = 1 + [int]$count[$k] } }
    $all | Sort-Object @{ E = { [int]$keep.ContainsKey($_.Id) } }, Fit, Date -Descending | Where-Object {
        $k = $_.Group + '|' + $_.Name
        if (-not $seen.ContainsKey($k)) { $seen[$k] = $_.Id; $true }
        else { $keep.ContainsKey($_.Id) -or ($site.ContainsKey($_.Id) -and $count[$k] -gt 1 -and -not $keep.ContainsKey($seen[$k])) }
    } | Sort-Object Group, Name, @{ E = 'Date'; Descending = $true }
}

function Show-Check($List) {
    # Bang kiem cac loai driver chinh: loai nao co goi cho may nay, loai nao Dell khong dang
    $kinds = [ordered]@{
        'Intel Chipset' = 'Intel.*Chipset'; 'ST Free Fall' = 'STMicro.*Free ?Fall'; 'Intel Management Engine' = 'Management Engine'
        'Intel Graphics' = 'Intel.*Graphics.*Driver'; 'NVIDIA Graphics' = 'NVIDIA.*Driver'; 'Dell Touchpad' = 'Touchpad Driver'
        'Realtek Card Reader' = 'Realtek.*Card Reader'; 'Realtek Audio' = 'Realtek.*(High Definition|HD) Audio|Realtek Audio'; 'Waves Audio' = 'Waves|MaxxAudio'
        'Intel PPM' = 'PPM Provisioning'; 'Intel Dynamic Tuning' = 'Dynamic (Tuning|Platform)'; 'Intel Thunderbolt' = 'Thunderbolt.*Driver'
        'Intel Integrated Sensor' = 'Integrated Sensor'; 'Card Reader khac' = '^(?!.*Realtek).*Card Reader'; 'Intel Serial IO' = 'Serial.?IO'
        'Dell ControlVault' = 'ControlVault'; 'Intel HID Event Filter' = 'HID Event'
    }
    $no = @(); $yes = 0
    foreach ($k in $kinds.Keys) { if (@($List | Where-Object { $_.Fit -and $_.Name -match $kinds[$k] }).Count) { $yes++ } else { $no += $k } }
    Log "Kiem $($kinds.Count) loai driver chinh: co $yes loai trong bang chon." 'White'
    if ($no.Count) { Log "  Khong thay trong danh sach Dell cho may va Windows nay: $($no -join ', ')"; Log '  (binh thuong neu may khong co linh kien do, vd. khong co card NVIDIA, Thunderbolt, o cung HDD)' }
}

function Set-Advice($List, $Devices, $Plan, $Apps, $Bios) {
    # Ghi tinh trang tung goi va tich san goi nen cai
    $hint = @{}      # nhom -> mau ten goi hop voi thiet bi con thieu ma catalog khong ghi ma
    $known = @($Plan | ForEach-Object { $_.Device.Id })
    foreach ($d in @($Devices | Where-Object { $_.Missing -and $known -notcontains $_.Id })) {
        $t = $d.Ids -join ' '
        $g = 'Chipset'; $m = '.'
        if ($t -match 'CC_03') { $g = 'Video'; if ($t -match 'VEN_10DE') { $m = 'NVIDIA' } elseif ($t -match 'VEN_1002') { $m = 'AMD|Radeon' } else { $m = 'Intel' } }
        elseif ($t -match 'CC_040|HDAUDIO\\|INTELAUDIO\\|SNDW\\|SOUNDWIRE\\') { $g = 'Audio'; $m = '^(?!.*USB)' }
        elseif (@($d.Ids | Where-Object { $_ -match $MaTouchpad }).Count) { $g = 'Mouse, Keyboard & Input Devices'; $m = 'Touchpad' }
        elseif ($t -match 'CC_02|Class_E0') {
            $g = 'Network, Ethernet & Wireless'
            $v = switch -Regex ($t) { 'VEN_8086|VID_8087' { 'Intel'; break } 'VEN_10EC|VID_0BDA' { 'Realtek'; break } 'VEN_168C|VEN_17CB|VID_0CF3' { '(Qualcomm|Killer)'; break } 'VEN_14C3|VID_0E8D' { 'MediaTek'; break } default { '' } }
            $w = '(Wi-?Fi|WLAN)'; if ($t -match 'CC_0200') { $w = 'Ethernet' } elseif ($t -match 'Class_E0') { $w = 'Bluetooth' }
            $m = "(?=.*$v)(?=.*$w)"
        }
        elseif ($t -match 'VID_0A5C&PID_58') { $g = $NhomKhac; $m = 'ControlVault' }       # Broadcom USH: van tay, the thong minh
        elseif ($t -match 'CC_010[46]') { $g = $NhomKhac; $m = 'Rapid Storage' }
        elseif ($t -match 'ACPI\\\*?(VEN_)?SMO88') { $m = 'Free Fall' }
        elseif ($t -match 'VEN_10EC') { $m = 'Realtek.*Card Reader' }
        elseif ($t -match 'VEN_17A0') { $m = 'Genesys' }
        elseif ($t -match 'VEN_8086') { $m = 'Intel' }
        elseif ($d.Id -like 'USB\*') { $g = $NhomKhac; $m = 'Fingerprint' }
        if ($g -ne $NhomKhac -and -not @($List | Where-Object { $_.Group -eq $g -and $_.Type -eq 'DRVR' -and $_.Name -match $m }).Count) { $m = '.' }     # khong goi nao dung hang: goi y ca nhom
        if ($hint[$g]) { $hint[$g] += "|$m" } else { $hint[$g] = $m }
    }
    # Chip am thanh chay driver co san cua Windows: khong bao thieu, nhung bat buoc dung ban Dell nen van tich san
    $plain = @($Devices | Where-Object { -not $_.Missing -and $_.Inbox -and @(@($_.Ids) + @($_.Id) | Where-Object { $_ -match $MaCodec }).Count } | ForEach-Object { $_.Id })
    $exact = @($Plan | Where-Object { $plain -contains $_.Device.Id -and $_.Package.Type -eq 'DRVR' }).Count
    $inList = @{}; foreach ($p in $List) { $inList[$p.Id] = 1 }
    $done = @{}      # goi y: moi ten chi tich ban moi nhat; card man hinh moi hang chi tich mot goi
    foreach ($p in @($List | Sort-Object Fit, Date -Descending)) {
        $x = @($Plan | Where-Object { $_.Package.Id -eq $p.Id -or ($_.Package.Name -eq $p.Name -and -not $inList.ContainsKey($_.Package.Id)) })
        $a = @($Apps | Where-Object { $_.Package.Id -eq $p.Id -or ($_.Package.Name -eq $p.Name -and -not $inList.ContainsKey($_.Package.Id)) })
        $one = $p.Group + '|' + $p.Name; if ($p.Group -eq 'Video') { $one = 'Video|' + [regex]::Match($p.Name, 'NVIDIA|AMD|Intel').Value }
        $lack = @($x | Where-Object { $_.Need -and $_.Device.Missing }); $old = @($x | Where-Object { $_.Need -and -not $_.Device.Missing })
        if ($p.Path -notmatch '\.exe$' -or (-not $p.Web -and $p.Sha256 -notmatch '^[0-9A-Fa-f]{64}$')) { $p.Note = 'Chi tai thu cong' }
        elseif ($p.Type -eq 'BIOS') { if ($Bios) { $p.Note = "Co ban moi, dang dung $($Bios.Have)" } else { $p.Note = 'Khong thay ban moi hon' } }
        elseif (-not $p.Fit) { $p.Note = 'Khong ghi ho tro Windows nay' }
        elseif ($lack.Count) { $p.Note = 'THIEU DRIVER'; $p.Tick = $true }
        elseif ($p.Type -eq 'DRVR' -and $hint[$p.Group] -and $p.Name -match $hint[$p.Group] -and ($p.Name -notmatch 'Firmware' -or $p.Name -match 'ControlVault') -and -not (Get-Marked $p.Id)) {
            if ($done.ContainsKey($one)) { $p.Note = 'Thu goi nay neu goi NEN CAI cung loai khong nhan' } else { $done[$one] = 1; $p.Note = 'NEN CAI, may con thieu driver nhom nay'; $p.Tick = $true }
        }
        elseif ($plain.Count -and $p.Group -eq 'Audio' -and $p.Type -eq 'DRVR' -and $p.Name -notmatch 'USB' -and -not (Get-Marked $p.Id) -and -not $done.ContainsKey('am thanh') -and (-not $exact -or @($x | Where-Object { $plain -contains $_.Device.Id }).Count)) {
            $done['am thanh'] = 1; $p.Note = 'NEN CAI, audio dang dung driver chung cua Windows'; $p.Tick = $true
        }
        elseif ($a.Count) { if ($a[0].Installed) { $p.Note = 'Da co' } elseif ($a[0].Block) { $p.Note = 'Chua cai. Nen go Dell Optimizer'; $p.Tick = $true } else { $p.Note = 'Chua cai'; $p.Tick = $true } }
        elseif ($old.Count) { $p.Note = "Co ban moi, dang dung $($old[0].Device.Version)" }
        elseif ($x.Count) { $p.Note = 'Da moi nhat' }
        elseif (Get-Marked $p.Id) { $p.Note = 'Da cai truoc do' }
    }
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
        $web = & $mk 'Mo trang Dell' 120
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
    $html = "<h2 id='tai'>Link tai tu Dell: $($all.Count) goi moi nhat cua dong may nay</h2><p>Bam ten goi de tai thang tu downloads.dell.com, tai xong mo file .exe de cai.</p>`n"
    $groups = @($all | Group-Object Group | Sort-Object Name)
    $html += '<p>' + (@(for ($i = 0; $i -lt $groups.Count; $i++) { "<a href='#n$i'>$(& $e $groups[$i].Name)</a> ($($groups[$i].Count))" }) -join ' &middot; ') + "</p>`n"
    for ($i = 0; $i -lt $groups.Count; $i++) {
        $html += "<h3 id='n$i'>$(& $e $groups[$i].Name)</h3><table><tr><th>Goi</th><th>Phien ban</th><th>Ngay</th><th>Dung luong</th><th>Windows</th><th>Tinh trang</th></tr>`n"
        foreach ($p in @($groups[$i].Group | Sort-Object Name)) {
            $st = $p.Note; if ($Result[$p.Id]) { $st = $Result[$p.Id] }
            $cls = ''; if ($st -like 'Da cai*') { $cls = 'ok' } elseif ($Result[$p.Id] -or $p.Tick) { $cls = 'bad' }
            $d = ''; if ($p.Date -gt [datetime]::MinValue) { $d = $p.Date.ToString('dd/MM/yyyy') }
            $size = "$([math]::Round($p.Size / 1MB)) MB"; if ($p.Size -lt 1MB) { $size = '< 1 MB' }; if (-not $p.Size) { $size = '' }
            $more = ''; if ($p.Info) { $more = " - <a href='$(& $e $p.Info)'>trang Dell</a>" }
            $html += "<tr><td><a href='$(& $e $p.Url)'>$(& $e $p.Name)</a><br><small>$(& $e $p.Kind)$more</small></td><td>$(& $e $p.Version)</td><td>$d</td><td>$size</td><td>$(& $e $p.Os)</td><td class='$cls'>$(& $e $st)<br><small>$(& $e (Get-Why $st))</small></td></tr>`n"
        }
        $html += "</table>`n"
    }
    return $html
}

function Get-WavesTable([string]$Model, $Devices) {
    # Moi ban Waves MaxxAudio co tren trang Dell, de tu chon va tai tay
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $json = $script:BoSung
    if (-not $json) {
        $json = Invoke-RestMethod -Uri "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/lib/dell-bosung.json" -TimeoutSec 60 -ErrorAction Stop
        if ($json -is [string]) { $json = $json | ConvertFrom-Json }
    }
    $list = @($json | Where-Object { $_.Name -match 'Waves' -and $_.Path -match '^FOLDER\d+M/\d+/[\w.\-]+\.exe$' } | Sort-Object @{ E = { ConvertTo-Version $_.Version } }, Date -Descending)
    if (-not $list.Count) { return '' }
    $chip = @(foreach ($d in $Devices) {
        $m = [regex]::Match(($d.Ids -join ' '), '(?:HDAUDIO|INTELAUDIO)\\FUNC_01&VEN_10EC&DEV_(\w{4})')
        if ($m.Success) { "ALC$($m.Groups[1].Value.TrimStart('0')), driver $($d.Version)" }
    } ) | Select-Object -Unique
    # Cap chip + driver ghi trong file Readme kem bo suu tap Waves cua cua hang
    $run = @{ '5.0.41.0' = 'ALC236 + 6.0.9780.1'; '4.0.53.0' = 'ALC236, ALC295 + 6.0.9780.1'; '2.0.54.0' = 'ALC236 + 6.0.9384.1' }
    $num = @([regex]::Matches($Model, '(?<!\d)\d{4}(?!\d)') | ForEach-Object { $_.Value })
    $html = "<h2 id='waves'>Tat ca ban Waves MaxxAudio cua Dell: $($list.Count) goi</h2><p>Dung khi bang chon khong co Waves cho may nay. Chon mot ban, bam ten de tai, tai xong mo file .exe de cai."
    if ($chip) { $html += " <b>Chip am thanh may nay: $(& $e ($chip -join '; ')).</b>" }
    $html += "</p><p>Cai driver Realtek cua Dell truoc, roi moi cai Waves. Ban khong ghi dong may nay thi Dell khong bao dam: bo cai co the tu choi, hoac cai duoc nhung mo len bao loi. Khi do go ra va thu ban khac.</p>`n"
    $html += "<table><tr><th>Phien ban</th><th>Ngay</th><th>Dung luong</th><th>Windows</th><th>Dell ghi cho cac may</th><th>Chip + driver hop (theo file Readme)</th></tr>`n"
    foreach ($p in $list) {
        $fit = $false
        $sys = @(foreach ($f in $p.Models.PSObject.Properties) {
            if ($Model -match $f.Name -and $num.Count -and @($f.Value) -contains $num[-1] -and -not ($p.May -and $p.May."$($f.Name) $($num[-1])" -and $Model -notmatch $p.May."$($f.Name) $($num[-1])")) { $fit = $true }
            "$($f.Name) $(@($f.Value | Sort-Object) -join ', ')"
        }) -join '; '
        $me = ''; if ($fit) { $me = " <b class='ok'>(co ghi may nay)</b>" }
        $size = ''; if ($p.Size) { $size = "$([math]::Round($p.Size / 1MB)) MB" }
        $html += "<tr><td><a style='white-space:nowrap' href='$(& $e "https://dl.dell.com/$($p.Path)")'>Waves $(& $e $p.Version)</a>$me<br><small>$(& $e $p.Id) - <a href='$(& $e "https://www.dell.com/support/home/en-us/drivers/driversdetails?driverid=$($p.Id)")'>trang Dell</a></small></td><td>$(& $e ([datetime]::ParseExact($p.Date, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture).ToString('dd/MM/yyyy')))</td><td>$size</td><td>$(& $e $p.Os)</td><td><small style='word-break:normal'>$(& $e $sys)</small></td><td>$(& $e $run[$p.Version])</td></tr>`n"
    }
    return $html + "</table>`n"
}

function Write-Report($Plan, $Result, $After, $Bios, $Cs, $Serial, $Apps, $Links) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $rows = ''
    $now = @{}; foreach ($d in $After) { $now[$d.Id] = $d }
    foreach ($x in $Plan) {
        $r = $Result[$x.Package.Id]; if (-not $r) { $r = 'Dang bang hoac moi hon ban cua Dell' }
        $n = $now[$x.Device.Id]
        $cls = 'ok'; if (($n -and $n.Missing) -or $r -notmatch '^(Da cai|Dang bang)') { $cls = 'bad' }
        $rows += "<tr><td>$(& $e $x.Device.Name)<br><small>$(& $e $x.Package.Name)</small></td><td class='$cls'>$(& $e $r)<br><small>$(& $e (Get-Why $r))</small></td><td>Truoc: $(& $e $x.Device.Version)<br>Sau: $(& $e $n.Version)<br>Dell: $(& $e $x.NewVersion)</td><td><a href='$(& $e $x.Package.Info)'>Trang Dell</a></td></tr>`n"
    }
    foreach ($a in $Apps) {
        $t = $Result[$a.Package.Id]; if (-not $t) { if ($a.Installed) { $t = 'Da co tren may' } elseif ($a.Block) { $t = 'Chua cai. Nen go Dell Optimizer' } else { $t = 'Chua cai' } }
        $cls = 'ok'; if ($t -notmatch '^(Da cai|Da co)') { $cls = 'bad' }
        $rows += "<tr><td>$(& $e $a.Package.Name)<br><small>Phan mem am thanh</small></td><td class='$cls'>$(& $e $t)<br><small>$(& $e (Get-Why $t))</small></td><td>Dell: $(& $e $a.Package.Version)</td><td><a href='$(& $e $a.Package.Info)'>Trang Dell</a></td></tr>`n"
    }
    $has = @{}; foreach ($x in $Plan) { $has[$x.Device.Id] = 1 }
    foreach ($d in @($After | Where-Object { $_.Missing -and -not $has.ContainsKey($_.Id) })) {
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td><td class='bad'>Con thieu driver (ma $($d.Code): $(& $e (Get-CodeWhy $d.Code)))<br><small>Chon goi trong bang chon, hoac tai tay theo nhom ben duoi</small></td><td></td><td><a href='#tai'>Xem link tai</a></td></tr>`n"
    }
    $biosLine = ''
    if ($Bios) { $biosLine = "<p><b>Co BIOS moi:</b> $(& $e $Bios.Have) &rarr; $(& $e $Bios.New). <a href='$(& $e $Bios.Info)'>Xem tren trang Dell</a>. Can cam sac va tam dung BitLocker truoc khi cap nhat.</p>" }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Bao cao driver Dell</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:1000px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Bao cao driver Dell</h1><p>May tinh Tuan Duong - $(Get-Date -Format 'dd/MM/yyyy HH:mm') - <a href='#waves'>Tat ca ban Waves</a> - <a href='#tai'>Link tai driver</a></p>
<p>May: $(& $e $Cs.Model)<br>Service Tag: $(& $e $Serial)<br>Windows build: $Build</p>$biosLine
<table><tr><th>Thiet bi</th><th>Ket qua</th><th>Phien ban</th><th>Chi tiet</th></tr>
$rows</table>
$Links</body></html>
"@
    [IO.File]::WriteAllText($Report, $html, [Text.Encoding]::UTF8)
}

# ================= CHAY =================
function Main {
    Write-Host ''
    Log '=== DRIVER CHINH HANG CHO MAY DELL - May tinh Tuan Duong ===' 'Cyan'
    $cs = Get-CimInstance Win32_ComputerSystem
    $serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)"
    if ("$($cs.Manufacturer)" -notmatch 'Dell|Alienware') {
        Log "Day khong phai may Dell ($($cs.Manufacturer) $($cs.Model)). Hay dung: irm https://tuanduongpc.com/i/driver | iex" 'Yellow'; return
    }
    if ($Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $sku = ("$($cs.SystemSKUNumber)".Trim() -replace '^0x', '').ToUpperInvariant()
    Log "May: $($cs.Model) | Service Tag $serial | Ma he thong $sku | Windows build $Build"
    if ($sku -notmatch '^[0-9A-F]{4}$') { Log 'Khong doc duoc ma he thong Dell. Hay dung: irm https://tuanduongpc.com/i/driver | iex' 'Yellow'; return }

    [void](New-Item -ItemType Directory -Path $Work -Force)
    try {
        Log 'Dang tai catalog cua Dell...'
        try { $catalog = Get-ModelCatalog $sku }
        catch { Log "Khong dung duoc catalog Dell: $($_.Exception.Message)" 'Red'; Log 'Kiem tra mang, hoac dung: irm https://tuanduongpc.com/i/driver | iex' 'Yellow'; return }
        if (-not $catalog) { Log 'Dell khong co catalog cho dong may nay (thuong la may qua cu). Hay dung: irm https://tuanduongpc.com/i/driver | iex' 'Yellow'; return }

        $packages = @(Get-DellPackage $catalog)
        $devices  = @(Get-Device)
        $plan     = @(Select-Package $devices $packages)
        $missing  = @($devices | Where-Object { $_.Missing })
        $need     = @($plan | Where-Object { $_.Need })
        $bios     = Get-NewBios $packages
        $extra    = @(); try { $extra = @(Get-ExtraPackage "$($cs.Model)") } catch { Log "Khong doc duoc danh sach bo sung: $($_.Exception.Message)" 'Yellow' }
        $apps     = @(Get-AudioApp $devices $packages)
        if (-not $apps.Count) {
            # Catalog khong co phan mem am thanh: lay ban Waves MaxxAudio ma trang Dell ghi cho dong may nay
            $win = 'Windows 10'; if ($Build -ge 22000) { $win = 'Windows 11' }
            $apps = @(Get-AudioApp $devices @($extra | Where-Object { $_.Name -match 'Waves|Maxx' -and ($_.Os -eq '' -or $_.Os -match $win) }))
        }
        if (@($apps | Where-Object { $_.Package.Name -match 'Waves|Maxx' }).Count -and (Test-Optimizer)) {
            foreach ($a in $apps) { if ($a.Package.Name -match 'Waves|Maxx') { $a.Block = $true } }
            Log 'May dang co Dell Optimizer. Van chon Waves, nhung nen go Dell Optimizer (Settings > Apps): Dell dan khong dung chung hai phan mem nay.' 'Yellow'
        }
        $newApps  = @($apps | Where-Object { -not $_.Installed })
        if (-not @($apps | Where-Object { $_.Package.Name -match 'Waves|Maxx' }).Count) { Log "Waves MaxxAudio: khong thay Dell co ban nao cho $($cs.Model). Bao cao cuoi cung co link moi ban Waves de tu chon." 'White' }
        # Driver am thanh cua may (khong tinh dock)
        $audio    = @($plan | Where-Object { $_.Package.Category -match 'Audio' })

        Log "Catalog co $(@($packages | Where-Object { $_.Type -eq 'DRVR' }).Count) goi driver cho dong may nay." 'White'
        Log "Thiet bi thieu hoac loi driver: $($missing.Count)" 'White'
        foreach ($d in $missing) { $t = 'catalog Dell khong ghi ma nay, xem goi NEN CAI trong bang chon'; $q = @($need | Where-Object { $_.Device.Id -eq $d.Id }); if ($q.Count) { $t = $q[0].Package.Name }; Log "  - $($d.Name) (ma $($d.Code)) -> $t" }
        $old = @($need | Where-Object { -not $_.Device.Missing })
        Log "Driver co ban moi hon: $($old.Count)" 'White'
        foreach ($x in $old) { Log "  - $($x.Device.Name): $($x.Device.Version) -> $($x.NewVersion)" }
        if ($bios) { Log "Co BIOS moi: $($bios.Have) -> $($bios.New) (khong tich san trong bang chon)" 'Yellow' }

        foreach ($x in $audio) { Log "Am thanh: $($x.Device.Name), dang dung $($x.Device.Version), ban Dell $($x.NewVersion)" 'White' }
        foreach ($a in $apps) { $t = 'chua cai'; if ($a.Installed) { $t = 'da co' }; Log "Phan mem am thanh: $($a.Package.Name) $($a.Package.Version) ($t)" 'White' }

        $mode = 3
        if ($Only -ne 'audio') { $script:Extra = '' }
        $list = @(); try { $list = @(Get-DellList $catalog $plan $apps $extra); Set-Advice $list $devices $plan $apps $bios; $list = @($list | Where-Object { $_.Group -ne $NhomKhac -or $_.Tick -or $_.Name -match 'ControlVault' }) } catch { Log "Khong lap duoc danh sach goi: $($_.Exception.Message)" 'Yellow' }
        $page = 'https://www.dell.com/support/home/'; if ($serial -match '^[A-Za-z0-9]{5,7}$') { $page = "https://www.dell.com/support/home/en-us/product-support/servicetag/$serial/drivers" }
        $box = $null
        if ($Only -ne 'audio' -and $list.Count) {
            Show-Check $list
            Log "Mo bang chon $($list.Count) goi Dell. Tich goi can cai roi bam Cai dat..." 'Cyan'
            $box = @(Show-Picker $list "Driver Dell - $($cs.Model) - $serial" $page)[-1]
        }
        if ($Only -eq 'audio') { $mode = 4 }
        elseif ($box) { if (@($box.Items).Count) { $mode = 5 } elseif ($box.Go) { $mode = 6 } }     # 6 = khong tich goi nao: chi bu tu Microsoft Catalog
        elseif ($need.Count -or $newApps.Count -or $audio.Count) {
            Write-Host ''
            Write-Host '  1 = Cai driver con thieu co trong catalog Dell + phan mem am thanh (tu chon sau 15 giay)'
            Write-Host '  2 = Nhu 1, them cap nhat driver cu'
            Write-Host '  3 = Chi xuat bao cao, khong cai'
            Write-Host '  4 = Chi am thanh: cai lai driver am thanh ban Dell + phan mem am thanh (MaxxAudio...)'
            & choice.exe /C 1234 /N /T 15 /D 1 /M '  Chon 1, 2, 3 hoac 4: '
            $mode = $LASTEXITCODE
            if ($mode -eq 3) { $script:Extra = '' } 
        }
        if ($mode -eq 2) { $pick = $need } elseif ($mode -eq 1) { $pick = @($need | Where-Object { $_.Device.Missing }) } elseif ($mode -eq 4) { $pick = $audio } elseif ($mode -eq 5) { $pick = @($box.Items | ForEach-Object { [pscustomobject]@{ Package = $_ } }) } else { $pick = @() }

        # Mot goi co the dung cho nhieu thiet bi. Thu tu cai: xem Get-Priority.
        $seen = @{}
        $addApps = @(); if ($mode -match '^[124]$') { $addApps = @($newApps | ForEach-Object { $_.Package }) }
        # Ung dung cai sau driver am thanh nhung truoc card mang, vi can mang de vao Microsoft Store
        $todo = @((@($pick | ForEach-Object { $_.Package }) + $addApps) | Where-Object { -not $seen.ContainsKey($_.Id) -and ($seen[$_.Id] = 1) } |
            Sort-Object @{ E = { Get-Priority $_ } }, Name)
        $result = @{}
        foreach ($p in @($todo | Where-Object { $_.Type -match '^(BIOS|FRMW)$' -or $_.Name -match 'ControlVault' })) {
            # Goi nap firmware (ke ca ControlVault): mat dien giua chung co the hong linh kien
            if ($p.Type -eq 'BIOS') { $why = Confirm-Bios $p } else { $why = ''; try { Add-Type -AssemblyName System.Windows.Forms; if ("$([Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)" -eq 'Offline') { $why = 'Chua cam sac, khong nap firmware' } } catch {} }
            if ($why) { Log "$($p.Name): $why" 'Yellow'; $result[$p.Id] = $why; $todo = @($todo | Where-Object { $_.Id -ne $p.Id }) }
        }
        if ($todo.Count) {
            $mb = [math]::Round((($todo | Measure-Object Size -Sum).Sum) / 1MB) + 200 * @($todo | Where-Object { -not $_.Size }).Count   # goi khong ro dung luong: tinh 200 MB
            $free = [math]::Round((Get-PSDrive ($env:SystemRoot.Substring(0, 1))).Free / 1MB)
            if ($free -lt $mb * 3 + 1000) { Log "O dia con $free MB, can khoang $($mb * 3 + 1000) MB. Hay don bot roi chay lai." 'Red'; return }
            Log "Dang tai $($todo.Count) goi, khoang $mb MB, tai xong goi nao cai goi do..." 'Cyan'
            $tai = Start-Save $todo
            try {
            Log 'Tao diem khoi phuc he thong...'
            try { Checkpoint-Computer -Description 'Truoc khi cai driver Dell' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Log '  Xong.' }
            catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow'; Log '  Giai thich: Thuong do System Protection dang tat. Khong anh huong viec cai driver.' 'Cyan' }
            Log 'Dang cai, man hinh co the nhay va mang co the ngat vai giay...' 'Cyan'
            # VGA Intel cai lau: cho chay ngam song song voi cac goi khac. VGA roi, mang, firmware, BIOS thi cho no xong
            $vga = @($todo | Where-Object { Test-VgaIntel $_ } | Select-Object -First 1); $ngam = $null; $lai = @()
            $cho = { param($q) (Get-Priority $q) -eq 0 -or (Get-Priority $q) -ge 5 -or $q.Type -match '^(BIOS|FRMW)$' }
            if ($vga.Count -and @($todo | Where-Object { $_.Id -ne $vga[0].Id -and -not (& $cho $_) }).Count) {
                $con = @($todo | Where-Object { $_.Id -ne $vga[0].Id })
                $todo = @($vga) + @($con | Where-Object { -not (& $cho $_) }) + @($con | Where-Object { & $cho $_ })
            } else { $vga = @() }
            $xongVga = {
                Log "  Cho $($ngam.P.Name) cai xong..." 'Cyan'
                $r = @(Complete-Package $ngam)[-1]
                if ($r -match '^(Cai khong thanh cong|Thieu phan mem)') { Log '     Cai lai rieng goi nay...' 'Cyan'; $r = @(Install-Package $ngam.P)[-1] }
                $result[$ngam.P.Id] = $r; $t = Get-Why $r; if ($t) { Log "        Giai thich: $t" 'Cyan' }
                Remove-Item -LiteralPath $ngam.P.File -Force -ErrorAction SilentlyContinue
                foreach ($q in $lai) {
                    Log '  Cai lai goi bi ban luc nay...' 'Cyan'
                    if ($q.Type -eq 'APAC' -and $q.Category -match 'Audio') { $r = @(Install-AudioApp $q)[-1] } else { $r = @(Install-Package $q)[-1] }
                    $result[$q.Id] = $r; $t = Get-Why $r; if ($t) { Log "        Giai thich: $t" 'Cyan' }
                    Remove-Item -LiteralPath $q.File -Force -ErrorAction SilentlyContinue
                }
            }
            foreach ($p in $todo) {
                if ($vga.Count -and $p.Id -eq $vga[0].Id) {
                    Wait-Save $tai $p.Id; $ngam = @(Start-Package $p)[-1]
                    if (-not $ngam.Loi) { Log '     Dang cai ngam, cai tiep goi khac...' 'Cyan'; continue }
                    $result[$p.Id] = $ngam.Loi; $ngam = $null; continue
                }
                if ($ngam -and (& $cho $p)) { . $xongVga; $ngam = $null; $lai = @() }
                # Driver mang lam ngat mang: cho tai xong het roi moi cai
                if ("$($p.Category) $($p.Name)" -match 'Network|Ethernet|Wireless|Wi-?Fi|WLAN|Bluetooth|WWAN|\bLTE\b|\b5G\b|Modem|Dock' -or $p.Type -match '^(BIOS|FRMW)$') { Wait-Save $tai } else { Wait-Save $tai $p.Id }
                if ($p.Type -eq 'APAC' -and $p.Category -match 'Audio') { $res = @(Install-AudioApp $p)[-1] } else { $res = @(Install-Package $p)[-1] }
                if ($mode -eq 5 -and $p.Type -eq 'DRVR' -and $res -match '\(ma 3\)$' -and "$($p.Category) $($p.Name)" -match 'Audio|Touchpad') {
                    # Nguoi dung da tich goi nay: Windows hay tu cai ban chung moi hon, can thay bang ban Dell
                    Log '     May dang co ban bang hoac moi hon. Ban da tich goi nay nen cai de ban Dell...' 'Cyan'
                    $res = @(Install-Package $p -Force)[-1]
                }
                if ($mode -eq 4 -and $p.Type -eq 'DRVR' -and $res -match '\(ma 3\)$') {
                    Write-Host '     Driver am thanh dang dung bang hoac moi hon ban Dell. MaxxAudio can dung ban Dell.'
                    Write-Host '     Cai de ban Dell? [C = Co, K = Khong, tu chon K sau 30 giay] ' -NoNewline
                    & choice.exe /C CK /N /T 30 /D K
                    if ($LASTEXITCODE -eq 1) { $res = @(Install-Package $p -Force)[-1] }
                }
                if ($ngam -and $res -match '^(Cai khong thanh cong|Thieu phan mem)') { Log '     Co the do VGA dang cai, lat nua cai lai.' 'Yellow'; $lai += $p; $result[$p.Id] = $res; continue }
                $result[$p.Id] = $res
                $t = Get-Why $res; if ($t) { Log "        Giai thich: $t" 'Cyan' }
                Remove-Item -LiteralPath $p.File -Force -ErrorAction SilentlyContinue
            }
            if ($ngam) { . $xongVga; $ngam = $null; $lai = @() }
            } finally { Stop-Save $tai }
            & pnputil.exe /scan-devices | Out-Null
            Start-Sleep -Seconds 5
        }
        if ($mode -eq 1 -or $mode -eq 2 -or $mode -eq 5) {
            # Thiet bi moi hien ra (thuong la chip am thanh Realtek sau khi cai driver Intel): cai dung goi Dell
            $had = @{}; foreach ($d in $devices) { $had[$d.Id] = 1 }
            $more = @(Select-Package @(Get-Device | Where-Object { -not $had.ContainsKey($_.Id) }) $packages | Where-Object { $_.Need -and -not $result.ContainsKey($_.Package.Id) })
            if ($more.Count -and (Wait-Dell)) {
                $seen = @{}; $lot = @($more | ForEach-Object { $_.Package } | Where-Object { -not $seen.ContainsKey($_.Id) -and ($seen[$_.Id] = 1) })
                Log 'Co thiet bi moi hien ra, cai them goi Dell...' 'Cyan'
                Save-Package $lot
                foreach ($p in $lot) { $result[$p.Id] = @(Install-Package $p)[-1]; Remove-Item -LiteralPath $p.File -Force -ErrorAction SilentlyContinue }
                foreach ($x in $more) { [void]$script:Found.Add($x) }
                & pnputil.exe /scan-devices | Out-Null
                Start-Sleep -Seconds 5
            }
            # Chip am thanh vua hien ra ma catalog khong ghi ma: dung goi audio trong bang chon (lay tu trang Dell)
            $chip = @(Get-Device | Where-Object { -not $had.ContainsKey($_.Id) -and ($_.Missing -or $_.Inbox) -and @(@($_.Ids) + @($_.Id) | Where-Object { $_ -match $MaCodec }).Count })
            $snd = @($list | Where-Object { $_.Group -eq 'Audio' -and $_.Type -eq 'DRVR' -and $_.Fit -and $_.Name -notmatch 'USB' -and $_.Note -ne 'Chi tai thu cong' } | Sort-Object Date -Descending)
            if ($chip.Count -and $snd.Count -and -not @($snd | Where-Object { $result.ContainsKey($_.Id) }).Count -and (Wait-Dell)) {
                Log "Chip am thanh vua hien ra ($($chip[0].Name)), cai driver audio Dell..." 'Cyan'
                Save-Package @($snd[0])
                $result[$snd[0].Id] = @(Install-Package $snd[0])[-1]
                $t = Get-Why $result[$snd[0].Id]; if ($t) { Log "        Giai thich: $t" 'Cyan' }
                Remove-Item -LiteralPath $snd[0].File -Force -ErrorAction SilentlyContinue
                & pnputil.exe /scan-devices | Out-Null
                Start-Sleep -Seconds 5
            }
        }
        foreach ($x in $need) { if (-not $result.ContainsKey($x.Package.Id)) { $result[$x.Package.Id] = 'Co ban moi, chua cai' } }

        $after = @(Get-Device)
        $done = @($script:Found | ForEach-Object { $_.Device.Id })
        $plan = @($plan | Where-Object { $done -notcontains $_.Device.Id }) + @($script:Found)
        $links = ''; try { $links = Get-LinkTable $list $result } catch { Log "Khong lap duoc danh sach link: $($_.Exception.Message)" 'Yellow' }
        try { $links = (Get-WavesTable "$($cs.Model)" $after) + $links } catch { Log "Khong lap duoc bang Waves: $($_.Exception.Message)" 'Yellow' }
        Write-Report $plan $result $after $bios $cs $serial $apps $links
        $left = @($after | Where-Object { $_.Missing })
        Write-Host ''
        if ($left.Count) { Log "Con $($left.Count) thiet bi thieu driver:" 'Yellow'; foreach ($d in $left) { Log "  - $($d.Name)  $($d.Id)" 'Yellow'; Log "      Ma loi $($d.Code): $(Get-CodeWhy $d.Code)" }; Log 'Quay lai menu de chon them goi, hoac tai theo link trong bao cao.' 'Cyan' }
        else { Log 'HOAN TAT: khong con thiet bi nao thieu driver.' 'Green' }
        $own = @($left | Where-Object { Test-DellOnly $_ })
        if ($own.Count) { Log 'Audio va touchpad chi lay driver Dell, khong lay tu Microsoft Catalog.' 'Yellow' }
        if ($left.Count -gt $own.Count -and $mode -match '^[1256]$') { $script:Extra = 'bosung'; Log "Con $($left.Count - $own.Count) thiet bi khac Dell chua co driver: chuyen sang Microsoft Update Catalog..." 'Cyan' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de dung driver moi.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
    } finally {
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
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

try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
if ($script:Extra) { $env:TD_MODE = $script:Extra; irm "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/driver.ps1" | iex }
else {
    $again = Wait-End
    if ($again) { Clear-Host; $again | Invoke-Expression } elseif ($Host.Name -eq 'ConsoleHost') { exit }
}
}
# HienLe-END
