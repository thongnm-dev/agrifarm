package iot

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/gorilla/websocket"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
)

// Hub phát sự kiện IoT tới các kết nối WebSocket theo trang trại (ADR-010).
// Nguồn sự kiện là PostgreSQL LISTEN/NOTIFY nên mọi instance API đều nhận được.
type Hub struct {
	mu   sync.Mutex
	subs map[uuid.UUID]map[chan []byte]struct{}
}

func NewHub() *Hub { return &Hub{subs: map[uuid.UUID]map[chan []byte]struct{}{}} }

func (h *Hub) subscribe(farmID uuid.UUID) chan []byte {
	ch := make(chan []byte, 16)
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.subs[farmID] == nil {
		h.subs[farmID] = map[chan []byte]struct{}{}
	}
	h.subs[farmID][ch] = struct{}{}
	return ch
}

func (h *Hub) unsubscribe(farmID uuid.UUID, ch chan []byte) {
	h.mu.Lock()
	defer h.mu.Unlock()
	delete(h.subs[farmID], ch)
	if len(h.subs[farmID]) == 0 {
		delete(h.subs, farmID)
	}
}

// Broadcast không bao giờ chặn: client đọc chậm thì bỏ sự kiện (app tải lại toàn bộ khi nhận sự kiện kế tiếp).
func (h *Hub) Broadcast(farmID uuid.UUID, msg []byte) {
	h.mu.Lock()
	defer h.mu.Unlock()
	for ch := range h.subs[farmID] {
		select {
		case ch <- msg:
		default:
		}
	}
}

// Listen nhận NOTIFY 'iot_events' và phát cho các kết nối của trang trại. Tự kết nối lại khi lỗi; dừng khi ctx kết thúc.
func (h *Hub) Listen(ctx context.Context, db *pgxpool.Pool, log *slog.Logger) {
	for ctx.Err() == nil {
		if err := h.listenOnce(ctx, db); err != nil && ctx.Err() == nil {
			log.Warn("iot listen", "error", err)
			select {
			case <-ctx.Done():
			case <-time.After(2 * time.Second):
			}
		}
	}
}

func (h *Hub) listenOnce(ctx context.Context, db *pgxpool.Pool) error {
	conn, err := db.Acquire(ctx)
	if err != nil {
		return err
	}
	defer conn.Release()
	if _, err := conn.Exec(ctx, `LISTEN iot_events`); err != nil {
		return err
	}
	defer func() { _, _ = conn.Exec(context.Background(), `UNLISTEN iot_events`) }()
	for {
		n, err := conn.Conn().WaitForNotification(ctx)
		if err != nil {
			return err
		}
		var ev struct {
			FarmID uuid.UUID `json:"farm_id"`
			Kind   string    `json:"kind"`
		}
		if json.Unmarshal([]byte(n.Payload), &ev) != nil {
			continue
		}
		b, _ := json.Marshal(map[string]string{"kind": ev.Kind})
		h.Broadcast(ev.FarmID, b)
	}
}

var upgrader = websocket.Upgrader{
	ReadBufferSize:  1024,
	WriteBufferSize: 1024,
	// App di động không gửi Origin như trình duyệt; xác thực bằng access token ở middleware.
	CheckOrigin: func(*http.Request) bool { return true },
}

// live: GET /farms/:farmId/iot/live (WebSocket). Server chỉ gửi {"kind": "reading|state|command|run"};
// app nhận thì tải lại dữ liệu liên quan qua REST.
func (h *Handler) live(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	if h.hub == nil {
		c.AbortWithStatus(http.StatusServiceUnavailable)
		return
	}
	ws, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		return
	}
	defer ws.Close()
	ch := h.hub.subscribe(m.FarmID)
	defer h.hub.unsubscribe(m.FarmID, ch)

	closed := make(chan struct{})
	go func() {
		defer close(closed)
		ws.SetReadLimit(1024)
		_ = ws.SetReadDeadline(time.Now().Add(90 * time.Second))
		ws.SetPongHandler(func(string) error { return ws.SetReadDeadline(time.Now().Add(90 * time.Second)) })
		for {
			if _, _, err := ws.ReadMessage(); err != nil {
				return
			}
		}
	}()
	ping := time.NewTicker(30 * time.Second)
	defer ping.Stop()
	_ = ws.WriteMessage(websocket.TextMessage, []byte(`{"kind":"hello"}`))
	for {
		select {
		case <-closed:
			return
		case msg := <-ch:
			_ = ws.SetWriteDeadline(time.Now().Add(10 * time.Second))
			if err := ws.WriteMessage(websocket.TextMessage, msg); err != nil {
				return
			}
		case <-ping.C:
			if err := ws.WriteControl(websocket.PingMessage, nil, time.Now().Add(10*time.Second)); err != nil {
				return
			}
		}
	}
}
