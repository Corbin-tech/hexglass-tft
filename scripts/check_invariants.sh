#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo ""
  echo "INVARIANT VIOLATION: $1"
  echo "  -> Fix: $2"
  echo "  -> Ref: $3"
  exit 1
}

echo "[1/6] Checking Riot compliance (zero memory-read APIs in desktop/)..."
if [ -d "desktop/src-tauri/src" ]; then
  if grep -rnE "ReadProcessMemory|OpenProcess|NtReadVirtualMemory|process_vm_readv|mach_vm_read|SetWindowsHookEx" desktop/src-tauri/src/; then
    fail "Forbidden process-memory or hook API detected in desktop/." \
         "Remove all memory-read/hooking calls. Use official LCU lockfile polling or opt-in pixel OCR only." \
         "AGENTS.md §Hard Invariants #1 & docs/ARCHITECTURE.md §2B"
  fi
fi

echo "[2/6] Checking un-slop UI contract in client/src/..."
if [ -d "client/src" ]; then
  if grep -rnE "['\"](#[0-9a-fA-F]{3,8})['\"]|linear-gradient|radial-gradient|rounded-xl|rounded-2xl|rounded-3xl|rounded-full" client/src/; then
    fail "Raw hex color, CSS gradient, or oversized radius found inside Lustre source (client/src/)." \
         "Move visual tokens to client/priv/static/tokens.css & surface.css and use client/src/ui/primitives.gleam." \
         "docs/DESIGN_SYSTEM.md §Locked Rules #1-3"
  fi
  if grep -rnE "attribute\.style\(" client/src/hexglass_client.gleam client/src/views/ 2>/dev/null; then
    fail "Inline attribute.style() detected in Lustre view layer." \
         "Use semantic .hg-* classes in client/priv/static/surface.css or closed primitives in client/src/ui/primitives.gleam." \
         "docs/DESIGN_SYSTEM.md §Locked Rules #1-3"
  fi
fi

echo "[3/6] Checking CSS token discipline in client/priv/static/..."
if [ -d "client/priv/static" ]; then
  if grep -rnE "linear-gradient|radial-gradient" client/priv/static/*.css 2>/dev/null; then
    fail "CSS gradient detected in client/priv/static/*.css." \
         "Use flat obsidian/graphite surfaces with 1px hairline borders only." \
         "docs/DESIGN_SYSTEM.md §Locked Rules #3"
  fi
fi

echo "[4/6] Checking package dependency boundaries..."
if [ -d "shared/src" ]; then
  if grep -rnE "import (lustre|wisp|mist|sqlight)" shared/src/; then
    fail "shared/ imported a runtime-specific package (lustre/wisp/mist/sqlight)." \
         "Keep shared/ pure so it compiles identically on Erlang and JS targets." \
         "docs/ARCHITECTURE.md §1"
  fi
fi

echo "[5/6] Checking Gleam formatting across existing packages..."
if command -v gleam >/dev/null 2>&1; then
  for pkg in shared server client; do
    if [ -f "$pkg/gleam.toml" ]; then
      (cd "$pkg" && gleam format --check) || fail \
        "Unformatted Gleam code in $pkg/." \
        "Run: make fmt" \
        "AGENTS.md §Commands"
    fi
  done
else
  echo "  (gleam binary not found in PATH — skipping gleam format --check)"
fi

echo "[6/6] Checking STATE.md presence..."
[ -f "STATE.md" ] || fail "Missing STATE.md handoff ledger." "Restore STATE.md at repo root." "AGENTS.md §Execution Loop"

echo "All Hexglass invariants passed."
