# AgriFarm

Ứng dụng quản lý vườn sầu riêng thông minh: ghi nhật ký chăm sóc ngoài vườn kể cả khi
mất sóng, theo dõi kho vật tư, chi phí theo từng vườn và mùa vụ, thu hoạch, bán hàng,
và (Phase 1c) giám sát cảm biến, điều khiển tưới.

Tài liệu thiết kế (nguồn chuẩn, ADR-018):

- [docs/ADR.md](docs/ADR.md): hồ sơ quyết định kiến trúc, mô hình dữ liệu, phân kỳ
- [docs/UI_UX_WIREFRAMES.md](docs/UI_UX_WIREFRAMES.md): wireframe các màn hình

## Cấu trúc

| Thư mục | Nội dung |
| --- | --- |
| `backend/` | API Go (Gin), modular monolith, PostgreSQL, REST `/api/v1` |
| `mobile/` | App Flutter (Riverpod, Drift, go_router), offline-first |
| `deploy/` | Docker Compose cho môi trường phát triển: PostgreSQL, MinIO (S3), EMQX (MQTT) |
| `docs/` | ADR và wireframe |

## Chạy nhanh

```bash
cp deploy/.env.example deploy/.env       # rồi đặt JWT_SECRET (>= 32 ký tự)
docker compose -f deploy/docker-compose.yml --env-file deploy/.env up -d --build
curl http://localhost:8081/healthz

cd mobile && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8081/api/v1
```

EMQX chỉ bật khi cần thử IoT: thêm `--profile iot` và đặt `MQTT_URL`, `MQTT_PASSWORD`, `EMQX_HOOK_SECRET` trong `deploy/.env`.
Hợp đồng MQTT với thiết bị, cách cấp thiết bị và bộ giả lập: [docs/iot/MQTT.md](docs/iot/MQTT.md).

Dự báo thời tiết (Phase 2) mặc định lấy từ Open-Meteo qua backend (`WEATHER_PROVIDER=open-meteo`).
Gói miễn phí của Open-Meteo chỉ cho dùng phi thương mại; khi phát hành thương mại, đặt `OPEN_METEO_URL`
và `OPEN_METEO_API_KEY` của gói trả phí, hoặc thêm adapter nhà cung cấp khác (`backend/internal/weather`).
`WEATHER_PROVIDER=none` tắt hẳn phần thời tiết.

Quên mật khẩu gửi mã OTP bằng SMS. `OTP_SENDER=esms` gửi qua eSMS.vn (cần `ESMS_API_KEY`, `ESMS_SECRET_KEY`, `ESMS_BRANDNAME`;
nội dung tin phải khớp mẫu đã đăng ký, đổi bằng `OTP_MESSAGE`). `OTP_SENDER=log` ghi mã ra log máy chủ, chỉ dùng khi phát triển.
Để trống thì app báo chưa gửi được mã. Nhà cung cấp khác: viết thêm một `auth.CodeSender`.
Thông tin liên hệ trong chính sách quyền riêng tư đặt lúc build app: `--dart-define=SUPPORT_CONTACT=...`.
Thêm bảng có `farm_id` thì thêm vào `farmTables` (`backend/internal/account`) để xóa tài khoản xóa đủ dữ liệu.

Trợ lý AI rà soát dữ liệu (Phase 5) hỗ trợ ba nhà cung cấp: Anthropic Claude (`ANTHROPIC_API_KEY`, mặc định
`claude-opus-5-5`), OpenAI ChatGPT (`OPENAI_API_KEY`, `gpt-6.3-astra`, Responses API, không lưu hội thoại phía OpenAI)
và Google Gemini (`GEMINI_API_KEY`, `gemini-4-argon`, Gemini API). Nhà cung cấp nào có khóa thì chủ trang trại chọn được
trong app; `AI_PROVIDER` là lựa chọn mặc định, `AI_MODEL_ANTHROPIC|OPENAI|GEMINI` đổi mô hình. Không có khóa nào thì
chỉ phần kiểm tra dữ liệu bằng luật chạy. Chủ trang trại phải bật và đồng ý với đúng nhà cung cấp đã chọn (đổi nhà
cung cấp là đồng ý lại); máy chủ chỉ gửi số liệu tổng hợp (tên trang trại, vườn, vật tư, số tiền, sản lượng), không
gửi tên hay số điện thoại của người dùng, người mua, nhà cung cấp. `AI_DAILY_LIMIT` giới hạn số lượt hỏi mỗi trang
trại mỗi ngày (mặc định 20).

**Gemini miễn phí khi không có khóa trả phí.** Đặt `GEMINI_FREE_API_KEY` bằng khóa Gemini API gói miễn phí (tạo miễn
phí ở Google AI Studio, aistudio.google.com/apikey, không cần thẻ thanh toán; vẫn phải có khóa). Khi không có khóa trả
phí nào (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY` đều trống), trợ lý dùng gói này làm mặc định với mô
hình `gemini-3.5-flash` (đổi bằng `AI_MODEL_GEMINI_FREE`, chọn mô hình có trong gói miễn phí ở bảng giá Gemini API).
Có khóa trả phí thì gói miễn phí chỉ là một lựa chọn thêm. Lưu ý trước khi dùng:
- Theo điều khoản Gemini API, dữ liệu gửi lên ở gói miễn phí được Google dùng để cải thiện sản phẩm và người đánh giá
  có thể đọc. App ghi rõ điều này trong hộp thoại đồng ý; không nên dùng nếu số liệu trang trại cần giữ kín.
- Gói miễn phí không được dùng cho ứng dụng phục vụ người dùng ở EEA, Thụy Sĩ, Anh, hoặc người dưới 18 tuổi.
- Giới hạn lượt gọi thấp (xem aistudio.google.com/rate-limit). Khi Google trả 429, app báo "Nhà cung cấp AI đang hết
  lượt" (`AI_PROVIDER_BUSY`) và lượt đó không bị trừ vào `AI_DAILY_LIMIT`.
- Gói miễn phí phù hợp để thử; khi dùng thật cho khách hàng nên chuyển sang khóa trả phí.

## Phát triển backend

```bash
cd backend
make run        # cần PostgreSQL ở localhost:5432
make test       # unit + integration test (TEST_DATABASE_URL, schema sẽ bị xóa)
make lint
```

Migration nằm ở `backend/migrations/` (goose, nhúng vào binary) và chạy tự động khi API khởi động.

## Tiến độ Phase 1a

- [x] Khung monorepo, Docker Compose, CI
- [x] Schema CSDL lõi Phase 1a (vườn, khu vực, mùa vụ, hoạt động, sản phẩm, đơn vị, kho, thu chi, thu hoạch, bán hàng, kiểm toán)
- [x] Đăng nhập SĐT + mật khẩu, JWT, refresh token xoay vòng, giới hạn đăng nhập sai
- [x] Trang trại (onboarding, danh mục mặc định), vườn, khu vực, lịch sử số cây
- [x] App: đăng nhập, đăng ký, onboarding, 5 tab điều hướng, vườn và khu vực offline, chỉ báo và màn trạng thái đồng bộ
- [x] App: dùng không cần đăng nhập, dữ liệu trên máy, chuyển lên tài khoản khi đăng ký hoặc đăng nhập (xem [mobile/README.md](mobile/README.md))
- [x] Mùa vụ, giai đoạn sinh trưởng, sản phẩm và quy đổi đơn vị, kho (bình quân gia quyền, kiểm kê), phiếu nhập, form hoạt động (nháp, xác nhận, hủy) và phân bổ chi phí theo vườn
- [x] Thu chi (tổng theo kỳ, báo cáo theo danh mục, theo vườn, theo tháng), thu hoạch và cảnh báo cách ly, phiếu bán và thanh toán, Tổng quan
- [x] Giao thức đồng bộ `/sync/push` `/sync/pull` (ADR-016), mã hóa CSDL trên máy

## Tiến độ Phase 1b

- [x] Thành viên và vai trò (mời theo số điện thoại, đổi vai trò, gỡ, rời trang trại, chuyển trang trại), giao diện theo quyền, gộp sản phẩm trùng
- [x] Phân bổ chi phí chung (snapshot), báo cáo dòng tiền, báo cáo mùa vụ và giá thành/kg
- [x] Xuất nhật ký canh tác và báo cáo tài chính (PDF/Excel)

## Tiến độ Phase 1c

- [x] Giám sát: thêm thiết bị bằng serial + mã kích hoạt, nhận số đo qua MQTT/EMQX (xác thực và phân quyền topic qua hook HTTP), hiệu chuẩn độ ẩm đất 2 điểm, cảnh báo ngưỡng, màn IoT, lịch sử cảm biến, độ ẩm trên Tổng quan và vườn, bộ giả lập thiết bị
- [x] Vùng tưới, điều khiển bơm/van thủ công có khóa an toàn, quyền điều khiển tưới riêng, cập nhật trực tiếp qua WebSocket (chỉ dùng ở vườn thật sau khi nghiệm thu an toàn trên bàn thử)
- [x] Luật tưới tự động chạy trên bộ điều khiển (ngưỡng độ ẩm, khung giờ, giới hạn ngày, phát hiện độ ẩm không tăng), tự tạm dừng khi vườn vào giai đoạn chuẩn bị làm bông/kích thích ra hoa, cấu hình có phiên bản qua topic `config`, nhật ký tưới
- [x] Firmware ESP32 mẫu (`firmware/`)

## Tiến độ Phase 2

- [x] Thời tiết theo GPS từng vườn (adapter nhà cung cấp ở backend, bộ nhớ đệm 30 phút, dùng bản cũ khi nhà cung cấp lỗi), màn Dự báo thời tiết (Hôm nay / 7 ngày / Theo giờ), khối thời tiết trên Tổng quan và chi tiết vườn, gợi ý "Cân nhắc dời lịch phun thuốc" theo ngưỡng mưa/gió chỉnh được, nhập tọa độ vườn (vị trí hiện tại hoặc dán từ Google Maps) và sửa vườn
- [x] Nhắc việc: việc cần làm theo vườn (giao người làm, giờ, lặp lại sau N ngày), "Công việc sắp tới" trên Tổng quan và chi tiết vườn, "Nhắc nhở hôm nay" ở danh sách vườn, "Ghi nhận" từ việc mở đúng form nhật ký và tự đánh dấu xong, màn Thông báo có số trên chuông; làm offline và đồng bộ như nhật ký
- [x] Nhà cung cấp, sổ công nợ: danh mục nhà cung cấp (thêm được khi mất mạng), phiếu nhập "Mua chịu" có hạn trả, màn Công nợ (Phải thu theo người mua / Phải trả theo nhà cung cấp, quá hạn), ghi thu/trả gộp theo đối tác (trừ vào phiếu cũ hoặc đến hạn sớm nhất trước); Dòng tiền tính tiền mua chịu theo ngày trả và hiện số còn phải trả
- [x] Tồn kho nâng cao: nhiều kho (kho chung + kho tại vườn, vật tư dùng cho vườn trừ ở kho của vườn), chuyển kho, kiểm kê theo kho, lô/hạn dùng khi nhập (xuất dùng trừ theo FEFO), cảnh báo vật tư sắp hết hạn trong Thông báo, đơn đặt hàng nhà cung cấp và nhận hàng từng phần thành phiếu nhập; giá xuất vẫn bình quân gia quyền chung cả trang trại
- [x] Báo cáo mở rộng: so sánh các vườn (lợi nhuận/ha, kg/cây, giá thành/kg), vật tư đã dùng theo vật tư/nhóm/vườn, nhân công (ngày công, tiền công bình quân theo vườn, loại công việc, tháng), bán hàng (theo người mua, loại, tháng, giá bình quân/kg); xuất một file Excel/PDF gộp 4 phần
