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
  -- Match-v1 participant tempo telemetry. NULL on rows ingested before v10.
  gold_left    INTEGER,
  last_round   INTEGER,
  level        INTEGER,
  time_eliminated REAL,
  players_eliminated INTEGER,
  total_damage_to_players INTEGER,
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
  -- Final-board cell (T-082): row 0 = back row nearest the own bench,
  -- rows cover the player's own half (0-3), columns 0-6. NULL = unknown
  -- (Riot Match-v1 units carry no position field today).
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
CREATE INDEX IF NOT EXISTS idx_items_unit_instance ON match_unit_items(match_id, puuid, unit_id, unit_idx, item_id);
CREATE INDEX IF NOT EXISTS idx_traits_lookup      ON match_traits(trait_id, tier_level, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_augments_lookup    ON match_augments(augment_id, stage, was_picked, match_id, puuid);
CREATE INDEX IF NOT EXISTS idx_sessions_open      ON local_augment_sessions(puuid, matched_match_id, started_at);

-- ── v2 (T-130), applied by migrate.gleam `v2` under PRAGMA user_version ──
-- profiles(id, display_name, created_at, is_active)   -- exactly one active
-- connected_accounts(profile_id, puuid, route, platform, game_name, tag_line,
--   last_resolved_at, verification_method lcu|dev_key|icon_challenge|manual,
--   verified_at)                                      -- PK (profile_id, puuid)
-- owner_profile_id on bookmarks, local_augment_sessions, staged_augment_picks
-- matches.owner_profile_id (local_personal rows only) and matches.group_id
-- Triggers: new local_personal rows get the active profile as owner; a
-- non-local row with an owner is rejected.
