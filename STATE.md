# Hexglass State Ledger

Updated: 2026-12-02 · Active milestone: **Phase 16 — Sitewide Audit Remediation** (`docs/ROADMAP.md`, audit in `docs/AUDIT_SITEWIDE_2026-12-02.md`)
History: `docs/history/STATE_ARCHIVE.md` (dated log) · `docs/history/ROADMAP_ARCHIVE.md` (phases 0–15). Do not read them unless you need history.

## Rules for this file
- Keep it short. Each finished task adds **≤ 6 lines** under "Recent", and the oldest Recent entry moves to the archive once there are more than 8.
- The queue below is the execution order. Read only the task's block in `docs/ROADMAP.md` (`grep -n "#### T-0NN"`).

## Queue (execution order)
Phase 16 is complete apart from the items below that need the user.
1. Backlog T-130..T-138 (identity flows, SQLite hardening, statistics engine). Not started.

## Blocked (needs the user)
- T-114 commit slices: the working tree holds all Phase 16 work, uncommitted (commits need the user's OK).
- T-102 desktop LCU runtime: needs a new Rust HTTP dependency (ask first).
- T-106 in-game augment popup vs Hard Invariant #1: decision.
- T-116 client split: Gleam cannot re-export constructors, and 18 test files import Msg/Model/ViewMode from hexglass_client. Choose helpers-only or a full test-import migration.

## Environment facts
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus 8 live-synced public rows.

## Recent
- **Phase 16 run (2026-12-02/03)**: DONE T-090..T-101, T-103..T-105, T-107..T-113, T-115, T-117..T-121, plus T-114's code part. The details are in each ROADMAP task's Result line. Live checks: the profile resolves real Riot IDs and ranks; the background sync gives 202/409/status; demo rows are isolated per scope; the ladder is cached and honest (apex still empty at set launch).
- **Dev servers**: the API (:4180, with the key) and the Lustre client (:1234) are running from the agent session. `make dev` no longer owns them.
- **Gate at last update**: `make check` PASS (invariants 6/6, shared 27+27, server 108, client 82, cargo check).
