// Lệnh api chạy máy chủ REST của AgriFarm.
//
//	api            chạy migration rồi phục vụ HTTP
//	api migrate    chỉ chạy migration
//	api provision-devices N [CONTROLLER|SENSOR_NODE]
//	               tạo N thiết bị chưa kích hoạt, in serial / mã kích hoạt / secret MQTT (JSON)
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"github.com/thongnm-dev/agrifarm/backend/internal/iot"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/server"
	"github.com/thongnm-dev/agrifarm/backend/migrations"
)

func main() {
	// Lệnh phụ (migrate, provision-devices) ghi log ra stderr để stdout chỉ chứa kết quả.
	logOut := os.Stdout
	if len(os.Args) > 1 {
		logOut = os.Stderr
	}
	log := slog.New(slog.NewJSONHandler(logOut, nil))
	if err := run(log); err != nil {
		log.Error("fatal", "error", err)
		os.Exit(1)
	}
}

func run(log *slog.Logger) error {
	cfg, err := config.Load()
	if err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	db, err := database.Connect(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer db.Close()
	if err := database.Migrate(db, migrations.FS, "."); err != nil {
		return err
	}
	log.Info("migrations applied")
	if len(os.Args) > 1 && os.Args[1] == "migrate" {
		return nil
	}
	if len(os.Args) > 1 && os.Args[1] == "provision-devices" {
		return provision(ctx, db)
	}

	opts := server.Options{Context: ctx}
	if cfg.MQTTURL != "" {
		bridge := iot.NewBridge(iot.BridgeConfig{URL: cfg.MQTTURL, Username: cfg.MQTTUsername,
			Password: cfg.MQTTPassword, Group: cfg.MQTTGroup}, iot.NewIngestor(db), log)
		if err := bridge.Start(ctx); err != nil {
			return err
		}
		opts.Publisher = bridge
	}

	srv := &http.Server{Addr: cfg.HTTPAddr, Handler: server.New(cfg, db, log, opts), ReadHeaderTimeout: 10 * time.Second}
	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
		defer cancel()
		_ = srv.Shutdown(shutdownCtx)
	}()
	log.Info("listening", "addr", cfg.HTTPAddr)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

// provision in thông tin thiết bị mới ra stdout; secret chỉ xuất hiện một lần ở đây.
func provision(ctx context.Context, db *pgxpool.Pool) error {
	n := 1
	if len(os.Args) > 2 {
		v, err := strconv.Atoi(os.Args[2])
		if err != nil || v < 1 || v > 1000 {
			return errors.New("usage: api provision-devices N [CONTROLLER|SENSOR_NODE], 1 <= N <= 1000")
		}
		n = v
	}
	kind := ""
	if len(os.Args) > 3 {
		kind = os.Args[3]
	}
	items, err := iot.Provision(ctx, db, n, kind)
	if err != nil {
		return err
	}
	for i := range items {
		items[i].ClaimCode = iot.FormatClaimCode(items[i].ClaimCode)
	}
	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	if err := enc.Encode(items); err != nil {
		return err
	}
	_, err = fmt.Fprintf(os.Stderr, "provisioned %d device(s)\n", len(items))
	return err
}
