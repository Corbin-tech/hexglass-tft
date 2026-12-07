import db/demo
import db/scoped_queries
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{
  type MatchHistoryUnit, type PlayerProfileResponse, MatchHistoryEntry,
  MatchHistoryTrait, MatchHistoryUnit, PlayerProfileResponse, PlayerSummary,
}
import sqlight.{type Connection}

/// Resolves `(game_name, tag_line, region)` to a PUUID (Riot account-v1 in
/// production; a fixture in tests).
pub type Resolver =
  fn(String, String, String) -> Result(String, Nil)

/// Ranked TFT standing for a PUUID: `#(rank_label, lp)` (league-v1).
pub type RankLookup =
  fn(String, String) -> Result(#(String, Int), Nil)

/// T-090: the profile of the player the Riot ID names, built from that PUUID's
/// ledger rows. An unresolvable Riot ID (no key, unknown player) returns an
/// empty profile with rank "—". Rank and LP come only from Riot.
/// T-112: four queries in total, whatever the match and unit count.
pub fn fetch_player_profile(
  conn: Connection,
  riot_id: String,
  region: String,
  resolve: Resolver,
  rank_of: RankLookup,
) -> Result(PlayerProfileResponse, sqlight.Error) {
  let #(game_name, tag_line, clean_region) = lookup_key(riot_id, region)
  let empty = fn(rank_label, lp) {
    PlayerProfileResponse(
      summary: PlayerSummary(
        game_name:,
        tag_line:,
        region: clean_region,
        rank_label:,
        lp:,
        games: 0,
        avg_place: 0.0,
        top4_rate: 0.0,
        win_rate: 0.0,
      ),
      matches: [],
    )
  }
  case resolve(game_name, tag_line, clean_region) {
    Error(Nil) -> Ok(empty("—", 0))
    Ok(puuid) -> {
      let #(rank_label, lp) = case rank_of(puuid, clean_region) {
        Ok(standing) -> standing
        Error(Nil) -> #("—", 0)
      }
      // T-130: a lookup sees the active profile's local rows only when this
      // PUUID is one of its verified connected accounts.
      use scope <- result.try(scoped_queries.active(conn))
      use scopes <- result.try(scoped_queries.player_scopes(conn, scope, puuid))
      use matches <- result.try(load_matches(conn, puuid, scopes))
      let games = list.length(matches)
      case games {
        0 -> Ok(empty(rank_label, lp))
        n -> {
          let total = list.fold(matches, 0, fn(acc, m) { acc + m.placement })
          let top4 = list.count(matches, fn(m) { m.placement <= 4 })
          let wins = list.count(matches, fn(m) { m.placement == 1 })
          let nf = int.to_float(n)
          Ok(PlayerProfileResponse(
            summary: PlayerSummary(
              game_name:,
              tag_line:,
              region: clean_region,
              rank_label:,
              lp:,
              games: n,
              avg_place: int.to_float(total) /. nf,
              top4_rate: int.to_float(top4) *. 100.0 /. nf,
              win_rate: int.to_float(wins) *. 100.0 /. nf,
            ),
            matches:,
          ))
        }
      }
    }
  }
}

/// The 20 newest ledger matches of a PUUID (`?1`) in the scopes the lookup
/// may read (owner at `?2` when local rows are allowed), with the T-093 demo
/// guard.
fn recent_match_ids(scopes: scoped_queries.PlayerScopes) -> String {
  "SELECT match_id FROM matches WHERE puuid = ?1 AND "
  <> demo.live_rows_only("matches")
  <> " AND "
  <> scoped_queries.match_scope_sql("matches", scopes, 2)
  <> " ORDER BY played_at DESC, match_id DESC LIMIT 20"
}

fn load_matches(
  conn: Connection,
  puuid: String,
  scopes: scoped_queries.PlayerScopes,
) -> Result(List(domain.MatchHistoryEntry), sqlight.Error) {
  let p = [sqlight.text(puuid), ..scoped_queries.match_scope_params(scopes)]
  use rows <- result.try(
    sqlight.query(
      "SELECT match_id, patch, placement, played_at, queue_id FROM matches
     WHERE puuid = ?1 AND match_id IN (" <> recent_match_ids(scopes) <> ")
     ORDER BY played_at DESC, match_id DESC",
      on: conn,
      with: p,
      expecting: {
        use match_id <- decode.field(0, decode.string)
        use patch <- decode.field(1, decode.string)
        use placement <- decode.field(2, decode.int)
        use played_at <- decode.field(3, decode.int)
        use queue_id <- decode.field(4, decode.int)
        decode.success(#(match_id, patch, placement, played_at, queue_id))
      },
    ),
  )
  use unit_rows <- result.try(
    sqlight.query(
      "SELECT u.match_id, u.unit_id, u.star_level, u.unit_idx, i.item_id
     FROM match_units u
     LEFT JOIN match_unit_items i
       ON i.match_id = u.match_id AND i.puuid = u.puuid AND i.unit_id = u.unit_id
       AND i.unit_idx = u.unit_idx
     WHERE u.puuid = ?1 AND u.match_id IN (" <> recent_match_ids(scopes) <> ")
     ORDER BY u.match_id, u.star_level DESC, u.item_count DESC, u.unit_id ASC, u.unit_idx, i.slot_idx ASC",
      on: conn,
      with: p,
      expecting: {
        use match_id <- decode.field(0, decode.string)
        use unit_id <- decode.field(1, decode.string)
        use star_level <- decode.field(2, decode.int)
        use unit_idx <- decode.field(3, decode.int)
        use item_id <- decode.field(4, decode.optional(decode.string))
        decode.success(#(match_id, unit_id, star_level, unit_idx, item_id))
      },
    ),
  )
  use trait_rows <- result.try(
    sqlight.query("SELECT match_id, trait_id, tier_level FROM match_traits
     WHERE puuid = ?1 AND match_id IN (" <> recent_match_ids(scopes) <> ")
     ORDER BY match_id, tier_level DESC, trait_id ASC", on: conn, with: p, expecting: {
      use match_id <- decode.field(0, decode.string)
      use trait_id <- decode.field(1, decode.string)
      use tier_level <- decode.field(2, decode.int)
      decode.success(#(match_id, trait_id, tier_level))
    }),
  )
  use augment_rows <- result.try(
    sqlight.query("SELECT match_id, augment_id FROM match_augments
     WHERE puuid = ?1 AND was_picked = 1 AND match_id IN (" <> recent_match_ids(
      scopes,
    ) <> ")
     ORDER BY match_id, stage ASC", on: conn, with: p, expecting: {
      use match_id <- decode.field(0, decode.string)
      use augment_id <- decode.field(1, decode.string)
      decode.success(#(match_id, augment_id))
    }),
  )
  Ok(
    list.map(rows, fn(row) {
      let #(match_id, patch, placement, played_at, queue_id) = row
      MatchHistoryEntry(
        match_id:,
        patch:,
        placement:,
        played_at:,
        units: units_of(unit_rows, match_id),
        traits: trait_rows
          |> list.filter(fn(t) { t.0 == match_id })
          |> list.map(fn(t) {
            MatchHistoryTrait(name: prettify_entity_id(t.1), tier_level: t.2)
          }),
        augments: augment_rows
          |> list.filter(fn(a) { a.0 == match_id })
          |> list.map(fn(a) { prettify_entity_id(a.1) }),
        queue_id:,
      )
    }),
  )
}

/// Folds the ordered unit+item join rows of one match into units, keeping
/// the query's unit order and each unit's item slot order.
fn units_of(
  rows: List(#(String, String, Int, Int, Option(String))),
  match_id: String,
) -> List(MatchHistoryUnit) {
  rows
  |> list.filter(fn(r) { r.0 == match_id })
  |> list.fold([], fn(acc: List(#(Int, MatchHistoryUnit)), r) {
    let #(_, unit_id, star_level, unit_idx, item) = r
    let items = case item {
      Some(id) -> [prettify_entity_id(id)]
      None -> []
    }
    case acc {
      [#(last_idx, last), ..rest]
        if last.unit_id == unit_id && last_idx == unit_idx
      -> [
        #(
          unit_idx,
          MatchHistoryUnit(..last, items: list.append(last.items, items)),
        ),
        ..rest
      ]
      _ -> {
        let #(name, cost) = lookup_unit_meta(unit_id)
        [
          #(
            unit_idx,
            MatchHistoryUnit(unit_id:, name:, cost:, star_level:, items:),
          ),
          ..acc
        ]
      }
    }
  })
  |> list.reverse
  |> list.map(fn(entry) { entry.1 })
}

pub fn lookup_key(
  riot_id: String,
  region: String,
) -> #(String, String, String) {
  let #(name, tag) = split_riot_id(riot_id)
  let region = case string.trim(region) {
    "" -> "NA1"
    r -> string.uppercase(r)
  }
  #(name, tag, region)
}

fn split_riot_id(raw: String) -> #(String, String) {
  let trimmed = string.trim(raw)
  case string.split_once(trimmed, "#") {
    Ok(#(name, tag)) if name != "" && tag != "" -> #(name, tag)
    _ ->
      case trimmed {
        "" -> #("HexPlayer", "NA1")
        name -> #(name, "NA1")
      }
  }
}

fn lookup_unit_meta(unit_id: String) -> #(String, Int) {
  let lower = string.lowercase(unit_id)
  case
    list.find(collab_solver.set19_collab_pool(), fn(c) {
      string.lowercase(c.unit_id) == lower
    })
  {
    Ok(found) -> #(found.name, found.cost)
    Error(_) ->
      case lower {
        "tft19_sona" -> #("Sona", 7)
        "tft19_baronnashor" -> #("Baron Nashor", 7)
        "tft19_rakan" -> #("Rakan", 7)
        "tft19_smeech" -> #("Smeech", 7)
        _ -> #(prettify_entity_id(unit_id), 3)
      }
  }
}

fn prettify_entity_id(raw: String) -> String {
  let stripped =
    raw
    |> string.replace("TFT19_Augment_", "")
    |> string.replace("tft19_augment_", "")
    |> string.replace("TFT19_Item_", "")
    |> string.replace("TFT_Item_", "")
    |> string.replace("TFT19_", "")
    |> string.replace("tft19_", "")
    |> string.replace("_", " ")
  case stripped {
    "" -> raw
    s -> s
  }
}
