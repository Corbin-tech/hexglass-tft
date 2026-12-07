import config
import db/migrate
import gleam/http
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, ByAugment, ExplorerQuery, LocalPersonal, SavedBookmark,
  SortByAvgPlace,
}
import http_testing as testing
import ingest/news_feed
import ingest/riot_http
import sqlight
import sync/signed_sync
import web/handlers.{type Context, Context}
import web/router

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
      api_token: None,
      group_sync_secret: None,
      group_secret_version: 1,
      supabase: None,
    ),
  )
}

fn trusted_authed_ctx(token: String, group_secret: String) -> Context {
  let base = trusted_ctx()
  Context(
    ..base,
    config: config.Config(
      ..base.config,
      api_token: Some(token),
      group_sync_secret: Some(group_secret),
      group_secret_version: 1,
      supabase: None,
    ),
  )
}

pub fn health_endpoint_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/health", [])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(200)
}

pub fn player_returns_404_only_for_confirmed_riot_account_not_found_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/player?riot_id=Nobody%23TAG&region=euw1", [])
  let request = fn(outcome) {
    handlers.player_profile_with(
      req,
      ctx,
      fn(name, tag, region) {
        #(name, tag, region) |> should.equal(#("Nobody", "TAG", "EUW1"))
        outcome
      },
      fn(_, _) { Error(Nil) },
    )
  }
  request(Error(riot_http.NotFound)).status |> should.equal(404)
  request(Error(riot_http.MissingApiKey)).status |> should.equal(200)
  request(Ok("valid_account_without_matches")).status |> should.equal(200)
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

// --- Security audit remediation tests (CWE-306, CSRF, group HMAC) ---

pub fn trusted_mode_blocks_non_safe_request_without_origin_test() {
  let ctx = trusted_ctx()
  let req = testing.post("/api/explorer", [#("host", "hexglass.gg")], "{}")
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(403)
}

pub fn trusted_mode_without_api_token_fails_closed_on_writes_test() {
  let ctx = trusted_ctx()
  let hdrs = [#("host", "hexglass.gg"), #("origin", "https://hexglass.gg")]
  router.handle_request(testing.post("/api/bookmarks", hdrs, "{}"), ctx).status
  |> should.equal(403)
  router.handle_request(testing.delete("/api/bookmarks/bm_1", hdrs, ""), ctx).status
  |> should.equal(403)
  router.handle_request(testing.post("/api/reconcile", hdrs, ""), ctx).status
  |> should.equal(403)
  router.handle_request(testing.post("/api/profile/local", hdrs, "{}"), ctx).status
  |> should.equal(403)
  router.handle_request(testing.post("/api/augments/stage", hdrs, "{}"), ctx).status
  |> should.equal(403)
  router.handle_request(testing.post("/api/sync/live", hdrs, ""), ctx).status
  |> should.equal(403)
}

pub fn api_token_enforced_on_writes_and_allows_valid_bearer_test() {
  let ctx = trusted_authed_ctx("top-secret-token", "grp-secret")
  let base_hdrs = [
    #("host", "hexglass.gg"),
    #("origin", "https://hexglass.gg"),
  ]
  // Missing token -> 401
  router.handle_request(testing.post("/api/reconcile", base_hdrs, ""), ctx).status
  |> should.equal(401)
  // Wrong token -> 401
  let bad_hdrs = [#("authorization", "Bearer wrong-token"), ..base_hdrs]
  router.handle_request(testing.post("/api/reconcile", bad_hdrs, ""), ctx).status
  |> should.equal(401)
  // Valid Bearer token -> 200 (even without Origin for non-browser callers)
  let ok_hdrs = [
    #("host", "hexglass.gg"),
    #("authorization", "Bearer top-secret-token"),
  ]
  router.handle_request(testing.post("/api/reconcile", ok_hdrs, ""), ctx).status
  |> should.equal(200)
}

pub fn no_origin_csrf_get_blocked_by_sec_fetch_site_and_referer_test() {
  let ctx = test_ctx()
  // Cross-site Sec-Fetch-Site with no Origin -> 403
  let cross_fetch =
    testing.get("/api/health", [#("sec-fetch-site", "cross-site")])
  router.handle_request(cross_fetch, ctx).status |> should.equal(403)

  // Untrusted Referer with no Origin -> 403
  let bad_ref =
    testing.get("/api/health", [#("referer", "https://evil.example/csrf")])
  router.handle_request(bad_ref, ctx).status |> should.equal(403)

  // Local Referer with no Origin -> 200
  let ok_ref =
    testing.get("/api/health", [#("referer", "http://localhost:1234/home")])
  router.handle_request(ok_ref, ctx).status |> should.equal(200)
}

pub fn verify_group_sync_uses_server_secret_not_caller_secret_test() {
  let payload = "{\"match_id\":\"NA1_1\"}\n"
  let env = signed_sync.sign_ndjson("GRP-1", "server-secret", payload)
  let body =
    json.object([
      #("group_id", json.string(env.group_id)),
      #("secret", json.string("attacker-self-attested-secret")),
      #("algorithm", json.string(env.algorithm)),
      #("signature_hex", json.string(env.signature_hex)),
      #("ndjson_payload", json.string(env.ndjson_payload)),
    ])
    |> json.to_string

  // Without HEXGLASS_GROUP_SYNC_SECRET configured -> 503 fail closed
  let unset_ctx = test_ctx()
  router.handle_request(
    testing.post("/api/group/verify-sync", [], body),
    unset_ctx,
  ).status
  |> should.equal(503)

  // With matching server secret -> 200
  let ok_ctx =
    Context(
      ..unset_ctx,
      config: config.Config(
        ..unset_ctx.config,
        group_sync_secret: Some("server-secret"),
        group_secret_version: 1,
        supabase: None,
      ),
    )
  router.handle_request(
    testing.post("/api/group/verify-sync", [], body),
    ok_ctx,
  ).status
  |> should.equal(200)

  // Envelope signed with attacker's own secret fails against server secret -> 403
  let forged_env =
    signed_sync.sign_ndjson("GRP-1", "attacker-self-attested-secret", payload)
  let forged_body =
    json.object([
      #("group_id", json.string(forged_env.group_id)),
      #("secret", json.string("attacker-self-attested-secret")),
      #("algorithm", json.string(forged_env.algorithm)),
      #("signature_hex", json.string(forged_env.signature_hex)),
      #("ndjson_payload", json.string(forged_env.ndjson_payload)),
    ])
    |> json.to_string
  router.handle_request(
    testing.post("/api/group/verify-sync", [], forged_body),
    ok_ctx,
  ).status
  |> should.equal(403)
}

// --- Community account routes ---

pub fn sign_in_return_is_allowed_cross_site_but_only_on_loopback_test() {
  let ctx = test_ctx()
  // The browser arrives from the provider: cross-site, foreign referer.
  let req =
    testing.get("/api/account/callback?code=abc", [
      #("sec-fetch-site", "cross-site"),
      #("referer", "https://discord.com/"),
    ])
  // Reaches the handler (400: no sign-in pending), not the origin guard (403).
  router.handle_request(req, ctx).status |> should.equal(400)

  let rebinding =
    testing.get("/api/account/callback?code=abc", [
      #("host", "evil.example:4180"),
    ])
  router.handle_request(rebinding, ctx).status |> should.equal(403)
}

pub fn cross_site_account_status_is_still_blocked_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/account", [#("sec-fetch-site", "cross-site")])
  router.handle_request(req, ctx).status |> should.equal(403)
}

pub fn account_status_is_unconfigured_by_default_test() {
  let ctx = test_ctx()
  let resp = router.handle_request(testing.get("/api/account", []), ctx)
  resp.status |> should.equal(200)
}
