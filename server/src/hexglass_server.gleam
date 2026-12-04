import config
import db/migrate
import db/seed
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/option.{None}
import gleam/string
import mist
import sqlight
import sync/live_sync_job
import web/handlers.{Context}
import web/router
import wisp
import wisp/wisp_mist

pub fn main() {
  wisp.configure_logger()
  let secret_key_base = wisp.random_string(64)
  let cfg = config.from_env()

  let assert Ok(conn) = sqlight.open(cfg.db_path)
  // T-132: connection settings, the ATTACHed cache database, the integrity
  // gate, a backup before any migration, then the weekly backup.
  let assert Ok(Nil) = migrate.configure(conn)
  let assert Ok(Nil) =
    migrate.attach_cache(conn, migrate.cache_path_for(cfg.db_path))
  case migrate.integrity_ok(conn) {
    Ok(Nil) -> Nil
    Error(reason) -> panic as { "Refusing to open the database: " <> reason }
  }
  let file_db = cfg.db_path != ":memory:"
  let backups = migrate.backup_dir_for(cfg.db_path)
  let now = unix_now()
  // Back up any existing database (including a pre-versioning one at
  // user_version 0) before migrating it; a brand-new file has nothing to lose.
  case file_db, migrate.has_user_tables(conn), migrate.needs_migration(conn) {
    True, Ok(True), Ok(True) ->
      case migrate.take_backup(conn, backups, now) {
        Ok(path) -> io.println("Pre-migration backup: " <> path)
        Error(reason) -> io.println("Pre-migration backup failed: " <> reason)
      }
    _, _, _ -> Nil
  }
  let assert Ok(Nil) = migrate.up(conn)
  case migrate.verify_checksums(conn) {
    Ok([]) -> Nil
    Ok(changed) ->
      io.println(
        "Warning: migration checksums differ for versions "
        <> string.inspect(changed),
      )
    Error(_) -> Nil
  }
  case file_db {
    True ->
      case migrate.maybe_weekly_backup(conn, backups, now) {
        Ok(Ok(path)) -> io.println("Weekly backup: " <> path)
        Ok(Error(Nil)) -> Nil
        Error(reason) -> io.println("Weekly backup failed: " <> reason)
      }
    False -> Nil
  }
  case cfg.seed_demo {
    True -> {
      let assert Ok(inserted) = seed.seed_demo_if_empty(conn)
      io.println(seed.format_seed_notice(inserted))
    }
    False ->
      io.println("Hexglass demo seed off (HEXGLASS_SEED_DEMO / trusted mode).")
  }
  io.println(listen_notice(cfg))

  let ctx = Context(conn: conn, local_puuid: "local_player", config: cfg)
  start_sync_schedule(conn, cfg.sync_interval_min)

  let assert Ok(_) =
    wisp_mist.handler(
      fn(req) { router.handle_request(req, ctx) },
      secret_key_base,
    )
    |> mist.new
    |> mist.bind(cfg.host)
    |> mist.port(cfg.port)
    |> mist.start

  process.sleep_forever()
}

fn listen_notice(cfg: config.Config) -> String {
  let mode = case cfg.trusted_origins {
    [] -> "local-only (loopback Host/Origin enforced)"
    _ -> "trusted origins: " <> string.join(cfg.trusted_origins, ", ")
  }
  "Hexglass API on http://"
  <> cfg.host
  <> ":"
  <> int.to_string(cfg.port)
  <> " — "
  <> mode
}

/// T-099: optional scheduled crawl (default region and limits). A tick that
/// finds a job already running is skipped.
fn start_sync_schedule(conn: sqlight.Connection, minutes: Int) -> Nil {
  case minutes > 0 {
    False -> Nil
    True -> {
      process.spawn(fn() { sync_tick(conn, minutes) })
      io.println(
        "Hexglass scheduled live sync every "
        <> int.to_string(minutes)
        <> " min",
      )
    }
  }
}

fn sync_tick(conn: sqlight.Connection, minutes: Int) -> Nil {
  process.sleep(minutes * 60_000)
  let _ =
    live_sync_job.start(handlers.live_sync_run(conn, "oc1", 5, 5, None, None))
  sync_tick(conn, minutes)
}

@external(erlang, "os", "system_time")
fn system_time(unit: SecondUnit) -> Int

type SecondUnit {
  Second
}

fn unix_now() -> Int {
  system_time(Second)
}
