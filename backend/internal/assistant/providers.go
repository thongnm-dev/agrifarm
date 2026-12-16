package assistant

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/anthropics/anthropic-sdk-go/v2"
	"github.com/openai/openai-go/v4"
	oaoption "github.com/openai/openai-go/v4/option"
	"github.com/openai/openai-go/v4/responses"
	"github.com/openai/openai-go/v4/shared"
	"google.golang.org/genai"
)

// Nhà cung cấp AI. Mã lưu trong CSDL và cấu hình; tên hiển thị cho người dùng khi xin đồng ý.
const (
	ProviderAnthropic = "anthropic"
	ProviderOpenAI    = "openai"
	ProviderGemini    = "gemini"
	// ProviderGeminiFree: Gemini API gói miễn phí (khóa lấy miễn phí ở Google AI Studio, không cần
	// thanh toán). Google được dùng dữ liệu gửi lên để cải thiện sản phẩm; chỉ dùng khi không có khóa trả phí.
	ProviderGeminiFree = "gemini_free"
)

// Mô hình mặc định của từng nhà cung cấp (đổi bằng AI_MODEL_<NHÀ CUNG CẤP>).
const (
	DefaultOpenAIModel = "gpt-6.3-astra"
	DefaultGeminiModel = "gemini-4-argon"
	// Mô hình có trong gói miễn phí (bảng giá Gemini API); đổi bằng AI_MODEL_GEMINI_FREE.
	DefaultGeminiFreeModel = "gemini-3.5-flash"
)

var ProviderNames = map[string]string{
	ProviderAnthropic:  "Anthropic (Claude)",
	ProviderOpenAI:     "OpenAI (ChatGPT)",
	ProviderGemini:     "Google (Gemini)",
	ProviderGeminiFree: "Google Gemini (gói miễn phí)",
}

// Provider là một nhà cung cấp đã cấu hình khóa API.
type Provider struct {
	ID    string `json:"id"`
	Name  string `json:"name"`
	Model string `json:"model"`
	// FreeTier: gói miễn phí, nhà cung cấp được dùng dữ liệu gửi lên để cải thiện sản phẩm
	// (app phải nói rõ khi xin đồng ý) và giới hạn lượt gọi thấp.
	FreeTier bool `json:"free_tier"`
	llm      LLM
}

func NewProvider(id string, llm LLM, model string) Provider {
	return Provider{ID: id, Name: ProviderNames[id], Model: model, FreeTier: id == ProviderGeminiFree, llm: llm}
}

// rateLimited: nhà cung cấp trả 429 (hết lượt/quá tải), thường gặp ở gói miễn phí.
func rateLimited(err error) bool {
	var ge genai.APIError
	if errors.As(err, &ge) {
		return ge.Code == http.StatusTooManyRequests
	}
	var ae *anthropic.Error
	if errors.As(err, &ae) {
		return ae.StatusCode == http.StatusTooManyRequests
	}
	var oe *openai.Error
	if errors.As(err, &oe) {
		return oe.StatusCode == http.StatusTooManyRequests
	}
	return false
}

// OpenAI gọi ChatGPT qua Responses API. Một lần gọi, không công cụ.
type OpenAI struct {
	client openai.Client
	model  string
}

func NewOpenAI(apiKey, model string, opts ...oaoption.RequestOption) *OpenAI {
	if model == "" {
		model = DefaultOpenAIModel
	}
	return &OpenAI{client: openai.NewClient(append([]oaoption.RequestOption{oaoption.WithAPIKey(apiKey)}, opts...)...), model: model}
}

func (o *OpenAI) Answer(ctx context.Context, system, prompt string) (*Reply, error) {
	resp, err := o.client.Responses.New(ctx, responses.ResponseNewParams{
		Model:           shared.ResponsesModel(o.model),
		Instructions:    openai.String(system),
		Input:           responses.ResponseNewParamsInputUnion{OfString: openai.String(prompt)},
		MaxOutputTokens: openai.Int(16000),
		Reasoning:       shared.ReasoningParam{Effort: shared.ReasoningEffortMedium},
		Store:           openai.Bool(false), // không lưu hội thoại phía OpenAI
	})
	if err != nil {
		return nil, err
	}
	for _, item := range resp.Output {
		for _, c := range item.Content {
			if c.Type == "refusal" {
				return nil, ErrRefused
			}
		}
	}
	return &Reply{Text: strings.TrimSpace(resp.OutputText()), Model: resp.Model,
		InputTokens: resp.Usage.InputTokens, OutputTokens: resp.Usage.OutputTokens}, nil
}

// Gemini gọi Gemini API (Google AI Studio). Một lần gọi, không công cụ.
type Gemini struct {
	client *genai.Client
	model  string
}

func NewGemini(apiKey, model, baseURL string) (*Gemini, error) {
	if model == "" {
		model = DefaultGeminiModel
	}
	cfg := &genai.ClientConfig{APIKey: apiKey, Backend: genai.BackendGeminiAPI}
	if baseURL != "" {
		cfg.HTTPOptions.BaseURL = baseURL
	}
	c, err := genai.NewClient(context.Background(), cfg)
	if err != nil {
		return nil, err
	}
	return &Gemini{client: c, model: model}, nil
}

func (g *Gemini) Answer(ctx context.Context, system, prompt string) (*Reply, error) {
	resp, err := g.client.Models.GenerateContent(ctx, g.model, genai.Text(prompt), &genai.GenerateContentConfig{
		SystemInstruction: genai.NewContentFromText(system, genai.RoleUser),
		MaxOutputTokens:   16000,
		ThinkingConfig:    &genai.ThinkingConfig{ThinkingLevel: genai.ThinkingLevelMedium},
	})
	if err != nil {
		return nil, err
	}
	if resp.PromptFeedback != nil && resp.PromptFeedback.BlockReason != "" {
		return nil, ErrRefused
	}
	if len(resp.Candidates) > 0 && resp.Candidates[0].FinishReason == genai.FinishReasonSafety {
		return nil, ErrRefused
	}
	r := &Reply{Text: strings.TrimSpace(resp.Text()), Model: g.model}
	if resp.ModelVersion != "" {
		r.Model = resp.ModelVersion
	}
	if u := resp.UsageMetadata; u != nil {
		r.InputTokens, r.OutputTokens = int64(u.PromptTokenCount), int64(u.CandidatesTokenCount)
	}
	return r, nil
}

func (c *Claude) Model() string { return c.model }
func (o *OpenAI) Model() string { return o.model }
func (g *Gemini) Model() string { return g.model }
