//// T-130: the `user_version` migration ladder, local profiles and connected
//// accounts.

import db/identity_store.{ConnectedAccount}
import db/migrate
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain
import sqlight

fn count(conn, sql: String) -> Int {
  let assert Ok([n]) =
    sqlight.query(
      sql,
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  n
}

fn account(profile_id, puuid, method, verified_at) {
  ConnectedAccount(
    profile_id:,
    puuid:,
    route: "americas",
    platform: "NA1",
    game_name: "Name",
    tag_line: "NA1",
    last_resolved_at: Some(100),
    verification_method: method,
    verified_at:,
  )
}

pub fn fresh_database_migrates_to_latest_version_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  migrate.user_version(conn) |> should.equal(Ok(migrate.schema_version))
  let assert Ok(profile) = identity_store.active_profile(conn)
  profile.id |> should.equal(identity_store.default_profile_id)
  // Running again is a no-op.
  let assert Ok(Nil) = migrate.up(conn)
  count(conn, "SELECT COUNT(*) FROM profiles") |> should.equal(1)
}

// A database from before the ladder (user_version 0) with a local player,
// a bookmark, a staged session and local + public matches upgrades in place.
pub fn v0_database_upgrades_and_backfills_owners_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = sqlight.exec(migrate.schema_sql, conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO local_profile (id, puuid, game_name, tag_line, region, updated_at)
         VALUES (1, 'me', 'Me', 'NA1', 'NA1', 500);
       INSERT INTO bookmarks (id, label, follow_live_patch, query_json, created_at)
         VALUES ('b1', 'Old', 0, '{}', 1);
       INSERT INTO local_augment_sessions (session_id, puuid, matched_match_id, started_at)
         VALUES ('s1', 'me', NULL, 1);
       INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('L1', 'me', '19.1', 0, 2, 'local_personal', 1),
                ('P1', 'me', '19.1', 0, 3, 'public_riot', 1);",
      conn,
    )
  migrate.user_version(conn) |> should.equal(Ok(0))

  let assert Ok(Nil) = migrate.up(conn)
  migrate.user_version(conn) |> should.equal(Ok(migrate.schema_version))
  let assert Ok([me]) = identity_store.accounts(conn, "local")
  me.puuid |> should.equal("me")
  me.verification_method |> should.equal(domain.VerifiedByDevKey)
  me.verified_at |> should.equal(Some(500))
  identity_store.unlocks_private(me) |> should.be_true
  count(conn, "SELECT COUNT(*) FROM bookmarks WHERE owner_profile_id = 'local'")
  |> should.equal(1)
  count(
    conn,
    "SELECT COUNT(*) FROM local_augment_sessions WHERE owner_profile_id = 'local'",
  )
  |> should.equal(1)
  count(
    conn,
    "SELECT COUNT(*) FROM matches WHERE match_id = 'L1' AND owner_profile_id = 'local'",
  )
  |> should.equal(1)
  count(
    conn,
    "SELECT COUNT(*) FROM matches WHERE match_id = 'P1' AND owner_profile_id IS NULL",
  )
  |> should.equal(1)
}

// v7 drops the icon challenge. An icon-verified account from v6 stays
// verified as a Riot-resolved account.
pub fn v7_keeps_icon_verified_accounts_verified_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "PRAGMA user_version = 6;
       CREATE TABLE icon_challenges (profile_id TEXT, puuid TEXT);
       INSERT INTO connected_accounts (profile_id, puuid, route, platform,
         verification_method, verified_at)
         VALUES ('local', 'p-icon', 'americas', 'NA1', 'icon_challenge', 5);",
      conn,
    )
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok([a]) = identity_store.accounts(conn, "local")
  a.verification_method |> should.equal(domain.VerifiedByDevKey)
  identity_store.unlocks_private(a) |> should.be_true
  count(
    conn,
    "SELECT COUNT(*) FROM sqlite_master WHERE name = 'icon_challenges'",
  )
  |> should.equal(0)
}

pub fn newer_database_is_refused_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) = sqlight.exec("PRAGMA user_version = 99", conn)
  migrate.up(conn) |> should.be_error
}

pub fn exactly_one_profile_is_active_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    identity_store.create_profile(conn, "second", "Second", 2)
  let assert Ok(Nil) = identity_store.activate(conn, "second")
  let assert Ok(active) = identity_store.active_profile(conn)
  active.id |> should.equal("second")
  count(conn, "SELECT COUNT(*) FROM profiles WHERE is_active = 1")
  |> should.equal(1)
  // An unknown profile changes nothing.
  identity_store.activate(conn, "nope") |> should.be_error
  let assert Ok(still) = identity_store.active_profile(conn)
  still.id |> should.equal("second")
}

pub fn manual_claims_never_unlock_private_data_test() {
  identity_store.unlocks_private(account(
    "local",
    "x",
    domain.ManualClaim,
    Some(1),
  ))
  |> should.be_false
  identity_store.unlocks_private(account(
    "local",
    "x",
    domain.VerifiedByLcu,
    None,
  ))
  |> should.be_false
  identity_store.unlocks_private(account(
    "local",
    "x",
    domain.VerifiedByLcu,
    Some(1),
  ))
  |> should.be_true
}

pub fn forget_puuid_drops_every_association_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      account("local", "gone", domain.VerifiedByDevKey, Some(1)),
    )
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO riot_names (puuid, game_name, tag_line, fetched_at) VALUES ('gone', 'G', 'NA1', 1)",
      conn,
    )
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_forget BEFORE DELETE ON riot_names
     BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      conn,
    )
  let assert Error(_) = identity_store.forget_puuid(conn, "gone")
  let assert Ok([_]) = identity_store.accounts(conn, "local")
  count(conn, "SELECT COUNT(*) FROM riot_names") |> should.equal(1)
  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER reject_forget", conn)
  let assert Ok(Nil) = identity_store.forget_puuid(conn, "gone")
  identity_store.accounts(conn, "local") |> should.equal(Ok([]))
  count(conn, "SELECT COUNT(*) FROM riot_names") |> should.equal(0)
}

pub fn riot_id_display_cache_has_a_ttl_test() {
  let a = account("local", "x", domain.VerifiedByDevKey, Some(1))
  identity_store.display_cache_stale(a, 150, 100) |> should.be_false
  identity_store.display_cache_stale(a, 300, 100) |> should.be_true
  identity_store.display_cache_stale(
    ConnectedAccount(..a, last_resolved_at: None),
    0,
    100,
  )
  |> should.be_true
}

pub fn rtbf_name_detection_test() {
  identity_store.is_rtbf_name("rtbf(12345)") |> should.be_true
  identity_store.is_rtbf_name("  RTBF(abc) ") |> should.be_true
  identity_store.is_rtbf_name("HexPlayer") |> should.be_false
}

pub fn refresh_stale_accounts_updates_renamed_and_skips_fresh_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  // Stale account (last_resolved_at = 100) and fresh account (last_resolved_at = 5000).
  let stale = account("local", "p-stale", domain.VerifiedByLcu, Some(50))
  let fresh =
    ConnectedAccount(
      ..account("local", "p-fresh", domain.VerifiedByDevKey, Some(5000)),
      last_resolved_at: Some(5000),
    )
  let assert Ok(Nil) = identity_store.connect_account(conn, stale)
  let assert Ok(Nil) = identity_store.connect_account(conn, fresh)

  let lookup = fn(_platform, puuid) {
    case puuid {
      "p-stale" -> Ok(#("NewName", "TAG2"))
      _ -> panic as "fresh account should not be refreshed"
    }
  }
  let assert Ok(1) =
    identity_store.refresh_stale_accounts(conn, 5200, 1000, lookup)

  let assert Ok(accts) = identity_store.accounts(conn, "local")
  let assert Ok(updated) = list.find(accts, fn(a) { a.puuid == "p-stale" })
  updated.game_name |> should.equal("NewName")
  updated.tag_line |> should.equal("TAG2")
  updated.last_resolved_at |> should.equal(Some(5200))
  // Verification metadata is preserved.
  updated.verification_method |> should.equal(domain.VerifiedByLcu)
  updated.verified_at |> should.equal(Some(50))
}

pub fn refresh_stale_accounts_forgets_rtbf_and_keeps_cache_on_error_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      account("local", "p-rtbf", domain.VerifiedByDevKey, Some(10)),
    )
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      account("local", "p-offline", domain.VerifiedByDevKey, Some(10)),
    )

  let lookup = fn(_platform, puuid) {
    case puuid {
      "p-rtbf" -> Ok(#("rtbf(42)", "NA1"))
      _ -> Error(Nil)
    }
  }
  let assert Ok(1) =
    identity_store.refresh_stale_accounts(conn, 5000, 100, lookup)

  let assert Ok([remaining]) = identity_store.accounts(conn, "local")
  remaining.puuid |> should.equal("p-offline")
  remaining.game_name |> should.equal("Name")
}

pub fn refresh_stale_accounts_keeps_cached_tag_when_riot_omits_it_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      account("local", "p-notag", domain.VerifiedByDevKey, Some(10)),
    )
  let assert Ok(1) =
    identity_store.refresh_stale_accounts(conn, 5000, 100, fn(_, _) {
      Ok(#("Renamed", "  "))
    })
  let assert Ok([acct]) = identity_store.accounts(conn, "local")
  acct.game_name |> should.equal("Renamed")
  acct.tag_line |> should.equal("NA1")
}

pub fn identity_payload_hides_puuids_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      account("local", "secret-puuid", domain.ManualClaim, None),
    )
  let assert Ok(identity) = identity_store.local_identity(conn)
  let assert [a] = identity.accounts
  a.unlocks_private |> should.be_false
  a.verification_method |> should.equal(domain.ManualClaim)
  list.length(identity.accounts) |> should.equal(1)
}

// The database itself keeps owners straight: a new local row belongs to the
// active profile, and a public row can never carry an owner.
pub fn match_owner_triggers_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('L9', 'me', '19.1', 0, 1, 'local_personal', 1)",
      conn,
    )
  count(
    conn,
    "SELECT COUNT(*) FROM matches WHERE match_id = 'L9' AND owner_profile_id = 'local'",
  )
  |> should.equal(1)
  sqlight.exec(
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, owner_profile_id)
       VALUES ('P9', 'me', '19.1', 0, 1, 'public_riot', 1, 'local')",
    conn,
  )
  |> should.be_error
}
