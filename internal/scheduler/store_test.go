package scheduler

import (
	"errors"
	"os"
	"path/filepath"
	"testing"
	"time"

	"promptd/internal/storage"
)

func TestListSchedulesReadsSavedSchedule(t *testing.T) {
	store, err := NewStore(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	scope := storage.Scope{TenantID: "tenant", UserID: "user"}
	if err := store.SaveSchedule(scope, &Schedule{
		ID:        "sched-1",
		Name:      "daily",
		CreatedAt: time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC),
	}); err != nil {
		t.Fatal(err)
	}

	list, err := store.ListSchedules(scope)
	if err != nil {
		t.Fatal(err)
	}
	if len(list) != 1 || list[0].ID != "sched-1" {
		t.Fatalf("list = %+v", list)
	}
}

func TestScheduleStoreRejectsPathEscape(t *testing.T) {
	parent := t.TempDir()
	root := filepath.Join(parent, "data")
	store, err := NewStore(root)
	if err != nil {
		t.Fatal(err)
	}
	scope := storage.Scope{TenantID: "tenant", UserID: "user"}

	_, err = store.LoadSchedule(scope, "../secret")
	if !errors.Is(err, ErrNotFound) {
		t.Fatalf("load escape: %v", err)
	}
	if err := store.SaveSchedule(scope, &Schedule{ID: "../secret", Name: "x"}); err == nil {
		t.Fatal("expected save to reject a path escape")
	}
	if err := store.SaveSchedule(storage.Scope{TenantID: "../..", UserID: "user"}, &Schedule{ID: "ok", Name: "x"}); err == nil {
		t.Fatal("expected save to reject a scope escape")
	}
	outside := filepath.Join(parent, "users", "user", "schedules", "ok.yaml")
	if _, statErr := os.Stat(outside); !errors.Is(statErr, os.ErrNotExist) {
		t.Fatalf("scope escape wrote %s: %v", outside, statErr)
	}
}

func TestDeleteExecutionDoesNotRemoveSuffixID(t *testing.T) {
	store, err := NewStore(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	scope := storage.Scope{TenantID: "tenant", UserID: "user"}
	base := time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)
	for _, id := range []string{"abc", "xx-abc"} {
		if err := store.SaveExecution(scope, &Execution{
			ID:          id,
			ScheduleID:  "sched-1",
			TriggeredAt: base,
			Status:      ExecutionStatusSuccess,
		}, 0); err != nil {
			t.Fatal(err)
		}
		base = base.Add(time.Second)
	}

	if err := store.DeleteExecution(scope, "sched-1", "abc"); err != nil {
		t.Fatal(err)
	}
	remaining, err := store.ListExecutions(scope, "sched-1")
	if err != nil {
		t.Fatal(err)
	}
	if len(remaining) != 1 || remaining[0].ID != "xx-abc" {
		t.Fatalf("remaining = %+v", remaining)
	}
}
