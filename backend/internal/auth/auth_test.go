package auth

import (
	"testing"
	"time"

	"github.com/google/uuid"
)

func TestPasswordHashRoundTrip(t *testing.T) {
	h, err := HashPassword("mat-khau-123")
	if err != nil {
		t.Fatal(err)
	}
	if ok, err := VerifyPassword("mat-khau-123", h); err != nil || !ok {
		t.Fatalf("expected match, got ok=%v err=%v", ok, err)
	}
	if ok, _ := VerifyPassword("sai-mat-khau", h); ok {
		t.Fatal("wrong password must not match")
	}
	h2, _ := HashPassword("mat-khau-123")
	if h == h2 {
		t.Fatal("hashes must use random salt")
	}
}

func TestNormalizePhone(t *testing.T) {
	cases := map[string]string{
		"0912345678":      "+84912345678",
		"091 234 5678":    "+84912345678",
		"+84 912.345.678": "+84912345678",
		"84912345678":     "+84912345678",
		"0389-999-888":    "+84389999888",
	}
	for in, want := range cases {
		got, err := NormalizePhone(in)
		if err != nil || got != want {
			t.Errorf("NormalizePhone(%q) = %q, %v; want %q", in, got, err, want)
		}
	}
	for _, bad := range []string{"", "12345", "0212345678", "09123456789", "09x2345678", "++84912345678"} {
		if _, err := NormalizePhone(bad); err == nil {
			t.Errorf("NormalizePhone(%q) should fail", bad)
		}
	}
}

func TestTokenIssuer(t *testing.T) {
	iss := NewTokenIssuer([]byte("0123456789abcdef0123456789abcdef"), time.Minute)
	id := uuid.New()
	tok, _, err := iss.Issue(id)
	if err != nil {
		t.Fatal(err)
	}
	got, err := iss.Parse(tok)
	if err != nil || got != id {
		t.Fatalf("Parse = %v, %v", got, err)
	}
	other := NewTokenIssuer([]byte("ffffffffffffffffffffffffffffffff"), time.Minute)
	if _, err := other.Parse(tok); err == nil {
		t.Fatal("token signed with another secret must be rejected")
	}
	iss.now = func() time.Time { return time.Now().Add(2 * time.Minute) }
	if _, err := iss.Parse(tok); err == nil {
		t.Fatal("expired token must be rejected")
	}
}
