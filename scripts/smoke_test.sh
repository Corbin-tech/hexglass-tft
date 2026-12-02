#!/usr/bin/env bash
set -euo pipefail

# End-to-end API smoke test for a running Hexglass local server.
# Usage: bash scripts/smoke_test.sh [BASE_URL]

BASE_URL="${1:-http://localhost:4180}"
PASS=0
FAIL=0

check_get() {
  local name="$1"
  local path="$2"
  local expected="$3"
  local body
  if body="$(curl -fsS --max-time 5 "${BASE_URL}${path}")"; then
    if echo "$body" | grep -q "$expected"; then
      echo "PASS  GET ${path} (${name})"
      PASS=$((PASS + 1))
    else
      echo "FAIL  GET ${path} (${name}) — missing expected token: ${expected}"
      FAIL=$((FAIL + 1))
    fi
  else
    echo "FAIL  GET ${path} (${name}) — request failed"
    FAIL=$((FAIL + 1))
  fi
}

echo "Running Hexglass API smoke tests against ${BASE_URL}..."
check_get "health" "/api/health" '"status":"ok"'
check_get "status" "/api/status" '"active_patch":"19.1"'
check_get "comps" "/api/comps" '"comps":'
check_get "comp guide" "/api/comps/guide?comp_id=flex" '"archetype":'
check_get "conditional comps" "/api/comps/conditional" '"baseline_avg_place":'
check_get "leaderboard" "/api/leaderboard?region=ALL" '"entries":'
check_get "news feed" "/api/news" '"items":'
check_get "player profile" "/api/player?riot_id=HexPlayer%23NA1&region=NA1" '"summary":'
check_get "metadata" "/api/metadata" '"units":'
check_get "bookmarks" "/api/bookmarks" '\['

# POST /api/explorer smoke check
if curl -fsS --max-time 5 -X POST "${BASE_URL}/api/explorer" \
  -H 'Content-Type: application/json' \
  -d '{"patch":null,"rank_floor":"all","scope":"local_personal","filters":[],"pivot":{"kind":"unit"},"min_sample":1,"sort_by":"avg_place"}' \
  | grep -q '"baseline_games":'; then
  echo "PASS  POST /api/explorer"
  PASS=$((PASS + 1))
else
  echo "FAIL  POST /api/explorer"
  FAIL=$((FAIL + 1))
fi

# POST /api/group/verify-sync must reject tampered signature with HTTP 403
HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 -X POST "${BASE_URL}/api/group/verify-sync" \
  -H 'Content-Type: application/json' \
  -d '{"group_id":"HG-S19-TOUR","secret":"test","algorithm":"HMAC-SHA256","signature_hex":"deadbeef","ndjson_payload":"{}"}' || echo "000")"
if [[ "$HTTP_CODE" == "403" ]]; then
  echo "PASS  POST /api/group/verify-sync (rejects invalid HMAC with 403)"
  PASS=$((PASS + 1))
else
  echo "FAIL  POST /api/group/verify-sync (expected 403, got ${HTTP_CODE})"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "Smoke test summary: ${PASS} passed, ${FAIL} failed."
[[ "$FAIL" -eq 0 ]]
