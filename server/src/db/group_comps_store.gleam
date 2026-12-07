//// The study group's shelf of community comps: ids only, newest first.

import gleam/dynamic/decode
import sqlight.{type Connection, type Error}

pub const max_comps = 50

pub fn list(conn: Connection) -> Result(List(String), Error) {
  sqlight.query(
    "SELECT comp_id FROM group_comps ORDER BY added_at DESC, comp_id LIMIT 50",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
}

pub fn add(conn: Connection, comp_id: String, now: Int) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT INTO group_comps (comp_id, added_at) VALUES (?, ?)
     ON CONFLICT (comp_id) DO NOTHING",
    on: conn,
    with: [sqlight.text(comp_id), sqlight.int(now)],
    expecting: decode.success(Nil),
  )
  |> replace_nil
}

pub fn remove(conn: Connection, comp_id: String) -> Result(Nil, Error) {
  sqlight.query(
    "DELETE FROM group_comps WHERE comp_id = ?",
    on: conn,
    with: [sqlight.text(comp_id)],
    expecting: decode.success(Nil),
  )
  |> replace_nil
}

fn replace_nil(r: Result(List(Nil), Error)) -> Result(Nil, Error) {
  case r {
    Ok(_) -> Ok(Nil)
    Error(e) -> Error(e)
  }
}
