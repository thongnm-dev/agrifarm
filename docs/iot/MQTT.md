# Giao tiếp thiết bị qua MQTT (Phase 1c)

Tài liệu này mô tả hợp đồng giữa bộ điều khiển ESP32 và backend AgriFarm (ADR-007,
ADR-009, ADR-015). Firmware mẫu ở `firmware/` theo đúng tài liệu này.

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
| `af/v1/{serial}/cmd` | cloud → thiết bị | 1 | không | Lệnh bật/tắt tưới (mục 7) |
| `af/v1/{serial}/ack` | thiết bị → cloud | 1 | không | Nhận hay từ chối lệnh (mục 7) |
| `af/v1/{serial}/event` | thiết bị → cloud | 1 | không | Van thực sự mở/đóng (mục 7) |
| `af/v1/{serial}/config` | cloud → thiết bị | 1 | có | Giới hạn an toàn và luật tưới tự động (mục 8) |

Thiết bị chỉ được gửi lên `status`, `telemetry`, `ack` và `event` của chính mình, và chỉ được đăng ký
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

## 6. Điều khiển tưới: trạng thái tủ điện

Bộ điều khiển có relay gửi thêm các trường sau trong `status`, và gửi lại `status` **mỗi khi**
công tắc tủ điện, nút dừng khẩn cấp hoặc một đầu ra thay đổi:

```json
{
  "online": true,
  "mode": "AUTO",
  "estop": false,
  "actuators": [
    {"ch": "pump1",  "type": "PUMP"},
    {"ch": "valve1", "type": "VALVE"},
    {"ch": "valve2", "type": "VALVE"}
  ],
  "outputs": {"pump1": false, "valve1": false, "valve2": false},
  "config_version": 4
}
```

- `mode`: vị trí công tắc Tay / Tắt / Tự động trên tủ điện (`MANUAL` | `OFF` | `AUTO`). App và luật
  tưới chỉ được bật khi ở `AUTO`. Ở `MANUAL` và `OFF` thiết bị phải từ chối mọi lệnh START.
- `estop`: nút dừng khẩn cấp vật lý. Khi nhấn, thiết bị tự đóng mọi van, tắt bơm và từ chối START.
- `outputs`: trạng thái thật của từng relay. App chỉ hiện "Đang tưới" theo trường này hoặc theo
  sự kiện `RUN_START`, không theo lệnh vừa gửi.
- `config_version`: phiên bản cấu hình (mục 8) thiết bị đang áp dụng. App chỉ báo luật "đang áp dụng"
  khi phiên bản này bằng hoặc mới hơn phiên bản chứa lần sửa luật gần nhất.
- Nếu một vùng đang có lần tưới mở mà `outputs` báo van đã đóng, backend đóng lần tưới đó với lý
  do `STATE_SYNC`.

## 7. Lệnh tưới

Lệnh **không bao giờ được xếp hàng**: app chỉ gửi khi có mạng, backend chỉ gửi khi bộ điều khiển
đang trực tuyến. Thiết bị kết nối với clean session để không nhận lệnh cũ sau khi mất kết nối.

### 7.1. cmd (cloud → thiết bị)

```json
{"cmd_id": "uuid", "action": "START", "valve": "valve1", "pump": "pump1",
 "duration_sec": 600, "ttl_sec": 30, "max_liters": 800}
{"cmd_id": "uuid", "action": "STOP", "valve": "valve1", "ttl_sec": 30}
{"cmd_id": "uuid", "action": "STOP_ALL", "ttl_sec": 30}
```

Thiết bị phải tự kiểm tra lại trước khi chạy START, kể cả khi backend đã kiểm tra:

1. Công tắc ở `AUTO` và không nhấn dừng khẩn cấp.
2. Van có thật trên thiết bị, vùng chưa đang tưới.
3. Số van đang mở trên bơm chưa đạt giới hạn khóa liên động.
4. `duration_sec` trong khoảng cho phép của thiết bị.
5. **Mở van trước, rồi mới chạy bơm.** Khi tắt: tắt bơm khi không còn van nào mở, rồi đóng van.
6. Tự đếm giờ và tự tắt sau `duration_sec` (hoặc khi đủ `max_liters` nếu có đồng hồ nước),
   **không phụ thuộc mạng**.

### 7.2. ack (thiết bị → cloud)

```json
{"cmd_id": "uuid", "result": "ACCEPTED"}
{"cmd_id": "uuid", "result": "REJECTED", "reason": "PANEL_NOT_AUTO"}
```

Gửi ngay khi nhận lệnh. Mã lý do từ chối: `PANEL_NOT_AUTO`, `ESTOP`, `INTERLOCK`, `ZONE_RUNNING`,
`UNKNOWN_VALVE`, `DURATION`, `DAILY_LIMIT` (đã chạm giới hạn số lần hoặc số phút tưới trong ngày),
`UNKNOWN_ACTION`. Nếu backend không nhận được ack trong `ttl_sec` + 5 giây, lệnh chuyển
`EXPIRED` (`NO_ACK`) và app báo thất bại; ack đến trễ sau đó vẫn được ghi lại.

### 7.3. event (thiết bị → cloud)

```json
{"type": "RUN_START", "valve": "valve1", "cmd_id": "uuid"}
{"type": "RUN_END", "valve": "valve1", "cmd_id": "uuid", "duration_sec": 600, "liters": 300, "reason": "DONE"}
```

- `RUN_START` không có `cmd_id` nghĩa là tưới tại tủ điện; backend ghi lần tưới nguồn `LOCAL`.
  Luật tự động bật thì gửi `{"type": "RUN_START", "valve": "valve1", "auto": true, "duration_sec": 600}`;
  backend ghi nguồn `AUTO`.
- Lý do kết thúc: `DONE`, `STOPPED`, `ESTOP`, `PANEL`, `MAX_LITERS`, `POWER`, `MOISTURE_REACHED`
  (đủ độ ẩm), `NO_RISE` (độ ẩm không tăng), `RULE_OFF` (luật bị tắt hoặc tạm dừng giữa chừng),
  `STALE` (luật dừng vì số đo độ ẩm quá cũ).
- `{"type": "RULE_FAULT", "valve": "valve1", "reason": "NO_RISE"}`: luật tự động phát hiện bất thường.
  Backend tạm dừng luật với lý do cảm biến; người dùng phải bật lại trong app.

### 7.4. Giới hạn phía server

Mỗi vùng có thời gian tối đa mỗi lần, tổng thời gian và số lần bật tối đa trong ngày (theo giờ Việt
Nam), lượng nước tối đa tùy chọn. Mỗi bơm có số vùng được mở cùng lúc. Bơm và van của một vùng
phải nằm trên cùng một bộ điều khiển. Quyền bật/tắt (`can_control_irrigation`) do chủ trang trại cấp
riêng cho từng thành viên; người chỉ xem không bao giờ có.

### 7.5. Cập nhật trực tiếp cho app

App mở WebSocket `GET /api/v1/farms/{id}/iot/live` (header `Authorization`). Server gửi
`{"kind": "hello"}` khi kết nối, sau đó `reading`, `state`, `command`, `run`, `rule` mỗi khi có thay đổi; app
tải lại dữ liệu liên quan. Mất WebSocket thì app vẫn tự tải lại mỗi 30 giây.

## 8. Cấu hình và luật tưới tự động (config)

Luật tưới tự động **chạy trên bộ điều khiển** để vẫn đúng khi mất mạng (ADR-009). Cloud lưu luật,
gửi cấu hình xuống topic `config` (retained, QoS 1) mỗi khi vùng, bơm, luật hoặc hiệu chuẩn thay
đổi, và tạm dừng luật khi vườn chuyển giai đoạn.

```json
{
  "version": 4,
  "tz_offset_min": 420,
  "pumps": [{"ch": "pump1", "max_open": 1, "max_run_sec": 3600}],
  "zones": [{
    "valve": "valve1", "pump": "pump1",
    "max_run_sec": 900, "daily_max_sec": 2700, "daily_max_starts": 3, "max_liters": null,
    "auto": {
      "rule_id": "uuid",
      "start_below": "25", "stop_above": "30",
      "run_sec": 600, "min_gap_sec": 3600, "no_rise_sec": 1200, "stale_sec": 900,
      "windows": [{"from": "05:00", "to": "09:00"}],
      "sensors": [{"ch": "soil1", "raw_dry": "3000", "vwc_dry": "5", "raw_wet": "1300", "vwc_wet": "45"}]
    }
  }]
}
```

- Số thập phân được gửi dạng chuỗi. Giờ trong `windows` là giờ địa phương (`tz_offset_min`); `to` nhỏ
  hơn `from` nghĩa là qua đêm. `windows` rỗng là cả ngày.
- `auto` là `null` khi luật tắt, bị tạm dừng, hoặc vùng chưa có cảm biến độ ẩm đã hiệu chuẩn nối vào
  **cùng** bộ điều khiển. Nhận cấu hình mà van đang tưới tự động có `auto: null` thì dừng ngay
  (`RULE_OFF`).
- Thiết bị áp dụng cấu hình rồi gửi lại `status` kèm `config_version`. Nếu thiết bị báo phiên bản cũ
  hơn, backend gửi lại.

Bộ điều khiển chạy luật sau mỗi lần đo:

1. Chỉ khi công tắc tủ điện ở `AUTO`, không dừng khẩn cấp, trong khung giờ cho phép.
2. VWC = nội suy tuyến tính từ giá trị thô theo hiệu chuẩn; nhiều đầu dò thì lấy **trung vị**; bỏ số
   đo cũ hơn `stale_sec`. Không còn số đo mới thì không tưới.
3. Bắt đầu khi VWC < `start_below`, đã nghỉ ít nhất `min_gap_sec` từ lần tưới trước, chưa vượt số lần
   và tổng thời gian trong ngày, bơm còn chỗ (khóa liên động).
4. Tưới tối đa `run_sec`; dừng sớm khi VWC ≥ `stop_above` (`MOISTURE_REACHED`).
5. Tưới `no_rise_sec` mà VWC chưa tăng ít nhất 1 điểm: dừng (`NO_RISE`), gửi `RULE_FAULT` và không tự
   tưới vùng đó nữa cho đến khi nhận cấu hình mới.
6. Bộ đếm theo ngày tính theo giờ địa phương và lưu ở bộ nhớ không mất khi mất điện (firmware).

Phía cloud:

- Mỗi luật có danh sách giai đoạn được phép. Mặc định là mọi giai đoạn **trừ** Chuẩn bị làm bông
  (`FLOWERING_PREPARATION`) và Kích thích ra hoa (`FLOWER_INDUCTION`). App không gợi ý ngưỡng độ ẩm.
- Vòng đối soát chạy mỗi 30 giây. Khi khu vực của vùng ở giai đoạn không được phép (vụ đang mở,
  giai đoạn đã bắt đầu), luật chuyển sang **tạm dừng**, cấu hình được gửi lại với `auto: null` và app
  báo cho chủ vườn. Bật lại phải do người dùng chủ động. Nếu vẫn đang ở giai đoạn không được phép
  thì phải thêm giai đoạn đó vào luật trước.
- Vùng không gán khu vực: xét giai đoạn của cả vườn và mọi khu vực có giai đoạn riêng.

## 9. Thử khi chưa có phần cứng

```sh
cd deploy && docker compose --profile iot up -d      # cần MQTT_URL, MQTT_PASSWORD, EMQX_HOOK_SECRET trong .env
docker compose run --rm api provision-devices 1   # in serial, mã kích hoạt, secret
# Kích hoạt thiết bị trong app, sau đó:
cd backend && go run ./cmd/devicesim -broker tcp://localhost:1883 -serial AF-... -secret ... -interval 10s
```

Bộ giả lập là một bộ điều khiển có `pump1`, `valve1`, `valve2`: nhận lệnh, gửi ack và sự kiện tưới
(lưu lượng 30 lít/phút), độ ẩm đất tăng khi van mở. `-mode MANUAL` giả lập công tắc tủ điện ở vị trí
Tay, `-max-open 2` cho phép mở 2 van cùng lúc. Bộ giả lập nhận `config`, chạy luật tự động như mục 8
(không có bộ nhớ khi mất điện và không kiểm tra số đo cũ).
