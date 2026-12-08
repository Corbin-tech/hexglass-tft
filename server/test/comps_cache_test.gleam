import config
import db/comps_cache
import db/migrate
import db/seed
import gleam/json
import gleam/option.{None}
import gleeunit/should
import hexglass/codec
import hexglass/domain.{AllRanks, LocalPersonal}
import http_testing as testing
import ingest/riot_match.{RiotMatchPayload, RiotUnit}
import sqlight
import web/handlers.{type Context, Context}
import web/router

fn ctx_with_seed() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  Context(conn: conn, local_puuid: "local_player", config: config.local())
}

fn comps_total_games(ctx: Context) -> Int {
  total_games_for(ctx, "scope=local_personal")
}

fn total_games_for(ctx: Context, query: String) -> Int {
  let req = testing.get("/api/comps?" <> query, [])
  let resp = router.handle_request(req, ctx)
  should.equal(resp.status, 200)
  let assert Ok(decoded) =
    json.parse(testing.string_body(resp), codec.comps_response_decoder())
  decoded.total_games
}

/// The /api/comps payload is memoized, so the regression this guards against
/// is a stale cache: after a write (which bumps the generation), the next
/// request must reflect the new ledger, not the cached one. The real match
/// also hides the demo rows (T-093), so the total drops from 12 to 1.
pub fn comps_cache_invalidates_after_write_test() {
  let ctx = ctx_with_seed()

  // Demo seed rows never count toward curated comp stats.
  let before = comps_total_games(ctx)
  should.equal(before, 0)

  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      ctx.conn,
      RiotMatchPayload("NA1_TEST_CACHE_1", "19.1", 100, 1100, [
        riot_match.RiotParticipant(
          "p1",
          1,
          [RiotUnit("ezreal", 2, ["bt"], None)],
          [],
          riot_match.unknown_participant_stats(),
        ),
      ]),
      "p1",
      AllRanks,
      LocalPersonal,
    )

  let after = comps_total_games(ctx)
  should.equal(after, 1)

  // A second read with no writes in between stays stable (cache hit).
  should.equal(comps_total_games(ctx), 1)
}

fn ctx_with_live_matches() -> Context {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id, is_demo) VALUES
         ('CACHE_PUBLIC_1', 'p1', '19.1a', 0, 1, 'public_riot', 100, 1100, 0),
         ('CACHE_PUBLIC_2', 'p1', '19.1a', 0, 2, 'public_riot', 200, 1100, 0),
         ('CACHE_LOCAL_1', 'local_player', '19.1a', 0, 3, 'local_personal', 300, 1100, 0);",
      conn,
    )
  comps_cache.bump()
  Context(conn: conn, local_puuid: "local_player", config: config.local())
}

pub fn comps_cache_distinguishes_public_scope_from_local_fallback_test() {
  let ctx = ctx_with_live_matches()
  should.equal(total_games_for(ctx, "scope=public_riot"), 2)
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 1)
  should.equal(total_games_for(ctx, "scope=public_riot"), 2)

  comps_cache.reset()
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 1)
  should.equal(total_games_for(ctx, "scope=public_riot"), 2)
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 1)
}

pub fn comps_cache_distinguishes_rank_filter_and_exact_patch_test() {
  let ctx = ctx_with_live_matches()

  should.equal(total_games_for(ctx, "scope=public_riot&rank=MASTER_PLUS"), 2)
  should.equal(total_games_for(ctx, "scope=public_riot&rank=master_plus"), 0)
  should.equal(total_games_for(ctx, "scope=public_riot&patch=19.1A"), 0)
  should.equal(total_games_for(ctx, "scope=public_riot&patch=19.1a"), 2)
}
