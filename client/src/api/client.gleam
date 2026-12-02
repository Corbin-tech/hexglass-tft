import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/codec
import hexglass/domain.{
  type CompGuide, type CompsResponse, type ConditionalCompsResponse,
  type DataScope, type ExplorerQuery, type ExplorerResponse,
  type LeaderboardResponse, type NewsResponse, type PlayerProfileResponse,
  type RankTier, type SavedBookmark, type StagedAugmentPick, AllRanks,
  Challenger, DiamondPlus, EmeraldPlus, GrandmasterPlus, MasterPlus,
}
import lustre/effect.{type Effect}
import rsvp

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
  )
}

pub fn fetch_status(
  on_response: fn(Result(StatusInfo, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let dec = {
    use active_patch <- decode.field("active_patch", decode.string)
    use riot_api_configured <- decode.field("riot_api_configured", decode.bool)
    use cdragon_cached <- decode.field("cdragon_cached", decode.bool)
    decode.success(StatusInfo(
      active_patch:,
      riot_api_configured:,
      cdragon_cached:,
    ))
  }
  rsvp.get("/api/status", rsvp.expect_json(dec, on_response))
}

pub fn fetch_comps(
  scope: DataScope,
  rank_floor: RankTier,
  patch: Option(String),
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
    Some(p) -> "&patch=" <> p
    None -> ""
  }
  let url =
    "/api/comps?scope=" <> scope_param <> "&rank=" <> rank_param <> patch_param
  rsvp.get(url, rsvp.expect_json(codec.comps_response_decoder(), on_response))
}

pub fn fetch_comp_guide(
  comp_id: String,
  on_response: fn(Result(CompGuide, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = "/api/comps/guide?comp_id=" <> comp_id
  rsvp.get(url, rsvp.expect_json(codec.comp_guide_decoder(), on_response))
}

pub fn fetch_conditional_comps(
  scope: DataScope,
  on_response: fn(Result(ConditionalCompsResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = "/api/comps/conditional?scope=" <> domain.scope_to_string(scope)
  rsvp.get(
    url,
    rsvp.expect_json(codec.conditional_comps_response_decoder(), on_response),
  )
}

pub fn fetch_leaderboard(
  region: String,
  on_response: fn(Result(LeaderboardResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let url = "/api/leaderboard?region=" <> region
  rsvp.get(
    url,
    rsvp.expect_json(codec.leaderboard_response_decoder(), on_response),
  )
}

pub fn fetch_news(
  on_response: fn(Result(NewsResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  rsvp.get(
    "/api/news",
    rsvp.expect_json(codec.news_response_decoder(), on_response),
  )
}

pub fn fetch_player_profile(
  riot_id: String,
  region: String,
  on_response: fn(Result(PlayerProfileResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let encoded_id = string.replace(riot_id, "#", "%23")
  let url = "/api/player?riot_id=" <> encoded_id <> "&region=" <> region
  rsvp.get(
    url,
    rsvp.expect_json(codec.player_profile_response_decoder(), on_response),
  )
}

pub fn fetch_explorer(
  query: ExplorerQuery,
  on_response: fn(Result(ExplorerResponse, rsvp.Error)) -> msg,
) -> Effect(msg) {
  rsvp.post(
    "/api/explorer",
    codec.encode_explorer_query(query),
    rsvp.expect_json(codec.explorer_response_decoder(), on_response),
  )
}

pub fn fetch_bookmarks(
  on_response: fn(Result(List(SavedBookmark), rsvp.Error)) -> msg,
) -> Effect(msg) {
  rsvp.get(
    "/api/bookmarks",
    rsvp.expect_json(decode.list(codec.bookmark_decoder()), on_response),
  )
}

pub fn save_bookmark(
  bookmark: SavedBookmark,
  on_response: fn(Result(SavedBookmark, rsvp.Error)) -> msg,
) -> Effect(msg) {
  rsvp.post(
    "/api/bookmarks",
    codec.encode_bookmark(bookmark),
    rsvp.expect_json(codec.bookmark_decoder(), on_response),
  )
}

pub fn delete_bookmark(
  id: String,
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let deleted_decoder = decode.at(["deleted"], decode.string)
  rsvp.delete(
    "/api/bookmarks/" <> id,
    json.object([]),
    rsvp.expect_json(deleted_decoder, on_response),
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
  rsvp.get("/api/metadata", rsvp.expect_json(catalog_dec, on_response))
}

pub fn stage_augment_pick(
  pick: StagedAugmentPick,
  on_response: fn(Result(String, rsvp.Error)) -> msg,
) -> Effect(msg) {
  let session_dec = decode.at(["session_id"], decode.string)
  rsvp.post(
    "/api/augments/stage",
    codec.encode_staged_augment_pick(pick),
    rsvp.expect_json(session_dec, on_response),
  )
}
