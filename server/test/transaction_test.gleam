import db/transaction
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/int
import gleam/uri
import gleeunit/should
import sqlight

@external(erlang, "erlang", "unique_integer")
fn unique_integer() -> Int

@external(erlang, "file", "delete")
fn delete_file(path: String) -> Dynamic

pub fn write_reopens_the_same_database_with_a_unicode_path_test() {
  let path =
    ".hexglass-transaction-" <> int.to_string(unique_integer()) <> "-José+#.db"
  let assert Ok(conn) = sqlight.open("file:" <> uri.percent_encode(path))
  let assert Ok(Nil) =
    sqlight.exec("CREATE TABLE board(id INTEGER NOT NULL)", conn)
  let written =
    transaction.write(conn, fn(writer) {
      sqlight.exec("INSERT INTO board VALUES (1)", writer)
    })
  let rows =
    sqlight.query(
      "SELECT id FROM board",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  let assert Ok(Nil) = sqlight.close(conn)
  let _ = delete_file(path)

  written |> should.equal(Ok(Nil))
  rows |> should.equal(Ok([1]))
}
