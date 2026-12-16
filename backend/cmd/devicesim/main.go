// Lệnh devicesim giả lập một bộ điều khiển ESP32: gửi số đo qua MQTT và nhận lệnh tưới,
// để thử app khi chưa có phần cứng. KHÔNG dùng thay firmware thật: không có watchdog, chống chạy khô hay phần cứng an toàn.
//
//	go run ./cmd/devicesim -broker tcp://localhost:1883 -serial AF-XXXXXXXX -secret <secret> -interval 10s -mode AUTO
//
// Thiết bị phải được tạo bằng `api provision-devices` và kích hoạt trong app trước khi số đo được lưu.
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"math"
	"math/rand/v2"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"

	mqtt "github.com/eclipse/paho.mqtt.golang"
	"github.com/google/uuid"
)

type sim struct {
	mu        sync.Mutex
	c         mqtt.Client
	base      string
	mode      string
	sampleSec int
	maxOpen   int
	maxRun    time.Duration
	flowLPM   float64
	pumpOn    bool
	valves    map[string]*run // van đang mở → lần tưới hiện tại
	soil      map[string]float64
	cfg       *deviceConfig            // cấu hình luật tưới nhận qua topic config
	zones     map[string]*zoneCounters // bộ đếm tại chỗ theo van
}

type run struct {
	cmdID    string
	started  time.Time
	timer    *time.Timer
	auto     bool
	startVWC float64
}

// Cấu hình từ topic config (docs/iot/MQTT.md mục 8). Số thập phân được gửi dạng chuỗi.
type deviceConfig struct {
	Version     int `json:"version"`
	TZOffsetMin int `json:"tz_offset_min"`
	Pumps       []struct {
		Ch      string `json:"ch"`
		MaxOpen int    `json:"max_open"`
	} `json:"pumps"`
	Zones []struct {
		Valve          string `json:"valve"`
		Pump           string `json:"pump"`
		MaxRunSec      int    `json:"max_run_sec"`
		DailyMaxSec    int    `json:"daily_max_sec"`
		DailyMaxStarts int    `json:"daily_max_starts"`
		Auto           *struct {
			StartBelow float64 `json:"start_below,string"`
			StopAbove  float64 `json:"stop_above,string"`
			RunSec     int     `json:"run_sec"`
			MinGapSec  int     `json:"min_gap_sec"`
			NoRiseSec  int     `json:"no_rise_sec"`
			Windows    []struct {
				From string `json:"from"`
				To   string `json:"to"`
			} `json:"windows"`
			Sensors []struct {
				Ch     string  `json:"ch"`
				RawDry float64 `json:"raw_dry,string"`
				VWCDry float64 `json:"vwc_dry,string"`
				RawWet float64 `json:"raw_wet,string"`
				VWCWet float64 `json:"vwc_wet,string"`
			} `json:"sensors"`
		} `json:"auto"`
	} `json:"zones"`
}

// zoneCounters: giới hạn theo ngày và khoảng nghỉ được đếm ngay trên thiết bị (không cần mạng).
type zoneCounters struct {
	day     string
	starts  int
	usedSec int
	lastEnd time.Time
	faulted bool // đã báo RULE_FAULT: không tự tưới nữa cho tới khi nhận cấu hình mới
}

var valveSoil = map[string]string{"valve1": "soil1", "valve2": "soil2"}

func main() {
	broker := flag.String("broker", "tcp://localhost:1883", "địa chỉ MQTT broker")
	serial := flag.String("serial", "", "serial thiết bị (AF-...)")
	secret := flag.String("secret", "", "secret MQTT của thiết bị")
	interval := flag.Duration("interval", 10*time.Second, "chu kỳ gửi số đo")
	mode := flag.String("mode", "AUTO", "vị trí công tắc tủ điện: AUTO | MANUAL | OFF")
	maxOpen := flag.Int("max-open", 1, "số van được mở cùng lúc (khóa liên động tại chỗ)")
	flag.Parse()
	if *serial == "" || *secret == "" {
		flag.Usage()
		os.Exit(2)
	}
	s := &sim{
		base: "af/v1/" + *serial + "/", mode: *mode, sampleSec: int(interval.Seconds()), maxOpen: *maxOpen,
		maxRun: time.Hour, flowLPM: 30, valves: map[string]*run{},
		soil: map[string]float64{"soil1": 2300, "soil2": 2100}, zones: map[string]*zoneCounters{},
	}
	offline, _ := json.Marshal(map[string]any{"online": false})
	opts := mqtt.NewClientOptions().AddBroker(*broker).SetClientID(*serial).
		SetUsername(*serial).SetPassword(*secret).SetCleanSession(true).SetAutoReconnect(true).SetOrderMatters(false).
		SetWill(s.base+"status", string(offline), 1, true).
		SetOnConnectHandler(func(c mqtt.Client) {
			c.Subscribe(s.base+"cmd", 1, s.onCommand)
			c.Subscribe(s.base+"config", 1, s.onConfig)
			s.publishStatus()
		})
	s.c = mqtt.NewClient(opts)
	if tok := s.c.Connect(); tok.Wait() && tok.Error() != nil {
		log.Fatalf("connect: %v", tok.Error())
	}
	log.Printf("connected as %s, mode %s, sending every %s", *serial, s.mode, *interval)

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)
	tick := time.NewTicker(*interval)
	defer tick.Stop()
	for {
		s.sendTelemetry()
		s.evaluateRules()
		select {
		case <-tick.C:
		case <-stop:
			s.mu.Lock()
			for v := range s.valves {
				s.closeValve(v, "POWER")
			}
			s.mu.Unlock()
			s.publish(s.base+"status", map[string]any{"online": false}, true)
			s.c.Disconnect(500)
			return
		}
	}
}

func (s *sim) sendTelemetry() {
	s.mu.Lock()
	now := time.Now()
	hour := float64(now.Hour()) + float64(now.Minute())/60
	// Cảm biến điện dung: đất khô ~3000, đất ướt ~1300 (ADC thô). Đất khô dần; van mở thì ướt dần.
	for v, ch := range valveSoil {
		delta := 3 + rand.NormFloat64()*4
		if _, open := s.valves[v]; open {
			delta = -60
		}
		s.soil[ch] = clamp(s.soil[ch]+delta, 1300, 3000)
	}
	soil1, soil2 := s.soil["soil1"], s.soil["soil2"]
	s.mu.Unlock()
	temp := 27 + 5*math.Sin((hour-9)/24*2*math.Pi) + rand.NormFloat64()*0.2
	hum := 80 - 15*math.Sin((hour-9)/24*2*math.Pi) + rand.NormFloat64()
	rain := 0.0
	if rand.Float64() < 0.05 {
		rain = math.Round(rand.Float64()*30) / 10
	}
	s.publish(s.base+"telemetry", map[string]any{
		"msg_id": uuid.NewString(), "ts": now.Unix(),
		"readings": []map[string]any{
			{"ch": "soil1", "raw": math.Round(soil1)},
			{"ch": "soil2", "raw": math.Round(soil2)},
			{"ch": "air_t", "value": round1(temp)},
			{"ch": "air_h", "value": round1(hum)},
			{"ch": "rain", "value": rain},
		},
	}, false)
}

// publishStatus: gọi khi đang giữ s.mu hoặc lúc khởi động.
func (s *sim) publishStatus() {
	outputs := map[string]bool{"pump1": s.pumpOn}
	for v := range valveSoil {
		_, open := s.valves[v]
		outputs[v] = open
	}
	s.publish(s.base+"status", map[string]any{
		"online": true, "fw": "sim-0.2.0", "sample_sec": s.sampleSec,
		"sensors": []map[string]string{
			{"ch": "soil1", "type": "SOIL_MOISTURE"}, {"ch": "soil2", "type": "SOIL_MOISTURE"},
			{"ch": "air_t", "type": "AIR_TEMP"}, {"ch": "air_h", "type": "AIR_HUMIDITY"}, {"ch": "rain", "type": "RAIN"},
		},
		"mode": s.mode, "estop": false,
		"actuators":      []map[string]string{{"ch": "pump1", "type": "PUMP"}, {"ch": "valve1", "type": "VALVE"}, {"ch": "valve2", "type": "VALVE"}},
		"outputs":        outputs,
		"config_version": s.configVersion(),
	}, true)
}

type command struct {
	CmdID       string `json:"cmd_id"`
	Action      string `json:"action"`
	Valve       string `json:"valve"`
	DurationSec int    `json:"duration_sec"`
	TTLSec      int    `json:"ttl_sec"`
}

func (s *sim) onCommand(_ mqtt.Client, m mqtt.Message) {
	var cmd command
	if json.Unmarshal(m.Payload(), &cmd) != nil {
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	ack := func(ok bool, reason string) {
		res := "REJECTED"
		if ok {
			res = "ACCEPTED"
		}
		s.publish(s.base+"ack", map[string]any{"cmd_id": cmd.CmdID, "result": res, "reason": reason}, false)
	}
	switch cmd.Action {
	case "START":
		_, known := valveSoil[cmd.Valve]
		dur := time.Duration(cmd.DurationSec) * time.Second
		switch {
		case s.mode != "AUTO":
			ack(false, "PANEL_NOT_AUTO")
		case !known:
			ack(false, "UNKNOWN_VALVE")
		case s.valves[cmd.Valve] != nil:
			ack(false, "ZONE_RUNNING")
		case len(s.valves) >= s.maxOpen:
			ack(false, "INTERLOCK")
		case dur <= 0 || dur > s.maxRun:
			ack(false, "DURATION")
		default:
			ack(true, "")
			s.openValve(cmd.Valve, &run{cmdID: cmd.CmdID}, dur)
		}
	case "STOP":
		if s.valves[cmd.Valve] != nil {
			s.closeValve(cmd.Valve, "STOPPED")
		}
		ack(true, "")
	case "STOP_ALL":
		for v := range s.valves {
			s.closeValve(v, "STOPPED")
		}
		ack(true, "")
	default:
		ack(false, "UNKNOWN_ACTION")
	}
}

// openValve: trình tự an toàn mở van trước, rồi mới chạy bơm (ADR-009 quy tắc 7). Gọi khi đang giữ s.mu.
func (s *sim) openValve(valve string, r *run, dur time.Duration) {
	r.started = time.Now()
	s.valves[valve] = r
	s.pumpOn = true
	s.counters(valve).starts++
	r.timer = time.AfterFunc(dur, func() {
		s.mu.Lock()
		defer s.mu.Unlock()
		if s.valves[valve] == r {
			s.closeValve(valve, "DONE")
		}
	})
	ev := map[string]any{"type": "RUN_START", "valve": valve}
	if r.cmdID != "" {
		ev["cmd_id"] = r.cmdID
	}
	if r.auto {
		ev["auto"] = true
		ev["duration_sec"] = int(dur.Seconds())
	}
	s.publish(s.base+"event", ev, false)
	s.publishStatus()
}

func (s *sim) counters(valve string) *zoneCounters {
	tz := 7 * 60
	if s.cfg != nil {
		tz = s.cfg.TZOffsetMin
	}
	day := time.Now().UTC().Add(time.Duration(tz) * time.Minute).Format("2006-01-02")
	c := s.zones[valve]
	if c == nil {
		c = &zoneCounters{}
		s.zones[valve] = c
	}
	if c.day != day {
		c.day, c.starts, c.usedSec = day, 0, 0
	}
	return c
}

func (s *sim) onConfig(_ mqtt.Client, m mqtt.Message) {
	var cfg deviceConfig
	if json.Unmarshal(m.Payload(), &cfg) != nil {
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	s.cfg = &cfg
	for _, c := range s.zones {
		c.faulted = false
	}
	// Van đang tưới tự động mà luật bị tắt hoặc tạm dừng: dừng ngay.
	for _, z := range cfg.Zones {
		if r := s.valves[z.Valve]; r != nil && r.auto && z.Auto == nil {
			s.closeValve(z.Valve, "RULE_OFF")
		}
	}
	log.Printf("config v%d applied", cfg.Version)
	s.publishStatus()
}

func inWindows(now time.Time, tzMin int, windows []struct {
	From string `json:"from"`
	To   string `json:"to"`
}) bool {
	if len(windows) == 0 {
		return true
	}
	local := now.UTC().Add(time.Duration(tzMin) * time.Minute)
	cur := local.Hour()*60 + local.Minute()
	for _, w := range windows {
		f, err1 := time.Parse("15:04", w.From)
		t, err2 := time.Parse("15:04", w.To)
		if err1 != nil || err2 != nil {
			continue
		}
		from, to := f.Hour()*60+f.Minute(), t.Hour()*60+t.Minute()
		if (from < to && cur >= from && cur < to) || (from > to && (cur >= from || cur < to)) {
			return true
		}
	}
	return false
}

// evaluateRules chạy luật tưới tại chỗ sau mỗi lần đo (bộ điều khiển thật làm việc này trong firmware).
func (s *sim) evaluateRules() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.cfg == nil {
		return
	}
	now := time.Now()
	maxOpen := map[string]int{}
	for _, p := range s.cfg.Pumps {
		maxOpen[p.Ch] = p.MaxOpen
	}
	for _, z := range s.cfg.Zones {
		a := z.Auto
		if a == nil || len(a.Sensors) == 0 {
			continue
		}
		var vals []float64
		for _, sc := range a.Sensors {
			raw, ok := s.soil[sc.Ch]
			if !ok || sc.RawWet == sc.RawDry {
				continue
			}
			vals = append(vals, sc.VWCDry+(raw-sc.RawDry)*(sc.VWCWet-sc.VWCDry)/(sc.RawWet-sc.RawDry))
		}
		if len(vals) == 0 {
			continue
		}
		vwc := medianF(vals)
		c := s.counters(z.Valve)
		if r := s.valves[z.Valve]; r != nil {
			if !r.auto {
				continue
			}
			switch {
			case vwc >= a.StopAbove:
				s.closeValve(z.Valve, "MOISTURE_REACHED")
			case now.Sub(r.started) >= time.Duration(a.NoRiseSec)*time.Second && vwc < r.startVWC+1:
				// ADR-009 quy tắc 3: tưới mà độ ẩm không tăng → dừng và báo.
				s.closeValve(z.Valve, "NO_RISE")
				c.faulted = true
				s.publish(s.base+"event", map[string]any{"type": "RULE_FAULT", "valve": z.Valve, "reason": "NO_RISE"}, false)
			}
			continue
		}
		dur := time.Duration(a.RunSec) * time.Second
		limit := maxOpen[z.Pump]
		if limit == 0 {
			limit = 1
		}
		switch {
		case c.faulted, s.mode != "AUTO", vwc >= a.StartBelow,
			!inWindows(now, s.cfg.TZOffsetMin, a.Windows),
			!c.lastEnd.IsZero() && now.Sub(c.lastEnd) < time.Duration(a.MinGapSec)*time.Second,
			c.starts >= z.DailyMaxStarts, c.usedSec+a.RunSec > z.DailyMaxSec,
			len(s.valves) >= limit, len(s.valves) >= s.maxOpen:
			continue
		}
		log.Printf("auto start %s: VWC %.1f%% < %.1f%%", z.Valve, vwc, a.StartBelow)
		s.openValve(z.Valve, &run{auto: true, startVWC: vwc}, dur)
	}
}

func medianF(v []float64) float64 {
	s := append([]float64(nil), v...)
	for i := 1; i < len(s); i++ {
		for j := i; j > 0 && s[j] < s[j-1]; j-- {
			s[j], s[j-1] = s[j-1], s[j]
		}
	}
	if len(s)%2 == 1 {
		return s[len(s)/2]
	}
	return (s[len(s)/2-1] + s[len(s)/2]) / 2
}

// closeValve: dừng bơm trước nếu không còn van nào mở, rồi đóng van. Gọi khi đang giữ s.mu.
func (s *sim) closeValve(valve, reason string) {
	r := s.valves[valve]
	if r == nil {
		return
	}
	r.timer.Stop()
	if len(s.valves) == 1 {
		s.pumpOn = false
	}
	delete(s.valves, valve)
	secs := int(time.Since(r.started).Seconds())
	c := s.counters(valve)
	c.usedSec += secs
	c.lastEnd = time.Now()
	ev := map[string]any{"type": "RUN_END", "valve": valve,
		"duration_sec": secs, "liters": math.Round(s.flowLPM*float64(secs)/60*10) / 10, "reason": reason}
	if r.cmdID != "" {
		ev["cmd_id"] = r.cmdID
	}
	s.publish(s.base+"event", ev, false)
	s.publishStatus()
}

func (s *sim) publish(topic string, v any, retained bool) {
	b, _ := json.Marshal(v)
	tok := s.c.Publish(topic, 1, retained, b)
	if tok.WaitTimeout(10*time.Second) && tok.Error() != nil {
		log.Printf("publish %s: %v", topic, tok.Error())
		return
	}
	fmt.Printf("→ %s %s\n", topic, b)
}

func (s *sim) configVersion() any {
	if s.cfg == nil {
		return nil
	}
	return s.cfg.Version
}

func clamp(v, lo, hi float64) float64 { return math.Max(lo, math.Min(hi, v)) }
func round1(v float64) float64        { return math.Round(v*10) / 10 }
