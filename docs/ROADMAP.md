# Hexglass Active Roadmap

> **How to use (AX)**: do not read this whole file. Take the next task ID from the `STATE.md` queue, then read only its block:
> `grep -n "#### T-1NN" docs/ROADMAP.md` and read from that line to the next `####`.
> Finished phases 0–16 are in `docs/history/ROADMAP_ARCHIVE.md` (read only for history).
> Statuses: READY · BLOCKED (reason) · DONE (date). Mark DONE here and add ≤6 lines to `STATE.md`.

## Phase 17 — Screenshot Audit Remediation & Competitive Wedge (`T-140`..`T-154`, Milestones `M8`..`M12`)

> Source: `docs/AUDIT_SITEWIDE_2026-12-03.md` (Pass 5, findings `B-01`..`B-14` + competitive research). Every task names the `B-xx`/`C-xx` items it closes. **T-140 comes first**: the in-flight UX batch is uncommitted and not green, and it is the single writer for `client/src/hexglass_client.gleam` + `client/priv/static/surface.css`, which most later tasks also touch — sequence any same-file task after it.
>
> ```text
> M8 Land In-Flight Batch ──► M9 Mobile Remediation (P0)
>         │                        │
>         └──► M10 Interaction & Consistency (P1/P2, parallel)
>                  │
>                  └──► M11 Share & Deep Links ──► M12 Competitive Wedge
> ```

### Milestone M8 — Land the In-Flight Batch (P0, FIRST)

#### T-140 · Land the In-Flight UX Batch (B-01)
- **Track**: C | **Depends On**: none | **Status**: DONE (2026-12-03), landed on `main` through PRs #1, #2, #3, #5, #6 and #7; gate PASS (client 132)
- **Owns Files**: `client/test/zz_scratch_sweep_test.gleam`, `client/src/ui/primitives.gleam` (arity fix already applied at :264), the whole uncommitted batch (`git status`: 69 files)
- **Interface Contract**: make the batch durable. (a) Fix `zz_scratch_sweep_test.gleam` — restore/rename the missing `lustre_element_to_string` helper (it was renamed in the batch) or delete the stale scratch asserts. (b) `make fmt`. (c) Full `make check` green (invariants 6/6, shared, server, client, cargo). (d) One commit on `phase-16-remediation` landing the batch with a result line here + STATE update. Do NOT start any other Phase 17 task before this lands.
- **Non-Goals**: no new features; no refactors beyond what the batch already contains.
- **Verification Gate**: `make check` PASS from a clean checkout of the commit; `git status` clean.

### Milestone M9 — Mobile Remediation (P0)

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

### Milestone M10 — Interaction, Honesty & Consistency (P1/P2, parallel after T-140)

#### T-144 · Bind or Un-Advertise Browser Hotkeys (B-05)
- **Track**: C + D | **Depends On**: T-140 (coordinate with UX-2 desktop bridge) | **Status**: READY
- **Owns Files**: `client/src/keyboard_ffi.mjs`, advertised-key copy in `client/src/hexglass_client.gleam` (:2726, :2823), `client/src/views/{hud_strip,augment_tiers}.gleam`, `docs/DESIGN_SYSTEM.md` (rule 7)
- **Interface Contract**: every key the UI advertises works in the surface that advertises it. In-browser: bind `/` → focus DSL input (explorer) and ⌘K stays; Alt+T/Alt+X/Alt+A either get browser bindings (HUD toggle etc. where wired) or the copy gains `title="Desktop app only"` and DESIGN_SYSTEM marks them desktop-only. No dead advertised key remains.
- **Non-Goals**: no new shortcuts beyond advertised ones; no OS-global binds.
- **Verification Gate**: a client test asserting the advertised-key list matches the bound-key list; `make check`.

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

### Milestone M11 — Share & Deep Links (P1; competitive gap C-01/C-06)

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

### Milestone M12 — Competitive Wedge (P2; after M8; M11 recommended first)

#### T-152 · Post-Game Match Recap Report (C-02)
- **Track**: Shared + A + C | **Depends On**: T-101, T-102 (DONE), T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: `client/src/views/{game_review,player_profile}.gleam`, `shared/src/hexglass/{domain,codec}.gleam` (recap payload), `server/src/web/handlers.gleam` (reuse `/api/player` rows), `client/test/`
- **Interface Contract**: after a reconcile, the profile surfaces a MATCH RECAP card: placement, LP delta, final board snapshot, held items/traits, and a "leaks" list computed offline from match-v1 (econ/leveling mistakes, unlevelled carries, itemless carries, missing trait breakpoints) — strictly post-game; no live scouting, no in-game prescriptions (Hard Invariant #1). Every derived claim shows its n or is labeled heuristic.
- **Non-Goals**: no overlay changes; no live in-game analysis; no opponent data.
- **Verification Gate**: tests for each leak rule on fixtures; compliance grep clean; `make check`.
- **Result**: NEW pure shared module `match_recap` (post-game only; Hard Invariant #1): `latest(matches)`, `recap(entry)` and four leak rules, each tagged RULE (exact on the final board) or HEURISTIC, with the counts in the detail: unlevelled_carry (RULE: most-itemized unit 1★), items_on_cheap_units (HEURISTIC), one_short_traits (HEURISTIC: emblems not counted, K/DA skipped), small_final_board (HEURISTIC: level estimated from board size, bottom-4 only). The profile shows a LATEST MATCH RECAP card (placement, final board with items, active traits, leaks). LP delta shows "—" with a tooltip: per-match LP is not stored, so it is not invented. No server or schema change (the recap reuses /api/player rows). Tests: shared match_recap_test (each rule), client profile_shows_latest_match_recap. Shared 41+41, client 156.

#### T-153 · Compliance, Methodology & Comparison Page (C-03/C-06)
- **Track**: C (+ content docs) | **Depends On**: T-140 | **Status**: DONE (2026-12-04)
- **Owns Files**: NEW `client/src/views/trust.gleam`, route wiring in `client/src/hexglass_client.gleam`, `client/priv/static/surface.css` (rules only), content in `docs/COMPLIANCE.md` (extend)
- **Interface Contract**: a public `#/trust` page: (a) zero-memory posture quoting Riot's third-party policy (tftsense `/faq` pattern), (b) stats methodology (EB shrinkage, LOW/n<50, Wilson LB roadmap → links backlog T-134), (c) a feature-comparison matrix vs MetaTFT/tactics.tools/Mobalytics/Blitz/tftsense (factual, sourced from `docs/research/COMPETITOR_LANDSCAPE.md`, dated). Un-slop compliant.
- **Non-Goals**: no live data; no competitor trash-talk (factual matrix only).
- **Verification Gate**: content review in the task Result; sim test route renders; invariants 6/6; `make check`.
- **Result**: NEW route `#/trust` (`TrustView`, `views/trust.gleam`), linked from the MORE menu and the footer. Sections: (a) no memory reads / post-game only / data sources / augment-stat limits / local-only storage, with a labeled summary (not a quote) of Riot's developer policies pointing to developer.riotgames.com, because the policy wording was not available to quote exactly; (b) stats method (EB shrinkage, LOW n<50, B-tier cap n<20, n on every stat, RULE vs HEURISTIC, Wilson LB planned as T-134); (c) feature matrix Hexglass vs tactics.tools, MetaTFT, Mobalytics, Blitz, tftsense, dated 2026-12-02 and taken from COMPETITOR_LANDSCAPE.md (factual cells only). COMPLIANCE.md gains a section. Content review: every claim maps to a doc or to code (invariant script, loopback binding, logger-only popup). Tests trust_page_renders; the route-link test now includes trust. Client 157.

#### T-154 · Double Up / Hyper Roll Real-Data Support (C-05)
- **Track**: Shared + A + C | **Depends On**: T-140; live-ingest check first | **Status**: DONE (2026-12-04)
- **Owns Files**: `shared/src/hexglass/domain.gleam` (queue labels), `server/src/db/explorer_sql.gleam` + ingest (queue filter), `client/src/views/{explorer,leaderboard}.gleam`, `client/test/`
- **Interface Contract**: first verify live `queue_id` coverage (RANKED_TFT_DOUBLE_UP / RANKED_TFT_TURBO) in the ledger. Then: explorer + ladder + profile scope honestly by queue with an explicit queue chip; queues with zero real rows render an honest empty state ("no Double Up matches synced yet") — never synthesized rows (T-121 lesson). Double Up leaderboards only if league-v1 data exists for them.
- **Non-Goals**: no fabricated transforms; no overlays.
- **Verification Gate**: a test that a queue with no rows renders the empty state and no numbers; queue-filtered explorer test; `make check`.

> **Phase 17 Backlog candidates (unspecced, do not schedule yet):** prior-set archive browsing (lolchess pattern), human curation credit layer on comps (OP.GG TFT Labs pattern), portals/rewards-odds calculators, "Wrapped" seasonal recap + set-end countdown, phone-companion packaging, pro/vod surfaces.
- **Result**: Live-ingest check first (copy of the dev DB, 2026-12-04): public_riot has 227 ranked (1100), 1 normal (1090), 1 Double Up (1160) and 0 Hyper Roll (1130) matches. NEW `HyperRollMode` (queue 1130, `hyper_roll`/`turbo`), `domain.game_modes`, `game_mode_label`, `game_mode_from_queue_id`. NEW `MatchHistoryEntry.queue_id` (server selects it; codec optional, default 1100). Explorer and comps chips come from one helper (`primitives.game_mode_chips`, now with HYPER ROLL). A queue with no rows shows `primitives.queue_empty_state` ("NO DOUBLE UP MATCHES SYNCED YET") on explorer, comps and the profile, which gains queue chips that filter its history. The ladder shows a QUEUE · RANKED chip: only ranked league data is synced, so no Double Up ladder is offered. Tests: shared match_entry_queue_id_round_trips; server Hyper Roll filter returns 0 rows, profile rows carry queue_id; client queue_scope_sim_test (3) and profile_queue_filter_shows_empty_state. Shared 42+42, server 143, client 161.

## Backlog — Identity, Storage & Statistics Engine (`T-130`..`T-138`, formerly the duplicate "Phase 14" `T-067`..`T-075`)

> Driven by the 2026-12-02 storage/identity and advanced-stats research (`docs/research/STORAGE_IDENTITY.md`, `docs/research/ADVANCED_STATS.md`). Core principle from the research: **a public lookup is never a login** — private data (bookmarks, saved queries, study-group membership, augment ledgers, HUD prefs) is scoped to locally-verified connected accounts, while public profile lookups only ever read/write `public_riot` scope with no owner.

#### T-130 · Local Profiles, Connected Accounts & Scope Discipline (Lookup ≠ Login)
- **Track**: A (Backend) + C | **Depends On**: T-060 | **Status**: DONE (2026-12-04)
- **Owns Files**: `server/src/db/{schema.sql,migrate.gleam,scoped_queries.gleam}`, `server/src/db/identity_store.gleam`, `server/src/web/{router,handlers}.gleam`, `shared/src/hexglass/domain.gleam` (+codec round-trips), `server/test/{identity,scoped_queries}_test.gleam`
- **Interface Contract** (see `STORAGE_IDENTITY.md` §B/E.1–E.2):
  - New `profiles` (id, display_name, is_active — exactly one active) + `connected_accounts` (profile_id, puuid, route, platform, game_name/tag_line display cache with last_resolved_at, verification_method in lcu|dev_key|icon_challenge|manual, verified_at) tables; versioned migrations via `PRAGMA user_version` ladder (migrate.gleam gains a migration runner; v1 = current schema, v2 = profiles).
  - `owner_profile_id` columns on all private tables (`bookmarks`, `staged_augment_picks`, `local_augment_sessions`) + `matches.owner_profile_id`/`matches.group_id` (NULL for public rows); backfill existing `local_personal` rows to the default profile.
  - **`scoped_queries` module**: every private read passes the active profile id; `/api/player` for a PUUID that is not a verified connected account of the active profile returns ZERO `local_personal` rows (regression test codifies "lookup ≠ login"); public lookups write only `public_riot` rows with NULL owner. Fixes the current unscoped query (player_profile_sql.gleam:33-38).
  - PUUID is the only durable player key; Riot IDs are display caches refreshed via account-v1 with TTL; `rtbf(...)` markers drop associations.
- **Verification Gate**: `make check` + migration upgrade tests from a v0 fixture + scope-leak regression tests + second-profile isolation test.
- **Result**: NEW `PRAGMA user_version` ladder in `migrate.gleam`: v1 = the pre-versioning schema (idempotent, so v0 databases upgrade), v2 = `profiles` (unique partial index: one active) + `connected_accounts` + owner columns (`bookmarks`, `local_augment_sessions`, `staged_augment_picks`, `matches.owner_profile_id`/`group_id`) + backfill, in one transaction ending in `user_version = 2`; a newer database is refused. The T-100 `local_profile` row becomes a dev-key verified account of the default profile `local` (it was resolved with the user's own key). Triggers: new `local_personal` rows get the active profile as owner; a public row with an owner is rejected. NEW `identity_store` (profiles, activate, connect, accounts, `unlocks_private`: manual claims never unlock, `forget_puuid` for RTBF, `display_cache_stale` TTL, `local_identity`). NEW `scoped_queries` (opaque `ProfileScope` required by `bookmarks_store`; `player_scopes`: public+group only unless the PUUID is a verified account of the active profile; SQL helper used by `/api/player`; the augment ledger filters by owner). `local_profile` now reads/writes the active profile's verified account; `POST /api/profile/local` is the explicit connect gesture. NEW `GET /api/identity` (no PUUIDs) + shared `LocalIdentity`/`IdentityAccount`/`VerificationMethod` with codec round-trip. Checked on a copy of the real dev DB: v0 → v2, local player connected as dev_key, 12 local rows owned by `local`, 1692 public + 6 group rows ownerless. Not in scope (T-131/T-133): LCU/icon-challenge connect flows, group membership checks for `group_synced` rows (still shown), the client-side `hexglass_profile_id` pref. Tests: identity_test (9), scoped_queries_test (3), shared identity_codec_test; one explorer test now connects its player first. Shared 43+43, server 155.

#### T-131 · Identity Connect Flows (LCU Detect, BYO Dev Key, Icon Challenge)
- **Track**: A + D (Tauri) + C | **Depends On**: T-130 | **Status**: DONE (2026-12-04)
- **Owns Files**: `server/src/ingest/riot_account.gleam` (extend), `server/src/web/{router,handlers}.gleam`, `desktop/src-tauri/src/lib.rs` (LCU current-summoner), `client/src/views/player_profile.gleam` (Connect UI)
- **Interface Contract** (STORAGE_IDENTITY.md §B.1/B.3): `POST /api/identity/connect` (Riot ID + region + optional dev key → account-v1 resolve → connected_accounts row); `POST /api/identity/verify-icon` (profileIconId challenge, one-time, stamps verified_at); Tauri LCU watcher offers "Hexglass found Player#NA1 — connect?" via lockfile → `/lol-summoner/v1/current-summoner`. Dev keys stored in the OS keychain via Tauri (never in SQLite/binaries), with `key_state: ok|expired` (keys expire every 24h). Manual claims never unlock private scopes.
- **Verification Gate**: `(cd server && gleam test)` + `cargo test --manifest-path desktop/src-tauri/Cargo.toml` + `bash scripts/check_invariants.sh`.
- **Result**: Server: NEW `ingest/riot_account` (account-v1 resolve, tft-summoner-v1 profile icon, `KeyState` ok/expired/missing); `riot_http.riot_get_with_key` uses a pasted dev key for one request only (never stored or logged). NEW `POST /api/identity/connect` (`source` lcu: the client-reported PUUID, no Riot call, stored `lcu`; manual: stored unverified; default: resolved, stored `dev_key`) and `POST /api/identity/verify-icon` (step start/check; one-time starter-icon challenge, 10-minute expiry, stamps `icon_challenge` + verified_at; migration v3 `icon_challenges`). A rejected key returns 401 with `key_state: expired`. Desktop: the LCU watcher reads `/lol-summoner/v1/current-summoner` once per client login and emits `overlay:lcu_summoner`; the app shows an offer and connects only on CONNECT. Client: CONNECTED ACCOUNTS card (method + PRIVATE DATA ON / LOOKUPS ONLY, VERIFY WITH ICON, password dev-key field kept in memory only, readable 24h-expiry message); the lookup button is now LOOK UP and SET AS MY PROFILE is CONNECT AS MINE (via the connect endpoint; the old set_local_profile path was removed). Not done: OS-keychain storage of dev keys needs a new Rust crate (keyring) and waits for approval; until then the key is pasted per use. Tests: server identity_connect_test (6), cargo 3 new (21 total), client identity_sim_test (4). Server 161, client 165.

#### T-132 · SQLite Hardening: Versioned Migrations, Cache Split, Backups, Pragmas
- **Track**: A (Infra) | **Depends On**: T-130 | **Status**: DONE (2026-12-04)
- **Owns Files**: `server/src/db/{migrate.gleam,seed.gleam}`, `server/src/hexglass_server.gleam`
- **Interface Contract** (STORAGE_IDENTITY.md §C): `PRAGMA user_version` in-transaction migrations with checksums; per-connection pragmas (`busy_timeout=5000`, `cache_size=-65536`, `temp_store=MEMORY`, `mmap_size`, `wal_autocheckpoint`); split volatile `cdragon_meta` into ATTACHed `cache.db` (never in the same txn as user-data writes); weekly + pre-migration `VACUUM INTO backups/`; startup `PRAGMA quick_check` + `foreign_key_check` gates (refuse to open on newer schema); batched insert transactions in ingest paths.
- **Verification Gate**: `make check` + cache-deletion rebuild test + backup snapshot `quick_check` test.
- **Result**: `migrate.gleam` is now a list of `Migration(version, name, sql, run)`; each step after v1 runs in one transaction that sets `user_version` and records a SHA-256 checksum in NEW `schema_migrations` (v4 backfills rows for v1..v4); `verify_checksums` reports edited migrations at startup; a newer database is refused. `configure` sets busy_timeout 5000, cache_size -64MB, temp_store MEMORY, mmap 256MB, wal_autocheckpoint 1000, foreign_keys (the transaction writer also gets busy_timeout). The catalog cache moved to an ATTACHed `hexglass-cache.db` (v4 copies existing rows, then drops `main.cdragon_meta`; the table is recreated empty when the file is deleted). Startup: `quick_check` + `foreign_key_check` gate (refuse to open), a `VACUUM INTO backups/hexglass-<unix>.db` before any migration of an existing database (including pre-versioning v0), then weekly backups, keeping the newest 4 (NEW `hexglass_fs_ffi.erl`). Ingest already batched inserts in transactions (`transaction.write`, merged earlier). Live check on a copy of the real DB: pre-migration backup of v0 (quick_check ok), migration to v4 with 4 checksums, 1 catalog row moved to the cache file, API serving. Fixed during the check: the pre-migration backup was skipped for v0 databases. Tests sqlite_hardening_test (7). Server 168.

#### T-133 · Study-Group Privacy: Salted Member IDs, No Riot IDs Over the Wire
- **Track**: Shared + A | **Depends On**: T-130 | **Status**: DONE (2026-12-04)
- **Owns Files**: `server/src/sync/signed_sync.gleam` (extend), `shared/src/hexglass/study_group.gleam`, `server/src/db/group_store.gleam`, `server/test/group_privacy_test.gleam`
- **Interface Contract** (STORAGE_IDENTITY.md §D): `member_id = HMAC-SHA256(HKDF(group_secret, salt="hexglass-member-id", info=group_id), puuid)` — keyed, per-group salted, unlinkable across groups; bundle header gains `secret_version` (rotation = ejection) + `prev_bundle_hash`; bundle writer never emits PUUIDs/Riot IDs (display labels are locally-chosen pen names); reader accepts v1 legacy during one transition window; `groups`/`group_members` tables; `retired_member_ids` tombstone handling. Address security candidate C-1: move the group secret out of request bodies into local config.
- **Verification Gate**: `(cd server && gleam test)` — tampered-bundle rejection, wrong-secret_version rejection, raw-PUUID-field import refusal, member-isolation tests.
- **Result**: `signed_sync.member_id` = `HMAC-SHA256(HKDF(group_secret, salt "hexglass-member-id", info group_id), puuid)` (128-bit hex, `m_` prefix; HKDF via Erlang crypto FFI, no new dependency): unlinkable across groups. Bundle v2 = shared `study_group.BundleHeader` line (`group_id`, `secret_version`, `created_at`, `member_id`, `prev_bundle_hash`) + match lines keyed `member_id`. NEW `group_store`: `export_bundle` (never emits PUUID or Riot ID), `import_bundle` (refuses raw identity keys from `study_group.forbidden_identity_keys`, a wrong `secret_version` and a bad signature; replayed bundles are skipped; out-of-order bundles refused via the per-member chain; retired members skipped), `retire_member` (drops that member's rows in that group and tombstones them in `retired_member_ids`), `set_member_label` (local pen names). Legacy v1 bundles are accepted until 2027-03-01 UTC. Migration v5: `groups`, `group_members`, `retired_member_ids`, `group_bundles`; imported rows carry `matches.group_id`. NEW `POST /api/group/import`; C-1 was already fixed (the verify endpoint reads `HEXGLASS_GROUP_SYNC_SECRET` from config), and import does the same plus NEW `HEXGLASS_GROUP_SECRET_VERSION`. Not done: limiting `group_synced` reads to groups the active profile belongs to (no local profile↔group membership yet). Also fixed in T-132's backups: a second backup in the same second no longer fails. Tests: group_privacy_test (9), shared group_bundle_test. Shared 44+44, server 176.

#### T-134 · Honesty Engine: Wilson Intervals, BH Chips & MDE-Aware Sample Labels
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/stats.gleam`, `server/src/db/explorer_sql.gleam`, `client/src/ui/primitives.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §5): Wilson score intervals (Evan Miller SQL form) on every rate (top4/win/pick); rank by Wilson lower bound by default with a raw toggle; Benjamini-Hochberg at q=0.05 for entity rankings ("✓ above noise" chips for survivors); MDE-aware sample labels ("n=45 → differences smaller than ±15pp top4 are indistinguishable from noise") replacing the raw n<50 dimming criterion with CI-width-driven dimming; Wilson LB shown WITH point estimate.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && make check` + verified-number regression tests (12/30 → [0.246, 0.577] etc.).

#### T-135 · Same-Lobby Plackett-Luce Comp Ratings + EB 2.0 + TierScore
- **Track**: Shared + A + C | **Depends On**: T-134 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/ratings.gleam` (new), `server/src/db/comps_sql.gleam`, `server/src/db/ratings_store.gleam`, `client/src/views/comps.gleam`, `shared/test/ratings_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §1): Plackett-Luce MM over full lobby orders (suffix-sum SQL view; 50–100 Gleam iterations; persist converged π per patch on import) with Elo-style display (`1500 + (400/ln10)·ln π`); EB 2.0 — estimate the shrinkage prior weight from data (`k̂₀ = σ̂²/τ̂²`; verified example ≈ 36 games, not our fixed 10), play-rate-weighted μ̂, beta-binomial shrinkage for rates, patch power-prior carry-over (δ≈0.5) for day-1-of-patch stability; transparent composite TierScore `0.60·z(−shrunk_place) + 0.25·z(top4 Wilson LB) + 0.15·z(win Wilson LB)` with fixed cutoffs; Top-4 Share (popularity-adjusted strength) reported next to avg place with a "contested" flag when they disagree.
- **Verification Gate**: `make check` + MM-vs-brute-force likelihood regression test (toy 3-entity), "weak-lobby farmer" artifact test (avg place crowns comp B; BT buries it).

#### T-136 · Item Intelligence 2.0: Necessity Deltas, Pair Lift & Shapley Trios
- **Track**: Shared + A + C | **Depends On**: T-134 | **Status**: READY
- **Owns Files**: `server/src/db/comps_sql.gleam` (BiS engine), `shared/src/hexglass/stats.gleam` (Shapley, Fisher/log-gamma), `client/src/views/{comps,comp_detail,unit_intel_integrations}.gleam`, `server/test/item_stats_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §2): primary metric = within-carry conditional "Necessity" delta (`avg_place(carry games WITHOUT item) − WITH item`, restricted to same comp, n≥20, Wilson-LB'd top4 delta alongside); pair analysis = co-occurrence lift + confidence + Fisher exact (log-gamma in Gleam) + BH, displayed next to pair placement deltas; Shapley decomposition for trio attribution (exact m≤3 where support ≥ 50, 16-permutation sampling above); demote exact-trio ranking to display-only with n≥50 gate; replace the hand-curated `paired_synergy_bonus` with data-driven pair lift; label substitutable item classes (mana items etc.) to avoid split-Necessity artifacts.
- **Verification Gate**: `make check` + Shapley sum-property test (φ sums to v({ABC})) + lift/Fisher verified-number tests (N=200 example → lift 1.667).

#### T-137 · Board Strength, Cap Score & Comp Difficulty Index
- **Track**: Shared + A + C | **Depends On**: T-135 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/{ratings,board_review}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`, `shared/test/board_review_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §3–4):
  - **Cap Score**: reference-class percentiles by exit level — `cap_place = E[place | comp, exit level ≥ 9]`, `cap_p90` (10th percentile), `reach9 = P(exit level ≥ 9)`; composite `0.5·z(−cap_place) + 0.3·z(−cap_p90) + 0.2·z(reach9)`; display "Cap: 2.8 avg (n=210) when it reaches L9 — happens 31% of games".
  - **Comp Difficulty Index**: `DI = 50 + 10·(0.30·z(skill_gap) + 0.25·z(item_dep) + 0.20·z(place_SD) + 0.15·z(contest_penalty) + 0.10·z(reroll_depth))` with EASY (<40) / MEDIUM / HARD (>60) badges + 5 component mini-bars + documented weights.
  - **Contest & pool toolkit**: contested flag per game, hypergeometric expected-gold-per-copy calculators (4-cost @ L8: 10.26%/shop → 19.5g uncontested → +59% at 4 copies taken), `Binomial(7, pick_share)` expected-contesters; contest-sensitivity feeds the difficulty index and pivot advice.
- **Verification Gate**: `make check` + verified-number tests (pool math, DI worked examples) + cap-score percentile tests.

#### T-138 (Research Track) · Conditional-Logit Board Ratings & Augment Offer-Conditional Analysis
- **Track**: Shared + A | **Depends On**: T-135, T-137 | **Status**: SPECCED
- **Owns Files**: `shared/src/hexglass/board_model.gleam`, `server/src/db/ratings_store.gleam`
- **Interface Contract** (ADVANCED_STATS.md §3.2/§6.4): offline conditional-logit (McFadden) Bradley-Terry with board covariates (board_value, trait-tier one-hots, item count, 5-cost density, level, gold_left) fit via IRLS in Gleam (~60 lines); serving = one SQL dot product; augment offer-conditional estimators (`pick_rate_given_offered`, `offer_conditional_delta` stratified by stage + co-offered bundle, EB-shrunk) — our staged-offer data is the differentiator almost no public site can replicate. Optional: DuckDB `sqlite_scanner` read-side adapter for scan-shaped refits (behind the analytics interface; `make check` never requires DuckDB).
- **Verification Gate**: `make check` + IRLS convergence tests + offer-conditional stratification tests.

> **Overlap**: T-100 (real local identity) supersedes the PUUID-binding part of T-130/T-131. Do T-100 first.
