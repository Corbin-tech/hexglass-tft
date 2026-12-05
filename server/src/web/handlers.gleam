import config
import db/augment_store
import db/augment_tiers_sql
import db/bookmarks_store
import db/comp_guides
import db/comp_positioning_sql
import db/comps_cache
import db/comps_sql
import db/conditional_comps_sql
import db/demo
import db/explorer_sql
import db/group_store
import db/identity_store
import db/leaderboard_sql
import db/local_profile
import db/player_profile_sql
import db/scoped_queries
import gleam/dynamic/decode
import gleam/http/request
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/codec
import hexglass/domain.{
  AllRanks, Challenger, DiamondPlus, EmeraldPlus, GrandmasterPlus, GroupSynced,
  LocalPersonal, MasterPlus, PublicRiotApi,
}
import ingest/cdragon
import ingest/cdragon_http
import ingest/news_feed
import ingest/oce_crawler
import ingest/riot_account
import ingest/riot_http
import ingest/riot_match
import sqlight.{type Connection}
import sync/live_sync_job
import sync/signed_sync
import web/rss
import wisp.{type Request, type Response}

pub type Context {
  Context(conn: Connection, local_puuid: String, config: config.Config)
}

@external(erlang, "hexglass_http_ffi", "now_unix")
fn now_unix() -> Int

/// T-100: the stored local player's PUUID, or the context default.
fn local_puuid(ctx: Context) -> String {
  local_profile.puuid_or(ctx.conn, ctx.local_puuid)
}

pub fn health() -> Response {
  json.object([#("status", json.string("ok"))])
  |> json.to_string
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
    #("demo_data", json.bool(demo.demo_data_visible(ctx.conn) == Ok(True))),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

pub fn handle_sync_cdragon(ctx: Context) -> Response {
  case cdragon_http.sync_live_catalog(ctx.conn, "en_us", now_unix()) {
    cdragon_http.Synced(etag:, bytes:) ->
      json.object([
        #("status", json.string("synced")),
        #("etag", json.nullable(etag, json.string)),
        #("bytes", json.int(bytes)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
    cdragon_http.NotModified(etag:) ->
      json.object([
        #("status", json.string("not_modified")),
        #("etag", json.nullable(etag, json.string)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
    cdragon_http.SyncFailed(reason:) -> error_json(reason, 502)
  }
}

pub fn handle_sync_live(req: Request, ctx: Context) -> Response {
  let params = wisp.get_query(req)
  use <- reject_unknown_region(params)
  let region = case list.key_find(params, "region") {
    Ok(r) if r != "" -> r
    _ -> "oc1"
  }
  let max_players = case list.key_find(params, "players") {
    Ok(raw) ->
      case int.parse(raw) {
        Ok(n) -> n
        Error(_) -> 5
      }
    Error(_) -> 5
  }
  let matches_per_player = case list.key_find(params, "matches") {
    Ok(raw) ->
      case int.parse(raw) {
        Ok(n) -> n
        Error(_) -> 5
      }
    Error(_) -> 5
  }
  let tier_override = case list.key_find(params, "tier") {
    Ok(t) if t != "" -> Some(t)
    _ -> None
  }
  let riot_id_override = case list.key_find(params, "riot_id") {
    Ok(id) if id != "" -> Some(id)
    _ -> None
  }

  // T-099: the crawl runs as a background job; this request only starts it.
  case riot_http.is_api_key_configured() {
    False -> error_json("HEXGLASS_RIOT_KEY not configured", 503)
    True ->
      case
        live_sync_job.start(live_sync_run(
          ctx.conn,
          region,
          max_players,
          matches_per_player,
          tier_override,
          riot_id_override,
        ))
      {
        Ok(job_id) ->
          json.object([
            #("status", json.string("started")),
            #("job_id", json.int(job_id)),
          ])
          |> json.to_string
          |> wisp.json_response(202)
        Error(Nil) -> error_json("a live sync is already running", 409)
      }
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
  let mode = case list.key_find(query_params, "mode") {
    Ok(m) -> domain.game_mode_from_string(m)
    Error(_) -> domain.AllModes
  }

  // The aggregation scans the full ledger per request; memoize the encoded
  // payload per parameter shape and invalidate it on every write.
  let raw = fn(name) {
    case list.key_find(query_params, name) {
      Ok(value) -> string.lowercase(string.trim(value))
      Error(_) -> ""
    }
  }
  let cache_key = comps_cache.key(patch, raw("rank"), raw("scope"), raw("mode"))
  case
    comps_cache.memoize_ok(cache_key, fn() {
      comps_sql.list_comps_for_mode(ctx.conn, patch, rank_floor, scope, mode)
      |> result.map(fn(resp) {
        codec.encode_comps_response(resp) |> json.to_string
      })
    })
  {
    Ok(payload) -> payload |> wisp.json_response(200)
    Error(_) -> error_json("Comps aggregation failed", 500)
  }
}

/// T-083: recommended comp positioning — consensus top-4 boards refined by
/// the authored archetype template below the n >= 20 data floor. Both
/// STANDARD | CORNER variants always ship (decision diversity).
pub fn handle_comp_positioning(req: Request, ctx: Context) -> Response {
  let query_params = wisp.get_query(req)
  let comp_id = case list.key_find(query_params, "comp_id") {
    Ok(id) -> id
    Error(_) -> "flex"
  }
  let patch = case list.key_find(query_params, "patch") {
    Ok("") | Error(_) -> None
    Ok(p) -> Some(p)
  }
  case comp_positioning_sql.positioning_for_comp(ctx.conn, comp_id, patch) {
    Ok(positioning) ->
      codec.encode_comp_positioning(positioning)
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Comp positioning query failed", 500)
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
  |> json.to_string
  |> wisp.json_response(200)
}

/// T-081: ledger-driven augment tier list. Curated editorial catalog merged
/// with offer-conditional personal/group ledger stats; the personal scope is
/// keyed to the locally verified player (ctx.local_puuid).
pub fn handle_augment_tiers(req: Request, ctx: Context) -> Response {
  let query_params = wisp.get_query(req)
  let scope = case list.key_find(query_params, "scope") {
    Ok("group") -> GroupSynced
    _ -> LocalPersonal
  }
  let patch = case list.key_find(query_params, "patch") {
    Ok("") | Error(_) -> None
    Ok(p) -> Some(p)
  }
  // Stage must be one of the three augment rounds (or all stages pooled).
  let stage = case list.key_find(query_params, "stage") {
    Ok("2-1") -> "2-1"
    Ok("3-2") -> "3-2"
    Ok("4-2") -> "4-2"
    _ -> "all"
  }
  case
    augment_tiers_sql.list_augment_tiers(
      ctx.conn,
      scope,
      local_puuid(ctx),
      patch,
      stage,
    )
  {
    Ok(resp) ->
      codec.encode_augment_tiers_response(resp)
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Augment tier aggregation failed", 500)
  }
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
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Conditional comps query failed", 500)
  }
}

pub fn handle_leaderboard(req: Request, ctx: Context) -> Response {
  let region = case list.key_find(wisp.get_query(req), "region") {
    Ok(r) -> r
    Error(_) -> "ALL"
  }
  // T-098 / T-091: ALL or a real platform; anything else is a 400.
  let known = case string.uppercase(string.trim(region)) {
    "" | "ALL" -> True
    r -> riot_http.parse_platform(r) |> result.is_ok
  }
  case known {
    False -> error_json("unknown region", 400)
    True ->
      case
        leaderboard_sql.list_leaderboard(
          ctx.conn,
          normalize_platform(region),
          now_unix(),
          leaderboard_sql.live_apex_fetch,
          leaderboard_sql.live_name_lookup,
        )
      {
        Ok(resp) ->
          codec.encode_leaderboard_response(resp)
          |> json.to_string
          |> wisp.json_response(200)
        Error(_) -> error_json("Leaderboard query failed", 500)
      }
  }
}

/// `na` / `euw` / `oce` aliases -> canonical platform IDs (`NA1`, `EUW1`, `OC1`).
fn normalize_platform(region: String) -> String {
  case string.uppercase(string.trim(region)) {
    "" | "ALL" -> "ALL"
    r ->
      case riot_http.parse_platform(r) {
        Ok(riot_http.Na1) -> "NA1"
        Ok(riot_http.Euw1) -> "EUW1"
        Ok(riot_http.Eun1) -> "EUN1"
        Ok(riot_http.Kr) -> "KR"
        Ok(riot_http.Jp1) -> "JP1"
        Ok(riot_http.Br1) -> "BR1"
        Ok(riot_http.La1) -> "LA1"
        Ok(riot_http.La2) -> "LA2"
        Ok(riot_http.Oc1) -> "OC1"
        Ok(riot_http.Tr1) -> "TR1"
        Ok(riot_http.Ru) -> "RU"
        Ok(riot_http.Sg2) -> "SG2"
        Ok(riot_http.Tw2) -> "TW2"
        Ok(riot_http.Vn2) -> "VN2"
        Error(Nil) -> r
      }
  }
}

pub fn handle_news() -> Response {
  news_feed.latest_news()
  |> codec.encode_news_response
  |> json.to_string
  |> wisp.json_response(200)
}

/// RSS 2.0 feed for the curated news list. The channel link is derived from
/// the request Host so a deployed instance advertises its own origin.
pub fn handle_rss(req: Request) -> Response {
  let base_url = case request.get_header(req, "host") {
    Ok(host) -> "http://" <> host
    Error(_) -> "http://127.0.0.1:4180"
  }
  wisp.response(200)
  |> wisp.set_header("content-type", "application/rss+xml; charset=utf-8")
  |> wisp.string_tree_body(rss.build(base_url))
}

pub fn handle_player_profile(req: Request, ctx: Context) -> Response {
  player_profile_with(req, ctx, resolve_player_puuid, ranked_standing)
}

pub fn player_profile_with(
  req: Request,
  ctx: Context,
  resolve: fn(String, String, String) -> Result(String, riot_http.RiotHttpError),
  rank: player_profile_sql.RankLookup,
) -> Response {
  let params = wisp.get_query(req)
  let riot_id = case list.key_find(params, "riot_id") {
    Ok(v) -> v
    Error(_) -> "HexPlayer#NA1"
  }
  let region = case list.key_find(params, "region") {
    Ok(r) -> r
    Error(_) -> "NA1"
  }
  let #(name, tag, platform) = player_profile_sql.lookup_key(riot_id, region)
  case resolve(name, tag, platform) {
    Error(riot_http.NotFound) -> error_json("Riot ID not found", 404)
    resolved ->
      case
        player_profile_sql.fetch_player_profile(
          ctx.conn,
          riot_id,
          region,
          fn(_, _, _) { result.replace_error(resolved, Nil) },
          rank,
        )
      {
        Ok(resp) ->
          codec.encode_player_profile_response(resp)
          |> json.to_string
          |> wisp.json_response(200)
        Error(_) -> error_json("Player profile query failed", 500)
      }
  }
}

pub fn handle_explorer(req: Request, ctx: Context) -> Response {
  let mode = case list.key_find(wisp.get_query(req), "mode") {
    Ok(m) -> domain.game_mode_from_string(m)
    Error(_) -> domain.AllModes
  }
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.explorer_query_decoder()) {
    Error(_) -> error_json("Invalid ExplorerQuery JSON", 400)
    Ok(query) ->
      case explorer_sql.execute_for_mode(ctx.conn, query, mode) {
        Ok(resp) ->
          codec.encode_explorer_response(resp)
          |> json.to_string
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
          |> json.to_string
          |> wisp.json_response(200)
        Error(_) ->
          payload
          |> wisp.json_response(200)
      }
    Ok(None) ->
      cdragon.encode_catalog(cdragon.Catalog([], [], [], []))
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to load metadata cache", 500)
  }
}

pub fn handle_list_bookmarks(ctx: Context) -> Response {
  case
    scoped_queries.active(ctx.conn)
    |> result.try(bookmarks_store.list_bookmarks(ctx.conn, _))
  {
    Ok(items) ->
      json.array(items, codec.encode_bookmark)
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to list bookmarks", 500)
  }
}

pub fn handle_upsert_bookmark(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.bookmark_decoder()) {
    Error(_) -> error_json("Invalid SavedBookmark JSON", 400)
    Ok(bookmark) ->
      case
        scoped_queries.active(ctx.conn)
        |> result.try(bookmarks_store.upsert_bookmark(ctx.conn, _, bookmark, 0))
      {
        Ok(Nil) ->
          codec.encode_bookmark(bookmark)
          |> json.to_string
          |> wisp.json_response(200)
        Error(_) -> error_json("Failed to save bookmark", 500)
      }
  }
}

pub fn handle_delete_bookmark(ctx: Context, id: String) -> Response {
  case
    scoped_queries.active(ctx.conn)
    |> result.try(bookmarks_store.delete_bookmark(ctx.conn, _, id))
  {
    Ok(Nil) ->
      json.object([#("deleted", json.string(id))])
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to delete bookmark", 500)
  }
}

pub fn handle_stage_augment(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  case json.parse(body, codec.staged_augment_pick_decoder()) {
    Error(_) -> error_json("Invalid StagedAugmentPick JSON", 400)
    Ok(pick) ->
      case augment_store.stage_pick(ctx.conn, local_puuid(ctx), pick) {
        Ok(session_id) ->
          json.object([#("session_id", json.string(session_id))])
          |> json.to_string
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
      |> json.to_string
      |> wisp.json_response(200)
    raw ->
      case riot_match.decode_match_json(raw) {
        Error(_) -> error_json("Invalid Riot Match-v1 payload", 400)
        Ok(payload) ->
          case
            riot_match.ingest_and_reconcile(
              ctx.conn,
              payload,
              local_puuid(ctx),
              AllRanks,
              LocalPersonal,
            )
          {
            Ok(count) ->
              json.object([#("reconciled", json.int(count))])
              |> json.to_string
              |> wisp.json_response(200)
            Error(_) -> error_json("Reconciliation failed", 500)
          }
      }
  }
}

/// T-101: `POST /api/reconcile/latest`: fetch the local player's newest
/// match from Riot and reconcile staged augment picks against it.
pub fn handle_reconcile_latest(ctx: Context) -> Response {
  case riot_http.is_api_key_configured(), local_profile.get(ctx.conn) {
    False, _ -> error_json("HEXGLASS_RIOT_KEY not configured", 503)
    True, Ok(Some(profile)) ->
      case
        riot_match.reconcile_latest(ctx.conn, profile.puuid, fn(puuid) {
          let platform = riot_http.platform_from_string(profile.region)
          case riot_http.fetch_match_ids(platform, puuid, 1) {
            Error(_) -> Error("could not list recent matches")
            Ok(body) ->
              case json.parse(body, decode.list(decode.string)) {
                Ok([newest, ..]) ->
                  riot_http.fetch_match_by_id(platform, newest)
                  |> result.replace_error("could not fetch the newest match")
                _ -> Error("no recent matches")
              }
          }
        })
      {
        Ok(count) ->
          json.object([#("reconciled", json.int(count))])
          |> json.to_string
          |> wisp.json_response(200)
        Error(reason) -> error_json(reason, 502)
      }
    True, Ok(None) ->
      error_json("Set your profile first (POST /api/profile/local)", 409)
    True, Error(_) -> error_json("Failed to load local profile", 500)
  }
}

pub fn handle_verify_group_sync(req: Request, ctx: Context) -> Response {
  case ctx.config.group_sync_secret {
    None -> error_json("HEXGLASS_GROUP_SYNC_SECRET not configured", 503)
    Some(secret) -> {
      use body <- wisp.require_string_body(req)
      let dec = {
        use group_id <- decode.field("group_id", decode.string)
        use algorithm <- decode.field("algorithm", decode.string)
        use signature_hex <- decode.field("signature_hex", decode.string)
        use ndjson_payload <- decode.field("ndjson_payload", decode.string)
        decode.success(signed_sync.SignedEnvelope(
          group_id:,
          algorithm:,
          signature_hex:,
          ndjson_payload:,
        ))
      }
      case json.parse(body, dec) {
        Error(_) -> error_json("Invalid signed sync envelope JSON", 400)
        Ok(env) -> {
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
          |> json.to_string
          |> wisp.json_response(status)
        }
      }
    }
  }
}

/// T-133: `POST /api/group/import` with a signed bundle envelope. The group
/// secret and its version come from local config, never from the request
/// body (security candidate C-1).
pub fn handle_import_group_bundle(req: Request, ctx: Context) -> Response {
  case ctx.config.group_sync_secret {
    None -> error_json("HEXGLASS_GROUP_SYNC_SECRET not configured", 503)
    Some(secret) -> {
      use body <- wisp.require_string_body(req)
      let dec = {
        use group_id <- decode.field("group_id", decode.string)
        use algorithm <- decode.field("algorithm", decode.string)
        use signature_hex <- decode.field("signature_hex", decode.string)
        use ndjson_payload <- decode.field("ndjson_payload", decode.string)
        decode.success(signed_sync.SignedEnvelope(
          group_id:,
          algorithm:,
          signature_hex:,
          ndjson_payload:,
        ))
      }
      case json.parse(body, dec) {
        Error(_) -> error_json("Invalid signed bundle envelope JSON", 400)
        Ok(env) -> {
          let version = ctx.config.group_secret_version
          let secret_of = fn(v) {
            case v == version {
              True -> Ok(secret)
              False -> Error(Nil)
            }
          }
          case
            group_store.import_bundle(
              ctx.conn,
              env,
              secret_of,
              version,
              now_unix(),
            )
          {
            Ok(report) ->
              json.object([
                #("group_id", json.string(report.group_id)),
                #("inserted", json.int(report.inserted)),
                #("duplicate", json.bool(report.duplicate)),
                #("retired", json.bool(report.retired)),
              ])
              |> json.to_string
              |> wisp.json_response(200)
            Error(e) ->
              error_json(group_store.bundle_error_message(e), case e {
                group_store.StoreFailed -> 500
                group_store.InvalidBundle(_) -> 400
                _ -> 403
              })
          }
        }
      }
    }
  }
}

/// T-099: the crawl as a job body. Returns the report (or error) as JSON.
pub fn live_sync_run(
  conn: Connection,
  region: String,
  max_players: Int,
  matches_per_player: Int,
  tier_override: option.Option(String),
  riot_id_override: option.Option(String),
) -> fn() -> String {
  fn() {
    case
      oce_crawler.sync_live_region_with_options(
        conn,
        region,
        max_players,
        matches_per_player,
        tier_override,
        riot_id_override,
      )
    {
      Ok(report) ->
        json.object([
          #("status", json.string("synced")),
          #("region", json.string(report.region)),
          #("tier_used", json.string(report.tier_used)),
          #("players_scanned", json.int(report.players_scanned)),
          #("matches_fetched", json.int(report.matches_fetched)),
          #("participants_ingested", json.int(report.participants_ingested)),
          #("skipped_non_set19", json.int(report.skipped_non_set19)),
          #("rate_limited", json.bool(report.rate_limited)),
        ])
      Error(oce_crawler.MissingKey) ->
        sync_error("HEXGLASS_RIOT_KEY not configured")
      Error(oce_crawler.AuthError) ->
        sync_error("Riot API key rejected (401/403)")
      Error(oce_crawler.RateLimitError(secs)) ->
        json.object([
          #("status", json.string("failed")),
          #("error", json.string("Riot API rate limit hit")),
          #("retry_after_secs", json.int(secs)),
        ])
      Error(oce_crawler.FetchFailed(reason)) -> sync_error(reason)
    }
    |> json.to_string
  }
}

fn sync_error(message: String) -> json.Json {
  json.object([
    #("status", json.string("failed")),
    #("error", json.string(message)),
  ])
}

/// T-099: `GET /api/sync/status`: whether a job runs, plus the last result.
pub fn handle_sync_status() -> Response {
  let last = case live_sync_job.last_result() {
    Some(raw) -> raw
    None -> "null"
  }
  let running = case live_sync_job.is_running() {
    True -> "true"
    False -> "false"
  }
  { "{\"running\":" <> running <> ",\"last\":" <> last <> "}" }
  |> wisp.json_response(200)
}

/// T-098: a `region` that names no Riot platform is a 400, not a silent NA1
/// crawl. An absent or empty region keeps the crawler default.
fn reject_unknown_region(
  params: List(#(String, String)),
  next: fn() -> Response,
) -> Response {
  case list.key_find(params, "region") {
    Ok(raw) ->
      case string.trim(raw), riot_http.parse_platform(raw) {
        "", _ -> next()
        _, Ok(_) -> next()
        _, Error(Nil) -> error_json("unknown region", 400)
      }
    Error(_) -> next()
  }
}

/// T-130: `GET /api/identity`: the active local profile and its connected
/// accounts (no PUUIDs).
pub fn handle_identity(ctx: Context) -> Response {
  case identity_store.local_identity(ctx.conn) {
    Ok(identity) ->
      codec.encode_local_identity(identity)
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to load identity", 500)
  }
}

/// T-100: `GET /api/profile/local`.
pub fn handle_get_local_profile(ctx: Context) -> Response {
  case local_profile.get(ctx.conn) {
    Ok(Some(p)) ->
      json.object([
        #("configured", json.bool(True)),
        #("game_name", json.string(p.game_name)),
        #("tag_line", json.string(p.tag_line)),
        #("region", json.string(p.region)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
    Ok(None) ->
      json.object([#("configured", json.bool(False))])
      |> json.to_string
      |> wisp.json_response(200)
    Error(_) -> error_json("Failed to load local profile", 500)
  }
}

/// T-100: `POST /api/profile/local {riot_id, region}` resolves the Riot ID
/// through account-v1 and stores it as the local player.
pub fn handle_set_local_profile(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let dec = {
    use riot_id <- decode.field("riot_id", decode.string)
    use region <- decode.optional_field("region", "NA1", decode.string)
    decode.success(#(riot_id, region))
  }
  case json.parse(body, dec) {
    Error(_) -> error_json("Invalid body: {riot_id, region}", 400)
    Ok(#(riot_id, region)) ->
      case string.split_once(string.trim(riot_id), "#") {
        Ok(#(name, tag)) if name != "" && tag != "" ->
          case resolve_puuid(name, tag, region) {
            Error(Nil) ->
              error_json("Riot ID not found, or HEXGLASS_RIOT_KEY not set", 404)
            Ok(puuid) ->
              case
                local_profile.set(
                  ctx.conn,
                  local_profile.LocalProfile(
                    puuid:,
                    game_name: name,
                    tag_line: tag,
                    region: string.uppercase(region),
                  ),
                  now_unix(),
                )
              {
                Ok(Nil) -> handle_get_local_profile(ctx)
                Error(_) -> error_json("Failed to save local profile", 500)
              }
          }
        _ -> error_json("riot_id must look like Name#TAG", 400)
      }
  }
}

/// T-090: Riot ID -> PUUID through account-v1 (needs HEXGLASS_RIOT_KEY).
fn resolve_puuid(
  game_name: String,
  tag_line: String,
  region: String,
) -> Result(String, Nil) {
  resolve_player_puuid(game_name, tag_line, region)
  |> result.replace_error(Nil)
}

fn resolve_player_puuid(
  game_name: String,
  tag_line: String,
  region: String,
) -> Result(String, riot_http.RiotHttpError) {
  let platform = riot_http.platform_from_string(region)
  case riot_http.fetch_account_by_riot_id(platform, game_name, tag_line) {
    Ok(body) ->
      json.parse(body, decode.at(["puuid"], decode.string))
      |> result.replace_error(riot_http.HttpError(
        200,
        "Invalid account response",
      ))
    Error(error) -> Error(error)
  }
}

/// T-090: ranked TFT tier and LP from league-v1, never estimated.
fn ranked_standing(
  puuid: String,
  region: String,
) -> Result(#(String, Int), Nil) {
  let platform = riot_http.platform_from_string(region)
  let entry = {
    use queue <- decode.field("queueType", decode.string)
    use tier <- decode.field("tier", decode.string)
    use rank <- decode.optional_field("rank", "", decode.string)
    use lp <- decode.field("leaguePoints", decode.int)
    decode.success(#(queue, tier, rank, lp))
  }
  case riot_http.fetch_league_entries_by_puuid(platform, puuid) {
    Error(_) -> Error(Nil)
    Ok(body) ->
      case json.parse(body, decode.list(entry)) {
        Error(_) -> Error(Nil)
        Ok(entries) ->
          case list.find(entries, fn(e) { e.0 == "RANKED_TFT" }) {
            Error(_) -> Error(Nil)
            Ok(#(_, tier, rank, lp)) ->
              case tier {
                "MASTER" | "GRANDMASTER" | "CHALLENGER" -> Ok(#(tier, lp))
                _ -> Ok(#(tier <> " " <> rank, lp))
              }
          }
      }
  }
}

fn error_json(message: String, status: Int) -> Response {
  json.object([#("error", json.string(message))])
  |> json.to_string
  |> wisp.json_response(status)
}

// ── T-131: identity connect flows ─────────────────────────────────────────

/// Riot ID → account (account-v1) with an optional one-time dev key.
pub type AccountResolver =
  fn(String, String, String, Option(String)) ->
    Result(riot_account.ResolvedAccount, riot_http.RiotHttpError)

/// PUUID → current profile icon (tft-summoner-v1) with an optional dev key.
pub type IconLookup =
  fn(String, String, Option(String)) -> Result(Int, riot_http.RiotHttpError)

fn riot_error_reply(err: riot_http.RiotHttpError) -> #(Int, json.Json) {
  let state =
    riot_account.key_state_to_string(riot_account.key_state_of(Error(err)))
  let #(status, message) = case err {
    riot_http.Unauthorized -> #(
      401,
      "Riot key rejected: dev keys expire every 24 hours",
    )
    riot_http.MissingApiKey -> #(503, "No Riot key: paste a dev key")
    riot_http.NotFound -> #(404, "Riot ID not found")
    riot_http.RateLimited(_) -> #(429, "Riot rate limit, try again shortly")
    _ -> #(502, "Riot lookup failed")
  }
  #(
    status,
    json.object([
      #("error", json.string(message)),
      #("key_state", json.string(state)),
    ]),
  )
}

fn identity_reply(conn: Connection, key_state: String) -> #(Int, json.Json) {
  case identity_store.local_identity(conn) {
    Ok(identity) -> #(
      200,
      json.object([
        #("identity", codec.encode_local_identity(identity)),
        #("key_state", json.string(key_state)),
      ]),
    )
    Error(_) -> #(
      500,
      json.object([#("error", json.string("identity read failed"))]),
    )
  }
}

fn bad_request(message: String) -> #(Int, json.Json) {
  #(400, json.object([#("error", json.string(message))]))
}

/// `POST /api/identity/connect {riot_id, region, dev_key?, source?, puuid?}`.
/// An explicit connect gesture (never triggered by viewing a profile):
/// - `source: "lcu"` (desktop found the logged-in client): uses the PUUID
///   the League client reported; no Riot call. Stored as `lcu`, verified.
/// - `source: "manual"`: resolved, stored unverified (never unlocks private
///   data).
/// - otherwise: resolved with the pasted dev key (or the configured key) and
///   stored as `dev_key`, verified. The dev key is used once, never stored.
pub fn identity_connect(
  conn: Connection,
  body: String,
  resolve: AccountResolver,
  now: Int,
) -> #(Int, json.Json) {
  let dec = {
    use riot_id <- decode.field("riot_id", decode.string)
    use region <- decode.optional_field("region", "NA1", decode.string)
    use dev_key <- decode.optional_field(
      "dev_key",
      None,
      decode.optional(decode.string),
    )
    use source <- decode.optional_field("source", "riot", decode.string)
    use puuid <- decode.optional_field("puuid", "", decode.string)
    decode.success(#(riot_id, region, dev_key, source, puuid))
  }
  case json.parse(body, dec) {
    Error(_) ->
      bad_request("Invalid body: {riot_id, region, dev_key?, source?}")
    Ok(#(riot_id, region, dev_key, source, lcu_puuid)) ->
      case
        string.split_once(string.trim(riot_id), "#"),
        scoped_queries.active(conn)
      {
        Ok(#(name, tag)), Ok(scope) if name != "" && tag != "" -> {
          let platform = string.uppercase(string.trim(region))
          let dev_key = case dev_key {
            Some(k) ->
              case string.trim(k) {
                "" -> None
                key -> Some(key)
              }
            None -> None
          }
          let store = fn(puuid, game_name, tag_line, method, verified_at) {
            identity_store.connect_account(
              conn,
              identity_store.ConnectedAccount(
                profile_id: scoped_queries.profile_id(scope),
                puuid:,
                route: identity_store.route_for_platform(platform),
                platform:,
                game_name:,
                tag_line:,
                last_resolved_at: Some(now),
                verification_method: method,
                verified_at:,
              ),
            )
          }
          case source {
            "lcu" ->
              case string.trim(lcu_puuid) {
                "" -> bad_request("source lcu needs the client's puuid")
                puuid ->
                  case
                    store(puuid, name, tag, domain.VerifiedByLcu, Some(now))
                  {
                    Ok(Nil) -> identity_reply(conn, "ok")
                    Error(_) -> #(
                      500,
                      json.object([#("error", json.string("save failed"))]),
                    )
                  }
              }
            _ ->
              case resolve(platform, name, tag, dev_key) {
                Error(err) -> riot_error_reply(err)
                Ok(acct) -> {
                  let #(method, verified_at) = case source {
                    "manual" -> #(domain.ManualClaim, None)
                    _ -> #(domain.VerifiedByDevKey, Some(now))
                  }
                  let game_name = case acct.game_name {
                    "" -> name
                    g -> g
                  }
                  let tag_line = case acct.tag_line {
                    "" -> tag
                    t -> t
                  }
                  case
                    store(acct.puuid, game_name, tag_line, method, verified_at)
                  {
                    Ok(Nil) -> identity_reply(conn, "ok")
                    Error(_) -> #(
                      500,
                      json.object([#("error", json.string("save failed"))]),
                    )
                  }
                }
              }
          }
        }
        _, Error(_) -> #(
          500,
          json.object([#("error", json.string("no active profile"))]),
        )
        _, _ -> bad_request("riot_id must look like Name#TAG")
      }
  }
}

/// `POST /api/identity/verify-icon {riot_id, step: "start" | "check",
/// dev_key?}`: the one-time profile-icon challenge for a connected account.
pub fn identity_verify_icon(
  conn: Connection,
  body: String,
  icon_of: IconLookup,
  now: Int,
) -> #(Int, json.Json) {
  let dec = {
    use riot_id <- decode.field("riot_id", decode.string)
    use step <- decode.optional_field("step", "start", decode.string)
    use dev_key <- decode.optional_field(
      "dev_key",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(riot_id, step, dev_key))
  }
  case json.parse(body, dec) {
    Error(_) -> bad_request("Invalid body: {riot_id, step, dev_key?}")
    Ok(#(riot_id, step, dev_key)) ->
      case
        string.split_once(string.trim(riot_id), "#"),
        scoped_queries.active(conn)
      {
        Ok(#(name, tag)), Ok(scope) -> {
          let profile_id = scoped_queries.profile_id(scope)
          case
            identity_store.find_account_by_riot_id(conn, profile_id, name, tag)
          {
            Ok(Error(Nil)) -> #(
              404,
              json.object([
                #("error", json.string("Connect this account first")),
              ]),
            )
            Error(_) -> #(
              500,
              json.object([#("error", json.string("lookup failed"))]),
            )
            Ok(Ok(account)) ->
              case icon_of(account.platform, account.puuid, dev_key) {
                Error(err) -> riot_error_reply(err)
                Ok(current) ->
                  case step {
                    "check" ->
                      case
                        identity_store.complete_icon_challenge(
                          conn,
                          profile_id,
                          account.puuid,
                          current,
                          now,
                        )
                      {
                        Ok(identity_store.IconVerified) ->
                          identity_reply(conn, "ok")
                        Ok(identity_store.WrongIcon(expected)) -> #(
                          409,
                          json.object([
                            #("result", json.string("wrong_icon")),
                            #("expected_icon", json.int(expected)),
                            #("current_icon", json.int(current)),
                          ]),
                        )
                        Ok(identity_store.ChallengeExpired) -> #(
                          410,
                          json.object([#("result", json.string("expired"))]),
                        )
                        Ok(identity_store.NoOpenChallenge) -> #(
                          404,
                          json.object([#("result", json.string("no_challenge"))]),
                        )
                        Error(_) -> #(
                          500,
                          json.object([#("error", json.string("check failed"))]),
                        )
                      }
                    _ ->
                      case
                        identity_store.start_icon_challenge(
                          conn,
                          profile_id,
                          account.puuid,
                          current,
                          now,
                        )
                      {
                        Ok(icon) -> #(
                          200,
                          json.object([
                            #("icon_id", json.int(icon)),
                            #("current_icon", json.int(current)),
                            #(
                              "expires_in",
                              json.int(identity_store.challenge_ttl),
                            ),
                          ]),
                        )
                        Error(_) -> #(
                          500,
                          json.object([#("error", json.string("start failed"))]),
                        )
                      }
                  }
              }
          }
        }
        _, Error(_) -> #(
          500,
          json.object([#("error", json.string("no active profile"))]),
        )
        _, _ -> bad_request("riot_id must look like Name#TAG")
      }
  }
}

fn reply(pair: #(Int, json.Json)) -> Response {
  pair.1 |> json.to_string |> wisp.json_response(pair.0)
}

pub fn handle_identity_connect(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  reply(identity_connect(ctx.conn, body, riot_account.resolve, now_unix()))
}

pub fn handle_identity_verify_icon(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  reply(identity_verify_icon(
    ctx.conn,
    body,
    riot_account.profile_icon,
    now_unix(),
  ))
}
