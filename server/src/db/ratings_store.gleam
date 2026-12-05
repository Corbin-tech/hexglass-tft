//// T-135 & T-138: Persistence for per-patch Plackett-Luce comp ratings and
//// conditional-logit board model weights in SQLite.

import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/list
import gleam/result
import hexglass/ratings.{type PlRating, PlRating}
import sqlight.{type Connection, type Error}

pub fn ensure_tables(conn: Connection) -> Result(Nil, Error) {
  let sql =
    "CREATE TABLE IF NOT EXISTS comp_pl_ratings (
       patch TEXT NOT NULL,
       comp_id TEXT NOT NULL,
       pi REAL NOT NULL,
       elo REAL NOT NULL,
       PRIMARY KEY (patch, comp_id)
     );
     CREATE TABLE IF NOT EXISTS board_model_weights (
       patch TEXT NOT NULL,
       feature_idx INTEGER NOT NULL,
       weight REAL NOT NULL,
       PRIMARY KEY (patch, feature_idx)
     );"
  sqlight.exec(sql, on: conn)
}

/// Saves converged Plackett-Luce comp ratings for `patch`.
pub fn save_pl_ratings(
  conn: Connection,
  patch: String,
  items: List(PlRating),
) -> Result(Nil, Error) {
  use _ <- result.try(ensure_tables(conn))
  list.try_each(items, fn(r) {
    sqlight.query(
      "INSERT INTO comp_pl_ratings (patch, comp_id, pi, elo)
       VALUES (?, ?, ?, ?)
       ON CONFLICT(patch, comp_id) DO UPDATE SET pi = excluded.pi, elo = excluded.elo",
      on: conn,
      with: [
        sqlight.text(patch),
        sqlight.text(r.entity_id),
        sqlight.float(r.pi),
        sqlight.float(r.elo),
      ],
      expecting: decode.success(Nil),
    )
    |> result.replace(Nil)
  })
}

/// Loads persisted Plackett-Luce Elo ratings for `patch` keyed by `comp_id`.
pub fn load_pl_ratings(
  conn: Connection,
  patch: String,
) -> Result(Dict(String, PlRating), Error) {
  use _ <- result.try(ensure_tables(conn))
  let dec = {
    use comp_id <- decode.field(0, decode.string)
    use pi <- decode.field(1, decode.float)
    use elo <- decode.field(2, decode.float)
    decode.success(PlRating(entity_id: comp_id, pi:, elo:))
  }
  use rows <- result.try(sqlight.query(
    "SELECT comp_id, pi, elo FROM comp_pl_ratings WHERE patch = ?",
    on: conn,
    with: [sqlight.text(patch)],
    expecting: dec,
  ))
  Ok(
    list.fold(rows, dict.new(), fn(acc, r) { dict.insert(acc, r.entity_id, r) }),
  )
}

/// Saves fitted conditional-logit board model weights for `patch` (T-138).
pub fn save_board_weights(
  conn: Connection,
  patch: String,
  weights: List(Float),
) -> Result(Nil, Error) {
  use _ <- result.try(ensure_tables(conn))
  weights
  |> list.index_map(fn(w, idx) { #(idx, w) })
  |> list.try_each(fn(pair) {
    sqlight.query(
      "INSERT INTO board_model_weights (patch, feature_idx, weight)
       VALUES (?, ?, ?)
       ON CONFLICT(patch, feature_idx) DO UPDATE SET weight = excluded.weight",
      on: conn,
      with: [
        sqlight.text(patch),
        sqlight.int(pair.0),
        sqlight.float(pair.1),
      ],
      expecting: decode.success(Nil),
    )
    |> result.replace(Nil)
  })
}

/// Loads persisted conditional-logit board model weights ordered by feature index.
pub fn load_board_weights(
  conn: Connection,
  patch: String,
) -> Result(List(Float), Error) {
  use _ <- result.try(ensure_tables(conn))
  let dec = {
    use w <- decode.field(0, decode.float)
    decode.success(w)
  }
  sqlight.query(
    "SELECT weight FROM board_model_weights WHERE patch = ? ORDER BY feature_idx ASC",
    on: conn,
    with: [sqlight.text(patch)],
    expecting: dec,
  )
}
