# Hexglass Bug Hunt & Security Hardening Audit

Audit Date: 2026-12-01 (T-033) — updated 2026-12-02 (full surface map + F-1 fix)
Scope: `shared/`, `server/`, `client/`, `desktop/src-tauri/`, `scripts/`

## 0. 2026-12-02 Surface Map & F-1 Fix (T-060)
A full attack-surface map (Sunfire, 20 entry points: 17 HTTP, 2 Tauri IPC, 1 LCU job — all reviewed) is saved at `.sunfire/maps/20261202-021028-04f5cf/index.html` (record: `security-map.json`). Summary: 14 clean rows, 1 medium finding, 3 candidates, 2 open questions.

### F-1 (medium) — Local API had no Host/Origin enforcement — FIXED
- **Risk:** a webpage in the user's browser could reach `127.0.0.1:4180`. DNS rebinding (arbitrary `Host`) allowed reading all local personal data; blind cross-site POST/DELETE could overwrite/delete bookmarks, pollute the augment ledger, and poison the local stats DB via `POST /api/reconcile`. `wisp.require_string_body` accepts any content-type, so JSON bodies ride through as `text/plain`.
- **Fix:** `local_origin_allowed` guard in `server/src/web/router.gleam` ahead of routing: `Host` (when present) must be a loopback name:port; `Origin` (when present) must be an allowlisted local origin (`http(s)://localhost:1234`, `http(s)://127.0.0.1:1234`, loopback `:4180` names, `tauri://localhost`, `http(s)://tauri.localhost`). Non-browser callers (LCU watcher, curl smoke tests, test harness) send a loopback or absent `Host` and no `Origin`, so they are unaffected.
- **Tests:** `server/test/router_test.gleam` — `dns_rebinding_host_is_blocked_test`, `cross_site_origin_is_blocked_test`, `loopback_origin_is_allowed_test`, `non_browser_lcu_watcher_post_is_allowed_test`. **Live-verified:** forged Host → 403; forged Origin → 403; local Origin → reaches handler; no-Origin LCU POST → 200; smoke tests 12/12 pass.

### Candidates (tracked, not blocking)
1. **C-1** Group-sync shared secret travels in the request body and the verify endpoint is an unlimited oracle (`handlers.gleam:265`). HMAC-SHA256 + constant-time compare makes remote guessing impractical; prefer a locally-configured secret over a per-request one when group sync leaves the local machine.
2. **C-2** `POST /api/reconcile` ingests any well-formed Match-v1 payload without a provenance check; consider validating that ingested matches reference the configured local PUUID when live ingest ships.
3. **C-3** `docs/ARCHITECTURE.md` references `desktop/src-tauri/src/lcu_watcher.rs` which no longer exists (lockfile code lives in `lib.rs`). Documentation drift only.

## 1. Audit Summary
| Domain | Status | Evidence & Controls |
| :--- | :--- | :--- |
| **SQL Injection** | PASS | All user-supplied values across `explorer_sql.gleam`, `comps_sql.gleam`, `conditional_comps_sql.gleam`, `player_profile_sql.gleam`, `bookmarks_store.gleam`, and `augment_store.gleam` use parameterized SQLite `?` bindings (`sqlight.text` / `sqlight.int`). Only static whitelisted column expressions are interpolated. |
| **XSS & External URL Safety** | HARDENED | Lustre escapes all text nodes by default. Hardened `client/src/views/news_feed.gleam` with an explicit `https://` URL allowlist (`safe_https_url`) blocking `javascript:` / `data:` schemes, plus `rel="noopener noreferrer"` on `target="_blank"`. |
| **HTTP Security Headers** | HARDENED | Added `with_security_headers` to `server/src/web/router.gleam` setting `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, and `Cache-Control: no-store` on all API responses. |
| **Riot API Key Hygiene** | PASS | Key is read exclusively from `HEXGLASS_RIOT_KEY` environment variable in `server/src/ingest/riot_http.gleam`; `GET /api/status` returns only a boolean `riot_api_configured` and never echoes or logs secret values. |
| **Signed Group Sync (NDJSON)** | PASS | `server/src/sync/signed_sync.gleam` + `hexglass_crypto_ffi.erl` enforce HMAC-SHA256 verification using Erlang OTP constant-time `crypto:hash_equals/2`; empty secrets, wrong algorithms, or tampered payloads return HTTP `403`. |
| **Riot TOS & Rust Safety** | PASS | Zero `unsafe` blocks and zero process-memory or hook APIs (`ReadProcessMemory`, `OpenProcess`, `mach_vm_*`, `ptrace`) anywhere in `desktop/src-tauri/src/` (continuously enforced by `scripts/check_invariants.sh`). Pure-pixel OCR is strictly opt-in (`OCR: OFF` by default). |
| **Set 18 Legacy Data Purge** | PASS | Zero `TFT18` unit/augment identifiers remain in `shared/src/`, `server/src/`, `client/src/`, or `desktop/src-tauri/src/`; `seed.gleam` auto-upgrades any legacy local SQLite demo rows to Set 19 Patch `19.1`. |

## 2. Hardening Changes Applied in T-033
1. **`server/src/web/router.gleam`**: Added `with_security_headers/1` across all API routes.
2. **`client/src/views/news_feed.gleam`**: Added `safe_https_url/1` (`https://` scheme allowlist) + `rel="noopener noreferrer"` on external news links.
3. **Automated verification**: `scripts/check_invariants.sh`, `shared` Erlang+JS tests, `client` simulation tests, `server` unit tests (including `signed_sync_test.gleam`), and `scripts/smoke_test.sh`.
