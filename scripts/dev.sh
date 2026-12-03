#!/usr/bin/env bash
# Hexglass local-first dev launcher: sources .env (if present), starts the
# API server and the Lustre dev client, and forwards Ctrl-C to both.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

echo "[hexglass] dev client on http://localhost:1234 (proxies /api -> API server)"
(cd server && gleam run) &
SERVER_PID=$!
(cd client && gleam run -m lustre/dev start) &
CLIENT_PID=$!

cleanup() {
  kill "$SERVER_PID" "$CLIENT_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM
wait
