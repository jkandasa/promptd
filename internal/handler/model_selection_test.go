package handler

import (
	"testing"

	"go.uber.org/zap"
)

func TestModelSelector_UnknownPreferredModelIsNotSilentlySubstituted(t *testing.T) {
	models := []ModelInfo{{ID: "model-a"}, {ID: "model-b"}}
	sel := NewModelSelector(models, "round_robin")

	id, name := sel.GetModel("does-not-exist")
	if id != "" || name != "" {
		t.Fatalf("expected empty id/name for unknown preferred model, got id=%q name=%q", id, name)
	}
}

func TestModelSelector_KnownPreferredModelStillResolves(t *testing.T) {
	models := []ModelInfo{{ID: "model-a"}, {ID: "model-b", Name: "Model B"}}
	sel := NewModelSelector(models, "round_robin")

	id, name := sel.GetModel("model-b")
	if id != "model-b" || name != "Model B" {
		t.Fatalf("expected model-b/Model B, got id=%q name=%q", id, name)
	}
}

func TestModelSelector_NoPreferenceStillRoundRobins(t *testing.T) {
	models := []ModelInfo{{ID: "model-a"}, {ID: "model-b"}}
	sel := NewModelSelector(models, "round_robin")

	first, _ := sel.GetModel("")
	second, _ := sel.GetModel("")
	if first == "" || second == "" {
		t.Fatalf("expected non-empty ids with no preference, got %q and %q", first, second)
	}
	if first == second {
		t.Fatalf("expected round robin to alternate, got %q twice", first)
	}
}

func TestResolveModelWithProvider_UnknownProviderReturnsEmpty(t *testing.T) {
	entry := &ProviderEntry{Name: "openrouter", ModelSelector: NewModelSelector([]ModelInfo{{ID: "model-a"}}, "round_robin")}
	reg := NewProviderRegistry([]*ProviderEntry{entry}, zap.NewNop())

	id, _, providerUsed, client := reg.ResolveModelWithProvider("model-a", "does-not-exist")
	if id != "" || providerUsed != "" || client != nil {
		t.Fatalf("expected empty resolution for unknown provider, got id=%q provider=%q client=%v", id, providerUsed, client)
	}
}

func TestResolveModelWithProvider_UnknownPreferredModelReturnsEmpty(t *testing.T) {
	entry := &ProviderEntry{Name: "openrouter", ModelSelector: NewModelSelector([]ModelInfo{{ID: "model-a"}}, "round_robin")}
	reg := NewProviderRegistry([]*ProviderEntry{entry}, zap.NewNop())

	// No provider specified: preferred model isn't owned by any provider.
	id, _, providerUsed, client := reg.ResolveModelWithProvider("owl-alpha", "")
	if id != "" || providerUsed != "" || client != nil {
		t.Fatalf("expected empty resolution for unknown preferred model, got id=%q provider=%q client=%v", id, providerUsed, client)
	}
}

func TestResolveModelWithProvider_UnknownPreferredModelOnKnownProviderReturnsEmpty(t *testing.T) {
	entry := &ProviderEntry{Name: "openrouter", ModelSelector: NewModelSelector([]ModelInfo{{ID: "model-a"}}, "round_robin")}
	reg := NewProviderRegistry([]*ProviderEntry{entry}, zap.NewNop())

	id, _, providerUsed, _ := reg.ResolveModelWithProvider("owl-alpha", "openrouter")
	if id != "" {
		t.Fatalf("expected empty id for unknown preferred model on known provider, got id=%q provider=%q", id, providerUsed)
	}
}

func TestResolveModelWithProvider_NoPreferenceFallsBackToFirstProvider(t *testing.T) {
	entry := &ProviderEntry{Name: "openrouter", ModelSelector: NewModelSelector([]ModelInfo{{ID: "model-a"}}, "round_robin")}
	reg := NewProviderRegistry([]*ProviderEntry{entry}, zap.NewNop())

	id, _, providerUsed, client := reg.ResolveModelWithProvider("", "")
	if id != "model-a" || providerUsed != "openrouter" || client != nil {
		t.Fatalf("expected fallback to model-a/openrouter, got id=%q provider=%q client=%v", id, providerUsed, client)
	}
}
