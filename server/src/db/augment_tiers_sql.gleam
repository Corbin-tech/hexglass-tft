import db/demo
import db/scoped_queries
import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order, Eq, Gt, Lt}
import gleam/result
import gleam/string
import hexglass/augment_tiers.{type AugmentTierEntry, AugmentTierEntry}
import hexglass/domain.{
  type AugmentTierStats, type AugmentTiersResponse, type DataScope,
  AugmentTierStats, AugmentTiersResponse, LocalPersonal,
}
import hexglass/stats
import sqlight.{type Connection, type Error}

/// Minimum picks before the ledger is allowed to re-rank curated editorial
/// order (T-081 honesty rule).
const data_backed_floor = 10

type LedgerRow {
  LedgerRow(
    augment_id: String,
    offers: Int,
    picks: Int,
    sum_place_picked: Int,
    n_picked: Int,
    sum_place_declined: Int,
    n_declined: Int,
  )
}

/// The in-repo curated editorial catalog (54 Set 19 augments). Public
/// re-export so handlers/tests never duplicate the catalog list.
pub fn curated_entries() -> List(AugmentTierEntry) {
  augment_tiers.set19_curated_tiers()
}

/// Ledger-driven augment tier list (T-081): merges the curated editorial
/// catalog with offer-conditional ledger aggregates from `match_augments`.
///
/// Honest baselines only (ADVANCED_STATS.md §6.4): `pick_rate_given_offered`
/// (never raw pick frequency), `offer_conditional_delta` =
/// `E[place | picked] − E[place | declined the same offer]`, both EB-shrunk.
/// `stage` is one of "2-1" | "3-2" | "4-2" | "all". The personal scope is
/// keyed to the locally verified player's puuid (lookup != login); the group
/// scope pools the opt-in study-group ledger. `public_riot` has no augment
/// rows by design (Riot removed augments from the public match API in Set 13)
/// and always renders curated-only.
pub fn list_augment_tiers(
  conn: Connection,
  scope: DataScope,
  local_puuid: String,
  patch: Option(String),
  stage: String,
) -> Result(AugmentTiersResponse, Error) {
  use ledger <- result.try(fetch_ledger(conn, scope, local_puuid, patch, stage))
  let by_id = to_ledger_dict(ledger)
  let catalog = curated_entries()
  let curated_index = catalog_index(catalog)

  let curated_rows =
    list.index_map(catalog, fn(entry, _idx) {
      to_stats(entry, dict.get(by_id, entry.augment_id), stage)
    })

  // Ledger augments outside the curated catalog still render (never hide the
  // user's own logged data), synthesized as tier-C rows.
  let non_catalog_rows =
    ledger
    |> list.filter(fn(row) {
      !list.any(catalog, fn(e) { e.augment_id == row.augment_id })
    })
    |> list.sort(fn(a, b) { string.compare(a.augment_id, b.augment_id) })
    |> list.map(fn(row) {
      to_stats(
        AugmentTierEntry(
          augment_id: row.augment_id,
          name: row.augment_id,
          rarity: "",
          curated_tier: "C",
          stage_hint: "",
          note: "Logged via Alt+A — not in the curated catalog.",
        ),
        Ok(row),
        stage,
      )
    })

  let rows =
    list.append(curated_rows, non_catalog_rows)
    |> list.sort(fn(a, b) { compare_rows(a, b, curated_index) })

  Ok(AugmentTiersResponse(
    scope: scope_to_label(scope),
    patch: option.unwrap(patch, "all"),
    rows: rows,
  ))
}

fn fetch_ledger(
  conn: Connection,
  scope: DataScope,
  local_puuid: String,
  patch: Option(String),
  stage: String,
) -> Result(List(LedgerRow), Error) {
  // `public_riot` carries no augment rows by design — skip the query.
  case scope {
    domain.PublicRiotApi -> Ok([])
    LocalPersonal | domain.GroupSynced -> {
      // T-130: the personal ledger is the active profile's own rows.
      use profile <- result.try(scoped_queries.active(conn))
      let #(clauses, params) =
        base_where(
          scope,
          local_puuid,
          scoped_queries.profile_id(profile),
          patch,
          stage,
        )
      let where_sql = "WHERE " <> string.join(clauses, " AND ")
      let sql =
        "SELECT a.augment_id, COUNT(*), SUM(a.was_picked), "
        <> "SUM(CASE WHEN a.was_picked = 1 THEN m.placement ELSE 0 END), "
        <> "SUM(CASE WHEN a.was_picked = 1 THEN 1 ELSE 0 END), "
        <> "SUM(CASE WHEN a.was_picked = 0 THEN m.placement ELSE 0 END), "
        <> "SUM(CASE WHEN a.was_picked = 0 THEN 1 ELSE 0 END) "
        <> "FROM match_augments a "
        <> "JOIN matches m ON m.match_id = a.match_id AND m.puuid = a.puuid "
        <> where_sql
        <> " GROUP BY a.augment_id"
      let dec = {
        use augment_id <- decode.field(0, decode.string)
        use offers <- decode.field(1, decode.int)
        use picks <- decode.field(2, decode.int)
        use sum_place_picked <- decode.field(3, decode.int)
        use n_picked <- decode.field(4, decode.int)
        use sum_place_declined <- decode.field(5, decode.int)
        use n_declined <- decode.field(6, decode.int)
        decode.success(LedgerRow(
          augment_id:,
          offers:,
          picks:,
          sum_place_picked:,
          n_picked:,
          sum_place_declined:,
          n_declined:,
        ))
      }
      sqlight.query(sql, on: conn, with: params, expecting: dec)
    }
  }
}

fn base_where(
  scope: DataScope,
  local_puuid: String,
  owner_profile_id: String,
  patch: Option(String),
  stage: String,
) -> #(List(String), List(sqlight.Value)) {
  let clauses = [
    "m.source_scope = ?",
    scoped_queries.visible_rows_sql("m"),
    demo.live_rows_only("m"),
  ]
  let params = [sqlight.text(domain.scope_to_string(scope))]
  // The personal ledger is keyed to the locally verified player.
  let #(c1, p1) = case scope {
    LocalPersonal -> #(
      list.append(clauses, ["m.puuid = ?", "m.owner_profile_id = ?"]),
      list.append(params, [
        sqlight.text(local_puuid),
        sqlight.text(owner_profile_id),
      ]),
    )
    _ -> #(clauses, params)
  }
  let #(c2, p2) = case patch {
    Some(p) -> #(
      list.append(c1, ["m.patch = ?"]),
      list.append(p1, [sqlight.text(p)]),
    )
    None -> #(c1, p1)
  }
  case stage {
    "2-1" | "3-2" | "4-2" -> #(
      list.append(c2, ["a.stage = ?"]),
      list.append(p2, [sqlight.text(stage)]),
    )
    _ -> #(c2, p2)
  }
}

fn scope_to_label(scope: DataScope) -> String {
  case scope {
    LocalPersonal -> "personal"
    domain.GroupSynced -> "group"
    domain.PublicRiotApi -> "personal"
  }
}

fn to_ledger_dict(rows: List(LedgerRow)) -> Dict(String, LedgerRow) {
  list.fold(rows, dict.new(), fn(acc, row) {
    dict.insert(acc, row.augment_id, row)
  })
}

fn catalog_index(catalog: List(AugmentTierEntry)) -> Dict(String, Int) {
  list.index_fold(catalog, dict.new(), fn(acc, entry, idx) {
    dict.insert(acc, entry.augment_id, idx)
  })
}

fn to_stats(
  entry: AugmentTierEntry,
  ledger: Result(LedgerRow, Nil),
  stage: String,
) -> AugmentTierStats {
  let stage_label = case stage {
    "2-1" | "3-2" | "4-2" -> stage
    _ -> "all"
  }
  case ledger {
    Ok(row) -> {
      let offers_n = row.offers
      let picks_n = row.picks
      let pick_rate = stats.rate_pct(picks_n, offers_n)
      let wilson = stats.wilson_interval(picks_n, offers_n)
      let avg_place_picked = avg_or_zero(row.sum_place_picked, row.n_picked)
      let avg_place_declined =
        avg_or_zero(row.sum_place_declined, row.n_declined)
      let offer_conditional_delta = case
        row.n_picked > 0 && row.n_declined > 0
      {
        True -> avg_place_picked -. avg_place_declined
        False -> 0.0
      }
      // EB shrinkage on both sides of the delta (prior = lobby mean 4.5,
      // weight 10): tiny ledgers collapse toward the lobby prior.
      let shrunk_picked =
        stats.bayesian_shrunk_place(
          row.sum_place_picked,
          row.n_picked,
          stats.lobby_prior_mean,
          stats.default_prior_weight,
        )
      let shrunk_declined =
        stats.bayesian_shrunk_place(
          row.sum_place_declined,
          row.n_declined,
          stats.lobby_prior_mean,
          stats.default_prior_weight,
        )
      let shrunk_delta = case row.n_picked > 0 && row.n_declined > 0 {
        True -> shrunk_picked -. shrunk_declined
        False -> 0.0
      }
      AugmentTierStats(
        augment_id: entry.augment_id,
        name: entry.name,
        rarity: entry.rarity,
        curated_tier: entry.curated_tier,
        stage_hint: entry.stage_hint,
        note: entry.note,
        stage: stage_label,
        offers_n: offers_n,
        picks_n: picks_n,
        pick_rate: pick_rate,
        pick_rate_wilson: wilson,
        avg_place_picked: avg_place_picked,
        avg_place_declined: avg_place_declined,
        offer_conditional_delta: offer_conditional_delta,
        shrunk_delta: shrunk_delta,
        sample_size: offers_n,
        is_low_sample: stats.is_low_sample(offers_n),
      )
    }
    Error(Nil) ->
      AugmentTierStats(
        augment_id: entry.augment_id,
        name: entry.name,
        rarity: entry.rarity,
        curated_tier: entry.curated_tier,
        stage_hint: entry.stage_hint,
        note: entry.note,
        stage: stage_label,
        offers_n: 0,
        picks_n: 0,
        pick_rate: 0.0,
        pick_rate_wilson: #(0.0, 0.0),
        avg_place_picked: 0.0,
        avg_place_declined: 0.0,
        offer_conditional_delta: 0.0,
        shrunk_delta: 0.0,
        sample_size: 0,
        is_low_sample: True,
      )
  }
}

fn avg_or_zero(sum: Int, n: Int) -> Float {
  case n > 0 {
    True -> int.to_float(sum) /. int.to_float(n)
    False -> 0.0
  }
}

/// Row ordering (deterministic): rarity display order (silver, gold,
/// prismatic, then synthesized), curated tier S < A < B < C, and within a
/// tier section the T-081 honesty rule — rows with picks_n >= 10 re-rank to
/// the front by Wilson lower bound (shrunk delta as the tiebreak), while
/// rows below the floor keep the curated editorial order.
fn compare_rows(
  a: AugmentTierStats,
  b: AugmentTierStats,
  curated_index: Dict(String, Int),
) -> Order {
  case int.compare(rarity_rank(a.rarity), rarity_rank(b.rarity)) {
    Eq ->
      case int.compare(tier_rank(a.curated_tier), tier_rank(b.curated_tier)) {
        Eq ->
          case int.compare(data_backed_rank(a), data_backed_rank(b)) {
            Eq ->
              case data_backed_rank(a) {
                0 ->
                  // Both data-backed: Wilson LB descending, then the
                  // better (more negative) shrunk delta first.
                  invert_order(float.compare(
                    a.pick_rate_wilson.0,
                    b.pick_rate_wilson.0,
                  ))
                _ ->
                  // Both below the floor: curated editorial order.
                  int.compare(
                    curated_pos(a, curated_index),
                    curated_pos(b, curated_index),
                  )
              }
            order -> order
          }
        order -> order
      }
    order -> order
  }
}

fn invert_order(order: Order) -> Order {
  case order {
    Lt -> Gt
    Eq -> Eq
    Gt -> Lt
  }
}

fn data_backed_rank(row: AugmentTierStats) -> Int {
  case row.picks_n >= data_backed_floor {
    True -> 0
    False -> 1
  }
}

fn curated_pos(row: AugmentTierStats, curated_index: Dict(String, Int)) -> Int {
  case dict.get(curated_index, row.augment_id) {
    Ok(idx) -> idx
    Error(_) -> 999_999
  }
}

fn rarity_rank(rarity: String) -> Int {
  case string.lowercase(rarity) {
    "silver" -> 0
    "gold" -> 1
    "prismatic" -> 2
    _ -> 3
  }
}

fn tier_rank(tier: String) -> Int {
  case string.uppercase(tier) {
    "S" -> 0
    "A" -> 1
    "B" -> 2
    _ -> 3
  }
}
