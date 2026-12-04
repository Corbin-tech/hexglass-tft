//// T-152: post-game match recap. Everything here is computed after the game
//// from the stored Match-v1 board (Hard Invariant #1: no live scouting and
//// no in-game prescriptions). Each leak says whether it is an exact RULE on
//// the final board or a HEURISTIC (for example, level estimated from board
//// size), and its detail names the counts it is based on.

import gleam/int
import gleam/list
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{type MatchHistoryEntry, type MatchHistoryUnit}
import hexglass/set19_catalog

pub type LeakKind {
  /// An exact fact about the final board.
  RuleLeak
  /// An inference that can be wrong (shown with a HEURISTIC tag).
  HeuristicLeak
}

pub type Leak {
  Leak(kind: LeakKind, title: String, detail: String)
}

pub type MatchRecap {
  MatchRecap(
    match_id: String,
    placement: Int,
    units: List(MatchHistoryUnit),
    /// Active traits as (display name, tier level), highest tier first.
    active_traits: List(#(String, Int)),
    leaks: List(Leak),
  )
}

/// The recap of the newest match in a profile's history, if there is one.
pub fn latest(matches: List(MatchHistoryEntry)) -> Result(MatchRecap, Nil) {
  matches
  |> list.sort(fn(a, b) { int.compare(b.played_at, a.played_at) })
  |> list.first
  |> result_map(recap)
}

fn result_map(r: Result(a, Nil), f: fn(a) -> b) -> Result(b, Nil) {
  case r {
    Ok(v) -> Ok(f(v))
    Error(_) -> Error(Nil)
  }
}

pub fn recap(entry: MatchHistoryEntry) -> MatchRecap {
  let active_traits =
    entry.traits
    |> list.filter(fn(t) { t.tier_level > 0 })
    |> list.map(fn(t) {
      #(set19_catalog.trait_display_name(t.name), t.tier_level)
    })
    |> list.sort(fn(a, b) { int.compare(b.1, a.1) })
  MatchRecap(
    match_id: entry.match_id,
    placement: entry.placement,
    units: entry.units,
    active_traits:,
    leaks: list.flatten([
      unlevelled_carry(entry.units),
      items_on_cheap_units(entry.units),
      one_short_traits(entry.units),
      small_final_board(entry),
    ]),
  )
}

/// RULE: the unit holding the most items (2 or more) finished 1-star.
pub fn unlevelled_carry(units: List(MatchHistoryUnit)) -> List(Leak) {
  let carry =
    units
    |> list.filter(fn(u) { list.length(u.items) >= 2 })
    |> list.sort(fn(a, b) {
      int.compare(list.length(b.items), list.length(a.items))
    })
    |> list.first
  case carry {
    Ok(u) if u.star_level <= 1 -> [
      Leak(
        RuleLeak,
        "Main carry " <> u.name <> " ended 1★",
        u.name
          <> " held "
          <> int.to_string(list.length(u.items))
          <> " items but finished 1-star.",
      ),
    ]
    _ -> []
  }
}

/// HEURISTIC: 2-star 4/5-costs hold no items while 1/2-costs hold 2 or more.
/// The final board does not show whether the items could still move.
pub fn items_on_cheap_units(units: List(MatchHistoryUnit)) -> List(Leak) {
  let bare_strong =
    list.filter(units, fn(u) {
      u.cost >= 4 && u.cost <= 5 && u.star_level >= 2 && u.items == []
    })
  let loaded_cheap =
    list.filter(units, fn(u) { u.cost <= 2 && list.length(u.items) >= 2 })
  case bare_strong, loaded_cheap {
    [_, ..], [_, ..] -> [
      Leak(
        HeuristicLeak,
        "Items stayed on cheap units",
        names(loaded_cheap)
          <> " held items while 2★ "
          <> names(bare_strong)
          <> " had none.",
      ),
    ]
    _, _ -> []
  }
}

/// HEURISTIC: one more unit would have reached the next trait breakpoint.
/// Counts board units by their traits; emblems are not counted, and K/DA
/// (which counts star levels) is skipped.
pub fn one_short_traits(units: List(MatchHistoryUnit)) -> List(Leak) {
  let pool = collab_solver.set19_collab_pool()
  let traits_of = fn(unit_id: String) {
    case list.find(pool, fn(c) { c.unit_id == unit_id }) {
      Ok(c) -> c.traits
      Error(_) -> []
    }
  }
  units
  |> list.flat_map(fn(u) { list.unique(traits_of(u.unit_id)) })
  |> count_each
  |> list.filter_map(fn(pair) {
    let #(trait, count) = pair
    let next =
      collab_solver.trait_breakpoints(trait)
      |> list.find(fn(bp) { bp > count })
    case trait != "K/DA", next {
      True, Ok(bp) if bp == count + 1 ->
        Ok(Leak(
          HeuristicLeak,
          "One unit short of " <> int.to_string(bp) <> " " <> trait,
          "The board had "
            <> int.to_string(count)
            <> " "
            <> trait
            <> " units (emblems not counted).",
        ))
      _, _ -> Error(Nil)
    }
  })
  |> list.take(2)
}

/// HEURISTIC: a bottom-4 finish on 7 or fewer units suggests the board was
/// short on levels. Level is estimated from board size (Match-v1 rows here
/// do not store the level).
pub fn small_final_board(entry: MatchHistoryEntry) -> List(Leak) {
  let n = list.length(entry.units)
  case entry.placement >= 5 && n > 0 && n <= 7 {
    True -> [
      Leak(
        HeuristicLeak,
        "Small final board (" <> int.to_string(n) <> " units)",
        "Finished #"
          <> int.to_string(entry.placement)
          <> " with "
          <> int.to_string(n)
          <> " units on board; level is estimated from board size.",
      ),
    ]
    False -> []
  }
}

fn names(units: List(MatchHistoryUnit)) -> String {
  units |> list.map(fn(u) { u.name }) |> string.join(", ")
}

fn count_each(items: List(String)) -> List(#(String, Int)) {
  list.fold(items, [], fn(acc, item) {
    case list.key_find(acc, item) {
      Ok(n) -> list.key_set(acc, item, n + 1)
      Error(_) -> list.key_set(acc, item, 1)
    }
  })
}
