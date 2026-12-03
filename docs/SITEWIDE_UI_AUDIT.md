# Hexglass Sitewide UI, Data & Categories 4–7 Audit

**Scope**: Post-implementation visual bug sweep (Pass 1), Categories 4–7 audit & regression coverage (Pass 2), and sitewide UI/navigation consolidation (Pass 3) across **TFT Set 19: Prismatic Tour** (`Patch 19.1`).

## 1. Pass 1 — Visual & Data Bug Fixes

| Area | Issue Found | Fix Applied | Files |
| :--- | :--- | :--- | :--- |
| **Artifact & Emblem Icons** | Ornn Artifacts (e.g., `Lich Bane (Artifact)`, `Unending Despair`) and Set 19 Emblems rendered 2-letter monograms. | Stripped parenthetical suffixes (`" (Artifact)"`, `" (+1)"`), mapped all 33 Ornn Artifacts from `set19_catalog.artifact_items()`, and mapped Set 19 Emblems (`*emblem*`) to Data Dragon `TFT_Item_Spatula.png`. | `client/src/ui/icons.gleam` |
| **Hero & Trait Augment BiS** | All 5 Hero/Trait Augment conditional comps showed only 2 BiS items instead of 3. | Upgraded all 5 Hero & Trait Augment lines to full 3-item BiS strips and passed canonical `comp.trigger_entity_id` to `bis_item_strip`. | `server/src/db/conditional_comps_sql.gleam`, `client/src/views/conditional_comps.gleam` |
| **Data Explorer Item & Stat Completeness** | `ITEMS` pivot was missing Regular, Artifact, Radiant, and Emblem entries and lacked live telemetry stats for extended items. | Added `merge_missing_set19_items` in `explorer_sql.gleam` (covering all 128 non-component Set 19 items) and idempotent `seed_extended_items_if_missing` in `seed.gleam` so `ARTIFACTS`, `RADIANT`, and `EMBLEMS` return live `n > 0` stats. | `server/src/db/explorer_sql.gleam`, `server/src/db/seed.gleam` |
| **Container Overflow & Stray Lines** | Flex children on `HOME` and `COLLAB` squashed/spilled outside card bounds; HOME comparison/compliance cards inherited a stray brass top rule; `OFF-META` holders/tips crammed inline; Explorer sub-filters crowded the controls bar; Game Review findings squeezed horizontally. | Added `.hg-home > *, .hg-collab-body > * { flex-shrink: 0; }`, switched HOME below-fold cards to `.hg-home-below-card`, moved `OFF-META` early holders & play tips into `.hg-cond-details`, placed Explorer `FILTER` chips on their own row below `.hg-controls-bar`, and stacked Game Review findings with `.hg-review-finding`. | `client/priv/static/surface.css`, `client/src/views/{home,conditional_comps,explorer,game_review}.gleam` |

## 2. Pass 2 — Categories 4–7 Audit Findings & Remediation

1. **Honest `n=0` Telemetry Display (`client/src/views/explorer.gleam`)**:
   - When `ByItem` merges unplayed Set 19 catalog rows (`sample_size == 0`), `view_stat_row` now renders muted em-dashes (`—`) across Place, Delta, Shrunk, Top 4, Win %, and Dist while retaining `0 LOW`, preventing fabricated `4.50 / 0.00 / 50.00%` metrics.
   - `view_trends_strip` excludes `sample_size == 0` rows so unplayed catalog items cannot dilute Top Gainers or Biggest Fallers.
2. **Categories 4–7 Regression Test Coverage**:
   - `client/test/icons_test.gleam`: verifies Artifact & Emblem URL resolution (`Lich Bane (Artifact)`, `Unending Despair`, `Jazz Emblem (+1)`, `TFT19_Item_KDAEmblemItem`).
   - `server/test/explorer_sql_test.gleam`: verifies `ByItem` returns the full Set 19 non-component catalog (`>= 120` rows) and `ByTrait` snaps non-breakpoint counts (`TFT19_KDA:4 -> TFT19_KDA:3`).
   - `client/test/t020_discovery_sim_test.gleam`: verifies HOME below-fold Comparison Matrix & Riot Compliance card, Top-100 Ladder 20-row preview + `LoadMoreLeaderboard` stepping to 40, and per-match Game Review open/close navigation from `PROFILE`.

## 3. Pass 3 — Sitewide UI Audit & Topbar Navigation Consolidation

### Before vs. After Topbar Structure
- **Before**: 10 peer tabs crammed into a single 36px topbar (`HOME | AUGMENTS | COMPS | OFF-META | COLLAB | LADDER | PROFILE | STUDY | NEWS | EXPLORER` + `SEARCH · ⌘K` + right utilities), causing horizontal crowding and clipping on narrower viewports.
- **After**: **6 primary hubs** in the topbar (`HOME | COMPS | EXPLORER | LADDER | PROFILE | NEWS` + `SEARCH · ⌘K`) paired with flat, contextual **Hub Sub-Nav** bars directly below the topbar:
  - **COMPS Hub** (`MetaComps | ConditionalComps | CollabBuilder | AugmentsView`): `META COMPS | OFF-META | COLLAB | AUGMENTS`.
  - **PROFILE Hub** (`PlayerProfile | StudyGroup`): `MY PROFILE | STUDY GROUP`.
  - **Field Manual**: Anchored in the `HOME` hero utility bar, footer (`#/fundamentals`), `⌘K` Omnibox search, and `PROFILE` 6-Axis Review links, keeping the topbar uncluttered.
  - **All URL hashes** (`#/home`, `#/comps`, `#/off-meta`, `#/collab`, `#/augments`, `#/explorer`, `#/ladder`, `#/profile`, `#/study`, `#/news`, `#/fundamentals`) and footer deep links remain unchanged.

### Layout & Responsive Hygiene
- Wrapped `view_hub_subnav(model)` + `body` inside `.hg-shell-body` (`display: flex; flex-direction: column; min-height: 0; overflow: hidden;` with `> :last-child { flex: 1; min-height: 0; }`) so `.hg-shell`'s `36px minmax(0, 1fr) auto` grid and every view's internal vertical scrolling remain intact.
- Allowed `.hg-topbar .hg-brand-lockup` to flex (`width: auto; min-width: 0;`) below `1180px` so the top-left `HEXGLASS // <VIEW>` label never clips on smaller screens.

## 4. Brand & Invariant Verification
- **Riot TOS**: Zero memory-read/hook APIs or `unsafe` in `desktop/src-tauri/src/`; opt-in pixel OCR defaults `OFF`; zero augment rows in `public_riot`.
- **Un-Slop UI**: Zero raw hex colors in `client/src/`, zero inline `attribute.style(...)` in views, zero CSS gradients, max `4px` border-radius, `.num` tabular numerals across all metrics.
- **Automated Checks**: `shared` (Erlang + JS), `server`, `client`, and `scripts/check_invariants.sh` (6/6) all passing.
