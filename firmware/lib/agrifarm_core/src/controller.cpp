#include "controller.h"

#include <ArduinoJson.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>

namespace agrifarm {

const char* panelName(Panel p) {
  switch (p) {
    case Panel::Manual:
      return "MANUAL";
    case Panel::Off:
      return "OFF";
    case Panel::Auto:
      return "AUTO";
  }
  return "OFF";
}

namespace {

// Số thập phân từ cloud được gửi dạng chuỗi ("25.5"); chấp nhận cả số.
bool numberOf(JsonVariantConst v, double& out) {
  if (v.is<const char*>()) {
    const char* s = v.as<const char*>();
    char* end = nullptr;
    out = std::strtod(s, &end);
    return end != s && *end == '\0';
  }
  if (v.is<double>() || v.is<long>()) {
    out = v.as<double>();
    return true;
  }
  return false;
}

int parseHHMM(const char* s) {
  int h = 0, m = 0;
  if (!s || std::sscanf(s, "%d:%d", &h, &m) != 2 || h < 0 || h > 23 || m < 0 || m > 59) return -1;
  return h * 60 + m;
}

double median(std::vector<double> v) {
  std::sort(v.begin(), v.end());
  size_t n = v.size();
  return n % 2 ? v[n / 2] : (v[n / 2 - 1] + v[n / 2]) / 2;
}

bool inWindows(const std::vector<std::pair<int, int>>& windows, int minute) {
  if (windows.empty()) return true;
  if (minute < 0) return false;  // chưa có giờ: không tự tưới khi luật giới hạn khung giờ
  for (const auto& w : windows) {
    if (w.first < w.second ? (minute >= w.first && minute < w.second) : (minute >= w.first || minute < w.second)) {
      return true;
    }
  }
  return false;
}

}  // namespace

Controller::Controller(Options opts, Hardware& hw, Outbox& out, Storage& store)
    : opts_(std::move(opts)), hw_(hw), out_(out), store_(store) {}

void Controller::begin(const Clock& c) {
  bootMs_ = c.nowMs;
  // ADR-009 quy tắc 6: có điện lại thì bơm TẮT, mọi van ĐÓNG. Bơm tắt trước.
  for (const auto& o : opts_.outputs) {
    if (o.pump) hw_.setOutput(o.ch, false);
  }
  for (const auto& o : opts_.outputs) {
    if (!o.pump) hw_.setOutput(o.ch, false);
    outputs_[o.ch] = false;
  }
  std::string saved = store_.load("cfg");
  Config cfg;
  if (!saved.empty() && parseConfig(saved, cfg)) cfg_ = cfg;
  loadCounters();
  // Sau khi khởi động lại không biết lần tưới trước kết thúc lúc nào: tính khoảng nghỉ từ lúc khởi động.
  for (auto& kv : counters_) {
    kv.second.lastEndMs = bootMs_;
    kv.second.everEnded = true;
  }
  dirty_ = true;
}

const Controller::Zone* Controller::zone(const std::string& valve) const {
  for (const auto& z : cfg_.zones) {
    if (z.valve == valve) return &z;
  }
  return nullptr;
}

bool Controller::knownValve(const std::string& valve) const {
  for (const auto& o : opts_.outputs) {
    if (!o.pump && o.ch == valve) return true;
  }
  return false;
}

std::string Controller::pumpFor(const std::string& valve) const {
  if (const Zone* z = zone(valve)) return z->pump;
  for (const auto& o : opts_.outputs) {
    if (o.pump) return o.ch;  // chưa có cấu hình: bơm đầu tiên
  }
  return "";
}

bool Controller::pumpOn(const std::string& pump) const {
  auto it = outputs_.find(pump);
  return it != outputs_.end() && it->second;
}

int Controller::openOnPump(const std::string& pump) const {
  int n = 0;
  for (const auto& kv : runs_) {
    if (pumpFor(kv.first) == pump) n++;
  }
  return n;
}

int Controller::maxOpen(const std::string& pump) const {
  auto it = cfg_.pumpMaxOpen.find(pump);
  return it == cfg_.pumpMaxOpen.end() ? opts_.defaultMaxOpen : it->second;
}

Controller::Counters& Controller::counters(const std::string& valve, const Clock& c) {
  auto ins = counters_.emplace(valve, Counters{});
  Counters& k = ins.first->second;
  if (ins.second) {
    // Chưa biết lần tưới trước kết thúc lúc nào (vừa khởi động): tính khoảng nghỉ từ lúc khởi động.
    k.lastEndMs = bootMs_;
    k.everEnded = true;
  }
  if (c.localDay >= 0 && k.day != c.localDay) {
    k.day = c.localDay;
    k.starts = 0;
    k.usedSec = 0;
  }
  return k;
}

bool Controller::faulted(const std::string& valve) const {
  auto it = counters_.find(valve);
  return it != counters_.end() && it->second.faulted;
}

std::string Controller::startBlocked(const std::string& valve, int durationSec, const Clock& c) {
  if (estop_) return "ESTOP";
  if (panel_ != Panel::Auto) return "PANEL_NOT_AUTO";
  if (!knownValve(valve)) return "UNKNOWN_VALVE";
  if (runs_.count(valve) || valveCloseAt_.count(valve)) return "ZONE_RUNNING";
  const Zone* z = zone(valve);
  int limit = opts_.hardMaxRunSec;
  if (z && z->maxRunSec > 0) limit = std::min(limit, z->maxRunSec);
  std::string pump = pumpFor(valve);
  auto pm = cfg_.pumpMaxRun.find(pump);
  if (pm != cfg_.pumpMaxRun.end() && pm->second > 0) limit = std::min(limit, pm->second);
  if (durationSec <= 0 || durationSec > limit) return "DURATION";
  if (openOnPump(pump) >= maxOpen(pump)) return "INTERLOCK";
  if (z) {
    Counters& k = counters(valve, c);
    if (z->dailyMaxStarts > 0 && k.starts >= z->dailyMaxStarts) return "DAILY_LIMIT";
    if (z->dailyMaxSec > 0 && k.usedSec + durationSec > z->dailyMaxSec) return "DAILY_LIMIT";
  }
  return "";
}

void Controller::open(const std::string& valve, Run r, int durationSec, const Clock& c) {
  r.startedMs = c.nowMs;
  r.endMs = c.nowMs + static_cast<uint64_t>(durationSec) * 1000;
  r.pumpStarted = false;
  // Mở van trước; bơm chạy sau valveLeadMs trong tick().
  hw_.setOutput(valve, true);
  outputs_[valve] = true;
  runs_[valve] = r;
  Counters& k = counters(valve, c);
  k.starts++;
  persistCounters();

  JsonDocument ev;
  ev["type"] = "RUN_START";
  ev["valve"] = valve;
  if (!r.cmdId.empty()) ev["cmd_id"] = r.cmdId;
  if (r.autoRun) {
    ev["auto"] = true;
    ev["duration_sec"] = durationSec;
  }
  std::string s;
  serializeJson(ev, s);
  out_.publish("event", s, false);
  dirty_ = true;
}

void Controller::close(const std::string& valve, const char* reason, const Clock& c) {
  auto it = runs_.find(valve);
  if (it == runs_.end()) return;
  Run r = it->second;
  runs_.erase(it);
  std::string pump = pumpFor(valve);
  if (openOnPump(pump) == 0 && pumpOn(pump)) {
    // Van cuối cùng của bơm: tắt bơm trước, đóng van sau pumpLagMs để không chạy bơm vào đường ống kín.
    hw_.setOutput(pump, false);
    outputs_[pump] = false;
    valveCloseAt_[valve] = c.nowMs + opts_.pumpLagMs;
  } else {
    hw_.setOutput(valve, false);
    outputs_[valve] = false;
  }
  int secs = static_cast<int>((c.nowMs - r.startedMs) / 1000);
  Counters& k = counters(valve, c);
  k.usedSec += secs;
  k.lastEndMs = c.nowMs;
  k.everEnded = true;
  persistCounters();

  JsonDocument ev;
  ev["type"] = "RUN_END";
  ev["valve"] = valve;
  if (!r.cmdId.empty()) ev["cmd_id"] = r.cmdId;
  ev["duration_sec"] = secs;
  ev["reason"] = reason;
  std::string s;
  serializeJson(ev, s);
  out_.publish("event", s, false);
  dirty_ = true;
}

void Controller::closeAll(const char* reason, const Clock& c) {
  std::vector<std::string> open;
  for (const auto& kv : runs_) open.push_back(kv.first);
  for (const auto& v : open) close(v, reason, c);
}

void Controller::ack(const std::string& cmdId, bool ok, const std::string& reason) {
  JsonDocument d;
  d["cmd_id"] = cmdId;
  d["result"] = ok ? "ACCEPTED" : "REJECTED";
  if (!reason.empty()) d["reason"] = reason;
  std::string s;
  serializeJson(d, s);
  out_.publish("ack", s, false);
}

void Controller::setPanel(Panel p, bool estop, const Clock& c) {
  if (p == panel_ && estop == estop_) return;
  bool wasEstop = estop_;
  Panel was = panel_;
  panel_ = p;
  estop_ = estop;
  if (estop && !wasEstop) {
    // Dừng khẩn cấp: tắt ngay mọi đầu ra, không chờ trình tự (relay phần cứng cũng ngắt độc lập).
    closeAll("ESTOP", c);
    for (const auto& o : opts_.outputs) {
      hw_.setOutput(o.ch, false);
      outputs_[o.ch] = false;
    }
    valveCloseAt_.clear();
  } else if (p != Panel::Auto && was == Panel::Auto) {
    // Chuyển công tắc sang Tay/Tắt: phần mềm nhả mọi đầu ra, tủ điện điều khiển bằng tay.
    closeAll("PANEL", c);
  }
  dirty_ = true;
}

void Controller::onSoilRaw(const std::string& ch, double raw, const Clock& c) {
  Reading& r = readings_[ch];
  r.raw = raw;
  r.atMs = c.nowMs;
  r.have = true;
}

double Controller::vwc(const std::string& valve, const Clock& c, bool* ok) const {
  *ok = false;
  const Zone* z = zone(valve);
  if (!z || !z->hasAuto) return 0;
  std::vector<double> vals;
  for (const auto& s : z->autoRule.sensors) {
    auto it = readings_.find(s.ch);
    if (it == readings_.end() || !it->second.have) continue;
    // Số đo cũ không dùng để tưới.
    if (c.nowMs - it->second.atMs > static_cast<uint64_t>(z->autoRule.staleSec) * 1000) continue;
    if (s.rawWet == s.rawDry) continue;
    vals.push_back(s.vwcDry + (it->second.raw - s.rawDry) * (s.vwcWet - s.vwcDry) / (s.rawWet - s.rawDry));
  }
  if (vals.empty()) return 0;
  *ok = true;
  return median(vals);  // ADR-009 quy tắc 3: nhiều đầu dò thì dùng trung vị
}

void Controller::onCommand(const std::string& payload, const Clock& c) {
  JsonDocument d;
  if (deserializeJson(d, payload)) return;
  std::string cmdId = d["cmd_id"] | "";
  std::string action = d["action"] | "";
  if (cmdId.empty()) return;
  // Lệnh không bao giờ xếp hàng: xử lý ngay khi nhận, không làm được thì từ chối (ttl_sec tính từ lúc nhận).
  if (action == "START") {
    std::string valve = d["valve"] | "";
    int dur = d["duration_sec"] | 0;
    std::string why = startBlocked(valve, dur, c);
    if (!why.empty()) {
      ack(cmdId, false, why);
      return;
    }
    ack(cmdId, true, "");
    Run r;
    r.cmdId = cmdId;
    open(valve, r, dur, c);
  } else if (action == "STOP") {
    std::string valve = d["valve"] | "";
    close(valve, "STOPPED", c);
    ack(cmdId, true, "");
  } else if (action == "STOP_ALL") {
    closeAll("STOPPED", c);
    ack(cmdId, true, "");
  } else {
    ack(cmdId, false, "UNKNOWN_ACTION");
  }
}

bool Controller::parseConfig(const std::string& payload, Config& out) const {
  JsonDocument d;
  if (deserializeJson(d, payload)) return false;
  out = Config{};
  out.version = d["version"] | 0;
  if (out.version <= 0) return false;
  for (JsonObjectConst p : d["pumps"].as<JsonArrayConst>()) {
    std::string ch = p["ch"] | "";
    out.pumpMaxOpen[ch] = std::max(1, static_cast<int>(p["max_open"] | 1));
    out.pumpMaxRun[ch] = p["max_run_sec"] | 0;
  }
  for (JsonObjectConst zj : d["zones"].as<JsonArrayConst>()) {
    Zone z;
    z.valve = zj["valve"] | "";
    z.pump = zj["pump"] | "";
    z.maxRunSec = zj["max_run_sec"] | 0;
    z.dailyMaxSec = zj["daily_max_sec"] | 0;
    z.dailyMaxStarts = zj["daily_max_starts"] | 0;
    JsonObjectConst a = zj["auto"];
    if (!a.isNull()) {
      Auto& r = z.autoRule;
      r.ruleId = a["rule_id"] | "";
      bool ok = numberOf(a["start_below"], r.startBelow) && numberOf(a["stop_above"], r.stopAbove) &&
                r.startBelow < r.stopAbove;
      r.runSec = a["run_sec"] | 0;
      r.minGapSec = a["min_gap_sec"] | 0;
      r.noRiseSec = a["no_rise_sec"] | 1200;
      r.staleSec = a["stale_sec"] | 900;
      for (JsonObjectConst w : a["windows"].as<JsonArrayConst>()) {
        int f = parseHHMM(w["from"]), t = parseHHMM(w["to"]);
        if (f < 0 || t < 0 || f == t) ok = false;
        r.windows.push_back({f, t});
      }
      for (JsonObjectConst s : a["sensors"].as<JsonArrayConst>()) {
        Sensor sc;
        sc.ch = s["ch"] | "";
        if (numberOf(s["raw_dry"], sc.rawDry) && numberOf(s["vwc_dry"], sc.vwcDry) && numberOf(s["raw_wet"], sc.rawWet) &&
            numberOf(s["vwc_wet"], sc.vwcWet) && sc.rawDry != sc.rawWet) {
          r.sensors.push_back(sc);
        }
      }
      // Cấu hình sai thì vùng không tưới tự động (an toàn), giới hạn thủ công vẫn áp dụng.
      z.hasAuto = ok && r.runSec > 0 && !r.sensors.empty();
    }
    if (!z.valve.empty()) out.zones.push_back(z);
  }
  return true;
}

void Controller::onConfig(const std::string& payload, const Clock& c) {
  Config cfg;
  if (!parseConfig(payload, cfg)) return;
  cfg_ = cfg;
  store_.save("cfg", payload);
  // Cấu hình mới: bỏ trạng thái lỗi luật (người dùng đã bật lại trên app).
  for (auto& kv : counters_) kv.second.faulted = false;
  // Van đang tưới tự động mà vùng không còn luật: dừng ngay.
  std::vector<std::string> stop;
  for (const auto& kv : runs_) {
    const Zone* z = zone(kv.first);
    if (kv.second.autoRun && (!z || !z->hasAuto)) stop.push_back(kv.first);
  }
  for (const auto& v : stop) close(v, "RULE_OFF", c);
  dirty_ = true;
}

void Controller::evaluateRules(const Clock& c) {
  for (const auto& z : cfg_.zones) {
    if (!z.hasAuto) continue;
    const Auto& a = z.autoRule;
    bool ok = false;
    double v = vwc(z.valve, c, &ok);
    Counters& k = counters(z.valve, c);
    auto run = runs_.find(z.valve);
    if (run != runs_.end()) {
      if (!run->second.autoRun) continue;
      if (!ok) {
        // Mất số đo mới trong lúc tưới: dừng an toàn, không đoán.
        close(z.valve, "STALE", c);
      } else if (v >= a.stopAbove) {
        close(z.valve, "MOISTURE_REACHED", c);
      } else if (c.nowMs - run->second.startedMs >= static_cast<uint64_t>(a.noRiseSec) * 1000 &&
                 v < run->second.startVwc + 1.0) {
        // ADR-009 quy tắc 3: tưới mà độ ẩm không tăng → dừng và báo lỗi.
        close(z.valve, "NO_RISE", c);
        k.faulted = true;
        JsonDocument ev;
        ev["type"] = "RULE_FAULT";
        ev["valve"] = z.valve;
        ev["reason"] = "NO_RISE";
        std::string s;
        serializeJson(ev, s);
        out_.publish("event", s, false);
      }
      continue;
    }
    if (!ok || k.faulted || v >= a.startBelow) continue;
    if (!inWindows(a.windows, c.localMinute)) continue;
    if (k.everEnded && c.nowMs - k.lastEndMs < static_cast<uint64_t>(a.minGapSec) * 1000) continue;
    if (!startBlocked(z.valve, a.runSec, c).empty()) continue;
    Run r;
    r.autoRun = true;
    r.startVwc = v;
    open(z.valve, r, a.runSec, c);
  }
}

void Controller::tick(const Clock& c) {
  // Bơm chạy sau khi van đã mở đủ lâu.
  for (auto& kv : runs_) {
    Run& r = kv.second;
    if (!r.pumpStarted && c.nowMs - r.startedMs >= opts_.valveLeadMs) {
      std::string pump = pumpFor(kv.first);
      if (!pump.empty() && !pumpOn(pump)) {
        hw_.setOutput(pump, true);
        outputs_[pump] = true;
        dirty_ = true;
      }
      r.pumpStarted = true;
    }
  }
  // Hết giờ: bộ điều khiển tự tắt, không phụ thuộc mạng.
  std::vector<std::string> done;
  for (const auto& kv : runs_) {
    if (c.nowMs >= kv.second.endMs) done.push_back(kv.first);
  }
  for (const auto& v : done) close(v, "DONE", c);
  // Đóng các van đang chờ sau khi bơm tắt.
  for (auto it = valveCloseAt_.begin(); it != valveCloseAt_.end();) {
    if (c.nowMs >= it->second) {
      hw_.setOutput(it->first, false);
      outputs_[it->first] = false;
      dirty_ = true;
      it = valveCloseAt_.erase(it);
    } else {
      ++it;
    }
  }
  evaluateRules(c);
  if (dirty_) publishStatus();
}

void Controller::publishStatus() {
  dirty_ = false;
  JsonDocument d;
  d["online"] = true;
  d["fw"] = opts_.firmware;
  d["sample_sec"] = opts_.sampleSec;
  JsonArray sensors = d["sensors"].to<JsonArray>();
  for (const auto& s : opts_.soil) {
    JsonObject o = sensors.add<JsonObject>();
    o["ch"] = s.ch;
    o["type"] = "SOIL_MOISTURE";
  }
  for (const auto& s : opts_.others) {
    JsonObject o = sensors.add<JsonObject>();
    o["ch"] = s.ch;
    o["type"] = s.type;
  }
  d["mode"] = panelName(panel_);
  d["estop"] = estop_;
  JsonArray acts = d["actuators"].to<JsonArray>();
  JsonObject outs = d["outputs"].to<JsonObject>();
  for (const auto& o : opts_.outputs) {
    JsonObject a = acts.add<JsonObject>();
    a["ch"] = o.ch;
    a["type"] = o.pump ? "PUMP" : "VALVE";
    auto it = outputs_.find(o.ch);
    outs[o.ch] = it != outputs_.end() && it->second;
  }
  if (cfg_.version > 0) d["config_version"] = cfg_.version;
  std::string s;
  serializeJson(d, s);
  out_.publish("status", s, true);
}

std::string Controller::telemetryJson(const std::string& msgId, int64_t unixTs,
                                      const std::map<std::string, double>& otherValues) const {
  JsonDocument d;
  d["msg_id"] = msgId;
  if (unixTs > 0) d["ts"] = unixTs;
  JsonArray rs = d["readings"].to<JsonArray>();
  for (const auto& s : opts_.soil) {
    auto it = readings_.find(s.ch);
    if (it == readings_.end() || !it->second.have) continue;
    JsonObject o = rs.add<JsonObject>();
    o["ch"] = s.ch;
    o["raw"] = std::round(it->second.raw);
  }
  for (const auto& kv : otherValues) {
    JsonObject o = rs.add<JsonObject>();
    o["ch"] = kv.first;
    o["value"] = std::round(kv.second * 10) / 10;
  }
  std::string s;
  serializeJson(d, s);
  return s;
}

void Controller::persistCounters() {
  JsonDocument d;
  for (const auto& kv : counters_) {
    JsonArray a = d[kv.first].to<JsonArray>();
    a.add(kv.second.day);
    a.add(kv.second.starts);
    a.add(kv.second.usedSec);
  }
  std::string s;
  serializeJson(d, s);
  store_.save("cnt", s);
}

void Controller::loadCounters() {
  std::string s = store_.load("cnt");
  if (s.empty()) return;
  JsonDocument d;
  if (deserializeJson(d, s)) return;
  for (JsonPairConst kv : d.as<JsonObjectConst>()) {
    JsonArrayConst a = kv.value().as<JsonArrayConst>();
    Counters& k = counters_[kv.key().c_str()];
    k.day = a[0] | -1;
    k.starts = a[1] | 0;
    k.usedSec = a[2] | 0;
  }
}

}  // namespace agrifarm
