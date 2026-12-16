// Lõi điều khiển tưới AgriFarm: không phụ thuộc Arduino, chạy và kiểm thử được trên máy tính.
// Giao thức: docs/iot/MQTT.md. Quy tắc an toàn: ADR-009.
//
// Lõi không tự đọc phần cứng hay mạng. Phần glue (src/main.cpp) gọi:
//   - begin() lúc khởi động (mọi đầu ra TẮT, ADR-009 quy tắc 6),
//   - setPanel() khi công tắc tủ điện / nút dừng khẩn cấp đổi,
//   - onSoilRaw() mỗi lần đọc cảm biến độ ẩm, telemetryJson() để gửi số đo,
//   - onCommand() / onConfig() khi nhận MQTT,
//   - tick() thường xuyên (vài lần mỗi giây).
// Lõi trả hành động qua Hardware (bật/tắt relay), Outbox (gửi MQTT) và Storage (lưu khi mất điện).
#pragma once

#include <cstdint>
#include <map>
#include <string>
#include <vector>

namespace agrifarm {

enum class Panel { Manual, Off, Auto };

const char* panelName(Panel p);

struct Output {
  std::string ch;
  bool pump;  // true = bơm, false = van
};

struct SoilChannel {
  std::string ch;
};

struct OtherChannel {
  std::string ch;
  std::string type;  // AIR_TEMP, AIR_HUMIDITY, RAIN, SOIL_TEMP
};

struct Hardware {
  virtual ~Hardware() = default;
  virtual void setOutput(const std::string& ch, bool on) = 0;
};

struct Outbox {
  virtual ~Outbox() = default;
  // kind: "status" | "telemetry" | "ack" | "event"
  virtual void publish(const char* kind, const std::string& payload, bool retained) = 0;
};

// Bộ nhớ không mất khi mất điện (NVS trên ESP32).
struct Storage {
  virtual ~Storage() = default;
  virtual std::string load(const std::string& key) = 0;
  virtual void save(const std::string& key, const std::string& value) = 0;
};

// Thời gian: nowMs là thời gian chạy (không lùi), localDay/localMinute theo giờ địa phương,
// -1 khi thiết bị chưa có giờ (chưa đồng bộ NTP).
struct Clock {
  uint64_t nowMs = 0;
  int32_t localDay = -1;     // yyyymmdd
  int32_t localMinute = -1;  // phút từ 0h
};

struct Options {
  std::string firmware = "0.1.0";
  int sampleSec = 300;
  std::vector<Output> outputs;
  std::vector<SoilChannel> soil;
  std::vector<OtherChannel> others;
  // Giới hạn cứng của thiết bị, áp dụng cả khi chưa có cấu hình từ cloud.
  int hardMaxRunSec = 3600;
  int defaultMaxOpen = 1;
  // Trình tự an toàn: mở van rồi mới chạy bơm; tắt bơm rồi mới đóng van (ADR-009 quy tắc 7).
  uint32_t valveLeadMs = 2000;
  uint32_t pumpLagMs = 2000;
};

class Controller {
 public:
  Controller(Options opts, Hardware& hw, Outbox& out, Storage& store);

  void begin(const Clock& c);
  void setPanel(Panel p, bool estop, const Clock& c);
  void onSoilRaw(const std::string& ch, double raw, const Clock& c);
  void onCommand(const std::string& payload, const Clock& c);
  void onConfig(const std::string& payload, const Clock& c);
  void tick(const Clock& c);

  // Gửi khi kết nối MQTT xong (retained).
  void publishStatus();
  // Số đo dạng JSON cho topic telemetry; otherValues: kênh khác → giá trị đã đổi đơn vị.
  std::string telemetryJson(const std::string& msgId, int64_t unixTs,
                            const std::map<std::string, double>& otherValues) const;

  // Cho kiểm thử và màn hình chẩn đoán.
  bool isOpen(const std::string& valve) const { return runs_.count(valve) > 0; }
  bool pumpOn(const std::string& pump) const;
  int configVersion() const { return cfg_.version; }
  bool faulted(const std::string& valve) const;
  double vwc(const std::string& valve, const Clock& c, bool* ok) const;

 private:
  struct Sensor {
    std::string ch;
    double rawDry, vwcDry, rawWet, vwcWet;
  };
  struct Auto {
    std::string ruleId;
    double startBelow = 0, stopAbove = 0;
    int runSec = 0, minGapSec = 0, noRiseSec = 0, staleSec = 900;
    std::vector<std::pair<int, int>> windows;  // phút [from, to)
    std::vector<Sensor> sensors;
  };
  struct Zone {
    std::string valve, pump;
    int maxRunSec = 0, dailyMaxSec = 0, dailyMaxStarts = 0;
    bool hasAuto = false;
    Auto autoRule;
  };
  struct Config {
    int version = 0;
    std::map<std::string, int> pumpMaxOpen;
    std::map<std::string, int> pumpMaxRun;
    std::vector<Zone> zones;
  };
  struct Run {
    std::string cmdId;
    bool autoRun = false;
    uint64_t startedMs = 0;
    uint64_t endMs = 0;
    double startVwc = 0;
    bool pumpStarted = false;
  };
  struct Counters {
    int32_t day = -1;
    int starts = 0;
    int usedSec = 0;
    uint64_t lastEndMs = 0;
    bool everEnded = false;
    bool faulted = false;
  };
  struct Reading {
    double raw = 0;
    uint64_t atMs = 0;
    bool have = false;
  };

  bool parseConfig(const std::string& payload, Config& out) const;
  const Zone* zone(const std::string& valve) const;
  std::string pumpFor(const std::string& valve) const;
  bool knownValve(const std::string& valve) const;
  int openOnPump(const std::string& pump) const;
  int maxOpen(const std::string& pump) const;
  Counters& counters(const std::string& valve, const Clock& c);
  // Trả "" nếu được bật, ngược lại mã lý do (giống mã ack trong MQTT.md).
  std::string startBlocked(const std::string& valve, int durationSec, const Clock& c);
  void open(const std::string& valve, Run r, int durationSec, const Clock& c);
  void close(const std::string& valve, const char* reason, const Clock& c);
  void closeAll(const char* reason, const Clock& c);
  void ack(const std::string& cmdId, bool ok, const std::string& reason);
  void evaluateRules(const Clock& c);
  void persistCounters();
  void loadCounters();

  Options opts_;
  Hardware& hw_;
  Outbox& out_;
  Storage& store_;
  Config cfg_;
  Panel panel_ = Panel::Off;
  bool estop_ = true;  // chưa đọc được tủ điện: coi như đang dừng khẩn cấp
  std::map<std::string, Run> runs_;
  std::map<std::string, uint64_t> valveCloseAt_;  // van chờ đóng sau khi bơm tắt
  std::map<std::string, bool> outputs_;
  std::map<std::string, Counters> counters_;
  std::map<std::string, Reading> readings_;
  uint64_t bootMs_ = 0;
  bool dirty_ = false;  // cần gửi lại status
};

}  // namespace agrifarm
