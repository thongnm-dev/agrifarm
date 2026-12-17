package assistant

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	oaoption "github.com/openai/openai-go/v4/option"
	"google.golang.org/genai"
)

func TestOpenAIRequestShape(t *testing.T) {
	var got map[string]any
	srv := jsonServer(t, &got, `{"id":"resp_1","object":"response","created_at":1,"model":"gpt-6.3-astra","status":"completed",
		"output":[{"type":"message","id":"m1","role":"assistant","status":"completed",
			"content":[{"type":"output_text","text":" Chào anh ","annotations":[]}]}],
		"usage":{"input_tokens":7,"output_tokens":2,"total_tokens":9,"input_tokens_details":{"cached_tokens":0},
			"output_tokens_details":{"reasoning_tokens":0}}}`)
	defer srv.Close()
	r, err := NewOpenAI("k", "", oaoption.WithBaseURL(srv.URL), oaoption.WithMaxRetries(0), oaoption.WithUnsafeAllowHTTP()).Answer(context.Background(), "hệ thống", "câu hỏi")
	if err != nil {
		t.Fatal(err)
	}
	if r.Text != "Chào anh" || r.InputTokens != 7 || r.Model != DefaultOpenAIModel {
		t.Fatalf("reply = %+v", r)
	}
	if got["model"] != DefaultOpenAIModel || got["instructions"] != "hệ thống" || got["input"] != "câu hỏi" || got["store"] != false {
		t.Fatalf("request = %v", got)
	}
	if rs, _ := got["reasoning"].(map[string]any); rs["effort"] != "medium" {
		t.Fatalf("reasoning = %v", got["reasoning"])
	}
}

func TestOpenAIRefusal(t *testing.T) {
	var got map[string]any
	srv := jsonServer(t, &got, `{"id":"resp_1","object":"response","created_at":1,"model":"gpt-6.3-astra","status":"completed",
		"output":[{"type":"message","id":"m1","role":"assistant","status":"completed","content":[{"type":"refusal","refusal":"no"}]}],
		"usage":{"input_tokens":1,"output_tokens":1,"total_tokens":2}}`)
	defer srv.Close()
	_, err := NewOpenAI("k", "", oaoption.WithBaseURL(srv.URL), oaoption.WithMaxRetries(0), oaoption.WithUnsafeAllowHTTP()).Answer(context.Background(), "s", "p")
	if !errors.Is(err, ErrRefused) {
		t.Fatalf("err = %v", err)
	}
}

func TestGeminiRequestShape(t *testing.T) {
	var got map[string]any
	srv := jsonServer(t, &got, `{"candidates":[{"content":{"role":"model","parts":[{"text":" Xin chào "}]},"finishReason":"STOP"}],
		"usageMetadata":{"promptTokenCount":9,"candidatesTokenCount":4},"modelVersion":"gemini-4-argon"}`)
	defer srv.Close()
	g, err := NewGemini("k", "", srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	r, err := g.Answer(context.Background(), "hệ thống", "câu hỏi")
	if err != nil {
		t.Fatal(err)
	}
	if r.Text != "Xin chào" || r.InputTokens != 9 || r.OutputTokens != 4 || r.Model != DefaultGeminiModel {
		t.Fatalf("reply = %+v", r)
	}
	if got["_path"] != "/v1/models/gemini-4-argon:generateContent" {
		t.Fatalf("path = %v", got["_path"])
	}
	gc, _ := got["generationConfig"].(map[string]any)
	tc, _ := gc["thinkingConfig"].(map[string]any)
	if tc["thinkingLevel"] != "MEDIUM" || got["systemInstruction"] == nil {
		t.Fatalf("request = %v", got)
	}
}

func TestGeminiSafetyBlock(t *testing.T) {
	var got map[string]any
	srv := jsonServer(t, &got, `{"promptFeedback":{"blockReason":"SAFETY"}}`)
	defer srv.Close()
	g, _ := NewGemini("k", "", srv.URL)
	if _, err := g.Answer(context.Background(), "s", "p"); !errors.Is(err, ErrRefused) {
		t.Fatalf("err = %v", err)
	}
}

func TestRateLimited(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusTooManyRequests)
		_, _ = w.Write([]byte(`{"error":{"message":"rate limit","type":"rate_limit_error"}}`))
	}))
	defer srv.Close()
	_, err := NewOpenAI("k", "", oaoption.WithBaseURL(srv.URL), oaoption.WithMaxRetries(0), oaoption.WithUnsafeAllowHTTP()).
		Answer(context.Background(), "s", "p")
	if !rateLimited(err) {
		t.Fatalf("openai 429 not detected: %v", err)
	}
	if !rateLimited(fmt.Errorf("wrap: %w", genai.APIError{Code: 429})) || rateLimited(genai.APIError{Code: 500}) ||
		rateLimited(errors.New("x")) {
		t.Fatal("gemini rate limit detection wrong")
	}
}
