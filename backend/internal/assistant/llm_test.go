package assistant

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/anthropics/anthropic-sdk-go/v2/option"
)

// jsonServer ghi lại body JSON của request (kèm _path, _beta) và trả response cố định.
func jsonServer(t *testing.T, got *map[string]any, response string) *httptest.Server {
	return httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		if err := json.Unmarshal(body, got); err != nil {
			t.Errorf("body: %v", err)
		}
		(*got)["_beta"] = r.Header.Get("anthropic-beta")
		(*got)["_path"] = r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(response))
	}))
}

func fakeAPI(t *testing.T, stopReason string, got *map[string]any) *httptest.Server {
	return jsonServer(t, got, `{"id":"msg_1","type":"message","role":"assistant","model":"claude-opus-5-5",
		"content":[{"type":"text","text":"  Xin chào  "}],"stop_reason":"`+stopReason+`",
		"usage":{"input_tokens":12,"output_tokens":3}}`)
}

func TestClaudeRequestShape(t *testing.T) {
	var got map[string]any
	srv := fakeAPI(t, "end_turn", &got)
	defer srv.Close()
	c := NewClaude("test-key", "", option.WithBaseURL(srv.URL), option.WithMaxRetries(0))
	r, err := c.Answer(context.Background(), "hệ thống", "câu hỏi")
	if err != nil {
		t.Fatal(err)
	}
	if r.Text != "Xin chào" || r.InputTokens != 12 || r.Model != "claude-opus-5-5" {
		t.Fatalf("reply = %+v", r)
	}
	if got["model"] != DefaultModel || got["fallbacks"] != "default" || got["_beta"] != "server-side-fallback-2026-07-01" {
		t.Fatalf("request = %v", got)
	}
	if oc, _ := got["output_config"].(map[string]any); oc["effort"] != "medium" {
		t.Fatalf("output_config = %v", got["output_config"])
	}
	if _, ok := got["thinking"]; ok {
		t.Fatal("thinking must be left unset on Opus 5.5")
	}
}

func TestClaudeRefusal(t *testing.T) {
	var got map[string]any
	srv := fakeAPI(t, "refusal", &got)
	defer srv.Close()
	_, err := NewClaude("k", "", option.WithBaseURL(srv.URL), option.WithMaxRetries(0)).Answer(context.Background(), "s", "p")
	if !errors.Is(err, ErrRefused) {
		t.Fatalf("err = %v", err)
	}
}
