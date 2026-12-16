// Sơ đồ chân cho bo ESP32 DevKit (esp32dev) + module relay 4 kênh. Sửa theo tủ điện thực tế.
// Xem firmware/README.md mục "Đấu nối" trước khi cấp điện cho bơm.
#pragma once

// Relay: mức kích. Đa số module relay quang 5V kích mức THẤP.
#define RELAY_ACTIVE_LOW 1

// Đầu ra: tên kênh (khớp app/cloud), loại, chân GPIO.
#define OUTPUTS                    \
  X("pump1", true, 26)             \
  X("valve1", false, 25)           \
  X("valve2", false, 33)

// Cảm biến độ ẩm đất điện dung, chân ADC1 (ADC2 không dùng được khi bật Wi-Fi).
#define SOIL_SENSORS \
  S("soil1", 34)     \
  S("soil2", 35)

// Công tắc 3 vị trí Tay / Tắt / Tự động: hai tiếp điểm, nối GND khi đóng (INPUT_PULLUP).
#define PIN_PANEL_AUTO 18    // đóng khi ở vị trí Tự động
#define PIN_PANEL_MANUAL 19  // đóng khi ở vị trí Tay
// Nút dừng khẩn cấp: dùng tiếp điểm thường đóng (NC) nối GND. Đứt dây hoặc nhấn nút = HIGH = dừng.
// Nút phải đồng thời ngắt trực tiếp nguồn cuộn hút contactor bơm (ADR-008), không chỉ báo cho ESP32.
#define PIN_ESTOP 21

// Đèn trạng thái (đèn trên bo).
#define PIN_LED 2

// Chu kỳ: gửi số đo lên cloud và đọc cảm biến cho luật tự động.
#define SAMPLE_SEC 300
#define SOIL_READ_MS 30000
