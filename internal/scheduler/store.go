package scheduler

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"

	"promptd/internal/storage"

	"gopkg.in/yaml.v3"
)

var ErrNotFound = errors.New("not found")

// errInvalidPathID is returned when a client-supplied id would escape the
// caller's storage directory. Load and delete map it to ErrNotFound.
var errInvalidPathID = errors.New("invalid path id")

type Store struct {
	root string
	mu   sync.RWMutex
}

func NewStore(root string) (*Store, error) {
	if err := os.MkdirAll(root, 0o755); err != nil {
		return nil, err
	}
	return &Store{root: root}, nil
}

func (s *Store) scopeSchedulesDir(scope storage.Scope) string {
	return filepath.Join(s.root, "tenants", scope.TenantID, "users", scope.UserID, "schedules")
}

func (s *Store) ensureScope(scope storage.Scope) error {
	dir, err := s.schedulesDir(scope)
	if err != nil {
		return err
	}
	execDir := filepath.Join(dir, "executions")
	if !storage.PathWithin(execDir, dir) {
		return fmt.Errorf("invalid storage scope")
	}
	for _, path := range []string{dir, execDir} {
		if err := os.MkdirAll(path, 0o755); err != nil {
			return err
		}
	}
	return nil
}

func (s *Store) schedulesDir(scope storage.Scope) (string, error) {
	dir := s.scopeSchedulesDir(scope)
	if !storage.PathWithin(dir, s.root) {
		return "", fmt.Errorf("invalid storage scope")
	}
	return dir, nil
}

func (s *Store) scheduleFile(scope storage.Scope, id string) (string, error) {
	dir, err := s.schedulesDir(scope)
	if err != nil {
		return "", err
	}
	if !storage.ValidPathID(id) {
		return "", errInvalidPathID
	}
	path := filepath.Join(dir, id+".yaml")
	if !storage.PathWithin(path, dir) {
		return "", errInvalidPathID
	}
	return path, nil
}

func (s *Store) executionDirectory(scope storage.Scope, scheduleID string) (string, error) {
	dir, err := s.schedulesDir(scope)
	if err != nil {
		return "", err
	}
	if !storage.ValidPathID(scheduleID) {
		return "", errInvalidPathID
	}
	path := filepath.Join(dir, "executions", scheduleID)
	if !storage.PathWithin(path, dir) {
		return "", errInvalidPathID
	}
	return path, nil
}

func (s *Store) SaveSchedule(scope storage.Scope, sc *Schedule) error {
	if sc == nil {
		return fmt.Errorf("schedule is required")
	}
	if err := s.ensureScope(scope); err != nil {
		return err
	}
	path, err := s.scheduleFile(scope, sc.ID)
	if err != nil {
		return err
	}
	sc.TenantID = scope.TenantID
	sc.UserID = scope.UserID
	s.mu.Lock()
	defer s.mu.Unlock()
	data, err := yaml.Marshal(sc)
	if err != nil {
		return fmt.Errorf("marshal schedule: %w", err)
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("write schedule: %w", err)
	}
	return os.Rename(tmp, path)
}

func readSchedule(path string) (*Schedule, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, ErrNotFound
		}
		return nil, fmt.Errorf("read schedule: %w", err)
	}
	var sc Schedule
	if err := yaml.Unmarshal(data, &sc); err != nil {
		return nil, fmt.Errorf("unmarshal schedule: %w", err)
	}
	return &sc, nil
}

func (s *Store) LoadSchedule(scope storage.Scope, id string) (*Schedule, error) {
	path, err := s.scheduleFile(scope, id)
	if errors.Is(err, errInvalidPathID) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	s.mu.RLock()
	defer s.mu.RUnlock()
	return readSchedule(path)
}

func (s *Store) ListSchedules(scope storage.Scope) ([]*Schedule, error) {
	if err := s.ensureScope(scope); err != nil {
		return nil, err
	}
	dir, err := s.schedulesDir(scope)
	if err != nil {
		return nil, err
	}
	s.mu.RLock()
	defer s.mu.RUnlock()
	entries, err := os.ReadDir(dir)
	if err != nil {
		return nil, fmt.Errorf("read schedules dir: %w", err)
	}
	list := make([]*Schedule, 0)
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".yaml") {
			continue
		}
		// Read the file directly. LoadSchedule takes the same lock, and a
		// second read lock deadlocks when a writer is already waiting.
		sc, err := readSchedule(filepath.Join(dir, e.Name()))
		if err != nil {
			continue
		}
		list = append(list, sc)
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].CreatedAt.After(list[j].CreatedAt)
	})
	return list, nil
}

func (s *Store) ListAllSchedules() ([]*Schedule, error) {
	var list []*Schedule
	root := filepath.Join(s.root, "tenants")
	err := filepath.WalkDir(root, func(path string, d os.DirEntry, err error) error {
		if err != nil {
			return nil
		}
		if d.IsDir() || filepath.Ext(path) != ".yaml" || strings.Contains(path, string(filepath.Separator)+"executions"+string(filepath.Separator)) {
			return nil
		}
		data, err := os.ReadFile(path)
		if err != nil {
			return nil
		}
		var sc Schedule
		if err := yaml.Unmarshal(data, &sc); err != nil {
			return nil
		}
		list = append(list, &sc)
		return nil
	})
	if err != nil && !os.IsNotExist(err) {
		return nil, err
	}
	return list, nil
}

func (s *Store) DeleteSchedule(scope storage.Scope, id string) error {
	path, err := s.scheduleFile(scope, id)
	if errors.Is(err, errInvalidPathID) {
		return ErrNotFound
	}
	if err != nil {
		return err
	}
	execDir, execErr := s.executionDirectory(scope, id)
	s.mu.Lock()
	defer s.mu.Unlock()
	if err := os.Remove(path); err != nil {
		if os.IsNotExist(err) {
			return ErrNotFound
		}
		return fmt.Errorf("delete schedule: %w", err)
	}
	if execErr == nil {
		_ = os.RemoveAll(execDir)
	}
	return nil
}

func (s *Store) SaveExecution(scope storage.Scope, exec *Execution, retainHistory int) error {
	if exec == nil || !storage.ValidPathID(exec.ID) {
		return fmt.Errorf("invalid execution id")
	}
	if err := s.ensureScope(scope); err != nil {
		return err
	}
	dir, err := s.executionDirectory(scope, exec.ScheduleID)
	if err != nil {
		return err
	}
	exec.TenantID = scope.TenantID
	exec.UserID = scope.UserID
	s.mu.Lock()
	defer s.mu.Unlock()
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("create execution dir: %w", err)
	}
	ts := exec.TriggeredAt.UTC().Format("20060102-150405")
	path := filepath.Join(dir, ts+"-"+exec.ID+".yaml")
	if !storage.PathWithin(path, dir) {
		return fmt.Errorf("invalid execution id")
	}
	data, err := yaml.Marshal(exec)
	if err != nil {
		return fmt.Errorf("marshal execution: %w", err)
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("write execution: %w", err)
	}
	if err := os.Rename(tmp, path); err != nil {
		return fmt.Errorf("rename execution: %w", err)
	}
	if retainHistory > 0 {
		s.pruneExecutions(dir, retainHistory)
	}
	return nil
}

func (s *Store) pruneExecutions(dir string, keep int) {
	entries, _ := os.ReadDir(dir)
	var files []string
	for _, e := range entries {
		if !e.IsDir() && strings.HasSuffix(e.Name(), ".yaml") {
			files = append(files, e.Name())
		}
	}
	sort.Strings(files)
	for len(files) > keep {
		_ = os.Remove(filepath.Join(dir, files[0]))
		files = files[1:]
	}
}

func (s *Store) ListExecutions(scope storage.Scope, scheduleID string) ([]*Execution, error) {
	dir, err := s.executionDirectory(scope, scheduleID)
	if errors.Is(err, errInvalidPathID) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	s.mu.RLock()
	defer s.mu.RUnlock()
	entries, err := os.ReadDir(dir)
	if err != nil {
		if os.IsNotExist(err) {
			return []*Execution{}, nil
		}
		return nil, fmt.Errorf("read execution dir: %w", err)
	}
	list := make([]*Execution, 0)
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".yaml") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(dir, e.Name()))
		if err != nil {
			continue
		}
		var exec Execution
		if err := yaml.Unmarshal(data, &exec); err != nil {
			continue
		}
		list = append(list, &exec)
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].TriggeredAt.After(list[j].TriggeredAt)
	})
	return list, nil
}

func (s *Store) DeleteExecution(scope storage.Scope, scheduleID, execID string) error {
	if !storage.ValidPathID(execID) {
		return ErrNotFound
	}
	dir, err := s.executionDirectory(scope, scheduleID)
	if errors.Is(err, errInvalidPathID) {
		return ErrNotFound
	}
	if err != nil {
		return err
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	entries, err := os.ReadDir(dir)
	if err != nil {
		if os.IsNotExist(err) {
			return ErrNotFound
		}
		return fmt.Errorf("read execution dir: %w", err)
	}
	for _, e := range entries {
		id, ok := storage.TimestampedFileID(e.Name())
		if ok && id == execID {
			return os.Remove(filepath.Join(dir, e.Name()))
		}
	}
	return ErrNotFound
}
