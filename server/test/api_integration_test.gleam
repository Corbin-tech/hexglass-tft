import db/migrate
import db/seed
import gleam/string
import gleeunit/should
import ingest/cdragon_http
import ingest/riot_http.{
  Americas, Asia, Europe, Euw1, Kr, Na1, NotFound, Oc1, RateLimited, Sea,
  Unauthorized,
}
import sqlight
import web/handlers.{Context}
import web/router
import wisp/testing

pub fn riot_region_routing_and_urls_test() {
  riot_http.platform_to_region(Na1) |> should.equal(Americas)
  riot_http.platform_to_region(Euw1) |> should.equal(Europe)
  riot_http.platform_to_region(Kr) |> should.equal(Asia)
  riot_http.platform_to_region(Oc1) |> should.equal(Sea)

  riot_http.platform_from_string("EUW") |> should.equal(Euw1)
  riot_http.platform_from_string("kr") |> should.equal(Kr)

  let account_url =
    riot_http.account_by_riot_id_url(Americas, "Player One", "NA1")
  string.starts_with(account_url, "https://americas.") |> should.be_true
  string.ends_with(
    account_url,
    "/riot/account/v1/accounts/by-riot-id/Player%20One/NA1",
  )
  |> should.be_true

  let ids_url = riot_http.match_ids_by_puuid_url(Europe, "puuid_123", 25)
  string.starts_with(ids_url, "https://europe.") |> should.be_true
  string.ends_with(
    ids_url,
    "/tft/match/v1/matches/by-puuid/puuid_123/ids?start=0&count=25",
  )
  |> should.be_true

  let chal_url = riot_http.challenger_league_url(Na1)
  string.starts_with(chal_url, "https://na1.") |> should.be_true
  string.ends_with(chal_url, "/tft/league/v1/challenger?queue=RANKED_TFT")
  |> should.be_true

  cdragon_http.catalog_url("en_us")
  |> should.equal(
    "https://raw.communitydragon.org/latest/cdragon/tft/en_us.json",
  )
}

pub fn riot_http_status_and_retry_after_test() {
  riot_http.interpret_response(200, [], "{\"ok\":true}")
  |> should.equal(Ok("{\"ok\":true}"))

  riot_http.interpret_response(401, [], "")
  |> should.equal(Error(Unauthorized))

  riot_http.interpret_response(404, [], "")
  |> should.equal(Error(NotFound))

  riot_http.interpret_response(429, [#("Retry-After", "12")], "")
  |> should.equal(Error(RateLimited(12)))

  riot_http.interpret_response(429, [], "")
  |> should.equal(Error(RateLimited(2)))
}

pub fn status_endpoint_reports_health_and_cache_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let ctx = Context(conn: conn, local_puuid: "local_player")

  let resp = router.handle_request(testing.get("/api/status", []), ctx)
  resp.status |> should.equal(200)

  let body = testing.string_body(resp)
  string.contains(body, "\"active_patch\":\"19.1\"") |> should.be_true
  string.contains(body, "\"cdragon_cached\":true") |> should.be_true
  string.contains(body, "\"riot_api_configured\"") |> should.be_true
}
