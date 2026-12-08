import gleam/dynamic/decode
import gleam/erlang/process
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain
import ingest/riot_http
import ingest/riot_match
import sqlight.{type Connection, type Error}

/// Crawl-wide HTTP 429 retry budget (Category 2 audit polish item 5). A sync
/// request sleeps at most `max_rate_limit_retries * backoff_cap_secs` seconds
/// beyond its normal work, staying safe inside a single HTTP request.
pub const max_rate_limit_retries = 2

pub const backoff_cap_secs = 5

/// Capped Retry-After in milliseconds, clamped to `[1s, backoff_cap_secs]` so
/// a missing or huge Retry-After header never hangs the sync request.
pub fn backoff_ms(retry_after_secs: Int) -> Int {
  clamp(retry_after_secs, 1, backoff_cap_secs) * 1000
}

/// True while the crawl-wide 429 retry budget still has room.
pub fn can_retry(retries_used: Int) -> Bool {
  retries_used < max_rate_limit_retries
}

pub type LiveSyncReport {
  LiveSyncReport(
    region: String,
    tier_used: String,
    players_scanned: Int,
    matches_fetched: Int,
    already_ingested: Int,
    participants_ingested: Int,
    skipped_non_set19: Int,
    rate_limited: Bool,
  )
}

pub type LiveSyncError {
  MissingKey
  AuthError
  RateLimitError(retry_after_secs: Int)
  FetchFailed(reason: String)
}

pub type LadderTierSource {
  ApexChallenger
  ApexGrandmaster
  ApexMaster
  DivisionTier(tier: String, division: String)
}

pub fn ladder_source_label(source: LadderTierSource) -> String {
  case source {
    ApexChallenger -> "CHALLENGER"
    ApexGrandmaster -> "GRANDMASTER"
    ApexMaster -> "MASTER"
    DivisionTier(tier, division) -> tier <> " " <> division
  }
}

pub fn ladder_source_rank_tier(source: LadderTierSource) -> domain.RankTier {
  case source {
    ApexChallenger -> domain.Challenger
    ApexGrandmaster -> domain.GrandmasterPlus
    ApexMaster -> domain.MasterPlus
    DivisionTier("DIAMOND", _) -> domain.DiamondPlus
    DivisionTier("EMERALD", _) -> domain.EmeraldPlus
    DivisionTier(_, _) -> domain.AllRanks
  }
}

/// Ordered Day-1-safe ladder cascade. When apex tiers are empty right after a
/// set launch, crawling automatically falls through to Diamond, Emerald,
/// Platinum, Gold, Silver, Bronze, and Iron until active players are found.
/// Passing an explicit `tier_override` (e.g. `"GOLD"` or `"EMERALD"`) starts
/// the cascade directly at that tier.
pub fn tier_cascade_order(
  tier_override: Option(String),
) -> List(LadderTierSource) {
  let full = [
    ApexChallenger,
    ApexGrandmaster,
    ApexMaster,
    DivisionTier("DIAMOND", "I"),
    DivisionTier("EMERALD", "I"),
    DivisionTier("PLATINUM", "I"),
    DivisionTier("GOLD", "I"),
    DivisionTier("SILVER", "I"),
    DivisionTier("BRONZE", "I"),
    DivisionTier("IRON", "I"),
  ]
  case tier_override {
    None -> full
    Some(raw) -> {
      let norm = string.uppercase(string.trim(raw))
      case norm {
        "" | "AUTO" -> full
        "CHALLENGER" -> full
        "GRANDMASTER" | "GM" -> list.drop(full, 1)
        "MASTER" -> list.drop(full, 2)
        "DIAMOND" -> list.drop(full, 3)
        "EMERALD" -> list.drop(full, 4)
        "PLATINUM" | "PLAT" -> list.drop(full, 5)
        "GOLD" -> list.drop(full, 6)
        "SILVER" -> list.drop(full, 7)
        "BRONZE" -> list.drop(full, 8)
        "IRON" -> list.drop(full, 9)
        _ -> full
      }
    }
  }
}

/// Decodes Riot `/tft/league/v1/{challenger,grandmaster,master}` JSON into a
/// list of player PUUIDs. Entries without a `puuid` field are skipped cleanly.
pub fn decode_challenger_puuids(
  raw: String,
) -> Result(List(String), json.DecodeError) {
  let entry_dec = {
    use puuid <- decode.optional_field("puuid", "", decode.string)
    decode.success(puuid)
  }
  let league_dec = {
    use entries <- decode.field("entries", decode.list(entry_dec))
    decode.success(
      entries
      |> list.map(string.trim)
      |> list.filter(fn(p) { p != "" }),
    )
  }
  json.parse(raw, league_dec)
}

/// Decodes Riot `/tft/league/v1/entries/{tier}/{division}` JSON array into a
/// list of player PUUIDs.
pub fn decode_league_entries_puuids(
  raw: String,
) -> Result(List(String), json.DecodeError) {
  let entry_dec = {
    use puuid <- decode.optional_field("puuid", "", decode.string)
    decode.success(puuid)
  }
  case json.parse(raw, decode.list(entry_dec)) {
    Ok(puuids) ->
      Ok(
        puuids
        |> list.map(string.trim)
        |> list.filter(fn(p) { p != "" }),
      )
    Error(err) -> Error(err)
  }
}

/// Decodes Riot `/riot/account/v1/accounts/by-riot-id/{gameName}/{tagLine}`
/// JSON into the player's PUUID.
pub fn decode_account_puuid(raw: String) -> Result(String, json.DecodeError) {
  let dec = {
    use puuid <- decode.field("puuid", decode.string)
    decode.success(string.trim(puuid))
  }
  json.parse(raw, dec)
}

/// Decodes Riot `/tft/match/v1/matches/by-puuid/{puuid}/ids` JSON.
pub fn decode_match_ids(raw: String) -> Result(List(String), json.DecodeError) {
  json.parse(raw, decode.list(decode.string))
}

/// An explicitly different set is skipped even if the patch decoder fell
/// back to the active Set 19 patch.
pub fn ingest_live_match(
  conn: Connection,
  decoded: #(Int, riot_match.RiotMatchPayload),
  rank_of: fn(String) -> domain.RankTier,
) -> Result(Option(Int), Error) {
  case decoded {
    #(19, payload) ->
      riot_match.ingest_public_match(conn, payload, rank_of) |> result.map(Some)
    _ -> Ok(None)
  }
}

/// Crawls top active players on the requested Riot platform (automatically
/// cascading down from Challenger -> Iron I on set launch day) and idempotently
/// ingests Set 19 matches into `public_riot` (zero augments).
pub fn sync_live_region(
  conn: Connection,
  region_str: String,
  max_players: Int,
  matches_per_player: Int,
) -> Result(LiveSyncReport, LiveSyncError) {
  sync_live_region_with_options(
    conn,
    region_str,
    max_players,
    matches_per_player,
    None,
    None,
  )
}

/// Same as `sync_live_region`, plus optional `tier_override` (e.g. `"GOLD"`,
/// `"EMERALD"`) or `riot_id_override` (e.g. `"Player#NA1"`) for direct seeding.
pub fn sync_live_region_with_options(
  conn: Connection,
  region_str: String,
  max_players: Int,
  matches_per_player: Int,
  tier_override: Option(String),
  riot_id_override: Option(String),
) -> Result(LiveSyncReport, LiveSyncError) {
  let normalized_region = case string.trim(region_str) {
    "" -> "oc1"
    r -> string.lowercase(r)
  }
  let platform = riot_http.platform_from_string(normalized_region)
  let player_limit = clamp(max_players, 1, 20)
  let match_limit = clamp(matches_per_player, 1, 20)

  let seed_result = case riot_id_override {
    Some(riot_id) -> seed_from_riot_id(platform, riot_id)
    None ->
      cascade_ladder_puuids(
        platform,
        tier_cascade_order(tier_override),
        player_limit,
      )
  }

  case seed_result {
    Error(err) -> Error(err)
    Ok(#(tier_label, rank_tier, puuids)) -> {
      let #(match_ids, hit_rate_limit_ids) =
        collect_match_ids(platform, puuids, match_limit, [], False, 0)

      let unique_ids = list.unique(match_ids)
      let complete_ids = fully_ingested_match_ids(conn, unique_ids)
      let pending_ids =
        list.filter(unique_ids, fn(id) { !list.contains(complete_ids, id) })
      let #(fetched, ingested, skipped, hit_rate_limit_matches) =
        fetch_and_ingest_matches(
          conn,
          platform,
          // T-096: only the seed players' tier is known.
          fn(puuid) {
            case list.contains(puuids, puuid) {
              True -> rank_tier
              False -> domain.AllRanks
            }
          },
          pending_ids,
          0,
          0,
          0,
          hit_rate_limit_ids,
          0,
        )

      Ok(LiveSyncReport(
        region: normalized_region,
        tier_used: tier_label,
        players_scanned: list.length(puuids),
        matches_fetched: fetched,
        already_ingested: list.length(complete_ids),
        participants_ingested: ingested,
        skipped_non_set19: skipped,
        rate_limited: hit_rate_limit_matches,
      ))
    }
  }
}

fn seed_from_riot_id(
  platform: riot_http.Platform,
  riot_id: String,
) -> Result(#(String, domain.RankTier, List(String)), LiveSyncError) {
  case string.split_once(string.trim(riot_id), "#") {
    Error(_) ->
      Error(FetchFailed("riot_id must be formatted as GameName#TagLine"))
    Ok(#(game_name, tag_line)) ->
      case riot_http.fetch_account_by_riot_id(platform, game_name, tag_line) {
        Error(riot_http.MissingApiKey) -> Error(MissingKey)
        Error(riot_http.Unauthorized) -> Error(AuthError)
        Error(riot_http.RateLimited(secs)) -> Error(RateLimitError(secs))
        Error(riot_http.NotFound) ->
          Error(FetchFailed("Riot ID not found: " <> riot_id))
        Error(riot_http.HttpError(status, _)) ->
          Error(FetchFailed("Riot HTTP error " <> string.inspect(status)))
        Error(riot_http.NetworkError(reason)) -> Error(FetchFailed(reason))
        Ok(body) ->
          case decode_account_puuid(body) {
            Ok(puuid) if puuid != "" ->
              Ok(#("RIOT_ID:" <> riot_id, domain.AllRanks, [puuid]))
            _ -> Error(FetchFailed("Failed to decode Riot account PUUID"))
          }
      }
  }
}

fn cascade_ladder_puuids(
  platform: riot_http.Platform,
  sources: List(LadderTierSource),
  player_limit: Int,
) -> Result(#(String, domain.RankTier, List(String)), LiveSyncError) {
  case sources {
    [] -> Ok(#("EMPTY", domain.AllRanks, []))
    [source, ..rest] ->
      case fetch_tier_puuids(platform, source) {
        Error(MissingKey) -> Error(MissingKey)
        Error(AuthError) -> Error(AuthError)
        Error(RateLimitError(secs)) -> Error(RateLimitError(secs))
        Error(_) -> cascade_ladder_puuids(platform, rest, player_limit)
        Ok([]) -> cascade_ladder_puuids(platform, rest, player_limit)
        Ok(puuids) ->
          Ok(#(
            ladder_source_label(source),
            ladder_source_rank_tier(source),
            list.take(puuids, player_limit),
          ))
      }
  }
}

fn fetch_tier_puuids(
  platform: riot_http.Platform,
  source: LadderTierSource,
) -> Result(List(String), LiveSyncError) {
  let resp = case source {
    ApexChallenger -> riot_http.fetch_challenger_league(platform)
    ApexGrandmaster -> riot_http.fetch_grandmaster_league(platform)
    ApexMaster -> riot_http.fetch_master_league(platform)
    DivisionTier(tier, division) ->
      riot_http.fetch_league_entries(platform, tier, division, 1)
  }
  case resp {
    Error(riot_http.MissingApiKey) -> Error(MissingKey)
    Error(riot_http.Unauthorized) -> Error(AuthError)
    Error(riot_http.RateLimited(secs)) -> Error(RateLimitError(secs))
    Error(riot_http.NotFound) -> Ok([])
    Error(riot_http.HttpError(status, _)) ->
      Error(FetchFailed("Riot HTTP error " <> string.inspect(status)))
    Error(riot_http.NetworkError(reason)) -> Error(FetchFailed(reason))
    Ok(body) -> {
      let decoded = case source {
        ApexChallenger | ApexGrandmaster | ApexMaster ->
          decode_challenger_puuids(body)
        DivisionTier(_, _) -> decode_league_entries_puuids(body)
      }
      case decoded {
        Ok(puuids) -> Ok(puuids)
        Error(_) ->
          Error(FetchFailed(
            "Failed to decode " <> ladder_source_label(source) <> " JSON",
          ))
      }
    }
  }
}

/// Match IDs whose eight participant rows are already stored. Filtering
/// these before Match-v1 detail fetches is what makes repeated syncs cheap:
/// idempotent database writes alone do not save the much scarcer Riot API
/// request budget.
/// shortcut: matches stored before schema v10 are not fetched again, so
/// their tempo columns stay NULL. Upgrade if tempo stats need history.
fn fully_ingested_match_ids(
  conn: Connection,
  match_ids: List(String),
) -> List(String) {
  case match_ids {
    [] -> []
    _ -> {
      let placeholders = string.join(list.map(match_ids, fn(_) { "?" }), ", ")
      case
        sqlight.query(
          "SELECT match_id FROM matches WHERE match_id IN ("
            <> placeholders
            <> ") GROUP BY match_id HAVING COUNT(DISTINCT puuid) >= 8",
          on: conn,
          with: list.map(match_ids, sqlight.text),
          expecting: decode.at([0], decode.string),
        )
      {
        Ok(ids) -> ids
        Error(_) -> []
      }
    }
  }
}

/// Development keys are capped at 100 requests per 120 seconds. A conservative
/// floor keeps long crawls inside that budget instead of sprinting into a 429
/// after the first ~90 matches. Production-key deployments can lower it.
pub const default_request_interval_ms = 1300

fn throttle_request() -> Nil {
  let ms = case riot_http.get_env("HEXGLASS_RIOT_MIN_INTERVAL_MS") {
    Ok(raw) ->
      case int.parse(string.trim(raw)) {
        Ok(n) if n >= 0 -> n
        _ -> default_request_interval_ms
      }
    Error(_) -> default_request_interval_ms
  }
  process.sleep(ms)
}

fn collect_match_ids(
  platform: riot_http.Platform,
  puuids: List(String),
  count: Int,
  acc: List(String),
  rate_limited: Bool,
  retries_used: Int,
) -> #(List(String), Bool) {
  case puuids, rate_limited {
    [], _ -> #(acc, rate_limited)
    _, True -> #(acc, True)
    [puuid, ..rest], False -> {
      throttle_request()
      case riot_http.fetch_match_ids(platform, puuid, count) {
        Error(riot_http.RateLimited(secs)) ->
          case can_retry(retries_used) {
            // Bounded Retry-After backoff: sleep the capped window and retry
            // the same player before giving up on the crawl.
            True -> {
              process.sleep(backoff_ms(secs))
              collect_match_ids(
                platform,
                puuids,
                count,
                acc,
                False,
                retries_used + 1,
              )
            }
            False -> #(acc, True)
          }
        Error(_) ->
          collect_match_ids(platform, rest, count, acc, False, retries_used)
        Ok(body) ->
          case decode_match_ids(body) {
            Ok(ids) ->
              collect_match_ids(
                platform,
                rest,
                count,
                list.append(acc, ids),
                False,
                retries_used,
              )
            Error(_) ->
              collect_match_ids(platform, rest, count, acc, False, retries_used)
          }
      }
    }
  }
}

fn fetch_and_ingest_matches(
  conn: Connection,
  platform: riot_http.Platform,
  rank_of: fn(String) -> domain.RankTier,
  match_ids: List(String),
  fetched: Int,
  ingested: Int,
  skipped: Int,
  rate_limited: Bool,
  retries_used: Int,
) -> #(Int, Int, Int, Bool) {
  case match_ids, rate_limited {
    [], _ -> #(fetched, ingested, skipped, rate_limited)
    _, True -> #(fetched, ingested, skipped, True)
    [match_id, ..rest], False -> {
      throttle_request()
      case riot_http.fetch_match_by_id(platform, match_id) {
        Error(riot_http.RateLimited(secs)) ->
          case can_retry(retries_used) {
            // Bounded Retry-After backoff: sleep the capped window and retry
            // the same match before giving up on the crawl.
            True -> {
              process.sleep(backoff_ms(secs))
              fetch_and_ingest_matches(
                conn,
                platform,
                rank_of,
                match_ids,
                fetched,
                ingested,
                skipped,
                False,
                retries_used + 1,
              )
            }
            False -> #(fetched, ingested, skipped, True)
          }
        Error(_) ->
          fetch_and_ingest_matches(
            conn,
            platform,
            rank_of,
            rest,
            fetched,
            ingested,
            skipped,
            False,
            retries_used,
          )
        Ok(body) ->
          case riot_match.decode_riot_v1_match_json(body) {
            Error(_) ->
              fetch_and_ingest_matches(
                conn,
                platform,
                rank_of,
                rest,
                fetched + 1,
                ingested,
                skipped,
                False,
                retries_used,
              )
            Ok(decoded) ->
              case ingest_live_match(conn, decoded, rank_of) {
                Ok(None) ->
                  fetch_and_ingest_matches(
                    conn,
                    platform,
                    rank_of,
                    rest,
                    fetched + 1,
                    ingested,
                    skipped + 1,
                    False,
                    retries_used,
                  )
                Ok(Some(added)) ->
                  fetch_and_ingest_matches(
                    conn,
                    platform,
                    rank_of,
                    rest,
                    fetched + 1,
                    ingested + added,
                    skipped,
                    False,
                    retries_used,
                  )
                Error(_) ->
                  fetch_and_ingest_matches(
                    conn,
                    platform,
                    rank_of,
                    rest,
                    fetched + 1,
                    ingested,
                    skipped,
                    False,
                    retries_used,
                  )
              }
          }
      }
    }
  }
}

fn clamp(value: Int, min_v: Int, max_v: Int) -> Int {
  case value {
    v if v < min_v -> min_v
    v if v > max_v -> max_v
    v -> v
  }
}
