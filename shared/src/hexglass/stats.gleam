import gleam/float
import gleam/int
import gleam/result
import hexglass/domain.{type CompTier, TierA, TierB, TierC, TierS}

/// Default TFT average placement prior across an 8-player lobby.
pub const lobby_prior_mean = 4.5

/// Default Empirical Bayes pseudo-sample weight (m = 10 games).
pub const default_prior_weight = 10.0

/// Variance of a discrete uniform 1..8 TFT placement distribution: (8^2 - 1)/12 = 5.25.
pub const uniform_lobby_variance = 5.25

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

/// Pick-when-offered conversion rate for local augment tracking.
pub fn offered_pick_rate(times_picked: Int, times_offered: Int) -> Float {
  rate_pct(times_picked, times_offered)
}

/// Sample-size reliability threshold used by UI dimming.
pub fn is_low_sample(sample_size: Int) -> Bool {
  sample_size < 50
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
