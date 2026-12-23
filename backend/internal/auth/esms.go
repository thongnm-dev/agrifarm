package auth

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
)

const (
	esmsURL = "https://rest.esms.vn/MainService.svc/json/SendMultipleMessage_V4_post_json/"
	// DefaultOTPMessage viết không dấu để vừa một tin SMS. Nhà mạng chỉ cho gửi đúng mẫu đã đăng ký với brandname.
	DefaultOTPMessage = "{code} la ma dat lai mat khau AgriFarm, dung trong {minutes} phut. Khong dua ma nay cho nguoi khac."
)

// ESMSConfig là tài khoản eSMS.vn và tên người gửi (brandname) đã đăng ký.
type ESMSConfig struct {
	APIKey    string
	SecretKey string
	Brandname string
	// Message: mẫu tin đã đăng ký, có {code} và tùy chọn {minutes}. Trống = DefaultOTPMessage.
	Message string
	// Sandbox: eSMS chỉ kiểm tra yêu cầu, không gửi tin và không tính tiền.
	Sandbox bool
	// URL thay địa chỉ API (dùng trong test).
	URL string
}

// ESMSSender gửi mã OTP bằng tin chăm sóc khách hàng của eSMS.vn.
// Tài liệu: https://developers.esms.vn/en/esms-api/send-sms-api/send-otp-customer-care-message
type ESMSSender struct {
	cfg    ESMSConfig
	client *http.Client
}

func NewESMSSender(cfg ESMSConfig) *ESMSSender {
	if cfg.URL == "" {
		cfg.URL = esmsURL
	}
	if cfg.Message == "" {
		cfg.Message = DefaultOTPMessage
	}
	return &ESMSSender{cfg: cfg, client: &http.Client{Timeout: 20 * time.Second}}
}

func (s *ESMSSender) SendCode(ctx context.Context, phone, code string, ttl time.Duration) error {
	sandbox := "0"
	if s.cfg.Sandbox {
		sandbox = "1"
	}
	body, err := json.Marshal(map[string]string{
		"ApiKey":    s.cfg.APIKey,
		"SecretKey": s.cfg.SecretKey,
		"Brandname": s.cfg.Brandname,
		"SmsType":   "2", // tin chăm sóc khách hàng
		"IsUnicode": "0",
		"Sandbox":   sandbox,
		"RequestId": uuid.NewString(),
		"Phone":     "0" + strings.TrimPrefix(phone, "+84"),
		"Content":   strings.NewReplacer("{code}", code, "{minutes}", fmt.Sprint(int(ttl.Minutes()))).Replace(s.cfg.Message),
	})
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.cfg.URL, bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	res, err := s.client.Do(req)
	if err != nil {
		return fmt.Errorf("esms: %w", err)
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return fmt.Errorf("esms: http status %d", res.StatusCode)
	}
	var out struct {
		CodeResult   string
		ErrorMessage string
	}
	if err := json.NewDecoder(io.LimitReader(res.Body, 64<<10)).Decode(&out); err != nil {
		return fmt.Errorf("esms: decode response: %w", err)
	}
	// 100 = đã nhận; 101 sai khóa; 104 brandname chưa đăng ký; 146 nội dung không khớp mẫu đã đăng ký.
	if out.CodeResult != "100" {
		return fmt.Errorf("esms: code %s: %s", out.CodeResult, out.ErrorMessage)
	}
	return nil
}
