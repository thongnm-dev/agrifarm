package config

import "testing"

func TestOTPSender(t *testing.T) {
	t.Setenv("DATABASE_URL", "postgres://x")
	t.Setenv("JWT_SECRET", "0123456789abcdef0123456789abcdef")
	load := func(sender, env, key, msg string) error {
		t.Setenv("OTP_SENDER", sender)
		t.Setenv("APP_ENV", env)
		t.Setenv("ESMS_API_KEY", key)
		t.Setenv("ESMS_SECRET_KEY", key)
		t.Setenv("ESMS_BRANDNAME", key)
		t.Setenv("OTP_MESSAGE", msg)
		_, err := Load()
		return err
	}
	for _, c := range []struct {
		sender, env, key, msg string
		ok                    bool
	}{
		{"", "production", "", "", true},
		{"log", "development", "", "", true},
		{"log", "production", "", "", false},
		{"esms", "production", "k", "", true},
		{"esms", "production", "", "", false},
		{"esms", "production", "k", "thieu cho dien ma", false},
		{"khac", "development", "", "", false},
	} {
		if err := load(c.sender, c.env, c.key, c.msg); (err == nil) != c.ok {
			t.Errorf("%+v: err = %v", c, err)
		}
	}
}
