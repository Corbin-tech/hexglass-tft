import db/comp_guides.{type TemplateUnit}
import db/demo
import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{type Option, Some}
import gleam/order
import gleam/result
import gleam/string
import hexglass/comp_roles
import hexglass/curated_comps
import hexglass/domain.{type CompPositioning}
import hexglass/unit_intel
import ingest/cdragon.{type Catalog}
import sqlight.{type Connection, type Error}

/// Minimum qualifying games before a positioning variant may present
/// consensus data instead of the authored template (T-083 honesty gate).
const consensus_floor = 20

type PosRow {
  PosRow(
    match_id: String,
    puuid: String,
    unit_id: String,
    star_level: Int,
    board_row: Int,
    board_col: Int,
  )
}

/// Recommended comp positioning (T-083): consensus aggregation over top-4
/// final boards for the comp archetype (same primary-trait / primary-carry
/// signature join as comps_sql), plus the authored per-archetype template as
/// the always-available fallback. Two named variants always ship (STANDARD —
/// all qualifying games; CORNER — games where the primary carry ends in an
/// outer column), so the client offers multiple options, never a single
/// command (Riot decision-diversity policy).
pub fn positioning_for_comp(
  conn: Connection,
  comp_id: String,
  patch: Option(String),
) -> Result(CompPositioning, Error) {
  let catalog = load_catalog_or_empty(conn)
  let guide = comp_guides.guide_for_comp(comp_id)
  case curated_comps.find(comp_id) {
    Ok(comp) -> Ok(curated_positioning(comp, catalog))
    Error(Nil) -> derived_positioning(conn, comp_id, patch, guide, catalog)
  }
}

/// Curated comps ship the authored layout for their own lineup.
fn curated_positioning(
  comp: curated_comps.CuratedComp,
  catalog: Catalog,
) -> CompPositioning {
  domain.CompPositioning(
    comp_id: comp.comp_id,
    variants: [
      curated_variant(comp, catalog, "STANDARD", 0),
      curated_variant(comp, catalog, "CORNER", 6),
    ],
    sample_games: 0,
    provenance: domain.TemplateOnly,
  )
}

/// Lays a curated lineup out from its own roles and star targets: the main
/// carry in the back corner at `corner_col`, other carries and utility on the
/// two back rows, tanks and frontline units on the two front rows. Every unit
/// gets its own hex.
fn curated_variant(
  comp: curated_comps.CuratedComp,
  catalog: Catalog,
  name: String,
  corner_col: Int,
) -> domain.PositioningVariant {
  let col = fn(c: Int) {
    case corner_col {
      0 -> c
      _ -> 6 - c
    }
  }
  let is_carry_role = fn(u: curated_comps.CuratedUnit) {
    u.role == "ad_carry" || u.role == "ap_carry"
  }
  // Tanks, catalog frontliners and melee units (by trait) start in front,
  // carries included: a melee carry cannot fight from the back row.
  let is_front = fn(u: curated_comps.CuratedUnit) {
    u.role == "tank"
    || is_melee_unit(u.unit_id)
    || { u.role == "" && comp_roles.role_is_frontline(u.unit_id) }
  }
  let #(front, back) = list.partition(comp.units, is_front)
  // Itemised tank mid-front first, then the rest of the frontline.
  let front =
    list.append(
      list.filter(front, fn(u) { u.role == "tank" }),
      list.filter(front, fn(u) { u.role != "tank" }),
    )
  // Main carry takes the corner, then other carries, then everyone else.
  let back =
    list.flatten([
      list.filter(back, fn(u) { u.unit_id == comp.primary_carry_id }),
      list.filter(back, fn(u) {
        is_carry_role(u) && u.unit_id != comp.primary_carry_id
      }),
      list.filter(back, fn(u) { !is_carry_role(u) }),
    ])
  let front_cells = [
    #(3, 3),
    #(3, 2),
    #(3, 4),
    #(3, 1),
    #(3, 5),
    #(3, 0),
    #(3, 6),
    #(2, 3),
    #(2, 2),
    #(2, 4),
    #(2, 1),
    #(2, 5),
    #(2, 0),
    #(2, 6),
  ]
  let back_cells = [
    #(0, 0),
    #(0, 6),
    #(0, 1),
    #(0, 5),
    #(0, 2),
    #(0, 4),
    #(0, 3),
    #(1, 0),
    #(1, 6),
    #(1, 1),
    #(1, 5),
    #(1, 2),
    #(1, 4),
    #(1, 3),
  ]
  let place = fn(units: List(curated_comps.CuratedUnit), cells, front_row) {
    list.zip(units, cells)
    |> list.map(fn(pair) {
      let #(u, #(row, c)) = pair
      domain.PositionedUnit(
        unit_id: u.unit_id,
        name: curated_unit_name(catalog, u.unit_id),
        board_row: row,
        board_col: col(c),
        star_target: int.max(u.star_target, 1),
        role: case is_carry_role(u), front_row {
          True, _ -> domain.Carry
          False, True -> domain.Frontline
          False, False -> domain.Utility
        },
        consensus_pct: option.None,
      )
    })
  }
  domain.PositioningVariant(
    name:,
    positioned_units: list.append(
      place(back, back_cells, False),
      place(front, front_cells, True),
    ),
    sample_n: 0,
  )
}

/// Units in a melee-only trait fight in the front rows.
fn is_melee_unit(unit_id: String) -> Bool {
  case list.find(unit_intel.all_set19_units(), fn(u) { u.unit_id == unit_id }) {
    Ok(u) ->
      list.any(u.traits, fn(t) {
        list.contains(["Slayer", "Juggernaut", "Bodyguard", "Frontman"], t)
      })
    Error(Nil) -> False
  }
}

/// Catalog name, else the bundled Set 19 name, so portraits resolve without
/// a cached catalog.
fn curated_unit_name(catalog: Catalog, unit_id: String) -> String {
  case list.find(catalog.units, fn(u) { u.api_name == unit_id }) {
    Ok(u) -> u.name
    Error(Nil) ->
      case
        list.find(unit_intel.all_set19_units(), fn(u) { u.unit_id == unit_id })
      {
        Ok(u) -> u.name
        Error(Nil) -> string.replace(unit_id, "TFT19_", "")
      }
  }
}

fn derived_positioning(
  conn: Connection,
  comp_id: String,
  patch: Option(String),
  guide: domain.CompGuide,
  catalog: Catalog,
) -> Result(CompPositioning, Error) {
  let #(trait_id, carry_id) = parse_comp_id(comp_id)

  use pos_rows <- result.try(fetch_position_rows(
    conn,
    trait_id,
    carry_id,
    patch,
  ))
  use core_units <- result.try(fetch_core_units(conn, trait_id, carry_id, patch))

  let games = group_by_game(pos_rows)
  let standard_keys = dict.keys(games)
  let corner_keys =
    standard_keys
    |> list.filter(fn(game_key) {
      case carry_col(games, game_key, carry_id) {
        Some(col) -> col == 0 || col == 1 || col == 5 || col == 6
        option.None -> False
      }
    })

  let template_units =
    core_units
    |> list.map(fn(unit_id) {
      comp_guides.TemplateUnit(
        unit_id: unit_id,
        name: unit_display_name(catalog, unit_id),
        is_carry: unit_id == carry_id,
      )
    })

  let standard_consensus =
    consensus_variant(
      "STANDARD",
      games,
      standard_keys,
      carry_id,
      core_units,
      catalog,
    )
  let corner_consensus =
    consensus_variant(
      "CORNER",
      games,
      corner_keys,
      carry_id,
      core_units,
      catalog,
    )

  // Template fallback per variant: any variant below the data floor ships
  // the authored archetype layout (multiple options, honestly labeled).
  let standard_final = case standard_consensus.sample_n >= consensus_floor {
    True -> standard_consensus
    False -> template_named(comp_id, guide, template_units, "STANDARD")
  }
  let corner_final = case corner_consensus.sample_n >= consensus_floor {
    True -> corner_consensus
    False -> template_named(comp_id, guide, template_units, "CORNER")
  }

  let provenance = case standard_final.sample_n >= consensus_floor {
    True -> domain.ConsensusData
    False -> domain.TemplateOnly
  }

  Ok(domain.CompPositioning(
    comp_id: comp_id,
    variants: [standard_final, corner_final],
    sample_games: list.length(standard_keys),
    provenance: provenance,
  ))
}

/// comp ids follow comps_sql clustering: `<primary_trait>::<primary_carry>`.
fn parse_comp_id(comp_id: String) -> #(String, String) {
  case string.split(comp_id, "::") {
    [trait, carry] -> #(trait, carry)
    [carry] -> #("Flex", carry)
    _ -> #("Flex", "Flex")
  }
}

fn template_named(
  comp_id: String,
  guide: domain.CompGuide,
  units: List(TemplateUnit),
  name: String,
) -> domain.PositioningVariant {
  let assert Ok(variant) =
    list.find(comp_guides.positioning_template(comp_id, guide, units), fn(v) {
      v.name == name
    })
  variant
}

/// Qualifying-game signature clauses (top-4 placements only, comp matched
/// by the same primary-trait / primary-carry signature join as comps_sql).
/// All placeholders are bound by the callers.
fn qualifying_clauses(patch: Option(String)) -> List(String) {
  let clauses = [
    demo.live_rows_only("m"),
    "m.placement <= 4",
    "COALESCE((SELECT t.trait_id FROM match_traits t
       WHERE t.match_id = m.match_id AND t.puuid = m.puuid
         AND lower(t.trait_id) NOT GLOB '*unique*'
         AND lower(t.trait_id) NOT GLOB '*superstar*'
         AND lower(t.trait_id) NOT GLOB '*risingstar*'
         AND lower(t.trait_id) NOT GLOB '*indietrait*'
       ORDER BY COALESCE(t.num_units, 0) DESC, t.tier_level DESC, t.trait_id ASC
       LIMIT 1), 'Flex') = ?",
    "COALESCE((SELECT u.unit_id FROM match_units u WHERE u.match_id = m.match_id AND u.puuid = m.puuid ORDER BY u.item_count DESC, u.star_level DESC, u.unit_id ASC LIMIT 1), 'Flex') = ?",
  ]
  case patch {
    Some(_) -> list.append(clauses, ["m.patch = ?"])
    option.None -> clauses
  }
}

/// Position-bearing unit rows of the comp's qualifying games.
fn fetch_position_rows(
  conn: Connection,
  trait_id: String,
  carry_id: String,
  patch: Option(String),
) -> Result(List(PosRow), Error) {
  let clauses = qualifying_clauses(patch)
  let sql =
    "SELECT u.match_id, u.puuid, u.unit_id, u.star_level, u.board_row, u.board_col "
    <> "FROM match_units u "
    <> "JOIN matches m ON m.match_id = u.match_id AND m.puuid = u.puuid "
    <> "WHERE "
    <> string.join(clauses, " AND ")
    <> " AND u.board_row IS NOT NULL AND u.board_col IS NOT NULL"
  let dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use unit_id <- decode.field(2, decode.string)
    use star_level <- decode.field(3, decode.int)
    use board_row <- decode.field(4, decode.int)
    use board_col <- decode.field(5, decode.int)
    decode.success(PosRow(
      match_id:,
      puuid:,
      unit_id:,
      star_level:,
      board_row:,
      board_col:,
    ))
  }
  let params = [
    sqlight.text(trait_id),
    sqlight.text(carry_id),
    ..case patch {
      Some(p) -> [sqlight.text(p)]
      option.None -> []
    }
  ]
  sqlight.query(sql, on: conn, with: params, expecting: dec)
}

/// The comp's core units (most frequent units across its qualifying games).
fn fetch_core_units(
  conn: Connection,
  trait_id: String,
  carry_id: String,
  patch: Option(String),
) -> Result(List(String), Error) {
  let clauses = qualifying_clauses(patch)
  let sql =
    "SELECT u.unit_id, COUNT(*) AS freq "
    <> "FROM match_units u "
    <> "JOIN matches m ON m.match_id = u.match_id AND m.puuid = u.puuid "
    <> "WHERE "
    <> string.join(clauses, " AND ")
    <> " GROUP BY u.unit_id "
    <> "ORDER BY freq DESC, u.unit_id ASC "
    <> "LIMIT 8"
  let params = [
    sqlight.text(trait_id),
    sqlight.text(carry_id),
    ..case patch {
      Some(p) -> [sqlight.text(p)]
      option.None -> []
    }
  ]
  sqlight.query(
    sql,
    on: conn,
    with: params,
    expecting: decode.at([0], decode.string),
  )
}

fn group_by_game(rows: List(PosRow)) -> Dict(String, List(PosRow)) {
  list.fold(rows, dict.new(), fn(acc, row) {
    let key = row.match_id <> "|" <> row.puuid
    case dict.get(acc, key) {
      Ok(game_rows) -> dict.insert(acc, key, [row, ..game_rows])
      Error(Nil) -> dict.insert(acc, key, [row])
    }
  })
}

fn carry_col(
  games: Dict(String, List(PosRow)),
  game_key: String,
  carry_id: String,
) -> Option(Int) {
  case dict.get(games, game_key) {
    Ok(rows) ->
      case list.find(rows, fn(r) { r.unit_id == carry_id }) {
        Ok(row) -> Some(row.board_col)
        Error(Nil) -> option.None
      }
    Error(Nil) -> option.None
  }
}

/// Consensus variant: modal (board_row, board_col) per comp unit over the
/// variant's qualifying games + the share of games at that modal cell.
/// Ties break toward the more forward cell (deterministic).
fn consensus_variant(
  name: String,
  games: Dict(String, List(PosRow)),
  game_keys: List(String),
  carry_id: String,
  core_units: List(String),
  catalog: Catalog,
) -> domain.PositioningVariant {
  let variant_rows =
    rows_in_games(games, game_keys)
    |> list.filter(fn(row) { list.contains(core_units, row.unit_id) })
  let positioned =
    core_units
    |> list.filter_map(fn(unit_id) {
      consensus_unit(variant_rows, unit_id, carry_id, game_keys, catalog)
    })
  domain.PositioningVariant(
    name: name,
    positioned_units: positioned,
    sample_n: list.length(game_keys),
  )
}

fn rows_in_games(
  games: Dict(String, List(PosRow)),
  game_keys: List(String),
) -> List(PosRow) {
  list.flat_map(game_keys, fn(key) {
    case dict.get(games, key) {
      Ok(rows) -> rows
      Error(Nil) -> []
    }
  })
}

fn consensus_unit(
  variant_rows: List(PosRow),
  unit_id: String,
  carry_id: String,
  game_keys: List(String),
  catalog: Catalog,
) -> Result(domain.PositionedUnit, Nil) {
  let unit_rows = list.filter(variant_rows, fn(r) { r.unit_id == unit_id })
  case unit_rows {
    [] -> Error(Nil)
    _ -> {
      let n_games = list.length(game_keys)
      // Modal cell: highest count, ties toward the more forward cell.
      let counts =
        list.fold(unit_rows, dict.new(), fn(acc, row) {
          bump(acc, #(row.board_row, row.board_col))
        })
      let assert Ok(#(#(modal_row, modal_col), modal_count)) =
        dict.to_list(counts)
        |> list.sort(fn(a, b) {
          case int.compare(b.1, a.1) {
            order.Eq -> compare_cells(b.0, a.0)
            o -> o
          }
        })
        |> list.first
      // Modal star level across the variant's rows for this unit.
      let star_target = case
        unit_rows
        |> list.fold(dict.new(), fn(acc, row) { bump(acc, row.star_level) })
        |> dict.to_list
        |> list.sort(fn(a, b) { int.compare(b.1, a.1) })
        |> list.first
      {
        Ok(#(star, _)) -> star
        Error(Nil) -> 2
      }
      let role = case unit_id == carry_id {
        True -> domain.Carry
        False ->
          case modal_row >= 2 {
            True -> domain.Frontline
            False -> domain.Utility
          }
      }
      Ok(domain.PositionedUnit(
        unit_id: unit_id,
        name: unit_display_name(catalog, unit_id),
        board_row: modal_row,
        board_col: modal_col,
        star_target: star_target,
        role: role,
        consensus_pct: Some(
          int.to_float(modal_count) *. 100.0 /. int.to_float(n_games),
        ),
      ))
    }
  }
}

/// Increment a counter dict (stdlib dict has no update-in-place).
fn bump(dict: Dict(k, Int), key: k) -> Dict(k, Int) {
  case dict.get(dict, key) {
    Ok(c) -> dict.insert(dict, key, c + 1)
    Error(Nil) -> dict.insert(dict, key, 1)
  }
}

/// Descending-cell tiebreak for count ties: `compare_cells(b, a)` orders the
/// larger (more forward / rightward) cell first.
fn compare_cells(a: #(Int, Int), b: #(Int, Int)) -> order.Order {
  case int.compare(a.0, b.0) {
    order.Eq -> int.compare(a.1, b.1)
    o -> o
  }
}

fn unit_display_name(catalog: Catalog, unit_id: String) -> String {
  case list.find(catalog.units, fn(u) { u.api_name == unit_id }) {
    Ok(u) -> u.name
    Error(Nil) -> unit_id
  }
}

fn load_catalog_or_empty(conn: Connection) -> Catalog {
  case cdragon.load_cached_catalog(conn, "en_us") {
    Ok(Some(#(_etag, payload))) ->
      case cdragon.parse_catalog_json(payload) {
        Ok(c) -> c
        Error(_) -> cdragon.Catalog([], [], [], [])
      }
    _ -> cdragon.Catalog([], [], [], [])
  }
}
