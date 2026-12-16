# Firmware ESP32 mẫu cho bộ điều khiển tưới

Firmware này chạy trên bo ESP32 DevKit (`esp32dev`) đặt trong tủ điện bơm. Nó:

- kết nối Wi-Fi và broker EMQX theo đúng giao thức trong [docs/iot/MQTT.md](../docs/iot/MQTT.md);
- đọc cảm biến độ ẩm đất điện dung, gửi số đo mỗi 5 phút (`telemetry`) và trạng thái (`status`, retained);
- bật/tắt bơm và van qua relay theo lệnh `cmd` từ app, trả `ack` và `event`;
- nhận cấu hình có phiên bản qua topic `config` (giới hạn bơm/vùng, luật tưới tự động, hiệu chuẩn cảm biến),
  lưu vào bộ nhớ trong (NVS) và **tự chạy luật tưới ngay cả khi mất mạng**;
- giữ các khóa an toàn: dừng khẩn cấp, công tắc tủ điện Tay/Tắt/Tự động, giới hạn số van mở cùng lúc trên một bơm,
  thời gian chạy tối đa, giới hạn số lần và số phút tưới mỗi ngày.

> **Đây là firmware mẫu.** Chỉ đấu vào bơm thật sau khi đã làm hết mục
> [Nghiệm thu trên bàn thử](#nghiệm-thu-trên-bàn-thử) với đèn hoặc relay không tải.

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `lib/agrifarm_core/` | Lõi điều khiển viết bằng C++17 thuần, không phụ thuộc Arduino: khóa an toàn, xử lý lệnh, luật tự động, bộ đếm theo ngày. |
| `test/host/` | Kiểm thử lõi chạy trên máy tính (g++ với AddressSanitizer/UBSan). |
| `src/main.cpp` | Phần gắn với ESP32: Wi-Fi, MQTT (PubSubClient), relay, ADC, công tắc tủ, NVS, NTP, watchdog. |
| `include/board.h` | Sơ đồ chân và chu kỳ đọc. Sửa theo tủ điện thực tế. |
| `include/secrets.example.h` | Mẫu thông tin Wi-Fi, broker, serial và secret của thiết bị. |

## Đấu nối (mặc định trong `board.h`)

| Chức năng | Chân ESP32 | Ghi chú |
|---|---|---|
| Relay bơm `pump1` | GPIO26 | Relay kéo cuộn hút contactor bơm, không đóng cắt trực tiếp động cơ. |
| Relay van `valve1` | GPIO25 | Van điện từ vùng 1. |
| Relay van `valve2` | GPIO33 | Van điện từ vùng 2. |
| Cảm biến `soil1` | GPIO34 (ADC1) | Cảm biến điện dung, nguồn 3,3 V. |
| Cảm biến `soil2` | GPIO35 (ADC1) | Chỉ dùng chân ADC1 vì ADC2 không đọc được khi bật Wi-Fi. |
| Công tắc tủ, vị trí Tự động | GPIO18 | Tiếp điểm nối GND khi đóng. |
| Công tắc tủ, vị trí Tay | GPIO19 | Tiếp điểm nối GND khi đóng. Cả hai hở = Tắt. |
| Dừng khẩn cấp | GPIO21 | Tiếp điểm **thường đóng (NC)** nối GND. Nhấn nút hoặc đứt dây = dừng. |
| Đèn trạng thái | GPIO2 | Sáng: đã kết nối broker. Nhấp nháy: đang mất kết nối. |

Yêu cầu an toàn khi đấu điện:

1. **Nút dừng khẩn cấp phải ngắt trực tiếp nguồn cuộn hút contactor bơm** (ADR-008). Tín hiệu vào GPIO21 chỉ
   để firmware biết và báo lên app. Không được để việc dừng bơm phụ thuộc vào ESP32.
2. Khi công tắc tủ ở vị trí Tay, mạch tay của tủ điều khiển bơm; firmware không bật relay nào và từ chối lệnh từ app
   (`PANEL_NOT_AUTO`).
3. Module relay kích mức thấp (`RELAY_ACTIVE_LOW 1`): firmware đặt tất cả relay về tắt ngay đầu `setup()`, trước
   khi kết nối mạng. Nếu module của bạn kích mức cao, đổi thành `0`. Nên thêm điện trở kéo lên/xuống để relay không
   đóng trong lúc ESP32 khởi động.
4. Thứ tự bật: mở van trước, 2 giây sau mới chạy bơm. Thứ tự tắt: tắt bơm trước, 2 giây sau mới đóng van. Như vậy
   bơm không chạy khi mọi van đều đóng.
5. Thêm kênh: sửa danh sách `OUTPUTS` / `SOIL_SENSORS` trong `board.h`. Tên kênh phải trùng tên khai báo trong app.

## Nạp thông tin thiết bị

1. Trên server, tạo thiết bị: `docker compose run --rm api provision-devices 1`. Lệnh in ra serial, mã kích hoạt
   và secret (xem MQTT.md §1).
2. Chép `include/secrets.example.h` thành `include/secrets.h` (đã có trong `.gitignore`) rồi điền Wi-Fi, địa chỉ
   broker, `DEVICE_SERIAL`, `DEVICE_SECRET`. Khi chạy thật dùng TLS: `MQTT_TLS 1`, cổng 8883 và chứng chỉ CA.
3. Trong app, vào IoT, thêm thiết bị bằng serial và mã kích hoạt, rồi khai báo bơm, vùng tưới và gắn cảm biến.

## Build và nạp

Cần [PlatformIO](https://platformio.org/):

```bash
cd firmware
pio run                 # build
pio run -t upload       # nạp qua cổng USB
pio device monitor      # xem log, tốc độ 115200
```

Kiểm thử lõi điều khiển trên máy tính (cần g++ và curl, tự tải ArduinoJson vào `.build/`):

```bash
make -C firmware test
```

CI chạy cả hai bước này ở job `firmware`.

## Hiệu chuẩn cảm biến

Firmware gửi số đọc ADC thô. Hiệu chuẩn 2 điểm (đất khô và đất bão hòa nước) làm trong app ở màn cảm biến; cloud
gửi hệ số xuống qua `config`. Luật tự động bỏ qua cảm biến chưa hiệu chuẩn và số đo cũ hơn `stale_sec` (mặc định 15 phút).

## Hành vi cần biết

- **Luật tưới tự động chạy trên bộ điều khiển.** Luật chỉ chạy khi tủ ở vị trí Tự động, không nhấn dừng khẩn cấp,
  và đã nhận `config` có luật bật. Độ ẩm dùng là trung vị của các cảm biến đã hiệu chuẩn trong vùng.
- Lý do dừng của luật: `MOISTURE_REACHED` (đủ độ ẩm), `DONE` (hết `run_sec`), `STALE` (số đo quá cũ),
  `NO_RISE` (độ ẩm không tăng sau `no_rise_sec`, đồng thời gửi `RULE_FAULT` và khóa luật vùng đó cho tới khi nhận
  `config` mới), `RULE_OFF` (luật bị tắt hoặc tạm dừng vì giai đoạn ra hoa).
- Sau khi khởi động lại, luật chờ đủ `min_gap_sec` mới tưới lần đầu, để tránh tưới lặp khi mất điện chập chờn.
- Bộ đếm số lần và số phút tưới trong ngày lưu ở NVS, tính theo giờ Việt Nam (UTC+7) lấy từ NTP. Khi chưa có giờ
  NTP, luật có khung giờ sẽ không tự bật (luật không đặt khung giờ vẫn chạy).
- Lệnh từ app không bao giờ được xếp hàng: mất kết nối thì lệnh hết hạn ở cloud. Khi mất broker, các lần tưới đang
  chạy vẫn tự dừng đúng hạn.
- Watchdog 30 giây: nếu firmware treo, ESP32 khởi động lại và mọi relay về tắt.

## Giới hạn hiện tại

- **Chưa có đồng hồ đo lưu lượng**: `max_liters` không được kiểm tra, `liters` trong `RUN_END` luôn là 0.
- **Chưa phát hiện relay/contactor dính (STUCK)**: cần thêm tiếp điểm phụ hoặc cảm biến dòng để biết bơm thực sự
  đã dừng.
- `no_rise_sec` phải ngắn hơn `run_sec`, nếu không phép kiểm tra độ ẩm không tăng sẽ không bao giờ chạy.
- Giả định cảm biến điện dung và chu kỳ gửi 5 phút (chưa được xác nhận với phần cứng thật).
- Chưa có cập nhật firmware qua mạng (OTA).

## Nghiệm thu trên bàn thử

Làm với đèn báo hoặc relay không tải, trước khi đấu bơm thật. Mỗi mục phải đạt:

1. Cấp nguồn: không relay nào đóng trong lúc khởi động (kể cả khi bấm nút reset nhiều lần).
2. Nhấn dừng khẩn cấp khi đang tưới: mọi relay tắt ngay, app hiện "Dừng khẩn cấp ở tủ"; lệnh mới bị từ chối `ESTOP`.
3. Rút dây nút dừng khẩn cấp: firmware coi là đang dừng khẩn cấp.
4. Chuyển công tắc sang Tay hoặc Tắt khi đang tưới: lần tưới kết thúc với lý do `PANEL`; lệnh mới bị từ chối.
5. Mở vùng thứ hai trên cùng một bơm khi giới hạn là 1 van: bị từ chối `INTERLOCK`.
6. Tưới từ app 1 phút: van mở trước, bơm chạy sau 2 giây; khi hết giờ bơm tắt trước, van đóng sau 2 giây.
7. Rút mạng (tắt Wi-Fi) khi đang tưới: lần tưới vẫn dừng đúng thời gian; khi có mạng lại, app thấy đúng trạng thái.
8. Rút điện khi đang tưới rồi cấp lại: mọi relay tắt; app ghi lần tưới kết thúc.
9. Luật tự động: nhúng cảm biến vào nước giữa chừng thì lần tưới dừng `MOISTURE_REACHED`; để cảm biến ngoài không khí
   suốt `no_rise_sec` thì luật dừng `NO_RISE` và app báo luật tạm dừng do cảm biến.
10. Tưới đủ giới hạn số lần trong ngày: lệnh tiếp theo bị từ chối `DAILY_LIMIT`; sang ngày mới thì được tưới lại.
