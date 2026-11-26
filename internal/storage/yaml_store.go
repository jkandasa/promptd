// Package storage provides YAML-backed conversation persistence.
package storage

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"

	"gopkg.in/yaml.v3"
)

type YAMLStore struct {
	root string
	mu   sync.RWMutex
}

func NewYAMLStore(root string) (*YAMLStore, error) {
	if err := os.MkdirAll(root, 0o755); err != nil {
		return nil, err
	}
	return &YAMLStore{root: root}, nil
}

func (s *YAMLStore) scopeDir(scope Scope) string {
	return filepath.Join(s.root, "tenants", scope.TenantID, "users", scope.UserID, "conversations")
}

func (s *YAMLStore) safeScopeDir(scope Scope) (string, error) {
	dir := s.scopeDir(scope)
	if !PathWithin(dir, s.root) {
		return "", fmt.Errorf("invalid storage scope")
	}
	return dir, nil
}

func (s *YAMLStore) ensureScopeDir(scope Scope) (string, error) {
	dir, err := s.safeScopeDir(scope)
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return "", err
	}
	return dir, nil
}

func filename(c *Conversation) string {
	return c.CreatedAt.UTC().Format(timestampLayout) + "-" + c.ID
}

func (s *YAMLStore) findFiles(dir, id string) []string {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return nil
	}
	var matches []string
	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		got, ok := TimestampedFileID(e.Name())
		if ok && got == id {
			matches = append(matches, filepath.Join(dir, e.Name()))
		}
	}
	sort.Sort(sort.Reverse(sort.StringSlice(matches)))
	return matches
}

func (s *YAMLStore) Save(scope Scope, c *Conversation) error {
	if c == nil || !ValidPathID(c.ID) {
		return fmt.Errorf("invalid conversation id")
	}
	dir, err := s.ensureScopeDir(scope)
	if err != nil {
		return err
	}
	target := filepath.Join(dir, filename(c)+".yaml")
	if !PathWithin(target, dir) {
		return fmt.Errorf("invalid conversation id")
	}
	c.TenantID = scope.TenantID
	c.UserID = scope.UserID
	data, err := yaml.Marshal(c)
	if err != nil {
		return err
	}
	tmp := target + ".tmp"

	s.mu.Lock()
	defer s.mu.Unlock()
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return err
	}
	if err := os.Rename(tmp, target); err != nil {
		return err
	}
	for _, existing := range s.findFiles(dir, c.ID) {
		if existing == target {
			continue
		}
		if err := os.Remove(existing); err != nil && !errors.Is(err, os.ErrNotExist) {
			return err
		}
	}
	return nil
}

func (s *YAMLStore) Load(scope Scope, id string) (*Conversation, error) {
	if !ValidPathID(id) {
		return nil, ErrNotFound
	}
	dir, err := s.safeScopeDir(scope)
	if err != nil {
		return nil, err
	}
	s.mu.RLock()
	paths := s.findFiles(dir, id)
	s.mu.RUnlock()
	if len(paths) == 0 {
		return nil, ErrNotFound
	}
	var firstErr error
	for _, path := range paths {
		data, err := os.ReadFile(path)
		if err != nil {
			if errors.Is(err, os.ErrNotExist) {
				continue
			}
			if firstErr == nil {
				firstErr = err
			}
			continue
		}
		var c Conversation
		if err := yaml.Unmarshal(data, &c); err != nil {
			if firstErr == nil {
				firstErr = errors.New(path + ": " + err.Error())
			}
			continue
		}
		if c.TenantID != "" && c.TenantID != scope.TenantID {
			continue
		}
		if c.UserID != "" && c.UserID != scope.UserID {
			continue
		}
		return &c, nil
	}
	if firstErr != nil {
		return nil, firstErr
	}
	return nil, ErrNotFound
}

func (s *YAMLStore) List(scope Scope) ([]*Conversation, error) {
	dir, err := s.ensureScopeDir(scope)
	if err != nil {
		return nil, err
	}
	s.mu.RLock()
	entries, err := os.ReadDir(dir)
	s.mu.RUnlock()
	if err != nil {
		return nil, err
	}
	convs := make([]*Conversation, 0)
	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		id, ok := TimestampedFileID(e.Name())
		if !ok {
			continue
		}
		c, err := s.Load(scope, id)
		if errors.Is(err, ErrNotFound) {
			continue
		}
		if err != nil {
			return nil, err
		}
		convs = append(convs, &Conversation{
			TenantID:                  c.TenantID,
			UserID:                    c.UserID,
			ID:                        c.ID,
			Title:                     c.Title,
			Mode:                      c.Mode,
			Model:                     c.Model,
			Provider:                  c.Provider,
			SystemPrompt:              c.SystemPrompt,
			Params:                    c.Params,
			Pinned:                    c.Pinned,
			CompactedThroughMessageID: c.CompactedThroughMessageID,
			CompactSummaryMessageID:   c.CompactSummaryMessageID,
			CreatedAt:                 c.CreatedAt,
			UpdatedAt:                 c.UpdatedAt,
		})
	}
	sort.Slice(convs, func(i, j int) bool {
		return convs[i].UpdatedAt.After(convs[j].UpdatedAt)
	})
	return convs, nil
}

func (s *YAMLStore) Delete(scope Scope, id string) error {
	if !ValidPathID(id) {
		return ErrNotFound
	}
	dir, err := s.safeScopeDir(scope)
	if err != nil {
		return err
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	paths := s.findFiles(dir, id)
	if len(paths) == 0 {
		return ErrNotFound
	}
	var firstErr error
	for _, path := range paths {
		if err := os.Remove(path); err != nil && !errors.Is(err, os.ErrNotExist) && firstErr == nil {
			firstErr = err
		}
	}
	return firstErr
}

func (s *YAMLStore) PurgeTraces(cutoff time.Time) error {
	root := filepath.Join(s.root, "tenants")
	var paths []string
	err := filepath.WalkDir(root, func(path string, d os.DirEntry, walkErr error) error {
		if walkErr != nil || d == nil || d.IsDir() || !strings.HasSuffix(d.Name(), ".yaml") {
			return nil
		}
		if !PathWithin(path, root) {
			return nil
		}
		paths = append(paths, path)
		return nil
	})
	if err != nil && !os.IsNotExist(err) {
		return err
	}
	for _, path := range paths {
		s.purgeTraceFile(path, cutoff)
	}
	return nil
}

// purgeTraceFile rewrites one conversation while holding the store lock so a
// concurrent Save cannot interleave with the trace strip.
func (s *YAMLStore) purgeTraceFile(path string, cutoff time.Time) {
	s.mu.Lock()
	defer s.mu.Unlock()
	data, err := os.ReadFile(path)
	if err != nil {
		return
	}
	var c Conversation
	if err := yaml.Unmarshal(data, &c); err != nil {
		return
	}
	changed := false
	for i := range c.Messages {
		if len(c.Messages[i].Trace) > 0 && c.Messages[i].SentAt.Before(cutoff) {
			c.Messages[i].Trace = nil
			changed = true
		}
	}
	if !changed {
		return
	}
	updated, err := yaml.Marshal(&c)
	if err != nil {
		return
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, updated, 0o644); err != nil {
		return
	}
	_ = os.Rename(tmp, path)
}
