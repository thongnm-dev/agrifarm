// Package server lắp ráp router HTTP của API /api/v1.
package server

import (
	"log/slog"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/activity"
	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"github.com/thongnm-dev/agrifarm/backend/internal/cropcycle"
	"github.com/thongnm-dev/agrifarm/backend/internal/export"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/finance"
	"github.com/thongnm-dev/agrifarm/backend/internal/harvest"
	"github.com/thongnm-dev/agrifarm/backend/internal/inventory"
	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
	"github.com/thongnm-dev/agrifarm/backend/internal/orchard"
	"github.com/thongnm-dev/agrifarm/backend/internal/sales"
	"github.com/thongnm-dev/agrifarm/backend/internal/syncapi"
)

func New(cfg config.Config, db *pgxpool.Pool, log *slog.Logger) *gin.Engine {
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
	authH := auth.NewHandler(auth.NewService(db, issuer, cfg.RefreshTokenTTL), issuer)
	farmH := farm.NewHandler(farm.NewService(db))
	orchardH := orchard.NewHandler(orchard.NewService(db))
	cycleH := cropcycle.NewHandler(cropcycle.NewService(db))
	inventoryH := inventory.NewHandler(inventory.NewService(db))
	activityH := activity.NewHandler(activity.NewService(db))
	finSvc := finance.NewService(db)
	financeH := finance.NewHandler(finSvc)
	exportH := export.NewHandler(export.NewService(db), finSvc)
	harvestH := harvest.NewHandler(harvest.NewService(db))
	salesH := sales.NewHandler(sales.NewService(db))
	iotH := iot.NewHandler(iot.NewService(db))
	iot.NewEMQXHooks(db, cfg.EMQXHookSecret, cfg.MQTTUsername, cfg.MQTTPassword, log).Register(r)
	syncH := syncapi.NewHandler(db)
	syncH.SetRouter(r)

	v1 := r.Group("/api/v1")
	// Phiên bản ứng dụng tối thiểu (ADR-010): app kiểm tra trước khi đồng bộ.
	v1.GET("/meta", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"min_app_version": cfg.MinAppVersion, "server_time": time.Now().UTC()})
	})
	authH.RegisterPublic(v1)

	authed := v1.Group("", authH.Middleware())
	authH.RegisterPrivate(authed)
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
	syncH.Register(farmScoped)
	return r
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
