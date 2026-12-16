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
}

type run struct {
	cmdID   string
	started time.Time
	timer   *time.Timer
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
		soil: map[string]float64{"soil1": 2300, "soil2": 2100},
	}
	offline, _ := json.Marshal(map[string]any{"online": false})
	opts := mqtt.NewClientOptions().AddBroker(*broker).SetClientID(*serial).
		SetUsername(*serial).SetPassword(*secret).SetCleanSession(true).SetAutoReconnect(true).SetOrderMatters(false).
		SetWill(s.base+"status", string(offline), 1, true).
		SetOnConnectHandler(func(c mqtt.Client) {
			c.Subscribe(s.base+"cmd", 1, s.onCommand)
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
		"actuators": []map[string]string{{"ch": "pump1", "type": "PUMP"}, {"ch": "valve1", "type": "VALVE"}, {"ch": "valve2", "type": "VALVE"}},
		"outputs":   outputs,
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
			// Trình tự an toàn: mở van trước, rồi mới chạy bơm (ADR-009 quy tắc 7).
			r := &run{cmdID: cmd.CmdID, started: time.Now()}
			s.valves[cmd.Valve] = r
			s.pumpOn = true
			valve := cmd.Valve
			r.timer = time.AfterFunc(dur, func() {
				s.mu.Lock()
				defer s.mu.Unlock()
				if s.valves[valve] == r {
					s.closeValve(valve, "DONE")
				}
			})
			ack(true, "")
			s.publish(s.base+"event", map[string]any{"type": "RUN_START", "valve": cmd.Valve, "cmd_id": cmd.CmdID}, false)
			s.publishStatus()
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
	s.publish(s.base+"event", map[string]any{"type": "RUN_END", "valve": valve, "cmd_id": r.cmdID,
		"duration_sec": secs, "liters": math.Round(s.flowLPM*float64(secs)/60*10) / 10, "reason": reason}, false)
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

func clamp(v, lo, hi float64) float64 { return math.Max(lo, math.Min(hi, v)) }
func round1(v float64) float64        { return math.Round(v*10) / 10 }
