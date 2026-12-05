//// T-135: Same-Lobby Plackett-Luce Comp Ratings (Hunter 2004 MM),
//// Empirical Bayes 2.0 (k_hat_0, play-rate-weighted grand mean, beta-binomial
//// rate shrinkage, patch power-prior), Composite TierScore, and Top-4 Share.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/order
import gleam/result
import gleam/string
import hexglass/domain.{type CompTier, TierA, TierB, TierC, TierS}
import hexglass/stats

/// Elo scale factor: 400 / ln(10) ≈ 173.71779276130073.
pub const elo_scale = 173.71779276130073

/// Center rating for geometric-mean pi = 1.0.
pub const elo_base = 1500.0

/// Default patch carry-over power-prior discount (δ = 0.5).
pub const default_power_prior_delta = 0.5

/// One entity's converged Plackett-Luce strength and Elo-scaled rating.
pub type PlRating {
  PlRating(entity_id: String, pi: Float, elo: Float)
}

/// Converts a positive Plackett-Luce strength parameter `pi` to Elo scale:
/// `1500 + (400 / ln 10) * ln(pi)`.
pub fn elo_from_pi(pi: Float) -> Float {
  let safe_pi = float.max(pi, 1.0e-12)
  case float.logarithm(safe_pi) {
    Ok(ln_pi) -> elo_base +. elo_scale *. ln_pi
    Error(_) -> elo_base
  }
}

/// Fits a Plackett-Luce model over full lobby finishing orders using Hunter's
/// (2004) Minorization-Maximization (MM) algorithm.
///
/// Each element of `lobbies` is an ordered list `[first_place, ..., last_place]`
/// of entity IDs that competed in the same lobby. `iterations` is typically
/// 50–100. A tiny symmetric Gamma prior (`prior_eps`) keeps undefeated or
/// winless entities finite while converging to the exact MLE on connected
/// comparison graphs. Strengths `pi` are normalized to geometric mean 1.0.
pub fn fit_plackett_luce(
  lobbies: List(List(String)),
  iterations: Int,
) -> List(PlRating) {
  fit_plackett_luce_with_prior(lobbies, iterations, 1.0e-4)
}

pub fn fit_plackett_luce_with_prior(
  lobbies: List(List(String)),
  iterations: Int,
  prior_eps: Float,
) -> List(PlRating) {
  let valid_lobbies = list.filter(lobbies, fn(l) { list.length(l) >= 2 })
  let entities =
    valid_lobbies
    |> list.flatten
    |> list.unique
    |> list.sort(by: string.compare)

  case entities {
    [] -> []
    _ -> {
      // Precompute win counts w_i: in Plackett-Luce every placement except the
      // last in a lobby is a stage "win" over the remaining set.
      let wins =
        list.fold(valid_lobbies, dict.new(), fn(acc, lobby) {
          let non_last = list.take(lobby, list.length(lobby) - 1)
          list.fold(non_last, acc, fn(d, id) {
            let prev = dict.get(d, id) |> result.unwrap(0.0)
            dict.insert(d, id, prev +. 1.0)
          })
        })

      let init_pi =
        list.fold(entities, dict.new(), fn(acc, id) {
          dict.insert(acc, id, 1.0)
        })

      let final_pi =
        mm_loop(valid_lobbies, entities, wins, init_pi, prior_eps, iterations)

      entities
      |> list.map(fn(id) {
        let pi = dict.get(final_pi, id) |> result.unwrap(1.0)
        PlRating(entity_id: id, pi:, elo: elo_from_pi(pi))
      })
      |> list.sort(fn(a, b) {
        case float.compare(b.pi, a.pi) {
          order.Eq -> string.compare(a.entity_id, b.entity_id)
          other -> other
        }
      })
    }
  }
}

fn mm_loop(
  lobbies: List(List(String)),
  entities: List(String),
  wins: Dict(String, Float),
  pis: Dict(String, Float),
  prior_eps: Float,
  remaining: Int,
) -> Dict(String, Float) {
  case remaining <= 0 {
    True -> normalize_geomean(entities, pis)
    False -> {
      let denoms = accumulate_mm_denoms(lobbies, pis)
      let updated =
        list.fold(entities, dict.new(), fn(acc, id) {
          let w = dict.get(wins, id) |> result.unwrap(0.0)
          let d = dict.get(denoms, id) |> result.unwrap(0.0)
          let next_pi = { w +. prior_eps } /. { d +. prior_eps }
          dict.insert(acc, id, float.max(next_pi, 1.0e-12))
        })
      let normalized = normalize_geomean(entities, updated)
      mm_loop(lobbies, entities, wins, normalized, prior_eps, remaining - 1)
    }
  }
}

fn accumulate_mm_denoms(
  lobbies: List(List(String)),
  pis: Dict(String, Float),
) -> Dict(String, Float) {
  list.fold(lobbies, dict.new(), fn(acc, lobby) {
    accumulate_lobby_stages(lobby, pis, acc)
  })
}

fn accumulate_lobby_stages(
  remaining: List(String),
  pis: Dict(String, Float),
  acc: Dict(String, Float),
) -> Dict(String, Float) {
  case remaining {
    [] | [_] -> acc
    [_, ..rest] -> {
      let stage_sum =
        list.fold(remaining, 0.0, fn(s, id) {
          s +. { dict.get(pis, id) |> result.unwrap(1.0) }
        })
      let inv = case stage_sum >. 0.0 {
        True -> 1.0 /. stage_sum
        False -> 0.0
      }
      let next_acc =
        list.fold(remaining, acc, fn(d, id) {
          let prev = dict.get(d, id) |> result.unwrap(0.0)
          dict.insert(d, id, prev +. inv)
        })
      accumulate_lobby_stages(rest, pis, next_acc)
    }
  }
}

fn normalize_geomean(
  entities: List(String),
  pis: Dict(String, Float),
) -> Dict(String, Float) {
  let n = list.length(entities)
  case n == 0 {
    True -> pis
    False -> {
      let sum_ln =
        list.fold(entities, 0.0, fn(acc, id) {
          let pi = dict.get(pis, id) |> result.unwrap(1.0)
          acc +. result.unwrap(float.logarithm(float.max(pi, 1.0e-12)), 0.0)
        })
      let mean_ln = sum_ln /. int.to_float(n)
      let scale = float.exponential(0.0 -. mean_ln)
      list.fold(entities, dict.new(), fn(acc, id) {
        let pi = dict.get(pis, id) |> result.unwrap(1.0)
        dict.insert(acc, id, pi *. scale)
      })
    }
  }
}

/// Exact Plackett-Luce log-likelihood for a set of lobbies under parameter map
/// `pis` (used to verify MM convergence against brute-force grid search).
pub fn plackett_luce_log_likelihood(
  lobbies: List(List(String)),
  pis: Dict(String, Float),
) -> Float {
  list.fold(lobbies, 0.0, fn(acc, lobby) {
    acc +. lobby_log_likelihood(lobby, pis, 0.0)
  })
}

fn lobby_log_likelihood(
  remaining: List(String),
  pis: Dict(String, Float),
  acc: Float,
) -> Float {
  case remaining {
    [] | [_] -> acc
    [winner, ..rest] -> {
      let w_pi = dict.get(pis, winner) |> result.unwrap(1.0)
      let denom =
        list.fold(remaining, 0.0, fn(s, id) {
          s +. { dict.get(pis, id) |> result.unwrap(1.0) }
        })
      let term = case w_pi >. 0.0 && denom >. 0.0 {
        True -> result.unwrap(float.logarithm(w_pi /. denom), 0.0)
        False -> -1.0e9
      }
      lobby_log_likelihood(rest, pis, acc +. term)
    }
  }
}

// --- Empirical Bayes 2.0 ---

/// Play-rate-weighted grand mean `μ̂ = sum(n_i * mean_i) / sum(n_i)`.
pub fn play_rate_weighted_mean(samples: List(#(Float, Int))) -> Float {
  let #(num, den) =
    list.fold(samples, #(0.0, 0), fn(acc, s) {
      let #(mean, n) = s
      case n > 0 {
        True -> #(acc.0 +. mean *. int.to_float(n), acc.1 + n)
        False -> acc
      }
    })
  case den > 0 {
    True -> num /. int.to_float(den)
    False -> stats.lobby_prior_mean
  }
}

/// Empirical Bayes 2.0 prior weight `k̂₀ = σ̂² / τ̂²` estimated by method of
/// moments from per-entity `(mean, within_variance, n)` tuples. Clamped to
/// `[2.0, 50.0]` so degenerate cohorts fall back gracefully.
pub fn estimate_eb_prior_weight(entities: List(#(Float, Float, Int))) -> Float {
  let valid = list.filter(entities, fn(e) { e.2 >= 2 })
  let k = list.length(valid)
  case k < 2 {
    True -> stats.default_prior_weight
    False -> {
      let mu = play_rate_weighted_mean(list.map(valid, fn(e) { #(e.0, e.2) }))
      let #(sigma_num, sigma_den) =
        list.fold(valid, #(0.0, 0), fn(acc, e) {
          let df = e.2 - 1
          #(acc.0 +. e.1 *. int.to_float(df), acc.1 + df)
        })
      let sigma_sq = case sigma_den > 0 {
        True -> sigma_num /. int.to_float(sigma_den)
        False -> stats.uniform_lobby_variance
      }
      let total_n = list.fold(valid, 0, fn(acc, e) { acc + e.2 })
      let total_n_f = int.to_float(total_n)
      let weighted_ss =
        list.fold(valid, 0.0, fn(acc, e) {
          let diff = e.0 -. mu
          acc +. int.to_float(e.2) *. diff *. diff
        })
      let sum_n_sq =
        list.fold(valid, 0.0, fn(acc, e) {
          let nf = int.to_float(e.2)
          acc +. nf *. nf
        })
      let c = total_n_f -. sum_n_sq /. total_n_f
      let tau_sq = case c >. 0.0 {
        True ->
          float.max(
            0.0,
            { weighted_ss -. int.to_float(k - 1) *. sigma_sq } /. c,
          )
        False -> 0.0
      }
      case tau_sq <=. 1.0e-6 {
        True -> 50.0
        False -> float.clamp(sigma_sq /. tau_sq, min: 2.0, max: 50.0)
      }
    }
  }
}

/// Beta-binomial shrinkage for a binary rate `k / n` toward `prior_rate`
/// (in `[0.0, 1.0]`) with prior pseudo-count `prior_strength`, returned as a
/// percentage in `[0.0, 100.0]`.
pub fn beta_binomial_shrink_pct(
  k: Int,
  n: Int,
  prior_rate: Float,
  prior_strength: Float,
) -> Float {
  let alpha = prior_rate *. prior_strength
  let denom = int.to_float(n) +. prior_strength
  case denom >. 0.0 {
    True -> { int.to_float(k) +. alpha } /. denom *. 100.0
    False -> prior_rate *. 100.0
  }
}

/// Patch power-prior carry-over: combines previous-patch sufficient statistics
/// discounted by `delta` (typically `0.5`) with current-patch data, returning
/// `#(effective_mean, effective_n)`.
pub fn power_prior_combine(
  prev_sum: Float,
  prev_n: Int,
  curr_sum: Float,
  curr_n: Int,
  delta: Float,
) -> #(Float, Float) {
  let d = float.clamp(delta, min: 0.0, max: 1.0)
  let eff_sum = curr_sum +. d *. prev_sum
  let eff_n = int.to_float(curr_n) +. d *. int.to_float(prev_n)
  case eff_n >. 0.0 {
    True -> #(eff_sum /. eff_n, eff_n)
    False -> #(stats.lobby_prior_mean, 0.0)
  }
}

// --- Composite TierScore & Top-4 Share ---

pub type CompTierInput {
  CompTierInput(
    comp_id: String,
    sample_size: Int,
    shrunk_place: Float,
    top4_rate: Float,
    win_rate: Float,
  )
}

/// Composite TierScore (T-135):
/// `0.60 * z(-shrunk_place) + 0.25 * z(top4_wilson_lb) + 0.15 * z(win_wilson_lb)`
/// across a cohort of comps.
pub fn compute_tier_scores(comps: List(CompTierInput)) -> Dict(String, Float) {
  case comps {
    [] -> dict.new()
    _ -> {
      let neg_places = list.map(comps, fn(c) { 0.0 -. c.shrunk_place })
      let top4_lbs =
        list.map(comps, fn(c) {
          stats.wilson_lower_pct(c.top4_rate, c.sample_size)
        })
      let win_lbs =
        list.map(comps, fn(c) {
          stats.wilson_lower_pct(c.win_rate, c.sample_size)
        })

      let #(mp, sp) = mean_sd(neg_places)
      let #(mt, st) = mean_sd(top4_lbs)
      let #(mw, sw) = mean_sd(win_lbs)

      list.fold(comps, dict.new(), fn(acc, c) {
        let z_p = z_score(0.0 -. c.shrunk_place, mp, sp)
        let z_t =
          z_score(stats.wilson_lower_pct(c.top4_rate, c.sample_size), mt, st)
        let z_w =
          z_score(stats.wilson_lower_pct(c.win_rate, c.sample_size), mw, sw)
        let score = 0.6 *. z_p +. 0.25 *. z_t +. 0.15 *. z_w
        dict.insert(acc, c.comp_id, score)
      })
    }
  }
}

/// Fixed-cutoff tier assignment from composite TierScore, preserving the T-094
/// minimum sample floor (`n >= 20` for S/A, `n < 3` -> C).
pub fn tier_from_score(score: Float, sample_size: Int) -> CompTier {
  case sample_size < 3 {
    True -> TierC
    False -> {
      let can_rank_high = sample_size >= 20
      case can_rank_high && score >=. 0.75 {
        True -> TierS
        False ->
          case can_rank_high && score >=. 0.1 {
            True -> TierA
            False ->
              case score >=. -0.5 {
                True -> TierB
                False -> TierC
              }
          }
      }
    }
  }
}

/// Popularity-adjusted Top-4 Share (% of all Top-4 finishes in the cohort
/// captured by this comp): `play_rate * (top4_rate / 50.0)`.
pub fn top4_share_pct(play_rate_pct: Float, top4_rate_pct: Float) -> Float {
  play_rate_pct *. { top4_rate_pct /. 50.0 }
}

/// Flags `"contested"` when a comp's popularity-adjusted Top-4 Share and raw
/// avg placement disagree: heavily played (`play_rate >= 12%`) with solid
/// Top-4 Share (`top4_share >= play_rate * 0.95`) despite a mediocre raw avg
/// placement (`avg_place >= 4.25`), indicating mirror-matchup drag.
pub fn is_contested_disagreement(
  avg_place: Float,
  play_rate_pct: Float,
  top4_rate_pct: Float,
) -> Bool {
  let share = top4_share_pct(play_rate_pct, top4_rate_pct)
  play_rate_pct >=. 12.0
  && avg_place >=. 4.25
  && share >=. play_rate_pct *. 0.95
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
