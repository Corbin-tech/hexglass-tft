//// Turns a board shown elsewhere in the app into an editor draft, so
//// "Save as my comp" opens the editor with the lineup already in place.

import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver.{type CustomCollabComp}
import hexglass/community.{type Draft, CompUnit, Draft, Guide}
import hexglass/domain.{type CompGuide, type MetaComp}

fn role_key(role: String) -> String {
  case role {
    "ad_carry" | "ap_carry" -> "carry"
    "tank" -> "tank"
    "util" -> "support"
    _ -> ""
  }
}

fn archetype_key(arch: domain.CompArchetype) -> String {
  case arch {
    domain.SlowRoll5 -> "slow_roll_5"
    domain.SlowRoll6 -> "slow_roll_6"
    domain.SlowRoll7 -> "slow_roll_7"
    domain.Fast8 -> "fast_8"
    domain.Fast9 -> "fast_9"
    domain.Vertical -> "vertical"
    domain.Flex -> "flex"
  }
}

/// A copy of a meta comp: its lineup, the items shown on each champion and
/// its guide. Champions with a role are the core; the name is left for the
/// player to choose so copies don't share the original's name.
pub fn from_meta(
  comp: MetaComp,
  guide: Option(CompGuide),
  patch: String,
) -> Draft {
  let units = list.take(comp.units, community.max_units)
  let core =
    units
    |> list.filter(fn(u) { u.role != "" || u.unit_id == comp.primary_carry_id })
    |> list.map(fn(u) { u.unit_id })
  Draft(
    name: "",
    set_number: 19,
    patch:,
    archetype: case guide {
      Some(g) -> archetype_key(g.archetype)
      None -> "fast_8"
    },
    primary_trait_id: comp.primary_trait_id,
    primary_carry_id: comp.primary_carry_id,
    units: list.map(units, fn(u) {
      CompUnit(
        unit_id: u.unit_id,
        role: role_key(u.role),
        star_target: case u.star_target {
          2 | 3 -> u.star_target
          _ -> 0
        },
        item_ids: u.bis_items
          |> list.map(fn(i) { i.item_id })
          |> list.take(community.max_items_per_unit),
      )
    }),
    traits: [],
    core_unit_ids: core,
    visibility: community.Public,
    guide: case guide {
      Some(g) ->
        Guide(
          tempo_window: g.tempo_window,
          item_holder: g.item_holder,
          starting_board: g.starting_board,
          item_priority: g.item_priority,
          tips: g.tips,
          unlock_notes: g.unlock_notes,
          opener_tips: g.opener_tips,
          holder_chains: g.holder_chains,
          max_cap_tips: g.max_cap_tips,
          written_for_patch: patch,
        )
      None -> community.empty_guide()
    },
  )
}

/// A copy of a Collab board. `item_id` looks an item name up in the
/// catalog; names it doesn't know are dropped.
pub fn from_collab(
  comp: CustomCollabComp,
  patch: String,
  item_id: fn(String) -> Result(String, Nil),
) -> Draft {
  let units =
    list.append(comp.collab_units, comp.support_units)
    |> list.take(community.max_units)
  Draft(
    name: string.slice(comp.name, 0, 60),
    set_number: 19,
    patch:,
    archetype: "flex",
    primary_trait_id: "",
    primary_carry_id: comp.primary_carry_id,
    units: list.map(units, fn(u) {
      CompUnit(
        unit_id: u.unit_id,
        role: case u.role {
          collab_solver.ApCarry | collab_solver.AdCarry -> "carry"
          collab_solver.Frontline -> "tank"
          collab_solver.Utility -> "support"
        },
        // Same targets the board card shows: 3★ for a reroll carry, 2★
        // for any other carry.
        star_target: case
          u.unit_id == comp.primary_carry_id,
          string.contains(comp.archetype_label, "REROLL")
        {
          True, True -> 3
          True, False -> 2
          False, _ -> 0
        },
        item_ids: u.bis_items
          |> list.filter_map(item_id)
          |> list.take(community.max_items_per_unit),
      )
    }),
    traits: [],
    core_unit_ids: case
      list.any(units, fn(u) { u.unit_id == comp.primary_carry_id })
    {
      True -> [comp.primary_carry_id]
      False -> []
    },
    visibility: community.Public,
    guide: community.empty_guide(),
  )
}
