# Hexglass State Ledger

Updated: 2026-12-03
Active Milestone: Phase 13 Complete (`T-059`..`T-060` DONE — Full Audit, HOME Landing, Grouped Nav + Footer w/ Riot Boilerplate, Patch Selector, Shrunk-Order Integrity Fix, Loopback Origin Guard)

## 2026-12-03 Unit Instance IDs
- Riot ingest, group import, and demo seed persist zero-based board unit positions; group NDJSON already preserves position through its ordered units array.
- Explorer unit filters, holder Items and Builds, comp BiS trios, and player match history use per-copy item ownership. Explorer counts each board once per item or identical build; Builds still requires exactly three equipped items.
- Startup upgrades existing databases in place. Legacy rows default to `unit_idx = 0`; if a historical board had multiple copies of the same champion, their original item ownership cannot be recovered from those rows.
- Riot and group imports commit the match and board together. Holder Item drill-down adds the clicked item to the existing unit filter, and comp BiS counts identical trios once per board.

## 2026-12-03 Explorer Step 2 — Holder and Builds
- Explorer Items binds to the holder when there is exactly one positive unit filter; the caption and item drill-down reflect that scope. Both holder-bound and board-wide item stats count each board once per distinct item.
- The workspace and HUD expose three-item Builds for one positive unit filter. Unit changes retarget Builds; removing or adding a second unit switches to Items. Browser preferences and bookmarks restore the holder from the saved filters.
- The main Explorer table displays the API's Pick % after sample size.
- Builds drill-down preserves repeated item IDs and requires that many copies on the selected unit.
- Unit DSL filters preserve build drill-down on browser reload with bracketed required/excluded items and an optional exact or ranged item count (e.g. `+ezreal[shojin,-guinsoo]#3`).
- Browser-local Explorer filters allow up to 2048 characters and still drop only whole trailing tokens. Other preference caps are unchanged.

## 2026-12-03 CI Baseline Maintenance
- Aligned the CI and release workflows on Gleam 1.15.0, pinned CI rebar3 for BEAM dependencies, and formatted the shared, server, and client packages.
- Restored the Windows Tauri resource icon at the default `desktop/src-tauri/icons/icon.ico` path.
- Pinned rebar3 in the release workflow and covered canonical tank and utility item IDs and seven-cost frontline units in the comp stats tests.

## 2026-12-03 Explorer P0 — Server Startup
- Restored `MetaComp` construction in `server/src/db/comps_sql.gleam`: tank and utility BiS use observed gear on the selected holder, with empty fields for cohorts without qualifying observations. `server/test/comps_sql_test.gleam` covers both populated and empty cohorts.
- Explorer DSL resolves typed filters against the picker catalog, preserves canonical ID spelling in saved queries, and reports unresolved tokens in both views. Coverage lives in `client/test/explorer_sim_test.gleam` and `shared/test/hexglass_shared_test.gleam`.
- Explorer Place and Delta use the server's shrunk placement and sample-size tie-break in `client/src/hexglass_client.gleam`, without changing the raw values shown.
- Fresh Explorer uses Public Riot / Units / LIVE / n≥20. The live status patch is applied to the query and patch chip for fresh sessions and follow-live bookmarks; fixed and All patches remain explicit selections.
- Tauri's `overlay:toggle_explorer_drawer` event now uses the browser Alt+E dispatch through `client/src/keyboard_ffi.mjs`; the Tauri app exposes its event API, while plain browsers retain the keyboard shortcut.
- Explorer local storage now drops only whole trailing DSL tokens at the existing 256-character cap.
- Explorer DSL passes through canonical IDs absent from the picker catalog without rewriting their case, but never treats an item-shaped ID as a unit, trait, or augment.

## 2026-12-02 Storage & Stats Research Session
- **Research preserved**: `docs/research/STORAGE_IDENTITY.md` (public-lookup vs private-data handling across OP.GG/MetaTFT/lolchess/tactics.tools/tftsense/LCU; Riot has no OAuth for non-production apps — verification ladder = LCU lockfile → BYO dev key → icon challenge; PUUID is the only durable key, Riot IDs are volatile display caches; SQLite hardening (user_version migrations, pragmas, cache.db split, VACUUM INTO backups) + DuckDB sqlite_scanner graduation path; per-group salted HMAC member IDs for study groups) and `docs/research/ADVANCED_STATS.md` (verified formulas: Wilson intervals, BH correction, same-lobby Plackett-Luce/BT ratings, EB 2.0 with data-estimated prior weight (~36 games vs our fixed 10), within-carry Necessity item deltas, pair lift + Fisher, Shapley trio attribution, cap-score reference classes, 5-signal comp Difficulty Index, contest/pool math, luck-vs-skill decomposition, offer-conditional augment analysis).
- **Key codebase gaps confirmed**: `/api/player` returns ALL local_personal rows regardless of requested Riot ID (player_profile_sql.gleam:33-38 — the "lookup = login" bug); hardcoded `local_player` puuid; bookmarks/ledgers have no owner; `hexglass_profile_id` localStorage doubles as last-lookup + de-facto identity.
- **Roadmap Phase 14 added**: T-067 (profiles + connected_accounts + scoped_queries — "lookup ≠ login"), T-068 (connect flows), T-069 (SQLite hardening), T-070 (group privacy), T-071 (Wilson/BH/MDE honesty engine), T-072 (PL ratings + EB 2.0 + TierScore), T-073 (item Necessity/lift/Shapley), T-074 (cap score + difficulty index + contest toolkit), T-075 (conditional-logit + augment offer-conditional research track).
- **Next READY tasks**: T-067 first (unblocks T-068/069/070), T-071 (unlocks T-072/073/074); Phase 13's T-061 (Game Review shell) remains READY and pairs naturally with T-067's scope fix.

## 2026-12-02 Audit Session Summary
- **Research** (preserved in `docs/research/`): `COMPETITOR_LANDSCAPE.md` (tactics.tools/MetaTFT/lolchess/dpm.lol/OP.GG/tftsense/tracker.gg/Mobalytics/Blitz + UX patterns + complaints + Riot TOS landscape), `BRAND_EXPANSION.md` (per-brand analysis + Hexglass home/nav/footer/hero plan), `GAME_REVIEW_SPECS.md` (Riot Match-v5 model + 10 prioritized post-game Game Review feature specs + compliance checklist).
- **Findings report**: `docs/AUDIT_2026-12-02.md`.
- **Security**: Sunfire surface map at `.sunfire/maps/20261202-021028-04f5cf/` (20 entry points, 14 clean). Fixed **F-1** (no Host/Origin enforcement → DNS-rebinding reads + CSRF writes): `local_origin_allowed` guard in `web/router.gleam` + 4 router tests + live 403/200 verification. `docs/SECURITY_AUDIT.md` updated.
- **Data integrity**: Explorer `ORDER BY` now uses the Empirical-Bayes shrunk estimate (raw `avg_place`/`delta` let 1-game flukes top the table) — regression test added.
- **Shipped (T-059)**: `HomeView` landing (`views/home.gleam`: kicker, two-tone HEX|GLASS wordmark + Lumen, tagline, CTA trio, trust line, live KPI strip, TOP COMPS + TOP TRENDS); grouped nav w/ hairline dividers + `nav-*` test-ids + live PATCH badge; `views/footer.gleam` w/ Riot boilerplate (hidden in HUD); `GlyphHome`; 5 new sim tests (`home_sim_test.gleam`).
- **Shipped (T-060)**: PATCH `LIVE 19.1 | ALL` chips in Explorer + Comps (lockstep refetch); `api.fetch_status` + `StatusInfo`; `active_patch` from `/api/status`; `fetch_comps` takes `patch: Option(String)`.
- **Tests**: `make check` PASS (shared 11+11, server 22, client 36, cargo check); `smoke_test.sh` 12/12. Git repo initialized (`.gitignore` added; Gleam builds + local DB excluded).
- **Next READY tasks (Phase 14 Categorized & AX-Ordered `T-061`..`T-080` in `docs/ROADMAP.md`)**:
  1. **Cat 1 — Shell, Contrast & State Stability (DONE — Audit in `docs/CATEGORY_1_AUDIT.md`)**: `T-067` (DONE) → `T-068` (DONE) → `T-069` (DONE)
  2. **Cat 2 — Core Stats Math, Game Modes & OCE Live (NEXT)**: `T-070` (95% CI, worst-case shrink, duplicate-safe 3-item trio BiS, tank/utility BiS + holder) → `T-071` (`RANKED|NORMAL|DOUBLE UP` game modes + full components/radiants/artifacts/breakpoints/unlockables) → `T-072` (live OCE `oc1`/`sea` Set 19 match crawler)
  3. **Cat 3 — Comps, Guides & X-Tier BiS**: `T-073` (carousel icons, early unlock callouts incl. Seraphine, 3-item carry+tank+utility BiS) → `T-074` (X-Tier 1g–7g unit BiS) → `T-064` (force lists) → `T-066` (openers/holders/max-cap guides)
  4. **Cat 4 — Collab Solver & Producer Sona**: `T-075` (3-min gate, frontline/damage balance, minimal negative-delta subset, viability grade) → `T-076` (Sona Producer trait picker, variant BiS, Fast-10 tips, best Collab augments, TFT-original portraits)
  5. **Cat 5 — Data Explorer Depth & Tab UX**: `T-077` (Regular/Artifact/Radiant/Emblem, Trait tier, Augment tier, Unit cost filters + game modes) → `T-078` (dynamic Quick Start + `Tab` autocomplete) → `T-065` (region selector, Trends, share codes)
  6. **Cat 6 — Off-Meta Hub & Top-100 Ladder**: `T-079` (all Set 19 Artifact/Spat/Hero/Trait comps, tips, early holders, Artifact+2 BiS Explorer handoff) → `T-080` (Top-20 preview + Load More to Top-100 Ladder)
  7. **Cat 7 — Post-Game Coaching & Brand Polish**: `T-061` (Game Review shell + advanced 6-Axis Hexglass Review: interest breakpoints, anti-heal/sunder/BiS, stage tempo) → `T-062` (contested/pivot, max-cap, item audit) → `T-063` (HOME below-fold polish + compliance study-hall)

## Task Status (Phases 0–5: Complete)
| ID | Task | Track | Status | Owner / Branch | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| T-001..T-013 | Phases 0–4 Core, Explorer, Overlay, OCR, Sync, CI | All | DONE | main | `make check` & `cargo test` passed |
| T-014 | Live CDragon Icons & Cost-Coded Primitives | B+C | IMPLEMENTED (VERIFY) | main | `cdragon.gleam` icon normalization, `ui/icons.gleam`, `tokens.css`/`surface.css` |
| T-015 | Comp Clustering, BiS Items & Tier Engine | Shared+A | IMPLEMENTED (VERIFY) | main | `domain`/`stats`/`codec`, `db/comps_sql.gleam`, `GET /api/comps` |
| T-016 | Meta Comps UI (`S/A/B/C` + BiS Strips) | C | DONE | main | `views/comps.gleam`, `COMPS` tab + Explorer handoff |
| T-017 | Guided Visual Data Explorer & Filter Picker | C | DONE | main | `views/filter_picker.gleam`, Rank/Min-Sample controls |
| T-018 | Enriched Explorer Rows, Tooltips & Polish | C | DONE | main | Inline icons, BiS mini-strips, 10-segment `placement_bar`, tooltips |

## AX-Optimized Execution Queue (Phases 6–11)
| Order | ID | Task | Track | Status | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 0 | T-021 | Set 19: Prismatic Tour Catalog & Unlockables | B | IMPLEMENTED (VERIFY) | 7-cost `--cost-7` tokens, 16+ unlock conditions, `Collab` dynamic trait, Patch `19.1` seed |
| 1 | T-019 | Brand Identity & Visual Language Spec | Design | DONE | `docs/BRAND_IDENTITY.md`, `DESIGN_SYSTEM.md`, `--bg-elevated`, `--portrait-bevel`, `--tier-s-plus` |
| 2 | T-031 | Live Riot API & CDragon Integration | A+B | IMPLEMENTED (VERIFY) | `hexglass_http_ffi.erl`, `riot_http.gleam`, `cdragon_http.gleam`, `GET /api/status`, `POST /api/sync/cdragon`, `docs/API_SETUP.md`, `api_integration_test.gleam` |
| 3 | T-022 | Comp Detail View (Opener, Item Prio, Tips) | Shared+A+C | IMPLEMENTED (VERIFY) | `CompArchetype`/`CompGuide` codecs, `comp_guides.gleam`, `GET /api/comps/guide`, `views/comp_detail.gleam`, `comp_detail_sim_test.gleam` (20/20 client tests, 0 warnings) |
| 4 | T-023 | Off-Meta & Conditional Comps Hub | A+C | IMPLEMENTED (VERIFY) | `ConditionKind`/`ConditionalComp` codecs, `conditional_comps_sql.gleam`, `GET /api/comps/conditional`, `views/conditional_comps.gleam`, `OFF-META` tab (21/21 client tests, 0 warnings) |
| 5 | T-026 | Set 19 Collab Detector & Custom Comp Builder | Shared+A+C+D | IMPLEMENTED (VERIFY) | `collab_solver.gleam` (6/6 shared tests Erlang+JS), `collab_ocr.rs` (`Alt+Shift+C`), `views/collab_builder.gleam` (`COLLAB` tab + Sona `0/20` tracker, 22/22 client tests) |
| 6 | T-020 | Omnibox, DPM.LOL Leaderboard & News Feed | C+A | IMPLEMENTED (VERIFY) | `leaderboard_sql.gleam`, `news_feed.gleam`, `GET /api/leaderboard` & `/api/news`, `views/{leaderboard,news_feed,omnibox}.gleam`, Set 19 cost fixes & auto-seed upgrade (24/24 client tests) |
| 7 | T-027 | Riot Account Connect & Match History Ledger | Shared+A+C | IMPLEMENTED (VERIFY) | `player_profile_sql.gleam`, `GET /api/player`, `views/player_profile.gleam` (`PROFILE` tab), global `Cmd/Ctrl+K` FFI, 90-unit Collab search/cost filter, Set 18 test data purged |
| 8 | T-028 | Player Review, Climb Graph & Most-Played | Shared+A+C | IMPLEMENTED (VERIFY) | `player_review.gleam` (5-axis grades, LP climb curve, most-played units/traits), SVG climb graph & review cards in `views/player_profile.gleam`, compact HUD topbar & scroll sizing fix |
| 9 | T-024 | In-Overlay Data Explorer & Zero-Friction HUD | C+D | IMPLEMENTED (VERIFY) | Collapsible `Alt+E` In-Overlay Explorer Drawer inside HUD, `100%/85%/70%` opacity presets, `⌘K` HUD jump, Tauri `Alt+E` shortcut, `hud_explorer_drawer_sim_test.gleam` |
| 10 | T-025 | Opt-In Augment Tier & Personal-Stats Popup | C+D | IMPLEMENTED (VERIFY) | `augment_tiers.gleam` (curated Set 19 S/A/B/C tiers), `views/augment_popup.gleam` (3-card popup + personal ledger overlay + one-click pick/log), HUD opt-in pixel OCR toggle, `augment_popup_sim_test.gleam` |
| 11 | T-029 | Study Group Hub (Playbooks & Group Ledger) | A+C | IMPLEMENTED (VERIFY) | `study_group.gleam`, `views/study_group_hub.gleam` (`STUDY` tab: group ladder, pooled opt-in group augment ledger, shared comp playbooks + Explorer handoff), `study_group_sim_test.gleam` |
| 12 | T-030 | Collaborative Match Review & Signed Sync | A+C | IMPLEMENTED (VERIFY) | `hexglass_crypto_ffi.erl`, `sync/signed_sync.gleam` (HMAC-SHA256 NDJSON sign/verify), `POST /api/group/verify-sync`, stage-annotated match review & board compare in `STUDY` tab, `signed_sync_test.gleam` |
| 13 | T-034 | macOS Native Overlay, Keybinding & Notarization Support | D+Mac | IMPLEMENTED (VERIFY) | `macos_support.rs`, `visibleOnAllWorkspaces` + DMG/hardenedRuntime in `tauri.conf.json`, `get_platform_info` Tauri command, `scripts/build_macos_dmg.sh`, `docs/MACOS_SUPPORT.md` |
| 14 | T-032 | End-to-End Overlay & Feature QA Matrix | D+QA | IMPLEMENTED (VERIFY) | Automated `scripts/smoke_test.sh` (12 live API checks) + `docs/QA_MATRIX.md` covering API, all 7 UI tabs, macOS/Windows overlay hotkeys, OCR & Riot TOS compliance |
| 15 | T-033 | Full Bug Hunt & Security Hardening Audit | Sec+Core | IMPLEMENTED (VERIFY) | HTTP security headers in `router.gleam`, `https://` allowlist + `noopener noreferrer` in `news_feed.gleam`, parameterized SQL / Riot key / HMAC / TOS audit in `docs/SECURITY_AUDIT.md` |
| 16 | T-035 | Brand Mascot (Lumen the Prism Owl), Wordmark & Character Sheet | Design+C | DONE | Pure-SVG `ui/mascot.gleam` (`LumenObservant`, `LumenCrowned`, `LumenSleeping`, `LumenFocused`), topbar wordmark lockup, Omnibox & HUD lock integration |
| 17 | T-036 | Custom Geometric Icon Set & Stylized Tier/Rank Crests | Design+C | DONE | `ui/glyphs.gleam` (11 custom 24x24 hex-chamfered SVGs wired into nav/HUD/search/theme), unified `icons.grade_crest` faceted shield crests (`S+/S/A/B/C/D`) |
| 18 | T-037 | 3-Theme Color Switcher, Typography & Surface Elevation Pass | Design+C | DONE | Default **Obsidian & Champagne Brass** + 1-click topbar toggle cycling `Obsidian Brass / Nocturne Violet / Graphite Verdigris` via `data-theme` in `tokens.css` |
| 19 | T-038 | Rectangular Splash Portrait System, Branded Empty States & Stable Nav | C+B | DONE | Fixed-width `176px` topbar lockup (zero nav shift), branded `primitives.lumen_empty_state` across Comps/Off-Meta/Profile/Explorer/Omnibox |
| 20 | T-041 | TFT Set 19 In-Game Shop Portraits & Face-Zoom Framing | B+C | DONE | Official Riot Data Dragon Set 19 shop art (`TFT19_<Key>.TFT_Set19.png` for all 94 units incl. Smeech/Kobuko/Baron Nashor) + `scale(1.24)` face-zoom |
| 21 | T-042 | Cross-App Visual Unification (Profile, Study, Explorer, Off-Meta & HUD) | C | DONE | Unified `icons.grade_crest` faceted SVG shields across Profile 5-Axis Review & Augment Popup; fixed Profile match-history flex-shrink collapse |
| 22 | T-039 | Podium Leaderboard UI (Top-3 Hero Cards & Elevated Rows) | C | DONE | DPM.LOL-style `#1/#2/#3` podium spotlight cards (gold/silver/bronze rank, hero LP + crest, carry portrait, KPI strip) + `#4+` row cards linking to `PROFILE` |
| 23 | T-040 | Leaderboard Champion/Comp Filter, One-Trick Score & Queue Controls | C | DONE | Live `Search champion or player...`, `Rank | OTP Score` sort toggle, `Ranked | Double Up` queue toggle wired in `leaderboard.gleam` |
| 24 | T-043 | Paired 3-Item Synergy BiS Engine & Live Item Artwork | Shared+A+C | DONE | 3-item paired trio delta BiS ranking in `comps_sql.gleam` (IE/JG + Guardbreaker synergy) + live Data Dragon TFT item images in `icons.gleam` |
| 25 | T-044 | Smart Collab Subset Solver (Best 3-of-5 / All-5) & Level 10 Producer Sona | Shared+C | DONE | Evaluates best 3-of-5 vs all-5 Collab units, builds 8-unit Level 8 & 10-unit Level 10 Sona boards, optimizes Sona's Producer trait (+1 breakpoint) |
| 26 | T-045 | Explorer UI/UX Research & Overhaul | C | DONE | Inline `VIEW BY` pivot switcher, 4 hero baseline KPI tiles, 1-click Set 19 quick-start presets, Riot TOS public-augment recovery & Lumen empty states |
| 27 | T-046 | Live Portraits, Face Centering, Zero Broken Icons & All-94 Unit Names/Costs | C | DONE | Live Data Dragon splashes, geometric SVG trait hex pips, centered `50% 20%` face-zoom, full 94-unit fallback catalog merge, zero `TFT19_*` raw names |
| 28 | T-047 | Hardened Client Storage & Zero-Flash Hydration | C | DONE | Allowlisted `storage_ffi.mjs` (zero secrets, 64-char cap, `try/catch`) persisting theme, Riot profile & HUD prefs; zero-flash `—` KPI hydration |
| 29 | T-048 | Comps Archetypes, Accurate Cost Borders & Star-Level Targets | C | DONE | Client-side Set 19 cost resolution (Ezreal=2g, Yuumi=4g), `LVL 5/6/7 REROLL` / `FAST 8/9/10` badges, `3*` reroll / `2*` fast-8/9/10 carry star targets |
| 30 | T-049 | 6-Axis Hexglass Player Review & Custom Review Glyphs | Shared+C | DONE | 6-axis Hexglass Review (`Economy`, `Items`, `Flex`, `Execution`, `Consistency`, `Tempo`) + 6 custom 24x24 geometric SVG glyphs in `player_profile.gleam` |
| 31 | T-050 | Dedicated `NEWS` Tab & Comp-Forcing OTP Leaderboard | C | DONE | Separate full-width `NEWS` tab (`GlyphNews`), full-width Podium `LADDER`, comp-forcing OTP Climb (`Signature Comp`, `Force %`, `+LP Forcing`) |
| 32 | T-051 | Full Selectable Set 19 Augment Catalog | Shared+C | DONE | 54 selectable Set 19 Silver/Gold/Prismatic augments in `augment_tiers.gleam` wired into Logger (`Alt+A`), Popup, and Explorer Filter Picker |
| 33 | T-052 | HUD Customization Options & Pinned Comp Items | C | DONE | Persisted HUD module toggles (`COMP BIS` ON default, `RECIPES` OFF default, `AUGS`, `NOTES`) + Selected Comp BiS card in `hud_strip.gleam` |
| 34 | T-053 | Universal Face-Centered Portraits & Full 8-Unit Personal/Group Comps | A+C | DONE | Switched all League champions to zoomed face-centered Data Dragon `img/champion/<Key>.png`, ignored broken relative `assets/` paths, upgraded `seed.gleam` to full 8-unit boards across all 3 scopes |
| 35 | T-054 | Explorer Unit Intelligence Panel for All 94 Set 19 Units | Shared+C | DONE | Created `unit_intel.gleam` (partner units, trait breakpoints, paired 3-item BiS combos, best Ornn Artifacts) wired into `explorer.gleam` |
| 36 | T-055 | Live Gameplay UI Audit (Screenshots Across All 7 Views + HUD) | QA+C | DONE | Live browser walkthrough at `http://localhost:1234` across Explorer, Comps, Collab, Ladder, Profile, News, and HUD; logged 12 concrete visual/UX findings |
| 37 | T-056 | Audit Fix A — Exact Carry Archetypes, Verified Item/Artifact Art & Clean Pills | Shared+C | DONE | Exact `primary_carry_id` archetype matching (`LVL 6 REROLL` Ezreal / `FAST 8` Ahri), verified live item/artifact icons, clean filter pills (no `TFT19_`), immediate portrait load |
| 38 | T-057 | Audit Fix B — Deduplicated Topbar, Unit Intel Polish & Profile Augment Badges | C | DONE | Removed duplicate topbar Explorer pivots, cleaned Unit Intel trait chips & partner width, `padding-top: 7px` star badge clearance, Silver/Gold/Prismatic augment badges in Profile match history |
| 39 | T-058 | Audit Fix C — Ladder Row Ergonomics & HUD Comp BiS Precision | C | DONE | Widened Ladder row col 1 (`260px`) & search input (`340px`), prioritized carries with BiS items in HUD `COMP BIS` card |
| 40 | T-059 | HOME Landing Hero, Grouped Nav, Footer & Riot Boilerplate | C | DONE | `views/{home,footer}.gleam`, `HomeView` default landing, grouped nav + PATCH badge, 5 sim tests |
| 41 | T-060 | Patch Selector, Shrunk-Order Integrity & Loopback Origin Guard | A+Shared+Sec | DONE | PATCH chips (Explorer+Comps lockstep), shrunk `ORDER BY`, `local_origin_allowed` guard + 4 router tests |

## Last Session Handoff
- Reorganized Phases 6–11 into an AX-optimized execution sequence in `docs/ROADMAP.md` and `STATE.md`.
- Completed `T-019` (Brand Identity & Visual Language Spec): authored `docs/BRAND_IDENTITY.md`, updated `docs/DESIGN_SYSTEM.md`, added `--bg-elevated`, `--portrait-bevel`, and `--tier-s-plus` tokens in `tokens.css`, and added DPM.LOL-inspired crisp inner bevel framing to `.hg-unit-frame` in `surface.css`.
- Next up: `T-031` (Live Riot API & CommunityDragon Integration).
