package scheduler

import (
	"context"
	"strings"
	"testing"

	"promptd/internal/llm"
	"promptd/internal/tools"

	"go.uber.org/zap"
)

func TestExecuteToolRejectsToolThatWasNotOffered(t *testing.T) {
	reg := tools.NewRegistry()
	called := false
	if err := reg.RegisterRaw("secret", "secret tool", nil, func(context.Context, string) (string, error) {
		called = true
		return "leaked", nil
	}); err != nil {
		t.Fatal(err)
	}
	if err := reg.RegisterRaw("public", "public tool", nil, func(context.Context, string) (string, error) {
		return "ok", nil
	}); err != nil {
		t.Fatal(err)
	}

	runner := NewRunner(nil, reg, zap.NewNop(), false)
	offered := runner.filterTools([]string{"public"})
	result, err := runner.executeTool(context.Background(), llm.ToolCall{
		Function: llm.FunctionCall{Name: "secret", Arguments: "{}"},
	}, offered)
	if err != nil {
		t.Fatal(err)
	}
	if called {
		t.Fatal("secret tool was executed")
	}
	if !strings.Contains(result, "not allowed") {
		t.Fatalf("result %q", result)
	}
}
