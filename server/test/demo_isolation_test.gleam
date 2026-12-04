//// T-093: demo seed rows never mix with real rows in an aggregate.

import config
import db/explorer_sql
import db/migrate
import gleam/dynamic/decode
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByUnit, ExplorerQuery, LocalPersonal, SortByAvgPlace,
}
import http_testing as testing
import sqlight
import web/handlers.{Context}

fn fresh() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn insert(conn, id: String, placement: Int, is_demo: Int) {
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, is_demo)
       VALUES ('"
        <> id
        <> "', 'p', '19.1', 0, "
        <> string.inspect(placement)
        <> ", 'local_personal', 1, "
        <> string.inspect(is_demo)
        <> ");
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
       VALUES ('"
        <> id
        <> "', 'p', 'TFT19_Ahri', 2, 0);",
      conn,
    )
  Nil
}

fn baseline_games(conn) -> Int {
  let assert Ok(resp) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        patch: None,
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByUnit,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  resp.baseline_games
}

pub fn demo_rows_show_only_while_scope_has_no_real_rows_test() {
  let conn = fresh()
  insert(conn, "DEMO_1", 8, 1)
  insert(conn, "DEMO_2", 7, 1)
  baseline_games(conn) |> should.equal(2)
  insert(conn, "REAL_1", 1, 0)
  baseline_games(conn) |> should.equal(1)
}

pub fn status_reports_demo_data_test() {
  let conn = fresh()
  insert(conn, "DEMO_1", 8, 1)
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())
  handlers.handle_status(ctx)
  |> testing.string_body
  |> string.contains("\"demo_data\":true")
  |> should.be_true
}

pub fn legacy_db_gains_is_demo_column_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TABLE matches (match_id TEXT NOT NULL, puuid TEXT NOT NULL, patch TEXT NOT NULL,
         rank_tier INTEGER NOT NULL, placement INTEGER NOT NULL, source_scope TEXT NOT NULL,
         played_at INTEGER NOT NULL, PRIMARY KEY (match_id, puuid));
       INSERT INTO matches VALUES ('OLD', 'p', '19.1', 0, 3, 'local_personal', 1);",
      conn,
    )
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok([0]) =
    sqlight.query(
      "SELECT is_demo FROM matches WHERE match_id = 'OLD'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
}
