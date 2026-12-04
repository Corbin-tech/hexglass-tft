import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string

pub type Platform {
  Na1
  Euw1
  Eun1
  Kr
  Jp1
  Br1
  La1
  La2
  Oc1
  Tr1
  Ru
  Sg2
  Tw2
  Vn2
}

pub type Region {
  Americas
  Europe
  Asia
  Sea
}

pub type RiotHttpError {
  MissingApiKey
  Unauthorized
  NotFound
  RateLimited(retry_after_secs: Int)
  HttpError(status: Int, body: String)
  NetworkError(reason: String)
}

pub const env_var_name = "HEXGLASS_RIOT_KEY"

@external(erlang, "hexglass_http_ffi", "get_env")
pub fn get_env(name: String) -> Result(String, Nil)

@external(erlang, "hexglass_http_ffi", "http_get")
pub fn raw_http_get(
  url: String,
  headers: List(#(String, String)),
  timeout_ms: Int,
) -> Result(#(Int, List(#(String, String)), String), String)

pub fn is_api_key_configured() -> Bool {
  case get_env(env_var_name) {
    Ok(_) -> True
    Error(_) -> False
  }
}

fn riot_host(subdomain: String) -> String {
  subdomain <> ".api." <> "riotgames" <> ".com"
}

pub fn platform_to_host(platform: Platform) -> String {
  let sub = case platform {
    Na1 -> "na1"
    Euw1 -> "euw1"
    Eun1 -> "eun1"
    Kr -> "kr"
    Jp1 -> "jp1"
    Br1 -> "br1"
    La1 -> "la1"
    La2 -> "la2"
    Oc1 -> "oc1"
    Tr1 -> "tr1"
    Ru -> "ru"
    Sg2 -> "sg2"
    Tw2 -> "tw2"
    Vn2 -> "vn2"
  }
  riot_host(sub)
}

/// Parses a platform name or short alias (`euw`, `EUW1`, `oc1`). An unknown
/// value is an error so that callers can reject it (T-098).
pub fn parse_platform(raw: String) -> Result(Platform, Nil) {
  case string.lowercase(string.trim(raw)) {
    "na" | "na1" -> Ok(Na1)
    "euw" | "euw1" -> Ok(Euw1)
    "eune" | "eun1" -> Ok(Eun1)
    "kr" -> Ok(Kr)
    "jp" | "jp1" -> Ok(Jp1)
    "br" | "br1" -> Ok(Br1)
    "lan" | "la1" -> Ok(La1)
    "las" | "la2" -> Ok(La2)
    "oce" | "oc1" -> Ok(Oc1)
    "tr" | "tr1" -> Ok(Tr1)
    "ru" -> Ok(Ru)
    "sg" | "sg2" -> Ok(Sg2)
    "tw" | "tw2" -> Ok(Tw2)
    "vn" | "vn2" -> Ok(Vn2)
    _ -> Error(Nil)
  }
}

/// Lenient form of `parse_platform` that defaults to NA1.
pub fn platform_from_string(raw: String) -> Platform {
  case parse_platform(raw) {
    Ok(platform) -> platform
    Error(Nil) -> Na1
  }
}

pub fn platform_to_region(platform: Platform) -> Region {
  case platform {
    Na1 | Br1 | La1 | La2 -> Americas
    Euw1 | Eun1 | Tr1 | Ru -> Europe
    Kr | Jp1 -> Asia
    Oc1 | Sg2 | Tw2 | Vn2 -> Sea
  }
}

pub fn region_to_host(region: Region) -> String {
  let sub = case region {
    Americas -> "americas"
    Europe -> "europe"
    Asia -> "asia"
    Sea -> "sea"
  }
  riot_host(sub)
}

pub fn account_by_riot_id_url(
  region: Region,
  game_name: String,
  tag_line: String,
) -> String {
  "https://"
  <> region_to_host(region)
  <> "/riot/account/v1/accounts/by-riot-id/"
  <> percent_encode_segment(game_name)
  <> "/"
  <> percent_encode_segment(tag_line)
}

pub fn account_by_puuid_url(region: Region, puuid: String) -> String {
  "https://"
  <> region_to_host(region)
  <> "/riot/account/v1/accounts/by-puuid/"
  <> percent_encode_segment(puuid)
}

pub fn match_ids_by_puuid_url(
  region: Region,
  puuid: String,
  count: Int,
) -> String {
  let clamped = case count {
    n if n <= 0 -> 20
    n if n > 100 -> 100
    n -> n
  }
  "https://"
  <> region_to_host(region)
  <> "/tft/match/v1/matches/by-puuid/"
  <> percent_encode_segment(puuid)
  <> "/ids?start=0&count="
  <> int.to_string(clamped)
}

pub fn match_detail_url(region: Region, match_id: String) -> String {
  "https://"
  <> region_to_host(region)
  <> "/tft/match/v1/matches/"
  <> percent_encode_segment(match_id)
}

pub fn challenger_league_url(platform: Platform) -> String {
  "https://"
  <> platform_to_host(platform)
  <> "/tft/league/v1/challenger?queue=RANKED_TFT"
}

pub fn grandmaster_league_url(platform: Platform) -> String {
  "https://"
  <> platform_to_host(platform)
  <> "/tft/league/v1/grandmaster?queue=RANKED_TFT"
}

pub fn master_league_url(platform: Platform) -> String {
  "https://"
  <> platform_to_host(platform)
  <> "/tft/league/v1/master?queue=RANKED_TFT"
}

pub fn league_entries_url(
  platform: Platform,
  tier: String,
  division: String,
  page: Int,
) -> String {
  let safe_page = case page <= 0 {
    True -> 1
    False -> page
  }
  "https://"
  <> platform_to_host(platform)
  <> "/tft/league/v1/entries/"
  <> percent_encode_segment(string.uppercase(tier))
  <> "/"
  <> percent_encode_segment(string.uppercase(division))
  <> "?queue=RANKED_TFT&page="
  <> int.to_string(safe_page)
}

pub fn league_entries_by_puuid_url(
  platform: Platform,
  puuid: String,
) -> String {
  "https://"
  <> platform_to_host(platform)
  <> "/tft/league/v1/by-puuid/"
  <> percent_encode_segment(puuid)
}

/// Parses an HTTP status + headers into a normalized Result, extracting
/// `Retry-After` seconds cleanly on HTTP 429 rate-limit responses.
pub fn interpret_response(
  status: Int,
  headers: List(#(String, String)),
  body: String,
) -> Result(String, RiotHttpError) {
  case status {
    s if s >= 200 && s < 300 -> Ok(body)
    401 | 403 -> Error(Unauthorized)
    404 -> Error(NotFound)
    429 -> Error(RateLimited(parse_retry_after(headers)))
    other -> Error(HttpError(status: other, body:))
  }
}

pub fn parse_retry_after(headers: List(#(String, String))) -> Int {
  case
    list.find(headers, fn(pair) { string.lowercase(pair.0) == "retry-after" })
  {
    Ok(#(_, raw_val)) ->
      case int.parse(string.trim(raw_val)) {
        Ok(secs) if secs > 0 -> secs
        _ -> 2
      }
    Error(_) -> 2
  }
}

/// Executes an authenticated GET against the official Riot Games API.
pub fn riot_get(url: String) -> Result(String, RiotHttpError) {
  case get_env(env_var_name) {
    Error(_) -> Error(MissingApiKey)
    Ok(token) -> riot_get_with_key(url, token)
  }
}

/// T-131: a GET with a caller-supplied key (a user's pasted dev key). The
/// key is used for this one request and is never stored or logged.
pub fn riot_get_with_key(
  url: String,
  token: String,
) -> Result(String, RiotHttpError) {
  case string.trim(token) {
    "" -> Error(MissingApiKey)
    key -> {
      let headers = [
        #("X-Riot-Token", key),
        #("Accept", "application/json"),
        #("User-Agent", "Hexglass/0.2"),
      ]
      case raw_http_get(url, headers, 10_000) {
        Error(reason) -> Error(NetworkError(reason))
        Ok(#(status, resp_headers, body)) ->
          interpret_response(status, resp_headers, body)
      }
    }
  }
}

/// T-131: tft-summoner-v1 by PUUID (carries `profileIconId`).
pub fn summoner_by_puuid_url(platform: Platform, puuid: String) -> String {
  "https://"
  <> platform_to_host(platform)
  <> "/tft/summoner/v1/summoners/by-puuid/"
  <> percent_encode_segment(puuid)
}

pub fn fetch_account_by_riot_id(
  platform: Platform,
  game_name: String,
  tag_line: String,
) -> Result(String, RiotHttpError) {
  let region = platform_to_region(platform)
  riot_get(account_by_riot_id_url(region, game_name, tag_line))
}

/// T-091: Riot ID (`gameName`, `tagLine`) for a PUUID.
pub fn fetch_account_by_puuid(
  platform: Platform,
  puuid: String,
) -> Result(String, RiotHttpError) {
  riot_get(account_by_puuid_url(platform_to_region(platform), puuid))
}

pub fn fetch_match_ids(
  platform: Platform,
  puuid: String,
  count: Int,
) -> Result(String, RiotHttpError) {
  let region = platform_to_region(platform)
  riot_get(match_ids_by_puuid_url(region, puuid, count))
}

pub fn fetch_match_by_id(
  platform: Platform,
  match_id: String,
) -> Result(String, RiotHttpError) {
  let region = platform_to_region(platform)
  riot_get(match_detail_url(region, match_id))
}

/// T-090: raw league-v1 entries JSON for a PUUID (all queues).
pub fn fetch_league_entries_by_puuid(
  platform: Platform,
  puuid: String,
) -> Result(String, RiotHttpError) {
  riot_get(league_entries_by_puuid_url(platform, puuid))
}

pub fn fetch_challenger_league(
  platform: Platform,
) -> Result(String, RiotHttpError) {
  riot_get(challenger_league_url(platform))
}

pub fn fetch_grandmaster_league(
  platform: Platform,
) -> Result(String, RiotHttpError) {
  riot_get(grandmaster_league_url(platform))
}

pub fn fetch_master_league(
  platform: Platform,
) -> Result(String, RiotHttpError) {
  riot_get(master_league_url(platform))
}

pub fn fetch_league_entries(
  platform: Platform,
  tier: String,
  division: String,
  page: Int,
) -> Result(String, RiotHttpError) {
  riot_get(league_entries_url(platform, tier, division, page))
}

pub fn find_header(
  headers: List(#(String, String)),
  target_lower: String,
) -> Option(String) {
  case
    list.find(headers, fn(pair) { string.lowercase(pair.0) == target_lower })
  {
    Ok(#(_, val)) -> Some(val)
    Error(_) -> None
  }
}

fn percent_encode_segment(raw: String) -> String {
  raw
  |> string.trim
  |> string.replace("%", "%25")
  |> string.replace(" ", "%20")
  |> string.replace("#", "%23")
  |> string.replace("/", "%2F")
}
