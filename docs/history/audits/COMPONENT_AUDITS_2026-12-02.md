# Component Audits — HOME, Search/Omnibox, Explorer, HUD, Overlay

Date: 2026-12-02 · Method: 5 read-only audit agents (one per surface) + 1 implementation agent, all claims verified against source with `file:line` evidence. Riot-compliance invariant #1 checked on every surface.

**Headline:** No compliance violations anywhere. Two P0s in the Data Explorer (both correctness/honesty), a systemic P1 in the desktop shell (the Rust→webview event bridge is entirely unwired, corroborated independently by the HUD and Overlay audits), and one P1 in Search (player clicks discard the selected player). The HOME page was already invariant-clean; the un-slop pass found exactly one real markup defect, now fixed and gated.

> **Line-number caveat:** the tree is actively changing (concurrent sessions landed T-122 / T-102 / T-106 / T-116 while these audits ran). Line references were verified at audit time; treat the cited **symbols** (function and msg names) as primary and line numbers as approximate.

---

## What was changed (HOME un-slop pass)

The HOME page was audited against every slop class before fixing: raw hex outside `tokens.css`, gradients, purple/neon palettes, inline `attribute.style` layout, `border-radius > 4px`, missing `num` on stat cells, missing `hg-row--low-sample`/LOW badge on `sample_size < 50` rows, re-implemented primitives, and hardcoded CSS colors. **All zero hits** — the page was already compliant (a DOM-level audit via a temporary `lustre/dev/simulate` harness swept every rendered `<span>` and row class; the scratch file was deleted after).

Exactly one real defect found and fixed:

| File:Line | Before | After |
|---|---|---|
| `client/src/views/home.gleam:173` | `attribute.class("hg-hero-cta " <> cls)` — helper blindly prepended the base class | `attribute.class(cls)` — helper takes the full class |
| `client/src/views/home.gleam:125` | `hero_cta("hg-hero-cta--primary", ...)` | `hero_cta("hg-hero-cta hg-hero-cta--primary", ...)` |

Net effect: the secondary hero CTA no longer renders the duplicated token `class="hg-hero-cta hg-hero-cta"`.

**Verification (verbatim):**
- `make fmt` — exit 0.
- `scripts/check_invariants.sh` — `[6/6] ... All Hexglass invariants passed.` (re-confirmed independently after the agent finished).
- `(cd client && gleam test)` — **83 passed, no failures** (includes all 9 `home_sim_test` + 3 `t020_discovery_sim_test`).
- `tokens.css` untouched. Working-tree delta among code files: `client/src/views/home.gleam | 4 ++--` only.

**Known leftovers flagged, intentionally not changed** (out of a compliance-only pass): HOME comp rows with n<50 show raw `AVG` only (no shrunk beside it, unlike `comps.gleam:369-370`); dead home CSS `.hg-home-below-card` (`surface.css:3304`) and `.hg-home-fund-*` (`surface.css:2871-2910`); `rgba(...)` literals in other views' CSS rules. Note: `make fmt` also mechanically formatted `shared/test/hexglass_shared_test.gleam` (a concurrent session's in-flight file, format-only).

---

## 1) HOME Page Audit

**No P0s.** Invariant hygiene solid: zero raw hex/gradients/inline styles in the view layer, `num` on every stat cell, LOW badge per DESIGN_SYSTEM §6, real `⌘K` binding, sim-tested em-dash hydration.

- **[P1] Ladder snapshot card renders a perpetual "Loading…" lie** — `home.gleam:421-423`. Only two states: rows or "Loading regional Challenger standings…". A successfully-loaded-but-empty regional ladder (STATE.md records empty Apex ladders at set launch) renders as infinite loading; a failed fetch also falls through to loading copy. Fix: branch three ways — loading / loaded-empty ("No Challenger standings yet for {region}.") / error via `primitives.error_strip`.
- **[P2] KPI tiles display fake-precision `0.00` after a completed empty load** — `home.gleam:190-207`. `hydrating` is `loading && baseline_games == 0`, so zero-game tenants show `0 / 0.00 / 0.00%` as if measured. Show `—` for AVG PLACE / TOP 4 when `baseline_games == 0` (keep true count `0` for GAMES TRACKED).
- **[P2] Active nav state invisible to assistive tech** — `hexglass_client.gleam:2392-2445`, `subnav_tab` at 2265+. Add `aria-current="page"` to active tabs in both topbar and hub subnav (test-ids stay intact).
- **[P3] Card titles are `<span>`s — no heading navigation** — `home.gleam:2461, 499-501`. Only heading on HOME is the hero `<h1>`. Promote the four below-fold card titles to `<h2>` (+ `margin: 0` guard) and name the two grid `<section>`s.
- **[P3] Micro-label text fails AA contrast (≈3.1:1)** — `surface.css:2394 (.hg-trust-line), 2422 (.hg-kpi-label), 2544+ (footer)`. The compliance trust line is the least legible text on the page. Use `--ink-secondary` for ≤10px mono labels or bump to 11px+.
- **[P3] Trend-row thumbnails hardcode cost 3** — `home.gleam:339` (`icons.unit_portrait(row.display_name, "", 3, 1)`), painting every hairline `--cost-3` blue. Thread the real cost or render cost-neutral frames.
- **[P3] Dead/duplicated home CSS** — `.hg-home-fund-*` (`surface.css:2871-2907`) and `.hg-home-below-card` (`3304-3311`) have zero usages; `.hg-home` defined twice (2277 shadowed by 3408), `.hg-hero` re-tuned at 3419. Consolidate to one source of truth.
- **[P3] Stale docs advertise removed HOME content** — `docs/history/audits/FINAL_ROADMAP_AUDIT.md:49,65` reference a below-fold "Architecture Comparison Matrix" + "Riot Policy card" that no longer exist. Restore the policy card or amend the doc.
- **[P3] No skip link; static `<title>`** — `index.html`. 9 topbar tab stops before main content; `document.title` never reflects the active view.

**Strengths:** exemplary numeric discipline (LOW badge at full contrast, "AVG —" for `avg_place == 0.0`), sim-tested zero-flash hydration, zero token violations, honest copy (mono-caps labels, DEMO kicker, no hype), sensible responsive scaffolding.

## 2) Search / Omnibox Audit

**No P0.** No server-side search endpoint and no debounce by design — the omnibox is a synchronous client-side filter over three already-fetched lists, so the search itself is race-free (a genuine strength). All search-adjacent SQL is parameterized.

- **[P1] Omnibox player results discard the selected player** — `omnibox.gleam:172` + `hexglass_client.gleam:1933`. Every player row binds `on_jump_leaderboard` → `SelectViewMode(Leaderboard)`; `game_name`/`tag_line`/`region` are dropped at the click site, so searching "Doublelift" and clicking lands on the generic ladder top. The right message already exists — `OpenLeaderboardPlayer` (`hexglass_client.gleam:868`) — and leaderboard rows use it. Fix: `on_jump_player: fn(LeaderboardEntry) -> msg` dispatching `OpenLeaderboardPlayer(...)` per row.
- **[P2] Search re-ranking rewrites ladder ranks** — `leaderboard.gleam:67`. `filter_and_sort` reassigns `rank: idx + 1`, so a #40-ranked player renders as "#1" under any query, contradicting the server-assigned rank. Keep the server rank for display.
- **[P2] Last-arriver-wins race on leaderboard responses** — `hexglass_client.gleam:331, 841, 1417-1423`. Rapid region flips let a slow earlier response overwrite the fresh one. Guard the write with `resp.region == model.leaderboard_region` (or a request counter). Same pattern applies to `CompsLoaded`.
- **[P2] No loading state for the ladder** — `hexglass_client.gleam:204` + `leaderboard.gleam:96`. Model seeds an empty response with no `leaderboard_loading` flag, so the initial fetch flashes the false hard claim "LADDER IS EMPTY / Riot has no Master+ players in this region yet". Add the flag and a loading row.
- **[P2] Omnibox popup has no combobox/listbox semantics or focus management** — `omnibox.gleam:20-198`. No `aria-label`/`role="combobox"`/`aria-expanded` on the input, no `role="listbox"`/`role="option"`, no arrow-key/Enter activation, and ⌘K never focuses the input (first keystrokes go nowhere). Add dialog/listbox roles + focus-on-open.
- **[P2] Tab-completion in the Explorer DSL steals focus** — `explorer.gleam:537` + `hexglass_client.gleam:393-402`. Nothing calls `prevent_default` for Tab, so accepting a suggestion also moves browser focus out of the input, breaking the advertised type→Tab→type loop.
- **[P3] Unit search uses a hardcoded roster** — `omnibox.gleam:29-33` filters `collab_solver.set19_collab_pool()` instead of the fetched `model.catalog.units`; patch-refreshed units are invisible and sources can drift.
- **[P3] Comp search matches display name only** — `omnibox.gleam:24-28`; "Ahri" finds the unit but not comps containing Ahri. Match `c.units` as a secondary pass. Result caps (4/5/3) are arbitrary and unexplained.
- **[P3] Equal-LP tie order is non-deterministic** — `leaderboard_sql.gleam:104-106` + `leaderboard.gleam:46-49`; also duplicate `data-test-id`s (`ladder-row-` <> game_name). Add `puuid` secondary sort key and puuid-keyed test ids.
- **[P3] Cold leaderboard request serializes up to 20 Riot name lookups in-request** — `leaderboard_sql.gleam:156-185`; first cache-miss request blocks ~20 account-v1 round-trips while the UI shows the misleading empty state.

**Strengths:** zero SQL injection surface, race-free by construction, honest demo labeling with DEMO badge, centralized well-factored key handling, deterministic pagination caps, well-tested critical flows.

## 3) Data Explorer Audit

**Two P0s — both are correctness/honesty bugs that reintroduce failure modes the server was explicitly fixed to prevent.**

- **[P0] Client re-sorts every response by raw `avg_place`, defeating the Empirical-Bayes shrunk ordering** — `hexglass_client.gleam:1341-1353, 601-606, 1634-1644`. The server orders `SortByAvgPlace`/`SortByDelta` by the shrunk expression so a 1-game outlier can never outrank a solid sample (`explorer_sql.gleam:414-437`, regression-tested). `ExplorerLoaded` then re-sorts received rows with `sort_rows`, which compares **raw** `avg_place`/`delta` — reintroducing the exact outlier-skew the server fix removed. `sort_column_reorders_rows_test` codifies the bug. Fix: delete `sort_rows` from `ExplorerLoaded`/`SelectSort` (server ORDER BY is authoritative) and update the test so raw and shrunk disagree and shrunk wins.
- **[P0] Lowercased DSL / share-code / persisted filters can never match mixed-case ledger IDs (silent empty tables)** — `query_parser.gleam:22-29,44` vs `explorer_sql.gleam:441+` and `hexglass_client.gleam:416-427, 2092-2166`. `parse_tokens` lowercases everything; the ledger stores `TFT19_Ahri`, `TFT_Item_Bloodthirster`; `compile_filter` emits case-sensitive `unit_id = ?`. So the flagship typed path (`+ahri:2+ !item:bt`), every Tab autocomplete, every share code, and every reload produce predicates matching zero rows. Users see "NO MATCHING COHORT ROWS" with no explanation. Fix: canonicalize tokens through the catalog to the exact `api_name` at filter creation, and/or case-insensitive matching (`LOWER(...) = LOWER(?)` / `COLLATE NOCASE` + index work in `migrate.gleam`). Server test: `HasUnit("tft19_ahri")` matches `TFT19_Ahri`.
- **[P1] REGION selector is cosmetic — no data path exists** — `hexglass_client.gleam:482-484`, `domain.gleam:99-109`, `handlers.gleam:373-390`, `explorer_sql.gleam:51-181`. `SelectExplorerRegion` sets a model field nothing consumes; no region column in `matches`; five active-looking chips imply scoping that never happens (and it isn't persisted). Fix end-to-end or relabel "coming soon".
- **[P1] Share codes and persisted queries silently lose constraints/view state** — `query_parser.gleam:31-49`, `explorer.gleam:1666-1699`, `hexglass_client.gleam:2141-2166`. `format_filter` drops `HasUnit` item-count bounds, required/excluded items; `encode_share_code` omits mode/patch/sort/sub-filter and maps `ByCarryTrio`→`"item"`. Loaded views return visibly broader data with no warning. Fix: serialize the full filter AST (HG2 / JSON-in-base64); keep `format_filter` for pill display only.
- **[P1] ByTrait pivot discards the shrunk ORDER BY server-side** — `explorer_sql.gleam:316-367`. `snap_and_merge_trait_rows` re-sorts merged tier rows by raw `avg_place` (`:366`) after SQL ordered by `shrunk_place_expr` — same outlier-skew P0, server-side, uncovered by the ByUnit-only sort test.
- **[P1] Silent failure paths: invalid share codes and unknown DSL tokens vanish** — `hexglass_client.gleam:506-507, 416-427`. `LoadExplorerShareCode` on `Error` is a no-op; `SubmitCommandFilters` drops unknown tokens ("+zrt", "item:shojn") and reruns as if nothing happened. Surface inline feedback; keep input content when nothing parsed.
- **[P2] Stale table renders as fresh on error, no retry** — `explorer.gleam:262-269` + `hexglass_client.gleam:1355-1358`. Previous rows stay on screen with a tiny error pill; `primitives.error_strip` (role=alert + RETRY) is unused here.
- **[P2] Zero-cohort KPIs display fabricated-looking defaults** — `explorer_sql.gleam:204` + `explorer.gleam:276-298`. Empty cohort → `0 / 4.50 / 0.00% / 0.00%` once loading flips false. Gate all four tiles on `baseline_games > 0`.
- **[P2] Stale-response race + drill-down reads the wrong pivot** — `hexglass_client.gleam:601-613, 1341-1353`. No request sequencing on rapid chip toggles; `DrillDownRow` builds its filter from `model.query.pivot` while rows belong to `loaded_pivot` (item id parsed as a unit mid-switch). Add query tokens; use `loaded_pivot`.
- **[P2] Refetch loading invisible; sort headers disagree with rows** — `explorer.gleam:276, 1041-1097`. Add a `hg-table--refreshing` dimming class when loading with rows present.
- **[P2] Filter picker: no empty state, silent 8-result cap, no Escape, no autofocus** — `filter_picker.gleam:141-165` + `hexglass_client.gleam:962-977`.
- **[P2] Trends strip ignores sample honesty and the active sub-filter** — `explorer.gleam:1540-1619`. Gainers/fallers computed from raw rows (not the sub-filtered table set) with no min-n gate: an n=3 "BIGGEST FALLERS" headline can lead the page.
- **[P3] A11y of tooltips/sort affordances** — `title`-only tooltips (`primitives.gleam:132-155, 227-246`), no `aria-sort`/`aria-pressed` (`explorer.gleam:1309-1324`).
- **[P3] Sort direction neither shown nor togglable**; `Shrunk`/`Dist` unsortable; SQL comment contradicted by alias use (`explorer_sql.gleam:414-439`).
- **[P3] Raw `rgba(248, 113, 113, …)` literals evade the token grep** — `surface.css:447, 537, 1181` (`.hg-status-pill--err`, `.hg-pill--exclude`, `.hg-tab--danger`). Add `--danger-border` token.
- **[P3] O(rows × catalog) linear scans per render** — `explorer.gleam:1236-1307, 1405-1538`; fine at LIMIT 150 but this is the hottest path. `dict`-keyed lookups once per render pass.
- **[P3] Documented `/`-focuses-DSL shortcut unimplemented** (`DESIGN_SYSTEM.md` rule 7 vs `keyboard_ffi.mjs:17-40`); region not persisted; `pick_rate` computed but displayed nowhere.
- **[P3] Test gaps**: no n=0 row render test, no empty/error/preset tests; the "TOP PERFORMING" quick-start fallback claims performance for hardcoded Ahri/Ezreal/Smeech/Sona (`explorer.gleam:643-650`) — relabel "SUGGESTED" until comps load.

**Strengths:** parameterized SQL from a typed AST, real EB-shrunk ordering server-side with ci95/worst-case tooltips, invariant #4 genuinely enforced by `invariant_numeric_test.gleam`, mode chips done right, thoughtful empty states, T-111 narrow-window groundwork holds.

## 4) HUD Strip Audit

**No P0 — compliance clean** (no memory reads, no injection, no live scouting; OCR opt-in and double-gated). The problems are integration and state-sync breaks.

- **[P1] Desktop hotkey → webview event bridge is completely unwired** — `desktop/src-tauri/src/lib.rs:165-251` emits `overlay:toggle_explorer_drawer`, `overlay:open_augment_logger`, `overlay:ocr_prefill`, `overlay:collab_prefill`, `overlay:click_through`; `client/src` contains zero Tauri event listeners. In the packaged overlay: **Alt+A never opens the Augment Logger, Alt+⇧A/C never pre-fill OCR, and the drawer toggle only works when the webview already has focus.** This falsifies two `docs/QA_MATRIX.md` §3 rows. Fix: one `tauri_event_ffi.mjs` bridging the five events to Lustre msgs, registered beside `global_keys_effect()` (`hexglass_client.gleam:256`).
- **[P1] In-overlay lock and OCR toggles are label-only controls** — `hud_strip.gleam:113-115`, `hexglass_client.gleam:383-385`, `lib.rs:110-112`. `ToggleClickThrough` flips model state with `effect.none()` — `set_ignore_cursor_events` is never invoked from the UI; `hud-ocr-toggle` flips client `ocr_opt_in` while the real gate is Rust's `augment_ocr::is_enabled()`, set only by a command nothing calls. HUD shows `[LOCKED]` while the window stays interactive, and `OCR: ON` while OCR can never fire. Fix: bridge via `invoke` and derive labels from shell-confirmed state.
- **[P2] Opacity preset is session-only while modules persist** — `hexglass_client.gleam:1065` vs `:227/:1075`. `SelectHudOpacity` never calls `save_pref`; every relaunch resets 85%/70% users to 100%.
- **[P2] HUD mini-table rows violate Hard Invariant #4** — `hud_strip.gleam:584-594`. `view_mini_row` renders `avg_place` + delta badge without `primitives.low_sample_row_class`; a 12-game bucket reads identically to a 5,000-game one mid-game. (`num` is correctly present.) Fix: append the class and show `n`.
- **[P2] Closing the Explorer drawer loses prior click-through state** — `hexglass_client.gleam:1079-1097`. Opening forces `click_through: False`; close restores the already-clobbered field — a locked overlay silently becomes interactive over the game. Capture and restore the pre-drawer value.
- **[P3] Hardcoded ⌘K glyph on Windows; `Alt+A`/`Alt+⇧A` hints dead in plain browser builds** — `hud_strip.gleam:152, 238, 249`.
- **[P3] Permanent chrome taxes glanceability** — status/opacity/module-toggle rows (~90px) always render in the 340px strip; with the drawer's 8 mini rows the augment stage pills push below the fold. Collapse controls into the Lumen toggle in compact mode.
- **[P3] HUD-mode refresh drops to Home** — `route_to_slug` maps `CompactOverlayHud → "home"`; F5 exits HUD mode silently. Persist the mode like modules.

**Strengths:** genuinely clean Riot compliance (CI-grepped), hardened storage FFI, bounded lists everywhere (`take(4)`/`take(8)`), `num` applied consistently, sensible module defaults.

## 5) Desktop Overlay Audit (Tauri v2)

**Riot compliance verdict: PASS.** Zero process-memory APIs (grep-clean), OCR modules are pure geometry + string matching, LCU access is loopback-only lockfile auth against the documented gameflow endpoint, the loopback LCU client trusts only the embedded Riot root CA (`desktop/src-tauri/certs/riotgames.pem`).

- **[P1] The Rust↔webview bridge is entirely dead (corroborates HUD audit)** — `lib.rs:165,180,195,225,251` emit five `overlay:*` events; no `@tauri-apps/api` dependency and no `listen()` anywhere in `client/src`; `set_ocr_opt_in`/`get_platform_info` never invoked. Rust state and Lustre state are two divergent sources of truth for the same flags. Fix: one JS bridge module (listeners + `invoke`) or delete the emissions; pick one owner per flag.
- **[P1] `HEXGLASS_PORT` is configurable in name only — four hardcoded `4180`s** — `lcu_watcher.rs:15`, `tauri.conf.json:29,40` (CSP `connect-src`), `client/src/api/client.gleam:30`, plus the server's loopback allowlist (`router.gleam:120`). Change the port and the watcher POSTs to the wrong port, CSP blocks the webview fetch, and the Host guard rejects it. Derive from one source of truth (config command or build-time templating).
- **[P2] One transient LCU failure permanently drops that match's reconcile** — `lcu_watcher.rs:71` maps any HTTP/TLS failure to `GameflowPhase::None`; `PhaseTracker::observe` (`lib.rs:89-90`) resets `saw_in_progress` on `None`. A single 5-second poll hiccup between InProgress and WaitingForStats silently cancels reconciliation for the whole match. Treat `None` as unknown or require N consecutive `None`s.
- **[P2] Zero observability** — no `eprintln!`/`tracing`/`log` anywhere in the crate; every failure path is `let _ = …`/`.ok()` (silent client builders at `lcu_watcher.rs:95-100`; `reconcile_with_retry` gives up after 45/60/120/240s with no trace; also the only guard against silent thread death).
- **[P2] OCR prefill pipeline unreachable; advertised hotkeys are no-ops** — `augment_ocr::is_enabled()` can never become true and nothing listens for the prefill events; two of the seven bindings documented in `overlay_shortcuts()` do nothing. Wire the consumer or hide the bindings.
- **[P3] Window/config polish** — `lib.rs:132` `unwrap()` panics if the window label changes; no `focus: false` on the overlay window (grabs focus at launch over a fullscreen game); `build_macos_dmg.sh` passes the notary password as a CLI arg (visible in `ps`) — prefer `--keychain-profile`; document that the Lustre client must build before `cargo tauri build` (fresh clone embeds an empty `client/dist`).
- **[P3] Latent hygiene** — `Lockfile` derives `Debug` and carries `auth_token`; any future `{:?}` log line leaks it. Implement a redacting `Debug`.

**Strengths:** compliance-first design is real (grep-enforced, `COMPLIANCE.md` matches code, OCR safe-by-default), server hardening solid (loopback Host + exact-origin guards), watcher logic well-tested and bounded (edge-trigger fires once per match, capped retries), env-complete config surface except the `4180` literals, zero sensitive data logged today.

---

## Cross-cutting theme

The desktop shell was built as **three half-connected planes**: Rust state, Lustre state, and server config. One JS bridge module (`tauri_event_ffi.mjs` + `set_click_through`) plus one `overlay_config` command (port/origin reporting) closes both P1 clusters (HUD + Overlay audits) at once. The Explorer P0s share a root cause too: the honesty machinery (EB-shrunk ordering, mixed-case canonical IDs) lives server-side, while the client re-introduces raw-statistic and lowercased-token assumptions at its edges.

## AX handoff prompt (copy-paste for implementation agents)

```text
ROLE: Implementation agent for Hexglass (TFT Set 19 companion) at /Users/corbinjohnson/Projects/gleam-tft.

READ FIRST (progressive disclosure): root AGENTS.md -> docs/history/audits/COMPONENT_AUDITS_2026-12-02.md
(full findings with file:line evidence) -> docs/DESIGN_SYSTEM.md if touching UI -> only the files you own.

HARD RULES (AGENTS.md, enforced by scripts/check_invariants.sh):
- Riot compliance: no process-memory reads, no injection, no live-opponent scouting or real-time
  pick-this-now prescriptions. Screen OCR of the user's own game only.
- Dependencies: shared/ depends on nothing; server/ and client/ only on shared/; desktop/ only
  via local HTTP/Tauri events. Never reverse.
- UI: no raw hex, gradients, inline attribute.style layout, or border-radius > 4px in client/src/**.
  Use tokens.css, surface.css, client/src/ui/primitives.gleam. Every stat cell carries class num;
  rows with sample_size < 50 carry hg-row--low-sample / LOW badge.
- Never git commit or push. Never add dependencies. Write the failing test for each acceptance
  criterion first, then implement (AGENTS.md loop).

TASKS (acceptance criteria; full evidence in the audit doc):

UX-1 Explorer correctness (P0 x2 + P1s) — owns shared/src/hexglass/query_parser.gleam,
  server/src/db/explorer_sql.gleam, client/src/hexglass_client.gleam (explorer wiring),
  client/src/views/{explorer,filter_picker}.gleam + explorer tests.
  AC: (a) client no longer re-sorts server rows by raw avg_place — server shrunk ORDER BY is
  authoritative; a 1-game outlier cannot top the table (update sort_column_reorders_rows_test so
  raw and shrunk disagree and shrunk wins; add a ByTrait ordering test). (b) lowercase DSL tokens,
  Tab autocompletions, share codes, and reloaded persisted filters match mixed-case ledger IDs —
  HasUnit("tft19_ahri") matches TFT19_Ahri (canonicalize via catalog at filter creation, and/or
  case-insensitive SQL match + migrate support; server test required). (c) invalid share codes and
  unknown DSL tokens render inline feedback (reuse hg-status-pill--err) instead of silent no-ops.
  (d) zero-cohort KPI tiles show em-dash when baseline_games == 0; error state uses
  primitives.error_strip with a working Retry. (e) filter picker: Escape closes, empty state
  renders, result cap shows "N of M". (f) trends strip sources from the sub-filtered rows with a
  min-sample gate. (g) stale-response guard: ignore completions not matching the current query
  token; DrillDownRow uses loaded_pivot.

UX-2 Desktop IPC bridge (P1 x2, one fix surface) — owns desktop/src-tauri/src/lib.rs,
  client/src/tauri_event_ffi.mjs (NEW), client/src/hexglass_client.gleam (registration beside
  global_keys_effect), client/src/views/hud_strip.gleam, client/src/storage_ffi.mjs,
  client/test/hud_explorer_drawer_sim_test.gleam.
  AC: (a) all five overlay:* events reach Lustre msgs (drawer, logger, ocr_prefill, collab_prefill,
  click_through) in the packaged overlay. (b) LOCKED and OCR toggles invoke the shell
  (invoke set_click_through + existing set_ocr_opt_in) and derive labels from shell-confirmed
  state — one owner per flag. (c) closing the explorer drawer restores the pre-drawer
  click-through value. (d) hud opacity persists via save_pref and restores on init.
  Verify desktop with: cargo check --manifest-path desktop/src-tauri/Cargo.toml.

UX-3 Port config integrity (P1) — owns desktop/src-tauri/src/lcu_watcher.rs,
  desktop/src-tauri/tauri.conf.json, client/src/api/client.gleam.
  AC: 4180 no longer hardcoded in lcu_watcher.rs:15, tauri.conf.json CSP connect-src, or
  client.gleam api_base_for; all derive from one source (Tauri config command reporting
  HEXGLASS_PORT, or build-time templating). Do NOT weaken router.gleam origin/Host guards;
  if trusted-mode needs the port, extend the trusted path only, with router tests.

UX-4 Search/omnibox (P1 + P2s) — owns client/src/views/omnibox.gleam,
  client/src/views/leaderboard.gleam, client/src/keyboard_ffi.mjs, server/src/db/leaderboard_sql.gleam.
  AC: (a) clicking an omnibox player result dispatches OpenLeaderboardPlayer(game_name, tag_line,
  region) for that entry (test: two different players land on different profiles). (b) filtered
  ladder keeps the server-assigned rank (no rank: idx + 1 rewrite). (c) leaderboard_loading flag —
  no false "LADDER IS EMPTY" during fetch; loading row instead. (d) region race guard: only accept
  LeaderboardLoaded responses matching the selected region. (e) omnibox a11y: focus input on open,
  aria-label + combobox/listbox roles, Enter activates. (f) explorer Tab completion prevents
  default so focus stays in the input. (g) unit search reads the fetched catalog, not the collab
  pool. (h) LP ties get a puuid secondary sort; test ids include puuid.

UX-5 HUD polish (P2/P3, client-only) — owns client/src/views/hud_strip.gleam, HUD rules in
  client/priv/static/surface.css. Depends on UX-2 (state ownership).
  AC: (a) mini rows carry low_sample_row_class + n display (invariant #4). (b) platform-aware
  shortcut glyphs (Cmd vs Ctrl; browser-build hints only when bound). (c) HUD mode persists across
  reload (F5 must not drop to Home). (d) compact mode collapses status/opacity/toggle chrome into
  the Lumen toggle so AUGS stage pills stay above the fold.

UX-6 Overlay reliability (P2/P3, Rust-only, parallel-safe) — owns desktop/src-tauri/src/{lib.rs,
  lcu_watcher.rs, macos_support.rs}, scripts/build_macos_dmg.sh.
  AC: (a) a single failed LCU poll does not reset saw_in_progress (treat None as unknown or
  require N consecutive); test the state machine. (b) eprintln diagnostics on retry-exhausted and
  client-builder failure paths. (c) Lockfile Debug redacts auth_token. (d) overlay window gets
  focus:false; lib.rs unwrap replaced with expect+message. (e) notarytool uses --keychain-profile.

UX-7 HOME polish (P1/P2/P3) — owns client/src/views/home.gleam, home rules in
  client/priv/static/surface.css, docs/history/audits/FINAL_ROADMAP_AUDIT.md reconciliation.
  AC: (a) ladder snapshot card branches loading / loaded-empty / error (no perpetual "Loading…"
  on empty or failed fetches). (b) KPI tiles show em-dash for AVG PLACE / TOP 4 when
  baseline_games == 0 (GAMES TRACKED keeps true 0). (c) aria-current="page" on active topbar +
  subnav tabs; below-fold card titles become h2 with margin guard; sections get accessible names.
  (d) micro-label contrast >= 4.5:1 (--ink-secondary or 11px). (e) trend thumbnails use real unit
  cost tokens or cost-neutral frames. (f) dead .hg-home-fund-* / .hg-home-below-card CSS removed,
  duplicate .hg-home/.hg-hero rules consolidated. (g) FINAL_ROADMAP_AUDIT.md no longer advertises
  removed HOME content.

FILE OWNERSHIP / SEQUENCING (hard rule — single writer):
- client/src/hexglass_client.gleam and client/priv/static/surface.css are single-writer files.
  Never run two tasks that edit them at the same time.
- Safe parallel batch 1: UX-1 (owns hub wiring first), UX-3, UX-6. Then UX-2. Then UX-4.
  Then UX-5. Then UX-7.
- If splitting across sessions, one session per UX-id and pass this whole prompt.

VERIFICATION GATE (every task, all green before reporting done):
  make fmt && scripts/check_invariants.sh && (cd client && gleam test) && (cd server && gleam test)
  && (cd shared && gleam test --target erlang && gleam test --target javascript)
  Desktop tasks add: cargo check --manifest-path desktop/src-tauri/Cargo.toml
If make check is available and quick, run it instead of the parts.

STATE.md: append task status, changed files, and contract deltas per AGENTS.md loop step 5.
```

---

# Site-wide pass (2026-12-03) — cluster audits + un-slop rounds

Same dual methodology as the HOME pass, extended to every remaining view: (1) read-only cluster auditors (4) producing prioritized findings; (2) sequential un-slop rounds (4) applying the mechanical fix classes — source greps per violation class **plus** a temporary DOM harness (`lustre/dev/simulate`) sweeping rendered output for `style=`/hex/gradients/`num`/low-sample/aria issues, scratch deleted before each final gate. Single-writer discipline held for `surface.css`/`primitives.gleam`/`hexglass_client.gleam` while the concurrent UX-2/UX-4/UX-5 sessions (from the handoff prompt above) were landing work; every finding was re-verified against the current tree before fixing, and two were skipped as already fixed by UX-4.

## Cluster audit findings (improvements — P1/P2 digest)

**COMPS cluster** (`comps`, `comp_detail`, `conditional_comps`): [P1] `cfg.error` accepted but never rendered — fetch failure rendered the false claim "NO CONDITIONAL LINES" (`conditional_comps.gleam`); [P2] `fallback_guide` placeholder renders identically to real telemetry; [P2] hardcoded "(3)" in CARRY BIS drawer header; [P2] no `aria-pressed` on any toggle chip; [P2] positioning legend chips ≈1.9:1 contrast; [P2] zero heading structure. P3s: per-item `n=` unmarked, EXPLORE styled as permanently-active tab, `resolve_set19_cost` cost map embedded in the view, stale-refresh without signal, empty positioning variants rendering 28 silent hexes at "CONSENSUS · n=0".

**SOCIAL cluster** (`leaderboard`, `player_profile`, `news_feed`, `study_group_hub`): [P1] filtered ladder rewrites ranks (`rank: idx + 1` — #117 renders as "#1"); [P1] false "LADDER IS EMPTY" during fetch + stale rows during region refetch; [P2] profile summary strip fabricates `0.00/0.00%/0.00%` for zero-game profiles; [P2] study-group rows bypass invariant #4 entirely; [P2] four inputs with placeholder-only names; [P2] class-only toggle state; [P2] `--ink-muted` ≈3.1:1 at 9–11px. P3s: climb graph visual-only + `preserveAspectRatio="none"` dot stretch, news has no empty state and demotes unsafe URLs to `href="#"`, dead always-active RANKED tab, fixed grid tracks without narrow fallback, invariant tests only cover Explorer.

**LEARNING cluster** (`fundamentals`, `game_review`, `augment_tiers`, `augment_popup`, `augment_logger`): [P1] chip active state class-only across the tier page and logger/popup (fundamentals holds the in-repo `aria-pressed` reference pattern, unapplied); [P1] both overlays lack dialog semantics/focus management; [P2] Wilson `shrunk_delta` computed but rendered toneless; [P2] LOW badge gated on `offers_n > 0` — vanishing exactly where samples are worst; [P2] error state a dead end (no RETRY); [P2] popup sample offers indistinguishable from live offers (one click corrupts the ledger). P3s: headings missing on two dense pages, `hg-tab` class reuse on non-interactive spans, no `aria-live` on logger results, duplicated LOW-badge markup, cold-start double message.

**TOOLS cluster** (`collab_builder`, `omnibox`, `filter_picker`, `footer`, topbar): [P1] collab picker has no 6-selection cap — counter can read "7 / 6 SELECTED" (`ToggleCollabUnit` appends unconditionally); [P2] `aria-pressed` missing on chips/pills/cat_tab; [P2] omnibox modal without dialog semantics and backdrop not click-to-close; [P2] picker trait rows render a fabricated `num` "2" (`trait_badge(..., 2)`). P3s: theme toggle named only by palette, hardcoded ⌘K glyphs, three placeholder-only inputs, zero headings, footer legal at 8.5px tooltip-gated, decorative portraits double-announcing names, `.hg-collab-picker-grid` defined twice (duplicate silently halved max-height).

**Strengths confirmed cluster-wide:** invariant #3 clean under grep in every cluster (zero raw hex/gradients/inline styles; radii tokenized), numeric discipline culture (honest `—`, LOW badges, Wilson LB), keyboard-first navigation with a working Escape cascade, pervasive `data-test-id` coverage, fundamentals' table semantics best-in-codebase.

## What was changed (un-slop rounds — all gates green)

**UX-7 HOME polish** — AC(a) ladder snapshot card now branches loading / loaded-empty / error (`error_strip` + RETRY; `home.gleam:450-478`, new `HomeConfig` fields); AC(b) KPI em-dash when `baseline_games == 0` (true counts keep 0); AC(c) `aria-current="page"` on active topbar + subnav tabs, 4 card titles → `h2` + margin guard, sections/`aria-label`s; AC(d) `.hg-trust-line` → 11px `--ink-secondary` (6.8:1), `.hg-footer-legal` → `--ink-secondary`; AC(e) trend thumbnails resolve real catalog cost (unknown → neutral `data-cost="0"` frame); AC(f) dead `.hg-home-below-card` removed, `.hg-home`/`.hg-hero` duplicates consolidated, max-width absorbed into base rules; AC(g) `docs/history/audits/FINAL_ROADMAP_AUDIT.md` amended (stale Matrix/Policy-card references gone). Tests 9→13 in `home_sim_test`.

**Round 1 · COMPS** — error_strip on conditional fetch failures (false claim suppressed); `PROVISIONAL` badge on all guide-derived cards when `guide` is None; real BiS count replaces hardcoded "(3)"; `aria-pressed` ×10 chip sites; legend chips to `--bg-canvas` text (≈7–10:1); heading structure (h2 comp names / h3 card heads + margin guard); per-item `n=` low-sample parity (`low_sample_row_class` + `low_n_badge`); empty positioning note replaces the silent 28-hex board; extra invariant-#4 catch: conditional cards carry `hg-row--low-sample` (old test pinned the absence — flipped).

**Round 2 · SOCIAL** — loading gate covers stale rows during region refetch; profile summary strip em-dashes at zero games; study-group ladder + pooled-augment rows get low-sample markers + `n` (invariant #4); `aria-label` on all six inputs; `--ink-muted` raised to `#7a8ca4` in all three themes (**3.1:1 → 5.08–5.35:1** on panel, ≥4.5:1 worst-case on elevated); `aria-pressed` on RANKED + region buttons; LOAD MORE → dedicated `.hg-action-btn`; climb graph `role="img"` + aria-label + uniform aspect; news empty state + non-https items render as unlinked articles with a note; ≤980px stacking fallbacks; 3 new CI invariant tests (ladder/podium/study rows). *Already fixed by concurrent UX-4, verified and skipped: rank rewrite, loading flag.*

**Round 3 · LEARNING** — `primitives.pivot_tab` now emits `aria-pressed` (cascades cluster-wide + cost filters), `segmented_tab` delegates to it, chip rows wrapped `role="group"` + labelled; `delta_stat_cell` renders `delta_badge(shrunk_delta)`; LOW badge renders whenever `is_low_sample` incl. n=0 via `primitives.low_n_badge`; error → `error_strip` with RETRY (re-issues current scope/stage fetch) + banner suppression on error; popup sample offers get `SAMPLE` note + per-card tag; game_review/augment_tiers headings; logger results `aria-live="polite"`; dedicated `.hg-verdict-pill` tones + `.hg-log-cta` replace borrowed tab classes.

**Round 4 · TOOLS** — `ToggleCollabUnit` refuses adds at 6 (counter can never read "7 / 6"; pool-full note + disabled chips, deselect always allowed); `aria-pressed` on collab chips/AUTO/sona pills/picker cat_tab; omnibox modal `role="dialog"`+`aria-modal`+label moved onto `.hg-modal` + backdrop click-to-close via a positioned hit-catcher (no new FFI); fabricated trait "2" replaced by a no-number picker badge; theme toggle `aria-label`; decorative portraits `aria-hidden` where name text is adjacent; **`--danger-border` token added to all three themes**, three `rgba(248,113,113,…)` literals swapped (incl. `.hg-status-pill--err`, same violation class); `.hg-collab-picker-grid` consolidated to one rule; footer legal 8.5→10px + full sentence exposed as `hg-sr-only` text; collab/picker search inputs labelled. *Already fixed by UX-4, skipped: omnibox focus-on-open, combobox wiring, omnibox input label.*

**Verification per round:** `make fmt` clean → `scripts/check_invariants.sh` **6/6** → `client gleam test` progression **98 → 101 → 108 → 112 → 118, zero failures**; every scratch harness deleted before its final gate; final regression suites added in each cluster's sim tests + `invariant_numeric_test.gleam`.

## Recorded, not implemented (handoff backlog)

EXPLORE-button active-tab class reuse (needs a primary-action class) · `resolve_set19_cost` cost map belongs in `shared/` · stale-refresh indicators + last-arriver-wins races on `CompsLoaded`/`ConditionalCompsLoaded`/Explorer · dead always-active RANKED tab removal (product decision) · full dialog focus traps/restoration + focus-on-open for augment popup/logger · `hud_strip.gleam` LOG PICK still borrows `hg-tab--active` (HUD pass) · platform-aware Cmd/Ctrl glyphs (topbar already does it; omnibox/HUD don't) · heading promotion in collab/omnibox/picker · picker result-cap UX · modal scrim `rgba(10,12,16,0.72)` (`surface.css:231`) still a literal · skip link + dynamic `document.title` (`index.html`).
