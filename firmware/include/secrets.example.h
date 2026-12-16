// Chép thành include/secrets.h (đã có trong .gitignore) và điền thông tin thật.
// Serial và secret lấy từ lệnh `api provision-devices` (mỗi thiết bị một bộ, không dùng lại).
#pragma once

#define WIFI_SSID "ten-wifi"
#define WIFI_PASSWORD "mat-khau-wifi"

// Broker EMQX. Dùng TLS (cổng 8883) khi chạy thật; cổng 1883 chỉ để thử trong mạng nội bộ.
#define MQTT_HOST "192.168.1.10"
#define MQTT_PORT 1883
#define MQTT_TLS 0
// Khi MQTT_TLS 1: chứng chỉ CA của broker (PEM).
#define MQTT_CA_CERT ""

#define DEVICE_SERIAL "AF-XXXXXXXX"
#define DEVICE_SECRET "secret-tu-provision-devices"
