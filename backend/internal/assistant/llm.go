package assistant

import (
	"context"
	"errors"
	"strings"

	"github.com/anthropics/anthropic-sdk-go/v2"
	"github.com/anthropics/anthropic-sdk-go/v2/option"
)

// LLM là mô hình ngôn ngữ trả lời một câu hỏi dựa trên ngữ cảnh server dựng sẵn (thay được trong test).
type LLM interface {
	Answer(ctx context.Context, system, prompt string) (*Reply, error)
}

type Reply struct {
	Text         string
	Model        string
	InputTokens  int64
	OutputTokens int64
}

// ErrRefused: mô hình từ chối trả lời (stop_reason = refusal).
var ErrRefused = errors.New("assistant: model refused")

// Claude gọi Claude qua Messages API. Một lần gọi, không công cụ: mọi số liệu đã nằm trong prompt.
type Claude struct {
	client anthropic.Client
	model  string
}

// DefaultModel là mô hình Claude mặc định (đổi bằng AI_MODEL_ANTHROPIC).
const DefaultModel = "claude-opus-5-5"

func NewClaude(apiKey, model string, opts ...option.RequestOption) *Claude {
	if model == "" {
		model = DefaultModel
	}
	return &Claude{client: anthropic.NewClient(append([]option.RequestOption{option.WithAPIKey(apiKey)}, opts...)...), model: model}
}

func (c *Claude) Answer(ctx context.Context, system, prompt string) (*Reply, error) {
	resp, err := c.client.Beta.Messages.New(ctx, anthropic.BetaMessageNewParams{
		Model:     anthropic.Model(c.model),
		MaxTokens: 16000,
		System:    []anthropic.BetaTextBlockParam{{Text: system, CacheControl: anthropic.NewBetaCacheControlEphemeralParam()}},
		Messages:  []anthropic.BetaMessageParam{anthropic.NewBetaUserMessage(anthropic.NewBetaTextBlock(prompt))},
		// Câu hỏi phân tích ngắn: effort trung bình đủ, giữ chi phí và thời gian chờ thấp.
		OutputConfig: anthropic.BetaOutputConfigParam{Effort: anthropic.BetaOutputConfigEffortMedium},
		// Nếu bộ lọc an toàn từ chối, server tự chuyển sang mô hình dự phòng phù hợp.
		Fallbacks: anthropic.BetaFallbacksParamOfDefault(),
		Betas:     []anthropic.AnthropicBeta{anthropic.AnthropicBetaServerSideFallback2026_07_01},
	})
	if err != nil {
		return nil, err
	}
	if resp.StopReason == anthropic.BetaStopReasonRefusal {
		return nil, ErrRefused
	}
	var b strings.Builder
	for _, block := range resp.Content {
		if t, ok := block.AsAny().(anthropic.BetaTextBlock); ok {
			b.WriteString(t.Text)
		}
	}
	return &Reply{Text: strings.TrimSpace(b.String()), Model: string(resp.Model),
		InputTokens: resp.Usage.InputTokens, OutputTokens: resp.Usage.OutputTokens}, nil
}
