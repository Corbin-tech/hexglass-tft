import config
import gleam/http.{Delete, Get, Options, Post}
import gleam/http/request
import gleam/json
import gleam/list
import gleam/string
import web/handlers.{type Context}
import wisp.{type Request, type Response}

pub fn handle_request(req: Request, ctx: Context) -> Response {
  case origin_allowed(req, ctx.config) {
    True ->
      case req.method {
        Options -> wisp.response(204) |> with_preflight_headers
        _ -> route(req, ctx)
      }
      |> with_cors(req)
    False -> origin_forbidden()
  }
  |> with_security_headers
}

/// T-103: the packaged overlay loads from `tauri://localhost` (or
/// `http://tauri.localhost` on Windows) and calls 127.0.0.1:4180, which is a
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
  |> wisp.set_header("access-control-allow-headers", "content-type")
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
      handlers.handle_verify_group_sync(req)
    _, _ -> wisp.not_found()
  }
}

/// Origin guard, driven by `config.Config` on the request context.
///
/// Local mode (no `HEXGLASS_TRUSTED_ORIGINS`, the default): security audit
/// F-1 behavior unchanged — the Host must be loopback and any Origin must be
/// a local dev/Tauri origin, defeating DNS rebinding (CWE-352) and cross-site
/// CSRF writes. Browsers always set both headers and cannot forge an
/// allowlisted Origin; non-browser callers (LCU watcher, curl smoke tests,
/// wisp test harness) send a loopback or absent Host and no Origin, so they
/// are unaffected.
///
/// Trusted mode (`HEXGLASS_TRUSTED_ORIGINS` set, for LAN testing or public
/// deployment): the Host must exactly match a trusted origin's host and any
/// Origin must be an exact trusted entry. A missing Host is rejected —
/// without the loopback assumption it is unverifiable and a rebinding risk.
fn origin_allowed(req: Request, cfg: config.Config) -> Bool {
  case cfg.trusted_origins {
    [] -> host_is_loopback(req) && origin_is_local(req)
    _ ->
      case request.get_header(req, "host") {
        Error(_) -> False
        Ok(host) ->
          config.host_trusted(cfg, host)
          && case request.get_header(req, "origin") {
            Error(_) -> True
            Ok(origin) -> config.origin_trusted(cfg, origin)
          }
      }
  }
}

fn host_is_loopback(req: Request) -> Bool {
  case request.get_header(req, "host") {
    Error(_) -> True
    Ok(host) -> {
      let h = string.lowercase(string.trim(host))
      list.contains(
        [
          "127.0.0.1:4180", "localhost:4180", "[::1]:4180", "127.0.0.1",
          "localhost", "127.0.0.1:1234", "localhost:1234",
        ],
        h,
      )
    }
  }
}

fn origin_is_local(req: Request) -> Bool {
  case request.get_header(req, "origin") {
    Error(_) -> True
    Ok(origin) -> {
      let o = string.lowercase(string.trim(origin))
      list.contains(
        [
          "http://localhost:1234", "http://127.0.0.1:1234",
          "http://localhost:4180", "http://127.0.0.1:4180",
          "https://localhost:1234", "https://127.0.0.1:1234",
          "tauri://localhost", "http://tauri.localhost",
          "https://tauri.localhost",
        ],
        o,
      )
    }
  }
}

fn origin_forbidden() -> Response {
  json.object([#("error", json.string("origin not allowed"))])
  |> json.to_string_tree
  |> wisp.json_response(403)
}

fn with_security_headers(resp: Response) -> Response {
  resp
  |> wisp.set_header("x-content-type-options", "nosniff")
  |> wisp.set_header("x-frame-options", "DENY")
  |> wisp.set_header("referrer-policy", "no-referrer")
  |> wisp.set_header("cache-control", "no-store")
}
