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
    catch { Write-Host "Chua duoc cap quyen quan tri, da dung lai." -ForegroundColor Red }
    return
}

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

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
$script:Extra = ''
$AmThanhHang = 'Waves|MaxxAudio|Dolby|\bDTS\b|Nahimic|Bang ?& ?Olufsen|\bB&O\b|Harman|JBL|Sound ?Blaster|SmartAmp|Sonic Studio|Sonic Suite'
$MaAmThanh   = '^(HDAUDIO|INTELAUDIO)\\FUNC_01&VEN_(?!8086|10DE|1002|1AEC)|^(SNDW|SOUNDWIRE)\\'
function Test-OemAudio {
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)) {
        if ("$($x.DeviceClass)" -notmatch '^(MEDIA|SOFTWARECOMPONENT|AUDIOPROCESSINGOBJECT)$') { continue }
        if ("$($x.DeviceName) $($x.DriverProviderName) $($x.Manufacturer)" -match $AmThanhHang) { return $true }
    }
    return $false
}
$script:Done = New-Object System.Collections.ArrayList   # ket qua tung goi

function Log([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    try { Add-Content -LiteralPath $LogFile -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) -Encoding UTF8 } catch {}
}
function Add-Result([string]$Name, [string]$Version, [string]$Result) { [void]$script:Done.Add([pscustomobject]@{ Name = $Name; Version = $Version; Result = $Result }) }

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
    catch { Log "  Khong tao duoc, van tiep tuc: $($_.Exception.Message)" 'Yellow' }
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
    Add-Result $name '' "Da chay trinh cai dat (ma $($p.ExitCode))"
}

function Invoke-Manual([string]$Maker, [string]$Url, [string]$Search, $Devices) {
    $miss = @($Devices | Where-Object { $_.Missing })
    Write-Host ''
    Write-Host "  1 = Tu dong hoan toan: lay driver tu Microsoft Update Catalog (nen thu truoc)"
    Write-Host "  2 = Lay driver tu trang $($Maker): ban tai goi can dung, file tu cai"
    Write-Host '  3 = Thoat'
    $m = Read-Choice '123' '1'
    if ($m -eq 1) { return 'driver' }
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
    foreach ($r in $script:Done) { $c = 'bad'; if ($r.Result -match '^(Da cai|Driver da moi|Khong co goi nao can|Da chay)') { $c = 'ok' }; $rows += "<tr><td>$(& $e $r.Name)</td><td>$(& $e $r.Version)</td><td class='$c'>$(& $e $r.Result)</td></tr>`n" }
    $now = @{}; foreach ($d in $After) { $now[$d.Id] = $d }
    $dev = ''
    foreach ($d in $Before) {
        $n = $now[$d.Id]
        if (-not $d.Missing -and (-not $n -or $n.Version -eq $d.Version)) { continue }
        $c = 'ok'; $t = 'Da co driver'; if ($n -and $n.Missing) { $c = 'bad'; $t = "Con thieu (ma $($n.Code))" } elseif (-not $d.Missing) { $t = 'Da cap nhat' }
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
$dev</table></body></html>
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
    foreach ($d in $miss) { Log "  - $($d.Name) (ma $($d.Code))  $($d.Id)" }

    [void](New-Item -ItemType Directory -Path $Work -Force)
    $next = ''
    try {
        $ok = $false
        try {
            if ($maker -eq 'HP' -and $Only -ne 'audio') { $ok = @(Invoke-Hp)[-1] }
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
        if ($left.Count -and -not $Only -and $script:Extra -ne 'khong') { Log "Con $($left.Count) thiet bi, tu dong lay tiep tu Microsoft Update Catalog..." 'Cyan' } elseif ($left.Count) { Log "Con $($left.Count) thiet bi chua co driver. Chay tiep: $Catalog" 'Yellow' } else { Log 'HOAN TAT: khong con thiet bi nao thieu driver.' 'Green' }
        if ($script:NeedReboot) { Log 'Can KHOI DONG LAI may de dung driver moi.' 'Yellow' }
        Log "Bao cao: $Report"
        Start-Process $Report
    } finally {
        Remove-Module LSUClient -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($Only -eq 'audio') { return 'audioapp' }
    if ($script:Extra -eq 'khong') { return '' }
    return 'thieu'
}

$go = ''
try { $go = "$(@(Main)[-1])" } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red' }
if ($go -eq 'dell' -or $go -eq 'driver') { if ($Only -and $go -eq 'dell') { $env:TD_ONLY = $Only }; Invoke-RestMethod "$Raw/$go.ps1" | Invoke-Expression }
elseif ($go -eq 'thieu' -or $go -eq 'audioapp') { $env:TD_MODE = $go; Invoke-RestMethod "$Raw/driver.ps1" | Invoke-Expression }
else { [void](Read-Host 'Bam Enter de dong') }
}
# HienLe-END
