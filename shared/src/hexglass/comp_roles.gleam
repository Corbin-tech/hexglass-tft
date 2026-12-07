//// Star targets for comp cards: which units a comp needs upgraded.
////
//// Only key units get a target. The carries and the main tank get 2 stars
//// (3 for a reroll carry), and reroll comps 3-star their cheap reroll
//// targets. K/DA counts star levels, not units (live data: `num_units`
//// reaches 20 with 3/5/7/10/13/15 breakpoints), so K/DA reroll 3-stars every
//// K/DA unit costing 3 or less. 7-cost units are played at 1 star. 0 = no
//// badge.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, Some}
import gleam/order
import gleam/result
import gleam/string
import hexglass/collab_solver.{type CollabCandidate, Frontline}
import hexglass/domain.{type CompUnit}
import hexglass/set19_catalog
import hexglass/unit_intel

pub type UnitStats {
  UnitStats(
    unit_id: String,
    cost: Int,
    avg_star: Float,
    avg_items: Float,
    is_carry: Bool,
    /// The comp's main tank (from `assign_roles`, or `main_tank_id`).
    is_tank: Bool,
  )
}

fn unit_catalog_index() -> Dict(String, CollabCandidate) {
  list.fold(unit_intel.all_set19_units(), dict.new(), fn(acc, c) {
    dict.insert(acc, c.unit_id, c)
  })
}

/// `#(unit_id, star_target)` for each unit, in input order.
pub fn star_targets(
  units: List(UnitStats),
  primary_trait: String,
) -> List(#(String, Int)) {
  let reroll =
    list.any(units, fn(u) { u.is_carry && u.cost <= 3 && u.avg_star >=. 2.5 })
  let kda_reroll = reroll && primary_trait == "K/DA"
  let catalog = case kda_reroll {
    True -> unit_catalog_index()
    False -> dict.new()
  }
  list.map(units, fn(u) {
    let is_kda = case kda_reroll && u.cost <= 3 {
      True ->
        case dict.get(catalog, u.unit_id) {
          Ok(c) -> list.contains(c.traits, "K/DA")
          Error(_) -> False
        }
      False -> False
    }
    let target = case is_kda, u.is_carry, u.cost {
      True, _, _ -> 3
      False, True, 7 -> 0
      False, True, c if c <= 3 && reroll -> 3
      False, True, _ -> 2
      False, False, c if c <= 3 && reroll && u.avg_star >=. 2.5 -> 3
      False, False, _ ->
        case u.is_tank {
          True -> 2
          False -> 0
        }
    }
    #(u.unit_id, target)
  })
}

/// The non-carry frontline unit holding the most items (cost breaks ties).
pub fn main_tank_id(units: List(UnitStats)) -> Option(String) {
  let catalog = unit_catalog_index()
  units
  |> list.filter(fn(u) {
    !u.is_carry
    && {
      dict.get(catalog, u.unit_id)
      |> result.map(fn(c) { c.role == Frontline })
      |> result.unwrap(False)
    }
  })
  |> list.sort(fn(a, b) {
    case float.compare(b.avg_items, a.avg_items) {
      order.Eq -> int.compare(b.cost, a.cost)
      other -> other
    }
  })
  |> list.first
  |> option.from_result
  |> option.map(fn(u) { u.unit_id })
}

/// True for catalog units whose role is Frontline (tanks are never carries).
pub fn role_is_frontline(unit_id: String) -> Bool {
  case list.find(unit_intel.all_set19_units(), fn(c) { c.unit_id == unit_id }) {
    Ok(c) -> c.role == Frontline
    Error(_) -> False
  }
}

pub type GamePlan {
  GamePlan(
    /// Short label for the comp card: "LVL 6 REROLL", "FAST 8", "FAST 9".
    level_label: String,
    /// Stage-by-stage leveling and rolling steps.
    steps: List(String),
    /// Units the comp must upgrade, as "Name 3★" / "Name 2★".
    star_targets: List(String),
    /// Cheap units of the comp's main trait to play early.
    early_units: List(String),
  )
}

/// Fast path for comp cards that only need the short archetype badge
/// ("LVL 6 REROLL", "FAST 8", "FAST 9", "FAST 10") without building steps
/// or scanning the full unit catalog for early units.
pub fn level_label(units: List(CompUnit)) -> String {
  let min_reroll_cost =
    list.fold(units, 99, fn(acc, u) {
      case u.star_target == 3 && u.cost <= 3 {
        True -> int.min(acc, u.cost)
        False -> acc
      }
    })
  case min_reroll_cost < 99 {
    True -> "LVL " <> int.to_string(4 + min_reroll_cost) <> " REROLL"
    False -> {
      let carry_cost =
        list.find(units, fn(u) { u.is_carry })
        |> result_map(fn(u) { u.cost }, 4)
      case carry_cost {
        c if c <= 4 -> "FAST 8"
        5 -> "FAST 9"
        _ -> "FAST 10"
      }
    }
  }
}

/// The comp's leveling plan, star targets and early units, derived from
/// its star targets: reroll comps slow-roll at the level that matches their
/// most expensive 3★ target. The rest level by their main carry's cost.
pub fn game_plan(units: List(CompUnit), primary_trait_id: String) -> GamePlan {
  let trait_name = set19_catalog.trait_display_name(primary_trait_id)
  let reroll_targets =
    list.filter(units, fn(u) { u.star_target == 3 && u.cost <= 3 })
  let carry = list.find(units, fn(u) { u.is_carry })
  let carry_cost = result_map(carry, fn(u) { u.cost }, 4)
  let carry_name = result_map(carry, fn(u) { u.display_name }, "your carry")
  let names = fn(us: List(CompUnit)) {
    us |> list.map(fn(u) { u.display_name }) |> string.join(", ")
  }
  let two_star = list.filter(units, fn(u) { u.star_target == 2 })
  let #(level_label, steps) = case reroll_targets {
    [_, ..] -> {
      // Roll in stages: the cheapest targets first (level 5 for 1-costs,
      // 6 for 2-costs, 7 for 3-costs), then level for the next group.
      let groups =
        reroll_targets
        |> list.group(fn(u) { u.cost })
        |> dict.to_list
        |> list.sort(fn(a, b) { int.compare(a.0, b.0) })
      let first_level = case groups {
        [#(cost, _), ..] -> 4 + cost
        [] -> 5
      }
      let roll_steps =
        list.map(groups, fn(g) {
          "Level "
          <> int.to_string(4 + g.0)
          <> ": slow-roll above 50 gold for "
          <> names(g.1)
          <> " at 3★."
        })
      #(
        "LVL " <> int.to_string(first_level) <> " REROLL",
        list.flatten([
          [
            "Stage 2: play your strongest board and hold pairs of "
            <> names(reroll_targets)
            <> ".",
          ],
          roll_steps,
          [
            case two_star {
              [] -> "Then level up and add frontline."
              _ -> "Then level to 8 and find " <> names(two_star) <> " at 2★."
            },
          ],
        ]),
      )
    }
    [] -> {
      let #(label, roll_at) = case carry_cost {
        c if c <= 4 -> #("FAST 8", "4-2 at level 8")
        5 -> #("FAST 9", "5-1 at level 9")
        _ -> #("FAST 10", "level 9-10")
      }
      let roll_target = case carry_cost >= 7, two_star {
        True, [] -> " for " <> carry_name <> "."
        True, _ ->
          " for " <> carry_name <> " and " <> names(two_star) <> " at 2★."
        False, [] -> "."
        False, _ -> " for " <> names(two_star) <> " at 2★."
      }
      #(label, [
        "Stage 2-3: stabilize with a 2★ frontline and keep 50 gold.",
        "Roll at " <> roll_at <> roll_target,
        "Stage 5: level once more to add capping units.",
      ])
    }
  }
  let steps = case trait_name, reroll_targets {
    "K/DA", [_, ..] ->
      list.append(steps, [
        "K/DA counts star levels, not units: each 3★ K/DA unit adds 3 (breakpoints 3/5/7/10/13/15/21).",
      ])
    _, _ -> steps
  }
  let star_targets =
    units
    |> list.filter(fn(u) { u.star_target > 0 })
    |> list.map(fn(u) {
      u.display_name <> " " <> int.to_string(u.star_target) <> "★"
    })
  let early_units =
    unit_intel.all_set19_units()
    |> list.filter(fn(c) { c.cost <= 2 && list.contains(c.traits, trait_name) })
    |> list.map(fn(c) { c.name })
    |> list.take(4)
  GamePlan(level_label:, steps:, star_targets:, early_units:)
}

fn result_map(r: Result(a, Nil), f: fn(a) -> b, default: b) -> b {
  case r {
    Ok(v) -> f(v)
    Error(Nil) -> default
  }
}

/// A unit's item totals across the comp's games (counts of each kind).
pub type ItemProfile {
  ItemProfile(
    unit_id: String,
    games: Int,
    ad: Float,
    ap: Float,
    flex: Float,
    defense: Float,
  )
}

/// Role tags from what units build, in input order: "ad_carry" /
/// "ap_carry" for up to two units holding 1.5+ damage items per game
/// (flex items count half) in at least 30% of the comp's games, "tank" for
/// the unit with the most defensive items (1+ per game), "util" for catalog
/// Utility units with neither role, "" for the rest.
pub fn assign_roles(
  profiles: List(ItemProfile),
  comp_games: Int,
) -> List(#(String, String)) {
  let catalog = unit_catalog_index()
  let per_game = fn(total: Float, p: ItemProfile) {
    total /. int.to_float(int.max(p.games, 1))
  }
  let present = fn(p: ItemProfile) { p.games * 10 >= comp_games * 3 }
  let damage = fn(p: ItemProfile) { per_game(p.ad +. p.ap +. p.flex *. 0.5, p) }
  let carries =
    profiles
    |> list.filter(fn(p) {
      present(p) && damage(p) >=. 1.5 && damage(p) >. per_game(p.defense, p)
    })
    |> list.sort(fn(a, b) { float.compare(damage(b), damage(a)) })
    |> list.take(2)
    |> list.map(fn(p) { p.unit_id })
  let tank =
    profiles
    |> list.filter(fn(p) {
      present(p)
      && !list.contains(carries, p.unit_id)
      && per_game(p.defense, p) >=. 1.0
    })
    |> list.sort(fn(a, b) {
      float.compare(per_game(b.defense, b), per_game(a.defense, a))
    })
    |> list.first
    |> result_map(fn(p) { Some(p.unit_id) }, option.None)
  list.map(profiles, fn(p) {
    let role = case list.contains(carries, p.unit_id), Some(p.unit_id) == tank {
      True, _ ->
        case p.ap >. p.ad {
          True -> "ap_carry"
          False -> "ad_carry"
        }
      False, True -> "tank"
      False, False ->
        case
          dict.get(catalog, p.unit_id)
          |> result.map(fn(c) { c.role == collab_solver.Utility })
          |> result.unwrap(False)
        {
          True -> "util"
          False -> ""
        }
    }
    #(p.unit_id, role)
  })
}

/// Comp card display order: carries first, then the main tank, then utility
/// units, then the rest of the board. Stable within each group, so units
/// keep their incoming order (e.g. by cost) inside a role.
pub fn display_order(units: List(CompUnit)) -> List(CompUnit) {
  let rank = fn(u: CompUnit) {
    case u.role {
      "ad_carry" | "ap_carry" -> 0
      "tank" -> 1
      "util" -> 2
      _ ->
        case u.is_carry, u.is_tank {
          True, _ -> 0
          False, True -> 1
          False, False -> 3
        }
    }
  }
  list.sort(units, fn(a, b) { int.compare(rank(a), rank(b)) })
}
