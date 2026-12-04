# Hexglass State Ledger

Updated: 2026-12-04 · Active milestone: **Phase 17 done (T-144 on hold); Backlog next** (`docs/ROADMAP.md`; audit: `docs/AUDIT_SITEWIDE_2026-12-03.md`)
History: `docs/history/` (`STATE_ARCHIVE.md`, `ROADMAP_ARCHIVE.md`, old audits in `audits/`). Do not read it unless you need history.

## Rules for this file
- Keep it short. Each finished task adds **≤ 3 lines** under "Recent". When Recent has more than 8 entries, move the oldest to `docs/history/STATE_ARCHIVE.md`.
- The queue below is the execution order. Read only the task's block in `docs/ROADMAP.md` (`grep -n "#### T-1NN" docs/ROADMAP.md`).
- Do not record running dev servers here: they do not outlive a session.

## Queue (execution order)
1. Phase 17 is DONE except T-144 (on hold). Backlog: T-130 DONE; next T-131 (identity connect flows), then T-132..T-138. Read only the task's block.

## Blocked (needs the user)
- **T-144** (hotkeys): on hold by the user's request (2026-12-04). Do not start it.

## Environment facts
- Desktop: `HEXGLASS_LOCKFILE` overrides the League lockfile path (default Windows/macOS install).
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus live `public_riot` rows (209 matches on 2026-12-03). It is git-ignored.

## Recent
- **T-132** (DONE 2026-12-04): SQLite hardening: checksummed migration ladder, per-connection pragmas, cache.db split, integrity gate, pre-migration + weekly backups.
- **T-131** (DONE 2026-12-04): connect flows: /api/identity/connect (lcu/dev_key/manual), icon-challenge verify, LCU current-summoner offer, CONNECTED ACCOUNTS UI.
- **T-130** (DONE 2026-12-04): local profiles + connected accounts, user_version migrations (v2), owner scoping; /api/player lookup ≠ login.
- **T-154** (DONE 2026-12-04): queue-honest scoping: Hyper Roll mode, queue chips on explorer/comps/profile, empty states, ladder ranked chip.
- **T-153** (DONE 2026-12-04): #/trust page: compliance posture, stats method, dated feature matrix.
- **T-152** (DONE 2026-12-04): LATEST MATCH RECAP card on the profile with RULE/HEURISTIC leaks (shared match_recap).
- **T-151** (DONE 2026-12-04): collab boards share as #/collab?code=HC1|… links with COPY SHARE LINK.
- **T-150** (DONE 2026-12-04): comp deep links (#/comps?comp=…&scope=…) and COPY LINK on the comp detail.
- **T-149** (DONE 2026-12-04): Explorer views are URLs (HG2 code in #/explorer?code=…), with COPY CODE/LINK.
- **Gate at last update** (2026-12-04, branch `backlog-t130-local-profiles`): `make check` PASS — invariants 6/6, shared 43+43, server 155, client 161, cargo check.
