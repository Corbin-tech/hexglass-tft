import gleam/http.{Delete, Get, Post}
import web/handlers.{type Context}
import wisp.{type Request, type Response}

pub fn handle_request(req: Request, ctx: Context) -> Response {
  let resp = case req.method, wisp.path_segments(req) {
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
  with_security_headers(resp)
}

fn with_security_headers(resp: Response) -> Response {
  resp
  |> wisp.set_header("x-content-type-options", "nosniff")
  |> wisp.set_header("x-frame-options", "DENY")
  |> wisp.set_header("referrer-policy", "no-referrer")
  |> wisp.set_header("cache-control", "no-store")
}
