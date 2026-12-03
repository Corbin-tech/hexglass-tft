import db/migrate
import gleam/dynamic/decode
import gleeunit/should
import sqlight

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
