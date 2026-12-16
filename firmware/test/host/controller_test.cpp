// Kiểm thử lõi điều khiển trên máy tính (không cần ESP32): make -C firmware test
#include <ArduinoJson.h>

#include <cstdio>
#include <functional>
#include <string>
#include <vector>

#include "controller.h"

using namespace agrifarm;

static int failures = 0;
static int checks = 0;
#define CHECK(cond)                                                     \
  do {                                                                  \
    checks++;                                                           \
    if (!(cond)) {                                                      \
      failures++;                                                       \
      std::printf("  FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond);     \
    }                                                                   \
  } while (0)

struct FakeHw : Hardware {
  std::map<std::string, bool> out;
  std::vector<std::string> log;  // "valve1=1", "pump1=0", ... theo thứ tự
  void setOutput(const std::string& ch, bool on) override {
    out[ch] = on;
    log.push_back(ch + (on ? "=1" : "=0"));
  }
};

struct Msg {
  std::string kind;
  JsonDocument doc;
  bool retained;
};

struct FakeOut : Outbox {
  std::vector<Msg> msgs;
  void publish(const char* kind, const std::string& payload, bool retained) override {
    Msg m{kind, JsonDocument(), retained};
    deserializeJson(m.doc, payload);
    msgs.push_back(std::move(m));
  }
  const Msg* last(const std::string& kind) const {
    for (auto it = msgs.rbegin(); it != msgs.rend(); ++it) {
      if (it->kind == kind) return &*it;
    }
    return nullptr;
  }
  int count(const std::string& kind, const std::string& type = "") const {
    int n = 0;
    for (const auto& m : msgs) {
      if (m.kind == kind && (type.empty() || type == (m.doc["type"] | ""))) n++;
    }
    return n;
  }
};

struct FakeStore : Storage {
  std::map<std::string, std::string> kv;
  std::string load(const std::string& k) override { return kv.count(k) ? kv[k] : ""; }
  void save(const std::string& k, const std::string& v) override { kv[k] = v; }
};

Options opts() {
  Options o;
  o.firmware = "test";
  o.outputs = {{"pump1", true}, {"valve1", false}, {"valve2", false}};
  o.soil = {{"soil1"}, {"soil2"}};
  o.others = {{"air_t", "AIR_TEMP"}};
  return o;
}

struct Rig {
  FakeHw hw;
  FakeOut out;
  FakeStore store;
  Controller ctl{opts(), hw, out, store};
  Clock c;
  Rig() {
    c.nowMs = 1000;
    c.localDay = 20261216;
    c.localMinute = 6 * 60;
  }
  void advance(uint64_t ms) {
    c.nowMs += ms;
    ctl.tick(c);
  }
  void cmd(const std::string& json) { ctl.onCommand(json, c); }
  std::string ackResult() const { return out.last("ack")->doc["result"] | ""; }
  std::string ackReason() const { return out.last("ack")->doc["reason"] | ""; }
};

// Cấu hình giống backend gửi (số thập phân dạng chuỗi). Hiệu chuẩn: 3000 → 5%, 1300 → 45%.
const char* kConfig = R"({"version":7,"tz_offset_min":420,
  "pumps":[{"ch":"pump1","max_open":1,"max_run_sec":3600}],
  "zones":[{"valve":"valve1","pump":"pump1","max_run_sec":900,"daily_max_sec":1200,"daily_max_starts":3,"max_liters":null,
    "auto":{"rule_id":"r1","start_below":"25","stop_above":"30","run_sec":600,"min_gap_sec":3600,"no_rise_sec":1200,
      "stale_sec":900,"windows":[{"from":"05:00","to":"09:00"}],
      "sensors":[{"ch":"soil1","raw_dry":"3000","vwc_dry":"5","raw_wet":"1300","vwc_wet":"45"}]}},
   {"valve":"valve2","pump":"pump1","max_run_sec":900,"daily_max_sec":2700,"daily_max_starts":3,"max_liters":null,"auto":null}]})";

double rawFor(double vwc) { return 3000 + (vwc - 5) * (1300 - 3000) / 40.0; }

void test_power_on_safe() {
  std::puts("power on: every output off, pump first");
  Rig r;
  r.ctl.begin(r.c);
  CHECK(r.hw.log.size() == 3);
  CHECK(r.hw.log[0] == "pump1=0");
  CHECK(!r.hw.out["valve1"] && !r.hw.out["valve2"]);
  // Chưa đọc tủ điện: coi như dừng khẩn cấp, từ chối lệnh.
  r.cmd(R"({"cmd_id":"c0","action":"START","valve":"valve1","duration_sec":60})");
  CHECK(r.ackResult() == "REJECTED" && r.ackReason() == "ESTOP");
}

void test_manual_command_sequence() {
  std::puts("manual START/STOP: valve before pump, pump off before valve");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.hw.log.clear();
  r.cmd(R"({"cmd_id":"c1","action":"START","valve":"valve1","pump":"pump1","duration_sec":60,"ttl_sec":30})");
  CHECK(r.ackResult() == "ACCEPTED");
  CHECK(r.hw.out["valve1"] && !r.hw.out["pump1"]);
  CHECK(r.out.count("event", "RUN_START") == 1);
  CHECK((r.out.last("event")->doc["cmd_id"] | "") == std::string("c1"));
  r.advance(2000);
  CHECK(r.hw.out["pump1"]);
  CHECK(r.hw.log.size() == 2 && r.hw.log[0] == "valve1=1" && r.hw.log[1] == "pump1=1");
  // Đang tưới: lệnh bật lần nữa bị từ chối.
  r.cmd(R"({"cmd_id":"c2","action":"START","valve":"valve1","duration_sec":60})");
  CHECK(r.ackReason() == "ZONE_RUNNING");
  r.cmd(R"({"cmd_id":"c3","action":"STOP","valve":"valve1"})");
  CHECK(r.ackResult() == "ACCEPTED");
  CHECK(!r.hw.out["pump1"] && r.hw.out["valve1"]);  // bơm tắt trước
  const Msg* end = r.out.last("event");
  CHECK((end->doc["type"] | "") == std::string("RUN_END") && (end->doc["reason"] | "") == std::string("STOPPED"));
  r.advance(2000);
  CHECK(!r.hw.out["valve1"]);
  // Trạng thái gửi lên phản ánh đầu ra thật.
  const Msg* st = r.out.last("status");
  CHECK(st->retained && (st->doc["mode"] | "") == std::string("AUTO"));
  CHECK(st->doc["outputs"]["valve1"] == false && st->doc["outputs"]["pump1"] == false);
}

void test_duration_and_auto_off() {
  std::puts("runs stop by themselves after duration, without network");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.cmd(R"({"cmd_id":"c1","action":"START","valve":"valve2","duration_sec":3601})");
  CHECK(r.ackReason() == "DURATION");  // giới hạn cứng 1 giờ
  r.cmd(R"({"cmd_id":"c1","action":"START","valve":"valve9","duration_sec":60})");
  CHECK(r.ackReason() == "UNKNOWN_VALVE");
  r.cmd(R"({"cmd_id":"c2","action":"START","valve":"valve2","duration_sec":60})");
  r.advance(2000);
  r.advance(58000);
  CHECK(!r.ctl.isOpen("valve2") && !r.hw.out["pump1"]);
  CHECK((r.out.last("event")->doc["reason"] | "") == std::string("DONE"));
  CHECK(r.out.last("event")->doc["duration_sec"] == 60);
}

void test_interlock_and_panel() {
  std::puts("interlock, panel switch and emergency stop");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.setPanel(Panel::Manual, false, r.c);
  r.cmd(R"({"cmd_id":"c1","action":"START","valve":"valve1","duration_sec":60})");
  CHECK(r.ackReason() == "PANEL_NOT_AUTO");
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.cmd(R"({"cmd_id":"c2","action":"START","valve":"valve1","duration_sec":60})");
  r.cmd(R"({"cmd_id":"c3","action":"START","valve":"valve2","duration_sec":60})");
  CHECK(r.ackReason() == "INTERLOCK");  // một bơm, một vùng mở cùng lúc
  r.advance(2000);
  // Chuyển công tắc sang Tay: nhả mọi đầu ra.
  r.ctl.setPanel(Panel::Manual, false, r.c);
  CHECK(!r.ctl.isOpen("valve1"));
  CHECK((r.out.last("event")->doc["reason"] | "") == std::string("PANEL"));
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.advance(3000);
  r.cmd(R"({"cmd_id":"c4","action":"START","valve":"valve1","duration_sec":60})");
  r.advance(2000);
  r.ctl.setPanel(Panel::Auto, true, r.c);
  CHECK(!r.hw.out["pump1"] && !r.hw.out["valve1"]);  // dừng khẩn cấp: tắt ngay
  CHECK((r.out.last("event")->doc["reason"] | "") == std::string("ESTOP"));
  r.cmd(R"({"cmd_id":"c5","action":"START","valve":"valve1","duration_sec":60})");
  CHECK(r.ackReason() == "ESTOP");
}

void test_config_limits_and_persistence() {
  std::puts("config: zone limits, daily counters survive reboot");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.onConfig(kConfig, r.c);
  CHECK(r.ctl.configVersion() == 7);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.advance(0);  // trạng thái được gửi trong tick()
  CHECK(r.out.last("status")->doc["config_version"] == 7);
  r.cmd(R"({"cmd_id":"c1","action":"START","valve":"valve1","duration_sec":901})");
  CHECK(r.ackReason() == "DURATION");  // giới hạn của vùng 15 phút
  r.cmd(R"({"cmd_id":"c2","action":"START","valve":"valve1","duration_sec":900})");
  r.advance(2000);
  r.advance(898000);
  CHECK(!r.ctl.isOpen("valve1"));
  r.advance(2000);
  // Đã dùng 900/1200 giây trong ngày: không bật thêm 600 giây.
  r.cmd(R"({"cmd_id":"c3","action":"START","valve":"valve1","duration_sec":600})");
  CHECK(r.ackReason() == "DAILY_LIMIT");

  // Mất điện: cấu hình và bộ đếm còn nguyên.
  FakeHw hw2;
  FakeOut out2;
  Controller ctl2(opts(), hw2, out2, r.store);
  Clock c2 = r.c;
  c2.nowMs = 500;
  ctl2.begin(c2);
  ctl2.setPanel(Panel::Auto, false, c2);
  CHECK(ctl2.configVersion() == 7);
  ctl2.onCommand(R"({"cmd_id":"c4","action":"START","valve":"valve1","duration_sec":600})", c2);
  CHECK((out2.last("ack")->doc["reason"] | "") == std::string("DAILY_LIMIT"));
  // Sang ngày mới thì đếm lại.
  c2.localDay = 20261217;
  ctl2.onCommand(R"({"cmd_id":"c5","action":"START","valve":"valve1","duration_sec":600})", c2);
  CHECK((out2.last("ack")->doc["result"] | "") == std::string("ACCEPTED"));
}

void test_auto_rule() {
  std::puts("auto rule: start below threshold in window, stop when wet enough");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.onConfig(kConfig, r.c);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  // Khoảng nghỉ sau khi khởi động (chưa biết lần tưới trước) = min_gap 1 giờ.
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.advance(1000);
  CHECK(!r.ctl.isOpen("valve1"));
  r.c.nowMs += 3600 * 1000;
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.ctl.setPanel(Panel::Manual, false, r.c);
  r.advance(1000);
  CHECK(!r.ctl.isOpen("valve1"));  // công tắc không ở Tự động
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.c.localMinute = 10 * 60;
  r.advance(1000);
  CHECK(!r.ctl.isOpen("valve1"));  // ngoài khung giờ 05:00–09:00
  r.c.localMinute = 6 * 60;
  r.advance(1000);
  CHECK(r.ctl.isOpen("valve1"));
  const Msg* ev = r.out.last("event");
  CHECK(ev->doc["auto"] == true && ev->doc["duration_sec"] == 600 && ev->doc["cmd_id"].isNull());
  r.advance(2000);
  CHECK(r.hw.out["pump1"]);
  r.ctl.onSoilRaw("soil1", rawFor(30.5), r.c);
  r.advance(1000);
  CHECK(!r.ctl.isOpen("valve1"));
  CHECK((r.out.last("event")->doc["reason"] | "") == std::string("MOISTURE_REACHED"));
  // Khô lại ngay nhưng chưa hết khoảng nghỉ: không bật.
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.advance(1000);
  CHECK(!r.ctl.isOpen("valve1"));
}

void test_auto_rule_faults() {
  std::puts("auto rule: stale readings, no rise, rule turned off");
  Rig r;
  r.ctl.begin(r.c);
  std::string base = kConfig;
  base.replace(base.find("\"no_rise_sec\":1200"), 18, "\"no_rise_sec\":300");
  r.ctl.onConfig(base, r.c);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.c.nowMs += 3600 * 1000;
  // Số đo cũ hơn 15 phút: không dùng để tưới.
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.c.nowMs += 901 * 1000;
  r.advance(0);
  CHECK(!r.ctl.isOpen("valve1"));
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.advance(0);
  CHECK(r.ctl.isOpen("valve1"));
  // 5 phút mà độ ẩm tăng chưa tới 1 điểm: dừng, báo RULE_FAULT, không tự tưới lại.
  for (int i = 0; i < 5; i++) {
    r.c.nowMs += 60 * 1000;
    r.ctl.onSoilRaw("soil1", rawFor(20.5), r.c);
    r.advance(0);
  }
  CHECK(!r.ctl.isOpen("valve1"));
  CHECK(r.out.count("event", "RULE_FAULT") == 1);
  CHECK(r.ctl.faulted("valve1"));
  r.c.nowMs += 2 * 3600 * 1000;
  r.ctl.onSoilRaw("soil1", rawFor(20), r.c);
  r.advance(0);
  CHECK(!r.ctl.isOpen("valve1"));
  // Người dùng bật lại → cloud gửi cấu hình mới → hết trạng thái lỗi.
  std::string cfg = base;
  cfg.replace(cfg.find("\"version\":7"), 11, "\"version\":8");
  r.ctl.onConfig(cfg, r.c);
  CHECK(!r.ctl.faulted("valve1"));
  r.advance(0);
  CHECK(r.ctl.isOpen("valve1"));
  // Luật bị tạm dừng (auto: null) khi đang tưới tự động: dừng ngay.
  std::string off = cfg;
  off.replace(off.find("\"version\":8"), 11, "\"version\":9");
  size_t a = off.find("\"auto\":{");
  size_t b = off.find("}]}},", a);
  off.replace(a, b + 4 - a, "\"auto\":null}");
  r.ctl.onConfig(off, r.c);
  CHECK(r.ctl.configVersion() == 9);
  CHECK(!r.ctl.isOpen("valve1"));
  CHECK((r.out.last("event")->doc["reason"] | "") == std::string("RULE_OFF"));
}

void test_bad_config_ignored() {
  std::puts("invalid config: ignored or zone without auto");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.onConfig("{not json", r.c);
  CHECK(r.ctl.configVersion() == 0);
  std::string bad = kConfig;
  bad.replace(bad.find("\"stop_above\":\"30\""), 17, "\"stop_above\":\"20\"");  // bắt đầu >= dừng
  r.ctl.onConfig(bad, r.c);
  r.ctl.setPanel(Panel::Auto, false, r.c);
  r.c.nowMs += 3600 * 1000;
  r.ctl.onSoilRaw("soil1", rawFor(10), r.c);
  r.advance(0);
  CHECK(!r.ctl.isOpen("valve1"));
}

void test_telemetry() {
  std::puts("telemetry json");
  Rig r;
  r.ctl.begin(r.c);
  r.ctl.onSoilRaw("soil1", 2301.4, r.c);
  JsonDocument d;
  deserializeJson(d, r.ctl.telemetryJson("m1", 1797400000, {{"air_t", 31.46}}));
  CHECK((d["msg_id"] | "") == std::string("m1"));
  CHECK(d["readings"].size() == 2);
  CHECK(d["readings"][0]["raw"] == 2301);
  CHECK(d["readings"][1]["value"] == 31.5);
}

int main() {
  test_power_on_safe();
  test_manual_command_sequence();
  test_duration_and_auto_off();
  test_interlock_and_panel();
  test_config_limits_and_persistence();
  test_auto_rule();
  test_auto_rule_faults();
  test_bad_config_ignored();
  test_telemetry();
  std::printf("%d checks, %d failures\n", checks, failures);
  return failures == 0 ? 0 : 1;
}
