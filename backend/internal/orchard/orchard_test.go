package orchard

import "testing"

func TestDisplayStatus(t *testing.T) {
	cases := []struct {
		s    Status
		open bool
		want DisplayStatus
	}{
		{StatusActive, true, DisplayActive},
		{StatusActive, false, DisplayPreparing},
		{StatusPaused, true, DisplayPaused},
		{StatusArchived, false, DisplayArchived},
	}
	for _, c := range cases {
		if got := displayStatus(c.s, c.open); got != c.want {
			t.Errorf("displayStatus(%s,%v) = %s, want %s", c.s, c.open, got, c.want)
		}
	}
}

func TestValidDecimal(t *testing.T) {
	s := func(v string) *string { return &v }
	if !validDecimal(nil, false) || !validDecimal(s(""), false) || !validDecimal(s("2.5"), false) {
		t.Fatal("expected valid")
	}
	if validDecimal(s("-1"), false) || validDecimal(s("1.2.3"), false) || validDecimal(s("abc"), false) || validDecimal(s("-"), true) {
		t.Fatal("expected invalid")
	}
	if !validDecimal(s("-10.123456"), true) {
		t.Fatal("negative coordinate should be valid")
	}
}
