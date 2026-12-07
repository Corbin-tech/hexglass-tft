import config
import gleam/bit_array
import gleam/http.{Delete, Get, Options, Post}
import gleam/http/request
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import web/account
import web/browse
import web/community
import web/handlers.{type Context}
import wisp.{type Request, type Response}

@external(erlang, "hexglass_crypto_ffi", "constant_time_eq")
fn ffi_constant_time_eq(a: BitArray, b: BitArray) -> Bool

pub fn handle_request(req: Request, ctx: Context) -> Response {
  case origin_allowed(req, ctx.config) {
    True ->
      case req.method {
        Options -> wisp.response(204) |> with_preflight_headers
        _ ->
          case write_auth_check(req, ctx.config) {
            Ok(Nil) -> route(req, ctx)
            Error(#(status, msg)) -> auth_error(status, msg)
          }
      }
      |> with_cors(req)
    False -> origin_forbidden()
  }
  |> with_security_headers
  |> with_cache_policy(req)
}

/// The RSS feed is the one public, non-personal response; feed readers may
/// cache it for five minutes instead of the default no-store.
fn with_cache_policy(resp: Response, req: Request) -> Response {
  case wisp.path_segments(req) {
    ["rss.xml"] -> wisp.set_header(resp, "cache-control", "public, max-age=300")
    _ -> resp
  }
}

/// T-103: the packaged overlay loads from `tauri://localhost` (or
/// `http://tauri.localhost` on Windows) and calls the local API, which is a
/// cross-origin request. Only requests that passed `origin_allowed` reach
/// this point, so echoing their Origin never opens the API to other sites.
fn with_cors(resp: Response, req: Request) -> Response {
  case request.get_header(req, "origin") {
    Ok(origin) ->
      resp
      |> wisp.set_header("access-control-allow-origin", origin)
      |> wisp.set_header("vary", "Origin")
    Error(_) -> resp
  }
}

fn with_preflight_headers(resp: Response) -> Response {
  resp
  |> wisp.set_header(
    "access-control-allow-methods",
    "GET, POST, DELETE, OPTIONS",
  )
  |> wisp.set_header(
    "access-control-allow-headers",
    "content-type, authorization, x-hexglass-token",
  )
  |> wisp.set_header("access-control-max-age", "600")
}

fn route(req: Request, ctx: Context) -> Response {
  case req.method, wisp.path_segments(req) {
    Get, ["api", "health"] -> handlers.health()
    Get, ["api", "status"] -> handlers.handle_status(ctx)
    Post, ["api", "sync", "cdragon"] -> handlers.handle_sync_cdragon(ctx)
    Post, ["api", "sync", "live"] -> handlers.handle_sync_live(req, ctx)
    Get, ["api", "sync", "status"] -> handlers.handle_sync_status()
    Post, ["api", "explorer"] -> handlers.handle_explorer(req, ctx)
    Get, ["api", "comps"] -> handlers.handle_comps(req, ctx)
    Get, ["api", "comps", "guide"] -> handlers.handle_comp_guide(req)
    Get, ["api", "comps", "positioning"] ->
      handlers.handle_comp_positioning(req, ctx)
    Get, ["api", "comps", "conditional"] ->
      handlers.handle_conditional_comps(req, ctx)
    Get, ["api", "augments", "tiers"] -> handlers.handle_augment_tiers(req, ctx)
    Get, ["api", "leaderboard"] -> handlers.handle_leaderboard(req, ctx)
    Get, ["api", "news"] -> handlers.handle_news()
    Get, ["api", "player"] -> handlers.handle_player_profile(req, ctx)
    Get, ["api", "identity"] -> handlers.handle_identity(ctx)
    Post, ["api", "identity", "connect"] ->
      handlers.handle_identity_connect(req, ctx)
    Get, ["api", "profile", "local"] -> handlers.handle_get_local_profile(ctx)
    Post, ["api", "profile", "local"] ->
      handlers.handle_set_local_profile(req, ctx)
    Get, ["api", "metadata"] -> handlers.handle_metadata(ctx)
    Get, ["api", "bookmarks"] -> handlers.handle_list_bookmarks(ctx)
    Post, ["api", "bookmarks"] -> handlers.handle_upsert_bookmark(req, ctx)
    Delete, ["api", "bookmarks", id] -> handlers.handle_delete_bookmark(ctx, id)
    Post, ["api", "augments", "stage"] ->
      handlers.handle_stage_augment(req, ctx)
    Post, ["api", "reconcile"] -> handlers.handle_reconcile(req, ctx)
    Post, ["api", "reconcile", "latest"] ->
      handlers.handle_reconcile_latest(ctx)
    Post, ["api", "group", "verify-sync"] ->
      handlers.handle_verify_group_sync(req, ctx)
    Post, ["api", "group", "import"] ->
      handlers.handle_import_group_bundle(req, ctx)
    Get, ["api", "account"] -> account.handle_status(ctx.conn, ctx.config)
    Post, ["api", "account", "email", "start"] ->
      account.handle_email_start(req, ctx.conn, ctx.config)
    Post, ["api", "account", "email", "verify"] ->
      account.handle_email_verify(req, ctx.conn, ctx.config)
    Post, ["api", "account", "discord", "start"] ->
      account.handle_discord_start(ctx.conn, ctx.config)
    Get, ["api", "account", "callback"] ->
      account.handle_callback(req, ctx.conn, ctx.config)
    Post, ["api", "account", "profile"] ->
      account.handle_update_profile(req, ctx.conn, ctx.config)
    Post, ["api", "account", "signout"] ->
      account.handle_sign_out(ctx.conn, ctx.config)
    Get, ["api", "community", "comps"] ->
      browse.handle_browse(req, ctx.conn, ctx.config)
    Get, ["api", "community", "group"] ->
      browse.handle_group_comps(ctx.conn, ctx.config)
    Post, ["api", "community", "group", comp_id] ->
      browse.handle_add_group_comp(ctx.conn, ctx.config, comp_id)
    Delete, ["api", "community", "group", comp_id] ->
      browse.handle_remove_group_comp(ctx.conn, comp_id)
    Get, ["api", "community", "bookmarks"] ->
      browse.handle_bookmarks(ctx.conn, ctx.config)
    Post, ["api", "community", "comps", comp_id, "like"] ->
      browse.handle_mark(ctx.conn, ctx.config, browse.Like, comp_id, True)
    Delete, ["api", "community", "comps", comp_id, "like"] ->
      browse.handle_mark(ctx.conn, ctx.config, browse.Like, comp_id, False)
    Post, ["api", "community", "comps", comp_id, "bookmark"] ->
      browse.handle_mark(ctx.conn, ctx.config, browse.Bookmark, comp_id, True)
    Delete, ["api", "community", "comps", comp_id, "bookmark"] ->
      browse.handle_mark(ctx.conn, ctx.config, browse.Bookmark, comp_id, False)
    Get, ["api", "community", "comps", "mine"] ->
      community.handle_list_mine(ctx.conn, ctx.config)
    Post, ["api", "community", "comps"] ->
      community.handle_create(req, ctx.conn, ctx.config)
    Post, ["api", "community", "comps", comp_id] ->
      community.handle_update(req, ctx.conn, ctx.config, comp_id)
    Delete, ["api", "community", "comps", comp_id] ->
      community.handle_delete(ctx.conn, ctx.config, comp_id)
    Get, ["rss.xml"] -> handlers.handle_rss(req)
    // Unknown /api paths keep the JSON error contract every other API
    // error uses; the bare wisp 404 body is for non-API requests only.
    _, ["api", ..] -> auth_error(404, "unknown endpoint")
    _, _ -> wisp.not_found()
  }
}

/// Identifies state-mutating and crawl-trigger endpoints (CWE-306).
/// `POST /api/explorer` is a read-only analytical query and stays open to
/// read-only clients.
fn is_write_route(req: Request) -> Bool {
  case req.method, wisp.path_segments(req) {
    Post, ["api", "bookmarks"] -> True
    Delete, ["api", "bookmarks", _] -> True
    Post, ["api", "reconcile"] -> True
    Post, ["api", "reconcile", "latest"] -> True
    Post, ["api", "profile", "local"] -> True
    Post, ["api", "identity", "connect"] -> True
    Post, ["api", "group", "import"] -> True
    Post, ["api", "augments", "stage"] -> True
    Post, ["api", "sync", "live"] -> True
    Post, ["api", "sync", "cdragon"] -> True
    Post, ["api", "account", ..] -> True
    Post, ["api", "community", ..] -> True
    Delete, ["api", "community", ..] -> True
    _, _ -> False
  }
}

/// Constant-time bearer / header token check for mutating routes:
/// - If `HEXGLASS_API_TOKEN` is set (local or trusted mode), every mutating
///   route requires a matching `Authorization: Bearer <token>` or
///   `X-Hexglass-Token: <token>` header.
/// - If `HEXGLASS_TRUSTED_ORIGINS` is set (LAN/public mode) and no token is
///   configured, all mutating routes fail closed with 403.
/// - In strict local-only mode without a token, loopback origin/host guards
///   govern access.
fn write_auth_check(
  req: Request,
  cfg: config.Config,
) -> Result(Nil, #(Int, String)) {
  case is_write_route(req) {
    False -> Ok(Nil)
    True ->
      case cfg.api_token, cfg.trusted_origins {
        Some(expected), _ ->
          case has_valid_api_token(req, expected) {
            True -> Ok(Nil)
            False -> Error(#(401, "unauthorized: valid API token required"))
          }
        None, [] -> Ok(Nil)
        None, _ ->
          Error(#(
            403,
            "write endpoints require HEXGLASS_API_TOKEN when HEXGLASS_TRUSTED_ORIGINS is set",
          ))
      }
  }
}

fn has_valid_api_token(req: Request, expected: String) -> Bool {
  let presented = case request.get_header(req, "authorization") {
    Ok(auth) -> {
      let trimmed = string.trim(auth)
      case string.split_once(trimmed, " ") {
        Ok(#(scheme, token)) ->
          case string.lowercase(scheme) == "bearer" {
            True -> Some(string.trim(token))
            False -> None
          }
        Error(_) -> None
      }
    }
    Error(_) ->
      case request.get_header(req, "x-hexglass-token") {
        Ok(tok) -> Some(string.trim(tok))
        Error(_) -> None
      }
  }
  case presented {
    Some(tok) if tok != "" ->
      ffi_constant_time_eq(
        bit_array.from_string(expected),
        bit_array.from_string(tok),
      )
    _ -> False
  }
}

fn request_has_valid_configured_token(
  req: Request,
  cfg: config.Config,
) -> Bool {
  case cfg.api_token {
    Some(expected) -> has_valid_api_token(req, expected)
    None -> False
  }
}

/// Origin guard, driven by `config.Config` on the request context.
///
/// Local mode (no `HEXGLASS_TRUSTED_ORIGINS`, the default):
/// - Host must be loopback (including `cfg.port`).
/// - Origin (if present) must be a local dev/Tauri origin.
/// - When Origin is absent, cross-site browser requests are still blocked via
///   `Sec-Fetch-Site: cross-site` and untrusted `Referer` checks.
///
/// Trusted mode (`HEXGLASS_TRUSTED_ORIGINS` set, for LAN/public deploy):
/// - Host must exactly match a trusted origin's host (missing Host rejected).
/// - Cross-site `Sec-Fetch-Site` or untrusted `Referer` are rejected.
/// - Non-safe methods (`POST`, `DELETE`) require an explicit trusted `Origin`
///   header unless authenticated with a valid `HEXGLASS_API_TOKEN`.
fn origin_allowed(req: Request, cfg: config.Config) -> Bool {
  case sec_fetch_is_cross_site(req), is_sign_in_return(req, cfg) {
    // The browser arrives here from the sign-in provider, so the request is
    // cross-site by design. It is only accepted in local mode on a loopback
    // host, and the handler acts only on a code that matches the one-time
    // verifier this server issued.
    _, True -> host_is_loopback(req, cfg.port)
    True, False -> False
    False, False ->
      case cfg.trusted_origins {
        [] ->
          host_is_loopback(req, cfg.port)
          && origin_is_local(req, cfg.port)
          && referer_is_local(req, cfg.port)
        _ ->
          case request.get_header(req, "host") {
            Error(_) -> False
            Ok(host) ->
              config.host_trusted(cfg, host)
              && referer_is_trusted(req, cfg)
              && case request.get_header(req, "origin") {
                Ok(origin) -> config.origin_trusted(cfg, origin)
                Error(_) ->
                  case req.method {
                    Get | Options -> True
                    _ -> request_has_valid_configured_token(req, cfg)
                  }
              }
          }
      }
  }
}

fn is_sign_in_return(req: Request, cfg: config.Config) -> Bool {
  case req.method, wisp.path_segments(req), cfg.trusted_origins {
    Get, ["api", "account", "callback"], [] -> True
    _, _, _ -> False
  }
}

fn sec_fetch_is_cross_site(req: Request) -> Bool {
  case request.get_header(req, "sec-fetch-site") {
    Ok(val) -> string.lowercase(string.trim(val)) == "cross-site"
    Error(_) -> False
  }
}

fn referer_origin(raw: String) -> String {
  let trimmed = string.lowercase(string.trim(raw))
  case string.split_once(trimmed, "://") {
    Ok(#(scheme, rest)) ->
      case string.split_once(rest, "/") {
        Ok(#(authority, _)) -> scheme <> "://" <> authority
        Error(_) -> scheme <> "://" <> rest
      }
    Error(_) -> trimmed
  }
}

fn host_is_loopback(req: Request, port: Int) -> Bool {
  case request.get_header(req, "host") {
    Error(_) -> True
    Ok(host) -> {
      let h = string.lowercase(string.trim(host))
      let p = int.to_string(port)
      let loop = config.default_host
      list.contains(
        [
          loop <> ":" <> p,
          "localhost:" <> p,
          "[::1]:" <> p,
          loop,
          "localhost",
          loop <> ":1234",
          "localhost:1234",
        ],
        h,
      )
    }
  }
}

fn local_allowed_origins(port: Int) -> List(String) {
  let p = int.to_string(port)
  let loop = config.default_host
  [
    "http://localhost:1234",
    "http://" <> loop <> ":1234",
    "http://localhost:" <> p,
    "http://" <> loop <> ":" <> p,
    "https://localhost:1234",
    "https://" <> loop <> ":1234",
    "tauri://localhost",
    "http://tauri.localhost",
    "https://tauri.localhost",
  ]
}

fn origin_is_local(req: Request, port: Int) -> Bool {
  case request.get_header(req, "origin") {
    Error(_) -> True
    Ok(origin) ->
      list.contains(
        local_allowed_origins(port),
        string.lowercase(string.trim(origin)),
      )
  }
}

fn referer_is_local(req: Request, port: Int) -> Bool {
  case request.get_header(req, "referer") {
    Error(_) -> True
    Ok(referer) ->
      list.contains(local_allowed_origins(port), referer_origin(referer))
  }
}

fn referer_is_trusted(req: Request, cfg: config.Config) -> Bool {
  case request.get_header(req, "referer") {
    Error(_) -> True
    Ok(referer) -> config.origin_trusted(cfg, referer_origin(referer))
  }
}

fn origin_forbidden() -> Response {
  json.object([#("error", json.string("origin not allowed"))])
  |> json.to_string
  |> wisp.json_response(403)
}

fn auth_error(status: Int, message: String) -> Response {
  json.object([#("error", json.string(message))])
  |> json.to_string
  |> wisp.json_response(status)
}

fn with_security_headers(resp: Response) -> Response {
  resp
  |> wisp.set_header("x-content-type-options", "nosniff")
  |> wisp.set_header("x-frame-options", "DENY")
  |> wisp.set_header("referrer-policy", "no-referrer")
  |> wisp.set_header("cache-control", "no-store")
}
