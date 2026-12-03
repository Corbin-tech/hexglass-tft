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

pub fn migrate_adds_unit_indexes_to_legacy_tables_in_place_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TABLE match_units (
         match_id TEXT NOT NULL, puuid TEXT NOT NULL, unit_id TEXT NOT NULL,
         star_level INTEGER NOT NULL, item_count INTEGER NOT NULL
       );
       CREATE TABLE match_unit_items (
         match_id TEXT NOT NULL, puuid TEXT NOT NULL, unit_id TEXT NOT NULL,
         item_id TEXT NOT NULL, slot_idx INTEGER NOT NULL DEFAULT 0
       );
       INSERT INTO match_units VALUES ('m', 'p', 'ezreal', 2, 1);
       INSERT INTO match_unit_items VALUES ('m', 'p', 'ezreal', 'ie', 0);",
      conn,
    )
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) = migrate.up(conn)
  let row = {
    use unit_idx <- decode.field(0, decode.int)
    use item_idx <- decode.field(1, decode.int)
    use item_id <- decode.field(2, decode.string)
    decode.success(#(unit_idx, item_idx, item_id))
  }
  let assert Ok(rows) =
    sqlight.query(
      "SELECT u.unit_idx, i.unit_idx, i.item_id
       FROM match_units u JOIN match_unit_items i USING (match_id, puuid, unit_id)",
      on: conn,
      with: [],
      expecting: row,
    )
  rows |> should.equal([#(0, 0, "ie")])
}
