# Tat BitLocker / ma hoa thiet bi tren moi o dia, ke ca khi dang ma hoa do - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/bitlocker | iex   (hoac chon so 9 trong i/driver)
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri. Bam 'Yes' o hop thoai de tiep tuc..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/bitlocker.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai.' -ForegroundColor Red; Write-Host 'Giai thich: ban da bam No, hoac tai khoan khong co quyen. Bam chuot phai vao PowerShell, chon Run as administrator, roi dan lai lenh.' -ForegroundColor Cyan }
    return
}
if ("$env:TD_MENU" -ne 'tool') { $env:TD_MENU = 'bitlocker' }     # noi quay lai khi bam M

function Log([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }
function Why([string]$Text) { Write-Host "        Giai thich: $Text" -ForegroundColor Cyan }

$Dir   = Join-Path $env:ProgramFiles 'TuanDuongPC\BitLocker'      # chi admin ghi duoc, vi SYSTEM se chay file trong nay
$Tep   = Join-Path $Dir 'tat.ps1'
$Nk    = Join-Path $Dir 'nhatky.txt'
$Lich  = 'TuanDuong - Tat BitLocker'
$Mine  = 'HKLM:\SOFTWARE\TuanDuongPC\BitLocker'
$KhoaBL = 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker'

# ---------- Phan loi: dung chung cho cua so nay va tac vu chay ngam ----------
$Loi = @'
$Ns = 'root\cimv2\Security\MicrosoftVolumeEncryption'
function Get-O {
    # Cac o dia co chu cai. TT: 0 da tat, 1 ma hoa du, 2 dang ma hoa, 3 dang giai ma, 4 ma hoa bi dung, 5 giai ma bi dung, 9 dang khoa
    foreach ($v in @(Get-CimInstance -Namespace $Ns -ClassName Win32_EncryptableVolume -ErrorAction Stop)) {
        if (-not $v.DriveLetter) { continue }
        $k = Invoke-CimMethod -InputObject $v -MethodName GetLockStatus -ErrorAction SilentlyContinue
        $s = Invoke-CimMethod -InputObject $v -MethodName GetConversionStatus -Arguments @{ PrecisionFactor = [uint32]2 } -ErrorAction SilentlyContinue
        $tt = 9; $pt = 100.0; if ($s -and $s.ReturnValue -eq 0 -and $k.LockStatus -ne 1) { $tt = [int]$s.ConversionStatus; $pt = [double]$s.EncryptionPercentage / 100 }
        [pscustomobject]@{ O = "$($v.DriveLetter)"; TT = $tt; Pt = $pt; Loai = [int]$v.VolumeType; V = $v }
    }
}
function Goi($X, [string]$Ham, $Ts) {
    # Goi mot lenh BitLocker, tra ve ma loi dang so, 0 = duoc
    try {
        if ($Ts) { $r = Invoke-CimMethod -InputObject $X.V -MethodName $Ham -Arguments $Ts -ErrorAction Stop } else { $r = Invoke-CimMethod -InputObject $X.V -MethodName $Ham -ErrorAction Stop }
        return [long]$r.ReturnValue
    } catch { Ghi "$($X.O) lenh $Ham loi: $($_.Exception.Message)"; return -1 }
}
function Get-Nho([string]$O) {
    if (-not $script:Nho.ContainsKey($O)) { $script:Nho[$O] = @{ Day = $false; Cho = 0; Pt = -1.0; Dung = 0; Lan = 0; Lan5 = 0; P5 = 101.0; Tat = 0; Loi = '' } }
    return $script:Nho[$O]
}
function Tat-O($X, $N) {
    # Ra lenh giai ma. O Windows con giu khoa tu mo cua o khac thi doi o kia xong truoc, neu khong o kia bi khoa sau khi khoi dong lai
    $r = Goi $X 'Decrypt'
    if ($r -eq 2150694953) {
        $con = @(Get-O | Where-Object { $_.O -ne $X.O -and $_.O -in $script:Chon -and $_.TT -notin 0, 9 })
        if ($con.Count) { if (-not $N.Doi) { $N.Doi = $true; Ghi "$($X.O) doi o $($con[0].O) giai ma xong truoc, vi khoa tu mo cua o do nam tren $($X.O)" }; return $false }
        [void](Goi $X 'ClearAllAutoUnlockKeys'); $r = Goi $X 'Decrypt'
    }
    if ($r -ne 0) { if ($N.Loi -ne "$r") { $N.Loi = "$r"; Ghi ("$($X.O) Windows chua nhan lenh tat (ma 0x{0:X8}), se thu lai" -f $r) }; return $false }
    $N.Loi = ''; return $true
}
function Chay-Tiep($X) {
    # Cho ma hoa chay tiep. Thieu khoa bao ve thi dung khoa ho tam, vi dang nao cung sap tat
    $r = Goi $X 'ResumeConversion'
    if ($r -ne 0) { [void](Goi $X 'DisableKeyProtectors' @{ DisableCount = [uint32]0 }); $r = Goi $X 'ResumeConversion'; if ($r -ne 0) { $r = Goi $X 'Encrypt' @{ EncryptionMethod = [uint32]0 } } }
    if ($r -ne 0) { Ghi ("$($X.O) chua cho ma hoa chay tiep duoc (ma 0x{0:X8})" -f $r) }
}
function Buoc {
    # Mot nhip, goi lai moi 5 giay. Tra ve $true khi moi o da chon da tat xong
    $ds = @(Get-O | Where-Object { $_.O -in $script:Chon }); $xong = $true
    foreach ($x in $ds) {
        $n = Get-Nho $x.O
        if ($x.TT -eq 0) { if (-not $n.Het) { $n.Het = $true; Ghi "$($x.O) DA TAT XONG" }; continue }
        if ($x.TT -eq 9) { if (-not $n.Khoa) { $n.Khoa = $true; Ghi "$($x.O) dang bi khoa, bo qua" }; continue }
        $n.Het = $false; $xong = $false
        # Dem so nhip dung yen de biet co tien trien khong
        if ([math]::Abs($x.Pt - $n.Pt) -ge 0.01) { $n.Pt = $x.Pt; $n.Dung = 0 } else { $n.Dung++ }
        if ($n.Cho -gt 0) { $n.Cho--; if ($x.TT -ne 3) { if ($n.Cho -gt 0) { continue } } else { $n.Cho = 0 } }
        switch ($x.TT) {
            1 {
                if ($n.Tat -ge 6) { if ($n.Tat -eq 6) { $n.Tat++; Ghi "$($x.O) tat xong lai bi bat lai nhieu lan: co chinh sach hoac phan mem khac dang bat ma hoa" }; if ($n.Dung % 120 -ne 0) { break } }
                if (Tat-O $x $n) { $n.Tat++; $n.Cho = 6; Ghi "$($x.O) da ma hoa du 100%, ra lenh tat" }
            }
            { $_ -in 2, 4 } {
                if (-not $n.Day) {
                    # Thu tat thang truoc: duoc thi khoi phai cho ma hoa het o
                    if ($n.Lan -lt 2) { $n.Lan++; if (Tat-O $x $n) { $n.Cho = 6; Ghi "$($x.O) dang ma hoa do $([math]::Round($x.Pt, 1))%, thu tat thang (lan $($n.Lan))" } elseif ($n.Doi) { $n.Lan-- }; break }
                    $n.Day = $true; $n.Dung = 0; Ghi "$($x.O) tat thang bi dung giua chung. Chuyen cach: ma hoa tiep cho du 100% roi moi tat"
                }
                if ($x.TT -eq 4 -and ($n.Dung -lt 3 -or $n.Dung % 24 -eq 0)) { Chay-Tiep $x }
                if ($n.Dung -eq 240) { Ghi "$($x.O) dung yen 20 phut o $([math]::Round($x.Pt, 1))%. O dia co the bi loi: chay chkdsk $($x.O) /f, khoi dong lai, tac vu se tu lam tiep" }
            }
            3 {
                if ($n.Dung -gt 0 -and $n.Dung % 180 -eq 0) { Ghi "$($x.O) giai ma dung yen 15 phut, cho dung roi chay lai"; [void](Goi $x 'PauseConversion'); [void](Goi $x 'Decrypt') }
            }
            5 {
                if ($x.Pt -lt $n.P5 - 0.05) { $n.Lan5 = 0 }; $n.P5 = $x.Pt; $n.Lan5++      # co giam thi khong tinh la bi dung
                if ($n.Lan5 -eq 7 -and -not $n.Day) {
                    $n.Day = $true; Ghi "$($x.O) giai ma cu bi dung. Chuyen cach: ma hoa lai cho du 100% roi moi tat"
                    [void](Goi $x 'DisableKeyProtectors' @{ DisableCount = [uint32]0 }); if ((Goi $x 'Encrypt' @{ EncryptionMethod = [uint32]0 }) -eq 0) { $n.Cho = 6 }; break
                }
                if ($n.Lan5 -eq 8) { Ghi "$($x.O) giai ma van bi dung. Kiem tra o dia bang chkdsk $($x.O) /f roi khoi dong lai, tac vu se tu lam tiep" }
                if ($n.Lan5 -le 6 -or $n.Lan5 % 24 -eq 0) { if (Tat-O $x $n) { $n.Cho = 2 } }
            }
        }
    }
    return $xong
}
'@

# ---------- Tac vu chay ngam: tat cua so hay khoi dong lai van lam tiep ----------
$Ngam = @'
$ErrorActionPreference = 'Continue'
$script:Nho = @{}; $script:Chon = @(#CHON#)
$Nk = Join-Path $PSScriptRoot 'nhatky.txt'
function Ghi([string]$T) { try { Add-Content -LiteralPath $Nk -Value "$(Get-Date -Format 'HH:mm:ss')  $T" -Encoding ASCII } catch { } }
#LOI#
try { Add-Type -Namespace TuanDuong -Name Thuc -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'; Add-Type -AssemblyName System.Windows.Forms } catch { }
$dem = 0
while ($true) {
    # Cam sac thi giu may khong ngu, vi ngu la dung ma hoa / giai ma
    try { $f = [uint32]2147483648; if ("$([Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)" -ne 'Offline') { $f = [uint32]2147483649 }; [void][TuanDuong.Thuc]::SetThreadExecutionState($f) } catch { }
    $x = $false; try { $x = @(Buoc)[-1] } catch { if ($dem++ % 60 -eq 0) { Ghi "loi: $($_.Exception.Message)" } }
    if ($x -eq $true) { break }
    Start-Sleep -Seconds 5
}
Ghi 'HOAN TAT'
Unregister-ScheduledTask -TaskName '#LICH#' -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
'@

function Ghi([string]$T) { Log "     $T" }
$script:Nho = @{}; $script:Chon = @()
. ([scriptblock]::Create($Loi))

$TenTT = @{ 0 = 'da tat'; 1 = 'DANG BAT, ma hoa du 100%'; 2 = 'DANG MA HOA DO'; 3 = 'dang giai ma'; 4 = 'MA HOA BI DUNG GIUA CHUNG'; 5 = 'GIAI MA BI DUNG'; 9 = 'DANG BI KHOA' }
function Show-O($Ds) {
    foreach ($x in $Ds) {
        $t = "  $($x.O)  $($TenTT[$x.TT])"; if ($x.TT -in 2, 3, 4, 5) { $t += "  (con ma hoa $([math]::Round($x.Pt, 1))%)" }; if ($x.Loai -eq 2) { $t += '  [USB / o cam ngoai]' }
        $m = 'Yellow'; if ($x.TT -eq 0) { $m = 'Green' }; Log $t $m
    }
}
function Test-CongTy {
    # May do cong ty / truong hoc quan ly: ma hoa la quy dinh cua ho
    try { if ((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain) { return $true } } catch { }
    return (@(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\CloudDomainJoin\JoinInfo' -ErrorAction SilentlyContinue).Count -gt 0)
}
function Get-Gt([string]$K, [string]$N) { $x = Get-ItemProperty $K -ErrorAction SilentlyContinue; if ($x -and $null -ne $x.$N) { return "$($x.$N)" } else { return '' } }

function Set-Chan {
    # Khong cho Windows tu bat ma hoa lai
    foreach ($k in $KhoaBL, $Mine) { if (-not (Test-Path $k)) { [void](New-Item $k -Force) } }
    if (-not (Get-Gt $Mine 'DaChan')) {
        Set-ItemProperty $Mine -Name CuPrevent -Value "$(Get-Gt $KhoaBL 'PreventDeviceEncryption')"; Set-ItemProperty $Mine -Name CuLich -Value ''; Set-ItemProperty $Mine -Name DaChan -Value '1'
    }
    Set-ItemProperty $KhoaBL -Name PreventDeviceEncryption -Value 1 -Type DWord
    try {
        $t = Get-ScheduledTask -TaskPath '\Microsoft\Windows\BitLocker\' -TaskName 'BitLocker Encrypt All Drives' -ErrorAction Stop
        if ("$($t.State)" -ne 'Disabled') { [void]($t | Disable-ScheduledTask -ErrorAction Stop); Set-ItemProperty $Mine -Name CuLich -Value '1' }
    } catch { }
    Log '  Da chan Windows tu bat ma hoa lai.' 'Green'
}
function Undo-Chan {
    if (-not (Get-Gt $Mine 'DaChan')) { Log '  Tool chua chan gi tren may nay.' 'Yellow'; return }
    $c = Get-Gt $Mine 'CuPrevent'
    if ($c) { Set-ItemProperty $KhoaBL -Name PreventDeviceEncryption -Value ([int]$c) -Type DWord } else { Remove-ItemProperty $KhoaBL -Name PreventDeviceEncryption -ErrorAction SilentlyContinue }
    if (Get-Gt $Mine 'CuLich') { try { [void](Get-ScheduledTask -TaskPath '\Microsoft\Windows\BitLocker\' -TaskName 'BitLocker Encrypt All Drives' -ErrorAction Stop | Enable-ScheduledTask -ErrorAction Stop) } catch { Log "  $($_.Exception.Message)" 'Yellow' } }
    Remove-Item $Mine -Recurse -Force -ErrorAction SilentlyContinue
    Log '  Da tra lai nhu cu, Windows co the tu bat ma hoa. O nao da tat thi muon bat lai: Settings > Privacy & security > Device encryption.' 'Green'
}

function Unlock-O($X) {
    Log "  $($X.O) dang bi khoa, phai mo khoa truoc moi tat duoc." 'Yellow'
    Why 'khoa khoi phuc 48 so nam o https://aka.ms/myrecoverykey, dang nhap tai khoan Microsoft cua chu may. Khong co khoa thi khong cach nao mo duoc.'
    $k = "$(Read-Host '     Nhap khoa 48 so, hoac Enter de bo qua o nay')" -replace '\D', ''
    if (-not $k) { return $false }
    if ($k.Length -ne 48) { Log '     Khoa phai du 48 so, bo qua o nay.' 'Yellow'; return $false }
    $r = Goi $X 'UnlockWithNumericalPassword' @{ NumericalPassword = (@(0..7 | ForEach-Object { $k.Substring($_ * 6, 6) }) -join '-') }
    if ($r -eq 0) { Log '     Da mo khoa.' 'Green'; return $true }
    Log '     Khoa khong dung voi o nay, bo qua.' 'Yellow'; return $false
}
function Show-Khoa($Ds) {
    # Hien khoa khoi phuc phong khi mat dien giua chung. Chi hien, khong luu ra file
    $co = $false
    foreach ($x in $Ds) {
        try {
            foreach ($id in @((Invoke-CimMethod -InputObject $x.V -MethodName GetKeyProtectors -Arguments @{ KeyProtectorType = [uint32]3 } -ErrorAction Stop).VolumeKeyProtectorID)) {
                if (-not $id) { continue }
                $p = (Invoke-CimMethod -InputObject $x.V -MethodName GetKeyProtectorNumericalPassword -Arguments @{ VolumeKeyProtectorID = $id } -ErrorAction Stop).NumericalPassword
                if ($p) { if (-not $co) { Write-Host ''; Log '  KHOA KHOI PHUC - chup lai man hinh nay, can den neu mat dien giua chung:' 'Cyan'; $co = $true }; Log "  $($x.O)  $p" 'White' }
            }
        } catch { }
    }
}

function Start-Ngam {
    # Dat tac vu SYSTEM: chay ngay va chay lai moi lan mo may cho toi khi xong
    Stop-ScheduledTask -TaskName $Lich -ErrorAction SilentlyContinue
    [void](New-Item -ItemType Directory -Path $Dir -Force); Remove-Item -LiteralPath $Nk -Force -ErrorAction SilentlyContinue
    $c = ($script:Chon | ForEach-Object { "'$_'" }) -join ', '
    [IO.File]::WriteAllText($Tep, $Ngam.Replace('#CHON#', $c).Replace('#LICH#', $Lich).Replace('#LOI#', $Loi))
    $a = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Tep`""
    $s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
    $p = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    [void](Register-ScheduledTask -TaskName $Lich -Action $a -Trigger (New-ScheduledTaskTrigger -AtStartup) -Settings $s -Principal $p -Force -ErrorAction Stop)
    Start-ScheduledTask -TaskName $Lich -ErrorAction Stop
}
function Watch-O([bool]$Ngam) {
    # Theo doi tien do. Tra ve $true khi xong, $false khi nguoi dung bam Q
    $doc = 0; $cu = ''
    while ($true) {
        if ($Ngam) {
            $n = @(Get-Content -LiteralPath $Nk -ErrorAction SilentlyContinue)
            if ($n.Count -gt $doc) { Write-Host ("`r" + ' ' * 78 + "`r") -NoNewline; for (; $doc -lt $n.Count; $doc++) { Log "  $($n[$doc])" } }
        } else { try { if (@(Buoc)[-1] -eq $true) { return $true } } catch { Log "     $($_.Exception.Message)" 'Yellow' } }
        $ds = @(Get-O | Where-Object { $_.O -in $script:Chon })
        if (-not @($ds | Where-Object { $_.TT -notin 0, 9 }).Count) { Write-Host ''; return $true }
        $t = '  ' + (@($ds | Where-Object { $_.TT -notin 0, 9 } | ForEach-Object { "$($_.O) $(if ($_.TT -in 3, 5) { 'giai ma, con' } else { 'ma hoa' }) $('{0:0.0}' -f $_.Pt)%" }) -join '   |   ')
        if ($t -ne $cu) { Write-Host ("`r" + $t.PadRight(78)) -NoNewline; $cu = $t }
        for ($i = 0; $i -lt 5; $i++) { try { if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q') { Write-Host ''; return $false } } catch { }; Start-Sleep -Seconds 1 }
    }
}

function Main {
    Write-Host ''
    Write-Host '=== TAT BITLOCKER / MA HOA O DIA - May tinh Tuan Duong ===' -ForegroundColor Cyan
    if ([Environment]::OSVersion.Version.Build -lt 10240) { Log 'Chi ho tro Windows 10 va 11.' 'Red'; return }
    $ds = $null; try { $ds = @(Get-O) } catch { Log "Khong doc duoc BitLocker: $($_.Exception.Message)" 'Yellow'; Why 'Windows ban nay da go BitLocker, hoac dich vu bi tat. Khoi dong lai may roi thu lai.'; return }
    Write-Host ''; Show-O $ds; Write-Host ''
    if (Test-CongTy) { Log 'May nay do cong ty / truong hoc quan ly, tool khong tat.' 'Yellow'; Why 'ma hoa la quy dinh cua noi quan ly, tat di thuong cung bi bat lai. Nho nguoi quan tri tat, hoac go tai khoan cong ty khoi may truoc (neu may da thanh ly).'; return }

    # Lan truoc con dang chay ngam do
    $cu = Get-ScheduledTask -TaskName $Lich -ErrorAction SilentlyContinue
    if ($cu -and (Test-Path -LiteralPath $Tep)) {
        Log 'Lan truoc dang tat do, van con tac vu chay ngam.' 'Yellow'
        if ("$(Read-Host '  Enter = xem tien do, L = bo tac vu do va chon lai')".Trim().ToUpper() -ne 'L') {
            $script:Chon = @([regex]::Matches([regex]::Match([IO.File]::ReadAllText($Tep), 'script:Chon = @\(([^)]*)\)').Groups[1].Value, '[A-Z]:') | ForEach-Object { $_.Value })
            if ("$($cu.State)" -ne 'Running') { Start-ScheduledTask -TaskName $Lich -ErrorAction Stop }
            Log '  Bam Q = thoi theo doi (van chay ngam).'; Write-Host ''
            if (@(Watch-O $true)[-1] -eq $true) { Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan; Show-O @(Get-O) }
            return
        }
        Stop-ScheduledTask -TaskName $Lich -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $Lich -Confirm:$false -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $Tep -Force -ErrorAction SilentlyContinue; Write-Host ''
    }

    $bat = @($ds | Where-Object { $_.TT -ne 0 })
    if (-not $bat.Count) { Log 'Moi o deu da tat ma hoa.' 'Green' }
    else { Log 'Enter = tat TAT CA cac o dang bat     Go chu cai (vd C hoac C,D) = chi tat o do' }
    Log 'X = chi chan Windows tu bat ma hoa lai     B = bo chan     0 = thoat'
    $a = "$(Read-Host '  Chon')".Trim().ToUpper(); Write-Host ''
    if ($a -eq '0') { return }
    if ($a -eq 'B') { Undo-Chan; return }
    if ($a -eq 'X' -and -not @($ds | Where-Object { $_.O -eq 'X:' }).Count) { Set-Chan; return }
    if (-not $bat.Count) { return }
    if ($a) { $l = @([regex]::Matches($a, '[A-Z]') | ForEach-Object { "$($_.Value):" }); $bat = @($bat | Where-Object { $_.O -in $l }) }
    if (-not $bat.Count) { Log 'Khong co o nao dang bat ma hoa trong so ban chon.' 'Yellow'; return }

    $mo = @(foreach ($x in $bat) { if ($x.TT -ne 9 -or @(Unlock-O $x)[-1] -eq $true) { $x } })
    if (-not $mo.Count) { Log 'Khong con o nao tat duoc.' 'Yellow'; return }
    $script:Chon = @($mo | ForEach-Object { $_.O })
    Show-Khoa $mo
    Write-Host ''; Log "Sap tat ma hoa: $($script:Chon -join ', ')" 'White'
    Why 'tat roi thi ai cam o dia cung doc duoc du lieu ma khong can khoa. Du lieu khong bi mat, may van dung binh thuong trong luc chay.'
    $sot = @($ds | Where-Object { $_.TT -ne 0 -and $_.O -notin $script:Chon -and $_.Loai -ne 0 })
    if ($sot.Count -and @($mo | Where-Object { $_.Loai -eq 0 }).Count) { Log "  Luu y: $(@($sot | ForEach-Object { $_.O }) -join ', ') van ma hoa. Tat o Windows xong, lan sau mo cac o do co the phai nhap khoa." 'Yellow' }
    if ("$(Read-Host '  Go T roi Enter de tat, Enter = thoi')".Trim().ToUpper() -ne 'T') { Log 'Khong thay doi gi.'; return }
    Write-Host ''
    try { Set-Chan } catch { Log "  Khong chan duoc tu bat lai: $($_.Exception.Message)" 'Yellow' }
    try { Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop; if ("$([Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)" -eq 'Offline') { Log '  May dang chay pin, hay cam sac: het pin hoac may ngu thi viec giai ma bi dung.' 'Yellow' } } catch { }

    $ng = $true
    try { Start-Ngam; Log '  Dang chay ngam. Dong cua so nay hay khoi dong lai may deu duoc, may tu lam tiep cho toi khi xong.' 'Green'; Log '  Bam Q = thoi theo doi (van chay ngam).' }
    catch { $ng = $false; Log "  Khong dat duoc tac vu chay ngam: $($_.Exception.Message)" 'Yellow'; Log '  Se lam ngay trong cua so nay, DUNG TAT cua so cho toi khi xong.' 'Yellow' }
    $kh = @($mo | Where-Object { $_.TT -eq 9 } | ForEach-Object { $_.O })
    if ($kh.Count) { Log "  O $($kh -join ', ') vua mo bang khoa: DUNG khoi dong lai truoc khi o nay xong, neu khong phai nhap khoa va chon lai." 'Yellow' }
    Write-Host ''
    if (@(Watch-O $ng)[-1] -eq $true) {
        Write-Host ''; Write-Host 'KET QUA:' -ForegroundColor Cyan; Show-O @(Get-O)
    } else { Log '  Van dang chay ngam. Mo lai muc nay bat cu luc nao de xem tien do.' }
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
