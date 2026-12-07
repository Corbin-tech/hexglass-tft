import db/demo
import db/scoped_queries
import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import hexglass/collab_solver
import hexglass/comp_roles
import hexglass/curated_comps.{type CuratedComp}
import hexglass/domain.{
  type BisItemStat, type CompTrait, type CompUnit, type CompsResponse,
  type DataScope, type ItemInsight, type MetaComp, type RankTier, BisItemStat,
  CompTrait, CompUnit, CompsResponse, ItemInsight, MetaComp,
}
import hexglass/ratings
import hexglass/set19_catalog
import hexglass/stats
import ingest/cdragon.{type Catalog}
import sqlight.{type Connection, type Error}

const comp_prior_weight = 4.0

type MatchRow {
  MatchRow(match_id: String, puuid: String, placement: Int)
}

type MatchClusterRow {
  MatchClusterRow(
    match_key: String,
    placement: Int,
    primary_trait: String,
    primary_carry: String,
  )
}

type UnitRow {
  UnitRow(
    match_id: String,
    puuid: String,
    unit_id: String,
    star_level: Int,
    item_count: Int,
  )
}

type ItemRow {
  ItemRow(
    match_id: String,
    puuid: String,
    unit_id: String,
    item_id: String,
    placement: Int,
  )
}

type TraitRow {
  TraitRow(
    match_id: String,
    puuid: String,
    trait_id: String,
    tier_level: Int,
    /// Riot num_units (0 on rows ingested before it was stored).
    num_units: Int,
  )
}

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

/// Clusters matches into canonical meta comps, ranks them into S/A/B/C tiers,
/// and aggregates core units and Top-3 BiS items per carry.
pub fn list_comps(
  conn: Connection,
  patch: Option(String),
  rank_floor: RankTier,
  scope: DataScope,
) -> Result(CompsResponse, Error) {
  list_comps_for_mode(conn, patch, rank_floor, scope, domain.AllModes)
}

pub fn list_comps_for_mode(
  conn: Connection,
  patch: Option(String),
  rank_floor: RankTier,
  scope: DataScope,
  mode: domain.GameMode,
) -> Result(CompsResponse, Error) {
  let scope_str = domain.scope_to_string(scope)
  let rank_int = domain.rank_tier_to_int(rank_floor)

  let base_clauses = [
    "m.source_scope = ?",
    scoped_queries.visible_rows_sql("m"),
    "m.rank_tier >= ?",
    demo.live_rows_only("m"),
  ]
  let base_params = [sqlight.text(scope_str), sqlight.int(rank_int)]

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

  let match_sql =
    "SELECT m.match_id, m.puuid, m.placement FROM matches m " <> where_sql

  let match_dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use placement <- decode.field(2, decode.int)
    decode.success(MatchRow(match_id:, puuid:, placement:))
  }

  use raw_matches <- result.try(sqlight.query(
    match_sql,
    on: conn,
    with: params,
    expecting: match_dec,
  ))

  let total_games = list.length(raw_matches)
  case total_games == 0 {
    True -> Ok(CompsResponse(total_games: 0, comps: []))
    False -> {
      let tables = build_lookup_tables(load_catalog_or_empty(conn))

      let unit_sql =
        "SELECT u.match_id, u.puuid, u.unit_id, u.star_level, u.item_count "
        <> "FROM match_units u JOIN matches m ON m.match_id = u.match_id AND m.puuid = u.puuid "
        <> where_sql
      let unit_dec = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use unit_id <- decode.field(2, decode.string)
        use star_level <- decode.field(3, decode.int)
        use item_count <- decode.field(4, decode.int)
        decode.success(UnitRow(
          match_id:,
          puuid:,
          unit_id:,
          star_level:,
          item_count:,
        ))
      }
      use unit_rows <- result.try(sqlight.query(
        unit_sql,
        on: conn,
        with: params,
        expecting: unit_dec,
      ))

      let item_sql =
        "SELECT i.match_id, i.puuid, i.unit_id, i.item_id, m.placement "
        <> "FROM match_unit_items i JOIN matches m ON m.match_id = i.match_id AND m.puuid = i.puuid "
        <> where_sql
      let item_dec = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use unit_id <- decode.field(2, decode.string)
        use item_id <- decode.field(3, decode.string)
        use placement <- decode.field(4, decode.int)
        decode.success(ItemRow(
          match_id:,
          puuid:,
          unit_id:,
          item_id:,
          placement:,
        ))
      }
      use item_rows <- result.try(sqlight.query(
        item_sql,
        on: conn,
        with: params,
        expecting: item_dec,
      ))

      let trait_sql =
        "SELECT t.match_id, t.puuid, t.trait_id, t.tier_level, COALESCE(t.num_units, 0) "
        <> "FROM match_traits t JOIN matches m ON m.match_id = t.match_id AND m.puuid = t.puuid "
        <> where_sql
      let trait_dec = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use trait_id <- decode.field(2, decode.string)
        use tier_level <- decode.field(3, decode.int)
        use num_units <- decode.field(4, decode.int)
        decode.success(TraitRow(
          match_id:,
          puuid:,
          trait_id:,
          tier_level:,
          num_units:,
        ))
      }
      use trait_rows <- result.try(sqlight.query(
        trait_sql,
        on: conn,
        with: params,
        expecting: trait_dec,
      ))

      // Partition units, items, and traits once by match_key so each row is
      // visited O(1) times instead of scanning all rows for every comp.
      let units_by_match =
        group_by_key(unit_rows, fn(u) { u.match_id <> "|" <> u.puuid })
      let items_by_match =
        group_by_key(item_rows, fn(i) { i.match_id <> "|" <> i.puuid })
      let traits_by_match =
        group_by_key(trait_rows, fn(t) { t.match_id <> "|" <> t.puuid })

      // Memoize per-item-ID standard check and per-trait-ID exclusion once
      // across the small set of unique IDs instead of repeating string work
      // on every row.
      let standard_item_map =
        list.fold(item_rows, dict.new(), fn(acc, i) {
          case dict.has_key(acc, i.item_id) {
            True -> acc
            False ->
              dict.insert(
                acc,
                i.item_id,
                is_standard_meta_item(i.item_id, tables),
              )
          }
        })
      let excluded_trait_map =
        list.fold(trait_rows, dict.new(), fn(acc, t) {
          case dict.has_key(acc, t.trait_id) {
            True -> acc
            False ->
              dict.insert(
                acc,
                t.trait_id,
                is_excluded_primary_trait(t.trait_id),
              )
          }
        })

      let match_rows =
        list.map(raw_matches, fn(m) {
          let match_key = m.match_id <> "|" <> m.puuid
          let m_traits =
            dict.get(traits_by_match, match_key) |> result.unwrap([])
          let m_units = dict.get(units_by_match, match_key) |> result.unwrap([])
          MatchClusterRow(
            match_key:,
            placement: m.placement,
            primary_trait: pick_primary_trait(m_traits, excluded_trait_map),
            primary_carry: pick_primary_carry(m_units),
          )
        })

      let grouped =
        list.group(match_rows, fn(r) {
          r.primary_trait <> "::" <> r.primary_carry
        })

      let comps =
        dict.to_list(grouped)
        |> list.map(fn(entry) {
          let #(comp_key, rows) = entry
          let comp_units =
            list.flat_map(rows, fn(r) {
              dict.get(units_by_match, r.match_key) |> result.unwrap([])
            })
          let comp_all_items =
            list.flat_map(rows, fn(r) {
              dict.get(items_by_match, r.match_key) |> result.unwrap([])
            })
          let comp_traits =
            list.flat_map(rows, fn(r) {
              dict.get(traits_by_match, r.match_key) |> result.unwrap([])
            })
          build_meta_comp(
            comp_key,
            rows,
            total_games,
            comp_units,
            comp_all_items,
            comp_traits,
            standard_item_map,
            tables,
          )
        })
        |> list.sort(fn(a, b) {
          case
            int.compare(
              domain.comp_tier_rank(a.tier),
              domain.comp_tier_rank(b.tier),
            )
          {
            order.Eq -> float.compare(a.shrunk_place, b.shrunk_place)
            other -> other
          }
        })

      Ok(CompsResponse(total_games:, comps:))
    }
  }
}

fn group_by_key(
  rows: List(a),
  key_fn: fn(a) -> String,
) -> Dict(String, List(a)) {
  list.fold(rows, dict.new(), fn(acc, row) {
    let key = key_fn(row)
    let existing = dict.get(acc, key) |> result.unwrap([])
    dict.insert(acc, key, [row, ..existing])
  })
}

fn is_excluded_primary_trait(trait_id: String) -> Bool {
  let lower = string.lowercase(trait_id)
  string.contains(lower, "unique")
  || string.contains(lower, "superstar")
  || string.contains(lower, "risingstar")
  || string.contains(lower, "indietrait")
}

fn pick_primary_trait(
  traits: List(TraitRow),
  excluded_trait_map: Dict(String, Bool),
) -> String {
  let best =
    list.fold(traits, None, fn(acc, t) {
      case dict.get(excluded_trait_map, t.trait_id) |> result.unwrap(False) {
        True -> acc
        False ->
          case acc {
            None -> Some(t)
            Some(cur) ->
              case compare_trait_priority(t, cur) {
                order.Lt -> Some(t)
                _ -> acc
              }
          }
      }
    })
  case best {
    Some(t) -> t.trait_id
    None -> "Flex"
  }
}

fn compare_trait_priority(a: TraitRow, b: TraitRow) -> order.Order {
  case int.compare(b.num_units, a.num_units) {
    order.Eq ->
      case int.compare(b.tier_level, a.tier_level) {
        order.Eq -> string.compare(a.trait_id, b.trait_id)
        other -> other
      }
    other -> other
  }
}

fn pick_primary_carry(units: List(UnitRow)) -> String {
  let best =
    list.fold(units, None, fn(acc, u) {
      case acc {
        None -> Some(u)
        Some(cur) ->
          case compare_unit_priority(u, cur) {
            order.Lt -> Some(u)
            _ -> acc
          }
      }
    })
  case best {
    Some(u) -> u.unit_id
    None -> "Flex"
  }
}

fn compare_unit_priority(a: UnitRow, b: UnitRow) -> order.Order {
  case int.compare(b.item_count, a.item_count) {
    order.Eq ->
      case int.compare(b.star_level, a.star_level) {
        order.Eq -> string.compare(a.unit_id, b.unit_id)
        other -> other
      }
    other -> other
  }
}

fn build_meta_comp(
  comp_id: String,
  rows: List(MatchClusterRow),
  total_games: Int,
  comp_units_raw: List(UnitRow),
  comp_all_items_raw: List(ItemRow),
  comp_traits_raw: List(TraitRow),
  standard_item_map: Dict(String, Bool),
  tables: LookupTables,
) -> MetaComp {
  let sample_size = list.length(rows)
  let sum_place = list.fold(rows, 0, fn(acc, r) { acc + r.placement })
  let top4_count = list.count(rows, fn(r) { r.placement <= 4 })
  let win_count = list.count(rows, fn(r) { r.placement == 1 })

  let avg_place = case sample_size > 0 {
    True -> int.to_float(sum_place) /. int.to_float(sample_size)
    False -> stats.lobby_prior_mean
  }
  let shrunk_place =
    stats.bayesian_shrunk_place(
      sum_place,
      sample_size,
      stats.lobby_prior_mean,
      comp_prior_weight,
    )
  let top4_rate = stats.rate_pct(top4_count, sample_size)
  let win_rate = stats.rate_pct(win_count, sample_size)
  let play_rate = stats.rate_pct(sample_size, total_games)
  let tier = stats.assign_comp_tier(shrunk_place, top4_rate, sample_size)

  let #(primary_trait_id, primary_carry_id) = case rows {
    [first, ..] -> #(first.primary_trait, first.primary_carry)
    [] -> #("Flex", "Flex")
  }

  // Meta comps recommend repeatable standard builds only — exclude
  // conditional Artifacts, Radiant items, and Spatula/Emblem items.
  let comp_items_raw =
    list.filter(comp_all_items_raw, fn(i) {
      dict.get(standard_item_map, i.item_id) |> result.unwrap(False)
    })

  let traits = aggregate_traits(comp_traits_raw, sample_size, tables)
  let units =
    aggregate_units(
      comp_units_raw,
      comp_items_raw,
      primary_carry_id,
      set19_catalog.trait_display_name(primary_trait_id),
      sum_place,
      sample_size,
      avg_place,
      tables,
    )
  let tank_bis = compute_tank_bis(units, comp_items_raw, avg_place, tables)
  let #(utility_items, utility_holder) =
    compute_utility_bis_and_holder(units, primary_carry_id, avg_place, tables)
  let primary_carry_cost = case
    list.find(units, fn(u) { u.unit_id == primary_carry_id })
  {
    Ok(u) -> u.cost
    Error(_) -> 4
  }
  let has_full_bis = case
    list.find(units, fn(u) { u.unit_id == primary_carry_id })
  {
    Ok(u) -> list.length(u.bis_items) >= 3
    Error(_) -> False
  }
  let force_conditions =
    derive_force_conditions(
      avg_place,
      play_rate,
      top4_rate,
      primary_carry_cost,
      has_full_bis,
    )

  let comp_name =
    set19_catalog.trait_display_name(primary_trait_id)
    <> " "
    <> lookup_unit_name(tables, primary_carry_id)

  MetaComp(
    comp_id:,
    name: comp_name,
    tier:,
    sample_size:,
    avg_place:,
    shrunk_place:,
    top4_rate:,
    win_rate:,
    play_rate:,
    primary_trait_id:,
    primary_carry_id:,
    traits:,
    units:,
    tank_bis:,
    utility_items:,
    utility_holder:,
    force_conditions:,
    thiefs_gloves: thiefs_gloves_insight(
      comp_all_items_raw,
      sum_place,
      sample_size,
      tables,
    ),
  )
}

fn derive_force_conditions(
  avg_place: Float,
  play_rate: Float,
  top4_rate: Float,
  carry_cost: Int,
  has_full_bis: Bool,
) -> List(String) {
  let contest_tag = case
    ratings.is_contested_disagreement(avg_place, play_rate, top4_rate),
    play_rate <. 12.0,
    play_rate >=. 22.0
  {
    True, _, _ -> ["CONTESTED · T4 SHARE"]
    False, True, _ -> ["UNCONTESTED"]
    False, False, True -> ["CONTESTED · SCOUT"]
    False, False, False -> ["MODERATE CONTEST"]
  }
  let timing_tag = case carry_cost {
    c if c <= 3 -> ["REROLL HIT"]
    4 -> ["NEEDS 4-COST HIT"]
    _ -> ["HP / ECON-GATED"]
  }
  let floor_tag = case top4_rate >=. 60.0 {
    True -> ["HIGH TOP-4 FLOOR"]
    False -> []
  }
  let item_tag = case has_full_bis {
    True -> ["ITEMS FIT"]
    False -> []
  }
  list.flatten([contest_tag, timing_tag, floor_tag, item_tag])
}

/// One entry per non-unique trait that is active in at least half the comp's
/// games (not the union of every variant board): the most common active
/// breakpoint count, with the trait's in-game name. `tier_level` on
/// `CompTrait` carries that unit count (what the card shows). Rows stored
/// before `num_units` fall back to the breakpoint of their tier index.
fn aggregate_traits(
  rows: List(TraitRow),
  sample_size: Int,
  tables: LookupTables,
) -> List(CompTrait) {
  rows
  |> list.filter(fn(r) { !set19_catalog.is_unique_trait(r.trait_id) })
  |> list.group(fn(r) { r.trait_id })
  |> dict.to_list
  |> list.filter_map(fn(entry) {
    let #(trait_id, t_rows) = entry
    let name = set19_catalog.trait_display_name(trait_id)
    let counts =
      list.map(t_rows, fn(r) { active_count(name, r.num_units, r.tier_level) })
      |> list.filter(fn(c) { c > 0 })
    case list.length(counts) * 2 >= sample_size, modal(counts) {
      False, _ -> Error(Nil)
      True, Error(Nil) -> Error(Nil)
      True, Ok(count) -> {
        let #(_, icon_path) = lookup_trait_meta(tables, trait_id)
        Ok(CompTrait(
          trait_id:,
          display_name: name,
          icon_path:,
          tier_level: count,
        ))
      }
    }
  })
  |> list.sort(fn(a, b) {
    case int.compare(b.tier_level, a.tier_level) {
      order.Eq -> string.compare(a.display_name, b.display_name)
      other -> other
    }
  })
  |> list.take(6)
}

fn active_count(name: String, num_units: Int, tier_level: Int) -> Int {
  case num_units > 0 {
    True -> set19_catalog.snap_trait_breakpoint(name, num_units)
    False ->
      collab_solver.trait_breakpoints(name)
      |> list.drop(tier_level - 1)
      |> list.first
      |> result.unwrap(0)
  }
}

/// Most frequent value; ties go to the larger value.
fn modal(values: List(Int)) -> Result(Int, Nil) {
  values
  |> list.group(fn(v) { v })
  |> dict.to_list
  |> list.sort(fn(a, b) {
    case int.compare(list.length(b.1), list.length(a.1)) {
      order.Eq -> int.compare(b.0, a.0)
      other -> other
    }
  })
  |> list.first
  |> result.map(fn(pair) { pair.0 })
}

fn aggregate_units(
  unit_rows: List(UnitRow),
  item_rows: List(ItemRow),
  primary_carry_id: String,
  primary_trait_name: String,
  comp_sum_place: Int,
  comp_sample_size: Int,
  comp_avg_place: Float,
  tables: LookupTables,
) -> List(CompUnit) {
  let items_by_unit = group_by_key(item_rows, fn(i) { i.unit_id })

  // Per-unit appearance count, average stars and average items.
  let stats_by_unit =
    list.group(unit_rows, fn(u) { u.unit_id })
    |> dict.to_list
    |> list.map(fn(entry) {
      let #(unit_id, u_rows) = entry
      let n = list.length(u_rows)
      let nf = int.to_float(int.max(n, 1))
      let stars = list.fold(u_rows, 0, fn(acc, u) { acc + u.star_level })
      let items = list.fold(u_rows, 0, fn(acc, u) { acc + u.item_count })
      #(unit_id, n, int.to_float(stars) /. nf, int.to_float(items) /. nf)
    })
  // Roles come from what each unit builds (comp_roles.assign_roles): damage
  // builds are carries (AP or AD), the heaviest defensive build is the main
  // tank, catalog Utility units are util. A bruiser like Jax with
  // Bloodthirster + Titan's is a carry even though the catalog lists him as
  // frontline.
  let roles =
    stats_by_unit
    |> list.map(fn(s) {
      let u_items = dict.get(items_by_unit, s.0) |> result.unwrap([])
      item_profile(s.0, s.1, u_items)
    })
    |> comp_roles.assign_roles(comp_sample_size)
  let role_of = fn(unit_id) {
    list.key_find(roles, unit_id) |> result.unwrap("")
  }
  let item_carries =
    list.filter_map(roles, fn(r) {
      case r.1 == "ad_carry" || r.1 == "ap_carry" {
        True -> Ok(r.0)
        False -> Error(Nil)
      }
    })
  // Fallback without item data: non-frontline units that hold 2+ items in at
  // least 30% of games, the clustering key's unit first.
  let carries = case item_carries {
    [] ->
      stats_by_unit
      |> list.filter(fn(s) {
        !comp_roles.role_is_frontline(s.0)
        && s.3 >=. 2.0
        && s.1 * 10 >= comp_sample_size * 3
      })
      |> list.sort(fn(a, b) {
        case a.0 == primary_carry_id, b.0 == primary_carry_id {
          True, False -> order.Lt
          False, True -> order.Gt
          _, _ -> float.compare(b.3, a.3)
        }
      })
      |> list.take(2)
      |> list.map(fn(s) { s.0 })
    found -> found
  }
  let is_carry = fn(unit_id) { list.contains(carries, unit_id) }
  let unit_stats = fn(r: #(Int, String, String, String, Int, Float, Float)) {
    comp_roles.UnitStats(
      unit_id: r.1,
      cost: r.4,
      avg_star: r.5,
      avg_items: r.6,
      is_carry: is_carry(r.1),
      is_tank: False,
    )
  }
  let rank_of = fn(unit_id) {
    case is_carry(unit_id), role_of(unit_id) {
      True, _ -> 0
      False, "tank" -> 1
      False, "util" -> 2
      False, _ -> 3
    }
  }
  let ranked =
    stats_by_unit
    |> list.map(fn(s) {
      let #(unit_id, n, avg_star, avg_items) = s
      let #(display_name, icon_path, cost) = lookup_unit_meta(tables, unit_id)
      #(n, unit_id, display_name, icon_path, cost, avg_star, avg_items)
    })
    // Frequency decides which 9 units make the final board.
    |> list.sort(fn(a, b) {
      case int.compare(b.0, a.0) {
        order.Eq -> int.compare(b.4, a.4)
        other -> other
      }
    })
    |> list.take(9)
    // Then carries go leftmost, then the tank, util, and the rest.
    |> list.sort(fn(a, b) {
      case int.compare(rank_of(a.1), rank_of(b.1)) {
        order.Eq ->
          case int.compare(b.0, a.0) {
            order.Eq -> int.compare(b.4, a.4)
            other -> other
          }
        other -> other
      }
    })
  let main_tank = case list.find(roles, fn(r) { r.1 == "tank" }) {
    Ok(r) -> Some(r.0)
    Error(_) -> ranked |> list.map(unit_stats) |> comp_roles.main_tank_id
  }
  let targets =
    ranked
    |> list.map(fn(r) {
      comp_roles.UnitStats(..unit_stats(r), is_tank: Some(r.1) == main_tank)
    })
    |> comp_roles.star_targets(primary_trait_name)
  list.map(ranked, fn(r) {
    let #(_, unit_id, display_name, icon_path, cost, avg_star, _) = r
    let carry = is_carry(unit_id)
    let tank = Some(unit_id) == main_tank
    let unit_items = dict.get(items_by_unit, unit_id) |> result.unwrap([])
    CompUnit(
      unit_id:,
      display_name:,
      icon_path:,
      cost:,
      avg_star:,
      is_carry: carry,
      bis_items: aggregate_bis_items(
        unit_id,
        carry || tank,
        unit_items,
        comp_sum_place,
        comp_sample_size,
        comp_avg_place,
        tables,
      ),
      star_target: list.key_find(targets, unit_id) |> result.unwrap(0),
      is_tank: tank,
      role: case carry, tank, role_of(unit_id) {
        True, _, "ap_carry" -> "ap_carry"
        True, _, _ -> "ad_carry"
        False, True, _ -> "tank"
        False, False, "util" -> "util"
        False, False, _ -> ""
      },
    )
  })
}

/// Item-kind totals for one unit across the comp's games.
fn item_profile(
  unit_id: String,
  games: Int,
  unit_items: List(ItemRow),
) -> comp_roles.ItemProfile {
  list.fold(
    unit_items,
    comp_roles.ItemProfile(
      unit_id:,
      games:,
      ad: 0.0,
      ap: 0.0,
      flex: 0.0,
      defense: 0.0,
    ),
    fn(acc, i) {
      case set19_catalog.item_kind(i.item_id) {
        set19_catalog.AdItem -> comp_roles.ItemProfile(..acc, ad: acc.ad +. 1.0)
        set19_catalog.ApItem -> comp_roles.ItemProfile(..acc, ap: acc.ap +. 1.0)
        set19_catalog.FlexItem ->
          comp_roles.ItemProfile(..acc, flex: acc.flex +. 1.0)
        set19_catalog.DefenseItem ->
          comp_roles.ItemProfile(..acc, defense: acc.defense +. 1.0)
        set19_catalog.OtherItem -> acc
      }
    },
  )
}

const thiefs_gloves = "TFT_Item_ThiefsGloves"

/// A unit's BiS: its most-built real items, never Thief's Gloves (it makes
/// random items, so it is reported as a comp insight). Items built in at
/// least a quarter as many games as the unit's most-built item are ranked by
/// shrunk average placement, so a 1-game outlier cannot win. Each item keeps
/// its own sample size. Carries and the main tank get a full 3-item strip.
fn aggregate_bis_items(
  unit_id: String,
  needs_full_build: Bool,
  item_rows: List(ItemRow),
  comp_sum_place: Int,
  comp_sample_size: Int,
  comp_avg_place: Float,
  tables: LookupTables,
) -> List(BisItemStat) {
  let deduped =
    list.fold(item_rows, dict.new(), fn(acc, i) {
      case i.item_id == thiefs_gloves {
        True -> acc
        False -> dict.insert(acc, #(i.match_id, i.puuid, i.item_id), i)
      }
    })
    |> dict.values

  let singles =
    deduped
    |> list.group(fn(i) { i.item_id })
    |> dict.to_list
    |> list.map(fn(entry) {
      let #(item_id, rows) = entry
      let n = list.length(rows)
      let sum_place = list.fold(rows, 0, fn(acc, r) { acc + r.placement })
      let #(display_name, icon_path) = lookup_item_meta(tables, item_id)
      let stat =
        BisItemStat(
          item_id:,
          display_name:,
          icon_path:,
          sample_size: n,
          avg_place: int.to_float(sum_place) /. int.to_float(n),
          delta: stats.adjusted_placement_delta(
            sum_place,
            n,
            comp_sum_place,
            comp_sample_size,
          ),
        )
      #(
        stat,
        stats.bayesian_shrunk_place(sum_place, n, comp_avg_place, bis_prior),
      )
    })
  let most_built =
    list.fold(singles, 0, fn(acc, s) { int.max(acc, { s.0 }.sample_size) })
  let base_items =
    singles
    |> list.filter(fn(s) { { s.0 }.sample_size * 4 >= most_built })
    |> list.sort(fn(a, b) {
      case float.compare(a.1, b.1) {
        order.Eq -> int.compare({ b.0 }.sample_size, { a.0 }.sample_size)
        other -> other
      }
    })
    |> list.take(3)
    |> list.map(fn(s) { s.0 })
  case needs_full_build && list.length(base_items) < 3 {
    True -> pad_carry_bis_to_3(unit_id, base_items, comp_avg_place, tables)
    False -> base_items
  }
}

/// Prior weight for BiS item placement shrinkage (in games).
const bis_prior = 4.0

/// Thief's Gloves in this comp: games where any unit held it, their average
/// placement and delta vs the comp, and the unit that held it most.
fn thiefs_gloves_insight(
  comp_items: List(ItemRow),
  comp_sum_place: Int,
  comp_sample_size: Int,
  tables: LookupTables,
) -> Option(ItemInsight) {
  let tg_rows = list.filter(comp_items, fn(i) { i.item_id == thiefs_gloves })
  let games =
    tg_rows
    |> list.group(fn(i) { i.match_id <> "|" <> i.puuid })
    |> dict.values
    |> list.filter_map(list.first)
  case games {
    [] -> None
    _ -> {
      let n = list.length(games)
      let sum_place = list.fold(games, 0, fn(acc, g) { acc + g.placement })
      let holder =
        tg_rows
        |> list.group(fn(i) { i.unit_id })
        |> dict.to_list
        |> list.sort(fn(a, b) {
          int.compare(list.length(b.1), list.length(a.1))
        })
        |> list.first
        |> result.map(fn(pair) { pair.0 })
        |> result.unwrap("")
      Some(ItemInsight(
        item_id: thiefs_gloves,
        holder_id: holder,
        holder_name: lookup_unit_name(tables, holder),
        sample_size: n,
        avg_place: int.to_float(sum_place) /. int.to_float(n),
        delta: stats.adjusted_placement_delta(
          sum_place,
          n,
          comp_sum_place,
          comp_sample_size,
        ),
      ))
    }
  }
}

fn pad_carry_bis_to_3(
  unit_id: String,
  existing: List(BisItemStat),
  comp_avg_place: Float,
  tables: LookupTables,
) -> List(BisItemStat) {
  let existing_ids = list.map(existing, fn(i) { string.lowercase(i.item_id) })
  let defaults = role_default_bis_ids(tables, unit_id)
  let extras =
    defaults
    |> list.filter(fn(id) { !list.contains(existing_ids, string.lowercase(id)) })
    |> list.map(fn(id) {
      let #(display_name, icon_path) = lookup_item_meta(tables, id)
      BisItemStat(
        item_id: id,
        display_name:,
        icon_path:,
        sample_size: 1,
        avg_place: comp_avg_place,
        delta: 0.0,
      )
    })
  list.append(existing, extras) |> list.take(3)
}

fn role_default_bis_ids(tables: LookupTables, unit_id: String) -> List(String) {
  case dict.get(tables.collab_units, string.lowercase(unit_id)) {
    Ok(u) -> {
      let champion_defaults =
        u.bis_items
        |> list.filter_map(fn(item_name) {
          tables.set19_items
          |> dict.values
          |> list.find(fn(item) { item.name == item_name })
          |> result.map(fn(item) { item.api_name })
        })
      case champion_defaults {
        [] ->
          case u.role {
            collab_solver.AdCarry -> [
              "TFT_Item_InfinityEdge",
              "TFT_Item_PowerGauntlet",
              "TFT_Item_GuinsoosRageblade",
            ]
            collab_solver.Frontline -> [
              "TFT_Item_WarmogsArmor",
              "TFT_Item_GargoyleStoneplate",
              "TFT_Item_NightHarvester",
            ]
            _ -> [
              "TFT_Item_SpearOfShojin",
              "TFT_Item_JeweledGauntlet",
              "TFT_Item_PowerGauntlet",
            ]
          }
        ids -> ids
      }
    }
    Error(_) -> [
      "TFT_Item_SpearOfShojin",
      "TFT_Item_GuinsoosRageblade",
      "TFT_Item_PowerGauntlet",
    ]
  }
}

fn is_tank_item_id(item_id: String) -> Bool {
  case string.lowercase(item_id) {
    "tft_item_warmogsarmor"
    | "tft_item_gargoylestoneplate"
    | "tft_item_nightharvester"
    | "tft_item_dragonsclaw"
    | "tft_item_bramblevest"
    | "tft_item_redemption"
    | "tft_item_crownguard" -> True
    _ -> False
  }
}

fn compute_tank_bis(
  units: List(CompUnit),
  item_rows: List(ItemRow),
  comp_avg_place: Float,
  tables: LookupTables,
) -> List(BisItemStat) {
  let observed =
    item_rows
    |> list.filter(fn(r) { is_tank_item_id(r.item_id) })
    |> list.group(fn(r) { r.item_id })
    |> dict.to_list
    |> list.map(fn(entry) {
      let #(item_id, rows) = entry
      let n = list.length(rows)
      let sum_p = list.fold(rows, 0, fn(acc, r) { acc + r.placement })
      let avg = int.to_float(sum_p) /. int.to_float(int.max(1, n))
      let #(display_name, icon_path) = lookup_item_meta(tables, item_id)
      BisItemStat(
        item_id:,
        display_name:,
        icon_path:,
        sample_size: n,
        avg_place: avg,
        delta: stats.placement_delta(avg, comp_avg_place),
      )
    })
    |> list.sort(fn(a, b) { float.compare(a.delta, b.delta) })

  let _ = units
  let fallback_ids = [
    "TFT_Item_WarmogsArmor",
    "TFT_Item_GargoyleStoneplate",
    "TFT_Item_NightHarvester",
  ]
  let existing_ids = list.map(observed, fn(i) { string.lowercase(i.item_id) })
  let padded =
    fallback_ids
    |> list.filter(fn(id) { !list.contains(existing_ids, string.lowercase(id)) })
    |> list.map(fn(id) {
      let #(display_name, icon_path) = lookup_item_meta(tables, id)
      BisItemStat(
        item_id: id,
        display_name:,
        icon_path:,
        sample_size: 1,
        avg_place: comp_avg_place,
        delta: 0.0,
      )
    })
  list.append(observed, padded) |> list.take(3)
}

fn compute_utility_bis_and_holder(
  units: List(CompUnit),
  primary_carry_id: String,
  comp_avg_place: Float,
  tables: LookupTables,
) -> #(List(BisItemStat), String) {
  let lower_carry = string.lowercase(primary_carry_id)
  let is_ad = case dict.get(tables.collab_units, lower_carry) {
    Ok(u) -> u.role == collab_solver.AdCarry
    Error(_) -> False
  }
  let util_ids = case is_ad {
    True -> [
      "TFT_Item_SpectralGauntlet",
      "TFT_Item_RapidFireCannon",
      "TFT_Item_LastWhisper",
    ]
    False -> [
      "TFT_Item_IonicSpark",
      "TFT_Item_Morellonomicon",
      "TFT_Item_StatikkShiv",
    ]
  }
  let util_items =
    list.map(util_ids, fn(id) {
      let #(display_name, icon_path) = lookup_item_meta(tables, id)
      BisItemStat(
        item_id: id,
        display_name:,
        icon_path:,
        sample_size: 1,
        avg_place: comp_avg_place,
        delta: -0.15,
      )
    })
  let holder =
    units
    |> list.filter(fn(u) { string.lowercase(u.unit_id) != lower_carry })
    |> list.sort(fn(a, b) { int.compare(b.cost, a.cost) })
    |> fn(candidates) {
      case candidates {
        [best, ..] -> best.display_name
        [] -> "Secondary Frontline / Support"
      }
    }
  #(util_items, holder)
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

fn lookup_unit_name(tables: LookupTables, unit_id: String) -> String {
  let #(name, _, _) = lookup_unit_meta(tables, unit_id)
  name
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

fn is_standard_meta_item(item_id: String, tables: LookupTables) -> Bool {
  let #(display_name, _) = lookup_item_meta(tables, item_id)
  let lower_id = string.lowercase(item_id)
  let lower_name = string.lowercase(display_name)
  let is_conditional_keyword =
    string.contains(lower_id, "ornn")
    || string.contains(lower_id, "artifact")
    || string.contains(lower_id, "radiant")
    || string.contains(lower_id, "emblem")
    || string.contains(lower_id, "spatula")
    || string.contains(lower_id, "fryingpan")
    || string.contains(lower_id, "tactician")
    || string.contains(lower_name, "radiant")
    || string.contains(lower_name, "emblem")
    || string.contains(lower_name, "artifact")
    || string.contains(lower_name, "spatula")
    || string.contains(lower_name, "tactician")
  case is_conditional_keyword {
    True -> False
    False ->
      set19_catalog.classify_item(item_id, display_name)
      == set19_catalog.RegularItem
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
