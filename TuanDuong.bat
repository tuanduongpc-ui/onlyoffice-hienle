@echo off
title May tinh Tuan Duong
fltmc >nul 2>&1
if not errorlevel 1 goto chay
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Start-Process -FilePath $env:SELF -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
if errorlevel 1 (
    echo Can bam Yes de chay quyen Administrator.
    pause
)
exit /b

:chay
echo Dang bat TLS 1.2...
set LOI=0
reg add "HKLM\SOFTWARE\Microsoft\.NETFramework\v4.0.30319" /v SchUseStrongCrypto /t REG_DWORD /d 1 /f >nul || set LOI=1
if exist "%SystemRoot%\SysWOW64" reg add "HKLM\SOFTWARE\WOW6432Node\Microsoft\.NETFramework\v4.0.30319" /v SchUseStrongCrypto /t REG_DWORD /d 1 /f >nul || set LOI=1
if "%LOI%"=="0" (echo Da bat TLS 1.2.) else (echo Khong ghi duoc registry, chi bat tam cho lan nay.)
echo Dang mo menu...
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = 3072; try { $s = irm 'https://tuanduongpc.com/i/driver' -ErrorAction Stop } catch { Write-Host $_.Exception.Message -ForegroundColor Red; Write-Host 'Khong tai duoc. Kiem tra mang va ngay gio cua may.'; exit 1 }; $s | iex"
if errorlevel 1 pause
