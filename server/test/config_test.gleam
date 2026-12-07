import config
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should

fn lookup_of(pairs: List(#(String, String))) -> config.Lookup {
  fn(name: String) {
    case list.key_find(pairs, name) {
      Ok(value) -> Ok(value)
      Error(_) -> Error(Nil)
    }
  }
}

// --- Defaults: strict local-first mode ---

pub fn defaults_when_env_missing_test() {
  let cfg = config.from_lookup(lookup_of([]))
  cfg.host |> should.equal("127.0.0.1")
  cfg.port |> should.equal(4180)
  cfg.trusted_origins |> should.equal([])
}

pub fn blank_env_values_fall_back_to_defaults_test() {
  let cfg =
    config.from_lookup(
      lookup_of([
        #("HEXGLASS_HOST", "   "),
        #("HEXGLASS_PORT", "not-a-port"),
        #("HEXGLASS_TRUSTED_ORIGINS", ""),
      ]),
    )
  cfg.host |> should.equal("127.0.0.1")
  cfg.port |> should.equal(4180)
  cfg.trusted_origins |> should.equal([])
}

// --- Env overrides ---

pub fn host_and_port_parsed_test() {
  let cfg =
    config.from_lookup(
      lookup_of([
        #("HEXGLASS_HOST", "0.0.0.0"),
        #("HEXGLASS_PORT", "8080"),
      ]),
    )
  cfg.host |> should.equal("0.0.0.0")
  cfg.port |> should.equal(8080)
}

pub fn negative_or_zero_port_falls_back_test() {
  let cfg = config.from_lookup(lookup_of([#("HEXGLASS_PORT", "0")]))
  cfg.port |> should.equal(4180)
}

// --- Trusted origins parsing (comma-separated, trimmed, lowercased) ---

pub fn trusted_origins_parse_test() {
  let cfg =
    config.from_lookup(
      lookup_of([
        #(
          "HEXGLASS_TRUSTED_ORIGINS",
          " HTTPS://Hexglass.gg , http://b.example:1234, , http://b.example:1234 ",
        ),
      ]),
    )
  cfg.trusted_origins
  |> should.equal(["https://hexglass.gg", "http://b.example:1234"])
}

// --- Origin -> host helpers ---

pub fn origin_host_strips_scheme_and_path_test() {
  config.origin_host("HTTPS://Hexglass.gg/some/path")
  |> should.equal("hexglass.gg")

  config.origin_host("http://192.168.1.50:1234")
  |> should.equal("192.168.1.50:1234")
}

pub fn host_trusted_matches_origin_host_test() {
  let cfg =
    config.Config(
      host: "127.0.0.1",
      port: 4180,
      db_path: "hexglass.db",
      seed_demo: True,
      sync_interval_min: 0,
      trusted_origins: [
        "https://hexglass.gg",
        "http://192.168.1.50:1234",
      ],
      api_token: None,
      group_sync_secret: None,
      group_secret_version: 1,
      supabase: None,
    )
  config.host_trusted(cfg, "hexglass.gg") |> should.be_true
  config.host_trusted(cfg, "  Hexglass.GG ") |> should.be_true
  config.host_trusted(cfg, "192.168.1.50:1234") |> should.be_true
  config.host_trusted(cfg, "evil.example") |> should.be_false
}

pub fn origin_trusted_is_exact_match_test() {
  let cfg =
    config.Config(
      host: "127.0.0.1",
      port: 4180,
      db_path: "hexglass.db",
      seed_demo: True,
      sync_interval_min: 0,
      trusted_origins: [
        "https://hexglass.gg",
      ],
      api_token: None,
      group_sync_secret: None,
      group_secret_version: 1,
      supabase: None,
    )
  config.origin_trusted(cfg, "https://hexglass.gg") |> should.be_true
  config.origin_trusted(cfg, "https://evil.example") |> should.be_false
  config.origin_trusted(cfg, "https://hexglass.gg.evil.example")
  |> should.be_false
}

pub fn local_config_has_no_trusted_origins_test() {
  let cfg = config.local()
  cfg.host |> should.equal("127.0.0.1")
  cfg.port |> should.equal(4180)
  cfg.trusted_origins |> should.equal([])
}

// T-114: the SQLite path is configurable, so the DB no longer depends on the
// working directory of whoever starts the server.
pub fn db_path_defaults_and_overrides_test() {
  config.from_lookup(lookup_of([])).db_path |> should.equal("hexglass.db")
  config.from_lookup(lookup_of([#("HEXGLASS_DB_PATH", "  ")])).db_path
  |> should.equal("hexglass.db")
  config.from_lookup(lookup_of([#("HEXGLASS_DB_PATH", "/data/hg.db")])).db_path
  |> should.equal("/data/hg.db")
}

// T-093: demo seeding defaults on only in local mode.
pub fn seed_demo_defaults_test() {
  config.from_lookup(lookup_of([])).seed_demo |> should.be_true
  config.from_lookup(
    lookup_of([#("HEXGLASS_TRUSTED_ORIGINS", "https://hexglass.gg")]),
  ).seed_demo
  |> should.be_false
  config.from_lookup(
    lookup_of([
      #("HEXGLASS_TRUSTED_ORIGINS", "https://hexglass.gg"),
      #("HEXGLASS_SEED_DEMO", "1"),
    ]),
  ).seed_demo
  |> should.be_true
  config.from_lookup(lookup_of([#("HEXGLASS_SEED_DEMO", "0")])).seed_demo
  |> should.be_false
}

// T-099: the scheduled sync is off unless a positive interval is set.
pub fn sync_interval_defaults_off_test() {
  config.from_lookup(lookup_of([])).sync_interval_min |> should.equal(0)
  config.from_lookup(lookup_of([#("HEXGLASS_SYNC_INTERVAL_MIN", "30")])).sync_interval_min
  |> should.equal(30)
  config.from_lookup(lookup_of([#("HEXGLASS_SYNC_INTERVAL_MIN", "-5")])).sync_interval_min
  |> should.equal(0)
}

pub fn api_token_and_group_sync_secret_env_parsing_test() {
  let empty = config.from_lookup(lookup_of([]))
  empty.api_token |> should.equal(None)
  empty.group_sync_secret |> should.equal(None)

  let blank =
    config.from_lookup(
      lookup_of([
        #("HEXGLASS_API_TOKEN", "   "),
        #("HEXGLASS_GROUP_SYNC_SECRET", ""),
      ]),
    )
  blank.api_token |> should.equal(None)
  blank.group_sync_secret |> should.equal(None)

  let set =
    config.from_lookup(
      lookup_of([
        #("HEXGLASS_API_TOKEN", " s3cr3t-tok "),
        #("HEXGLASS_GROUP_SYNC_SECRET", " grp-hmac-key "),
      ]),
    )
  set.api_token |> should.equal(Some("s3cr3t-tok"))
  set.group_sync_secret |> should.equal(Some("grp-hmac-key"))
}
