# Hexglass — Final Roadmap Audit (Categories 4–7)

Date: 2026-12-02
Scope: Categories 4, 5, 6, and 7 (`T-075`, `T-076`, `T-077`, `T-078`, `T-065`, `T-079`, `T-080`, `T-061`, `T-062`, `T-063`) + Pre-Cat-4 Polish Fixes.

## 1. Completed Milestones Summary

### Pre-Cat-4 Polish Fixes
- **Comps Scrolling & X-Tier Cleanup** (`client/src/views/comps.gleam`): Moved `view_x_tier_section` and `force_banner` inside `.hg-comps-list` so Comps scrolls smoothly; removed star badges above X-Tier portraits and removed `-2.00` delta badge next to Ezreal.
- **Up-to-Date Set 19 Item Names & Icons** (`server/src/db/comps_sql.gleam`, `client/src/ui/icons.gleam`): Resolved item labels against `set19_catalog.all_set19_items()` (`NightHarvester` -> `Steadfast Heart`, `GargoyleStoneplate` -> `Gargoyle Stoneplate`, `IonicSpark` -> `Ionic Spark`, `StatikkShiv` -> `Statikk Shiv`).
- **Augments Row Cleanup** (`client/src/views/augment_tiers.gleam`): Removed redundant per-row tier crest inside `TIER S/A/B/C` containers.
- **Force Condition Chips Moved to Guide** (`client/src/views/comps.gleam`, `client/src/views/comp_detail.gleam`): Kept default Comps rows visually clean; force chips appear inside `GUIDE` (`PLAY CONDITIONS`) and in `FORCE LIST` mode.
- **Top-Left Brand Cutoff Fix** (`client/priv/static/surface.css`, `client/src/hexglass_client.gleam`): Widened `.hg-topbar .hg-brand-lockup` to `204px` (`194px` at `<= 1320px`) and shortened Fundamentals label to `HEXGLASS // MANUAL`.

### Category 4 — Collab Solver & Producer Sona (`T-075`, `T-076`)
- **`T-075` Balanced Collab Solver Math** (`shared/src/hexglass/collab_solver.gleam`, `shared/test/collab_solver_test.gleam`):
  - Enforced 3-unit minimum gate (`< 3` -> `[]`).
  - Guaranteed hard role floors (`>= 3 Frontline & >= 2 Damage` on Level 8; `>= 4 Frontline & >= 3 Damage` incl. Sona on Level 10).
  - Pruned 4-unit and 6-unit inputs to minimal optimal 3-unit or 5-unit cores without forcing dead slots, weighted by negative-delta Set 19 flex units.
  - Added `evaluate_collab_viability`, `sona_producer_options`, `sona_bis_for_trait`, `build_custom_comps_with_sona`, `fast10_sona_tips`, and `best_collab_augments`.
- **`T-076` Interactive Sona Producer Picker & Coaching UI** (`client/src/views/collab_builder.gleam`, `client/src/hexglass_client.gleam`, `client/priv/static/surface.css`, `client/test/collab_builder_sim_test.gleam`):
  - Added `< 3` Lumen gate prompt, `4 / 6` & `5 / 6` partial roster banner, `COLLAB LOBBY RATING` crest card, interactive `SONA PRODUCER TRAIT` picker (`AUTO BEST` + 14 traits) with live variant BiS strip, and `FAST 10 SONA GAMEPLAN` + `BEST COLLAB AUGMENTS` coaching cards.

### Category 5 — Data Explorer Depth & Tab UX (`T-077`, `T-078`, `T-065`)
- **`T-077` Complete Sub-Filters & Verified Breakpoints** (`server/src/db/explorer_sql.gleam`, `client/src/views/explorer.gleam`, `client/src/hexglass_client.gleam`):
  - Snapped `ByTrait` rows to verified Set 19 breakpoints via `set19_catalog.snap_trait_breakpoint` and merged colliding counts.
  - Added pivot-contextual sub-filters (`ITEMS`: Regular/Artifacts/Radiant/Emblems, `TRAITS`: Bronze/Silver/Gold/Prismatic, `AUGMENTS*`: Silver/Gold/Prismatic, `UNITS`: 1g–7g).
- **`T-078` Dynamic Quick Start & `Tab` Autocomplete** (`client/src/views/explorer.gleam`, `client/src/hexglass_client.gleam`, `client/test/explorer_sim_test.gleam`):
  - Replaced hardcoded Quick Start with live `TOP PERFORMING` units and traits from the active comps cohort.
  - Added `Tab` inline autocomplete (`autocomplete_suggestion`) + clickable `TAB -> ...` chip across Set 19 units, items, traits, and augments.
- **`T-065` Explorer UX Pass 2** (`client/src/views/explorer.gleam`, `client/src/hexglass_client.gleam`, `client/test/explorer_sim_test.gleam`):
  - Added Region selector (`ALL | NA1 | EUW1 | KR | OC1`), `TRENDS` delta strip (Top Gainers & Biggest Fallers), and `HG1|...` shareable view code export/load.

### Category 6 — Off-Meta Hub & Top-100 Ladder (`T-079`, `T-080`)
- **`T-079` Complete Set 19 Conditional Comps Catalog** (`shared/src/hexglass/{domain,codec}.gleam`, `server/src/db/conditional_comps_sql.gleam`, `client/src/views/conditional_comps.gleam`, `client/src/hexglass_client.gleam`, `client/test/conditional_comps_sim_test.gleam`):
  - Expanded catalog to 14 Set 19 lines across Artifact (5), Spat/Emblem (4), Hero Augment (3), and Trait Augment (2) with paired BiS items, early holders, and play tips.
  - `OpenConditionalInExplorer` preloads the Artifact/Emblem plus its 2 paired BiS items on the carry unit.
- **`T-080` Top-100 Regional Ladder** (`server/src/db/leaderboard_sql.gleam`, `client/src/views/leaderboard.gleam`, `client/src/hexglass_client.gleam`):
  - Expanded regional ladder to 100 ranked players per region (including `OC1`).
  - Previews Top 20 (`#1–#3` podium + `#4–#20` rows) with `LOAD MORE (20 / 100)` pagination stepping by 20 up to 100 while search filters across all 100.

### Category 7 — Post-Game Coaching & Brand Polish (`T-061`, `T-062`, `T-063`)
- **`T-061` Game Review Shell & Advanced 6-Axis Review** (`shared/src/hexglass/{player_review,game_review}.gleam`, `client/src/views/{game_review,player_profile}.gleam`, `shared/test/game_review_test.gleam`):
  - Upgraded 6-axis review: Economy checks board gold & 50g interest cap; Items checks Shred/Sunder + Anti-Heal + 3-item carry BiS; Tempo checks Level 8+ (4-2) / Level 9+ (5-2) & 2★+ density.
  - Added per-match `REVIEW ->` view from `PROFILE` showing final board, level/gold badges, and Economy/Items/Tempo verdicts.
- **`T-062` Contested/Pivot, Max-Cap & Item Holder Audit** (`shared/src/hexglass/game_review.gleam`, `client/src/views/game_review.gleam`, `shared/test/game_review_test.gleam`):
  - Added contested 1★ carry detection + 2–3 Riot-compliant pivot options, Level 9/10 max-cap & trait-web audit, and un-transferred `<= 2-cost` item holder warnings.
- **`T-063` HOME Polish & Compliance** (`client/src/views/home.gleam`, `docs/COMPLIANCE.md`):
  - Consolidated HOME into a tactical telemetry command header, KPI strip, Top Comps/Trends grid, and Ladder/News snapshots; Riot compliance details live in `docs/COMPLIANCE.md` and the compact app footer.

## 2. Automated Verification Gate
- `shared` (Erlang): **19/19 passed**
- `shared` (JavaScript): **19/19 passed**
- `server`: **50/50 passed**
- `client`: **65/65 passed**
- `scripts/check_invariants.sh`: **6/6 passed** (Riot TOS, Un-Slop UI, CSS tokens, package boundaries, formatting, `STATE.md`).

## 3. Manual QA Checklist for Live Browser (`http://localhost:1234`)
1. **Free port 4180 if `make dev-server` reports `Eaddrinuse`**: run `lsof -ti :4180 | xargs kill` then `make dev-server`.
2. **COLLAB**: Select 2 units (verify 3-unit gate), add 2 more (verify `4 OF 6 COLLAB CHAMPIONS ADDED` banner + viability crest), toggle `SONA PRODUCER TRAIT` (verify Sona board & BiS update live).
3. **EXPLORER**: Switch to `ITEMS` -> test `ARTIFACTS` / `RADIANT` sub-filters; type `+ah` and press `Tab` (verify `+ahri `); toggle `TRENDS` and test pasting an `HG1|...` share code.
4. **OFF-META**: Verify Artifact/Spat/Hero/Trait cards display BiS strips, `EARLY HOLDERS`, and tips; click `EXPLORE` on Lich Bane Ahri to verify Artifact + 2 paired BiS items preload in Explorer.
5. **LADDER**: Verify Top 20 preview + `LOAD MORE (20 / 100)` pagination and `OC1` region filter.
6. **PROFILE -> REVIEW ->**: Click `REVIEW ->` on any match card to verify Economy/Item/Tempo verdicts, Contested/Pivot options, Max-Cap audit, and Item Holder audit.
7. **HOME**: Verify the command header, KPI strip, Top Comps/Trends grid, and Ladder/News snapshot cards (including empty/error ladder states).
