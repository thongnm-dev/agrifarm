package iot

import (
	"context"
	"crypto/subtle"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"time"

	mqtt "github.com/eclipse/paho.mqtt.golang"
	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Topic của thiết bị (xem docs/iot/MQTT.md): af/v1/{serial}/{loại}.
const TopicPrefix = "af/v1/"

// Thiết bị chỉ được gửi lên topic của chính mình và chỉ nhận lệnh/cấu hình của chính mình (ADR-007: ACL theo topic).
var (
	devicePublish   = map[string]bool{"status": true, "telemetry": true, "ack": true, "event": true}
	deviceSubscribe = map[string]bool{"cmd": true, "config": true}
)

// splitTopic tách af/v1/{serial}/{kind}; ok=false nếu sai định dạng.
func splitTopic(topic string) (serial, kind string, ok bool) {
	rest, found := strings.CutPrefix(topic, TopicPrefix)
	if !found {
		return "", "", false
	}
	parts := strings.Split(rest, "/")
	if len(parts) != 2 || parts[0] == "" || parts[1] == "" {
		return "", "", false
	}
	return parts[0], parts[1], true
}

// ---------- Hook xác thực / phân quyền HTTP cho EMQX ----------

// EMQXHooks phục vụ HTTP authentication và authorization của EMQX 5.
// Tài khoản của backend là superuser; thiết bị đăng nhập bằng serial + secret, client ID phải trùng serial.
type EMQXHooks struct {
	db          *pgxpool.Pool
	secret      string
	backendUser string
	backendPass string
	log         *slog.Logger
}

func NewEMQXHooks(db *pgxpool.Pool, hookSecret, backendUser, backendPass string, log *slog.Logger) *EMQXHooks {
	return &EMQXHooks{db: db, secret: hookSecret, backendUser: backendUser, backendPass: backendPass, log: log}
}

func (h *EMQXHooks) Register(r gin.IRouter) {
	g := r.Group("/internal/emqx", h.requireSecret)
	g.POST("/authn", h.authn)
	g.POST("/authz", h.authz)
}

func eq(a, b string) bool { return subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1 }

func (h *EMQXHooks) requireSecret(c *gin.Context) {
	if h.secret == "" || !eq(c.GetHeader("X-Hook-Secret"), h.secret) {
		c.AbortWithStatus(http.StatusNotFound)
		return
	}
	c.Next()
}

type authnReq struct {
	Username string `json:"username"`
	Password string `json:"password"`
	ClientID string `json:"clientid"`
}

func (h *EMQXHooks) authn(c *gin.Context) {
	var in authnReq
	if err := c.ShouldBindJSON(&in); err != nil {
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	if h.backendUser != "" && eq(in.Username, h.backendUser) {
		if h.backendPass != "" && eq(in.Password, h.backendPass) {
			c.JSON(http.StatusOK, gin.H{"result": "allow", "is_superuser": true})
			return
		}
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	if in.ClientID != in.Username {
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	ok, err := authenticateDevice(c, h.db, in.Username, in.Password)
	if err != nil {
		h.log.Error("emqx authn", "error", err)
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	if !ok {
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"result": "allow", "is_superuser": false})
}

type authzReq struct {
	Username string `json:"username"`
	Topic    string `json:"topic"`
	Action   string `json:"action"` // publish | subscribe
}

func (h *EMQXHooks) authz(c *gin.Context) {
	var in authzReq
	if err := c.ShouldBindJSON(&in); err != nil {
		c.JSON(http.StatusOK, gin.H{"result": "deny"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"result": deviceACL(in.Username, in.Topic, in.Action)})
}

// deviceACL trả "allow" hoặc "deny" cho thiết bị có serial = username.
func deviceACL(username, topic, action string) string {
	serial, kind, ok := splitTopic(topic)
	if !ok || serial != username || strings.ContainsAny(topic, "+#") {
		return "deny"
	}
	switch action {
	case "publish":
		if devicePublish[kind] {
			return "allow"
		}
	case "subscribe":
		if deviceSubscribe[kind] {
			return "allow"
		}
	}
	return "deny"
}

// ---------- Cầu nối MQTT → CSDL ----------

type BridgeConfig struct {
	URL      string // ví dụ tcp://emqx:1883 hoặc ssl://broker:8883
	Username string
	Password string
	// Group dùng shared subscription để nhiều instance API chia nhau thông điệp.
	Group string
}

// Bridge đăng ký topic status/telemetry của mọi thiết bị và ghi vào CSDL qua Ingestor.
type Bridge struct {
	cfg    BridgeConfig
	in     *Ingestor
	log    *slog.Logger
	client mqtt.Client
}

func NewBridge(cfg BridgeConfig, in *Ingestor, log *slog.Logger) *Bridge {
	if cfg.Group == "" {
		cfg.Group = "agrifarm"
	}
	return &Bridge{cfg: cfg, in: in, log: log}
}

func (b *Bridge) topics() map[string]byte {
	return map[string]byte{
		"$share/" + b.cfg.Group + "/" + TopicPrefix + "+/status":    1,
		"$share/" + b.cfg.Group + "/" + TopicPrefix + "+/telemetry": 1,
		"$share/" + b.cfg.Group + "/" + TopicPrefix + "+/ack":       1,
		"$share/" + b.cfg.Group + "/" + TopicPrefix + "+/event":     1,
	}
}

// Start kết nối (tự kết nối lại khi mất) và trả về ngay; Stop khi ctx kết thúc.
func (b *Bridge) Start(ctx context.Context) error {
	host, _ := os.Hostname()
	opts := mqtt.NewClientOptions().AddBroker(b.cfg.URL).
		SetClientID("agrifarm-api-" + host + "-" + randomHuman(4)).
		SetUsername(b.cfg.Username).SetPassword(b.cfg.Password).
		SetCleanSession(true).SetAutoReconnect(true).SetConnectRetry(true).
		SetConnectRetryInterval(5 * time.Second).SetMaxReconnectInterval(time.Minute).
		SetOnConnectHandler(func(c mqtt.Client) {
			tok := c.SubscribeMultiple(b.topics(), b.onMessage)
			if tok.WaitTimeout(10*time.Second) && tok.Error() != nil {
				b.log.Error("mqtt subscribe", "error", tok.Error())
				return
			}
			b.log.Info("mqtt connected", "broker", b.cfg.URL)
		}).
		SetConnectionLostHandler(func(_ mqtt.Client, err error) { b.log.Warn("mqtt connection lost", "error", err) })
	b.client = mqtt.NewClient(opts)
	b.client.Connect() // SetConnectRetry: thử lại ở nền, không chặn khởi động API
	go func() {
		<-ctx.Done()
		b.client.Disconnect(1000)
	}()
	return nil
}

// Publish gửi lệnh QoS 1 tới thiết bị. Lỗi khi broker chưa kết nối: lệnh tưới không bao giờ được xếp hàng chờ (ADR-016).
func (b *Bridge) Publish(topic string, payload []byte, retained bool) error {
	if b.client == nil || !b.client.IsConnectionOpen() {
		return errNotConnected
	}
	tok := b.client.Publish(topic, 1, retained, payload)
	if !tok.WaitTimeout(5 * time.Second) {
		return errPublishTimeout
	}
	return tok.Error()
}

var (
	errNotConnected   = errors.New("mqtt not connected")
	errPublishTimeout = errors.New("mqtt publish timeout")
)

// Connected cho test chờ kết nối.
func (b *Bridge) Connected() bool { return b.client != nil && b.client.IsConnectionOpen() }

func (b *Bridge) onMessage(_ mqtt.Client, m mqtt.Message) {
	serial, kind, ok := splitTopic(m.Topic())
	if !ok {
		return
	}
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	var err error
	switch kind {
	case "status":
		err = b.in.HandleStatus(ctx, serial, m.Payload())
	case "telemetry":
		_, err = b.in.HandleTelemetry(ctx, serial, m.Payload())
	case "ack":
		err = b.in.HandleAck(ctx, serial, m.Payload())
	case "event":
		err = b.in.HandleEvent(ctx, serial, m.Payload())
	}
	if err != nil {
		b.log.Error("mqtt ingest", "serial", serial, "kind", kind, "error", err)
	}
}
