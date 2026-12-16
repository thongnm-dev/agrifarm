// Firmware mẫu bộ điều khiển tưới AgriFarm cho ESP32.
// Phần này chỉ nối phần cứng và mạng với lõi điều khiển (lib/agrifarm_core), nơi chứa mọi quy tắc an toàn.
// KHÔNG dùng ở vườn thật trước khi nghiệm thu trên bàn thử (firmware/README.md).
#include <Arduino.h>
#include <Preferences.h>
#include <PubSubClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <esp_system.h>
#include <esp_timer.h>
#include <esp_task_wdt.h>
#include <time.h>

#include "board.h"
#include "controller.h"

#if __has_include("secrets.h")
#include "secrets.h"
#else
#warning "Chưa có include/secrets.h: đang dùng secrets.example.h (chỉ để build thử)"
#include "secrets.example.h"
#endif

#ifndef FW_VERSION
#define FW_VERSION "0.1.0"
#endif

using namespace agrifarm;

namespace {

struct Pin {
  const char* ch;
  bool pump;
  int gpio;
};
#define X(ch, pump, gpio) {ch, pump, gpio},
const Pin kOutputs[] = {OUTPUTS};
#undef X

struct Soil {
  const char* ch;
  int gpio;
};
#define S(ch, gpio) {ch, gpio},
const Soil kSoil[] = {SOIL_SENSORS};
#undef S

const String kBase = String("af/v1/") + DEVICE_SERIAL + "/";

// ---------- Phần cứng ----------

class RelayHw : public Hardware {
 public:
  void setOutput(const std::string& ch, bool on) override {
    for (const auto& p : kOutputs) {
      if (ch == p.ch) {
        digitalWrite(p.gpio, (on != RELAY_ACTIVE_LOW) ? HIGH : LOW);
        Serial.printf("[relay] %s=%d\n", p.ch, on);
      }
    }
  }
};

class NvsStorage : public Storage {
 public:
  void begin() { prefs_.begin("agrifarm", false); }
  std::string load(const std::string& key) override {
    String v = prefs_.getString(key.c_str(), "");
    return std::string(v.c_str());
  }
  void save(const std::string& key, const std::string& value) override {
    // Chỉ ghi khi đổi để đỡ hao flash.
    if (load(key) != value) prefs_.putString(key.c_str(), value.c_str());
  }

 private:
  Preferences prefs_;
};

#if MQTT_TLS
WiFiClientSecure net;
#else
WiFiClient net;
#endif
PubSubClient mqtt(net);

class MqttOutbox : public Outbox {
 public:
  void publish(const char* kind, const std::string& payload, bool retained) override {
    // Mất mạng: bỏ qua. Trạng thái thật được gửi lại (retained) khi kết nối lại.
    if (!mqtt.connected()) return;
    String topic = kBase + kind;
    if (!mqtt.publish(topic.c_str(), reinterpret_cast<const uint8_t*>(payload.data()), payload.size(), retained)) {
      Serial.printf("[mqtt] publish %s failed (%u bytes)\n", kind, (unsigned)payload.size());
    }
  }
};

RelayHw hw;
MqttOutbox outbox;
NvsStorage storage;

Options makeOptions() {
  Options o;
  o.firmware = FW_VERSION;
  o.sampleSec = SAMPLE_SEC;
  for (const auto& p : kOutputs) o.outputs.push_back({p.ch, p.pump});
  for (const auto& s : kSoil) o.soil.push_back({s.ch});
  return o;
}

Controller* ctl = nullptr;

Clock now() {
  Clock c;
  c.nowMs = static_cast<uint64_t>(esp_timer_get_time() / 1000);
  time_t t = time(nullptr);
  struct tm lt;
  // Có giờ NTP (sau năm 2024) thì mới dùng ngày/giờ địa phương cho giới hạn ngày và khung giờ.
  if (t > 1704067200 && localtime_r(&t, &lt)) {
    c.localDay = (lt.tm_year + 1900) * 10000 + (lt.tm_mon + 1) * 100 + lt.tm_mday;
    c.localMinute = lt.tm_hour * 60 + lt.tm_min;
  }
  return c;
}

// ---------- Tủ điện: chống dội 50 ms ----------

struct Debounced {
  int pin;
  int stable = -1;
  int last = -1;
  uint32_t since = 0;
  int read() {
    int v = digitalRead(pin);
    uint32_t t = millis();
    if (v != last) {
      last = v;
      since = t;
    } else if (v != stable && t - since >= 50) {
      stable = v;
    }
    return stable;
  }
};

Debounced panelAuto{PIN_PANEL_AUTO};
Debounced panelManual{PIN_PANEL_MANUAL};
Debounced estopIn{PIN_ESTOP};

void readPanel() {
  int a = panelAuto.read(), m = panelManual.read(), e = estopIn.read();
  if (a < 0 || m < 0 || e < 0) return;  // chưa ổn định
  Panel p = Panel::Off;
  if (a == LOW && m == HIGH) p = Panel::Auto;
  if (m == LOW && a == HIGH) p = Panel::Manual;  // cả hai cùng đóng = lỗi dây → coi như Tắt
  ctl->setPanel(p, e == HIGH, now());
}

// ---------- Cảm biến ----------

double readSoilRaw(int gpio) {
  uint32_t sum = 0;
  for (int i = 0; i < 16; i++) {
    sum += analogRead(gpio);
    delayMicroseconds(200);
  }
  return sum / 16.0;
}

void readSoil() {
  Clock c = now();
  for (const auto& s : kSoil) ctl->onSoilRaw(s.ch, readSoilRaw(s.gpio), c);
}

String msgId() {
  char buf[37];
  uint32_t r[4] = {esp_random(), esp_random(), esp_random(), esp_random()};
  snprintf(buf, sizeof(buf), "%08x-%04x-4%03x-%04x-%04x%08x", r[0], r[1] >> 16, r[1] & 0xfff, (r[2] >> 16 & 0x3fff) | 0x8000,
           r[2] & 0xffff, r[3]);
  return String(buf);
}

void sendTelemetry() {
  readSoil();
  time_t t = time(nullptr);
  std::string payload = ctl->telemetryJson(msgId().c_str(), t > 1704067200 ? t : 0, {});
  outbox.publish("telemetry", payload, false);
}

// ---------- Mạng ----------

void onMessage(char* topic, uint8_t* payload, unsigned int len) {
  String t(topic);
  std::string body(reinterpret_cast<char*>(payload), len);
  if (t == kBase + "cmd") {
    ctl->onCommand(body, now());
  } else if (t == kBase + "config") {
    ctl->onConfig(body, now());
    Serial.printf("[config] v%d\n", ctl->configVersion());
  }
}

uint32_t lastConnectTry = 0;

void ensureMqtt() {
  if (WiFi.status() != WL_CONNECTED || mqtt.connected()) return;
  if (millis() - lastConnectTry < 5000) return;
  lastConnectTry = millis();
  String will = "{\"online\":false}";
  String statusTopic = kBase + "status";
  // clientId = username = serial (backend kiểm tra); clean session: không nhận lệnh cũ khi mất kết nối.
  if (mqtt.connect(DEVICE_SERIAL, DEVICE_SERIAL, DEVICE_SECRET, statusTopic.c_str(), 1, true, will.c_str(), true)) {
    Serial.println("[mqtt] connected");
    mqtt.subscribe((kBase + "cmd").c_str(), 1);
    mqtt.subscribe((kBase + "config").c_str(), 1);
    ctl->publishStatus();
  } else {
    Serial.printf("[mqtt] connect failed rc=%d\n", mqtt.state());
  }
}

uint32_t lastSoil = 0;
uint32_t lastTelemetry = 0;

}  // namespace

void setup() {
  // Đặt mọi relay về TẮT ngay khi có điện, trước cả Wi-Fi (ADR-009 quy tắc 6).
  for (const auto& p : kOutputs) {
    digitalWrite(p.gpio, RELAY_ACTIVE_LOW ? HIGH : LOW);
    pinMode(p.gpio, OUTPUT);
  }
  pinMode(PIN_PANEL_AUTO, INPUT_PULLUP);
  pinMode(PIN_PANEL_MANUAL, INPUT_PULLUP);
  pinMode(PIN_ESTOP, INPUT_PULLUP);
  pinMode(PIN_LED, OUTPUT);
  analogReadResolution(12);
  Serial.begin(115200);
  Serial.printf("\nAgriFarm controller %s, serial %s\n", FW_VERSION, DEVICE_SERIAL);

  // Treo quá 30 giây thì khởi động lại; khi khởi động lại mọi đầu ra về TẮT.
  esp_task_wdt_init(30, true);
  esp_task_wdt_add(nullptr);

  storage.begin();
  static Controller controller(makeOptions(), hw, outbox, storage);
  ctl = &controller;
  ctl->begin(now());

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  configTime(7 * 3600, 0, "pool.ntp.org", "time.google.com");
#if MQTT_TLS
  net.setCACert(MQTT_CA_CERT);
#endif
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setBufferSize(MQTT_MAX_PACKET_SIZE);
  mqtt.setKeepAlive(30);
  mqtt.setCallback(onMessage);
  readSoil();
}

void loop() {
  esp_task_wdt_reset();
  readPanel();
  if (millis() - lastSoil >= SOIL_READ_MS) {
    lastSoil = millis();
    readSoil();
  }
  ensureMqtt();
  mqtt.loop();
  if (mqtt.connected() && (lastTelemetry == 0 || millis() - lastTelemetry >= SAMPLE_SEC * 1000UL)) {
    lastTelemetry = millis();
    sendTelemetry();
  }
  // Luật, hẹn giờ tắt, trình tự van/bơm chạy cả khi mất mạng.
  ctl->tick(now());
  digitalWrite(PIN_LED, mqtt.connected() ? HIGH : (millis() / 500) % 2);
  delay(20);
}
