//// T-091: the apex ladder from Riot league-v1, cached in SQLite.
////
//// Names come from account-v1, resolved at most `names_per_request` at a time
//// and cached durably, so a dev key never bursts past its rate limit.
//// Avg place, top-4 and win rates come only from our own ledger. An entry
//// with no ledger games has `avg_place == 0.0` (unknown). With no key or a
//// failed fetch and no cache, the response is a placeholder roster with
//// `source: "demo"`.

import gleam/dict
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/order
import gleam/result
import gleam/string
import hexglass/domain.{
  type LeaderboardResponse, type LeaderboardUnit, LeaderboardEntry,
  LeaderboardResponse, LeaderboardUnit,
}
import hexglass/unit_intel
import ingest/riot_http
import sqlight.{type Connection, type Error}

pub type ApexEntry {
  ApexEntry(puuid: String, tier: String, lp: Int, wins: Int, losses: Int)
}

/// Apex entries (Challenger + Grandmaster + Master) for one platform.
pub type ApexFetch =
  fn(String) -> Result(List(ApexEntry), Nil)

/// `#(game_name, tag_line)` for a PUUID on a platform.
pub type NameLookup =
  fn(String, String) -> Result(#(String, String), Nil)

pub const ttl_secs = 900

pub const names_per_request = 20

/// The platforms behind the `ALL` filter (the client's region chips).
pub const all_platforms = ["NA1", "EUW1", "KR", "OC1"]

pub fn list_leaderboard(
  conn: Connection,
  region: String,
  now: Int,
  fetch: ApexFetch,
  lookup_name: NameLookup,
) -> Result(LeaderboardResponse, Error) {
  let clean = string.uppercase(string.trim(region))
  let platforms = case clean {
    "" | "ALL" -> all_platforms
    p -> [p]
  }
  let label = case clean {
    "" -> "ALL"
    r -> r
  }
  use snapshots <- result.try(
    list.try_map(platforms, fn(p) { snapshot(conn, p, now, fetch) }),
  )
  case list.all(snapshots, fn(s) { s == Error(Nil) }) {
    True -> Ok(demo_roster(label))
    False -> {
      let ranked =
        snapshots
        |> list.flat_map(fn(s) { result.unwrap(s, []) })
        |> list.sort(fn(a, b) {
          case int.compare(b.1.lp, a.1.lp) {
            order.Eq -> string.compare(a.1.puuid, b.1.puuid)
            other -> other
          }
        })
        |> list.take(100)
      use names <- result.try(resolve_names(conn, ranked, now, lookup_name))
      use ledger <- result.try(ledger_stats(conn, ranked))
      use units <- result.try(ledger_units(conn, ranked))
      let entries =
        list.index_map(ranked, fn(pair, i) {
          let #(platform, e) = pair
          let #(game_name, tag_line) =
            dict.get(names, e.puuid) |> result.unwrap(#("—", ""))
          let #(avg, top4, win) =
            dict.get(ledger, e.puuid) |> result.unwrap(#(0.0, 0.0, 0.0))
          LeaderboardEntry(
            rank: i + 1,
            game_name:,
            tag_line:,
            region: platform,
            lp: e.lp,
            tier_label: e.tier,
            games: e.wins + e.losses,
            avg_place: avg,
            top4_rate: top4,
            win_rate: win,
            top_units: dict.get(units, e.puuid) |> result.unwrap([]),
          )
        })
      Ok(LeaderboardResponse(region: label, entries:, source: "riot"))
    }
  }
}

/// Fresh cache, else a live fetch (stored), else a stale cache, else Error.
fn snapshot(
  conn: Connection,
  platform: String,
  now: Int,
  fetch: ApexFetch,
) -> Result(Result(List(#(String, ApexEntry)), Nil), Error) {
  use cached <- result.try(
    sqlight.query(
      "SELECT fetched_at, payload FROM ladder_cache WHERE platform = ?",
      on: conn,
      with: [sqlight.text(platform)],
      expecting: {
        use at <- decode.field(0, decode.int)
        use payload <- decode.field(1, decode.string)
        decode.success(#(at, payload))
      },
    ),
  )
  let tag = fn(entries: List(ApexEntry)) {
    list.map(entries, fn(e) { #(platform, e) })
  }
  case cached {
    [#(at, payload)] if now - at < ttl_secs ->
      Ok(decode_payload(payload) |> result.map(tag))
    _ ->
      case fetch(platform) {
        Ok(entries) -> {
          use _ <- result.try(sqlight.query(
            "INSERT INTO ladder_cache (platform, fetched_at, payload) VALUES (?, ?, ?)
             ON CONFLICT(platform) DO UPDATE SET fetched_at = excluded.fetched_at, payload = excluded.payload",
            on: conn,
            with: [
              sqlight.text(platform),
              sqlight.int(now),
              sqlight.text(encode_payload(entries)),
            ],
            expecting: decode.dynamic,
          ))
          Ok(Ok(tag(entries)))
        }
        Error(Nil) ->
          case cached {
            [#(_, payload)] -> Ok(decode_payload(payload) |> result.map(tag))
            _ -> Ok(Error(Nil))
          }
      }
  }
}

fn encode_payload(entries: List(ApexEntry)) -> String {
  json.array(entries, fn(e) {
    json.object([
      #("puuid", json.string(e.puuid)),
      #("tier", json.string(e.tier)),
      #("lp", json.int(e.lp)),
      #("wins", json.int(e.wins)),
      #("losses", json.int(e.losses)),
    ])
  })
  |> json.to_string
}

fn decode_payload(payload: String) -> Result(List(ApexEntry), Nil) {
  json.parse(payload, decode.list(apex_entry_decoder("")))
  |> result.replace_error(Nil)
}

/// Decodes one league-v1 entry. `tier_default` fills entries that carry no
/// `tier` field (apex league lists put the tier on the league, not entries).
pub fn apex_entry_decoder(tier_default: String) -> decode.Decoder(ApexEntry) {
  use puuid <- decode.field("puuid", decode.string)
  use tier <- decode.optional_field("tier", tier_default, decode.string)
  use lp <- decode.optional_field("lp", 0, decode.int)
  use league_points <- decode.optional_field("leaguePoints", lp, decode.int)
  use wins <- decode.optional_field("wins", 0, decode.int)
  use losses <- decode.optional_field("losses", 0, decode.int)
  decode.success(ApexEntry(puuid:, tier:, lp: league_points, wins:, losses:))
}

/// Cached names, plus up to `names_per_request` new lookups in rank order.
fn resolve_names(
  conn: Connection,
  ranked: List(#(String, ApexEntry)),
  now: Int,
  lookup_name: NameLookup,
) -> Result(dict.Dict(String, #(String, String)), Error) {
  use known <- result.try(
    rows_for(
      conn,
      "SELECT puuid, game_name, tag_line FROM riot_names WHERE puuid IN ",
      ranked,
      {
        use puuid <- decode.field(0, decode.string)
        use name <- decode.field(1, decode.string)
        use tag <- decode.field(2, decode.string)
        decode.success(#(puuid, #(name, tag)))
      },
    ),
  )
  let known = dict.from_list(known)
  let missing =
    ranked
    |> list.filter(fn(p) { !dict.has_key(known, { p.1 }.puuid) })
    |> list.take(names_per_request)
  list.try_fold(missing, known, fn(acc, pair) {
    let #(platform, e) = pair
    case lookup_name(e.puuid, platform) {
      Error(Nil) -> Ok(acc)
      Ok(#(name, tag)) -> {
        use _ <- result.try(sqlight.query(
          "INSERT OR REPLACE INTO riot_names (puuid, game_name, tag_line, fetched_at) VALUES (?, ?, ?, ?)",
          on: conn,
          with: [
            sqlight.text(e.puuid),
            sqlight.text(name),
            sqlight.text(tag),
            sqlight.int(now),
          ],
          expecting: decode.dynamic,
        ))
        Ok(dict.insert(acc, e.puuid, #(name, tag)))
      }
    }
  })
}

/// Avg place / top-4 % / win % from our real (non-demo) ledger rows.
fn ledger_stats(
  conn: Connection,
  ranked: List(#(String, ApexEntry)),
) -> Result(dict.Dict(String, #(Float, Float, Float)), Error) {
  rows_for(
    conn,
    "SELECT puuid, AVG(CAST(placement AS REAL)),
       AVG(CASE WHEN placement <= 4 THEN 100.0 ELSE 0.0 END),
       AVG(CASE WHEN placement = 1 THEN 100.0 ELSE 0.0 END)
     FROM matches WHERE is_demo = 0 AND puuid IN ",
    ranked,
    {
      use puuid <- decode.field(0, decode.string)
      use avg <- decode.field(1, decode.float)
      use top4 <- decode.field(2, decode.float)
      use win <- decode.field(3, decode.float)
      decode.success(#(puuid, #(avg, top4, win)))
    },
  )
  |> result.map(dict.from_list)
}

/// The three most-played units per PUUID in our real ledger rows.
fn ledger_units(
  conn: Connection,
  ranked: List(#(String, ApexEntry)),
) -> Result(dict.Dict(String, List(LeaderboardUnit)), Error) {
  use rows <- result.try(
    rows_for(
      conn,
      "SELECT m.puuid, u.unit_id, COUNT(*) FROM match_units u
     JOIN matches m ON m.match_id = u.match_id AND m.puuid = u.puuid
     WHERE m.is_demo = 0 AND m.puuid IN ",
      ranked,
      {
        use puuid <- decode.field(0, decode.string)
        use unit_id <- decode.field(1, decode.string)
        use n <- decode.field(2, decode.int)
        decode.success(#(puuid, unit_id, n))
      },
    ),
  )
  rows
  |> list.group(fn(r) { r.0 })
  |> dict.map_values(fn(_, rs) {
    rs
    |> list.sort(fn(a, b) { int.compare(b.2, a.2) })
    |> list.take(3)
    |> list.map(fn(r) {
      case list.find(unit_intel.all_set19_units(), fn(u) { u.unit_id == r.1 }) {
        Ok(u) -> LeaderboardUnit(u.unit_id, u.name, u.cost)
        Error(_) -> LeaderboardUnit(r.1, r.1, 1)
      }
    })
  })
  |> Ok
}

/// Runs `prefix <> "(?, ?, …) GROUP BY …"` for the ranked PUUIDs. The SQL
/// holds only placeholders; every PUUID is a bound parameter.
fn rows_for(
  conn: Connection,
  prefix: String,
  ranked: List(#(String, ApexEntry)),
  decoder: decode.Decoder(a),
) -> Result(List(a), Error) {
  case ranked {
    [] -> Ok([])
    _ -> {
      let params = list.map(ranked, fn(p) { sqlight.text({ p.1 }.puuid) })
      let holes = list.map(ranked, fn(_) { "?" }) |> string.join(", ")
      let group = case string.contains(prefix, "COUNT(*)") {
        True -> ") GROUP BY m.puuid, u.unit_id"
        False ->
          case string.contains(prefix, "AVG(") {
            True -> ") GROUP BY puuid"
            False -> ")"
          }
      }
      sqlight.query(
        prefix <> "(" <> holes <> group,
        on: conn,
        with: params,
        expecting: decoder,
      )
    }
  }
}

/// Placeholder roster (no Riot key / no data). No real names, no invented
/// stats: LP and tier are illustrative only and the response says "demo".
fn demo_roster(region_label: String) -> LeaderboardResponse {
  let regions = case region_label {
    "ALL" -> all_platforms
    r -> [r]
  }
  let entries =
    int.range(from: 1, to: 101, with: [], run: fn(acc, i) { [i, ..acc] })
    |> list.reverse
    |> list.map(fn(i) {
      let reg = case list.drop(regions, i % list.length(regions)) {
        [r, ..] -> r
        [] -> "NA1"
      }
      LeaderboardEntry(
        rank: i,
        game_name: "Demo Player " <> int.to_string(i),
        tag_line: "DEMO",
        region: reg,
        lp: int.max(0, 1500 - i * 12),
        tier_label: "DEMO",
        games: 0,
        avg_place: 0.0,
        top4_rate: 0.0,
        win_rate: 0.0,
        top_units: [],
      )
    })
  LeaderboardResponse(region: region_label, entries:, source: "demo")
}

/// Production fetcher: Challenger + Grandmaster + Master for a platform.
pub fn live_apex_fetch(platform_str: String) -> Result(List(ApexEntry), Nil) {
  let platform = riot_http.platform_from_string(platform_str)
  let leagues = [
    #("CHALLENGER", riot_http.fetch_challenger_league),
    #("GRANDMASTER", riot_http.fetch_grandmaster_league),
    #("MASTER", riot_http.fetch_master_league),
  ]
  list.try_fold(leagues, [], fn(acc, league) {
    let #(tier, fetch) = league
    case fetch(platform) {
      Error(_) -> Error(Nil)
      Ok(body) ->
        case
          json.parse(
            body,
            decode.at(["entries"], decode.list(apex_entry_decoder(tier))),
          )
        {
          Ok(entries) -> Ok(list.append(acc, entries))
          Error(_) -> Error(Nil)
        }
    }
  })
}

/// Production name lookup through account-v1.
pub fn live_name_lookup(
  puuid: String,
  platform_str: String,
) -> Result(#(String, String), Nil) {
  let platform = riot_http.platform_from_string(platform_str)
  case riot_http.fetch_account_by_puuid(platform, puuid) {
    Error(_) -> Error(Nil)
    Ok(body) ->
      json.parse(body, {
        use name <- decode.field("gameName", decode.string)
        use tag <- decode.field("tagLine", decode.string)
        decode.success(#(name, tag))
      })
      |> result.replace_error(Nil)
  }
}
