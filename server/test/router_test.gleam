import db/migrate
import gleam/json
import gleam/option.{None}
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, ByAugment, ExplorerQuery, LocalPersonal, SavedBookmark,
  SortByAvgPlace,
}
import sqlight
import web/handlers.{type Context, Context}
import web/router
import wisp/testing

fn test_ctx() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  Context(conn: conn, local_puuid: "local_player")
}

pub fn health_endpoint_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/health", [])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(200)
}

// --- Loopback origin enforcement (security audit F-1) ---

pub fn dns_rebinding_host_is_blocked_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/health", [#("host", "evil.example:4180")])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn cross_site_origin_is_blocked_test() {
  let ctx = test_ctx()
  let req =
    testing.post("/api/explorer", [#("origin", "https://evil.example")], "{}")
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn loopback_origin_is_allowed_test() {
  let ctx = test_ctx()
  let req =
    testing.post(
      "/api/explorer",
      [
        #("host", "localhost:4180"),
        #("origin", "http://localhost:1234"),
      ],
      "{}",
    )
  let resp = router.handle_request(req, ctx)
  // Reaches the handler (not 403); the empty-object query fails decode -> 400.
  resp.status |> should.equal(400)
}

pub fn non_browser_lcu_watcher_post_is_allowed_test() {
  let ctx = test_ctx()
  // LCU watcher posts without Origin and with the loopback Host curl sends.
  let req = testing.post("/api/reconcile", [#("host", "127.0.0.1:4180")], "")
  let resp = router.handle_request(req, ctx)
  // Empty body short-circuits to reconciled:0 inside the handler.
  resp.status |> should.equal(200)
}

pub fn explorer_bad_json_returns_400_test() {
  let ctx = test_ctx()
  let req = testing.post("/api/explorer", [], "{not-json")
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(400)
}

pub fn bookmarks_crud_roundtrip_test() {
  let ctx = test_ctx()
  let query =
    ExplorerQuery(
      patch: None,
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByAugment,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    )
  let bookmark = SavedBookmark("bm_1", "Personal Augments", True, query)
  let body = codec.encode_bookmark(bookmark) |> json.to_string

  let post_resp =
    router.handle_request(testing.post("/api/bookmarks", [], body), ctx)
  post_resp.status |> should.equal(200)

  let list_resp = router.handle_request(testing.get("/api/bookmarks", []), ctx)
  list_resp.status |> should.equal(200)

  let del_resp =
    router.handle_request(testing.delete("/api/bookmarks/bm_1", [], ""), ctx)
  del_resp.status |> should.equal(200)
}
