import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import sqlight.{type Connection, type Error}

pub const schema_sql =
  "
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS matches (
  match_id     TEXT NOT NULL,
  puuid        TEXT NOT NULL,
  patch        TEXT NOT NULL,
  rank_tier    INTEGER NOT NULL,
  placement    INTEGER NOT NULL CHECK (placement BETWEEN 1 AND 8),
  source_scope TEXT NOT NULL,
  played_at    INTEGER NOT NULL,
  queue_id     INTEGER NOT NULL DEFAULT 1100,
  -- T-093: 1 = demo seed row. Aggregates use demo rows only while their
  -- scope has no real rows.
  is_demo      INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (match_id, puuid)
);

CREATE TABLE IF NOT EXISTS match_units (
  match_id   TEXT NOT NULL,
  puuid      TEXT NOT NULL,
  unit_id    TEXT NOT NULL,
  star_level INTEGER NOT NULL,
  item_count INTEGER NOT NULL,
  unit_idx   INTEGER NOT NULL DEFAULT 0,
  board_row  INTEGER,
  board_col  INTEGER
);

CREATE TABLE IF NOT EXISTS match_unit_items (
  match_id TEXT NOT NULL,
  puuid    TEXT NOT NULL,
  unit_id  TEXT NOT NULL,
  item_id  TEXT NOT NULL,
  slot_idx INTEGER NOT NULL DEFAULT 0,
  unit_idx INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS match_traits (
  match_id   TEXT NOT NULL,
  puuid      TEXT NOT NULL,
  trait_id   TEXT NOT NULL,
  tier_level INTEGER NOT NULL,
  -- Riot num_units (star levels for K/DA). NULL on rows ingested before it.
  num_units  INTEGER
);

CREATE TABLE IF NOT EXISTS local_augment_sessions (
  session_id       TEXT PRIMARY KEY,
  puuid            TEXT NOT NULL,
  matched_match_id TEXT,
  started_at       INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS staged_augment_picks (
  session_id       TEXT NOT NULL,
  stage            TEXT NOT NULL CHECK (stage IN ('2-1', '3-2', '4-2')),
  augment_id       TEXT NOT NULL,
  was_picked       INTEGER NOT NULL CHECK (was_picked IN (0, 1)),
  captured_at_unix INTEGER NOT NULL,
  PRIMARY KEY (session_id, stage, augment_id),
  FOREIGN KEY (session_id) REFERENCES local_augment_sessions(session_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS match_augments (
  match_id   TEXT NOT NULL,
  puuid      TEXT NOT NULL,
  stage      TEXT NOT NULL CHECK (stage IN ('2-1', '3-2', '4-2')),
  augment_id TEXT NOT NULL,
  was_picked INTEGER NOT NULL CHECK (was_picked IN (0, 1)),
  PRIMARY KEY (match_id, puuid, stage, augment_id)
);

-- T-091: apex ladder snapshots per platform (15-minute TTL) and a durable
-- PUUID -> Riot ID cache (names are resolved progressively, rate-limited).
CREATE TABLE IF NOT EXISTS ladder_cache (
  platform   TEXT PRIMARY KEY,
  fetched_at INTEGER NOT NULL,
  payload    TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS riot_names (
  puuid      TEXT PRIMARY KEY,
  game_name  TEXT NOT NULL,
  tag_line   TEXT NOT NULL,
  fetched_at INTEGER NOT NULL
);

-- T-100: the one local player (Riot ID resolved through account-v1).
CREATE TABLE IF NOT EXISTS local_profile (
  id         INTEGER PRIMARY KEY CHECK (id = 1),
  puuid      TEXT NOT NULL,
  game_name  TEXT NOT NULL,
  tag_line   TEXT NOT NULL,
  region     TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS bookmarks (
  id                TEXT PRIMARY KEY,
  label             TEXT NOT NULL,
  follow_live_patch INTEGER NOT NULL CHECK (follow_live_patch IN (0, 1)),
  query_json        TEXT NOT NULL,
  created_at        INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS cdragon_meta (
  cache_key  TEXT PRIMARY KEY,
  etag       TEXT,
  payload    TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

-- Composite mode index (Category 2 audit polish item 2): keeps mode-filtered
-- queries sub-millisecond as live OCE/NA/KR matches accumulate. Fully covers
-- the old idx_matches_patch_rank prefix.
CREATE INDEX IF NOT EXISTS idx_matches_mode ON matches(patch, rank_tier, source_scope, queue_id);
CREATE INDEX IF NOT EXISTS idx_matches_live ON matches(source_scope, is_demo);
CREATE INDEX IF NOT EXISTS idx_matches_puuid ON matches(puuid, played_at);
CREATE INDEX IF NOT EXISTS idx_units_match ON match_units(match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_items_match ON match_unit_items(match_id, puuid, unit_id);
CREATE INDEX IF NOT EXISTS idx_traits_match ON match_traits(match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_units_lookup       ON match_units(unit_id, star_level, item_count, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_items_lookup       ON match_unit_items(item_id, unit_id, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_traits_lookup      ON match_traits(trait_id, tier_level, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_augments_lookup    ON match_augments(augment_id, stage, was_picked, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_sessions_open      ON local_augment_sessions(puuid, matched_match_id, started_at);
"

/// The newest schema version this build knows (`PRAGMA user_version`).
/// v1 = the pre-versioning schema (idempotent, so version-0 databases
/// upgrade); v2 = profiles, accounts and owner scoping (T-130); v3 = icon
/// challenges (T-131); v4 = migration checksums and the cache split (T-132);
/// v5 = study groups, members, retired members and bundle chain (T-133);
/// v6 = which local profiles belong to which groups; v7 = drop the icon
/// challenges; v8 = community account session; v9 = group comp shelf;
/// v10 = Match-v1 participant tempo telemetry.
pub const schema_version = 10

/// One migration. `sql` is what its checksum covers (T-132): migrations are
/// immutable once released, and a recorded checksum that no longer matches
/// this build's text is reported by `verify_checksums`.
pub type Migration {
  Migration(
    version: Int,
    name: String,
    sql: String,
    run: fn(Connection) -> Result(Nil, Error),
  )
}

pub fn migrations() -> List(Migration) {
  [
    Migration(1, "baseline", schema_sql, v1),
    Migration(
      2,
      "profiles_and_owner_scoping",
      v2_sql <> v2_backfill_sql,
      v2_steps,
    ),
    Migration(3, "icon_challenges", v3_sql, fn(c) { sqlight.exec(v3_sql, c) }),
    Migration(4, "checksums_and_cache_split", v4_sql, v4_steps),
    Migration(5, "study_groups", v5_sql, fn(c) { sqlight.exec(v5_sql, c) }),
    Migration(6, "profile_groups", v6_sql, fn(c) { sqlight.exec(v6_sql, c) }),
    Migration(7, "drop_icon_challenges", v7_sql, fn(c) {
      sqlight.exec(v7_sql, c)
    }),
    Migration(8, "account_session", v8_sql, fn(c) { sqlight.exec(v8_sql, c) }),
    Migration(9, "group_comps", v9_sql, fn(c) { sqlight.exec(v9_sql, c) }),
    Migration(10, "match_participant_telemetry", v10_sql, v10_steps),
  ]
}

@external(erlang, "hexglass_crypto_ffi", "sha256_hex")
fn sha256_hex(data: BitArray) -> String

pub fn checksum(m: Migration) -> String {
  sha256_hex(<<m.name:utf8, ":":utf8, m.sql:utf8>>)
}

pub fn user_version(conn: Connection) -> Result(Int, Error) {
  case
    sqlight.query(
      "PRAGMA user_version",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  {
    Ok([v]) -> Ok(v)
    Ok(_) -> Ok(0)
    Error(e) -> Error(e)
  }
}

fn generic_error(message: String) -> Error {
  sqlight.SqlightError(sqlight.GenericError, message, -1)
}

/// Applies every migration above the database's version, strictly in order.
/// A database written by a newer build is refused (no downgrade). Attaches
/// an in-memory `cache` schema when none is attached (tests, tools); the
/// server attaches the on-disk `cache.db` first (`attach_cache`).
pub fn up(conn: Connection) -> Result(Nil, Error) {
  use _ <- result.try(ensure_cache_attached(conn))
  use version <- result.try(user_version(conn))
  case version > schema_version {
    True ->
      Error(generic_error(
        "database schema version "
        <> int.to_string(version)
        <> " is newer than this build supports ("
        <> int.to_string(schema_version)
        <> ")",
      ))
    False ->
      migrations()
      |> list.filter(fn(m) { m.version > version })
      |> list.try_each(apply(conn, _))
  }
}

/// v1 cannot run in a transaction (it sets `journal_mode`); every later
/// migration runs in one transaction that also sets `user_version` and, from
/// v4 on, records its checksum.
fn apply(conn: Connection, m: Migration) -> Result(Nil, Error) {
  case m.version {
    1 -> {
      use _ <- result.try(m.run(conn))
      sqlight.exec("PRAGMA user_version = 1", conn)
    }
    _ -> {
      use _ <- result.try(sqlight.exec("BEGIN IMMEDIATE", conn))
      let done = {
        use _ <- result.try(m.run(conn))
        use _ <- result.try(record(conn, m))
        sqlight.exec("PRAGMA user_version = " <> int.to_string(m.version), conn)
      }
      case done {
        Ok(Nil) -> sqlight.exec("COMMIT", conn)
        Error(e) -> {
          let _ = sqlight.exec("ROLLBACK", conn)
          Error(e)
        }
      }
    }
  }
}

fn record(conn: Connection, m: Migration) -> Result(Nil, Error) {
  case m.version >= 4 {
    False -> Ok(Nil)
    True -> {
      // v4 creates the table, then backfills rows for the versions before it.
      let to_record = case m.version {
        4 -> list.filter(migrations(), fn(x) { x.version <= 4 })
        _ -> [m]
      }
      list.try_each(to_record, fn(x) {
        sqlight.query(
          "INSERT OR REPLACE INTO schema_migrations (version, name, checksum, applied_at)
           VALUES (?, ?, ?, CAST(strftime('%s', 'now') AS INTEGER))",
          on: conn,
          with: [
            sqlight.int(x.version),
            sqlight.text(x.name),
            sqlight.text(checksum(x)),
          ],
          expecting: decode.dynamic,
        )
        |> result.replace(Nil)
      })
    }
  }
}

/// Versions whose recorded checksum differs from this build's migration text.
pub fn verify_checksums(conn: Connection) -> Result(List(Int), Error) {
  use rows <- result.try(
    sqlight.query(
      "SELECT version, checksum FROM schema_migrations ORDER BY version",
      on: conn,
      with: [],
      expecting: {
        use v <- decode.field(0, decode.int)
        use c <- decode.field(1, decode.string)
        decode.success(#(v, c))
      },
    ),
  )
  Ok(
    list.filter_map(rows, fn(row) {
      let matches =
        list.any(migrations(), fn(m) {
          m.version == row.0 && checksum(m) == row.1
        })
      case matches {
        True -> Error(Nil)
        False -> Ok(row.0)
      }
    }),
  )
}

// ── T-132: connection settings, cache split, integrity gate, backups ──────

/// Per-connection settings (STORAGE_IDENTITY §C.2). Run on every connection.
pub fn configure(conn: Connection) -> Result(Nil, Error) {
  sqlight.exec(
    "PRAGMA synchronous = NORMAL;
     PRAGMA foreign_keys = ON;
     PRAGMA busy_timeout = 5000;
     PRAGMA cache_size = -65536;
     PRAGMA temp_store = MEMORY;
     PRAGMA mmap_size = 268435456;
     PRAGMA wal_autocheckpoint = 1000;",
    conn,
  )
}

/// Attaches the volatile cache database (catalog payloads) as `cache`. It
/// is safe to delete: the table is recreated empty and refilled on demand.
pub fn attach_cache(conn: Connection, path: String) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "ATTACH DATABASE ? AS cache",
    on: conn,
    with: [sqlight.text(path)],
    expecting: decode.dynamic,
  ))
  ensure_cache_table(conn)
}

fn ensure_cache_attached(conn: Connection) -> Result(Nil, Error) {
  use names <- result.try(sqlight.query(
    "SELECT name FROM pragma_database_list WHERE name = 'cache'",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  ))
  case names {
    [] -> attach_cache(conn, ":memory:")
    _ -> ensure_cache_table(conn)
  }
}

fn ensure_cache_table(conn: Connection) -> Result(Nil, Error) {
  sqlight.exec(
    "CREATE TABLE IF NOT EXISTS cache.cdragon_meta (
       cache_key  TEXT PRIMARY KEY,
       etag       TEXT,
       payload    TEXT NOT NULL,
       updated_at INTEGER NOT NULL
     );",
    conn,
  )
}

/// Startup gate: `quick_check` must say `ok` and `foreign_key_check` must
/// return no rows before the server opens.
pub fn integrity_ok(conn: Connection) -> Result(Nil, String) {
  case
    sqlight.query(
      "PRAGMA main.quick_check",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.string),
    )
  {
    Ok(["ok"]) ->
      case
        sqlight.query(
          "PRAGMA main.foreign_key_check",
          on: conn,
          with: [],
          expecting: decode.dynamic,
        )
      {
        Ok([]) -> Ok(Nil)
        Ok(rows) ->
          Error(
            "foreign_key_check found "
            <> int.to_string(list.length(rows))
            <> " problem(s)",
          )
        Error(e) -> Error(e.message)
      }
    Ok(other) -> Error("quick_check: " <> string.join(other, "; "))
    Error(e) -> Error(e.message)
  }
}

/// A consistent snapshot of the user database (`VACUUM INTO`).
pub fn backup_into(conn: Connection, path: String) -> Result(Nil, Error) {
  sqlight.query(
    "VACUUM main INTO ?",
    on: conn,
    with: [sqlight.text(path)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// True when the main database already has tables (so it holds data worth a
/// backup before migrating).
pub fn has_user_tables(conn: Connection) -> Result(Bool, Error) {
  use rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM main.sqlite_master WHERE type = 'table'",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.int),
  ))
  Ok(rows != [0])
}

/// True when the database needs a migration (take a backup first).
pub fn needs_migration(conn: Connection) -> Result(Bool, Error) {
  use v <- result.try(user_version(conn))
  Ok(v < schema_version)
}

/// The newest backup time from file names `hexglass-<unix>.db`.
pub fn newest_backup_time(names: List(String)) -> Result(Int, Nil) {
  names
  |> list.filter_map(fn(n) {
    case string.starts_with(n, "hexglass-"), string.ends_with(n, ".db") {
      True, True ->
        n
        |> string.drop_start(9)
        |> string.drop_end(3)
        |> int.parse
      _, _ -> Error(Nil)
    }
  })
  |> list.max(int.compare)
}

@external(erlang, "hexglass_fs_ffi", "ensure_dir")
fn ensure_dir(dir: String) -> Result(Nil, String)

@external(erlang, "hexglass_fs_ffi", "list_names")
fn list_names(dir: String) -> Result(List(String), String)

@external(erlang, "hexglass_fs_ffi", "delete_file")
fn delete_file(path: String) -> Result(Nil, String)

/// How many backup snapshots to keep.
pub const backups_kept = 4

fn dir_of(db_path: String) -> String {
  case string.split(db_path, "/") |> list.reverse {
    [_] | [] -> "."
    [_, ..rest] ->
      case list.reverse(rest) |> string.join("/") {
        "" -> "/"
        dir -> dir
      }
  }
}

/// `backups/` next to the database file.
pub fn backup_dir_for(db_path: String) -> String {
  dir_of(db_path) <> "/backups"
}

/// The cache database next to the user database (`:memory:` stays memory).
pub fn cache_path_for(db_path: String) -> String {
  case db_path {
    ":memory:" -> ":memory:"
    _ -> dir_of(db_path) <> "/hexglass-cache.db"
  }
}

/// Writes `backups/hexglass-<now>.db` and keeps the newest `backups_kept`.
pub fn take_backup(
  conn: Connection,
  dir: String,
  now: Int,
) -> Result(String, String) {
  use _ <- result.try(ensure_dir(dir))
  let path = dir <> "/hexglass-" <> int.to_string(now) <> ".db"
  // VACUUM INTO refuses an existing file (a second backup in the same
  // second replaces the first).
  use _ <- result.try(delete_file(path))
  use _ <- result.try(
    backup_into(conn, path) |> result.map_error(fn(e) { e.message }),
  )
  use _ <- result.try(case scrub_backup(path) {
    Ok(Nil) -> Ok(Nil)
    Error(e) -> {
      // Never keep a snapshot that may still hold sign-in tokens.
      let _ = delete_file(path)
      Error(e.message)
    }
  })
  use names <- result.try(list_names(dir))
  let stamps =
    names
    |> list.filter_map(fn(n) { newest_backup_time([n]) })
    |> list.sort(fn(a, b) { int.compare(b, a) })
  list.drop(stamps, backups_kept)
  |> list.each(fn(t) {
    let _ = delete_file(dir <> "/hexglass-" <> int.to_string(t) <> ".db")
    Nil
  })
  Ok(path)
}

/// Removes the community sign-in session from a snapshot, so backups never
/// carry tokens. The second VACUUM rewrites the file without the freed pages.
fn scrub_backup(path: String) -> Result(Nil, Error) {
  use backup <- sqlight.with_connection(path)
  use tables <- result.try(sqlight.query(
    "SELECT name FROM sqlite_master WHERE type = 'table'
       AND name IN ('account_session', 'account_pkce')",
    backup,
    [],
    decode.at([0], decode.string),
  ))
  use _ <- result.try(
    list.try_each(tables, fn(name) {
      sqlight.exec("DELETE FROM " <> name, backup)
    }),
  )
  sqlight.exec("VACUUM", backup)
}

/// Takes the weekly backup when one is due.
pub fn maybe_weekly_backup(
  conn: Connection,
  dir: String,
  now: Int,
) -> Result(Result(String, Nil), String) {
  let names = list_names(dir) |> result.unwrap([])
  case weekly_backup_due(names, now) {
    True -> take_backup(conn, dir, now) |> result.map(Ok)
    False -> Ok(Error(Nil))
  }
}

/// Weekly backups: due when there is none or the newest is 7+ days old.
pub fn weekly_backup_due(names: List(String), now: Int) -> Bool {
  case newest_backup_time(names) {
    Error(Nil) -> True
    Ok(t) -> now - t >= 7 * 24 * 3600
  }
}

const v8_sql =
  "
-- The signed-in community account on this machine (at most one), and the
-- one pending browser sign-in. Tokens stay in this local file; they are
-- never sent to the app's web view.
CREATE TABLE IF NOT EXISTS account_session (
  id            INTEGER PRIMARY KEY CHECK (id = 1),
  user_id       TEXT NOT NULL,
  email         TEXT NOT NULL,
  access_token  TEXT NOT NULL,
  refresh_token TEXT NOT NULL,
  expires_at    INTEGER NOT NULL,
  handle        TEXT NOT NULL DEFAULT '',
  display_name  TEXT NOT NULL DEFAULT ''
);
CREATE TABLE IF NOT EXISTS account_pkce (
  id         INTEGER PRIMARY KEY CHECK (id = 1),
  verifier   TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
"

const v7_sql =
  "
-- The profile-icon challenge is gone. Icon-verified accounts stay verified
-- as Riot-resolved accounts.
UPDATE connected_accounts SET verification_method = 'dev_key'
  WHERE verification_method = 'icon_challenge';
DROP TABLE IF EXISTS icon_challenges;
"

const v6_sql =
  "
-- A local profile sees group_synced rows only for groups it belongs to.
CREATE TABLE IF NOT EXISTS profile_groups (
  profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  group_id   TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
  joined_at  INTEGER NOT NULL,
  PRIMARY KEY (profile_id, group_id)
);
-- Group rows from before groups were tracked (v1 imports, demo seeds)
-- become the 'legacy' group, which the default profile keeps seeing.
INSERT OR IGNORE INTO groups (id, name, secret_version, created_at)
  SELECT 'legacy', 'Earlier group data', 1, 0
  WHERE EXISTS (SELECT 1 FROM matches WHERE source_scope = 'group_synced' AND group_id IS NULL);
UPDATE matches SET group_id = 'legacy'
  WHERE source_scope = 'group_synced' AND group_id IS NULL;
INSERT OR IGNORE INTO profile_groups (profile_id, group_id, joined_at)
  SELECT 'local', 'legacy', 0
  WHERE EXISTS (SELECT 1 FROM groups WHERE id = 'legacy')
    AND EXISTS (SELECT 1 FROM profiles WHERE id = 'local');
"

const v5_sql =
  "
-- T-133: study groups. Members are keyed by member_id (a per-group HMAC of
-- the PUUID); no PUUID or Riot ID is stored for other members.
CREATE TABLE IF NOT EXISTS groups (
  id             TEXT PRIMARY KEY,
  name           TEXT NOT NULL,
  secret_version INTEGER NOT NULL,
  created_at     INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS group_members (
  group_id      TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
  member_id     TEXT NOT NULL,
  display_label TEXT NOT NULL,
  PRIMARY KEY (group_id, member_id)
);
-- Members whose data was deleted locally; their rows are never re-imported.
CREATE TABLE IF NOT EXISTS retired_member_ids (
  group_id   TEXT NOT NULL,
  member_id  TEXT NOT NULL,
  retired_at INTEGER NOT NULL,
  PRIMARY KEY (group_id, member_id)
);
-- Bundle chain per member (replay and order protection).
CREATE TABLE IF NOT EXISTS group_bundles (
  bundle_hash TEXT PRIMARY KEY,
  group_id    TEXT NOT NULL,
  member_id   TEXT NOT NULL,
  direction   TEXT NOT NULL CHECK (direction IN ('in', 'out')),
  created_at  INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_group_bundles_member
  ON group_bundles(group_id, member_id, direction, created_at);
CREATE INDEX IF NOT EXISTS idx_matches_group ON matches(group_id, puuid);
"

const v4_sql =
  "
CREATE TABLE IF NOT EXISTS schema_migrations (
  version    INTEGER PRIMARY KEY,
  name       TEXT NOT NULL,
  checksum   TEXT NOT NULL,
  applied_at INTEGER NOT NULL
);
-- The catalog cache moves to the ATTACHed cache database.
DROP TABLE IF EXISTS main.cdragon_meta;
"

fn v4_steps(conn: Connection) -> Result(Nil, Error) {
  // Keep the cached catalog: copy it into cache.db before dropping it (a
  // cache write, so it is not part of any user-data transaction's purpose).
  use main_tables <- result.try(sqlight.query(
    "SELECT name FROM main.sqlite_master WHERE type = 'table' AND name = 'cdragon_meta'",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  ))
  use _ <- result.try(case main_tables {
    [] -> Ok(Nil)
    _ ->
      sqlight.exec(
        "INSERT OR IGNORE INTO cache.cdragon_meta SELECT cache_key, etag, payload, updated_at FROM main.cdragon_meta",
        conn,
      )
  })
  sqlight.exec(v4_sql, conn)
}

const v3_sql =
  "
-- T-131: one open profile-icon challenge per account (10-minute expiry).
CREATE TABLE IF NOT EXISTS icon_challenges (
  profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  puuid      TEXT NOT NULL,
  icon_id    INTEGER NOT NULL,
  expires_at INTEGER NOT NULL,
  PRIMARY KEY (profile_id, puuid)
);
"

const v2_sql =
  "
CREATE TABLE IF NOT EXISTS profiles (
  id           TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  created_at   INTEGER NOT NULL,
  is_active    INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1))
);
-- Exactly one active profile: at most one row may have is_active = 1.
CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_one_active
  ON profiles(is_active) WHERE is_active = 1;

CREATE TABLE IF NOT EXISTS connected_accounts (
  profile_id          TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  puuid               TEXT NOT NULL,
  route               TEXT NOT NULL,
  platform            TEXT NOT NULL,
  game_name           TEXT,
  tag_line            TEXT,
  last_resolved_at    INTEGER,
  verification_method TEXT NOT NULL CHECK (verification_method IN
                        ('lcu', 'dev_key', 'icon_challenge', 'manual')),
  verified_at         INTEGER,
  PRIMARY KEY (profile_id, puuid)
);
CREATE INDEX IF NOT EXISTS idx_accounts_puuid ON connected_accounts(puuid);

INSERT OR IGNORE INTO profiles (id, display_name, created_at, is_active)
  SELECT 'local', 'Local', CAST(strftime('%s', 'now') AS INTEGER), 1
  WHERE NOT EXISTS (SELECT 1 FROM profiles WHERE is_active = 1);
"

const v2_backfill_sql =
  "
-- The T-100 local player was resolved with the user's own Riot key, so it
-- becomes a dev_key-verified account of the default profile.
INSERT OR IGNORE INTO connected_accounts
  (profile_id, puuid, route, platform, game_name, tag_line, last_resolved_at,
   verification_method, verified_at)
  SELECT 'local', puuid,
    CASE upper(region)
      WHEN 'EUW1' THEN 'europe' WHEN 'EUN1' THEN 'europe' WHEN 'TR1' THEN 'europe'
      WHEN 'RU' THEN 'europe' WHEN 'KR' THEN 'asia' WHEN 'JP1' THEN 'asia'
      WHEN 'OC1' THEN 'sea' WHEN 'SG2' THEN 'sea' WHEN 'TW2' THEN 'sea'
      WHEN 'VN2' THEN 'sea' ELSE 'americas' END,
    upper(region), game_name, tag_line, updated_at, 'dev_key', updated_at
  FROM local_profile WHERE id = 1;

UPDATE bookmarks SET owner_profile_id = 'local' WHERE owner_profile_id IS NULL;
UPDATE local_augment_sessions SET owner_profile_id = 'local' WHERE owner_profile_id IS NULL;
UPDATE staged_augment_picks SET owner_profile_id = 'local' WHERE owner_profile_id IS NULL;
UPDATE matches SET owner_profile_id = 'local'
  WHERE source_scope = 'local_personal' AND owner_profile_id IS NULL;
UPDATE matches SET owner_profile_id = NULL WHERE source_scope <> 'local_personal';

-- A new local_personal row belongs to the active profile; a public row can
-- never carry an owner (a public lookup is never a login).
CREATE TRIGGER IF NOT EXISTS trg_matches_local_owner
AFTER INSERT ON matches
WHEN NEW.source_scope = 'local_personal' AND NEW.owner_profile_id IS NULL
BEGIN
  UPDATE matches SET owner_profile_id = (SELECT id FROM profiles WHERE is_active = 1)
  WHERE match_id = NEW.match_id AND puuid = NEW.puuid;
END;

CREATE TRIGGER IF NOT EXISTS trg_matches_public_no_owner
BEFORE INSERT ON matches
WHEN NEW.source_scope <> 'local_personal' AND NEW.owner_profile_id IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'public rows cannot have an owner');
END;

CREATE INDEX IF NOT EXISTS idx_matches_owner ON matches(owner_profile_id, puuid);
CREATE INDEX IF NOT EXISTS idx_bookmarks_owner ON bookmarks(owner_profile_id, created_at);
"

fn v2_steps(conn: Connection) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.exec(v2_sql, conn))
  use _ <- result.try(add_column_if_missing(
    conn,
    "bookmarks",
    "owner_profile_id",
    "TEXT",
  ))
  use _ <- result.try(add_column_if_missing(
    conn,
    "local_augment_sessions",
    "owner_profile_id",
    "TEXT",
  ))
  use _ <- result.try(add_column_if_missing(
    conn,
    "staged_augment_picks",
    "owner_profile_id",
    "TEXT",
  ))
  use _ <- result.try(add_column_if_missing(
    conn,
    "matches",
    "owner_profile_id",
    "TEXT",
  ))
  use _ <- result.try(add_column_if_missing(conn, "matches", "group_id", "TEXT"))
  sqlight.exec(v2_backfill_sql, conn)
}

/// v1: the schema as it was before versioning (idempotent).
fn v1(conn: Connection) -> Result(Nil, Error) {
  // Idempotently upgrade existing local DBs created before T-071. This MUST
  // run before the schema exec: idx_matches_mode references queue_id, which
  // would otherwise not exist yet on legacy databases (audit polish item 2).
  // Errors are swallowed: fresh DBs have no `matches` table yet, and repeated
  // migrations hit the duplicate-column no-op.
  let _ =
    sqlight.exec(
      "ALTER TABLE matches ADD COLUMN queue_id INTEGER NOT NULL DEFAULT 1100;",
      conn,
    )
  // T-093: same pattern as queue_id; idx_matches_live needs the column.
  let _ =
    sqlight.exec(
      "ALTER TABLE matches ADD COLUMN is_demo INTEGER NOT NULL DEFAULT 0;",
      conn,
    )
  case sqlight.exec(schema_sql, conn) {
    Error(e) -> Error(e)
    Ok(Nil) -> {
      // T-082: additive final-board position columns on existing local DBs.
      // Guarded by PRAGMA table_info so repeated migrations are no-ops
      // (fresh DBs already create the columns via schema_sql above).
      let _ = add_column_if_missing(conn, "match_units", "board_row", "INTEGER")
      let _ = add_column_if_missing(conn, "match_units", "board_col", "INTEGER")
      let _ =
        add_column_if_missing(conn, "match_traits", "num_units", "INTEGER")
      // The superseded narrow index is fully covered by idx_matches_mode's
      // prefix; drop it to avoid duplicate index maintenance cost.
      let _ = sqlight.exec("DROP INDEX IF EXISTS idx_matches_patch_rank;", conn)
      use _ <- result.try(add_column_if_missing(
        conn,
        "match_units",
        "unit_idx",
        "INTEGER NOT NULL DEFAULT 0",
      ))
      use _ <- result.try(add_column_if_missing(
        conn,
        "match_unit_items",
        "unit_idx",
        "INTEGER NOT NULL DEFAULT 0",
      ))
      sqlight.exec(
        "CREATE INDEX IF NOT EXISTS idx_items_unit_instance
         ON match_unit_items(match_id, puuid, unit_id, unit_idx, item_id)",
        conn,
      )
    }
  }
}

/// `ALTER TABLE ... ADD COLUMN`, skipped (no error) when the column already
/// exists — checked via the `pragma_table_info` table-valued function so the
/// guard itself is a bound parameter query.
fn add_column_if_missing(
  conn: Connection,
  table: String,
  column: String,
  definition: String,
) -> Result(Nil, Error) {
  let count_dec = decode.at([0], decode.int)
  use existing <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM pragma_table_info(?) WHERE name = ?",
    on: conn,
    with: [sqlight.text(table), sqlight.text(column)],
    expecting: count_dec,
  ))
  case existing {
    [0] ->
      sqlight.exec(
        "ALTER TABLE " <> table <> " ADD COLUMN " <> column <> " " <> definition,
        conn,
      )
    _ -> Ok(Nil)
  }
}

const v9_sql =
  "
-- Community comps added to the study group shelf, by share code (comp id).
-- Only the id is kept; the comp itself is read from the comp service.
CREATE TABLE IF NOT EXISTS group_comps (
  comp_id  TEXT PRIMARY KEY,
  added_at INTEGER NOT NULL
);
"

const v10_sql =
  "
ALTER TABLE matches ADD COLUMN gold_left INTEGER;
ALTER TABLE matches ADD COLUMN last_round INTEGER;
ALTER TABLE matches ADD COLUMN level INTEGER;
ALTER TABLE matches ADD COLUMN time_eliminated REAL;
ALTER TABLE matches ADD COLUMN players_eliminated INTEGER;
ALTER TABLE matches ADD COLUMN total_damage_to_players INTEGER;
"

fn v10_steps(conn: Connection) -> Result(Nil, Error) {
  use _ <- result.try(add_column_if_missing(
    conn,
    "matches",
    "gold_left",
    "INTEGER",
  ))
  use _ <- result.try(add_column_if_missing(
    conn,
    "matches",
    "last_round",
    "INTEGER",
  ))
  use _ <- result.try(add_column_if_missing(conn, "matches", "level", "INTEGER"))
  use _ <- result.try(add_column_if_missing(
    conn,
    "matches",
    "time_eliminated",
    "REAL",
  ))
  use _ <- result.try(add_column_if_missing(
    conn,
    "matches",
    "players_eliminated",
    "INTEGER",
  ))
  add_column_if_missing(conn, "matches", "total_damage_to_players", "INTEGER")
}
