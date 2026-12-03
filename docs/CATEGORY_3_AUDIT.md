# Category 3 Review & Brand/Design Audit (`T-073`, `T-074`, `T-064`, `T-066`)

**Date:** 2026-12-01  
**Scope:** Category 3 — Comps, Guides, X-Tier BiS & Force Lists (`T-073`, `T-074`, `T-064`, `T-066`)  
**Automated Gate Status:** PASS (`shared` 12/12 Erlang + 12/12 JS, `server` 25/25, `client` 47/47, `scripts/check_invariants.sh` 6/6)

## 1. Completed Milestones Summary

- **T-073 · Comp Guides & BiS Parity (Carousel Component Icons, Early Unlock Callouts, 3-Item Carry + Tank + Utility BiS & Holder)**
  - Upgraded `server/src/db/comp_guides.gleam` with `enrich_unlock_notes` cross-checking every comp's `starting_board`, `item_holder`, and capstones against `set19_catalog.unlockable_champions` — adding **Seraphine (2-cost)** alongside K/DA Akali in Ahri's unlock callouts, plus dedicated guides and unlock callouts for **Heartsteel Ezreal** (Alune), **EDM Vi** (Vi), and **Classical Vladimir** (Vladimir).
  - Verified live Data Dragon component artwork renders inside `ITEM PRIORITY (CAROUSEL)` (`TFT_Item_RecurveBow.png`, `TFT_Item_BFSword.png`, etc.).
  - Added **Best Tank Items (Frontline)** (`comp.tank_bis`) and **Utility Items (Shred / Anti-Heal) + Best Holder** (`comp.utility_items` / `comp.utility_holder`) to both `client/src/views/comp_detail.gleam` and the expandable `BIS` drawer in `client/src/views/comps.gleam`.
- **T-074 · Comps X-Tier (Per-Cost Unit BiS Reference: `1g / 2g / 3g / 4g / 5g / 7g`)**
  - Exported `all_set19_units()` and `units_by_cost(cost)` in `shared/src/hexglass/unit_intel.gleam` covering all 94 Set 19 champions (`1g`, `2g`, `3g`, `4g`, `5g`, and `7g`).
  - Added the **X-TIER · SET 19 PER-COST UNIT BIS BY DELTA** section below the `S / A / B / C` tiers in `client/src/views/comps.gleam` with 6 cost cards (`1-COST BIS` .. `7-COST BIS`), each listing every champion of that cost with their zoomed portrait, 3-item BiS icons (preferring live observed telemetry deltas when present), and 1-click Explorer drill-down.
- **T-064 · Best Comps to Force (Per-Patch Force Lists with Conditions)**
  - Added `force_conditions: List(String)` to `MetaComp` in `shared/src/hexglass/domain.gleam` and `shared/src/hexglass/codec.gleam` (backwards-compatible `decode.optional_field`), populated deterministically in `server/src/db/comps_sql.gleam` from play rate, top-4 floor, carry cost timing, and 3-item BiS readiness (`UNCONTESTED`, `CONTESTED · SCOUT`, `REROLL HIT`, `NEEDS 4-COST HIT`, `HP / ECON-GATED`, `HIGH TOP-4 FLOOR`, `ITEMS FIT`).
  - Added a `FORCE LIST` toggle chip in the `COMPS` toolbar (`client/src/views/comps.gleam`, `hexglass_client.gleam`), a Riot-compliant decision-diversity banner, and flat `.hg-force-chip` badges on comp cards.
- **T-066 · Comp Guide Enrichment (Openers, Item-Holder Chains & Max-Cap Level 9/10 Transitions)**
  - Extended `CompGuide` in `shared/src/hexglass/domain.gleam` and `shared/src/hexglass/codec.gleam` with `opener_tips`, `holder_chains`, and `max_cap_tips` (with full codec round-trip tests).
  - Populated Set 19 opener patterns, `Early Holder -> Mid Pivot -> Final Carry` transfer chains, and Level 9/10 cap/odds transitions (`15%/slot` at Lvl 9 vs `25%/slot` at Lvl 10) across every archetype in `server/src/db/comp_guides.gleam`.
  - Rendered the `OPENERS · ITEM-HOLDER CHAINS · MAX-CAP (LVL 9/10)` section in `client/src/views/comp_detail.gleam`.

## 2. Brand, Riot Policy & Design Principles Compliance Check

| Principle (`DESIGN_SYSTEM.md` / `BRAND_EXPANSION.md` / Riot TOS) | Status | Verification Notes |
| :--- | :--- | :--- |
| **Riot Decision-Diversity Policy (Force Lists)** | PASS | `FORCE LIST` mode presents a ranked menu of S/A options with explicit contest, item-fit, and HP/timing conditions — never a single prescriptive command. |
| **Zero raw hex colors / zero inline styles / zero gradients** | PASS | All new `.hg-xtier-*` and `.hg-force-*` classes use flat CSS custom properties (`--bg-panel`, `--bg-inset`, `--border-subtle`, `--accent-brass`, `--ink-primary`), verified by `check_invariants.sh [2/6]` and `[3/6]`. |
| **Max `4px` border-radius & tabular numerals (`.num`)** | PASS | X-Tier cost cards use `--radius-sm`, unit tiles and force chips use `--radius-xs` (`2px`), and all counts/deltas/headers carry `.num`. |
| **Unified iconography & crests** | PASS | X-Tier cost cards use `icons.grade_crest("X")`, carousel items use real Data Dragon component icons (`icons.item_icon`), and unit tiles use zoomed face portraits + 3-item BiS strips. |
| **Backwards-compatible JSON codecs (`shared/` Erlang + JS)** | PASS | `force_conditions`, `opener_tips`, `holder_chains`, and `max_cap_tips` all use `decode.optional_field` with `[]` defaults and pass Erlang + JS round-trip tests (12/12 + 12/12). |

## 3. Similar Improvements & Nearby Polish Opportunities

1. **Collapsible X-Tier cost cards**: With 94 units across 6 cost tiers, all 6 X-Tier cards render expanded below `S/A/B/C`. Adding a compact expand/collapse toggle per cost card (or an `X` filter chip right next to `C` in the tier bar) would let players jump straight to `4-COST BIS` or `7-COST BIS` without scrolling past `1-COST BIS`.
2. **Search filter inside X-Tier**: A tiny inline filter input (`Filter champion...`) on the X-Tier header would make looking up a single champion's BiS mid-game take under 1 second.
3. **Clickable unit portraits in `STARTING BOARD & EARLY GAME`**: `comp_detail.gleam` currently renders `guide.starting_board` as text pills (`.hg-pill`). Upgrading those chips to mini `icons.unit_portrait` tiles (with `icons.unlock_tag` on unlockable openers like Seraphine) would make early boards scannable at a glance.
4. **Live delta sorting inside each X-Tier cost card**: Currently `units_by_cost` sorts alphabetically; once live OCE/public_riot telemetry populates more units, sorting observed units by best BiS delta ascending (with alphabetical tie-break) will surface each cost tier's strongest item carriers first.

## 4. QA Test Checklist (Verify Zero Bugs Before Category 4)

### Automated Checks (Already Passing)
- [x] `(cd shared && gleam test --target erlang && gleam test --target javascript)` — **12/12 + 12/12 passed** (includes `MetaComp.force_conditions` and `CompGuide` T-066 codec round-trip).
- [x] `(cd server && gleam test)` — **25/25 passed** (includes `comp_guides_include_early_game_unlock_callouts_test` verifying Seraphine on Ahri, Alune on Heartsteel Ezreal, Vi on EDM Vi).
- [x] `(cd client && gleam test)` — **47/47 passed** (includes `comps_view_tier_filter_and_bis_drawer_test` verifying X-Tier 1g–7g & Force List toggle, and `comp_detail_guide_open_hydrate_and_back_test` verifying carousel PNGs, Tank BiS, Utility Holder, and Opener/Holder/Max-Cap cards).
- [x] `bash scripts/check_invariants.sh` — **6/6 passed**.

### Manual Visual & Interaction Verification (`http://localhost:1234`)
- [ ] **Carousel icons & early unlocks**: Open `COMPS` -> click `GUIDE` on `K/DA Ahri` — verify real component PNGs render in `ITEM PRIORITY (CAROUSEL)`, **Seraphine (2-cost)** appears in `SET 19 UNLOCK CALLOUTS` alongside K/DA Akali, and `BEST TANK ITEMS`, `UTILITY ITEMS + BEST HOLDER`, and `OPENERS · ITEM-HOLDER CHAINS · MAX-CAP` all render cleanly.
- [ ] **Comps `BIS` drawer**: Click `BIS` on any comp row — confirm 3 Carry BiS items, Frontline Tank BiS, and Utility Items + `BEST HOLDER` display with zero overflow.
- [ ] **X-Tier section**: On `COMPS` (`ALL` tier), scroll below `S/A/B/C` — confirm `1-COST BIS`, `2-COST BIS`, `3-COST BIS`, `4-COST BIS`, `5-COST BIS`, and `7-COST BIS` render with face portraits and 3-item BiS strips, and clicking any unit opens `EXPLORER` filtered on that unit.
- [ ] **Force List toggle**: Click `FORCE LIST` in the `COMPS` toolbar — confirm the decision-diversity banner appears, cards filter to top S/A lines ordered by shrunk placement, and condition chips (`UNCONTESTED`, `NEEDS 4-COST HIT`, etc.) render clearly across all 3 themes (`BRASS`, `VIOLET`, `GRAPHITE`).
