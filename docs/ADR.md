# AgriFarm -- Hồ sơ quyết định kiến trúc (ADR)

**Phiên bản:** 1.3\
**Trạng thái:** Đề xuất / các quyết định nền tảng (v1.1 sau review thiết kế; v1.2 và v1.3 cập nhật theo layout màn hình 2026-12-10 và 2026-12-14)\
**Sản phẩm:** AgriFarm -- Quản lý vườn sầu riêng\
**Ngày:** 2026-12-14 (v1.3), 2026-12-10 (v1.2), 2026-12-09 (v1.1)

## 0. Ghi chú phiên bản

### 0.00 Quyết định của chủ sản phẩm ngày 2026-12-14 **[ĐÃ CHỐT]**

1. **IoT làm ngay từ giai đoạn 1.** Tab IoT ở ô 4 thanh điều hướng từ
   Phase 1; giám sát cảm biến (trước là Phase 3) chuyển lên **Phase 1c**.
   **Điều khiển tưới (trước là Phase 4) cũng vào Phase 1c** (mục 7.1 dòng 15).
2. **"Chuẩn bị"** = vườn chuẩn bị vào vụ hoặc chuẩn bị sang năm mới; là
   trạng thái hiển thị tính ra (mục 3).
3. **Đơn vị vật tư theo chủng loại**; đơn vị gốc gợi ý theo nhóm và dạng
   thuốc (mục 3).

### 0.0 Thay đổi v1.3 (2026-12-14)

Cập nhật theo layout các màn tiếp theo (ảnh trong
`design-v1.1/layouts-2026-12-14/`). Chi tiết giao diện ở
UI_UX_WIREFRAMES.md v1.3 (WF-03, WF-05, WF-07, WF-13, WF-14, WF-15 và màn
mới WF-25 Nhật ký chăm sóc, WF-26 Báo cáo tài chính).

| Hạng mục | Thay đổi v1.3 |
| --- | --- |
| Mô hình dữ liệu | Số cây đang cho trái theo khu vực (để tính năng suất kg/cây); nhân công ghi theo số công × đơn giá; thêm loại hoạt động mặc định; quy tắc cảnh báo phun thuốc theo thời tiết (Phase 2). Xem mục 3. |
| API | Thêm endpoint báo cáo tài chính theo danh mục và theo vườn, nhật ký có phân trang, sản lượng mùa vụ (mục 3). |
| Quyết định mở | Thêm mục 12–14 ở 7.1. |

### 0.1 Thay đổi v1.2 (2026-12-10)

Cập nhật theo layout màn hình Tổng quan, Danh sách vườn và Tổng quan theo
vườn (ảnh trong `design-v1.1/layouts-2026-12-10/`). Chi tiết giao diện ở
UI_UX_WIREFRAMES.md v1.2. Ký hiệu: **[SỬA v1.2]**, **[MỚI v1.2]**,
**[GIẢ ĐỊNH v1.2]**.

| Hạng mục | Thay đổi v1.2 |
| --- | --- |
| Nguồn chuẩn | ADR-018: layout L1–L3 thay mockup làm định hướng hình ảnh cho ba màn tương ứng; layout L4 chưa áp dụng. |
| Mô hình dữ liệu | Orchard có ảnh đại diện; GrowthStage có ngày dự kiến kết thúc; nhãn trạng thái ACTIVE đổi thành "Đang hoạt động"; cờ "Cần chú ý" là giá trị tính ra, không lưu (mục 3). |
| API | Thêm endpoint tổng hợp cho Tổng quan và danh sách vườn (mục 3). |
| Phân kỳ | Ghi rõ khối nào trên Tổng quan hiện ở phase nào (mục 6). |

### 0.2 Thay đổi v1.1

Ký hiệu đánh dấu thay đổi trong tài liệu:

- **[MỚI]** mục hoặc quyết định mới thêm ở v1.1.
- **[SỬA]** nội dung có sẵn đã được sửa ở v1.1.
- **[GIẢ ĐỊNH]** câu trả lời đề xuất cho một câu hỏi còn mở. Đây là phỏng
  đoán tốt nhất từ buổi review và cần chủ sản phẩm xác nhận trước khi
  triển khai. Tất cả được liệt kê lại ở mục 9.
- **[ĐÃ CHỐT]** quyết định đã được chủ sản phẩm xác nhận.

Tóm tắt thay đổi v1.1:

| Hạng mục | Thay đổi |
| --- | --- |
| Nguồn chuẩn | Wireframe + ADR là nguồn chuẩn cho Phase 1; mockup chỉ là định hướng hình ảnh (ADR-018). |
| Đồng bộ offline | Thêm ADR-016: version, tombstone, ghi có điều kiện, quy tắc xung đột theo loại dữ liệu, kiểm tra quyền sở hữu. |
| Hạch toán | Thêm ADR-017: vật tư mua vào kho, chi phí tính theo vườn ở mỗi lần sử dụng **[ĐÃ CHỐT]**; phân bổ chi phí chung, bản nháp, làm tròn, khóa sổ. |
| Tồn kho | Tồn kho cơ bản (nhập, xuất khi dùng, kiểm kê, giá bình quân gia quyền) chuyển từ Phase 2 lên Phase 1a. |
| Snapshot tài chính | Làm rõ ADR-014: server tính lại thành tiền từ snapshot của client, không bao giờ thay giá snapshot. |
| An toàn tưới | Mở rộng ADR-009: theo giai đoạn sinh trưởng, giới hạn theo ngày, kiểm tra cảm biến bất thường, khóa liên động nhiều vùng, TTL tương đối, nút dừng khẩn cấp vật lý. |
| Mô hình dữ liệu | Thêm Unit, Buyer, Sale, Payment, CostAllocation, GrowthStageTemplate, ActivityType, Variety, Attachment, Task, AuditLog, SyncChange và các thực thể khác. |
| Bảo mật | Thêm kiểm tra quyền sở hữu với UUID từ client, mô hình vai trò, mã hóa CSDL trên máy, xóa EXIF, xóa tài khoản, tuân thủ Luật Bảo vệ dữ liệu cá nhân. |
| Phân kỳ | Tách Phase 1 thành 1a / 1b; đưa công nợ, cảnh báo IoT và nhắc việc ra khỏi màn hình Phase 1; thêm xuất nhật ký canh tác phục vụ truy xuất nguồn gốc. |
| Quyết định mở | Sắp xếp lại mục 7; các quyết định chặn schema Phase 1 được đưa lên đầu, kèm đề xuất. |

## 1. Bối cảnh sản phẩm

AgriFarm là ứng dụng di động Flutter để quản lý nhiều vườn sầu riêng của
một chủ trang trại. Ứng dụng bao gồm hồ sơ vườn, mùa vụ, hoạt động canh
tác, sử dụng phân bón và thuốc bảo vệ thực vật, chi phí, doanh thu, thu
hoạch, thời tiết, giám sát IoT và tưới thông minh.

Bản phát hành đầu tiên ưu tiên ghi chép thực tế về canh tác và tài chính.
Phần cứng IoT là mới và sẽ được đưa vào ở các phase sau, nhưng kiến trúc
ban đầu phải chừa chỗ cho IoT mà không cần thiết kế lại lớn.

**[MỚI]** Nhật ký canh tác còn phục vụ truy xuất nguồn gốc. Truy xuất
nguồn gốc sầu riêng áp dụng toàn quốc từ ngày 1/7/2026 và yêu cầu ghi
chép từ bón phân, phun thuốc đến thu hoạch, gắn với mã số vùng trồng và
quy trình VietGAP/GlobalGAP
([nguồn](https://vcci.com.vn/tin-tuc/truy-xuat-nguon-goc-tam-ve-giu-thi-truong-ty-usd-cho-sau-rieng-viet)).
Vì vậy dữ liệu ghi từ Phase 1 trở đi phải có đủ các trường cần thiết để
xuất nhật ký theo vườn / mã số vùng trồng.

## 2. Các quyết định kiến trúc

### ADR-001: Flutter cho ứng dụng di động

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Xây dựng ứng dụng di động bằng Flutter và Dart cho
    Android và iOS.
-   **Lý do:** Một codebase cho cả hai nền tảng và trải nghiệm nhất quán
    khi dùng ngoài vườn.
-   **Hệ quả:** Các tích hợp đặc thù nền tảng (camera, thông báo, đồng bộ
    nền, cấu hình Bluetooth/Wi-Fi nếu cần sau này) phải được tách sau các
    service.

### ADR-002: Backend Go dạng modular monolith

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Backend trên cloud viết bằng Go theo cấu trúc modular
    monolith, dùng Gin cho định tuyến HTTP.
-   **Lý do:** Triển khai và vận hành đơn giản hơn microservices giai đoạn
    đầu, nhưng vẫn giữ ranh giới nghiệp vụ rõ ràng.
-   **Hệ quả:** Các module phải có interface rõ ràng và không phụ thuộc
    chéo vào bảng dữ liệu của nhau. Có thể tách thành service riêng khi
    quy mô đòi hỏi.

### ADR-003: PostgreSQL là hệ thống lưu trữ gốc

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Dùng PostgreSQL làm cơ sở dữ liệu gốc cho dữ liệu
    nghiệp vụ.
-   **Lý do:** Giao dịch chặt chẽ và toàn vẹn quan hệ phù hợp với dữ liệu
    trang trại, hoạt động, tồn kho và tài chính.
-   **Hệ quả:** Dùng khóa UUID, khóa ngoại, index, migration và
    `NUMERIC(18,2)` cho tiền. Redis không phải là nguồn dữ liệu gốc.
-   **[SỬA] Độ chính xác số:** tiền `NUMERIC(18,2)` (thực tế VND lưu số
    nguyên); số lượng `NUMERIC(18,3)`; đơn giá `NUMERIC(18,4)` để giá theo
    gram hoặc ml không bị cắt. Mọi dòng của bảng được đồng bộ đều có
    `farm_id`, `version`, `created_at`, `updated_at` (giờ server) và
    `deleted_at` (xem ADR-016).

### ADR-004: Nhập liệu offline-first trên di động

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Dùng Drift/SQLite trên máy và đồng bộ với API cloud
    khi có kết nối.
-   **Lý do:** Người dùng có thể làm việc ở vườn có sóng yếu hoặc mất
    sóng.
-   **Hệ quả:** Mỗi bản ghi tạo trên máy có UUID. Trạng thái đồng bộ gồm
    LOCAL_ONLY, PENDING, SYNCING, SYNCED, FAILED và CONFLICT. Xung đột tài
    chính không được âm thầm ghi đè giao dịch đã xác nhận.
-   **[SỬA]** Giao thức đồng bộ và quy tắc xung đột được định nghĩa ở
    ADR-016. Cấu hình tưới và lệnh điều khiển bơm **chỉ hoạt động khi
    online** và không bao giờ được xếp hàng đợi khi offline.
-   **[MỚI]** CSDL trên máy được mã hóa (SQLCipher hoặc tương đương) và
    ứng dụng hỗ trợ khóa bằng PIN / vân tay (tùy chọn).

### ADR-005: Riverpod để quản lý state trong Flutter

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Dùng Riverpod cho dependency injection và state của
    ứng dụng.
-   **Lý do:** Hỗ trợ tách biệt theo tính năng, dễ kiểm thử và xử lý luồng
    dữ liệu bất đồng bộ.
-   **Hệ quả:** Provider nên được phân theo tính năng và không đặt logic
    nghiệp vụ trong widget.

### ADR-006: Clean Architecture tổ chức theo tính năng

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Mỗi tính năng Flutter chia thành các tầng data, domain
    và presentation.
-   **Lý do:** Giữ UI, quy tắc nghiệp vụ và chi tiết lưu trữ/mạng có thể
    kiểm thử độc lập.
-   **Hệ quả:** Repository là ranh giới giữa logic domain và nguồn dữ liệu
    local/cloud.

### ADR-007: MQTT và EMQX cho thông điệp IoT

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Dùng EMQX làm MQTT broker cho dữ liệu đo từ ESP32,
    trạng thái thiết bị, lệnh, xác nhận và cấu hình.
-   **Lý do:** MQTT nhẹ, phù hợp với thiết bị hạn chế tài nguyên và kết nối
    chập chờn.
-   **Hệ quả:** Dùng TLS, thông tin xác thực riêng cho từng thiết bị, ACL
    theo topic, ID duy nhất cho mỗi thông điệp/lệnh, xác nhận (ack), thời
    hạn lệnh và trạng thái Last Will.

### ADR-008: ESP32 với firmware PlatformIO / ESP-IDF

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Bộ điều khiển ngoài vườn dùng ESP32, firmware viết bằng
    PlatformIO tương thích ESP-IDF.
-   **Lý do:** Phần cứng phổ biến, có Wi-Fi và đủ GPIO/ngoại vi.
-   **Hệ quả:** Hiệu chuẩn cảm biến, bảo vệ vỏ hộp, watchdog, quy tắc an
    toàn tại chỗ và cách ly điện an toàn là các yêu cầu thiết kế bắt buộc.
-   **[MỚI] Yêu cầu điện tối thiểu:** ESP32 chỉ điều khiển cuộn hút của
    contactor qua relay cách ly, không bao giờ đóng cắt trực tiếp tải của
    bơm. Tủ điện có CB chống giật (RCD), chống sét lan truyền, vỏ chuẩn
    IP65, **công tắc dừng khẩn cấp vật lý** và **công tắc chọn chế độ
    Tay / Tắt / Tự động** có báo vị trí về bộ điều khiển. Việc lắp đặt do
    thợ điện có chuyên môn thực hiện.

### ADR-009: An toàn tưới tại chỗ, không phụ thuộc cloud

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Các giới hạn an toàn khi tưới và hành vi dự phòng đã
    duyệt phải chạy trên bộ điều khiển tại vườn, không chỉ trên cloud.
-   **Lý do:** Mất mạng không được khiến bơm chạy mãi hoặc thực hiện lệnh
    đã cũ.
-   **Hệ quả:** Bắt buộc có thời gian chạy tối đa, lượng nước tối đa (tùy
    chọn), kiểm tra độ mới của số đo cảm biến, chống chạy khô bơm, khóa
    liên động phần cứng và thời hạn lệnh. Mất kết nối cloud phải đưa hệ
    thống về trạng thái an toàn đã cấu hình.
-   **[MỚI] Quy tắc bắt buộc bổ sung:**
    1.  **Theo giai đoạn sinh trưởng.** Mỗi luật tưới (IrrigationRule)
        khai báo các giai đoạn được phép chạy. Khi một khu vực thuộc vùng
        tưới chuyển sang FLOWERING_PREPARATION hoặc FLOWER_INDUCTION (giai
        đoạn nhà vườn thường chủ động xiết nước), tưới tự động tạm dừng và
        báo cho chủ vườn. Bật lại phải do người dùng chủ động. Ứng dụng
        không khuyến nghị ngưỡng tưới.
    2.  **Giới hạn theo ngày** ngoài giới hạn mỗi lần: tổng thời gian chạy
        tối đa mỗi ngày và số lần khởi động tối đa mỗi ngày.
    3.  **Kiểm tra cảm biến bất thường.** Dừng và báo lỗi cảm biến nếu đã
        tưới N phút mà độ ẩm không tăng, hoặc số đo đứng yên quá thời gian
        cấu hình. Khi một vùng có nhiều đầu dò, dùng giá trị trung vị.
    4.  **Kiểm tra cấu hình:** ngưỡng bắt đầu < ngưỡng dừng; thời gian và
        lưu lượng nằm trong giới hạn phần cứng. Cấu hình luật có số phiên
        bản; ứng dụng chỉ hiển thị luật "đang áp dụng" khi bộ điều khiển
        xác nhận đúng phiên bản đó.
    5.  **Thời hạn lệnh tương đối:** lệnh mang TTL tính bằng giây kể từ
        lúc nhận, vì đồng hồ bộ điều khiển có thể sai sau khi mất điện.
    6.  **Trạng thái khi có điện lại:** bơm TẮT và mọi van ĐÓNG.
    7.  **Trình tự:** mở van trước rồi mới chạy bơm; dừng bơm trước rồi
        mới đóng van.
    8.  **Khóa liên động khi dùng chung bơm:** khi một bơm/nguồn nước cấp
        cho nhiều vùng, giới hạn số vùng được mở cùng lúc.
    9.  **Nút dừng trong app không phải là dừng khẩn cấp.** Nút được đặt
        tên "Dừng tưới" và phụ thuộc vào mạng và broker. Công tắc dừng
        khẩn cấp vật lý (ADR-008) mới là dừng khẩn cấp.
    10. **Đơn vị độ ẩm:** độ ẩm đất được lưu và hiển thị dưới dạng độ ẩm
        thể tích (VWC %) đã hiệu chuẩn. Giá trị thô của cảm biến được lưu
        kèm, cùng phiên bản hiệu chuẩn.

### ADR-010: REST API kèm WebSocket cho giao tiếp app–cloud

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Dùng REST API có phiên bản (`/api/v1`) cho CRUD và
    lệnh, WebSocket cho cập nhật trực tiếp trên ứng dụng.
-   **Lý do:** REST đơn giản cho nghiệp vụ; WebSocket phù hợp để xem cảm
    biến và trạng thái thiết bị theo thời gian thực.
-   **Hệ quả:** MQTT vẫn là giao thức nhắn tin của thiết bị. Backend chuyển
    tiếp các sự kiện thiết bị đã được phân quyền tới client WebSocket.
-   **[MỚI]** API công bố phiên bản ứng dụng tối thiểu được hỗ trợ; client
    cũ hơn được yêu cầu cập nhật trước khi đồng bộ.

### ADR-011: Lưu trữ đối tượng tương thích S3

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Lưu ảnh hoạt động và tệp đính kèm trong kho lưu trữ
    đối tượng tương thích S3.
-   **Lý do:** Không nên lưu ảnh dưới dạng blob lớn trong CSDL quan hệ
    chính.
-   **Hệ quả:** CSDL lưu khóa đối tượng và metadata. Truy cập dùng URL ký
    có thời hạn ngắn và kiểm soát quyền.
-   **[MỚI]** Ảnh được nén trên máy và xóa metadata EXIF (kể cả GPS) trước
    khi tải lên. Tệp đính kèm dùng chung cho mọi loại bản ghi (ảnh hoạt
    động, hóa đơn chi phí, giấy tờ thu hoạch). Tải ảnh dùng hàng đợi riêng
    và có tùy chọn "chỉ tải khi có Wi-Fi"; bản ghi không phải chờ ảnh tải
    xong mới đồng bộ.

### ADR-012: Docker Compose cho triển khai ban đầu

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Đóng gói hệ thống cloud ban đầu bằng Docker Compose.
-   **Lý do:** Triển khai đơn giản và lặp lại được cho môi trường
    production đầu tiên.
-   **Hệ quả:** Có health check, volume lưu trữ bền, quản lý secret, sao
    lưu, TLS termination và quy trình khôi phục được ghi lại. Chỉ chuyển
    sang orchestration khi nhu cầu vận hành thực sự cần.

### ADR-013: Lớp trừu tượng cho nhà cung cấp thời tiết

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Tích hợp thời tiết qua adapter ở backend thay vì gọi
    trực tiếp từ Flutter.
-   **Lý do:** Bảo vệ API key, cache tập trung, chuẩn hóa dữ liệu trả về
    và cho phép đổi nhà cung cấp.
-   **Hệ quả:** Lưu thời điểm phát hành dự báo, thời điểm dự báo có hiệu
    lực, vị trí, nhà cung cấp và thời điểm lấy dữ liệu. Cảnh báo thời tiết
    hỗ trợ ra quyết định nhưng không chỉ định việc phun thuốc.
-   **[SỬA]** Dự báo lấy theo tọa độ GPS của từng vườn, không theo tỉnh
    thành.

### ADR-014: Snapshot tài chính và khả năng kiểm toán

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Lưu đơn giá và thành tiền dưới dạng snapshot bất biến
    trên các bản ghi đã xác nhận. Lưu vết kiểm toán cho mọi thay đổi và
    hủy bỏ.
-   **Lý do:** Giá thay đổi sau này không được làm thay đổi chi phí lịch
    sử của trang trại.
-   **Hệ quả:** Dùng số thập phân, tính lại ở server, trạng thái rõ ràng
    DRAFT/CONFIRMED/VOIDED và idempotency key cho các lần ghi có thể thử
    lại. Tránh ghi nhận chi phí hai lần khi một hoạt động cũng tạo giao
    dịch tài chính.
-   **[SỬA] Ý nghĩa của "tính lại ở server":** đơn giá snapshot là giá
    người dùng đã thấy và chấp nhận trên máy. Server tính lại
    `thành tiền = số lượng × đơn giá snapshot` (có quy đổi đơn vị) và từ
    chối nếu lệch; server không bao giờ thay snapshot bằng giá hiện hành
    trong danh mục.
-   **[SỬA]** Bản ghi đã CONFIRMED không bao giờ được sửa. Muốn điều chỉnh
    thì HỦY (VOID) bản gốc và tạo bản ghi mới liên kết qua `replaces_id`.
    Quy tắc chống ghi nhận trùng nằm ở ADR-017.
-   **[SỬA]** Snapshot áp dụng cho giá nhập kho và giá bán. Chi phí vật tư
    dùng trong hoạt động là một lần xuất kho, được server tính theo giá
    bình quân gia quyền (ADR-017).

### ADR-015: Lưu trữ dữ liệu IoT theo module

-   **Trạng thái:** Đã chấp nhận
-   **Quyết định:** Lưu số đo thô của cảm biến kèm giờ thiết bị và giờ
    server nhận; thiết kế sẵn cho phân vùng/tổng hợp khi dữ liệu tăng.
-   **Lý do:** Dữ liệu đo tăng nhanh hơn nhiều so với dữ liệu nghiệp vụ
    thông thường.
-   **Hệ quả:** Bắt đầu với phân vùng PostgreSQL hoặc extension time-series
    tương thích khi cần. Xác định chính sách lưu giữ và tổng hợp theo
    giờ/ngày trước khi đạt quy mô production.

### ADR-016: Giao thức đồng bộ và xử lý xung đột **[MỚI]**

-   **Trạng thái:** Đề xuất
-   **Quyết định:** Đẩy lên bằng hàng đợi thao tác, kéo về theo con trỏ
    thay đổi (change cursor), version do server cấp và quy tắc xung đột
    theo từng loại dữ liệu.
-   **Lý do:** ADR-004 mới định nghĩa trạng thái đồng bộ, chưa nói cách
    phát hiện và xử lý xung đột. Thiếu một giao thức chung, mỗi module sẽ
    xử lý xung đột một kiểu.
-   **Cơ chế:**
    -   Mỗi dòng được đồng bộ có `version` do server tăng, `updated_at`
        theo giờ server và `deleted_at` (tombstone). Không bao giờ dùng
        giờ trên điện thoại để phân xử xung đột.
    -   **Đẩy lên (push):** client gửi các thao tác trong hàng đợi, mỗi
        thao tác có idempotency key và `base_version`. Server chỉ ghi khi
        `base_version` bằng version hiện tại; nếu không thì trả về CONFLICT
        kèm bản trên server.
    -   **Kéo về (pull):** client yêu cầu các thay đổi kể từ con trỏ của
        mình, trong phạm vi các trang trại người dùng là thành viên. Có
        bao gồm tombstone.
    -   **Kiểm tra quyền sở hữu:** với mỗi lần upsert, server kiểm tra
        dòng đã tồn tại với UUID đó có thuộc trang trại của người gọi
        không, và mọi khóa ngoại (orchard_id, product_id, buyer_id, …) có
        thuộc cùng trang trại không. UUID đã tồn tại ở trang trại khác bị
        từ chối, không bao giờ bị ghi đè.
    -   **Phiên bản schema/ứng dụng:** client gửi phiên bản schema trên
        máy; server từ chối đồng bộ từ client thấp hơn phiên bản tối thiểu
        được hỗ trợ.
-   **Quy tắc xung đột theo loại dữ liệu:**

| Dữ liệu | Tình huống điển hình | Quy tắc |
| --- | --- | --- |
| Hoạt động, thu hoạch, khoản thu/chi ở trạng thái DRAFT | Hai máy cùng sửa một bản nháp | Gộp theo từng trường; nếu cùng một trường bị sửa ở hai nơi → CONFLICT, người dùng chọn. |
| Mọi bản ghi CONFIRMED | Sửa sau khi đã xác nhận | Không cho sửa. Server từ chối ghi đè. Điều chỉnh = HỦY + tạo bản ghi mới. |
| Danh mục (sản phẩm, người mua, đơn vị) | Hai máy cùng tạo "NPK 16-16-8" khi offline | Cho phép. Server đánh dấu khả năng trùng theo tên đã chuẩn hóa; chủ vườn có thể **gộp**, mọi tham chiếu chuyển sang bản được giữ. |
| Vườn, khu vực, mùa vụ | Một máy xóa vườn trong khi máy khác đang ghi hoạt động vào vườn đó | Không xóa cứng. Chỉ lưu trữ (archive); bản ghi con vẫn hợp lệ. |
| Chuyển giai đoạn sinh trưởng | Hai người ghi cùng một lần chuyển giai đoạn với ngày khác nhau | Lưu thành sự kiện, không ghi đè; hiển thị cả hai để chủ vườn xác nhận. |
| Giá sản phẩm | Giá thay đổi khi máy đang offline | Dòng nhập kho giữ snapshot của mình (ADR-014). |
| Nhập / xuất kho | Hai máy cùng dùng một loại vật tư khi offline | Không xung đột: nhập và xuất là sự kiện chỉ ghi thêm; tồn kho được tính ra; cho phép tồn âm kèm cảnh báo; giá xuất do server tính khi đồng bộ (ADR-017). |
| Cấu hình tưới / lệnh điều khiển | — | Chỉ online, không bao giờ xếp hàng đợi. |

-   **Phiên đăng nhập khi offline lâu:** refresh token có hiệu lực ít nhất
    30 ngày **[GIẢ ĐỊNH: 30 ngày]**. Ứng dụng vẫn cho nhập liệu sau khi
    access token hết hạn. Nếu tài khoản bị thu hồi trong thời gian đó, các
    bản ghi chờ đồng bộ bị từ chối và hiển thị ở màn hình đồng bộ.
-   **Hệ quả:** ứng dụng cần màn hình trạng thái đồng bộ (đang chờ, lỗi,
    xung đột) với thao tác thử lại và giải quyết (WF-18).

### ADR-017: Quy tắc hạch toán và tồn kho cơ bản **[MỚI]**

-   **Trạng thái:** Đề xuất. Quy tắc 1 **[ĐÃ CHỐT 2026-12-09]**: chủ sản
    phẩm xác nhận vật tư được mua vào kho và chi phí được ghi nhận theo
    từng vườn ở mỗi lần sử dụng.
-   **Quyết định:** Vật tư được mua vào kho của trang trại. Mua là một lần
    nhập kho (chi tiền, nhưng chưa phải chi phí). Mỗi hoạt động dùng vật
    tư là một lần xuất kho, và chi phí của lần xuất đó được tính cho
    vườn/khu vực và mùa vụ tương ứng. Một sổ cái (`FinancialTransaction`)
    ghi chi phí và doanh thu; một module tồn kho cơ bản
    (`InventoryTransaction`) ghi các biến động kho. **Do đó tồn kho cơ bản
    chuyển từ Phase 2 lên Phase 1a.**
-   **Lý do:** Khớp với cách chủ vườn đang vận hành, cho ra chi phí thật
    theo từng vườn và mùa vụ, và loại bỏ rủi ro đếm trùng giữa "mua phân"
    và "bón phân".
-   **Quy tắc:**
    1.  **Vật tư luôn đi qua kho [ĐÃ CHỐT].**
        -   Mua sản phẩm (WF-24 Nhập kho) → phiếu nhập kho có số lượng và
            đơn giá; ghi nhận một khoản chi tiền; **không phải chi phí
            canh tác**.
        -   Dòng sản phẩm trong hoạt động (ActivityProduct) → xuất kho;
            **chi phí = số lượng × đơn giá bình quân gia quyền**
            **[GIẢ ĐỊNH: phương pháp tính giá]**, tính cho vườn/khu vực
            của hoạt động.
        -   "Mua dùng ngay" chỉ là lối tắt trên form hoạt động: tạo phiếu
            nhập và phiếu xuất cùng lúc. Không có đường nào ghi chi phí
            vật tư mà không đi qua kho.
        -   **Tồn đầu kỳ:** khi bắt đầu dùng ứng dụng, chủ vườn có thể
            nhập số lượng vật tư đang có kèm đơn giá.
    2.  **Nhân công** nhập trong hoạt động (công nhật) là chi phí của hoạt
        động đó và là một khoản chi tiền. Lương tháng là chi phí cấp trang
        trại, được phân bổ theo quy tắc 4.
    3.  **Ý nghĩa của "Tổng chi".** Trên Dashboard và màn Thu chi,
        **Tổng chi = chi phí canh tác đã ghi nhận**: vật tư đã dùng + nhân
        công + chi phí khác (và từ 1b là chi phí chung được phân bổ). Tiền
        mua vật tư được hiển thị riêng là **"Tiền mua vật tư (nhập kho)"**
        kèm **giá trị tồn kho** hiện tại, để chủ vườn vẫn thấy tiền đã
        chi. Báo cáo **Dòng tiền** là góc nhìn phụ (Phase 1b).
    4.  **Phân bổ chi phí chung.** Khoản chi không có `orchard_id` là chi
        phí cấp trang trại. Khi xem từng vườn, khoản này được phân bổ theo
        diện tích (mặc định) **[GIẢ ĐỊNH]**, số cây hoặc tỷ lệ nhập tay.
        Kết quả phân bổ được lưu thành snapshot `CostAllocation` để khi
        thêm vườn mới thì số của kỳ đã khóa không thay đổi. "Tất cả vườn"
        luôn bằng tổng các vườn cộng chi phí trang trại chưa phân bổ. Vật
        tư không bao giờ là chi phí chung: mỗi lần xuất kho đều ghi rõ
        vườn.
    5.  **Nguồn doanh thu.** Phiếu bán (Sale) đã xác nhận là nguồn doanh
        thu duy nhất cho lần bán đó. Form ghi thu thủ công cảnh báo khi
        người dùng ghi "bán sầu riêng" có thể trùng với một phiếu bán.
    6.  **Bản nháp** không được tính vào bất kỳ tổng nào và không làm thay
        đổi tồn kho; Dashboard hiển thị riêng số bản nháp chưa xác nhận.
    7.  **Ngày ghi nhận:** chi phí dùng ngày phát sinh (ngày làm việc);
        dòng tiền dùng ngày thanh toán.
    8.  **Làm tròn:** làm tròn từng dòng về VND nguyên rồi mới cộng. Không
        chỉ làm tròn tổng. Đơn giá bình quân giữ 4 số lẻ (`NUMERIC(18,4)`).
    9.  **Khóa sổ:** khi một mùa vụ đã chốt, bản ghi của mùa vụ đó chỉ
        được điều chỉnh bằng bút toán điều chỉnh mới.
    10. **So sánh:** mọi phần trăm tăng/giảm phải ghi rõ so với kỳ nào.
        Mặc định so với cùng giai đoạn của mùa vụ trước **[GIẢ ĐỊNH]**.
    11. **Giá thành/kg** chỉ hiển thị khi mùa vụ đã có sản lượng thu
        hoạch; trước đó giao diện hiển thị "chi phí đến nay".
-   **Quy tắc tồn kho khi dùng offline:**
    1.  Tồn kho được **tính ra** từ các lần nhập và xuất, không lưu thành
        một con số có thể sửa, nên hai máy không thể xung đột về số tồn.
    2.  **Cho phép tồn âm kèm cảnh báo** khi offline hoặc khi chủ vườn ghi
        sử dụng trước khi nhập phiếu mua. Màn kho liệt kê các mặt hàng âm
        để chủ vườn nhập bổ sung phiếu nhập hoặc điều chỉnh.
    3.  **Giá xuất kho do server tính** khi đồng bộ, theo giá bình quân tại
        ngày hoạt động, vì phiếu nhập từ máy khác có thể làm thay đổi giá
        bình quân. Trên máy hiển thị chi phí "tạm tính" cho đến khi đồng
        bộ. Đây là ngoại lệ so với snapshot giá ở ADR-014, vốn vẫn áp dụng
        cho giá nhập và giá bán.
    4.  Phiếu nhập ghi lùi ngày, trước các lần xuất đã có, sẽ làm tính lại
        giá của các lần xuất đó, trừ khi mùa vụ đã khóa; khi đã khóa thì
        tạo bút toán điều chỉnh.
    5.  Kiểm kê ghi một bút toán điều chỉnh kèm lý do (hao hụt, hỏng, đếm
        sai).
    6.  Phase 1a chỉ có một kho chung cấp trang trại; nhiều kho (theo
        vườn) ở Phase 2.
-   **Vẫn ở Phase 2:** nhà cung cấp, công nợ phải trả nhà cung cấp, nhiều
    kho, theo dõi lô/hạn dùng, đơn đặt hàng.

### ADR-018: Nguồn chuẩn cho thiết kế **[MỚI]**

-   **Trạng thái:** Đề xuất
-   **Quyết định:** Với Phase 1, `UI_UX_WIREFRAMES.md` và tài liệu ADR này
    là nguồn chuẩn. Mockup chỉ quy định định hướng hình ảnh (màu sắc,
    card, kiểu chữ) và phải được vẽ lại cho khớp wireframe Phase 1 trước
    khi cho người dùng thử.
-   **Lý do:** Mockup có điều hướng, cấu trúc tab, form nhật ký khác, và
    hiển thị tính năng Phase 3–4 (IoT, tưới) như thể có trong bản đầu.
-   **Hệ quả:** Mọi mockup dùng để quảng bá phải ghi rõ IoT, tưới và thời
    tiết là tính năng trong lộ trình.
-   **[SỬA v1.2]** Layout ngày 2026-12-10 (L1 Tổng quan, L2 Danh sách vườn,
    L3 Tổng quan theo vườn) thay mockup làm định hướng hình ảnh cho WF-02,
    WF-03 và WF-05. Wireframe v1.2 đã điều chỉnh các layout này theo phạm
    vi phase: khối cảm biến, bơm, thời tiết và "sức khỏe cây" bị ẩn cho tới
    phase có nguồn dữ liệu; thanh điều hướng giữ Nhật ký ở ô 4 cho tới
    Phase 3 (**[SỬA 2026-12-14]** nay IoT ở ô 4 từ Phase 1). Layout L4
    (phong cách khác, nút Quét) **chưa được áp dụng**
    và là câu hỏi mở (UI_UX_WIREFRAMES.md mục 10).
-   **[MỚI v1.2]** Quy tắc chung: giao diện không bao giờ hiển thị số liệu
    mà phase hiện tại chưa có nguồn (không số mẫu, không ô trống, không
    "sắp ra mắt" trong màn hình làm việc).

## 3. Mô hình miền dữ liệu cốt lõi

**[SỬA]** Các thực thể thêm ở v1.1 được đánh dấu *(v1.1)*. Tên thực thể
giữ nguyên tiếng Anh vì sẽ dùng trực tiếp trong code.

Danh tính và tổ chức:

-   User, Farm, FarmMember, Role *(v1.1)*

Cấu trúc vườn:

-   Orchard (vườn), OrchardBlock (khu vực)
-   Variety *(v1.1, giống)*, BlockTreeCount *(v1.1, lịch sử số cây: cây
    chết, trồng dặm)*
-   PlantingAreaCode *(v1.1, mã số vùng trồng, gắn với vườn hoặc khu vực)*

Mùa vụ và canh tác:

-   CropCycle (mùa vụ), GrowthStage (giai đoạn sinh trưởng)
-   GrowthStageTemplate *(v1.1, danh sách giai đoạn cấu hình theo trang
    trại)*
-   ActivityType *(v1.1, loại hoạt động cấu hình được, mỗi loại có bộ
    trường riêng)*
-   FarmActivity, ActivityProduct, ActivityLabor
-   ActivityTarget *(v1.1, một hoạt động áp dụng cho nhiều vườn/khu vực,
    chia số lượng)*
-   Task / Reminder *(v1.1, nhắc việc, Phase 2)*

Sản phẩm và đơn vị:

-   ProductCategory, Product, ProductPrice, Supplier
-   Unit, UnitConversion *(v1.1, ví dụ bao 50 kg → kg, chai 1 L → ml)*
-   PesticideInfo *(v1.1: hoạt chất, thời gian cách ly tính bằng ngày, số
    đăng ký)*

Tài chính, kho và bán hàng:

-   Purchase, PurchaseItem, InventoryTransaction **[SỬA: Phase 1a]** (nhập,
    xuất, điều chỉnh; StockBalance là view tính ra)
-   Expense, Revenue, FinancialTransaction
-   CostAllocation *(v1.1, phân bổ chi phí chung)*
-   Harvest, HarvestItem
-   Buyer *(v1.1, thương lái / người mua)*
-   Sale, SaleItem *(v1.1: bán theo kg từng loại hoặc bán trọn gói "bao
    vườn")*
-   Payment *(v1.1: tiền cọc và các lần thanh toán; số còn phải thu được
    tính ra)*

Tệp và kiểm toán:

-   Attachment *(v1.1, thay cho ActivityMedia; gồm loại chủ sở hữu + id)*
-   AuditLog *(v1.1)*, IdempotencyKey *(v1.1)*, SyncChange *(v1.1)*

IoT và tưới:

-   Device, Sensor, SensorReading, DeviceEvent, SensorCalibration *(v1.1)*
-   WaterSource / Pump *(v1.1, nguồn nước / máy bơm)*
-   IrrigationZone, IrrigationZoneBlock *(v1.1, liên kết vùng tưới ↔ khu
    vực)*
-   IrrigationRule (có danh sách giai đoạn được phép, v1.1),
    IrrigationRuleVersion *(v1.1)*, IrrigationCommand, IrrigationLog

Thời tiết và thông báo:

-   WeatherForecast, WeatherObservation, Notification

**[MỚI] Các quan hệ chính:**

-   Farm 1–n Orchard 1–n OrchardBlock. Giao diện Phase 1 giả định mỗi
    người dùng có một trang trại và ẩn bộ chọn trang trại, nhưng dữ liệu
    vẫn giữ `farm_id`.
-   Mùa vụ (CropCycle) thuộc về **vườn**; giai đoạn sinh trưởng có thể ghi
    theo **khu vực**, vì các khu trong cùng vườn thường lệch giai đoạn
    **[GIẢ ĐỊNH]**.
-   Harvest ghi việc thu hái thực tế (ngày, phân loại, kg). Sale ghi giao
    dịch thương mại với người mua và có thể gồm nhiều lần thu hoạch.
-   ActivityLabor chỉ dùng cho công nhật theo việc.
-   Trạng thái vườn: ACTIVE (**Đang hoạt động** [SỬA v1.2], trước là "Đang
    canh tác"), PAUSED (Tạm ngưng), ARCHIVED (Ngừng).
-   **[MỚI v1.2]** `Orchard.cover_photo_id` (tùy chọn) trỏ tới Attachment,
    dùng cho card và thẻ vườn. Ảnh được xóa EXIF và nén.
-   **[MỚI v1.2]** `GrowthStage.expected_end_date` (tùy chọn, người dùng
    nhập) để hiển thị "Dự kiến kết thúc" trên thẻ Giai đoạn hiện tại.
-   **[MỚI v1.2]** Cờ "Cần chú ý" của vườn là giá trị **tính ra**, không lưu
    trong bảng: Phase 1 = có bản nháp chưa xác nhận hoặc xung đột đồng bộ;
    Phase 1b thêm cảnh báo thời gian cách ly; Phase 1c thêm cảnh báo cảm
    biến/thiết bị.
-   **[MỚI v1.2]** API tổng hợp phục vụ layout (REST `/api/v1`):
    `GET /dashboard/summary?orchard_id=&period=` (thu chi, giai đoạn hiện
    tại, hoạt động gần đây) và `GET /dashboard/cost-revenue?orchard_id=&
    granularity=month&from=&to=` (chi phí đã ghi nhận theo ADR-017 và doanh
    thu theo tháng, chỉ bản ghi đã xác nhận); `GET /orchards` trả kèm ghi
    gần nhất, giai đoạn, chi phí vụ và cờ cần chú ý. Khi offline, app tính
    các số này từ dữ liệu Drift trên máy và ghi rõ "tính trên máy, chưa
    đồng bộ" nếu còn bản ghi chờ **[GIẢ ĐỊNH v1.2]**.
-   **[MỚI v1.3]** `BlockTreeCount` ghi thêm số cây **đang cho trái**
    (`bearing_count`) bên cạnh tổng số cây, để tính năng suất TB (kg/cây)
    ở WF-05. Cây trồng dặm chưa cho trái không làm giảm năng suất.
-   **[MỚI v1.3]** `ActivityLabor` lưu `workdays` (số công), `rate_vnd`
    (đơn giá công) và `amount_vnd` (server tính lại = số công × đơn giá,
    theo ADR-014), khớp bố cục "1 công · 300.000đ" của form.
-   **[MỚI v1.3]** `ActivityType` mặc định thêm: Tỉa cành, Tưới nước, Làm
    cỏ (bên cạnh Phun thuốc, Bón phân, Xử lý gốc, Chuẩn bị làm bông, Kích
    thích ra hoa, Khác). Ba loại đầu hiển thị thành tab trên form.
-   **[MỚI v1.3]** Từ Phase 1c, `IrrigationLog` được hiển thị trong nhật ký
    chăm sóc dưới dạng dòng "Tưới tự động", không sao chép thành
    `FarmActivity`.
-   **[MỚI v1.3]** Phase 2: `SprayAdvisoryRule` (ngưỡng khả năng mưa,
    khung giờ, tốc độ gió) để hiển thị gợi ý "cân nhắc dời lịch phun" trên
    màn thời tiết. Chỉ là gợi ý theo thời tiết, không phải khuyến cáo
    nông học.
-   **[MỚI v1.3]** API bổ sung: `GET /reports/finance?orchard_id=&period=`
    (doanh thu, chi phí, lợi nhuận, cơ cấu chi phí theo danh mục, theo
    vườn); `GET /activities?orchard_id=&type=&from=&to=&cursor=` (nhật ký
    có phân trang); `GET /crop-cycles/{id}/yield` (tổng kg, kg/cây, doanh
    thu). Cơ cấu chi phí nhóm vật tư theo `ProductCategory`; tổng các nhóm
    luôn bằng tổng chi phí của cùng kỳ.
-   **[ĐÃ CHỐT 2026-12-14]** Trạng thái hiển thị **"Chuẩn bị"** của vườn
    (chuẩn bị vào vụ / sang năm mới) được tính ra, không lưu: vườn ACTIVE
    và không có CropCycle nào đang chạy (cái trước đã CLOSED, chưa có cái
    mới hoặc cái mới có `start_date` ở tương lai). Hoạt động ghi trong
    khoảng này có `crop_cycle_id` rỗng và được gắn vào mùa vụ kế tiếp khi
    tạo **[GIẢ ĐỊNH]**.
-   **[ĐÃ CHỐT 2026-12-14]** Đơn vị theo chủng loại: `Product.base_unit_id`
    bắt buộc; `PesticideInfo.formulation` (EC, SC, SL, WP, WG, WDG,
    GR...) dùng để gợi ý đơn vị gốc (lỏng → ml, bột/hạt → g; phân rắn →
    kg). `UnitConversion` theo sản phẩm (chai, gói, bao, can). Server từ
    chối số lượng có đơn vị không quy đổi được về đơn vị gốc.
-   CropCycle có trường tùy chọn `expected_yield_min_kg` /
    `expected_yield_max_kg` (sản lượng dự kiến).

## 4. Cấu hình đặc thù cho sầu riêng

Mã giai đoạn sinh trưởng là nhãn vận hành có thể cấu hình, không phải
quy trình nông học bắt buộc:

-   POST_HARVEST (Sau thu hoạch)
-   VEGETATIVE_GROWTH (Phục hồi, sinh trưởng)
-   FLOWERING_PREPARATION (Chuẩn bị làm bông)
-   FLOWER_INDUCTION (Kích thích ra hoa)
-   FLOWERING (Ra hoa)
-   FRUIT_SET (Đậu trái)
-   FRUIT_DEVELOPMENT (Phát triển trái)
-   PRE_HARVEST (Trước thu hoạch)
-   HARVEST (Thu hoạch)

Theo dõi tuổi cây/năm trồng, vườn/khu vực, mùa vụ, ngày, quan sát, lượng
vật tư, nhân công, hình ảnh, phân loại, sản lượng và giá bán khi thu
hoạch. Việc chuyển giai đoạn thực tế do người dùng xác nhận.

**[MỚI]**

-   Các hoạt động (phun thuốc, bón phân, xử lý gốc) **không** phải là giai
    đoạn và không được hiển thị trên dòng thời gian giai đoạn.
-   Phân loại thu hoạch cấu hình được theo trang trại (ví dụ Loại 1,
    Loại 2, Dạt/Kem, Hàng xô), không cố định A/B/C.
-   Khi ghi thu hoạch cho một khu vực đang trong thời gian cách ly của một
    lần phun thuốc đã ghi, ứng dụng hiển thị cảnh báo. Đây là cảnh báo dựa
    trên dữ liệu đã ghi, không phải khuyến cáo kỹ thuật.
-   Xuất nhật ký (Phase 1b) theo vườn / mã số vùng trồng và mùa vụ, gồm:
    ngày, khu vực, loại hoạt động, sản phẩm, hoạt chất, liều lượng, số
    lượng, thời gian cách ly, người thực hiện và các lần thu hoạch.

## 5. Yêu cầu bảo mật và vận hành

-   JWT access token, refresh token có xoay vòng và thu hồi.
-   Băm mật khẩu bằng Argon2id hoặc bcrypt.
-   Phân quyền theo trang trại và theo vườn.
-   MQTT dùng TLS, thông tin xác thực riêng cho từng thiết bị và ACL theo
    topic.
-   Nhật ký kiểm toán cho thay đổi tài chính và lệnh tưới.
-   Sao lưu PostgreSQL và quy trình khôi phục đã được kiểm thử.
-   Không mở công khai cổng quản trị của CSDL hoặc broker.
-   Secret được cấp qua cấu hình triển khai/biến môi trường, không commit
    vào mã nguồn.
-   Giám sát tình trạng API, lỗi hàng đợi, kết nối broker, thời điểm thiết
    bị liên lạc gần nhất và trạng thái sao lưu.

**[MỚI]**

-   **Kiểm tra quyền sở hữu với mọi UUID và khóa ngoại do client gửi
    lên** (ADR-016). Đây là rủi ro IDOR chính của thiết kế offline-first.
-   **Vai trò** có trong schema ngay từ Phase 1, kể cả khi chỉ chủ vườn
    dùng ứng dụng:

| Vai trò | Được phép |
| --- | --- |
| Chủ | Mọi thứ, gồm quản lý thành viên, gộp danh mục, khóa sổ |
| Quản lý | Ghi và xác nhận, xem tài chính |
| Công nhân | Ghi hoạt động ở dạng nháp; không thấy số tiền |
| Xem / Kế toán | Chỉ xem, gồm cả tài chính |

-   Quyền điều khiển bơm và cấu hình tưới là **quyền riêng**, không đi kèm
    vai trò nào.
-   **Đăng nhập:** số điện thoại + mật khẩu; OTP qua SMS/Zalo chỉ dùng khi
    quên mật khẩu **[GIẢ ĐỊNH]**. Giới hạn số lần đăng nhập và gửi OTP.
-   **Dữ liệu trên máy:** CSDL được mã hóa; khóa ứng dụng tùy chọn.
-   **Ảnh:** xóa EXIF trước khi tải lên (ADR-011).
-   **Xóa tài khoản** ngay trong ứng dụng (yêu cầu của App Store / Google
    Play), kèm xóa dữ liệu cá nhân theo chính sách.
-   **Dữ liệu cá nhân:** ứng dụng lưu tên, số điện thoại và vị trí của chủ
    vườn, công nhân và người mua. Phải tuân thủ Luật Bảo vệ dữ liệu cá
    nhân số 91/2025/QH15, có hiệu lực từ 1/1/2026
    ([nguồn](https://hatinh.gov.vn/vi/bai-viet/luat-bao-ve-du-lieu-ca-nhan-chinh-thuc-co-hieu-luc-thi-hanh-tu-ngay-112026)):
    chính sách quyền riêng tư, màn hình đồng ý và quy trình xóa dữ liệu
    trước khi phát hành công khai.

## 6. Phân kỳ

### Phase 1a -- MVP ghi chép ngoài vườn **[SỬA]**

Một tài khoản chủ vườn (vai trò có trong schema nhưng chưa mở ra giao
diện). Onboarding (tạo trang trại và vườn đầu tiên), vườn, khu vực, mùa
vụ, giai đoạn sinh trưởng, hoạt động canh tác (phun thuốc, bón phân, xử
lý gốc, khác) với nhiều sản phẩm và áp dụng cho nhiều vườn, sản phẩm/giá
kèm đơn vị và quy đổi, **tồn kho cơ bản (mua nhập kho, tồn đầu kỳ, xuất
khi dùng, kiểm kê, giá bình quân gia quyền, một kho chung) [SỬA,
ADR-017]**, khoản thu/chi, thu hoạch và phiếu bán đơn giản có tiền cọc /
số còn phải thu trên phiếu bán, Dashboard cơ bản, lưu trữ offline và
đồng bộ kèm màn hình trạng thái đồng bộ.

**[SỬA v1.2]** Giao diện Phase 1a theo layout L1–L3 (Tổng quan, Danh sách
vườn, Chi tiết vườn) nhưng ẩn mọi khối cần dữ liệu thời tiết, cảm biến,
bơm hoặc "sức khỏe cây". Thanh điều hướng: Tổng quan / Vườn / Thu chi /
Nhật ký / Cài đặt. Thêm ảnh đại diện vườn và ngày dự kiến kết thúc giai
đoạn.

### Phase 1c -- Giám sát IoT **[MỚI 2026-12-14, trước là Phase 3]**

Đăng ký thiết bị, dữ liệu đo từ ESP32 qua MQTT/EMQX, lịch sử cảm biến,
trạng thái thiết bị (trực tuyến / mất kết nối, số đo cũ) và cảnh báo
ngưỡng. Tab IoT ở ô 4 thanh điều hướng (có từ 1a, hiển thị "Kết nối thiết
bị" khi trang trại chưa có thiết bị); tab IoT trong chi tiết vườn; độ ẩm
đất trên Tổng quan, card vườn và chi tiết vườn với vườn có thiết bị.

- Làm song song với 1a/1b vì phần cứng có lộ trình riêng (chọn cảm biến,
  hiệu chuẩn, vỏ chống nước, nguồn điện). Đề xuất thứ tự: backend nhận
  dữ liệu + màn WF-13 trước, cảnh báo sau **[GIẢ ĐỊNH]**.
- Các mục ở 7.2 dòng 3 (mẫu cảm biến, hiệu chuẩn, chu kỳ lấy mẫu) nay
  phải chốt trước khi bắt đầu 1c.
- **[ĐÃ CHỐT 2026-12-14] Điều khiển tưới cũng thuộc 1c** (toàn bộ Phase 4
  cũ): vùng tưới, lệnh thủ công, luật tưới tự động theo giai đoạn, khóa
  liên động an toàn, lưu lượng nước, nhật ký tưới, trạng thái bơm trên
  Tổng quan/chi tiết vườn. Mọi yêu cầu của ADR-008/ADR-009 giữ nguyên.
- Thứ tự đề xuất bên trong 1c **[GIẢ ĐỊNH]**: (1) giám sát cảm biến;
  (2) điều khiển thủ công kèm khóa liên động phần cứng, dừng khẩn cấp vật
  lý và công tắc Tay/Tắt/Tự động; (3) luật tưới tự động. Mỗi bước chỉ
  dùng ngoài vườn thật sau khi qua nghiệm thu an toàn tại bàn thử và một
  vườn thí điểm.
- Thiết kế điện bơm/van, đồng hồ lưu lượng và chống chạy khô (7.2 dòng 4)
  phải chốt trước bước (2).

### Phase 1b -- Báo cáo và nhiều người dùng **[MỚI]**

Tài khoản nhân viên và vai trò, phân bổ chi phí chung, báo cáo dòng
tiền, báo cáo theo mùa vụ và giá thành/kg, cảnh báo thời gian cách ly,
xuất nhật ký canh tác (PDF/Excel) phục vụ truy xuất nguồn gốc, gộp danh
mục trùng.

Điều kiện bắt đầu: Phase 1b khởi động sau 2–4 tuần chủ vườn thật dùng
thử Phase 1a.

### Phase 2 -- Vận hành nông nghiệp

Tồn kho nâng cao (nhiều kho, lô/hạn dùng, đơn đặt hàng), nhà cung cấp,
**sổ và màn hình** công nợ phải thu/phải trả (Phase 1a chỉ giữ số còn
phải thu trên từng phiếu bán), báo cáo mở rộng, tích hợp thời tiết, nhắc
việc và xuất Excel. **[v1.2]** Khối thời tiết (nhiệt độ, độ ẩm không khí,
khả năng mưa) và "Công việc sắp tới" / "Nhắc nhở hôm nay" xuất hiện trên
Tổng quan và Danh sách vườn từ phase này.

### Phase 3 -- (đã chuyển lên Phase 1c) **[SỬA 2026-12-14]**

Toàn bộ nội dung Phase 3 cũ chuyển lên Phase 1c theo quyết định của chủ
sản phẩm.

### Phase 4 -- (đã chuyển lên Phase 1c) **[SỬA 2026-12-14]**

Toàn bộ nội dung tưới thông minh chuyển lên Phase 1c theo lựa chọn của
chủ sản phẩm.

### Phase 5 -- Phân tích và AI

So sánh mùa vụ, phân tích chi phí/năng suất, phân tích xu hướng và AI hỗ
trợ rà soát dữ liệu lịch sử.

**[MỚI 2026-12-16] Kế hoạch triển khai Phase 5** (mỗi mục một PR):

1. **Phân tích mùa vụ** (`GET /analytics/seasons?orchard_id=&limit=`, mặc
   định 12, tối đa 30 vụ): mỗi mùa vụ có chi phí (vật tư / nhân công / khác),
   doanh thu, sản lượng, giá thành/kg, kg/cây, kg/ha, lãi/ha, chi phí/cây,
   lãi trên chi phí; so với **vụ liền trước của cùng vườn** (% thay đổi và tối
   đa 3 nhóm chi phí chênh lệch nhiều nhất); mức bình quân của các vụ đã kết
   thúc (bình quân gia quyền: tổng chi / tổng kg, không lấy trung bình các
   tỷ lệ). Số cây cho trái lấy theo lần ghi gần nhất tính đến cuối vụ (chưa
   có thì lấy lần ghi đầu tiên) **[GIẢ ĐỊNH]**; diện tích lấy theo hiện tại.
   App: màn "So sánh mùa vụ" có biểu đồ; báo cáo mở rộng có biểu đồ; xuất
   báo cáo mở rộng lọc được theo một vườn.
2. **Xu hướng và bất thường** (`GET /analytics/trends?orchard_id=&months=`,
   12-36 tháng, mặc định 24): chuỗi theo tháng gồm chi phí (vật tư / nhân
   công / khác và từng nhóm), doanh thu, sản lượng thu hoạch, giá bán bình
   quân/kg (chỉ phiếu bán theo cân); so 12 tháng gần nhất với 12 tháng trước.
   Luật bất thường **[GIẢ ĐỊNH]**, chỉ xét 12 tháng gần nhất:
   - Chi phí một nhóm ≥ 150% cùng tháng năm trước; nếu năm trước không có thì
     ≥ 200% trung vị các tháng có chi trong 6 tháng trước (cần ít nhất 3
     tháng); và chênh ít nhất 1 triệu đồng. Từ +200% trở lên là mức cao.
   - Giá bán bình quân/kg của tháng < 85% giá bình quân gia quyền 12 tháng
     trước (cần ít nhất 2 tháng có bán theo cân).
   Vì sầu riêng có mùa vụ rõ rệt nên mốc ưu tiên là cùng tháng năm trước.
3. **Trợ lý AI rà soát dữ liệu** (`/assistant`, `/assistant/checks`,
   `/assistant/ask`, `/assistant/history`, `PUT /assistant/settings`):
   - Kiểm tra dữ liệu bằng luật cố định, luôn chạy, không cần AI **[GIẢ
     ĐỊNH]**: bản nháp quá 7 ngày; tồn kho âm; bán theo cân nhiều hơn thu
     hoạch quá 5% trong 12 tháng; vườn đang hoạt động không có mùa vụ mở;
     mùa vụ mở quá 450 ngày; thiếu số cây cho trái; thiếu diện tích.
   - Hỏi AI: server dựng ngữ cảnh gồm kết quả kiểm tra, xu hướng (mục 2) và
     phân tích 8 mùa vụ gần nhất (mục 1), gửi **một** lần gọi tới nhà cung
     cấp chủ trang trại đã chọn **[SỬA 2026-12-16: thêm OpenAI và Gemini
     theo yêu cầu chủ sản phẩm]**: Anthropic Claude (`claude-opus-5-5`,
     effort trung bình, tự chuyển mô hình dự phòng khi bị bộ lọc an toàn từ
     chối), OpenAI ChatGPT (`gpt-6.3-astra`, Responses API, reasoning
     medium, `store=false`) hoặc Google Gemini (`gemini-4-argon`, thinking
     medium). Nhà cung cấp nào có khóa API trên server thì chọn được;
     `AI_PROVIDER` là mặc định. Cùng prompt, cùng giới hạn cho cả ba. AI
     không đọc CSDL, không ghi dữ liệu.
     **[SỬA 2026-12-16: Gemini gói miễn phí]** `GEMINI_FREE_API_KEY` (khóa
     miễn phí từ Google AI Studio) tạo nhà cung cấp `gemini_free`
     (`gemini-3.5-flash`). Chỉ là mặc định khi server không có khóa trả phí
     nào. Gói miễn phí: Google dùng dữ liệu để cải thiện sản phẩm, người
     đánh giá có thể đọc; cấm dùng cho người dùng EEA/Thụy Sĩ/Anh và dưới
     18 tuổi; giới hạn lượt thấp. Hộp thoại đồng ý trong app nêu rõ việc
     dùng dữ liệu. Nhà cung cấp trả 429 → `AI_PROVIDER_BUSY` (429), không
     trừ lượt trong ngày.
   - Chỉ gửi số liệu tổng hợp (tên trang trại, vườn, vật tư, số tiền, sản
     lượng); không gửi tên, số điện thoại của thành viên, người mua, nhà
     cung cấp. Chủ trang trại phải bật và đồng ý với đúng nhà cung cấp đã
     chọn (ghi lại nhà cung cấp, người đồng ý, thời điểm; đổi nhà cung cấp là
     đồng ý lại); tắt hẳn khi server không có khóa API nào. Giới hạn mặc định 20
     lượt hỏi mỗi trang trại mỗi ngày (`AI_DAILY_LIMIT`). Lịch sử hỏi đáp
     lưu ở `ai_conversations`.
   - Cần quyền xem tài chính; bật/tắt chỉ chủ trang trại. Chỉ dùng khi có
     mạng.

## 7. Các quyết định còn mở **[SỬA]**

### 7.1 Cần chốt trước khi làm schema Phase 1

| # | Quyết định | Đề xuất | Trạng thái |
| --- | --- | --- | --- |
| 1 | Nguồn chuẩn cho thiết kế Phase 1 | Wireframe + ADR (ADR-018) | Đề xuất |
| 2 | Thời điểm ghi nhận chi phí vật tư | Mua vào kho; tính chi phí theo vườn ở mỗi lần sử dụng (ADR-017 quy tắc 1) | **[ĐÃ CHỐT 2026-12-09]** |
| 2b | Phương pháp tính giá xuất kho | Bình quân gia quyền | **[GIẢ ĐỊNH]** (nay cần ngay từ Phase 1a) |
| 3 | Tài khoản nhân viên ở bản đầu | Chưa có ở 1a; schema sẵn sàng; bật ở 1b | **[GIẢ ĐỊNH]** |
| 4 | Cơ sở phân bổ chi phí chung | Mặc định theo diện tích; cho đổi sang số cây hoặc tỷ lệ tay | **[GIẢ ĐỊNH]** |
| 5 | Mùa vụ theo vườn hay theo khu vực | Mùa vụ theo vườn, giai đoạn theo khu vực | **[GIẢ ĐỊNH]** |
| 6 | Mô hình bán hàng | Phiếu bán tách khỏi thu hoạch; bán theo kg từng loại và bán trọn gói; có tiền cọc | **[GIẢ ĐỊNH]** |
| 7 | Phương thức đăng nhập | Số điện thoại + mật khẩu; OTP chỉ để đặt lại mật khẩu | **[GIẢ ĐỊNH]** |
| 8 | Mục tiêu truy xuất nguồn gốc | Xuất nhật ký ở Phase 1b | **[GIẢ ĐỊNH]** |
| 9 **[MỚI v1.2]** | Hướng giao diện L4 ("Vườn của tôi", nút Quét, tab Nông sản / Chăm sóc / Quản lý) | Chưa áp dụng; giữ hướng L1–L3 | Chờ chủ sản phẩm |
| 10 **[MỚI v1.2]** | Ô 4 thanh điều hướng ở Phase 1 | IoT từ Phase 1; giám sát cảm biến ở Phase 1c | **[ĐÃ CHỐT 2026-12-14]** |
| 11 **[MỚI v1.2]** | "Sức khỏe cây" | Ẩn; chưa có nguồn và định nghĩa | Chờ chủ sản phẩm |
| 12 **[MỚI v1.3]** | Form hoạt động có một nút "Lưu thông tin" hay hai nút "Lưu nháp" / "Lưu & xác nhận" | Hai nút; có cài đặt "Xác nhận ngay khi lưu" | **[GIẢ ĐỊNH v1.3]** |
| 13 **[MỚI v1.3]** | Trạng thái vườn "Chuẩn bị" (layout M2-2) | Chuẩn bị vào vụ hoặc sang năm mới; trạng thái hiển thị tính ra | **[ĐÃ CHỐT 2026-12-14]** |
| 14 **[MỚI v1.3]** | Năng suất TB tính trên số cây nào | Số cây đang cho trái | **[GIẢ ĐỊNH v1.3]** |
| 15 **[MỚI 2026-12-14]** | Điều khiển tưới (bơm, luật tưới tự động) có vào Phase 1 cùng giám sát không | Có, vào Phase 1c | **[ĐÃ CHỐT 2026-12-14]** |
| 16 **[MỚI 2026-12-14]** | Đơn vị vật tư | Theo chủng loại, gợi ý theo nhóm và dạng thuốc | **[ĐÃ CHỐT 2026-12-14]** |

### 7.2 Trước production / các phase sau

1.  Nhà cung cấp cloud, region, RPO/RTO sao lưu và ngân sách vận hành
    hằng tháng.
2.  Nhà cung cấp thời tiết cụ thể và độ phủ dự báo tại vị trí các vườn.
3.  Mẫu cảm biến, cách hiệu chuẩn, vị trí đặt đầu dò và chu kỳ lấy mẫu.
4.  Thiết kế điện cho bơm/van, vị trí đồng hồ lưu lượng và chống chạy khô.
5.  **[SỬA]** Phương pháp tính giá tồn kho đã chuyển lên mục 7.1 (dòng
    2b), vì tồn kho cơ bản nay nằm ở Phase 1a.
6.  Thời gian lưu giữ dữ liệu và chính sách quyền riêng tư cho ảnh và hồ
    sơ trang trại. **[SỬA]** Chính sách quyền riêng tư là bắt buộc trước
    khi phát hành công khai (mục 5), không chỉ trước production IoT.
7.  **[MỚI]** Nhà cung cấp OTP qua SMS/Zalo và chi phí.

## 8. Quy trình thay đổi quyết định

Mọi thay đổi với một quyết định đã chấp nhận cần ghi rõ: bối cảnh và vấn
đề; các phương án đã cân nhắc; quyết định và lý do; hệ quả; kế hoạch
chuyển đổi/tương thích; ngày và trạng thái.

## 9. Các giả định cần xác nhận **[MỚI]**

Mọi mục được đánh dấu **[GIẢ ĐỊNH]** trong tài liệu:

1.  ~~Thời điểm ghi nhận chi phí vật tư~~ → **[ĐÃ CHỐT 2026-12-09]** mua
    vào kho, tính chi phí theo vườn ở mỗi lần sử dụng (ADR-017).
2.  Phân bổ chi phí chung mặc định theo diện tích (ADR-017).
3.  Kỳ so sánh mặc định = cùng giai đoạn của mùa vụ trước (ADR-017).
4.  Giá xuất kho theo bình quân gia quyền, từ Phase 1a (ADR-017).
5.  Cho phép tồn kho âm kèm cảnh báo; giá xuất kho do server tính khi
    đồng bộ (ADR-017).
6.  Refresh token có hiệu lực ≥ 30 ngày để dùng offline (ADR-016).
7.  Mùa vụ theo vườn, giai đoạn theo khu vực (mục 3).
8.  Tài khoản nhân viên lùi sang Phase 1b (mục 7).
9.  Phiếu bán tách khỏi thu hoạch, hỗ trợ bán trọn gói và tiền cọc
    (mục 7).
10. Đăng nhập bằng số điện thoại + mật khẩu, OTP chỉ để đặt lại mật khẩu
    (mục 5).
11. Xuất nhật ký canh tác ở Phase 1b (mục 6).
12. ~~Ô 4 thanh điều hướng là Nhật ký ở Phase 1–2~~ → **[ĐÃ CHỐT
    2026-12-14]** IoT ở ô 4 từ Phase 1.
13. **[MỚI v1.2]** Tab thứ 5 là "Cài đặt" và chứa Kho vật tư, Danh mục sản
    phẩm (mục 2 wireframe).
14. **[MỚI v1.2]** Chi tiết vườn có tab "Thu hoạch" riêng (WF-05).
15. **[MỚI v1.2]** Card vườn hiển thị "Chi phí vụ" thay cho "Lợi nhuận
    tháng"; "Ghi gần nhất" thay cho "Độ ẩm đất" trước Phase 3 (WF-03).
16. **[MỚI v1.2]** Biểu đồ chi phí & doanh thu dạng cột theo tháng thay cho
    đường theo ngày (WF-02).
17. **[MỚI v1.2]** Số liệu tổng hợp khi offline được tính trên máy (mục 3).
18. **[MỚI v1.3]** Form hoạt động tách "Lưu nháp" và "Lưu & xác nhận"
    (WF-07).
19. **[MỚI v1.3]** Năng suất TB = tổng kg / số cây đang cho trái (mục 3).
20. **[MỚI v1.3]** Tưới tự động hiển thị trong nhật ký (Phase 1c, mục 3).
21. **[MỚI v1.3]** Gợi ý dời lịch phun theo thời tiết là quy tắc cấu hình
    được, Phase 2 (mục 3).
22. **[MỚI v1.3]** Ưu tiên layout M2 cho Danh sách vườn và Chi tiết vườn,
    M1 cho Ghi nhận hoạt động và Báo cáo tài chính (wireframe mục 10).
