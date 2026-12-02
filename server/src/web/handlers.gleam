import db/augment_store
import db/bookmarks_store
import db/comp_guides
import db/comps_sql
import db/conditional_comps_sql
import db/explorer_sql
import db/leaderboard_sql
import db/player_profile_sql
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string_tree
import hexglass/codec
import hexglass/domain.{
  AllRanks, Challenger, DiamondPlus, EmeraldPlus, GrandmasterPlus, GroupSynced,
  LocalPersonal, MasterPlus, PublicRiotApi,
}
import ingest/cdragon
import ingest/cdragon_http
import ingest/news_feed
import ingest/riot_http
import ingest/riot_match
import sqlight.{type Connection}
import sync/signed_sync
import wisp.{type Request, type Response}

pub type Context {
  Context(conn: Connection, local_puuid: String)
}

pub fn health() -> Response {
  json.object([#("status", json.string("ok"))])
  |> json.to_string_tree
  |> wisp.json_response(200)
}

pub fn handle_status(ctx: Context) -> Response {
  let #(cdragon_cached, cdragon_etag) = case
    cdragon.load_cached_catalog(ctx.conn, "en_us")
  {
    Ok(Some(#(etag, _))) -> #(True, etag)
    _ -> #(False, None)
  }
  json.object([
    #("status", json.string("ok")),
    #("active_patch", json.string(domain.set19_active_patch)),
    #("riot_api_configured", json.bool(riot_http.is_api_key_configured())),
    #("cdragon_cached", json.bool(cdragon_cached)),
    #("cdragon_etag", json.nullable(cdragon_etag, json.string)),
  ])
  |> json.to_string_tree
  |> wisp.json_response(200)
}

pub fn handle_sync_cdragon(ctx: Context) -> Response {
  case cdragon_http.sync_live_catalog(ctx.conn, "en_us", 0) {
    cdragon_http.Synced(etag:, bytes:) ->
      json.object([
        #("status", json.string("synced")),
        #("etag", json.nullable(etag, json.string)),
        #("bytes", json.int(bytes)),
      ])
      |> json.to_string_tree
      |> wisp.json_response(200)
    cdragon_http.NotModified(etag:) ->
      json.object([
        #("status", json.string("not_modified")),
        #("etag", json.nullable(etag, json.string)),
      ])
      |> json.to_string_tree
      |> wisp.json_response(200)
    cdragon_http.SyncFailed(reason:) -> error_json(reason, 502)
  }
}

pub fn handle_comps(req: Request, ctx: Context) -> Response {
  let query_params = wisp.get_query(req)
  let scope = case list.key_find(query_params, "scope") {
    Ok("public_riot") -> PublicRiotApi
    Ok("group_synced") -> GroupSynced
    _ -> LocalPersonal
  }
  let rank_floor = case list.key_find(query_params, "rank") {
    Ok("emerald_plus") -> EmeraldPlus
    Ok("diamond_plus") -> DiamondPlus
    Ok("master_plus") -> MasterPlus
    Ok("grandmaster_plus") -> GrandmasterPlus
    Ok("challenger") -> Challenger
    _ -> AllRanks
  }
  let patch = case list.key_find(query_params, "patch") {
    Ok("") | Error(_) -> None
    Ok(p) -> Some(p)
  }

  case comps_sql.list_comps(ctx.conn, patch, rank_floor, scope) {
    Ok(resp) ->
      codec.encode_comps_response(resp)
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Comps aggregation failed", 500)
  }
}

pub fn handle_comp_guide(req: Request) -> Response {
  let query_params = wisp.get_query(req)
  let comp_id = case list.key_find(query_params, "comp_id") {
    Ok(id) -> id
    Error(_) -> "flex"
  }
  comp_guides.guide_for_comp(comp_id)
  |> codec.encode_comp_guide
  |> json.to_string_tree
  |> wisp.json_response(200)
}

pub fn handle_conditional_comps(req: Request, ctx: Context) -> Response {
  let query_params = wisp.get_query(req)
  let scope = case list.key_find(query_params, "scope") {
    Ok("public_riot") -> PublicRiotApi
    Ok("group_synced") -> GroupSynced
    _ -> LocalPersonal
  }
  let kind_filter = case list.key_find(query_params, "kind") {
    Ok("artifact") -> Some(domain.ArtifactDependent)
    Ok("spat") -> Some(domain.SpatDependent)
    Ok("hero_augment") -> Some(domain.HeroAugmentDependent)
    Ok("trait_augment") -> Some(domain.TraitAugmentDependent)
    _ -> None
  }
  case
    conditional_comps_sql.list_conditional_comps(ctx.conn, scope, kind_filter)
  {
    Ok(resp) ->
      codec.encode_conditional_comps_response(resp)
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Conditional comps query failed", 500)
  }
}

pub fn handle_leaderboard(req: Request) -> Response {
  let region = case list.key_find(wisp.get_query(req), "region") {
    Ok(r) -> r
    Error(_) -> "ALL"
  }
  leaderboard_sql.list_leaderboard(region)
  |> codec.encode_leaderboard_response
  |> json.to_string_tree
  |> wisp.json_response(200)
}

pub fn handle_news() -> Response {
  news_feed.latest_news()
  |> codec.encode_news_response
  |> json.to_string_tree
  |> wisp.json_response(200)
}

pub fn handle_player_profile(req: Request, ctx: Context) -> Response {
  let params = wisp.get_query(req)
  let riot_id = case list.key_find(params, "riot_id") {
    Ok(v) -> v
    Error(_) -> "HexPlayer#NA1"
  }
  let region = case list.key_find(params, "region") {
    Ok(r) -> r
    Error(_) -> "NA1"
  }
  case player_profile_sql.fetch_player_profile(ctx.conn, riot_id, region) {
    Ok(resp) ->
      codec.encode_player_profile_response(resp)
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Player profile query failed", 500)
  }
}

pub fn handle_explorer(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.explorer_query_decoder()) {
    Error(_) -> error_json("Invalid ExplorerQuery JSON", 400)
    Ok(query) ->
      case explorer_sql.execute(ctx.conn, query) {
        Ok(resp) ->
          codec.encode_explorer_response(resp)
          |> json.to_string_tree
          |> wisp.json_response(200)
        Error(_) -> error_json("Explorer SQL execution failed", 500)
      }
  }
}

pub fn handle_metadata(ctx: Context) -> Response {
  case cdragon.load_cached_catalog(ctx.conn, "en_us") {
    Ok(Some(#(_etag, payload))) ->
      case cdragon.parse_catalog_json(payload) {
        Ok(catalog) ->
          cdragon.encode_catalog(catalog)
          |> json.to_string_tree
          |> wisp.json_response(200)
        Error(_) ->
          payload
          |> string_tree.from_string
          |> wisp.json_response(200)
      }
    Ok(None) ->
      cdragon.encode_catalog(cdragon.Catalog([], [], [], []))
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to load metadata cache", 500)
  }
}

pub fn handle_list_bookmarks(ctx: Context) -> Response {
  case bookmarks_store.list_bookmarks(ctx.conn) {
    Ok(items) ->
      json.array(items, codec.encode_bookmark)
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to list bookmarks", 500)
  }
}

pub fn handle_upsert_bookmark(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.bookmark_decoder()) {
    Error(_) -> error_json("Invalid SavedBookmark JSON", 400)
    Ok(bookmark) ->
      case bookmarks_store.upsert_bookmark(ctx.conn, bookmark, 0) {
        Ok(Nil) ->
          codec.encode_bookmark(bookmark)
          |> json.to_string_tree
          |> wisp.json_response(200)
        Error(_) -> error_json("Failed to save bookmark", 500)
      }
  }
}

pub fn handle_delete_bookmark(ctx: Context, id: String) -> Response {
  case bookmarks_store.delete_bookmark(ctx.conn, id) {
    Ok(Nil) ->
      json.object([#("deleted", json.string(id))])
      |> json.to_string_tree
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to delete bookmark", 500)
  }
}

pub fn handle_stage_augment(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.staged_augment_pick_decoder()) {
    Error(_) -> error_json("Invalid StagedAugmentPick JSON", 400)
    Ok(pick) ->
      case augment_store.stage_pick(ctx.conn, ctx.local_puuid, pick) {
        Ok(session_id) ->
          json.object([#("session_id", json.string(session_id))])
          |> json.to_string_tree
          |> wisp.json_response(200)
        Error(_) -> error_json("Failed to stage augment pick", 500)
      }
  }
}

pub fn handle_reconcile(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case body {
    "" ->
      json.object([#("reconciled", json.int(0))])
      |> json.to_string_tree
      |> wisp.json_response(200)
    raw ->
      case riot_match.decode_match_json(raw) {
        Error(_) -> error_json("Invalid Riot Match-v1 payload", 400)
        Ok(payload) ->
          case
            riot_match.ingest_and_reconcile(
              ctx.conn,
              payload,
              ctx.local_puuid,
              AllRanks,
              LocalPersonal,
            )
          {
            Ok(count) ->
              json.object([#("reconciled", json.int(count))])
              |> json.to_string_tree
              |> wisp.json_response(200)
            Error(_) -> error_json("Reconciliation failed", 500)
          }
      }
  }
}

pub fn handle_verify_group_sync(req: Request) -> Response {
  use body <- wisp.require_string_body(req)
  let dec = {
    use group_id <- decode.field("group_id", decode.string)
    use secret <- decode.field("secret", decode.string)
    use algorithm <- decode.field("algorithm", decode.string)
    use signature_hex <- decode.field("signature_hex", decode.string)
    use ndjson_payload <- decode.field("ndjson_payload", decode.string)
    decode.success(#(
      secret,
      signed_sync.SignedEnvelope(
        group_id:,
        algorithm:,
        signature_hex:,
        ndjson_payload:,
      ),
    ))
  }
  case json.parse(body, dec) {
    Error(_) -> error_json("Invalid signed sync envelope JSON", 400)
    Ok(#(secret, env)) -> {
      let verified = signed_sync.verify_envelope(secret, env)
      let status = case verified {
        True -> 200
        False -> 403
      }
      json.object([
        #("verified", json.bool(verified)),
        #("group_id", json.string(env.group_id)),
        #("algorithm", json.string(env.algorithm)),
      ])
      |> json.to_string_tree
      |> wisp.json_response(status)
    }
  }
}

fn error_json(message: String, status: Int) -> Response {
  json.object([#("error", json.string(message))])
  |> json.to_string_tree
  |> wisp.json_response(status)
}
