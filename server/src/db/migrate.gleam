import gleam/dynamic/decode
import gleam/result
import sqlight.{type Connection, type Error}

pub const schema_sql = "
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
  PRIMARY KEY (match_id, puuid)
);

CREATE TABLE IF NOT EXISTS match_units (
  match_id   TEXT NOT NULL,
  puuid      TEXT NOT NULL,
  unit_id    TEXT NOT NULL,
  star_level INTEGER NOT NULL,
  item_count INTEGER NOT NULL,
  unit_idx   INTEGER NOT NULL DEFAULT 0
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
  tier_level INTEGER NOT NULL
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

CREATE INDEX IF NOT EXISTS idx_matches_patch_rank ON matches(patch, rank_tier, source_scope);
CREATE INDEX IF NOT EXISTS idx_units_lookup       ON match_units(unit_id, star_level, item_count, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_items_lookup       ON match_unit_items(item_id, unit_id, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_traits_lookup      ON match_traits(trait_id, tier_level, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_augments_lookup    ON match_augments(augment_id, stage, was_picked, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_sessions_open      ON local_augment_sessions(puuid, matched_match_id, started_at);
"

pub fn up(conn: Connection) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.exec(schema_sql, conn))
  use _ <- result.try(ensure_unit_idx(
    conn,
    "match_units",
    "ALTER TABLE match_units ADD COLUMN unit_idx INTEGER NOT NULL DEFAULT 0",
  ))
  use _ <- result.try(ensure_unit_idx(
    conn,
    "match_unit_items",
    "ALTER TABLE match_unit_items ADD COLUMN unit_idx INTEGER NOT NULL DEFAULT 0",
  ))
  sqlight.exec(
    "CREATE INDEX IF NOT EXISTS idx_items_unit_instance
     ON match_unit_items(match_id, puuid, unit_id, unit_idx, item_id)",
    conn,
  )
}

fn ensure_unit_idx(
  conn: Connection,
  table: String,
  alter: String,
) -> Result(Nil, Error) {
  use columns <- result.try(sqlight.query(
    "SELECT name FROM pragma_table_info(?) WHERE name = 'unit_idx'",
    on: conn,
    with: [sqlight.text(table)],
    expecting: decode.at([0], decode.string),
  ))
  case columns {
    [] -> sqlight.exec(alter, conn)
    _ -> Ok(Nil)
  }
}
