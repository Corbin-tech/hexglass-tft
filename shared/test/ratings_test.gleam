import gleam/dict
import gleam/float
import gleam/int
import gleam/list
import gleeunit/should
import hexglass/domain.{TierA, TierB, TierC, TierS}
import hexglass/ratings

/// T-135 gate: MM-vs-brute-force likelihood test on a toy 3-entity comparison
/// dataset. Confirms Hunter's MM converges to the exact Plackett-Luce MLE.
pub fn plackett_luce_mm_matches_brute_force_mle_test() {
  // 10 lobbies among A, B, C where A is strongest, B middle, C weakest.
  let lobbies = [
    ["A", "B", "C"],
    ["A", "B", "C"],
    ["A", "B", "C"],
    ["A", "B", "C"],
    ["A", "C", "B"],
    ["A", "C", "B"],
    ["B", "A", "C"],
    ["B", "A", "C"],
    ["B", "C", "A"],
    ["C", "B", "A"],
  ]

  // Small prior_eps = 0.0 to match unconstrained exact MLE.
  let fitted = ratings.fit_plackett_luce_with_prior(lobbies, 100, 0.0)
  let mm_map =
    list.fold(fitted, dict.new(), fn(acc, r) {
      dict.insert(acc, r.entity_id, r.pi)
    })
  let mm_ll = ratings.plackett_luce_log_likelihood(lobbies, mm_map)

  // Brute-force grid search over (pi_A, pi_B) with pi_C = 1.0.
  let grid =
    int.range(from: 5, to: 81, with: [], run: fn(acc, i) {
      [int.to_float(i) *. 0.1, ..acc]
    })

  let best_grid_ll =
    list.fold(grid, -1.0e9, fn(best_outer, pi_a) {
      list.fold(grid, best_outer, fn(best, pi_b) {
        let m = dict.from_list([#("A", pi_a), #("B", pi_b), #("C", 1.0)])
        let ll = ratings.plackett_luce_log_likelihood(lobbies, m)
        float.max(best, ll)
      })
    })

  // MM log-likelihood must be >= brute-force grid max (within grid resolution).
  { mm_ll >=. best_grid_ll -. 0.005 } |> should.be_true

  // Ordering must be strictly A > B > C and Elo-scaled around 1500.
  let assert [r1, r2, r3] = fitted
  r1.entity_id |> should.equal("A")
  r2.entity_id |> should.equal("B")
  r3.entity_id |> should.equal("C")
  { r1.elo >. r2.elo && r2.elo >. r3.elo } |> should.be_true
}

/// T-135 gate: "weak-lobby farmer" artifact test.
/// Comp B beats weak comps (C, D) so its raw avg place is better than Comp A,
/// which faces strong lobbies and beats Comp B head-to-head. Plackett-Luce
/// buries Comp B and crowns Comp A.
pub fn plackett_luce_buries_weak_lobby_farmer_test() {
  // Comp A beats Comp B head-to-head 6 times (A=1, B=2, S1=3, S2=4) and also
  // finishes 2nd/3rd in tough lobbies against strong S1/S2.
  // Comp B farms 1st place in 10 weak lobbies against W1/W2/W3.
  let head_to_head = list.repeat(["A", "B", "S1", "S2"], 4)
  let tough_a = list.repeat(["S1", "A", "S2", "W1"], 4)
  let weak_b_farms = list.repeat(["B", "W1", "W2", "W3"], 10)
  let lobbies = list.flatten([head_to_head, tough_a, weak_b_farms])

  // Verify raw avg place actually crowns B (lower avg place = better):
  // A: 4*1 + 4*2 = 12 / 8 = 1.50
  // B: 4*2 + 10*1 = 18 / 14 = 1.286  -> raw avg place crowns B!
  let avg_a = 12.0 /. 8.0
  let avg_b = 18.0 /. 14.0
  { avg_b <. avg_a } |> should.be_true

  // Plackett-Luce accounts for opponent strength and ranks A strictly above B.
  let fitted = ratings.fit_plackett_luce(lobbies, 100)
  let assert Ok(ra) = list.find(fitted, fn(r) { r.entity_id == "A" })
  let assert Ok(rb) = list.find(fitted, fn(r) { r.entity_id == "B" })
  { ra.pi >. rb.pi && ra.elo >. rb.elo } |> should.be_true
}

pub fn eb2_and_tierscore_verified_test() {
  // Play-rate-weighted mean
  let mu = ratings.play_rate_weighted_mean([#(4.0, 80), #(5.0, 20)])
  float.loosely_equals(mu, 4.2, tolerating: 0.0001) |> should.be_true

  // EB 2.0 k_hat_0 = sigma^2 / tau^2 stays within [2, 50]
  let k0 =
    ratings.estimate_eb_prior_weight([
      #(3.6, 4.0, 100),
      #(4.5, 4.0, 100),
      #(5.4, 4.0, 100),
    ])
  { k0 >=. 2.0 && k0 <=. 50.0 } |> should.be_true

  // Beta-binomial shrinkage pulls 1/1 (100%) toward 50% prior
  let shrunk_top4 = ratings.beta_binomial_shrink_pct(1, 1, 0.5, 10.0)
  float.loosely_equals(shrunk_top4, 54.545, tolerating: 0.05) |> should.be_true

  // Power-prior carry-over (delta = 0.5): prev 20 games @ 4.0 -> 10 eff games
  let #(eff_mean, eff_n) = ratings.power_prior_combine(80.0, 20, 48.0, 10, 0.5)
  float.loosely_equals(eff_n, 20.0, tolerating: 0.0001) |> should.be_true
  float.loosely_equals(eff_mean, 4.4, tolerating: 0.0001) |> should.be_true

  // Composite TierScore & fixed cutoffs
  let scores =
    ratings.compute_tier_scores([
      ratings.CompTierInput("strong", 120, 3.6, 66.0, 20.0),
      ratings.CompTierInput("mid", 100, 4.4, 50.0, 12.5),
      ratings.CompTierInput("weak", 90, 5.2, 34.0, 6.0),
    ])
  let assert Ok(s_strong) = dict.get(scores, "strong")
  let assert Ok(s_weak) = dict.get(scores, "weak")
  { s_strong >. 0.75 } |> should.be_true
  ratings.tier_from_score(s_strong, 120) |> should.equal(TierS)
  ratings.tier_from_score(0.25, 50) |> should.equal(TierA)
  ratings.tier_from_score(0.0, 50) |> should.equal(TierB)
  ratings.tier_from_score(s_weak, 90) |> should.equal(TierC)
  // Sample floor preserved: n < 20 cannot reach S
  ratings.tier_from_score(s_strong, 12) |> should.equal(TierB)

  // Top-4 Share & contested disagreement flag
  ratings.top4_share_pct(20.0, 50.0)
  |> float.loosely_equals(20.0, tolerating: 0.001)
  |> should.be_true
  ratings.is_contested_disagreement(4.35, 18.0, 51.0) |> should.be_true
  ratings.is_contested_disagreement(3.8, 8.0, 62.0) |> should.be_false
}
