# Nut "Hien le" cho ONLYOFFICE Spreadsheet - bo cai dung chung nhieu phien ban
# -Auto : chay ngam (tu cai lai sau khi ONLYOFFICE cap nhat), khong hien thong bao
param([switch]$Auto, [switch]$NoUpdate, [string]$Dst = "")
$ErrorActionPreference = "Stop"
$Home2 = Join-Path $env:ProgramData "OnlyOfficeHienLe"
$Utf8 = New-Object System.Text.UTF8Encoding $false
# Noi tai ban cap nhat (GitHub)
$UpdateBase = "https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/package/"
$UpdateFiles = @("install.ps1", "uninstall.ps1", "spec.json", "dict_vi.json", "hienle-addon.js", "version.json")

function Say([string]$msg) {
    if (-not $Auto) { Write-Host $msg }
    try {
        if (-not (Test-Path $Home2)) { New-Item -ItemType Directory -Path $Home2 | Out-Null }
        Add-Content -Path (Join-Path $Home2 "log.txt") -Value ((Get-Date -Format "yyyy-MM-dd HH:mm:ss") + "  " + $msg)
    } catch {}
}

function Find-MainDirs {
    if ($Dst) { return @($Dst) }
    $list = @()
    foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $root) { continue }
        $d = Join-Path $root "ONLYOFFICE\DesktopEditors\editors\web-apps\apps\spreadsheeteditor\main"
        if (Test-Path $d) { $list += $d }
    }
    return $list
}

function Read-Text([string]$path) { return [IO.File]::ReadAllText($path, $Utf8) }
function Write-Text([string]$path, [string]$text) { [IO.File]::WriteAllText($path, $text, $Utf8) }

function Patch-Dir([string]$main, $spec) {
    $all = @($spec.candidates.controller) + @($spec.candidates.view) | Select-Object -Unique
    $cache = @{}
    $legacy = $false
    foreach ($rel in $all) {
        $p = Join-Path $main $rel
        if (Test-Path $p) {
            $cache[$rel] = Read-Text $p
            if ($cache[$rel].Contains($spec.mark)) { return "already" }
            foreach ($lm in @($spec.legacy_marks)) { if ($cache[$rel].Contains($lm)) { $legacy = $true } }
        }
    }
    # Ban cu: tra lai file goc tu .orig roi va lai ban moi
    if ($legacy) {
        foreach ($rel in @($spec.backup_files)) {
            $p = Join-Path $main $rel
            if (Test-Path "$p.orig") { Copy-Item "$p.orig" $p -Force }
        }
        $cache = @{}
        foreach ($rel in $all) {
            $p = Join-Path $main $rel
            if (Test-Path $p) {
                $cache[$rel] = Read-Text $p
                foreach ($lm in @($spec.legacy_marks)) { if ($cache[$rel].Contains($lm)) { return "legacy-no-backup" } }
            }
        }
    }

    $out = @{}
    foreach ($role in @("controller", "view")) {
        $rules = @($spec.rules | Where-Object { $_.role -eq $role })
        $hit = 0
        foreach ($rel in @($spec.candidates.$role)) {
            if ($out.ContainsKey($rel)) { $t = $out[$rel] }
            elseif ($cache.ContainsKey($rel)) { $t = $cache[$rel] }
            else { continue }
            $ok = $true
            foreach ($r in $rules) {
                if ([regex]::Matches($t, $r.pattern).Count -ne 1) { $ok = $false; break }
            }
            if (-not $ok) { continue }
            foreach ($r in $rules) {
                $m = [regex]::Match($t, $r.pattern)
                $rep = $r.template.Replace("{{0}}", $m.Value)
                for ($i = 1; $i -lt $m.Groups.Count; $i++) {
                    $rep = $rep.Replace("{{" + $i + "}}", $m.Groups[$i].Value)
                }
                $t = $t.Substring(0, $m.Index) + $rep + $t.Substring($m.Index + $m.Length)
            }
            $out[$rel] = $t
            $hit++
        }
        if ($hit -eq 0) { return "nomatch-$role" }
    }

    foreach ($rel in $out.Keys) {
        $p = Join-Path $main $rel
        Copy-Item $p "$p.orig" -Force
        Write-Text $p $out[$rel]
    }
    $css = Join-Path $main "resources\css\app.css"
    if (Test-Path $css) {
        Copy-Item $css "$css.orig" -Force
        [IO.File]::AppendAllText($css, $spec.css, $Utf8)
    }
    return "ok"
}


# ---------------- Viet hoa giao dien (Van ban, Trang tinh, Trinh chieu, PDF) ----------------
Add-Type -AssemblyName System.Web.Extensions
$Ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$Ser.MaxJsonLength = [int]::MaxValue
$Sent = "HienLe.Locale.Version"

function Esc-Json([string]$s) {
    if ($s -notmatch '[\\"\x00-\x1f]') { return $s }
    $ev = [System.Text.RegularExpressions.MatchEvaluator] {
        param($m)
        switch ($m.Value) {
            '\' { return '\\' }
            '"' { return '\"' }
            "`n" { return '\n' }
            "`r" { return '\r' }
            "`t" { return '\t' }
            default { return ('\u{0:x4}' -f [int][char]$m.Value) }
        }
    }
    return [regex]::Replace($s, '[\\"\x00-\x1f]', $ev)
}

function Merge-Locale([string]$path, $en, $overrides, $dict, [string]$ver) {
    if (-not (Test-Path $path)) { return "skip" }
    $cur = $Ser.DeserializeObject((Read-Text $path))
    if ($cur.ContainsKey($Sent) -and $cur[$Sent] -eq $ver) { return "same" }
    if (-not $cur.ContainsKey($Sent)) { Copy-Item $path "$path.orig" -Force }
    if ($dict -ne $null) {
        foreach ($k in @($en.Keys)) {
            $v = $en[$k]
            if (-not ($v -is [string])) { continue }
            if (((-not $cur.ContainsKey($k)) -or ($cur[$k] -ceq $v)) -and $dict.ContainsKey($v)) { $cur[$k] = $dict[$v] }
        }
    }
    if ($overrides -ne $null) {
        foreach ($pr in $overrides.PSObject.Properties) { $cur[$pr.Name] = [string]$pr.Value }
    }
    $cur[$Sent] = $ver
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("{")
    $first = $true
    foreach ($k in $cur.Keys) {
        if (-not $first) { [void]$sb.Append(",") }
        $first = $false
        [void]$sb.Append('"').Append((Esc-Json $k)).Append('":"').Append((Esc-Json ([string]$cur[$k]))).Append('"')
    }
    [void]$sb.Append("}")
    Write-Text $path $sb.ToString()
    return "ok"
}

function Translate-Apps([string]$main, $spec) {
    $apps = Split-Path (Split-Path $main -Parent) -Parent
    $dictPath = Join-Path $PSScriptRoot "dict_vi.json"
    if (-not (Test-Path $dictPath)) { return "nodict" }
    $dict = $Ser.DeserializeObject((Read-Text $dictPath))
    $out = @()
    foreach ($ed in @("documenteditor", "presentationeditor", "spreadsheeteditor", "pdfeditor")) {
        $loc = Join-Path $apps "$ed\main\locale"
        $enp = Join-Path $loc "en.json"
        if (-not (Test-Path $enp)) { continue }
        $en = $Ser.DeserializeObject((Read-Text $enp))
        $ovVi = $null; $ovEn = $null
        if ($ed -eq "spreadsheeteditor") { $ovVi = $spec.strings.vi; $ovEn = $spec.strings.en }
        $r1 = Merge-Locale (Join-Path $loc "vi.json") $en $ovVi $dict $spec.locale_version
        if ($ovEn -ne $null) { [void](Merge-Locale $enp $en $ovEn $null $spec.locale_version) }
        $out += "$ed=$r1"
    }
    return ($out -join " ")
}


# ---------------- Addon (Tuy chon dan...) cho Van ban, Bang tinh, Trinh chieu ----------------
$AddonTag = '<script src="hienle-addon.js"></script>'
function Install-Addon([string]$main) {
    $apps = Split-Path (Split-Path $main -Parent) -Parent
    $src = Join-Path $PSScriptRoot "hienle-addon.js"
    if (-not (Test-Path $src)) { return "noaddon" }
    $code = Read-Text $src
    $out = @()
    foreach ($ed in @("documenteditor", "presentationeditor", "spreadsheeteditor")) {
        $m = Join-Path $apps "$ed\main"
        if (-not (Test-Path $m)) { continue }
        $dstJs = Join-Path $m "hienle-addon.js"
        if (-not (Test-Path $dstJs) -or ((Read-Text $dstJs) -ne $code)) { Write-Text $dstJs $code }
        $n = 0
        foreach ($h in @(Get-ChildItem -Path $m -Filter "index*.html" | Where-Object { $_.Name -notmatch "reporter" })) {
            $t = Read-Text $h.FullName
            if ($t.Contains("hienle-addon.js")) { $n++; continue }
            $i = $t.LastIndexOf("</body>")
            if ($i -lt 0) { continue }
            Write-Text $h.FullName ($t.Substring(0, $i) + $AddonTag + "`r`n" + $t.Substring($i))
            $n++
        }
        $out += "$ed=$n"
    }
    return ($out -join " ")
}

function Get-LocalVersion([string]$dir) {
    try { return [int]((ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $dir "version.json")))).version) } catch { return 0 }
}

# Tai ban moi tu GitHub ve ProgramData. Tra ve $true neu install.ps1 da doi (can chay lai ban moi).
function Update-FromGitHub {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    $wc = New-Object System.Net.WebClient
    $wc.Encoding = $Utf8
    $wc.Headers.Add("Cache-Control", "no-cache")
    $remoteText = $wc.DownloadString($UpdateBase + "version.json?t=" + [DateTime]::UtcNow.Ticks)
    $remote = [int]((ConvertFrom-Json $remoteText).version)
    $local = Get-LocalVersion $Home2
    if ($remote -le $local) { return $false }
    $tmp = Join-Path $Home2 "update.tmp"
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    New-Item -ItemType Directory -Path $tmp | Out-Null
    foreach ($f in $UpdateFiles) {
        $wc.DownloadFile($UpdateBase + $f + "?t=" + [DateTime]::UtcNow.Ticks, (Join-Path $tmp $f))
    }
    # Kiem tra file tai ve con nguyen ven truoc khi thay
    $null = ConvertFrom-Json (Read-Text (Join-Path $tmp "spec.json"))
    $null = $Ser.DeserializeObject((Read-Text (Join-Path $tmp "dict_vi.json")))
    if (-not (Read-Text (Join-Path $tmp "hienle-addon.js")).Contains("__hlAddon")) { throw "hienle-addon.js tai ve bi loi" }
    if ((Get-LocalVersion $tmp) -ne $remote) { throw "version.json khong khop" }
    foreach ($f in @("install.ps1", "uninstall.ps1")) {
        if (-not (Read-Text (Join-Path $tmp $f)).TrimEnd().EndsWith("# HienLe-" + "END")) { throw "$f tai ve bi thieu" }
    }
    $old = Read-Text (Join-Path $Home2 "install.ps1")
    $new = Read-Text (Join-Path $tmp "install.ps1")
    foreach ($f in $UpdateFiles) { Copy-Item (Join-Path $tmp $f) (Join-Path $Home2 $f) -Force }
    Remove-Item $tmp -Recurse -Force
    Say "Da cap nhat bo cai tu GitHub: phien ban $local -> $remote"
    return ($old -ne $new)
}

# Tai bu nhung file con thieu trong ProgramData (vd. ban cu tu cap nhat khong biet file moi)
function Repair-MissingFiles {
    $miss = @($UpdateFiles | Where-Object { -not (Test-Path (Join-Path $Home2 $_)) })
    if ($miss.Count -eq 0) { return }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    $wc = New-Object System.Net.WebClient
    foreach ($f in $miss) {
        $tmp = Join-Path $Home2 ($f + ".tmp")
        $wc.DownloadFile($UpdateBase + $f + "?t=" + [DateTime]::UtcNow.Ticks, $tmp)
        Move-Item $tmp (Join-Path $Home2 $f) -Force
        Say "Da tai bu file con thieu: $f"
    }
}

# ---------------- chay ----------------
# Chay ngam (-Auto) tu ProgramData: kiem tra ban moi tren GitHub truoc
if ($Auto -and ($PSScriptRoot -eq $Home2)) {
    try { Repair-MissingFiles } catch { Say ("Khong tai bu duoc file: " + $_.Exception.Message) }
}
if ($Auto -and -not $NoUpdate -and ($PSScriptRoot -eq $Home2)) {
    try {
        if (Update-FromGitHub) {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File (Join-Path $Home2 "install.ps1") -Auto -NoUpdate
            exit $LASTEXITCODE
        }
    } catch { Say ("Khong kiem tra duoc ban cap nhat: " + $_.Exception.Message) }
}
$specPath = Join-Path $PSScriptRoot "spec.json"
$spec = ConvertFrom-Json (Read-Text $specPath)

$dirs = Find-MainDirs
if ($dirs.Count -eq 0) {
    Say "Khong tim thay ONLYOFFICE Desktop Editors trong Program Files."
    exit 1
}

$exitCode = 0
foreach ($main in $dirs) {
    try { $r = Patch-Dir $main $spec } catch { $r = "error: " + $_.Exception.Message }
    try { $t = Translate-Apps $main $spec } catch { $t = "error: " + $_.Exception.Message }
    if ($t -match "ok") { Say "Viet hoa: $t" } elseif ($t -match "error") { Say "Viet hoa LOI: $t" }
    try { $ad = Install-Addon $main } catch { $ad = "error: " + $_.Exception.Message }
    if ($ad -match "error|noaddon") { Say "Tuy chon dan LOI: $ad" } elseif (-not $Auto) { Say "Tuy chon dan: $ad" }
    switch -Wildcard ($r) {
        "ok"       { Say "XONG: da them nut 'Hien le' vao $main" }
        "already"  { if (-not $Auto) { Say "Da co nut 'Hien le' san trong $main" } }
        "nomatch*" { Say "Phien ban ONLYOFFICE nay da thay doi ma nguon ($r). Chua sua gi: $main"; $exitCode = 2 }
        default    { Say "LOI ($main): $r"; $exitCode = 3 }
    }
}

# Lan cai dau (khong phai -Auto): chep bo cai vao ProgramData va tao tac vu tu cai lai
if (-not $Auto) {
    try {
        if (-not (Test-Path $Home2)) { New-Item -ItemType Directory -Path $Home2 | Out-Null }
        foreach ($f in $UpdateFiles) {
            $src = Join-Path $PSScriptRoot $f
            $dst = Join-Path $Home2 $f
            if ($src -ne $dst) { Copy-Item $src $dst -Force }
        }
        $ps = Join-Path $Home2 "install.ps1"
        $action = New-ScheduledTaskAction -Execute "powershell.exe" `
            -Argument ("-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"" + $ps + "`" -Auto")
        $daily = New-ScheduledTaskTrigger -Daily -At "12:00"
        $triggers = @((New-ScheduledTaskTrigger -AtLogOn), (New-ScheduledTaskTrigger -AtStartup), $daily)
        $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable:$false
        $principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
        Register-ScheduledTask -TaskName "OnlyOffice HienLe" -Action $action -Trigger $triggers `
            -Principal $principal -Settings $settings -Force | Out-Null
        Write-Host "Da bat tu dong: cai lai sau khi ONLYOFFICE cap nhat va tai ban moi tu GitHub (khi bat may, dang nhap, 12h trua hang ngay)."
    } catch {
        Write-Host ("Khong tao duoc tac vu tu dong: " + $_.Exception.Message)
    }
    Write-Host "Mo lai ONLYOFFICE -> File -> In de dung nut 'Hien le'."
}
exit $exitCode
# HienLe-END
