// Package server lắp ráp router HTTP của API /api/v1.
package server

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/account"
	"github.com/thongnm-dev/agrifarm/backend/internal/activity"
	"github.com/thongnm-dev/agrifarm/backend/internal/assistant"
	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"github.com/thongnm-dev/agrifarm/backend/internal/cropcycle"
	"github.com/thongnm-dev/agrifarm/backend/internal/export"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/finance"
	"github.com/thongnm-dev/agrifarm/backend/internal/harvest"
	"github.com/thongnm-dev/agrifarm/backend/internal/inventory"
	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
	"github.com/thongnm-dev/agrifarm/backend/internal/ledger"
	"github.com/thongnm-dev/agrifarm/backend/internal/orchard"
	"github.com/thongnm-dev/agrifarm/backend/internal/sales"
	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
	"github.com/thongnm-dev/agrifarm/backend/internal/task"
	"github.com/thongnm-dev/agrifarm/backend/internal/weather"
)

// Options là phần phụ thuộc tùy chọn: cầu nối MQTT để gửi lệnh tưới và context sống của tiến trình
// (dừng bộ lắng nghe sự kiện IoT khi tắt máy chủ hoặc khi test kết thúc).
type Options struct {
	Publisher iot.Publisher
	Context   context.Context
	// RuleLoopEvery: chu kỳ đối soát luật tưới (tạm dừng theo giai đoạn, gửi cấu hình). Mặc định 30 giây.
	RuleLoopEvery time.Duration
	// Weather thay nhà cung cấp thời tiết lấy từ cấu hình (dùng trong test).
	Weather weather.Provider
	// Now thay đồng hồ của dịch vụ thời tiết (dùng trong test).
	Now func() time.Time
	// AIProviders thay các nhà cung cấp AI lấy từ cấu hình (dùng trong test).
	AIProviders []assistant.Provider
	// CodeSender thay kênh gửi mã OTP lấy từ cấu hình (dùng trong test).
	CodeSender auth.CodeSender
}

func New(cfg config.Config, db *pgxpool.Pool, log *slog.Logger, opts ...Options) *gin.Engine {
	var o Options
	if len(opts) > 0 {
		o = opts[0]
	}
	if o.Context == nil {
		o.Context = context.Background()
	}
	if cfg.Env == "production" {
		gin.SetMode(gin.ReleaseMode)
	}
	r := gin.New()
	r.Use(gin.Recovery(), requestLogger(log))
	r.MaxMultipartMemory = 8 << 20

	r.GET("/healthz", func(c *gin.Context) {
		if err := db.Ping(c); err != nil {
			c.JSON(http.StatusServiceUnavailable, gin.H{"status": "db_unavailable"})
			return
		}
		c.JSON(http.StatusOK, gin.H{"status": "ok"})
	})

	issuer := auth.NewTokenIssuer(cfg.JWTSecret, cfg.AccessTokenTTL)
	authSvc := auth.NewService(db, issuer, cfg.RefreshTokenTTL)
	if sender := codeSender(cfg, o, log); sender != nil {
		authSvc.WithCodeSender(sender, cfg.JWTSecret, log)
	}
	authH := auth.NewHandler(authSvc, issuer)
	accountH := account.NewHandler(account.NewService(db, authSvc))
	farmH := farm.NewHandler(farm.NewService(db))
	orchardH := orchard.NewHandler(orchard.NewService(db))
	cycleH := cropcycle.NewHandler(cropcycle.NewService(db))
	inventoryH := inventory.NewHandler(inventory.NewService(db).WithClock(o.Now))
	activityH := activity.NewHandler(activity.NewService(db))
	finSvc := finance.NewService(db)
	financeH := finance.NewHandler(finSvc)
	exportH := export.NewHandler(export.NewService(db), finSvc)
	harvestH := harvest.NewHandler(harvest.NewService(db))
	salesH := sales.NewHandler(sales.NewService(db))
	iotSvc := iot.NewService(db)
	if o.Publisher != nil {
		iotSvc.SetPublisher(o.Publisher)
	}
	hub := iot.NewHub()
	go hub.Listen(o.Context, db, log)
	every := o.RuleLoopEvery
	if every <= 0 {
		every = 30 * time.Second
	}
	go iotSvc.RunRuleLoop(o.Context, log, every)
	iotH := iot.NewHandler(iotSvc, hub)
	iot.NewEMQXHooks(db, cfg.EMQXHookSecret, cfg.MQTTUsername, cfg.MQTTPassword, log).Register(r)
	wp := o.Weather
	if wp == nil {
		wp = weatherProvider(cfg)
	}
	weatherH := weather.NewHandler(weather.NewService(db, wp, weather.Options{TTL: cfg.WeatherTTL, Now: o.Now, Log: log}))
	taskH := task.NewHandler(task.NewService(db))
	ledgerH := ledger.NewHandler(ledger.NewService(db, o.Now))
	syncH := syncapi.NewHandler(db)
	providers := o.AIProviders
	if providers == nil {
		providers = aiProviders(cfg, log)
	}
	assistantH := assistant.NewHandler(assistant.NewService(db, finSvc, assistant.Options{Providers: providers,
		DefaultProvider: cfg.AIProvider, DailyLimit: cfg.AIDailyLimit, Now: o.Now, Log: log}))
	syncH.SetRouter(r)

	v1 := r.Group("/api/v1")
	// Phiên bản ứng dụng tối thiểu (ADR-010): app kiểm tra trước khi đồng bộ.
	v1.GET("/meta", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"min_app_version": cfg.MinAppVersion, "server_time": time.Now().UTC()})
	})
	authH.RegisterPublic(v1)

	authed := v1.Group("", authH.Middleware())
	authH.RegisterPrivate(authed)
	accountH.Register(authed)
	farmScoped := authed.Group("/farms/:farmId", farm.RequireMember(db))
	farmH.Register(authed, farmScoped)
	orchardH.Register(farmScoped)
	cycleH.Register(farmScoped)
	inventoryH.Register(farmScoped)
	activityH.Register(farmScoped)
	financeH.Register(farmScoped)
	exportH.Register(farmScoped)
	harvestH.Register(farmScoped)
	salesH.Register(farmScoped)
	iotH.Register(farmScoped)
	weatherH.Register(farmScoped)
	taskH.Register(farmScoped)
	ledgerH.Register(farmScoped)
	syncH.Register(farmScoped)
	assistantH.Register(farmScoped)
	return r
}

// codeSender chọn kênh gửi mã OTP; nil = chưa cấu hình, app báo chưa gửi được mã.
func codeSender(cfg config.Config, o Options, log *slog.Logger) auth.CodeSender {
	if o.CodeSender != nil {
		return o.CodeSender
	}
	switch cfg.OTPSender {
	case "esms":
		return auth.NewESMSSender(auth.ESMSConfig{APIKey: cfg.ESMSAPIKey, SecretKey: cfg.ESMSSecretKey,
			Brandname: cfg.ESMSBrandname, Message: cfg.OTPMessage, Sandbox: cfg.ESMSSandbox})
	case "log":
		return auth.LogSender{Log: log}
	}
	return nil
}

// aiProviders tạo các nhà cung cấp AI có khóa API trong cấu hình.
func aiProviders(cfg config.Config, log *slog.Logger) []assistant.Provider {
	var out []assistant.Provider
	if cfg.AnthropicAPIKey != "" {
		c := assistant.NewClaude(cfg.AnthropicAPIKey, cfg.AIModelAnthropic)
		out = append(out, assistant.NewProvider(assistant.ProviderAnthropic, c, c.Model()))
	}
	if cfg.OpenAIAPIKey != "" {
		c := assistant.NewOpenAI(cfg.OpenAIAPIKey, cfg.AIModelOpenAI)
		out = append(out, assistant.NewProvider(assistant.ProviderOpenAI, c, c.Model()))
	}
	if cfg.GeminiAPIKey != "" {
		c, err := assistant.NewGemini(cfg.GeminiAPIKey, cfg.AIModelGemini, "")
		if err != nil {
			log.Error("assistant: gemini client", "err", err)
		} else {
			out = append(out, assistant.NewProvider(assistant.ProviderGemini, c, c.Model()))
		}
	}
	// Gói miễn phí đứng cuối: chỉ là mặc định khi không có khóa trả phí nào.
	if cfg.GeminiFreeAPIKey != "" {
		c, err := assistant.NewGemini(cfg.GeminiFreeAPIKey, cfg.AIModelGeminiFree, "")
		if err != nil {
			log.Error("assistant: gemini free client", "err", err)
		} else {
			out = append(out, assistant.NewProvider(assistant.ProviderGeminiFree, c, c.Model()))
		}
	}
	return out
}

func weatherProvider(cfg config.Config) weather.Provider {
	switch cfg.WeatherProvider {
	case "", "none":
		return nil
	default: // "open-meteo"
		return weather.NewOpenMeteo(cfg.OpenMeteoURL, cfg.OpenMeteoAPIKey)
	}
}

func requestLogger(log *slog.Logger) gin.HandlerFunc {
	return func(c *gin.Context) {
		start := time.Now()
		c.Next()
		attrs := []any{"method", c.Request.Method, "path", c.FullPath(), "status", c.Writer.Status(),
			"duration_ms", time.Since(start).Milliseconds()}
		if len(c.Errors) > 0 {
			attrs = append(attrs, "error", c.Errors.String())
			log.Error("request", attrs...)
			return
		}
		log.Info("request", attrs...)
	}
}
