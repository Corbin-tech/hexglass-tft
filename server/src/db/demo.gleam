//// T-093: demo seed rows (`matches.is_demo = 1`) count in an aggregate only
//// while their scope has no real rows, so fake games never mix with real
//// ones.

import gleam/dynamic/decode
import sqlight.{type Connection, type Error}

/// SQL condition for the `matches` row named by `alias`.
pub fn live_rows_only(alias: String) -> String {
  "("
  <> alias
  <> ".is_demo = 0 OR NOT EXISTS (SELECT 1 FROM matches live WHERE live.source_scope = "
  <> alias
  <> ".source_scope AND live.is_demo = 0))"
}

/// True while any scope still shows demo rows (it has no real rows yet).
pub fn demo_data_visible(conn: Connection) -> Result(Bool, Error) {
  case
    sqlight.query(
      "SELECT EXISTS (SELECT 1 FROM matches d WHERE d.is_demo = 1 AND "
        <> live_rows_only("d")
        <> ")",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  {
    Ok([1]) -> Ok(True)
    Ok(_) -> Ok(False)
    Error(e) -> Error(e)
  }
}
