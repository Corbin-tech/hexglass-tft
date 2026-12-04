import config
import db/migrate
import gleam/http/response
import gleam/list
import gleam/string
import gleam/string_tree
import gleeunit/should
import http_testing as testing
import ingest/news_feed
import sqlight
import web/handlers.{type Context, Context}
import web/router
import web/rss

fn test_ctx() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  Context(conn: conn, local_puuid: "local_player", config: config.local())
}

pub fn rss_document_escapes_entities_and_dated_build_test() {
  let doc = string_tree.to_string(rss.build("http://127.0.0.1:4180"))

  should.be_true(string.contains(
    doc,
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
  ))
  should.be_true(string.contains(doc, "<rss version=\"2.0\">"))
  should.be_true(string.contains(doc, "<title>Hexglass TFT News</title>"))
  should.be_true(string.contains(doc, "<link>http://127.0.0.1:4180/</link>"))
  // `as_of` is 2026-12-03, a Thursday; RSS 2.0 expects RFC 822 dates.
  should.be_true(string.contains(
    doc,
    "<lastBuildDate>Thu, 03 Dec 2026 00:00:00 GMT</lastBuildDate>",
  ))
  // The enchanted-wilds title carries `&` and `'`, which must be escaped.
  should.be_true(string.contains(doc, "Crown &amp; Set 19"))
  should.be_true(string.contains(doc, "Tactician&apos;s Crown"))

  // Every curated news item ships as an <item> with a permalink guid.
  let item_tags = list.length(string.split(doc, "<item>")) - 1
  should.equal(item_tags, list.length(news_feed.latest_news().items))
  should.be_true(string.contains(doc, "<guid isPermaLink=\"true\">"))

  // Each item carries a machine-readable RFC 822 <pubDate> rendered from its
  // ISO publication date (2026-12-11 and 2026-11-13 are Fridays, 2026-12-02 a
  // Wednesday, 2026-12-01 a Tuesday, 2026-11-30 a Monday).
  should.be_true(string.contains(
    doc,
    "<pubDate>Fri, 11 Dec 2026 00:00:00 GMT</pubDate>",
  ))
  should.be_true(string.contains(
    doc,
    "<pubDate>Fri, 13 Nov 2026 00:00:00 GMT</pubDate>",
  ))
  should.be_true(string.contains(
    doc,
    "<pubDate>Wed, 02 Dec 2026 00:00:00 GMT</pubDate>",
  ))
  should.be_true(string.contains(
    doc,
    "<pubDate>Tue, 01 Dec 2026 00:00:00 GMT</pubDate>",
  ))
  should.be_true(string.contains(
    doc,
    "<pubDate>Mon, 30 Nov 2026 00:00:00 GMT</pubDate>",
  ))
  let pub_date_tags = list.length(string.split(doc, "<pubDate>")) - 1
  should.equal(pub_date_tags, list.length(news_feed.latest_news().items))
}

pub fn rss_route_serves_feed_with_public_cache_policy_test() {
  let ctx = test_ctx()
  let req = testing.get("/rss.xml", [])
  let resp = router.handle_request(req, ctx)

  should.equal(resp.status, 200)
  let assert Ok(content_type) = response.get_header(resp, "content-type")
  should.be_true(string.contains(content_type, "application/rss+xml"))
  // The feed is the one response allowed to be cached by readers.
  let assert Ok(cache_control) = response.get_header(resp, "cache-control")
  should.equal(cache_control, "public, max-age=300")

  let body = testing.string_body(resp)
  should.be_true(string.contains(body, "<rss version=\"2.0\">"))
  should.be_true(string.contains(body, "<title>Hexglass TFT News</title>"))
  should.be_true(string.contains(body, "<pubDate>"))
}

pub fn unknown_api_path_keeps_json_error_contract_test() {
  let ctx = test_ctx()
  let req = testing.get("/api/does-not-exist", [])
  let resp = router.handle_request(req, ctx)

  should.equal(resp.status, 404)
  let body = testing.string_body(resp)
  should.be_true(string.contains(body, "unknown endpoint"))
  // Still JSON, like every other API error.
  let assert Ok(content_type) = response.get_header(resp, "content-type")
  should.be_true(string.contains(content_type, "application/json"))
}
