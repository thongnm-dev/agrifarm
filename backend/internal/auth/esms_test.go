package auth

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestESMSSender(t *testing.T) {
	var got map[string]string
	result := `{"CodeResult":"100","CountRegenerate":0,"SMSID":"x"}`
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		got = map[string]string{}
		if err := json.NewDecoder(r.Body).Decode(&got); err != nil {
			t.Error(err)
		}
		_, _ = w.Write([]byte(result))
	}))
	defer srv.Close()
	s := NewESMSSender(ESMSConfig{APIKey: "k", SecretKey: "bi-mat", Brandname: "AgriFarm", URL: srv.URL})
	if err := s.SendCode(context.Background(), "+84912345678", "012345", 5*time.Minute); err != nil {
		t.Fatal(err)
	}
	for k, want := range map[string]string{"ApiKey": "k", "SecretKey": "bi-mat", "Brandname": "AgriFarm", "SmsType": "2", "Sandbox": "0",
		"Phone": "0912345678", "Content": "012345 la ma dat lai mat khau AgriFarm, dung trong 5 phut. Khong dua ma nay cho nguoi khac."} {
		if got[k] != want {
			t.Errorf("%s = %q, want %q", k, got[k], want)
		}
	}
	// Tin không dấu dài quá 160 ký tự bị tính thành hai tin.
	if n := len(got["Content"]); n > 160 {
		t.Errorf("message has %d characters", n)
	}

	result = `{"CodeResult":"104","ErrorMessage":"Brandname khong ton tai"}`
	err := s.SendCode(context.Background(), "+84912345678", "012345", 5*time.Minute)
	if err == nil || !strings.Contains(err.Error(), "104") {
		t.Fatalf("err = %v, want code 104", err)
	}
	if strings.Contains(err.Error(), "bi-mat") || strings.Contains(err.Error(), "012345") {
		t.Fatalf("error leaks a secret: %v", err)
	}
}
