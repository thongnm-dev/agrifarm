# Giao tiếp thiết bị qua MQTT (Phase 1c)

Tài liệu này mô tả hợp đồng giữa bộ điều khiển ESP32 và backend AgriFarm (ADR-007,
ADR-009, ADR-015). Firmware mẫu sẽ theo đúng tài liệu này.

Các mục ghi **[GIẢ ĐỊNH]** chờ chốt mẫu cảm biến và chu kỳ lấy mẫu (ADR mục 7.2 dòng 3).

## 1. Cấp phát và kích hoạt thiết bị

1. Khi lắp ráp, chạy `api provision-devices N`. Lệnh in ra JSON gồm:
   - `serial` (ví dụ `AF-7KQ2M9XD`): in lên vỏ hộp, đồng thời là username và client ID MQTT.
   - `claim_code` (ví dụ `Q3H7-RBXX`): **mã kích hoạt** in lên vỏ hộp.
   - `secret`: mật khẩu MQTT, chỉ nạp vào firmware, không in ra ngoài.

   CSDL chỉ giữ hash của `secret` và `claim_code`, nên phải lưu kết quả của lệnh ngay lúc chạy.
2. Chủ vườn vào app → IoT → "Thêm thiết bị", nhập serial và mã kích hoạt, chọn vườn hoặc khu vực.
   Nhập sai quá 10 lần trong 15 phút thì bị khóa tạm thời.
3. Khi gỡ thiết bị khỏi trang trại, lịch sử số đo vẫn được giữ. Thiết bị có thể được kích hoạt
   lại bằng mã cũ.

## 2. Kết nối

- Broker: EMQX 5. Production dùng TLS cổng 8883; cổng 1883 chỉ dùng khi phát triển.
- `client_id` = `username` = serial, `password` = secret. Client ID khác serial thì bị từ chối.
- Last Will: topic `af/v1/{serial}/status`, payload `{"online":false}`, QoS 1, retained.
- EMQX hỏi backend qua HTTP hook:
  - `POST /internal/emqx/authn` để xác thực.
  - `POST /internal/emqx/authz` để phân quyền topic.

  Hai hook được bảo vệ bằng header `X-Hook-Secret`. Cấu hình mẫu nằm trong
  `deploy/docker-compose.yml`.

## 3. Topic

| Topic | Chiều | QoS | Retained | Nội dung |
| --- | --- | --- | --- | --- |
| `af/v1/{serial}/status` | thiết bị → cloud | 1 | có | Trạng thái và danh sách kênh đo |
| `af/v1/{serial}/telemetry` | thiết bị → cloud | 1 | không | Số đo |
| `af/v1/{serial}/cmd` | cloud → thiết bị | 1 | không | Lệnh điều khiển (PR điều khiển tưới) |
| `af/v1/{serial}/ack` | thiết bị → cloud | 1 | không | Xác nhận lệnh (PR điều khiển tưới) |
| `af/v1/{serial}/config` | cloud → thiết bị | 1 | có | Cấu hình luật tưới (PR luật tưới) |

Thiết bị chỉ được gửi lên `status`, `telemetry` và `ack` của chính mình, và chỉ được đăng ký
`cmd` và `config` của chính mình. Không được dùng ký tự đại diện `+` hoặc `#`.

### 3.1. status

Gửi khi kết nối xong và mỗi khi danh sách kênh đo thay đổi. Nếu thiết bị kết nối trước khi được
kích hoạt, backend vẫn ghi nhớ danh sách kênh và tạo cảm biến ngay lúc chủ vườn kích hoạt.

```json
{
  "online": true,
  "fw": "0.1.0",
  "sample_sec": 300,
  "sensors": [
    {"ch": "soil1", "type": "SOIL_MOISTURE"},
    {"ch": "air_t", "type": "AIR_TEMP"},
    {"ch": "air_h", "type": "AIR_HUMIDITY"},
    {"ch": "rain",  "type": "RAIN"}
  ]
}
```

- `ch` là mã kênh, gồm chữ thường, số và `_`, tối đa 32 ký tự. Mã kênh phải cố định trong suốt
  vòng đời thiết bị, vì backend tạo cảm biến theo cặp (thiết bị, kênh).
- Các `type` hỗ trợ:

  | type | Ý nghĩa | Đơn vị |
  | --- | --- | --- |
  | `SOIL_MOISTURE` | Độ ẩm đất | Gửi giá trị thô; VWC % do server tính |
  | `SOIL_TEMP` | Nhiệt độ đất | °C |
  | `AIR_TEMP` | Nhiệt độ không khí | °C |
  | `AIR_HUMIDITY` | Độ ẩm không khí | % |
  | `RAIN` | Lượng mưa trong một chu kỳ đo | mm |

- `sample_sec`: chu kỳ đo **[GIẢ ĐỊNH mặc định 300 giây]**. Số đo được coi là cũ sau
  3 chu kỳ (tối thiểu 15 phút). Số đo cũ không được dùng để tưới.

### 3.2. telemetry

```json
{
  "msg_id": "0f8e2c1a-...",
  "ts": 1734330000,
  "readings": [
    {"ch": "soil1", "raw": 2310},
    {"ch": "air_t", "value": 31.2}
  ]
}
```

- `msg_id`: duy nhất cho mỗi thông điệp. Khi QoS 1 gửi lại cùng `msg_id`, số đo chỉ được lưu một lần.
- `ts`: giây Unix theo đồng hồ thiết bị. Gửi `0` khi chưa đồng bộ giờ. Nếu `ts` lệch quá
  7 ngày về trước hoặc quá 5 phút về sau so với giờ server, server dùng giờ nhận.
- Số đo gửi bù sau khi mất mạng (giờ cũ hơn số đo hiện tại) chỉ vào lịch sử, không đổi giá
  trị hiện tại.
- Độ ẩm đất gửi `raw` (giá trị ADC). Các loại khác gửi `value` đã ra đơn vị.

## 4. Hiệu chuẩn độ ẩm đất (ADR-009 quy tắc 10)

Hiệu chuẩn 2 điểm **[GIẢ ĐỊNH: cảm biến điện dung]**:

1. Đo giá trị thô ở đất khô và nhập VWC % tương ứng (ví dụ 3000 → 5%).
2. Đo giá trị thô ở đất bão hòa nước và nhập VWC % tương ứng (ví dụ 1300 → 45%).

Server nội suy tuyến tính rồi kẹp kết quả trong khoảng 0–100%. Mỗi lần hiệu chuẩn tạo một
phiên bản mới. Mỗi số đo lưu kèm giá trị thô và phiên bản hiệu chuẩn đã dùng. Khi cảm biến
chưa hiệu chuẩn, app chỉ hiển thị giá trị thô và ghi "Chưa hiệu chuẩn".

Khi một vườn có nhiều đầu dò, giá trị của vườn là **trung vị** của các đầu dò còn số đo mới
(ADR-009 quy tắc 3).

## 5. Cảnh báo ngưỡng

Chủ vườn tự đặt ngưỡng thấp và ngưỡng cao cho từng cảm biến; app không gợi ý ngưỡng tưới.
Quy tắc:

- Số đo vượt ngưỡng thì mở cảnh báo.
- Cảnh báo chỉ đóng khi giá trị đã quay lại cách ngưỡng ít nhất 2 đơn vị, để tránh bật/tắt
  liên tục.
- Đổi ngưỡng thì các cảnh báo đang mở được đóng lại và đánh giá lại ở số đo kế tiếp.

Phase này chỉ hiển thị cảnh báo trong app; thông báo đẩy chưa có.

## 6. Thử khi chưa có phần cứng

```sh
cd deploy && docker compose --profile iot up -d      # cần MQTT_URL, MQTT_PASSWORD, EMQX_HOOK_SECRET trong .env
docker compose run --rm api provision-devices 1   # in serial, mã kích hoạt, secret
# Kích hoạt thiết bị trong app, sau đó:
cd backend && go run ./cmd/devicesim -broker tcp://localhost:1883 -serial AF-... -secret ... -interval 10s
```
