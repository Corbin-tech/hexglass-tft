import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type CompTier, type StatBucket, TierA, TierB, TierC, TierS,
}

/// Default TFT average placement prior across an 8-player lobby.
pub const lobby_prior_mean = 4.5

/// Default Empirical Bayes pseudo-sample weight (m = 10 games).
pub const default_prior_weight = 10.0

/// Variance of a discrete uniform 1..8 TFT placement distribution: (8^2 - 1)/12 = 5.25.
pub const uniform_lobby_variance = 5.25

/// Default Benjamini-Hochberg false discovery rate threshold (q = 0.05).
pub const default_bh_q = 0.05

/// Placement delta: negative is GOOD (e.g. -0.45 means 0.45 places higher than baseline).
pub fn placement_delta(subset_avg: Float, baseline_avg: Float) -> Float {
  subset_avg -. baseline_avg
}

/// Place-adjusted delta (Tactics.tools / MetaTFT methodology): compares
/// `E[place | with condition]` against `E[place | WITHOUT condition]` so high
/// play-rate items (e.g. built in 80-95% of games) do not dilute their own delta.
pub fn adjusted_placement_delta(
  subset_sum: Int,
  subset_n: Int,
  total_sum: Int,
  total_n: Int,
) -> Float {
  case subset_n > 0 && total_n > subset_n {
    True -> {
      let with_avg = int.to_float(subset_sum) /. int.to_float(subset_n)
      let without_avg =
        int.to_float(total_sum - subset_sum) /. int.to_float(total_n - subset_n)
      with_avg -. without_avg
    }
    False ->
      case subset_n > 0 && total_n > 0 {
        True ->
          int.to_float(subset_sum)
          /. int.to_float(subset_n)
          -. int.to_float(total_sum)
          /. int.to_float(total_n)
        False -> 0.0
      }
  }
}

/// Unbiased sample variance of placements from sufficient statistics `(sum, sum_sq, n)`.
pub fn sample_variance(
  sum_placements: Int,
  sum_sq_placements: Int,
  sample_size: Int,
) -> Float {
  case sample_size <= 1 {
    True -> uniform_lobby_variance
    False -> {
      let n_f = int.to_float(sample_size)
      let sum_f = int.to_float(sum_placements)
      let sum_sq_f = int.to_float(sum_sq_placements)
      let raw = { sum_sq_f -. sum_f *. sum_f /. n_f } /. { n_f -. 1.0 }
      case raw <. 0.0 {
        True -> 0.0
        False -> raw
      }
    }
  }
}

/// 95% confidence interval half-width (`1.96 * sd / sqrt(n)`) for placement estimates.
pub fn ci95_half_width(
  sum_placements: Int,
  sum_sq_placements: Int,
  sample_size: Int,
) -> Float {
  case sample_size <= 1 {
    True -> 3.5
    False -> {
      let var = sample_variance(sum_placements, sum_sq_placements, sample_size)
      let se_sq = var /. int.to_float(sample_size)
      case float.square_root(se_sq) {
        Ok(se) -> 1.96 *. se
        Error(_) -> 3.5
      }
    }
  }
}

/// Empirical Bayes shrinkage toward prior (4.50 or filtered baseline).
/// Keeps n=4 personal augment samples honest without hiding them.
pub fn bayesian_shrunk_place(
  sum_placements: Int,
  sample_size: Int,
  prior_mean: Float,
  prior_weight: Float,
) -> Float {
  let numerator = int.to_float(sum_placements) +. prior_mean *. prior_weight
  let denominator = int.to_float(sample_size) +. prior_weight
  case denominator >. 0.0 {
    True -> numerator /. denominator
    False -> prior_mean
  }
}

/// MetaTFT-style conservative upper-bound ("worst-case") placement combining
/// Empirical Bayes shrinkage with the 95% confidence half-width.
pub fn worst_case_shrunk_place(
  sum_placements: Int,
  sum_sq_placements: Int,
  sample_size: Int,
  prior_mean: Float,
  prior_weight: Float,
) -> Float {
  let shrunk =
    bayesian_shrunk_place(sum_placements, sample_size, prior_mean, prior_weight)
  let ci = ci95_half_width(sum_placements, sum_sq_placements, sample_size)
  float.min(8.0, shrunk +. ci *. 0.5)
}

/// Percentage rate (0.0 .. 100.0), safely returning 0.0 when total == 0.
pub fn rate_pct(count: Int, total: Int) -> Float {
  case total > 0 {
    True -> int.to_float(count) *. 100.0 /. int.to_float(total)
    False -> 0.0
  }
}

/// Sample-size reliability threshold used by UI dimming.
pub fn is_low_sample(sample_size: Int) -> Bool {
  sample_size < 50
}

/// CI-width-driven uncertainty flag: true when either sample size is below 50
/// or the 95% placement confidence half-width exceeds ±0.50 places.
pub fn is_wide_ci(ci95: Float, sample_size: Int) -> Bool {
  sample_size < 50 || ci95 >=. 0.5
}

/// Minimum detectable Top-4 rate difference (percentage points, 95% CI
/// half-width around p = 0.50: `1.96 * sqrt(0.25 / n) * 100 = 98 / sqrt(n)`).
/// Verified: `mde_top4_pp(45) == 15` (±15pp).
pub fn mde_top4_pp(sample_size: Int) -> Int {
  case sample_size <= 0 {
    True -> 50
    False -> {
      let root =
        result.unwrap(float.square_root(int.to_float(sample_size)), 1.0)
      int.max(1, float.round(98.0 /. root))
    }
  }
}

/// Human-readable MDE-aware sample caption (T-134), e.g.
/// `"n=45 → differences smaller than ±15pp top4 are indistinguishable from noise"`.
pub fn mde_sample_label(sample_size: Int) -> String {
  "n="
  <> int.to_string(sample_size)
  <> " → differences smaller than ±"
  <> int.to_string(mde_top4_pp(sample_size))
  <> "pp top4 are indistinguishable from noise"
}

/// Deterministic S / A / B / C comp tier classification using Bayesian-shrunk
/// placement, Top-4 rate, and a minimum sample floor so single-game outliers
/// cannot inflate S-tier.
pub fn assign_comp_tier(
  shrunk_place: Float,
  top4_rate: Float,
  sample_size: Int,
) -> CompTier {
  // T-094: S and A need at least 20 games; smaller samples cap at B.
  let can_rank_high = sample_size >= 20
  case sample_size < 3 {
    True -> TierC
    False ->
      case can_rank_high && shrunk_place <=. 3.85 && top4_rate >=. 60.0 {
        True -> TierS
        False ->
          case can_rank_high && shrunk_place <=. 4.25 && top4_rate >=. 50.0 {
            True -> TierA
            False ->
              case shrunk_place <=. 4.65 {
                True -> TierB
                False -> TierC
              }
          }
      }
  }
}

/// Wilson score interval (95%, z = 1.96) for a binomial rate `k / n`, returned
/// as fractions in [0, 1] (ADVANCED_STATS.md §5.1). Verified against Evan
/// Miller's published numbers: 12/30 -> #(0.246, 0.577), 3/8 -> #(0.137, 0.694),
/// 57/100 -> #(0.472, 0.663), 120/200 -> #(0.531, 0.665). Total on degenerate
/// denominators: 0/0 -> #(0.0, 0.0); k = n clamps the upper bound to 1.0.
pub fn wilson_interval(k: Int, n: Int) -> #(Float, Float) {
  case n <= 0 {
    True -> #(0.0, 0.0)
    False -> {
      let z = 1.96
      let z2 = z *. z
      let n_f = int.to_float(n)
      // Clamp p to [0, 1] so out-of-range inputs stay total.
      let p = float.clamp(int.to_float(k) /. n_f, min: 0.0, max: 1.0)
      let centre = p +. z2 /. { 2.0 *. n_f }
      let variance = p *. { 1.0 -. p } /. n_f +. z2 /. { 4.0 *. n_f *. n_f }
      let margin = z *. result.unwrap(float.square_root(variance), 0.0)
      let denom = 1.0 +. z2 /. n_f
      let lo = { centre -. margin } /. denom
      let hi = { centre +. margin } /. denom
      #(float.max(0.0, lo), float.min(1.0, hi))
    }
  }
}

/// Wilson score interval (95%) for a percentage rate `0.0..100.0` with sample
/// size `n`, returned as percentages `(lo_pct, hi_pct)` in `[0.0, 100.0]`.
pub fn wilson_interval_pct(rate_pct: Float, n: Int) -> #(Float, Float) {
  case n <= 0 {
    True -> #(0.0, 0.0)
    False -> {
      let k = float.round(rate_pct *. int.to_float(n) /. 100.0)
      let #(lo, hi) = wilson_interval(int.clamp(k, min: 0, max: n), n)
      #(lo *. 100.0, hi *. 100.0)
    }
  }
}

/// Wilson lower bound (95%, percentage 0.0..100.0) for ranking binomial rates
/// without small-sample 1/1 = 100% inflation.
pub fn wilson_lower_pct(rate_pct: Float, n: Int) -> Float {
  wilson_interval_pct(rate_pct, n).0
}

/// Two-sided normal p-value `2 * (1 - Phi(|z|)) = erfc(|z| / sqrt(2))` using
/// Abramowitz & Stegun 7.1.26 (max absolute error < 1.5e-7). Pure Gleam across
/// Erlang and JavaScript targets.
pub fn two_sided_p_value(z: Float) -> Float {
  let x = float.absolute_value(z) /. 1.4142135623730951
  let t = 1.0 /. { 1.0 +. 0.3275911 *. x }
  let poly =
    t
    *. {
      0.254829592
      +. t
      *. {
        -0.284496736
        +. t
        *. { 1.421413741 +. t *. { -1.453152027 +. t *. 1.061405429 } }
      }
    }
  let exp_term = float.exponential(0.0 -. x *. x)
  float.clamp(poly *. exp_term, min: 0.0, max: 1.0)
}

/// Two-sided p-value testing whether a bucket's placement delta differs from 0,
/// recovering `SE = ci95 / 1.96` from the bucket's 95% CI half-width.
pub fn delta_p_value(delta: Float, ci95: Float, sample_size: Int) -> Float {
  case sample_size < 2 || ci95 <=. 0.0 {
    True -> 1.0
    False -> {
      let se = ci95 /. 1.96
      case se <=. 0.0 {
        True -> 1.0
        False -> two_sided_p_value(delta /. se)
      }
    }
  }
}

/// Benjamini-Hochberg false discovery rate step-up procedure (T-134).
/// Given `(id, p_value)` pairs and target FDR `q` (e.g. 0.05), returns the list
/// of IDs that survive BH correction (`rank <= max { k : p_(k) <= (k/m)*q }`).
pub fn benjamini_hochberg(
  p_values: List(#(String, Float)),
  q: Float,
) -> List(String) {
  let m = list.length(p_values)
  case m == 0 || q <=. 0.0 {
    True -> []
    False -> {
      let sorted = list.sort(p_values, fn(a, b) { float.compare(a.1, b.1) })
      let m_f = int.to_float(m)
      let max_k =
        sorted
        |> list.index_fold(0, fn(best_k, pair, idx) {
          let rank = idx + 1
          let threshold = int.to_float(rank) /. m_f *. q
          case pair.1 <=. threshold {
            True -> rank
            False -> best_k
          }
        })
      sorted
      |> list.take(max_k)
      |> list.map(fn(pair) { pair.0 })
    }
  }
}

/// Returns entity IDs from Explorer `StatBucket` rows whose placement delta
/// survives Benjamini-Hochberg FDR control at level `q` (default 0.05).
pub fn bh_significant_buckets(
  rows: List(StatBucket),
  q: Float,
) -> List(String) {
  rows
  |> list.filter(fn(r) { r.sample_size >= 5 })
  |> list.map(fn(r) {
    #(r.entity_id, delta_p_value(r.delta, r.ci95, r.sample_size))
  })
  |> benjamini_hochberg(q)
}

// --- T-136: Item Intelligence 2.0 (Log-Gamma, Fisher Exact, Pair Lift, Necessity, Shapley) ---

/// Minimum sample size for exact-trio display gating (T-136).
pub const trio_support_gate = 50

/// Minimum per-arm sample size for within-carry Necessity deltas (T-136).
pub const necessity_min_sample = 20

/// Lanczos approximation (g = 7, 9 coefficients) to `ln(Gamma(z))` for `z > 0`.
/// Pure Gleam across Erlang and JavaScript targets (accuracy ~1e-13).
pub fn log_gamma(z: Float) -> Float {
  let coeffs = [
    0.99999999999980993,
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7,
  ]
  let z_safe = float.max(z, 1.0e-12)
  let zm1 = z_safe -. 1.0
  let x = case coeffs {
    [c0, ..rest] ->
      list.index_fold(rest, c0, fn(acc, c, idx) {
        acc +. c /. { zm1 +. int.to_float(idx + 1) }
      })
    [] -> 1.0
  }
  let t = zm1 +. 7.5
  let half_ln_2pi = 0.9189385332046727
  let ln_t = result.unwrap(float.logarithm(t), 0.0)
  let ln_x = result.unwrap(float.logarithm(float.max(x, 1.0e-300)), 0.0)
  half_ln_2pi +. { zm1 +. 0.5 } *. ln_t -. t +. ln_x
}

/// Log binomial coefficient `ln(C(n, k))`.
pub fn log_choose(n: Int, k: Int) -> Float {
  case k < 0 || k > n {
    True -> -1.0e300
    False ->
      log_gamma(int.to_float(n + 1))
      -. log_gamma(int.to_float(k + 1))
      -. log_gamma(int.to_float(n - k + 1))
  }
}

/// Exact hypergeometric probability of a 2x2 contingency table `[[a, b], [c, d]]`.
pub fn hypergeom_pmf(a: Int, b: Int, c: Int, d: Int) -> Float {
  let r1 = a + b
  let r2 = c + d
  let c1 = a + c
  let n = r1 + r2
  case n <= 0 || a < 0 || b < 0 || c < 0 || d < 0 {
    True -> 0.0
    False ->
      float.exponential(
        log_choose(r1, a) +. log_choose(r2, c) -. log_choose(n, c1),
      )
  }
}

/// Two-sided Fisher's exact test p-value for a 2x2 contingency table `[[a, b], [c, d]]`.
pub fn fisher_exact_p(a: Int, b: Int, c: Int, d: Int) -> Float {
  let r1 = a + b
  let r2 = c + d
  let c1 = a + c
  let n = r1 + r2
  case n <= 0 || a < 0 || b < 0 || c < 0 || d < 0 {
    True -> 1.0
    False -> {
      let p_obs = hypergeom_pmf(a, b, c, d)
      let x_min = int.max(0, r1 + c1 - n)
      let x_max = int.min(r1, c1)
      let p_sum =
        int.range(from: x_min, to: x_max + 1, with: 0.0, run: fn(acc, x) {
          let p = hypergeom_pmf(x, r1 - x, c1 - x, r2 - c1 + x)
          case p <=. p_obs *. 1.000000001 {
            True -> acc +. p
            False -> acc
          }
        })
      float.clamp(p_sum, min: 0.0, max: 1.0)
    }
  }
}

/// Pair co-occurrence lift: `P(A & B) / (P(A) * P(B)) = (n_ab * N) / (n_a * n_b)`.
/// Verified: `n_ab=30, n_a=60, n_b=60, N=200 -> 1.667`.
pub fn pair_lift(n_ab: Int, n_a: Int, n_b: Int, total_n: Int) -> Float {
  case n_a <= 0 || n_b <= 0 || total_n <= 0 {
    True -> 0.0
    False ->
      int.to_float(n_ab * total_n) /. { int.to_float(n_a) *. int.to_float(n_b) }
  }
}

/// Directional confidence `P(B | A) = n_ab / n_a`.
pub fn pair_confidence(n_ab: Int, n_a: Int) -> Float {
  case n_a <= 0 {
    True -> 0.0
    False -> int.to_float(n_ab) /. int.to_float(n_a)
  }
}

/// Pair co-occurrence summary combining lift, directional confidence, and
/// two-sided Fisher exact p-value.
pub type PairSynergy {
  PairSynergy(
    item_a: String,
    item_b: String,
    n_ab: Int,
    lift: Float,
    confidence_a_to_b: Float,
    confidence_b_to_a: Float,
    fisher_p: Float,
  )
}

pub fn compute_pair_synergy(
  item_a: String,
  item_b: String,
  n_ab: Int,
  n_a: Int,
  n_b: Int,
  total_n: Int,
) -> PairSynergy {
  let b = int.max(0, n_a - n_ab)
  let c = int.max(0, n_b - n_ab)
  let d = int.max(0, total_n - n_ab - b - c)
  PairSynergy(
    item_a:,
    item_b:,
    n_ab:,
    lift: pair_lift(n_ab, n_a, n_b, total_n),
    confidence_a_to_b: pair_confidence(n_ab, n_a),
    confidence_b_to_a: pair_confidence(n_ab, n_b),
    fisher_p: fisher_exact_p(n_ab, b, c, d),
  )
}

/// Within-carry conditional Necessity delta (T-136):
/// `avg_place(carry games WITHOUT item) - avg_place(carry games WITH item)`
/// paired with the 95% Wilson lower-bound Top-4 delta.
pub type NecessityStat {
  NecessityStat(
    item_id: String,
    with_n: Int,
    without_n: Int,
    necessity_delta: Float,
    top4_wilson_lb_delta: Float,
    meets_sample_gate: Bool,
  )
}

pub fn compute_necessity_stat(
  item_id: String,
  with_sum_place: Int,
  with_top4: Int,
  with_n: Int,
  without_sum_place: Int,
  without_top4: Int,
  without_n: Int,
) -> NecessityStat {
  let with_avg = case with_n > 0 {
    True -> int.to_float(with_sum_place) /. int.to_float(with_n)
    False -> lobby_prior_mean
  }
  let without_avg = case without_n > 0 {
    True -> int.to_float(without_sum_place) /. int.to_float(without_n)
    False -> lobby_prior_mean
  }
  let with_lb = wilson_interval(with_top4, with_n).0 *. 100.0
  let without_lb = wilson_interval(without_top4, without_n).0 *. 100.0
  NecessityStat(
    item_id:,
    with_n:,
    without_n:,
    necessity_delta: without_avg -. with_avg,
    top4_wilson_lb_delta: with_lb -. without_lb,
    meets_sample_gate: with_n >= necessity_min_sample
      && without_n >= necessity_min_sample,
  )
}

/// Shapley value decomposition for item trio (exact for `m <= 3`, deterministic
/// 16-permutation sampling for `m > 3`).
pub fn shapley_values(
  items: List(String),
  value_fn: fn(List(String)) -> Float,
) -> List(#(String, Float)) {
  let n = list.length(items)
  case n {
    0 -> []
    1 ->
      case items {
        [only] -> [#(only, value_fn([only]) -. value_fn([]))]
        _ -> []
      }
    _ -> {
      let perms = case n <= 3 {
        True -> all_permutations(items)
        False -> sample_16_permutations(items)
      }
      let p_count = int.to_float(int.max(1, list.length(perms)))
      let totals =
        list.fold(perms, [], fn(acc, perm) {
          let contribs = permutation_marginals(perm, [], value_fn([]), value_fn)
          accumulate_contribs(acc, contribs)
        })
      list.map(items, fn(id) {
        let sum = list.key_find(totals, id) |> result.unwrap(0.0)
        #(id, sum /. p_count)
      })
    }
  }
}

fn permutation_marginals(
  remaining: List(String),
  prefix: List(String),
  prev_val: Float,
  value_fn: fn(List(String)) -> Float,
) -> List(#(String, Float)) {
  case remaining {
    [] -> []
    [head, ..tail] -> {
      let next_prefix = list.append(prefix, [head])
      let next_val = value_fn(next_prefix)
      let marginal = next_val -. prev_val
      [
        #(head, marginal),
        ..permutation_marginals(tail, next_prefix, next_val, value_fn)
      ]
    }
  }
}

fn accumulate_contribs(
  acc: List(#(String, Float)),
  contribs: List(#(String, Float)),
) -> List(#(String, Float)) {
  list.fold(contribs, acc, fn(a, pair) {
    let #(id, delta) = pair
    let prev = list.key_find(a, id) |> result.unwrap(0.0)
    list.key_set(a, id, prev +. delta)
  })
}

fn all_permutations(xs: List(String)) -> List(List(String)) {
  case xs {
    [] -> [[]]
    _ ->
      list.flat_map(xs, fn(x) {
        let rest = list.filter(xs, fn(y) { y != x })
        list.map(all_permutations(rest), fn(p) { [x, ..p] })
      })
  }
}

fn sample_16_permutations(xs: List(String)) -> List(List(String)) {
  int.range(from: 0, to: 16, with: [], run: fn(acc, seed) {
    [deterministic_shuffle(xs, seed + 1), ..acc]
  })
}

fn deterministic_shuffle(xs: List(String), seed: Int) -> List(String) {
  let keyed =
    list.index_map(xs, fn(x, idx) {
      let h =
        { { idx + 1 } * 2_654_435_761 + seed * 1_103_515_245 } % 2_147_483_647
      #(h, x)
    })
  keyed
  |> list.sort(fn(a, b) { int.compare(a.0, b.0) })
  |> list.map(fn(pair) { pair.1 })
}

/// Substitutable item functional class label (T-136) so players can see when
/// two BiS items fill the same role (e.g. Mana Gen: Shojin / Blue Buff / Helm).
pub fn item_substitution_class(item_id: String) -> Option(String) {
  let lower = string.lowercase(item_id)
  case lower {
    "tft_item_spearofshojin"
    | "tft_item_bluebuff"
    | "tft_item_adaptivehelm"
    | "tft_item_leviathan" -> Some("Mana Gen")
    "tft_item_jeweledgauntlet"
    | "tft_item_rabadonsdeathcap"
    | "tft_item_archangelsstaff" -> Some("AP Burst")
    "tft_item_infinityedge"
    | "tft_item_deathblade"
    | "tft_item_madredsbloodrazor"
    | "tft_item_powergauntlet" -> Some("AD / Crit")
    "tft_item_guinsoosrageblade"
    | "tft_item_runaanshurricane"
    | "tft_item_rapidfirecannon" -> Some("Attack Speed")
    "tft_item_bloodthirster"
    | "tft_item_hextechgunblade"
    | "tft_item_titansresolve"
    | "tft_item_steraksgage" -> Some("Bruiser / Sustain")
    "tft_item_morellonomicon" | "tft_item_redbuff" -> Some("Anti-Heal")
    "tft_item_statikkshiv"
    | "tft_item_ionicspark"
    | "tft_item_lastwhisper"
    | "tft_item_spectralgauntlet" -> Some("Shred / Sunder")
    "tft_item_warmogsarmor"
    | "tft_item_gargoylestoneplate"
    | "tft_item_bramblevest"
    | "tft_item_dragonsclaw"
    | "tft_item_redemption"
    | "tft_item_nightharvester"
    | "tft_item_crownguard" -> Some("Frontline Tank")
    _ -> None
  }
}
