import db/demo
import db/scoped_queries
import gleam/dict
import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/augment_tiers
import hexglass/domain.{
  type ExplorerFilter, type ExplorerQuery, type ExplorerResponse,
  type SortColumn, type StatBucket, ByAugment, ByCarryTrio, ByItem, ByTrait,
  ByUnit, ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit,
  ExplorerResponse, HasAugment, HasItem, HasTrait, HasUnit, SortByAvgPlace,
  SortByDelta, SortBySampleSize, SortByTop4Rate, SortByWinRate, StatBucket,
}
import hexglass/explorer_query
import hexglass/set19_catalog
import hexglass/stats
import sqlight.{type Connection, type Error, type Value}

pub type CompiledQuery {
  CompiledQuery(sql: String, params: List(Value))
}

type RawRow {
  RawRow(
    entity_id: String,
    n: Int,
    sum_place: Int,
    sum_sq_place: Int,
    avg_place: Float,
    delta: Float,
    top4_rate: Float,
    win_rate: Float,
    total_games: Int,
    base_avg: Float,
    base_top4: Float,
    base_win: Float,
  )
}

pub fn compile(query: ExplorerQuery) -> CompiledQuery {
  compile_for_mode(query, domain.AllModes)
}

pub fn compile_for_mode(
  query: ExplorerQuery,
  mode: domain.GameMode,
) -> CompiledQuery {
  let base_clauses = [
    "m.source_scope = ?",
    scoped_queries.visible_rows_sql("m"),
    "m.rank_tier >= ?",
    demo.live_rows_only("m"),
  ]
  let base_params = [
    sqlight.text(domain.scope_to_string(query.scope)),
    sqlight.int(domain.rank_tier_to_int(query.rank_floor)),
  ]
  let #(base_clauses, base_params) = case domain.game_mode_to_queue_id(mode) {
    Some(qid) -> #(
      list.append(base_clauses, ["m.queue_id = ?"]),
      list.append(base_params, [sqlight.int(qid)]),
    )
    None -> #(base_clauses, base_params)
  }

  let #(clauses_with_patch, params_with_patch) = case query.patch {
    Some(p) -> #(
      list.append(base_clauses, ["m.patch = ?"]),
      list.append(base_params, [sqlight.text(p)]),
    )
    None -> #(base_clauses, base_params)
  }

  let unit_filter_ids =
    list.filter_map(query.filters, fn(filter) {
      case filter {
        HasUnit(unit_id, ..) -> Ok(string.lowercase(unit_id))
        _ -> Error(Nil)
      }
    })
  let #(where_clauses, filter_params) =
    list.fold(
      query.filters,
      #(clauses_with_patch, params_with_patch),
      fn(acc, filter) {
        let #(clauses, params) = acc
        let bound_to_unit = case filter {
          HasItem(_, Some(holder)) | domain.CleanSample(Some(holder)) ->
            list.contains(unit_filter_ids, string.lowercase(holder))
          _ -> False
        }
        case bound_to_unit {
          True -> acc
          False -> {
            let #(clause, next_params) = compile_filter(filter, query.filters)
            #(list.append(clauses, [clause]), list.append(params, next_params))
          }
        }
      },
    )

  let where_sql = string.join(where_clauses, " AND ")

  let #(pivot_join, entity_expr, pivot_params) = case query.pivot {
    ByUnit -> #(
      "JOIN match_units p ON p.match_id = f.match_id AND p.puuid = f.puuid",
      "p.unit_id",
      [],
    )
    ByItem -> {
      let #(item_source, holder_params) = case
        explorer_query.single_unit_filter_id(query.filters)
      {
        Some(unit_id) -> holder_item_source(unit_id, query.filters)
        None -> #(
          "FROM match_unit_items i
           WHERE (i.match_id, i.puuid) IN (SELECT match_id, puuid FROM filtered)",
          [],
        )
      }
      #("JOIN (
           SELECT DISTINCT match_id, puuid, item_id
           " <> item_source <> "
             AND LOWER(i.item_id) NOT LIKE '%changeme%'
             AND LOWER(i.item_id) NOT LIKE '%dangerousitem%'
             AND LOWER(i.item_id) NOT LIKE '%heavenlyprayer%'
             AND LOWER(i.item_id) NOT LIKE '%uniqueitem%'
             AND LOWER(i.item_id) NOT LIKE '%prismaticquestitem%'
             AND LOWER(i.item_id) NOT LIKE '%consumable%'
         ) p ON p.match_id = f.match_id AND p.puuid = f.puuid", "p.item_id", holder_params)
    }
    ByTrait -> #(
      "JOIN match_traits p ON p.match_id = f.match_id AND p.puuid = f.puuid",
      "p.trait_id || ':' || p.tier_level",
      [],
    )
    ByAugment -> #(
      "JOIN match_augments p ON p.match_id = f.match_id AND p.puuid = f.puuid AND p.was_picked = 1",
      "p.augment_id",
      [],
    )
    domain.ByHolder(item_id) -> holder_pivot_source(item_id, query.filters)
    ByCarryTrio(unit_id) -> {
      let #(item_source, holder_params) =
        holder_item_source(unit_id, query.filters)
      let #(equippable, equippable_params) = equippable_item_condition()
      #("JOIN (
         SELECT DISTINCT match_id, puuid, trio
         FROM (
           SELECT
             match_id,
             puuid,
             MAX(CASE WHEN rn = 1 THEN item_id END) || '+' ||
             MAX(CASE WHEN rn = 2 THEN item_id END) || '+' ||
             MAX(CASE WHEN rn = 3 THEN item_id END) AS trio
           FROM (
             SELECT match_id, puuid, unit_id, unit_idx, item_id,
               ROW_NUMBER() OVER (
                 PARTITION BY match_id, puuid, unit_id, unit_idx
                 ORDER BY item_id, slot_idx
               ) AS rn
             " <> item_source <> "
               AND " <> equippable <> "
           ) ranked
           GROUP BY match_id, puuid, unit_id, unit_idx
           HAVING COUNT(*) = 3
         ) builds
       ) p ON p.match_id = f.match_id AND p.puuid = f.puuid", "p.trio", list.append(
        holder_params,
        equippable_params,
      ))
    }
  }

  let order_by_sql = sort_column_to_sql(query.sort_by)

  // ByItem pivots must drop non-stat items (consumables, reforgers, quest
  // items) BEFORE the LIMIT 150 cap: filtering after it under-fills the
  // page. The substring semantics of `set19_catalog.is_excluded_item` are
  // reproduced with bound NOT LIKE patterns.
  let #(item_exclusion_sql, item_exclusion_params) = case query.pivot {
    ByItem -> {
      let clauses =
        list.map(set19_catalog.excluded_item_id_parts(), fn(_) {
          "LOWER(entity_id) NOT LIKE ?"
        })
      case clauses {
        [] -> #("", [])
        _ -> {
          let params =
            list.map(set19_catalog.excluded_item_id_parts(), fn(part) {
              sqlight.text("%" <> part <> "%")
            })
          #(" AND (" <> string.join(clauses, " AND ") <> ")", params)
        }
      }
    }
    _ -> #("", [])
  }

  let sql = "
    WITH filtered AS (
      SELECT m.match_id, m.puuid, m.placement
      FROM matches m
      WHERE " <> where_sql <> "
    ),
    baseline AS (
      SELECT
        COUNT(*) AS total_games,
        COALESCE(AVG(placement), 4.5) AS base_avg,
        COALESCE(AVG(CASE WHEN placement <= 4 THEN 100.0 ELSE 0.0 END), 0.0) AS base_top4,
        COALESCE(AVG(CASE WHEN placement = 1  THEN 100.0 ELSE 0.0 END), 0.0) AS base_win
      FROM filtered
    ),
    pivot_rows AS (
    SELECT
      " <> entity_expr <> " AS entity_id,
      COUNT(*) AS n,
      SUM(f.placement) AS sum_place,
      SUM(f.placement * f.placement) AS sum_sq_place,
      AVG(f.placement) AS avg_place,
      AVG(f.placement) - b.base_avg AS delta,
      AVG(CASE WHEN f.placement <= 4 THEN 100.0 ELSE 0.0 END) AS top4_rate,
      AVG(CASE WHEN f.placement = 1  THEN 100.0 ELSE 0.0 END) AS win_rate,
      ROW_NUMBER() OVER (ORDER BY " <> order_by_sql <> ") AS row_order
    FROM filtered f
    " <> pivot_join <> "
    CROSS JOIN baseline b
    GROUP BY entity_id
    HAVING COUNT(*) >= ?" <> item_exclusion_sql <> "
    ORDER BY row_order
    LIMIT 150
    )
    SELECT p.entity_id, p.n, p.sum_place, p.sum_sq_place, p.avg_place,
      p.delta, p.top4_rate, p.win_rate,
      b.total_games, b.base_avg, b.base_top4, b.base_win
    FROM baseline b
    LEFT JOIN pivot_rows p ON TRUE
    ORDER BY p.row_order
    "

  CompiledQuery(
    sql: sql,
    params: list.flatten([
      filter_params,
      pivot_params,
      [sqlight.int(query.min_sample)],
      item_exclusion_params,
    ]),
  )
}

pub fn execute(
  conn: Connection,
  query: ExplorerQuery,
) -> Result(ExplorerResponse, Error) {
  execute_for_mode(conn, query, domain.AllModes)
}

pub fn execute_for_mode(
  conn: Connection,
  query: ExplorerQuery,
  mode: domain.GameMode,
) -> Result(ExplorerResponse, Error) {
  let compiled = compile_for_mode(query, mode)
  use raw_rows <- result.try(sqlight.query(
    compiled.sql,
    on: conn,
    with: compiled.params,
    expecting: response_row_decoder(),
  ))

  case raw_rows {
    [] -> Ok(ExplorerResponse(0, stats.lobby_prior_mean, 0.0, 0.0, []))
    [#(total_games, base_avg, base_top4, base_win, _), ..] -> {
      let rows =
        list.filter_map(raw_rows, fn(row) {
          case row.4 {
            Some(r) -> Ok(r)
            None -> Error(Nil)
          }
        })
      // Excluded non-stat items are filtered inside the pivot CTE (before
      // the LIMIT cap), so the Gleam side no longer drops rows post-query.
      let normalized_rows = case query.pivot {
        ByTrait -> snap_and_merge_trait_rows(rows, query.sort_by)
        _ -> rows
      }
      let buckets =
        list.map(normalized_rows, fn(r) {
          let label = case query.pivot {
            ByItem -> resolve_item_label(r.entity_id)
            ByAugment -> resolve_augment_label(r.entity_id)
            _ -> r.entity_id
          }
          StatBucket(
            entity_id: r.entity_id,
            display_name: label,
            sample_size: r.n,
            avg_place: r.avg_place,
            delta: r.delta,
            shrunk_place: stats.bayesian_shrunk_place(
              r.sum_place,
              r.n,
              r.base_avg,
              stats.default_prior_weight,
            ),
            top4_rate: r.top4_rate,
            win_rate: r.win_rate,
            pick_rate: stats.rate_pct(r.n, r.total_games),
            ci95: stats.ci95_half_width(r.sum_place, r.sum_sq_place, r.n),
            worst_case: stats.worst_case_shrunk_place(
              r.sum_place,
              r.sum_sq_place,
              r.n,
              r.base_avg,
              stats.default_prior_weight,
            ),
          )
        })
      // T-134: rank binomial rate sorts by 95% Wilson lower bound so 1/1=100%
      // rows never outrank solid samples.
      let ranked_buckets = case query.sort_by {
        SortByTop4Rate ->
          list.sort(buckets, fn(a, b) {
            float.compare(
              stats.wilson_lower_pct(b.top4_rate, b.sample_size),
              stats.wilson_lower_pct(a.top4_rate, a.sample_size),
            )
          })
        SortByWinRate ->
          list.sort(buckets, fn(a, b) {
            float.compare(
              stats.wilson_lower_pct(b.win_rate, b.sample_size),
              stats.wilson_lower_pct(a.win_rate, a.sample_size),
            )
          })
        _ -> buckets
      }
      let final_buckets = case
        query.pivot,
        query.filters,
        query.min_sample,
        rows
      {
        ByItem, [], min_n, [_, ..] if min_n <= 1 ->
          merge_missing_set19_items(ranked_buckets, base_avg)
        _, _, _, _ -> ranked_buckets
      }
      Ok(ExplorerResponse(
        baseline_games: total_games,
        baseline_avg_place: base_avg,
        baseline_top4_rate: base_top4,
        baseline_win_rate: base_win,
        rows: final_buckets,
      ))
    }
  }
}

/// Ensures every Set 19 Regular item, Ornn Artifact, Radiant item, and Emblem
/// is present in Data Explorer `ITEMS` (sorted after observed match rows) so
/// `REGULAR | ARTIFACTS | RADIANT | EMBLEMS` sub-filters never miss catalog items.
fn merge_missing_set19_items(
  observed: List(StatBucket),
  base_avg: Float,
) -> List(StatBucket) {
  let seen = list.map(observed, fn(b) { string.lowercase(b.entity_id) })
  let extras =
    set19_catalog.all_set19_items()
    |> list.filter(fn(item) {
      item.category != set19_catalog.ComponentItem
      && !list.contains(seen, string.lowercase(item.api_name))
    })
    |> list.map(fn(item) {
      StatBucket(
        entity_id: item.api_name,
        display_name: item.name,
        sample_size: 0,
        avg_place: base_avg,
        delta: 0.0,
        shrunk_place: base_avg,
        top4_rate: 50.0,
        win_rate: 12.5,
        pick_rate: 0.0,
        ci95: 0.0,
        worst_case: base_avg,
      )
    })
  list.append(observed, extras)
}

fn resolve_item_label(item_id: String) -> String {
  let lower = string.lowercase(item_id)
  case
    list.find(set19_catalog.all_set19_items(), fn(i) {
      string.lowercase(i.api_name) == lower
    })
  {
    Ok(found) -> found.name
    Error(_) -> item_id
  }
}

/// T-110: augment rows show the curated display name. Exact ID match only,
/// ignoring case (the ledger stores lowercase IDs).
fn resolve_augment_label(augment_id: String) -> String {
  let lower = string.lowercase(augment_id)
  case
    list.find(augment_tiers.set19_curated_tiers(), fn(e) {
      string.lowercase(e.augment_id) == lower
    })
  {
    Ok(found) -> found.name
    Error(_) -> augment_id
  }
}

fn snap_and_merge_trait_rows(
  rows: List(RawRow),
  sort_by: SortColumn,
) -> List(RawRow) {
  let grouped =
    list.fold(rows, dict.new(), fn(acc, r) {
      let #(trait_id, raw_count) = case string.split(r.entity_id, ":") {
        [id, cnt_str] ->
          case int.parse(cnt_str) {
            Ok(c) -> #(id, c)
            Error(_) -> #(id, 1)
          }
        _ -> #(r.entity_id, 1)
      }
      let clean_name = clean_trait_display(trait_id)
      let bp = set19_catalog.snap_trait_breakpoint(clean_name, raw_count)
      case bp <= 0 {
        True -> acc
        False -> {
          let key = trait_id <> ":" <> int.to_string(bp)
          case dict.get(acc, key) {
            Error(_) -> dict.insert(acc, key, RawRow(..r, entity_id: key))
            Ok(prev) -> {
              let n = prev.n + r.n
              let sum_p = prev.sum_place + r.sum_place
              let sum_sq = prev.sum_sq_place + r.sum_sq_place
              let nf = int.to_float(int.max(1, n))
              let avg = int.to_float(sum_p) /. nf
              let prev_f = int.to_float(prev.n)
              let r_f = int.to_float(r.n)
              let top4 =
                { prev.top4_rate *. prev_f +. r.top4_rate *. r_f } /. nf
              let win = { prev.win_rate *. prev_f +. r.win_rate *. r_f } /. nf
              dict.insert(
                acc,
                key,
                RawRow(
                  ..prev,
                  n: n,
                  sum_place: sum_p,
                  sum_sq_place: sum_sq,
                  avg_place: avg,
                  delta: avg -. prev.base_avg,
                  top4_rate: top4,
                  win_rate: win,
                ),
              )
            }
          }
        }
      }
    })
  let shrunk = fn(r: RawRow) {
    stats.bayesian_shrunk_place(
      r.sum_place,
      r.n,
      r.base_avg,
      stats.default_prior_weight,
    )
  }
  dict.values(grouped)
  |> list.sort(fn(a, b) {
    case sort_by {
      SortByAvgPlace | SortByDelta -> float.compare(shrunk(a), shrunk(b))
      SortByTop4Rate -> float.compare(b.top4_rate, a.top4_rate)
      SortByWinRate -> float.compare(b.win_rate, a.win_rate)
      SortBySampleSize -> int.compare(b.n, a.n)
    }
  })
}

fn clean_trait_display(trait_id: String) -> String {
  let stripped =
    trait_id
    |> string.replace("TFT19_", "")
    |> string.replace("Set19_", "")
  case string.lowercase(stripped) {
    "kda" -> "K/DA"
    "truedamage" -> "True Damage"
    "ionicspark" -> "Ionic Spark"
    "beachpop" -> "Beach Pop"
    "gufeng" -> "Gu Feng"
    "rb" | "r&b" -> "R&B"
    _ -> stripped
  }
}

fn response_row_decoder() -> decode.Decoder(
  #(Int, Float, Float, Float, option.Option(RawRow)),
) {
  use total_games <- decode.field(8, decode.int)
  use base_avg <- decode.field(9, decode.float)
  use base_top4 <- decode.field(10, decode.float)
  use base_win <- decode.field(11, decode.float)
  use entity_id <- decode.field(0, decode.optional(decode.string))
  case entity_id {
    None -> decode.success(#(total_games, base_avg, base_top4, base_win, None))
    Some(entity_id) -> {
      use n <- decode.field(1, decode.int)
      use sum_place <- decode.field(2, decode.int)
      use sum_sq_place <- decode.field(3, decode.int)
      use avg_place <- decode.field(4, decode.float)
      use delta <- decode.field(5, decode.float)
      use top4_rate <- decode.field(6, decode.float)
      use win_rate <- decode.field(7, decode.float)
      decode.success(#(
        total_games,
        base_avg,
        base_top4,
        base_win,
        Some(RawRow(
          entity_id:,
          n:,
          sum_place:,
          sum_sq_place:,
          avg_place:,
          delta:,
          top4_rate:,
          win_rate:,
          total_games:,
          base_avg:,
          base_top4:,
          base_win:,
        )),
      ))
    }
  }
}

/// Explorer ordering uses the same Empirical Bayes shrink estimate that rows
/// display (prior = filtered baseline, weight = stats.default_prior_weight),
/// so a 1-game outlier can never outrank a solid sample at the top of the
/// table. Shrunk delta is monotone in shrunk place, so both placements and
/// delta sorts share the expression. Uses explicit aggregates (not output
/// aliases) so the ORDER BY resolves in any SQL engine.
fn shrunk_place_expr() -> String {
  // One source for the prior (T-113): the sort and the shown value agree.
  let prior = float.to_string(stats.default_prior_weight)
  "((b.base_avg * "
  <> prior
  <> " + AVG(f.placement) * COUNT(*)) / ("
  <> prior
  <> " + COUNT(*)))"
}

fn sort_column_to_sql(sort: SortColumn) -> String {
  case sort {
    SortByAvgPlace -> shrunk_place_expr() <> " ASC, COUNT(*) DESC"
    SortByDelta ->
      "(" <> shrunk_place_expr() <> " - b.base_avg) ASC, COUNT(*) DESC"
    // T-134: Bayesian-shrunk pre-ordering before LIMIT 150 (exact Wilson LB
    // sort runs in Gleam after fetch without requiring SQLite SQRT()).
    SortByTop4Rate ->
      "((SUM(CASE WHEN f.placement <= 4 THEN 1.0 ELSE 0.0 END) + 2.0) / (COUNT(*) + 4.0)) DESC, COUNT(*) DESC"
    SortByWinRate ->
      "((SUM(CASE WHEN f.placement = 1 THEN 1.0 ELSE 0.0 END) + 0.5) / (COUNT(*) + 4.0)) DESC, COUNT(*) DESC"
    SortBySampleSize -> "COUNT(*) DESC, AVG(f.placement) ASC"
  }
}

const same_unit_instance =
  "i.match_id = u.match_id AND i.puuid = u.puuid AND i.unit_id = u.unit_id AND i.unit_idx = u.unit_idx"

fn holder_pivot_source(
  item_id: String,
  filters: List(ExplorerFilter),
) -> #(String, String, List(Value)) {
  let requested = string.lowercase(item_id)
  case
    explorer_query.single_board_item_filter_id(filters)
    |> option.map(string.lowercase)
  {
    Some(item) if item == requested -> {
      let #(constraints, params) =
        list.fold(filters, #("", []), fn(acc, filter) {
          let #(conditions, params) = acc
          case filter {
            HasUnit(unit_id, ..) -> {
              let #(clause, values) =
                compile_filter(filter, [HasItem(item, Some(unit_id)), ..filters])
              #(
                conditions
                  <> " AND (LOWER(u.unit_id) != LOWER(?) OR "
                  <> clause
                  <> ")",
                list.append(params, [sqlight.text(unit_id), ..values]),
              )
            }
            _ -> acc
          }
        })
      #("JOIN (
        SELECT DISTINCT i.match_id, i.puuid, u.unit_id
        FROM filtered m
        JOIN match_unit_items i ON i.match_id = m.match_id AND i.puuid = m.puuid
        JOIN match_units u ON " <> same_unit_instance <> "
        WHERE LOWER(i.item_id) = ?" <> constraints <> "
      ) p ON p.match_id = f.match_id AND p.puuid = f.puuid", "p.unit_id", [
        sqlight.text(item),
        ..params
      ])
    }
    _ -> #("JOIN match_units p ON FALSE", "p.unit_id", [])
  }
}

fn holder_item_source(
  unit_id: String,
  filters: List(ExplorerFilter),
) -> #(String, List(Value)) {
  let lower_id = string.lowercase(unit_id)
  let #(constraints, params) = case
    explorer_query.single_unit_filter_id(filters)
    |> option.map(string.lowercase)
  {
    Some(id) if id == lower_id ->
      case
        list.find(filters, fn(filter) {
          case filter {
            HasUnit(_, ..) -> True
            _ -> False
          }
        })
      {
        Ok(HasUnit(_, stars, item_count, required, excluded)) ->
          unit_constraints(
            stars,
            item_count,
            required,
            excluded,
            holder_items(unit_id, filters),
          )
        _ -> #([], [])
      }
    _ -> #([], [])
  }
  let #(clean_clauses, clean_params) =
    clean_holder_constraints(unit_id, filters)
  let constraints = list.append(constraints, clean_clauses)
  let params = list.append(params, clean_params)
  let unit_match = case constraints {
    [] -> ""
    _ -> " AND " <> string.join(constraints, " AND ")
  }
  #("FROM match_unit_items i
     WHERE (i.match_id, i.puuid) IN (SELECT match_id, puuid FROM filtered)
       AND LOWER(i.unit_id) = LOWER(?)
       AND EXISTS (SELECT 1 FROM match_units u WHERE " <> same_unit_instance <> unit_match <> ")", [
    sqlight.text(unit_id),
    ..params
  ])
}

fn unit_constraints(
  stars: domain.IntBounds,
  item_count: domain.IntBounds,
  required_items: List(String),
  excluded_items: List(String),
  holder_items: List(String),
) -> #(List(String), List(Value)) {
  let #(unit_conds, unit_params) = #([], [])
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.star_level >=", stars.min)
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.star_level <=", stars.max)
  let #(item_conds, item_params) = equippable_item_bounds(item_count)
  let unit_conds = list.append(unit_conds, item_conds)
  let unit_params = list.append(unit_params, item_params)

  let required_items = list.map(required_items, string.lowercase)
  let #(req_clauses, req_params) =
    list.fold(list.unique(required_items), #([], []), fn(acc, item_id) {
      let #(cs, ps) = acc
      case set19_catalog.parse_family_ref(item_id) {
        Ok(family) -> {
          let #(clause, params) =
            family_clause(family, False, same_unit_instance)
          #(list.append(cs, [clause]), list.append(ps, params))
        }
        Error(_) -> {
          let count = list.count(required_items, fn(item) { item == item_id })
          #(
            list.append(cs, [
              "(SELECT COUNT(*) FROM match_unit_items i WHERE "
              <> same_unit_instance
              <> " AND LOWER(i.item_id) = ?) >= ?",
            ]),
            list.append(ps, [
              sqlight.text(item_id),
              sqlight.int(count),
            ]),
          )
        }
      }
    })

  let #(exc_clauses, exc_params) =
    list.fold(excluded_items, #([], []), fn(acc, item_id) {
      let #(cs, ps) = acc
      case set19_catalog.parse_family_ref(item_id) {
        Ok(family) -> {
          let #(clause, params) =
            family_clause(family, True, same_unit_instance)
          #(list.append(cs, [clause]), list.append(ps, params))
        }
        Error(_) -> #(
          list.append(cs, [
            "NOT EXISTS (SELECT 1 FROM match_unit_items i WHERE "
            <> same_unit_instance
            <> " AND LOWER(i.item_id) = LOWER(?))",
          ]),
          list.append(ps, [sqlight.text(item_id)]),
        )
      }
    })

  let holder_clauses =
    list.map(holder_items, fn(_) {
      "EXISTS (SELECT 1 FROM match_unit_items i WHERE "
      <> same_unit_instance
      <> " AND LOWER(i.item_id) = ?)"
    })
  let all_clauses =
    list.flatten([unit_conds, req_clauses, exc_clauses, holder_clauses])
  let all_params =
    list.flatten([
      unit_params,
      req_params,
      exc_params,
      list.map(holder_items, sqlight.text),
    ])
  #(all_clauses, all_params)
}

fn holder_items(
  unit_id: String,
  filters: List(ExplorerFilter),
) -> List(String) {
  let unit_id = string.lowercase(unit_id)
  filters
  |> list.filter_map(fn(filter) {
    case filter {
      HasItem(item_id, Some(holder)) ->
        case string.lowercase(holder) == unit_id {
          True -> Ok(string.lowercase(item_id))
          False -> Error(Nil)
        }
      _ -> Error(Nil)
    }
  })
  |> list.unique
}

fn compile_filter(
  filter: ExplorerFilter,
  filters: List(ExplorerFilter),
) -> #(String, List(Value)) {
  case filter {
    HasUnit(unit_id, stars, item_count, required_items, excluded_items) -> {
      let #(constraints, params) =
        unit_constraints(
          stars,
          item_count,
          required_items,
          excluded_items,
          holder_items(unit_id, filters),
        )
      let #(clean_clauses, clean_params) =
        clean_holder_constraints(unit_id, filters)
      let conditions = [
        "u.match_id = m.match_id",
        "u.puuid = m.puuid",
        "LOWER(u.unit_id) = LOWER(?)",
        ..list.append(constraints, clean_clauses)
      ]
      #(
        "EXISTS (SELECT 1 FROM match_units u WHERE "
          <> string.join(conditions, " AND ")
          <> ")",
        [sqlight.text(unit_id), ..list.append(params, clean_params)],
      )
    }

    ExcludeUnit(unit_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_units u WHERE u.match_id = m.match_id AND u.puuid = m.puuid AND LOWER(u.unit_id) = LOWER(?))",
      [sqlight.text(unit_id)],
    )

    HasTrait(trait_id, min_tier, max_tier) -> {
      let #(conds, params) = #(
        [
          "t.match_id = m.match_id",
          "t.puuid = m.puuid",
          "LOWER(t.trait_id) = LOWER(?)",
          "t.tier_level >= ?",
        ],
        [sqlight.text(trait_id), sqlight.int(min_tier)],
      )
      let #(conds, params) =
        add_bound(conds, params, "t.tier_level <=", max_tier)
      #(
        "EXISTS (SELECT 1 FROM match_traits t WHERE "
          <> string.join(conds, " AND ")
          <> ")",
        params,
      )
    }

    ExcludeTrait(trait_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_traits t WHERE t.match_id = m.match_id AND t.puuid = m.puuid AND LOWER(t.trait_id) = LOWER(?))",
      [sqlight.text(trait_id)],
    )

    HasItem(item_id, Some(holder)) -> #(
      "EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND LOWER(i.item_id) = LOWER(?) AND LOWER(i.unit_id) = LOWER(?))",
      [sqlight.text(item_id), sqlight.text(holder)],
    )

    HasItem(item_id, None) -> #(
      "EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND LOWER(i.item_id) = LOWER(?))",
      [sqlight.text(item_id)],
    )

    ExcludeItem(item_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND LOWER(i.item_id) = LOWER(?))",
      [sqlight.text(item_id)],
    )

    domain.ItemFamilyFilter(family, excluded) ->
      family_clause(family, excluded, board_items)
    domain.CleanSample(None) ->
      clean_exclusions(board_items)
      |> fn(result) { #(string.join(result.0, " AND "), result.1) }
    domain.CleanSample(Some(holder)) -> {
      let #(clauses, params) = clean_unit_items()
      #(
        "EXISTS (SELECT 1 FROM match_units u WHERE u.match_id = m.match_id AND u.puuid = m.puuid AND LOWER(u.unit_id) = LOWER(?) AND "
          <> string.join(clauses, " AND ")
          <> ")",
        [sqlight.text(holder), ..params],
      )
    }

    HasAugment(aug_id, Some(stage)) -> #(
      "EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND LOWER(a.augment_id) = LOWER(?) AND a.stage = ? AND a.was_picked = 1)",
      [sqlight.text(aug_id), sqlight.text(domain.stage_to_string(stage))],
    )

    HasAugment(aug_id, None) -> #(
      "EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND LOWER(a.augment_id) = LOWER(?) AND a.was_picked = 1)",
      [sqlight.text(aug_id)],
    )

    ExcludeAugment(aug_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND LOWER(a.augment_id) = LOWER(?) AND a.was_picked = 1)",
      [sqlight.text(aug_id)],
    )
  }
}

const board_items = "i.match_id = m.match_id AND i.puuid = m.puuid"

fn family_clause(
  family: domain.ItemFamily,
  excluded: Bool,
  correlation: String,
) -> #(String, List(Value)) {
  let #(parts, ids) = set19_catalog.family_id_rules(family)
  let conditions =
    list.append(
      list.map(parts, fn(_) { "INSTR(LOWER(i.item_id), ?) > 0" }),
      list.map(ids, fn(_) { "LOWER(i.item_id) = ?" }),
    )
  let negation = case excluded {
    True -> "NOT "
    False -> ""
  }
  let #(equippable, equippable_params) = equippable_item_condition()
  #(
    negation
      <> "EXISTS (SELECT 1 FROM match_unit_items i WHERE "
      <> correlation
      <> " AND ("
      <> string.join(conditions, " OR ")
      <> ") AND "
      <> equippable
      <> ")",
    list.append(
      list.map(list.append(parts, ids), sqlight.text),
      equippable_params,
    ),
  )
}

fn equippable_item_condition() -> #(String, List(Value)) {
  let junk = set19_catalog.excluded_item_id_parts()
  #(
    list.map(junk, fn(_) { "INSTR(LOWER(i.item_id), ?) = 0" })
      |> string.join(" AND "),
    list.map(junk, sqlight.text),
  )
}

fn clean_exclusions(correlation: String) -> #(List(String), List(Value)) {
  list.map(set19_catalog.clean_sample_exclusions(), fn(family) {
    family_clause(family, True, correlation)
  })
  |> list.unzip
  |> fn(result) { #(result.0, list.flatten(result.1)) }
}

fn equippable_unit_item_count() -> #(String, List(Value)) {
  let #(equippable, equippable_params) = equippable_item_condition()
  #(
    "(SELECT COUNT(*) FROM match_unit_items i WHERE "
      <> same_unit_instance
      <> " AND "
      <> equippable
      <> ")",
    equippable_params,
  )
}

fn equippable_item_bounds(
  bounds: domain.IntBounds,
) -> #(List(String), List(Value)) {
  let #(comparison, bounds_params) = case bounds {
    domain.IntBounds(None, None) -> #("", [])
    domain.IntBounds(Some(low), Some(high)) if low == high -> #(" = ?", [
      sqlight.int(low),
    ])
    domain.IntBounds(Some(low), Some(high)) -> #(" BETWEEN ? AND ?", [
      sqlight.int(low),
      sqlight.int(high),
    ])
    domain.IntBounds(Some(low), None) -> #(" >= ?", [sqlight.int(low)])
    domain.IntBounds(None, Some(high)) -> #(" <= ?", [sqlight.int(high)])
  }
  case bounds_params {
    [] -> #([], [])
    _ -> {
      let #(count, params) = equippable_unit_item_count()
      #([count <> comparison], list.append(params, bounds_params))
    }
  }
}

fn clean_unit_items() -> #(List(String), List(Value)) {
  let #(count, equippable_params) = equippable_unit_item_count()
  let #(exclusions, params) = clean_exclusions(same_unit_instance)
  #([count <> " = 3", ..exclusions], list.append(equippable_params, params))
}

fn clean_holder_constraints(
  unit_id: String,
  filters: List(ExplorerFilter),
) -> #(List(String), List(Value)) {
  case
    list.any(filters, fn(filter) {
      case filter {
        domain.CleanSample(Some(holder)) ->
          string.lowercase(holder) == string.lowercase(unit_id)
        _ -> False
      }
    })
  {
    True -> clean_unit_items()
    False -> #([], [])
  }
}

fn add_bound(
  conds: List(String),
  params: List(Value),
  expr: String,
  bound: option.Option(Int),
) -> #(List(String), List(Value)) {
  case bound {
    Some(v) -> #(
      list.append(conds, [expr <> " ?"]),
      list.append(params, [sqlight.int(v)]),
    )
    None -> #(conds, params)
  }
}
