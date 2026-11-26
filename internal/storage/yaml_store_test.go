package storage

import (
	"encoding/json"
	"testing"
)

func TestYAMLStoreListEmptyReturnsEmptySlice(t *testing.T) {
	store, err := NewYAMLStore(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}

	convs, err := store.List(Scope{TenantID: "tenant", UserID: "user"})
	if err != nil {
		t.Fatal(err)
	}
	if convs == nil {
		t.Fatal("expected empty slice, got nil")
	}
	if len(convs) != 0 {
		t.Fatalf("expected 0 conversations, got %d", len(convs))
	}

	body, err := json.Marshal(convs)
	if err != nil {
		t.Fatal(err)
	}
	if string(body) != "[]" {
		t.Fatalf("expected JSON [], got %s", body)
	}
}
