# Go nut "Hien le": tra lai file goc va xoa tac vu tu dong
$Utf8 = New-Object System.Text.UTF8Encoding $false
$mark = "/*sse-show-margins"
$files = @("app.js", "code.js", "app\controller\Print.js", "app\view\FileMenuPanels.js",
           "resources\css\app.css")

try { Unregister-ScheduledTask -TaskName "OnlyOffice HienLe" -Confirm:$false -ErrorAction Stop; Write-Host "Da xoa tac vu tu dong." } catch {}

foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
    if (-not $root) { continue }
    $main = Join-Path $root "ONLYOFFICE\DesktopEditors\editors\web-apps\apps\spreadsheeteditor\main"
    if (-not (Test-Path $main)) { continue }
    # Chi tra lai file .orig khi ban hien tai dang co ban va (tranh tra lai file cu sau khi ONLYOFFICE da cap nhat)
    $patched = $false
    foreach ($f in @("app.js", "code.js", "app\controller\Print.js")) {
        $p = Join-Path $main $f
        if ((Test-Path $p) -and ([IO.File]::ReadAllText($p, $Utf8).Contains($mark))) { $patched = $true }
    }
    $n = 0
    foreach ($f in $files) {
        $p = Join-Path $main $f
        if (Test-Path "$p.orig") {
            if ($patched) { Copy-Item "$p.orig" $p -Force; $n++ }
            Remove-Item "$p.orig" -Force
        }
    }
    Write-Host "Da khoi phuc $n file goc trong $main"
}

# Tra lai ban dich goc (chi khi file hien tai dang la ban Viet hoa cua HienLe)
foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
    if (-not $root) { continue }
    foreach ($ed in @("documenteditor", "presentationeditor", "spreadsheeteditor", "pdfeditor")) {
        foreach ($lang in @("vi", "en")) {
            $p = Join-Path $root "ONLYOFFICE\DesktopEditors\editors\web-apps\apps\$ed\main\locale\$lang.json"
            if (-not (Test-Path "$p.orig")) { continue }
            if ((Test-Path $p) -and [IO.File]::ReadAllText($p, $Utf8).Contains("HienLe.Locale.Version")) { Copy-Item "$p.orig" $p -Force }
            Remove-Item "$p.orig" -Force
        }
    }
}

# Go "Tuy chon dan": bo the script khoi index.html va xoa hienle-addon.js
foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
    if (-not $root) { continue }
    foreach ($ed in @("documenteditor", "presentationeditor", "spreadsheeteditor")) {
        $m = Join-Path $root "ONLYOFFICE\DesktopEditors\editors\web-apps\apps\$ed\main"
        if (-not (Test-Path $m)) { continue }
        foreach ($h in @(Get-ChildItem -Path $m -Filter "index*.html")) {
            $t = [IO.File]::ReadAllText($h.FullName, $Utf8)
            if ($t.Contains("hienle-addon.js")) {
                $t = $t.Replace('<script src="hienle-addon.js"></script>' + "`r`n", "").Replace('<script src="hienle-addon.js"></script>', "")
                [IO.File]::WriteAllText($h.FullName, $t, $Utf8)
            }
        }
        $js = Join-Path $m "hienle-addon.js"
        if (Test-Path $js) { Remove-Item $js -Force }
    }
}

$home2 = Join-Path $env:ProgramData "OnlyOfficeHienLe"
if (Test-Path $home2) { Remove-Item $home2 -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host "Xong. Mo lai ONLYOFFICE."
# HienLe-END
