//// T-137: Board Strength, Cap Score, Comp Difficulty Index (DI), and
//// Contest & Shared-Pool Roll Math Toolkit.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/result

// --- Cap Score ---

/// Per-comp late-game cap metrics:
/// - `cap_place`: `E[place | comp, exit level >= 9]`
/// - `cap_p90`: 10th percentile placement (best 10% ceiling finish)
/// - `reach9`: `P(exit level >= 9)` in `[0.0, 1.0]`
pub type CapMetrics {
  CapMetrics(comp_id: String, cap_place: Float, cap_p90: Float, reach9: Float)
}

/// Computes `CapMetrics` from a comp's raw `(placement, exit_level)` game list.
pub fn summarize_cap_metrics(
  comp_id: String,
  games: List(#(Int, Int)),
) -> CapMetrics {
  let n = list.length(games)
  case n == 0 {
    True -> CapMetrics(comp_id:, cap_place: 4.5, cap_p90: 4.5, reach9: 0.0)
    False -> {
      let lv9_games = list.filter(games, fn(g) { g.1 >= 9 })
      let lv9_n = list.length(lv9_games)
      let reach9 = int.to_float(lv9_n) /. int.to_float(n)
      let cap_place = case lv9_n > 0 {
        True -> {
          let sum = list.fold(lv9_games, 0, fn(acc, g) { acc + g.0 })
          int.to_float(sum) /. int.to_float(lv9_n)
        }
        False -> {
          let sum = list.fold(games, 0, fn(acc, g) { acc + g.0 })
          int.to_float(sum) /. int.to_float(n)
        }
      }
      let placements =
        games
        |> list.map(fn(g) { int.to_float(g.0) })
        |> list.sort(float.compare)
      let cap_p90 = percentile_sorted(placements, 0.1)
      CapMetrics(comp_id:, cap_place:, cap_p90:, reach9:)
    }
  }
}

/// Linear-interpolated quantile on a pre-sorted ascending float list (`q in [0, 1]`).
pub fn percentile_sorted(sorted: List(Float), q: Float) -> Float {
  let n = list.length(sorted)
  case n {
    0 -> 4.5
    1 ->
      case sorted {
        [x] -> x
        _ -> 4.5
      }
    _ -> {
      let pos = float.clamp(q, min: 0.0, max: 1.0) *. int.to_float(n - 1)
      let lo_idx = float.truncate(float.floor(pos))
      let hi_idx = int.min(n - 1, lo_idx + 1)
      let frac = pos -. int.to_float(lo_idx)
      let lo_val = list_at(sorted, lo_idx, 4.5)
      let hi_val = list_at(sorted, hi_idx, lo_val)
      lo_val +. frac *. { hi_val -. lo_val }
    }
  }
}

fn list_at(xs: List(Float), idx: Int, fallback: Float) -> Float {
  xs
  |> list.drop(idx)
  |> list.first
  |> result.unwrap(fallback)
}

/// Composite Cap Score across a cohort of comps (T-137):
/// `0.5 * z(-cap_place) + 0.3 * z(-cap_p90) + 0.2 * z(reach9)`.
pub fn compute_cap_scores(metrics: List(CapMetrics)) -> Dict(String, Float) {
  case metrics {
    [] -> dict.new()
    _ -> {
      let neg_cap = list.map(metrics, fn(m) { 0.0 -. m.cap_place })
      let neg_p90 = list.map(metrics, fn(m) { 0.0 -. m.cap_p90 })
      let r9s = list.map(metrics, fn(m) { m.reach9 })
      let #(mc, sc) = mean_sd(neg_cap)
      let #(mp, sp) = mean_sd(neg_p90)
      let #(mr, sr) = mean_sd(r9s)
      list.fold(metrics, dict.new(), fn(acc, m) {
        let score =
          0.5
          *. z_score(0.0 -. m.cap_place, mc, sc)
          +. 0.3
          *. z_score(0.0 -. m.cap_p90, mp, sp)
          +. 0.2
          *. z_score(m.reach9, mr, sr)
        dict.insert(acc, m.comp_id, score)
      })
    }
  }
}

// --- Comp Difficulty Index (DI) ---

pub type DifficultyBand {
  DifficultyEasy
  DifficultyMedium
  DifficultyHard
}

pub fn difficulty_band_label(band: DifficultyBand) -> String {
  case band {
    DifficultyEasy -> "EASY"
    DifficultyMedium -> "MEDIUM"
    DifficultyHard -> "HARD"
  }
}

/// Raw inputs for the 5-component Comp Difficulty Index (T-137).
pub type DifficultyInput {
  DifficultyInput(
    comp_id: String,
    /// Placement gap between high-elo (Master+) and lower-elo players.
    skill_gap: Float,
    /// Placement sensitivity to hitting BiS items.
    item_dep: Float,
    /// Placement standard deviation (boom-or-bust volatility).
    place_sd: Float,
    /// Placement drag per additional contester in the lobby.
    contest_penalty: Float,
    /// Gold / rolling depth needed to stabilize (e.g. 3-star reroll depth).
    reroll_depth: Float,
  )
}

/// Output Difficulty Index (`DI = 50 + 10 * weighted_z`) with band and
/// 0..100 clamped component mini-bar scores.
pub type DifficultyRating {
  DifficultyRating(
    comp_id: String,
    di: Float,
    band: DifficultyBand,
    skill_gap_bar: Int,
    item_dep_bar: Int,
    place_sd_bar: Int,
    contest_bar: Int,
    reroll_bar: Int,
  )
}

/// Classifies DI into EASY (<40), MEDIUM (40..60), or HARD (>60).
pub fn classify_difficulty(di: Float) -> DifficultyBand {
  case di <. 40.0, di >. 60.0 {
    True, _ -> DifficultyEasy
    False, True -> DifficultyHard
    False, False -> DifficultyMedium
  }
}

/// Computes `DI = 50 + 10 * (0.30*z(skill_gap) + 0.25*z(item_dep) +
/// 0.20*z(place_sd) + 0.15*z(contest_penalty) + 0.10*z(reroll_depth))`
/// across a cohort of comps.
pub fn compute_difficulty_indices(
  inputs: List(DifficultyInput),
) -> Dict(String, DifficultyRating) {
  case inputs {
    [] -> dict.new()
    _ -> {
      let #(ms, ss) = mean_sd(list.map(inputs, fn(i) { i.skill_gap }))
      let #(mi, si) = mean_sd(list.map(inputs, fn(i) { i.item_dep }))
      let #(mp, sp) = mean_sd(list.map(inputs, fn(i) { i.place_sd }))
      let #(mc, sc) = mean_sd(list.map(inputs, fn(i) { i.contest_penalty }))
      let #(mr, sr) = mean_sd(list.map(inputs, fn(i) { i.reroll_depth }))

      list.fold(inputs, dict.new(), fn(acc, i) {
        let zs = z_score(i.skill_gap, ms, ss)
        let zi = z_score(i.item_dep, mi, si)
        let zp = z_score(i.place_sd, mp, sp)
        let zc = z_score(i.contest_penalty, mc, sc)
        let zr = z_score(i.reroll_depth, mr, sr)
        let di =
          50.0
          +. 10.0
          *. { 0.3 *. zs +. 0.25 *. zi +. 0.2 *. zp +. 0.15 *. zc +. 0.1 *. zr }
        dict.insert(
          acc,
          i.comp_id,
          DifficultyRating(
            comp_id: i.comp_id,
            di:,
            band: classify_difficulty(di),
            skill_gap_bar: z_to_bar(zs),
            item_dep_bar: z_to_bar(zi),
            place_sd_bar: z_to_bar(zp),
            contest_bar: z_to_bar(zc),
            reroll_bar: z_to_bar(zr),
          ),
        )
      })
    }
  }
}

fn z_to_bar(z: Float) -> Int {
  float.round(float.clamp(50.0 +. 20.0 *. z, min: 5.0, max: 100.0))
}

// --- Contest & Shared-Pool Roll Math Toolkit ---

/// Standard Set 19 shared champion pool size per distinct unit by cost tier.
pub fn pool_size_for_cost(cost: Int) -> Int {
  case cost {
    1 -> 30
    2 -> 25
    3 -> 18
    4 -> 10
    5 | 7 -> 9
    _ -> 10
  }
}

/// Expected number of copies of a specific champion seen per 5-slot shop
/// refresh given `pool_per_unit`, `distinct_units` in that cost tier,
/// `tier_odds` (per slot, e.g. `0.2667` or `0.25` for 4-costs at L8),
/// `target_taken` copies of this champion already out of the pool, and
/// `other_taken` copies of other champions of the same cost tier out of pool.
pub fn expected_copies_per_shop(
  pool_per_unit: Int,
  distinct_units: Int,
  tier_odds: Float,
  target_taken: Int,
  other_taken: Int,
) -> Float {
  let avail = int.max(0, pool_per_unit - target_taken)
  let total_pool =
    int.max(1, pool_per_unit * distinct_units - target_taken - other_taken)
  case avail <= 0 || tier_odds <=. 0.0 {
    True -> 0.0
    False ->
      5.0 *. tier_odds *. { int.to_float(avail) /. int.to_float(total_pool) }
  }
}

/// Probability of seeing at least 1 copy of the target champion in a single
/// 5-slot shop refresh (`1 - (1 - p_slot)^5`).
pub fn shop_hit_probability(
  pool_per_unit: Int,
  distinct_units: Int,
  tier_odds: Float,
  target_taken: Int,
  other_taken: Int,
) -> Float {
  let avail = int.max(0, pool_per_unit - target_taken)
  let total_pool =
    int.max(1, pool_per_unit * distinct_units - target_taken - other_taken)
  case avail <= 0 || tier_odds <=. 0.0 {
    True -> 0.0
    False -> {
      let p_slot =
        float.clamp(
          tier_odds *. { int.to_float(avail) /. int.to_float(total_pool) },
          min: 0.0,
          max: 1.0,
        )
      let miss = 1.0 -. p_slot
      let miss5 = miss *. miss *. miss *. miss *. miss
      1.0 -. miss5
    }
  }
}

/// Expected roll gold per single copy (`2.0 / expected_copies_per_shop`, since
/// each shop refresh costs 2 gold). Returns `0.0` if no copies remain in pool.
pub fn expected_gold_per_copy(
  pool_per_unit: Int,
  distinct_units: Int,
  tier_odds: Float,
  target_taken: Int,
  other_taken: Int,
) -> Float {
  let rate =
    expected_copies_per_shop(
      pool_per_unit,
      distinct_units,
      tier_odds,
      target_taken,
      other_taken,
    )
  case rate >. 0.0 {
    True -> 2.0 /. rate
    False -> 0.0
  }
}

/// Expected number of opponents contesting a line in an 8-player lobby:
/// `E[Binomial(7, pick_share)] = 7 * pick_share`.
pub fn expected_contesters(pick_share: Float) -> Float {
  7.0 *. float.clamp(pick_share, min: 0.0, max: 1.0)
}

/// Probability that at least one of the 7 opponents contests the line:
/// `1 - (1 - pick_share)^7`.
pub fn prob_at_least_one_contester(pick_share: Float) -> Float {
  let p = float.clamp(pick_share, min: 0.0, max: 1.0)
  let q = 1.0 -. p
  let q2 = q *. q
  let q4 = q2 *. q2
  let q7 = q4 *. q2 *. q
  1.0 -. q7
}

fn mean_sd(xs: List(Float)) -> #(Float, Float) {
  let n = list.length(xs)
  case n == 0 {
    True -> #(0.0, 1.0)
    False -> {
      let nf = int.to_float(n)
      let mean = list.fold(xs, 0.0, fn(a, x) { a +. x }) /. nf
      let var =
        list.fold(xs, 0.0, fn(a, x) {
          let d = x -. mean
          a +. d *. d
        })
        /. nf
      let sd = result.unwrap(float.square_root(var), 1.0)
      #(mean, case sd <. 1.0e-9 {
        True -> 1.0
        False -> sd
      })
    }
  }
}

fn z_score(x: Float, mean: Float, sd: Float) -> Float {
  { x -. mean } /. sd
}
