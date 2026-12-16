package server

import (
	"context"
	"net/http"
	"strings"
	"testing"

	"github.com/thongnm-dev/agrifarm/backend/internal/assistant"
	"github.com/thongnm-dev/agrifarm/backend/internal/config"
	"google.golang.org/genai"
)

type fakeLLM struct {
	system, prompt string
	calls          int
}

func (f *fakeLLM) Answer(_ context.Context, system, prompt string) (*assistant.Reply, error) {
	f.calls++
	f.system, f.prompt = system, prompt
	return &assistant.Reply{Text: "Có 1 bản nháp cần xác nhận.", Model: "fake-model", InputTokens: 10, OutputTokens: 5}, nil
}

func TestAssistantNotConfigured(t *testing.T) {
	h := setup(t)
	c, _ := register(t, h, "0912000931")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	st := c.do("GET", base+"/assistant", nil, http.StatusOK)
	if st["available"] != false {
		t.Fatalf("status = %v", st)
	}
	// Kiểm tra dữ liệu bằng luật vẫn chạy khi không có AI.
	c.do("GET", base+"/assistant/checks", nil, http.StatusOK)
	c.do("POST", base+"/assistant/ask", map[string]any{}, http.StatusServiceUnavailable)
}

func TestAssistantChecksAndAsk(t *testing.T) {
	llm, gpt := &fakeLLM{}, &fakeLLM{}
	h, _ := setupOpts(t, func(c *config.Config) { c.AIDailyLimit = 3; c.AIProvider = "openai" }, Options{AIProviders: []assistant.Provider{
		assistant.NewProvider(assistant.ProviderAnthropic, llm, "claude-test"),
		assistant.NewProvider(assistant.ProviderOpenAI, gpt, "gpt-test"),
	}})
	c, _ := register(t, h, "0912000932")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại Tư"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	// Vườn không diện tích, không số cây, không mùa vụ; một khoản chi nháp cũ.
	a := c.do("POST", base+"/orchards", map[string]any{"name": "Vườn A"}, http.StatusCreated)
	c.do("POST", base+"/finance/transactions", map[string]any{"kind": "EXPENSE", "category": "FUEL", "orchard_id": a["id"],
		"occurred_on": "2026-01-05", "amount_vnd": "500000"}, http.StatusCreated)

	ch := c.do("GET", base+"/assistant/checks", nil, http.StatusOK)
	codes := map[string]bool{}
	for _, it := range ch["items"].([]any) {
		codes[it.(map[string]any)["code"].(string)] = true
	}
	for _, want := range []string{"STALE_DRAFTS", "NO_OPEN_CYCLE", "MISSING_TREE_COUNT", "MISSING_AREA"} {
		if !codes[want] {
			t.Fatalf("missing finding %s in %v", want, codes)
		}
	}
	if codes["NEGATIVE_STOCK"] || codes["SOLD_MORE_THAN_HARVESTED"] {
		t.Fatalf("unexpected findings %v", codes)
	}

	// Chưa bật: không gọi AI.
	c.do("POST", base+"/assistant/ask", map[string]any{"question": "Chi phí ra sao?"}, http.StatusConflict)
	if llm.calls != 0 {
		t.Fatal("llm called while disabled")
	}
	st := c.do("GET", base+"/assistant", nil, http.StatusOK)
	if st["provider"] != "openai" || len(st["providers"].([]any)) != 2 {
		t.Fatalf("default provider = %v", st)
	}
	c.do("PUT", base+"/assistant/settings", map[string]any{"enabled": true, "provider": "gemini"}, http.StatusUnprocessableEntity)
	st = c.do("PUT", base+"/assistant/settings", map[string]any{"enabled": true, "provider": "anthropic"}, http.StatusOK)
	if st["enabled"] != true || st["consent_at"] == nil || st["provider"] != "anthropic" {
		t.Fatalf("settings = %v", st)
	}

	r := c.do("POST", base+"/assistant/ask", map[string]any{"question": "Chi phí ra sao?", "orchard_id": a["id"]}, http.StatusOK)
	expect(t, "answer", r["answer"], "Có 1 bản nháp cần xác nhận.")
	if !strings.Contains(llm.prompt, "<question>\nChi phí ra sao?\n</question>") || !strings.Contains(llm.prompt, `"scope":"Vườn A"`) ||
		!strings.Contains(llm.prompt, "STALE_DRAFTS") || !strings.Contains(llm.prompt, `"year_over_year"`) {
		t.Fatalf("prompt = %s", llm.prompt)
	}
	// Không gửi số điện thoại người dùng.
	if strings.Contains(llm.prompt, "0912000932") {
		t.Fatal("phone number leaked into prompt")
	}
	c.do("POST", base+"/assistant/ask", map[string]any{}, http.StatusOK) // rà soát tổng quát
	if !strings.Contains(llm.prompt, "rà soát tổng quát") {
		t.Fatalf("review prompt = %s", llm.prompt)
	}
	if gpt.calls != 0 {
		t.Fatal("openai called although owner chose anthropic")
	}
	// Đổi nhà cung cấp = đồng ý lại với nhà cung cấp mới.
	c.do("PUT", base+"/assistant/settings", map[string]any{"enabled": true, "provider": "openai"}, http.StatusOK)
	r = c.do("POST", base+"/assistant/ask", map[string]any{}, http.StatusOK)
	expect(t, "provider", r["provider"], "openai")
	if gpt.calls != 1 {
		t.Fatalf("openai calls = %d", gpt.calls)
	}
	c.do("POST", base+"/assistant/ask", map[string]any{}, http.StatusTooManyRequests) // giới hạn 3 lượt/ngày
	c.do("POST", base+"/assistant/ask", map[string]any{"question": strings.Repeat("a", 501)}, http.StatusUnprocessableEntity)

	hist := c.do("GET", base+"/assistant/history", nil, http.StatusOK)
	if n := len(hist["items"].([]any)); n != 3 {
		t.Fatalf("history = %d", n)
	}

	inv := c.do("POST", base+"/members/invitations", map[string]any{"phone": "0912000933", "role": "MANAGER"}, http.StatusCreated)
	m, _ := register(t, h, "0912000933")
	m.do("POST", "/api/v1/invitations/"+inv["id"].(string)+"/accept", nil, http.StatusOK)
	m.do("GET", base+"/assistant/checks", nil, http.StatusOK)
	m.do("PUT", base+"/assistant/settings", map[string]any{"enabled": false}, http.StatusForbidden) // chỉ chủ trang trại
	c.do("PUT", base+"/assistant/settings", map[string]any{"enabled": false}, http.StatusOK)
	c.do("POST", base+"/assistant/ask", map[string]any{}, http.StatusConflict)
}

// errLLM trả lỗi cố định (ví dụ 429 của gói miễn phí).
type errLLM struct{ err error }

func (e errLLM) Answer(context.Context, string, string) (*assistant.Reply, error) { return nil, e.err }

func TestAssistantFreeGeminiDefault(t *testing.T) {
	// Chỉ có khóa gói miễn phí: Gemini miễn phí là mặc định (AI_PROVIDER=anthropic không có khóa).
	busy := errLLM{err: genai.APIError{Code: http.StatusTooManyRequests, Status: "RESOURCE_EXHAUSTED"}}
	h, _ := setupOpts(t, func(c *config.Config) { c.AIProvider = "anthropic" }, Options{AIProviders: []assistant.Provider{
		assistant.NewProvider(assistant.ProviderGeminiFree, busy, "gemini-free-test"),
	}})
	c, _ := register(t, h, "0912000933")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại Năm"}, http.StatusCreated)
	base := "/api/v1/farms/" + f["id"].(string)
	st := c.do("GET", base+"/assistant", nil, http.StatusOK)
	provs := st["providers"].([]any)
	if st["available"] != true || st["provider"] != "gemini_free" || len(provs) != 1 ||
		provs[0].(map[string]any)["free_tier"] != true {
		t.Fatalf("status = %v", st)
	}
	c.do("PUT", base+"/assistant/settings", map[string]any{"enabled": true, "provider": "gemini_free"}, http.StatusOK)
	// Gói miễn phí hết lượt → 429 AI_PROVIDER_BUSY, không tính vào lượt hỏi trong ngày.
	res := c.do("POST", base+"/assistant/ask", map[string]any{"question": "Chi phí tháng này?"}, http.StatusTooManyRequests)
	if errCode(res) != "AI_PROVIDER_BUSY" {
		t.Fatalf("ask = %v", res)
	}
	if st = c.do("GET", base+"/assistant", nil, http.StatusOK); st["used_today"] != float64(0) {
		t.Fatalf("used_today = %v", st["used_today"])
	}
}

func TestAssistantPaidBeforeFree(t *testing.T) {
	// Có khóa trả phí thì gói miễn phí không được chọn sẵn, dù đứng trước trong danh sách.
	h, _ := setupOpts(t, func(c *config.Config) { c.AIProvider = "anthropic" }, Options{AIProviders: []assistant.Provider{
		assistant.NewProvider(assistant.ProviderGeminiFree, &fakeLLM{}, "gemini-free-test"),
		assistant.NewProvider(assistant.ProviderOpenAI, &fakeLLM{}, "gpt-test"),
	}})
	c, _ := register(t, h, "0912000934")
	f := c.do("POST", "/api/v1/farms", map[string]any{"name": "Trang trại Sáu"}, http.StatusCreated)
	st := c.do("GET", "/api/v1/farms/"+f["id"].(string)+"/assistant", nil, http.StatusOK)
	if st["provider"] != "openai" {
		t.Fatalf("provider = %v", st["provider"])
	}
}
