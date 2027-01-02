# Kiem tra suc khoe may tinh, xuat bao cao HTML - May tinh Tuan Duong
# Cach dung: irm https://tuanduongpc.com/i/test | iex   (hoac chon so 10 trong i/driver)
# Chi doc: cau hinh, SMART/NVMe, pin, VGA, nhat ky loi, file dump. Khong sua gi tren may, khong gui du lieu di dau.
& {
$ErrorActionPreference = 'Stop'
$RawUrl = 'https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Can quyen quan tri de doc SMART va file dump. Bam 'Yes' o hop thoai..." -ForegroundColor Yellow
    $cmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; irm '$RawUrl/test.ps1' | iex"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"$cmd`"" }
    catch { Write-Host 'Chua duoc cap quyen quan tri, da dung lai. Mo PowerShell bang Run as administrator roi dan lai lenh.' -ForegroundColor Red }
    return
}

$SoNgay = 30
$Code = @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace TuanDuong {
  public static class May {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFile(string n, uint a, uint s, IntPtr p, uint c, uint f, IntPtr t);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle h, uint c, byte[] i, int il, byte[] o, int ol, out int r, IntPtr v);
    static SafeFileHandle Mo(int n) { return CreateFile("\\\\.\\PhysicalDrive" + n, 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); }
    static void D4(byte[] b, int o, uint v) { BitConverter.GetBytes(v).CopyTo(b, o); }
    // Nhat ky suc khoe NVMe (log page 02h), chi doc
    public static byte[] Nvme(int n) {
      using (SafeFileHandle h = Mo(n)) {
        if (h.IsInvalid) return null;
        foreach (uint id in new uint[] { 50, 49 }) foreach (uint sub in new uint[] { 0, 0xFFFFFFFF }) {
          byte[] b = new byte[560]; D4(b, 0, id); D4(b, 8, 3); D4(b, 12, 2); D4(b, 16, 2); D4(b, 20, sub); D4(b, 24, 40); D4(b, 28, 512);
          byte[] o = new byte[560]; int r;
          if (!DeviceIoControl(h, 0x2D1400, b, b.Length, o, o.Length, out r, IntPtr.Zero) || r < 560) continue;
          byte[] d = new byte[512]; Array.Copy(o, 48, d, 0, 512);
          foreach (byte x in d) if (x != 0) return d;
        }
        return null;
      }
    }
    // SMART cua o SATA, f = 0xD0 gia tri, 0xD1 nguong, chi doc. Thu 4 duong vi moi driver o dia cho phep mot kieu
    public static byte[] Smart(int n, int f) {
      using (SafeFileHandle h = Mo(n)) {
        if (h.IsInvalid) return null;
        int r; byte[] d;
        byte[] b = new byte[33]; D4(b, 0, 512); b[4] = (byte)f; b[5] = 1; b[6] = 1; b[7] = 0x4F; b[8] = 0xC2; b[9] = 0xA0; b[10] = 0xB0; b[12] = (byte)n;
        byte[] o = new byte[528];
        if (DeviceIoControl(h, 0x7C088, b, b.Length, o, o.Length, out r, IntPtr.Zero) && o[4] == 0) { d = Lay(o, 16); if (d != null) return d; }
        byte[] a = Ata(f, IntPtr.Size == 8);
        if (DeviceIoControl(h, 0x4D02C, a, a.Length, a, a.Length, out r, IntPtr.Zero)) { d = Lay(a, a.Length - 512); if (d != null) return d; }
        foreach (bool dai in new bool[] { true, false }) {
          byte[] s = Sat(f, dai, IntPtr.Size == 8);
          if (DeviceIoControl(h, 0x4D004, s, s.Length, s, s.Length, out r, IntPtr.Zero)) { d = Lay(s, s.Length - 512); if (d != null) return d; }
        }
        return null;
      }
    }
    static byte[] Lay(byte[] o, int tu) {
      byte[] d = new byte[512]; Array.Copy(o, tu, d, 0, 512); int t = 0; foreach (byte x in d) t += x;
      return (t & 255) == 0 && t > 0 ? d : null;     // tong kiem tra cua bang SMART
    }
    // ATA_PASS_THROUGH_EX + 512 byte du lieu
    public static byte[] Ata(int f, bool x64) {
      int c = x64 ? 48 : 40, t = x64 ? 40 : 32; byte[] b = new byte[c + 512];
      b[0] = (byte)c; b[2] = 3; D4(b, 8, 512); D4(b, 12, 5); D4(b, x64 ? 24 : 20, (uint)c);
      b[t] = (byte)f; b[t + 1] = 1; b[t + 2] = 1; b[t + 3] = 0x4F; b[t + 4] = 0xC2; b[t + 5] = 0xA0; b[t + 6] = 0xB0; return b;
    }
    // SCSI_PASS_THROUGH + 32 byte sense + 512 byte du lieu, boc lenh ATA (SAT)
    public static byte[] Sat(int f, bool dai, bool x64) {
      int c = x64 ? 56 : 44, k = x64 ? 36 : 28; byte[] b = new byte[c + 32 + 512];
      b[0] = (byte)c; b[6] = (byte)(dai ? 16 : 12); b[7] = 32; b[8] = 1; D4(b, 12, 512); D4(b, 16, 5); D4(b, x64 ? 24 : 20, (uint)(c + 32)); D4(b, x64 ? 32 : 24, (uint)c);
      byte[] m = dai ? new byte[] { 0x85, 8, 0x0E, 0, (byte)f, 0, 1, 0, 1, 0, 0x4F, 0, 0xC2, 0xA0, 0xB0, 0 } : new byte[] { 0xA1, 8, 0x0E, (byte)f, 1, 1, 0x4F, 0xC2, 0xA0, 0xB0, 0, 0 };
      m.CopyTo(b, k); return b;
    }
    // Doc dau file dump: ma|p1|p2|p3|p4|build|driver
    public static string Dump(string path) {
      byte[] b;
      using (FileStream s = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite)) {
        b = new byte[(int)Math.Min(s.Length, s.Length > 33554432 ? 8192 : 33554432)]; int n = 0, k;
        while (n < b.Length && (k = s.Read(b, n, b.Length - n)) > 0) n += k;
      }
      if (b.Length < 4096 || BitConverter.ToUInt32(b, 0) != 0x45474150) return "";
      bool d64 = BitConverter.ToUInt32(b, 4) == 0x34365544; if (!d64 && BitConverter.ToUInt32(b, 4) != 0x504D5544) return "";
      uint ma = BitConverter.ToUInt32(b, d64 ? 0x38 : 0x28); ulong[] p = new ulong[4];
      for (int i = 0; i < 4; i++) p[i] = d64 ? BitConverter.ToUInt64(b, 0x40 + 8 * i) : BitConverter.ToUInt32(b, 0x2C + 4 * i);
      int c = -1; uint g = ma & 0x0FFFFFFF;
      if (g == 0xA || g == 0xD1) c = 3; else if (g == 0x1E || g == 0x7E || g == 0x8E || g == 0x3B || g == 0x116 || g == 0x117 || g == 0x141) c = 1; else if (g == 0x50) c = 2;
      string dr = ""; if (d64 && c >= 0) { try { dr = Driver(b, p[c]); } catch { } }
      return string.Format("{0:X}|{1:X}|{2:X}|{3:X}|{4:X}|{5}|{6}", ma, p[0], p[1], p[2], p[3], BitConverter.ToUInt32(b, 12), dr);
    }
    // Tim driver chua dia chi loi trong danh sach driver cua minidump. Chi tra loi khi ca danh sach doc hop le
    static string Driver(byte[] b, ulong dc) {
      if (b.Length < 0x2080 || dc >> 48 != 0xFFFF) return "";
      long ds = BitConverter.ToUInt32(b, 0x2030), sl = BitConverter.ToUInt32(b, 0x2034);
      if (sl < 20 || sl > 2000 || ds < 0x2000 || ds >= b.Length) return "";
      for (int st = 0x60; st <= 0x160; st += 8) {
        if (ds + sl * st > b.Length) break;
        string kq = ""; bool ok = true;
        for (int i = 0; i < sl && ok; i++) {
          int e = (int)ds + i * st; long no = BitConverter.ToUInt32(b, e); ulong ba = BitConverter.ToUInt64(b, e + 0x38); uint sz = BitConverter.ToUInt32(b, e + 0x48);
          if (no < 0x2000 || no + 4 > b.Length || (ba & 0xFFF) != 0 || ba >> 48 != 0xFFFF || sz < 0x1000 || sz > 0x20000000) { ok = false; break; }
          long l = BitConverter.ToUInt32(b, (int)no); if (l < 3 || l > 260 || no + 4 + l * 2 > b.Length) { ok = false; break; }
          if (dc >= ba && dc < ba + sz) kq = System.Text.Encoding.Unicode.GetString(b, (int)no + 4, (int)l * 2).Trim('\0').Replace('|', ' ');
        }
        if (ok) return kq;
      }
      return "";
    }
  }
}
'@

function Log([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }
function MaH($s) { return ([Net.WebUtility]::HtmlEncode("$s") -replace '&amp;#(\d+);', '&#$1;') }     # giu nguyen chu co dau da ma hoa san
function Num([byte[]]$b, [int]$o, [int]$n) { $v = [double]0; for ($i = $n - 1; $i -ge 0; $i--) { $v = $v * 256 + $b[$o + $i] }; return $v }
function Gb($b) { $g = [double]$b / 1e9; if ($g -ge 1000) { return ('{0:0.#} TB' -f ($g / 1000)) } else { return ('{0:0} GB' -f $g) } }
# Muc: 0 tot, 1 chu y, 2 nguy hiem, -1 chua du du lieu
function Len($X, [int]$Muc, [string]$Ly) { if ($Muc -gt $X.Muc) { $X.Muc = $Muc }; if ($Ly) { $X.Ly += $Ly } }

function ConvertFrom-Nvme([byte[]]$b) {
    # Theo bang NVMe SMART / Health Information (log 02h)
    return [pscustomobject]@{ Canh = [int]$b[0]; Nhiet = [int](Num $b 1 2) - 273; DuTru = [int]$b[3]; Nguong = [int]$b[4]; Dung = [int]$b[5]
        Ghi = (Num $b 48 16) * 512000; BatTat = Num $b 112 16; Gio = Num $b 128 16; MatDien = Num $b 144 16; LoiDL = Num $b 160 16 }
}
function ConvertFrom-Smart([byte[]]$d, [byte[]]$t) {
    # Tra ve bang ma thuoc tinh -> gia tri; kem cac thuoc tinh da xuong duoi nguong cua hang
    $a = @{}; $ng = @{}
    if ($t) { for ($i = 2; $i -lt 362; $i += 12) { if ($t[$i]) { $ng[[int]$t[$i]] = [int]$t[$i + 1] } } }
    for ($i = 2; $i -lt 362; $i += 12) {
        $id = [int]$d[$i]; if (-not $id) { continue }
        $v = [int]$d[$i + 3]; $n = [int]$ng[$id]
        $a[$id] = [pscustomobject]@{ V = $v; Raw = (Num $d ($i + 5) 6); R4 = (Num $d ($i + 5) 4); B0 = [int]$d[$i + 5]; Vt = $i + 5; Hong = ($n -gt 0 -and $v -gt 0 -and $v -le $n) }
    }
    return $a
}

function Get-ODia {
    $pd = @{}; try { foreach ($p in @(Get-PhysicalDisk)) { $pd["$($p.DeviceId)"] = $p } } catch {}
    foreach ($w in @(Get-CimInstance Win32_DiskDrive | Sort-Object Index)) {
        $p = $pd["$($w.Index)"]
        if ("$($w.InterfaceType)" -eq 'USB' -or "$($p.BusType)" -eq 'USB' -or -not $w.Size) { continue }
        $x = [pscustomobject]@{ So = [int]$w.Index; Ten = "$($w.Model)".Trim(); Seri = "$($w.SerialNumber)".Trim().TrimEnd('.'); Co = Gb $w.Size; Loai = ''; SK = $null; Tinh = $false; Muc = -1; Ly = @(); Dong = @() }
        $kieu = "$($p.MediaType)"; $bus = "$($p.BusType)"; $x.Loai = (@($bus, $kieu) | Where-Object { $_ -and $_ -ne 'Unspecified' -and $_ -ne 'Unknown' }) -join ' '
        $nv = $null; $sm = $null
        try { $nv = [TuanDuong.May]::Nvme($x.So) } catch {}
        if ($nv) {
            $n = ConvertFrom-Nvme $nv; $x.Muc = 0; $x.Loai = 'SSD NVMe'; $x.SK = [math]::Max(0, 100 - $n.Dung)
            $x.Dong = @(@('&#272;&#227; d&#249;ng', ('{0:N0} gi&#7901;' -f $n.Gio)), @('&#272;&#227; ghi', (Gb $n.Ghi)), @('Nhi&#7879;t &#273;&#7897;', "$($n.Nhiet) &#176;C"), @('V&#249;ng d&#7921; tr&#7919;', "$($n.DuTru)%"), @('L&#7895;i d&#7919; li&#7879;u', ('{0:N0}' -f $n.LoiDL)), @('T&#7855;t &#273;&#7897;t ng&#7897;t', ('{0:N0} l&#7847;n' -f $n.MatDien)), @('S&#7889; l&#7847;n b&#7853;t', ('{0:N0}' -f $n.BatTat)))
            if ($n.Canh -band 0x0D) { Len $x 2 '&#7892; t&#7921; b&#225;o l&#7895;i nghi&#234;m tr&#7885;ng (ch&#7881; &#273;&#7885;c, h&#7871;t v&#249;ng d&#7921; tr&#7919; ho&#7863;c gi&#7843;m &#273;&#7897; tin c&#7853;y)' }
            if ($n.Nguong -and $n.DuTru -le $n.Nguong) { Len $x 2 'V&#249;ng d&#7921; tr&#7919; &#273;&#227; c&#7841;n' }
            if ($n.LoiDL -gt 0) { Len $x 1 ('C&#243; {0:N0} l&#7895;i d&#7919; li&#7879;u kh&#244;ng s&#7917;a &#273;&#432;&#7907;c' -f $n.LoiDL) }
            if ($n.Nhiet -ge 70 -or ($n.Canh -band 2)) { Len $x 1 "&#7892; &#273;ang n&#243;ng ($($n.Nhiet) &#176;C)" }
        } else {
            try { $sm = [TuanDuong.May]::Smart($x.So, 0xD0) } catch {}
            if ($sm) {
                $ng = $null; try { $ng = [TuanDuong.May]::Smart($x.So, 0xD1) } catch {}
                $a = ConvertFrom-Smart $sm $ng; $x.Muc = 0
                $ssd = ($kieu -eq 'SSD' -or $x.Ten -match 'SSD')
                if ($ssd) {
                    foreach ($i in 231, 233, 177, 202, 173, 169) { if ($a.ContainsKey($i) -and $a[$i].V -gt 0 -and $a[$i].V -le 100) { $x.SK = $a[$i].V; break } }
                    $x.Dong += , @('Lo&#7841;i', 'SSD SATA')
                } else {
                    # HDD khong tu bao phan tram: tru dan theo so sector loi, trong so giong cach mac dinh cua Hard Disk Sentinel
                    $x.Dong += , @('Lo&#7841;i', '&#7892; c&#417; HDD'); $pt = 100.0
                    foreach ($q in @(5, 1, 70), @(10, 3, 60), @(196, 0.6, 30), @(197, 0.6, 48), @(198, 1, 70)) { if ($a.ContainsKey($q[0])) { $pt *= 1 - [math]::Min((Num $sm $a[$q[0]].Vt 2) * $q[1], $q[2]) / 100 } }
                    $x.SK = [math]::Floor([math]::Round($pt, 6)); $x.Tinh = $true
                    if ($a.ContainsKey(10) -and $a[10].R4 -gt 0) { Len $x 1 ('M&#244; t&#417; ph&#7843;i quay l&#7841;i {0:N0} l&#7847;n m&#7899;i &#273;&#7841;t t&#7889;c &#273;&#7897;' -f $a[10].R4) }
                }
                if ($a.ContainsKey(9)) { $x.Dong += , @('&#272;&#227; d&#249;ng', ('{0:N0} gi&#7901;' -f $a[9].R4)) }
                $nh = $null; foreach ($i in 194, 190) { if ($null -eq $nh -and $a.ContainsKey($i) -and $a[$i].B0 -gt 0 -and $a[$i].B0 -lt 100) { $nh = $a[$i].B0 } }
                if ($null -ne $nh) { $x.Dong += , @('Nhi&#7879;t &#273;&#7897;', "$nh &#176;C"); $han = 55; if ($ssd) { $han = 70 }; if ($nh -ge $han) { Len $x 1 "&#7892; &#273;ang n&#243;ng ($nh &#176;C)" } }
                if ($a.ContainsKey(12)) { $x.Dong += , @('S&#7889; l&#7847;n b&#7853;t', ('{0:N0}' -f $a[12].R4)) }
                if ($a.ContainsKey(5)) { $x.Dong += , @('Sector &#273;&#227; thay', ('{0:N0}' -f $a[5].R4)); if ($a[5].R4 -ge 50) { Len $x 2 ('{0:N0} sector h&#7887;ng &#273;&#227; ph&#7843;i thay' -f $a[5].R4) } elseif ($a[5].R4 -gt 0) { Len $x 1 ('{0:N0} sector h&#7887;ng &#273;&#227; ph&#7843;i thay' -f $a[5].R4) } }
                if ($a.ContainsKey(197)) { $x.Dong += , @('Sector ch&#7901; x&#7917; l&#253;', ('{0:N0}' -f $a[197].R4)); if ($a[197].R4 -gt 0) { Len $x 2 ('{0:N0} sector &#273;ang &#273;&#7885;c l&#7895;i' -f $a[197].R4) } }
                if ($a.ContainsKey(198) -and $a[198].R4 -gt 0) { Len $x 2 ('{0:N0} sector kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c' -f $a[198].R4) }
                if ($a.ContainsKey(187) -and $a[187].R4 -gt 0) { Len $x 1 ('{0:N0} l&#7895;i &#273;&#7885;c kh&#244;ng s&#7917;a &#273;&#432;&#7907;c' -f $a[187].R4) }
                if ($a.ContainsKey(199) -and $a[199].R4 -ge 100) { Len $x 1 ('{0:N0} l&#7895;i truy&#7873;n d&#7919; li&#7879;u, ki&#7875;m tra c&#225;p SATA' -f $a[199].R4) }
                if (@($a.Values | Where-Object { $_.Hong }).Count) { Len $x 2 'C&#243; ch&#7881; s&#7889; SMART &#273;&#227; xu&#7889;ng d&#432;&#7899;i ng&#432;&#7905;ng c&#7911;a h&#227;ng' }
            } elseif ($p) {
                # Khong doc truc tiep duoc (RAID, Intel RST...): lay so lieu Windows co
                $c = $null; try { $c = $p | Get-StorageReliabilityCounter } catch {}
                if ($c) {
                    if ($c.PowerOnHours) { $x.Dong += , @('&#272;&#227; d&#249;ng', ('{0:N0} gi&#7901;' -f $c.PowerOnHours)) }
                    if ($c.Temperature) { $x.Dong += , @('Nhi&#7879;t &#273;&#7897;', "$($c.Temperature) &#176;C") }
                    if ($kieu -eq 'SSD' -and $c.Wear -gt 0 -and $c.Wear -le 100) { $x.SK = 100 - $c.Wear; $x.Muc = 0 }
                    if ($c.ReadErrorsUncorrected -gt 0) { Len $x 2 ('{0:N0} l&#7895;i &#273;&#7885;c kh&#244;ng s&#7917;a &#273;&#432;&#7907;c' -f $c.ReadErrorsUncorrected) }
                }
                if ($x.Muc -lt 0) { $x.Ly += 'Driver &#7893; &#273;&#297;a kh&#244;ng cho &#273;&#7885;c SMART (hay g&#7863;p khi ch&#7841;y RAID / Intel RST). Xem th&#234;m b&#7857;ng Hard Disk Sentinel.' }
            } else { $x.Ly += 'Kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c SMART' }
        }
        if ($null -ne $x.SK) { $cx = 'Tu&#7893;i th&#7885; SSD c&#242;n'; if ($x.Tinh) { $cx = 'S&#7913;c kh&#7887;e &#7893; c&#417; c&#242;n' }; if ($x.SK -le 10 -or ($x.Tinh -and $x.SK -lt 50)) { Len $x 2 "$cx $($x.SK)%" } elseif ($x.SK -lt 50) { Len $x 1 "$cx $($x.SK)%" } }
        if ("$($p.HealthStatus)" -eq 'Unhealthy' -or "$($w.Status)" -match 'Pred Fail') { Len $x 2 'Windows b&#225;o &#7893; s&#7855;p h&#7887;ng' } elseif ("$($p.HealthStatus)" -eq 'Warning') { Len $x 1 'Windows c&#7843;nh b&#225;o &#7893; n&#224;y' }
        $x
    }
}

function Get-Pin([bool]$Laptop) {
    $x = [pscustomobject]@{ Muc = -1; SK = $null; To = 'Kh&#244;ng c&#243; pin'; Ly = @(); Dong = @(); Co = $false }
    $ds = @(); $f = Join-Path ([IO.Path]::GetTempPath()) ('pin_' + [guid]::NewGuid().ToString('N') + '.xml')
    try { & powercfg.exe /batteryreport /xml /output $f 2>&1 | Out-Null; if (Test-Path -LiteralPath $f) { [xml]$m = [IO.File]::ReadAllText($f); $ds = @($m.SelectNodes("//*[local-name()='Batteries']/*[local-name()='Battery']")) } } catch {} finally { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    if ($ds.Count -eq 0) {
        if ($Laptop) { $x.To = 'Kh&#244;ng nh&#7853;n pin'; $x.Ly += 'Laptop nh&#432;ng Windows kh&#244;ng th&#7845;y pin: &#273;&#227; th&#225;o pin, pin h&#7887;ng ho&#7863;c l&#7895;i m&#7841;ch s&#7841;c'; $x.Muc = 1 }
        return $x
    }
    $x.Co = $true; $tk = 0.0; $day = 0.0; $ck = 0
    foreach ($b in $ds) { $tk += [double]"0$($b.DesignCapacity)"; $day += [double]"0$($b.FullChargeCapacity)"; $ck = [math]::Max($ck, [int]"0$($b.CycleCount)") }
    $x.Dong += , @('H&#227;ng pin', ((@($ds | ForEach-Object { "$($_.Manufacturer) $($_.Id)".Trim() }) -join ', ')))
    if ($tk -gt 0) { $x.Dong += , @('Thi&#7871;t k&#7871;', ('{0:N0} mWh' -f $tk)) }
    if ($day -gt 0) { $x.Dong += , @('S&#7841;c &#273;&#7847;y hi&#7879;n t&#7841;i', ('{0:N0} mWh' -f $day)) }
    if ($ck) { $x.Dong += , @('S&#7889; l&#7847;n s&#7841;c', "$ck") }
    try { $s = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus)[0]; if ($s) { $tt = '&#272;ang d&#249;ng pin'; if ($s.PowerOnline) { $tt = '&#272;ang c&#7855;m s&#7841;c' }; if ($s.Charging) { $tt = '&#272;ang s&#7841;c' }; $x.Dong += , @('Tr&#7841;ng th&#225;i', $tt) } } catch {}
    if ($tk -gt 0 -and $day -gt 0) {
        $x.SK = [math]::Min(100, [math]::Round($day / $tk * 100)); $x.Muc = 0; $x.To = "C&#242;n $($x.SK)%"
        if ($x.SK -lt 40) { Len $x 2 "Pin chai n&#7863;ng, c&#242;n $($x.SK)%: n&#234;n thay" } elseif ($x.SK -lt 60) { Len $x 1 "Pin chai nhi&#7873;u, c&#242;n $($x.SK)%" }
    } else { $x.To = 'Ch&#432;a &#273;o &#273;&#432;&#7907;c'; $x.Ly += 'Pin kh&#244;ng b&#225;o dung l&#432;&#7907;ng' }
    return $x
}

$MaLoi = @{
    '124' = @('L&#7895;i ph&#7847;n c&#7913;ng (CPU, RAM, main, ngu&#7891;n ho&#7863;c qu&#225; nhi&#7879;t)', 2); '9C' = @('CPU b&#225;o l&#7895;i ph&#7847;n c&#7913;ng', 2); '101' = @('M&#7897;t nh&#226;n CPU b&#7883; treo', 2); '1A' = @('L&#7895;i qu&#7843;n l&#253; b&#7897; nh&#7899;, hay do RAM', 1); '4E' = @('L&#7895;i b&#7843;ng b&#7897; nh&#7899;, hay do RAM', 1); '12B' = @('RAM sai d&#7919; li&#7879;u', 2); '50' = @('Truy c&#7853;p b&#7897; nh&#7899; sai, do driver ho&#7863;c RAM', 1)
    '7A' = @('Kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c d&#7919; li&#7879;u t&#7915; &#7893; c&#7913;ng', 2); '77' = @('Kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c d&#7919; li&#7879;u t&#7915; &#7893; c&#7913;ng', 2); '7B' = @('Kh&#244;ng v&#224;o &#273;&#432;&#7907;c &#7893; kh&#7903;i &#273;&#7897;ng', 1); '24' = @('L&#7895;i h&#7879; th&#7889;ng file NTFS, ki&#7875;m tra &#7893; c&#7913;ng', 1); 'F4' = @('Ti&#7871;n tr&#236;nh h&#7879; th&#7889;ng b&#7883; d&#7915;ng, hay do &#7893; c&#7913;ng', 1); 'EF' = @('Ti&#7871;n tr&#236;nh h&#7879; th&#7889;ng b&#7883; d&#7915;ng, hay do &#7893; c&#7913;ng ho&#7863;c Windows h&#7887;ng', 1); '154' = @('L&#7895;i l&#432;u tr&#7919; n&#233;n b&#7897; nh&#7899;, do &#7893; c&#7913;ng ho&#7863;c RAM', 1)
    '116' = @('VGA treo, kh&#244;ng kh&#244;i ph&#7909;c &#273;&#432;&#7907;c', 2); '117' = @('VGA kh&#244;ng ph&#7843;n h&#7891;i', 1); '119' = @('L&#7895;i b&#7897; l&#7853;p l&#7883;ch VGA', 1); '141' = @('VGA treo', 1); '113' = @('L&#7895;i &#273;&#7891; h&#7885;a DirectX', 1); '10E' = @('L&#7895;i b&#7897; nh&#7899; video', 1); '193' = @('VGA c&#7847;n kh&#7903;i &#273;&#7897;ng l&#7841;i', 1); '1A8' = @('VGA c&#7847;n kh&#7903;i &#273;&#7897;ng l&#7841;i', 1)
    'A' = @('Driver truy c&#7853;p b&#7897; nh&#7899; sai', 1); 'D1' = @('Driver truy c&#7853;p b&#7897; nh&#7899; sai', 1); '1E' = @('L&#7895;i trong nh&#226;n Windows, hay do driver', 1); '3B' = @('L&#7895;i d&#7883;ch v&#7909; h&#7879; th&#7889;ng, hay do driver', 1); '7E' = @('Driver b&#7883; l&#7895;i', 1); '9F' = @('Driver l&#7895;i khi ng&#7911; ho&#7863;c th&#7913;c m&#225;y', 1); '133' = @('Driver ch&#7841;y qu&#225; l&#226;u, hay do driver &#7893; c&#7913;ng ho&#7863;c Wi-Fi', 1); '139' = @('Nh&#226;n Windows b&#7883; h&#7887;ng d&#7919; li&#7879;u, do driver ho&#7863;c RAM', 1); '109' = @('Nh&#226;n Windows b&#7883; thay &#273;&#7893;i, do driver ho&#7863;c RAM', 1); 'C2' = @('Driver d&#249;ng b&#7897; nh&#7899; sai', 1); 'C4' = @('Driver vi ph&#7841;m khi ki&#7875;m tra', 1); 'FC' = @('Driver ch&#7841;y v&#249;ng nh&#7899; c&#7845;m', 1); 'EA' = @('Driver VGA b&#7883; k&#7865;t', 1); '19' = @('B&#7897; nh&#7899; c&#7911;a driver b&#7883; h&#7887;ng', 1); '144' = @('L&#7895;i c&#7893;ng USB 3', 1); '15F' = @('M&#225;y kh&#244;ng v&#224;o &#273;&#432;&#7907;c ch&#7871; &#273;&#7897; ng&#7911;', 1); '1CA' = @('M&#225;y b&#7883; treo c&#7913;ng', 1); '1C8' = @('Gi&#7919; n&#250;t ngu&#7891;n &#273;&#7875; t&#7855;t', 0); '161' = @('File dump do ph&#7847;n m&#7873;m t&#7921; t&#7841;o', 0); '13A' = @('B&#7897; nh&#7899; nh&#226;n b&#7883; h&#7887;ng, hay do driver', 1)
}
function Get-Ma([string]$Hex) { $k = ($Hex -replace '^0x', '').TrimStart('0').ToUpperInvariant(); if ($k -match '^1000(00..)$') { $k = $Matches[1].TrimStart('0') }; $m = $MaLoi[$k]; if (-not $m) { $m = @('L&#7895;i kh&#225;c, tra theo m&#227;', 1) }; return [pscustomobject]@{ Ma = "0x$k"; Y = $m[0]; Muc = $m[1] } }

function Get-DumpFile {
    $goc = @(@((Join-Path $env:SystemRoot 'Minidump'), 'M&#224;n h&#236;nh xanh'), @((Join-Path $env:SystemRoot 'LiveKernelReports'), 'Treo thi&#7871;t b&#7883;, m&#225;y t&#7921; h&#7891;i ph&#7909;c'))
    $f = @(foreach ($g in $goc) { foreach ($i in @(Get-ChildItem -LiteralPath $g[0] -Recurse -Filter *.dmp -ErrorAction SilentlyContinue)) { [pscustomobject]@{ F = $i; L = $g[1] } } })
    $to = Get-Item -LiteralPath (Join-Path $env:SystemRoot 'MEMORY.DMP') -ErrorAction SilentlyContinue; if ($to) { $f += [pscustomobject]@{ F = $to; L = 'M&#224;n h&#236;nh xanh' } }
    foreach ($i in @($f | Sort-Object { $_.F.LastWriteTime } -Descending | Select-Object -First 25)) {
        $s = ''; try { $s = [TuanDuong.May]::Dump($i.F.FullName) } catch {}
        $x = [pscustomobject]@{ Ten = $i.F.Name; Luc = $i.F.LastWriteTime; Loai = $i.L; Ma = ''; Y = 'Kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c file'; Muc = 0; Driver = '' }
        if ($s) { $p = $s.Split('|'); $m = Get-Ma $p[0]; $x.Ma = $m.Ma; $x.Y = $m.Y; $x.Muc = $m.Muc; if ($p[6] -and $p[6] -notmatch '^(ntoskrnl|ntkrnl|hal|win32k|ntfs)') { $x.Driver = $p[6] } }
        $x
    }
}

function Get-NhatKy($SoODia) {
    # Loi dang chu y trong nhat ky Windows, gom theo loai
    $tu = (Get-Date).AddDays(-$SoNgay); $ev = @()
    try { $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; StartTime = $tu; Level = 1, 2, 3 } -MaxEvents 8000 -ErrorAction Stop) } catch { if ("$($_.FullyQualifiedErrorId)" -notmatch 'NoMatchingEventsFound') { $script:NkLoi = $true } }
    $script:CuNhat = $null; try { $script:CuNhat = @(Get-WinEvent -LogName System -Oldest -MaxEvents 1)[0].TimeCreated } catch {}
    $luat = @(
        @('BSOD',  'WER-SystemErrorReporting|^BugCheck$', '1001', 'M&#224;n h&#236;nh xanh', 'Windows g&#7863;p l&#7895;i n&#7863;ng v&#224; t&#7921; kh&#7903;i &#273;&#7897;ng l&#7841;i. Xem m&#227; l&#7895;i &#7903; ph&#7847;n file dump.', 1, 3, 'on'),
        @('WHEA',  'WHEA-Logger', '', 'Ph&#7847;n c&#7913;ng b&#225;o l&#7895;i (WHEA)', 'CPU, RAM, khe PCIe ho&#7863;c main t&#7921; b&#225;o l&#7895;i.', 1, 9999, 'on'),
        @('OXAU',  '^disk$', '7', '&#7892; c&#7913;ng c&#243; bad sector', '&#7892; c&#243; v&#249;ng kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c. Sao l&#432;u d&#7919; li&#7879;u ngay.', 9999, 1, 'o'),
        @('OLOI',  '^disk$', '11|51|52|153|154|157', '&#7892; c&#7913;ng &#273;&#7885;c ghi l&#7895;i', '&#7892; tr&#7843; l&#7901;i ch&#7853;m ho&#7863;c l&#7895;i: ki&#7875;m tra &#7893;, c&#225;p SATA, khe M.2.', 1, 20, 'o'),
        @('ORS',   'storahci|stornvme|iaStor|iaLPSS|nvme|amdsata|asstahci', '129|11|15', '&#7892; c&#7913;ng b&#7883; treo, ph&#7843;i &#273;&#7863;t l&#7841;i', '&#7892; ng&#7915;ng tr&#7843; l&#7901;i trong v&#224;i gi&#226;y: m&#225;y hay b&#7883; &#273;&#417;. Ki&#7875;m tra &#7893;, c&#225;p v&#224; driver.', 1, 15, 'o'),
        @('NTFS',  'Ntfs', '55|98|130|137|140', 'L&#7895;i h&#7879; th&#7889;ng file', 'D&#7919; li&#7879;u tr&#234;n &#7893; b&#7883; sai. Ch&#7841;y chkdsk v&#224; ki&#7875;m tra &#7893;.', 1, 20, 'o'),
        @('VGA',   '^Display$|nvlddmkm|amdkmd|amdwddmg|igfx', '', 'Driver VGA ng&#7915;ng ph&#7843;n h&#7891;i', 'M&#224;n h&#236;nh ch&#7899;p &#273;en, treo khi ch&#417;i game. Ki&#7875;m tra driver, nhi&#7879;t &#273;&#7897;, VGA.', 1, 10, 'vga'),
        @('NGUON', 'Kernel-Power', '41', 'T&#7855;t ngu&#7891;n &#273;&#7897;t ng&#7897;t', 'M&#7845;t &#273;i&#7879;n, gi&#7919; n&#250;t ngu&#7891;n, ngu&#7891;n y&#7871;u, pin h&#7887;ng ho&#7863;c qu&#225; nhi&#7879;t.', 3, 15, 'on'),
        @('NONG',  'Kernel-Processor-Power', '37', 'CPU b&#7883; gi&#7843;m t&#7889;c &#273;&#7897;', 'BIOS &#233;p CPU ch&#7841;y ch&#7853;m: hay do qu&#225; nhi&#7879;t ho&#7863;c s&#7841;c sai c&#244;ng su&#7845;t.', 20, 9999, 'cpu'),
        @('NHIET', 'Kernel-Power', '86|125', 'M&#225;y qu&#225; nhi&#7879;t', 'Windows t&#7855;t m&#225;y ho&#7863;c c&#7843;nh b&#225;o v&#236; n&#243;ng. V&#7879; sinh, thay keo t&#7843;n nhi&#7879;t.', 1, 1, 'cpu')
    )
    $kq = @(); $dung = @{}
    foreach ($l in $luat) {
        $khop = @($ev | Where-Object { $_.ProviderName -match $l[1] -and (-not $l[2] -or "$($_.Id)" -match "^($($l[2]))$") })
        if ($l[0] -in 'OXAU', 'OLOI') { $khop = @($khop | Where-Object { $m = [regex]::Match("$($_.Message)", '(?i)(?:Harddisk|disk )(\d+)'); -not $m.Success -or $SoODia -contains [int]$m.Groups[1].Value }) }      # bo USB, the nho
        foreach ($e in $khop) { $dung["$($e.RecordId)"] = 1 }
        if ($khop.Count -eq 0) { continue }
        $muc = 0; if ($khop.Count -ge $l[5]) { $muc = 1 }; if ($khop.Count -ge $l[6]) { $muc = 2 }
        if ($l[0] -eq 'WHEA' -and @($khop | Where-Object { $_.Level -le 2 }).Count) { $muc = 2 }
        $y = $l[4]
        if ($l[0] -eq 'NGUON') { $bc = @($khop | Where-Object { try { [int64]$_.Properties[0].Value -ne 0 } catch { $false } }).Count; if ($bc) { $y += " Trong &#273;&#243; $bc l&#7847;n k&#232;m m&#224;n h&#236;nh xanh." } }
        $vd = ("$($khop[0].Message)" -replace '\s+', ' ').Trim(); if ($vd.Length -gt 220) { $vd = $vd.Substring(0, 220) + '...' }
        $kq += [pscustomobject]@{ K = $l[0]; Ten = $l[3]; So = $khop.Count; Luc = $khop[0].TimeCreated; Y = $y; Muc = $muc; Nhom = $l[7]; Vd = $vd; Tu = "$($khop[0].ProviderName) $($khop[0].Id)" }
    }
    $script:Khac = @($ev | Where-Object { $_.Level -le 2 -and -not $dung.ContainsKey("$($_.RecordId)") } | Group-Object { "$($_.ProviderName -replace '^Microsoft-Windows-', '') $($_.Id)" } | Sort-Object Count -Descending | Select-Object -First 6 | ForEach-Object { $m = ("$($_.Group[0].Message)" -replace '\s+', ' ').Trim(); if ($m.Length -gt 150) { $m = $m.Substring(0, 150) + '...' }; [pscustomobject]@{ Ten = $_.Name; So = $_.Count; Vd = $m } })
    return $kq
}

function Get-Vga {
    $vr = @{}; try { foreach ($k in @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue)) { $r = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue; $v = $r.'HardwareInformation.qwMemorySize'; if ($r.DriverDesc -and $v) { $vr["$($r.DriverDesc)"] = [double]$v } } } catch {}
    foreach ($g in @(Get-CimInstance Win32_VideoController | Where-Object { "$($_.PNPDeviceID)" -match '^PCI\\' })) {
        $x = [pscustomobject]@{ Ten = "$($g.Name)"; Muc = 0; Ly = @(); Dong = @() }
        if ($vr["$($g.Name)"] -ge 256MB) { $x.Dong += , @('B&#7897; nh&#7899;', ('{0:0.#} GB' -f ($vr["$($g.Name)"] / 1GB))) }
        $x.Dong += , @('Driver', "$($g.DriverVersion)"); if ($g.DriverDate) { $x.Dong += , @('Ng&#224;y driver', $g.DriverDate.ToString('dd/MM/yyyy')) }
        if ($g.CurrentHorizontalResolution) { $x.Dong += , @('M&#224;n h&#236;nh', "$($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution), $($g.CurrentRefreshRate) Hz") }
        $e = [int]$g.ConfigManagerErrorCode
        if ($e -eq 43) { Len $x 2 'VGA b&#7883; l&#7895;i, Windows &#273;&#227; d&#7915;ng (m&#227; 43): driver h&#7887;ng ho&#7863;c chip VGA h&#7887;ng' } elseif ($e -eq 22) { Len $x 1 'VGA &#273;ang b&#7883; t&#7855;t trong Device Manager' } elseif ($e) { Len $x 1 "VGA ch&#432;a ch&#7841;y &#273;&#432;&#7907;c (m&#227; $e)" }
        if ($g.Name -match 'Basic Display|Basic Render') { Len $x 1 'Ch&#432;a c&#224;i driver VGA' }
        $x
    }
}

$Mau = @'
<!DOCTYPE html>
<html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>B&#225;o c&#225;o {{MAY}}</title>
<style>
:root{--xanh:#005fb0;--vang:#fdb833;--muc:#16212e;--mo:#566373;--ke:#d9e0e7;--nen:#f2f5f8;--tot:#17803d;--chu:#a85b00;--xau:#c0262d;--chua:#64717f}
*{box-sizing:border-box}body{margin:0;background:var(--nen);color:var(--muc);font:15px/1.5 "Segoe UI",Arial,sans-serif}
main{max-width:1120px;margin:auto;padding:24px 20px 60px}header{display:flex;justify-content:space-between;align-items:center;gap:22px;flex-wrap:wrap;border-bottom:3px solid var(--xanh);padding-bottom:14px}
.logo{height:104px;width:auto}.ten{flex:1;min-width:240px}.hieu{font-weight:700;color:var(--xanh);font-size:14px}h1{margin:2px 0 0;font-size:25px;line-height:1.25}header p{margin:4px 0 0;color:var(--mo)}
button,select{font:inherit;padding:8px 14px;border:1px solid #aebac6;border-radius:6px;background:#fff;color:var(--muc);cursor:pointer}button.chinh{background:var(--xanh);border-color:var(--xanh);color:#fff;font-weight:600}button:focus-visible,select:focus-visible,summary:focus-visible{outline:3px solid var(--vang);outline-offset:2px}
.kl{display:grid;grid-template-columns:150px 1fr;gap:26px;background:#fff;border:1px solid var(--ke);border-radius:10px;padding:22px 26px;margin:20px 0}
.vong{width:132px;height:132px;border-radius:50%;display:grid;place-content:center;text-align:center;background:radial-gradient(#fff 58%,transparent 59%),conic-gradient(var(--c) calc(var(--d)*1%),#e3e9ee 0)}.vong b{font-size:38px;line-height:1;color:var(--c)}.vong span{font-size:12px;color:var(--mo)}
.kl h2{margin:0 0 2px;font-size:22px;color:var(--c)}.kl p{margin:0 0 10px;color:var(--mo);font-size:13px}.kl ul{margin:0;padding:0;list-style:none}.kl li{padding:6px 0;border-top:1px solid var(--ke)}.kl li b{display:inline-block;min-width:96px}.l2 b{color:var(--xau)}.l1 b{color:var(--chu)}
.c0{--c:var(--tot)}.c1{--c:var(--chu)}.c2{--c:var(--xau)}
.cac{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}.luoi{display:grid;grid-template-columns:repeat(auto-fit,minmax(310px,1fr));gap:12px}
.the,.o{background:#fff;border:1px solid var(--ke);border-radius:8px;padding:14px 16px;min-width:0}.the b{display:block;font-size:18px;line-height:1.3;margin-top:8px;overflow-wrap:anywhere}small{display:block;color:var(--mo);font-size:12.5px;overflow-wrap:anywhere}
.dau{display:flex;justify-content:space-between;gap:10px;align-items:flex-start;color:var(--mo)}.o .dau span:first-child{font-weight:600;color:var(--muc);overflow-wrap:anywhere}
.nh{white-space:nowrap;font-size:12.5px;font-weight:600;border-radius:4px;padding:2px 8px}.m0{background:#e0f3e6;color:var(--tot)}.m1{background:#fff0d6;color:#8c4a00}.m2{background:#fde4e4;color:var(--xau)}.m-1{background:#e9edf1;color:#4d5966}
h2{font-size:18px;margin:30px 0 10px}.to{font-size:19px;font-weight:600;margin:8px 0 6px}.mo{color:var(--mo);font-size:13px;margin:6px 0}
.thanh{height:8px;background:#e3e9ee;border-radius:4px;overflow:hidden}.thanh i{display:block;height:100%;background:var(--tot)}.thanh.v1 i{background:#d98200}.thanh.v2 i{background:var(--xau)}
dl{margin:10px 0 0}dl div{display:flex;justify-content:space-between;gap:16px;padding:4px 0;border-top:1px solid #edf1f4}dt{color:var(--mo)}dd{margin:0;text-align:right;overflow-wrap:anywhere}.o ul{margin:10px 0 0;padding-left:18px}
.cuon{overflow-x:auto;background:#fff;border:1px solid var(--ke);border-radius:8px}table{border-collapse:collapse;width:100%}th,td{text-align:left;vertical-align:top;padding:9px 12px;border-bottom:1px solid #edf1f4}th{font-size:13px;color:var(--mo);font-weight:600}.so{font-weight:700;font-variant-numeric:tabular-nums}tbody tr:last-child td{border:0}
.luu{background:#fff0d6;border-radius:8px;padding:10px 14px;margin:0 0 10px}details{margin-top:10px}summary{cursor:pointer;color:var(--xanh);padding:6px 0}
.tay{display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding:9px 0;border-top:1px solid #edf1f4}.tay:first-child{border:0}.tay>b{min-width:110px}.tay select{margin-left:auto}#do{height:8px;width:160px;background:#e3e9ee;border-radius:4px;overflow:hidden}#do i{display:block;height:100%;width:0;background:var(--tot)}video{max-width:260px;border-radius:6px}textarea{width:100%;min-height:64px;font:inherit;border:1px solid #aebac6;border-radius:6px;padding:8px}
#man{position:fixed;inset:0;display:none;z-index:9;cursor:pointer}#man.co{display:block}
@media(max-width:760px){.kl{grid-template-columns:1fr}.cac{grid-template-columns:1fr 1fr}.tay select{margin-left:0}}@media(max-width:480px){.cac{grid-template-columns:1fr}}
@media print{body{background:#fff;font-size:12px}main{padding:0}button,video,#do,details:not([open]){display:none}*{print-color-adjust:exact;-webkit-print-color-adjust:exact}.the,.o,.kl,tr{break-inside:avoid}h2{break-after:avoid}.cac{grid-template-columns:repeat(3,1fr)}.kl{grid-template-columns:150px 1fr}select{border:0;appearance:none}}
</style></head><body><main>
<header><img class="logo" alt="Tuan Duong Computer" src="data:image/png;base64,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"><div class="ten"><div class="hieu">PHI&#7870;U KI&#7874;M TRA M&#193;Y T&#205;NH</div><h1>{{MAY}}</h1><p>S&#7889; m&#225;y {{SERI}}, ki&#7875;m tra l&#250;c {{NGAY}}</p><p>M&#225;y t&#237;nh Tu&#7845;n D&#432;&#417;ng, tuanduongpc.com</p></div><button class="chinh" onclick="print()">In ho&#7863;c l&#432;u PDF</button></header>
<section class="kl c{{MUC}}"><div class="vong" style="--d:{{DIEM}}"><b>{{DIEM}}</b><span>&#273;i&#7875;m</span></div><div><h2>{{KET}}</h2><p>{{TRU}}</p><ul>{{VAN}}</ul></div></section>
<section class="cac">{{THE}}</section>
{{THAN}}
<h2>Th&#7917; b&#7857;ng tay</h2><div class="o">
<div class="tay"><b>M&#224;n h&#236;nh</b><button onclick="mau()">Xem c&#225;c m&#224;u</button><span class="mo">B&#7845;m chu&#7897;t &#273;&#7875; &#273;&#7893;i m&#224;u, t&#236;m &#273;i&#7875;m ch&#7871;t, &#225;m m&#224;u, h&#7903; s&#225;ng</span><select aria-label="K&#7871;t qu&#7843; m&#224;n h&#236;nh"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
<div class="tay"><b>Loa</b><button onclick="loa(-1)">Loa tr&#225;i</button><button onclick="loa(1)">Loa ph&#7843;i</button><select aria-label="K&#7871;t qu&#7843; loa"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
<div class="tay"><b>Micro</b><button onclick="mic()">Th&#7917; mic</button><div id="do"><i></i></div><span class="mo" id="tmic"></span><select aria-label="K&#7871;t qu&#7843; mic"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
<div class="tay"><b>Camera</b><button onclick="cam()">M&#7903; camera</button><span class="mo" id="tcam"></span><video id="v" autoplay playsinline muted hidden></video><select aria-label="K&#7871;t qu&#7843; camera"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
<div class="tay"><b>B&#224;n ph&#237;m</b><span class="mo">Ch&#7841;y: irm https://tuanduongpc.com/i/phim | iex</span><select aria-label="K&#7871;t qu&#7843; b&#224;n ph&#237;m"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
<div class="tay"><b>C&#7893;ng, Wi-Fi</b><span class="mo">C&#7855;m th&#7917; t&#7915;ng c&#7893;ng USB, HDMI, tai nghe, s&#7841;c</span><select aria-label="K&#7871;t qu&#7843; c&#7893;ng c&#7855;m"><option>Ch&#432;a th&#7917;<option>T&#7889;t<option>L&#7895;i</select></div>
</div><h2>Ghi ch&#250;</h2><textarea aria-label="Ghi ch&#250;"></textarea>
<p class="mo">B&#225;o c&#225;o d&#7921;a tr&#234;n s&#7889; li&#7879;u m&#225;y t&#7921; b&#225;o v&#224; nh&#7853;t k&#253; Windows, ch&#432;a &#233;p t&#7843;i. K&#7871;t qu&#7843; th&#7917; tay kh&#244;ng t&#7921; l&#432;u: in ho&#7863;c l&#432;u PDF tr&#432;&#7899;c khi &#273;&#243;ng.</p>
</main><div id="man"></div>
<script>
var M=['#fff','#000','#f00','#0f0','#00f','#808080'],im=0,man=document.getElementById('man');
function dong(){man.className='';if(document.fullscreenElement)document.exitFullscreen()}
function mau(){im=0;man.style.background=M[0];man.className='co';if(man.requestFullscreen)man.requestFullscreen().catch(function(){})}
man.onclick=function(){im++;if(im>=M.length)dong();else man.style.background=M[im]};document.addEventListener('keydown',function(e){if(e.key==='Escape')dong()});document.addEventListener('fullscreenchange',function(){if(!document.fullscreenElement)man.className=''});
var A;function am(){A=A||new (window.AudioContext||window.webkitAudioContext)();A.resume();return A}
function loa(b){var a=am(),o=a.createOscillator(),g=a.createGain(),p=a.createStereoPanner();p.pan.value=b;g.gain.value=.25;o.frequency.setValueAtTime(200,a.currentTime);o.frequency.exponentialRampToValueAtTime(3000,a.currentTime+2);o.connect(g);g.connect(p);p.connect(a.destination);o.start();o.stop(a.currentTime+2)}
function loi(id,e){document.getElementById(id).textContent=e&&e.name==='NotFoundError'?'Kh\u00f4ng th\u1ea5y thi\u1ebft b\u1ecb':'Tr\u00ecnh duy\u1ec7t ch\u01b0a cho ph\u00e9p ho\u1eb7c thi\u1ebft b\u1ecb \u0111ang b\u1eadn'}
function mic(){if(!navigator.mediaDevices)return loi('tmic');navigator.mediaDevices.getUserMedia({audio:true}).then(function(s){var a=am(),n=a.createAnalyser(),d=new Uint8Array(n.fftSize),t=Date.now(),b=document.querySelector('#do i'),c=document.getElementById('tmic');a.createMediaStreamSource(s).connect(n);c.textContent='N\u00f3i th\u1eed, thanh ph\u1ea3i nh\u1ea3y';(function f(){n.getByteTimeDomainData(d);var m=0;for(var i=0;i<d.length;i++)m=Math.max(m,Math.abs(d[i]-128));b.style.width=Math.min(100,m)+'%';if(Date.now()-t<15000)requestAnimationFrame(f);else{s.getTracks().forEach(function(x){x.stop()});b.style.width=0;c.textContent='\u0110\u00e3 d\u1eebng'}})()}).catch(function(e){loi('tmic',e)})}
function cam(){if(!navigator.mediaDevices)return loi('tcam');navigator.mediaDevices.getUserMedia({video:true}).then(function(s){var v=document.getElementById('v');v.hidden=false;v.srcObject=s;document.getElementById('tcam').textContent='T\u1ef1 t\u1eaft sau 20 gi\u00e2y';setTimeout(function(){s.getTracks().forEach(function(x){x.stop()});v.hidden=true;document.getElementById('tcam').textContent='\u0110\u00e3 t\u1eaft'},20000)}).catch(function(e){loi('tcam',e)})}
</script></body></html>
'@

$TenMuc = @{ '-1' = 'Ch&#432;a &#273;&#7911; d&#7919; li&#7879;u'; '0' = 'T&#7889;t'; '1' = 'Ch&#250; &#253;'; '2' = 'Nguy hi&#7875;m' }
function Nhan($m) { return "<span class='nh m$m'>$($TenMuc["$m"])</span>" }
function The($Ten, $To, $Phu, $Muc) { return "<div class='the v$Muc'><div class='dau'><span>$Ten</span>$(Nhan $Muc)</div><b>$To</b><small>$Phu</small></div>" }
function Bang($Dong) { return "<dl>$(@($Dong | ForEach-Object { "<div><dt>$($_[0])</dt><dd>$(MaH $_[1])</dd></div>" }) -join '')</dl>" }
function DanhSach($Ly) { if (@($Ly).Count) { return "<ul>$(@($Ly | ForEach-Object { "<li>$_</li>" }) -join '')</ul>" } }
function Cao($ds) { $c = -1; foreach ($d in @($ds)) { if ($d.Muc -gt $c) { $c = $d.Muc } }; return $c }

function Main {
    Write-Host ''
    Log '=== KIEM TRA SUC KHOE MAY TINH - May tinh Tuan Duong ===' 'Cyan'
    Add-Type -TypeDefinition $Code -ErrorAction Stop
    Log 'Cau hinh...'
    $cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem; $bios = Get-CimInstance Win32_BIOS; $bb = Get-CimInstance Win32_BaseBoard; $cpu = @(Get-CimInstance Win32_Processor)[0]
    $ram = @(Get-CimInstance Win32_PhysicalMemory); $khe = 0; try { $khe = [int](Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum } catch {}
    $vo = @(); try { $vo = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes) } catch {}
    $laptop = ($cs.PCSystemType -eq 2 -or @($vo | Where-Object { $_ -in 8, 9, 10, 11, 14, 30, 31, 32 }).Count -gt 0)
    $sb = 'Kh&#244;ng h&#7895; tr&#7907;'; try { if (Confirm-SecureBootUEFI) { $sb = 'B&#7853;t' } else { $sb = 'T&#7855;t' } } catch {}
    $may = "$($cs.Manufacturer) $($cs.Model)".Trim(); if ($may -match 'System manufacturer|To Be Filled|Default string' -or -not $may) { $may = "$($bb.Manufacturer) $($bb.Product)" }
    Log 'O cung (SMART / NVMe)...'; $o = @(Get-ODia)
    Log 'Pin...'; $pin = Get-Pin $laptop
    Log 'VGA...'; $vga = @(Get-Vga)
    Log "Nhat ky loi $SoNgay ngay..."; $nk = @(Get-NhatKy @($o | ForEach-Object { $_.So }))
    Log 'File dump...'; $dump = @(Get-DumpFile)
    $thieu = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -notin 22, 45 })

    # Gop nhat ky va dump vao tung nhom
    $moc = (Get-Date).AddDays(-$SoNgay); $dumpMoi = @($dump | Where-Object { $_.Luc -ge $moc -and $_.Ma })
    if (@($dumpMoi | Where-Object { $_.Loai -eq 'M&#224;n h&#236;nh xanh' -and $_.Ten -ne 'MEMORY.DMP' }).Count) { $dumpMoi = @($dumpMoi | Where-Object { $_.Ten -ne 'MEMORY.DMP' }) }     # MEMORY.DMP trung voi minidump moi nhat
    $vgaMuc = Cao $vga; $vgaLy = @($vga | ForEach-Object { $_.Ly }); foreach ($n in @($nk | Where-Object { $_.Nhom -eq 'vga' -and $_.Muc -gt 0 })) { $vgaMuc = [math]::Max($vgaMuc, $n.Muc); $vgaLy += "$($n.Ten): $($n.So) l&#7847;n trong $SoNgay ng&#224;y" }
    $dv = @($dumpMoi | Where-Object { $_.Ma -in '0x116', '0x117', '0x119', '0x141', '0x193', '0x1A8' }); if ($dv.Count) { $vgaMuc = [math]::Max($vgaMuc, 1 + [int]($dv.Count -ge 5)); $vgaLy += "$($dv.Count) file dump do VGA treo" }
    if ($vga.Count -eq 0) { $vgaLy += 'Windows kh&#244;ng th&#7845;y VGA' }
    $oMuc = Cao $o; $oLy = @($o | ForEach-Object { $t = $_.Ten; $_.Ly | ForEach-Object { "$(MaH $t): $_" } }); foreach ($n in @($nk | Where-Object { $_.Nhom -eq 'o' -and $_.Muc -gt 0 })) { $oMuc = [math]::Max($oMuc, $n.Muc); $oLy += "$($n.Ten): $($n.So) l&#7847;n trong $SoNgay ng&#224;y" }
    if ($o.Count -eq 0) { $oLy += 'Kh&#244;ng th&#7845;y &#7893; c&#7913;ng g&#7855;n trong' }
    $onMuc = 0; $onLy = @(); foreach ($n in @($nk | Where-Object { $_.Nhom -in 'on', 'cpu' -and $_.Muc -gt 0 })) { $onMuc = [math]::Max($onMuc, $n.Muc); $onLy += "$($n.Ten): $($n.So) l&#7847;n trong $SoNgay ng&#224;y" }
    foreach ($d in @($dumpMoi | Where-Object { $_.Loai -eq 'M&#224;n h&#236;nh xanh' -and $_.Muc } | Group-Object Ma)) { $onMuc = [math]::Max($onMuc, $d.Group[0].Muc); $onLy += "File dump $($d.Name) ($($d.Count) l&#7847;n): $($d.Group[0].Y)" }
    $xanh = @($nk | Where-Object { $_.K -eq 'BSOD' } | ForEach-Object { $_.So })[0]; $xanhDump = @($dumpMoi | Where-Object { $_.Loai -eq 'M&#224;n h&#236;nh xanh' }).Count; $soXanh = [math]::Max([int]$xanh, $xanhDump)
    $cai = $os.InstallDate; $ngayCai = [int]((Get-Date) - $cai).TotalDays; $ngayNk = $SoNgay; if ($script:CuNhat) { $ngayNk = [math]::Min($SoNgay, [int]((Get-Date) - $script:CuNhat).TotalDays) }
    $moi = ''; if ($ngayNk -lt 14) { $moi = "Nh&#7853;t k&#253; ch&#7881; c&#243; $ngayNk ng&#224;y (Windows c&#224;i ng&#224;y $($cai.ToString('dd/MM/yyyy')) ho&#7863;c nh&#7853;t k&#253; &#273;&#227; b&#7883; x&#243;a), n&#234;n l&#7895;i c&#361; c&#243; th&#7875; kh&#244;ng c&#242;n d&#7845;u v&#7871;t. C&#7847;n &#233;p t&#7843;i v&#224; d&#249;ng th&#7917; th&#234;m." ; if ($onMuc -eq 0) { $onMuc = -1 } }
    if ($script:NkLoi) { $onMuc = [math]::Max(-1, $onMuc - [int]($onMuc -eq 0)); $onLy += 'Kh&#244;ng &#273;&#7885;c &#273;&#432;&#7907;c nh&#7853;t k&#253; h&#7879; th&#7889;ng' }

    $tong = [double]($ram | Measure-Object Capacity -Sum).Sum; if (-not $tong) { $tong = [double]$cs.TotalPhysicalMemory }
    $dd = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }[[int]$ram[0].SMBIOSMemoryType]
    $ramMuc = 0; $ramLy = @(); try { $md = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results' } -MaxEvents 1 -ErrorAction Stop)[0]; if ($md) { if ($md.Id -in 1102, 1202) { $ramMuc = 2; $ramLy += "Windows Memory Diagnostic th&#7845;y RAM l&#7895;i ng&#224;y $($md.TimeCreated.ToString('dd/MM/yyyy'))" } else { $ramLy += "Windows Memory Diagnostic ng&#224;y $($md.TimeCreated.ToString('dd/MM/yyyy')): kh&#244;ng th&#7845;y l&#7895;i" } } } catch {}
    $dr = @($dumpMoi | Where-Object { $_.Ma -in '0x1A', '0x4E', '0x12B' }); if ($dr.Count) { $ramMuc = [math]::Max($ramMuc, 1); $ramLy += "$($dr.Count) l&#7847;n m&#224;n h&#236;nh xanh nghi do RAM: n&#234;n ch&#7841;y MemTest86" }
    $ramPhu = "$dd $($ram[0].Speed) MHz, $($ram.Count) thanh"; if ($khe -ge $ram.Count -and $khe -le 8) { $ramPhu += " / $khe khe" }
    $tbMuc = 0; if ($thieu.Count) { $tbMuc = 1 }

    $nhom = @(@('&#7892; c&#7913;ng', $oMuc, $oLy), @('Pin', $pin.Muc, $pin.Ly), @('VGA', $vgaMuc, $vgaLy), @('&#272;&#7897; &#7893;n &#273;&#7883;nh', $onMuc, $onLy), @('RAM', $ramMuc, @($ramLy | Where-Object { $ramMuc -gt 0 })), @('Driver', $tbMuc, @($thieu | Select-Object -First 5 | ForEach-Object { "$(MaH $_.Name): ch&#432;a c&#243; driver ho&#7863;c l&#7895;i (m&#227; $($_.ConfigManagerErrorCode))" })))
    $diem = 100; $tru = @(); foreach ($n in $nhom) { $t = 0; if ($n[1] -eq 2) { $t = 30 } elseif ($n[1] -eq 1) { $t = 8 }; if ($t) { $diem -= $t; $tru += "$($n[0]) -$t" } }; $diem = [math]::Max(0, $diem)
    $chung = 0; if (@($nhom | Where-Object { $_[1] -eq 2 }).Count) { $chung = 2 } elseif (@($nhom | Where-Object { $_[1] -eq 1 }).Count) { $chung = 1 }
    $ket = @('Ch&#432;a th&#7845;y l&#7895;i ph&#7847;n c&#7913;ng', 'C&#243; &#273;i&#7875;m c&#7847;n ki&#7875;m tra th&#234;m', 'C&#243; l&#7895;i nghi&#234;m tr&#7885;ng, c&#7847;n x&#7917; l&#253;')[$chung]
    $van = @(foreach ($m in 2, 1) { foreach ($n in $nhom) { if ($n[1] -eq $m) { foreach ($l in $n[2]) { "<li class='l$m'><b>$($n[0])</b> $l</li>" } } } })
    if ($moi) { $van += "<li class='l1'><b>L&#432;u &#253;</b> $moi</li>" }
    if ($van.Count -eq 0) { $van = @("<li class='l0'>C&#225;c m&#7909;c &#273;&#7885;c &#273;&#432;&#7907;c &#273;&#7873;u b&#236;nh th&#432;&#7901;ng. V&#7851;n n&#234;n th&#7917; tay c&#225;c m&#7909;c &#7903; cu&#7889;i b&#225;o c&#225;o.</li>") }

    $b = New-Object Text.StringBuilder
    $sk = { param($s, $m) if ($null -ne $s) { "<div class='thanh v$m'><i style='width:$s%'></i></div>" } }
    [void]$b.Append("<h2>&#7892; c&#7913;ng</h2><div class='luoi'>")
    foreach ($d in $o) { $t = @('Ch&#432;a &#273;o &#273;&#432;&#7907;c', '', 'C&#7847;n ki&#7875;m tra', '&#7892; c&#243; l&#7895;i')[$d.Muc + 1]; if ($null -ne $d.SK) { $t = "S&#7913;c kh&#7887;e c&#242;n $($d.SK)%"; if ($d.Tinh) { $t += ' (&#432;&#7899;c t&#237;nh)' } } elseif ($d.Muc -eq 0) { $t = 'SMART b&#236;nh th&#432;&#7901;ng' }; [void]$b.Append("<div class='o v$($d.Muc)'><div class='dau'><span>$(MaH $d.Ten)</span>$(Nhan $d.Muc)</div><p class='to'>$t</p>$(& $sk $d.SK $d.Muc)<p class='mo'>$(MaH $d.Loai) $($d.Co), s&#7889; m&#225;y $(MaH $d.Seri)</p>$(Bang $d.Dong)$(DanhSach $d.Ly)</div>") }
    [void]$b.Append("</div>$(if ($o.Count -eq 0) { '<p>Kh&#244;ng th&#7845;y &#7893; c&#7913;ng g&#7855;n trong.</p>' })<h2>Pin v&#224; VGA</h2><div class='luoi'><div class='o v$($pin.Muc)'><div class='dau'><span>Pin</span>$(if ($pin.Co -or $laptop) { Nhan $pin.Muc })</div><p class='to'>$($pin.To)</p>$(& $sk $pin.SK $pin.Muc)$(Bang $pin.Dong)$(DanhSach $pin.Ly)</div>")
    foreach ($g in $vga) { [void]$b.Append("<div class='o v$($g.Muc)'><div class='dau'><span>VGA</span>$(Nhan $g.Muc)</div><p class='to'>$(MaH $g.Ten)</p>$(Bang $g.Dong)$(DanhSach $g.Ly)</div>") }
    [void]$b.Append("</div><h2>Nh&#7853;t k&#253; l&#7895;i Windows, $SoNgay ng&#224;y g&#7847;n nh&#7845;t</h2>")
    if ($moi) { [void]$b.Append("<p class='luu'>$moi</p>") }
    if ($nk.Count) { [void]$b.Append("<div class='cuon'><table><thead><tr><th>L&#7895;i</th><th>S&#7889; l&#7847;n</th><th>G&#7847;n nh&#7845;t</th><th>&#221; ngh&#297;a</th><th></th></tr></thead><tbody>"); foreach ($n in @($nk | Sort-Object Muc -Descending)) { [void]$b.Append("<tr><td><b>$($n.Ten)</b><small>$(MaH $n.Tu)</small></td><td class='so'>$($n.So)</td><td>$($n.Luc.ToString('dd/MM/yyyy HH:mm'))</td><td>$($n.Y)<small>$(MaH $n.Vd)</small></td><td>$(if ($n.Muc) { Nhan $n.Muc } else { "<span class='nh m-1'>&#205;t, ch&#432;a &#273;&#225;ng lo</span>" })</td></tr>") }; [void]$b.Append('</tbody></table></div>') }
    else { [void]$b.Append('<p>Kh&#244;ng th&#7845;y l&#7895;i ph&#7847;n c&#7913;ng, m&#224;n h&#236;nh xanh, &#7893; c&#7913;ng hay VGA trong nh&#7853;t k&#253;.</p>') }
    if ($script:Khac.Count) { [void]$b.Append("<details><summary>L&#7895;i kh&#225;c c&#7911;a Windows, th&#432;&#7901;ng kh&#244;ng li&#234;n quan ph&#7847;n c&#7913;ng</summary><div class='cuon'><table><tbody>"); foreach ($k in $script:Khac) { [void]$b.Append("<tr><td>$(MaH $k.Ten)</td><td class='so'>$($k.So)</td><td><small>$(MaH $k.Vd)</small></td></tr>") }; [void]$b.Append('</tbody></table></div></details>') }
    [void]$b.Append('<h2>File dump</h2>')
    if ($dump.Count) { [void]$b.Append("<div class='cuon'><table><thead><tr><th>Th&#7901;i gian</th><th>M&#227; l&#7895;i</th><th>&#221; ngh&#297;a</th><th>Driver li&#234;n quan</th><th>File</th></tr></thead><tbody>"); foreach ($d in $dump) { [void]$b.Append("<tr><td>$($d.Luc.ToString('dd/MM/yyyy HH:mm'))</td><td><b>$($d.Ma)</b></td><td>$($d.Y)<small>$($d.Loai)</small></td><td>$(if ($d.Driver) { MaH $d.Driver } else { 'Kh&#244;ng x&#225;c &#273;&#7883;nh' })</td><td><small>$(MaH $d.Ten)</small></td></tr>") }; [void]$b.Append('</tbody></table></div>') }
    else { [void]$b.Append('<p>Kh&#244;ng c&#243; file dump n&#224;o.</p>') }
    $chitiet = @(@('S&#7889; m&#225;y', $bios.SerialNumber), @('BIOS', "$($bios.SMBIOSBIOSVersion) $(if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('dd/MM/yyyy') })"), @('Main', "$($bb.Manufacturer) $($bb.Product)"), @('Windows', "$($os.Caption) $($os.Version)"), @('Ng&#224;y c&#224;i Windows', $cai.ToString('dd/MM/yyyy')), @('Secure Boot', $sb))
    $i = 0; foreach ($r in $ram) { $i++; $chitiet += , @("RAM $i", "$([math]::Round($r.Capacity / 1GB)) GB, $($r.Speed) MHz, $("$($r.Manufacturer) $($r.PartNumber)".Trim())") }
    [void]$b.Append("<h2>C&#7845;u h&#236;nh</h2><div class='o'>$(Bang $chitiet)</div>")

    $oTen = @($o | ForEach-Object { $s = "$($_.Co)"; if ($null -ne $_.SK) { $s += " c&#242;n $($_.SK)%" }; $s }) -join ' + '; if (-not $oTen) { $oTen = 'Kh&#244;ng th&#7845;y' }
    $the = (The '&#7892; c&#7913;ng' $oTen "$($o.Count) &#7893; g&#7855;n trong" $oMuc) + (The 'Pin' $pin.To $(if ($pin.Co) { 'So v&#7899;i l&#250;c m&#7899;i' } elseif ($laptop) { 'Ki&#7875;m tra l&#7841;i pin' } else { 'M&#225;y b&#224;n' }) $pin.Muc) + (The 'VGA' (MaH (@($vga | ForEach-Object { $_.Ten }) -join ' + ')) "$($vga.Count) VGA" $vgaMuc) + (The '&#272;&#7897; &#7893;n &#273;&#7883;nh' "$soXanh l&#7847;n m&#224;n h&#236;nh xanh" "Trong $ngayNk ng&#224;y c&#243; nh&#7853;t k&#253;" $onMuc) + (The 'RAM' "$([math]::Round($tong / 1GB)) GB" (MaH $ramPhu) $ramMuc) + (The 'Driver' $(if ($thieu.Count) { "$($thieu.Count) thi&#7871;t b&#7883; l&#7895;i" } else { '&#272;&#7911; driver' }) "CPU $(MaH ("$($cpu.Name)" -replace '\((R|TM)\)|CPU', '' -replace '\s+', ' ').Trim()), $($cpu.NumberOfCores) nh&#226;n" $tbMuc)
    $thay = @{ '{{MAY}}' = (MaH $may); '{{SERI}}' = (MaH $bios.SerialNumber); '{{NGAY}}' = (Get-Date -Format 'HH:mm dd/MM/yyyy'); '{{DIEM}}' = "$diem"; '{{MUC}}' = "$chung"; '{{KET}}' = $ket; '{{TRU}}' = $(if ($tru.Count) { "100 &#273;i&#7875;m, tr&#7915;: $($tru -join ', ')" } else { 'Kh&#244;ng b&#7883; tr&#7915; &#273;i&#7875;m' }); '{{VAN}}' = ($van -join ''); '{{THE}}' = $the; '{{THAN}}' = $b.ToString() }
    $html = [regex]::Replace($Mau, '\{\{[A-Z]+\}\}', { param($m) $thay[$m.Value] })
    $ten = ("BaoCao_$($cs.Model)_$($bios.SerialNumber)_$(Get-Date -Format 'yyyyMMdd_HHmm')" -replace '[^A-Za-z0-9._-]+', '-') + '.html'
    $file = Join-Path ([Environment]::GetFolderPath('Desktop')) $ten
    [IO.File]::WriteAllText($file, $html, (New-Object Text.UTF8Encoding $false))
    Write-Host ''
    Log "KET QUA: $diem diem. O cung $($script:Chu[$oMuc + 1]), pin $($script:Chu[$pin.Muc + 1]), VGA $($script:Chu[$vgaMuc + 1]), do on dinh $($script:Chu[$onMuc + 1])." $(@('Green', 'Yellow', 'Red')[$chung])
    Log "Bao cao: $file"
    try { Start-Process $file } catch { Log 'Khong tu mo duoc trinh duyet, bam dup file bao cao tren Desktop.' 'Yellow' }
}
$script:Chu = @('chua du du lieu', 'tot', 'can chu y', 'NGUY HIEM'); $script:Khac = @(); $script:NkLoi = $false

function Wait-End {
    while ($true) {
        Write-Host ''
        Write-Host '  L roi Enter = kiem tra lai' -ForegroundColor Cyan
        Write-Host '  Enter       = tat cua so' -ForegroundColor Cyan
        $a = "$(Read-Host '  Chon')".Trim()
        if (-not $a) { return $false }
        if ($a -eq 'L') { return $true }
    }
}
do {
    try { Main } catch { Log "LOI: $($_.Exception.Message) (dong $($_.InvocationInfo.ScriptLineNumber))" 'Red'; Log 'Chup man hinh nay de kiem tra.' 'Cyan' }
} while (Wait-End)
if ($env:TD_CHILD -and $Host.Name -eq 'ConsoleHost') { exit }
}
# HienLe-END
