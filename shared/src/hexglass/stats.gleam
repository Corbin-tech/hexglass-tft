import gleam/float
import gleam/int
import gleam/list
import gleam/result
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
