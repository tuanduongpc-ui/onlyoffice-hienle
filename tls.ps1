# === BAT TLS 1.2 - May tinh Tuan Duong ===
# Cach 1: bam Ctrl+A, Ctrl+C o trang nay. Mo PowerShell (Admin), bam chuot phai de dan, roi Enter.
# Cach 2: tai file ve, bam dup de chay:
#         https://github.com/tuanduongpc-ui/onlyoffice-hienle/raw/main/TuanDuong.zip

[Net.ServicePointManager]::SecurityProtocol = 3072
reg add "HKLM\SOFTWARE\Microsoft\.NETFramework\v4.0.30319" /v SchUseStrongCrypto /t REG_DWORD /d 1 /f
if ([Environment]::Is64BitOperatingSystem) { reg add "HKLM\SOFTWARE\WOW6432Node\Microsoft\.NETFramework\v4.0.30319" /v SchUseStrongCrypto /t REG_DWORD /d 1 /f }
irm https://tuanduongpc.com/i/driver | iex
