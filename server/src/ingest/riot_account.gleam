//// T-131: Riot account lookups for the connect flows (account-v1 Riot ID →
//// PUUID, tft-summoner-v1 profile icon). A pasted dev key is used for one
//// request only; it is never stored (SQLite, logs or binaries).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/result
import ingest/riot_http.{type RiotHttpError}

pub type ResolvedAccount {
  ResolvedAccount(puuid: String, game_name: String, tag_line: String)
}

/// Whether the key behind a Riot call works. Dev keys expire every 24 hours,
/// so the UI must say why lookups stopped instead of failing quietly.
pub type KeyState {
  KeyOk
  KeyExpired
  KeyMissing
}

pub fn key_state_to_string(s: KeyState) -> String {
  case s {
    KeyOk -> "ok"
    KeyExpired -> "expired"
    KeyMissing -> "missing"
  }
}

pub fn key_state_of(result: Result(a, RiotHttpError)) -> KeyState {
  case result {
    Ok(_) -> KeyOk
    Error(riot_http.Unauthorized) -> KeyExpired
    Error(riot_http.MissingApiKey) -> KeyMissing
    Error(_) -> KeyOk
  }
}

pub fn parse_account(body: String) -> Result(ResolvedAccount, Nil) {
  json.parse(body, {
    use puuid <- decode.field("puuid", decode.string)
    use game_name <- decode.optional_field("gameName", "", decode.string)
    use tag_line <- decode.optional_field("tagLine", "", decode.string)
    decode.success(ResolvedAccount(puuid:, game_name:, tag_line:))
  })
  |> result.replace_error(Nil)
}

pub fn parse_profile_icon(body: String) -> Result(Int, Nil) {
  json.parse(body, decode.at(["profileIconId"], decode.int))
  |> result.replace_error(Nil)
}

fn get(url: String, dev_key: Option(String)) -> Result(String, RiotHttpError) {
  case dev_key {
    Some(key) -> riot_http.riot_get_with_key(url, key)
    None -> riot_http.riot_get(url)
  }
}

/// Riot ID → account through account-v1, with the user's pasted dev key or
/// the server's configured key.
pub fn resolve(
  platform_s: String,
  game_name: String,
  tag_line: String,
  dev_key: Option(String),
) -> Result(ResolvedAccount, RiotHttpError) {
  let platform = riot_http.platform_from_string(platform_s)
  let url =
    riot_http.account_by_riot_id_url(
      riot_http.platform_to_region(platform),
      game_name,
      tag_line,
    )
  use body <- result.try(get(url, dev_key))
  parse_account(body)
  |> result.replace_error(riot_http.HttpError(200, "unreadable account"))
}

/// The account's current profile icon (tft-summoner-v1).
pub fn profile_icon(
  platform_s: String,
  puuid: String,
  dev_key: Option(String),
) -> Result(Int, RiotHttpError) {
  let platform = riot_http.platform_from_string(platform_s)
  use body <- result.try(get(
    riot_http.summoner_by_puuid_url(platform, puuid),
    dev_key,
  ))
  parse_profile_icon(body)
  |> result.replace_error(riot_http.HttpError(200, "unreadable summoner"))
}
