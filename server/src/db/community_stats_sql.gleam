//// How community comps have done in synced matches. A board counts for a
//// comp when it fields every one of the comp's core champions; demo rows
//// never count.

import db/scoped_queries
import gleam/dict
import gleam/dynamic/decode
import gleam/list
import gleam/result
import gleam/string
import sqlight.{type Connection, type Error}

/// For each list of core champion ids, the placements of the boards that
/// fielded all of them. An empty core matches nothing.
pub fn placements(
  conn: Connection,
  cores: List(List(String)),
) -> Result(List(List(Int)), Error) {
  let ids = cores |> list.flatten |> list.unique
  use boards <- result.map(case ids {
    [] -> Ok([])
    _ -> {
      let row = {
        use match_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use placement <- decode.field(2, decode.int)
        use unit_id <- decode.field(3, decode.string)
        decode.success(#(match_id <> "|" <> puuid, placement, unit_id))
      }
      sqlight.query(
        "SELECT u.match_id, u.puuid, m.placement, u.unit_id "
          <> "FROM match_units u JOIN matches m "
          <> "ON m.match_id = u.match_id AND m.puuid = u.puuid "
          <> "WHERE m.is_demo = 0 AND "
          <> scoped_queries.visible_rows_sql("m")
          <> " AND u.unit_id IN ("
          <> string.join(list.map(ids, fn(_) { "?" }), ", ")
          <> ")",
        on: conn,
        with: list.map(ids, sqlight.text),
        expecting: row,
      )
      |> result.map(fn(rows) {
        rows
        |> list.group(fn(r) { r.0 })
        |> dict.values
        |> list.filter_map(fn(group) {
          case group {
            [first, ..] -> Ok(#(first.1, list.map(group, fn(r) { r.2 })))
            [] -> Error(Nil)
          }
        })
      })
    }
  })
  list.map(cores, fn(core) {
    case core {
      [] -> []
      _ ->
        list.filter_map(boards, fn(board) {
          case list.all(core, list.contains(board.1, _)) {
            True -> Ok(board.0)
            False -> Error(Nil)
          }
        })
    }
  })
}
