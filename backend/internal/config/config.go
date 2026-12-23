// Package config đọc cấu hình từ biến môi trường (ADR mục 5: secret không commit vào mã nguồn).
package config

import (
	"errors"
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	HTTPAddr        string
	DatabaseURL     string
	JWTSecret       []byte
	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration
	// MinAppVersion là phiên bản ứng dụng tối thiểu được phép đồng bộ (ADR-010, ADR-016).
	MinAppVersion string
	Env           string

	// IoT (ADR-007). MQTTURL rỗng = không chạy cầu nối MQTT.
	MQTTURL      string
	MQTTUsername string
	MQTTPassword string
	MQTTGroup    string
	// EMQXHookSecret bảo vệ endpoint xác thực/phân quyền HTTP mà EMQX gọi; rỗng = tắt endpoint.
	EMQXHookSecret string

	// Thời tiết (ADR-013). WeatherProvider: "open-meteo" (mặc định) hoặc "none" để tắt.
	// Gói miễn phí của Open-Meteo chỉ cho dùng phi thương mại; bản thương mại cần API key và URL gói trả phí.
	WeatherProvider string
	OpenMeteoURL    string
	OpenMeteoAPIKey string
	WeatherTTL      time.Duration

	// Trợ lý AI (Phase 5). Nhà cung cấp nào có khóa thì chủ trang trại chọn được; không có khóa nào = tắt AI
	// (phần kiểm tra dữ liệu vẫn chạy). AIProvider: anthropic | openai | gemini | gemini_free, chọn sẵn khi chưa chọn.
	AIProvider      string
	AnthropicAPIKey string
	OpenAIAPIKey    string
	GeminiAPIKey    string
	// GeminiFreeAPIKey: khóa Gemini API gói miễn phí (Google AI Studio). Chỉ thành nhà cung cấp mặc định
	// khi không có khóa trả phí nào; Google được dùng dữ liệu gói miễn phí để cải thiện sản phẩm.
	GeminiFreeAPIKey string
	// OTPSender: kênh gửi mã đặt lại mật khẩu. Trống = tắt; esms = SMS qua eSMS.vn;
	// log = ghi mã ra log máy chủ (chỉ khi phát triển).
	OTPSender     string
	OTPMessage    string // mẫu tin đã đăng ký, có {code}; trống = mẫu mặc định
	ESMSAPIKey    string
	ESMSSecretKey string
	ESMSBrandname string
	ESMSSandbox   bool
	// Đổi mô hình mặc định của từng nhà cung cấp.
	AIModelAnthropic  string
	AIModelOpenAI     string
	AIModelGemini     string
	AIModelGeminiFree string
	AIDailyLimit      int
}

func Load() (Config, error) {
	cfg := Config{
		HTTPAddr:          getenv("HTTP_ADDR", ":8080"),
		DatabaseURL:       os.Getenv("DATABASE_URL"),
		JWTSecret:         []byte(os.Getenv("JWT_SECRET")),
		AccessTokenTTL:    getDuration("ACCESS_TOKEN_TTL", 15*time.Minute),
		RefreshTokenTTL:   getDuration("REFRESH_TOKEN_TTL", 30*24*time.Hour),
		MinAppVersion:     getenv("MIN_APP_VERSION", "0.1.0"),
		Env:               getenv("APP_ENV", "development"),
		MQTTURL:           os.Getenv("MQTT_URL"),
		MQTTUsername:      getenv("MQTT_USERNAME", "agrifarm-backend"),
		MQTTPassword:      os.Getenv("MQTT_PASSWORD"),
		MQTTGroup:         getenv("MQTT_GROUP", "agrifarm"),
		EMQXHookSecret:    os.Getenv("EMQX_HOOK_SECRET"),
		WeatherProvider:   getenv("WEATHER_PROVIDER", "open-meteo"),
		OpenMeteoURL:      os.Getenv("OPEN_METEO_URL"),
		OpenMeteoAPIKey:   os.Getenv("OPEN_METEO_API_KEY"),
		WeatherTTL:        getDuration("WEATHER_TTL", 30*time.Minute),
		AIProvider:        getenv("AI_PROVIDER", "anthropic"),
		AnthropicAPIKey:   os.Getenv("ANTHROPIC_API_KEY"),
		OpenAIAPIKey:      os.Getenv("OPENAI_API_KEY"),
		GeminiAPIKey:      os.Getenv("GEMINI_API_KEY"),
		GeminiFreeAPIKey:  os.Getenv("GEMINI_FREE_API_KEY"),
		AIModelAnthropic:  os.Getenv("AI_MODEL_ANTHROPIC"),
		AIModelOpenAI:     os.Getenv("AI_MODEL_OPENAI"),
		AIModelGemini:     os.Getenv("AI_MODEL_GEMINI"),
		AIModelGeminiFree: getenv("AI_MODEL_GEMINI_FREE", "gemini-3.5-flash"),
		OTPSender:         os.Getenv("OTP_SENDER"),
		OTPMessage:        os.Getenv("OTP_MESSAGE"),
		ESMSAPIKey:        os.Getenv("ESMS_API_KEY"),
		ESMSSecretKey:     os.Getenv("ESMS_SECRET_KEY"),
		ESMSBrandname:     os.Getenv("ESMS_BRANDNAME"),
		ESMSSandbox:       os.Getenv("ESMS_SANDBOX") == "1",
		AIDailyLimit:      getInt("AI_DAILY_LIMIT", 20),
	}
	if cfg.DatabaseURL == "" {
		return cfg, errors.New("DATABASE_URL is required")
	}
	if len(cfg.JWTSecret) < 32 {
		return cfg, errors.New("JWT_SECRET must be at least 32 bytes")
	}
	switch cfg.OTPSender {
	case "":
	case "log":
		if cfg.Env == "production" {
			return cfg, errors.New("OTP_SENDER=log is not allowed in production")
		}
	case "esms":
		if cfg.ESMSAPIKey == "" || cfg.ESMSSecretKey == "" || cfg.ESMSBrandname == "" {
			return cfg, errors.New("OTP_SENDER=esms requires ESMS_API_KEY, ESMS_SECRET_KEY and ESMS_BRANDNAME")
		}
		if cfg.OTPMessage != "" && !strings.Contains(cfg.OTPMessage, "{code}") {
			return cfg, errors.New("OTP_MESSAGE must contain {code}")
		}
	default:
		return cfg, errors.New("OTP_SENDER must be empty, esms or log")
	}
	return cfg, nil
}

func getenv(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}

func getDuration(key string, def time.Duration) time.Duration {
	v := os.Getenv(key)
	if v == "" {
		return def
	}
	if d, err := time.ParseDuration(v); err == nil {
		return d
	}
	if n, err := strconv.Atoi(v); err == nil {
		return time.Duration(n) * time.Second
	}
	return def
}

func getInt(key string, def int) int {
	if n, err := strconv.Atoi(os.Getenv(key)); err == nil && n > 0 {
		return n
	}
	return def
}
