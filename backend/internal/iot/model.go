// Package iot nhận dữ liệu cảm biến từ thiết bị qua MQTT (ADR-007), lưu số đo (ADR-015)
// và phục vụ màn giám sát (WF-13).
package iot

import (
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

// Loại cảm biến và đơn vị hiển thị.
const (
	SoilMoisture = "SOIL_MOISTURE" // VWC % đã hiệu chuẩn (ADR-009 quy tắc 10)
	SoilTemp     = "SOIL_TEMP"     // °C
	AirTemp      = "AIR_TEMP"      // °C
	AirHumidity  = "AIR_HUMIDITY"  // %
	Rain         = "RAIN"          // mm trong một chu kỳ đo
)

var sensorUnits = map[string]string{
	SoilMoisture: "%", SoilTemp: "°C", AirTemp: "°C", AirHumidity: "%", Rain: "mm",
}

func validType(t string) bool { _, ok := sensorUnits[t]; return ok }

// Mức so với ngưỡng của cảm biến.
const (
	LevelLow     = "LOW"
	LevelNormal  = "NORMAL"
	LevelHigh    = "HIGH"
	LevelUnknown = "UNKNOWN"
)

// Mặc định khi thiết bị chưa báo chu kỳ đo (giả định: 5 phút một lần).
const defaultSampleSec = 300

// alertHysteresis: cảnh báo ngưỡng chỉ đóng khi giá trị đã quay lại quá ngưỡng một khoảng này,
// tránh bật/tắt liên tục khi số đo dao động quanh ngưỡng.
var alertHysteresis = decimal.NewFromInt(2)

type Device struct {
	ID          uuid.UUID  `json:"id"`
	Serial      string     `json:"serial"`
	Kind        string     `json:"kind"`
	Name        string     `json:"name"`
	OrchardID   *uuid.UUID `json:"orchard_id"`
	OrchardName *string    `json:"orchard_name"`
	BlockID     *uuid.UUID `json:"block_id"`
	BlockName   *string    `json:"block_name"`
	Firmware    *string    `json:"firmware"`
	SampleSec   int        `json:"sample_sec"`
	Online      bool       `json:"online"`
	LastSeenAt  *time.Time `json:"last_seen_at"`
	ClaimedAt   *time.Time `json:"claimed_at"`
	SensorCount int        `json:"sensor_count"`

	// Bộ điều khiển tưới: trạng thái tủ điện và các đầu ra bơm/van thiết bị đã báo (nil/rỗng nếu không phải bộ điều khiển).
	PanelMode *string        `json:"panel_mode"`
	EStop     *bool          `json:"estop"`
	StateAt   *time.Time     `json:"state_at"`
	Outputs   []DeviceOutput `json:"outputs"`
}

// DeviceOutput là một đầu ra bơm/van; On nil khi chưa có trạng thái.
type DeviceOutput struct {
	Channel string `json:"ch"`
	Type    string `json:"type"`
	On      *bool  `json:"on"`
}

type Sensor struct {
	ID                 uuid.UUID        `json:"id"`
	DeviceID           uuid.UUID        `json:"device_id"`
	DeviceName         string           `json:"device_name"`
	Channel            string           `json:"channel"`
	Type               string           `json:"type"`
	Unit               string           `json:"unit"`
	Name               string           `json:"name"`
	OrchardID          *uuid.UUID       `json:"orchard_id"`
	OrchardName        *string          `json:"orchard_name"`
	BlockID            *uuid.UUID       `json:"block_id"`
	BlockName          *string          `json:"block_name"`
	OwnLocation        bool             `json:"own_location"`
	Calibration        *Calibration     `json:"calibration"`
	CalibrationVersion int              `json:"calibration_version"`
	ThresholdLow       *decimal.Decimal `json:"threshold_low"`
	ThresholdHigh      *decimal.Decimal `json:"threshold_high"`
	StaleAfterSec      int              `json:"stale_after_sec"`
	LastRaw            *decimal.Decimal `json:"last_raw"`
	LastValue          *decimal.Decimal `json:"last_value"`
	LastReadingAt      *time.Time       `json:"last_reading_at"`
	// Stale: số đo cũ hơn ngưỡng hoặc thiết bị mất kết nối → không dùng để tưới (WF-13).
	Stale bool   `json:"stale"`
	Level string `json:"level"`
}

// Calibration là hiệu chuẩn 2 điểm: giá trị thô đo ở đất khô/ướt và VWC % tương ứng.
type Calibration struct {
	RawDry decimal.Decimal `json:"raw_dry"`
	VWCDry decimal.Decimal `json:"vwc_dry"`
	RawWet decimal.Decimal `json:"raw_wet"`
	VWCWet decimal.Decimal `json:"vwc_wet"`
}

// Apply đổi giá trị thô sang VWC % theo nội suy tuyến tính, kẹp trong [0, 100].
func (c Calibration) Apply(raw decimal.Decimal) decimal.Decimal {
	span := c.RawWet.Sub(c.RawDry)
	if span.IsZero() {
		return c.VWCDry
	}
	v := c.VWCDry.Add(raw.Sub(c.RawDry).Mul(c.VWCWet.Sub(c.VWCDry)).Div(span))
	if v.IsNegative() {
		v = decimal.Zero
	}
	if hundred := decimal.NewFromInt(100); v.GreaterThan(hundred) {
		v = hundred
	}
	return v.Round(1)
}

// Level so giá trị với ngưỡng; UNKNOWN khi chưa có giá trị hoặc chưa đặt ngưỡng.
func Level(v, low, high *decimal.Decimal) string {
	if v == nil || (low == nil && high == nil) {
		return LevelUnknown
	}
	if low != nil && v.LessThan(*low) {
		return LevelLow
	}
	if high != nil && v.GreaterThan(*high) {
		return LevelHigh
	}
	return LevelNormal
}

// measuredAt chọn giờ đo: giờ thiết bị nếu nằm trong khoảng hợp lý quanh giờ nhận
// (đồng hồ thiết bị có thể sai sau khi mất điện), ngược lại dùng giờ server nhận.
func measuredAt(deviceTS *time.Time, received time.Time) time.Time {
	if deviceTS == nil {
		return received
	}
	if deviceTS.Before(received.Add(-7*24*time.Hour)) || deviceTS.After(received.Add(5*time.Minute)) {
		return received
	}
	return *deviceTS
}

// staleAfter: mặc định 3 chu kỳ đo, tối thiểu 15 phút.
func staleAfter(sensorSec *int, sampleSec int) time.Duration {
	if sensorSec != nil && *sensorSec > 0 {
		return time.Duration(*sensorSec) * time.Second
	}
	if sampleSec <= 0 {
		sampleSec = defaultSampleSec
	}
	d := time.Duration(3*sampleSec) * time.Second
	if d < 15*time.Minute {
		d = 15 * time.Minute
	}
	return d
}

// deviceOnline: thiết bị báo trực tuyến (Last Will chưa phát) và vẫn gửi dữ liệu gần đây.
func deviceOnline(online bool, lastSeen *time.Time, sampleSec int, now time.Time) bool {
	if !online || lastSeen == nil {
		return false
	}
	return now.Sub(*lastSeen) <= staleAfter(nil, sampleSec)
}

// median dùng cho vườn có nhiều đầu dò độ ẩm (ADR-009 quy tắc 3).
func median(vals []decimal.Decimal) *decimal.Decimal {
	if len(vals) == 0 {
		return nil
	}
	s := append([]decimal.Decimal(nil), vals...)
	for i := 1; i < len(s); i++ {
		for j := i; j > 0 && s[j].LessThan(s[j-1]); j-- {
			s[j], s[j-1] = s[j-1], s[j]
		}
	}
	n := len(s)
	var m decimal.Decimal
	if n%2 == 1 {
		m = s[n/2]
	} else {
		m = s[n/2-1].Add(s[n/2]).Div(decimal.NewFromInt(2))
	}
	m = m.Round(1)
	return &m
}
