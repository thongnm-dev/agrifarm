# AgriFarm -- Wireframe UI/UX cho Flutter

**Phiên bản:** 1.3 (2026-12-14)\
**Trạng thái:** Wireframe chức năng độ chi tiết thấp (v1.1 sau review thiết kế; v1.2 và v1.3 cập nhật theo layout màn hình ngày 2026-12-10 và 2026-12-14)\
**Nền tảng:** Flutter Android / iOS\
**Sản phẩm:** Quản lý nhiều vườn sầu riêng\
**Tài liệu đi kèm:** ADR.md v1.1 (ADR-016 đồng bộ, ADR-017 hạch toán và tồn kho, ADR-018 nguồn chuẩn)

## 0. Ghi chú phiên bản

### 0.00 Quyết định của chủ sản phẩm ngày 2026-12-14 **[ĐÃ CHỐT]**

| # | Câu hỏi | Trả lời | Ảnh hưởng trong tài liệu |
| --- | --- | --- | --- |
| 1 | Có IoT ngay từ giai đoạn 1 không? | **Làm luôn** | Ô 4 thanh điều hướng là **IoT** từ Phase 1. Giám sát cảm biến (WF-13, trước là Phase 3) chuyển lên **Phase 1c**. Nhật ký chuyển thành chip trên Tổng quan và tab trong chi tiết vườn (mục 2). **Điều khiển tưới (WF-14, trước là Phase 4) cũng chuyển lên Phase 1c** (chủ sản phẩm chọn 2026-12-14). |
| 2 | Trạng thái "Chuẩn bị" nghĩa là gì? | Chuẩn bị vào vụ hoặc chuẩn bị vào năm mới | Thêm trạng thái hiển thị **"Chuẩn bị"** (tính ra, không lưu) cho vườn đang hoạt động nhưng chưa có mùa vụ đang chạy (WF-03, ADR mục 3). |
| 3 | Đơn vị đo của vật tư | Tùy chủng loại mà đơn vị khác nhau | Đơn vị gốc của sản phẩm mặc định theo nhóm và dạng thuốc (WF-22); form hiển thị đúng đơn vị của sản phẩm. |

### 0.0 Thay đổi v1.3 (theo layout ngày 2026-12-14)

Ảnh layout lưu tại `design-v1.1/layouts-2026-12-14/`: hai ảnh gốc `M1.png`
(8 màn) và `M2.png` (6 màn), kèm ảnh cắt từng màn `M1-1-...png` đến
`M2-6-...png`. Ký hiệu thay đổi: **[SỬA v1.3]**, **[MỚI v1.3]**,
**[GIẢ ĐỊNH v1.3]**.

| Layout | Màn hình | Áp dụng vào | Phase |
| --- | --- | --- | --- |
| M2-1 | Tổng quan (thẻ vườn, chip, thông tin vườn, giai đoạn, hoạt động gần đây) | WF-02, khớp v1.2, không đổi | 1a |
| M1-2, M2-2 | Danh sách vườn | WF-03, bổ sung | 1a |
| M1-1, M2-3 | Chi tiết vườn | WF-05, bổ sung khối sản lượng | 1a |
| M1-3 | Tổng quan vườn A (tài chính theo kỳ) | WF-05 tab Tài chính | 1a |
| M1-4, M2-4 | Nhật ký chăm sóc | **WF-25 mới** (tab Nhật ký) | 1a |
| M1-5 | Ghi nhận hoạt động | WF-07, đổi bố cục | 1a |
| M1-8 | Báo cáo tài chính | **WF-26 mới** (từ Thu chi) | 1a (một phần 1b) |
| M1-7, M2-6 | Dự báo thời tiết | WF-15 | 2 |
| M2-5 | Theo dõi cảm biến | WF-13 | 3 |
| M1-6 | IoT & Tưới tự động | WF-13 (đầu trang) + WF-14 | 3–4 |

| Hạng mục | Thay đổi v1.3 |
| --- | --- |
| Màn mới | WF-25 Nhật ký chăm sóc, WF-26 Báo cáo tài chính. |
| Form hoạt động | WF-07 dùng bố cục M1-5 (tab loại hoạt động, danh sách sản phẩm có thành tiền, nhân công, tổng chi phí), giữ các quy tắc kho và bản nháp/xác nhận của v1.1. |
| Chi tiết vườn | Thêm khối sản lượng mùa vụ (năng suất TB kg/cây, tổng sản lượng, doanh thu) theo M2-3, hiện khi mùa vụ đã có thu hoạch. |
| IoT / thời tiết | WF-13, WF-14, WF-15 được vẽ lại theo layout; vẫn ở Phase 2–4. |
| Thanh điều hướng | Không đổi so với v1.2. Layout mới vẫn vẽ ô 4 là IoT, ô 5 là "Cài đặt" (M1) hoặc "Khác" (M2); xem câu hỏi L-3 và L-9 ở mục 10. |
| Số liệu mẫu | Các layout lệch số liệu với nhau (xem L-12); tài liệu dùng một bộ số thống nhất. |

### 0.1 Thay đổi v1.2 (theo layout ngày 2026-12-10)

Ảnh layout lưu tại `design-v1.1/layouts-2026-12-10/`:

| Tệp | Nội dung | Cách dùng trong v1.2 |
| --- | --- | --- |
| L1-tong-quan.png | Tổng quan (vườn đang chọn, thống kê nhanh, công việc sắp tới) | Định hướng hình ảnh cho **WF-02** |
| L2-danh-sach-vuon.png | Danh sách vườn dạng card có ảnh | Định hướng hình ảnh cho **WF-03** |
| L3-tong-quan-theo-vuon.png | Tổng quan theo vườn (trang trại, vườn, tab, biểu đồ 6 tháng, hoạt động gần đây) | Định hướng hình ảnh cho **WF-05** |
| L4-vuon-cua-toi-khac-phong-cach.png | "Vườn của tôi", nút Quét ở giữa, tab Nông sản / Chăm sóc / Quản lý | **Chưa áp dụng.** Câu hỏi mở, xem mục 10 |
| L0-mockup-goc.png | Mockup 9 màn ban đầu | Được thay bằng L1–L3 cho các màn tương ứng |

Ký hiệu thay đổi của v1.2: **[SỬA v1.2]**, **[MỚI v1.2]**,
**[GIẢ ĐỊNH v1.2]** (lựa chọn do người soạn đưa ra, chờ chủ sản phẩm
xác nhận). Các ký hiệu không có "v1.2" là của bản v1.1.

| Hạng mục | Thay đổi v1.2 |
| --- | --- |
| Nguồn chuẩn | Layout L1–L3 thay mockup làm định hướng hình ảnh cho Tổng quan, Danh sách vườn và Chi tiết vườn. Wireframe + ADR vẫn là nguồn chuẩn về chức năng và phạm vi phase (ADR-018). |
| Điều hướng | Thứ tự theo layout: Tổng quan / Vườn / Thu chi / **[ô 4]** / Cài đặt. Ô 4 là **Nhật ký** ở Phase 1–2 và chuyển thành **IoT** từ Phase 3. Tab "Khác" đổi tên thành "Cài đặt". |
| Nút ghi nhanh | Không còn chiếm ô giữa thanh điều hướng; thành nút nổi "+ Ghi nhận" ở góc phải dưới. |
| Tổng quan (WF-02) | Bố cục theo L1: thẻ phạm vi (trang trại hoặc vườn), hàng lối tắt, giai đoạn hiện tại, biểu đồ chi phí & doanh thu, hoạt động gần đây. Khối cảm biến/bơm/sức khỏe cây chỉ hiện khi có nguồn dữ liệu (theo phase). |
| Danh sách vườn (WF-03) | Card có ảnh theo L2. "Độ ẩm đất" thay bằng "Ghi gần nhất" ở Phase 1; "Lợi nhuận tháng" thay bằng "Chi phí mùa vụ". |
| Chi tiết vườn (WF-05) | Bố cục theo L3; năm tab: Tổng quan / Nhật ký / Mùa vụ / Tài chính / Thu hoạch. |
| Dữ liệu theo phase | Thời tiết (nhiệt độ, độ ẩm không khí, khả năng mưa) từ Phase 2; độ ẩm đất từ Phase 3; trạng thái bơm từ Phase 4; "Sức khỏe cây" chưa có nguồn, chưa đưa vào phase nào. |
| Biểu đồ chi phí | Chi phí = vật tư đã xuất dùng + nhân công + chi phí khác, chỉ bản ghi đã xác nhận; không tính tiền mua nhập kho (ADR-017). |
| Dữ liệu mới | Ảnh đại diện vườn; ngày dự kiến kết thúc của giai đoạn (ADR mục 3). |

### 0.2 Thay đổi v1.1

Ký hiệu: **[MỚI]** thêm mới, **[SỬA]** đã sửa, **[GIẢ ĐỊNH]** đề xuất đang
chờ chủ sản phẩm xác nhận (xem ADR.md mục 9), **[ĐÃ CHỐT]** đã được xác
nhận.

| Hạng mục | Thay đổi |
| --- | --- |
| Nguồn chuẩn | Wireframe này + ADR là nguồn chuẩn cho Phase 1. Mockup chỉ là định hướng hình ảnh và phải vẽ lại cho khớp (ADR-018). |
| Điều hướng | Thanh điều hướng Phase 1: Tổng quan / Vườn / Nhật ký / Thu chi / Khác. Tab "Tưới" chỉ thêm từ Phase 3. Chữ "Thêm" chỉ dùng cho thao tác tạo mới. |
| Phạm vi Phase 1 | Bỏ khỏi màn hình Phase 1: tab Công nợ, cảnh báo IoT, "công việc đến hạn", tab IoT trong chi tiết vườn, nhà cung cấp trên sản phẩm. |
| Màn hình mới | WF-18 Trạng thái đồng bộ, WF-19 Form thu/chi, WF-20 Khu vực, WF-21 Onboarding, WF-22 Chi tiết sản phẩm, WF-23 Phiếu bán, WF-24 Nhập kho; WF-12 Kho vật tư có phác thảo và chuyển lên Phase 1a. |
| Vật tư **[ĐÃ CHỐT]** | Vật tư mua vào kho; mỗi hoạt động xuất kho và chi phí tính cho vườn. Tổng chi = chi phí đã ghi nhận, không phải tiền mua vật tư nhập kho. |
| Form nhật ký | Giá trị mặc định, áp dụng nhiều vườn, "Lặp lại lần trước", xuất kho, tính tổng thuốc từ nồng độ × lượng nước. |
| Thu hoạch | Phân loại cấu hình được; người mua và giá chuyển sang WF-23; cảnh báo thời gian cách ly. |
| Thu chi | Tổng chi = vật tư đã dùng + nhân công + chi phí khác; tiền mua nhập kho hiển thị riêng; bản nháp không tính vào tổng; ghi rõ kỳ so sánh. |
| Tưới | Tưới tự động theo giai đoạn, nút "Dừng tưới" (không phải dừng khẩn cấp), xác nhận phiên bản cấu hình, thời điểm của số đo, giới hạn theo ngày. |
| Từ ngữ | Dùng nhãn tiếng Việt thay cho "Block", "Zone", "IoT Monitoring". |

## 1. Nguyên tắc UX

-   Giao diện ưu tiên tiếng Việt, thuật ngữ nông nghiệp rõ ràng.
-   Vùng chạm lớn, luồng nhập liệu ngắn để dùng ngoài trời.
-   Luôn hiển thị nổi bật trang trại/vườn đang chọn.
-   Hỗ trợ nhập liệu offline và hiển thị rõ trạng thái đồng bộ.
-   Hiển thị tiền bằng VND và số lượng luôn kèm đơn vị.
-   Tách điều khiển tưới khỏi các thao tác ghi chép thường ngày.
-   Bắt buộc xác nhận khi chốt số liệu tài chính và khi điều khiển bơm.
-   **[MỚI]** Đọc được ngoài nắng: tương phản chữ tối thiểu 4,5:1, không
    dùng chữ xám nhạt trên nền trắng cho nhãn, kiểm thử với cỡ chữ hệ
    thống lớn.
-   **[MỚI]** Nút chính đặt ở nửa dưới màn hình, tối thiểu 48 dp, không
    dùng thao tác vuốt ẩn (tay ướt, đeo găng).
-   **[MỚI]** Mặc định thông minh: ngày = hôm nay; vườn, mùa vụ, khu vực,
    giai đoạn = lần dùng gần nhất. Mọi loại bản ghi đều có "Lặp lại lần
    trước".
-   **[MỚI]** Nhập tiền kiểu Việt: bàn phím số, tự chèn dấu chấm hàng
    nghìn, có phím "000", chấp nhận cách gõ tắt như "1,2tr".
-   **[MỚI]** Nhập bằng giọng nói cho ô ghi chú.
-   **[MỚI]** Chi phí tăng không bao giờ hiển thị bằng màu xanh "tốt"; dùng
    màu trung tính cho xu hướng chi phí.
-   **[MỚI]** Mọi phần trăm tăng/giảm phải ghi rõ so với kỳ nào.

## 2. Điều hướng chính

**[ĐÃ CHỐT 2026-12-14]** Thanh điều hướng dưới cố định, năm mục, đúng
theo layout, áp dụng **từ Phase 1**:

| Ô | Mục | Nội dung |
| --- | --- | --- |
| 1 | **Tổng quan** | Dashboard (WF-02) |
| 2 | **Vườn** | Danh sách và chi tiết vườn (WF-03, WF-05) |
| 3 | **Thu chi** | Chi phí, doanh thu, báo cáo (WF-10, WF-26) |
| 4 | **IoT** | Cảm biến và thiết bị (WF-13); điều khiển tưới (WF-14) khi có |
| 5 | **Cài đặt** | Kho vật tư, sản phẩm, thông báo, đồng bộ, cài đặt ứng dụng (WF-17) |

- **Nhật ký chăm sóc (WF-25)** không còn là tab chính. Lối vào: chip
  "Nhật ký" trên Tổng quan (như layout L1/M2-1), tab Nhật ký trong chi tiết
  vườn, "Xem tất cả" ở khối Hoạt động gần đây, và nút "+ Ghi nhận". Vì
  ghi nhật ký là việc dùng nhiều nhất, chip Nhật ký luôn đứng đầu hàng
  chip của Tổng quan **[GIẢ ĐỊNH]**.
- **Trang trại chưa có thiết bị:** tab IoT không để trống mà hiển thị màn
  "Kết nối thiết bị" (giới thiệu ngắn, các bước lắp cảm biến, nút "Thêm
  thiết bị", liên hệ hỗ trợ). Không hiển thị số đo mẫu.
- **[SỬA v1.2]** Ô 5 đổi tên từ "Khác" thành **"Cài đặt"** cho khớp
  layout. Màn này chia hai nhóm: "Kho và danh mục" (Kho vật tư, Danh mục
  sản phẩm, Nhập kho) ở trên, "Ứng dụng" (tài khoản, đồng bộ, thông báo,
  ...) ở dưới. Kho vật tư cũng có lối vào từ Thu chi.
- Chữ **"Thêm"** chỉ dùng cho thao tác tạo mới ("+ Thêm vườn").

**[SỬA v1.2]** Nút ghi nhanh vẫn **bắt buộc**, nhưng không còn nằm giữa
thanh điều hướng (layout không có ô đó). Nút nổi **"+ Ghi nhận"** đặt ở góc
phải dưới, ngay trên thanh điều hướng, hiển thị ở Tổng quan, Vườn, Chi
tiết vườn, Nhật ký và Thu chi; ẩn khi đang ở form. Các lối tắt: Phun thuốc
· Bón phân · Xử lý gốc · Thu hoạch · Khoản thu/chi · Nhập kho · Lặp lại
lần trước. Khi đang ở chi tiết một vườn, vườn đó được điền sẵn.

**[SỬA v1.2]** Thanh trên cùng của các màn chính (theo layout): logo
AgriFarm, chỉ báo đồng bộ, chuông thông báo, ảnh đại diện (mở Tài khoản).
Chỉ báo đồng bộ **bắt buộc** dù layout chưa vẽ: "Đã đồng bộ", "3 chờ đồng
bộ", "Ngoại tuyến" hoặc "1 xung đột". Chạm vào sẽ mở WF-18. Số trên chuông
chỉ đếm thông báo có ở phase hiện tại (WF-16).

## 3. Danh sách màn hình

**[SỬA]** Thêm cột Phase; thêm các màn WF-18 đến WF-24.

| Mã | Màn hình | Mục đích | Phase |
| --- | --- | --- | --- |
| WF-01 | Đăng nhập | Đăng nhập bằng số điện thoại + mật khẩu; đặt lại qua OTP **[GIẢ ĐỊNH]** | 1a |
| WF-02 | Tổng quan (Dashboard) | Tổng quan trang trại hoặc vườn đang chọn: giai đoạn, thu chi, hoạt động gần đây **[SỬA v1.2]** | 1a |
| WF-03 | Danh sách vườn | Card vườn có ảnh, giai đoạn, chi phí mùa vụ **[SỬA v1.2]** | 1a |
| WF-04 | Thêm/Sửa vườn | Hồ sơ vườn, GPS, mã số vùng trồng | 1a |
| WF-05 | Chi tiết vườn | Các tab Tổng quan, Nhật ký, Mùa vụ, Tài chính, Thu hoạch **[SỬA v1.2]** | 1a |
| WF-06 | Mùa vụ | Mùa vụ và dòng thời gian giai đoạn (theo khu vực) | 1a |
| WF-07 | Form hoạt động | Phun thuốc, bón phân, xử lý gốc và công việc khác | 1a |
| WF-08 | Chọn sản phẩm | Chọn sản phẩm từ kho, đơn vị | 1a |
| WF-09 | Form thu hoạch | Thu hái: phân loại và sản lượng | 1a |
| WF-10 | Thu chi | Chi phí, doanh thu, tiền mua nhập kho; báo cáo dòng tiền | 1a (báo cáo dòng tiền ở 1b) |
| WF-11 | Danh mục sản phẩm | Nhóm sản phẩm, đơn vị và lịch sử giá | 1a |
| WF-12 | Kho vật tư | Tồn kho, biến động, kiểm kê | **1a [SỬA]** |
| WF-13 | Giám sát cảm biến | Tình trạng thiết bị và số đo cảm biến | 3 |
| WF-14 | Chi tiết vùng tưới | Số đo, luật tưới và điều khiển thủ công | 4 |
| WF-15 | Thời tiết | Thời tiết hiện tại và dự báo theo vườn | 2 |
| WF-16 | Thông báo | Cảnh báo và nhắc việc | 1a (chỉ đồng bộ/hệ thống), 2+ |
| WF-17 | Cài đặt | Tab thứ 5: kho và danh mục, hồ sơ, đồng bộ, thiết lập ứng dụng **[SỬA v1.2]** | 1a |
| WF-18 **[MỚI]** | Trạng thái đồng bộ | Bản ghi đang chờ, lỗi và xung đột | 1a |
| WF-19 **[MỚI]** | Form thu/chi | Ghi khoản chi không phải vật tư, hoặc khoản thu | 1a |
| WF-20 **[MỚI]** | Khu vực | Quản lý các khu vực của một vườn | 1a |
| WF-21 **[MỚI]** | Onboarding | Tạo trang trại và vườn đầu tiên | 1a |
| WF-22 **[MỚI]** | Chi tiết sản phẩm | Đơn vị, quy đổi, lịch sử giá, thông tin thuốc BVTV | 1a |
| WF-23 **[MỚI]** | Phiếu bán | Người mua, kiểu bán, tiền cọc, thanh toán | 1a |
| WF-24 **[MỚI]** | Nhập kho | Mua vật tư vào kho; tồn đầu kỳ | 1a |
| WF-25 **[MỚI v1.3]** | Nhật ký chăm sóc | Dòng thời gian mọi hoạt động, lọc theo loại/vườn/ngày | 1a |
| WF-26 **[MỚI v1.3]** | Báo cáo tài chính | Doanh thu, chi phí, lợi nhuận theo kỳ; cơ cấu chi phí theo danh mục | 1a (dòng tiền ở 1b) |

## 4. Wireframe độ chi tiết thấp

### WF-01 -- Đăng nhập

``` text
+----------------------------------+
|             AgriFarm             |
|       Quản lý vườn sầu riêng     |
|                                  |
|  Số điện thoại                   |
|  [____________________________]  |
|  Mật khẩu                        |
|  [____________________________]  |
|                                  |
|  [          ĐĂNG NHẬP          ] |
|                                  |
|  Quên mật khẩu? (gửi mã OTP)     |
|  Chưa có tài khoản? Đăng ký      |
+----------------------------------+
```

**[SỬA]** Số điện thoại + mật khẩu; OTP chỉ dùng để đặt lại mật khẩu
**[GIẢ ĐỊNH]**. Đăng ký dẫn tới WF-21 Onboarding. Giới hạn số lần đăng
nhập và gửi OTP. Màn đăng ký hiển thị chính sách quyền riêng tư và xin
đồng ý (Luật 91/2025/QH15).

### WF-02 -- Tổng quan (Dashboard) **[SỬA v1.2, theo L1]**

``` text
+----------------------------------+
| (ảnh nền vườn)                   |
| AgriFarm   [⟳ 3 chờ] [🔔2] [Ảnh]|
| Quản lý vườn sầu riêng thông minh|
| +------------------------------+ |
| | Trang trại Thành Phát      v | |
| | Tất cả vườn · 3 vườn         | |
| | 5,3 ha · 1.800 cây           | |
| +------------------------------+ |
| [Nhật ký] [Mùa vụ] [Thu chi] [Kho]|
|----------------------------------|
| THU CHI MÙA VỤ 2026        [Kỳ v]|
| Tổng thu         48.000.000đ     |
| Tổng chi         25.500.000đ     |
| Lợi nhuận        22.500.000đ     |
| ▲ 8% so với cùng kỳ vụ trước     |
| Mua nhập kho 12.500.000đ (riêng) |
| ⚠ 3 bản nháp chưa xác nhận   >   |
|----------------------------------|
| GIAI ĐOẠN HIỆN TẠI               |
| Vườn A · Nuôi trái · đến 15/01/27|
| Vườn B · Làm bông                |
| Vườn C · Nuôi trái   [Xem lịch >]|
|----------------------------------|
| CHI PHÍ & DOANH THU [6 tháng|Vụ] |
| ▮▮  ▮▮  ▮▮  ▮▮  ▮▮  ▮▮           |
| T7  T8  T9  T10 T11 T12          |
| ■ Chi phí (đã dùng) ■ Doanh thu  |
|----------------------------------|
| HOẠT ĐỘNG GẦN ĐÂY    [Xem tất cả]|
| Phun thuốc trừ sâu · A · 09/12  -850.000đ|
| Bón phân NPK · B · 08/12     -1.430.000đ|
| Bán sầu riêng · A · 05/12   +48.000.000đ|
|----------------------------------|
|                     [+ Ghi nhận] |
| Tổng quan | Vườn | Thu chi | IoT | Cài đặt |
+----------------------------------+
```

**Bố cục [SỬA v1.2]** (theo L1, kết hợp phần hoạt động gần đây của L3):

- **Thẻ phạm vi** thay cho bộ chọn vườn dạng ô chọn. Mặc định "Tất cả
  vườn" (tên trang trại, số vườn, tổng diện tích, tổng số cây). Chạm để
  chọn một vườn; khi đó thẻ hiển thị như L1 ("Vườn A · 1,5 ha · 500 cây ·
  Đang hoạt động") và mọi khối bên dưới lọc theo vườn đó. Lựa chọn được
  nhớ cho lần mở sau. Bộ chọn trang trại vẫn ẩn ở Phase 1 (một người dùng
  một trang trại).
- **Hàng lối tắt** **[GIẢ ĐỊNH v1.2]**: L1 có hàng chip "Tổng quan / Nhật
  ký / Mùa vụ / Tài chính / Thêm" giống tab của chi tiết vườn. Trên Tổng
  quan, hàng này là lối tắt (Nhật ký, Mùa vụ, Thu chi, Kho) chứ không phải
  tab, để tránh hai màn giống hệt nhau. Khi đang chọn một vườn, chạm vào
  lối tắt sẽ mở đúng tab đó trong WF-05.
- **Thu chi mùa vụ**: giữ nguyên quy tắc v1.1. Kỳ mặc định là mùa vụ hiện
  tại; có tuần, tháng, năm và tùy chọn. Mọi phần trăm ghi rõ kỳ so sánh.
- **Giai đoạn hiện tại**: khi chọn một vườn thì hiển thị thẻ lớn như L1
  ("Nuôi trái · Dự kiến kết thúc 15/01/2027 · Xem chi tiết" → WF-06). Khi
  "Tất cả vườn" thì hiển thị mỗi vườn một dòng. Nếu giai đoạn chưa có ngày
  dự kiến kết thúc thì hiển thị "Bắt đầu 02/11 · 38 ngày".
- **Biểu đồ chi phí & doanh thu**: cột theo tháng, 6 tháng gần nhất hoặc
  theo mùa vụ (L3). Không dùng biểu đồ đường 7 ngày của L1
  **[GIẢ ĐỊNH v1.2]**: doanh thu sầu riêng dồn vào vài lần bán mỗi vụ nên
  số theo ngày gần như luôn bằng 0 rồi nhảy vọt, khó đọc.
  - **[ĐÃ CHỐT, ADR-017]** Chi phí = vật tư **đã xuất dùng** + nhân công +
    chi phí khác, gom theo ngày phát sinh. Tiền mua vật tư nhập kho
    **không** nằm trong biểu đồ này.
  - Doanh thu = phiếu bán và khoản thu, gom theo ngày bán.
  - Chỉ tính bản ghi đã xác nhận.
  - Màu: chi phí cam, doanh thu xanh (theo layout). Không tô xanh cho chi
    phí. Chạm vào cột hiển thị số tiền chính xác.
- **Hoạt động gần đây**: lấy từ L3 (thay "Công việc sắp tới" của L1). Mỗi
  dòng có biểu tượng loại, tên, vườn, ngày và số tiền (chi phí đã ghi
  nhận màu trung tính có dấu "-", khoản thu màu xanh có dấu "+"). Dòng
  thu tiền đến từ phiếu bán (WF-23), không phải từ phiếu thu hoạch. "Xem
  tất cả" mở tab Nhật ký.

**Khối có theo phase [SỬA v1.2]** (L1 và L3 vẽ sẵn, nhưng Phase 1 chưa có
nguồn dữ liệu):

| Khối trong layout | Nguồn dữ liệu | Hiện từ |
| --- | --- | --- |
| Nhiệt độ, độ ẩm không khí, khả năng mưa | Nhà cung cấp thời tiết (ADR-013), ghi rõ giờ cập nhật | Phase 2 |
| "Công việc sắp tới" (L1) và nút "Ghi nhận" từ việc | Task / Reminder | Phase 2 |
| Độ ẩm đất (vòng tròn %), nhãn "Thấp"; nhiệt độ, độ ẩm KK đo tại vườn | Cảm biến ESP32 đã hiệu chuẩn, ghi rõ thời điểm đo | **Phase 1c [SỬA 2026-12-14]**, chỉ với vườn có thiết bị |
| Trạng thái bơm ("Đang tắt") | Trạng thái thiết bị đã xác nhận (ADR-009) | **Phase 1c [SỬA 2026-12-14]**, chỉ với vườn có bộ điều khiển bơm |
| "Sức khỏe cây 72%" (L3) | Chưa có nguồn và chưa có định nghĩa | Chưa xếp phase, xem mục 10 |

- Khi chưa có nguồn dữ liệu (chưa tới phase, hoặc vườn chưa có thiết bị),
  các khối này **ẩn hẳn**, không hiển thị ô trống, số giả hoặc "sắp ra
  mắt". Khi bật, khối "Tình trạng vườn" đặt ngay dưới hàng lối tắt
  như L1.
- Khối cảm biến chỉ hiện khi đã chọn một vườn có thiết bị; khi "Tất cả
  vườn" thì hiển thị số vườn cần chú ý.

**Giữ từ v1.1:** chỉ tính bản ghi đã xác nhận; bản nháp hiển thị thành
một dòng đếm riêng; giá thành/kg xuất hiện ở 1b, chỉ khi mùa vụ đã có sản
lượng.

### WF-03 -- Danh sách vườn **[SỬA v1.2, theo L2]**

``` text
+----------------------------------+
| (ảnh nền vườn)                   |
| Danh sách vườn                   |
| [🔍 Tìm kiếm vườn...]   [+ Thêm] |
|----------------------------------|
| [Ảnh] Vườn A   (Đang hoạt động) ⋮|
|       1,5 ha   500 cây           |
|       Trồng: 2022                |
| Ghi gần nhất | Giai đoạn | Chi phí vụ|
| Bón phân     | Nuôi trái | 18,5 tr  |
| 2 ngày trước |           |          |
|----------------------------------|
| [Ảnh] Vườn B   (Đang hoạt động) ⋮|
|       2,0 ha   700 cây           |
|       Trồng: 2021                |
| Phun thuốc   | Làm bông  | 12,1 tr  |
| Hôm nay      |           |          |
|----------------------------------|
| [Ảnh] Vườn C   (! Cần chú ý)    ⋮|
|       1,8 ha   600 cây           |
|       Trồng: 2023                |
| 2 bản nháp chưa xác nhận         |
| Bón phân     | Nuôi trái | 9,4 tr   |
|----------------------------------|
| Xem vườn đã lưu trữ (1)       >  |
|                     [+ Ghi nhận] |
| Tổng quan | Vườn | Thu chi | IoT | Cài đặt |
+----------------------------------+
```

**[SỬA v1.2]**

- Đây là tab gốc nên **không có nút quay lại** (L2 vẽ mũi tên quay lại).
- **Ảnh vườn**: lấy từ ảnh đại diện vườn (WF-04). Chưa có ảnh thì dùng ảnh
  minh họa mặc định. Ảnh được nén và lưu đệm để dùng offline.
- **Dòng chỉ số** (ba ô như L2):
  - Ô 1: L2 là "Độ ẩm đất". Phase 1–2 thay bằng **"Ghi gần nhất"** (loại
    hoạt động + thời gian), giúp chủ vườn thấy vườn nào lâu chưa chăm
    **[GIẢ ĐỊNH v1.2]**. Từ Phase 1c, vườn có cảm biến hiển thị lại độ ẩm
    đất kèm thời điểm đo; vườn không có cảm biến giữ "Ghi gần nhất".
  - Ô 2: **Giai đoạn** hiện tại (giữ như L2). Nếu các khu vực lệch giai
    đoạn thì hiển thị giai đoạn của đa số và ghi "+1 khu khác".
  - Ô 3: L2 là "Lợi nhuận tháng". Thay bằng **"Chi phí vụ"** (chi phí đã
    ghi nhận của mùa vụ hiện tại) **[GIẢ ĐỊNH v1.2]**. Lý do: sầu riêng chỉ
    có doanh thu vào mùa thu hoạch, nên lợi nhuận theo tháng gần như luôn
    âm và gây hiểu lầm. Sau khi mùa vụ có doanh thu, ô này đổi thành "Lãi
    vụ".
- **Huy hiệu trạng thái**:
  - Trạng thái vòng đời: **Đang hoạt động** (đổi tên từ "Đang canh tác"
    cho khớp layout), Tạm ngưng, Ngừng (lưu trữ). Vườn chỉ được lưu trữ,
    không bao giờ xóa cứng (ADR-016).
  - **"Cần chú ý"** (màu hổ phách, dấu "!") là cờ riêng, che huy hiệu vòng
    đời khi có, kèm một dòng lý do. Phase 1: có bản nháp chưa xác nhận
    hoặc xung đột đồng bộ của vườn đó. Phase 1b thêm cảnh báo thời gian
    cách ly; Phase 1c thêm cảnh báo cảm biến/thiết bị.
- **"Trồng: 2022"**: năm trồng sớm nhất trong các khu vực của vườn (WF-20),
  hoặc ngày trồng của vườn nếu chưa có khu vực.
- **Menu ⋮**: Sửa vườn, Quản lý khu vực, Tạm ngưng, Lưu trữ.
- **"Nhắc nhở hôm nay"** (khối cuối L2) là nhắc việc nên chỉ có từ Phase 2.
  Phase 1 không hiển thị khối này.
- Vườn đã lưu trữ được ẩn khỏi danh sách, xem qua dòng "Xem vườn đã lưu
  trữ". Bộ lọc chip của v1.1 được bỏ cho gọn; hiện lại khi trang trại có
  từ 6 vườn trở lên **[GIẢ ĐỊNH v1.2]**.
- Số liệu mẫu trong layout và tài liệu phải khớp nhau; v1.2 dùng số của
  layout (Vườn A = 1,5 ha, 500 cây).

**[SỬA v1.3] Theo layout M1-2 và M2-2:**

- M2-2 đặt tìm kiếm và bộ lọc thành biểu tượng ở thanh trên, nút "+ Thêm
  vườn" to ở cuối danh sách. Dùng cách này: nút tạo mới dễ chạm, ô tìm
  kiếm chỉ mở khi cần **[GIẢ ĐỊNH v1.3]**. Biểu tượng lọc mở bảng chọn
  trạng thái (Đang hoạt động / Tạm ngưng / Đã lưu trữ) và giai đoạn.
- Card có thêm dòng **"Giai đoạn: Nuôi trái"** dưới diện tích (M2-2); dòng
  chỉ số dưới cùng vẫn theo v1.2 ở Phase 1–2.
- Từ Phase 1c, với vườn có cảm biến, dòng chỉ số theo M2-2: độ ẩm đất, nhiệt độ (kèm thời điểm
  đo) và nhãn tình trạng ("Tốt" / "Cần theo dõi"). Nhãn tình trạng chỉ
  dựa trên ngưỡng cảm biến của vùng tưới, không phải "sức khỏe cây" (xem
  L-2).
- M1-2 và M1-1 hiển thị "Lợi nhuận" theo tháng; giữ quyết định v1.2 (L-6).
- **[ĐÃ CHỐT 2026-12-14] Trạng thái "Chuẩn bị"** (M2-2): vườn đang chuẩn
  bị vào vụ hoặc chuẩn bị sang năm mới. Đây là trạng thái **hiển thị**,
  tính ra từ dữ liệu, không phải trạng thái vòng đời lưu trong vườn:
  - Hiện khi vườn Đang hoạt động nhưng **không có mùa vụ đang chạy**: mùa
    vụ trước đã chốt mà chưa tạo mùa vụ mới, hoặc mùa vụ mới đã tạo nhưng
    ngày bắt đầu còn ở tương lai.
  - Huy hiệu màu hổ phách nhạt "Chuẩn bị", dòng giai đoạn ghi "Chưa vào
    vụ" và có nút **"Tạo mùa vụ"** (WF-06). Card vẫn hiển thị "Ghi gần
    nhất" và chi phí phát sinh từ khi chốt vụ trước.
  - Chi phí ghi trong thời gian "Chuẩn bị" tính cho mùa vụ kế tiếp khi
    được tạo; trước đó hiển thị là "Chi phí chưa gắn mùa vụ"
    **[GIẢ ĐỊNH]**.
  - Thứ tự ưu tiên huy hiệu: Cần chú ý > Chuẩn bị > Đang hoạt động.

### WF-04 -- Thêm/Sửa vườn

``` text
+----------------------------------+
| < Quay lại       Thêm vườn       |
| Tên vườn       [______________]  |
| Mã vườn        [______________]  |
| Mã số vùng trồng [____________]  |
| Diện tích      [______] [ha v]   |
| Tổng số cây    [______] cây      |
| Số cây cho trái [_____] cây      |
| Giống  (Ri6) (Dona) (Musang King)|
| Năm trồng      [______]          |
| Địa chỉ        [______________]  |
| Tọa độ GPS     [Lấy vị trí      ]|
| Ghi chú        [______________]  |
| Ảnh đại diện   [Chụp] [Chọn ảnh] |
|----------------------------------|
| [             LƯU              ] |
+----------------------------------+
```

**[SỬA]** Thêm "Mã số vùng trồng" (không bắt buộc) phục vụ truy xuất
nguồn gốc.

**[SỬA 2026-12-23, người dùng chốt]** Mỗi vườn chỉ có một khu vực, nên app
không tách khu vực nữa: giống, năm trồng, số cây nhập ngay ở màn này. Khi
đổi số cây, app hỏi lý do (cây chết, trồng dặm, bắt đầu cho trái, đếm lại)
và vẫn giữ lịch sử số cây. Phía sau, mỗi vườn có một `OrchardBlock` ngầm
tên "Cả vườn". Vườn cũ đang có từ hai khu trở lên vẫn hiện từng khu để sửa,
không gộp tự động.

**[MỚI v1.2]** Thêm "Ảnh đại diện" (không bắt buộc) để hiển thị trên card
WF-03 và thẻ vườn ở WF-02/WF-05. Ảnh được xóa EXIF và nén trước khi tải
lên (ADR mục 5).

### WF-05 -- Chi tiết vườn **[SỬA v1.2, theo L3]**

``` text
+----------------------------------+
| < (ảnh nền)  [⟳ Đã ĐB] [🔔] [...]|
| +------------------------------+ |
| | 📍 Trang trại Thành Phát     | |
| | Vườn A   (Đang hoạt động)    | |
| | 1,5 ha | 500 cây     [ảnh]   | |
| +------------------------------+ |
| [Tổng quan][Nhật ký][Mùa vụ]     |
| [Tài chính][Thu hoạch]           |
|==================================|
| TAB TỔNG QUAN                    |
| THU CHI MÙA VỤ 2026              |
| Chi phí đến nay  18.500.000đ     |
| Doanh thu        48.000.000đ     |
| Lãi vụ           29.500.000đ     |
|----------------------------------|
| GIAI ĐOẠN HIỆN TẠI   [Xem lịch >]|
| Nuôi trái                        |
| Dự kiến kết thúc: 15/01/2027     |
|----------------------------------|
| CHI PHÍ & DOANH THU (6 tháng)    |
| ▮▮  ▮▮  ▮▮  ▮▮  ▮▮  ▮▮           |
| T7  T8  T9  T10 T11 T12          |
|----------------------------------|
| HOẠT ĐỘNG GẦN ĐÂY    [Xem tất cả]|
| Phun thuốc trừ sâu 09/12 -850.000đ|
| Bón phân NPK      08/12 -1.430.000đ|
| Bán sầu riêng    05/12 +48.000.000đ|
|----------------------------------|
| KHU VỰC (3)             [Quản lý]|
| Khu 1 · Ri6 · 200 cây · Nuôi trái|
| Khu 2 · Monthong · 180 cây       |
|                     [+ Ghi nhận] |
+----------------------------------+
```

**[SỬA v1.2]**

- **Thẻ vườn** theo L3: tên trang trại, tên vườn, huy hiệu trạng thái,
  diện tích, số cây, ảnh đại diện. Nút "..." mở Sửa vườn, Khu vực, Lưu
  trữ.
- **Năm tab** (v1.1 có bốn) theo L3: **Tổng quan / Nhật ký / Mùa vụ / Tài
  chính / Thu hoạch**. Tab có thể cuộn ngang trên máy nhỏ.
  - **Nhật ký**: hoạt động chăm sóc (phun thuốc, bón phân, xử lý gốc,
    khác). Có bộ lọc loại; chọn "Tất cả" thì gồm cả thu hoạch.
  - **Mùa vụ**: WF-06.
  - **Tài chính**: WF-10 đã lọc theo vườn này.
  - **Thu hoạch** **[MỚI v1.2]**: các lần thu hoạch (WF-09) và phiếu bán
    (WF-23) của vườn, tổng kg theo phân loại, doanh thu và số còn phải
    thu. Tách riêng vì đây là phần chủ vườn xem nhiều nhất vào cuối vụ.
  - Tab **IoT** thêm cho vườn có thiết bị, từ Phase 1c **[SỬA 2026-12-14]**. L1 vẽ ô "Thêm v"
    ở vị trí thứ 5; v1.2 dùng "Thu hoạch" như L3 **[GIẢ ĐỊNH v1.2]**.
- **Tab Tổng quan** theo L3, Phase 1:
  - Khối "Tình trạng vườn hiện tại" của L3 (sức khỏe cây, độ ẩm đất, nhiệt
    độ, khả năng mưa) được thay bằng **Thu chi mùa vụ** ở Phase 1. Các chỉ
    số kia hiện theo bảng phase ở WF-02 và đặt lên đầu tab khi có.
  - **Giai đoạn hiện tại** có "Xem lịch" → WF-06.
  - **Biểu đồ chi phí & doanh thu 6 tháng**: cùng quy tắc với WF-02 (chi
    phí = vật tư đã xuất dùng cho vườn này + nhân công + chi phí khác của
    vườn; không tính tiền mua nhập kho; chỉ bản ghi đã xác nhận). Từ Phase
    1b có cộng phần chi phí chung được phân bổ, ghi rõ cơ sở phân bổ.
  - **Hoạt động gần đây** kèm số tiền như L3.
  - **Khu vực** (giữ từ v1.1) có liên kết tới WF-20.

**[SỬA v1.3] Theo layout M1-1, M2-3 và M1-3:**

- Thẻ vườn dạng ảnh lớn có tên, diện tích, số cây, trạng thái và nút sửa
  (M2-3). Nút sửa mở WF-04.
- Tên tab: M2-3 dùng "Timeline" và "Thu chi", M1-1 dùng "Nhật ký", "Tài
  chính", "IoT". Giữ năm tab tiếng Việt của v1.2: **Tổng quan / Nhật ký /
  Mùa vụ / Tài chính / Thu hoạch** (không dùng chữ "Timeline"); tab IoT
  thêm thành tab thứ 6 cho vườn có thiết bị (từ Phase 1c).
- **Khối sản lượng mùa vụ [MỚI v1.3]** (ba ô của M2-3), đặt đầu tab Tổng
  quan khi mùa vụ đã có ít nhất một lần thu hoạch:
  - **Năng suất TB** = tổng kg thu hoạch của mùa vụ / số cây đang cho trái
    của vườn (kg/cây). Số cây lấy từ khu vực (WF-20); cây chưa cho trái
    không tính **[GIẢ ĐỊNH v1.3]**.
  - **Tổng sản lượng** = tổng kg các phiếu thu hoạch đã xác nhận (hiển thị
    tấn khi ≥ 1.000 kg).
  - **Doanh thu** mùa vụ từ phiếu bán đã xác nhận.
  - Trước khi có thu hoạch, ba ô này là: Chi phí đến nay / Giai đoạn /
    Số ngày từ đầu vụ.
- **"Thống kê nhanh"** (M1-1: Chi phí tháng này, Doanh thu tháng này) được
  gộp vào khối Thu chi mùa vụ, có công tắc kỳ "Mùa vụ / Tháng này".
- Biểu đồ thu chi có bộ chọn kỳ "6 tháng" (M2-3), theo quy tắc WF-02.
- "Hoạt động nổi bật" (M2-3) hiển thị **3 hoạt động gần nhất** (không
  chọn theo chi phí hay ảnh, để người dùng dễ đoán) **[GIẢ ĐỊNH v1.3]**; "Xem tất cả" mở tab Nhật ký (WF-25 lọc theo vườn).
- **Tab Tài chính** theo M1-3 ("Tổng quan vườn A"):

``` text
+----------------------------------+
| [Mùa vụ] [Tháng này] [3 tháng] [1 năm]|
| +-------------+ +-------------+  |
| | Doanh thu   | | Chi phí     |  |
| | 28.000.000đ | | 12.500.000đ |  |
| | ▲12% so với | | ▲8% so với  |  |
| | tháng trước | | tháng trước |  |
| +-------------+ +-------------+  |
| Lợi nhuận        15.500.000đ     |
|----------------------------------|
| BIỂU ĐỒ THU CHI (cột theo tháng) |
|----------------------------------|
| CHI PHÍ THEO DANH MỤC            |
| Phân bón 45% · Thuốc BVTV 30% ...|
|----------------------------------|
| GIAO DỊCH                        |
| 09/12 Bón phân NPK 20 kg -500.000đ|
+----------------------------------+
```

  - Thêm lựa chọn kỳ **"Mùa vụ"** (mặc định) trước các kỳ của layout.
  - Phần trăm tăng/giảm phải ghi kỳ so sánh ("so với tháng trước", "so với
    cùng kỳ vụ trước"). Chi phí tăng dùng màu trung tính/cam, không dùng
    xanh; M1-3 tô chi phí đỏ, chấp nhận được.
  - Biểu đồ dùng dạng cột như v1.2 (L-7), không dùng dạng đường của M1-3.
  - Chi phí theo quy tắc ADR-017 (chỉ vật tư đã xuất dùng).

### WF-06 -- Mùa vụ / Dòng thời gian giai đoạn

``` text
+----------------------------------+
| < Vườn A       Mùa vụ 2026       |
| [ + Tạo mùa vụ ]  [Khu: Tất cả v]|
|----------------------------------|
| 01. Sau thu hoạch       [Hoàn tất]|
| 02. Phục hồi sinh trưởng [Hoàn tất]|
| 03. Chuẩn bị làm bông   [Đang làm]|
| 04. Kích thích ra hoa   [Chưa bắt đầu]|
| 05. Ra hoa              [Chưa bắt đầu]|
| 06. Đậu trái            [Chưa bắt đầu]|
| 07. Phát triển trái     [Chưa bắt đầu]|
| 08. Trước thu hoạch     [Chưa bắt đầu]|
| 09. Thu hoạch           [Chưa bắt đầu]|
|----------------------------------|
| Chọn giai đoạn để xem lịch sử,   |
| ngày bắt đầu/kết thúc và ghi chú.|
|----------------------------------|
| Sản lượng dự kiến [__]–[__] kg   |
| [Chốt mùa vụ]                    |
+----------------------------------+
```

Tên và thứ tự giai đoạn phải cấu hình được. Danh sách này là mẫu ghi
chép, không phải lịch nông học cố định.

**[SỬA]**

- Mùa vụ thuộc về vườn; giai đoạn có thể ghi theo khu vực (bộ lọc khu
  vực) **[GIẢ ĐỊNH]**.
- Chuyển giai đoạn được lưu thành sự kiện; nếu hai người ghi cùng một
  lần chuyển với ngày khác nhau thì hiển thị cả hai để xác nhận
  (ADR-016).
- Hoạt động (phun thuốc, bón phân) không bao giờ xuất hiện trên dòng thời
  gian này. Thanh "Làm bông → Phun thuốc → Bón phân → Thu hoạch" trong
  mockup phải được thay bằng danh sách giai đoạn này.
- Khoảng sản lượng dự kiến (tùy chọn), thay cho "Sản lượng dự kiến" trong
  mockup.
- **[MỚI v1.2]** Mỗi giai đoạn có "Ngày dự kiến kết thúc" (tùy chọn), để
  thẻ "Giai đoạn hiện tại" ở WF-02/WF-05 hiển thị "Dự kiến kết thúc" như
  layout. Ngày này do người dùng nhập, ứng dụng không tự tính.
- "Chốt mùa vụ" khóa sổ kỳ đó; điều chỉnh sau đó là bút toán điều chỉnh
  (ADR-017). Chỉ chủ vườn được chốt.

### WF-07 -- Form hoạt động **[SỬA v1.3, theo M1-5]**

``` text
+----------------------------------+
| < Ghi nhận hoạt động   [↻ Lặp lại]|
| [Phun thuốc] [Bón phân] [Xử lý gốc] [Khác v]|
|----------------------------------|
| Vườn & Mùa vụ                    |
| [Vườn A        v] [Vụ 2026-2027 v]|
|   + Thêm vườn (áp dụng nhiều vườn)|
| Ngày thực hiện      [📅 09/12/2026]|
| Giai đoạn: Nuôi trái (tự điền)   |
|----------------------------------|
| Sản phẩm sử dụng   [+ Thêm sản phẩm]|
| (💧) Actara 25WG          125.000đ 🗑|
|      Nồng độ 5 g/16 L · 400 L nước|
|      → 125 g · 1.000đ/g (BQ kho) |
|      Tồn sau: 375 g              |
| (🧴) Daconil 75WP         140.000đ 🗑|
|      0,5 kg · 280.000đ/kg (BQ kho)|
|----------------------------------|
| Đối tượng/bệnh [Rầy xanh_______] |
| Cách ly (PHI)   7 ngày (tự điền) |
| Nhân công  [1] công × [300.000đ] |
|                         300.000đ |
| Ghi chú  [Ghi chú thêm...] [🎤]  |
| Hình ảnh [📷 Chụp ảnh]           |
|----------------------------------|
| Tổng chi phí   565.000đ (tạm tính)|
| [Lưu nháp]    [ LƯU & XÁC NHẬN ] |
+----------------------------------+
```

**[SỬA v1.3] Theo layout M1-5:**

- **Loại hoạt động thành hàng tab** (Phun thuốc / Bón phân / Xử lý gốc)
  thay cho ô chọn. Thêm mục **"Khác v"** mở các loại còn lại (Chuẩn bị làm
  bông, Kích thích ra hoa, Tỉa cành, Tưới nước, Làm cỏ, Khác), vì layout
  chỉ có ba loại.
- **Vườn & Mùa vụ** là hai ô chọn cạnh nhau như layout. Mùa vụ tự điền
  theo vườn. Áp dụng nhiều vườn qua dòng "+ Thêm vườn" (giữ tính năng
  v1.1).
- **Dòng sản phẩm** theo layout: tên, số lượng × đơn giá, thành tiền, nút
  xóa. Khác layout ở hai điểm:
  - Đơn giá là **giá bình quân kho** (ADR-017), không nhập tay; ghi chú
    "BQ kho" và "tạm tính" cho tới khi đồng bộ.
  - Với phun thuốc, vẫn có ô nồng độ và lượng nước để tính tổng lượng
    thuốc (v1.1).
- **Nhân công** theo layout: số công × đơn giá công, tự tính thành tiền.
  Đơn giá công nhớ theo lần trước.
- **Tổng chi phí** đặt ngay trên nút lưu như layout, màu trung tính (layout
  tô xanh; chi phí không dùng màu xanh "tốt").
- **Nút lưu:** layout chỉ có "Lưu thông tin". Tách thành **"Lưu nháp"** và
  **"Lưu & xác nhận"**, vì chỉ bản ghi đã xác nhận mới xuất kho và được
  tính vào tổng (ADR-017) **[GIẢ ĐỊNH v1.3]**. Chủ vườn có thể bật cài đặt
  "Xác nhận ngay khi lưu" để chỉ còn một nút.
- Giữ thêm các trường v1.1 mà layout chưa vẽ: giai đoạn (tự điền), đối
  tượng/bệnh, thời gian cách ly, ghi chú giọng nói, ảnh, "Lặp lại lần
  trước".
- Số liệu mẫu của layout cần sửa: Actara **25WG** là thuốc dạng hạt nên
  tính bằng g/kg, không phải lít.

**[SỬA]**

- **Giá trị mặc định:** ngày = hôm nay; vườn, khu vực, mùa vụ và giai
  đoạn tự điền theo lần ghi gần nhất và giai đoạn hiện tại của vườn. Mùa
  vụ và giai đoạn hiển thị trên một dòng, chạm vào để sửa.
- **Nhiều vườn:** một hoạt động có thể áp dụng cho nhiều vườn/khu vực;
  số lượng và chi phí được chia theo diện tích, số cây hoặc nhập tay.
- **"Lặp lại lần trước"** sao chép hoạt động gần nhất cùng loại; người
  dùng chỉ đổi ngày và số lượng.
- **Liều phun:** người dùng nhập nồng độ và tổng lượng nước; ứng dụng
  tính tổng lượng thuốc đã dùng. Vẫn có thể nhập trực tiếp số lượng.
- **Vật tư lấy từ kho [ĐÃ CHỐT, ADR-017]:** khi xác nhận hoạt động, từng
  sản phẩm được xuất kho và chi phí tính cho các vườn/khu vực đã chọn.
  Form hiển thị lượng tồn còn lại sau khi dùng. Chi phí hiển thị "tạm
  tính" cho đến khi đồng bộ, vì server mới là nơi chốt giá bình quân.
- **"Mua dùng ngay"** là lối tắt khi sản phẩm được mua riêng cho việc này
  và chưa nhập kho: mở WF-24 dạng rút gọn và tạo phiếu nhập cùng phiếu
  xuất một lúc.
- Nếu tồn kho sẽ bị âm, form cảnh báo ("Kho chỉ còn 0,8 kg") nhưng vẫn
  cho lưu, để công việc ngoài vườn không bao giờ bị chặn; mặt hàng đó
  xuất hiện ở WF-12 để chủ vườn xử lý.
- Bản nháp không làm thay đổi tồn kho; chỉ hoạt động đã xác nhận mới xuất
  kho.
- **Nhân công** ở đây là công nhật và là chi phí của hoạt động. Lương
  tháng được nhập như chi phí chung của trang trại (WF-19).
- Thời gian cách ly lấy từ thông tin thuốc BVTV của sản phẩm (WF-22).
- Hoạt động đã xác nhận không sửa được; "Sửa" sẽ hủy bản cũ và tạo bản
  mới (ADR-014).
- Công nhân (Phase 1b) chỉ ghi được bản nháp và không thấy các trường
  tiền.

Loại hoạt động quyết định các trường trên form:

- Phun thuốc: đối tượng sâu bệnh, diện tích xử lý, lượng nước, liều
  thuốc, ghi chú cách ly/thời gian quay lại vườn nếu có.
- Bón phân: số lượng sản phẩm, đơn vị, diện tích/số cây và liều lượng.
- Xử lý gốc: vấn đề cần xử lý, số cây/diện tích, sản phẩm và cách xử lý.
- Chuẩn bị làm bông / kích thích ra hoa: ngày, giai đoạn, sản phẩm, quan
  sát và ghi chú.
- Khác: mô tả tự do và tệp đính kèm.

Ứng dụng chỉ ghi lại những gì người dùng đã thực hiện; không được tự đưa
ra đơn thuốc hay công thức phân bón.

### WF-08 -- Chọn sản phẩm

``` text
+----------------------------------+
| < Hoạt động       Chọn sản phẩm  |
| [Tìm tên sản phẩm____________]   |
| [Gần đây] [Phân bón] [Thuốc] [Khác]|
|----------------------------------|
| NPK 16-16-8                      |
| Tồn 350 kg | Bình quân 25.200/kg |
| [Chọn]                           |
|----------------------------------|
| Kali                             |
| Tồn 120 kg | Bình quân 18.000/kg |
| [Chọn]                           |
|----------------------------------|
| + Thêm sản phẩm mới              |
+----------------------------------+
```

Sau khi chọn, người dùng nhập số lượng, đơn vị và liều lượng (nếu có).

**[SỬA]** Hiển thị tồn kho và giá bình quân thay cho "giá gần nhất". Số
lượng có thể nhập theo bất kỳ đơn vị nào đã có quy đổi (bao, kg, chai,
ml). "+ Thêm sản phẩm mới" hoạt động cả khi offline; sản phẩm trùng do
hai máy cùng tạo sẽ được chủ vườn gộp sau (ADR-016). Tab "Gần đây" ưu
tiên sản phẩm vừa dùng.

### WF-09 -- Form thu hoạch

``` text
+----------------------------------+
| < Vườn A          Ghi thu hoạch  |
| Ngày thu hoạch [Hôm nay 09/12]   |
| Mùa vụ         [Mùa vụ 2026 v]   |
| Khu vực        [Khu 1, Khu 2 v]  |
|----------------------------------|
| ⚠ Khu 1 phun Ridomil 02/12,      |
|   cách ly 14 ngày đến 16/12      |
|----------------------------------|
| PHÂN LOẠI (theo cấu hình vườn)   |
| Loại 1:   [____ kg]              |
| Loại 2:   [____ kg]              |
| Dạt/Kem:  [____ kg]              |
| Tổng:     ____ kg (tự tính)      |
|----------------------------------|
| Bán cho   [Chọn / tạo phiếu bán >]|
| Ghi chú   [______________]       |
|                                  |
| [Lưu nháp]       [XÁC NHẬN]      |
+----------------------------------+
```

**[SỬA]**

- Thu hoạch chỉ ghi việc thu hái thực tế. Giá, người mua, tiền cọc và
  thanh toán chuyển sang **WF-23 Phiếu bán**, vì một lần bán thường gồm
  nhiều ngày cắt và có khi bán trọn gói ("bao vườn").
- Phân loại cấu hình được theo trang trại (không cố định A/B/C)
  **[GIẢ ĐỊNH]**.
- Cảnh báo thời gian cách ly (từ dữ liệu sản phẩm ở WF-22) là cảnh báo
  dựa trên dữ liệu đã ghi, không phải khuyến cáo. Không chặn việc lưu
  (1b).
- "Còn phải thu" hiển thị trên phiếu bán, không ở đây. Sổ công nợ thuộc
  Phase 2.

### WF-10 -- Thu chi

``` text
+----------------------------------+
| Thu chi                 [⟳ Đã ĐB]|
| [Tất cả vườn  v] [Mùa vụ 2026 v] |
|----------------------------------|
| Tổng thu       48.000.000đ       |
| Tổng chi       25.500.000đ       |
|  · Vật tư đã dùng  14.200.000đ   |
|  · Nhân công        6.100.000đ   |
|  · Chi phí khác     5.200.000đ   |
| Lợi nhuận      22.500.000đ       |
| Chỉ gồm bản ghi đã xác nhận      |
|----------------------------------|
| Mua vật tư nhập kho 12.500.000đ  |
| (không tính vào Tổng chi) [Kho >]|
|----------------------------------|
| [Tất cả] [Thu] [Chi] [Báo cáo]   |
|----------------------------------|
| 09/12 Bón NPK 2 bao · Vườn A -2.520.000|
| 09/12 Nhân công bón · Vườn A   -300.000|
| 08/12 Bán sầu riêng (cọc) · B +8.000.000|
| 01/12 Tiền điện (chung)      -1.200.000|
|----------------------------------|
| [+ Ghi khoản thu/chi] [+ Nhập kho]|
+----------------------------------+
```

**[SỬA]**

- **Bỏ tab "Công nợ"** (Phase 2). Số còn phải thu hiển thị trên từng
  phiếu bán (WF-23).
- **[ĐÃ CHỐT, ADR-017] Tổng chi = chi phí đã ghi nhận:** vật tư đã dùng
  (xuất kho, theo vườn) + nhân công + chi phí khác. Mua vật tư là nhập
  kho: hiển thị ở dòng riêng ("Mua vật tư nhập kho") và trong WF-12, và
  **không** cộng vào Tổng chi.
- Khi chọn một vườn, chi phí gồm các lần xuất kho của vườn đó và (từ
  Phase 1b) phần chi phí chung được phân bổ, có ghi rõ cơ sở phân bổ.
- Báo cáo dòng tiền ("Dòng tiền": tiền thực chi và thực thu, gồm cả tiền
  mua nhập kho) nằm trong mục Báo cáo ở Phase 1b.
- Kỳ mặc định là mùa vụ.
- "+ Ghi khoản thu/chi" mở WF-19; "+ Nhập kho" mở WF-24.
- **[SỬA v1.3]** Tab "Báo cáo" mở WF-26 Báo cáo tài chính.

### WF-11 -- Danh mục sản phẩm

``` text
+----------------------------------+
| Sản phẩm             [+ Thêm]    |
| [Tìm sản phẩm_______________]    |
| [Phân bón] [Thuốc] [Vật tư]      |
|----------------------------------|
| NPK 16-16-8                      |
| Đơn vị kg | Giá nhập gần nhất 25.000|
| Tồn 350 kg                       |
|----------------------------------|
| Kali                             |
| Đơn vị kg | Giá nhập gần nhất 18.000|
| Tồn 120 kg                       |
|----------------------------------|
| ⚠ 2 sản phẩm có thể trùng [Gộp] |
+----------------------------------+
```

**[SỬA]** Chi tiết sản phẩm là WF-22. Giá hiển thị là giá nhập gần nhất;
số tồn lấy từ WF-12. Nhà cung cấp thuộc Phase 2. Chủ vườn có thể gộp
sản phẩm trùng (1b).

### WF-12 -- Kho vật tư (Phase 1a) **[MỚI phác thảo, SỬA phase]**

``` text
+----------------------------------+
| Kho vật tư                       |
| Giá trị tồn: 8.300.000đ          |
| [Tìm____________] [Phân bón v]   |
|----------------------------------|
| NPK 16-16-8                      |
| Tồn: 7 bao (350 kg)              |
| Giá bình quân 25.200đ/kg         |
|----------------------------------|
| Ridomil Gold 68WG                |
| Tồn: 2,4 kg  ⚠ sắp hết           |
|----------------------------------|
| Kali                             |
| Tồn: -10 kg ⚠ âm: thiếu phiếu nhập|
| [Nhập bổ sung] [Điều chỉnh]      |
|----------------------------------|
| [+ Nhập kho]   [Kiểm kê]         |
+----------------------------------+
```

**[ĐÃ CHỐT, ADR-017]** Vật tư được mua vào kho (WF-24) và xuất kho khi
hoạt động sử dụng (WF-07).

- Phase 1a có một kho chung cấp trang trại; kho theo vườn và lô/hạn dùng
  ở Phase 2.
- Số tồn được tính từ các lần nhập, xuất và điều chỉnh.
- Giá bình quân tính theo bình quân gia quyền **[GIẢ ĐỊNH]**.
- Cho phép tồn âm kèm cảnh báo, các mặt hàng âm được đưa lên đầu để chủ
  vườn nhập bổ sung phiếu nhập hoặc điều chỉnh.
- Chi tiết sản phẩm hiển thị lịch sử biến động: ngày, nhập/xuất, vườn,
  số lượng, đơn giá.
- "Kiểm kê" ghi số lượng đếm thực tế; chênh lệch thành bút toán điều
  chỉnh kèm lý do (hao hụt, hỏng, đếm sai).

### WF-13 -- Giám sát cảm biến (Phase 1c) **[SỬA 2026-12-14, trước là Phase 3]**

``` text
+----------------------------------+
| Giám sát cảm biến                |
| [Vườn A                     v]   |
|----------------------------------|
| Thiết bị: 2 trực tuyến / 1 mất kết nối|
|----------------------------------|
| Vùng tưới 1                      |
| Độ ẩm đất: 28% · 2 phút trước    |
| Nhiệt độ: 31.2°C                 |
| Trạng thái: ⚠ Cần kiểm tra       |
|----------------------------------|
| Vùng tưới 2                      |
| Độ ẩm đất: 45% · 1 phút trước    |
| Trạng thái: ✓ Bình thường        |
|----------------------------------|
| Thiết bị mất kết nối             |
| ESP32-003 · Cập nhật 2 giờ trước |
| (số đo cũ, không dùng để tưới)   |
|----------------------------------|
| [Xem lịch sử cảm biến]           |
+----------------------------------+
```

**[SỬA]** Nhãn tiếng Việt ("Vùng tưới" thay cho "Zone"). Mỗi số đo đều
ghi thời điểm; số đo cũ được đánh dấu và làm mờ. Trạng thái dùng biểu
tượng + chữ, không chỉ dựa vào màu. Độ ẩm là VWC % đã hiệu chuẩn
(ADR-009).

**[SỬA v1.3] Theo layout M2-5 ("Theo dõi cảm biến") và đầu trang M1-6:**

``` text
+----------------------------------+
| < Theo dõi cảm biến              |
| [ảnh] Vườn A   (● Trực tuyến)    |
|       Cập nhật: 09/12/2026 09:40 |
|----------------------------------|
|   ( 28% )     | 31,5°C Nhiệt độ  |
|  Độ ẩm đất    | 75%  Độ ẩm KK    |
|  ⚠ Thấp       | 0 mm Mưa hôm nay |
|----------------------------------|
| Trạng thái bơm: Đang tắt [Điều khiển >]|  (Phase 1c)
|----------------------------------|
| Biểu đồ độ ẩm đất   [1 ngày v]   |
| 75% ┤      .-'''-.               |
| 25% ┤  _.-'       '-._.-         |
|     00h  06h  12h  18h  24h      |
|----------------------------------|
| VÙNG TƯỚI                        |
| Vùng tưới 1 · Ngưỡng 30–65%   >  |
| Vùng tưới 2 · 45% · ✓ Bình thường|
+----------------------------------+
```

- Đầu trang theo M2-5: ảnh vườn, trạng thái trực tuyến, thời điểm cập nhật
  (đúng yêu cầu ADR-009 về thời điểm đo).
- Vòng độ ẩm đất kèm nhãn mức ("Thấp" / "Bình thường" / "Cao") theo ngưỡng
  của vùng tưới, có biểu tượng + chữ.
- Khi vườn có nhiều vùng tưới, vòng lớn là vùng đang chọn; danh sách vùng
  ở dưới (thay cho nhiều card của bản v1.1).
- Nhiệt độ, độ ẩm không khí, "mưa hôm nay" là số đo **tại vườn** từ cảm
  biến; nếu vườn không có cảm biến tương ứng thì lấy từ nhà cung cấp thời
  tiết và ghi rõ "dự báo".
- Nút "Điều khiển" bơm mở WF-14 (Phase 1c, chỉ khi vườn có bộ điều khiển bơm).
- Mất kết nối: nhãn "Mất kết nối · cập nhật 2 giờ trước", số đo làm mờ.

### WF-14 -- Chi tiết vùng tưới (Phase 1c) **[SỬA 2026-12-14, trước là Phase 4]**

``` text
+----------------------------------+
| < Vùng tưới 1        Vườn A      |
| Tủ điện: TỰ ĐỘNG · Dừng khẩn: OK |
|----------------------------------|
| Độ ẩm đất (VWC)                  |
|        28% · 2 phút trước        |
| [Biểu đồ 24 giờ]                 |
|----------------------------------|
| Giai đoạn: Chuẩn bị làm bông     |
| ⏸ Tưới tự động tạm dừng theo     |
|   giai đoạn. [Bật lại...]        |
|----------------------------------|
| Ngưỡng bắt đầu:   [30%]          |
| Ngưỡng dừng:      [65%]          |
| Tối đa mỗi lần:   [15 phút]      |
| Tối đa mỗi ngày:  [45 phút, 3 lần]|
| Lưu lượng tối đa: [500 lít]      |
| Cấu hình v7 · ✓ Bộ điều khiển đã nhận|
|----------------------------------|
| Máy bơm: TẮT   Van: ĐÓNG         |
|----------------------------------|
| [BẮT ĐẦU TƯỚI]   [DỪNG TƯỚI]     |
|----------------------------------|
| Lịch sử tưới                     |
| 08/12 · 12 phút · 320 lít        |
+----------------------------------+
```

Nút điều khiển phải hiển thị trạng thái đang chờ / đã xác nhận / thất
bại. Bắt đầu tưới thủ công phải xác nhận và tuân thủ khóa liên động an
toàn phần cứng.

**[SỬA]**

- Nút trong app là **"Dừng tưới"**, không phải "Dừng khẩn cấp", vì nó phụ
  thuộc vào mạng và broker. Dừng khẩn cấp là công tắc vật lý ở tủ điện;
  trạng thái công tắc này và vị trí công tắc Tay/Tắt/Tự động được hiển
  thị ở đầu màn hình (ADR-008).
- **Theo giai đoạn sinh trưởng:** khi các khu vực của vùng tưới chuyển
  sang FLOWERING_PREPARATION hoặc FLOWER_INDUCTION, tưới tự động tạm dừng
  và báo cho chủ vườn. Bật lại phải xác nhận rõ ràng. Ứng dụng không
  khuyến nghị ngưỡng tưới.
- Kiểm tra trước khi lưu: ngưỡng bắt đầu < ngưỡng dừng; giới hạn nằm
  trong khả năng phần cứng. Luật chỉ hiển thị "đang áp dụng" sau khi bộ
  điều khiển xác nhận phiên bản cấu hình.
- Giới hạn theo ngày (tổng số phút và số lần khởi động) ngoài giới hạn
  mỗi lần.
- Chỉ người có quyền điều khiển bơm mới thấy các nút điều khiển.
- Điều khiển tưới chỉ hoạt động khi online; khi offline, màn hình chỉ
  hiển thị trạng thái cuối cùng đã biết.

**[SỬA v1.3] Theo layout M1-6 ("IoT & Tưới tự động"):**

- Đây là màn chính của tab **IoT** khi trang trại có bộ điều khiển bơm (Phase 1c): vòng độ ẩm đất, ô nhiệt
  độ / độ ẩm KK / mưa, thẻ "Trạng thái hệ thống", danh sách vùng tưới,
  lịch sử tưới gần đây. Chạm vào vùng tưới mở chi tiết vùng tưới như
  wireframe ở trên.
- Thẻ "Trạng thái hệ thống · Đang tắt · [Bật tưới]" là **trạng thái đã
  được bộ điều khiển xác nhận**, kèm vị trí công tắc Tay/Tắt/Tự động. Nút
  "Bật tưới" mở hộp xác nhận chọn vùng và thời lượng (mặc định = tối đa
  mỗi lần), sau đó hiển thị "Đang gửi lệnh..." → "Đang tưới" hoặc "Thất
  bại". Khi đang tưới, nút đổi thành "Dừng tưới".
- "Zone 1" đổi thành **"Vùng tưới 1"**; dòng "Ngưỡng 30%–65%" ghi thêm
  "Tạm dừng theo giai đoạn" khi khu vực đang chuẩn bị làm bông / kích
  thích ra hoa.
- Lịch sử tưới ghi thời điểm, thời lượng, lượng nước và nguồn lệnh (tự
  động / thủ công / ai bấm).
- Biểu tượng bánh răng ở góc mở cấu hình luật tưới (chỉ người có quyền).

### WF-15 -- Thời tiết (Phase 2)

``` text
+----------------------------------+
| Thời tiết                        |
| [Vườn A                     v]   |
|----------------------------------|
| Quan trắc lúc 10:00              |
| 31°C | Có mây                    |
| Độ ẩm 78% | Gió 8 km/h           |
|----------------------------------|
| Dự báo 24 giờ                    |
| [Dải dự báo theo giờ]            |
|----------------------------------|
| Dự báo 7 ngày                    |
| Ngày | Nhiệt độ | Mưa | Gió      |
|----------------------------------|
| Cảnh báo                         |
| Có khả năng mưa vào chiều nay    |
|----------------------------------|
| Nguồn: <nhà cung cấp> · cập nhật 08:00|
+----------------------------------+
```

Hiển thị nhà cung cấp dự báo và thời điểm cập nhật. Phân biệt rõ số liệu
dự báo với số liệu quan trắc. **[SỬA]** Vị trí lấy theo GPS của vườn,
không theo tỉnh thành.

**[SỬA v1.3] Theo layout M1-7 và M2-6:**

``` text
+----------------------------------+
| < Dự báo thời tiết               |
| 📍 Vườn A · Đắk Lắk          [v] |
| ☀ 32°C Có mây   Độ ẩm 78%        |
|                 Khả năng mưa 60% |
| Gió 12 km/h · UV 7 · Mưa 3–10 mm |
| Quan trắc lúc 09:00 (nguồn: ...) |
|----------------------------------|
| [Hôm nay] [7 ngày] [Theo giờ]    |
| 10h  13h  16h  19h  22h          |
| 31°  32°  31°  28°  27°          |
|----------------------------------|
| ⚠ Có khả năng mưa vào chiều tối. |
|   Cân nhắc dời lịch phun thuốc.  |
+----------------------------------+
```

- Bố cục theo M2-6 (có gió, UV, lượng mưa và tab Hôm nay / 7 ngày / Theo
  giờ); danh sách 7 ngày theo M1-7 (thứ, ngày, biểu tượng, cao/thấp, % mưa).
- Tên vị trí là **tên vườn + tỉnh** lấy từ GPS của vườn; chạm để đổi vườn.
- **Cảnh báo phun thuốc [MỚI v1.3]:** M2-6 có dòng "Nên tạm hoãn phun
  thuốc". Đây là quy tắc đơn giản, cấu hình được (ví dụ khả năng mưa ≥
  60% trong 6 giờ tới, hoặc gió > 20 km/h). Câu chữ dùng "Cân nhắc..."
  vì đây là gợi ý theo thời tiết, không phải khuyến cáo nông học
  **[GIẢ ĐỊNH v1.3]**. Chỉ có từ Phase 2.
- Lối vào màn này: khối thời tiết trên Tổng quan và chi tiết vườn (Phase
  2). M1-7 vẽ ô "Thời tiết" trên thanh điều hướng; không áp dụng, thanh
  điều hướng giữ năm mục như mục 2.

### WF-16 -- Thông báo

``` text
+----------------------------------+
| Thông báo                        |
| [Tất cả] [Chưa đọc]              |
|----------------------------------|
| 1 bản ghi bị xung đột khi đồng bộ|
| Phun thuốc Vườn A · 10:30        |
|----------------------------------|
| Có 3 bản nháp chưa xác nhận      |
| 09:15                            |
|----------------------------------|
| Kali tồn kho âm -10 kg           |
|----------------------------------|
| (Phase 2+) Dự báo mưa – Vườn C   |
| (Phase 1c) Độ ẩm thấp – Vườn A   |
| (Phase 1c) Thiết bị mất kết nối  |
+----------------------------------+
```

**[SỬA]** Thông báo ở Phase 1 chỉ gồm xung đột đồng bộ, lỗi đồng bộ, bản
nháp chưa xác nhận và tồn kho âm. Thời tiết và nhắc việc có từ Phase 2,
cảnh báo thiết bị và độ ẩm có từ Phase 1c **[SỬA 2026-12-14]**.

### WF-17 -- Cài đặt

``` text
+----------------------------------+
| Cài đặt                          |
| KHO VÀ DANH MỤC         [v1.2]   |
| Kho vật tư                >WF-12 |
| Nhập kho                  >WF-24 |
| Danh mục sản phẩm         >WF-11 |
| ỨNG DỤNG                         |
| Tài khoản                        |
| Quản lý trang trại               |
| Thành viên và phân quyền  (1b)   |
| Đơn vị tính và quy đổi           |
| Giai đoạn sinh trưởng (mẫu)      |
| Loại hoạt động                   |
| Phân loại thu hoạch              |
| Cách phân bổ chi phí chung (1b)  |
| Đồng bộ dữ liệu            >WF-18|
| Thông báo (danh sách)      >WF-16|
| Khóa ứng dụng (PIN/vân tay)      |
| Thông báo                        |
| Ngôn ngữ                         |
| Sao lưu / Xuất dữ liệu           |
| Xuất nhật ký canh tác (1b)       |
| Quyền riêng tư                   |
| Xóa tài khoản                    |
| Giới thiệu                       |
+----------------------------------+
```

**[SỬA]** Thêm cấu hình mẫu giai đoạn, loại hoạt động, phân loại thu
hoạch và đơn vị; khóa ứng dụng; quyền riêng tư và xóa tài khoản ngay
trong app (yêu cầu của kho ứng dụng); xuất nhật ký canh tác phục vụ truy
xuất nguồn gốc. "Thành viên và phân quyền" hiển thị từ Phase 1b
**[GIẢ ĐỊNH]**.

**[SỬA v1.2]** Cài đặt là tab thứ 5 trên thanh điều hướng (thay "Khác"),
nên nhóm "Kho và danh mục" được đặt lên đầu. "Danh mục sản phẩm" ở nhóm
này thay cho dòng cùng tên trong danh sách cũ.

### WF-18 -- Trạng thái đồng bộ **[MỚI]**

``` text
+----------------------------------+
| < Đồng bộ dữ liệu                |
| Lần cuối: 09/12 10:42            |
| [ĐỒNG BỘ NGAY]                   |
| [ ] Chỉ tải ảnh khi có Wi-Fi     |
|----------------------------------|
| XUNG ĐỘT (1)                     |
| Phun thuốc · Vườn A · 06/12      |
| Thiết bị khác đã sửa "Lượng nước"|
| [Giữ của tôi] [Lấy bản kia]      |
|----------------------------------|
| LỖI (1)                          |
| Khoản chi 05/12 · Không có quyền |
| [Thử lại] [Xem]                  |
|----------------------------------|
| ĐANG CHỜ (3)                     |
| Thu hoạch Vườn B · 09/12         |
| Ảnh (2) · chờ Wi-Fi              |
+----------------------------------+
```

Hiện thực ADR-016. Xung đột trên bản ghi đã xác nhận không bao giờ có
lựa chọn "Giữ của tôi"; thay vào đó là hủy bản cũ và tạo bản mới.

### WF-19 -- Form thu/chi **[MỚI]**

``` text
+----------------------------------+
| < Ghi khoản thu/chi              |
| [  CHI  ] [  THU  ]              |
| Số tiền    [ 1.200.000 đ ]       |
| Ngày phát sinh [09/12]           |
| Ngày thanh toán [09/12]          |
| Hạng mục  [Điện             v]   |
| Thuộc     (•) Chung trang trại   |
|           ( ) Vườn [Vườn A v]    |
| Mua phân/thuốc? → [Nhập kho >]   |
| Ghi chú   [____________] [🎤]    |
| Hóa đơn   [Chụp ảnh]             |
|----------------------------------|
| [Lưu nháp]       [XÁC NHẬN]      |
+----------------------------------+
```

- Dùng cho các khoản chi không phải vật tư: điện, xăng dầu, lương, sửa
  chữa, thuê đất…
- Khoản chi "Chung trang trại" không gắn vườn và được phân bổ cho các
  vườn ở Phase 1b (ADR-017).
- **[ĐÃ CHỐT]** Vật tư (phân bón, thuốc, vật tư khác) không nhập ở đây.
  Liên kết "Nhập kho" mở WF-24, và danh sách hạng mục không có "Phân bón"
  / "Thuốc", nên chi phí vật tư chỉ có thể đi qua kho.
- Khi ghi thu, form cảnh báo nếu người dùng nhập một khoản bán sầu riêng
  có thể trùng với phiếu bán (WF-23).
- Ngày phát sinh và ngày thanh toán tách riêng.

### WF-20 -- Khu vực **[BỎ 2026-12-23]**

Không còn thêm khu vực trong app; xem WF-04. Màn sửa khu chỉ mở được từ vườn
cũ đang có từ hai khu trở lên. Phần dưới giữ lại để tham khảo.

``` text
+----------------------------------+
| < Vườn A · Khu vực     [+ Thêm]  |
|----------------------------------|
| Khu 1                            |
| Ri6 · 200 cây · trồng 2019       |
| 0,8 ha · Nuôi trái               |
|----------------------------------|
| Khu 2                            |
| Monthong · 180 cây · trồng 2020  |
| 0,7 ha · Nuôi trái               |
|----------------------------------|
| Khu 3                            |
| Ri6 · 120 cây · 0,5 ha           |
| [Cập nhật số cây (chết/trồng dặm)]|
+----------------------------------+
```

Khu vực lưu giống, lịch sử số cây, năm trồng, diện tích và mã số vùng
trồng (tùy chọn). Diện tích và số cây của vườn là tổng các khu vực.

### WF-21 -- Onboarding **[MỚI]**

``` text
+----------------------------------+
| Bước 1/3 · Trang trại            |
| Tên trang trại [______________]  |
|----------------------------------|
| Bước 2/3 · Vườn đầu tiên         |
| (rút gọn của WF-04)              |
|----------------------------------|
| Bước 3/3 · Mùa vụ hiện tại       |
| Giai đoạn hiện tại [Nuôi trái v] |
| Ngày bắt đầu vụ [____]           |
|----------------------------------|
| [Bỏ qua, nhập sau]  [TIẾP TỤC]   |
+----------------------------------+
```

Mẫu giai đoạn, loại hoạt động, đơn vị và phân loại thu hoạch mặc định
được tạo sẵn và có thể đổi trong WF-17.

Sau bước 3, ứng dụng gợi ý thêm bước "Vật tư đang có trong kho" (không
bắt buộc), mở WF-24 ở chế độ "Tồn đầu kỳ", để các hoạt động đầu tiên
không bị tồn âm.

### WF-22 -- Chi tiết sản phẩm **[MỚI]**

``` text
+----------------------------------+
| < NPK 16-16-8              [Sửa] |
| Nhóm: Phân bón                   |
| Đơn vị gốc: kg                   |
| Quy đổi: 1 bao = 50 kg           |
| Tồn: 350 kg · Bình quân 25.200/kg|
|----------------------------------|
| LỊCH SỬ GIÁ NHẬP                 |
| 05/12/2026  25.000đ/kg           |
| 10/09/2026  24.000đ/kg           |
|----------------------------------|
| THUỐC BVTV (nếu là thuốc)        |
| Hoạt chất  [______________]      |
| Dạng thuốc [WG              v]   |
| Thời gian cách ly [__] ngày      |
| Số đăng ký [______________]      |
|----------------------------------|
| Trạng thái: Đang dùng            |
+----------------------------------+
```

Các trường thuốc BVTV dùng cho cảnh báo thời gian cách ly (WF-09) và
cho việc xuất nhật ký canh tác.

**[ĐÃ CHỐT 2026-12-14] Đơn vị theo chủng loại.** Mỗi sản phẩm có một đơn
vị gốc (dùng để tính tồn kho và giá bình quân) và các đơn vị quy đổi
(dùng khi nhập/xuất). Khi tạo sản phẩm, đơn vị gốc được gợi ý theo nhóm
và dạng thuốc, người dùng vẫn đổi được:

| Nhóm / dạng | Đơn vị gốc gợi ý | Quy đổi thường gặp |
| --- | --- | --- |
| Thuốc dạng lỏng (EC, SC, SL, EW, ME) | ml | chai 100 ml / 250 ml / 1 L |
| Thuốc dạng bột, hạt (WP, WG, WDG, SP, GR) | g | gói 100 g, hộp 1 kg |
| Phân bón rắn | kg | bao 25 kg / 50 kg |
| Phân bón lá, phân nước | ml | chai 1 L, can 5 L / 20 L |
| Vôi, chế phẩm sinh học, giá thể | kg | bao |
| Vật tư khác (dây tưới, bao trái...) | cái / mét | cuộn, bó |

- Form hoạt động (WF-07) và nhật ký (WF-25) luôn hiển thị đúng đơn vị của
  sản phẩm (ví dụ Actara 25WG: 125 g, Abamectin 1.8EC: 1 L).
- Không cho chọn đơn vị khác loại với đơn vị gốc (ví dụ ml cho thuốc dạng
  bột) nếu chưa khai báo quy đổi.
- Dạng thuốc lưu trong thông tin thuốc BVTV (trường "Dạng thuốc").

### WF-23 -- Phiếu bán **[MỚI]**

``` text
+----------------------------------+
| < Phiếu bán                      |
| Người mua  [Chú Tư (thương lái) v]|
| Kiểu bán   (•) Theo kg từng loại |
|            ( ) Bao vườn (trọn gói)|
| Thu hoạch  [09/12 Vườn B · 1.200 kg >]|
|----------------------------------|
| Loại 1  800 kg × [ 95.000 ]      |
| Loại 2  300 kg × [ 70.000 ]      |
| Dạt     100 kg × [ 30.000 ]      |
| Tổng giá trị     100.000.000đ    |
|----------------------------------|
| THANH TOÁN                       |
| 01/12 Tiền cọc     20.000.000đ   |
| 09/12 Thanh toán   60.000.000đ   |
| [+ Ghi thanh toán]               |
| Còn phải thu      20.000.000đ    |
|----------------------------------|
| [Lưu nháp]       [XÁC NHẬN]      |
+----------------------------------+
```

- Phiếu bán đã xác nhận là nguồn doanh thu duy nhất cho lần bán đó
  (ADR-017).
- Bán trọn gói nhập một tổng giá trị thay vì giá theo từng loại.
- Có thể ghi tiền cọc trước khi có bất kỳ lần thu hoạch nào.
- "Còn phải thu" được tính từ các lần thanh toán; sổ công nợ đầy đủ thuộc
  Phase 2.

### WF-24 -- Nhập kho **[MỚI]**

``` text
+----------------------------------+
| < Nhập kho vật tư                |
| Ngày nhập   [Hôm nay 09/12]      |
| Loại  (•) Mua mới                |
|       ( ) Tồn đầu kỳ             |
|----------------------------------|
| NPK 16-16-8                      |
|  10 [bao v] = 500 kg             |
|  Đơn giá [1.250.000] đ/bao       |
|  Thành tiền 12.500.000đ          |
| [+ Thêm sản phẩm]                |
|----------------------------------|
| Tổng tiền hàng   12.500.000đ     |
| Đã trả           [12.500.000]    |
| Nơi mua          [_____________] |
| Hóa đơn          [Chụp ảnh]      |
|----------------------------------|
| [Lưu nháp]       [XÁC NHẬN]      |
+----------------------------------+
```

- Giá nhập là snapshot (ADR-014) và cập nhật giá bình quân gia quyền của
  sản phẩm.
- "Tồn đầu kỳ" ghi số vật tư đang có khi trang trại bắt đầu dùng ứng
  dụng; được gợi ý trong onboarding (WF-21).
- Phiếu nhập ghi nhận tiền đã chi nhưng **không** phải chi phí trong Tổng
  chi; chi phí được ghi nhận khi vật tư được sử dụng (ADR-017).
- "Nơi mua" là chữ tự do ở Phase 1a; trở thành Nhà cung cấp có công nợ
  phải trả ở Phase 2.
- Phiếu nhập ghi lùi ngày có thể làm thay đổi giá của các lần xuất trước
  đó trong mùa vụ chưa khóa; mùa vụ đã khóa thì tạo bút toán điều chỉnh.
- Cũng được mở ở dạng rút gọn từ WF-07 qua nút "Mua dùng ngay".

### WF-25 -- Nhật ký chăm sóc **[MỚI v1.3, theo M1-4 và M2-4]**

``` text
+----------------------------------+
| Nhật ký chăm sóc          [📅]   |
| [Tất cả v] [Phun thuốc] [Bón phân] [Khác v]|
| Vườn: [Tất cả vườn v]            |
|----------------------------------|
| ● [ảnh] 08/12/2026 · 08:30       |
| │  Bón phân nuôi trái  500.000đ  |
| │  Vườn A · NPK 20 kg + Kali 10 kg|
| │                                |
| ● [ảnh] 05/12/2026 · 07:45       |
| │  Phun thuốc trừ sâu  350.000đ  |
| │  Vườn A · Abamectin 1 L        |
| │                                |
| ● [💧]  01/12/2026 · 09:15       |
| │  Tưới nước               —     |
| │  Vườn A · 45 phút              |
| │                                |
| ● [ảnh] 28/11/2026 · 16:20       |
| │  Cắt cành tạo tán    200.000đ  |
| │  Vườn B · Nhân công            |
| │  ✎ Nháp                         |
|----------------------------------|
| [      + Ghi nhận hoạt động     ]|
| Tổng quan | Vườn | Thu chi | IoT | Cài đặt |
+----------------------------------+
```

Lối vào **[SỬA 2026-12-14]**: chip "Nhật ký" trên Tổng quan, "Xem tất cả"
ở Hoạt động gần đây (mọi vườn), và tab Nhật ký trong chi tiết vườn (khi
đó bộ lọc vườn bị khóa vào vườn đó). Ô 4 thanh điều hướng nay là IoT.

- **Dòng thời gian** theo layout: chấm màu và biểu tượng theo loại hoạt
  động (biểu tượng + màu, không chỉ màu), ảnh thu nhỏ, ngày giờ, tên hoạt
  động, vườn, tóm tắt sản phẩm/liều lượng, chi phí.
- **Ảnh thu nhỏ:** ảnh đầu tiên chụp kèm hoạt động; nếu không có ảnh thì
  dùng biểu tượng loại hoạt động, không dùng ảnh mẫu (M1-4 dùng ảnh minh
  họa cho mọi dòng).
- **Chi phí** là chi phí đã ghi nhận của hoạt động (vật tư đã xuất + nhân
  công), màu trung tính (layout tô xanh). Hoạt động không có chi phí hiển
  thị "—" thay cho "0đ". Bản nháp có nhãn "Nháp" và số tiền in nghiêng.
- **Bộ lọc:** chip loại (Tất cả / Phun thuốc / Bón phân / Khác v), bộ chọn
  vườn, nút lịch chọn khoảng ngày (M1-4). Mặc định: tất cả vườn, 30 ngày
  gần nhất, cuộn để tải thêm.
- Thu hoạch xuất hiện trong "Tất cả" với biểu tượng riêng và số kg, không
  hiển thị tiền (tiền nằm ở phiếu bán).
- "Tưới nước · Tưới tự động 45 phút" (M2-4): ở Phase 1–3 chỉ có tưới ghi
  tay (loại hoạt động "Tưới nước"); với vườn có bộ điều khiển (Phase 1c), lần tưới tự động được đưa
  vào nhật ký với nhãn "Tự động" **[GIẢ ĐỊNH v1.3]**.
- Chạm vào một dòng mở chi tiết hoạt động (chỉ đọc nếu đã xác nhận; có
  "Lặp lại", "Hủy và ghi lại").
- Nút **"+ Ghi nhận hoạt động"** to ở cuối màn (M2-4) thay cho nút nổi
  trên màn này; mở WF-07 với vườn đang lọc được điền sẵn.
- Số liệu mẫu cần sửa: M1-4 có "Tỉa cành" kèm "Phân: NPK 16-16-8" và một
  dòng "2ỉa cảnh" lỗi chữ.

### WF-26 -- Báo cáo tài chính **[MỚI v1.3, theo M1-8]**

``` text
+----------------------------------+
| < Báo cáo tài chính              |
| [Tất cả vườn v]                  |
| [Mùa vụ] [Tháng này] [Quý này] [Năm nay]|
| +---------+ +---------+ +--------+|
| |Doanh thu| |Chi phí  | |Lợi nhuận||
| |48,0 tr  | |25,5 tr  | |22,5 tr ||
| +---------+ +---------+ +--------+|
| Chỉ gồm bản ghi đã xác nhận      |
|----------------------------------|
| BIỂU ĐỒ TÀI CHÍNH (cột theo tháng)|
| ■ Doanh thu  ■ Chi phí           |
|----------------------------------|
| CHI TIẾT THEO DANH MỤC           |
|   (donut)   Phân bón      40%  > |
|             Thuốc BVTV    35%  > |
|             Nhân công     15%  > |
|             Khác          10%  > |
|----------------------------------|
| THEO VƯỜN                        |
| Vườn A  chi 12,5 tr · thu 28 tr >|
| Vườn B  chi  8,7 tr · thu 20 tr >|
|----------------------------------|
| Mua vật tư nhập kho 12,5 tr      |
| (không tính vào chi phí)    [Kho >]|
| [Xuất Excel/PDF] (1b)            |
+----------------------------------+
```

Lối vào: tab **Báo cáo** trong Thu chi (WF-10). Thanh điều hướng vẫn
sáng ở Thu chi như M1-8.

- **Kỳ:** thêm "Mùa vụ" (mặc định) trước Tháng này / Quý này / Năm nay
  của layout.
- **Ba ô tổng** theo layout. Chi phí theo ADR-017: vật tư đã xuất dùng +
  nhân công + chi phí khác; chỉ bản ghi đã xác nhận. Tiền mua nhập kho
  hiển thị riêng ở cuối màn.
- **Chi tiết theo danh mục** (donut): nhóm theo danh mục sản phẩm của vật
  tư đã xuất (Phân bón, Thuốc BVTV, ...) + Nhân công + từng loại chi phí
  khác. Tối đa 5 nhóm lớn nhất, còn lại gộp "Khác". Mỗi dòng ghi cả số
  tiền và %, chạm để xem các giao dịch. Màu donut phải phân biệt được khi
  in đen trắng (có nhãn trực tiếp).
- **Theo vườn [MỚI v1.3]:** khi chọn "Tất cả vườn", thêm danh sách từng
  vườn (layout chưa vẽ) để so sánh nhanh. Từ Phase 1b có dòng "Chi phí
  chung chưa phân bổ".
- Phase 1a có các phần trên. Phase 1b thêm báo cáo dòng tiền, giá thành/kg
  theo mùa vụ, xuất Excel/PDF.

## 5. Các luồng điều hướng chính

### Luồng A -- Ghi nhận bón phân

``` text
Nút "+ Ghi nhận" hoặc Chi tiết vườn
  -> Bón phân (hoặc "Lặp lại lần trước")
  -> Vườn / khu vực đã điền sẵn, đổi nếu cần (chọn nhiều)
  -> Mùa vụ / giai đoạn tự điền
  -> Thêm một hoặc nhiều sản phẩm từ kho (hoặc "Mua dùng ngay")
  -> Nhập số lượng và liều lượng; xem tồn còn lại
  -> Thêm nhân công nhật và hình ảnh
  -> Xem chi phí vật tư (tạm tính) + nhân công
  -> Lưu nháp hoặc xác nhận
  -> Khi xác nhận: xuất kho, chi phí tính cho (các) vườn
  -> Sau khi đồng bộ: server chốt giá bình quân
```

**[SỬA]** Bắt đầu từ nút ghi nhanh; vườn được điền sẵn thay vì là một
bước riêng.

### Luồng B -- Ghi thu hoạch và bán hàng

``` text
Nút "+ Ghi nhận" hoặc Chi tiết vườn
  -> Ghi thu hoạch
  -> Ngày, mùa vụ, khu vực
  -> Xem cảnh báo thời gian cách ly
  -> Nhập phân loại và sản lượng
  -> Lưu / xác nhận thu hoạch
  -> Bán cho: chọn hoặc tạo phiếu bán (WF-23)
  -> Người mua, kiểu bán, giá hoặc giá trọn gói
  -> Ghi tiền cọc / thanh toán
  -> Xác nhận phiếu bán
  -> Dashboard sản xuất và tài chính được cập nhật
```

**[SỬA]** Thu hoạch và phiếu bán là hai bản ghi riêng.

### Luồng C -- Cấu hình tưới (Phase 1c)

``` text
Tưới
  -> Chọn vườn
  -> Chọn vùng tưới
  -> Kiểm tra công tắc tủ điện, dừng khẩn cấp và độ mới của số đo
  -> Xem giai đoạn sinh trưởng của các khu trong vùng
  -> Cấu hình ngưỡng, giới hạn mỗi lần và mỗi ngày
  -> Kiểm tra hợp lệ và xác nhận
  -> Bộ điều khiển nhận cấu hình phiên bản N
  -> App chỉ hiển thị "đã nhận" sau khi có xác nhận phiên bản N
```

### Luồng D -- Giải quyết xung đột đồng bộ **[MỚI]**

``` text
Chỉ báo đồng bộ "1 xung đột"
  -> WF-18
  -> Mở bản ghi, xem hai phiên bản theo từng trường
  -> Bản nháp: chọn giữ của tôi / lấy bản kia cho từng trường
  -> Đã xác nhận: hủy bản cũ + tạo bản mới
  -> Đồng bộ
```

## 6. Hệ thống thiết kế

### Định hướng hình ảnh

-   Màu chính: xanh nông nghiệp đậm.
-   Màu phụ: xanh lá.
-   Nền: trắng ngà ấm.
-   Cảnh báo: vàng hổ phách.
-   Lỗi: đỏ.
-   Card bo góc, khoảng cách rõ ràng.
-   Chữ tương phản cao để đọc ngoài trời.
-   **[MỚI]** Xu hướng chi phí dùng màu trung tính; màu xanh dành cho kết
    quả tích cực (doanh thu, lợi nhuận, "đã đồng bộ").
-   **[MỚI]** Mockup chỉ là tham chiếu cho các token hình ảnh này
    (ADR-018).
-   **[MỚI v1.2]** Theo layout L1–L3: phần đầu màn hình có ảnh nền vườn
    sầu riêng mờ dần sang nền sáng; thẻ vườn/trang trại nền xanh đậm bo
    góc lớn; hàng tab dạng viên (pill), tab đang chọn nền xanh đậm chữ
    trắng; card trắng bo góc có biểu tượng màu ở tiêu đề khối.
-   **[MỚI v1.2]** Biểu đồ: chi phí màu cam, doanh thu màu xanh lá. Màu cam
    của biểu đồ phải khác rõ màu hổ phách dùng cho cảnh báo
    **[GIẢ ĐỊNH v1.2]**.
-   **[MỚI v1.2]** Ảnh nền chỉ là trang trí: chữ đặt trên ảnh phải có lớp
    phủ đủ tối để đạt tương phản 4,5:1; ảnh nền nhẹ (WebP, có bản dự
    phòng màu trơn khi offline hoặc máy yếu).

### Kiểu chữ và thành phần

-   Font hỗ trợ tốt tiếng Việt như Inter hoặc Be Vietnam Pro.
-   Vùng chạm tối thiểu khoảng 48 logical pixel.
-   Số lớn cho tiền, độ ẩm và sản lượng.
-   Thành phần dùng lại: OrchardCard, MoneySummaryCard,
    ActivityTimelineItem, ProductLineEditor, SensorStatusCard,
    IrrigationControlCard, SyncStatusIndicator.
-   **[MỚI v1.2]** Thành phần theo layout: ScopeHeroCard (thẻ trang
    trại/vườn), OrchardPhotoCard (card danh sách vườn), PillTabBar,
    CurrentStageCard, CostRevenueBarChart, RecentActivityList,
    PhaseGatedSection (khối chỉ hiện khi phase/thiết bị cho phép),
    AttentionBadge.
-   **[MỚI]** Thành phần bổ sung: QuickActionFab, MoneyInput (bàn phím
    VND), MultiOrchardSelector, StockLevelLabel, ConflictResolver,
    DraftBadge, StaleReadingLabel, CommandStateChip (đang chờ / đã xác
    nhận / thất bại).

### Quy ước form

-   Ghi rõ đơn vị cạnh mọi số lượng.
-   Dùng bộ chọn ngày cho trường ngày.
-   Tìm sản phẩm có danh sách gần đây/yêu thích.
-   Tính tổng ngay trên form.
-   Trạng thái nháp/đã xác nhận rõ ràng.
-   Kiểm tra hợp lệ trước khi xác nhận.
-   Không chỉ dựa vào màu để thể hiện trạng thái thiết bị.
-   **[MỚI]** Ngày mặc định = hôm nay; các trường ngữ cảnh khác = lần dùng
    gần nhất.
-   **[MỚI]** Bản ghi đã xác nhận chỉ đọc; "Sửa" nghĩa là hủy + tạo mới.

## 7. Đa kích thước màn hình và trợ năng

-   Hỗ trợ điện thoại nhỏ và thiết bị lớn hơn.
-   Tránh bảng dày đặc trên điện thoại; dùng card và hàng mở rộng.
-   Tôn trọng vùng an toàn và form tự né bàn phím.
-   Hỗ trợ cỡ chữ lớn.
-   Có nhãn cho biểu tượng và trình đọc màn hình.
-   Trạng thái offline và đồng bộ rõ ràng.
-   Xác nhận với thao tác phá hủy hoặc có ý nghĩa tài chính.
-   **[MỚI]** Kiểm thử trên điện thoại Android cấu hình thấp, bộ nhớ ít;
    giới hạn kích thước ảnh và cho xóa ảnh đã tải lên khỏi máy.
-   **[MỚI]** Kiểm tra từ ngữ với nhà vườn miền Tây và Tây Nguyên (ví dụ
    "xử lý ra hoa", "xiết nước", "cắt trái", "thương lái").

## 8. Phân kỳ giao diện

**[SỬA]**

| Phase | Phạm vi giao diện |
| --- | --- |
| Phase 1a | WF-01 đến WF-12, WF-16 (chỉ đồng bộ/hệ thống/tồn âm), WF-17, WF-18 đến WF-24, WF-25, WF-26 (trừ dòng tiền) **[SỬA v1.3]**; tồn kho cơ bản **[SỬA]**; điều hướng Tổng quan / Vườn / Thu chi / IoT / Cài đặt **[ĐÃ CHỐT 2026-12-14]** (tab IoT hiển thị "Kết nối thiết bị" tới khi có 1c); chỉ báo offline và đồng bộ; ảnh đại diện vườn |
| Phase 1b | Thành viên và vai trò, báo cáo dòng tiền, phân bổ chi phí chung, báo cáo mùa vụ và giá thành/kg, cảnh báo thời gian cách ly, xuất nhật ký canh tác, gộp sản phẩm trùng |
| Phase 1c **[MỚI 2026-12-14]** | WF-13, tab IoT trong chi tiết vườn, độ ẩm đất trên WF-02/WF-03/WF-05, đăng ký thiết bị, lịch sử cảm biến và cảnh báo; WF-14, luật tưới và điều khiển bơm, trạng thái bơm trên WF-02/WF-05 (trước là Phase 4) |
| Phase 2 | Khối thời tiết trên WF-02/WF-05 **[v1.2]**, "Công việc sắp tới" và "Nhắc nhở hôm nay" **[v1.2]**, tồn kho nâng cao (kho theo vườn, lô/hạn dùng), WF-15 Thời tiết, nhà cung cấp, sổ công nợ phải thu/phải trả, nhắc việc, báo cáo mở rộng |
| Phase 4 | (đã chuyển lên Phase 1c) **[SỬA 2026-12-14]** |
| Phase 5 | Phân tích, so sánh mùa vụ và gợi ý từ AI |

## 9. Tiêu chí nghiệm thu bản mẫu

-   Người dùng tạo và chuyển qua lại giữa nhiều vườn.
-   Người dùng tạo mùa vụ và ghi ngày của các giai đoạn sinh trưởng.
-   Người dùng ghi hoạt động phun thuốc, bón phân, xử lý gốc với nhiều sản
    phẩm.
-   Chi phí được tính từ số lượng và giá (giá nhập snapshot, giá xuất bình
    quân).
-   Người dùng ghi được phân loại, sản lượng thu hoạch và phiếu bán.
-   Dashboard lọc được theo vườn và theo kỳ.
-   Bản ghi nhập được khi offline và đồng bộ sau.
-   Màn hình IoT phân biệt rõ trực tuyến/mất kết nối, số đo cũ, lệnh đang
    chờ và trạng thái thiết bị đã xác nhận.
-   Điều khiển tưới tuân thủ quy tắc an toàn và xác nhận.
-   **[MỚI]** Mua 10 bao NPK (WF-24) không làm thay đổi Tổng chi; dùng 2
    bao ở Vườn A chỉ cộng chi phí của 2 bao vào Vườn A, và kho còn 8 bao.
-   **[MỚI]** Hai máy cùng dùng một loại vật tư khi offline không bao giờ
    xung đột; tồn kho có thể âm kèm cảnh báo, và giá xuất được chốt khi
    đồng bộ.
-   **[MỚI]** Phiếu bán chỉ được tính một lần trong Tổng thu; khoản thu
    nhập tay giống lần bán đó sẽ có cảnh báo.
-   **[MỚI]** Bản nháp không bao giờ xuất hiện trong các tổng.
-   **[MỚI]** Một lần phun có thể áp dụng cho nhiều vườn và chi phí được
    chia theo cơ sở đã chọn.
-   **[MỚI]** Hai máy cùng sửa một bản nháp khi offline tạo ra xung đột
    hiển thị ở WF-18; bản ghi đã xác nhận không bao giờ bị ghi đè.
-   **[MỚI]** Bản ghi gửi lên với UUID thuộc trang trại khác bị server từ
    chối.
-   **[MỚI]** Ghi một hoạt động thường lệ bằng "Lặp lại lần trước" mất
    không quá 4 lần chạm cộng phần nhập số lượng.
-   **[MỚI]** (Phase 1c) Tưới tự động tạm dừng khi khu vực vào giai đoạn
    chuẩn bị làm bông / kích thích ra hoa, và cảm biến bị kẹt số đo sẽ
    làm dừng tưới.
-   **[SỬA 2026-12-14]** Vườn chưa có thiết bị không hiển thị bất kỳ số đo
    cảm biến hay trạng thái bơm nào; trước Phase 2 không có số liệu thời
    tiết; "sức khỏe cây" không hiển thị ở đâu cả (kể cả ô trống hoặc số
    mẫu). Tab IoT của trang trại chưa có thiết bị hiển thị "Kết nối thiết
    bị".
-   **[MỚI 2026-12-14]** Vườn đã chốt mùa vụ mà chưa tạo mùa vụ mới hiển
    thị "Chuẩn bị" trên card; tạo mùa vụ mới thì đổi thành "Đang hoạt
    động".
-   **[MỚI v1.2]** Nhập kho 10 bao NPK không làm thay đổi cột chi phí của
    biểu đồ; xuất 2 bao cho Vườn A làm tăng cột chi phí của tháng đó (ở
    phạm vi "Tất cả vườn" và "Vườn A"), không làm thay đổi biểu đồ của Vườn
    B.
-   **[MỚI v1.2]** Chọn một vườn ở thẻ phạm vi của Tổng quan thì mọi khối
    lọc theo vườn đó, và lựa chọn được giữ sau khi mở lại ứng dụng.
-   **[MỚI v1.3]** Tổng các nhóm trong "Chi tiết theo danh mục" (WF-26)
    bằng đúng ô Chi phí của cùng kỳ và cùng phạm vi vườn.
-   **[MỚI v1.3]** Năng suất TB (WF-05) = tổng kg thu hoạch đã xác nhận /
    số cây đang cho trái; đổi số cây ở khu vực thì số này cập nhật.
-   **[MỚI v1.3]** Ghi một lần phun 2 sản phẩm + 1 công theo bố cục M1-5
    hiển thị đúng tổng chi phí trước khi lưu, và nhật ký WF-25 hiển thị
    đúng số tiền đó sau khi xác nhận.

## 10. Câu hỏi mở về layout **[MỚI v1.2]**

| # | Câu hỏi | Lựa chọn tạm trong v1.2 |
| --- | --- | --- |
| L-1 | Layout L4 ("Vườn của tôi": tab Khám phá / Video / Vườn của tôi; thanh điều hướng Tổng quan / Nông sản / **Quét** / Chăm sóc / Quản lý; thẻ "Việc nên làm tiếp" có tiến độ 2/7 bước; danh sách "Ghi nhanh") khác hẳn phong cách và điều hướng của L1–L3. Có giữ hướng này không, hay chỉ lấy một vài ý? | **Chưa áp dụng.** Một số ý có thể dùng lại mà không đổi điều hướng: danh sách "Ghi nhanh" theo giai đoạn (gợi ý trong menu "+ Ghi nhận"), thẻ "Việc nên làm tiếp" (cần Task/Reminder, Phase 2). Nút "Quét" cần làm rõ quét gì (mã QR cây/khu, bao bì vật tư, hay chẩn đoán lá bệnh). |
| L-2 | "Sức khỏe cây 72%" (L3) được tính từ đâu? | Ẩn. Chưa có nguồn dữ liệu và định nghĩa; có thể là đánh giá thủ công theo khu vực hoặc AI chẩn đoán ảnh (Phase 5). |
| L-3 | Ô 4 thanh điều hướng ở Phase 1: Nhật ký hay IoT "sắp ra mắt"? | **[ĐÃ CHỐT 2026-12-14]** IoT ở ô 4 từ Phase 1; Nhật ký chuyển thành chip/tab (mục 2). |
| L-4 | Kho vật tư nằm trong tab Cài đặt có hợp lý không? | Có, nhóm "Kho và danh mục" ở đầu Cài đặt, thêm lối vào từ Thu chi **[GIẢ ĐỊNH v1.2]**. |
| L-5 | Tab thứ 5 của chi tiết vườn: "Thu hoạch" (L3) hay "Thêm" (L1)? | Thu hoạch **[GIẢ ĐỊNH v1.2]**. |
| L-6 | Ô "Lợi nhuận tháng" trên card vườn (L2) | Thay bằng "Chi phí vụ", sau khi có doanh thu thì "Lãi vụ" **[GIẢ ĐỊNH v1.2]**. |
| L-7 | Biểu đồ: đường 7 ngày / 30 ngày / 1 năm (L1) hay cột 6 tháng (L3)? | Cột theo tháng, 6 tháng hoặc theo mùa vụ **[GIẢ ĐỊNH v1.2]**. |
| L-8 **[v1.3]** | Layout M1 và M2 có hai phiên bản khác nhau cho Danh sách vườn, Chi tiết vườn, Nhật ký và Thời tiết. Phiên bản nào là chính? | Lấy phần tốt của mỗi bản như mô tả ở từng WF; ưu tiên M2 cho Danh sách vườn và Chi tiết vườn, M1 cho Ghi nhận hoạt động và Báo cáo tài chính **[GIẢ ĐỊNH v1.3]**. |
| L-9 **[v1.3]** | Ô 5 thanh điều hướng: M1 ghi "Cài đặt", M2 ghi "Khác". Ô 4 vẫn là IoT trong mọi layout. | **[ĐÃ CHỐT 2026-12-14]** Ô 4 = IoT; ô 5 = \"Cài đặt\". |
| L-10 **[v1.3]** | Trạng thái "Chuẩn bị" của Vườn C (M2-2) nghĩa là gì: vườn mới trồng chưa cho trái (kiến thiết cơ bản), hay vườn chuẩn bị vào vụ? | **[ĐÃ CHỐT 2026-12-14]** Chuẩn bị vào vụ hoặc sang năm mới; trạng thái hiển thị tính ra (WF-03). |
| L-11 **[v1.3]** | Nhãn "Tốt" / "Cần theo dõi" trên card vườn (M2-2) | Từ Phase 1c, chỉ dựa trên ngưỡng cảm biến (xem WF-03); không suy ra sức khỏe cây. |
| L-12 **[v1.3]** | Số liệu mẫu lệch giữa các layout (Vườn C: 1,8 ha/600 cây, 1,2 ha/400 cây, 1,0 ha/300 cây; ngày dự kiến kết thúc 15/01/2027 và 20/02/2027; Actara 25WG tính bằng lít) | Đơn vị: **[ĐÃ CHỐT 2026-12-14]** theo chủng loại (WF-22), nên Actara 25WG tính bằng g. Diện tích/số cây: tài liệu dùng Vườn A 1,5 ha/500 cây, Vườn B 2,0 ha/700 cây, Vườn C 1,8 ha/600 cây; layout nên vẽ lại theo bộ số này. |
| L-13 **[2026-12-14]** | Điều khiển tưới (bật/tắt bơm, tưới tự động, WF-14) có đưa vào Phase 1 cùng giám sát không? | **[ĐÃ CHỐT 2026-12-14]** Có: cả giám sát và điều khiển tưới vào Phase 1c. |
