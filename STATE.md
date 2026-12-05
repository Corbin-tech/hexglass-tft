# Hexglass State Ledger

Updated: 2026-12-04 · Active milestone: **Phase 17 + Stats Backlog (`T-134`..`T-138`, `T-144`) DONE** (finished `docs/ROADMAP.md` and `docs/REVIEW_PRELAUNCH_2026-12-04.md` pruned; see git history)
History: use `git log`. The repo keeps no archive files.

## Rules for this file
- Keep it short. Each finished task adds **≤ 3 lines** under "Recent". When Recent has more than 8 entries, delete the oldest.
- The queue below is the execution order. All roadmap tasks are DONE and `docs/ROADMAP.md` was pruned; spec any new task here (or in a fresh `docs/ROADMAP.md`) before starting it.
- Do not record running dev servers here: they do not outlive a session.

## Queue (execution order)
1. Phase 17 (`T-140`..`T-154`, including `T-144`) and Statistics Engine Backlog (`T-130`..`T-138`) are all DONE. Remaining tracks are optional Deploy-Mode (`M7`, only when going public) and unspecced Phase-17 backlog candidates (`M8`).

## Blocked (needs the user)
- None.

## Environment facts
- Desktop: `HEXGLASS_LOCKFILE` overrides the League lockfile path (default Windows/macOS install).
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus live `public_riot` rows (209 matches on 2026-12-03). It is git-ignored.

## Recent
- **Identity GDPR refresh + augment scoping** (DONE 2026-12-04): `GET /api/identity` refreshes 30-day-stale Riot IDs via account-v1 in a background process and forgets `rtbf(...)` accounts (`identity_store.refresh_stale_accounts`); augment session reconcile is scoped to the active profile; `synchronous = NORMAL`; study-group authors use the local profile name. Pruned `COMPETITOR_LANDSCAPE.md`.
- **Ratings persistence cut** (DONE 2026-12-04): `/api/comps` no longer refits Plackett-Luce and upserts `comp_pl_ratings` on every cache miss — the rows were scope/mode-filtered (so the per-patch table held whichever filter ran last) and nothing read them. Removed `server/src/db/ratings_store.gleam`; the PL/board-model math stays in `shared/` for a future consumer that persists from ingest, not the read path.
- **T-144 Browser Hotkeys** (DONE 2026-12-04): bound `Alt+T` (HUD toggle), `Alt+A` (Augment Logger), `Alt+Shift+A` (Augment Popup), `/` (focus Explorer DSL or open Omnibox), and `1–6` route navigation in `client/src/keyboard_ffi.mjs` + `hexglass_client.gleam`; added desktop-only tooltip on `Alt+X` and hotkey parity tests (`client/test/hotkeys_test.gleam`).
- **T-138 Research Track** (DONE 2026-12-04): added `shared/src/hexglass/board_model.gleam` (L2-regularized IRLS conditional-logit Bradley-Terry board scorer + stage/bundle-stratified EB-shrunk augment offer estimators) and `shared/test/board_model_test.gleam`.
- **T-136 & T-137 Item Intelligence 2.0 + Board Review / Pool Math** (DONE 2026-12-04): added log-gamma, Fisher exact, pair lift, Necessity deltas (`n>=20`), Shapley trios, and substitutable item class tags (`stats.gleam`, `comps.gleam`, `server/test/item_stats_test.gleam`); added Cap Score, Comp Difficulty Index, and Contest/Pool Roll Math (`board_review.gleam`, `comp_detail.gleam`, `shared/test/board_review_test.gleam`).
- **T-135 Plackett-Luce Ratings + EB 2.0 + TierScore** (DONE 2026-12-04): added Hunter MM Plackett-Luce + Elo scaling, EB 2.0 (`k̂₀`, weighted μ̂, beta-binomial shrinkage, power-prior), TierScore, and Top-4 Share + contested flag (`ratings.gleam`, `ratings_store.gleam`, `comps_sql.gleam`, `comps.gleam`, `ratings_test.gleam`).
- **T-134 Honesty Engine** (DONE 2026-12-04): added Benjamini-Hochberg FDR (`q=0.05`) `"✓ above noise"` chips, Wilson lower-bound rate ranking/tooltips, and MDE-aware sample labels (`stats.gleam`, `explorer_sql.gleam`, `primitives.gleam`, `explorer.gleam`).
- **Gate at last update** (2026-12-04): `bash scripts/check_invariants.sh && make test && make fmt-check` PASS — invariants 7/7, shared 56+56, server 196, client 205.
