# Tao goi driver Wi-Fi de trong USB, cai cho may moi chua co mang - May tinh Tuan Duong
#   irm https://tuanduongpc.com/i/goiwifi | iex
# Tai tu Microsoft Update Catalog, kiem ma bam, giai nen, bo trung. Trong goi co san CaiWifi.bat chay khong can mang.

& {
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
[Net.ServicePointManager]::DefaultConnectionLimit = 16
$Catalog = 'https://www.catalog.update.microsoft.com'
$TrangIntel = 'https://www.intel.com/content/www/us/en/download/18231/intel-proset-wireless-software-and-wi-fi-drivers-for-it-administrators.html'
$MayChu  = '(^|\.)(windowsupdate\.com|microsoft\.com)$'
$SoLuong = 6       # so ket noi cung luc
$ToiDa   = 4       # so goi tai toi da cho moi ma chip, moi ban Windows
$SoVong  = 10

# Chip Wi-Fi: hang, ten, ma phan cung. Mot = $true: mot goi moi nhat la du (goi Intel gom moi dong may)
function Get-Chip {
    $p = { param($h, $t, $v, $d, $m) [pscustomobject]@{ Hang = $h; Ten = $t; Ids = @($d -split ' ' | ForEach-Object { $v -f $_ }); Mot = [bool]$m } }
    $i = 'PCI\VEN_8086&DEV_{0}'; $r = 'PCI\VEN_10EC&DEV_{0}'; $u = 'USB\VID_0BDA&PID_{0}'; $m = 'PCI\VEN_14C3&DEV_{0}'; $q = 'PCI\VEN_17CB&DEV_{0}'
    & $p 'Intel'    'Wi-Fi 7 BE200, BE202'        $i '272B' 1
    & $p 'Intel'    'Wi-Fi 7 BE201, BE211'        $i 'A840 7740 4D40 E440 E340' 1
    & $p 'Intel'    'Wi-Fi 6E AX210'              $i '2725' 1
    & $p 'Intel'    'Wi-Fi 6E AX211'              $i '51F0 51F1 54F0 7A70 7AF0 7E40 7F70' 1
    & $p 'Intel'    'Wi-Fi 6 AX200, AX201'        $i '2723 A0F0 06F0 02F0 34F0 43F0 4DF0' 1
    & $p 'Intel'    'Wi-Fi 5 AC 9260, 9560'       $i '2526 9DF0 A370 31DC' 1
    & $p 'Realtek'  'Wi-Fi 7 RTL8922AE'           $r '8922'
    & $p 'Realtek'  'Wi-Fi 6E RTL8852CE'          $r 'C852'
    & $p 'Realtek'  'Wi-Fi 6 RTL8852BE'           $r 'B852 B85B'
    & $p 'Realtek'  'Wi-Fi 6 RTL8852BE-VT'        $r 'B520'
    & $p 'Realtek'  'Wi-Fi 6 RTL8852AE'           $r '8852 A85A'
    & $p 'Realtek'  'Wi-Fi 6 RTL8851BE'           $r 'B851'
    & $p 'Realtek'  'Wi-Fi 5 RTL8822CE'           $r 'C822'
    & $p 'Realtek'  'Wi-Fi 5 RTL8821CE'           $r 'C821'
    & $p 'MediaTek' 'Wi-Fi 7 MT7927, RZ738'       $m '7927 6639 0738'
    & $p 'MediaTek' 'Wi-Fi 7 MT7925, RZ717'       $m '7925 0717'
    & $p 'MediaTek' 'Wi-Fi 6E MT7922, RZ616'      $m '7922 0616'
    & $p 'MediaTek' 'Wi-Fi 6 MT7921, RZ608'       $m '7961 0608'
    & $p 'MediaTek' 'Wi-Fi 6 MT7902, MT7920'      $m '7902 7920'
    & $p 'Qualcomm' 'Wi-Fi 7 FastConnect 7800'    $q '1107'
    & $p 'Qualcomm' 'Wi-Fi 6E WCN6855, QCNFA765'  $q '1103'
    & $p 'Qualcomm' 'Wi-Fi 6 QCA6390'             $q '1101'
    & $p 'Realtek'  'USB Wi-Fi 6 RTL8832, 8852'   $u '8832 B832 B852 C832'
    & $p 'Realtek'  'USB Wi-Fi 6 RTL8831, 8851'   $u 'B831 B851'
    & $p 'Realtek'  'USB Wi-Fi 5 RTL8812BU, 8822' $u 'B812 B82C C812'
    & $p 'Realtek'  'USB Wi-Fi 5 RTL8811CU, 8821' $u 'C811 C820 C82B'
}

function Log([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color; [void]$script:Nk.Add((Get-Date -Format 'HH:mm:ss') + '  ' + $Text) }

function Invoke-Parallel($Jobs, [scriptblock]$Action) {
    if (@($Jobs).Count -eq 0) { return }
    $pool = [runspacefactory]::CreateRunspacePool(1, $SoLuong); $pool.Open()
    try {
        $run = @(foreach ($j in $Jobs) {
            $ps = [powershell]::Create(); $ps.RunspacePool = $pool
            [void]$ps.AddScript($Action.ToString()).AddArgument($j)
            [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Job = $j }
        })
        foreach ($x in $run) {
            $out = $null
            try { $out = @($x.PS.EndInvoke($x.Handle))[-1] } catch {}
            $x.PS.Dispose()
            [pscustomobject]@{ Job = $x.Job; Result = $out }
        }
    } finally { $pool.Close() }
}

function Get-MinBuild([string]$Products) {
    # Build Windows thap nhat ma goi nay nhan, tach rieng Windows 10 va 11
    $m10 = @{ '1607'=14393;'1703'=15063;'1709'=16299;'1803'=17134;'1809'=17763;'1903'=18362;'1909'=18363;'2004'=19041;'20H2'=19042;'21H1'=19043;'21H2'=19044;'22H2'=19045 }
    $m11 = @{ '21H2'=22000;'22H2'=22621;'23H2'=22631;'24H2'=26100;'25H2'=26200;'26H1'=28000;'26H2'=26300 }
    $k = @{ W10 = 0; W11 = 0 }
    foreach ($m in [regex]::Matches($Products, 'Windows (10|11)([^W]*)')) {
        $os = 'W' + $m.Groups[1].Value; $t = $m10; $b = 10240; if ($os -eq 'W11') { $t = $m11; $b = 22000 }
        $v = [regex]::Match($m.Groups[2].Value, 'version (\w+)').Groups[1].Value
        if ($v) { if ($t.ContainsKey($v)) { $b = $t[$v] } else { continue } } elseif ($m.Groups[2].Value -match 'Vibranium') { $b = 19041 }
        if (-not $k[$os] -or $b -lt $k[$os]) { $k[$os] = $b }
    }
    return $k
}

function ConvertFrom-Html([string]$Html, [string]$Os, [int]$Build) {
    $n = @{}
    $rows = foreach ($r in [regex]::Matches($Html, '(?s)<tr[^>]*id="([0-9a-f\-]{36})_R\d+".*?</tr>')) {
        $c = @([regex]::Matches($r.Value, '(?s)<td[^>]*>(.*?)</td>') | ForEach-Object { ([Net.WebUtility]::HtmlDecode(($_.Groups[1].Value -replace '<[^>]+>', ' ')) -replace '\s+', ' ').Trim() })
        if ($c.Count -lt 6 -or $c[3] -notmatch 'Network' -or $c[1] -match 'Extension|SoftwareComponent|Firmware') { continue }
        $min = (Get-MinBuild $c[2])[$Os]
        if (-not $min -or $min -gt $Build) { continue }
        $d = [datetime]::MinValue; [void][datetime]::TryParseExact($c[4], 'M/d/yyyy', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$d)
        [pscustomobject]@{ Guid = $r.Groups[1].Value; Version = $c[5]; Date = $d }
    }
    @($rows | Sort-Object Date -Descending | Where-Object { $n[$_.Version] = 1 + [int]$n[$_.Version]; $n[$_.Version] -le 4 })
}

function Get-InfId([string]$Dir) {
    # Ma phan cung (PCI/USB) ma cac INF Wi-Fi 64-bit trong thu muc nhan
    $h = @{}
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -Filter *.inf)) {
        $t = [IO.File]::ReadAllText($f.FullName); if ($t.IndexOf([char]0) -ge 0) { $t = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($f.FullName)) }
        if ($t -notmatch '(?im)^\s*Class\s*=\s*"?Net\b' -or $t -notmatch 'NTamd64') { continue }
        foreach ($m in [regex]::Matches(($t -replace '(?m);.*$', ''), '(?i)(PCI\\VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}|USB\\VID_[0-9A-F]{4}&PID_[0-9A-F]{4})[&A-Z0-9_]*')) { $h[$m.Value.ToUpperInvariant()] = $m.Groups[1].Value.ToUpperInvariant() }
    }
    return $h
}

function Get-InfBan([string]$Dir) {
    foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -Filter *.inf)) {
        $t = [IO.File]::ReadAllText($f.FullName); if ($t.IndexOf([char]0) -ge 0) { $t = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($f.FullName)) }
        $m = [regex]::Match($t, '(?im)^\s*DriverVer\s*=\s*[\d/-]+\s*,\s*([\d.]+)'); if ($m.Success) { return $m.Groups[1].Value }
    }
    return 'khong-ro'
}

function New-Goi([string]$Os, [int]$Build, [string]$Nhan, [string]$Ra) {
    # Lap bo driver cho mot ban Windows. Tra ve ma goc -> so dong may da nhan
    Log "$Nhan : dang tra cuu..." 'Cyan'
    $them = ' Windows 10'; if ($Os -eq 'W11') { $them = ' Windows 11 22H2' }
    $tra = {
        param($j)
        $ErrorActionPreference = 'Stop'
        # Catalog hay tra trang loi (8DDD0010) hoac trang rong du co ket qua: hoi lai cho chac
        $rong = 0
        for ($i = 0; $i -lt 6; $i++) {
            try {
                $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'; $w.Headers['Accept-Language'] = 'en-US'
                $h = $w.DownloadString($j.Url)
                if ($h -match '<tr[^>]*id="[0-9a-f\-]{36}_R\d+"') { return $h }
                if ($h -match 'catalogBody_noResultText') { $rong++; if ($rong -ge 2) { return 'KHONG' } }
            } catch { }
            Start-Sleep -Seconds (2 + 2 * $i)
        }
        return ''
    }
    $viec = @(foreach ($c in $Chip) { foreach ($id in $c.Ids) { [pscustomobject]@{ Id = $id.ToUpperInvariant(); Chip = $c; Url = "$Catalog/Search.aspx?q=" + [uri]::EscapeDataString($id + $them); Dong = @(); Vt = 0; Tai = 0; Kho = 0; Du = $false } } })
    $mat = 0
    foreach ($x in @(Invoke-Parallel $viec $tra)) { if ($x.Result) { $x.Job.Dong = @(ConvertFrom-Html "$($x.Result)" $Os $Build) } else { $mat++ } }
    if ($mat -eq $viec.Count) { throw 'Khong vao duoc Microsoft Update Catalog. Kiem tra mang roi chay lai.' }
    if ($Os -eq 'W11') {
        # Chip rat moi co the chi co driver cho 24H2 tro len
        $lai = @($viec | Where-Object { $_.Dong.Count -eq 0 }); foreach ($v in $lai) { $v.Url = "$Catalog/Search.aspx?q=" + [uri]::EscapeDataString($v.Id + ' Windows 11') }
        foreach ($x in @(Invoke-Parallel $lai $tra)) { if ($x.Result) { $x.Job.Dong = @(ConvertFrom-Html "$($x.Result)" $Os 26200) } else { $mat++ } }
    }
    if ($mat) { $script:Sot += $mat; Log "  Microsoft khong tra loi cho $mat ma chip." 'Yellow' }
    $intel = @($viec | Where-Object { $_.Chip.Hang -eq 'Intel' })
    if (-not $script:San.Count) {
        # Catalog chi dua 1000 ket qua nen tung ma co the thieu ban moi nhat: thu truoc 2 ban moi nhat cua moi ma Intel
        $g = @{}; $b = @{}; $moi = @($intel | ForEach-Object { $_.Dong } | Sort-Object Date -Descending | Where-Object { -not $b.ContainsKey($_.Version) -and ($b[$_.Version] = 1) } | Select-Object -First 2)
        foreach ($v in $intel) { $g = @{}; $v.Dong = @(@($moi) + @($v.Dong) | Where-Object { $_ -and -not $g.ContainsKey($_.Guid) -and ($g[$_.Guid] = 1) }) }
    }
    $phu = @{}; foreach ($k in @($script:San.Keys)) { $phu[$k] = $script:San[$k] }
    $xem = @{}; $dlg = @{}; $n = 0      # phu: ma day du da co; xem: link da xu ly -> danh sach ma
    $nap = {
        param($ma, $v)
        foreach ($k in @($ma.Keys)) { if ($ma[$k] -eq $v.Id -and -not $phu.ContainsKey($k)) { $k } }
    }
    for ($vong = 1; $vong -le $SoVong; $vong++) {
        foreach ($v in $viec) {
            # Da co ma chung (khong kem SUBSYS) thi nhan moi dong may
            if (-not $v.Du -and ($phu.ContainsKey($v.Id) -or ($v.Chip.Mot -and $phu.Values -contains $v.Id))) { $v.Du = $true }
        }
        $con = @($viec | Where-Object { -not $_.Du -and $_.Kho -lt 3 -and $_.Tai -lt $ToiDa -and $_.Vt -lt $_.Dong.Count })
        if ($con.Count -eq 0) { break }
        $hoi = @($con | ForEach-Object { $_.Dong[$_.Vt].Guid } | Select-Object -Unique | Where-Object { -not $dlg.ContainsKey($_) } | ForEach-Object { [pscustomobject]@{ Guid = $_; Url = "$Catalog/DownloadDialog.aspx" } })
        foreach ($x in @(Invoke-Parallel $hoi {
            param($j)
            $ErrorActionPreference = 'Stop'
            for ($i = 0; $i -lt 5; $i++) {
                try { $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'; $w.Headers['Content-Type'] = 'application/x-www-form-urlencoded'
                    $h = $w.UploadString($j.Url, 'updateIDs=' + [uri]::EscapeDataString('[{"size":0,"updateID":"' + $j.Guid + '","uidInfo":"' + $j.Guid + '"}]')); if ($h -match 'files\[\d+\]\.url') { return $h } } catch { }
                Start-Sleep -Seconds (2 + $i)
            }
            return ''
        })) { $dlg[$x.Job.Guid] = "$($x.Result)"; if (-not $x.Result) { $script:Sot++ } }
        $tai = @{}
        foreach ($v in $con) {
            $h = $dlg[$v.Dong[$v.Vt].Guid]; $m = [regex]::Match("$h", "files\[(\d+)\]\.url\s*=\s*'([^']+\.cab)'")
            $v | Add-Member -NotePropertyName Link -NotePropertyValue '' -Force
            if (-not $m.Success -or ([uri]$m.Groups[2].Value).Host -notmatch $MayChu) { continue }
            $v.Link = $m.Groups[2].Value; $i = $m.Groups[1].Value
            if (-not $xem.ContainsKey($v.Link) -and -not $tai.ContainsKey($v.Link)) {
                $a = 'SHA256'; $s = [regex]::Match($h, "files\[$i\]\.sha256\s*=\s*'([^']*)'").Groups[1].Value
                if (-not $s) { $a = 'SHA1'; $s = [regex]::Match($h, "files\[$i\]\.digest\s*=\s*'([^']*)'").Groups[1].Value }
                $n++; $tai[$v.Link] = [pscustomobject]@{ Url = $v.Link; Alg = $a; Sum = $s; Cab = (Join-Path $Work "$Os$n.cab"); Dir = (Join-Path $Work "$Os$n"); Ver = $v.Dong[$v.Vt].Version; Hang = $v.Chip.Hang; So = $n }
                $v.Tai++
            }
        }
        if ($tai.Count) { Log "  Dot $vong : tai $($tai.Count) goi..." }
        $xong = @(Invoke-Parallel @($tai.Values | Sort-Object So) {
            param($j)
            $ErrorActionPreference = 'Stop'
            for ($i = 0; $i -lt 3; $i++) {
                try { (New-Object Net.WebClient).DownloadFile($j.Url, $j.Cab); break } catch { if ($i -eq 2) { return 'MANG' }; Start-Sleep -Seconds 2 }
            }
            $s = [IO.File]::OpenRead($j.Cab); $h = [Security.Cryptography.HashAlgorithm]::Create($j.Alg)
            try { $have = [Convert]::ToBase64String($h.ComputeHash($s)) } finally { $s.Close() }
            if (-not $j.Sum -or $have -cne $j.Sum) { Remove-Item -LiteralPath $j.Cab -Force; return 'BAM' }
            [void](New-Item -ItemType Directory -Path $j.Dir -Force)
            & expand.exe '-F:*' $j.Cab $j.Dir | Out-Null
            Remove-Item -LiteralPath $j.Cab -Force
            return 'OK'
        })
        foreach ($x in $xong) {
            $xem[$x.Job.Url] = @{}
            if ("$($x.Result)" -eq 'OK') { $xem[$x.Job.Url] = Get-InfId $x.Job.Dir } elseif ("$($x.Result)" -eq 'BAM') { Log "  Bo $($x.Job.Hang) $($x.Job.Ver): ma bam khong khop." 'Yellow' } else { Log "  Khong tai duoc $($x.Job.Hang) $($x.Job.Ver)." 'Yellow' }
        }
        foreach ($v in $con) {
            $v.Vt++
            if (-not $v.Link -or ($v.Chip.Mot -and $phu.Values -contains $v.Id) -or $phu.ContainsKey($v.Id)) { continue }
            if (@(& $nap $xem[$v.Link] $v).Count -eq 0) { $v.Kho++; continue }      # 3 goi lien tiep khong co gi moi thi thoi
            $v.Kho = 0
            # Goi nay co dong may moi: luu duoc roi moi ghi nhan cac ma cua no
            $j = @($xong | Where-Object { $_.Job.Url -eq $v.Link })
            if ($j.Count -and (Test-Path -LiteralPath $j[0].Job.Dir)) {
                # Catalog co goi ghi phien ban "n/a": lay phien ban trong INF, bo ky tu khong dat ten thu muc duoc
                $ban = "$($j[0].Job.Ver)"; if ($ban -notmatch '^[\d.]+$') { $ban = Get-InfBan $j[0].Job.Dir }
                $ten = ("$($j[0].Job.Hang)_${ban}_$($j[0].Job.So)" -replace '[^A-Za-z0-9._-]', '-')
                try { [void](New-Item -ItemType Directory -Path $Ra -Force -ErrorAction Stop); Move-Item -LiteralPath $j[0].Job.Dir -Destination (Join-Path $Ra $ten) -ErrorAction Stop }
                catch { Log "  Khong luu duoc $ten : $($_.Exception.Message)" 'Yellow'; $xem[$v.Link] = @{}; continue }
                Log "  + $ten"
            }
            foreach ($k in @($xem[$v.Link].Keys)) { $phu[$k] = $xem[$v.Link][$k] }
        }
        foreach ($x in $xong) { Remove-Item -LiteralPath $x.Job.Dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
    $kq = @{}
    foreach ($c in $Chip) {
        $co = @($c.Ids | Where-Object { $phu.Values -contains $_.ToUpperInvariant() })
        $chung = @($co | Where-Object { $c.Mot -or $phu.ContainsKey($_.ToUpperInvariant()) })
        $kq[$c.Ten] = 'Khong co'; if ($co.Count) { $kq[$c.Ten] = 'Co' ; if ($chung.Count -eq 0) { $kq[$c.Ten] = "Co ($(@($phu.Keys | Where-Object { $c.Ids -contains $phu[$_] }).Count) dong may)" } }
    }
    return $kq
}

$CaiPs1 = @'
# Cai driver Wi-Fi tu thu muc nay, khong can mang - May tinh Tuan Duong
$Goc   = Split-Path -Parent $MyInvocation.MyCommand.Path
$Build = [Environment]::OSVersion.Version.Build
$thu   = @('Chung', 'Win10', 'Win11'); if ($Build -ge 22000) { $thu = @('Chung', 'Win11', 'Win10') }     # Chung: goi dung cho ca Windows 10 va 11
Write-Host ''
Write-Host '=== CAI DRIVER WI-FI - May tinh Tuan Duong ===' -ForegroundColor Cyan
if (-not [Environment]::Is64BitOperatingSystem) { Write-Host 'Goi nay chi danh cho Windows 64-bit.' -ForegroundColor Red; exit }

# Doc san ma phan cung trong tung INF
$inf = @(foreach ($t in $thu) {
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Goc $t) -Recurse -Filter *.inf -ErrorAction SilentlyContinue)) {
        $x = [IO.File]::ReadAllText($f.FullName); if ($x.IndexOf([char]0) -ge 0) { $x = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($f.FullName)) }
        $h = @{}; foreach ($m in [regex]::Matches($x, '(?i)(PCI\\VEN_|USB\\VID_)[&A-Z0-9_]+')) { $h[$m.Value.ToUpperInvariant()] = 1 }
        [pscustomobject]@{ File = $f; Thu = $t; Ma = $h }
    }
})
if ($inf.Count -eq 0) { Write-Host 'Khong thay driver canh file nay. Chep ca thu muc DriverWifi, khong chep rieng file.' -ForegroundColor Red; exit }

function Get-Wifi {
    # Thiet bi PCI/USB co ma nam trong goi
    foreach ($d in @(Get-CimInstance Win32_PnPEntity)) {
        $ma = @(@($d.HardwareID) + @($d.CompatibleID) | Where-Object { $_ -match '^(PCI|USB)\\' } | ForEach-Object { $_.ToUpperInvariant() })
        $hop = @(foreach ($i in $inf) { foreach ($k in $ma) { if ($i.Ma.ContainsKey($k)) { $i; break } } })
        if ($hop.Count) { [pscustomobject]@{ Ten = "$($d.Name)"; Id = $d.PNPDeviceID; Loi = [int]$d.ConfigManagerErrorCode; Inf = $hop } }
    }
}

$may = @(Get-Wifi)
if ($may.Count -eq 0) {
    Write-Host 'Khong thay card Wi-Fi nao co trong goi.' -ForegroundColor Yellow
    $la = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -eq 28 -and $_.PNPDeviceID -match '^(PCI|USB)\\' })
    if ($la.Count) { Write-Host 'Thiet bi dang thieu driver (chup lai de tra):'; foreach ($d in $la) { Write-Host "  $($d.Name)  $($d.PNPDeviceID)" } }
    Write-Host 'Giai thich: chip khong nam trong goi, card bi tat trong BIOS, hoac chua cam chat.' -ForegroundColor Cyan
    exit
}
$khoi = $false
foreach ($d in $may) {
    Write-Host ''
    Write-Host "  $($d.Ten)  $($d.Id)" -ForegroundColor White
    if ($d.Loi -eq 0) { Write-Host '     Da co driver, bo qua.' -ForegroundColor Green; continue }
    $ok = $false
    foreach ($t in $thu) {
        foreach ($i in @($d.Inf | Where-Object { $_.Thu -eq $t })) {
            Write-Host "     Cai $t\$($i.File.Directory.Name)"
            $ra = & pnputil.exe /add-driver $i.File.FullName /install | Out-String
            if ($LASTEXITCODE -in 3010, 1641) { $khoi = $true }
            if ($LASTEXITCODE -notin 0, 259, 3010, 1641) { Write-Host "     Windows tu choi goi nay (ma $LASTEXITCODE)." -ForegroundColor Yellow }
        }
        for ($n = 0; $n -lt 6 -and -not $ok; $n++) {
            Start-Sleep -Seconds 1
            $s = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -eq $d.Id })
            if ($s.Count -and [int]$s[0].ConfigManagerErrorCode -eq 0) { $ok = $true }
        }
        if ($ok -or $khoi) { break }
    }
    if ($ok) { Write-Host '     => DA NHAN DRIVER. Bam bieu tuong mang o goc phai de ket noi Wi-Fi.' -ForegroundColor Green }
    elseif ($khoi) { Write-Host '     => Da cai, can khoi dong lai may.' -ForegroundColor Yellow }
    else { Write-Host '     => Chua nhan. Khoi dong lai may roi chay lai; van loi thi tai driver tu trang ho tro cua hang.' -ForegroundColor Yellow }
}
Write-Host ''
Write-Host 'Co mang roi thi chay tiep: irm https://tuanduongpc.com/i/driver | iex' -ForegroundColor Cyan
'@

$CaiBat = @'
@echo off
title Cai driver Wi-Fi - May tinh Tuan Duong
fltmc >nul 2>&1
if not errorlevel 1 goto run
set "TD_BAT=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath $env:TD_BAT -Verb RunAs"
exit /b
:run
set "TD_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "TD_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%TD_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0CaiWifi.ps1"
echo.
pause
'@

function Get-IntelHang([string]$Ra) {
    # Goi Wi-Fi moi nhat tren trang Intel (moi hon Catalog). Tra ve ma phan cung cua goi, rong neu khong lay duoc
    Log 'Intel : lay goi moi nhat tu trang Intel...' 'Cyan'
    # Trang doi cau truc hoac chan: dung ban da biet
    $link = 'https://downloadmirror.intel.com/933046/WiFi-24.90.0-Driver64-Win10-Win11.zip'; $alg = 'SHA512'
    $sum = '692f884d56e77c7275d42085c93af41b62d426f2044e20612f1de762d969b7eb598cb20251306ec2018e0496b4ff59b4e0834302fa4158f8998d060f575b0dd0'
    try {
        $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'
        $h = $w.DownloadString($TrangIntel)
        $m = [regex]::Match($h, 'https://downloadmirror\.intel\.com/\d+/WiFi-[\d.]+-Driver64-Win10-Win11\.zip')
        if ($m.Success -and $m.Value -ne $link) {
            $link = $m.Value; $sum = ''
            $s = [regex]::Match(($h -replace '<[^>]+>', ' '), '(SHA256|SHA512)\s*:\s*([0-9A-Fa-f]{128}|[0-9A-Fa-f]{64})'); if ($s.Success) { $alg = $s.Groups[1].Value; $sum = $s.Groups[2].Value }
        } elseif (-not $m.Success) { Log '  Khong doc duoc trang Intel, dung ban 24.90.0.' 'Yellow' }
    } catch { Log '  Khong vao duoc trang Intel, thu ban 24.90.0.' 'Yellow' }
    $ban = [regex]::Match($link, 'WiFi-([\d.]+)-').Groups[1].Value
    $zip = Join-Path $Work 'intel.zip'; $dir = Join-Path $Work 'intel'
    try {
        for ($i = 0; $i -lt 3; $i++) { try { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0) WindowsPowerShell/5.1'; $w.DownloadFile($link, $zip); break } catch { if ($i -eq 2) { throw }; Start-Sleep -Seconds 3 } }
        if ($sum -and (Get-FileHash -LiteralPath $zip -Algorithm $alg).Hash -ne $sum) { throw 'ma bam khong khop voi trang Intel' }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dir)
        if (-not $sum) {
            $cat = @(Get-ChildItem -LiteralPath $dir -Recurse -Filter *.cat)
            if ($cat.Count -eq 0 -or @($cat | Where-Object { (Get-AuthenticodeSignature -LiteralPath $_.FullName).Status -ne 'Valid' }).Count) { throw 'chu ky so khong hop le' }
        }
        $ma = Get-InfId $dir
        if ($ma.Count -eq 0) { throw 'khong thay driver trong goi' }
        [void](New-Item -ItemType Directory -Path $Ra -Force); Move-Item -LiteralPath $dir -Destination (Join-Path $Ra "Intel_$ban") -ErrorAction Stop
        Log "  + Intel_$ban (Windows 10 va 11)"
        return $ma
    } catch { Log "  Khong lay duoc goi Intel: $($_.Exception.Message). Dung Microsoft Catalog." 'Yellow'; return @{} }
    finally { Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue }
}

function Confirm-Intel {
    Write-Host ''; Write-Host "  Intel co goi moi hon Microsoft, yeu cau dong y giay phep: $TrangIntel"
    return ("$(Read-Host '  C roi Enter = dong y, tai tu Intel      Enter = chi dung ban cua Microsoft')".Trim() -eq 'C')
}

function Select-Noi {
    # Chon noi luu: USB dang cam hoac Desktop
    $o = @(Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 2 -and $_.Size } | ForEach-Object { [pscustomobject]@{ Ten = "USB $($_.DeviceID) $($_.VolumeName) (trong $([math]::Round($_.FreeSpace / 1GB, 1)) GB)"; Duong = "$($_.DeviceID)\" } })
    $o += [pscustomobject]@{ Ten = 'Desktop may nay'; Duong = [Environment]::GetFolderPath('Desktop') }
    if ($o.Count -eq 1) { return $o[0].Duong }
    Write-Host ''; Write-Host '  Luu goi driver vao dau?' -ForegroundColor Cyan
    for ($i = 0; $i -lt $o.Count; $i++) { Write-Host "  $($i + 1) = $($o[$i].Ten)" }
    while ($true) {
        $a = "$(Read-Host '  Go so roi Enter (Enter = 1)')".Trim(); if (-not $a) { $a = '1' }
        if ($a -match '^\d$' -and [int]$a -ge 1 -and [int]$a -le $o.Count) { return $o[[int]$a - 1].Duong }
    }
}

function Main {
    Write-Host ''
    Log '=== TAO GOI DRIVER WI-FI CHO MAY CHUA CO MANG - May tinh Tuan Duong (ban 4) ===' 'Cyan'
    $noi = Select-Noi
    $dich = Join-Path $noi 'DriverWifi'
    $hang = Confirm-Intel
    [void](New-Item -ItemType Directory -Path $Work -Force)
    $ra = Join-Path $Work 'DriverWifi'; [void](New-Item -ItemType Directory -Path $ra -Force)
    try {
        if ($hang) { $script:San = @(Get-IntelHang (Join-Path $ra 'Chung'))[-1] }
        $k10 = New-Goi 'W10' 19045 'Windows 10' (Join-Path $ra 'Win10')
        $k11 = New-Goi 'W11' 22621 'Windows 11' (Join-Path $ra 'Win11')
        $goi = @(Get-ChildItem -Path (Join-Path $ra 'Win1*\*'), (Join-Path $ra 'Chung\*') -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer })
        if ($goi.Count -eq 0) { Log 'Khong tai duoc goi nao. Kiem tra mang roi chay lai.' 'Red'; return }
        $ds = @("Goi driver Wi-Fi - May tinh Tuan Duong - tao ngay $(Get-Date -Format 'dd/MM/yyyy')", 'Cach dung: cam USB vao may chua co mang, bam dup CaiWifi.bat', '', ('{0,-10}{1,-32}{2,-22}{3}' -f 'Hang', 'Chip', 'Windows 10', 'Windows 11'))
        $ds += @($Chip | ForEach-Object { '{0,-10}{1,-32}{2,-22}{3}' -f $_.Hang, $_.Ten, $k10[$_.Ten], $k11[$_.Ten] })
        $ds += @('', 'Cac goi:') + @($goi | ForEach-Object { '  ' + $_.Parent.Name + '\' + $_.Name })
        [IO.File]::WriteAllText((Join-Path $ra 'CaiWifi.ps1'), ($CaiPs1 -replace "`r?`n", "`r`n"))
        [IO.File]::WriteAllText((Join-Path $ra 'CaiWifi.bat'), ($CaiBat -replace "`r?`n", "`r`n") + "`r`n")
        [IO.File]::WriteAllLines((Join-Path $ra 'DanhSach.txt'), [string[]]$ds)
        $mb = [math]::Round((Get-ChildItem -LiteralPath $ra -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
        Log "Dang chep $mb MB vao $dich ..." 'Cyan'
        $moi = "$dich-moi"; if (Test-Path -LiteralPath $moi) { Remove-Item -LiteralPath $moi -Recurse -Force }
        try {
            Copy-Item -LiteralPath $ra -Destination $moi -Recurse -Force -ErrorAction Stop
            if (Test-Path -LiteralPath $dich) { foreach ($t in 'Chung', 'Win10', 'Win11', 'CaiWifi.ps1', 'CaiWifi.bat', 'DanhSach.txt', 'NhatKy.txt') { $q = Join-Path $dich $t; if (Test-Path -LiteralPath $q) { Remove-Item -LiteralPath $q -Recurse -Force -ErrorAction Stop } } }
            else { [void](New-Item -ItemType Directory -Path $dich -ErrorAction Stop) }
            Get-ChildItem -LiteralPath $moi | Move-Item -Destination $dich -ErrorAction Stop
            Remove-Item -LiteralPath $moi -Recurse -Force
        } catch { Log "Khong chep duoc: $($_.Exception.Message)" 'Red'; Log 'Giai thich: o dich day, USB bi khoa ghi, hoac file trong goi cu dang mo. Xu ly roi chay lai.' 'Cyan'; return }
        Write-Host ''; $ds | Select-Object -Skip 3 | ForEach-Object { Write-Host "  $_" }
        Write-Host ''; Log "XONG: $($goi.Count) goi, $mb MB, tai $dich" 'Green'
        if ($script:Sot) { Log "CHU Y: trang Microsoft khong tra loi $($script:Sot) lan, goi co the thieu. Cho vai phut roi chay lai." 'Yellow' }
        Log 'May chua co mang: cam USB, mo thu muc DriverWifi, bam dup CaiWifi.bat.' 'Cyan'
        try { [IO.File]::WriteAllLines((Join-Path $dich 'NhatKy.txt'), [string[]]$script:Nk) } catch {}
        try { Start-Process explorer.exe -ArgumentList "`"$dich`"" } catch {}
    } finally { Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue }
}

$script:Sot = 0; $script:San = @{}; $script:Nk = New-Object Collections.ArrayList
$Work = Join-Path ([IO.Path]::GetTempPath()) ('gw_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$Chip = @(Get-Chip)
if (-not $env:GW_TEST) {
    try { Main } catch { Log "LOI: $($_.Exception.Message)" 'Red' }
    Write-Host ''; [void](Read-Host '  Bam Enter de dong')
    if ($env:TD_CHILD -and $Host.Name -eq 'ConsoleHost') { exit }
}
}
# HienLe-END
