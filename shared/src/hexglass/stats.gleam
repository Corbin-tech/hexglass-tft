import gleam/int
import hexglass/domain.{type CompTier, TierA, TierB, TierC, TierS}

/// Default TFT average placement prior across an 8-player lobby.
pub const lobby_prior_mean = 4.5

/// Default Empirical Bayes pseudo-sample weight (m = 10 games).
pub const default_prior_weight = 10.0

/// Placement delta: negative is GOOD (e.g. -0.45 means 0.45 places higher than baseline).
pub fn placement_delta(subset_avg: Float, baseline_avg: Float) -> Float {
  subset_avg -. baseline_avg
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
  case sample_size < 3 {
    True -> TierC
    False ->
      case shrunk_place <=. 3.85 && top4_rate >=. 60.0 {
        True -> TierS
        False ->
          case shrunk_place <=. 4.25 && top4_rate >=. 50.0 {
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
