# Hexglass Roadmap Archive (all DONE)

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

> Driven by the 2026-12-02 full audit (`docs/history/audits/AUDIT_2026-12-02.md`) and the three research reports under `docs/research/` (competitor landscape, brand expansion, Riot-compliant Game Review specs). All coaching features are strictly **post-game** (Riot-approved use case: "training tools that allow players to view their own match histories and aggregate stats"); augment insights come only from the player's own logged picks (Riot removed augments from the API in Set 13).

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

<!-- Archived 2026-12-04 from docs/ROADMAP.md. Some Result lines sit under the wrong heading (a marking-script bug); match them by content. -->
## Phase 16 — Sitewide Audit Remediation (`T-090`..`T-116`, Milestones `M1`..`M7`)

> Source: `docs/history/audits/AUDIT_SITEWIDE_2026-12-02.md` (Pass 4). Each task names the audit finding IDs (`A-xx`) that it closes. Order of importance: correct → safe → holds under load → tested → fast → lean. **M1 and M2 block any public deploy** (the `HEXGLASS_TRUSTED_ORIGINS` flip from T-086).
>
> **Numbering note**: IDs are unique repo-wide. `T-084`..`T-086` were STATE-only work. The former duplicate Phase 14 identity block is now `T-130`..`T-138` (see Backlog).

```text
M1 Data Honesty ──► M2 Ingest Correctness ──► M3 Augment Ledger E2E
       │                                              │
       └──► M6 Client Resilience           M4 Desktop Distribution ◄┘
M5 Compliance & Guardrails (parallel, start now)
M7 Perf, Lean & Docs (parallel; T-114 commit hygiene FIRST)
```

### Milestone M1 — Data Honesty & Public-Site Blockers (P0)

#### T-090 · Player Profile Lookup by Riot ID + Real Rank (A-01, A-02, A-21)
- **Track**: A + C | **Depends On**: T-114 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/player_profile_sql.gleam`, `server/src/web/handlers.gleam` (`handle_player_profile`), `client/src/views/player_profile.gleam`, `server/test/` (new `player_profile_sql_test.gleam`)
- **Interface Contract**: Resolve `riot_id` to a PUUID with `riot_http.fetch_account_by_riot_id`. Filter `matches` by that PUUID. Get rank and LP from league-v1 `by-puuid` (`league_entries_by_puuid_url`). Delete `estimate_lp`. If there is no key or no rows, return an empty profile with `rank_label: "—"`, and the client shows an honest empty state. The `load_*` helpers return `Result`, and the handler maps a DB error to 500.
- **Non-Goals**: no new identity model (M3 owns local identity), no LP history (Riot gives no LP time series).
- **Verification Gate**: a test where two different Riot IDs return disjoint match lists. A test that an unknown ID returns 0 games and "—" rank. `make check`.
- **Result**: fetch_player_profile(conn, riot_id, region, resolve, rank_of): the Riot ID resolves to a PUUID (handler: account-v1), and matches are that PUUID's in any scope with the demo guard. Rank/LP come only from league-v1 RANKED_TFT (new riot_http.fetch_league_entries_by_puuid), else '—'. estimate_lp was deleted. An unresolvable ID returns an empty profile. Errors propagate (no more Error(_) -> []). Client: the rank pill shows UNRANKED / UNKNOWN for '—', and the graph is relabelled 'EST. LP TREND · FROM PLACEMENTS' with ~ values. Live check: a real synced player shows PLATINUM IV · 82 LP and 1 real match. Nobody#EUW shows —/0/0. Tests player_profile_sql_test (3). Gate PASS (server 93).

#### T-091 · Real Challenger Ladder from League-v1 (A-03)
- **Track**: A + C | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/leaderboard_sql.gleam`, `server/src/db/schema.sql` + `migrate.gleam` (new `ladder_cache` table), `server/src/web/handlers.gleam`, `client/src/views/leaderboard.gleam`, `client/src/views/home.gleam` (ladder card)
- **Interface Contract**: `GET /api/leaderboard?region=` reads a SQLite cache filled from `riot_http.fetch_challenger_league`, with a TTL. An unknown region returns 400. With no key, the response carries `source: "demo"`, the hard-coded roster uses placeholder names (no real players), and the UI shows a DEMO badge. Avg place and top-4 are shown only when they come from ingested matches (otherwise "—").
- **Non-Goals**: no live scouting of opponents (Hard Invariant #1).
- **Verification Gate**: a test that no real-name fixture entry exists in demo mode. A test that an unknown region returns 400. A test that the cache TTL refetches. `make check`.
- **Result**: leaderboard_sql rewritten around injected ApexFetch/NameLookup (live: Challenger+GM+Master via riot_http, account-v1 via new fetch_account_by_puuid). New tables ladder_cache (15-min TTL, stale cache on fetch failure) and riot_names (durable; at most 20 new lookups per request). Games = league wins+losses. Avg/top-4/win and top units come only from real ledger rows (avg_place 0.0 = unknown, shown as '—'). No key and no cache gives 100 'Demo Player N' rows with source 'demo' and a DEMO badge. The real-name roster was deleted. Shared: LeaderboardResponse.source (optional decode, default 'riot') with a round-trip test. Handler: unknown region 400 and alias normalization (na -> NA1). Client: DEMO badge, '—' for unknown stats on the ladder and HOME, and a 'LADDER IS EMPTY' state. Live: NA1 apex is still empty, so riot/0 entries; XYZ gives 400. Tests leaderboard_sql_test (5), router 400, shared round-trip, client demo badge. Gate PASS (server 99, client 80).

#### T-092 · Honest News Feed (A-04)
- **Track**: A + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/news_feed.gleam`, `client/src/views/news_feed.gleam`, `client/src/views/home.gleam` (news card)
- **Interface Contract**: Each item carries `as_of`. The UI labels the feed "CURATED · as of <date>". Check every URL by hand, and remove any that do not resolve. Optional: a cached fetch from an official RSS/JSON source behind a feature flag.
- **Verification Gate**: a test that every item has a non-empty `as_of` and an `https://` URL. `make check`.
- **Result**: NewsResponse.as_of (shared, optional decode, round-trip test). news_feed.as_of = 2026-12-03 with a re-check rule. All 7 URLs were verified live (HTTP 200; a made-up path on the same site returns 404, so the 200s are real). The client news header reads 'CURATED · AS OF <date>'. Deviation: as_of is feed-level, not per item (items keep date_label). Test news_feed_is_dated_and_https_test. Gate PASS (shared 27, server 100).

#### T-093 · Demo-Data Isolation (A-10)
- **Track**: A + C | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/{schema.sql,migrate.gleam,seed.gleam}`, `server/src/config.gleam`, every `server/src/db/*_sql.gleam` read path (WHERE clause only), `client/src/hexglass_client.gleam` (banner), `client/priv/static/surface.css`
- **Interface Contract**: `matches.is_demo INTEGER NOT NULL DEFAULT 0` (idempotent ALTER, same pattern as T-082). The seed writes `is_demo = 1`. The seed runs only when `trusted_origins == []` (local mode) or `HEXGLASS_SEED_DEMO=1`. Aggregates leave out demo rows as soon as any non-demo row exists in the scope. `/api/status` returns `demo_data: Bool`, and the client shows a DEMO banner and drops "TELEMETRY LIVE" while it is true.
- **Verification Gate**: a migration test on a legacy DB. A test that mixed demo and real rows aggregate only the real rows. `make check`.
- **Result**: matches.is_demo (schema + pre-schema ALTER like queue_id, idx_matches_live). NEW db/demo.gleam: live_rows_only(alias) guard (demo rows count only while their scope has no real rows) applied to explorer, comps, augment tiers, conditional comps (both queries), profile and positioning; demo_data_visible for /api/status demo_data. seed.mark_demo_rows (idempotent, seed prefixes only). config.seed_demo (HEXGLASS_SEED_DEMO; default on locally, off in trusted mode), and the server skips the seed when off. Client: StatusInfo.demo_data, and the HOME kicker reads DEMO DATA in place of TELEMETRY LIVE. Fixed alongside: comp_positioning carry subquery compared m.puuid = m.puuid (always true), so the carry was picked from all 8 players' units; now u.puuid = m.puuid. Live check: public scope now counts only the 8 real players. Tests: demo_isolation_test (3), seed_demo_defaults_test, client demo_data test. Gate PASS (server 90, client 79).

#### T-094 · Sample-Size Honesty Sitewide (A-11)
- **Track**: Shared + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/stats.gleam` (`assign_comp_tier`), `shared/test/hexglass_shared_test.gleam`, `client/src/views/{home,comps,player_profile}.gleam`, `client/test/{home,comps}_sim_test.gleam`
- **Interface Contract**: S and A tiers need `sample_size >= 20`. Below that, the tier is `TierC` with the "UNRANKED" label, or a new `Unranked` constructor with a codec round-trip. Every comp row and card on HOME, COMPS, and PROFILE carries `hg-row--low-sample` and the `LOW` badge when n < 50. HOME TOP TRENDS sorts by shrunk delta, with a floor of `n >= 5`.
- **Verification Gate**: a shared test that n = 4 with a perfect record is not S. Sim tests that assert the class on HOME and COMPS rows. `make check`.

### Milestone M2 — Ingest Correctness & Live Sync (P0/P1)
- **Result**: stats.assign_comp_tier caps n<20 at B (no new type; n<3 stays C), and the old n=12 S/A test expectations moved to n=25. New primitives.low_n_badge. hg-row--low-sample + LOW badge on HOME comp rows, HOME trend rows, COMPS cards and PROFILE played unit/trait rows. HOME TOP TRENDS sorts by |shrunk_place - baseline| with n>=5. Tests: shared tier cap, client low_sample_comps_carry_invariant_class_test. Gate PASS (client 76).

#### T-095 · Atomic Participant Ingest (A-07)
- **Track**: A | **Depends On**: T-114 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/riot_match.gleam`, `server/test/reconcile_test.gleam`
- **Interface Contract**: `insert_participant` runs inside `BEGIN IMMEDIATE` / `COMMIT` with `sqlight.exec`, and runs `ROLLBACK` on any error. The existence check moves inside the transaction. `ingest_and_reconcile` and `ingest_public_match` keep their signatures.
- **Verification Gate**: a test that a forced failure on a unit insert leaves zero rows for that `(match_id, puuid)`, and that a retry then ingests the full board. `make check`.
- **Result**: insert_participant runs in BEGIN IMMEDIATE/COMMIT with ROLLBACK on error (rows moved to insert_participant_rows). Test participant_ingest_is_atomic_test forces a failure with a SQLite trigger: 0 partial rows, then a retry writes the full board. Gate PASS (server 80).

#### T-096 · Per-Participant Rank on Crawl (A-08)
- **Track**: A | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/oce_crawler.gleam`, `server/src/ingest/riot_match.gleam` (`ingest_public_match` signature), `server/test/` crawler tests
- **Interface Contract**: Only the seed Challenger PUUIDs get `Challenger`. Other participants get a rank from a cached league `by-puuid` lookup, within the rate budget, or `rank_tier = 0` (unknown). Rank-floored queries leave out unknown ranks.
- **Verification Gate**: a fixture lobby with 1 known Challenger stores exactly 1 Challenger row. `make check`.
- **Result**: riot_match.ingest_public_match now takes rank_of: fn(puuid) -> RankTier. The crawler passes the seed tier only for its seed PUUIDs and AllRanks (stored 0 = unknown) for the rest of the lobby, so rank-floored queries no longer count Master/GM lobby members as Challenger. Test only_seed_players_get_the_seed_rank_test (real fixture: exactly 1 Challenger row). Gate PASS (server 101).

#### T-097 · Verify Live Payload, Map Patch + Live IDs (A-09, A-29, T-082 follow-up)
- **Track**: Shared + A | **Depends On**: Riot dev key | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/riot_ids.gleam` (NEW), `server/src/ingest/riot_match.gleam`, `server/test/riot_live_payload_test.gleam` (NEW), `server/test/fixtures/riot_v1_live_set19.json` (NEW, anonymized), `shared/test/hexglass_shared_test.gleam`
- **Result**: 12 live ranked Set 19 matches were sampled. `game_version` is `"TFT Unreal Version ?.?.?.?"` (no numbers), so the patch falls back to the active patch (`shortcut:` marker, upgrade at 19.2: a `game_datetime` patch calendar). Units carry no `position`. All IDs use the `DA_` scheme (`DA_KSante19`, `DA_Bodyguard19`, `DA_EdgeOfNight`, `DA_Mosher19_Emblem`). `riot_ids.{unit_id,trait_id,item_id}` maps them to catalog IDs at decode time: units 94/94, and all items in the fixture resolve to the catalog. Cost = `rarity + 1`, but 5-costs and 7-costs both report rarity 4.

#### T-117 · Reconcile the Set 19 Catalog with Live Data (A-30)
- **Track**: Shared + C | **Depends On**: T-097 | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/{set19_catalog,collab_solver,riot_ids}.gleam`, `client/src/ui/icons.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Sources**: Riot Data Dragon 16.23.1 (`tft-champion.json`, `tft-trait.json`, `tft-item.json`: authoritative Set 19 names and costs, with `DA_` keys) plus 70 live ranked Set 19 matches (560 boards) for the unit → trait membership, which Data Dragon does not give.
- **Result**: Units: all 94 names and costs already matched. Traits: all 28 non-unique names already matched. 16 units had wrong trait lists: removals backed by 2–35 boards each, and additions accepted only when they explain every board's `num_units` with emblems counted. Items: 4 stale names fixed (Void Staff, Striker's Flail, Spirit Visage, Kraken's Fury, plus their Radiants). Emblems: Renegade added, and Hyperpop/Encore/Prodigy/Trickshot removed (not in Set 19). Artifacts: 6 added, 7 removed. Added Frying Pan and `special_items()` (Tactician's Cape/Crown/Shield, Chalice, Randuin's, Zeke's). `riot_ids` gained the Data Dragon trait aliases (GlitterBomb→Hyperpop, Heavenscale→GuFeng, emblem capitalization variants) and the new item aliases.
- **Live resolution (70 matches)**: units 4855/4855, items 6636/6674 (the rest are trait tokens such as Gu Feng scrolls, Bard's horn, Zz'Rot Portal, and Riot's own `TFT_Emblem_CHANGEME` placeholder), traits 6211/6257 (only Seraphine's Superstar/Rising Star form traits are unnamed).
- **Known limits**: Seraphine has 3 forms (`DA_Seraphine19_{Indie,…}`) that all collapse to `TFT19_Seraphine`, and the catalog cannot represent form-specific traits. K/DA and Collab `num_units` do not equal their member counts (special trait counting), so their membership was only checked by removal.

#### T-118 · Off-Meta Artifact Comps Use Non-Set-19 Artifacts (A-32)
- **Track**: A + Content | **Depends On**: T-117 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/{conditional_comps_sql,seed,comp_guides}.gleam`, `shared/src/hexglass/{unit_intel,collab_solver}.gleam`, `client/src/views/fundamentals.gleam`, `client/test/{comps_sim,icons}_test.gleam`, `server/test/conditional_comps_catalog_test.gleam` (NEW)
- **Replacements** (Set 19 pool per Data Dragon 16.23.1, with each artifact's mechanic matched to the comp's need): Ezreal comp: Sniper's Focus → **Rapid Firecannon** (+1 range that grows on kills, the same backline range role; comp id `cond_artifact_ezreal_rfc`). Leona comp: Unending Despair → **Mogul's Mail** (resist stacks while tanking and gold at full stacks; the artifact live players most often put on Leona and Thresh across 70 matches; comp id `cond_artifact_leona_moguls`, and the early holder Amumu → Jax because Amumu is no longer Bodyguard). `unit_intel` generic artifact suggestions: Sniper's Focus → Blighting Jewel (AP), Rapid Firecannon (AD), Lightshield Crest (utility). Seed demo rows use the same artifacts.
- **Renamed-item text**: "Guardbreaker", "Redemption" and regular-item "Statikk Shiv" were changed to Striker's Flail, Spirit Visage and Void Staff in the default BiS lists, the `unit_intel` combos, the comp guide opener, the Fundamentals tips and the seeded catalog JSON.
- **Fixed alongside**: `seed_extended_items_if_missing` ran on every boot with `INSERT OR IGNORE` on a table with no unique key, so it added a copy of all 21 demo item rows each server start. It now uses a `NOT EXISTS` guard.
- **Tests**: every artifact trigger and paired-BiS name of a conditional comp is in `set19_catalog`. Comp text does not name retired items. The seed is idempotent across 3 boots.

#### T-119 · Discovered Artifact Comps Use Placeholder Content (A-33)
- **Track**: A | **Depends On**: T-118 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`
- **Interface Contract**: The ledger-discovered artifact comps (`conditional_comps_sql.gleam:80-99`) give every holder the same `paired_bis_items: ["Spear of Shojin", "Jeweled Gauntlet"]` and `early_holders: ["Seraphine", "Lux"]` (Thresh, a tank, gets AP carry items), and their labels are `humanize_id` fragments ("OrnnHorizonFocus", "MogulsMail"). Use the catalog display names, the holder's role BiS (`collab_solver` role defaults), and the real co-holder data, or leave those fields empty.
- **Verification Gate**: a test that a discovered tank comp gets no AP-carry BiS and that its label is the catalog name. `make check`.
- **Result**: Discovered artifact/emblem comps now take the holder's name, real cost and first 2 role BiS items from unit_intel (a tank gets Warmog's/Gargoyle, not AP items), the trigger label from set19_catalog display names, and early holders from other <=3-cost units seen holding the same item (else []). The 'Seraphine, Lux' and 'Shojin + JG' placeholders and carry_cost 4 are gone. Test discovered_tank_comp_uses_real_content_test. Gate PASS (server 107).

#### T-120 · Authored Conditional-Comp Stats Are Not Measured (A-34)
- **Track**: A + C | **Depends On**: T-093 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`, `client/src/views/conditional_comps.gleam`
- **Interface Contract**: The authored comps hard-code `sample_size`, `avg_place`, `top4_rate`, `win_rate` and `play_rate` (for example Ezreal n=46, avg 3.41). Nothing measured these numbers. Compute them from the ledger for the comp's trigger + carry, or show "—" with an `EDITORIAL` badge when n = 0.
- **Verification Gate**: a test that an authored comp with no ledger rows reports n = 0 and no invented rates. `make check`.
- **Result**: conditional_comps_sql.measure: each authored comp takes stats from the ledger rows for its trigger item on its carry, or n=0 with zeroed rates (no more hard-coded n=46/avg 3.41 shown as data). Augment-triggered comps stay editorial until augment ledger rows exist. Client: n=0 renders an EDITORIAL badge with '—' AVG/TOP4 and hides delta/win/play. Tests authored_comps_report_measured_or_zero_stats_test, unmeasured_comp_renders_editorial_test. Gate PASS (server 108, client 82).

#### T-098 · Region Validation (A-19)
- **Track**: A | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/riot_http.gleam` (`platform_from_string` → `Result`), `server/src/web/handlers.gleam`, `server/test/router_test.gleam`
- **Interface Contract**: An unknown region returns 400 `{"error":"unknown region"}` on `/api/sync/live` and `/api/leaderboard`. The default stays `oc1` when the param is absent.
- **Verification Gate**: router tests for `region=zz` → 400. `make check`.
- **Result**: riot_http.parse_platform -> Result (NA aliases added) is the single platform table, and platform_from_string delegates to it. The handle_sync_live guard reject_unknown_region returns 400 'unknown region'. The ladder region is validated in T-091. Test sync_live_rejects_unknown_region_test. Gate PASS (server 81).

#### T-099 · Background Sync Job + Schedule (A-18)
- **Track**: A | **Depends On**: T-095, T-098 | **Status**: DONE (2026-12-02)
- **Owns Files**: new `server/src/sync/live_sync_job.gleam`, `server/src/hexglass_server.gleam`, `server/src/web/{router,handlers}.gleam`, `server/src/config.gleam`
- **Interface Contract**: `POST /api/sync/live` starts a supervised process and returns `202 {job_id}`. `GET /api/sync/status` reports progress and the last result. Only one job runs at a time (a second POST returns `409`). The optional `HEXGLASS_SYNC_INTERVAL_MIN` starts a periodic crawl. The Riot rate budget is shared across the job.
- **Verification Gate**: a test that two concurrent POSTs give 202 + 409. A smoke test with no key gives a 503 job result. `make check`.

### Milestone M3 — Augment Ledger End to End (P0)
- **Result**: NEW sync/live_sync_job.gleam over Erlang FFI (sync_start/sync_running/sync_last in hexglass_http_ffi.erl): a registered worker (atomic register/2, so the second start is refused and the worker killed), and the last result JSON in persistent_term (a crash records a failed result). POST /api/sync/live returns 503 with no key (synchronous), 202 {job_id}, or 409 while running. NEW GET /api/sync/status {running, last}. handlers.live_sync_run is the job body. config.sync_interval_min (HEXGLASS_SYNC_INTERVAL_MIN, 0 = off) with a scheduled ticker in hexglass_server that skips a tick when busy. Live check: 202, 409, then status finished with the synced report (8 participants). Tests live_sync_job_test (2), sync_interval_defaults_off_test. Gate PASS (server 104).

#### T-100 · Real Local Identity (A-05a) — supersedes old Phase 14 identity T-067/T-068 scope where they overlap
- **Track**: A + C | **Depends On**: T-090 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/hexglass_server.gleam`, `server/src/config.gleam`, new `server/src/db/local_profile.gleam`, `server/src/web/handlers.gleam`, `client/src/views/home.gleam` ("SET UP PROFILE" CTA)
- **Interface Contract**: `POST /api/profile/local {riot_id, region}` resolves and stores the PUUID. `Context.local_puuid` reads it at request time instead of the literal `"local_player"`. Seed rows keep `local_player` under `is_demo = 1` (T-093).
- **Verification Gate**: a test where reconcile with a payload that contains the stored PUUID returns `reconciled: 1`. `make check`.
- **Result**: NEW local_profile table (singleton) + db/local_profile.gleam (get/set/puuid_or). handlers.local_puuid(ctx) (stored PUUID, else the ctx default) replaces every ctx.local_puuid use: personal augment tiers, stage pick, reconcile. NEW GET/POST /api/profile/local (POST resolves the Riot ID through account-v1; 404 when not found or no key; 400 for a bad shape). Client: api.set_local_profile, SetLocalProfile/LocalProfileSaved, a 'SET AS MY PROFILE' button and a 'MY PROFILE · Name#TAG' label on the Profile view. Seed rows keep local_player (is_demo). Not done: the client does not read GET /api/profile/local at startup yet. Tests stored_profile_drives_reconcile_test (reconciled:1 while ctx still says local_player), saved_local_profile_is_shown_test. Gate PASS (server 105, client 81).

#### T-101 · Server-Side "Reconcile Latest Match" (A-05c)
- **Track**: A | **Depends On**: T-100, T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/web/{router,handlers}.gleam`, `server/src/ingest/riot_match.gleam`
- **Interface Contract**: `POST /api/reconcile/latest` fetches the newest match ID for the local PUUID (`fetch_match_ids`, count 1), then `fetch_match_by_id`, then `ingest_and_reconcile`. It is idempotent (a second call reconciles 0). The old body-based `/api/reconcile` stays for tests and manual import. Note (A-31): its decoder (`decode_match_json`) expects a custom flat shape, not Riot's `metadata`/`info` envelope. The new path must use `decode_riot_v1_match_json`.
- **Verification Gate**: an offline test with an injected fetcher. `make check`.
- **Result**: riot_match.reconcile_latest(conn, puuid, fetch_latest) decodes the official Match-v1 envelope (closes A-31 for this path) and runs ingest_and_reconcile into local_personal. NEW POST /api/reconcile/latest: 503 with no key, 409 with no local profile; otherwise match-v1 by-puuid ids?count=1, then the match by id, then reconcile; 502 with a reason on fetch failure. Test reconcile_latest_is_idempotent_test (real fixture: 1 then 0, plus the error path). Gate PASS (server 106).

#### T-102 · Desktop LCU Watcher Runtime (A-05b)
- **Track**: D (desktop) | **Depends On**: T-101 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/src/lib.rs`, `desktop/src-tauri/Cargo.toml` (add a minimal HTTP client; **ask before adding the dependency**)
- **Interface Contract**: Read the official lockfile. Poll `/lol-gameflow/v1/gameflow-phase` over the LCU local HTTPS endpoint every 5 s, and only while the client runs. On the existing `observe()` → `true` edge, call `POST http://127.0.0.1:4180/api/reconcile/latest` with retry and backoff. No memory APIs, and no capture.
- **Verification Gate**: `cargo test` covers the lockfile → URL/auth build and the edge-trigger debounce. `bash scripts/check_invariants.sh`.

### Milestone M4 — Desktop Distribution (P0/P1)
- **Result**: Dependency approved by the user: reqwest 0.13 (blocking + native-tls; the OS TLS stack on macOS/Windows; rustls was rejected because it pulled aws-lc-sys/cmake and quinn). NEW src/lcu_watcher.rs started from setup(): reads the official lockfile (Windows/macOS defaults, HEXGLASS_LOCKFILE override; does nothing while the client is closed), polls https://127.0.0.1:<port>/lol-gameflow/v1/gameflow-phase every 5s with riot:<token> basic auth (self-signed LCU cert accepted for that loopback client only), and feeds the existing PhaseTracker. On the post-game edge, POST /api/reconcile/latest is retried after 45/60/120/240s until reconciled > 0. No memory APIs (invariant greps pass). Tests: 5 new cargo tests (URL, lockfile override, retry bounds, body parse, edge once per match). NOT verified: a live League client session.

#### T-103 · Release-Build API Base + Server Sidecar (A-06)
- **Track**: C + D | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/api/client.gleam` (one `api_base()` helper used by every URL), new `client/src/api_base_ffi.mjs`, `desktop/src-tauri/tauri.conf.json`, `.github/workflows/release.yml`
- **Interface Contract**: `api_base()` returns `""` on http(s) origins (the dev proxy and same-origin public deploy) and `http://127.0.0.1:4180` on `tauri:` origins. Bundle the Erlang release as a Tauri sidecar, or document a required launch step in `docs/API_SETUP.md` if the sidecar is deferred.
- **Verification Gate**: a client unit test for `api_base` on both origins. A packaged overlay loads `/api/status`.
- **Result**: client api_base_for(origin): relative on web origins, http://127.0.0.1:4180 on tauri://localhost and http(s)://tauri.localhost (new api_base_ffi.mjs current_origin). All 15 /api URLs go through api_base(). Wiring: router.gleam answers CORS (echoes allowed Origin, Vary) and OPTIONS preflight 204 for guard-passing origins only. The sidecar bundle is DEFERRED, and the launch step is documented in docs/API_SETUP.md. Tests: 2 client api_base tests, 3 router CORS tests (tauri 200+ACAO, preflight 204, evil 403 with no ACAO). Gate PASS.

#### T-104 · Tauri CSP (A-17)
- **Track**: D | **Depends On**: T-103 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/tauri.conf.json`
- **Interface Contract**: `app.security.csp` allows `'self'`, `connect-src http://127.0.0.1:4180`, and `img-src` for `'self'`, `ddragon.leagueoflegends.com`, and `raw.communitydragon.org`. No `unsafe-eval`.
- **Verification Gate**: `cargo check`. The overlay renders with images and API data and has no CSP console errors.
- **Result**: tauri.conf.json app.security.csp: default-src 'self'; img-src self/data/ddragon/raw.communitydragon (the only remote hosts the client uses, verified by grep); connect-src self, ipc:, http://ipc.localhost, http://127.0.0.1:4180; script-src 'self' (no unsafe-eval); style-src adds 'unsafe-inline' for style attributes; object-src none; frame-ancestors none. devCsp also allows the Lustre dev server http/ws://localhost:1234. cargo check validates the config (tauri-build schema). NOT verified: the packaged overlay at runtime (needs a desktop build).

#### T-105 · Windows Bundles (A-27)
- **Track**: D | **Depends On**: T-103 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/tauri.conf.json` (`bundle.targets`), `.github/workflows/release.yml`
- **Interface Contract**: Add `msi` and `nsis` targets and a `windows-latest` release job (draft release, unsigned until a cert exists).
- **Verification Gate**: the release workflow produces a Windows artifact on a tag dry-run.

### Milestone M5 — Compliance & Guardrails (P1, parallel)
- **Result**: bundle.targets 'all' (each platform bundles its own formats: dmg/app on macOS, msi/nsis on Windows). release.yml already had a windows-latest matrix job, which bundled nothing while the targets were dmg/app only. Draft release, unsigned. NOT verified: a tag dry-run of the release workflow (needs GitHub Actions).

#### T-106 · In-Game Augment Popup Policy Decision (A-13)
- **Track**: C + Docs | **Depends On**: **user decision** | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/views/augment_popup.gleam`, `client/src/views/hud_strip.gleam`, `docs/COMPLIANCE.md`
- **Interface Contract**: Option A (recommended): in game, show only the logger (name + "logged"). The tiers and stats move to the post-game AUGMENTS page. Option B: keep the tiers, with a dated, cited Riot policy note in `docs/COMPLIANCE.md` that explains why curated tiers are not a "pick this now" prescription.
- **Verification Gate**: a sim test that the popup renders no `grade_crest` (Option A). `make check`.
- **Result**: Option A chosen by the user ('do what's best'). augment_popup.gleam is now a logger only: offer name + rarity + LOG PICK. The tier crest, editorial note and personal-ledger stats were removed, the PopupConfig.personal_rows field was dropped, and the title reads 'AUGMENT LOGGER'. The popup test now asserts that no tier crest, PERSONAL LEDGER or avg stats show in game. The decision is recorded in docs/COMPLIANCE.md. Also removed an unused import left by T-121. Gate PASS.

#### T-107 · Harden `check_invariants.sh` (A-12)
- **Track**: Harness | **Depends On**: T-094 (so that the new #4 check passes) | **Status**: DONE (2026-12-02)
- **Owns Files**: `scripts/check_invariants.sh`, new `client/test/invariant_numeric_test.gleam`
- **Interface Contract**: Add these checks: `border-radius` > 4px in `client/priv/static/*.css` and `client/src/**`; unquoted `#rrggbb` in `client/src/**/*.gleam`; desktop greps for `WriteProcessMemory|CreateRemoteThread|LoadLibrary|task_for_pid|vm_read`; `server/` and `client/` `gleam.toml` path deps only to `../shared`. Invariant #4: a sim test renders each stat-bearing view from fixtures and asserts that every numeric stat cell has `num` and that every n < 50 row has `hg-row--low-sample`.
- **Verification Gate**: each new grep fails on a planted violation (manual check). `make check` is green.

### Milestone M6 — Client Resilience & UX (P1)
- **Result**: check_invariants.sh now also catches WriteProcessMemory/CreateRemoteThread/VirtualAllocEx/LoadLibrary/task_for_pid/vm_read_overwrite in desktop/, unquoted #rrggbb in client .gleam, border-radius >4px in client/src and priv/static, and sibling path deps other than ../shared (server/client) or any (shared). Each new rule was proven with a planted violation (caught, then removed). Invariant #4: NEW client/test/invariant_numeric_test.gleam (every numeric explorer <td> has num, with a >=10-cell guard, and n<50 rows carry hg-row--low-sample). AGENTS.md's enforcement claim was already corrected in T-115. Gate PASS (client 78).

#### T-108 · Per-Panel Error States (A-14)
- **Track**: C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/hexglass_client.gleam` (`*Loaded(Error(_))` branches), `client/src/ui/primitives.gleam` (one `error_state` primitive), the affected views
- **Interface Contract**: Map `rsvp.Error` to `Offline | ClientError(status) | ServerError(status)`. Each panel (ladder, news, profile, guide, bookmarks, catalog) shows its own message and a RETRY button. "API OFFLINE" appears only on network failure.
- **Verification Gate**: sim tests for 500 → "server error" and network → "API OFFLINE" on two panels. `make check`.
- **Result**: api.error_label maps rsvp errors to API OFFLINE / SERVER ERROR nnn / REQUEST ERROR nnn / BAD RESPONSE / BAD REQUEST URL, and is used in every *Loaded(Error) branch (Explorer, Comps, Conditional, Augments, Guide, Ladder, News, Profile). The guide, ladder, news and profile branches were silent before. A shell-level primitives.error_strip with RETRY (re-dispatches SelectViewMode for the current view) shows on HOME/Ladder/News/Profile, which render no error themselves. Navigation clears a stale error. CSS .hg-error-strip uses tokens only. Tests panel_error_sim_test (3). Gate PASS (client 75).

#### T-109 · Query-String Encoding (A-15)
- **Track**: C | **Depends On**: T-103 (same file) | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/api/client.gleam`
- **Interface Contract**: Every query value goes through `uri.percent_encode`.
- **Verification Gate**: a unit test where `"A&B+C#NA1"` round-trips to the expected URL. `make check`.
- **Result**: client query_value = uri.percent_encode plus '+' -> %2B (Gleam keeps '+', which query parsers read as a space; caught by the test). Applied to patch, comp_id, region, stage, riot_id (the manual '#' replace was removed) and the bookmark id. Test query_values_are_percent_encoded_test. Gate PASS (client 72).

#### T-110 · Augment Display Names Everywhere (A-16)
- **Track**: A + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/explorer_sql.gleam` (name lookup), `server/src/db/seed.gleam` (ID casing), `server/test/explorer_sql_test.gleam`
- **Interface Contract**: The name lookup ignores case against the CDragon and curated catalogs. A seeded augment ID matches a catalog key.
- **Verification Gate**: a test that no `ByAugment` row has `display_name == entity_id` for catalog augments. `make check`.
- **Result**: explorer_sql resolve_augment_label maps ByAugment entity IDs to the curated augment_tiers display name (exact ID, ignoring case), with the raw ID as fallback. This fixes the HOME TOP TRENDS raw IDs. Test by_augment_rows_use_display_names_test. Gate PASS (server 83).

#### T-111 · Narrow-Width HOME Hero (A-28)
- **Track**: C (CSS) | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/priv/static/surface.css`
- **Interface Contract**: The hero CTA row wraps below 960 px, and both CTAs stay visible at 800 px.
- **Verification Gate**: a manual check at 800×600 and 1440×900. `make check`.

### Milestone M7 — Performance, Lean & Docs Hygiene (P2, parallel)
- **Result**: The root cause was wider than the hero: .hg-shell (and .hg-main) had implicit grid columns sized to their widest child, so the whole app rendered 1179px wide and clipped on any window under ~1180px. Fix: grid-template-columns: minmax(0, 1fr) on both, KPI grid auto-fit, .hg-table-wrap overflow-x:auto, and the explorer baseline bar plus scope chips wrap. Verified in the browser: all 11 routes have 0 clipped controls at 800x600, and 1440x900 is unchanged. CSS only. Gate PASS.

#### T-114 · Commit Hygiene + DB Path (A-24, A-20) — do this FIRST
- **Track**: Harness | **Depends On**: none | **Status**: DONE (2026-12-04) — the working tree landed on `main` through PRs #1..#7. The stray `server/priv/hexglass.db` is git-ignored and was left in place.
- **Owns Files**: `.gitignore`, `server/src/config.gleam`, `server/src/hexglass_server.gleam`
- **Interface Contract**: Commit the 93-file working tree in reviewable slices on a branch, with CI green. Add `HEXGLASS_DB_PATH` (default `hexglass.db`). `.gitignore` covers `*.db`, `*.db-shm`, and `*.db-wal`. Delete the stray empty `server/priv/hexglass.db` (after confirming with the user).
- **Verification Gate**: `git status` is clean. CI is green on the branch. `make check`.
- **Result**: `HEXGLASS_DB_PATH` (default `hexglass.db`) in `config.gleam`, used by `hexglass_server.gleam`. `.gitignore` now covers `*.db`, `*.db-shm` and `*.db-wal`, so both `server/hexglass.db` and the stray `server/priv/hexglass.db` are ignored. `.env.example` documents the variable. Test `db_path_defaults_and_overrides_test`.

#### T-112 · Profile Query Batching + Child Indexes (A-22)
- **Track**: A | **Depends On**: T-090 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/player_profile_sql.gleam`, `server/src/db/{schema.sql,migrate.gleam}`
- **Interface Contract**: At most 4 queries for each profile (matches, units+items JOIN, traits, augments). Add `idx_units_match`, `idx_items_match`, and `idx_traits_match` on `(match_id, puuid)`.
- **Verification Gate**: the existing profile tests stay green. A migration test covers the new indexes.
- **Result**: Profile loads in 4 queries (matches, units LEFT JOIN items, traits, augments) via a shared recent_match_ids() subquery (numbered param ?1), folded in Gleam with unit and slot order kept. New indexes idx_matches_puuid, idx_units_match, idx_items_match, idx_traits_match (schema + migrate mirror). Covered by two_riot_ids_get_disjoint_profiles_test (item slot order after the join).

#### T-113 · Single-Source Shrinkage Prior (A-23)
- **Track**: A | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/explorer_sql.gleam`
- **Interface Contract**: The SQL sort binds `stats.default_prior_weight` as a parameter. The hard-coded `10.0` goes away.
- **Verification Gate**: `explorer_sql_test` is green.
- **Result**: shrunk_place_expr builds its SQL from stats.default_prior_weight, so the hard-coded 10.0 is gone. Test sort_prior_matches_shared_prior_weight_test. Gate PASS (server 82).

#### T-115 · Roadmap & Architecture Reconciliation (A-25)
- **Track**: Docs | **Status**: DONE (2026-12-02)
- **Result**: Phases 0–15 moved to `docs/history/ROADMAP_ARCHIVE.md` (statuses DONE). The duplicate identity block was renumbered to T-130..T-138 (Backlog). STATE history moved to `docs/history/STATE_ARCHIVE.md`, and `STATE.md` is now a short ledger with an execution queue. AGENTS.md now has a read-one-block loop and an accurate invariant-enforcement claim. DESIGN_SYSTEM has a Recorded Exceptions list. ARCHITECTURE §3 lists all 20 live routes. Agent-read docs went from about 172 KB to about 45 KB.

#### T-116 · Split `hexglass_client.gleam` by Job (A-26)
- **Track**: C | **Depends On**: M6 (avoid merge churn) | **Status**: DONE (2026-12-03, phase 1 of the split)
- **Owns Files**: `client/src/hexglass_client.gleam`, new `client/src/app/{route,model}.gleam` + per-hub update modules
- **Interface Contract**: Move only, with no behavior change. Keep the `Msg` and `Model` contracts stable for the tests.
- **Verification Gate**: client tests are unchanged and green. `make check`.
- **Result**: Decision ("do what's best"): extract the shared types now, and move hub logic out only when that hub is next edited. NEW `client/src/app/model.gleam` holds `ViewMode`, `Theme`, `Model` and `Msg` (247 lines, type imports only). `hexglass_client.gleam` (2658 → 2461 lines) imports them and keeps init/update/view/app. All 18 test files were migrated by script (unqualified imports from `app/model`; qualified uses via `app_model.`, because tests use local `model` variables). Pure move: 0 warnings, all 82 client tests unchanged and green, and the hubs render live. **Next steps (do when a hub is touched)**: move that hub's `update` branches and view helpers into `app/<hub>.gleam`, importing `app/model`. The 1313-line `update` case is the remaining size.


#### T-121 · Client Ladder Fabrications: OTP Score, Force Rate, Double Up Transform (A-36)
- **Track**: C | **Depends On**: T-091 | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/views/leaderboard.gleam`, `client/test/*leaderboard*`
- **Interface Contract**: `otp_profile` makes up "OTP score", "force rate %" and "LP climbed forcing" from hard-coded per-champion constants (`"smeech" -> #("Jazz Smeech", 68, 412)` …), and the DOUBLE UP toggle rewrites the ranked rows (`lp - 140`, `top4 + 4.5`, `games / 2`). Remove the made-up metrics, or compute them from real ledger rows (share of a player's games on their most-played carry). Make DOUBLE UP read `queue=RANKED_TFT_DOUBLE_UP` from league-v1, or hide it.
- **Verification Gate**: a sim test that no OTP/force/climb number shows without ledger data, and that DOUBLE UP never changes the ranked rows. `make check`.

- **Result**: Removed otp_profile/compute_otp_score (hard-coded per-champion 'force %', 'LP climbed forcing', 'OTP score'), the COMP OTP CLIMB sort and the DOUBLE UP tab, which rewrote ranked rows (lp-140, top4+4.5, games/2). The sort/queue types keep one variant until T-116. Cards show LP, real games, ledger avg/top-4 ('—' when unknown) and the main carry from real top_units. Search matches names and units. The t020 fixture's real player name was replaced with a placeholder. Test asserts no 'FORCE' label and that the real main carry shows. Gate PASS (client 82).
#### T-122 · Comps Page: Correct Traits, Key-Unit Star Targets, Data-Driven Game Plan
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request with screenshots
- **Owns Files**: `shared/src/hexglass/{comp_roles (NEW),set19_catalog,collab_solver,domain,codec}.gleam`, `server/src/ingest/riot_match.gleam`, `server/src/db/{comps_sql,schema.sql,migrate}.gleam`, `client/src/views/{comps,comp_detail}.gleam`
- **Root causes**: the primary trait was picked by the highest tier *index* (so "Bodyguard Rakan" had 1 Bodyguard). Cards showed `max(tier_level)` as if it were a unit count ("3 Choreographer" was tier 3). Names came from `humanize_id` ("UniqueTrait", "RnB", "IonicSpark"). Every unit averaging 1+ items was a carry, and every unit showed its average stars.
- **Fix**: ingest now stores Riot `num_units` (`match_traits.num_units`, guarded migration). The primary trait is the non-unique trait with the most units. Traits show the most common active breakpoint count with in-game names (`set19_catalog.trait_display_name`), and unique traits are hidden. Breakpoints were corrected from 70 live matches (`num_units` vs `tier_current`, `tier_total`): K/DA counts star levels with 3/5/7/10/13/15 (+21), and Collab is 3/5. Carries are the main carry plus at most one 2+-item holder. NEW `comp_roles.star_targets`: carries and the main tank 2★; a reroll carry and reroll targets 3★; K/DA reroll gives every ≤3-cost K/DA unit 3★ (the trait counts stars); 7-costs and filler get no badge. NEW `comp_roles.game_plan` drives the card's level label (LVL 5/6/7 REROLL from the reroll targets' cost, FAST 8/9/10) and a GAME PLAN card in the guide (upgrade targets, early units of the main trait, stage-by-stage leveling, the K/DA star-level note). Carry BiS lists carries only.
- **Research**: K/DA counts star levels ([TFT Academy K/DA reroll](https://tftacademy.com/tierlist/comps/set-19-kda-reroll), [MetaTFT Set 19](https://www.metatft.com/new-set)); the competitor guide structure is augments, final board, early units, item priority, positioning, stage-by-stage leveling.
- **Found during the live check (209 matches, 1672 boards)**: (1) a comp listed the *union* of traits over all its games, so a trait now needs to be active in at least half the comp's games. (2) Authored guides were chosen by substring ("kda" in the ID), so K/DA Gragas reroll got the fast-8 Ahri guide; they now match the carry exactly, and the header badge uses the data-driven level label. (3) Reroll leveling is staged by target cost (level 5 for 1-costs, 6 for 2-costs, 7 for 3-costs) and the label uses the cheapest group. (4) The flex guide's generic fast-8 tips are hidden in favor of GAME PLAN.
- **Live data**: a throttled multi-region ingest (na1/euw1/kr/oc1; apex ladders are empty, so it cascaded to Platinum/Emerald I) took public_riot from 8 to 209 real matches. 99% of live trait rows carry `num_units`.
- **Tests**: shared live breakpoints, trait names, star targets, staged game plan; server traits/stars, majority-of-games traits, guide matches carry not trait; client game-plan card. Gate PASS (shared 31+31, server 111, client 83).

#### T-123 · Carry BiS Rows Show Trio-Match n, Not Item Usage
- **Track**: A + C | **Status**: DONE (2026-12-02)
- **Interface Contract**: In the guide, each carry BiS row shows `n=1` and the same avg for all three items (the sample of the exact 3-item trio), even for a comp with n=41. Show per-item usage (`n` holders of that item on the carry) and keep the trio as a separate "most common build" line.
- **Verification Gate**: a server test where a carry holds item X in 5 of 6 games reports n=5 for X. `make check`.

- **Result**: Fixed by T-124's BiS rewrite: each BiS item now carries its own n and avg (the most-built items, ranked by shrunk placement), not the exact-trio sample.
#### T-124 · Tank BiS, No Thief's Gloves in BiS, Thief's Gloves Comp Insight
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request
- **Owns Files**: `shared/src/hexglass/{domain,codec,comp_roles}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`
- **Changes**: (1) BiS = a unit's most-built real items (built in at least 25% as many games as its top item), ranked by shrunk average placement, each with its own n. Thief's Gloves is never in BiS (Beach Pop Graves now shows Titan's Resolve / Giant Slayer / Quicksilver). (2) NEW `CompUnit.is_tank` from `comp_roles.main_tank_id`; the main tank gets a full BiS strip on the card and in the guide ("CARRY & TANK BIS ITEMS"). (3) Carries: a secondary carry needs 2+ items in at least 30% of the comp's games and must not be frontline. A frontline primary (the clustering key picks the most-itemized unit) is treated as the tank, so K/DA Gragas has Seraphine as carry and Gragas as tank. (4) NEW `MetaComp.thiefs_gloves: Option(ItemInsight)`: games where any unit held it, avg, delta vs the comp, and the most frequent holder. The guide's verdict is good (delta ≤ −0.15), avoid (≥ +0.15), neutral, or "too few games" under n=3.
- **Live**: Graves TG verdict "good, best on Pyke, n=11, −0.48"; Classical Jhin TG −0.87; K/DA Gragas TG +2.09 (avoid).
- **Tests**: server bis_skips_thiefs_gloves_and_tank_gets_items, stray_item_holder_is_not_a_secondary_carry, frontline_primary_is_treated_as_tank; shared insight round-trip; client TG verdict render. Gate PASS (shared 31+31, server 114, client 86).

#### T-125 · Comp Roles From Item Builds, Carries First, Role Colors
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request (Bodyguard Jax)
- **Owns Files**: `shared/src/hexglass/{set19_catalog,comp_roles,domain,codec}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`, `client/src/ui/primitives.gleam`, `client/priv/static/{tokens,surface}.css`
- **Changes**: (1) NEW `set19_catalog.item_kind` (AD / AP / defense / flex). Shojin, Giant Slayer and Red Buff are flex, so they do not decide AD versus AP. (2) NEW `comp_roles.assign_roles`: up to 2 carries (present in at least 30% of games, damage per game ≥ 1.5 and more than defense), AP or AD by item kind; the main tank is the non-carry with the most defense per game (≥ 1.0); catalog Utility units are util. This replaces the "no frontline carries" rule, so bruiser carries like Jax count. Without item data, the old item-count rule is the fallback. (3) NEW `CompUnit.role` (`ad_carry`, `ap_carry`, `tank`, `util`, or empty). The 9 most frequent units are ordered carries, tank, util, then the rest. (4) UI: role tokens `--role-ad/ap/tank/util`, a 3px colored top bar on the unit column, and an AD / AP / TANK / UTIL tag (`primitives.role_tag`), also on the guide's BiS rows.
- **Live**: Bodyguard Jax = Jax AD carry, Renata AP carry, Nasus tank. Beach Pop Graves = Graves AD, Taliyah AP, Zac tank, Yuumi util.
- **Tests**: shared roles_follow_item_builds; server roles_follow_item_builds_and_carries_lead; client comp_units_show_role_highlight (written, not run: see Open).
- **Open**: the client package did not compile during this task because other edits in progress (`app/model.gleam`, `explorer`, `hud_strip`, `home`, `leaderboard`) were incomplete. Run `(cd client && gleam test)` after those edits are complete.

## Phase 17 — DONE tasks (archived 2026-12-04 after PR #9)

#### T-140 · Land the In-Flight UX Batch (B-01)
- **Track**: C | **Depends On**: none | **Status**: DONE (2026-12-03), landed on `main` through PRs #1, #2, #3, #5, #6 and #7; gate PASS (client 132)
- **Owns Files**: `client/test/zz_scratch_sweep_test.gleam`, `client/src/ui/primitives.gleam` (arity fix already applied at :264), the whole uncommitted batch (`git status`: 69 files)
- **Interface Contract**: make the batch durable. (a) Fix `zz_scratch_sweep_test.gleam` — restore/rename the missing `lustre_element_to_string` helper (it was renamed in the batch) or delete the stale scratch asserts. (b) `make fmt`. (c) Full `make check` green (invariants 6/6, shared, server, client, cargo). (d) One commit on `phase-16-remediation` landing the batch with a result line here + STATE update. Do NOT start any other Phase 17 task before this lands.
- **Non-Goals**: no new features; no refactors beyond what the batch already contains.
- **Verification Gate**: `make check` PASS from a clean checkout of the commit; `git status` clean.

#### T-141 · Explorer Layout Collapses Below 980px (B-02)
- **Track**: C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: explorer workspace rules in `client/priv/static/surface.css` (`.hg-workspace` :304-308, sidebar, chip rows), `client/src/hexglass_client.gleam` (workspace shell + sidebar toggle state), `client/test/` (sim test asserting the ≤980px markup)
- **Interface Contract**: at ≤980px `.hg-workspace` becomes a single column; the 220px sidebar renders as a collapsible top drawer (default collapsed ≤980px, expanded on toggle; state persists in prefs); filter/scope/rank chip rows wrap; the results table is reachable without horizontal scroll at 390px. No change to desktop ≥980px rendering.
- **Non-Goals**: no touch gestures; no layout redesign.
- **Verification Gate**: Playwright/JS check at 390px: results table element visible in viewport, zero horizontal document overflow; client sim test for the toggle; `make check`.
- **Result**: At ≤980px `.hg-workspace` is one column and the bookmarks sidebar is a drawer above the results (`hg-sidebar--open`, SHOW/HIDE toggle with aria-expanded, default collapsed, saved in pref `hexglass_explorer_sidebar`). Scope/stat/pill rows wrap. Checked at 375px: document width 375, results table visible at y=532 (it scrolls inside its own wrapper). Desktop unchanged (toggle hidden). Test explorer_sidebar_drawer_toggles. Client 135.

#### T-142 · Comps + Off-Meta Card Collapse Below 700px (B-03, B-04)
- **Track**: C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `.hg-comp-row` (:1063-1066) and `.hg-cond-row` (:1499-1503) rules in `client/priv/static/surface.css`, toolbar wrap rules, `client/src/views/{comps,conditional_comps}.gleam` (class hooks only), `client/test/`
- **Interface Contract**: at ≤700px comp and conditional cards collapse to stacked rows (identity + units on top; labeled stats + actions below, wrapping; no clipped headers or overlapped badges); the kind/scope toolbars wrap. Stat labels stay legible (`SHRUNK` never truncates).
- **Non-Goals**: no card redesign above 700px.
- **Verification Gate**: 390px capture shows no clipped stat labels or buttons; zero horizontal overflow; sim tests for the stacked classes; `make check`.
- **Result**: New `.hg-card-stack` hook on `.hg-comp-row` and `.hg-cond-row`. At ≤700px the rows are one column: identity and units, then stats (left-aligned, wrapping, full labels such as SHRUNK) and actions that wrap. Comps and off-meta toolbars wrap. Checked at 375px: document width 375, no card child past the viewport on either page. Tests comp_rows_carry_stack_hook, conditional_rows_carry_stack_hook. Client 137.

#### T-143 · Narrow-Width Polish Sweep (B-14 + residual clipping)
- **Track**: C | **Depends On**: T-142 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/priv/static/surface.css` (footer legal wrap, `.hg-aug-tier` delta header, collab picker cap :3635, comps list filler), `client/src/views/footer.gleam`
- **Interface Contract**: footer Riot disclaimer wraps instead of clipping ≤980px; augments `Δ VS DECLINED` label shortens or hides ≤640px; collab picker grows past 220px (or the results area fills the dead space); comps page below the card list gains a trends/module block instead of dead space (reuse explorer trends strip).
- **Non-Goals**: no new data endpoints.
- **Verification Gate**: 390px captures: footer full text visible, no dead space > 25% of viewport on comps/collab; `make check`.
- **Result**: Footer legal line wraps at ≤980px. Augments delta header shows "Δ DECL" at ≤640px (full label in the title attribute). Collab picker cap raised from 220px to min(60vh, 560px). Comps lists under 6 cards gain a META SNAPSHOT block (most played, best top 4 with n ≥ 50) built from the loaded comps response; the explorer trends strip was not reused because the comps page does not load explorer rows. Also fixed: at ≤640px the topbar nav tabs were squeezed into a hidden scroller (LADDER/PROFILE/NEWS/SEARCH unreachable); the topbar now wraps to two rows. Checked at 375px: all nav tabs visible, document width 375. Test short_comp_list_shows_meta_snapshot; the S-tier filter test now checks the card id. Client 138.

#### T-145 · Error/Retry Parity on Comps + Augments (B-08)
- **Track**: C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/views/{comps,augment_tiers}.gleam`, `client/src/hexglass_client.gleam` (`view_panel_error` coverage), `client/test/`
- **Interface Contract**: comps and augments render `primitives.error_strip(msg, retry)` on fetch failure (same pattern as explorer/off-meta); `view_panel_error` covers every route with a fetch; stale rows are visually disabled while an error strip shows.
- **Verification Gate**: sim tests: comps error → strip + RETRY visible; augments error → strip + RETRY; `make check`.
- **Result**: Comps: the status pill is replaced by `primitives.error_strip` ("Comps failed to load: …" + RETRY that re-fetches the scope). Rows from the last good fetch get `.hg-stale` (opacity 0.5). Augments already used the strip (in-flight batch). `view_panel_error` now also covers the comp guide (RETRY re-opens the guide). Every route with a fetch now shows a strip: explorer, comps, guide, off-meta, augments, home, ladder, news, profile. Tests comps_fetch_failure_shows_strip_and_retry, augments_fetch_failure_shows_strip_and_retry. Client 140.

#### T-146 · Terminology & Region Vocabulary Unification (B-11)
- **Track**: Shared + C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/views/{player_profile,leaderboard,explorer,footer}.gleam`, `client/src/hexglass_client.gleam` (topbar "MANUAL" label), `shared/src/hexglass/player_review.gleam` (axis count single source)
- **Interface Contract**: one term per concept: review axis count comes from one constant (loading copy, card header, fundamentals CTA all agree); the manual is "Field Manual" everywhere; region chips render the canonical enum `NA1/EUW1/KR/OC1` (ladder may display the short form with the full value); route slugs unchanged.
- **Non-Goals**: no region *behavior* changes (aliases already normalize server-side).
- **Verification Gate**: grep gate — no "5-axis"/"6-AXIS" mismatch, one manual name, one region vocabulary; `make check`.
- **Result**: NEW `player_review.axis_count` (6) and `axis_label()` drive the profile loading copy (was "5-axis"), the review card header and the Field Manual CTA. NEW `domain.platform_regions` = NA1/EUW1/KR/OC1 drives the explorer, ladder (was NA/EUW/KR/OC1) and profile (was missing OC1; `validate_region` now keeps OC1) chips. The manual is "Field Manual" in the topbar title, omnibox badge and placeholder, and the profile axis links. Grep: no N-axis literals, no bare MANUAL label, no inline region lists. Test ladder_region_chips_use_platform_ids. Shared 36+36, client 141.

#### T-147 · Nav Completeness (B-12)
- **Track**: C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/hexglass_client.gleam` (topbar), `client/src/views/footer.gleam`, `client/test/`
- **Interface Contract**: every route is reachable from the topbar: keep the primary tabs and add the missing five (AUGMENTS, OFF-META, COLLAB, STUDY, FIELD MANUAL) — a compact secondary row or an overflow menu, matching the un-slop rules; footer gains HOME and AUGMENTS links; active states + `aria-current` (already wired) cover all routes including fundamentals.
- **Non-Goals**: no route renames; no footer redesign.
- **Verification Gate**: sim test that every `parse_route` slug is linked from topbar-or-footer; `make check`.
- **Result**: NEW topbar MORE menu (`view_nav_more`, `Model.nav_more_open`, `ToggleNavMore`; aria-haspopup/aria-expanded, menuitems with aria-current) for AUGMENTS, OFF-META, COLLAB, STUDY and FIELD MANUAL. MORE is active while one of them is the current route; choosing a route closes it. Footer gains Home and Augments. Test every_route_is_linked_from_topbar_or_footer (each parse_route slug has a topbar and a footer link). Client 142.

#### T-148 · Honesty & State Polish (B-09, B-10, B-13)
- **Track**: Shared + C | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `shared/src/hexglass/set19_catalog.gleam` (artifact-item image path/fallback), `client/src/views/{study_group_hub,news_feed,augment_tiers}.gleam`, `client/test/`
- **Interface Contract**: (a) `ArtifactItem` portraits render a styled glyph fallback (or the correct CDN path) — no broken image on OFF-META; (b) seeded study-group members carry the ladder-style DEMO badge; (c) news gets a Lumen loading state; augments' bare "LOADING TIER LIST…" text becomes `primitives.lumen_empty_state` consistent with other routes.
- **Non-Goals**: no data changes; no new endpoints.
- **Verification Gate**: a server/shared test that artifact items never emit a DDragon URL that 404s/ORBs (fixture list); sim tests for DEMO badge + loading states; `make check`.
- **Result**: (a) The artifact image was already fixed on main: all 32 Data Dragon 16.23.1 artifact images resolve, and 0 of 3136 images on OFF-META are broken (checked live). NEW regression test artifact_items_resolve_to_real_ddragon_images (fixture: every artifact image name in tft-item.json). (b) NEW `study_group.is_seeded_roster`; the group ladder shows the ladder-style DEMO badge while the roster is the seeded example. (c) NEW `Model.news_loading`; news shows a Lumen "FETCHING TFT NEWS" state; augments' bare "LOADING TIER LIST…" text is now `primitives.lumen_empty_state`. Tests in honesty_states_sim_test. Client 146.

#### T-149 · Explorer Views Are URLs (B-06)
- **Track**: C + Shared | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/route_hash_ffi.mjs`, `client/src/hexglass_client.gleam` (hash parse/sync), `client/src/views/explorer.gleam` (share panel), `client/test/`
- **Interface Contract**: the full Explorer view state (scope, mode, pivot, rank, min-n, patch, sort, sub-filter, region, DSL filters) encodes losslessly into the route hash (`#/explorer?code=…`); any query change syncs the hash; loading a URL restores the exact view; the share panel gains COPY (code + full URL); invalid codes show an error strip instead of a silent no-op.
- **Non-Goals**: no server-side share storage; no bookmark schema change.
- **Verification Gate**: round-trip sim test (state → hash → state equal, including patch/sort); invalid-code error test; `make check`.
- **Result**: NEW versioned code `HG2|scope|mode|pivot|rank|min|patch|sort|sub|region|filters` (`explorer.ShareView`, `encode_share_view`/`decode_share_view`; HG1 codes still decode). The view is mirrored into `#/explorer?code=…` after every update (`update_synced` + `history.replaceState`, so Back is not filled with filter clicks; `sync_route_hash` now compares only the route part). A code URL restores the view on load and on hashchange; LOAD accepts a code or a full link. Share panel: COPY CODE and COPY LINK (button reads COPIED). Invalid codes show the error strip. Live check: a pasted link restored ranked/items/MASTER+/n≥50/KR/+jinx/top-4 sort. Note: a view that follows the live patch resolves to the concrete patch after load, so shared links pin the patch the sharer saw. Tests explorer_share_view_round_trips, invalid_share_code_shows_error_strip, share_panel_copy_buttons. Client 149.

#### T-150 · Comps Deep Links + Card Share (B-07)
- **Track**: C | **Depends On**: T-149 (shared hash machinery) | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/hexglass_client.gleam` (`parse_route` query support), `client/src/views/{comps,comp_detail,conditional_comps,augment_tiers}.gleam` (COPY buttons, handoff links), `client/test/`
- **Interface Contract**: `#/comps?comp=<id>` opens the comp detail directly (patch/scope context preserved or defaulted honestly); comp detail gets COPY LINK; OFF-META EXPLORE and AUGMENTS OPEN IN EXPLORER handoffs carry the comp/entity filter as a code (using T-149) instead of a generic view.
- **Non-Goals**: no server changes; no new routes.
- **Verification Gate**: sim tests for deep-link parse → detail view + copy affordances; `make check`.
- **Result**: `#/comps?comp=<id>&scope=<scope>` opens the comp detail (`comp_hash`, `hash_query_param`, `Model.pending_comp_id`: the link waits for the comps list; a link from another scope switches scope first). A comp that is not in the list leaves a status notice (`comps_notice`) instead of failing quietly. While a detail is open the hash is its deep link; the list is `#/comps`. Comp detail gains COPY LINK. The comp, off-meta and augment Explorer handoffs already carried specific filters; with T-149 they now land on a shareable `#/explorer?code=…` URL (test). Live: the Bodyguard Jax link opened its detail. Tests comp_deep_link_opens_detail, missing_linked_comp_shows_notice, comp_explorer_handoff_is_a_code_link, comp_link_switches_scope. Client 153.

#### T-151 · Collab Board Share Codes (B-07, C-01)
- **Track**: C | **Depends On**: T-149 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/views/collab_builder.gleam`, `client/test/`
- **Interface Contract**: the current board (picks, sona unlocks, inspirations) encodes into a short code in the route hash; `#/collab?code=…` restores it; COPY SHARE button; invalid codes fall back to the empty board with a notice.
- **Non-Goals**: no persistence beyond the URL.
- **Verification Gate**: round-trip sim test; `make check`.
- **Result**: NEW `collab_builder.Board` + `encode_board`/`decode_board`: `HC1|<inspirations>|<sona trait or ->|<units without TFT19_>` (e.g. `HC1|4|Arcanist|Elise,Gnar,Katarina`). Decoding rejects unknown units, duplicates, more than 6 units, inspirations outside 0..20 and unknown Sona traits. A non-empty board is mirrored into `#/collab?code=…`; the link restores it on load and on hashchange; an unreadable link falls back to the empty board with a status notice. COPY SHARE LINK button (reads COPIED). Tests collab_board_code_round_trips, bad_collab_link_starts_empty_with_notice. Client 155.

