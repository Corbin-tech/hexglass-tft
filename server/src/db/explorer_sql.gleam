import gleam/dynamic/decode
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type ExplorerFilter, type ExplorerQuery, type ExplorerResponse,
  type SortColumn, ByAugment, ByCarryTrio, ByItem, ByTrait, ByUnit,
  ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit, ExplorerResponse,
  HasAugment, HasItem, HasTrait, HasUnit, SortByAvgPlace, SortByDelta,
  SortBySampleSize, SortByTop4Rate, SortByWinRate, StatBucket,
}
import hexglass/explorer_query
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
  let base_clauses = ["m.source_scope = ?", "m.rank_tier >= ?"]
  let base_params = [
    sqlight.text(domain.scope_to_string(query.scope)),
    sqlight.int(domain.rank_tier_to_int(query.rank_floor)),
  ]

  let #(clauses_with_patch, params_with_patch) = case query.patch {
    Some(p) -> #(
      list.append(base_clauses, ["m.patch = ?"]),
      list.append(base_params, [sqlight.text(p)]),
    )
    None -> #(base_clauses, base_params)
  }

  let #(where_clauses, filter_params) =
    list.fold(
      query.filters,
      #(clauses_with_patch, params_with_patch),
      fn(acc, filter) {
        let #(clauses, params) = acc
        let #(clause, next_params) = compile_filter(filter)
        #(list.append(clauses, [clause]), list.append(params, next_params))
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
          "FROM match_unit_items
           WHERE (match_id, puuid) IN (SELECT match_id, puuid FROM filtered)",
          [],
        )
      }
      #("JOIN (
           SELECT DISTINCT match_id, puuid, item_id
           " <> item_source <> "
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
    ByCarryTrio(unit_id) -> {
      let #(item_source, holder_params) =
        holder_item_source(unit_id, query.filters)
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
           ) ranked
           GROUP BY match_id, puuid, unit_id, unit_idx
           HAVING COUNT(*) = 3
         ) builds
       ) p ON p.match_id = f.match_id AND p.puuid = f.puuid", "p.trio", holder_params)
    }
  }

  let order_by_sql = sort_column_to_sql(query.sort_by)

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
    )
    SELECT
      " <> entity_expr <> " AS entity_id,
      COUNT(*) AS n,
      SUM(f.placement) AS sum_place,
      AVG(f.placement) AS avg_place,
      AVG(f.placement) - b.base_avg AS delta,
      AVG(CASE WHEN f.placement <= 4 THEN 100.0 ELSE 0.0 END) AS top4_rate,
      AVG(CASE WHEN f.placement = 1  THEN 100.0 ELSE 0.0 END) AS win_rate,
      b.total_games,
      b.base_avg,
      b.base_top4,
      b.base_win
    FROM filtered f
    " <> pivot_join <> "
    CROSS JOIN baseline b
    GROUP BY entity_id
    HAVING COUNT(*) >= ?
    ORDER BY " <> order_by_sql <> "
    LIMIT 150
    "

  CompiledQuery(
    sql: sql,
    params: list.flatten([
      filter_params,
      pivot_params,
      [sqlight.int(query.min_sample)],
    ]),
  )
}

pub fn execute(
  conn: Connection,
  query: ExplorerQuery,
) -> Result(ExplorerResponse, Error) {
  let compiled = compile(query)
  use raw_rows <- result.try(sqlight.query(
    compiled.sql,
    on: conn,
    with: compiled.params,
    expecting: raw_row_decoder(),
  ))

  case raw_rows {
    [] -> Ok(ExplorerResponse(0, stats.lobby_prior_mean, 0.0, 0.0, []))
    [first, ..] -> {
      let buckets =
        list.map(raw_rows, fn(r) {
          StatBucket(
            entity_id: r.entity_id,
            display_name: r.entity_id,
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
          )
        })
      Ok(ExplorerResponse(
        baseline_games: first.total_games,
        baseline_avg_place: first.base_avg,
        baseline_top4_rate: first.base_top4,
        baseline_win_rate: first.base_win,
        rows: buckets,
      ))
    }
  }
}

fn raw_row_decoder() -> decode.Decoder(RawRow) {
  use entity_id <- decode.field(0, decode.string)
  use n <- decode.field(1, decode.int)
  use sum_place <- decode.field(2, decode.int)
  use avg_place <- decode.field(3, decode.float)
  use delta <- decode.field(4, decode.float)
  use top4_rate <- decode.field(5, decode.float)
  use win_rate <- decode.field(6, decode.float)
  use total_games <- decode.field(7, decode.int)
  use base_avg <- decode.field(8, decode.float)
  use base_top4 <- decode.field(9, decode.float)
  use base_win <- decode.field(10, decode.float)
  decode.success(RawRow(
    entity_id:,
    n:,
    sum_place:,
    avg_place:,
    delta:,
    top4_rate:,
    win_rate:,
    total_games:,
    base_avg:,
    base_top4:,
    base_win:,
  ))
}

/// Explorer ordering uses the same Empirical Bayes shrink estimate that rows
/// display (prior = filtered baseline, weight = stats.default_prior_weight),
/// so a 1-game outlier can never outrank a solid sample at the top of the
/// table. Shrunk delta is monotone in shrunk place, so both placements and
/// delta sorts share the expression. Uses explicit aggregates (not output
/// aliases) so the ORDER BY resolves in any SQL engine.
fn shrunk_place_expr() -> String {
  "((b.base_avg * 10.0 + AVG(f.placement) * COUNT(*)) / (10.0 + COUNT(*)))"
}

fn sort_column_to_sql(sort: SortColumn) -> String {
  case sort {
    SortByAvgPlace -> shrunk_place_expr() <> " ASC, COUNT(*) DESC"
    SortByDelta ->
      "(" <> shrunk_place_expr() <> " - b.base_avg) ASC, COUNT(*) DESC"
    SortByTop4Rate -> "top4_rate DESC, n DESC"
    SortByWinRate -> "win_rate DESC, n DESC"
    SortBySampleSize -> "n DESC, avg_place ASC"
  }
}

const same_unit_instance = "i.match_id = u.match_id AND i.puuid = u.puuid AND i.unit_id = u.unit_id AND i.unit_idx = u.unit_idx"

fn holder_item_source(
  unit_id: String,
  filters: List(ExplorerFilter),
) -> #(String, List(Value)) {
  let #(constraints, params) = case
    explorer_query.single_unit_filter_id(filters)
  {
    Some(id) if id == unit_id ->
      case
        list.find(filters, fn(filter) {
          case filter {
            HasUnit(_, ..) -> True
            _ -> False
          }
        })
      {
        Ok(HasUnit(_, stars, item_count, required, excluded)) ->
          unit_constraints(stars, item_count, required, excluded)
        _ -> #([], [])
      }
    _ -> #([], [])
  }
  let unit_match = case constraints {
    [] -> ""
    _ -> " AND " <> string.join(constraints, " AND ")
  }
  #("FROM match_unit_items i
     WHERE (i.match_id, i.puuid) IN (SELECT match_id, puuid FROM filtered)
       AND i.unit_id = ?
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
) -> #(List(String), List(Value)) {
  let #(unit_conds, unit_params) = #([], [])
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.star_level >=", stars.min)
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.star_level <=", stars.max)
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.item_count >=", item_count.min)
  let #(unit_conds, unit_params) =
    add_bound(unit_conds, unit_params, "u.item_count <=", item_count.max)

  let #(req_clauses, req_params) =
    list.fold(list.unique(required_items), #([], []), fn(acc, item_id) {
      let #(cs, ps) = acc
      let count = list.count(required_items, fn(item) { item == item_id })
      #(
        list.append(cs, [
          "(SELECT COUNT(*) FROM match_unit_items i WHERE "
          <> same_unit_instance
          <> " AND i.item_id = ?) >= ?",
        ]),
        list.append(ps, [
          sqlight.text(item_id),
          sqlight.int(count),
        ]),
      )
    })

  let #(exc_clauses, exc_params) =
    list.fold(excluded_items, #([], []), fn(acc, item_id) {
      let #(cs, ps) = acc
      #(
        list.append(cs, [
          "NOT EXISTS (SELECT 1 FROM match_unit_items i WHERE "
          <> same_unit_instance
          <> " AND i.item_id = ?)",
        ]),
        list.append(ps, [sqlight.text(item_id)]),
      )
    })

  let all_clauses = list.flatten([unit_conds, req_clauses, exc_clauses])
  let all_params = list.flatten([unit_params, req_params, exc_params])
  #(all_clauses, all_params)
}

fn compile_filter(filter: ExplorerFilter) -> #(String, List(Value)) {
  case filter {
    HasUnit(unit_id, stars, item_count, required_items, excluded_items) -> {
      let #(constraints, params) =
        unit_constraints(stars, item_count, required_items, excluded_items)
      let conditions = [
        "u.match_id = m.match_id",
        "u.puuid = m.puuid",
        "u.unit_id = ?",
        ..constraints
      ]
      #(
        "EXISTS (SELECT 1 FROM match_units u WHERE "
          <> string.join(conditions, " AND ")
          <> ")",
        [sqlight.text(unit_id), ..params],
      )
    }

    ExcludeUnit(unit_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_units u WHERE u.match_id = m.match_id AND u.puuid = m.puuid AND u.unit_id = ?)",
      [sqlight.text(unit_id)],
    )

    HasTrait(trait_id, min_tier, max_tier) -> {
      let #(conds, params) = #(
        [
          "t.match_id = m.match_id",
          "t.puuid = m.puuid",
          "t.trait_id = ?",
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
      "NOT EXISTS (SELECT 1 FROM match_traits t WHERE t.match_id = m.match_id AND t.puuid = m.puuid AND t.trait_id = ?)",
      [sqlight.text(trait_id)],
    )

    HasItem(item_id, Some(holder)) -> #(
      "EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND i.item_id = ? AND i.unit_id = ?)",
      [sqlight.text(item_id), sqlight.text(holder)],
    )

    HasItem(item_id, None) -> #(
      "EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND i.item_id = ?)",
      [sqlight.text(item_id)],
    )

    ExcludeItem(item_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_unit_items i WHERE i.match_id = m.match_id AND i.puuid = m.puuid AND i.item_id = ?)",
      [sqlight.text(item_id)],
    )

    HasAugment(aug_id, Some(stage)) -> #(
      "EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND a.augment_id = ? AND a.stage = ? AND a.was_picked = 1)",
      [sqlight.text(aug_id), sqlight.text(domain.stage_to_string(stage))],
    )

    HasAugment(aug_id, None) -> #(
      "EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND a.augment_id = ? AND a.was_picked = 1)",
      [sqlight.text(aug_id)],
    )

    ExcludeAugment(aug_id) -> #(
      "NOT EXISTS (SELECT 1 FROM match_augments a WHERE a.match_id = m.match_id AND a.puuid = m.puuid AND a.augment_id = ? AND a.was_picked = 1)",
      [sqlight.text(aug_id)],
    )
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
