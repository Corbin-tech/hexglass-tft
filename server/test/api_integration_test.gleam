import config
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain
import http_testing as testing
import ingest/cdragon_http
import ingest/oce_crawler
import ingest/riot_http.{
  Americas, Asia, Europe, Euw1, Kr, Na1, NotFound, Oc1, RateLimited, Sea,
  Unauthorized,
}
import ingest/riot_match
import sqlight
import web/handlers.{Context}
import web/router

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
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())

  let resp = router.handle_request(testing.get("/api/status", []), ctx)
  resp.status |> should.equal(200)

  let body = testing.string_body(resp)
  string.contains(body, "\"active_patch\":\"19.1\"") |> should.be_true
  string.contains(body, "\"cdragon_cached\":true") |> should.be_true
  string.contains(body, "\"riot_api_configured\"") |> should.be_true
}

pub fn oce_live_crawler_decoders_and_idempotent_public_ingest_test() {
  // 1. Challenger league PUUID extraction (skips empty/missing puuid entries)
  let league_json =
    "{\"entries\":[{\"puuid\":\"oce_p1\"},{\"puuid\":\"\"},{\"summonerId\":\"no_puuid\"},{\"puuid\":\"oce_p2\"}]}"
  let assert Ok(puuids) = oce_crawler.decode_challenger_puuids(league_json)
  puuids |> should.equal(["oce_p1", "oce_p2"])

  // 2. Match ID list decoder
  let assert Ok(ids) =
    oce_crawler.decode_match_ids("[\"OC1_99001\",\"OC1_99002\"]")
  ids |> should.equal(["OC1_99001", "OC1_99002"])

  // 3. Official Riot Match-v1 JSON decode (OCE Set 19 Patch 19.1)
  let match_json =
    "{\"metadata\":{\"match_id\":\"OC1_99001\"},\"info\":{\"game_datetime\":1764600000000,\"game_version\":\"Version 19.1.543.2100 (Dec 01 2026)\",\"queue_id\":1100,\"tft_set_number\":19,\"participants\":[{\"puuid\":\"oce_p1\",\"placement\":1,\"units\":[{\"character_id\":\"TFT19_Ezreal\",\"tier\":3,\"itemNames\":[\"TFT_Item_SpearOfShojin\",\"TFT_Item_InfinityEdge\",\"TFT_Item_LastWhisper\"]}],\"traits\":[{\"name\":\"TFT19_Heartsteel\",\"tier_current\":3}]},{\"puuid\":\"oce_p2\",\"placement\":4,\"units\":[{\"character_id\":\"TFT19_Ahri\",\"tier\":2,\"itemNames\":[\"TFT_Item_BlueBuff\"]}],\"traits\":[{\"name\":\"TFT19_KDA\",\"tier_current\":3}]}]}}"
  let assert Ok(#(set_num, payload)) =
    riot_match.decode_riot_v1_match_json(match_json)
  set_num |> should.equal(19)
  payload.match_id |> should.equal("OC1_99001")
  payload.patch |> should.equal("19.1")
  payload.queue_id |> should.equal(1100)
  payload.game_end_unix |> should.equal(1_764_600_000)

  // 4. Idempotent public_riot ingestion + Riot TOS zero-augment invariant
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Some(first_added)) =
    oce_crawler.ingest_live_match(conn, #(set_num, payload), fn(_) {
      domain.Challenger
    })
  first_added |> should.equal(2)

  let assert Ok(second_added) =
    riot_match.ingest_public_match(conn, payload, fn(_) { domain.Challenger })
  second_added |> should.equal(0)

  let assert Ok([unit_count]) =
    sqlight.query(
      "SELECT COUNT(*) FROM match_units WHERE match_id = 'OC1_99001'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  unit_count |> should.equal(2)

  let assert Ok([aug_count]) =
    sqlight.query(
      "SELECT COUNT(*) FROM match_augments WHERE match_id = 'OC1_99001'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  aug_count |> should.equal(0)

  // 5. POST /api/sync/live?region=oc1 responds cleanly (503 when key unset)
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())
  let sync_resp =
    router.handle_request(
      testing.post("/api/sync/live?region=oc1", [], ""),
      ctx,
    )
  case riot_http.is_api_key_configured() {
    False -> {
      sync_resp.status |> should.equal(503)
      string.contains(testing.string_body(sync_resp), "HEXGLASS_RIOT_KEY")
      |> should.be_true
    }
    True ->
      { sync_resp.status == 200 || sync_resp.status == 429 } |> should.be_true
  }
}

pub fn riot_writers_only_persist_set19_matches_with_opaque_versions_test() {
  let raw =
    "{\"metadata\":{\"match_id\":\"SET_CHECK\"},\"info\":{\"game_datetime\":1800000000000,\"game_version\":\"TFT Unreal Version ?.?.?.?\",\"tft_set_number\":18,\"participants\":[{\"puuid\":\"p1\",\"placement\":2,\"units\":[],\"traits\":[]}]}}"
  let current =
    string.replace(raw, "\"tft_set_number\":18", "\"tft_set_number\":19")
  let patches = fn(conn, scope) {
    sqlight.query(
      "SELECT patch FROM matches WHERE source_scope = ?",
      on: conn,
      with: [sqlight.text(scope)],
      expecting: decode.at([0], decode.string),
    )
  }

  let assert Ok(public_db) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(public_db)
  let assert Ok(off_set) = riot_match.decode_riot_v1_match_json(raw)
  let assert Ok(on_set) = riot_match.decode_riot_v1_match_json(current)
  let rank = fn(_) { domain.AllRanks }
  oce_crawler.ingest_live_match(public_db, off_set, rank)
  |> should.equal(Ok(None))
  patches(public_db, "public_riot") |> should.equal(Ok([]))
  oce_crawler.ingest_live_match(public_db, on_set, rank)
  |> should.equal(Ok(Some(1)))
  patches(public_db, "public_riot")
  |> should.equal(Ok([domain.set19_active_patch]))

  let assert Ok(local_db) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(local_db)
  riot_match.reconcile_latest(local_db, "p1", fn(_) { Ok(raw) })
  |> should.equal(Ok(0))
  patches(local_db, "local_personal") |> should.equal(Ok([]))
  riot_match.reconcile_latest(local_db, "p1", fn(_) { Ok(current) })
  |> should.equal(Ok(0))
  patches(local_db, "local_personal")
  |> should.equal(Ok([domain.set19_active_patch]))
}

/// Category 2 audit polish item 5: bounded Retry-After backoff — the crawl
/// retries a 429'd request up to `max_rate_limit_retries` times with a capped
/// sleep instead of aborting the whole pull on the first rate-limit hit.
pub fn rate_limit_backoff_budget_test() {
  // Retry-After is clamped to [1s, 5s] so one sync request never hangs.
  oce_crawler.backoff_ms(0) |> should.equal(1000)
  oce_crawler.backoff_ms(3) |> should.equal(3000)
  oce_crawler.backoff_ms(30) |> should.equal(5000)

  // The 429 retry budget is crawl-wide and strictly bounded.
  oce_crawler.can_retry(0) |> should.be_true
  oce_crawler.can_retry(1) |> should.be_true
  oce_crawler.can_retry(2) |> should.be_false
}

pub fn day1_ladder_cascade_and_decoders_test() {
  let entries_url = riot_http.league_entries_url(Na1, "gold", "I", 1)
  string.ends_with(
    entries_url,
    "/tft/league/v1/entries/GOLD/I?queue=RANKED_TFT&page=1",
  )
  |> should.be_true

  let assert Ok(entry_puuids) =
    oce_crawler.decode_league_entries_puuids(
      "[{\"puuid\":\"p_gold_1\"},{\"puuid\":\"\"},{\"puuid\":\"p_gold_2\"}]",
    )
  entry_puuids |> should.equal(["p_gold_1", "p_gold_2"])

  let assert Ok(acct_puuid) =
    oce_crawler.decode_account_puuid(
      "{\"puuid\":\"acct_puuid_1\",\"gameName\":\"Corbin\",\"tagLine\":\"NA1\"}",
    )
  acct_puuid |> should.equal("acct_puuid_1")

  let assert [oce_crawler.ApexChallenger, ..] =
    oce_crawler.tier_cascade_order(None)
  let assert [oce_crawler.DivisionTier("GOLD", "I"), ..] =
    oce_crawler.tier_cascade_order(Some("gold"))
}
