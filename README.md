# OnlyOffice HienLe – Máy tính Tuấn Dương

Bộ cài bổ sung cho **ONLYOFFICE Desktop Editors** trên Windows (đã thử bản 9.4 và 10.0):

- Nút **Hiện lề** trong màn hình In: kéo lề trực tiếp như MS Office.
- Nút **Giữa ngang / Giữa dọc**: tự đưa bản in vào giữa tờ giấy.
- **3 nút chế độ xem** cạnh Thu phóng: Bình thường, Bố cục trang, Xem trước ngắt trang.
- **Tùy chọn dán** trong menu chuột phải như MS Office: Chỉ giá trị, Công thức, Hoán đổi hàng/cột, Chỉ định dạng, Dán liên kết, Dán đặc biệt… (Bảng tính); Giữ định dạng nguồn, Dán dạng ảnh, Chỉ giữ chữ (Văn bản, Trình chiếu).
- **Bảng tính**: nút Tăng/Giảm số thập phân không phụ thuộc ô đầu cột; nút **Tùy chọn kéo điền** sau khi kéo fill (Sao chép ô, Điền chuỗi, Chỉ điền định dạng, Điền không định dạng).
- Hàm **=VND(ô)** đọc số tiền thành chữ: `=VND(1250000)` → "Một triệu, hai trăm năm mươi nghìn đồng./."
- **Việt hoá** thêm khoảng 4.900 dòng cho Văn bản, Bảng tính, Trình chiếu, PDF.

## Cài nhanh bằng 1 lệnh

Mở **PowerShell** (bấm Start, gõ `powershell`, Enter), dán lệnh sau rồi Enter:

```powershell
irm https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/cai.ps1 | iex
```

Bấm **Yes** khi Windows hỏi quyền quản trị. Lệnh tự tải bản mới nhất, đóng ONLYOFFICE, cài đặt và bật tự cập nhật.

## Cài ONLYOFFICE từ đầu (máy mới)

```powershell
irm https://raw.githubusercontent.com/tuanduongpc-ui/onlyoffice-hienle/main/office.ps1 | iex
```

Tự tải và cài ONLYOFFICE bản mới nhất (nếu máy chưa có), cài bộ HienLe, chuyển giao diện sang **tiếng Việt**, rồi tạo 3 lối tắt **Word**, **Excel**, **Power Point** ra Desktop (mở văn bản, bảng tính, trình chiếu mới bằng ONLYOFFICE).

## Tự động cài driver còn thiếu (Windows 10 / 11)

```powershell
irm https://tuanduongpc.com/i/driver | iex
```

Windows 10 cũ (1709…) báo `Could not create SSL/TLS secure channel`: mở trình duyệt vào `tuanduongpc.com/i/tls` rồi làm theo, hoặc tải [TuanDuong.zip](https://github.com/tuanduongpc-ui/onlyoffice-hienle/raw/main/TuanDuong.zip), bấm đúp `TuanDuong.bat`. File này bật TLS 1.2 rồi mở menu.

Lệnh này mở **menu chính**. Gõ số rồi Enter, mỗi mục chạy trong **một cửa sổ riêng**, menu chính vẫn ở lại để chọn tiếp:

| Số | Việc | Lệnh riêng |
|---|---|---|
| 1 | Cấu hình Windows Update | `irm https://tuanduongpc.com/i/update \| iex` |
| 2 | Driver chính hãng: Enter = máy tính (Dell, HP, Lenovo…), P = máy in | `irm https://tuanduongpc.com/i/hang \| iex`, `irm https://tuanduongpc.com/i/inan \| iex` |
| 3 | Driver thiếu + cập nhật driver đang có + Wi-Fi, Bluetooth + audio | (chỉ có trong menu) |
| 4 | Chỉ Wi-Fi và Bluetooth; G = tạo gói driver Wi-Fi vào USB | `irm https://tuanduongpc.com/i/wifi \| iex`, `irm https://tuanduongpc.com/i/goiwifi \| iex` |
| 5 | Tinh chỉnh Windows 10/11 | `irm https://tuanduongpc.com/i/tinhchinh \| iex` |
| 6 | Cài phần mềm, gồm ONLYOFFICE | `irm https://tuanduongpc.com/i/tool \| iex` |
| 7 | Sửa lỗi máy in, cài driver máy in, tải và khôi phục 3 file Spooler | `irm https://tuanduongpc.com/i/mayin \| iex` |
| 8 | Sửa lỗi chia sẻ thư mục qua mạng LAN | `irm https://tuanduongpc.com/i/lan \| iex` |
| 9 | Tắt BitLocker / mã hóa ổ đĩa | `irm https://tuanduongpc.com/i/bitlocker \| iex` |
| 10 | Kiểm tra sức khỏe máy: ổ cứng, pin, VGA, nhật ký lỗi, file dump; xuất báo cáo HTML | `irm https://tuanduongpc.com/i/test \| iex` |

Mục 3: quét thiết bị thiếu driver, tải song song từ Microsoft Update Catalog (tra theo Hardware ID, kiểm tra mã băm), Windows Update chỉ chạy khi vẫn còn thiếu. Phần còn thiếu có liên kết hãng trong báo cáo trên Desktop. Cuối cùng cài driver và phần mềm audio (Dell, Lenovo, ASUS lấy bản của hãng).

Máy chưa có mạng: chép [TuDongCapNhatDriver.bat](TuDongCapNhatDriver.bat) và thư mục `Drivers` (driver đã giải nén) vào USB, đặt cạnh nhau rồi chạy file `.bat`.

## Driver audio và phần mềm quản lý audio (MaxxAudio, Realtek, Dolby…)

```powershell
irm https://tuanduongpc.com/i/audio | iex
```

Dell, Lenovo, ASUS: lấy driver audio từ hãng. Hãng khác: Windows Update rồi Catalog. Sau đó cài đúng ứng dụng mà driver của máy khai báo, từ Microsoft Store. Máy không có công nghệ đó thì không cài.

## Cập nhật Wi-Fi và Bluetooth mới nhất

```powershell
irm https://tuanduongpc.com/i/wifi | iex
```

## Gói driver Wi-Fi cho máy chưa có mạng

```powershell
irm https://tuanduongpc.com/i/goiwifi | iex
```

Chạy trên máy **có mạng**, chọn USB. Gói Intel lấy bản mới nhất từ trang Intel (bấm C để đồng ý giấy phép Intel; không đồng ý hoặc không tải được thì dùng bản của Microsoft). Các hãng khác tải từ Microsoft Update Catalog cho Windows 10 và 11 (Intel, Realtek, MediaTek, Qualcomm, từ Wi-Fi 5 tới Wi-Fi 7, và USB Wi-Fi Realtek), kiểm tra mã băm rồi giải nén vào thư mục `DriverWifi`. Cắm USB vào máy chưa có mạng, bấm đúp `CaiWifi.bat`. File `DanhSach.txt` ghi chip nào có driver. Chạy lại lệnh để làm mới gói.

## Driver chính hãng cho máy Dell (Windows 10 / 11)

```powershell
irm https://tuanduongpc.com/i/dell | iex
```

Khi có lỗi, công cụ ghi rõ nguyên nhân và cách xử lý trên màn hình và trong báo cáo. Xong việc, bấm **M** rồi Enter để quay lại menu, hoặc Enter để tắt cửa sổ (áp dụng cho mọi lệnh driver). Ưu tiên nguồn Dell. Cài xong mà còn thiết bị thiếu driver thì tự lấy tiếp từ Microsoft Update Catalog; riêng audio, phần mềm audio và touchpad chỉ dùng bản Dell. Lệnh mở bảng chọn gồm bản mới nhất của 6 nhóm: Audio, BIOS, Chipset, Mouse/Keyboard/Input, Network, Video. Driver ngoài 6 nhóm (vân tay/thẻ thông minh ControlVault, Intel RST…) chỉ hiện thêm khi máy đang thiếu đúng driver đó. Gói nên cài được tích sẵn; tích thêm hoặc bỏ bớt rồi bấm **Cai dat**. Mỗi gói đều được kiểm tra mã băm và chữ ký số của Dell trước khi cài. BIOS không bao giờ tích sẵn, chỉ cài khi cắm sạc, BitLocker tắt và bạn xác nhận. Báo cáo trên Desktop có link tải từng gói. Gói có trên trang web Dell mà catalog không có (Intel Chipset, NVIDIA MX250…) được khai báo trong `lib/dell-bosung.json`; gói không kèm mã băm thì chỉ cài khi chữ ký số Dell hợp lệ. Đã đối chiếu với trang Dell (riêng Windows 10 và 11): Latitude 3510, 3520, 3530, 5310, 5320, 5330, 5410, 5420, 5430, 5590; Latitude 5580 và Vostro 5391 (Windows 10).

## Driver chính hãng cho HP, Lenovo, ASUS, MSI, Gigabyte, Acer (Windows 10 / 11)

```powershell
irm https://tuanduongpc.com/i/hang | iex
```

Tự nhận hãng máy, kể cả máy lắp ráp (xem theo bo mạch chủ). Cũng có thể gọi theo tên hãng: `/i/hp`, `/i/lenovo`, `/i/asus`, `/i/msi`, `/i/gigabyte`, `/i/acer`.

| Hãng | Cách lấy driver |
|---|---|
| HP | Bảng chọn có ô tích như Dell, lấy từ catalog HP (máy doanh nghiệp: EliteBook, ProBook, ZBook, EliteDesk, ProDesk). HP không có thì bù từ Microsoft Update Catalog. Máy phổ thông (Pavilion, Victus, OMEN): bán tự động |
| Lenovo | Tự động, từ catalog Lenovo System Update |
| ASUS | Tự động, từ dữ liệu hỗ trợ của ASUS |
| MSI, Gigabyte, Acer | Bán tự động: mở trang hãng, bạn tải gói, file tự giải nén và cài driver khớp máy |

Cài xong, lệnh này tự lấy tiếp driver còn thiếu từ Microsoft Update Catalog; riêng driver audio và touchpad chỉ dùng bản của hãng. Máy Lenovo, ASUS, MSI, Gigabyte, Acer và HP phổ thông còn được cập nhật Wi-Fi, Bluetooth và phần mềm audio từ Microsoft Store. Không tự cập nhật BIOS. `lib/LSUClient-1.8.2.zip` là module [LSUClient](https://github.com/jantari/LSUClient) của jantari, giấy phép MIT.

## Sửa lỗi máy in

```powershell
irm https://tuanduongpc.com/i/mayin | iex
```

Tích mã lỗi đang gặp (Operation could not be completed, 0x0000011b, 0x00000709, 0x00000bcb…) theo cột Máy trạm, Máy chủ hoặc Cả 2 máy. Giá trị cũ được lưu lại, bấm **Hoàn tác** để trả về. Mục màu đỏ có giảm bảo mật, chỉ dùng khi cần.

Nút **Khôi phục Spooler (3 file + cấu hình)** kiểm tra dịch vụ, quyền, cổng in mặc định và 3 file hệ thống; chỉ sửa chỗ thiếu hoặc sai, không đụng tới máy in và driver đang dùng.

Nhóm **Máy in cắm thẳng vào máy này**: Canon 2900 báo Communication Error, không cài được driver máy in, lỗi 0x709 khi đặt máy in mặc định, nhận lệnh nhưng không in.

Ba file `spoolsv.exe`, `localspl.dll`, `win32spl.dll` tải từ máy chủ symbol của Microsoft (`msdl.microsoft.com`), chọn đúng bản theo số build của máy, đối chiếu SHA-256 và chữ ký Microsoft. Bảng tra phiên bản lấy từ dự án [Winbindex](https://github.com/m417z/winbindex).

## Cài driver máy in từ trang hãng

```powershell
irm https://tuanduongpc.com/i/inan | iex
```

Hoặc vào menu 2 rồi bấm **P**, hoặc bấm **Cài driver máy in** trong menu 7. Tự nhận máy in USB đang cắm; máy in mạng thì nhập địa chỉ IP.

| Hãng | Cách cài |
|---|---|
| HP | Tự tải từ `ftp.hp.com`: driver dùng chung cho máy hiểu PCL, gói riêng cho 1018/1020/1022, M1005, 103/107/108, M28–M31, M130fn/M132fn |
| Epson dòng L | Tự tải bộ cài đúng mã máy từ `download.ebz.epson.net` |
| Pantum | Tự tìm đúng mã máy trên trang Pantum rồi tải |
| Samsung | Tự tải Samsung Universal Print Driver từ `ftp.hp.com` |
| Canon, Brother | Mở đúng trang tải của mã máy, bạn đồng ý điều khoản rồi bấm tải; công cụ tự nhận file và cài tiếp |

Bộ cài phải có chữ ký số của hãng. File không ký chỉ được cài khi tải đúng từ máy chủ hãng và bạn đồng ý.

## Sửa lỗi chia sẻ mạng LAN

```powershell
irm https://tuanduongpc.com/i/lan | iex
```

| Lỗi | Chạy trên |
|---|---|
| An extended error has occurred | Máy truy cập |
| 0x800704f8 (chặn truy cập khách) | Máy truy cập |
| Blank Password Restriction | Máy chia sẻ |
| You do not have permission to access | Máy chia sẻ |
| This account is currently disabled | Máy chia sẻ |
| 0x80070035 The network path was not found | Cả 2 máy |

Cách an toàn nhất: trên máy chia sẻ chọn **Tạo tài khoản chia sẻ có mật khẩu**, trên máy truy cập chọn **Nhớ tài khoản để vào máy chia sẻ**. Mục màu đỏ có giảm bảo mật, chỉ dùng trong mạng nhà / cửa hàng và bị bỏ qua trên máy thuộc domain công ty. Giá trị cũ được lưu lại, bấm **Hoàn tác** để trả về.

## Tắt BitLocker / mã hóa ổ đĩa

```powershell
irm https://tuanduongpc.com/i/bitlocker | iex
```

Tắt mọi ổ hoặc chỉ ổ được chọn. Ổ đang mã hóa dở thì thử tắt thẳng trước; nếu Windows dừng giữa chừng thì tự cho mã hóa tiếp đến 100% rồi tắt. Việc này chạy ngầm bằng tác vụ `TuanDuong - Tat BitLocker`, đóng cửa sổ hay khởi động lại vẫn làm tiếp, xong thì tự xóa. Công cụ cũng chặn Windows tự bật mã hóa lại (bỏ chặn bằng lựa chọn **B**), hiện khóa khôi phục trước khi chạy, và không tắt trên máy do công ty / trường học quản lý.

## Tải phần mềm thông dụng (Zalo, Chrome, Zoom, TreeSize Free, WinRAR, Cốc Cốc, UltraViewer, EVKey, Update Time, CPU-Z, HWMonitor, DiskGenius Free, Hard Disk Sentinel, BatteryInfoView, .NET 3.5, Office Home & Business 2024, ONLYOFFICE)

```powershell
irm https://tuanduongpc.com/i/tool | iex
```

Tích phần mềm cần dùng rồi chọn **Tải và cài đặt** hoặc **Chỉ tải về Desktop**. Công cụ lấy bản mới nhất từ trang chính hãng và chỉ cài khi file có chữ ký số hợp lệ. TreeSize Free miễn phí cho cá nhân, dùng trong công ty cần mua bản quyền. WinRAR là bản dùng thử, hết hạn cần mua bản quyền.

Update Time tự chạy ngầm mỗi lần mở máy để chỉnh lại ngày giờ (lịch `TuanDuong - Update Time` trong Task Scheduler), chỉnh xong thì tự tắt.

EVKey được đặt trong `C:\Program Files\EvKey`, có biểu tượng ngoài Desktop và tự chạy cùng Windows bằng quyền admin. Chứng chỉ ký số của EVKey do tác giả tự tạo, nên công cụ đối chiếu dấu vân tay chứng chỉ trước khi cài.

CPU-Z và HWMonitor là bản portable: tải về chạy ngay, không cài, tắt chương trình thì tự xóa. Công cụ chỉ chạy khi gói khớp mã SHA-256 của hãng và mọi file chương trình bên trong đều có chữ ký hợp lệ của CPUID hoặc Microsoft.

DiskGenius Free (chia, tăng giảm phân vùng) cũng chạy ngay rồi tự xóa, lấy bản mới nhất từ diskgenius.com. Hãng không công bố mã SHA-256 nên công cụ đòi `DiskGenius.exe` phải có chữ ký của hãng và chặn mọi file bị sửa sau khi ký. Trước khi chạy có hỏi lại, vì chương trình sửa thẳng ổ cứng.

Test bàn phím: `irm https://tuanduongpc.com/i/phim | iex`, hoặc tích trong `i/tool`. Xanh = tốt, vàng = đang giữ hoặc kẹt, đỏ = nhảy đúp. Không cài gì, tắt là xong.

Hard Disk Sentinel (sức khỏe ổ cứng, bản dùng thử của hãng) và BatteryInfoView (độ chai pin laptop) cũng chạy ngay rồi tự xóa. HDSentinel phải có chữ ký của hãng; BatteryInfoView không có chữ ký số nên công cụ đối chiếu mã SHA-256 với kho winget của Microsoft.

Office Home & Business 2024 tải và cài bằng Office Deployment Tool của Microsoft (mã `HomeBusiness2024Retail`), chọn được tiếng Việt hoặc tiếng Anh. Công cụ không kích hoạt thay: cần key bản quyền, nhập ở [setup.office.com](https://setup.office.com). Nếu máy đang có Office khác, công cụ hỏi trước khi gỡ. Chọn **Chỉ tải về Desktop** để lấy trọn bộ chép vào USB.

## Tinh chỉnh Windows 10/11 sau khi cài

```powershell
irm https://tuanduongpc.com/i/tinhchinh | iex
```

Laptop đang dùng pin: còn 25% thì hiện bảng nhắc cắm sạc, còn 23% thì tự ngủ đông (Hibernate). Ngoài thiết lập pin của Windows còn có lịch tự kiểm tra 2 phút một lần, để vẫn có tác dụng khi đang mở toàn màn hình.

Hoặc bấm nút **Tinh chỉnh Windows** trong `i/tool`. Tích mục cần dùng rồi chọn **Áp dụng**. Giá trị cũ được lưu lại, chọn **Hoàn tác tất cả** để trả về như trước. Các mục ghi CẨN THẬN hoặc KHÔNG NÊN không được tích sẵn.

## Cấu hình Windows Update: chỉ driver và Microsoft Store

```powershell
irm https://tuanduongpc.com/i/update | iex
```

Chọn **1** để chặn bản vá và bản nâng cấp, vẫn cho phép driver và Store. Chọn **2** để khôi phục thiết lập cũ, **3** để xem trạng thái. Cần Windows 10 21H2 trở lên hoặc Windows 11; ổn định nhất trên bản Pro.

> Máy đã chọn 1 không còn nhận bản vá bảo mật. Nên định kỳ chọn 2 để cập nhật rồi chặn lại.

## Tải về

**[⬇ Tải OnlyOffice-HienLe.zip (bản mới nhất)](https://github.com/tuanduongpc-ui/onlyoffice-hienle/releases/latest/download/OnlyOffice-HienLe.zip)**

1. Giải nén.
2. Chuột phải `CAI DAT.bat` → **Run as administrator** (ONLYOFFICE đang mở sẽ bị đóng, nhớ lưu file).
3. Thấy chữ **XONG** là được.

## Tự động cập nhật

Sau khi cài, máy có tác vụ **"OnlyOffice HienLe"** (Task Scheduler). Mỗi lần bật máy, đăng nhập và 12h trưa hằng ngày nó:

1. Tải `package/version.json` từ kho này. Nếu số phiên bản lớn hơn bản đang có, tải bản mới về `C:\ProgramData\OnlyOfficeHienLe`.
2. Chèn lại các tính năng nếu ONLYOFFICE vừa cập nhật làm mất.

Không có mạng thì bỏ qua, dùng tiếp bản đang có. Nhật ký: `C:\ProgramData\OnlyOfficeHienLe\log.txt`.

Gỡ bỏ: chuột phải `GO CAI DAT.bat` → Run as administrator.

## Phát hành bản mới (cho người quản lý kho)

1. Sửa mã trong `src/` rồi chạy `python3 src/build_spec.py` (ghi ra `package/spec.json`).
   Khi đổi mã chèn, tăng `MARK` (vd. `v5` → `v6`) và thêm mark cũ vào `legacy_marks`; khi đổi bản dịch, tăng `locale_version`.
2. Tăng số trong `package/version.json`.
3. Đẩy lên nhánh `main`. GitHub Actions tự đóng gói zip và tạo Release; các máy đã cài tự nhận bản mới.

> Sửa tùy chọn dán: chỉ cần sửa `package/hienle-addon.js` và tăng `version.json`, không phải đổi `MARK`.

> File `install.ps1` và `uninstall.ps1` phải kết thúc bằng dòng `# HienLe-END` (dùng để kiểm tra tải về đủ).
