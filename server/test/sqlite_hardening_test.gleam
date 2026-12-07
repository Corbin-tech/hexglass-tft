//// T-132: migrations with checksums, connection settings, the ATTACHed
//// cache database, backups and the integrity gate.

import db/migrate
import gleam/dynamic/decode
import gleam/int
import gleeunit/should
import sqlight

@external(erlang, "hexglass_fs_ffi", "ensure_dir")
fn ensure_dir(dir: String) -> Result(Nil, String)

@external(erlang, "hexglass_fs_ffi", "delete_file")
fn delete_file(path: String) -> Result(Nil, String)

@external(erlang, "erlang", "unique_integer")
fn unique_integer() -> Int

@external(erlang, "os", "system_time")
fn system_time() -> Int

/// A fresh folder per call and per run (the unique counter restarts with
/// each VM, so the time keeps runs apart).
fn tmp_dir() -> String {
  let dir =
    "build/test-tmp/t132-"
    <> int.to_string(system_time())
    <> "-"
    <> int.to_string(int.absolute_value(unique_integer()))
  let assert Ok(Nil) = ensure_dir(dir)
  dir
}

fn one_int(conn, sql: String) -> Int {
  let assert Ok([n]) =
    sqlight.query(
      sql,
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  n
}

pub fn connection_settings_are_applied_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.configure(conn)
  one_int(conn, "PRAGMA synchronous") |> should.equal(1)
  one_int(conn, "PRAGMA busy_timeout") |> should.equal(5000)
  one_int(conn, "PRAGMA cache_size") |> should.equal(-65_536)
  one_int(conn, "PRAGMA foreign_keys") |> should.equal(1)
}

pub fn migrations_record_checksums_and_detect_edits_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  one_int(conn, "SELECT COUNT(*) FROM schema_migrations")
  |> should.equal(migrate.schema_version)
  migrate.verify_checksums(conn) |> should.equal(Ok([]))
  let assert Ok(Nil) =
    sqlight.exec(
      "UPDATE schema_migrations SET checksum = 'edited' WHERE version = 2",
      conn,
    )
  migrate.verify_checksums(conn) |> should.equal(Ok([2]))
}

// The catalog cache lives in cache.db. Deleting that file loses nothing
// that matters: the table comes back empty and the user data is untouched.
pub fn deleted_cache_database_is_rebuilt_test() {
  let dir = tmp_dir()
  let main = dir <> "/hexglass.db"
  let cache = migrate.cache_path_for(main)
  let assert Ok(conn) = sqlight.open(main)
  let assert Ok(Nil) = migrate.attach_cache(conn, cache)
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO cdragon_meta (cache_key, etag, payload, updated_at) VALUES ('k', NULL, '{}', 1);
       INSERT INTO bookmarks (id, label, follow_live_patch, query_json, created_at, owner_profile_id)
         VALUES ('b', 'Keep', 0, '{}', 1, 'local');",
      conn,
    )
  one_int(conn, "SELECT COUNT(*) FROM cache.cdragon_meta") |> should.equal(1)
  let assert Ok(Nil) = sqlight.close(conn)

  let assert Ok(Nil) = delete_file(cache)
  let assert Ok(again) = sqlight.open(main)
  let assert Ok(Nil) = migrate.attach_cache(again, cache)
  let assert Ok(Nil) = migrate.up(again)
  one_int(again, "SELECT COUNT(*) FROM cdragon_meta") |> should.equal(0)
  one_int(again, "SELECT COUNT(*) FROM bookmarks") |> should.equal(1)
  migrate.integrity_ok(again) |> should.equal(Ok(Nil))
}

pub fn backup_snapshot_passes_quick_check_test() {
  let dir = tmp_dir()
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('M1', 'p', '19.1', 0, 1, 'public_riot', 1)",
      conn,
    )
  let assert Ok(path) = migrate.take_backup(conn, dir <> "/backups", 1000)
  let assert Ok(snapshot) = sqlight.open(path)
  migrate.integrity_ok(snapshot) |> should.equal(Ok(Nil))
  one_int(snapshot, "SELECT COUNT(*) FROM matches") |> should.equal(1)
  migrate.user_version(snapshot) |> should.equal(Ok(migrate.schema_version))
}

pub fn only_the_newest_backups_are_kept_test() {
  let dir = tmp_dir() <> "/backups"
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = migrate.take_backup(conn, dir, 1)
  let assert Ok(_) = migrate.take_backup(conn, dir, 2)
  let assert Ok(_) = migrate.take_backup(conn, dir, 3)
  let assert Ok(_) = migrate.take_backup(conn, dir, 4)
  let assert Ok(_) = migrate.take_backup(conn, dir, 5)
  // The oldest (1) was pruned; a weekly backup is not due a day later.
  let assert Ok(Error(Nil)) = migrate.maybe_weekly_backup(conn, dir, 5 + 86_400)
  let assert Ok(Ok(_)) = migrate.maybe_weekly_backup(conn, dir, 5 + 7 * 86_400)
  Nil
}

pub fn backup_schedule_reads_file_names_test() {
  migrate.newest_backup_time(["hexglass-10.db", "x.db", "hexglass-30.db"])
  |> should.equal(Ok(30))
  migrate.weekly_backup_due([], 0) |> should.be_true
  migrate.weekly_backup_due(["hexglass-100.db"], 100 + 86_400)
  |> should.be_false
  migrate.weekly_backup_due(["hexglass-100.db"], 100 + 7 * 86_400)
  |> should.be_true
  migrate.cache_path_for("data/hexglass.db")
  |> should.equal("data/hexglass-cache.db")
  migrate.cache_path_for("hexglass.db") |> should.equal("./hexglass-cache.db")
  migrate.backup_dir_for("/srv/hg/hexglass.db")
  |> should.equal("/srv/hg/backups")
}

// v4 moves an existing catalog cache from the user database into cache.db.
pub fn v4_keeps_cached_catalog_rows_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = sqlight.exec(migrate.schema_sql, conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO cdragon_meta (cache_key, etag, payload, updated_at) VALUES ('units', 'e1', '[]', 5)",
      conn,
    )
  let assert Ok(Nil) = migrate.up(conn)
  one_int(conn, "SELECT COUNT(*) FROM cache.cdragon_meta") |> should.equal(1)
  one_int(
    conn,
    "SELECT COUNT(*) FROM main.sqlite_master WHERE name = 'cdragon_meta'",
  )
  |> should.equal(0)
}

pub fn backups_never_carry_the_account_session_test() {
  let dir = tmp_dir()
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO account_session (id, user_id, email, access_token, refresh_token, expires_at)
         VALUES (1, 'u', 'a@example.com', 'secret-access', 'secret-refresh', 1);
       INSERT INTO account_pkce (id, verifier, created_at) VALUES (1, 'secret-verifier', 1);
       INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('M1', 'p', '19.1', 0, 1, 'public_riot', 1);",
      conn,
    )
  let assert Ok(path) = migrate.take_backup(conn, dir <> "/backups", 2000)
  let assert Ok(snapshot) = sqlight.open(path)
  one_int(snapshot, "SELECT COUNT(*) FROM account_session") |> should.equal(0)
  one_int(snapshot, "SELECT COUNT(*) FROM account_pkce") |> should.equal(0)
  one_int(snapshot, "SELECT COUNT(*) FROM matches") |> should.equal(1)
  migrate.user_version(snapshot) |> should.equal(Ok(migrate.schema_version))
  // The live database keeps the session.
  one_int(conn, "SELECT COUNT(*) FROM account_session") |> should.equal(1)
}
