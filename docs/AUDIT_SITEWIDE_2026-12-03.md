# Hexglass Sitewide UI/UX Audit — 2026-12-03 (Screenshot Pass 5)

**Scope**: all 10 non-home routes live at `http://localhost:1234` against the API on `:4180` (HOME excluded by request). Includes a competitor-gap research pass (tactics.tools, MetaTFT, lolchess, OP.GG, Mobalytics, Blitz, tracker.gg, tftsense, tftactics, TFT Academy; live web, Dec 2026).
**Method**: headless Chromium (Playwright) at 1440×900 and 390×844, console/request-error capture per route (`summary.json`), plus four parallel review agents (2 visual, 1 static code, 1 competitor research). **Every finding below was re-verified against the current working tree** after the first pass: the tree carries a large in-flight client batch (UX-1..UX-7) that the stale dev-server build did not show, so several first-pass findings were already fixed in source. Those are listed in §4, not as findings.
**Milestones**: the findings map to Phase 17 (`M8`..`M12`, tasks `T-140`..`T-154`) in `docs/ROADMAP.md`.

## 1. Gate status

| Check | Result |
| :--- | :--- |
| `scripts/check_invariants.sh` | FAIL — unformatted Gleam in `client/` (`client/test/zz_scratch_sweep_test.gleam`) |
| client tests | 104 passed, 2 failures — `zz_scratch_sweep_test.gleam` does not compile (`lustre_element_to_string` unknown, `:80`) |
| shared tests (erlang) | 32 passed |
| server tests | 123 passed |
| Live UI, 10 routes, 1440px | 0 console errors; on-brand (no hex/gradients/inline styles/radius > 4px); LOW badges render where present |
| Live UI, 10 routes, 390px | 3 routes break (explorer, comps, off-meta); footer legal line clipped on all |
| Broken assets | 1: `TFT_Item_Artifact_MogulsMail.png` from Data Dragon blocked by ORB on OFF-META (both capture runs) |

The client tree was **unbuildable** at audit start (`primitives.gleam:264`, `html.span` called with 1 argument — the T-125 "Open" note predicted this). A one-line arity fix was applied to unblock the build; the remaining 2 test failures belong to the in-flight batch. **Landing that batch is milestone M8/T-140 — before anything else in this phase.**

## 2. Findings (ranked, all re-verified on the rebuilt client)

Severity: **P0** = broken/unusable in a primary flow. **P1** = trust/usability gap. **P2** = consistency/polish.

### P0 — Mobile breakage and the unbuilt batch

| ID | Where | Problem | Case (verified) | Fix | Milestone |
| :-- | :-- | :-- | :-- | :-- | :-- |
| B-01 | working tree | The in-flight UX batch (63 files, +5520 lines: `sort_rows` removal, omnibox player jump, off-meta error strip + low-sample class, study badges, ladder loading flag, profile 0-game em-dashes, aria-current, role tags) is **uncommitted and not green**: `make check` fails (invariant formatting + 2 client test failures in `zz_scratch_sweep_test.gleam`). Nothing it fixed is durable. | `git status`: 69 modified/untracked files; `gleam test` in `client/` = 104 pass / 2 fail. | Finish `zz_scratch_sweep_test.gleam`, `make fmt`, full `make check`, commit the batch. | M8 · T-140 |
| B-02 | `.hg-workspace`, `surface.css:304-308` | Explorer layout is a fixed `220px 1fr` grid; no media query below 980px touches it. | At 390px the sidebar eats ~55% of the width; control rows clip and the results table — the page's core content — is unreachable off-screen (`explorer-mobile.jpg`). | Collapse to one column ≤980px; sidebar becomes a top drawer/toggle; chip rows wrap. | M9 · T-141 |
| B-03 | `.hg-comp-row`, `surface.css:1063-1066` | Comp card rows are a fixed `200px 1fr auto auto` grid with no ≤700px rule. | At 390px stat headers truncate ("SHR…", "AV…") and GUIDE/BIS/EXPLORE clip off-screen — misleading data on mobile (`comps-mobile.jpg`). | Stacked 2-row card ≤700px (identity+units top; stats+actions below, wrapping). | M9 · T-142 |
| B-04 | `.hg-cond-row`, `surface.css:1499-1503, 3542-3544`; toolbar | Off-meta rows are a fixed `1fr auto auto` grid; the kind/scope toolbar does not wrap at small widths. | At 390px scope chips overflow right, the kind badge overlaps the AVG value, tips bullets and EXPLORE clip (`off-meta-mobile.jpg`). | Card collapse like B-03 + `flex-wrap` on toolbar groups. | M9 · T-142 |

### P1 — Interaction and trust

| ID | Where | Problem | Case (verified) | Fix | Milestone |
| :-- | :-- | :-- | :-- | :-- | :-- |
| B-05 | `keyboard_ffi.mjs:30-41` vs UI copy | The browser build binds only ⌘K, Alt+E, Esc. The UI still advertises `Alt+T` (topbar + HUD, `hexglass_client.gleam:2726, 2823`), `Alt+X` (`hud_strip.gleam:122-124`), `Alt+A` (`hud_strip.gleam:275`, `augment_tiers.gleam:135`), and DESIGN_SYSTEM promises `/` focuses the DSL. | Every advertised hotkey except ⌘K/Alt+E is dead in a browser tab. | Bind them in `keyboard_ffi.mjs` where they make sense in-browser, or un-advertise (desktop-only keys get a `title="Desktop app only"` note). | M10 · T-144 |
| B-06 | Explorer share: `route_hash_ffi.mjs` (slug-only), `explorer.gleam:1642+` | The route hash carries only the route slug; an Explorer view (query/scope/pivot/sort/patch) cannot be bookmarked or restored from a URL. The share panel has a code input + LOAD button but no COPY affordance. | A copied URL opens a default Explorer, not the shared view. | Sync a full-state share code into `location.hash` (e.g. `#/explorer?code=…`) on query change; add COPY; make share codes lossless (they still drop patch/sort per UX-1). | M11 · T-149 |
| B-07 | No share/deep-link on comps, off-meta, augments, collab, profile | Competitors' most-shared artifact (MetaTFT `team-builder/<code>`, tactics.tools links) has no equivalent here; comp detail cannot be linked at all. | `parse_route` ignores everything after the slug; no share/copy button on comps/off-meta/augments/profile/collab. | Query-string deep links (`#/comps?comp=<id>`) + per-card COPY; collab board share code. | M11 · T-150, T-151 |

### P2 — Consistency and polish

| ID | Where | Problem | Fix | Milestone |
| :-- | :-- | :-- | :-- | :-- |
| B-08 | `comps.gleam:309-315` (pill, no retry), `augment_tiers.gleam:120-124` (note, no retry) | Error UX still inconsistent: explorer/off-meta/home/ladder/news/profile use `error_strip` with retry; comps shows a status pill, augments a bare note. | Route both through `primitives.error_strip` with RETRY. | M10 · T-145 |
| B-09 | Artifact items: `set19_catalog.gleam:180` (`TFT_Item_Artifact_MogulsMail`), used by `conditional_comps_sql.gleam:298` + seed | Artifact-item portraits request a Data Dragon path that the CDN blocks (ORB) — broken image on OFF-META in both capture runs. | Correct CDN path for artifact items or render a styled glyph fallback for `ArtifactItem`. | M10 · T-148 |
| B-10 | `study_group_hub.gleam` seeded members (grep `DEMO` = 0 hits) | Seeded study members show fabricated stats without a DEMO badge, unlike the ladder's honest DEMO badge. | Add the ladder-style DEMO badge for seeded/placeholder rosters. | M10 · T-148 |
| B-11 | `player_profile.gleam:123` vs `:252`; `leaderboard.gleam:224-227` vs `player_profile.gleam:99-105`; footer "Field Manual" vs topbar "MANUAL" | Terminology drift: loading copy says "5-axis review" while the card says "6-AXIS"; ladder regions render NA/EUW/KR/OC1 while profile offers NA1/EUW1/KR and explorer NA1/EUW1/KR/OC1; three names for the manual. | One term per concept, one region enum (NA1/EUW1/KR/OC1) rendered uniformly; axis count from a single constant. | M10 · T-146 |
| B-12 | Topbar vs routes; `footer.gleam:29-38` | AUGMENTS, OFF-META, COLLAB, STUDY, FUNDAMENTALS are absent from the topbar (augments only via the comps-hub subnav; fundamentals only via footer/home); the footer lacks HOME and AUGMENTS. | Add secondary routes to the topbar (or a MORE menu) and the two missing footer links. (aria-current is present since the in-flight batch.) | M10 · T-147 |
| B-13 | `news_feed.gleam` (empty state exists, loading absent); `augment_tiers.gleam:110-117` (bare "LOADING TIER LIST…" text) | Loading states below the house standard: no news skeleton, augments loads as plain text while every other route uses a Lumen/mascot state. | Lumen loading states for both. | M10 · T-148 |
| B-14 | Comps cards end ~55% down the viewport with nothing below; collab picker grid capped `max-height: 220px` (`surface.css:3635`) leaves ~50% dead space; augments `Δ VS DECLINED` header truncates at 390px | Dead space and truncated labels on otherwise strong pages. | Let lists grow (or add a trends/module filler), raise/remove the picker cap, shorten the delta label ("Δ DECL"). | M9 · T-143 |

## 3. Competitive gaps (verified Dec 2026, live web)

### 3.1 Competitors have it, Hexglass does not

1. **Shareable board/comp links** — MetaTFT `team-builder/<code>`, tactics.tools team builder, tftactics, Mobalytics builder. Highest-value gap (→ B-07, M11).
2. **Deep per-match history + post-game recap** — MetaTFT LP viz + playstyle tags, tftsense "Leaks finder". Hexglass has the LCU watcher + reconcile but no recap surface (→ T-152).
3. **Double Up / Hyper Roll surfaces** — tracker.gg per-queue stats, OP.GG DU leaderboard, tactics.tools duo boards (→ T-154; must be real-data only, per the T-121 lesson).
4. **Confidence intervals / "worst case" stats** — MetaTFT Advanced Explorer error bars for n<300 (already specced as backlog T-134; pair with our shrinkage).
5. **Prior-set archive** (lolchess per-set URLs), **curation credit** (OP.GG TFT Labs, MetaTFT SpencerTFT), **portals/odds calculators** (lolchess), **pro/tournament/vod** (MetaTFT), **"Wrapped" recap + set countdown** (tactics.tools/tftsense), **mobile apps** (lolchess/OP.GG), **comparison/compliance pages** (tftsense `/comparison`, `/faq`) (→ T-153).
6. **Explicit compliance/policy surface** — nobody in the ecosystem publishes the zero-memory posture as well as tftsense; Hexglass's Tauri/no-memory design is an unpublished trust asset (→ T-153).

### 3.2 Competitor weaknesses Hexglass can exploit (evidence)

- **Paywalled best features**: tactics.tools Advanced Explorer is patron-only; MetaTFT gates Advanced Filters; Mobalytics PLUS gates recommendations → free, ungated local Explorer.
- **Distrusted stats**: "comp placements are really fake", sites disagree with each other (r/CompetitiveTFT 1k9v9b5, r/TeamfightTactics 1k7eya0) → shrinkage + n-honesty + published methodology.
- **Ads + ad-block nag bars** (MetaTFT, OP.GG, tracker.gg) → ad-free by default.
- **Overwolf resentment** (crash threads r/TeamfightTactics 1elgfi7, 18px8yh) → standalone Tauri overlay.
- **Augment-stats vacuum** since Riot's policy change, plus MetaTFT stats-leak drama → our staged-pick personal/group augment placement telemetry is a compliant niche nobody owns.
- **Set-launch unreliability** (lolchess 404s, Blitz showing Set 18 on Set 19 launch day) → patch-pinned CDN + fast sync.
- **No one-stop tool**: users juggle tactics.tools + MetaTFT + Academy + lolchess (r/CompetitiveTFT 1k9v9b5) → coherent post-game loop (overlay logger → reconcile → explorer/study).
- **Anti-patterns to avoid**: neon slop; live BUY/SKIP shop prescriptions (fairness backlash, 442-vote thread; also Riot policy risk — stay post-game); curated-only tier lists without data; Windows-only lock-in.

## 4. Already fixed by the in-flight batch (do NOT re-audit as gaps)

Verified fixed in the current working tree (uncommitted — see B-01): profile 0-game `0.00` fake precision and `50/100` prior grade (now `—` and `—/100` with empty bars); explorer client-side re-sort by raw `avg_place` (removed); lowercase-DSL share-code matching (catalog-canonicalized); omnibox player rows jumping to ladder (now `on_jump_player`); off-meta missing `hg-row--low-sample` + unrendered `cfg.error` (class + error strip now present, with tests); study pooled-augment LOW badges; ladder loading flag; news empty state; `aria-current` on active tabs; augments mobile CTA clipping; fundamentals mobile text overflow; explorer error strip with retry.

## 5. Screenshot evidence

Capture harness: `/tmp/hexglass-audit/capture.js` (Playwright; 1440×900 + 390×844 + full-page; writes `<route>-{viewport,mobile,full}.png` and `summary.json`). Shots: `/tmp/hexglass-audit/shots/` (regenerate after any fix and re-diff). Key P0 evidence: `explorer-mobile.jpg`, `comps-mobile.jpg`, `off-meta-mobile.jpg`.
