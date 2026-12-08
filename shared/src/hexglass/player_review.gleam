import gleam/float
import gleam/int
import gleam/list
import gleam/order
import gleam/set
import gleam/string
import hexglass/domain.{type MatchHistoryEntry, type MatchHistoryUnit}

pub type ClimbPoint {
  ClimbPoint(
    game_index: Int,
    match_id: String,
    placement: Int,
    lp_delta: Int,
    cumulative_lp: Int,
  )
}

pub type ReviewAxis {
  ReviewAxis(label: String, grade: String, score: Int, detail: String)
}

pub type PlayedUnitStat {
  PlayedUnitStat(
    unit_id: String,
    name: String,
    cost: Int,
    games: Int,
    avg_place: Float,
    top4_rate: Float,
    win_rate: Float,
  )
}

pub type PlayedTraitStat {
  PlayedTraitStat(name: String, games: Int, avg_place: Float, top4_rate: Float)
}

pub type PlayerReview {
  PlayerReview(
    overall_grade: String,
    axes: List(ReviewAxis),
    climb: List(ClimbPoint),
    top_units: List(PlayedUnitStat),
    top_traits: List(PlayedTraitStat),
  )
}

/// T-146: the number of review axes. UI copy uses `axis_label` so the
/// loading text, card header and Field Manual CTA always agree.
pub const axis_count = 6

pub fn axis_label() -> String {
  int.to_string(axis_count) <> "-AXIS"
}

/// Computes Hexglass 6-axis grades (Economy w/ interest breakpoints, Items w/
/// Sunder/Shred + Anti-Heal + BiS carry fit, Flex, Execution, Consistency,
/// Tempo w/ 3-2/4-2/5-2 level breakpoints), LP climb curve, and top units/traits.
pub fn analyze(
  matches: List(MatchHistoryEntry),
  current_lp: Int,
) -> PlayerReview {
  let climb = build_climb_curve(matches, current_lp)
  let axes = build_review_axes(matches)
  let overall_grade = compute_overall_grade(axes)
  let top_units = aggregate_units(matches) |> list.take(8)
  let top_traits = aggregate_traits(matches) |> list.take(6)
  PlayerReview(overall_grade:, axes:, climb:, top_units:, top_traits:)
}

pub fn lp_delta_for_placement(placement: Int) -> Int {
  case placement {
    1 -> 42
    2 -> 30
    3 -> 18
    4 -> 10
    5 -> -10
    6 -> -22
    7 -> -34
    _ -> -46
  }
}

pub fn unit_gold_value(u: MatchHistoryUnit) -> Int {
  let mult = case u.star_level {
    3 -> 9
    2 -> 3
    _ -> 1
  }
  int.max(1, u.cost) * mult
}

pub fn board_gold_value(units: List(MatchHistoryUnit)) -> Int {
  list.fold(units, 0, fn(acc, u) { acc + unit_gold_value(u) })
}

pub fn is_anti_heal_item(item_name: String) -> Bool {
  let lower = string.lowercase(item_name)
  string.contains(lower, "morello")
  || string.contains(lower, "sunfire")
  || string.contains(lower, "redbuff")
  || string.contains(lower, "red buff")
}

pub fn is_shred_or_sunder_item(item_name: String) -> Bool {
  let lower = string.lowercase(item_name)
  string.contains(lower, "lastwhisper")
  || string.contains(lower, "last whisper")
  || string.contains(lower, "evenshroud")
  || string.contains(lower, "spectralgauntlet")
  || string.contains(lower, "ionicspark")
  || string.contains(lower, "ionic spark")
  || string.contains(lower, "statikk")
}

fn match_has_anti_heal(m: MatchHistoryEntry) -> Bool {
  list.any(m.units, fn(u) { list.any(u.items, is_anti_heal_item) })
}

fn match_has_shred_sunder(m: MatchHistoryEntry) -> Bool {
  list.any(m.units, fn(u) { list.any(u.items, is_shred_or_sunder_item) })
}

fn match_has_full_carry(m: MatchHistoryEntry) -> Bool {
  list.any(m.units, fn(u) { list.length(u.items) >= 3 && u.star_level >= 2 })
}

fn build_climb_curve(
  matches: List(MatchHistoryEntry),
  current_lp: Int,
) -> List(ClimbPoint) {
  let chronological = list.reverse(matches)
  let total_delta =
    list.fold(chronological, 0, fn(acc, m) {
      acc + lp_delta_for_placement(m.placement)
    })
  let start_lp = int.max(0, current_lp - total_delta)

  let #(_, points_rev) =
    list.index_fold(chronological, #(start_lp, []), fn(state, m, idx) {
      let #(running_lp, acc) = state
      let delta = lp_delta_for_placement(m.placement)
      let next_lp = int.max(0, running_lp + delta)
      let pt =
        ClimbPoint(
          game_index: idx + 1,
          match_id: m.match_id,
          placement: m.placement,
          lp_delta: delta,
          cumulative_lp: next_lp,
        )
      #(next_lp, [pt, ..acc])
    })

  list.reverse(points_rev)
}

fn build_review_axes(matches: List(MatchHistoryEntry)) -> List(ReviewAxis) {
  let n = list.length(matches)
  case n {
    0 -> [
      ReviewAxis("ECONOMY", "C", 50, "No games yet"),
      ReviewAxis("ITEMS", "C", 50, "No games yet"),
      ReviewAxis("FLEX", "C", 50, "No games yet"),
      ReviewAxis("EXECUTION", "C", 50, "No games yet"),
      ReviewAxis("CONSISTENCY", "C", 50, "No games yet"),
      ReviewAxis("TEMPO", "C", 50, "No games yet"),
    ]
    _ -> {
      let n_f = int.to_float(n)

      // 1. Economy: interest-breakpoint discipline (10g-50g cap -> high board gold + 4g/5g/7g reach)
      let total_board_gold =
        list.fold(matches, 0, fn(acc, m) { acc + board_gold_value(m.units) })
      let avg_board_gold = total_board_gold / n
      let high_econ_games =
        list.count(matches, fn(m) {
          board_gold_value(m.units) >= 48
          || list.count(m.units, fn(u) { u.cost >= 4 }) >= 3
        })
      let econ_pct = int.to_float(high_econ_games) *. 100.0 /. n_f
      let econ_score =
        clamp_score(round_to_int(
          int.to_float(avg_board_gold) *. 0.75 +. econ_pct *. 0.4 +. 15.0,
        ))

      // 2. Items: Anti-Heal + Shred/Sunder coverage + 3-item carry BiS discipline
      let anti_heal_games = list.count(matches, match_has_anti_heal)
      let shred_games = list.count(matches, match_has_shred_sunder)
      let full_carry_games = list.count(matches, match_has_full_carry)
      let anti_pct = int.to_float(anti_heal_games) *. 100.0 /. n_f
      let shred_pct = int.to_float(shred_games) *. 100.0 /. n_f
      let carry_pct = int.to_float(full_carry_games) *. 100.0 /. n_f
      let items_score =
        clamp_score(round_to_int(
          carry_pct *. 0.45 +. shred_pct *. 0.25 +. anti_pct *. 0.2 +. 12.0,
        ))

      // 3. Flex: distinct primary traits across recent games
      let distinct_primaries =
        matches
        |> list.filter_map(fn(m) {
          case m.traits {
            [first, ..] -> Ok(first.name)
            [] -> Error(Nil)
          }
        })
        |> list.unique
        |> list.length
      let flex_ratio = int.to_float(distinct_primaries) /. float.min(n_f, 5.0)
      let flex_score = clamp_score(round_to_int(flex_ratio *. 70.0 +. 25.0))

      // 4. Execution: top-4 and 1st-place conversion
      let top4_count = list.count(matches, fn(m) { m.placement <= 4 })
      let win_count = list.count(matches, fn(m) { m.placement == 1 })
      let top4_pct = int.to_float(top4_count) *. 100.0 /. n_f
      let win_pct = int.to_float(win_count) *. 100.0 /. n_f
      let exec_score =
        clamp_score(round_to_int(top4_pct *. 0.75 +. win_pct *. 0.65 +. 10.0))

      // 5. Consistency: avoiding 7th/8th bot-2 finishes
      let bot2_count = list.count(matches, fn(m) { m.placement >= 7 })
      let bot2_pct = int.to_float(bot2_count) *. 100.0 /. n_f
      let cons_score = clamp_score(round_to_int(94.0 -. bot2_pct *. 1.4))

      // 6. Tempo: stage level & board-strength breakpoints (4-2 L8 / 5-2 L9 reach + 2*+ density)
      let lvl8_games = list.count(matches, fn(m) { list.length(m.units) >= 8 })
      let upgraded_units =
        list.fold(matches, 0, fn(acc, m) {
          acc + list.count(m.units, fn(u) { u.star_level >= 2 })
        })
      let lvl8_pct = int.to_float(lvl8_games) *. 100.0 /. n_f
      let avg_upgraded = int.to_float(upgraded_units) /. n_f
      let tempo_score =
        clamp_score(round_to_int(
          lvl8_pct *. 0.45 +. avg_upgraded *. 6.5 +. 20.0,
        ))

      [
        ReviewAxis(
          "ECONOMY",
          score_to_grade(econ_score),
          econ_score,
          "avg "
            <> int.to_string(avg_board_gold)
            <> "g board · "
            <> int.to_string(high_econ_games)
            <> "/"
            <> int.to_string(n)
            <> " hit 50g econ cap",
        ),
        ReviewAxis(
          "ITEMS",
          score_to_grade(items_score),
          items_score,
          int.to_string(shred_games)
            <> "/"
            <> int.to_string(n)
            <> " Shred/Sunder · "
            <> int.to_string(anti_heal_games)
            <> "/"
            <> int.to_string(n)
            <> " Anti-Heal",
        ),
        ReviewAxis(
          "FLEX",
          score_to_grade(flex_score),
          flex_score,
          int.to_string(distinct_primaries) <> " distinct primary lines",
        ),
        ReviewAxis(
          "EXECUTION",
          score_to_grade(exec_score),
          exec_score,
          int.to_string(top4_count)
            <> "/"
            <> int.to_string(n)
            <> " Top 4 · "
            <> int.to_string(win_count)
            <> " Wins",
        ),
        ReviewAxis(
          "CONSISTENCY",
          score_to_grade(cons_score),
          cons_score,
          int.to_string(bot2_count) <> " bot-2 finishes",
        ),
        ReviewAxis(
          "TEMPO",
          score_to_grade(tempo_score),
          tempo_score,
          int.to_string(lvl8_games)
            <> "/"
            <> int.to_string(n)
            <> " hit Lvl 8+ (4-2) · "
            <> int.to_string(upgraded_units)
            <> " 2*+ units",
        ),
      ]
    }
  }
}

fn aggregate_units(matches: List(MatchHistoryEntry)) -> List(PlayedUnitStat) {
  let rows =
    list.flat_map(matches, fn(m) {
      let #(_, rows) =
        list.fold(m.units, #(set.new(), []), fn(acc, u) {
          let #(seen, rows) = acc
          case set.contains(seen, u.unit_id) {
            True -> acc
            False -> #(set.insert(seen, u.unit_id), [
              #(u.unit_id, u.name, u.cost, m.placement),
              ..rows
            ])
          }
        })
      list.reverse(rows)
    })

  let unit_ids =
    rows
    |> list.map(fn(r) { r.0 })
    |> list.unique

  unit_ids
  |> list.filter_map(fn(uid) {
    let group = list.filter(rows, fn(r) { r.0 == uid })
    case group {
      [] -> Error(Nil)
      [#(_, name, cost, _), ..] -> {
        let games = list.length(group)
        let games_f = int.to_float(games)
        let sum_place = list.fold(group, 0, fn(acc, r) { acc + r.3 })
        let top4 = list.count(group, fn(r) { r.3 <= 4 })
        let wins = list.count(group, fn(r) { r.3 == 1 })
        Ok(PlayedUnitStat(
          unit_id: uid,
          name:,
          cost:,
          games:,
          avg_place: int.to_float(sum_place) /. games_f,
          top4_rate: int.to_float(top4) *. 100.0 /. games_f,
          win_rate: int.to_float(wins) *. 100.0 /. games_f,
        ))
      }
    }
  })
  |> list.sort(fn(a, b) {
    case int.compare(b.games, a.games) {
      order.Eq -> float.compare(a.avg_place, b.avg_place)
      other -> other
    }
  })
}

fn aggregate_traits(matches: List(MatchHistoryEntry)) -> List(PlayedTraitStat) {
  let rows =
    list.flat_map(matches, fn(m) {
      list.map(m.traits, fn(t) { #(t.name, m.placement) })
    })

  let names =
    rows
    |> list.map(fn(r) { r.0 })
    |> list.unique

  names
  |> list.filter_map(fn(tname) {
    let group = list.filter(rows, fn(r) { r.0 == tname })
    case group {
      [] -> Error(Nil)
      _ -> {
        let games = list.length(group)
        let games_f = int.to_float(games)
        let sum_place = list.fold(group, 0, fn(acc, r) { acc + r.1 })
        let top4 = list.count(group, fn(r) { r.1 <= 4 })
        Ok(PlayedTraitStat(
          name: tname,
          games:,
          avg_place: int.to_float(sum_place) /. games_f,
          top4_rate: int.to_float(top4) *. 100.0 /. games_f,
        ))
      }
    }
  })
  |> list.sort(fn(a, b) {
    case int.compare(b.games, a.games) {
      order.Eq -> float.compare(a.avg_place, b.avg_place)
      other -> other
    }
  })
}

fn compute_overall_grade(axes: List(ReviewAxis)) -> String {
  case axes {
    [] -> "C"
    _ -> {
      let total = list.fold(axes, 0, fn(acc, a) { acc + a.score })
      score_to_grade(total / list.length(axes))
    }
  }
}

pub fn score_to_grade(score: Int) -> String {
  case score {
    s if s >= 85 -> "S"
    s if s >= 70 -> "A"
    s if s >= 55 -> "B"
    s if s >= 40 -> "C"
    _ -> "D"
  }
}

fn clamp_score(v: Int) -> Int {
  int.max(10, int.min(99, v))
}

fn round_to_int(v: Float) -> Int {
  float.round(v)
}
