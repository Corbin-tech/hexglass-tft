//// Aggregates and lookups count only what the active profile may see: its
//// own local rows and the rows of groups it belongs to (T-130 / T-133).

import db/explorer_sql
import db/group_store
import db/identity_store
import db/migrate
import db/player_profile_sql
import gleam/list
import gleam/option.{None}
import gleeunit/should
import hexglass/domain
import sqlight

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  // One local match for the default profile, one group match in group g1.
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('L1', 'p1', '19.1', 0, 1, 'local_personal', 10);
       INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, group_id)
         VALUES ('G1', 'p1', '19.1', 0, 3, 'group_synced', 20, 'g1');
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
         VALUES ('L1', 'p1', 'TFT19_Ahri', 2, 0), ('G1', 'p1', 'TFT19_Ahri', 2, 0);",
      conn,
    )
  let assert Ok(Nil) = group_store.join_active_profile(conn, "g1", 1, 0)
  conn
}

fn games(conn, scope: domain.DataScope) -> Int {
  let assert Ok(resp) =
    explorer_sql.execute_for_mode(
      conn,
      domain.ExplorerQuery(
        patch: None,
        rank_floor: domain.AllRanks,
        scope:,
        filters: [],
        pivot: domain.ByUnit,
        min_sample: 1,
        sort_by: domain.SortByAvgPlace,
      ),
      domain.AllModes,
    )
  resp.baseline_games
}

pub fn a_second_profile_sees_no_local_or_group_rows_test() {
  let conn = db()
  games(conn, domain.LocalPersonal) |> should.equal(1)
  games(conn, domain.GroupSynced) |> should.equal(1)

  let assert Ok(Nil) =
    identity_store.create_profile(conn, "second", "Second", 1)
  let assert Ok(Nil) = identity_store.activate(conn, "second")
  games(conn, domain.LocalPersonal) |> should.equal(0)
  games(conn, domain.GroupSynced) |> should.equal(0)

  // Joining the group shows its rows; leaving hides them again.
  let assert Ok(Nil) = group_store.join_active_profile(conn, "g1", 1, 2)
  games(conn, domain.GroupSynced) |> should.equal(1)
  let assert Ok(Nil) = group_store.leave_group(conn, "second", "g1")
  games(conn, domain.GroupSynced) |> should.equal(0)
}

pub fn lookups_show_group_rows_only_for_member_groups_test() {
  let conn = db()
  let ids = fn() {
    let assert Ok(resp) =
      player_profile_sql.fetch_player_profile(
        conn,
        "P#NA1",
        "NA1",
        fn(_, _, _) { Ok("p1") },
        fn(_, _) { Error(Nil) },
      )
    list.map(resp.matches, fn(m) { m.match_id })
  }
  // Not a connected account, but a member of g1: the group row shows.
  ids() |> should.equal(["G1"])
  let assert Ok(Nil) = group_store.leave_group(conn, "local", "g1")
  ids() |> should.equal([])
}

// Group rows from before groups were tracked stay visible to the default
// profile through the 'legacy' group (v6).
pub fn legacy_group_rows_stay_with_the_default_profile_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = sqlight.exec(migrate.schema_sql, conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('OLD', 'grp_x', '19.1', 0, 2, 'group_synced', 5)",
      conn,
    )
  let assert Ok(Nil) = migrate.up(conn)
  games(conn, domain.GroupSynced) |> should.equal(1)
}
