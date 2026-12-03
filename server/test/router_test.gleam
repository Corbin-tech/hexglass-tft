import config
import db/migrate
import gleam/http
import gleam/json
import gleam/list
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, ByAugment, ExplorerQuery, LocalPersonal, SavedBookmark,
  SortByAvgPlace,
}
import ingest/news_feed
import sqlight
import web/handlers.{type Context, Context}
import web/router
import wisp/testing

fn test_ctx() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  Context(conn: conn, local_puuid: "local_player", config: config.local())
}

fn trusted_ctx() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  Context(
    conn: conn,
    local_puuid: "local_player",
    config: config.Config(
      host: "0.0.0.0",
      port: 4180,
      db_path: "hexglass.db",
      seed_demo: True,
      sync_interval_min: 0,
      trusted_origins: [
        "https://hexglass.gg",
        "http://192.168.1.50:1234",
      ],
    ),
  )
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

// --- Trusted-origin mode (deployment-ready, set via HEXGLASS_TRUSTED_ORIGINS) ---

pub fn trusted_mode_matching_origin_is_allowed_test() {
  let ctx = trusted_ctx()
  let req =
    testing.post(
      "/api/explorer",
      [
        #("host", "hexglass.gg"),
        #("origin", "https://hexglass.gg"),
      ],
      "{}",
    )
  let resp = router.handle_request(req, ctx)
  // Reaches the handler (not 403); the empty-object query fails decode -> 400.
  resp.status |> should.equal(400)
}

pub fn trusted_mode_wrong_host_is_blocked_test() {
  let ctx = trusted_ctx()
  let req = testing.get("/api/health", [#("host", "evil.example:4180")])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn trusted_mode_wrong_origin_is_blocked_test() {
  let ctx = trusted_ctx()
  let req =
    testing.post(
      "/api/explorer",
      [
        #("host", "hexglass.gg"),
        #("origin", "https://evil.example"),
      ],
      "{}",
    )
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn trusted_mode_absent_origin_is_allowed_test() {
  let ctx = trusted_ctx()
  // Non-browser callers (curl, LAN smoke tests) send no Origin header.
  let req = testing.get("/api/health", [#("host", "hexglass.gg")])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(200)
}

pub fn trusted_mode_absent_host_is_blocked_test() {
  let ctx = trusted_ctx()
  // Outside local mode a missing Host is a DNS-rebinding risk: reject.
  let req = testing.get("/api/health", [])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn trusted_mode_suffix_host_is_blocked_test() {
  let ctx = trusted_ctx()
  // hexglass.gg.evil.example must NOT satisfy the hexglass.gg trust entry.
  let req = testing.get("/api/health", [#("host", "hexglass.gg.evil.example")])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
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

// T-098: an unknown region is a client error, not a silent NA1 crawl.
pub fn sync_live_rejects_unknown_region_test() {
  let ctx = test_ctx()
  let resp =
    router.handle_request(testing.post("/api/sync/live?region=zz", [], ""), ctx)
  resp.status |> should.equal(400)
}

// T-103: the packaged overlay (tauri origin) calls 127.0.0.1:4180 cross-origin,
// so allowed origins get CORS headers and a preflight answer.
pub fn tauri_origin_gets_cors_headers_test() {
  let ctx = test_ctx()
  let resp =
    router.handle_request(
      testing.get("/api/health", [
        #("host", "127.0.0.1:4180"),
        #("origin", "tauri://localhost"),
      ]),
      ctx,
    )
  resp.status |> should.equal(200)
  list.key_find(resp.headers, "access-control-allow-origin")
  |> should.equal(Ok("tauri://localhost"))
}

pub fn cors_preflight_from_allowed_origin_test() {
  let ctx = test_ctx()
  let req =
    testing.request(
      http.Options,
      "/api/explorer",
      [
        #("host", "127.0.0.1:4180"),
        #("origin", "http://tauri.localhost"),
      ],
      <<>>,
    )
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(204)
  list.key_find(resp.headers, "access-control-allow-methods")
  |> should.be_ok
}

pub fn evil_origin_gets_no_cors_headers_test() {
  let ctx = test_ctx()
  let resp =
    router.handle_request(
      testing.get("/api/health", [
        #("host", "127.0.0.1:4180"),
        #("origin", "https://evil.example"),
      ]),
      ctx,
    )
  resp.status |> should.equal(403)
  list.key_find(resp.headers, "access-control-allow-origin")
  |> should.equal(Error(Nil))
}

pub fn leaderboard_rejects_unknown_region_test() {
  let ctx = test_ctx()
  let resp =
    router.handle_request(testing.get("/api/leaderboard?region=XYZ", []), ctx)
  resp.status |> should.equal(400)
}

// T-092: every curated news item links to an https URL and the feed is dated.
pub fn news_feed_is_dated_and_https_test() {
  let feed = news_feed.latest_news()
  { feed.as_of != "" } |> should.be_true
  feed.items
  |> list.all(fn(i) { string.starts_with(i.url, "https://") })
  |> should.be_true
}
