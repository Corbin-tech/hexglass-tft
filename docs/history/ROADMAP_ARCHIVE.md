# Hexglass Roadmap Archive (Phases 0–15, all DONE)

> Archived 2026-12-02 from `docs/ROADMAP.md` to cut agent token cost. Every task here is DONE (verified in `docs/history/STATE_ARCHIVE.md`).
> Read this file only to trace why a past decision was made. The active roadmap is `docs/ROADMAP.md`.
> The former "Phase 14 — Identity, Storage & Statistics" block is NOT here: it is still open and lives in `docs/ROADMAP.md` as T-130..T-138.


## Dependency Graph & Parallel Worktree Tracks

After `T-001` and `T-002` land, **4 independent tracks** execute in parallel with zero file overlap:

```text
                    [T-001] Harness & Makefile
                               │
              ┌────────────────┴────────────────┐
              ▼                                 ▼
      [T-002] shared/ AST                [T-009] desktop/
      Math, DSL & Codecs                 Tauri v2 Shell + LCU
              │                                 │
   ┌──────────┼──────────┐                      │
   ▼          ▼          ▼                      │
[T-003]    [T-004]    [T-005]                   │
SQLite +   CDragon    CSS Tokens +              │
CTE SQL    Ingest     UI Primitives             │
   │          │          │                      │
   └────┬─────┘          │                      │
        ├────────┐       │                      │
        ▼        ▼       │                      │
    [T-006]   [T-007]    │                      │
    Wisp API  Augment    │                      │
    + Seeds   Reconciler │                      │
        │        │       │                      │
        └────────┼───────┘                      │
                 ▼                              │
            [T-008] Lustre v5                   │
            Explorer + Bookmarks                │
                 │                              │
                 └──────────────┬───────────────┘
                                ▼
                       [T-010] Compact HUD +
                       1.5s Augment Logger
                                │
             ┌──────────────────┼──────────────────┐
             ▼                  ▼                  ▼
         [T-011]            [T-012]            [T-013]
         Opt-in OCR         Group Sync +       CI & Release
         (Pixels Only)      DuckDB Adapter     (.msi / .dmg)
```

## Phase 0 — Foundation & Mechanical Harness

### T-001 · Monorepo Bootstrap, Makefile & Mechanical Enforcers
- **Track**: Core | **Depends On**: None | **Unblocks**: T-002, T-009
- **Owns Files**: `Makefile`, `scripts/check_invariants.sh`, `shared/AGENTS.md`, `server/AGENTS.md`, `client/AGENTS.md`, `desktop/AGENTS.md`
- **Verification Gate**: `bash scripts/check_invariants.sh` exits 0 on clean tree and exits non-zero when a forbidden hex color or memory API string is injected in a dry test.

### T-002 · Shared Domain AST, Stats Math, Query DSL & JSON Codecs
- **Track**: Shared | **Depends On**: T-001 | **Unblocks**: T-003, T-004, T-005
- **Owns Files**: `shared/gleam.toml`, `shared/src/hexglass/{domain,stats,query_parser,codec}.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Interface Contract**: Lossless JSON round-trip codecs for all types in `docs/ARCHITECTURE.md §3`, stats math (`placement_delta/2`, `bayesian_shrunk_place/4`, `rate_pct/2`, `offered_pick_rate/2`, `is_low_sample/1`), and DSL parser (`+unit`, `+unit:3`, `+unit:2+`, `!unit`, `item:x`, `item:x@unit`, `!item:x`, `trait:x:4`, `!trait:x`, `aug:2-1:x`, `!aug:x`).
- **Non-Goals**: Zero I/O, zero SQL, zero Lustre/HTML imports. Must compile identically on `erlang` and `javascript`.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript)`

## Phase 1 — Parallel Core Engines

### T-003 · SQLite WAL Schema, Migrator & AST-to-CTE Explorer Compiler
- **Track**: A (Backend DB) | **Depends On**: T-002 | **Unblocks**: T-006, T-007
- **Owns Files**: `server/gleam.toml`, `server/src/db/{schema.sql,migrate.gleam,explorer_sql.gleam}`, `server/priv/fixtures/sample_matches.sql`, `server/test/explorer_sql_test.gleam`
- **Interface Contract**: `migrate.up(conn)`, `explorer_sql.compile(ExplorerQuery)`, `explorer_sql.execute(conn, query) -> Result(ExplorerResponse, Error)`.
- **Verification Gate**: `(cd server && gleam test)` against in-memory SQLite fixture covering inclusions, exclusions, `ByAugment`, and `ByCarryTrio`.

### T-004 · CommunityDragon Static Set & Augment Catalog Sync
- **Track**: B (Metadata) | **Depends On**: T-002 | **Unblocks**: T-006, T-007, T-011
- **Owns Files**: `server/src/ingest/cdragon.gleam`, `server/test/cdragon_test.gleam`, `server/test/fixtures/cdragon_mini.json`
- **Interface Contract**: ETag-cached pull of `https://raw.communitydragon.org/latest/cdragon/tft/en_us.json`, extracting active set units, traits, items, all augments, and ranked fuzzy alias lookup.
- **Verification Gate**: `(cd server && gleam test)` with offline fixture parsing and fuzzy-alias assertions.

### T-005 · Locked "Un-Slop" CSS Tokens & Typed Lustre v5 UI Primitives
- **Track**: C (Frontend UI) | **Depends On**: T-002 | **Unblocks**: T-008
- **Owns Files**: `client/gleam.toml`, `client/priv/static/{index.html,tokens.css,surface.css}`, `client/src/ui/primitives.gleam`, `client/test/primitives_test.gleam`
- **Interface Contract**: Closed-type components `delta_badge`, `stat_cell`, `pct_cell`, `int_cell`, `filter_pill`, `pivot_tab`, `kbd_hint`, `low_sample_row_class`, `format_2dp`.
- **Verification Gate**: `(cd client && gleam test)` + `bash scripts/check_invariants.sh`.

## Phase 2 — End-to-End Explorer & Augment Placement Ledger

### T-006 · Wisp/Mist HTTP API, Bookmarks CRUD & Local Fixture Seeder
- **Track**: A (Backend API) | **Depends On**: T-003, T-004 | **Unblocks**: T-008
- **Owns Files**: `server/src/hexglass_server.gleam`, `server/src/db/bookmarks_store.gleam`, `server/src/web/{router.gleam,handlers.gleam}`, `server/test/router_test.gleam`
- **Interface Contract**: Loopback `127.0.0.1:4180` endpoints per `docs/ARCHITECTURE.md §3` + `--seed` dev flag.
- **Verification Gate**: `(cd server && gleam test)` via `wisp/testing`.

### T-007 · Augment Staging Store & Riot Match-v1 Post-Game Reconciler
- **Track**: A (Telemetry) | **Depends On**: T-003, T-004 | **Unblocks**: T-010, T-012
- **Owns Files**: `server/src/db/augment_store.gleam`, `server/src/ingest/riot_match.gleam`, `server/test/reconcile_test.gleam`
- **Interface Contract**: Records picked + unpicked offers (`was_picked = 1/0`), fetches Riot Match-v1 post-game, idempotently joins staged sessions by `(puuid, match_end_window)`.
- **Verification Gate**: `(cd server && gleam test)` with mocked Match-v1 payload verifying exact join and idempotency.

### T-008 · Lustre v5 Explorer Workspace & Saved Bookmarks
- **Track**: C (Frontend) | **Depends On**: T-005, T-006 | **Unblocks**: T-010, T-012, T-013
- **Owns Files**: `client/src/hexglass_client.gleam`, `client/src/api/client.gleam`, `client/src/views/explorer.gleam`, `client/test/explorer_sim_test.gleam`
- **Interface Contract**: DSL bar (`/` focus, `Enter` apply, `Backspace` pop), Scope switcher, Pivot tabs, sorting, low-sample dimming, row drill-down, Saved Bookmarks (`follow_live_patch`).
- **Verification Gate**: `(cd client && gleam test)` using `lustre/dev/simulate`.

## Phase 3 — Native Overlay, 1.5s Augment Logger & Policy-Safe HUD

### T-009 · Tauri v2 Transparent Click-Through Overlay & LCU Watcher
- **Track**: D (Desktop) | **Depends On**: T-001 | **Unblocks**: T-010, T-011, T-013
- **Owns Files**: `desktop/src-tauri/{Cargo.toml,build.rs,tauri.conf.json}`, `desktop/src-tauri/capabilities/default.json`, `desktop/src-tauri/src/{main.rs,lib.rs,lcu_watcher.rs}`
- **Interface Contract**: Frameless transparent always-on-top window, shortcuts (`Alt+T`, `Alt+X`, `Alt+A`), official LCU lockfile watcher firing `POST /api/reconcile` on `EndOfGame`.
- **Verification Gate**: `cargo test --manifest-path desktop/src-tauri/Cargo.toml && bash scripts/check_invariants.sh`

### T-010 · Compact Pinned HUD Mode & 1.5s Keyboard Augment Logger
- **Track**: C (Frontend Overlay) | **Depends On**: T-008, T-009 | **Unblocks**: T-011, T-013
- **Owns Files**: `client/src/views/{hud_strip.gleam,augment_logger.gleam}`, `client/test/augment_logger_sim_test.gleam`
- **Interface Contract**: 340px static reference HUD strip + `Alt+A` fuzzy augment logger (`2-1 -> 3-2 -> 4-2`, `Enter` logs pick, optional `Tab` logs unpicked offers).
- **Verification Gate**: `(cd client && gleam test)` simulating `2-1 -> 3-2 -> 4-2` sequence via `lustre/dev/simulate`.

## Phase 4 — Hardening, Optional Screen-Region OCR & Releases

### T-011 · Optional User-Triggered Screen-Region Augment OCR (Pure Pixels)
- **Track**: D (Desktop) | **Depends On**: T-004, T-009, T-010
- **Owns Files**: `desktop/src-tauri/src/augment_ocr.rs`
- **Verification Gate**: Offline unit test running OCR matcher against static PNG crops.

### T-012 · Opt-In Study-Group Sync & DuckDB High-Volume Adapter
- **Track**: A+C (Scale) | **Depends On**: T-007, T-008
- **Owns Files**: `server/src/sync/group_sync.gleam`, `server/src/db/duckdb_adapter.gleam`
- **Verification Gate**: `(cd server && gleam test)` verifying NDJSON deduplication and SQLite/DuckDB parity.

### T-013 · GitHub Actions CI & Signed Desktop Release Pipeline
- **Track**: Release | **Depends On**: T-008, T-009, T-010
- **Owns Files**: `.github/workflows/{ci.yml,release.yml}`
- **Verification Gate**: `actionlint` passes cleanly on both workflows.

## Phase 5 — Meta Tier List, Guided Explorer & Visual Iconography

```text
          [T-014] CDragon Icon Assets
          & Cost-Coded UI Primitives
                      │
        ┌─────────────┼─────────────┐
        ▼             ▼             ▼
    [T-015]       [T-017]           │
    Comp Tiers    Guided Visual     │
    & BiS Engine  Explorer Builder  │
        │             │             │
        ▼             │             │
    [T-016]           │             │
    Meta Comps UI     │             │
    (S/A/B/C + BiS)   │             │
        └──────┬──────┴─────────────┘
               ▼
          [T-018] Rich Explorer Rows,
          Tooltips & Polish Pass
```

### T-014 · Live CommunityDragon Icon Pipeline & Cost-Coded Icon Primitives
- **Track**: B+C (Assets & UI) | **Depends On**: T-004, T-005 | **Unblocks**: T-015, T-016, T-017, T-018
- **Owns Files**: `server/src/ingest/cdragon.gleam`, `server/src/db/seed.gleam`, `client/priv/static/{tokens.css,surface.css}`, `client/src/ui/icons.gleam`, `client/test/icons_test.gleam`
- **Interface Contract**: Normalizes CommunityDragon `.tex`/`.dds` icon paths into live CDN `.png` URLs (with ETag cache + populated demo seed icons); adds typed Lustre icon primitives (`unit_portrait`, `item_icon`, `trait_badge`, `augment_badge`, `tier_badge`) using cost-tier hairline border tokens (`--cost-1`..`--cost-5`) and clean monogram fallbacks. Zero inline styles, zero gradients, max `4px` radius.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-015 · Comp Clustering, BiS Item Aggregation & S/A/B/C Tier List Engine
- **Track**: Shared+A (Analytics) | **Depends On**: T-003, T-014 | **Unblocks**: T-016
- **Owns Files**: `shared/src/hexglass/{domain,stats,codec}.gleam`, `server/src/db/comps_sql.gleam`, `server/src/web/{router,handlers}.gleam`, `server/test/comps_sql_test.gleam`
- **Interface Contract**: Groups match boards into canonical comps by core carry/trait signature, assigns deterministic `S` / `A` / `B` / `C` tiers (Bayesian-shrunk placement + Top-4 rate + minimum sample floor), computes top-3 BiS items per carry with item placement deltas, and exposes `GET /api/comps` (filtering by patch, rank floor, and scope).
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test)`

### T-016 · Tiered Meta Comps UI (`S / A / B / C` Cards, Unit Strips & BiS Items)
- **Track**: C (Frontend) | **Depends On**: T-014, T-015 | **Unblocks**: T-018
- **Owns Files**: `client/src/api/client.gleam`, `client/src/views/comps.gleam`, `client/src/hexglass_client.gleam`, `client/priv/static/surface.css`, `client/test/comps_sim_test.gleam`
- **Interface Contract**: Adds top-level `COMPS` view displaying `S / A / B / C` tiered comp rows with cost-coded unit portraits, 3 stacked BiS item icons under each carry, active trait chips, tabular stats (`Avg`, `Top 4%`, `Win%`, `Play%`, `n`), expandable item/augment details, and a one-click "Open in Explorer" handoff.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-017 · Guided Visual Data Explorer & Autocomplete Filter Builder
- **Track**: C (Frontend) | **Depends On**: T-008, T-014 | **Unblocks**: T-018
- **Owns Files**: `client/src/views/{explorer,filter_picker}.gleam`, `client/src/hexglass_client.gleam`, `client/priv/static/surface.css`, `client/test/explorer_sim_test.gleam`
- **Interface Contract**: Upgrades Explorer from DSL-only input to a guided visual builder alongside the keyboard DSL: icon-backed autocomplete picker (`Units`, `Items`, `Traits`, `Augments`) with one-click Include (`+`) / Exclude (`!`) and star/tier toggles, visible Patch / Rank Floor / Min Sample / Pivot selectors, and contextual drill-down shortcuts (e.g., Unit -> BiS Items -> Augments).
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-018 · Enriched Explorer Rows, Placement Distribution & UI Polish
- **Track**: C (Frontend Polish) | **Depends On**: T-016, T-017
- **Owns Files**: `client/src/views/{explorer,hud_strip}.gleam`, `client/src/ui/primitives.gleam`, `client/priv/static/{tokens.css,surface.css}`, `docs/DESIGN_SYSTEM.md`
- **Interface Contract**: Renders unit/item/trait/augment icons directly inside Explorer table rows and Compact HUD, adds inline BiS mini-strips on Unit pivot rows, clean placement distribution bars (`1st`–`8th`) built from CSS token classes, and accessible tooltips showing item recipes and raw vs. shrunk placement math.
- **Verification Gate**: `make check` + live visual review in browser/Tauri overlay.

## Phase 6–11 — AX-Optimized Execution Order (`T-019`..`T-033`)

> **Why this order gives the best AX & final result:** Establish the visual contract (`T-019`) and real Riot/CDragon API plumbing (`T-031`) *first* so every downstream view is built once against real data and final tokens with zero churn. Then ship Set 19's highest-value comp workflows (`T-022`, `T-023`, `T-026`), followed by discovery & player analytics (`T-020`, `T-027`, `T-028`), overlay integration (`T-024`, `T-025`), the Study Group moat (`T-029`, `T-030`), and finally full E2E QA & security hardening (`T-032`, `T-033`).

```text
  1. Foundation:      [T-021 DONE] -> [T-019 Brand/Tokens] -> [T-031 Live Riot/CDragon API]
                                                                          │
  2. Set 19 Comps:    [T-022 Comp Detail] -> [T-023 Off-Meta/Cond] -> [T-026 Collab Builder]
                                                                          │
  3. Discovery/Prof:  [T-020 Omnibox/Ladder/News] -> [T-027 Account/History] -> [T-028 Review/Graph]
                                                                          │
  4. Overlay Mastery: [T-024 In-Overlay Explorer] -> [T-025 Opt-In Augment Tier Popup]
                                                                          │
  5. Study Group:     [T-029 Study Group Hub] -> [T-030 Match Review & Signed Sync]
                                                                          │
  6. Launch Gate:     [T-032 E2E Overlay QA Matrix] -> [T-033 Bug Hunt & Security Audit]
```

## Phase 6 — Brand Identity, DPM.LOL-Inspired UI/UX & Set 19 Readiness

### T-019 · Hexglass Brand Identity & Visual Language Spec
- **Track**: Design | **Depends On**: T-018 | **Unblocks**: T-020, T-022, T-024
- **Owns Files**: `docs/BRAND_IDENTITY.md`, `docs/DESIGN_SYSTEM.md`, `client/priv/static/tokens.css`
- **Interface Contract**: Defines Hexglass brand voice, logo/wordmark lockup, surface elevation rules, high-contrast `S+ / S / A / B / C` tier badge system, DPM.LOL-inspired crisp cropped champion portrait framing (cost hairline + subtle inner bevel + 7-cost Prismatic Tour treatment), and `Ctrl+K` global omnibox search pattern — preserving the zero-slop contract (no gradients, no Overwolf bloat, tabular numerals).
- **Verification Gate**: `bash scripts/check_invariants.sh` + design spec sign-off.

### T-020 · UI/UX Research Pass, DPM.LOL-Style Leaderboard & TFT News/Patch Feed
- **Track**: C (Frontend) + A (API) | **Depends On**: T-019 | **Unblocks**: T-022, T-023, T-027
- **Owns Files**: `client/src/views/{leaderboard,news_feed,omnibox}.gleam`, `server/src/web/{router,handlers}.gleam`, `server/src/ingest/news_feed.gleam`, `client/priv/static/surface.css`
- **Interface Contract**:
  - **Tier List & Comp Layout Refresh**: Adapts DPM.LOL's ultra-scannable row hierarchy (crisp portrait tiles, trend deltas, sample badges, quick Off-Meta toggle) and `Ctrl+K` global search across comps, units, items, augments, and players.
  - **Stylish Regional Leaderboard**: Challenger/GM ladder table by region (`NA`, `EUW`, `KR`, etc.) with rank badge, LP, win/top-4%, and top-3 most-played unit portrait strips per player.
  - **TFT News & Patch Notes Feed**: Compact DPM.LOL-style Recent News strip pulling official TFT patch notes, Set 19 hotfixes/B-patches, and tournament recaps.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-021 · Set 19: Prismatic Tour Live Catalog, 7-Cost & Unlockables Support
- **Track**: B (Metadata) | **Depends On**: T-014 | **Unblocks**: T-022, T-026, T-031
- **Owns Files**: `server/src/ingest/cdragon.gleam`, `shared/src/hexglass/domain.gleam`, `client/src/ui/icons.gleam`, `client/priv/static/tokens.css`
- **Interface Contract**: Adds Set 19 (*Prismatic Tour*, live Dec 2, 2026) support: 7-cost unit cost-frame token (`--cost-7` for Baron Nashor, Rakan, Smeech, Sona), 32 unlockable champion metadata & unlock condition strings, and dynamic `Collab` trait metadata.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test)`

## Phase 7 — Deep Comp Guides & Off-Meta / Conditional Comps

### T-022 · Interactive Comp Detail View (Starting Board, Item Priority, Archetype & Tips)
- **Track**: Shared + A + C | **Depends On**: T-016, T-020, T-021 | **Unblocks**: T-023, T-024
- **Owns Files**: `shared/src/hexglass/{domain,codec}.gleam`, `server/src/db/comp_guides.gleam`, `client/src/views/comp_detail.gleam`, `client/test/comp_detail_sim_test.gleam`
- **Interface Contract**: Clicking any comp opens a full guide panel/page containing:
  - **Comp Archetype Badge**: `Lvl 5/6 Slow Roll`, `Lvl 7 Reroll`, `Fast 8`, `Fast 9`, `Vertical`, or `Flex` with level/gold tempo markers (`3-2`, `4-1`, `4-2`, `5-1`).
  - **Starting Board & Early/Mid Transitions**: Recommended Stage 2 opener units, item holder, and Stage 3–4 pivot board.
  - **Item Priority Chain**: Ordered component priority strip (`Bow > Sword > Rod ...`) plus carry/tank BiS and flexible slam alternatives.
  - **How-to-Play Tips & Unlock Callouts**: Concise stage-by-stage bullet tips, positioning notes, and Set 19 champion unlock conditions (e.g., Smeech 9-trait unlock, Sona Collab inspirations).
- **Verification Gate**: `(cd client && gleam test) && (cd server && gleam test) && bash scripts/check_invariants.sh`

### T-023 · Off-Meta & Conditional Comps Hub (Artifact, Spat, Hero & Trait Augments)
- **Track**: A + C | **Depends On**: T-015, T-022 | **Unblocks**: T-024
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`, `client/src/views/conditional_comps.gleam`, `client/test/conditional_comps_sim_test.gleam`
- **Interface Contract**: Dedicated **CONDITIONAL / OFF-META** page (plus quick toggle on Comps) surfacing high-delta, lower-playrate comps segmented by trigger condition:
  - **Artifact-Dependent** (e.g., high-delta Ornn/Artifact carry lines)
  - **Emblem / Spat-Dependent** (vertical trait caps & +1 Emblem spikes)
  - **Hero Augment-Dependent** (champion-specific carry augments)
  - **Trait Augment-Dependent** (trait-transforming augments)
  - Displays explicit trigger badge, placement delta vs. baseline, and honest sample-size dimming (`n < 50`).
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

## Phase 8 — Next-Gen Overlay, In-Overlay Explorer & Set 19 Collab Builder

### T-024 · In-Overlay Data Explorer & Zero-Friction Overlay UX
- **Track**: C + D | **Depends On**: T-017, T-020, T-022 | **Unblocks**: T-025, T-026, T-032
- **Owns Files**: `client/src/views/hud_strip.gleam`, `client/src/hexglass_client.gleam`, `desktop/src-tauri/src/lib.rs`, `client/priv/static/surface.css`
- **Interface Contract**: Makes the guided Data Explorer and Comp Detail cards natively accessible inside the Tauri overlay via a collapsible drawer (`Alt+E`) without alt-tabbing, with `Ctrl+K` instant jump, resizable opacity/compact presets, and clear click-through lock indicators (`Alt+X`).
- **Verification Gate**: `(cd client && gleam test) && cargo test --manifest-path desktop/src-tauri/Cargo.toml && bash scripts/check_invariants.sh`

### T-025 · Opt-In Augment Tier & Personal-Stats Popup (Policy-Safe Pixel OCR)
- **Track**: C + D | **Depends On**: T-011, T-024 | **Unblocks**: T-032
- **Owns Files**: `desktop/src-tauri/src/augment_ocr.rs`, `desktop/src-tauri/src/lib.rs`, `client/src/views/augment_popup.gleam`, `client/test/augment_popup_sim_test.gleam`
- **Interface Contract**: When the user opts in and triggers `Alt+Shift+A` on an augment selection screen, pure-pixel screen-region OCR identifies the 3 visible augment titles and displays a compact non-blocking popup showing curated editorial tier badges (`S/A/B/C`) alongside the user's own local + study-group historical placement and pick-when-offered stats. Zero process-memory reads, zero hidden-info exposure, and zero Riot-API augment stat scraping (100% compliant with Riot's Oct 2026 memory block & TFT third-party policy).
- **Verification Gate**: `cargo test --manifest-path desktop/src-tauri/Cargo.toml && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-026 · Set 19 Collab Champion Detector & Custom Comp Builder
- **Track**: Shared + A + C + D | **Depends On**: T-021, T-024 | **Unblocks**: T-032
- **Owns Files**: `shared/src/hexglass/collab_solver.gleam`, `desktop/src-tauri/src/collab_ocr.rs`, `client/src/views/collab_builder.gleam`, `shared/test/collab_solver_test.gleam`
- **Interface Contract**: Supports Set 19's per-game randomized **Collab** trait:
  - Captures the current lobby's Collab champion set via opt-in screen-region OCR or a 1-second manual chip selector on Stage 1/2.
  - Pure deterministic synergy solver (`collab_solver.gleam`) generates 2–3 custom comp templates maximizing overlapping traits, frontline/backline balance, carry BiS items, and a **7-cost Sona** unlock path (20 Collab inspirations at Level 10).
  - Surfaces matching Explorer queries and lets the user pin the custom comp to their Compact HUD.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd client && gleam test) && cargo test --manifest-path desktop/src-tauri/Cargo.toml`

## Phase 9 — Tactics.tools-Style Player Profile & Performance Review

### T-027 · Riot Account Connection & Rich Match History Ledger
- **Track**: Shared + A + C | **Depends On**: T-020, T-031 | **Unblocks**: T-028
- **Owns Files**: `server/src/ingest/riot_account.gleam`, `server/src/db/player_profile_sql.gleam`, `client/src/views/player_profile.gleam`, `server/test/player_profile_test.gleam`
- **Interface Contract**: Connects any Riot ID (`GameName#TAG` + region) via official Riot Account-v1 + TFT-League-v1 + TFT-Match-v1 APIs; renders Tactics.tools-style match history cards with placement, duration, stage eliminated, full board unit portraits + star levels + items, active traits, and locally captured augments.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test)`

### T-028 · Player Review Scorecard, LP Climb Graph & Most-Played Analytics
- **Track**: Shared + A + C | **Depends On**: T-027 | **Unblocks**: T-029
- **Owns Files**: `shared/src/hexglass/player_review.gleam`, `client/src/views/player_review.gleam`, `client/src/ui/charts.gleam`, `shared/test/player_review_test.gleam`
- **Interface Contract**: Computes and visualizes Tactics.tools-style personal analytics:
  - **LP & Rank Climb Graph**: Pure SVG/CSS-token line chart tracking LP & rank progression across recent games/patches.
  - **Player Review Scorecard**: Multi-axis letter grades (`S+`..`D`) for **Economy**, **Itemization**, **Flexibility**, **Execution**, and **Consistency** derived from real match telemetry (board value, item completion, comp diversity, placement variance).
  - **Most-Played Breakdown**: Top units, traits, items, and comps with Avg Place, Top-4%, Win%, and personal delta vs. ladder baseline.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd client && gleam test) && bash scripts/check_invariants.sh`

## Phase 10 — Differentiated Study Group Collaboration

### T-029 · Study Group Hub — Shared Playbooks, Meta Snapshots & Group Ladder
- **Track**: A + C | **Depends On**: T-012, T-028 | **Unblocks**: T-030
- **Owns Files**: `server/src/sync/group_hub.gleam`, `client/src/views/study_group.gleam`, `server/test/group_hub_test.gleam`
- **Interface Contract**: Turns Hexglass's study-group sync into a standout competitive feature missing from MetaTFT/Tactics.tools:
  - **Shared Comp Playbooks**: Pin patch-scoped group tier lists, custom comp notes, and "lines our group is climbing with" snapshots.
  - **Combined Group Augment Ledger**: Aggregates opt-in member augment logs (with anonymized PUUIDs) so a 4–10 player study group builds a real high-elo augment dataset together.
  - **Group Climb Feed**: Side-by-side LP deltas, recent Top-4 streaks, and comp diversity across group members.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-030 · Collaborative Match Review & Signed Sync Workflow
- **Track**: A + C | **Depends On**: T-029 | **Unblocks**: T-032
- **Owns Files**: `server/src/sync/group_sync.gleam`, `client/src/views/match_review.gleam`, `server/test/phase4_sync_test.gleam`
- **Interface Contract**: Lets study-group members export/import annotated matches (stage notes like "2-1 missed econ", "4-2 wrong slam"), compare boards side-by-side against group averages, and verify HMAC/Ed25519 signatures on imported NDJSON bundles.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test)`

## Phase 11 — Live API Integration, End-to-End Testing, Bug Hunt & Security Audit

### T-031 · Live Riot API & CommunityDragon Integration Verification
- **Track**: A + B (Infra) | **Depends On**: T-004, T-007, T-021 | **Unblocks**: T-027, T-032
- **Owns Files**: `server/src/ingest/{riot_http.gleam,cdragon_http.gleam}`, `server/test/api_integration_test.gleam`, `docs/API_SETUP.md`
- **Interface Contract**: Connects real HTTP clients for Riot Account-v1 / TFT-League-v1 / TFT-Match-v1 (with `RIOT_API_KEY` env loading, regional routing `americas`/`europe`/`asia`, `429 Retry-After` token-bucket rate limiter) and live CommunityDragon Set 19 JSON + icon ETag caching, with clean offline fallback when no key or network is present.
- **Verification Gate**: `(cd server && gleam test)` + live smoke test script against `/api/health`, `/api/metadata`, `/api/comps`, and `/api/explorer`.

### T-032 · End-to-End Overlay & Feature QA Matrix
- **Track**: D + QA | **Depends On**: T-024, T-025, T-026, T-030, T-031 | **Unblocks**: T-033
- **Owns Files**: `docs/QA_MATRIX.md`, `scripts/smoke_test.sh`, `desktop/src-tauri/tests/e2e_overlay_test.rs`
- **Interface Contract**: Automated API smoke script + structured macOS/Windows manual QA checklist verifying: Tauri transparent window rendering over borderless-windowed TFT, global hotkeys (`Alt+T`, `Alt+X`, `Alt+A`, `Alt+Shift+A`, `Alt+E`), click-through handoff, LCU `EndOfGame` auto-reconcile, Augment OCR & Collab Builder accuracy on Set 19 screenshots, and zero FPS drop.
- **Verification Gate**: `make check && bash scripts/smoke_test.sh && cargo test --manifest-path desktop/src-tauri/Cargo.toml`

### T-033 · Comprehensive Bug Hunt & Security Hardening Audit
- **Track**: Security + Core | **Depends On**: T-032
- **Owns Files**: `docs/SECURITY_AUDIT.md`, `scripts/check_invariants.sh`, `desktop/src-tauri/capabilities/default.json`
- **Interface Contract**: Systematic bug hunt & security review covering:
  - **SQL & Input Safety**: Verify 100% parameterized `sqlight` queries across `explorer_sql`, `comps_sql`, `conditional_comps_sql`, and `player_profile_sql`; fuzz DSL parser & JSON decoders.
  - **XSS & Frontend Safety**: Audit Lustre views for zero `unsafe_raw_html` on untrusted strings and strict URL scheme allowlists on icons/links.
  - **API Key & Localhost Hardening**: Verify `RIOT_API_KEY` is never logged, serialized to client, or committed; lock Wisp server strictly to `127.0.0.1` with explicit origin checks and payload size caps.
  - **Study-Group Sync Integrity**: Enforce signature verification, PUUID anonymization, and strict NDJSON schema bounds on import.
  - **Tauri & Riot TOS Audit**: Least-privilege Tauri capabilities, zero forbidden memory/hook APIs, opt-in-only OCR default-off regression check.
- **Verification Gate**: `make check && cargo test --manifest-path desktop/src-tauri/Cargo.toml` + zero high/medium findings open in `docs/SECURITY_AUDIT.md`.

### T-034 · macOS Native Overlay, Keybinding & Notarization Support
- **Track**: D (macOS Desktop) | **Depends On**: T-024, T-032
- **Owns Files**: `desktop/src-tauri/{src/lib.rs,tauri.conf.json,Info.plist}`, `.github/workflows/release.yml`, `docs/MACOS_SUPPORT.md`
- **Interface Contract**: Full first-class macOS experience for Apple Silicon & Intel Macs:
  - Native `Cmd+K` / `Option` (`Alt`) shortcut ergonomics and non-activating transparent `NSPanel` overlay behavior over borderless-windowed TFT on macOS Spaces.
  - Clear onboarding check for macOS Accessibility (global hotkeys) and Screen Recording (opt-in pixel OCR only) permissions without ever reading process memory.
  - Signed and notarized `.dmg` universal/arm64 release artifacts in `.github/workflows/release.yml`.
- **Verification Gate**: `cargo test --manifest-path desktop/src-tauri/Cargo.toml` + macOS overlay smoke verification in `docs/MACOS_SUPPORT.md`.

## Phase 12 — Custom Brand Identity, Mascot, Iconography & Visual Polish (`T-035`..`T-044`)

> Guided by **Competence + Sophistication** brand personality principles (`docs/BRAND_RESEARCH.md`) with **Lumen the Prism Owl** as mascot and **Obsidian & Champagne Brass** as primary theme (plus a 3-theme toggle for Nocturne Violet & Graphite Verdigris).

### T-035 · Brand Mascot (Lumen the Prism Owl), Wordmark & Character Sheet
- **Track**: Design + C | **Depends On**: T-019
- **Owns Files**: `docs/BRAND_RESEARCH.md`, `client/src/ui/mascot.gleam`, `client/priv/static/surface.css`
- **Interface Contract**: Ships **Lumen the Prism Owl** as a pure-SVG geometric character (`Observant`, `Crowned`, `Sleeping`, `Focused` poses) plus a `22×22` topbar wordmark mark integrated across the top bar, Omnibox, and Compact HUD.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-036 · Custom Geometric Icon Set & Stylized Tier/Rank Crests
- **Track**: Design + C | **Depends On**: T-035
- **Owns Files**: `client/src/ui/{icons.gleam,glyphs.gleam}`, `client/priv/static/surface.css`, `client/test/icons_test.gleam`
- **Interface Contract**: Builds a cohesive `24×24` `1.5px`-stroke hex-chamfered SVG icon library for all 7 navigation tabs, HUD controls, Lock/OCR badges, Study Group seals, and expanded `S+ / S / A / B / C` faceted shield crests.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-037 · 3-Theme Color Switcher, Typography & Surface Elevation Pass
- **Track**: Design + C | **Depends On**: T-035
- **Owns Files**: `client/priv/static/{tokens.css,surface.css}`, `client/src/hexglass_client.gleam`, `docs/DESIGN_SYSTEM.md`
- **Interface Contract**: Sets **Obsidian & Champagne Brass** as the default primary palette and adds a 1-click top-bar theme switcher cycling between all 3 Competence + Sophistication palettes (`Obsidian Brass`, `Nocturne Violet`, `Graphite Verdigris`) via CSS custom properties, enforcing WCAG AAA numeral contrast.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-038 · Rectangular Splash Portrait System & Branded Empty/Loading States
- **Track**: C + B | **Depends On**: T-035, T-036, T-037
- **Owns Files**: `client/src/ui/icons.gleam`, `server/src/ingest/cdragon.gleam`, `client/src/views/*.gleam`
- **Interface Contract**: Polishes rectangular splash-cropped champion cards (DDragon/CDragon centered splash art + TFT-original art mapping + crisp cost hairlines), adds branded mascot-anchored empty/loading states, and adds a DPM.LOL-inspired compact discovery header with `⌘K` omnibox spotlight.
- **Verification Gate**: `make check` + visual review in browser and macOS Tauri overlay.

### T-039 · Podium Leaderboard UI (Top-3 Hero Cards & Elevated Ranked Rows)
- **Track**: C (Frontend) | **Depends On**: T-036, T-038
- **Owns Files**: `client/src/views/leaderboard.gleam`, `client/priv/static/surface.css`, `client/test/t020_discovery_sim_test.gleam`
- **Interface Contract**: Redesigns the `LADDER` view to match the DPM.LOL leaderboard layout adapted for TFT:
  - **Top-3 Podium Hero Cards (`#1 / #2 / #3`)**: 3-column spotlight strip with gold/silver/bronze rank numerals, region pill, player `GameName#TAG`, top-right rectangular signature-carry splash card + play-rate%, centered Challenger crest + large tabular LP callout, and bottom strip showing core items + `Avg Place / Top 4% / Games`.
  - **Elevated `#4+` Row Cards**: Distinct card rows with rank, region pill, clickable player name (jumping straight into `PROFILE`), LP + rank crest, signature carry splash + play rate + core items, and right-aligned tabular `Games / Avg / Top 4%`.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`

### T-040 · Leaderboard Champion/Comp Filter, One-Trick Score & Queue Controls
- **Track**: Shared + A + C | **Depends On**: T-039
- **Owns Files**: `shared/src/hexglass/{domain,codec}.gleam`, `server/src/db/leaderboard_sql.gleam`, `client/src/views/leaderboard.gleam`, `client/src/hexglass_client.gleam`
- **Interface Contract**: Adds the DPM.LOL-inspired leaderboard filter toolbar: live `Search champion/comp...` filter (e.g., find top Ahri or Ezreal players), `Rank | One-Trick Score` sort toggle, `Ranked | Double Up` queue toggle, and region selector backed by enriched `LeaderboardEntry` stats (`signature_play_rate`, `core_items`, `otp_score`).
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-041 · TFT Set 19 In-Game Shop Portraits & Face-Zoom Framing
- **Track**: B + C | **Depends On**: T-038
- **Owns Files**: `server/src/ingest/cdragon.gleam`, `client/src/ui/icons.gleam`, `client/priv/static/surface.css`, `client/test/icons_test.gleam`
- **Interface Contract**: Replaces generic base League splashes with authentic **Set 19 TFT in-game shop card art** from CommunityDragon (`tileIcon` / `icon` paths for all 94 Set 19 units, including TFT-original champions like `Smeech`, `Kobuko`, `Alune`, `Baron Nashor`, `Locke`, `Yunara`, `Tibbers`) and tunes face-centered zoom/crop framing across `48×30`, `32×20`, and podium portrait cards.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-042 · Cross-App Visual Unification (Profile, Study, Explorer, Off-Meta & HUD)
- **Track**: C (Frontend) | **Depends On**: T-036, T-037, T-041
- **Owns Files**: `client/src/ui/icons.gleam`, `client/src/views/{player_profile,augment_popup,conditional_comps,study_group_hub,hud_strip}.gleam`, `client/priv/static/surface.css`
- **Interface Contract**: Unifies all remaining views under the new Hexglass visual system: replaces legacy square `grade_badge` boxes in **PROFILE** (KPI header + 5-Axis Player Review), **AUGMENT POPUP**, **OFF-META**, **STUDY**, and **HUD** with the custom faceted SVG shield crests, aligns card/pill elevation and spacing, and fixes the `PROFILE` match-history flex-shrink collapse so match cards render full-height cleanly.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh` + full visual pass across all 7 tabs & Compact HUD.

### T-043 · Paired 3-Item Synergy BiS Engine & Live Item Artwork
- **Track**: Shared + A + C | **Depends On**: T-041
- **Owns Files**: `server/src/db/comps_sql.gleam`, `client/src/ui/icons.gleam`, `server/test/comps_sql_test.gleam`, `client/test/icons_test.gleam`
- **Interface Contract**: Ranks carry BiS by **3-item paired trio delta** (capturing item synergies like `Infinity Edge + Guardbreaker + Last Whisper` or `Jeweled Gauntlet + Guardbreaker + Shojin`) instead of taking 3 independent single-item deltas, and replaces 2-letter item monograms with live TFT item icon artwork across Comps, Collab, Profile, Explorer, and HUD.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-044 · Smart Collab Subset Solver (Best 3-of-5 / All-5) & Level 10 Producer Sona Board
- **Track**: Shared + C | **Depends On**: T-026
- **Owns Files**: `shared/src/hexglass/collab_solver.gleam`, `client/src/views/collab_builder.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Interface Contract**: Evaluates all `C(n,3)` 3-unit Collab subsets plus the full 5-unit Collab board to select the highest-synergy 3-Collab or 5-Collab comp, builds a complete **10-unit Level 10 Sona Capstone board**, and explicitly optimizes **Sona's Producer featured trait** to complete the highest-impact band breakpoint (e.g., `5/7 K/DA`, `5/7 Heartsteel`, `5/7 Pentakill`, `5/7 Ionic Spark`, `4/6 Classical`).
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd client && gleam test) && bash scripts/check_invariants.sh`

## Phase 13 — Audit-Driven Landing, Patch Integrity & Post-Game Coaching (`T-059`..`T-066`)

> Driven by the 2026-12-02 full audit (`docs/AUDIT_2026-12-02.md`) and the three research reports under `docs/research/` (competitor landscape, brand expansion, Riot-compliant Game Review specs). All coaching features are strictly **post-game** (Riot-approved use case: "training tools that allow players to view their own match histories and aggregate stats"); augment insights come only from the player's own logged picks (Riot removed augments from the API in Set 13).

### T-059 · HOME Landing Hero, Grouped Nav, Footer & Riot Boilerplate
- **Track**: C (Frontend) | **Depends On**: T-058 | **Status**: DONE
- **Owns Files**: `client/src/views/{home,footer}.gleam`, `client/src/hexglass_client.gleam`, `client/src/ui/glyphs.gleam`, `client/priv/static/surface.css`, `client/test/home_sim_test.gleam`
- **Interface Contract**: New `HomeView` landing (kicker, two-tone HEX|GLASS wordmark + Lumen, tagline, CTA trio, trust line, live KPI strip, TOP COMPS + TOP TRENDS cards); grouped nav (HOME ▏ COMPS · OFF-META · COLLAB ▏ LADDER · PROFILE · STUDY ▏ NEWS · EXPLORER) with hairline dividers, live PATCH badge, and `data-test-id` on every tab; app-wide footer with link columns + verbatim Riot legal boilerplate, hidden in HUD mode.
- **Verification Gate**: `(cd client && gleam test)` (36 tests) + `bash scripts/check_invariants.sh` + live browser walkthrough.

### T-060 · Patch Selector, Shrunk-Order Integrity & Loopback Origin Guard
- **Track**: A + Shared + Sec | **Depends On**: T-059 | **Status**: DONE
- **Owns Files**: `server/src/db/explorer_sql.gleam`, `server/src/web/router.gleam`, `client/src/api/client.gleam`, `client/src/views/{explorer,comps}.gleam`, `client/src/hexglass_client.gleam`, `server/test/{router,explorer_sql}_test.gleam`
- **Interface Contract**:
  - **Patch chips (`LIVE 19.1 | ALL`)** in Explorer + Comps filter bars; `SelectPatch` keeps Explorer + Comps in lockstep (`ExplorerQuery.patch`, `?patch=` on `/api/comps`); `active_patch` flows `/api/status` → topbar badge + hero + footer.
  - **Honest ordering:** Explorer `ORDER BY` now uses the Empirical-Bayes shrunk estimate (prior = filtered baseline, weight 10) instead of raw `avg_place`/`delta`, so low-sample flukes cannot top the table. Regression: `explorer_sort_is_not_skewed_by_low_sample_outliers_test`.
  - **Security fix F-1:** loopback origin guard (Host allowlist + Origin allowlist) blocks DNS-rebinding reads and browser CSRF writes against `127.0.0.1:4180` while leaving the LCU watcher and curl smoke tests unaffected. 4 router tests + live 403/200 verification.
- **Verification Gate**: `make check` (server 22, client 36) + `bash scripts/smoke_test.sh` (12/12).

### T-061 · Game Review Shell & Econ Discipline Debrief (P0)
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/game_review.gleam`, `server/src/db/player_profile_sql.gleam` (full lobby boards in match payload), `client/src/views/game_review.gleam`, `shared/test/game_review_test.gleam`
- **Interface Contract**: Clicking a match in PROFILE opens the Game Review page: header (placement, LP delta via league-v1 diff, duration, exit round decoded from `last_round`, level, gold left, damage, eliminations), your final board with items & trait breakpoints, lobby scoreboard with all 8 final boards, and **econ verdict chips** ("held too long": gold_left ≥ 30 at exit below expected level; "rolled too early": gold_left < 10 from stage 4 with placement ≥ 5; lobby gold/level/exit-round comparison). All from match-v5-style payloads already ingested locally; computed strictly post-game. See `docs/research/GAME_REVIEW_SPECS.md` P0-1/P0-2.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

### T-062 · Contested/Pivot, Board-Strength & Max-Cap Review, Item Audit (P1)
- **Track**: Shared + A + C | **Depends On**: T-061 | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/game_review.gleam` (extended), `client/src/views/game_review.gleam` (extended), `shared/test/game_review_test.gleam`
- **Interface Contract**: (1) **Contested & pivot**: lobby comp clustering by carry-set overlap + pool-size context (10×4-cost/9×5-cost), "Contested ⚠" badge, 2–3 pivot option cards scored by item fit and zero contest — always multiple options, never a command. (2) **Board strength & max-cap**: board value vs lobby average, level 9/10 attainment vs stage, 2★ 5-cost chase roll-cost math (L9 15%/slot vs L10 25%), trait breakpoint audit with drop/add suggestions. (3) **Item audit**: equipped vs static BiS per carry, flexible-vs-committed classification, un-transferred holder items flagged (items on ≤2-cost units at exit). See specs P1-3/4/5.
- **Verification Gate**: same as T-061 + review of every insight card for the "multiple choices" Riot policy requirement.

### T-063 · Marketing Polish Below the Fold (Pricing, Comparison, Reviews, Compliance Page)
- **Track**: C + Content | **Depends On**: T-059 | **Status**: DONE
- **Owns Files**: `client/src/views/home.gleam` (extended), `client/priv/static/surface.css`, `docs/COMPLIANCE.md`
- **Interface Contract**: HOME below-fold sections (flat, zero-gradient): stat strip, feature grid as hairline-divided cells, "we play the live set ourselves" proof module, verified-reviews module, comparison matrix vs overlay tools (data source / memory reads / Overwolf / platforms / price), set countdown, closing CTA; plus a `/study-hall`-style compliance page quoting the Riot developer policy verbatim (tftsense pattern) and linking the footer boilerplate.
- **Verification Gate**: `(cd client && gleam test)` + `bash scripts/check_invariants.sh` + legal copy review.

### T-064 · Best Comps to Force (Per-Patch Force Lists with Conditions)
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: DONE
- **Owns Files**: `server/src/db/comps_sql.gleam` (force-condition tags), `shared/src/hexglass/domain.gleam` (+`force_conditions` on `MetaComp` with codec round-trip tests), `client/src/views/comps.gleam`
- **Interface Contract**: Per-patch "force list" mode on COMPS: top comps by shrunk placement with **force-condition chips** ("uncontested", "items fit", "needs 4-cost hit", "HP-gated"), derived from play-rate/contest data; always presented as a menu of options with conditions (Riot decision-diversity policy), never "always force X".
- **Verification Gate**: `make check` + shared round-trip tests for the new codec fields.

### T-065 · Explorer UX Pass 2 (Region Selector, Per-Patch Trends, Shareable Views)
- **Track**: A + C | **Depends On**: T-060 | **Status**: DONE
- **Owns Files**: `client/src/views/explorer.gleam`, `server/src/web/handlers.gleam` (region param), `client/src/api/client.gleam`
- **Interface Contract**: tactics.tools-style region selector (NA/EUW/KR/…) on Explorer + Leaderboard, a per-patch TRENDS pivot (avg place + delta movement between patches), and bookmarkable/shareable explorer views via short codes (base64url of `ExplorerQuery`).
- **Verification Gate**: `make check` + sim tests for region + share-code round-trip.

### T-066 · Comp Guide Enrichment (Openers by Delta, Item-Holder Chains, Max-Cap Tables)
- **Track**: Shared + A + C | **Depends On**: T-073, T-074 | **Status**: DONE
- **Owns Files**: `server/src/db/comp_guides.gleam`, `shared/src/hexglass/domain.gleam` (`CompGuide` + `opener_tips`, `holder_chains`, `max_cap_tips` with codec round-trip tests), `client/src/views/comp_detail.gleam`
- **Interface Contract**: Every comp guide gains: (1) **best openers by delta** — static per-patch opener guidance plus the player's own per-comp avg-placement delta (match-v5 has no stage-2 boards, so own-history deltas are computed on final comps); (2) **early-game item-holder chains** — per-comp holder → carry transfer diagrams, with warnings when items sat on ≤2-cost units at exit; (3) **max-cap tables** — what to drop/add at level 9/10, 2★ 5-cost chase odds, trait breakpoint steppers. Content authored per Set 19 archetype, then verified per comp.
- **Verification Gate**: `make check` + shared round-trip tests + spot review of 3 comps' guide content.

## Phase 14 — Categorized Master Roadmap (`T-067`..`T-080` + `T-061`..`T-066`)

> Synthesizes all three `docs/research/` specs (`COMPETITOR_LANDSCAPE.md`, `GAME_REVIEW_SPECS.md`, `BRAND_EXPANSION.md`), live gameplay feedback, screenshot audits, and related codebase bug findings into **7 cohesive categories** ordered for **best AX (Agent Experience) and end result**.

### AX-Optimized Execution Order (Run Sequentially by Category)

```text
  Cat 1 · Shell, Contrast & State Stability:   T-067 -> T-068 -> T-069
                                                                     │
  Cat 2 · Stats Math, Game Modes & OCE Live:   T-070 -> T-071 -> T-072
                                                                     │
  Cat 3 · Comps, BiS, Unlocks & X-Tier:        T-073 -> T-074 -> T-064 -> T-066
                                                                     │
  Cat 4 · Collab Solver & Producer Sona:       T-075 -> T-076
                                                                     │
  Cat 5 · Data Explorer Depth & Tab UX:        T-077 -> T-078 -> T-065
                                                                     │
  Cat 6 · Off-Meta Hub & Top-100 Ladder:       T-079 -> T-080
                                                                     │
  Cat 7 · Post-Game Coaching & Brand Polish:   T-061 -> T-062 -> T-063
```

### Category 1 — Shell, Layout, Visual Contrast & State Stability (`T-067`..`T-069`)

#### T-067 · Viewport Overscroll Fix, Compact Footer, Responsive Nav & Hero Lumen Scale
- **Track**: C (CSS/Layout) | **Depends On**: T-060 | **Status**: DONE
- **Owns Files**: `client/priv/static/{index.html,tokens.css,surface.css}`, `client/src/views/{home,footer}.gleam`, `client/src/hexglass_client.gleam`
- **Interface Contract**:
  - **Zero overscroll whitespace**: Set `html, body { background: var(--bg-canvas); overscroll-behavior: none; }` so dragging/rubber-banding on macOS never exposes a white browser canvas above `.hg-shell`.
  - **Compact footer footprint**: Move `.hg-footer` out of the fixed viewport grid row (`grid-template-rows: 36px 1fr`) into a slim collapsible/scroll-end compliance bar (`<= 34px` default bar with expandable links + Riot boilerplate on HOME/scroll) so it stops eating ~170px of vertical screen space on Comps, Explorer, Collab, Ladder, and Profile.
  - **Responsive topbar nav**: Add `@media (max-width: 1280px)` and `@media (max-width: 980px)` rules tightening tab padding, hiding non-essential text hints (`Alt+T`, `· ⌘K`), and allowing horizontal scroll without wrapping/clipping on smaller windows.
  - **Bigger Hero Lumen**: Scale `.hg-hero-mascot .hg-lumen-companion` on HOME from `26px` to `48px–52px` so Lumen visually anchors the `44px` `HEX|GLASS` wordmark.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh` + live narrow & standard viewport check.

#### T-068 · Full-Contrast Comps & Off-Meta Cards (Fix Greyscale Dimming)
- **Track**: C (Frontend UI) | **Depends On**: T-067 | **Status**: DONE
- **Owns Files**: `client/src/views/{comps,conditional_comps}.gleam`, `client/src/ui/primitives.gleam`, `client/priv/static/surface.css`
- **Interface Contract**:
  - Remove whole-card `.hg-row--low-sample { opacity: 0.52; }` from `.hg-comp-card` in `COMPS` and `OFF-META` (which made all cards with `n < 50` look washed-out greyscale compared to Explorer/Ladder/Profile).
  - Keep comp cards, tier crests, and unit portraits at full 100% contrast; signal small samples honestly via a compact `LOW N` / confidence-interval indicator directly on the `N` stat cell instead of dimming the entire card.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`.

#### T-069 · Zero-Flash Scope/Reload Transitions & Route + Explorer Query Persistence
- **Track**: C (Frontend State) | **Depends On**: T-067 | **Status**: DONE
- **Owns Files**: `client/src/storage_ffi.mjs`, `client/src/hexglass_client.gleam`, `client/src/views/{explorer,comps}.gleam`, `client/test/explorer_sim_test.gleam`
- **Interface Contract**:
  - **Route persistence**: Save/restore active `ViewMode` (`HOME`, `COMPS`, `OFF-META`, `COLLAB`, `LADDER`, `PROFILE`, `STUDY`, `NEWS`, `EXPLORER`) via allowlisted `storage_ffi.mjs` (`hexglass_route`) + URL hash sync so page reloads stay on the exact page instead of resetting to HOME.
  - **Explorer query persistence**: Persist active Explorer `scope`, `pivot`, `patch`, `rank_floor`, `min_sample`, `game_mode`, and serialized DSL `filters` (`hexglass_explorer_query`, bounded & sanitized) so reloads restore the exact query seamlessly.
  - **Zero-flash transitions**: Track `loaded_scope` alongside `loaded_pivot` and keep previous valid rows/KPIs mounted during background refetches (never flashing `0 / 4.50 / 0.00%` or empty states mid-switch between `PUBLIC RIOT`, `LOCAL PERSONAL`, and `GROUP` or on page reload).
- **Verification Gate**: `(cd client && gleam test)` with reload/hydration + scope-switch sim tests + `bash scripts/check_invariants.sh`.

### Category 2 — Core Stats Math, Game Modes & Live OCE Set 19 Ingestion (`T-070`..`T-072`)

#### T-070 · Competitor-Grade Stats Math (95% CI, Worst-Case Shrink, Exact 3-Item Trio Delta & Tank/Utility BiS)
- **Track**: Shared + A (Stats Engine) | **Depends On**: T-060 | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/{domain,stats,codec}.gleam`, `server/src/db/{comps_sql,explorer_sql}.gleam`, `shared/test/hexglass_shared_test.gleam`, `server/test/comps_sql_test.gleam`
- **Interface Contract**:
  - **Competitor math synthesis** (MetaTFT + Tactics.tools): Add sample variance (`sum_sq_place`), **95% confidence interval half-width** (`1.96 * sd / sqrt(n)`), **worst-case (upper-bound) shrunk placement** for reliable low-sample ranking, and **place-adjusted delta** (`E[place | condition] - E[place | baseline without condition]` to prevent the 95% play-rate dilution bias).
  - **Fix 2-item BiS bug**: Remove `list.unique` truncation in `comps_sql.aggregate_bis_items` so valid duplicate BiS builds (e.g., `2x Guinsoo's`, `2x Spear of Shojin`) preserve all 3 slots, and guarantee **3-item paired trio BiS** (falling back to top-3 complementary items by conditional delta when trio `n` is thin).
  - **Tank & Utility BiS + Best Utility Holder**: Compute dedicated **Tank BiS** (top 3 defensive items on the comp's primary frontline tank) and **Utility BiS** (Anti-heal: `Sunfire Cape` / `Morellonomicon` / `Red Buff`; Shred/Sunder: `Last Whisper` / `Evenshroud` / `Ionic Spark` / `Statikk Shiv`) plus deterministic **best utility holder** selection from the comp's non-primary-carry board units.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test)`.

#### T-071 · Game Mode Filtering (`RANKED | NORMAL | DOUBLE UP`) & Complete Set 19 Item/Trait/Unlock Catalog
- **Track**: Shared + A + B | **Depends On**: T-070 | **Status**: DONE
- **Owns Files**: `server/src/db/{schema.sql,migrate.gleam,explorer_sql.gleam,comps_sql.gleam,seed.gleam}`, `shared/src/hexglass/{domain,codec,set19_catalog.gleam}`, `client/src/ui/icons.gleam`, `client/src/views/filter_picker.gleam`
- **Interface Contract**:
  - **Game mode column & filter**: Add `queue_id` / `game_mode` (`Ranked` `1100`, `Normal` `1090`, `DoubleUp` `1160`, `AllModes`) across `matches`, `ExplorerQuery`, `/api/explorer`, `/api/comps`, and `/api/player`.
  - **Complete Set 19 item & icon catalog**: Populate all **9 base components** (fixing missing Carousel icons: `B.F. Sword`, `Recurve Bow`, `Needlessly Large Rod`, `Tear of the Goddess`, `Chain Vest`, `Negatron Cloak`, `Giant's Belt`, `Sparring Gloves`, `Spatula`), **39 craftable items**, **33 Ornn Artifacts**, **36 Radiant items**, and **Set 19 Emblems** with item category tags (`Regular | Artifact | Radiant | Emblem`) and verified Data Dragon/CDragon PNG mappings.
  - **Verified Set 19 trait breakpoints & 32 unlockables**: Centralize canonical Set 19 trait breakpoints (Bronze/Silver/Gold/Prismatic tiers) and all 32 unlockable champion conditions (including `Seraphine`, `K/DA Akali`, `Smeech`, `Sona`, `Baron Nashor`, `Rakan`, etc.) in `shared/src/hexglass/set19_catalog.gleam` so Explorer, Comps, Guides, and Collab share one source of truth.
- **Verification Gate**: `make check` + unit tests verifying 0 unmapped base/radiant/artifact icons and exact Set 19 trait breakpoints.

#### T-072 · Live OCE (`oc1` / `sea`) Set 19 Match Crawler & Live Meta Ingestion Pipeline
- **Track**: A + B (Live Ingest) | **Depends On**: T-071 | **Status**: DONE
- **Owns Files**: `server/src/ingest/{oce_crawler.gleam,riot_match.gleam,riot_http.gleam}`, `server/src/web/{router,handlers}.gleam`, `server/test/api_integration_test.gleam`
- **Interface Contract**:
  - Wire Riot's `oc1` (`sea.api.riotgames.com`) Challenger/GM/Master league ladder -> `tft-match-v1` match IDs -> Match-v5 ingestion into `public_riot` (preserving `queue_id`, `patch` `19.1`, `rank_tier`, `units`, `items`, `traits`, and match-end telemetry `level`/`gold_left`/`last_round`/`total_damage_to_players`).
  - Expose `POST /api/sync/live?region=oc1` (loopback-guarded, `429 Retry-After` rate-limited, idempotent `INSERT OR IGNORE`, strictly zero augment scraping from Match-v1) so Hexglass pulls live Set 19 OCE comps and Explorer stats immediately when `HEXGLASS_RIOT_KEY` is configured, while cleanly falling back to Set 19 seed data offline.
- **Verification Gate**: `(cd server && gleam test)` with mocked OCE Match-v5 fixtures + live smoke check.

### Category 3 — Comps, Guides, X-Tier BiS & Force Lists (`T-073`, `T-074`, `T-064`, `T-066`)

#### T-073 · Comp Detail Fixes: Carousel Component Art, Early-Game Unlock Callouts, 3-Item Carry + Tank + Utility BiS
- **Track**: Shared + A + C | **Depends On**: T-068, T-071 | **Status**: DONE
- **Owns Files**: `server/src/db/comp_guides.gleam`, `client/src/views/{comps,comp_detail}.gleam`, `client/test/comp_detail_sim_test.gleam`
- **Interface Contract**:
  - **Carousel item images**: Render real TFT component PNGs in `ITEM PRIORITY (CAROUSEL)` via `T-071`'s component icon mappings.
  - **Early-game unlock callouts**: Cross-check every comp's `starting_board` and mid-game units against `set19_catalog.gleam`'s 32 unlockables — explicitly adding **Seraphine**'s unlock condition to Ahri's `SET 19 UNLOCK CALLOUTS` and auditing every other comp guide for early/mid unlockable units.
  - **Complete 3-item BiS + Tank + Utility drawer**: Show all **3 paired BiS items** per carry (fixing the 2-item display bug), add dedicated **Tank BiS** items on the comp's main frontline unit, and add a **Utility Items & Best Holder** block (Shred/Sunder + Anti-heal + recommended holder on the board) in both the Comps `BIS` drawer and `Comp Detail` view.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

#### T-074 · Comps `X-Tier` (Cost-Grouped Unit BiS Reference: 1g / 2g / 3g / 4g / 5g / 7g)
- **Track**: Shared + A + C | **Depends On**: T-070, T-073 | **Status**: DONE
- **Owns Files**: `server/src/db/comps_sql.gleam`, `client/src/views/comps.gleam`, `client/priv/static/surface.css`, `client/test/comps_sim_test.gleam`
- **Interface Contract**:
  - Add an **X-Tier** section rendered below `S / A / B / C` tiers (plus an `X` filter chip in the Comps toolbar) containing 6 collapsible/scannable cost cards: `1-COST BIS`, `2-COST BIS`, `3-COST BIS`, `4-COST BIS`, `5-COST BIS`, and `7-COST BIS`.
  - Each card lists every Set 19 champion of that cost with their zoomed face portrait, paired 3-item BiS icons ranked by delta, avg placement, and 1-click jump to Explorer.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

- **Followed by**: `T-064` (*Best Comps to Force — Per-Patch Force Lists with Conditions*) and `T-066` (*Comp Guide Enrichment — Openers by Delta, Item-Holder Chains, Max-Cap Tables*) defined in Phase 13 above.

### Category 4 — Set 19 Collab Solver & Producer Sona Mastery (`T-075`, `T-076`)

#### T-075 · Balanced Collab Solver Math (3-Min Gate, Role Balance, Minimal Negative-Delta Subset & Viability Grade)
- **Track**: Shared + A | **Depends On**: T-070, T-071 | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/collab_solver.gleam`, `shared/test/hexglass_shared_test.gleam`, `server/src/web/handlers.gleam`
- **Interface Contract**:
  - **Minimum 3 Collab gate & count status**: Require at least **3** selected Collab units before returning comps; expose explicit selection progress (`"4 / 6 Collab champions added"` when 4 or 5 are selected).
  - **Frontline / Damage balance constraint**: Enforce hard role bounds (`>= 3 Frontline` and `>= 2 Carry/Damage` on Level 8; `>= 4 Frontline` and `>= 3 Carry/Damage` on Level 10) so boards never collapse into all-tanks or zero-frontline glass cannons.
  - **Minimal optimal subset + negative-delta scoring**: Never force all selected Collab units onto the board; score `3`-unit and `5`-unit Collab subsets plus filler units using a composite objective: `w_delta * (-unit_delta) + w_bp * trait_breakpoint_value + w_role * role_balance + w_curve * cost_curve_score` (ignoring noisy 1-of-1 solo traits unless high-value 5-costs).
  - **Collab Viability Rating (`S / A / B / C / D`)**: Grade how strong playing Collab is for the current lobby's rolled units based on subset synergy, frontline/carry balance, average unit delta, and Inspiration tempo.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript)` with tests proving balanced frontline/carry counts, 3-unit minimum gating, and subset pruning.

#### T-076 · Interactive Sona Producer Trait Picker, Variant BiS, Fast-10 Tips & Best Collab Augments
- **Track**: Shared + C | **Depends On**: T-075 | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/collab_solver.gleam`, `client/src/views/collab_builder.gleam`, `client/priv/static/surface.css`, `client/test/collab_builder_sim_test.gleam`
- **Interface Contract**:
  - **Sona Producer trait selector**: Let the user pick which band/trait Sona rolled in their game (`Heartsteel`, `K/DA`, `Ionic Spark`, `Pentakill`, `Classical`, `Beach Pop`, `Hyperpop`, `Rock`, `R&B`, `Auto Best`), dynamically recomputing the Level 10 board and **tailored Sona BiS items** for that specific Sona trait variant.
  - **UI gating & banners**: Display a clear Lumen prompt when `< 3` Collab units are selected (`"Add at least 3 Collab champions to build optimal boards"`), and show a compact notice (`"4 of 6 Collab champions added — showing best board so far"`) when 4–5 are selected.
  - **Coaching cards**: Render the **Collab Viability Crest (`S/A/B/C/D`)**, **Fast 10 Sona Roadmap Tips** (econ/HP/inspiration pacing to hit Level 10 + 15–20 inspirations), and **Best Augments for Collab** (curated econ/XP/trait/combat picks with Silver/Gold/Prismatic badges).
  - **TFT-original portraits**: Map CommunityDragon tile art for `Yunara`, `Alune`, `Kobuko`, `Smeech`, `Baron Nashor`, `Locke`, `Tibbers` where available so Collab chips show real artwork instead of monograms.
- **Verification Gate**: `(cd client && gleam test) && bash scripts/check_invariants.sh`.

### Category 5 — Data Explorer Depth, Filtering & Tab Autocomplete (`T-077`, `T-078`, `T-065`)

#### T-077 · Explorer Complete Item/Trait/Augment/Unit Filters, Verified Breakpoints & Game Mode Bar
- **Track**: A + C | **Depends On**: T-069, T-071 | **Status**: DONE
- **Owns Files**: `server/src/db/explorer_sql.gleam`, `client/src/views/{explorer,filter_picker}.gleam`, `client/src/hexglass_client.gleam`, `client/priv/static/surface.css`
- **Interface Contract**:
  - **Accurate Set 19 trait breakpoints**: Snap trait rows in Explorer to verified Set 19 breakpoints (`set19_catalog.gleam`) and tag each row with its trait tier (`Bronze | Silver | Gold | Prismatic`).
  - **Full item universe**: Include all Regular, **Ornn Artifact**, **Radiant**, and Emblem items in Explorer and `filter_picker`.
  - **Context-aware sub-filters per pivot**:
    - `ITEMS`: `ALL | REGULAR | ARTIFACTS | RADIANT | EMBLEMS`
    - `TRAITS`: `ALL | BRONZE | SILVER | GOLD | PRISMATIC`
    - `AUGMENTS*`: `ALL | SILVER | GOLD | PRISMATIC`
    - `UNITS`: `ALL | 1g | 2g | 3g | 4g | 5g | 7g`
  - **Game mode selector**: Add `RANKED | NORMAL | DOUBLE UP` chips in Explorer and Comps toolbars wired to `T-071`'s `queue_id` backend filter.
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

#### T-078 · Dynamic Best-Performing Quick Start & `Tab` Inline Autocomplete on Search/DSL Bar
- **Track**: C (Frontend UX) | **Depends On**: T-077 | **Status**: DONE
- **Owns Files**: `client/src/views/{explorer,omnibox}.gleam`, `client/src/hexglass_client.gleam`, `client/priv/static/surface.css`, `client/test/explorer_sim_test.gleam`
- **Interface Contract**:
  - **Dynamic Quick Start**: Replace hardcoded `+Ahri / +Ezreal / +Smeech / +Sona / +K/DA 3+` chips with the top-performing units and traits by shrunk delta for the active patch, scope, and game mode (with clean fallback if cohort is empty).
  - **`Tab` inline autocomplete**: As the user types in the Explorer Filter DSL bar (or `⌘K` Omnibox), compute the best prefix/fuzzy match across units, items, traits, and augments, show an inline ghost-text completion + compact suggestion strip, and accept it cleanly on `Tab` without losing focus.
- **Verification Gate**: `(cd client && gleam test)` with `Tab` completion simulation tests + `bash scripts/check_invariants.sh`.

- **Followed by**: `T-065` (*Explorer UX Pass 2 — Region Selector, Per-Patch Trends, Shareable Views*) defined in Phase 13 above.

### Category 6 — Complete Off-Meta / Conditional Comps & Top-100 Ladder (`T-079`, `T-080`)

#### T-079 · Complete Set 19 Conditional Comps Catalog, Play Tips, Holders & Artifact+2 BiS Explorer Handoff
- **Track**: Shared + A + C | **Depends On**: T-071, T-073 | **Status**: DONE
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`, `shared/src/hexglass/{domain,codec}.gleam`, `client/src/views/conditional_comps.gleam`, `client/src/hexglass_client.gleam`
- **Interface Contract**:
  - **Complete Set 19 catalog**: Expand `conditional_comps_sql.gleam` beyond 4 benchmarks to cover all high-impact Set 19 **Artifact-dependent**, **Spat/Emblem-dependent**, **Hero Augment**, and **Trait Augment** comps.
  - **Play tips & early holders**: Attach concise stage-by-stage **How to Play tips** to every conditional comp, plus **Early-Game Artifact / Emblem Holders** for Artifact and Spat comps.
  - **Artifact + 2 BiS Explorer handoff**: Clicking `EXPLORE` on an Artifact-dependent comp opens Explorer pre-loaded with the **Artifact + its 2 paired BiS items** on the carry (not just the single artifact), immediately showing the 3-item build stats and alternatives.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test)`.

#### T-080 · Top-100 Regional Ladder with Top-20 Preview & `LOAD MORE` Pagination
- **Track**: A + C | **Depends On**: T-072 | **Status**: DONE
- **Owns Files**: `server/src/db/leaderboard_sql.gleam`, `client/src/views/leaderboard.gleam`, `client/src/hexglass_client.gleam`, `client/test/t020_discovery_sim_test.gleam`
- **Interface Contract**:
  - Serve up to **Top 100** Challenger/GM players per region (backed by live Riot `tft-league-v1` when configured, with deterministic 100-player Set 19 roster fallback).
  - Render **Top 20** initially (Top-3 Gold/Silver/Bronze Podium + `#4–#20` rows) with a **`LOAD MORE (20 / 100)`** button stepping cleanly down to `#100` (and preserving search/filter across all 100 players).
- **Verification Gate**: `(cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

### Category 7 — Post-Game Coaching, Advanced 6-Axis Hexglass Review & Brand Polish (`T-061`, `T-062`, `T-063`)

- **`T-061` (Enhanced) · Game Review Shell, Econ Discipline & Advanced 6-Axis Hexglass Review**:
  - Builds on Phase 13's `T-061` spec AND upgrades `shared/src/hexglass/player_review.gleam` so all 6 Hexglass Review axes use advanced competitive criteria:
    - **Economy**: Interest-breakpoint discipline (`10g/20g/30g/40g/50g`), gold-left vs exit stage, and econ-to-board conversion.
    - **Items**: Explicit per-game checks for **Shred/Sunder** (`Last Whisper`, `Evenshroud`, `Ionic Spark`, `Statikk Shiv`) and **Anti-Heal** (`Sunfire Cape`, `Morellonomicon`, `Red Buff`), plus paired BiS fit on carries/tanks.
    - **Tempo**: Player level & board strength vs standard Set 19 stage breakpoints (`Lvl 6 @ 3-2`, `Lvl 7 @ 3-5/4-1`, `Lvl 8 @ 4-2`, `Lvl 9 @ 5-2`) and lobby average.
- **`T-062` · Contested/Pivot, Board-Strength & Max-Cap Review, Item Audit (P1)** (see Phase 13 spec).
- **`T-063` · Marketing Polish Below the Fold & Compliance Study-Hall Page** (see Phase 13 spec).

## Phase 15 — Augment Tier List & Recommended Comp Positioning (`T-081`..`T-083`)

> Driven by the 2026-12-02 reference-image review (competitor augment tier-list page + comp positioning page). Core data reality: **Riot removed augment data from the public match API in Set 13 (Patch 13.12 ban)** — public augment win-rate stats cannot be fetched or copied, and competitor sites run stale or crowd-sourced datasets. Hexglass's honest path is (a) the in-repo curated editorial catalog (`shared/src/hexglass/augment_tiers.gleam`, 54 Set 19 augments) plus (b) our own staged-offer ledger (`staged_augment_picks` / `match_augments` with `was_picked = 0/1`) — the offer-conditional estimators from `ADVANCED_STATS.md §6.4` that almost no public site can replicate. Comp positioning, by contrast, must not depend on data we may never have: official Match-v1 payloads expose only the **final board**, and per `docs/research/GAME_REVIEW_SPECS.md` the documented unit fields (`character_id, name, itemNames, rarity, tier`) do not guarantee a `position` object — so positioning ships from **authored per-archetype templates** first and is refined by **consensus aggregation** whenever position-bearing rows exist.
>
> **Numbering note**: this phase starts at `T-081` to avoid the documented ID collision between the Category 1–7 master list and the Identity/Storage/Statistics "Phase 14" block, which both reuse `T-067`..`T-075` with different meanings.

### T-081 · Ledger-Driven Augment Tier List Page (Curated Editorial + Offer-Conditional Personal/Group Stats)
- **Track**: Shared + A + C | **Depends On**: T-060 (DONE) | **Status**: DONE
- **Owns Files**: `shared/src/hexglass/{stats,domain,codec}.gleam`, `server/src/db/augment_tiers_sql.gleam`, `server/src/web/{router,handlers}.gleam`, `client/src/views/augment_tiers.gleam`, `client/src/hexglass_client.gleam`, `client/src/api/client.gleam`, `client/priv/static/surface.css`, `shared/test/hexglass_shared_test.gleam`, `server/test/augment_tiers_sql_test.gleam`, `client/test/augment_tiers_sim_test.gleam`
- **Interface Contract**:
  - **Server aggregate** (`augment_tiers_sql.gleam`): one parameterized GROUP BY over `match_augments a JOIN matches m` per `(augment_id, stage)`: `offers = COUNT(*)`, `picks = SUM(was_picked)`, `avg_place_picked = AVG(m.placement WHERE was_picked = 1)`, `avg_place_declined = AVG(m.placement WHERE was_picked = 0)`; scoped by `source_scope` (`local_personal` or `group_synced` — NEVER `public_riot`, which has no augment rows by design) + optional `patch` filter. Gleam-side math lives in shared: `pick_rate_given_offered = picks / offers` (never raw pick frequency), **offer-conditional delta** `avg_place_picked − avg_place_declined` (players who declined the same offer slot are the honest baseline, not the global average), EB shrinkage via `bayesian_shrunk_place`, and a new pure `wilson_interval(k: Int, n: Int) -> #(Float, Float)` in `stats.gleam` (z = 1.96; compiles on BOTH targets — the T-071 honesty engine will reuse it).
  - **Shared types + codec**: `AugmentTierStats(augment_id, name, rarity, curated_tier, stage_hint, note, stage, offers_n, picks_n, pick_rate, pick_rate_wilson: #(Float, Float), avg_place_picked, avg_place_declined, offer_conditional_delta, shrunk_delta, sample_size, is_low_sample)` and `AugmentTiersResponse(scope, patch, rows: List(AugmentTierStats))`. Mandatory round-trip tests. Server merges the 54-entry curated catalog with ledger aggregates — augments with zero ledger rows still render (curated-only, `offers_n = 0`).
  - **Endpoint**: `GET /api/augments/tiers?scope=personal|group&patch=19.1&stage=2-1|3-2|4-2|all` → `AugmentTiersResponse` (loopback origin guard applies; `personal` scope filters by the local player's puuid following the `ctx.local_puuid` pattern in `handle_stage_augment`).
  - **Client view** (`views/augment_tiers.gleam`, new `AugmentsView` ViewMode + `AUGMENTS` tab in the grouped nav): Silver/Gold/Prismatic segmented control; S/A/B/C tier sections in **curated editorial order** (never silently re-merchandised into a "meta tier" from thin local data); each augment card = live CDragon icon (`icons.augment_badge`), name, `icons.grade_crest` tier crest, and stat cells (every cell `num` class; `hg-row--low-sample` when `sample_size < 50`): `PICK%` (point estimate + Wilson lower bound), `AVG` when picked, `Δ` vs declined, `n` picks/offers. Stage filter chips (2-1 / 3-2 / 4-2 / all), PERSONAL | GROUP scope toggle, per-card "Open in Explorer" handoff (existing `HasAugment` filter), and a cold-start Lumen empty state when the scope has zero ledger rows ("Log picks with Alt+A to build your personal tier list") while curated tiers still render.
  - **Honesty rules**: within a tier section, re-rank by Wilson lower bound of pick rate then shrunk delta ONLY when `picks_n >= 10`; otherwise keep curated order. Wilson intervals render next to point estimates. Never show a "win rate" without its baseline.
  - **Non-Goals**: NO public augment-stat scraping or import (Riot TOS); the in-game augment popup (`views/augment_popup.gleam`) stays exactly as-is (curated badge + own history only); zero `desktop/` changes.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

### T-082 · Final-Board Position Persistence (Match-v1 `position` Decode + Additive Schema Migration + Seed Layouts)
- **Track**: A (Ingest) | **Depends On**: T-081 (sequential only — no file overlap) | **Status**: DONE
- **Owns Files**: `server/src/ingest/riot_match.gleam`, `server/src/db/{schema.sql,migrate.gleam,seed.gleam}`, `server/test/reconcile_test.gleam`, `server/test/fixtures/` (position-bearing match JSON)
- **Interface Contract**:
  - **Verify-then-decode**: FIRST verify the `position` field's presence and semantics against a live Match-v1 payload (server has live Riot plumbing; do NOT require network for tests) and document the finding in a code comment + `STATE.md`. `GAME_REVIEW_SPECS.md` documents units as `{character_id, name, itemNames[], rarity, tier}` with no guaranteed `position`, so decode it with `decode.optional_field` — the layer must work whether or not Riot includes it. Document the canonical mapping (expected: player's own half, row 0 = back row / bench side, columns 0–6) in a doc comment; store normalized `(board_row, board_col)`; `None` → NULL when absent.
  - **Schema**: `match_units` gains `board_row INTEGER` and `board_col INTEGER` (NULL = unknown). Update BOTH `schema.sql` (fresh DBs) and the mirrored `schema_sql` constant in `migrate.gleam`, plus a guarded `ALTER TABLE match_units ADD COLUMN ...` upgrade path for existing local DBs (check `PRAGMA table_info(match_units)` first so it is idempotent).
  - **Ingest**: `RiotUnit` gains `position: Option(#(Int, Int))`; `insert_participant` writes positions; existing idempotency semantics unchanged.
  - **Seed**: deterministic final-board layout generator in `seed.gleam` — pure function of comp archetype + match id (stable across runs; same output on repeated seeding): frontline units rows 2–3 center-weighted, carries rows 0–1 corners, utility adjacent to the carry. All three seeded scopes (`local_personal`, `public_riot`, `group`) get positions so positioning works offline end-to-end.
  - **Non-Goals**: no stage-by-stage boards (Match-v1 is final-board only); no Double Up partner boards; no client changes.
- **Verification Gate**: `(cd server && gleam test)` — decoder fixture test with a position-bearing payload AND a legacy payload without positions, idempotent migration test upgrading an existing DB with data intact, seed determinism test (identical layouts across two seed runs).

### T-083 · Recommended Comp Positioning (Consensus Boards + Authored Templates + Hex-Grid UI)
- **Track**: Shared + A + C | **Depends On**: T-082 | **Status**: DONE
- **Owns Files**: `server/src/db/comp_positioning_sql.gleam`, `server/src/db/comp_guides.gleam`, `shared/src/hexglass/{domain,codec}.gleam`, `client/src/views/{comp_detail,comps}.gleam`, `client/priv/static/surface.css`, `shared/test/hexglass_shared_test.gleam`, `client/test/comp_detail_sim_test.gleam`, `server/test/comp_positioning_sql_test.gleam`
- **Interface Contract**:
  - **Authored templates** (`comp_guides.gleam`): deterministic per-archetype layout function over `CompGuide` + comp units — frontline center rows 2–3, primary carry back corner, secondary carry opposite corner, utility adjacent to carry, tank mid-front. This is the day-one source for EVERY comp (renders immediately, honest `TEMPLATE` provenance badge).
  - **Consensus aggregation** (`comp_positioning_sql.gleam`): for each comp archetype (same carry/trait-signature join as `comps_sql`), over games with `placement <= 4` AND non-NULL positions: modal `(board_row, board_col)` per comp unit + consensus share (% of games at the modal cell) + per-variant sample n. Two named variants via deterministic clustering on the primary carry's column: `STANDARD` (all qualifying games) and `CORNER` (games where the primary carry ends in an outer two columns). Data-driven rows require `n >= 20` per variant; below that the server returns the authored template with `TemplateOnly` provenance.
  - **Shared types + codec**: `PositionedUnit(unit_id, name, board_row, board_col, star_target, role: Carry | Frontline | Utility, consensus_pct: Option(Float))`, `PositioningVariant(name, positioned_units: List(PositionedUnit), sample_n: Int)`, `CompPositioning(comp_id, variants: List(PositioningVariant), sample_games: Int, provenance: ConsensusData | TemplateOnly)`. Mandatory round-trip tests.
  - **Endpoint**: `GET /api/comps/positioning?comp_id=&patch=` (loopback-guarded, parameterized).
  - **Client** (`comp_detail.gleam`): new `RECOMMENDED POSITIONING` section — 4×7 hex grid of the player's half (pure SVG polygons or CSS `clip-path` hexes using token colors; zero gradients; `border-radius <= 4px` outside the hex cells), unit portraits at cells via existing `icons.unit_portrait` with cost hairlines + star badges, `STANDARD | CORNER` variant tabs (both always offered — Riot decision-diversity: multiple options, never a single command), per-unit consensus % chips (`num` class), a Carry/Frontline/Utility legend, and one positioning tip line (e.g. "vs Assassin: corner the carry and body-block with 2 frontline"). Optional polish: a small carry-corner glyph on COMPS card rows.
  - **Non-Goals**: no live in-game positioning prescriptions (HUD untouched this phase); no OCR of boards; no Double Up layouts.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`

