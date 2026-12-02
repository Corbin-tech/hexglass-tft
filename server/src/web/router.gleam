import gleam/http.{Delete, Get, Post}
import gleam/http/request
import gleam/json
import gleam/list
import gleam/string
import web/handlers.{type Context}
import wisp.{type Request, type Response}

pub fn handle_request(req: Request, ctx: Context) -> Response {
  let resp = case local_origin_allowed(req) {
    True -> route(req, ctx)
    False -> origin_forbidden()
  }
  with_security_headers(resp)
}

fn route(req: Request, ctx: Context) -> Response {
  case req.method, wisp.path_segments(req) {
    Get, ["api", "health"] -> handlers.health()
    Get, ["api", "status"] -> handlers.handle_status(ctx)
    Post, ["api", "sync", "cdragon"] -> handlers.handle_sync_cdragon(ctx)
    Post, ["api", "explorer"] -> handlers.handle_explorer(req, ctx)
    Get, ["api", "comps"] -> handlers.handle_comps(req, ctx)
    Get, ["api", "comps", "guide"] -> handlers.handle_comp_guide(req)
    Get, ["api", "comps", "conditional"] ->
      handlers.handle_conditional_comps(req, ctx)
    Get, ["api", "leaderboard"] -> handlers.handle_leaderboard(req)
    Get, ["api", "news"] -> handlers.handle_news()
    Get, ["api", "player"] -> handlers.handle_player_profile(req, ctx)
    Get, ["api", "metadata"] -> handlers.handle_metadata(ctx)
    Get, ["api", "bookmarks"] -> handlers.handle_list_bookmarks(ctx)
    Post, ["api", "bookmarks"] -> handlers.handle_upsert_bookmark(req, ctx)
    Delete, ["api", "bookmarks", id] -> handlers.handle_delete_bookmark(ctx, id)
    Post, ["api", "augments", "stage"] ->
      handlers.handle_stage_augment(req, ctx)
    Post, ["api", "reconcile"] -> handlers.handle_reconcile(req, ctx)
    Post, ["api", "group", "verify-sync"] ->
      handlers.handle_verify_group_sync(req)
    _, _ -> wisp.not_found()
  }
}

/// Loopback origin enforcement (security audit F-1: CWE-352 / DNS rebinding).
///
/// The server binds 127.0.0.1, but nothing previously verified the Host or
/// Origin of arriving requests, so a webpage open in the user's browser could
/// read local data via DNS rebinding (forged Host) or mutate it via blind
/// cross-site POST/DELETE (CSRF). Browsers always set both headers and cannot
/// forge an allowlisted Origin; non-browser callers (LCU watcher, curl smoke
/// tests, wisp test harness) send a loopback or absent Host and no Origin, so
/// they are unaffected.
fn local_origin_allowed(req: Request) -> Bool {
  host_is_loopback(req) && origin_is_local(req)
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
