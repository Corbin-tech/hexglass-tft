# Advanced Statistics for TFT Analytics — Research Report for Hexglass (SQLite + Gleam)
*Research date: 2026-12-02. All formulas below were numerically verified in a sandbox (worked examples are real computations). Implementation costs rated for our stack: SQL window functions + Gleam server code, offline batch jobs over local SQLite.*

## Executive summary — the top 8 upgrades, prioritized by value ÷ cost

| # | Upgrade | Cost | Why it wins |
|---|---------|------|-------------|
| 1 | **Wilson score intervals on every rate + rank by Wilson lower bound** (§5) | Trivial (one SQL expression, Evan Miller's published SQL) | Every honesty problem in the app gets fixed at once; zero modeling risk |
| 2 | **Same-lobby Plackett-Luce / Bradley-Terry strength ratings** for comps (§1.4) | Moderate (~50 lines of Gleam + one indexed SQL view; MM converges in ~50–80 iterations) | We have all 8 placements per match — full ranking data. Same-lobby comparison removes lobby-strength and popularity confounding that every public site admits distorts avg placement |
| 3 | **EB 2.0: estimate the shrinkage prior from data + patch carry-over priors** (§1.2–1.3) | Low (two SQL passes + Gleam arithmetic) | Our fixed prior weight of 10 games is likely badly mis-calibrated; verified example says the data-driven weight is ~36 games. Patch carry-over (power prior) kills day-1 patch noise |
| 4 | **Item stats: within-carry conditional deltas + pair lift/Fisher + Shapley trio decomposition** (§2) | Moderate | Replaces combinatorially-explosive exact-trio ranking with deployed-and-proven methodology (TFTable's "Necessity" is exactly this); kills comp/carry confounding |
| 5 | **Composite Tier Score (z-scores of Wilson-LB'd metrics) + Top-4 Share** (§1.6) | Low | Multi-objective tiering with fixed, explainable cutoffs; Top-4 Share is the popularity-adjusted strength metric TFT sites are converging on |
| 6 | **Honesty layer: BH significance chips + MDE-aware sample labels** (§5) | Low | "Is this comp actually different from 4.5?" answered with FDR control; UI tells users when n is too small to tell anything |
| 7 | **Contest & pool toolkit: contested flag, hypergeometric hit rates, contest-sensitivity per comp** (§6.3) | Low-moderate | Pure closed-form math (verified numbers below); powers pivoting advice and feeds the difficulty index |
| 8 | **Comp Difficulty Index (skill gap, item dependency, variance, contest sensitivity, reroll depth)** (§4) | Moderate | Differentiator no major site has; all five signals are computable from our data; badges = easy/medium/hard with variance bars |

*Bonus/next wave (§3, §6):* board-strength ratings via ranking-objective regression (tft-elo approach), max-cap percentile/survival framing, augment offer-conditional analysis (we have staged augment offers — data Riot removed from the public API, so almost nobody has this), luck-vs-skill decomposition, runs-test streak analysis.

---

## 1. Best comps / tier lists

### 1.1 Method options ranked (value ÷ cost for SQLite+Gleam)

| Method | Value | Cost | Verdict |
|--------|-------|------|---------|
| Empirical Bayes shrinkage (current, upgraded prior) | High | Trivial | **Keep + retune** (§1.2) |
| Same-lobby Bradley-Terry / Plackett-Luce (MM algorithm) | Very high | Moderate | **Implement** (§1.4) — our unique data advantage |
| Beta-binomial EB for top4%/win% | High | Low | **Implement** (§1.2) |
| Patch carry-over priors (power prior / dynamic BT decay) | High | Low | **Implement** (§1.3) |
| Top-4 Share (popularity-adjusted) | Medium-high | Trivial | **Implement** (§1.5) |
| Composite z-score tier score | Medium-high | Low | **Implement** (§1.6) |
| James-Stein estimator | Medium | Low | Optional; EB dominates it for our use case |
| Hierarchical Bayesian (per rank-tier/patch partial pooling, MCMC) | Medium | High (no MCMC in stack) | Approximate with 2-level EB (fit prior per rank bucket) |
| Ordinal logistic (proportional odds) | Medium | High (IRLS; Brant checks) | Skip — PL on full order is strictly better and cheaper |
| PCA composite | Low-medium | Very high in SQL (eigendecomposition) | Skip |
| TOPSIS multi-criteria | Medium | Medium | Good alternative to z-composite if you want "distance to ideal" semantics |

### 1.2 Empirical Bayes — upgrade the prior, don't just keep the formula

Our current `shrunk = (sum_place + 4.5·10)/(n + 10)` is a normal–normal shrinkage with fixed prior weight **k₀ = 10 games** toward μ = 4.5. The right k₀ is estimable from the data (Robinson's empirical-Bayes method, Gelman's partial pooling):

```
σ̂²     = pooled within-comp variance of placement (per game; typically 4.0–4.4)
τ̂²     = max(0, Var_between(comp avg places) − σ̂² · mean(1/n_i))    # de-noised between-comp variance
k̂₀     = σ̂² / τ̂²                # prior weight in games
w_i     = n_i / (n_i + k̂₀)       # shrinkage weight
shrunk_i = w_i · avg_place_i + (1 − w_i) · μ̂
```

**Verified worked example** (6 comps, σ = 2.1): τ̂² = 0.122 → **k̂₀ = 36.3 games**, not 10.

| n | raw avg place | EB shrunk (k₀=36) | current fixed-k₀=10 |
|---|-----|------|------|
| 8 | 4.50 | **3.96** | 4.50 (barely moves) |
| 40 | 4.30 | 4.08 | 4.34 |
| 60 | 4.20 | 4.07 | 4.24 |

The fixed-10 prior is *simultaneously* too strong for well-sampled comps (it drags a 60-game comp 0.24 toward 4.5) and too weak to regularize tiny ones. Estimate k₀ per patch; also estimate μ̂ as the play-rate-weighted mean rather than hard-coding 4.5 (contested metas shift the lobby prior).

**Binary rates (top4%, win%) → beta-binomial EB**, noise-corrected method of moments:

```
p̄      = mean of raw rates
τ̂²     = max(ε, Var(rates) − p̄(1−p̄)·mean(1/n_i))
k₀     = p̄(1−p̄)/τ̂² − 1          # pseudo-count
α₀     = p̄·k₀ ;  β₀ = (1−p̄)·k₀
post_i = (wins_i + α₀) / (n_i + k₀)          # shrunk top4 rate
95% band ≈ post ± 1.96·sqrt(post(1−post)/(n_i+k₀+1))
```

**Verified:** 8 comps with rates {.65, .60, .73, .45, .52, .38, .55, .61} → sampling noise 0.0030, τ̂² 0.0098 → Beta(13.5, 10.6), k₀ = 24 games. The n=30 comp with raw 73% top4 shrinks to 65.7% (95% band 53–78%). James-Stein (Efron–Morris) gives a common shrink factor 1−(k−2)σ̂²/S (verified: 0.80 on 8 comps) — dominated by EB here because EB gives per-comp weights and handles unequal n.

### 1.3 Patch volatility: shrink toward the previous patch

Two cheap, well-grounded options:

- **Power prior / dynamic borrowing (Ibrahim & Chen):** use the previous patch's posterior as this patch's prior, discounted by δ ∈ [0.3, 0.7]: `prior_weight = δ · k₀_prev`; equivalently `shrunk_new = (sum_new + δ·post_prev·(n_prev_eff) + …)`. This is standard "borrowing historical data" machinery (normalized power priors *always* discount history — see arXiv:2206.04379), and it maps exactly onto "patch-volatile ranking with shrinkage toward previous patch."
- **Decay-weighted PL/BT (dynamic Bradley–Terry):** weight each match by `exp(−λ · age_in_days)` in the MM update (λ ≈ 1/(3–5 days)). Same-lobby ratings then move fast on hotfixes without ever seeing a cold start.

Day-1-of-patch tier lists are where sites embarrass themselves; a δ=0.5 carry-over turns "n=3, shrunk to 4.5" into "n=3 + last patch's well-estimated posterior."

### 1.4 Same-lobby ratings: Bradley-Terry / Plackett-Luce — the big one

Placement 1–8 per lobby is a **complete ranking**, so every match contributes 7 (BT) to 28 (pairwise) comparisons. Same-lobby comparison is the only design that removes lobby-strength confounding (a comp's naive average depends on *which lobbies it appeared in*), which is exactly the critique TFTable makes of average placement ("Strong comps are usually played by more players in the same lobby … Popularity biases average placement").

**Plackett-Luce model:** P(ordering) = Πₖ π_{(k)} / Σ_{j≥k} π_{(j)}. Fit by Hunter's (2004) MM algorithm, which for full rankings has a beautifully SQL-friendly form via **suffix sums**:

```
# repeat ~50–100 iterations until Σπ stops changing:
for each match ℓ, participant i at placement r_i:
  S_{ℓ,k} = Σ_{j: r_j ≥ k} π_j        # suffix sum from placement k  (SQL: SUM() OVER (PARTITION BY match ORDER BY placement DESC))
  denom_i = Σ_{ℓ ∋ i} Σ_{k=1..r_i} 1/S_{ℓ,k}
  N_i     = number of matches containing i
  π_i ← N_i / denom_i ;  normalize Σπ = 1
```

**Verified:** this update matches brute-force maximum likelihood on a 3-entity toy to 4 decimals (loglik −6.5842 vs grid −6.5846), and recovers the true latent order from 300 simulated lobbies in 82 iterations. Pairwise BT uses the classic Zermelo–Hunter update: `π_i ← w_i / Σ_j n_ij/(π_i+π_j)`. Maystre & Grossglauser (NeurIPS 2015) give the O(D+S)-per-iteration complexity analysis; there is even a public precedent fitting PL straight from SQL ("select game_id, name, finish, field_size from games" — erdman/plackett-luce).

**Display conversion** (verified): `Elo_i = 1500 + (400/ln 10)·(ln π_i − mean(ln π))` — a 400-point gap reads as 10:1 odds of finishing above.

**Worked example (verified) — why naive avg place misleads.** Tracked comps: M1, M2 (elite comps), A (played into strong lobbies, always 2nd–3rd), B (farms weak lobbies, occasionally dies to filler), C (filler). Lobbies: [M1,M2,A,C], [M2,A,M1,C], [M1,A,M2,C], [B,C]×3, [C,B]:

| Comp | naive avg place | pairwise wins | BT π | BT Elo |
|------|-----------------|---------------|------|--------|
| M1 | 1.67 | 7 | 0.495 | 2146 |
| M2 | 2.00 | 6 | 0.310 | 2065 |
| A | 2.33 | 5 | 0.194 | 1983 |
| **B** | **1.25 (best!)** | 3 | **0.0002** | **749** |
| C | 2.71 | 1 | 0.0001 | 558 |

Naive average placement crowns B; BT correctly buries it — B's only head-to-head losses include filler comp C, while A took games off M1/M2. This is the "farmer of weak lobbies" artifact that avg-place tier lists cannot see.

**Approximate uncertainty:** SD(ln π_i) ≈ 1/√w_i (w_i = pairwise wins) → 95% rating bar ≈ ±1.96/√wins in log-strength (verified: M1 ±0.74, C ±1.96 in log-odds units). For principled posteriors see Caron & Doucet's Bayesian BT.

### 1.5 Top-4 Share (deployed at TFTable, worth copying)

```
top4_share = (top4s won by comp / all top4 slots) / (slots played by comp / all slots)
```

1.0 = comp takes exactly its share of top4s. **Verified simulation:** a comp with a true +0.4σ edge at 15% pick share (68% of its games contested) shows naive avg place 3.96 vs 3.90 uncontested, while an identical-edge niche comp (3% share) shows 3.86 — popularity alone inflates avg place even with identical per-game strength. Top-4 Share was far more stable (1.20 vs ~1.0 baseline). Report both avg place and share; when they disagree, the comp is contested.

### 1.6 Multi-objective tiering: composite z-score with Wilson lower bounds

Rather than opaque proprietary scores (METAsrc) or pure avg placement (MetaTFT — community-verified: "their rating is determined purely by the comp's avg placement"), use a transparent weighted z-composite over **Wilson-lower-bounded** rates:

```
TierScore = 0.60·z(−shrunk_place) + 0.25·z(top4 Wilson LB) + 0.15·z(win Wilson LB)
S > 1.0,  A > 0.33,  B > −0.5,  else C
```

**Verified example:**

| Comp | shrunk place | top4 (LB) | win | z(place) | z(t4 LB) | z(win LB) | Score | Tier |
|------|------|------|------|------|------|------|-------|------|
| Alpha | 3.62 | 47.5% (44.1%) | 17.5% | 0.62 | 1.72 | 1.87 | **1.08** | **S** |
| Delta | 3.20 | 48.9% (35.0%) | 17.8% | 1.56 | −0.11 | −0.26 | **0.87** | **A** |
| Charlie | 4.31 | 34.0% (28.4%) | 10.4% | −0.91 | −1.42 | −1.04 | −1.06 | C |
| Echo | 4.42 | 37.8% (34.7%) | 10.2% | −1.16 | −0.16 | −0.59 | −0.82 | C |

Note Delta: tiny n=45 with a great raw average gets tempered from S to A *automatically* by the Wilson LBs — that's the honesty you want, with zero extra machinery. (If you prefer "closeness to ideal solution" semantics, TOPSIS is the citable alternative; weights still hand-picked.)

### 1.7 Ordinal treatment of placement

Placement is ordinal 1–8; but don't reach for proportional-odds logistic (IRLS + Brant diagnostics = expensive in our stack, and PL on the full order uses the ordinality *natively*). Do report distributional summaries that respect ordinality and cost nothing in SQL: median placement, P(place ≤ 2), P(place ≥ 5) with Wilson intervals. "Expected placement" remains fine as a secondary headline (it's what LP approximates), but rank by the PL rating + Wilson-LB'd top4.

**Data needed for §1:** matches, placements 1–8 per participant, comp labels (one primary comp per game — de-duplicate overlapping filters, a known TFTable pain point), patch id, rank tier.

**Sources (§1):**
- Hunter, *MM algorithms for generalized Bradley-Terry models*, Ann. Statist. 32(1):384–406 (2004)
- Maystre & Grossglauser, *Fast and Accurate Inference of Plackett–Luce Models*, NeurIPS 2015 — https://proceedings.neurips.cc/paper/2015/file/2a38a4a9316c49e5a833517c45d31070-Paper.pdf
- Turner et al., *PlackettLuce* (JSS) — https://www.jstatsoft.org/article/view/v093i05
- Caron & Doucet, *Efficient Bayesian Inference for Generalized Bradley-Terry Models* — https://www.stats.ox.ac.uk/~doucet/caron_doucet_bayesianbradleyterry.pdf
- SQL-fitted PL precedent: https://github.com/erdman/plackett-luce
- Robinson, *Empirical Bayes estimation (baseball)* — http://varianceexplained.org/r/empirical_bayes_baseball/
- Stan hierarchical partial pooling case study — https://mc-stan.org/users/documentation/case-studies/pooling-binomial.html
- Efron & Morris, *Stein's Paradox in Statistics* (1977); RAND R-1394 — https://www.rand.org/pubs/reports/R1394.html
- Ibrahim & Chen power priors; *Normalized power priors always discount historical data* — https://arxiv.org/abs/2206.04379; dynamic borrowing — https://arxiv.org/abs/2609.13976
- TFTable methodology: https://tftable.cc/blog/s16-set-review ; Top-4 Share thread — https://x.com/TfTable/status/2004149699213951079
- MetaTFT avg-placement-only tiering (community report): https://www.reddit.com/r/CompetitiveTFT/comments/1okob58/
- METAsrc tier algorithm: https://www.metasrc.com/tft/tier-list/comps
- Tier-list reading honesty: https://tftcoach.com/learn/how-to-read-tier-lists
- Shrinkage explainers: https://kiwidamien.github.io/shrinkage-and-empirical-bayes-to-improve-inference.html ; https://emilkirkegaard.dk/en/2026/03/penalization-for-small-n-problems-case-study-of-steam-games/

---

## 2. BiS items, duos & trios

### 2.1 Method options ranked

| Method | Value | Cost | Verdict |
|--------|-------|------|---------|
| Within-carry conditional delta ("Necessity"-style) | Very high | Low (two GROUP BYs + join) | **Primary metric** (§2.2) |
| Pairwise co-occurrence lift + Fisher exact + BH | High | Low-moderate | **Implement** (§2.3) |
| Shapley value decomposition of trios | High | Moderate | **Implement for popular carries** (§2.4) |
| Beta-binomial EB on item rates | Medium-high | Low | Implement (same code as §1.2) |
| Item one-hot logistic / GBM controlling comp & carry | High (research-grade) | High offline; not SQLite-native | Offline only; cite furyhawk/tftchamp |
| Exact-trio ranking (current) | Low at scale (C(33,3)≈5,456 triples/carry; tiny n) | Already built | Demote to display-only with n ≥ 50 gate |
| Hand-curated synergy bonus (current) | Medium | Manual | Replace with data-driven pair lift + Shapley interactions |

### 2.2 Within-carry conditional delta (deployed precedent: TFTable's "Necessity")

TFTable ships exactly this and documents it: *Necessity measures how much a unit's average placement drops when a specific item is missing* — i.e.

```
Δ(item | unit) = avg_place(unit games WITHOUT item) − avg_place(unit games WITH item)
                 (positive Δ = item is needed; report with Wilson-LB'd top4 delta too)
```

Crucially, compute it **within carry and within comp** (restrict the A/B split to games already playing the same comp) so comp quality stops confounding the item effect. This is a stratified/leave-one-out estimator — far cheaper than regression and it's the metric the community already trusts. TFTable's own caveats are instructive: interchangeable substitutes (any mana item on a mana-hungry carry) split their apparent Necessity across the four substitutes, and "second T-Hex" highroll boards contaminate item sets — mitigate by counting only the *first* copy of a unit and labeling substitutable item classes.

SQL sketch:

```sql
WITH per_game AS (  -- one row per (game, carry_unit, item_on_that_unit)
  SELECT g.match_id, g.comp, u.unit_id, i.item_id, p.placement
  FROM participants p JOIN units u ON u.participant_id = p.id
  JOIN items i ON i.unit_id = u.id JOIN games g ON g.id = p.match_id
  WHERE u.is_carry),
base AS (SELECT match_id, unit_id, MIN(placement) AS placement FROM per_game GROUP BY match_id, unit_id)
SELECT u.item_id, u.unit_id,
       AVG(CASE WHEN has.item_id IS NULL THEN b.placement END) AS place_without,
       AVG(CASE WHEN has.item_id IS NOT NULL THEN b.placement END) AS place_with,
       COUNT(*) FILTER (WHERE has.item_id IS NOT NULL) AS n_with
FROM base b LEFT JOIN per_game has ON has.match_id=b.match_id AND has.unit_id=b.unit_id
GROUP BY u.item_id, u.unit_id HAVING n_with >= 20;
```

### 2.3 Pair analysis: lift, confidence, Fisher, BH

Formulas over N games (item presence = item completed anywhere on the final board):

```
support(X→Y) = n(XY)/N ;  confidence(X→Y) = n(XY)/n(X)
lift(X,Y)    = P(X∧Y)/(P(X)P(Y)) ;  leverage = P(X∧Y) − P(X)P(Y)
Fisher exact on [[nXY, nX−nXY],[nY−nXY, N−nX−nY+nXY]]   # two-sided
```

**Verified example:** N=200, X in 100, Y in 60, both 50 → lift 1.667, conf(X→Y)=0.50, conf(Y→X)=0.83, leverage 0.10, Fisher two-sided p < 0.001. Rule of thumb: lift > 1.3 with p < 0.05 after BH and support ≥ 2% = a real pairing. Fisher's exact p has no closed form in SQLite — implement log-gamma in Gleam (20 lines) or use the normal approximation z = (nXY−E)/√(E·(1−pX)(1−pY)) for n ≥ 100.

Co-occurrence measures *what gets built together*, not *what performs* — always display pair lift **next to** the pair's within-carry placement delta. (Precedent: association-rule mining of TFT comps — Apriori/Eclat — is literally a University of Warsaw course project using lolchess data; support/confidence/lift are the standard trio.)

### 2.4 Shapley values: splitting a trio's value fairly among its 3 items

The trio's total placement delta gets divided by marginal contributions averaged over insertion orders:

```
φ_i = Σ_S [|S|!(m−|S|−1)!/m!] · [v(S∪{i}) − v(S)]
v(S) = avg placement delta of games where the carry holds exactly the set S (S ⊆ {A,B,C}, m=3)
```

**Verified example:** v({A})=.3, v({B})=.2, v({C})=.1, v({AB})=.7, v({AC})=.5, v({BC})=.4, v({ABC})=.9 → φ_A=0.417, φ_B=0.317, φ_C=0.167 (sums to 0.9 = v({ABC})). Shapley is the same machinery as marketing attribution (channels→items, conversions→placement delta), and it fixes exactly our current problem: "trio is great but which item is doing the work?" Compute for duos exactly (m=2), trios where support ≥ 50; for m>3 use the order-sampling approximation (e.g., 16 random permutations) rather than exact enumeration.

### 2.5 Regression route (when we outgrow SQL)

One-hot item features + comp fixed effects + carry fixed effects, ridge-penalized logistic on top4 (or ordinal on placement), gives marginal item effects *controlling for* comp/carry — the correct answer to "is Item X good or is it just built in good comps?" This needs IRLS or a tree model → offline job in Gleam is feasible (IRLS is ~60 lines of linear algebra) but is a bigger build than the conditional deltas, which approximate it well at a fraction of the cost. Reference implementations: furyhawk/tftchamp (pipeline, "top 4 = win" framing), rndmagitanong/ph_tft (dedupes repeat matches before modeling — do the same).

**Data needed for §2:** per-match final boards (unit, star, items per unit), comp label, carry designation, placement, patch.

**Sources (§2):**
- TFTable Necessity + item-stat pitfalls: https://tftable.cc/blog/s16-set-review ; https://tftable.cc/blog/introducing-tftable
- Association rules on TFT (Apriori/Eclat/correspondence): https://rstudio-pubs-static.s3.amazonaws.com/868575_d2c343dc7a3b4bcf89b4a90660de6932.html
- Support/confidence/lift primer: https://www.thedataschool.co.uk/a/liu-zhang/understanding-lift-for-market-basket-analysis/ ; https://en.wikipedia.org/wiki/Association_rule_learning
- Shapley value: https://en.wikipedia.org/wiki/Shapley_value ; attribution tutorial: https://medium.com/data-science/data-driven-marketing-attribution-1a28d2e613a0
- Fisher's exact test: https://en.wikipedia.org/wiki/Fisher%27s_exact_test
- tactics.tools delta semantics (community): https://www.reddit.com/r/CompetitiveTFT/comments/10fla7h/ ; duo pages: https://tactics.tools/items/duo
- ML pipelines: https://github.com/furyhawk/tftchamp ; https://github.com/rndmagtanong/ph_tft

---

## 3. Max-cap / board-strength rating

### 3.1 Method options ranked

| Method | Value | Cost | Verdict |
|--------|-------|------|---------|
| Reference-class percentiles by exit level ("what did similar boards achieve") | High | Low (SQL window functions) | **Implement first** (§3.3) |
| Ranking-objective board rating (tft-elo approach: fit on within-lobby order) | Very high | Moderate (offline IRLS/conditioned logit; scoring = one dot product in SQL) | **Phase 2** (§3.2) |
| Survival framing (last_round = elimination time; Cox PH / discrete hazard) | High (research-grade) | High | Concept now, offline fit later |
| TrueSkill-style factor-graph board ratings | Medium | Very high in our stack | Skip; cite for ideas (survivor/quit handling) |
| Fight-simulation board evaluation | Very high | Needs fight logs we don't store | Skip |
| GPI-style multi-axis performance index | Medium | High; GPI is proprietary ML | Borrow the *display* idea only |

### 3.2 Board strength rating from rankings we already have

tft-elo.com is the reference deployment: a model trained **only on ranking objectives** — which of two boards won the fight, and how the 8 boards of a lobby finished relative to each other — so the score learns an *ordering of strength*, with score gaps calibrated as win-probability logits (temperature ≈ 1). We lack fight logs but have the lobby order, which is the same objective class: fit a **Bradley-Terry model with covariates (conditional logit, McFadden)** where each participant's utility is `xᵢβ` over board features:

```
x = [board_value, Σ trait-tier counts (one-hot per trait level), n_items, n_radiant/artifact,
     5-cost count × star, 2★/3★ carry count, level, gold_left, econ-at-exit]
P(i finishes above j | same lobby) = exp(xᵢβ)/(exp(xᵢβ)+exp(xⱵβ))
strength(board) = xᵢβ      # fit β offline via Hunter-style MM/IRLS; score in SQL with a dot product
```

This *is* the same-lobby PL machinery from §1.4 with features bolted on — one offline trainer, then cheap serving. EONSR's published cap-board write-up uses the simple version of this (`Placement = b0 + b1·Board_Strength_Score`) and notes the key modeling insight: **feature interactions** (trait breakpoints × carry star × items) carry the "synergy beyond sum of parts." Our existing `cost·3^(stars−1)` board value becomes one feature whose coefficient the model prices — no more hand-trusted scaling.

### 3.3 Max-cap ("cap score") — concrete proposal given final-boards-only data

We can't observe hypothetical level-10 boards, so build the cap from **reference classes**, and be explicit that it's a comp-level ceiling, not a board oracle:

```
1) Define late-game reference class R(comp) = games of that comp that exited at level 9-10.
2) cap_place(comp)   = E[place | comp, exit level ≥ 9]        (display with Wilson CI)
   cap_p90(comp)     = 10th percentile of placement in R     ("ceiling when it hits")
   reach9(comp)      = P(exit level ≥ 9 | comp)              (from all games of the comp)
3) CapScore(comp) = 0.5·z(−cap_place) + 0.3·z(−cap_p90) + 0.2·z(reach9)
   Display: "Cap: 2.8 avg (n=210) when it reaches L9 — happens 31% of games"
4) Trajectory feature (cheap survival proxy): P(survive to stage 40+) from last_round
   distribution per comp — Kaplan-Meier by stage, per comp, in SQL (conditional counts).
```

The survival-analysis framing is the principled version (elimination time is right-censored outcome data; Cox PH on board features gives hazard → expected placement; TrueSkill 2 is the precedent for modeling *quitters/survivors* in a rating system), but the percentile reference-class version captures 80% of the value at 5% of the cost, and every number it displays is honest and checkable.

**Verified-style example (arithmetic):** a comp's L9-exit games place [1,1,2,2,2,3,3,4,4,5] → cap_p90 = 2, cap_place = 2.7 (Wilson-bounded), reach9 = 31%; a "feast-or-famine" comp reaches L9 8% of the time — the CapScore separates "high ceiling, rarely gets there" from "grinds 4.5s forever."

### 3.4 Econ-at-exit and GPI-style display

Feature ideas with zero modeling cost: gold_left at exit, board value at exit, item count, 5-cost density (count of 4/5-costs × star). Display a 5-axis radar per comp (Cap, Consistency, Tempo proxy via level-at-exit, Contest risk, Difficulty) — the Mobalytics GPI's lesson is *multi-axis with minimum-games gating*, not the ML itself.

**Data needed for §3:** final boards, level, gold_left, last_round, traits+tiers, items, comp labels, placements.

**Sources (§3):**
- tft-elo (ranking-objective board rating): https://www.tft-elo.com/
- EONSR cap-board regression: https://eonsr.com/en/predicting-set-16-end-game-cap-boards-with-regression-modeling/
- Ordinal placement prediction from final boards: https://github.com/Shuffonix/TFT-machine-learning
- TrueSkill 2 (Minka et al. 2018): https://www.microsoft.com/en-us/research/wp-content/uploads/2018/03/trueskill2.pdf
- Glicko-2 (rating deviation = confidence): https://glicko.net/glicko/glicko2.pdf ; https://glicko.net/glicko/glicko.pdf
- Cox PH overview: https://health.ucdavis.edu/media-resources/ctsc/documents/pdfs/cph-model-presentation.pdf ; Kaplan-Meier: https://pmc.ncbi.nlm.nih.gov/articles/PMC3059453/
- Mobalytics GPI: https://mobalytics.gg/gpi/ ; min-games gating: https://www.reddit.com/r/mobalytics/comments/1d8tamk/
- Conditional logit (McFadden): https://lost-stats.github.io/Model_Estimation/GLS/mcfaddens_choice_model.html

---

## 4. Comp difficulty / ease-to-play rating

### 4.1 Signals measurable from our data (ranked by value)

| Signal | Definition | Cost | Interpretation |
|--------|-----------|------|----------------|
| **Skill gap** | `avg_place(comp, low-elo players) − avg_place(comp, high-elo players)` | Low | The canonical difficulty measure — Riot uses mastery curves (win rate vs games played) for exactly this; a comp that only performs for strong players is hard |
| **Item dependency** | `avg_place(comp, 0 BiS items) − avg_place(comp, ≥2 BiS items)` | Low | Necessity logic (§2.2) at comp level |
| **Placement variance** | SD of placement | Trivial | Feast-or-famine; higher SD = outcome depends on hitting/positioning more |
| **Contest sensitivity** | `avg_place(contested) − avg_place(uncontested)` (≥2 players on comp in lobby) | Low | Verified sim: contested drag is real and comp-dependent |
| **Reroll depth** | # of 1–3-cost 3★s required (from BiS board composition) | Low | Pool math (§6.3) prices it: 9 copies of a 30-copy 1-cost is routine; 3★ 4-costs need ~176 gold *and* 9 of 10 existing copies |
| Consistency floor | bot4 rate (P5–8) | Trivial | "Punishing to misplay" |
| Positioning sensitivity | damage-positioning effects | Not measurable from final boards | Skip; proxy via trait tags if ever |

### 4.2 Composite Difficulty Index (verified)

```
z() = z-score across comps within patch
DI = 50 + 10·( 0.30·z(skill_gap) + 0.25·z(item_dep) + 0.20·z(place_SD)
             + 0.15·z(contest_penalty) + 0.10·z(reroll_depth) )
Badge: DI < 40 = EASY, 40–60 = MEDIUM, > 60 = HARD; show ±1 bootstrap SE bar per component
```

**Verified example:** Comp1 (gap .1, dep .3, SD 1.8, contest .2, reroll 1) → DI 38.9 **EASY**; Comp2 (0.8, 1.2, 2.6, 0.9, 4) → DI 65.2 **HARD**; Comp3 → 48.4, Comp4 → 47.5 MEDIUM. Weights are a product decision, not a statistical fact — document them in the UI ("skill gap weighted highest because it measures who the comp actually works for").

**Academic grounding:** difficulty-as-latent-factor is an established pattern (SportRxiv's marathon-difficulty index recovers race difficulty from sparse finish-time data — identical structure: "how hard is this course, controlling for who ran it"); game-difficulty quantification literature uses mastery curves (Riot's own champion-difficulty method), DDA-based skill measurement, and structural-complexity measures.

**Display:** badge + 5 mini-bars (one per z-component) so users see *why* something is hard: "HARD — item-dependent (z=+1.3), contest-vulnerable (z=+1.7)".

**Data needed:** placements by rank tier of lobby/player, comp labels, item sets, contested flags, BiS definitions from §2.

**Sources (§4):**
- Riot /dev mastery curves: https://www.leagueoflegends.com/en-us/news/dev/dev-balancing-new-champions/ ; https://lolwincurve.net/ ; https://www.itero.gg/articles/mastery-a-statistical-summary
- Latent-factor difficulty index: https://sportrxiv.org/index.php/server/preprint/view/942
- Game difficulty/balancing: https://arxiv.org/abs/2308.07576 ; Demediuk, *Measuring Player Skill Using DDA* — https://opus.lib.uts.edu.au/bitstream/10453/133639/4/_IE18__Measuring_Player_Skill_Using_Dynamic_Difficulty_Adjustment%20(1).pdf ; enemy-difficulty via structural complexity — https://www.sciencedirect.com/science/article/pii/S1875952126000182
- Variance-as-difficulty context: Mauboussin decomposition — https://optimumsportsperformance.com/blog/the-role-of-skill-vs-luck-in-team-sport-winning/

---

## 5. Sample-size & honesty tooling

### 5.1 Wilson intervals (verified)

```
p̂ = k/n ; z = 1.96
CI = [ (p̂ + z²/2n − z·√(p̂(1−p̂)/n + z²/4n²)) / (1+z²/n),
       (p̂ + z²/2n + z·√(p̂(1−p̂)/n + z²/4n²)) / (1+z²/n) ]
```

Evan Miller's ready-made SQL (verified identical to 4 decimals):

```sql
SELECT comp_id,
  ((top4 + 1.9208) / n
   - 1.96 * SQRT(top4 * (n - top4) / n + 0.9604) / n)
  / (1 + 3.8416 / n) AS top4_wilson_lower
FROM comps ORDER BY top4_wilson_lower DESC;
```

Verified numbers: 12/30 → [0.246, 0.577]; 3/8 → [0.137, 0.694]; 57/100 → [0.472, 0.663]; 120/200 → [0.531, 0.665]. Clopper-Pearson (exact, wider): 12/30 → [0.227, 0.594] — use CP for n < 10 or rates near 0/1 (SQLite can't do it natively; Gleam beta-quantile via bisection is ~15 lines). Rule of three: 0/n → 95% upper bound ≈ 3/n.

### 5.2 Benjamini-Hochberg for many-comparisons (verified)

When we rank 30 comps or 500 item-pairs, some "significant" deltas are luck. BH at q = 0.05:

```
sort p-values ascending; find largest k with p₍k₎ ≤ 0.05·k/m; call ranks 1..k significant.
BH-adjusted p₍ᵢ₎ = min over j ≥ i of (m·p₍j₎/j), clipped at 1.
```

Verified: 10 p-values [0.001, 0.008, 0.039, 0.041, 0.042, 0.06, 0.074, 0.09, 0.21, 0.28] → only ranks 1–2 survive (adjusted p = 0.010, 0.040); the three ~0.04 raw p-values all die (adjusted 0.084). Display a "✓ above noise" chip only for BH survivors. Test to use per entity: one-sample t on placement vs 4.5, or two-proportion z on top4 vs 50%.

### 5.3 MDE — tell users what n can actually resolve (verified)

For two-proportion comparisons at α=.05, power=.8: **MDE ≈ ±11.4pp top4-rate at n=300; ±19.8pp at n=100; ±28pp at n=50.** Detecting a ±5pp difference needs ~1,570 games/group; ±3pp needs ~4,360. Same-lobby paired designs (contested vs uncontested within one lobby) roughly halve these requirements. Concretely for the UI: "n=45 games → differences smaller than ±15pp top4 are indistinguishable from noise" — this *is* our low-sample chip, upgraded from a hardcoded n threshold to a CI-width criterion.

### 5.4 Bootstrap vs analytic for avg place (verified)

n=40 placements, mean 3.525: bootstrap 95% CI [2.850, 4.225] vs analytic ±1.96·s/√n = [2.83, 4.22] — identical, so use the analytic interval in SQL (bootstrap is wasted effort for means). Keep the bootstrap for **deltas** (item Δ, contested-vs-not) and medians, where no closed form exists; 2,000 resamples offline is fine.

### 5.5 UI integration

- Rank default = Wilson LB (or BH-survivors), expose "rank by raw rate" as a toggle.
- Every rate gets a CI bar; dimming driven by CI width (i.e., MDE), not raw n alone.
- Show Wilson LB *and* point estimate — sites that show only LBs over-punish mid-population comps.
- Patch-day banner: "estimates carry prior-patch information (δ=0.5)" once §1.3 is in.

**Sources (§5):**
- Evan Miller, *How Not To Sort By Average Rating*: https://www.evanmiller.org/how-not-to-sort-by-average-rating.html (SQL included)
- Wilson vs Clopper-Pearson vs Agresti-Coull: https://statisticsfundamentals.com/confidence-intervals/wilson-score-interval/ ; https://metricgate.com/blogs/wilson-vs-agresti-coull-vs-clopper-pearson/
- BH procedure: https://www.statology.org/benjamini-hochberg-procedure/ ; https://en.wikipedia.org/wiki/False_discovery_rate ; original: Benjamini & Hochberg (1995), JRSS-B 57(1):289–300
- MDE/power: https://en.wikipedia.org/wiki/Two-proportion_Z-test ; https://mbrenndoerfer.com/writing/sample-size-minimum-detectable-effect-power-analysis-mde-underpowered-studies
- Wilson-ranking intuition: https://mxncmr.com/blog/a-guide-to-smarter-ranking-systems/

---

## 6. Advanced extras (all verified or closed-form)

### 6.1 Luck vs skill decomposition (Mauboussin / ICC)

```
luck_sd  = sqrt(p̄(1−p̄)/n)                  # binomial noise for n games, top4 baseline p̄=.5
skill_sd = sqrt(max(0, obs_sd² − luck_sd²))
luck_share = luck_sd²/obs_sd²
```

Verified: players with obs SD of top4% = 0.09 over 100 games → luck share **30.9%**; obs SD 0.07 → 51%. (For calibration: NBA ≈ 15% luck, NFL ≈ 39% by the same method.) Per-rank-tier versions of this tell users how much of a Diamond lobby's outcome spread is signal. The ICC framing (between-player variance / total variance) is the same estimator.

### 6.2 Streak analysis — with the hot-hand warning

Wald–Wolfowitz runs test on a player's top4/bot4 sequence: **verified example** — n=112, 81/31 split, 60 runs vs E[R]=45.84 (SD 4.21) → z=+3.37 (more alternating than chance; |z|>1.96 = significant). If we ever compute "performance after a loss streak," apply the Miller–Sanjurjo correction: the naive conditional statistic is biased *against* finding streak persistence by several percentage points — a real Econometrica result, widely mishandled.

### 6.3 Contest & pool probability math (Set 18 numbers; closed form)

```
p_slot(level, cost) = odds_level[cost] × copies_remaining / pool_remaining
p_shop = 1 − (1 − p_slot)⁵           # exact slot-mixture within ±0.05pp of this
E[gold per copy] = 2 / p_shop
```

Verified: **4-cost @ L8 uncontested: 10.26%/shop → 19.5 gold/copy**; with 2 copies taken by an opponent: 8.40% → 23.8 gold (+22%); 4 taken: 6.44% → 31.0 gold (+59%). 3-cost @ L7: 14.4%/shop → 13.8 gold/copy. 5-cost @ L9: 7.28%/shop → 27.5 gold/copy. Expected cost of a 3★ 4-cost @ L8 ≈ **176 gold and 9 of the 10 copies in existence** — the mathematical reason contested 4-cost boards cap out. Expected contesters in our lobby: `~Binomial(7, pick_share)`; a comp with 12% pick share expects ≥1 contester in 58% of games. Per-comp contest-sensitivity (§4) plus these calculators make "should I pivot?" answerable with numbers. (Pool sizes are set-dependent — Set 18: 30/25/18/10/9 copies per 1–5★; older sets 29/22/18/12/10 — keep a config table.)

### 6.4 Augment offer-conditional analysis (our rare-data advantage)

Riot restricted augment win-rate data from the public API in Patch 13.12 (June 2023; Mortdog later called the ban "naive" and Riot reversed course) — sites today mostly run on stale or crowd-sourced augment data. We have **staged augment offers and picks locally**, which enables the correct estimators:

```
pick_rate_given_offered = picks / offers            (not the naive "frequency")
offer_conditional_delta = E[place | picked] − E[place | declined the same offer slot]
```

Selection bias is the known trap (players pick augments *because they're winning*): stratify by stage and by the other two offers in the bundle, and shrink deltas with §1.2's EB. This is the single most defensible differentiator available to Hexglass.

### 6.5 Lobby-strength adjustment (same-lobby BT with player ratings)

Fit §1.4's PL at the *player* level (or maintain incremental Elo per player: within a lobby, ΔR_i = K·Σ_j(s_ij − E_ij)/7 vs the 7 others, K≈24 — verified example: 1500-rated 3rd of 8 vs a mixed lobby → +4.1). Then every comp stat can be reported as a **vs-lobby-baseline delta** (comp's placement minus the placement its lobbies' strength predicts), which is the cheapest possible "strength of schedule" correction and reuses the same MM code path.

**Sources (§6):**
- Mauboussin method + walk-through: https://optimumsportsperformance.com/blog/the-role-of-skill-vs-luck-in-team-sport-winning/ ; https://www.wired.com/2012/11/luck-and-skill-untangled-qa-with-michael-mauboussin/ ; unified framework: https://arxiv.org/abs/2511.11611
- ICC: https://mcpanalytics.ai/articles/analytics__reliability__ratings__icc (Shrout & Fleiss 1979)
- Hot hand: Miller & Sanjurjo, Econometrica 86(6) — https://arxiv.org/abs/1902.01265 ; https://en.wikipedia.org/wiki/Hot_hand
- Pool/shop mechanics: https://www.noxutft.com/tft-shop-odds ; https://www.metatft.com/tables/shop-odds ; hypergeometric rolling calculators: https://wongkj12.github.io/TFT-Rolling-Odds-Calculator/ ; https://github.com/brandon-nguyen-lam/TFT-Rolling-Sim ; http://henryvu.io/TFT-Rolling-Calculator/
- Economy/streak income (feature grounding): https://tft.ninja/guides/game-mechanics/economy
- Riot augment-data policy history: https://dotesports.com/tft/news/mortdog-admits-tfts-ban-on-augment-stats-sites-was-naive-as-riot-changes-course ; https://developer.riotgames.com/docs/tft
- Elo: https://en.wikipedia.org/wiki/Elo_rating_system ; Glicko-2: https://glicko.net/glicko/glicko2.pdf

---

## Implementation notes for SQLite + Gleam

1. **Everything in §1.2, §1.5, §5, §6.1, §6.3 is pure SQL/arithmetic** — single-pass GROUP BYs with closed-form expressions; ship these first.
2. **PL/MM (§1.4)**: precompute `lobby_order` view (match_id, entity, placement); per iteration run one window-function query for suffix sums + one GROUP BY for denominators; hold π in a temp table; loop in Gleam; 50–100 iterations; persist converged π per patch (re-fit on import, not per request). Complexity O(matches×8) per iteration — 100k matches ≈ 0.8M rows/iteration, trivial for SQLite offline.
3. **Beta-binomial / normal-normal EB**: two passes (grand stats → per-entity shrink) in SQL; Gleam only for sqrt/log-gamma if we add Fisher/CP.
4. **Offline trainers (§2.5, §3.2)**: ridge logistic via IRLS in Gleam is ~60 lines (Gauss–Seidel on normal equations, no matrix library needed at these widths); persist coefficients in a table; serving is `SUM(coef*value)` in SQL.
5. **Everything uncertainty-related composes**: Wilson LB → z-scores → TierScore → BH chips are four small pure functions over the same aggregate rows.
