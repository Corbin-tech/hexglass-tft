# Hexglass Bug Hunt & Security Hardening Audit (T-033)

Audit Date: 2026-12-01  
Scope: `shared/`, `server/`, `client/`, `desktop/src-tauri/`, `scripts/`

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
