import db/migrate
import db/seed
import gleam/erlang/process
import gleam/io
import mist
import sqlight
import web/handlers.{Context}
import web/router
import wisp
import wisp/wisp_mist

pub fn main() {
  wisp.configure_logger()
  let secret_key_base = wisp.random_string(64)

  let assert Ok(conn) = sqlight.open("hexglass.db")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(inserted) = seed.seed_demo_if_empty(conn)
  io.println(seed.format_seed_notice(inserted))

  let ctx = Context(conn: conn, local_puuid: "local_player")

  let assert Ok(_) =
    wisp_mist.handler(
      fn(req) { router.handle_request(req, ctx) },
      secret_key_base,
    )
    |> mist.new
    |> mist.bind("127.0.0.1")
    |> mist.port(4180)
    |> mist.start

  process.sleep_forever()
}
