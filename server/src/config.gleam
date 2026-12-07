//// Runtime configuration for the Hexglass server.
////
//// Local-first by default: binds 127.0.0.1:4180 and accepts only loopback
//// Host/Origin pairs (the security-audit F-1 guard). Deployment later flips
//// exactly two env knobs — bind address and a trusted-origin allowlist —
//// without code changes:
////
////   HEXGLASS_HOST=0.0.0.0 \
////   HEXGLASS_PORT=4180 \
////   HEXGLASS_TRUSTED_ORIGINS="https://hexglass.gg" gleam run
////
//// `HEXGLASS_RIOT_KEY` is read separately by `ingest/riot_http` and must
//// never be committed (`.env` is gitignored).

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string

pub type Config {
  Config(
    /// Interface to bind, e.g. `127.0.0.1` (default, local-only) or `0.0.0.0`.
    host: String,
    /// TCP port for the API server.
    port: Int,
    /// SQLite file path. Relative paths resolve against the server's cwd.
    db_path: String,
    /// T-093: seed demo rows on boot. Default: on in local mode, off when
    /// trusted origins are set (a deploy). `HEXGLASS_SEED_DEMO=1|0` overrides.
    seed_demo: Bool,
    /// T-099: minutes between scheduled live syncs (0 = off), from
    /// `HEXGLASS_SYNC_INTERVAL_MIN`.
    sync_interval_min: Int,
    /// Lowercased full origins (`scheme://host[:port]`) allowed to call the
    /// API from a browser. Empty = strict local mode: only loopback hosts and
    /// local dev/Tauri origins are accepted.
    trusted_origins: List(String),
    /// Optional bearer token (`HEXGLASS_API_TOKEN`) protecting all mutating
    /// and crawl-trigger endpoints. Required (fail-closed) whenever
    /// `trusted_origins` is non-empty.
    api_token: Option(String),
    /// Server-side HMAC secret (`HEXGLASS_GROUP_SYNC_SECRET`) used by
    /// `POST /api/group/verify-sync` instead of any caller-supplied secret.
    group_sync_secret: Option(String),
    /// T-133: version of the current group secret
    /// (`HEXGLASS_GROUP_SECRET_VERSION`, default 1). Rotating the secret
    /// with a new version removes members who do not get the new one.
    group_secret_version: Int,
    /// Community sign-in: the Supabase project URL (`HEXGLASS_SUPABASE_URL`,
    /// https only) and its publishable key (`HEXGLASS_SUPABASE_ANON_KEY`).
    /// Both unset = accounts are off. The service-role key is never read.
    supabase: Option(Supabase),
  )
}

pub type Supabase {
  Supabase(url: String, anon_key: String)
}

pub type Lookup =
  fn(String) -> Result(String, Nil)

pub const default_host = "127.0.0.1"

pub const default_port = 4180

pub const default_db_path = "hexglass.db"

pub const env_host = "HEXGLASS_HOST"

pub const env_port = "HEXGLASS_PORT"

pub const env_trusted_origins = "HEXGLASS_TRUSTED_ORIGINS"

pub const env_db_path = "HEXGLASS_DB_PATH"

pub const env_seed_demo = "HEXGLASS_SEED_DEMO"

pub const env_sync_interval = "HEXGLASS_SYNC_INTERVAL_MIN"

pub const env_api_token = "HEXGLASS_API_TOKEN"

pub const env_group_sync_secret = "HEXGLASS_GROUP_SYNC_SECRET"

pub const env_group_secret_version = "HEXGLASS_GROUP_SECRET_VERSION"

pub const env_supabase_url = "HEXGLASS_SUPABASE_URL"

pub const env_supabase_anon_key = "HEXGLASS_SUPABASE_ANON_KEY"

/// The strict local-first default used by tests and offline tooling.
pub fn local() -> Config {
  Config(
    host: default_host,
    port: default_port,
    db_path: default_db_path,
    seed_demo: True,
    sync_interval_min: 0,
    trusted_origins: [],
    api_token: None,
    group_sync_secret: None,
    group_secret_version: 1,
    supabase: None,
  )
}

@external(erlang, "hexglass_http_ffi", "get_env")
fn ffi_get_env(name: String) -> Result(String, Nil)

/// Reads runtime config from the process environment. Missing or invalid
/// values fall back to the strict local-first defaults — an unconfigured
/// deploy is always safe, never publicly exposed.
pub fn from_env() -> Config {
  from_lookup(ffi_get_env)
}

pub fn from_lookup(lookup: Lookup) -> Config {
  let host = case lookup(env_host) {
    Ok(raw) -> {
      let trimmed = string.trim(raw)
      case trimmed == "" {
        True -> default_host
        False -> trimmed
      }
    }
    Error(_) -> default_host
  }

  let port = case lookup(env_port) {
    Ok(raw) ->
      case int.parse(string.trim(raw)) {
        Ok(port) if port > 0 -> port
        _ -> default_port
      }
    Error(_) -> default_port
  }

  let trusted_origins = case lookup(env_trusted_origins) {
    Ok(raw) -> parse_trusted_origins(raw)
    Error(_) -> []
  }

  let db_path = case lookup(env_db_path) {
    Ok(raw) ->
      case string.trim(raw) {
        "" -> default_db_path
        path -> path
      }
    Error(_) -> default_db_path
  }

  let seed_demo = case lookup(env_seed_demo) {
    Ok(raw) ->
      case string.lowercase(string.trim(raw)) {
        "1" | "true" | "yes" -> True
        "0" | "false" | "no" -> False
        _ -> trusted_origins == []
      }
    Error(_) -> trusted_origins == []
  }

  let sync_interval_min = case lookup(env_sync_interval) {
    Ok(raw) ->
      case int.parse(string.trim(raw)) {
        Ok(n) if n > 0 -> n
        _ -> 0
      }
    Error(_) -> 0
  }

  let api_token = optional_non_empty(lookup(env_api_token))
  let group_sync_secret = optional_non_empty(lookup(env_group_sync_secret))

  Config(
    host:,
    port:,
    db_path:,
    seed_demo:,
    sync_interval_min:,
    trusted_origins:,
    api_token:,
    group_sync_secret:,
    group_secret_version: case
      optional_non_empty(lookup(env_group_secret_version))
    {
      Some(raw) ->
        case int.parse(string.trim(raw)) {
          Ok(v) if v > 0 -> v
          _ -> 1
        }
      None -> 1
    },
    supabase: parse_supabase(
      optional_non_empty(lookup(env_supabase_url)),
      optional_non_empty(lookup(env_supabase_anon_key)),
    ),
  )
}

/// Accounts need both values, and the URL must be a bare https origin so a
/// session token is never sent in clear text or to an unexpected path.
pub fn parse_supabase(
  url: Option(String),
  anon_key: Option(String),
) -> Option(Supabase) {
  case url, anon_key {
    Some(raw), Some(key) -> {
      let origin = case string.ends_with(raw, "/") {
        True -> string.drop_end(raw, 1)
        False -> raw
      }
      case origin {
        "https://" <> host ->
          case
            host != ""
            && !string.contains(host, "/")
            && !string.contains(host, "@")
            && !string.contains(host, "?")
            && !string.contains(host, "#")
          {
            True -> Some(Supabase(url: origin, anon_key: key))
            False -> None
          }
        _ -> None
      }
    }
    _, _ -> None
  }
}

fn optional_non_empty(raw: Result(String, Nil)) -> Option(String) {
  case raw {
    Ok(v) ->
      case string.trim(v) {
        "" -> None
        trimmed -> Some(trimmed)
      }
    Error(_) -> None
  }
}

/// Parses a comma-separated origin list: trims, lowercases, drops empties,
/// and deduplicates. Example input: `" https://Hexglass.gg, http://a:1234 "`.
pub fn parse_trusted_origins(raw: String) -> List(String) {
  raw
  |> string.split(",")
  |> list.map(fn(origin) { string.lowercase(string.trim(origin)) })
  |> list.filter(fn(origin) { origin != "" })
  |> list.unique
}

/// Host(+port) part of an origin: `HTTPS://Host.example/path` -> `host.example`.
/// Non-default ports are significant: `http://host:1234` -> `host:1234`.
pub fn origin_host(origin: String) -> String {
  origin
  |> string.trim
  |> string.lowercase
  |> strip_scheme
  |> take_before_slash
}

fn strip_scheme(origin: String) -> String {
  case string.split_once(origin, "://") {
    Ok(#(_scheme, rest)) -> rest
    Error(_) -> origin
  }
}

fn take_before_slash(origin: String) -> String {
  case string.split_once(origin, "/") {
    Ok(#(host, _path)) -> host
    Error(_) -> origin
  }
}

/// True when a Host header value names one of the trusted origins' hosts.
/// Exact host match only — `hexglass.gg.evil.example` never satisfies
/// `hexglass.gg`.
pub fn host_trusted(cfg: Config, host_header: String) -> Bool {
  let host = string.lowercase(string.trim(host_header))
  list.any(cfg.trusted_origins, fn(origin) { origin_host(origin) == host })
}

/// True when an Origin header value is an exact trusted entry (after
/// trim/lowercase). Browser origins are compared as full scheme+host[:port].
pub fn origin_trusted(cfg: Config, origin_header: String) -> Bool {
  list.contains(
    cfg.trusted_origins,
    string.lowercase(string.trim(origin_header)),
  )
}
