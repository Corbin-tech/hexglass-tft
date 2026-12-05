//// T-131: Riot account lookup for the connect flow (account-v1 Riot ID →
//// PUUID) with the server's configured key.

import gleam/dynamic/decode
import gleam/json
import gleam/result
import ingest/riot_http.{type RiotHttpError}

pub type ResolvedAccount {
  ResolvedAccount(puuid: String, game_name: String, tag_line: String)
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

/// Riot ID → account through account-v1, with the server's configured key.
pub fn resolve(
  platform_s: String,
  game_name: String,
  tag_line: String,
) -> Result(ResolvedAccount, RiotHttpError) {
  let platform = riot_http.platform_from_string(platform_s)
  let url =
    riot_http.account_by_riot_id_url(
      riot_http.platform_to_region(platform),
      game_name,
      tag_line,
    )
  use body <- result.try(riot_http.riot_get(url))
  parse_account(body)
  |> result.replace_error(riot_http.HttpError(200, "unreadable account"))
}

/// PUUID → current Riot ID through account-v1, for refreshing stale display
/// caches and detecting GDPR `rtbf(...)` markers.
pub fn resolve_by_puuid(
  platform_s: String,
  puuid: String,
) -> Result(ResolvedAccount, RiotHttpError) {
  let platform = riot_http.platform_from_string(platform_s)
  use body <- result.try(riot_http.fetch_account_by_puuid(platform, puuid))
  parse_account(body)
  |> result.replace_error(riot_http.HttpError(200, "unreadable account"))
}
