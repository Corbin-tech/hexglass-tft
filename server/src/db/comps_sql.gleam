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
import hexglass/domain.{
  type BisItemStat, type CompTrait, type CompUnit, type CompsResponse,
  type DataScope, type MetaComp, type RankTier, BisItemStat, CompTrait, CompUnit,
  CompsResponse, MetaComp,
}
import hexglass/stats
import hexglass/unit_intel
import ingest/cdragon.{type Catalog}
import sqlight.{type Connection, type Error}

const comp_prior_weight = 4.0

type MatchClusterRow {
  MatchClusterRow(
    match_id: String,
    puuid: String,
    placement: Int,
    primary_trait: String,
    primary_trait_tier: Int,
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
    unit_idx: Int,
  )
}

type TraitRow {
  TraitRow(match_id: String, puuid: String, trait_id: String, tier_level: Int)
}

/// Clusters matches into canonical meta comps, ranks them into S/A/B/C tiers,
/// and aggregates core units and Top-3 BiS items per carry.
pub fn list_comps(
  conn: Connection,
  patch: Option(String),
  rank_floor: RankTier,
  scope: DataScope,
) -> Result(CompsResponse, Error) {
  let catalog = load_catalog_or_empty(conn)
  let scope_str = domain.scope_to_string(scope)
  let rank_int = domain.rank_tier_to_int(rank_floor)

  let #(where_sql, params) = case patch {
    Some(p) -> #(
      "WHERE m.source_scope = ? AND m.rank_tier >= ? AND m.patch = ?",
      [sqlight.text(scope_str), sqlight.int(rank_int), sqlight.text(p)],
    )
    None -> #("WHERE m.source_scope = ? AND m.rank_tier >= ?", [
      sqlight.text(scope_str),
      sqlight.int(rank_int),
    ])
  }

  let cluster_sql =
    "SELECT m.match_id, m.puuid, m.placement, "
    <> "COALESCE((SELECT t.trait_id FROM match_traits t WHERE t.match_id = m.match_id AND t.puuid = m.puuid ORDER BY t.tier_level DESC, t.trait_id ASC LIMIT 1), 'Flex') AS primary_trait, "
    <> "COALESCE((SELECT t.tier_level FROM match_traits t WHERE t.match_id = m.match_id AND t.puuid = m.puuid ORDER BY t.tier_level DESC, t.trait_id ASC LIMIT 1), 0) AS primary_trait_tier, "
    <> "COALESCE((SELECT u.unit_id FROM match_units u WHERE u.match_id = m.match_id AND u.puuid = m.puuid ORDER BY u.item_count DESC, u.star_level DESC, u.unit_id ASC LIMIT 1), 'Flex') AS primary_carry "
    <> "FROM matches m "
    <> where_sql

  let cluster_dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use placement <- decode.field(2, decode.int)
    use primary_trait <- decode.field(3, decode.string)
    use primary_trait_tier <- decode.field(4, decode.int)
    use primary_carry <- decode.field(5, decode.string)
    decode.success(MatchClusterRow(
      match_id:,
      puuid:,
      placement:,
      primary_trait:,
      primary_trait_tier:,
      primary_carry:,
    ))
  }

  use match_rows <- result.try(sqlight.query(
    cluster_sql,
    on: conn,
    with: params,
    expecting: cluster_dec,
  ))

  let total_games = list.length(match_rows)
  case total_games == 0 {
    True -> Ok(CompsResponse(total_games: 0, comps: []))
    False -> {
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
        "SELECT i.match_id, i.puuid, i.unit_id, i.item_id, m.placement, i.unit_idx "
        <> "FROM match_unit_items i JOIN matches m ON m.match_id = i.match_id AND m.puuid = i.puuid "
        <> where_sql
      let item_dec = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use unit_id <- decode.field(2, decode.string)
        use item_id <- decode.field(3, decode.string)
        use placement <- decode.field(4, decode.int)
        use unit_idx <- decode.field(5, decode.int)
        decode.success(ItemRow(
          match_id:,
          puuid:,
          unit_id:,
          item_id:,
          placement:,
          unit_idx:,
        ))
      }
      use item_rows <- result.try(sqlight.query(
        item_sql,
        on: conn,
        with: params,
        expecting: item_dec,
      ))

      let trait_sql =
        "SELECT t.match_id, t.puuid, t.trait_id, t.tier_level "
        <> "FROM match_traits t JOIN matches m ON m.match_id = t.match_id AND m.puuid = t.puuid "
        <> where_sql
      let trait_dec = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use trait_id <- decode.field(2, decode.string)
        use tier_level <- decode.field(3, decode.int)
        decode.success(TraitRow(match_id:, puuid:, trait_id:, tier_level:))
      }
      use trait_rows <- result.try(sqlight.query(
        trait_sql,
        on: conn,
        with: params,
        expecting: trait_dec,
      ))

      let grouped =
        list.group(match_rows, fn(r) {
          r.primary_trait <> "::" <> r.primary_carry
        })

      let comps =
        dict.to_list(grouped)
        |> list.map(fn(entry) {
          let #(comp_key, rows) = entry
          build_meta_comp(
            comp_key,
            rows,
            total_games,
            unit_rows,
            item_rows,
            trait_rows,
            catalog,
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

fn build_meta_comp(
  comp_id: String,
  rows: List(MatchClusterRow),
  total_games: Int,
  all_units: List(UnitRow),
  all_items: List(ItemRow),
  all_traits: List(TraitRow),
  catalog: Catalog,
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

  let match_key_set: Dict(String, Bool) =
    list.fold(rows, dict.new(), fn(acc, r) {
      dict.insert(acc, r.match_id <> "|" <> r.puuid, True)
    })

  let comp_units_raw =
    list.filter(all_units, fn(u) {
      dict.has_key(match_key_set, u.match_id <> "|" <> u.puuid)
    })
  let comp_items_raw =
    list.filter(all_items, fn(i) {
      dict.has_key(match_key_set, i.match_id <> "|" <> i.puuid)
    })
  let comp_traits_raw =
    list.filter(all_traits, fn(t) {
      dict.has_key(match_key_set, t.match_id <> "|" <> t.puuid)
    })

  let traits = aggregate_traits(comp_traits_raw, catalog)
  let units =
    aggregate_units(
      comp_units_raw,
      comp_items_raw,
      primary_carry_id,
      avg_place,
      catalog,
    )
  let frontline_ids =
    list.append(
      unit_intel.seven_cost_roster(),
      collab_solver.set19_collab_pool(),
    )
    |> list.filter(fn(unit) { unit.role == collab_solver.Frontline })
    |> list.map(fn(unit) { string.lowercase(unit.unit_id) })
  let tank_rows =
    list.filter(comp_items_raw, fn(row) {
      list.contains(frontline_ids, string.lowercase(row.unit_id))
      && is_tank_item(row.item_id)
    })
    |> most_observed_holder
  let tank_bis = aggregate_bis_items(tank_rows, avg_place, catalog)
  let utility_rows =
    list.filter(comp_items_raw, fn(row) {
      row.unit_id != primary_carry_id && is_utility_item(row.item_id)
    })
    |> most_observed_holder
  let utility_items = aggregate_bis_items(utility_rows, avg_place, catalog)
  let utility_holder = case utility_rows {
    [first, ..] -> lookup_unit_name(catalog, first.unit_id)
    [] -> ""
  }

  let comp_name =
    lookup_trait_name(catalog, primary_trait_id)
    <> " "
    <> lookup_unit_name(catalog, primary_carry_id)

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
  )
}

fn most_observed_holder(rows: List(ItemRow)) -> List(ItemRow) {
  let holders =
    list.group(rows, fn(row) { row.unit_id })
    |> dict.to_list
    |> list.map(fn(holder) { #(holder.0, holder.1, list.length(holder.1)) })
    |> list.sort(fn(a, b) {
      case int.compare(b.2, a.2) {
        order.Eq -> string.compare(a.0, b.0)
        other -> other
      }
    })
  case holders {
    [#(_, rows, _), ..] -> rows
    [] -> []
  }
}

fn is_tank_item(item_id: String) -> Bool {
  case item_id {
    "TFT_Item_WarmogsArmor"
    | "TFT_Item_GargoyleStoneplate"
    | "TFT_Item_Redemption"
    | "TFT_Item_BrambleVest"
    | "TFT_Item_DragonsClaw"
    | "TFT_Item_SteadfastHeart"
    | "TFT_Item_NightHarvester" -> True
    _ -> False
  }
}

fn is_utility_item(item_id: String) -> Bool {
  case item_id {
    "TFT_Item_SunfireCape"
    | "TFT_Item_Morellonomicon"
    | "TFT_Item_RedBuff"
    | "TFT_Item_RapidFireCannon"
    | "TFT_Item_LastWhisper"
    | "TFT_Item_Evenshroud"
    | "TFT_Item_SpectralGauntlet"
    | "TFT_Item_IonicSpark"
    | "TFT_Item_StatikkShiv" -> True
    _ -> False
  }
}

fn aggregate_traits(rows: List(TraitRow), catalog: Catalog) -> List(CompTrait) {
  list.group(rows, fn(r) { r.trait_id })
  |> dict.to_list
  |> list.map(fn(entry) {
    let #(trait_id, t_rows) = entry
    let max_tier =
      list.fold(t_rows, 0, fn(acc, r) { int.max(acc, r.tier_level) })
    let #(display_name, icon_path) = lookup_trait_meta(catalog, trait_id)
    CompTrait(trait_id:, display_name:, icon_path:, tier_level: max_tier)
  })
  |> list.sort(fn(a, b) { int.compare(b.tier_level, a.tier_level) })
  |> list.take(5)
}

fn aggregate_units(
  unit_rows: List(UnitRow),
  item_rows: List(ItemRow),
  primary_carry_id: String,
  comp_avg_place: Float,
  catalog: Catalog,
) -> List(CompUnit) {
  list.group(unit_rows, fn(u) { u.unit_id })
  |> dict.to_list
  |> list.map(fn(entry) {
    let #(unit_id, u_rows) = entry
    let n = list.length(u_rows)
    let sum_stars = list.fold(u_rows, 0, fn(acc, u) { acc + u.star_level })
    let sum_items = list.fold(u_rows, 0, fn(acc, u) { acc + u.item_count })
    let avg_star = case n > 0 {
      True -> int.to_float(sum_stars) /. int.to_float(n)
      False -> 1.0
    }
    let avg_items = case n > 0 {
      True -> int.to_float(sum_items) /. int.to_float(n)
      False -> 0.0
    }
    let is_carry = unit_id == primary_carry_id || avg_items >=. 1.0
    let unit_items = list.filter(item_rows, fn(i) { i.unit_id == unit_id })
    let bis_items = aggregate_bis_items(unit_items, comp_avg_place, catalog)
    let #(display_name, icon_path, cost) = lookup_unit_meta(catalog, unit_id)
    #(
      n,
      CompUnit(
        unit_id:,
        display_name:,
        icon_path:,
        cost:,
        avg_star:,
        is_carry:,
        bis_items:,
      ),
    )
  })
  |> list.sort(fn(a, b) {
    case a.1.unit_id == primary_carry_id, b.1.unit_id == primary_carry_id {
      True, False -> order.Lt
      False, True -> order.Gt
      _, _ ->
        case a.1.is_carry, b.1.is_carry {
          True, False -> order.Lt
          False, True -> order.Gt
          _, _ ->
            case int.compare(b.0, a.0) {
              order.Eq -> int.compare(b.1.cost, a.1.cost)
              other -> other
            }
        }
    }
  })
  |> list.map(fn(pair) { pair.1 })
  |> list.take(9)
}

/// Ranks carry BiS items by 3-item paired trio delta (e.g. IE/JG + Guardbreaker
/// synergy) rather than naive top-3 individual item counts. Falls back to
/// individual delta ranking when no multi-item carry games are present.
fn aggregate_bis_items(
  item_rows: List(ItemRow),
  comp_avg_place: Float,
  catalog: Catalog,
) -> List(BisItemStat) {
  let single_stats =
    list.group(item_rows, fn(i) { i.item_id })
    |> dict.to_list
    |> list.map(fn(entry) {
      let #(item_id, rows) = entry
      let sample_size = list.length(rows)
      let sum_place = list.fold(rows, 0, fn(acc, r) { acc + r.placement })
      let avg_place = case sample_size > 0 {
        True -> int.to_float(sum_place) /. int.to_float(sample_size)
        False -> comp_avg_place
      }
      let delta = stats.placement_delta(avg_place, comp_avg_place)
      let #(display_name, icon_path) = lookup_item_meta(catalog, item_id)
      #(
        item_id,
        BisItemStat(
          item_id:,
          display_name:,
          icon_path:,
          sample_size:,
          avg_place:,
          delta:,
        ),
      )
    })
    |> dict.from_list

  let board_trios =
    list.group(item_rows, fn(i) {
      #(i.match_id, i.puuid, i.unit_id, i.unit_idx)
    })
    |> dict.values
    |> list.filter_map(fn(rows) {
      let ids =
        rows
        |> list.map(fn(r) { r.item_id })
        |> list.unique
        |> list.sort(string.compare)
      case list.length(ids) >= 3, rows {
        True, [first, ..] ->
          Ok(#(list.take(ids, 3), first.match_id, first.puuid, first.placement))
        _, _ -> Error(Nil)
      }
    })
    |> list.unique

  let trio_groups =
    list.group(board_trios, fn(trio) { trio.0 })
    |> dict.to_list
    |> list.filter_map(fn(entry) {
      let #(_key, games) = entry
      case games {
        [#(ids, _, _, _), ..] -> {
          let n = list.length(games)
          let sum_place = list.fold(games, 0, fn(acc, g) { acc + g.3 })
          let avg_place = int.to_float(sum_place) /. int.to_float(n)
          let paired_delta = stats.placement_delta(avg_place, comp_avg_place)
          let synergy_bonus = paired_synergy_bonus(ids)
          Ok(#(ids, n, avg_place, paired_delta, paired_delta -. synergy_bonus))
        }
        [] -> Error(Nil)
      }
    })
    |> list.sort(fn(a, b) {
      case float.compare(a.4, b.4) {
        order.Eq -> int.compare(b.1, a.1)
        other -> other
      }
    })

  case trio_groups {
    [#(best_ids, trio_n, trio_avg, trio_delta, _score), ..] ->
      list.map(best_ids, fn(id) {
        case dict.get(single_stats, id) {
          Ok(st) ->
            BisItemStat(
              ..st,
              sample_size: trio_n,
              avg_place: trio_avg,
              delta: trio_delta,
            )
          Error(_) -> {
            let #(display_name, icon_path) = lookup_item_meta(catalog, id)
            BisItemStat(
              item_id: id,
              display_name:,
              icon_path:,
              sample_size: trio_n,
              avg_place: trio_avg,
              delta: trio_delta,
            )
          }
        }
      })
    [] ->
      dict.values(single_stats)
      |> list.sort(fn(a, b) {
        case float.compare(a.delta, b.delta) {
          order.Eq -> int.compare(b.sample_size, a.sample_size)
          other -> other
        }
      })
      |> list.take(3)
  }
}

fn paired_synergy_bonus(item_ids: List(String)) -> Float {
  let lower = list.map(item_ids, string.lowercase)
  let has = fn(sub: String) {
    list.any(lower, fn(id) { string.contains(id, sub) })
  }
  let crit_amp =
    { has("infinityedge") || has("jeweledgauntlet") }
    && { has("powergauntlet") || has("guardbreaker") }
  let caster_loop =
    { has("spearofshojin") || has("bluebuff") }
    && { has("jeweledgauntlet") || has("leviathan") || has("nashor") }
  case crit_amp, caster_loop {
    True, _ -> 0.12
    False, True -> 0.08
    False, False -> 0.0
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

fn lookup_unit_meta(catalog: Catalog, unit_id: String) -> #(String, String, Int) {
  let lower = string.lowercase(unit_id)
  let canonical =
    list.find(collab_solver.set19_collab_pool(), fn(u) {
      string.lowercase(u.unit_id) == lower
    })
  case list.find(catalog.units, fn(u) { u.api_name == unit_id }), canonical {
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

fn lookup_unit_name(catalog: Catalog, unit_id: String) -> String {
  let #(name, _, _) = lookup_unit_meta(catalog, unit_id)
  name
}

fn lookup_trait_meta(catalog: Catalog, trait_id: String) -> #(String, String) {
  case list.find(catalog.traits, fn(t) { t.api_name == trait_id }) {
    Ok(t) -> #(t.name, t.icon)
    Error(_) -> #(humanize_id(trait_id), "")
  }
}

fn lookup_trait_name(catalog: Catalog, trait_id: String) -> String {
  let #(name, _) = lookup_trait_meta(catalog, trait_id)
  name
}

fn lookup_item_meta(catalog: Catalog, item_id: String) -> #(String, String) {
  case list.find(catalog.items, fn(i) { i.api_name == item_id }) {
    Ok(i) -> #(i.name, i.icon)
    Error(_) -> #(humanize_id(item_id), "")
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
