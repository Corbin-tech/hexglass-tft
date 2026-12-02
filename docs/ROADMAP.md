# Hexglass Execution Roadmap (v0.1 -> v1.0)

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
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/game_review.gleam`, `server/src/db/player_profile_sql.gleam` (full lobby boards in match payload), `client/src/views/game_review.gleam`, `shared/test/game_review_test.gleam`
- **Interface Contract**: Clicking a match in PROFILE opens the Game Review page: header (placement, LP delta via league-v1 diff, duration, exit round decoded from `last_round`, level, gold left, damage, eliminations), your final board with items & trait breakpoints, lobby scoreboard with all 8 final boards, and **econ verdict chips** ("held too long": gold_left ≥ 30 at exit below expected level; "rolled too early": gold_left < 10 from stage 4 with placement ≥ 5; lobby gold/level/exit-round comparison). All from match-v5-style payloads already ingested locally; computed strictly post-game. See `docs/research/GAME_REVIEW_SPECS.md` P0-1/P0-2.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && (cd server && gleam test) && (cd client && gleam test) && bash scripts/check_invariants.sh`.

### T-062 · Contested/Pivot, Board-Strength & Max-Cap Review, Item Audit (P1)
- **Track**: Shared + A + C | **Depends On**: T-061 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/game_review.gleam` (extended), `client/src/views/game_review.gleam` (extended), `shared/test/game_review_test.gleam`
- **Interface Contract**: (1) **Contested & pivot**: lobby comp clustering by carry-set overlap + pool-size context (10×4-cost/9×5-cost), "Contested ⚠" badge, 2–3 pivot option cards scored by item fit and zero contest — always multiple options, never a command. (2) **Board strength & max-cap**: board value vs lobby average, level 9/10 attainment vs stage, 2★ 5-cost chase roll-cost math (L9 15%/slot vs L10 25%), trait breakpoint audit with drop/add suggestions. (3) **Item audit**: equipped vs static BiS per carry, flexible-vs-committed classification, un-transferred holder items flagged (items on ≤2-cost units at exit). See specs P1-3/4/5.
- **Verification Gate**: same as T-061 + review of every insight card for the "multiple choices" Riot policy requirement.

### T-063 · Marketing Polish Below the Fold (Pricing, Comparison, Reviews, Compliance Page)
- **Track**: C + Content | **Depends On**: T-059 | **Status**: READY
- **Owns Files**: `client/src/views/home.gleam` (extended), `client/priv/static/surface.css`, `docs/COMPLIANCE.md`
- **Interface Contract**: HOME below-fold sections (flat, zero-gradient): stat strip, feature grid as hairline-divided cells, "we play the live set ourselves" proof module, verified-reviews module, comparison matrix vs overlay tools (data source / memory reads / Overwolf / platforms / price), set countdown, closing CTA; plus a `/study-hall`-style compliance page quoting the Riot developer policy verbatim (tftsense pattern) and linking the footer boilerplate.
- **Verification Gate**: `(cd client && gleam test)` + `bash scripts/check_invariants.sh` + legal copy review.

### T-064 · Best Comps to Force (Per-Patch Force Lists with Conditions)
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `server/src/db/comps_sql.gleam` (force-condition tags), `shared/src/hexglass/domain.gleam` (+`force_conditions` on `MetaComp` with codec round-trip tests), `client/src/views/comps.gleam`
- **Interface Contract**: Per-patch "force list" mode on COMPS: top comps by shrunk placement with **force-condition chips** ("uncontested", "items fit", "needs 4-cost hit", "HP-gated"), derived from play-rate/contest data; always presented as a menu of options with conditions (Riot decision-diversity policy), never "always force X".
- **Verification Gate**: `make check` + shared round-trip tests for the new codec fields.

### T-065 · Explorer UX Pass 2 (Region Selector, Per-Patch Trends, Shareable Views)
- **Track**: A + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `client/src/views/explorer.gleam`, `server/src/web/handlers.gleam` (region param), `client/src/api/client.gleam`
- **Interface Contract**: tactics.tools-style region selector (NA/EUW/KR/…) on Explorer + Leaderboard, a per-patch TRENDS pivot (avg place + delta movement between patches), and bookmarkable/shareable explorer views via short codes (base64url of `ExplorerQuery`).
- **Verification Gate**: `make check` + sim tests for region + share-code round-trip.

### T-066 · Comp Guide Enrichment (Openers by Delta, Item-Holder Chains, Max-Cap Tables)
- **Track**: Shared + A + C | **Depends On**: T-061 | **Status**: READY
- **Owns Files**: `server/src/db/comp_guides.gleam`, `shared/src/hexglass/domain.gleam` (`CompGuide` + `opener_tips`, `holder_chains`, `max_cap_tips` with codec round-trip tests), `client/src/views/comp_detail.gleam`
- **Interface Contract**: Every comp guide gains: (1) **best openers by delta** — static per-patch opener guidance plus the player's own per-comp avg-placement delta (match-v5 has no stage-2 boards, so own-history deltas are computed on final comps); (2) **early-game item-holder chains** — per-comp holder → carry transfer diagrams, with warnings when items sat on ≤2-cost units at exit; (3) **max-cap tables** — what to drop/add at level 9/10, 2★ 5-cost chase odds, trait breakpoint steppers. Content authored per Set 19 archetype, then verified per comp.
- **Verification Gate**: `make check` + shared round-trip tests + spot review of 3 comps' guide content.
