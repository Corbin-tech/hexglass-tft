import db/scoped_queries
import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/collab_solver
import hexglass/curated_comps.{type CuratedComp}
import hexglass/domain.{
  type CompsResponse, type DataScope, type MetaComp, type RankTier, BisItemStat,
  CompTrait, CompUnit, CompsResponse, MetaComp,
}
import hexglass/set19_catalog
import hexglass/stats
import ingest/cdragon.{type Catalog}
import sqlight.{type Connection, type Error}

const comp_prior_weight = 4.0

type LookupTables {
  LookupTables(
    catalog_units: Dict(String, cdragon.UnitMeta),
    collab_units: Dict(String, collab_solver.CollabCandidate),
    catalog_traits: Dict(String, cdragon.TraitMeta),
    catalog_items: Dict(String, cdragon.ItemMeta),
    set19_items: Dict(String, set19_catalog.Set19Item),
  )
}

fn build_lookup_tables(catalog: Catalog) -> LookupTables {
  let catalog_units =
    list.fold(catalog.units, dict.new(), fn(acc, u) {
      dict.insert(acc, u.api_name, u)
    })
  let collab_units =
    list.fold(collab_solver.set19_collab_pool(), dict.new(), fn(acc, u) {
      dict.insert(acc, string.lowercase(u.unit_id), u)
    })
  let catalog_traits =
    list.fold(catalog.traits, dict.new(), fn(acc, t) {
      dict.insert(acc, t.api_name, t)
    })
  let catalog_items =
    list.fold(catalog.items, dict.new(), fn(acc, i) {
      dict.insert(acc, string.lowercase(i.api_name), i)
    })
  let set19_items =
    list.fold(set19_catalog.all_set19_items(), dict.new(), fn(acc, i) {
      dict.insert(acc, string.lowercase(i.api_name), i)
    })
  LookupTables(
    catalog_units:,
    collab_units:,
    catalog_traits:,
    catalog_items:,
    set19_items:,
  )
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

fn lookup_unit_meta(
  tables: LookupTables,
  unit_id: String,
) -> #(String, String, Int) {
  let lower = string.lowercase(unit_id)
  let canonical = dict.get(tables.collab_units, lower)
  case dict.get(tables.catalog_units, unit_id), canonical {
    Ok(u), Ok(c) -> #(c.name, u.icon, c.cost)
    Ok(u), Error(_) -> #(u.name, u.icon, u.cost)
    Error(_), Ok(c) -> #(c.name, "", c.cost)
    Error(_), Error(_) ->
      case lower {
        "tft19_sona" -> #("Sona", "", 7)
        "tft19_smeech" -> #("Smeech", "", 7)
        "tft19_baronnashor" -> #("Baron Nashor", "", 7)
        "tft19_rakan" -> #("Rakan", "", 7)
        _ -> #(humanize_id(unit_id), "", 3)
      }
  }
}

fn lookup_trait_meta(
  tables: LookupTables,
  trait_id: String,
) -> #(String, String) {
  case dict.get(tables.catalog_traits, trait_id) {
    Ok(t) -> #(t.name, t.icon)
    Error(_) -> #(humanize_id(trait_id), "")
  }
}

fn lookup_item_meta(
  tables: LookupTables,
  item_id: String,
) -> #(String, String) {
  let lower = string.lowercase(item_id)
  case dict.get(tables.catalog_items, lower) {
    Ok(i) -> #(i.name, i.icon)
    Error(_) ->
      case dict.get(tables.set19_items, lower) {
        Ok(found) -> #(found.name, "")
        Error(_) -> #(humanize_id(item_id), "")
      }
  }
}

fn humanize_id(raw: String) -> String {
  case string.split(raw, "_") {
    [] -> raw
    parts ->
      case list.last(parts) {
        Ok(last) -> last
        Error(_) -> raw
      }
  }
}

// --- Curated comps ---

type CoreUnitRow {
  CoreUnitRow(match_key: String, placement: Int, unit_id: String)
}

/// The curated comp list. Lineups, tiers and unit items come from
/// `hexglass/curated_comps`; placement stats are measured from real (never
/// demo) matches in the given scope whose board fields every core unit of the
/// comp. A comp with no such games has `sample_size` 0.
pub fn list_curated_comps(
  conn: Connection,
  patch: Option(String),
  rank_floor: RankTier,
  scope: DataScope,
  mode: domain.GameMode,
) -> Result(CompsResponse, Error) {
  let base_clauses = [
    "m.source_scope = ?",
    scoped_queries.visible_rows_sql("m"),
    "m.rank_tier >= ?",
    "m.is_demo = 0",
  ]
  let base_params = [
    sqlight.text(domain.scope_to_string(scope)),
    sqlight.int(domain.rank_tier_to_int(rank_floor)),
  ]
  let #(c1, p1) = case patch {
    Some(p) -> #(
      list.append(base_clauses, ["m.patch = ?"]),
      list.append(base_params, [sqlight.text(p)]),
    )
    None -> #(base_clauses, base_params)
  }
  let #(clauses, params) = case domain.game_mode_to_queue_id(mode) {
    Some(qid) -> #(
      list.append(c1, ["m.queue_id = ?"]),
      list.append(p1, [sqlight.int(qid)]),
    )
    None -> #(c1, p1)
  }
  let where_sql = "WHERE " <> string.join(clauses, " AND ")

  use totals <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM matches m " <> where_sql,
    on: conn,
    with: params,
    expecting: decode.at([0], decode.int),
  ))
  let total_games = case totals {
    [n, ..] -> n
    [] -> 0
  }

  let comps = curated_comps.all()
  let core_ids =
    comps
    |> list.flat_map(fn(c) { c.core })
    |> list.unique
  let placeholders = string.join(list.map(core_ids, fn(_) { "?" }), ", ")
  let core_dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use placement <- decode.field(2, decode.int)
    use unit_id <- decode.field(3, decode.string)
    decode.success(CoreUnitRow(
      match_key: match_id <> "|" <> puuid,
      placement:,
      unit_id:,
    ))
  }
  use core_rows <- result.try(case total_games {
    0 -> Ok([])
    _ ->
      sqlight.query(
        "SELECT u.match_id, u.puuid, m.placement, u.unit_id "
          <> "FROM match_units u JOIN matches m "
          <> "ON m.match_id = u.match_id AND m.puuid = u.puuid "
          <> where_sql
          <> " AND u.unit_id IN ("
          <> placeholders
          <> ")",
        on: conn,
        with: list.append(params, list.map(core_ids, sqlight.text)),
        expecting: core_dec,
      )
  })
  // One entry per board: its placement and the core-pool units it fields.
  let boards =
    core_rows
    |> list.group(fn(r) { r.match_key })
    |> dict.values
    |> list.filter_map(fn(rows) {
      case rows {
        [first, ..] ->
          Ok(#(first.placement, list.map(rows, fn(r) { r.unit_id })))
        [] -> Error(Nil)
      }
    })

  let tables = build_lookup_tables(load_catalog_or_empty(conn))
  Ok(CompsResponse(
    total_games:,
    comps: list.map(comps, fn(c) {
      let placements =
        list.filter_map(boards, fn(board) {
          case list.all(c.core, fn(id) { list.contains(board.1, id) }) {
            True -> Ok(board.0)
            False -> Error(Nil)
          }
        })
      curated_meta_comp(c, placements, total_games, tables)
    }),
  ))
}

fn curated_meta_comp(
  c: CuratedComp,
  placements: List(Int),
  total_games: Int,
  tables: LookupTables,
) -> MetaComp {
  let sample_size = list.length(placements)
  let sum_place = int.sum(placements)
  let avg_place = case sample_size > 0 {
    True -> int.to_float(sum_place) /. int.to_float(sample_size)
    False -> stats.lobby_prior_mean
  }
  MetaComp(
    comp_id: c.comp_id,
    name: c.name,
    tier: c.tier,
    sample_size:,
    avg_place:,
    shrunk_place: stats.bayesian_shrunk_place(
      sum_place,
      sample_size,
      stats.lobby_prior_mean,
      comp_prior_weight,
    ),
    top4_rate: stats.rate_pct(
      list.count(placements, fn(p) { p <= 4 }),
      sample_size,
    ),
    win_rate: stats.rate_pct(
      list.count(placements, fn(p) { p == 1 }),
      sample_size,
    ),
    play_rate: stats.rate_pct(sample_size, total_games),
    primary_trait_id: c.primary_trait_id,
    primary_carry_id: c.primary_carry_id,
    // Primary trait first: consumers label a comp by its first trait.
    traits: list.append(
      list.filter(c.traits, fn(t) { t.0 == c.primary_trait_id }),
      list.filter(c.traits, fn(t) { t.0 != c.primary_trait_id }),
    )
      |> list.map(fn(t) {
        let #(_, icon_path) = lookup_trait_meta(tables, t.0)
        CompTrait(
          trait_id: t.0,
          display_name: set19_catalog.trait_display_name(t.0),
          icon_path:,
          tier_level: t.1,
        )
      }),
    units: list.map(c.units, fn(unit) {
      let #(display_name, icon_path, cost) =
        lookup_unit_meta(tables, unit.unit_id)
      CompUnit(
        unit_id: unit.unit_id,
        display_name:,
        icon_path:,
        cost:,
        avg_star: int.to_float(int.max(unit.star_target, 1)),
        is_carry: unit.role == "ad_carry" || unit.role == "ap_carry",
        bis_items: list.map(unit.item_ids, fn(item_id) {
          let #(item_name, item_icon) = lookup_item_meta(tables, item_id)
          BisItemStat(
            item_id:,
            display_name: item_name,
            icon_path: item_icon,
            sample_size: 0,
            avg_place: 0.0,
            delta: 0.0,
          )
        }),
        star_target: unit.star_target,
        is_tank: unit.role == "tank",
        role: unit.role,
      )
    }),
    tank_bis: [],
    utility_items: [],
    utility_holder: "",
    force_conditions: [],
    thiefs_gloves: None,
  )
}
