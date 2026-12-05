# Hexglass State Ledger

Updated: 2026-12-04 · Active milestone: **Phase 17 done (T-144 on hold); Backlog next** (`docs/ROADMAP.md`; latest review: `docs/REVIEW_PRELAUNCH_2026-12-04.md`)
History: use `git log`. The repo keeps no archive files.

## Rules for this file
- Keep it short. Each finished task adds **≤ 3 lines** under "Recent". When Recent has more than 8 entries, delete the oldest.
- The queue below is the execution order. Read only the task's block in `docs/ROADMAP.md` (`grep -n "#### T-1NN" docs/ROADMAP.md`).
- Do not record running dev servers here: they do not outlive a session.

## Queue (execution order)
1. Phase 17 is DONE except T-144 (on hold). Backlog: T-130..T-133 DONE. T-134 PARTIAL: Wilson intervals landed (Phase 16 `a8112ca` + trust page `08e2028`); remaining BH chips + MDE-aware labels, then T-135..T-138. Read only the task's block.

## Blocked (needs the user)
- **T-144** (hotkeys): on hold by the user's request (2026-12-04). Do not start it.

## Environment facts
- Desktop: `HEXGLASS_LOCKFILE` overrides the League lockfile path (default Windows/macOS install).
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus live `public_riot` rows (209 matches on 2026-12-03). It is git-ignored.

## Recent
- **Pasted dev key + icon challenge removed** (DONE 2026-12-04): the profile page no longer takes a Riot dev key (no keychain, no `keyring`, no `dev_key` field on `/api/identity/connect`); `/api/identity/verify-icon` is gone. Connect uses only `HEXGLASS_RIOT_KEY`. Migration v7 relabels icon-verified accounts as `dev_key` and drops `icon_challenges`.
- **Brand system refresh** (DONE 2026-12-04): current [identity](docs/BRAND_IDENTITY.md), [research](docs/BRAND_RESEARCH.md), and [design system](docs/DESIGN_SYSTEM.md) replace the pruned versions. Home and metadata now describe player tasks in plain language.
- **wisp 2.2.2 + mist 6 + stdlib <2.0** (DONE 2026-12-04): closes CVE-2026-32145 (wisp multipart size-limit DoS, fixed in 2.2.2); server now matches the client's stdlib 1.x. JSON responses take `String` (`json.to_string`); tests use `server/test/http_testing.gleam` (wisp 1.x `testing` signatures on `wisp/simulate`, no default `host` header). Finished roadmap blocks, the copied Blitz article and the release body's CHANGELOG reference removed.
- **Instruction-set ablation prune** (DONE 2026-12-04): 3 conditions × 3 blinded replicates scored equal (all 7/7 objective; craft medians A=3.0/B=2.5/C=3.0) → minimal root `AGENTS.md` applied per pre-registered rule; 4 package `AGENTS.md` deleted; 9 never-opened instruction docs removed. Follow-up prune: `docs/history/`, the superseded 2026-12-03 audit and 3 unreferenced research docs removed (git keeps them).
- **News pub dates + unknown-route notice** (DONE 2026-12-04): `NewsItem.pub_date` (ISO, backward-compatible codec decode) → real 2026 curated dates → per-item RFC-822 `<pubDate>` in `/rss.xml`; unknown hash routes now show "Unknown route — opened Home" via the existing status notice, cleared on next navigation.
- **Pre-launch production audit** (DONE 2026-12-04, branch `perf/comps-page-loading`): 10-category audit (SEO/OG/RSS/perf/mobile/a11y/links/security/cleanup/prod) fixed in one batch — `/api/comps` ETS memoization, `/rss.xml` feed, API-404 JSON, pre-LIMIT item exclusion, keyboard/a11y + mobile CSS pass, Tauri opener for news links, dead code + shell cleanup. Consolidated review: `docs/REVIEW_PRELAUNCH_2026-12-04.md`.
- **T-131/T-133 follow-ups** (DONE 2026-12-04): dev key saved in the OS keychain (desktop, `keyring`); group rows and local aggregates scoped to the active profile (`profile_groups`, migration v6).
- **T-133** (DONE 2026-12-04): study-group privacy: keyed per-group member ids, v2 bundles without identities, secret versions, chain + replay checks, retirement.
- **T-132** (DONE 2026-12-04): SQLite hardening: checksummed migration ladder, per-connection pragmas, cache.db split, integrity gate, pre-migration + weekly backups.
- **Gate at last update** (2026-12-04, dev key removal merged with main): `make check` PASS — invariants 7/7, shared 48+48, server 187, client 198, cargo check.
