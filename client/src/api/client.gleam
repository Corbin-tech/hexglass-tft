import api/transport
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/string
import gleam/uri
import hexglass/codec
import hexglass/community
import hexglass/domain.{
  type AugmentTiersResponse, type CompGuide, type CompPositioning,
  type CompsResponse, type ConditionalCompsResponse, type DataScope,
  type ExplorerQuery, type ExplorerResponse, type GameMode,
  type LeaderboardResponse, type NewsResponse, type PlayerProfileResponse,
  type RankTier, type SavedBookmark, type StagedAugmentPick, AllRanks,
  Challenger, DiamondPlus, EmeraldPlus, GrandmasterPlus, MasterPlus,
}
import lustre/effect.{type Effect}
import rsvp

@external(javascript, "../api_base_ffi.mjs", "current_origin")
fn current_origin() -> String

@external(javascript, "../api_base_ffi.mjs", "configured_api_origin")
fn configured_api_origin() -> String

/// T-103 + UX-3: web origins (the dev proxy, a same-origin deploy) use relative
/// `/api` URLs. The packaged Tauri overlay has no `/api`, so it calls the
/// local server using the shell-configured port from `get_overlay_config`.
pub fn api_base_for(origin: String) -> String {
  case
    string.starts_with(origin, "tauri:")
    || string.contains(origin, "://tauri.localhost")
  {
    True -> configured_api_origin()
    False -> ""
  }
}

fn api_base() -> String {
  api_base_for(current_origin())
}

/// T-108: one label per failure kind, so a 500 never reads as "offline".
pub fn error_label(err: rsvp.Error) -> String {
  case err {
    rsvp.NetworkError -> "API OFFLINE"
    rsvp.HttpError(resp) ->
      case resp.status >= 500 {
        True -> "SERVER ERROR " <> int.to_string(resp.status)
        False -> "REQUEST ERROR " <> int.to_string(resp.status)
      }
    rsvp.BadBody | rsvp.JsonError(_) | rsvp.UnhandledResponse(_) ->
      "BAD RESPONSE"
    rsvp.BadUrl(_) -> "BAD REQUEST URL"
  }
}

pub type ErrorContext {
  GeneralRequest
  PlayerLookup(String)
}

pub fn friendly_error(context: ErrorContext, err: rsvp.Error) -> String {
  case context, err {
    _, rsvp.NetworkError -> "Couldn't reach the local server — is it running?"
    PlayerLookup(region), rsvp.HttpError(resp) if resp.status == 404 ->
      "We couldn't find that Riot ID in "
      <> region
      <> " — check the name and tag."
    _, rsvp.HttpError(resp) if resp.status >= 500 ->
      "The local server couldn't finish the request. Try again."
    _, rsvp.HttpError(_) | _, rsvp.BadUrl(_) ->
      "That request couldn't be completed. Check your choices and try again."
    _, _ -> "The local server sent a response we couldn't read. Try again."
  }
}

/// T-109: every free-text query value is percent-encoded (Riot IDs can hold
/// spaces, `&`, `+` and `#`). `uri.percent_encode` keeps `+`, which a query
/// parser reads as a space, so `+` is encoded as well.
pub fn query_value(raw: String) -> String {
  raw
  |> uri.percent_encode
  |> string.replace("+", "%2B")
}

pub type UnitOption {
  UnitOption(
    api_name: String,
    name: String,
    cost: Int,
    icon: String,
    traits: List(String),
    unlock_condition: Option(String),
  )
}

pub type TraitOption {
  TraitOption(api_name: String, name: String, icon: String, is_dynamic: Bool)
}

pub type ItemOption {
  ItemOption(api_name: String, name: String, icon: String)
}

pub type AugmentOption {
  AugmentOption(api_name: String, name: String, tier: String)
}

pub type CatalogMetadata {
  CatalogMetadata(
    units: List(UnitOption),
    traits: List(TraitOption),
    items: List(ItemOption),
    augments: List(AugmentOption),
  )
}

/// Live server status used for the patch badge and patch selector chips.
pub type StatusInfo {
  StatusInfo(
    active_patch: String,
    riot_api_configured: Bool,
    cdragon_cached: Bool,
    /// T-093: the API is still serving demo seed rows.
    demo_data: Bool,
  )
}

/// T-100: store a Riot ID as the local player (server resolves the PUUID).
pub fn fetch_status(
  on_response: fn(Result(StatusInfo, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let dec = {
    use active_patch <- decode.field("active_patch", decode.string)
    use riot_api_configured <- decode.field("riot_api_configured", decode.bool)
    use cdragon_cached <- decode.field("cdragon_cached", decode.bool)
    use demo_data <- decode.optional_field("demo_data", False, decode.bool)
    decode.success(StatusInfo(
      active_patch:,
      riot_api_configured:,
      cdragon_cached:,
      demo_data:,
    ))
  }
  transport.get(
    api_base() <> "/api/status",
    transport.expect_json(dec, on_response),
  )
}

pub fn fetch_comps(
  scope: DataScope,
  rank_floor: RankTier,
  patch: Option(String),
  mode: GameMode,
  on_response: fn(Result(CompsResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let scope_param = domain.scope_to_string(scope)
  let rank_param = case rank_floor {
    AllRanks -> "all"
    EmeraldPlus -> "emerald_plus"
    DiamondPlus -> "diamond_plus"
    MasterPlus -> "master_plus"
    GrandmasterPlus -> "grandmaster_plus"
    Challenger -> "challenger"
  }
  let patch_param = case patch {
    Some(p) -> "&patch=" <> query_value(p)
    None -> ""
  }
  let url =
    api_base()
    <> "/api/comps?scope="
    <> scope_param
    <> "&rank="
    <> rank_param
    <> patch_param
    <> "&mode="
    <> domain.game_mode_to_string(mode)
  transport.get(
    url,
    transport.expect_json(codec.comps_response_decoder(), on_response),
  )
}

pub fn fetch_comp_guide(
  comp_id: String,
  on_response: fn(Result(CompGuide, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = api_base() <> "/api/comps/guide?comp_id=" <> query_value(comp_id)
  transport.get(
    url,
    transport.expect_json(codec.comp_guide_decoder(), on_response),
  )
}

pub fn fetch_comp_positioning(
  comp_id: String,
  patch: Option(String),
  on_response: fn(Result(CompPositioning, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let patch_param = case patch {
    Some(p) -> "&patch=" <> query_value(p)
    None -> ""
  }
  let url =
    api_base()
    <> "/api/comps/positioning?comp_id="
    <> query_value(comp_id)
    <> patch_param
  transport.get(
    url,
    transport.expect_json(codec.comp_positioning_decoder(), on_response),
  )
}

pub fn fetch_conditional_comps(
  scope: DataScope,
  on_response: fn(Result(ConditionalCompsResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url =
    api_base()
    <> "/api/comps/conditional?scope="
    <> domain.scope_to_string(scope)
  transport.get(
    url,
    transport.expect_json(
      codec.conditional_comps_response_decoder(),
      on_response,
    ),
  )
}

pub fn fetch_leaderboard(
  region: String,
  on_response: fn(Result(LeaderboardResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = api_base() <> "/api/leaderboard?region=" <> query_value(region)
  transport.get(
    url,
    transport.expect_json(codec.leaderboard_response_decoder(), on_response),
  )
}

pub fn fetch_news(
  on_response: fn(Result(NewsResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/news",
    transport.expect_json(codec.news_response_decoder(), on_response),
  )
}

/// T-081: ledger-driven augment tier list (curated editorial + offer-
/// conditional personal/group ledger stats).
pub fn fetch_augment_tiers(
  scope: DataScope,
  patch: Option(String),
  stage: String,
  on_response: fn(Result(AugmentTiersResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let scope_label = case scope {
    domain.LocalPersonal -> "personal"
    domain.GroupSynced -> "group"
    domain.PublicRiotApi -> "personal"
  }
  let patch_param = case patch {
    Some(p) -> "&patch=" <> query_value(p)
    None -> ""
  }
  let url =
    api_base()
    <> "/api/augments/tiers?scope="
    <> scope_label
    <> patch_param
    <> "&stage="
    <> query_value(stage)
  transport.get(
    url,
    transport.expect_json(codec.augment_tiers_response_decoder(), on_response),
  )
}

pub fn fetch_player_profile(
  riot_id: String,
  region: String,
  on_response: fn(Result(PlayerProfileResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url =
    api_base()
    <> "/api/player?riot_id="
    <> query_value(riot_id)
    <> "&region="
    <> query_value(region)
  transport.get(
    url,
    transport.expect_json(codec.player_profile_response_decoder(), on_response),
  )
}

pub fn fetch_explorer(
  query: ExplorerQuery,
  mode: GameMode,
  on_response: fn(Result(ExplorerResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.post(
    api_base() <> "/api/explorer?mode=" <> domain.game_mode_to_string(mode),
    codec.encode_explorer_query(query),
    transport.expect_json(codec.explorer_response_decoder(), on_response),
  )
}

pub fn fetch_bookmarks(
  on_response: fn(Result(List(SavedBookmark), rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/bookmarks",
    transport.expect_json(decode.list(codec.bookmark_decoder()), on_response),
  )
}

pub fn save_bookmark(
  bookmark: SavedBookmark,
  on_response: fn(Result(SavedBookmark, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.post(
    api_base() <> "/api/bookmarks",
    codec.encode_bookmark(bookmark),
    transport.expect_json(codec.bookmark_decoder(), on_response),
  )
}

pub fn delete_bookmark(
  id: String,
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let deleted_decoder = decode.at(["deleted"], decode.string)
  transport.delete(
    api_base() <> "/api/bookmarks/" <> query_value(id),
    json.object([]),
    transport.expect_json(deleted_decoder, on_response),
  )
}

pub fn fetch_catalog_metadata(
  on_response: fn(Result(CatalogMetadata, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let unit_dec = {
    use api_name <- decode.field("api_name", decode.string)
    use name <- decode.field("name", decode.string)
    use cost <- decode.field("cost", decode.int)
    use icon <- decode.field("icon", decode.string)
    use traits <- decode.optional_field(
      "traits",
      [],
      decode.list(decode.string),
    )
    use unlock_condition <- decode.optional_field(
      "unlock_condition",
      None,
      decode.optional(decode.string),
    )
    decode.success(UnitOption(
      api_name:,
      name:,
      cost:,
      icon:,
      traits:,
      unlock_condition:,
    ))
  }
  let trait_dec = {
    use api_name <- decode.field("api_name", decode.string)
    use name <- decode.field("name", decode.string)
    use icon <- decode.field("icon", decode.string)
    use is_dynamic <- decode.optional_field("is_dynamic", False, decode.bool)
    decode.success(TraitOption(api_name:, name:, icon:, is_dynamic:))
  }
  let item_dec = {
    use api_name <- decode.field("api_name", decode.string)
    use name <- decode.field("name", decode.string)
    use icon <- decode.field("icon", decode.string)
    decode.success(ItemOption(api_name:, name:, icon:))
  }
  let aug_dec = {
    use api_name <- decode.field("api_name", decode.string)
    use name <- decode.field("name", decode.string)
    use tier <- decode.field("tier", decode.string)
    decode.success(AugmentOption(api_name:, name:, tier:))
  }
  let catalog_dec = {
    use units <- decode.field("units", decode.list(unit_dec))
    use traits <- decode.field("traits", decode.list(trait_dec))
    use items <- decode.field("items", decode.list(item_dec))
    use augments <- decode.field("augments", decode.list(aug_dec))
    decode.success(CatalogMetadata(units:, traits:, items:, augments:))
  }
  transport.get(
    api_base() <> "/api/metadata",
    transport.expect_json(catalog_dec, on_response),
  )
}

pub fn stage_augment_pick(
  pick: StagedAugmentPick,
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let session_dec = decode.at(["session_id"], decode.string)
  transport.post(
    api_base() <> "/api/augments/stage",
    codec.encode_staged_augment_pick(pick),
    transport.expect_json(session_dec, on_response),
  )
}

// ── T-131: identity ────────────────────────────────────────────────────────

pub fn fetch_identity(
  on_response: fn(Result(domain.LocalIdentity, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/identity",
    transport.expect_json(codec.local_identity_decoder(), on_response),
  )
}

/// `POST /api/identity/connect`.
pub fn connect_identity(
  riot_id: String,
  region: String,
  source: String,
  puuid: String,
  on_response: fn(Result(domain.LocalIdentity, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let body =
    json.object([
      #("riot_id", json.string(riot_id)),
      #("region", json.string(region)),
      #("source", json.string(source)),
      #("puuid", json.string(puuid)),
    ])
  transport.post(
    api_base() <> "/api/identity/connect",
    body,
    transport.expect_json(
      decode.at(["identity"], codec.local_identity_decoder()),
      on_response,
    ),
  )
}

// ── Community account ──────────────────────────────────────────────────────

fn account_post(
  path: String,
  body: json.Json,
  decoder: decode.Decoder(a),
  on_response: fn(Result(a, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.post(
    api_base() <> "/api/account" <> path,
    body,
    transport.expect_json(decoder, on_response),
  )
}

pub fn fetch_account(
  on_response: fn(Result(domain.AccountStatus, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/account",
    transport.expect_json(codec.account_status_decoder(), on_response),
  )
}

/// Emails a sign-in link and code; answers with the cleaned-up address.
pub fn account_email_start(
  email: String,
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  account_post(
    "/email/start",
    json.object([#("email", json.string(email))]),
    decode.at(["email"], decode.string),
    on_response,
  )
}

pub fn account_email_verify(
  email: String,
  code: String,
  on_response: fn(Result(domain.AccountStatus, rsvp.Error)) -> msg,
) -> Effect(msg) {
  account_post(
    "/email/verify",
    json.object([#("email", json.string(email)), #("code", json.string(code))]),
    codec.account_status_decoder(),
    on_response,
  )
}

/// Answers with the Discord sign-in page to open in the browser.
pub fn account_discord_start(
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  account_post(
    "/discord/start",
    json.object([]),
    decode.at(["url"], decode.string),
    on_response,
  )
}

pub fn account_update_profile(
  handle: String,
  display_name: String,
  on_response: fn(Result(domain.AccountStatus, rsvp.Error)) -> msg,
) -> Effect(msg) {
  account_post(
    "/profile",
    json.object([
      #("handle", json.string(handle)),
      #("display_name", json.string(display_name)),
    ]),
    codec.account_status_decoder(),
    on_response,
  )
}

pub fn account_sign_out(
  on_response: fn(Result(domain.AccountStatus, rsvp.Error)) -> msg,
) -> Effect(msg) {
  account_post(
    "/signout",
    json.object([]),
    codec.account_status_decoder(),
    on_response,
  )
}

pub fn fetch_my_comps(
  on_response: fn(Result(List(community.Comp), rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/community/comps/mine",
    transport.expect_json(
      decode.at(["comps"], decode.list(community.comp_decoder())),
      on_response,
    ),
  )
}

/// Creates the comp, or updates `comp_id`. The reply carries the saved comp
/// and a warning when its guide could not be written.
pub fn save_comp(
  draft: community.Draft,
  comp_id: Option(String),
  on_response: fn(Result(#(community.Comp, Option(String)), rsvp.Error)) -> msg,
) -> Effect(msg) {
  let path = case comp_id {
    Some(id) -> "/api/community/comps/" <> id
    None -> "/api/community/comps"
  }
  transport.post(
    api_base() <> path,
    community.encode_draft(draft),
    transport.expect_json(
      {
        use comp <- decode.field("comp", community.comp_decoder())
        use warning <- decode.optional_field(
          "warning",
          None,
          decode.optional(decode.string),
        )
        decode.success(#(comp, warning))
      },
      on_response,
    ),
  )
}

pub fn delete_comp(
  comp_id: String,
  on_response: fn(Result(Nil, rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.delete(
    api_base() <> "/api/community/comps/" <> comp_id,
    json.object([]),
    transport.expect_json(decode.success(Nil), on_response),
  )
}

/// A readable message for a failed identity call.
pub fn identity_error_message(err: rsvp.Error) -> String {
  case err {
    rsvp.HttpError(resp) ->
      identity_error_from_body(resp.body, friendly_error(GeneralRequest, err))
    _ -> friendly_error(GeneralRequest, err)
  }
}

/// The message for an identity error response body (`fallback` when the
/// body says nothing useful).
pub fn identity_error_from_body(body: String, fallback: String) -> String {
  case json.parse(body, decode.at(["error"], decode.string)) {
    Ok(message) -> message
    Error(_) -> fallback
  }
}

fn listings_decoder() -> decode.Decoder(List(community.Listing)) {
  decode.at(["comps"], decode.list(community.listing_decoder()))
}

/// Public community comps; `query` holds the sort and any filters.
pub fn fetch_browse(
  query: List(#(String, String)),
  on_response: fn(Result(List(community.Listing), rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/community/comps?" <> uri.query_to_string(query),
    transport.expect_json(listings_decoder(), on_response),
  )
}

/// The signed-in player's bookmarked comps.
pub fn fetch_comp_bookmarks(
  on_response: fn(Result(List(community.Listing), rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/community/bookmarks",
    transport.expect_json(listings_decoder(), on_response),
  )
}

/// Comps on the study group shelf.
pub fn fetch_group_comps(
  on_response: fn(Result(List(community.Listing), rsvp.Error)) -> msg,
) -> Effect(msg) {
  transport.get(
    api_base() <> "/api/community/group",
    transport.expect_json(listings_decoder(), on_response),
  )
}

/// Adds a comp to the study group shelf by share code, or removes it.
pub fn set_group_comp(
  comp_id: String,
  on: Bool,
  on_response: fn(Result(Nil, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = api_base() <> "/api/community/group/" <> comp_id
  let handler = transport.expect_json(decode.success(Nil), on_response)
  case on {
    True -> transport.post(url, json.object([]), handler)
    False -> transport.delete(url, json.object([]), handler)
  }
}

/// Adds or removes the player's like (`kind` "like") or bookmark
/// ("bookmark") on a comp.
pub fn set_comp_mark(
  kind: String,
  comp_id: String,
  on: Bool,
  on_response: fn(Result(Nil, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = api_base() <> "/api/community/comps/" <> comp_id <> "/" <> kind
  let handler = transport.expect_json(decode.success(Nil), on_response)
  case on {
    True -> transport.post(url, json.object([]), handler)
    False -> transport.delete(url, json.object([]), handler)
  }
}
