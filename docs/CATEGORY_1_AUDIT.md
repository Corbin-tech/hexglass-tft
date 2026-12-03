# Category 1 Review & Brand/Design Audit (`T-067`..`T-069`)

**Date:** 2026-12-01  
**Scope:** Category 1 — Shell, Layout, Visual Contrast & State Stability (`T-067`, `T-068`, `T-069`)  
**Automated Gate Status:** PASS (`client` 38/38, `shared` 11/11 Erlang + 11/11 JS, `server` 22/22, `scripts/check_invariants.sh` 6/6)

---

## 1. Completed Milestones Summary

- **T-067 · Viewport Overscroll Fix, Compact Footer, Responsive Nav & Hero Lumen Scale**
  - Locked `html, body` to `background: var(--bg-canvas); overscroll-behavior: none; overflow: hidden;` in `client/priv/static/tokens.css`, with `html:has(.hg-shell--hud), body:has(.hg-shell--hud) { background: transparent; }` so macOS rubber-band dragging never reveals white canvas while Tauri HUD transparency stays intact.
  - Compacted `client/src/views/footer.gleam` from a 4-column ~170px vertical block into a sleek 2-line compliance bar (`~40px` tall) preserving all quick nav links (`footer-link-*`) and verbatim Riot legal boilerplate.
  - Added responsive topbar rules (`.hg-topbar-nav` horizontal scroll with hidden scrollbar, `@media (max-width: 1320px)` compact tab spacing, `@media (max-width: 1080px)` hiding `Alt+T` hint and footer freshness tag).
  - Scaled Hero Lumen (`.hg-hero-mascot .hg-lumen-companion`) on HOME from `26px` to `52px` to visually balance the `44px` `HEX|GLASS` wordmark.
- **T-068 · Full-Contrast Comps & Off-Meta Cards (Fix Greyscale Dimming)**
  - Removed whole-card `.hg-row--low-sample { opacity: 0.52; }` from `.hg-comp-card` in `client/src/views/comps.gleam` and `client/src/views/conditional_comps.gleam`.
  - Replaced whole-card dimming with a full-contrast `LOW` sample pill (`.hg-low-n-badge`) directly beside the `N` count when `n < 50`, keeping tier crests, unit portraits, and stat numerals crisp.
- **T-069 · Zero-Flash Scope/Reload Transitions & Route + Explorer Query Persistence**
  - Extended the allowlist in `client/src/storage_ffi.mjs` with `hexglass_route` and `hexglass_explorer_{scope,pivot,rank,min,patch,filters}` (strict 64-char cap; 256-char cap for DSL filters; control chars stripped; zero secrets).
  - Wired route and Explorer query hydration on `init` in `client/src/hexglass_client.gleam` (never trapping reload in `CompactOverlayHud`).
  - Added em-dash (`—`) hydration placeholders in `views/home.gleam` (KPI strip) and `views/comps.gleam` (`GAMES —`) to eliminate `0 / 4.50` flashes on page reload.

---

## 2. Brand & Design Principles Compliance Check

| Principle (`BRAND_EXPANSION.md` / `DESIGN_SYSTEM.md`) | Status | Verification Notes |
| :--- | :--- | :--- |
| **Zero raw hex colors in `client/src/`** | PASS | Enforced by `scripts/check_invariants.sh` (`[2/6]`). |
| **Zero CSS gradients / glow shadows** | PASS | Enforced by `scripts/check_invariants.sh` (`[3/6]`); all new classes (`hg-low-n-badge`, `hg-footer-bar`, responsive nav) use flat token fills and `1px` hairline borders. |
| **Max `4px` border-radius** | PASS | `.hg-low-n-badge` uses `var(--radius-xs)` (`2px`). |
| **Tabular numerals (`.num`) everywhere** | PASS | `LOW` badge, footer patch/brand, `GAMES —`, and HOME KPI `—` all carry `.num`. |
| **3-Theme token discipline (`obsidian`, `nocturne`, `graphite`)** | PASS | Every new rule uses CSS custom properties (`--bg-canvas`, `--bg-panel`, `--border-subtle`, `--ink-muted`, `--accent-brass`). |
| **Lumen mascot usage rules** | PASS | Hero Lumen scaled to `52px` flat 2-color vector, zero glow/animation, perched beside `HEX|GLASS`. |
| **Riot TOS & legal boilerplate** | PASS | Verbatim Riot disclaimer remains visible on every full-app view in `.hg-footer-legal`, hidden in Compact HUD (`footer_renders_in_app_but_not_hud_test`). |
| **Storage security hygiene** | PASS | Strict key allowlist in `storage_ffi.mjs`, bounded lengths, no tokens/API keys/PII stored. |

---

## 3. Similar Improvements & Nearby Polish Opportunities

> **Status update (2026-12-02):** All five opportunities below have been implemented and verified — `make check` PASS (invariants 6/6, shared 12+12, server 24, client 47), smoke 12/12. Details in `STATE.md` §2026-12-02 Category 1 Audit QA + Polish.

1. **Deduplicate `.hg-kpi-tile` CSS class**: `surface.css` defines `.hg-kpi-tile` twice (once for Explorer's `.hg-kpi-grid` and once for HOME's `.hg-kpi-strip`). Scoping HOME's rule to `.hg-kpi-strip .hg-kpi-tile` will prevent cascade collisions when tuning padding/spacing on either view. **✅ DONE** — HOME tile rule now scoped under `.hg-kpi-strip .hg-kpi-tile`.
2. **Comps toolbar wrapping on narrow screens (`< 1120px`)**: `.hg-comps-toolbar--4col` uses `grid-template-columns: 1fr auto auto 1fr` (Scope | Tier | Patch | Games). On narrow windows (`< 1120px`), switching it to `display: flex; flex-wrap: wrap;` via a media query will prevent horizontal overflow just like the topbar nav fix. **✅ DONE** — `@media (max-width: 1120px)` switches the 4-col toolbar to `flex-wrap` with `gap: 8px`.
3. **URL hash sync (`#/comps`, `#/explorer`)**: Route persistence currently uses `localStorage` (`hexglass_route`). Mirroring the slug into `window.location.hash` would also make browser Back/Forward buttons work naturally across tabs. **✅ DONE** — new `route_hash_ffi.mjs` (`current_route_hash` / `sync_route_hash` / `register_hash_change`), `parse_hash` + `RouteHashChanged` in `hexglass_client.gleam`; deep-linked hashes win over stored routes, Back/Forward drives `SelectViewMode`, HUD still never persists.
4. **Explorer low-sample treatment parity**: Explorer table rows still apply `.hg-row--low-sample { opacity: 0.52; }` to the whole `<tr>`. Consider adopting the same `LOW` badge on the `n` column (or softening opacity to `0.78`) if low-sample Explorer rows feel muted alongside the now-crisp Comps cards. **✅ DONE (badge parity)** — rows keep the `hg-row--low-sample` marker class (invariant #4) at full contrast; the `LOW` badge renders beside `n` (`.hg-sample-cell`), and `DESIGN_SYSTEM.md` §6 documents the new treatment.
5. **Footer Riot boilerplate tooltip on narrow screens**: `.hg-footer-legal` uses single-line `text-overflow: ellipsis` to stay ultra-compact; adding a `title` attribute with the full disclaimer text ensures the entire boilerplate is readable on hover even on very narrow windows. **✅ DONE** — `.hg-footer-legal` carries `title` with the full disclaimer.

---

## 4. QA Test Checklist (Verify Zero Bugs Before Category 2)

### Automated Checks (Already Passing)
- [x] `(cd client && gleam test)` — **38/38 passed** (includes `route_slug_roundtrip_test`, `home_hydration_avoids_zero_flash_test`, `conditional_comps_filter_and_explorer_handoff_test`, `footer_renders_in_app_but_not_hud_test`).
- [x] `(cd shared && gleam test --target erlang && gleam test --target javascript)` — **11/11 + 11/11 passed**.
- [x] `(cd server && gleam test)` — **22/22 passed**.
- [x] `bash scripts/check_invariants.sh` — **6/6 passed**.
- [x] **Re-verified 2026-12-02 after the section-3 polish items landed**: `make check` PASS (client 47/47 incl. 3 new tests — `route_hash_parse_test`, LOW-badge assertions, footer tooltip; shared 12+12; server 24/24; invariants 6/6; `cargo check`), `scripts/smoke_test.sh` **12/12** against the live server, and every T-067..T-069 claim confirmed in source, compiled output and dev-server-served bundles.

### Manual Visual & Interaction Verification (`http://localhost:1234`)
- [ ] **Overscroll check**: Drag/scroll upward past the topbar and downward past the footer on macOS — confirm zero white viewport space appears.
- [ ] **Footer footprint check**: Visit `COMPS`, `EXPLORER`, `COLLAB`, `LADDER`, and `PROFILE` — confirm the footer stays a compact ~40px bar and all footer nav links jump to their respective views.
- [ ] **Responsive nav check**: Resize the browser window down to `1280px`, `1080px`, and `900px` — confirm nav tabs never wrap onto two lines or clip the `PATCH` / theme / `HUD` controls, and the nav strip scrolls smoothly horizontally if needed.
- [ ] **Hero Lumen check**: On `HOME`, verify Lumen (`52px`) aligns cleanly next to `HEX|GLASS` across all 3 themes (`BRASS`, `VIOLET`, `GRAPHITE`).
- [ ] **Full-contrast Comps & Off-Meta check**: Open `COMPS` and `OFF-META` — verify cards render at full brightness (no washed-out greyscale look) and small-sample cards (`n < 50`) display the crisp `LOW` badge next to `N`.
- [ ] **Reload & query persistence check**:
  1. Navigate to `COMPS` → hard-reload (`Cmd+R`) → confirm it stays on `COMPS` and shows `GAMES —` (no `GAMES 0` flash) until data loads.
  2. Navigate to `EXPLORER`, switch to `PUBLIC RIOT` + `ITEMS` + add a filter (e.g., `+Ahri`) → hard-reload (`Cmd+R`) → confirm it reloads directly onto `EXPLORER` with `PUBLIC RIOT`, `ITEMS`, and `+Ahri` intact.
  3. Switch between `PUBLIC RIOT`, `LOCAL PERSONAL`, and `GROUP` on both `COMPS` and `EXPLORER` — confirm zero horizontal layout shift or `0 / 4.50` flicker.
- [ ] **Tauri HUD transparency check**: Toggle `HUD` (`Alt+T`) — confirm footer hides cleanly and `:has(.hg-shell--hud)` preserves transparent HUD backing.
