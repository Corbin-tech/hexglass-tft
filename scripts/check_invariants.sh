#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo ""
  echo "INVARIANT VIOLATION: $1"
  echo "  -> Fix: $2"
  echo "  -> Ref: $3"
  exit 1
}

echo "[1/7] Checking Riot compliance (zero memory-read APIs in desktop/)..."
if [ -d "desktop/src-tauri/src" ]; then
  if grep -rnE "ReadProcessMemory|WriteProcessMemory|OpenProcess|NtReadVirtualMemory|process_vm_readv|mach_vm_read|vm_read_overwrite|task_for_pid|SetWindowsHookEx|CreateRemoteThread|VirtualAllocEx|LoadLibrary" desktop/src-tauri/src/; then
    fail "Forbidden process-memory or hook API detected in desktop/." \
         "Remove all memory-read/hooking calls. Use official LCU lockfile polling or opt-in pixel OCR only." \
         "AGENTS.md (never read or hook game process memory)"
  fi
fi

echo "[2/7] Checking un-slop UI contract in client/src/..."
if [ -d "client/src" ]; then
  if grep -rnE "['\"](#[0-9a-fA-F]{3,8})['\"]|linear-gradient|radial-gradient|rounded-xl|rounded-2xl|rounded-3xl|rounded-full" client/src/; then
    fail "Raw hex color, CSS gradient, or oversized radius found inside Lustre source (client/src/)." \
         "Move visual tokens to client/priv/static/tokens.css & surface.css and use client/src/ui/primitives.gleam." \
         "client/priv/static/tokens.css & client/src/ui/primitives.gleam"
  fi
  # T-107: unquoted 6-digit hex and any radius above 4px also break rule #3.
  if grep -rnE "#[0-9a-fA-F]{6}\b" client/src/ --include="*.gleam"; then
    fail "Raw hex color found inside Gleam source (client/src/)." \
         "Use a token class from client/priv/static/tokens.css." \
         "client/priv/static/tokens.css & client/src/ui/primitives.gleam"
  fi
  if grep -rnE "border-radius:\s*([5-9]|[1-9][0-9]+)px" client/src/ client/priv/static/; then
    fail "border-radius above 4px found." \
         "Use var(--radius-xs) or var(--radius-sm) (max 4px)." \
         "client/priv/static/tokens.css & client/src/ui/primitives.gleam"
  fi
  if grep -rnE "attribute\.style\(" client/src/hexglass_client.gleam client/src/views/ 2>/dev/null; then
    fail "Inline attribute.style() detected in Lustre view layer." \
         "Use semantic .hg-* classes in client/priv/static/surface.css or closed primitives in client/src/ui/primitives.gleam." \
         "client/priv/static/tokens.css & client/src/ui/primitives.gleam"
  fi
fi

echo "[3/7] Checking CSS token discipline in client/priv/static/..."
if [ -d "client/priv/static" ]; then
  if grep -rnE "linear-gradient|radial-gradient" client/priv/static/*.css 2>/dev/null; then
    fail "CSS gradient detected in client/priv/static/*.css." \
         "Use flat obsidian/graphite surfaces with 1px hairline borders only." \
         "client/priv/static/tokens.css"
  fi
fi

echo "[4/7] Checking package dependency boundaries..."
# T-107: server/ and client/ may depend on sibling packages only via ../shared,
# and shared/ may depend on no sibling package at all.
for pkg in server client; do
  if [ -f "$pkg/gleam.toml" ] && grep -nE 'path *= *"\.\./' "$pkg/gleam.toml" | grep -vE 'path *= *"\.\./shared"'; then
    fail "$pkg/ depends on a sibling package other than shared/." \
         "Only shared/ may be a path dependency." \
         "AGENTS.md (shared/ has zero sibling deps)"
  fi
done
if [ -f "shared/gleam.toml" ] && grep -nE 'path *= *"\.\./' shared/gleam.toml; then
  fail "shared/ depends on a sibling package." "shared/ must have zero sibling deps." "AGENTS.md (shared/ has zero sibling deps)"
fi
if [ -d "shared/src" ]; then
  if grep -rnE "import (lustre|wisp|mist|sqlight)" shared/src/; then
    fail "shared/ imported a runtime-specific package (lustre/wisp/mist/sqlight)." \
         "Keep shared/ pure so it compiles identically on Erlang and JS targets." \
         "AGENTS.md (shared/ has zero sibling deps)"
  fi
fi

echo "[5/7] Checking Gleam formatting across existing packages..."
if command -v gleam >/dev/null 2>&1; then
  for pkg in shared server client; do
    if [ -f "$pkg/gleam.toml" ]; then
      (cd "$pkg" && gleam format --check) || fail \
        "Unformatted Gleam code in $pkg/." \
        "Run: make fmt" \
        "AGENTS.md (make fmt)"
    fi
  done
else
  echo "  (gleam binary not found in PATH — skipping gleam format --check)"
fi

echo "[6/7] Checking STATE.md presence..."
[ -f "STATE.md" ] || fail "Missing STATE.md handoff ledger." "Restore STATE.md at repo root." "STATE.md §Rules for this file"

echo "[7/7] Checking zero unsafe in desktop/src-tauri/src/..."
if [ -d "desktop/src-tauri/src" ]; then
  if grep -rnw "unsafe" desktop/src-tauri/src/ --include="*.rs"; then
    fail "unsafe block/fn/impl in desktop Rust code." \
         "Keep the Tauri shell safe Rust: use safe APIs only (comments must avoid the word too)." \
         "scripts/check_invariants.sh [7/7] (zero unsafe)"
  fi
fi

echo "All Hexglass invariants passed."
