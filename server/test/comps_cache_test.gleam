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
import ingest/riot_match.{RiotMatchPayload, RiotParticipant, RiotUnit}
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

  let before = comps_total_games(ctx)
  should.equal(before, 12)

  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      ctx.conn,
      RiotMatchPayload("NA1_TEST_CACHE_1", "19.1", 100, 1100, [
        RiotParticipant("p1", 1, [RiotUnit("ezreal", 2, ["bt"], None)], []),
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

pub fn comps_cache_distinguishes_public_scope_from_local_fallback_test() {
  let ctx = ctx_with_seed()
  should.equal(total_games_for(ctx, "scope=public_riot"), 20)
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 12)
  should.equal(total_games_for(ctx, "scope=public_riot"), 20)

  comps_cache.reset()
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 12)
  should.equal(total_games_for(ctx, "scope=public_riot"), 20)
  should.equal(total_games_for(ctx, "scope=PUBLIC_RIOT"), 12)
}

pub fn comps_cache_distinguishes_rank_filter_and_exact_patch_test() {
  let ctx = ctx_with_seed()
  let assert Ok(Nil) =
    sqlight.exec("UPDATE matches SET patch = '19.1a', rank_tier = 0", ctx.conn)

  should.equal(total_games_for(ctx, "scope=public_riot&rank=MASTER_PLUS"), 20)
  should.equal(total_games_for(ctx, "scope=public_riot&rank=master_plus"), 0)
  should.equal(total_games_for(ctx, "scope=public_riot&patch=19.1A"), 0)
  should.equal(total_games_for(ctx, "scope=public_riot&patch=19.1a"), 20)
}
