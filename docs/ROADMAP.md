# Hexglass Active Roadmap

> **How to use (AX)**: do not read this whole file. Take the next task ID from the `STATE.md` queue, then read only its block:
> `grep -n "#### T-1NN" docs/ROADMAP.md` and read from that line to the next `####`.
> Finished phases 0–16 and earlier DONE tasks are in git history only.
> Statuses: READY · BLOCKED (reason) · DONE (date). Mark DONE here and add ≤3 lines to `STATE.md` Recent. Delete DONE task blocks once their phase PR merges (git keeps them).

## Phase 17 — Screenshot Audit Remediation & Competitive Wedge (`T-140`..`T-154`, Milestones `M8`..`M12`)

> Source: the 2026-12-03 sitewide audit (now in git history; status in `docs/REVIEW_PRELAUNCH_2026-12-04.md` §2, findings `B-01`..`B-14` + competitive research). Every task names the `B-xx`/`C-xx` items it closes. All other Phase 17 tasks are DONE. Open: T-144 (on hold).
>
> ```text
> M8 Land In-Flight Batch ──► M9 Mobile Remediation (P0)
>         │                        │
>         └──► M10 Interaction & Consistency (P1/P2, parallel)
>                  │
>                  └──► M11 Share & Deep Links ──► M12 Competitive Wedge
> ```

### Milestone M10 — Interaction, Honesty & Consistency (P1/P2, parallel after T-140)

#### T-144 · Bind or Un-Advertise Browser Hotkeys (B-05)
- **Track**: C + D | **Depends On**: T-140 (coordinate with UX-2 desktop bridge) | **Status**: BLOCKED (on hold by user request, 2026-12-04)
- **Owns Files**: `client/src/keyboard_ffi.mjs`, advertised-key copy in `client/src/hexglass_client.gleam` (:2726, :2823), `client/src/views/{hud_strip,augment_tiers}.gleam`
- **Interface Contract**: every key the UI advertises works in the surface that advertises it. In-browser: bind `/` → focus DSL input (explorer) and ⌘K stays; Alt+T/Alt+X/Alt+A either get browser bindings (HUD toggle etc. where wired) or the copy gains `title="Desktop app only"`. No dead advertised key remains.
- **Non-Goals**: no new shortcuts beyond advertised ones; no OS-global binds.
- **Verification Gate**: a client test asserting the advertised-key list matches the bound-key list; `make check`.

> **Phase 17 Backlog candidates (unspecced, do not schedule yet):** prior-set archive browsing (lolchess pattern), human curation credit layer on comps (OP.GG TFT Labs pattern), portals/rewards-odds calculators, "Wrapped" seasonal recap + set-end countdown, phone-companion packaging, pro/vod surfaces.

## Backlog — Statistics Engine (`T-134`..`T-138`; `T-130`..`T-133` are DONE)

> Driven by the 2026-12-02 storage/identity and advanced-stats research (`docs/research/STORAGE_IDENTITY.md`, `docs/research/ADVANCED_STATS.md`). Core principle from the research: **a public lookup is never a login** — private data (bookmarks, saved queries, study-group membership, augment ledgers, HUD prefs) is scoped to locally-verified connected accounts, while public profile lookups only ever read/write `public_riot` scope with no owner.

#### T-134 · Honesty Engine: Wilson Intervals, BH Chips & MDE-Aware Sample Labels
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: PARTIAL — Wilson intervals landed (Phase 16 `a8112ca` + trust page `08e2028`: `wilson_interval` in `shared/src/hexglass/stats.gleam`, threaded through domain/codec, augment-tiers SQL and the trust/augment-tier views); remaining: BH chips + MDE-aware sample labels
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
