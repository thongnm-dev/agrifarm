// Lệnh devicesim giả lập một bộ điều khiển ESP32 gửi số đo qua MQTT, để thử màn giám sát khi chưa có phần cứng.
//
//	go run ./cmd/devicesim -broker tcp://localhost:1883 -serial AF-XXXXXXXX -secret <secret> -interval 10s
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
	"syscall"
	"time"

	mqtt "github.com/eclipse/paho.mqtt.golang"
	"github.com/google/uuid"
)

func main() {
	broker := flag.String("broker", "tcp://localhost:1883", "địa chỉ MQTT broker")
	serial := flag.String("serial", "", "serial thiết bị (AF-...)")
	secret := flag.String("secret", "", "secret MQTT của thiết bị")
	interval := flag.Duration("interval", 10*time.Second, "chu kỳ gửi số đo")
	flag.Parse()
	if *serial == "" || *secret == "" {
		flag.Usage()
		os.Exit(2)
	}
	base := "af/v1/" + *serial + "/"
	offline, _ := json.Marshal(map[string]any{"online": false})
	opts := mqtt.NewClientOptions().AddBroker(*broker).SetClientID(*serial).
		SetUsername(*serial).SetPassword(*secret).SetCleanSession(true).SetAutoReconnect(true).
		SetWill(base+"status", string(offline), 1, true)
	c := mqtt.NewClient(opts)
	if tok := c.Connect(); tok.Wait() && tok.Error() != nil {
		log.Fatalf("connect: %v", tok.Error())
	}
	status := map[string]any{
		"online": true, "fw": "sim-0.1.0", "sample_sec": int(interval.Seconds()),
		"sensors": []map[string]string{
			{"ch": "soil1", "type": "SOIL_MOISTURE"},
			{"ch": "soil2", "type": "SOIL_MOISTURE"},
			{"ch": "air_t", "type": "AIR_TEMP"},
			{"ch": "air_h", "type": "AIR_HUMIDITY"},
			{"ch": "rain", "type": "RAIN"},
		},
	}
	publish(c, base+"status", status, true)
	log.Printf("connected as %s, sending every %s", *serial, *interval)

	// Cảm biến điện dung: đất khô ~3000, đất ướt ~1300 (giá trị ADC thô). Đất khô dần theo thời gian.
	soil1, soil2 := 2300.0, 2100.0
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)
	tick := time.NewTicker(*interval)
	defer tick.Stop()
	for {
		now := time.Now()
		hour := float64(now.Hour()) + float64(now.Minute())/60
		soil1 = clamp(soil1+3+rand.NormFloat64()*4, 1300, 3000)
		soil2 = clamp(soil2+2+rand.NormFloat64()*4, 1300, 3000)
		temp := 27 + 5*math.Sin((hour-9)/24*2*math.Pi) + rand.NormFloat64()*0.2
		hum := 80 - 15*math.Sin((hour-9)/24*2*math.Pi) + rand.NormFloat64()
		rain := 0.0
		if rand.Float64() < 0.05 {
			rain = math.Round(rand.Float64()*30) / 10
		}
		publish(c, base+"telemetry", map[string]any{
			"msg_id": uuid.NewString(), "ts": now.Unix(),
			"readings": []map[string]any{
				{"ch": "soil1", "raw": math.Round(soil1)},
				{"ch": "soil2", "raw": math.Round(soil2)},
				{"ch": "air_t", "value": round1(temp)},
				{"ch": "air_h", "value": round1(hum)},
				{"ch": "rain", "value": rain},
			},
		}, false)
		select {
		case <-tick.C:
		case <-stop:
			publish(c, base+"status", map[string]any{"online": false}, true)
			c.Disconnect(500)
			return
		}
	}
}

func publish(c mqtt.Client, topic string, v any, retained bool) {
	b, _ := json.Marshal(v)
	tok := c.Publish(topic, 1, retained, b)
	if tok.WaitTimeout(10*time.Second) && tok.Error() != nil {
		log.Printf("publish %s: %v", topic, tok.Error())
		return
	}
	fmt.Printf("→ %s %s\n", topic, b)
}

func clamp(v, lo, hi float64) float64 { return math.Max(lo, math.Min(hi, v)) }
func round1(v float64) float64        { return math.Round(v*10) / 10 }
