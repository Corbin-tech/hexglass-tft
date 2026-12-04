import db/scoped_queries.{type ProfileScope}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import hexglass/codec
import hexglass/domain.{type SavedBookmark, SavedBookmark}
import sqlight.{type Connection, type Error}

/// T-130: bookmarks are private; every call carries the profile scope.
pub fn list_bookmarks(
  conn: Connection,
  scope: ProfileScope,
) -> Result(List(SavedBookmark), Error) {
  let row_decoder = {
    use id <- decode.field(0, decode.string)
    use label <- decode.field(1, decode.string)
    use follow_int <- decode.field(2, decode.int)
    use query_json <- decode.field(3, decode.string)
    decode.success(#(id, label, follow_int == 1, query_json))
  }

  use rows <- result.try(sqlight.query(
    "SELECT id, label, follow_live_patch, query_json FROM bookmarks
     WHERE owner_profile_id = ? ORDER BY created_at DESC",
    on: conn,
    with: [sqlight.text(scoped_queries.profile_id(scope))],
    expecting: row_decoder,
  ))

  let bookmarks =
    list.filter_map(rows, fn(row) {
      let #(id, label, follow_live_patch, query_json) = row
      case json.parse(query_json, codec.explorer_query_decoder()) {
        Ok(query) -> Ok(SavedBookmark(id:, label:, follow_live_patch:, query:))
        Error(_) -> Error(Nil)
      }
    })

  Ok(bookmarks)
}

pub fn upsert_bookmark(
  conn: Connection,
  scope: ProfileScope,
  bookmark: SavedBookmark,
  created_at_unix: Int,
) -> Result(Nil, Error) {
  let follow_int = case bookmark.follow_live_patch {
    True -> 1
    False -> 0
  }
  let query_json = codec.encode_explorer_query(bookmark.query) |> json.to_string

  sqlight.query(
    // An id owned by another profile is left untouched (no cross-profile
    // overwrite).
    "INSERT INTO bookmarks (id, label, follow_live_patch, query_json, created_at, owner_profile_id)
     VALUES (?, ?, ?, ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET label = excluded.label,
       follow_live_patch = excluded.follow_live_patch,
       query_json = excluded.query_json, created_at = excluded.created_at
     WHERE bookmarks.owner_profile_id = excluded.owner_profile_id",
    on: conn,
    with: [
      sqlight.text(bookmark.id),
      sqlight.text(bookmark.label),
      sqlight.int(follow_int),
      sqlight.text(query_json),
      sqlight.int(created_at_unix),
      sqlight.text(scoped_queries.profile_id(scope)),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

pub fn delete_bookmark(
  conn: Connection,
  scope: ProfileScope,
  id: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "DELETE FROM bookmarks WHERE id = ? AND owner_profile_id = ?",
    on: conn,
    with: [sqlight.text(id), sqlight.text(scoped_queries.profile_id(scope))],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}
