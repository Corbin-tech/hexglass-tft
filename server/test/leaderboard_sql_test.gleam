//// T-091: the ladder comes from Riot (cached), never from invented players.

import db/leaderboard_sql.{ApexEntry}
import db/migrate
import gleam/int
import gleam/list
import gleam/string
import gleeunit/should
import sqlight

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn apex(n: Int) -> List(leaderboard_sql.ApexEntry) {
  int.range(from: 1, to: n + 1, with: [], run: fn(acc, i) {
    [ApexEntry("p" <> int.to_string(i), "CHALLENGER", 2000 - i, 60, 40), ..acc]
  })
}

fn names(puuid, _platform) {
  Ok(#("Name_" <> puuid, "NA1"))
}

fn failing(_platform) {
  Error(Nil)
}

pub fn no_key_gives_placeholder_demo_roster_test() {
  let assert Ok(resp) =
    leaderboard_sql.list_leaderboard(db(), "ALL", 1000, failing, names)
  resp.source |> should.equal("demo")
  list.length(resp.entries) |> should.equal(100)
  list.all(resp.entries, fn(e) {
    string.starts_with(e.game_name, "Demo Player ") && e.avg_place == 0.0
  })
  |> should.be_true
}

pub fn live_ladder_sorts_by_lp_and_uses_real_games_test() {
  let fetch = fn(_p) { Ok(apex(3)) }
  let assert Ok(resp) =
    leaderboard_sql.list_leaderboard(db(), "NA1", 1000, fetch, names)
  resp.source |> should.equal("riot")
  let assert [first, ..] = resp.entries
  first.rank |> should.equal(1)
  first.game_name |> should.equal("Name_p1")
  first.games |> should.equal(100)
  // No ledger games for this player: rates are unknown, not invented.
  first.avg_place |> should.equal(0.0)
}

pub fn cache_serves_within_ttl_and_refetches_after_test() {
  let conn = db()
  let assert Ok(_) =
    leaderboard_sql.list_leaderboard(
      conn,
      "KR",
      1000,
      fn(_) { Ok(apex(2)) },
      names,
    )
  // Within the TTL a failing fetch is never called: the cache answers.
  let assert Ok(cached) =
    leaderboard_sql.list_leaderboard(conn, "KR", 1500, failing, names)
  list.length(cached.entries) |> should.equal(2)
  // After the TTL a fresh fetch replaces the snapshot.
  let assert Ok(fresh) =
    leaderboard_sql.list_leaderboard(
      conn,
      "KR",
      1000 + leaderboard_sql.ttl_secs + 1,
      fn(_) { Ok(apex(5)) },
      names,
    )
  list.length(fresh.entries) |> should.equal(5)
}

pub fn names_resolve_progressively_test() {
  let conn = db()
  let fetch = fn(_p) { Ok(apex(30)) }
  let assert Ok(first) =
    leaderboard_sql.list_leaderboard(conn, "NA1", 1000, fetch, names)
  list.count(first.entries, fn(e) { e.game_name == "—" })
  |> should.equal(30 - leaderboard_sql.names_per_request)
  let assert Ok(second) =
    leaderboard_sql.list_leaderboard(conn, "NA1", 1001, fetch, names)
  list.count(second.entries, fn(e) { e.game_name == "—" }) |> should.equal(0)
}

pub fn rates_come_from_real_ledger_rows_only_test() {
  let conn = db()
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, is_demo)
       VALUES ('R1', 'p1', '19.1', 0, 2, 'public_riot', 1, 0),
              ('R2', 'p1', '19.1', 0, 4, 'public_riot', 2, 0),
              ('D1', 'p1', '19.1', 0, 8, 'public_riot', 3, 1);",
      conn,
    )
  let assert Ok(resp) =
    leaderboard_sql.list_leaderboard(
      conn,
      "NA1",
      1000,
      fn(_) { Ok(apex(1)) },
      names,
    )
  let assert [e] = resp.entries
  e.avg_place |> should.equal(3.0)
  e.top4_rate |> should.equal(100.0)
}
