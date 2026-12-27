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
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red }
    return
}

# ===== TUY CHINH =====
$SoLuong  = 3      # so goi tai cung luc (goi Dell kha nang, co goi gan 1 GB)
$PhutCho  = 30     # thoi gian cho toi da cho moi goi khi cai
# =====================

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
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

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    try { Add-Content -LiteralPath $LogFile -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) -Encoding UTF8 } catch {}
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
    foreach ($p in @($Packages | Where-Object { $_.Type -eq 'APAC' -and $_.Sha256 -match '^[0-9A-Fa-f]{64}$' -and $_.Path -match '\.exe$' } | Sort-Object Fit, Date -Descending)) {
        $kind = ''
        foreach ($k in 'Maxx', 'Waves', 'Dolby', 'Realtek', 'Cirrus', 'Nahimic') { if ($p.Name -match $k) { $kind = $k; break } }
        if ($kind -eq 'Waves') { $kind = 'Maxx' }
        if (-not $kind) { $kind = $p.Name }
        if ($seen.ContainsKey($kind)) { continue }
        $seen[$kind] = 1
        # May dung chip Cirrus Logic khong ho tro MaxxAudio
        if ($kind -eq 'Maxx' -and $ids -match 'VEN_1013|Cirrus' -and $ids -notmatch 'VEN_10EC|MAN_025D|Realtek') { continue }
        $have = @($store | Where-Object { $_ -match $kind }).Count -gt 0 -or (Get-Marked $p.Id)
        [pscustomobject]@{ Package = $p; Installed = $have }
    }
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
        Log "     winget khong cai duoc (ma $LASTEXITCODE), mo Microsoft Store." 'Yellow'
    }
    Start-Process explorer.exe -ArgumentList "ms-windows-store://pdp/?ProductId=$id"
    return 'Da mo Microsoft Store, bam Install / Cai dat de hoan tat'
}

# ---------- Tim driver trong ruot cac goi Dell ----------
# Catalog Dell ghi thieu ma phan cung cua nhieu goi (chipset, ME, the nho, van tay...),
# nen mo tung goi con lai cua dung dong may va doc file INF that ben trong.
function Get-Priority($P, [bool]$NoVga) {
    # Thu tu uu tien: VGA, chipset, audio, chuot va ban phim, mang, roi cac loai khac
    $c = "$($P.Category)"; $n = "$($P.Name)"
    if ($P.Type -eq 'APAC') { return 3 }      # phan mem am thanh, ngay sau driver audio
    if ($c -match 'Video|Graphics|Display' -or $n -match 'Graphics Driver') { if ($NoVga) { return 9 }; return 0 }   # goi VGA rat nang: khong thieu VGA thi de cuoi
    if ($c -match 'Chipset') { return 1 }
    if ($c -match 'Audio') { return 2 }
    if ($c -match 'Mouse|Keyboard|Input' -or $n -match 'Touchpad|Keyboard|Mouse') { return 4 }
    if ($c -match 'Network|Modem|Communications|Wireless' -or $n -match 'Wi-?Fi|Bluetooth|Ethernet|WLAN') { return 5 }
    return 6
}

function Expand-DellPackage($P) {
    $dir = Join-Path $Work ($P.Id + '_x')
    try {
        $x = Start-Process -FilePath $P.File -ArgumentList '/s', "/e=`"$dir`"" -PassThru -WindowStyle Hidden
        if (-not $x.WaitForExit(10 * 60000)) { try { $x.Kill() } catch {} }
    } catch { Log "     Khong mo duoc goi: $($_.Exception.Message)" 'Yellow' }
    return $dir
}

function Get-DirInf([string]$Dir) {
    $arch = 'NTamd64'; if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $arch = 'NTarm64' } elseif (-not [Environment]::Is64BitOperatingSystem) { $arch = 'NTx86' }
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -File -Filter *.inf -ErrorAction SilentlyContinue)) {
        try {
            $b = [IO.File]::ReadAllBytes($f.FullName); $t = [Text.Encoding]::ASCII.GetString($b)
            if ($t.IndexOf([char]0) -ge 0) { $t = [Text.Encoding]::Unicode.GetString($b) }
            if ($t -match $arch) { [pscustomobject]@{ Path = $f.FullName; Text = $t } }
        } catch {}
    }
}

function Test-InfText([string]$Text, $Ids) {
    foreach ($id in $Ids) {
        # Bo ma qua chung chung (chi co lop thiet bi)
        if ($id -match '^(PCI|USB|HDAUDIO|INTELAUDIO)\\' -and $id -notmatch 'DEV_|PID_') { continue }
        if ($id -notmatch '\\' -and $id -notmatch '^\*') { continue }
        if ($Text -match ('(?i)(?<![\w\\*])' + [regex]::Escape($id) + '(?![\w&])')) { return $true }
    }
    return $false
}

function Install-FromInside($P, $Result, [bool]$Last) {
    # Cai goi neu INF ben trong khop thiet bi con thieu. Tra ve $true neu da thu cai.
    $hit = @(Get-Device | Where-Object { $_.Missing } | Where-Object { $d = $_; @($P.InfText | Where-Object { Test-InfText $_ $d.Ids }).Count })
    # Mot so bo cai (vd. chipset Intel) giau INF trong file .exe nen khong doc duoc: cai thang vi goi nay danh rieng cho dong may,
    # goi tu kiem tra phan cung. Goi khong phai chipset chi thu sau cung, khi van con thiet bi thieu.
    $blind = ($P.InfText.Count -eq 0 -and -not $P.Blind -and ($P.Category -match 'Chipset' -or ($Last -and $P.Category -notmatch 'Storage|SATA|Serial ATA|RAID')))
    if ($hit.Count -eq 0 -and -not $blind) { return $false }
    foreach ($d in $hit) { Log "     Khop: $($d.Name)  $($d.Id)" }
    $before = @(Get-Device | Where-Object { $_.Missing })
    $res = @(Install-Package $P)[-1]
    & pnputil.exe /scan-devices | Out-Null
    Start-Sleep -Seconds 4
    $still = @(Get-Device | Where-Object { $_.Missing -and @($hit | ForEach-Object { $_.Id }) -contains $_.Id })
    if ($still.Count) {
        # Goi khong tu cai duoc: dua thang INF cua Dell vao Windows
        $dir = Expand-DellPackage $P
        foreach ($i in @(Get-DirInf $dir)) {
            if (-not @($still | Where-Object { Test-InfText $i.Text $_.Ids }).Count) { continue }
            Log "     Cai $(Split-Path -Leaf $i.Path)"
            $out = (& pnputil.exe /add-driver $i.Path /install | Out-String).Trim(); $rc = $LASTEXITCODE
            try { Add-Content -LiteralPath $LogFile -Value $out -Encoding UTF8 } catch {}
            if ($rc -eq 3010) { $script:NeedReboot = $true }
        }
        Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
        & pnputil.exe /scan-devices | Out-Null
        Start-Sleep -Seconds 4
    }
    $left = @(Get-Device | Where-Object { $_.Missing } | ForEach-Object { $_.Id })
    $fixed = @($before | Where-Object { $left -notcontains $_.Id })
    if ($fixed.Count) { $res = 'Da cai'; Log "     => Xong $($fixed.Count) thiet bi, con thieu $($left.Count)" 'Green' }
    $Result[$P.Id] = $res
    foreach ($d in $(if ($fixed.Count) { $fixed } else { $hit })) { [void]$script:Found.Add([pscustomobject]@{ Device = $d; Package = $P; NewVersion = $P.Version; Need = $true }) }
    $P.Blind = $true
    return $true
}

function Install-Remaining($Packages, $Result) {
    $seen = @{}
    $noVga = (@(Get-Device | Where-Object { $_.Missing -and ($_.Ids -join ' ') -match '&CC_03|PCI\\CC_03' }).Count -eq 0)
    $queue = @($Packages | Where-Object { $_.Type -eq 'DRVR' -and $_.Sha256 -match '^[0-9A-Fa-f]{64}$' -and $_.Path -match '\.exe$' -and "$($_.Category) $($_.Name)" -notmatch '\bDocks?\b|Docking|Monitor' } |
        Sort-Object Fit, Date -Descending | Where-Object { -not $seen.ContainsKey($_.Name) -and ($seen[$_.Name] = 1) } |
        Where-Object { "$($Result[$_.Id])" -notlike 'Da cai*' } |
        Sort-Object @{ E = { Get-Priority $_ $noVga } }, Size)
    foreach ($p in $queue) { $p | Add-Member -NotePropertyName InfText -NotePropertyValue @() -Force; $p | Add-Member -NotePropertyName Blind -NotePropertyValue $false -Force }
    $read = @()
    for ($n = 0; $n -lt $queue.Count; $n += 4) {
        $miss = @(Get-Device | Where-Object { $_.Missing })
        if ($miss.Count -eq 0) { break }
        $lot = @($queue[$n..([math]::Min($n + 3, $queue.Count - 1))])
        $mb = [math]::Round((($lot | Measure-Object Size -Sum).Sum) / 1MB)
        $free = [math]::Round((Get-PSDrive ($env:SystemRoot.Substring(0, 1))).Free / 1MB)
        if ($free -lt $mb * 4 + 1000) { Log "O dia con $free MB, khong du de mo tiep cac goi Dell." 'Red'; break }
        Log "Con $($miss.Count) thiet bi. Mo goi Dell $($n + 1)-$($n + $lot.Count)/$($queue.Count) ($mb MB) de tim driver..." 'Cyan'
        if (-not (Wait-Dell)) { Log 'Mat mang, dung lai.' 'Yellow'; break }
        Save-Package $lot
        foreach ($p in $lot) {
            if (Test-Package $p) { continue }
            $dir = Expand-DellPackage $p
            $p.InfText = @(Get-DirInf $dir | ForEach-Object { $_.Text })
            Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
            $read += $p
        }
        # Cai xong goi nay co the lam hien thiet bi moi (vd. chip am thanh), nen xet lai ca cac goi da mo
        for ($k = 0; $k -lt 3; $k++) {
            $any = $false
            foreach ($p in $read) { if (-not $Result.ContainsKey($p.Id) -and @(Install-FromInside $p $Result)[-1]) { $any = $true } }
            if (-not $any) { break }
        }
    }
    foreach ($p in $read) {
        if (@(Get-Device | Where-Object { $_.Missing }).Count -eq 0) { break }
        if (-not $Result.ContainsKey($p.Id)) { [void](Install-FromInside $p $Result $true) }
    }
    foreach ($p in $read) { Remove-Item -LiteralPath $p.File -Force -ErrorAction SilentlyContinue }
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
function Save-Package($Packages) {
    $pool = [runspacefactory]::CreateRunspacePool(1, $SoLuong); $pool.Open()
    try {
        $run = @(foreach ($p in $Packages) {
            $p | Add-Member -NotePropertyName File -NotePropertyValue (Join-Path $Work ($p.Id + '.exe')) -Force
            $ps = [powershell]::Create(); $ps.RunspacePool = $pool
            [void]$ps.AddScript({
                param($Url, $File, $Agent)
                for ($i = 0; $i -lt 3; $i++) {
                    try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Agent; $w.DownloadFile($Url, $File); return 'OK' } catch { $e = $_.Exception.Message; Start-Sleep -Seconds 3 }
                }
                return $e
            }.ToString()).AddArgument((Get-DellUrl $p.Path)).AddArgument($p.File).AddArgument($Agent)
            [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Package = $p }
        })
        $n = 0
        foreach ($x in $run) {
            $r = ''; try { $r = "$(@($x.PS.EndInvoke($x.Handle))[0])" } catch { $r = $_.Exception.Message }
            $x.PS.Dispose(); $n++
            if ($r -eq 'OK') { Log "  [$n/$($run.Count)] Da tai $($x.Package.Name)" } else { Log "  [$n/$($run.Count)] Tai loi $($x.Package.Name): $r" 'Yellow' }
        }
    } finally { $pool.Close() }
}

function Set-Marked([string]$Id) {
    try { if (-not (Test-Path $Mark)) { [void](New-Item -Path $Mark -Force) }; [void](New-ItemProperty -Path $Mark -Name $Id -Value (Get-Date -Format 'yyyy-MM-dd') -Force) } catch {}
}

function Test-Package($P) {
    # Tra ve ly do neu khong duoc cai, rong neu hop le
    if (-not (Test-Path -LiteralPath $P.File)) { return 'Khong tai duoc' }
    if (-not (Test-Sha256 $P.File $P.Sha256)) { Log '     Ma bam khong khop, bo qua.' 'Red'; return 'Ma bam khong khop, khong cai' }
    if (-not (Test-DellSigned $P.File)) { Log '     Khong co chu ky hop le cua Dell, bo qua.' 'Red'; return 'Chu ky khong hop le, khong cai' }
    return ''
}

function Install-Package($P, [switch]$Force) {
    if ($P.Type -ne 'APAC') { Log "  $($P.Name) $($P.Version)" 'White' }
    $bad = Test-Package $P
    if ($bad) { return $bad }
    $log = Join-Path $Work ($P.Id + '.log')
    $opt = @('/s', "/l=`"$log`""); if ($Force) { $opt += '/f' }
    $proc = Start-Process -FilePath $P.File -ArgumentList $opt -PassThru -WindowStyle Hidden
    $null = $proc.Handle     # can de doc duoc ma thoat
    if (-not $proc.WaitForExit($PhutCho * 60000)) { Log "     Qua $PhutCho phut chua xong, chuyen goi khac." 'Yellow'; $script:NeedReboot = $true; return 'Cai qua lau, chua ro ket qua' }
    $code = $proc.ExitCode
    if (Test-Path -LiteralPath $log) { try { Add-Content -LiteralPath $LogFile -Value (Get-Content -LiteralPath $log -Raw) -Encoding UTF8 } catch {} }
    if ($code -eq 0 -or $code -eq 2 -or $code -eq 6) {
        Set-Marked $P.Id
        if ($code -ne 0) { $script:NeedReboot = $true; Log '     => Da cai, can khoi dong lai' 'Green'; return 'Da cai, can khoi dong lai' }
        Log '     => Da cai' 'Green'; return 'Da cai'
    }
    $why = 'Cai khong thanh cong'
    if ($code -eq 3 -or $code -eq 5) { $why = 'Goi tu choi cai (khong hop may hoac da co ban bang / moi hon)' } elseif ($code -eq 4) { $why = 'Thieu phan mem can cai truoc' }
    Log "     => $why (ma $code)" 'Yellow'
    return "$why (ma $code)"
}

# ---------- Bao cao ----------
function Write-Report($Plan, $Result, $After, $Bios, $Cs, $Serial, $Apps) {
    $e = { param($x) [Net.WebUtility]::HtmlEncode("$x") }
    $rows = ''
    $now = @{}; foreach ($d in $After) { $now[$d.Id] = $d }
    foreach ($x in $Plan) {
        $r = $Result[$x.Package.Id]; if (-not $r) { $r = 'Dang bang hoac moi hon ban cua Dell' }
        $n = $now[$x.Device.Id]
        $cls = 'ok'; if (($n -and $n.Missing) -or $r -notmatch '^(Da cai|Dang bang)') { $cls = 'bad' }
        $rows += "<tr><td>$(& $e $x.Device.Name)<br><small>$(& $e $x.Package.Name)</small></td><td class='$cls'>$(& $e $r)</td><td>Truoc: $(& $e $x.Device.Version)<br>Sau: $(& $e $n.Version)<br>Dell: $(& $e $x.NewVersion)</td><td><a href='$(& $e $x.Package.Info)'>Trang Dell</a></td></tr>`n"
    }
    foreach ($a in $Apps) {
        $t = $Result[$a.Package.Id]; if (-not $t) { if ($a.Installed) { $t = 'Da co tren may' } else { $t = 'Chua cai' } }
        $cls = 'ok'; if ($t -notmatch '^(Da cai|Da co)') { $cls = 'bad' }
        $rows += "<tr><td>$(& $e $a.Package.Name)<br><small>Phan mem am thanh</small></td><td class='$cls'>$(& $e $t)</td><td>Dell: $(& $e $a.Package.Version)</td><td><a href='$(& $e $a.Package.Info)'>Trang Dell</a></td></tr>`n"
    }
    $has = @{}; foreach ($x in $Plan) { $has[$x.Device.Id] = 1 }
    foreach ($d in @($After | Where-Object { $_.Missing -and -not $has.ContainsKey($_.Id) })) {
        $rows += "<tr><td>$(& $e $d.Name)<br><small>$(& $e $d.Id)</small></td><td class='bad'>Con thieu, Dell khong co goi khop</td><td></td><td></td></tr>`n"
    }
    $biosLine = ''
    if ($Bios) { $biosLine = "<p><b>Co BIOS moi:</b> $(& $e $Bios.Have) &rarr; $(& $e $Bios.New). <a href='$(& $e $Bios.Info)'>Xem tren trang Dell</a>. Can cam sac va tam dung BitLocker truoc khi cap nhat.</p>" }
    $html = @"
<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Bao cao driver Dell</title><style>
body{font:16px/1.5 'Segoe UI',sans-serif;max-width:1000px;margin:32px auto;padding:0 16px;color:#222}
table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:10px;text-align:left;vertical-align:top}
small{color:#666;word-break:break-all}.ok{color:#13773a}.bad{color:#b3261e}</style></head><body>
<h1>Bao cao driver Dell</h1><p>May tinh Tuan Duong - $(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>
<p>May: $(& $e $Cs.Model)<br>Service Tag: $(& $e $Serial)<br>Windows build: $Build</p>$biosLine
<table><tr><th>Thiet bi</th><th>Ket qua</th><th>Phien ban</th><th>Chi tiet</th></tr>
$rows</table></body></html>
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
        $apps     = @(Get-AudioApp $devices $packages)
        $newApps  = @($apps | Where-Object { -not $_.Installed })
        # Driver am thanh cua may (khong tinh dock)
        $audio    = @($plan | Where-Object { $_.Package.Category -match 'Audio' })

        Log "Catalog co $(@($packages | Where-Object { $_.Type -eq 'DRVR' }).Count) goi driver cho dong may nay." 'White'
        Log "Thiet bi thieu hoac loi driver: $($missing.Count)" 'White'
        foreach ($d in $missing) { $t = 'chua ro goi, se mo cac goi Dell con lai de tim'; $q = @($need | Where-Object { $_.Device.Id -eq $d.Id }); if ($q.Count) { $t = $q[0].Package.Name }; Log "  - $($d.Name) (ma $($d.Code)) -> $t" }
        $old = @($need | Where-Object { -not $_.Device.Missing })
        Log "Driver co ban moi hon: $($old.Count)" 'White'
        foreach ($x in $old) { Log "  - $($x.Device.Name): $($x.Device.Version) -> $($x.NewVersion)" }
        if ($bios) { Log "Co BIOS moi: $($bios.Have) -> $($bios.New) (khong tu cap nhat, xem lien ket trong bao cao)" 'Yellow' }

        foreach ($x in $audio) { Log "Am thanh: $($x.Device.Name), dang dung $($x.Device.Version), ban Dell $($x.NewVersion)" 'White' }
        foreach ($a in $apps) { $t = 'chua cai'; if ($a.Installed) { $t = 'da co' }; Log "Phan mem am thanh: $($a.Package.Name) $($a.Package.Version) ($t)" 'White' }

        $mode = 3
        if ($Only -ne 'audio') { $script:Extra = '' }
        if ($Only -eq 'audio') { $mode = 4 }
        elseif ($missing.Count -or $need.Count -or $newApps.Count -or $audio.Count) {
            Write-Host ''
            Write-Host '  1 = Cai het driver con thieu tu Dell + phan mem am thanh (tu chon sau 15 giay)'
            Write-Host '  2 = Nhu 1, them cap nhat driver cu'
            Write-Host '  3 = Chi xuat bao cao, khong cai'
            Write-Host '  4 = Chi am thanh: cai lai driver am thanh ban Dell + phan mem am thanh (MaxxAudio...)'
            & choice.exe /C 1234 /N /T 15 /D 1 /M '  Chon 1, 2, 3 hoac 4: '
            $mode = $LASTEXITCODE
            if ($mode -eq 3) { $script:Extra = '' } 
        }
        if ($mode -eq 2) { $pick = $need } elseif ($mode -eq 1) { $pick = @($need | Where-Object { $_.Device.Missing }) } elseif ($mode -eq 4) { $pick = $audio } else { $pick = @() }

        # Mot goi co the dung cho nhieu thiet bi. Thu tu cai: xem Get-Priority.
        $seen = @{}
        $addApps = @(); if ($mode -ne 3) { $addApps = @($newApps | ForEach-Object { $_.Package }) }
        # Ung dung cai sau driver am thanh nhung truoc card mang, vi can mang de vao Microsoft Store
        $todo = @((@($pick | ForEach-Object { $_.Package }) + $addApps) | Where-Object { -not $seen.ContainsKey($_.Id) -and ($seen[$_.Id] = 1) } |
            Sort-Object @{ E = { Get-Priority $_ $false } }, Name)
        $result = @{}
        if ($todo.Count) {
            $mb = [math]::Round((($todo | Measure-Object Size -Sum).Sum) / 1MB)
            $free = [math]::Round((Get-PSDrive ($env:SystemRoot.Substring(0, 1))).Free / 1MB)
            if ($free -lt $mb * 3 + 1000) { Log "O dia con $free MB, can khoang $($mb * 3 + 1000) MB. Hay don bot roi chay lai." 'Red'; return }
            Log 'Tao diem khoi phuc he thong...'
            try { Checkpoint-Computer -Description 'Truoc khi cai driver Dell' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Log '  Xong.' }
            catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow' }
            Log "Dang tai $($todo.Count) goi, tong $mb MB..." 'Cyan'
            Save-Package $todo
            Log 'Dang cai, man hinh co the nhay va mang co the ngat vai giay...' 'Cyan'
            foreach ($p in $todo) {
                if ($p.Type -eq 'APAC') { $res = @(Install-AudioApp $p)[-1] } else { $res = @(Install-Package $p)[-1] }
                if ($mode -eq 4 -and $p.Type -eq 'DRVR' -and $res -like 'Goi tu choi*') {
                    Write-Host '     Driver am thanh dang dung bang hoac moi hon ban Dell. MaxxAudio can dung ban Dell.'
                    Write-Host '     Cai de ban Dell? [C = Co, K = Khong, tu chon K sau 30 giay] ' -NoNewline
                    & choice.exe /C CK /N /T 30 /D K
                    if ($LASTEXITCODE -eq 1) { $res = @(Install-Package $p -Force)[-1] }
                }
                $result[$p.Id] = $res
                Remove-Item -LiteralPath $p.File -Force -ErrorAction SilentlyContinue
            }
            & pnputil.exe /scan-devices | Out-Null
            Start-Sleep -Seconds 5
        }
        if ($mode -eq 1 -or $mode -eq 2) {
            if (-not $todo.Count -and $missing.Count) {
                Log 'Tao diem khoi phuc he thong...'
                try { Checkpoint-Computer -Description 'Truoc khi cai driver Dell' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop } catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow' }
            }
            Install-Remaining $packages $result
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
        }
        foreach ($x in $need) { if (-not $result.ContainsKey($x.Package.Id)) { $result[$x.Package.Id] = 'Co ban moi, chua cai' } }

        $after = @(Get-Device)
        $done = @($script:Found | ForEach-Object { $_.Device.Id })
        $plan = @($plan | Where-Object { $done -notcontains $_.Device.Id }) + @($script:Found)
        Write-Report $plan $result $after $bios $cs $serial $apps
        $left = @($after | Where-Object { $_.Missing })
        Write-Host ''
        if ($left.Count) { Log "Con $($left.Count) $(if ($mode -le 2) { 'thiet bi khong co driver trong cac goi Dell:' } else { 'thiet bi thieu driver (chon 1 de cai):' })" 'Yellow'; foreach ($d in $left) { Log "  - $($d.Name)  $($d.Id)" 'Yellow' }; if ($script:NeedReboot) { Log 'Khoi dong lai roi chay lai lenh nay, mot so thiet bi chi nhan driver sau khi khoi dong.' 'Yellow' } }
        else { Log 'HOAN TAT: khong con thiet bi nao thieu driver.' 'Green' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de dung driver moi.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
    } finally {
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
if ($script:Extra) { $env:TD_MODE = $script:Extra; irm "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/driver.ps1" | iex }
else { [void](Read-Host 'Bam Enter de dong') }
}
# HienLe-END
