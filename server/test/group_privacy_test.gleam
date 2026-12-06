//// T-133: study-group privacy. Keyed per-group member ids, no identities on
//// the wire, secret versions, tamper and replay protection, retirement.

import config
import db/group_store.{ImportReport}
import db/migrate
import gleam/dynamic/decode
import gleam/json
import gleam/string
import gleeunit/should
import hexglass/codec
import http_testing as testing
import sqlight
import sync/group_sync.{AnonymizedMatch, SyncedUnit}
import sync/signed_sync
import web/handlers.{Context}
import web/router

const secret = "group-secret-v1"

const secret_v2 = "group-secret-v2"

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn game(id: String) -> group_sync.AnonymizedMatch {
  AnonymizedMatch(
    match_id: id,
    anon_player_hash: "",
    patch: "19.1",
    rank_tier: 0,
    placement: 2,
    played_at: 10,
    units: [SyncedUnit("TFT19_Ahri", 2, ["TFT_Item_SpearOfShojin"])],
    traits: [],
    augments: [],
  )
}

fn v1_only(v) {
  case v {
    1 -> Ok(secret)
    _ -> Error(Nil)
  }
}

fn count(conn, sql) -> Int {
  let assert Ok([n]) =
    sqlight.query(
      sql,
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  n
}

pub fn member_ids_are_keyed_per_group_test() {
  let a = signed_sync.member_id(secret, "GRP-A", "puuid-1")
  let b = signed_sync.member_id(secret, "GRP-B", "puuid-1")
  // Same player, different groups: unlinkable ids.
  { a != b } |> should.be_true
  // Stable within a group, and never the PUUID itself.
  signed_sync.member_id(secret, "GRP-A", "puuid-1") |> should.equal(a)
  string.contains(a, "puuid") |> should.be_false
  string.length(a) |> should.equal(34)
}

pub fn exported_bundle_carries_no_identity_test() {
  let sender = db()
  let assert Ok(env) =
    group_store.export_bundle(
      sender,
      "GRP-A",
      secret,
      1,
      "secret-puuid-xyz",
      [game("M1")],
      100,
    )
  string.contains(env.ndjson_payload, "secret-puuid-xyz") |> should.be_false
  group_store.find_identity_key(env.ndjson_payload) |> should.equal(Error(Nil))
  signed_sync.verify_envelope(secret, env) |> should.be_true

  let receiver = db()
  let assert Ok(ImportReport(inserted: 1, duplicate: False, retired: False, ..)) =
    group_store.import_bundle(receiver, env, v1_only, 1, 100)
  count(
    receiver,
    "SELECT COUNT(*) FROM matches WHERE source_scope = 'group_synced' AND group_id = 'GRP-A'",
  )
  |> should.equal(1)
  count(receiver, "SELECT COUNT(*) FROM group_members") |> should.equal(1)
  // Importing the same bundle again is a no-op (replay).
  let assert Ok(ImportReport(inserted: 0, duplicate: True, ..)) =
    group_store.import_bundle(receiver, env, v1_only, 1, 101)
  Nil
}

pub fn tampered_bundle_is_rejected_test() {
  let assert Ok(env) =
    group_store.export_bundle(db(), "GRP-A", secret, 1, "p1", [game("M1")], 100)
  let tampered =
    signed_sync.SignedEnvelope(
      ..env,
      ndjson_payload: string.replace(
        env.ndjson_payload,
        "\"placement\":2",
        "\"placement\":1",
      ),
    )
  group_store.import_bundle(db(), tampered, v1_only, 1, 100)
  |> should.equal(Error(group_store.TamperedBundle))
}

pub fn wrong_secret_version_is_rejected_test() {
  // Signed with a rotated secret (version 2) that this install lacks.
  let assert Ok(env) =
    group_store.export_bundle(
      db(),
      "GRP-A",
      secret_v2,
      2,
      "p1",
      [game("M1")],
      100,
    )
  group_store.import_bundle(db(), env, v1_only, 1, 100)
  |> should.equal(Error(group_store.WrongSecretVersion(1, 2)))
}

pub fn bundle_with_raw_puuid_field_is_refused_test() {
  let payload = "{\"match_id\":\"M1\",\"puuid\":\"real-puuid\",\"placement\":1}"
  let env = signed_sync.sign_ndjson("GRP-A", secret, payload)
  group_store.import_bundle(db(), env, v1_only, 1, 100)
  |> should.equal(Error(group_store.RawIdentityField("puuid")))
  let with_name =
    signed_sync.sign_ndjson("GRP-A", secret, "{\"game_name\":\"Hex\"}")
  group_store.import_bundle(db(), with_name, v1_only, 1, 100)
  |> should.equal(Error(group_store.RawIdentityField("game_name")))
}

pub fn bundles_must_follow_the_senders_chain_test() {
  let sender = db()
  let receiver = db()
  let assert Ok(first) =
    group_store.export_bundle(
      sender,
      "GRP-A",
      secret,
      1,
      "p1",
      [game("M1")],
      100,
    )
  let assert Ok(second) =
    group_store.export_bundle(
      sender,
      "GRP-A",
      secret,
      1,
      "p1",
      [game("M2")],
      200,
    )
  let assert Ok(third) =
    group_store.export_bundle(
      sender,
      "GRP-A",
      secret,
      1,
      "p1",
      [game("M3")],
      300,
    )
  let assert Ok(_) = group_store.import_bundle(receiver, first, v1_only, 1, 100)
  // Skipping the second bundle breaks the chain.
  group_store.import_bundle(receiver, third, v1_only, 1, 300)
  |> should.equal(Error(group_store.OutOfOrder))
  let assert Ok(_) =
    group_store.import_bundle(receiver, second, v1_only, 1, 200)
  let assert Ok(ImportReport(inserted: 1, ..)) =
    group_store.import_bundle(receiver, third, v1_only, 1, 300)
  Nil
}

// Members are isolated: retiring one deletes only that member's rows in
// that group and blocks their future bundles; other members are untouched.
pub fn retired_member_is_removed_and_never_reimported_test() {
  let receiver = db()
  let assert Ok(alice) =
    group_store.export_bundle(
      db(),
      "GRP-A",
      secret,
      1,
      "alice",
      [game("A1")],
      100,
    )
  let assert Ok(bob) =
    group_store.export_bundle(
      db(),
      "GRP-A",
      secret,
      1,
      "bob",
      [game("B1")],
      100,
    )
  let assert Ok(_) = group_store.import_bundle(receiver, alice, v1_only, 1, 100)
  let assert Ok(_) = group_store.import_bundle(receiver, bob, v1_only, 1, 100)
  count(receiver, "SELECT COUNT(*) FROM matches") |> should.equal(2)

  let alice_id = signed_sync.member_id(secret, "GRP-A", "alice")
  let ctx = Context(conn: receiver, local_puuid: "", config: config.local())
  let cached_count = fn() {
    let resp =
      router.handle_request(
        testing.get("/api/comps?scope=group_synced", []),
        ctx,
      )
    resp.status |> should.equal(200)
    let assert Ok(comps) =
      json.parse(testing.string_body(resp), codec.comps_response_decoder())
    comps.total_games
  }
  cached_count() |> should.equal(2)
  let assert Ok(Nil) =
    group_store.retire_member(receiver, "GRP-A", alice_id, 150)
  cached_count() |> should.equal(1)
  count(receiver, "SELECT COUNT(*) FROM matches") |> should.equal(1)
  count(receiver, "SELECT COUNT(*) FROM match_units WHERE match_id = 'A1'")
  |> should.equal(0)
  count(receiver, "SELECT COUNT(*) FROM matches WHERE match_id = 'B1'")
  |> should.equal(1)

  // Alice's next bundle is accepted as a chain link but adds nothing.
  let alice_db = db()
  let assert Ok(_) =
    group_store.export_bundle(
      alice_db,
      "GRP-A",
      secret,
      1,
      "alice",
      [game("A1")],
      100,
    )
  let assert Ok(alice_next) =
    group_store.export_bundle(
      alice_db,
      "GRP-A",
      secret,
      1,
      "alice",
      [game("A2")],
      200,
    )
  let assert Ok(ImportReport(inserted: 0, retired: True, ..)) =
    group_store.import_bundle(receiver, alice_next, v1_only, 1, 200)
  count(receiver, "SELECT COUNT(*) FROM matches") |> should.equal(1)
}

pub fn failed_bundle_record_rolls_back_imported_matches_and_membership_test() {
  let receiver = db()
  let assert Ok(bundle) =
    group_store.export_bundle(
      db(),
      "GRP-A",
      secret,
      1,
      "alice",
      [game("A1")],
      100,
    )
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_bundle BEFORE INSERT ON group_bundles
     BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      receiver,
    )
  group_store.import_bundle(receiver, bundle, v1_only, 1, 100)
  |> should.equal(Error(group_store.StoreFailed))
  count(receiver, "SELECT COUNT(*) FROM matches") |> should.equal(0)
  count(receiver, "SELECT COUNT(*) FROM group_members") |> should.equal(0)
  count(receiver, "SELECT COUNT(*) FROM groups") |> should.equal(0)

  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER reject_bundle", receiver)
  let assert Ok(ImportReport(inserted: 1, ..)) =
    group_store.import_bundle(receiver, bundle, v1_only, 1, 100)
  Nil
}

pub fn legacy_v1_bundles_have_a_transition_window_test() {
  let payload =
    group_sync.export_ndjson([
      AnonymizedMatch(..game("L1"), anon_player_hash: "grp_legacy"),
    ])
  let env = signed_sync.sign_ndjson("GRP-A", secret, payload)
  let assert Ok(ImportReport(inserted: 1, ..)) =
    group_store.import_bundle(
      db(),
      env,
      v1_only,
      1,
      group_store.legacy_v1_until,
    )
  group_store.import_bundle(
    db(),
    env,
    v1_only,
    1,
    group_store.legacy_v1_until + 1,
  )
  |> should.equal(Error(group_store.LegacyWindowClosed))
}
