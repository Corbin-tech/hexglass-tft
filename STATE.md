# Hexglass State Ledger

Updated: 2026-12-03 · Active milestone: **Phase 17 — Screenshot Audit Remediation & Competitive Wedge** (`docs/ROADMAP.md`, audit in `docs/AUDIT_SITEWIDE_2026-12-03.md`)
History: `docs/history/STATE_ARCHIVE.md` (dated log) · `docs/history/ROADMAP_ARCHIVE.md` (phases 0–15). Do not read them unless you need history.

## Rules for this file
- Keep it short. Each finished task adds **≤ 6 lines** under "Recent", and the oldest Recent entry moves to the archive once there are more than 8.
- The queue below is the execution order. Read only the task's block in `docs/ROADMAP.md` (`grep -n "#### T-0NN" docs/ROADMAP.md`).

## Queue (execution order)
1. **T-140 — land the in-flight UX batch.** The UX-1..UX-7 remediation is ALREADY APPLIED in the working tree (uncommitted, 69 files) and not green: fix `client/test/zz_scratch_sweep_test.gleam`, `make fmt`, full `make check`, commit. Single-writer for `client/src/hexglass_client.gleam` + `client/priv/static/surface.css` — nothing else starts before it lands.
2. Phase 17 M9 mobile P0s: T-141 (explorer ≤980px collapse), T-142 (comps + off-meta card collapse ≤700px), T-143 (narrow-width polish).
3. Phase 17 M10 in parallel after T-140: T-144 (hotkeys), T-145 (error/retry parity), T-146 (terminology/regions), T-147 (nav completeness), T-148 (honesty polish).
4. Phase 17 M11 share/deep links: T-149 (explorer URL sync) → T-150 (comps deep links) / T-151 (collab codes); then M12: T-152 (match recap), T-153 (trust page), T-154 (DU/Hyper Roll real data).
5. Backlog T-130..T-138 (identity flows, SQLite hardening, statistics engine). Not started.

## Blocked (needs the user)
- None. (T-102 dependency approved; T-106 and T-116 decided "do what's best".)

## Environment facts
- Desktop: `HEXGLASS_LOCKFILE` overrides the League lockfile path (default Windows/macOS install).
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus 8 live-synced public rows.
- Audit harness (2026-12-03): Playwright capture at `/tmp/hexglass-audit/` (1440px + 390px + errors). Regenerate after mobile fixes.

## Recent
- **Explorer Holders**: With one board-wide item filter (e.g. `item:shojin`), the Holders pivot (HUD key 5) counts each champion that held the item once per board. Pick % uses the item-filtered cohort. Drill-down adds the unit and binds the item to it, then switches to Items.
- **HUD Explorer**: Alt/Option+E focuses carry search; 1–5 switch results outside text fields. Selecting a carry opens Items, replaces positive unit filters, and drops item/Clean sample filters tied to the replaced carries. The query persists after closing; empty-input Backspace undoes HUD Build refinements before removing the carry.
- **Explorer item families**: Artifact/Ornn, Radiant, Emblem, and Support filters use shared catalog rules. Use `family:radiant` / `!family:radiant` board-wide or `+ezreal[-family:radiant]#3` per copy. The Explorer and HUD Clean sample chip persists as `clean:sample` (optionally `@holder`) without overwriting other filters. The holder preset and `#N` / `#N-M` bounds count only equippable items on the same copy.
- **Unit instances**: Riot ingest, group sync, and seeds assign each unit its board index for Explorer and match history. Existing rows default to `unit_idx = 0`; old duplicate-champion item ownership cannot be recovered.
- **Explorer reconciliation**: merged the sitewide remediation with holder-bound Items, Builds, Pick %, and itemized unit filters. Explorer uses server-authoritative sort order and the desktop IPC bridge; the filter preference still saves complete tokens up to 2048 characters.
- **Site-wide un-slop + cluster audits** (DONE 2026-12-03): 4 read-only cluster audits (comps, social, learning, tools) + UX-7 HOME polish + 4 sequential un-slop rounds; findings, change records, and recorded backlog in `docs/COMPONENT_AUDITS_2026-12-02.md` (site-wide pass section). Highlights: aria-pressed/dialog semantics/input labels sitewide, fake zeros and hardcoded counts eliminated (profile strip, BiS "(3)", picker trait "2", collab picker capped at 6), `--ink-muted` ≥ 4.5:1 in all themes, new `--danger-border` token, conditional-comps error strip + PROVISIONAL guide badge, study-group low-sample parity (invariant #4). Scratch DOM harnesses deleted before each final gate.
- **Explorer screen-flash fix** (DONE 2026-12-03): switching RANK/MIN/pivot filters no longer flashes the workspace. With an empty prior cohort (DIAMOND+/MASTER+, n≥20), the re-query used to swap the whole screen to the boot "QUERYING SET 19 LEDGER" mascot for the fetch duration and back (frame-verified in headless Chromium).
  Fix: new `Model.explorer_has_response` (set on first `ExplorerLoaded`/`ExplorerLoadedWithSeq` Ok) flows into `explorer.ViewConfig.has_prior_response`; `view_explorer_table` extracts `view_empty_cohort` and keeps the prior table/empty state while re-querying (boot still shows the mascot); zero-cohort KPI keeps "0" instead of flickering "—". 2 new sim tests in `explorer_sim_test.gleam`.
  Also unblocked the suite: bare `None` → `option.None` in `augment_tiers.gleam`, missing `gleam/string`/`lustre/element` imports in `augment_logger_sim_test.gleam`. NOTE: touched T-140's single-writer file `hexglass_client.gleam` (4-line flag wiring only).
  Gate NOW PASS: `make check` = invariants 6/6, shared 32+32, server 124, client 112, cargo check. Dev client restarted on :1234.
- **Phase 17 planned (2026-12-03)**: screenshot pass 5 (`docs/AUDIT_SITEWIDE_2026-12-03.md`, findings B-01..B-14 + competitor research) → new milestones M8..M12, tasks T-140..T-154 in `docs/ROADMAP.md`. Verified-still-broken: 3 mobile P0s (explorer sidebar, comps/off-meta card grids), dead advertised hotkeys, no URL share/deep links, artifact-image ORB failure. Much of pass-5's first findings was already fixed by the in-flight UX batch (listed in §4 of the audit). One-line client compile fix applied (`primitives.gleam:264` html.span arity) to unblock the build.
- **Component audits + HOME un-slop** (DONE 2026-12-03): 5 read-only audits (HOME, search, explorer, HUD, overlay) + un-slop pass; findings + AX handoff prompt (UX-1..UX-7) in `docs/COMPONENT_AUDITS_2026-12-02.md`. Only code change: duplicated `hg-hero-cta` class in `client/src/views/home.gleam` fixed; invariants 6/6, client 83/83. Key: Explorer 2 P0s (client re-sort defeats shrunk ORDER BY; lowercased DSL/share-codes never match mixed-case IDs); desktop `overlay:*` bridge unwired (P1, corroborated twice); `4180` hardcoded ×4. Compliance clean everywhere.
- **T-122** (DONE 2026-12-03): comps traits (live counts and names, unique traits hidden), key-unit star targets (K/DA reroll 3★ all cheap K/DA units), GAME PLAN guide card. Live breakpoints corrected (K/DA 7 tiers, Collab 3/5). A live multi-region ingest ran for the comps page.
- **Dev servers**: the API (:4180, with the key) and the Lustre client (:1234) are running from the agent session. `make dev` no longer owns them.
- **Gate at last update**: `make check` **PASS** — invariants 6/6, shared 32+32, server 124, client 118, cargo check (verified over the combined tree after the site-wide un-slop rounds; the earlier `zz_scratch_sweep_test.gleam` gate failure was a transient scratch harness, since deleted).
