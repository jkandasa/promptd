package storage

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"testing"
	"time"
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

func TestYAMLStoreListDoesNotConfuseSuffixIDs(t *testing.T) {
	store, err := NewYAMLStore(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	scope := Scope{TenantID: "tenant", UserID: "user"}
	created := time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)
	for _, id := range []string{"project-notes", "notes"} {
		if err := store.Save(scope, &Conversation{ID: id, Title: id, CreatedAt: created}); err != nil {
			t.Fatal(err)
		}
	}

	notes, err := store.Load(scope, "notes")
	if err != nil {
		t.Fatal(err)
	}
	if notes.Title != "notes" {
		t.Fatalf("loaded title %q", notes.Title)
	}
	project, err := store.Load(scope, "project-notes")
	if err != nil {
		t.Fatal(err)
	}
	if project.Title != "project-notes" {
		t.Fatalf("loaded title %q", project.Title)
	}

	listed, err := store.List(scope)
	if err != nil {
		t.Fatal(err)
	}
	if len(listed) != 2 {
		t.Fatalf("expected 2 conversations, got %d", len(listed))
	}
}

func TestYAMLStoreSaveRejectsPathEscape(t *testing.T) {
	parent := t.TempDir()
	root := filepath.Join(parent, "data")
	store, err := NewYAMLStore(root)
	if err != nil {
		t.Fatal(err)
	}
	scope := Scope{TenantID: "tenant", UserID: "user"}
	created := time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)

	if err := store.Save(scope, &Conversation{ID: "../escaped", CreatedAt: created}); err == nil {
		t.Fatal("expected invalid conversation id error")
	}
	escaped := filepath.Join(root, "tenants", "tenant", "users", "escaped.yaml")
	if _, err := os.Stat(escaped); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("path escape wrote %s: %v", escaped, err)
	}

	outsideScope := Scope{TenantID: "../..", UserID: "user"}
	if err := store.Save(outsideScope, &Conversation{ID: "ok", CreatedAt: created}); err == nil {
		t.Fatal("expected invalid storage scope error")
	}
	outside := filepath.Join(parent, "users", "user", "conversations")
	if _, err := os.Stat(outside); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("scope escape wrote %s: %v", outside, err)
	}
}
