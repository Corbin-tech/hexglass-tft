import db/migrate
import gleam/dynamic/decode
import gleeunit/should
import sqlight

/// Category 2 audit polish item 2: the composite mode index exists on fresh
/// databases and — critically — on legacy databases created before T-071's
/// `queue_id` column, where schema exec would otherwise fail on an index over
/// a missing column.
pub fn migrate_creates_mode_index_on_fresh_and_legacy_dbs_test() {
  // Fresh DB: full schema incl. idx_matches_mode
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  index_exists(conn, "idx_matches_mode") |> should.be_true

  // Legacy DB (pre-T-071): no queue_id column yet, plus the superseded
  // narrow index from the old schema.
  let assert Ok(legacy) = sqlight.open(":memory:")
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TABLE matches (
        match_id TEXT NOT NULL,
        puuid TEXT NOT NULL,
        patch TEXT NOT NULL,
        rank_tier INTEGER NOT NULL,
        placement INTEGER NOT NULL,
        source_scope TEXT NOT NULL,
        played_at INTEGER NOT NULL,
        PRIMARY KEY (match_id, puuid)
      );
      CREATE INDEX idx_matches_patch_rank ON matches(patch, rank_tier, source_scope);",
      legacy,
    )
  let assert Ok(Nil) = migrate.up(legacy)
  index_exists(legacy, "idx_matches_mode") |> should.be_true
  // The narrow index is fully covered by the composite's prefix and is
  // dropped to avoid duplicate index maintenance cost.
  index_exists(legacy, "idx_matches_patch_rank") |> should.be_false
}

fn index_exists(conn: sqlight.Connection, name: String) -> Bool {
  case
    sqlight.query(
      "SELECT COUNT(*) FROM sqlite_master WHERE type = 'index' AND name = ?",
      on: conn,
      with: [sqlight.text(name)],
      expecting: decode.at([0], decode.int),
    )
  {
    Ok([1, ..]) -> True
    _ -> False
  }
}
