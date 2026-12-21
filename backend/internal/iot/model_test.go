package iot

import (
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

func d(s string) decimal.Decimal { return decimal.RequireFromString(s) }
func dp(s string) *decimal.Decimal {
	v := d(s)
	return &v
}

func TestCalibrationApply(t *testing.T) {
	c := Calibration{RawDry: d("3000"), VWCDry: d("5"), RawWet: d("1300"), VWCWet: d("45")}
	cases := map[string]string{"3000": "5", "1300": "45", "2300": "21.5", "3500": "0", "500": "63.8", "100": "73.2"}
	for raw, want := range cases {
		if got := c.Apply(d(raw)).String(); got != want {
			t.Errorf("Apply(%s) = %s, want %s", raw, got, want)
		}
	}
	steep := Calibration{RawDry: d("3000"), VWCDry: d("0"), RawWet: d("2000"), VWCWet: d("100")}
	if got := steep.Apply(d("1000")).String(); got != "100" {
		t.Errorf("clamp to 100: %s", got)
	}
}

func TestLevel(t *testing.T) {
	if Level(nil, dp("20"), dp("60")) != LevelUnknown || Level(dp("30"), nil, nil) != LevelUnknown {
		t.Fatal("unknown")
	}
	if Level(dp("19.9"), dp("20"), dp("60")) != LevelLow || Level(dp("20"), dp("20"), dp("60")) != LevelNormal ||
		Level(dp("60.1"), dp("20"), dp("60")) != LevelHigh || Level(dp("70"), dp("20"), nil) != LevelNormal {
		t.Fatal("levels")
	}
}

func TestMeasuredAt(t *testing.T) {
	now := time.Date(2026, 12, 16, 10, 0, 0, 0, time.UTC)
	ok := now.Add(-time.Hour)
	if measuredAt(&ok, now) != ok {
		t.Fatal("sane device time should be used")
	}
	future := now.Add(time.Hour)
	epoch := time.Unix(1000, 0)
	if measuredAt(&future, now) != now || measuredAt(&epoch, now) != now || measuredAt(nil, now) != now {
		t.Fatal("bad device clock should fall back to received time")
	}
}

func TestStaleAfterAndOnline(t *testing.T) {
	if staleAfter(nil, 300) != 15*time.Minute || staleAfter(nil, 60) != 15*time.Minute || staleAfter(nil, 900) != 45*time.Minute {
		t.Fatal("default stale window")
	}
	sec := 600
	if staleAfter(&sec, 300) != 10*time.Minute {
		t.Fatal("sensor override")
	}
	now := time.Now()
	recent, old := now.Add(-time.Minute), now.Add(-time.Hour)
	if !deviceOnline(true, &recent, 300, now) || deviceOnline(true, &old, 300, now) || deviceOnline(false, &recent, 300, now) {
		t.Fatal("online")
	}
}

func TestMedian(t *testing.T) {
	if median(nil) != nil {
		t.Fatal("empty")
	}
	if median([]decimal.Decimal{d("30"), d("10"), d("20")}).String() != "20" ||
		median([]decimal.Decimal{d("21.5"), d("26.2")}).String() != "23.9" {
		t.Fatal("median")
	}
}

func TestTopicACL(t *testing.T) {
	if s, k, ok := splitTopic("af/v1/AF-1/telemetry"); !ok || s != "AF-1" || k != "telemetry" {
		t.Fatal("split")
	}
	for _, bad := range []string{"af/v1/AF-1", "af/v1//status", "x/v1/AF-1/status", "af/v1/AF-1/status/extra"} {
		if _, _, ok := splitTopic(bad); ok {
			t.Fatalf("%s should not parse", bad)
		}
	}
	if deviceACL("AF-1", "af/v1/AF-1/status", "publish") != "allow" ||
		deviceACL("AF-1", "af/v1/AF-1/config", "subscribe") != "allow" ||
		deviceACL("AF-1", "af/v1/AF-2/status", "publish") != "deny" ||
		deviceACL("AF-1", "af/v1/AF-1/telemetry", "subscribe") != "deny" ||
		deviceACL("AF-1", "af/v1/AF-1/#", "subscribe") != "deny" {
		t.Fatal("acl")
	}
	if normalizeCode(" abcd-2345 ") != "ABCD2345" || FormatClaimCode("ABCD2345") != "ABCD-2345" {
		t.Fatal("claim code format")
	}
}

func TestSummarizeProbeCounts(t *testing.T) {
	o := uuid.New()
	now := time.Now()
	s := func(v, level string) Sensor {
		return Sensor{OrchardID: &o, Type: SoilMoisture, LastValue: dp(v), Level: level, LastReadingAt: &now}
	}
	out := summarize([]Sensor{s("42.5", LevelNormal), s("27.1", LevelLow)}, nil, nil)
	if len(out) != 1 {
		t.Fatalf("got %d orchards", len(out))
	}
	got := out[0]
	if got.Level != LevelLow || got.ProbeCount != 2 || got.LevelCount != 1 {
		t.Fatalf("level=%s probes=%d at level=%d, want LOW 2 1", got.Level, got.ProbeCount, got.LevelCount)
	}
}
