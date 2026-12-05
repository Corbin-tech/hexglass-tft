//// T-130: scope-leak regression tests. A public lookup is never a login.

import db/augment_store
import db/bookmarks_store
import db/identity_store.{ConnectedAccount}
import db/migrate
import db/player_profile_sql
import db/scoped_queries
import gleam/bit_array
import gleam/dynamic
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain
import ingest/riot_match
import sqlight

@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, dynamic.Dynamic)

/// A local (private) and a public match for the same PUUID `p1`.
fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('LOCAL1', 'p1', '19.1', 0, 1, 'local_personal', 20),
                ('PUB1', 'p1', '19.1', 0, 5, 'public_riot', 10);",
      conn,
    )
  conn
}

fn connect(conn, profile_id, puuid, method, verified_at) {
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      ConnectedAccount(
        profile_id:,
        puuid:,
        route: "americas",
        platform: "NA1",
        game_name: "P",
        tag_line: "NA1",
        last_resolved_at: Some(1),
        verification_method: method,
        verified_at:,
      ),
    )
  Nil
}

fn lookup_ids(conn) -> List(String) {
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

pub fn lookup_of_unconnected_puuid_returns_no_local_rows_test() {
  let conn = db()
  // No connected account: public rows only.
  lookup_ids(conn) |> should.equal(["PUB1"])
  // A manual claim still does not unlock private rows.
  connect(conn, "local", "p1", domain.ManualClaim, None)
  lookup_ids(conn) |> should.equal(["PUB1"])
  // A verified connection does.
  connect(conn, "local", "p1", domain.VerifiedByDevKey, Some(5))
  lookup_ids(conn) |> should.equal(["LOCAL1", "PUB1"])
}

pub fn public_lookup_writes_only_ownerless_public_rows_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(bits) = read_file("test/fixtures/riot_v1_live_set19.json")
  let assert Ok(raw) = bit_array.to_string(bits)
  let assert Ok(#(_, payload)) = riot_match.decode_riot_v1_match_json(raw)
  let assert Ok(8) =
    riot_match.ingest_public_match(conn, payload, fn(_) { domain.AllRanks })
  let assert Ok([bad]) =
    sqlight.query(
      "SELECT COUNT(*) FROM matches
       WHERE source_scope <> 'public_riot' OR owner_profile_id IS NOT NULL",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  bad |> should.equal(0)
}

// A second profile sees none of the first profile's private data, even if
// it connects the same PUUID.
pub fn second_profile_is_isolated_test() {
  let conn = db()
  connect(conn, "local", "p1", domain.VerifiedByDevKey, Some(5))
  let assert Ok(first) = scoped_queries.active(conn)
  let bookmark =
    domain.SavedBookmark(
      id: "bm1",
      label: "Mine",
      follow_live_patch: False,
      query: domain.ExplorerQuery(
        patch: None,
        rank_floor: domain.AllRanks,
        scope: domain.LocalPersonal,
        filters: [],
        pivot: domain.ByUnit,
        min_sample: 1,
        sort_by: domain.SortByAvgPlace,
      ),
    )
  let assert Ok(Nil) = bookmarks_store.upsert_bookmark(conn, first, bookmark, 1)

  let assert Ok(Nil) =
    identity_store.create_profile(conn, "second", "Second", 2)
  let assert Ok(Nil) = identity_store.activate(conn, "second")
  let assert Ok(second) = scoped_queries.active(conn)
  bookmarks_store.list_bookmarks(conn, second) |> should.equal(Ok([]))
  // Overwriting or deleting the first profile's bookmark id does nothing.
  let assert Ok(Nil) =
    bookmarks_store.upsert_bookmark(
      conn,
      second,
      domain.SavedBookmark(..bookmark, label: "Stolen"),
      2,
    )
  let assert Ok(Nil) = bookmarks_store.delete_bookmark(conn, second, "bm1")
  connect(conn, "second", "p1", domain.VerifiedByDevKey, Some(6))
  lookup_ids(conn) |> should.equal(["PUB1"])

  let assert Ok(Nil) = identity_store.activate(conn, "local")
  let assert Ok(back) = scoped_queries.active(conn)
  let assert Ok([mine]) = bookmarks_store.list_bookmarks(conn, back)
  mine.label |> should.equal("Mine")
  lookup_ids(conn) |> should.equal(["LOCAL1", "PUB1"])
}

pub fn augment_sessions_are_isolated_by_active_profile_test() {
  let conn = db()
  let pick =
    domain.StagedAugmentPick(
      session_id: "sess-local",
      stage: domain.Stage21,
      picked_augment_id: "TFT19_Augment_A",
      offered_augment_ids: ["TFT19_Augment_A", "TFT19_Augment_B"],
      captured_at_unix: 1000,
    )
  let assert Ok(_) = augment_store.stage_pick(conn, "p1", pick)

  // A second profile cannot see or reconcile the first profile's open session.
  let assert Ok(Nil) =
    identity_store.create_profile(conn, "second", "Second", 2)
  let assert Ok(Nil) = identity_store.activate(conn, "second")
  augment_store.find_matching_open_sessions(conn, "p1", 2000)
  |> should.equal(Ok([]))

  // Switching back restores visibility of the first profile's open session.
  let assert Ok(Nil) = identity_store.activate(conn, "local")
  let assert Ok([open]) =
    augment_store.find_matching_open_sessions(conn, "p1", 2000)
  open.session_id |> should.equal("sess-local")
}
