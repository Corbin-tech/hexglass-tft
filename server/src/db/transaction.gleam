import db/comps_cache
import gleam/dynamic/decode
import gleam/result
import gleam/uri
import sqlight.{type Connection, type Error}

pub fn write(
  conn: Connection,
  run: fn(Connection) -> Result(a, Error),
) -> Result(a, Error) {
  write_with(conn, fn(error) { error }, run)
}

pub fn write_with(
  conn: Connection,
  map_error: fn(Error) -> e,
  run: fn(Connection) -> Result(a, e),
) -> Result(a, e) {
  use files <- result.try(
    sqlight.query(
      "SELECT file FROM pragma_database_list WHERE name = 'main'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.string),
    )
    |> result.map_error(map_error),
  )

  case files {
    [file] if file != "" -> {
      // Other HTTP requests share conn and must not join this transaction.
      use writer <- result.try(
        sqlight.open("file:" <> uri.percent_encode(file) <> "?mode=rw")
        |> result.map_error(map_error),
      )
      // T-132: the writer gets the same per-connection settings.
      let written =
        sqlight.exec(
          "PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;",
          writer,
        )
        |> result.map_error(map_error)
        |> result.try(fn(_) { transact(writer, map_error, run) })
      let closed = sqlight.close(writer)
      use value <- result.try(written)
      closed |> result.map_error(map_error) |> result.replace(value)
    }
    _ -> transact(conn, map_error, run)
  }
}

fn transact(
  conn: Connection,
  map_error: fn(Error) -> e,
  run: fn(Connection) -> Result(a, e),
) -> Result(a, e) {
  use _ <- result.try(
    sqlight.exec("BEGIN IMMEDIATE", conn) |> result.map_error(map_error),
  )
  let written =
    run(conn)
    |> result.try(fn(value) {
      use _ <- result.try(
        sqlight.exec("COMMIT", conn) |> result.map_error(map_error),
      )
      // Data changed: invalidate every cached aggregate payload.
      comps_cache.bump()
      Ok(value)
    })

  case written {
    Ok(_) -> written
    Error(_) -> {
      let _ = sqlight.exec("ROLLBACK", conn)
      written
    }
  }
}
