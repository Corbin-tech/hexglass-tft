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

pub fn platform_from_string(raw: String) -> Platform {
  case string.lowercase(string.trim(raw)) {
    "euw" | "euw1" -> Euw1
    "eune" | "eun1" -> Eun1
    "kr" -> Kr
    "jp" | "jp1" -> Jp1
    "br" | "br1" -> Br1
    "lan" | "la1" -> La1
    "las" | "la2" -> La2
    "oce" | "oc1" -> Oc1
    "tr" | "tr1" -> Tr1
    "ru" -> Ru
    "sg" | "sg2" -> Sg2
    "tw" | "tw2" -> Tw2
    "vn" | "vn2" -> Vn2
    _ -> Na1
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
    Ok(token) -> {
      let headers = [
        #("X-Riot-Token", token),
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

pub fn fetch_account_by_riot_id(
  platform: Platform,
  game_name: String,
  tag_line: String,
) -> Result(String, RiotHttpError) {
  let region = platform_to_region(platform)
  riot_get(account_by_riot_id_url(region, game_name, tag_line))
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

pub fn fetch_challenger_league(
  platform: Platform,
) -> Result(String, RiotHttpError) {
  riot_get(challenger_league_url(platform))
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
