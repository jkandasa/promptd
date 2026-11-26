package storage

import (
	"path/filepath"
	"strings"
	"time"
)

const timestampLayout = "20060102-150405"

// ValidPathID reports whether id is safe to use as one filename segment.
// Empty values, path separators, and parent-directory names are rejected.
func ValidPathID(id string) bool {
	if id == "" || len(id) > 200 {
		return false
	}
	if id == "." || id == ".." {
		return false
	}
	return !strings.ContainsAny(id, "/\\\x00")
}

// PathWithin reports whether path is strictly inside dir after cleaning both.
func PathWithin(path, dir string) bool {
	rel, err := filepath.Rel(filepath.Clean(dir), filepath.Clean(path))
	if err != nil || rel == "." {
		return false
	}
	return rel != ".." && !strings.HasPrefix(rel, ".."+string(filepath.Separator))
}

// TimestampedFileID extracts the id from "<20060102-150405>-<id>.yaml".
// The timestamp prefix is required so an id that is a suffix of another id
// cannot match that other file.
func TimestampedFileID(name string) (string, bool) {
	if !strings.HasSuffix(name, ".yaml") {
		return "", false
	}
	stem := strings.TrimSuffix(name, ".yaml")
	if len(stem) <= len(timestampLayout)+1 || stem[len(timestampLayout)] != '-' {
		return "", false
	}
	if _, err := time.Parse(timestampLayout, stem[:len(timestampLayout)]); err != nil {
		return "", false
	}
	id := stem[len(timestampLayout)+1:]
	if !ValidPathID(id) {
		return "", false
	}
	return id, true
}
