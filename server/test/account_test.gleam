//// Community account flows, offline: the sign-in service is a fake sender.

import account/supabase.{type Request}
import config
import db/account_store
import db/migrate
import gleam/json
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import sqlight
import web/account

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn cfg() -> config.Config {
  config.Config(
    ..config.local(),
    supabase: Some(config.Supabase(
      url: "https://project.example",
      anon_key: "anon-key",
    )),
  )
}

const session_json =
  "{\"access_token\":\"access-1\",\"refresh_token\":\"refresh-1\",\"expires_in\":3600,\"user\":{\"id\":\"user-1\",\"email\":\"a@example.com\"}}"

const profile_json =
  "[{\"handle\":\"player_abc123\",\"display_name\":\"New player\"}]"

/// Answers by URL fragment; anything unexpected fails the network call.
fn sender(routes: List(#(String, #(Int, String)))) -> supabase.Sender {
  fn(req: Request) {
    case routes {
      [] -> Error(Nil)
      _ -> find(routes, req.url)
    }
  }
}

fn find(
  routes: List(#(String, #(Int, String))),
  url: String,
) -> Result(#(Int, String), Nil) {
  case routes {
    [] -> Error(Nil)
    [#(fragment, answer), ..rest] ->
      case string.contains(url, fragment) {
        True -> Ok(answer)
        False -> find(rest, url)
      }
  }
}

fn signed_in(conn: sqlight.Connection) -> Nil {
  let #(status, _) =
    account.email_verify(
      conn,
      cfg(),
      sender([
        #("/auth/v1/verify", #(200, session_json)),
        #("/rest/v1/profiles", #(200, profile_json)),
      ]),
      "{\"email\":\" A@Example.com \",\"code\":\"123 456\"}",
      1000,
    )
  status |> should.equal(200)
}

pub fn status_reports_unconfigured_without_a_project_test() {
  let #(status, body) = account.status(db(), config.local(), sender([]), 1000)
  status |> should.equal(200)
  json.to_string(body)
  |> string.contains("\"configured\":false")
  |> should.be_true
}

pub fn accounts_are_off_on_a_shared_server_test() {
  let shared =
    config.Config(..cfg(), trusted_origins: ["https://hexglass.example"])
  account.enabled(shared) |> should.equal(None)
  let #(status, _) = account.discord_start(db(), shared, 1000)
  status |> should.equal(503)
}

pub fn email_code_signs_in_and_never_returns_tokens_test() {
  let conn = db()
  let #(status, body) =
    account.email_verify(
      conn,
      cfg(),
      sender([
        #("/auth/v1/verify", #(200, session_json)),
        #("/rest/v1/profiles", #(200, profile_json)),
      ]),
      "{\"email\":\"a@example.com\",\"code\":\"123456\"}",
      1000,
    )
  status |> should.equal(200)
  let text = json.to_string(body)
  text |> string.contains("\"signed_in\":true") |> should.be_true
  text |> string.contains("\"needs_handle\":true") |> should.be_true
  text |> string.contains("access-1") |> should.be_false
  text |> string.contains("refresh-1") |> should.be_false
  let assert Ok(Some(s)) = account_store.get(conn)
  s.expires_at |> should.equal(4600)
  s.handle |> should.equal("player_abc123")
}

pub fn wrong_code_is_a_plain_error_test() {
  let conn = db()
  let #(status, body) =
    account.email_verify(
      conn,
      cfg(),
      sender([
        #(
          "/auth/v1/verify",
          #(
            403,
            "{\"code\":403,\"error_code\":\"otp_expired\",\"msg\":\"Token has expired or is invalid\"}",
          ),
        ),
      ]),
      "{\"email\":\"a@example.com\",\"code\":\"000000\"}",
      1000,
    )
  status |> should.equal(400)
  json.to_string(body)
  |> string.contains("wrong or has expired")
  |> should.be_true
  account_store.get(conn) |> should.equal(Ok(None))
}

pub fn bad_email_and_code_never_reach_the_service_test() {
  let #(s1, _) =
    account.email_start(db(), cfg(), sender([]), "{\"email\":\"nope\"}", 1000)
  s1 |> should.equal(400)
  let #(s2, _) =
    account.email_verify(
      db(),
      cfg(),
      sender([]),
      "{\"email\":\"a@example.com\",\"code\":\"12ab\"}",
      1000,
    )
  s2 |> should.equal(400)
}

pub fn expiring_session_is_refreshed_test() {
  let conn = db()
  signed_in(conn)
  let refreshed =
    "{\"access_token\":\"access-2\",\"refresh_token\":\"refresh-2\",\"expires_in\":3600,\"user\":{\"id\":\"user-1\",\"email\":\"a@example.com\"}}"
  let #(status, _) =
    account.status(
      conn,
      cfg(),
      sender([#("grant_type=refresh_token", #(200, refreshed))]),
      4590,
    )
  status |> should.equal(200)
  let assert Ok(Some(s)) = account_store.get(conn)
  s.access_token |> should.equal("access-2")
  s.refresh_token |> should.equal("refresh-2")
  s.handle |> should.equal("player_abc123")
}

pub fn refused_refresh_signs_out_but_offline_keeps_the_session_test() {
  let conn = db()
  signed_in(conn)
  // No network: still signed in.
  let #(_, offline) = account.status(conn, cfg(), sender([]), 9000)
  json.to_string(offline)
  |> string.contains("\"signed_in\":true")
  |> should.be_true
  // Refused: the session is gone.
  let #(_, refused) =
    account.status(
      conn,
      cfg(),
      sender([
        #(
          "grant_type=refresh_token",
          #(
            400,
            "{\"error_code\":\"refresh_token_not_found\",\"msg\":\"Invalid Refresh Token\"}",
          ),
        ),
      ]),
      9000,
    )
  json.to_string(refused)
  |> string.contains("\"signed_in\":false")
  |> should.be_true
  account_store.get(conn) |> should.equal(Ok(None))
}

pub fn discord_start_returns_a_pkce_url_test() {
  let conn = db()
  let #(status, body) = account.discord_start(conn, cfg(), 1000)
  status |> should.equal(200)
  let text = json.to_string(body)
  text
  |> string.contains(
    "https://project.example/auth/v1/authorize?provider=discord",
  )
  |> should.be_true
  text |> string.contains("code_challenge_method=s256") |> should.be_true
  text
  |> string.contains(
    "redirect_to=http%3A%2F%2F127.0.0.1%3A4180%2Fapi%2Faccount%2Fcallback",
  )
  |> should.be_true
  // The verifier itself is never in the URL, only its hash.
  let assert Ok(Some(verifier)) = account_store.pending_pkce(conn, 1000)
  text |> string.contains(verifier) |> should.be_false
  text |> string.contains(supabase.challenge_for(verifier)) |> should.be_true
}

pub fn callback_needs_a_pending_sign_in_and_is_single_use_test() {
  let conn = db()
  let exchange =
    sender([
      #("grant_type=pkce", #(200, session_json)),
      #("/rest/v1/profiles", #(200, profile_json)),
    ])
  // No sign-in was started on this machine.
  account.complete_browser_sign_in(conn, cfg(), exchange, "code", 1000)
  |> should.equal(Error(Nil))
  account_store.get(conn) |> should.equal(Ok(None))

  let _ = account.discord_start(conn, cfg(), 1000)
  account.complete_browser_sign_in(conn, cfg(), exchange, "code", 1100)
  |> should.equal(Ok(Nil))
  // The verifier is spent.
  account.complete_browser_sign_in(conn, cfg(), exchange, "code", 1101)
  |> should.equal(Error(Nil))
}

pub fn callback_rejects_a_stale_or_refused_sign_in_test() {
  let conn = db()
  let exchange = sender([#("grant_type=pkce", #(200, session_json))])
  let _ = account.discord_start(conn, cfg(), 1000)
  account.complete_browser_sign_in(conn, cfg(), exchange, "code", 1000 + 3601)
  |> should.equal(Error(Nil))

  let _ = account.discord_start(conn, cfg(), 2000)
  let refused =
    sender([
      #("grant_type=pkce", #(400, "{\"error_code\":\"bad_code_verifier\"}")),
    ])
  account.complete_browser_sign_in(conn, cfg(), refused, "attacker-code", 2001)
  |> should.equal(Error(Nil))
  account_store.get(conn) |> should.equal(Ok(None))
  // The refused request did not cancel the sign-in in progress.
  account.complete_browser_sign_in(
    conn,
    cfg(),
    sender([
      #("grant_type=pkce", #(200, session_json)),
      #("/rest/v1/profiles", #(200, profile_json)),
    ]),
    "real-code",
    2002,
  )
  |> should.equal(Ok(Nil))
}

pub fn handle_rules_and_taken_handle_test() {
  let conn = db()
  signed_in(conn)
  let #(bad, _) =
    account.update_profile(
      conn,
      cfg(),
      sender([]),
      "{\"handle\":\"no spaces\",\"display_name\":\"A\"}",
      1000,
    )
  bad |> should.equal(400)
  let #(placeholder, _) =
    account.update_profile(
      conn,
      cfg(),
      sender([]),
      "{\"handle\":\"Player_me\",\"display_name\":\"A\"}",
      1000,
    )
  placeholder |> should.equal(400)
  let #(taken, body) =
    account.update_profile(
      conn,
      cfg(),
      sender([
        #(
          "/rest/v1/profiles",
          #(409, "{\"code\":\"23505\",\"message\":\"duplicate key\"}"),
        ),
      ]),
      "{\"handle\":\"Lumen\",\"display_name\":\"Lumen\"}",
      1000,
    )
  taken |> should.equal(409)
  json.to_string(body)
  |> string.contains("That handle is taken.")
  |> should.be_true

  let #(ok, saved) =
    account.update_profile(
      conn,
      cfg(),
      sender([
        #(
          "/rest/v1/profiles",
          #(200, "[{\"handle\":\"Lumen\",\"display_name\":\"Lumen\"}]"),
        ),
      ]),
      "{\"handle\":\" Lumen \",\"display_name\":\"Lumen\"}",
      1000,
    )
  ok |> should.equal(200)
  json.to_string(saved)
  |> string.contains("\"needs_handle\":false")
  |> should.be_true
}

pub fn profile_edit_needs_a_session_test() {
  let #(status, _) =
    account.update_profile(
      db(),
      cfg(),
      sender([]),
      "{\"handle\":\"Lumen\",\"display_name\":\"Lumen\"}",
      1000,
    )
  status |> should.equal(401)
}

pub fn sign_out_clears_locally_even_offline_test() {
  let conn = db()
  signed_in(conn)
  let #(status, body) = account.sign_out(conn, cfg(), sender([]))
  status |> should.equal(200)
  json.to_string(body)
  |> string.contains("\"signed_in\":false")
  |> should.be_true
  account_store.get(conn) |> should.equal(Ok(None))
}

pub fn supabase_config_requires_a_bare_https_origin_test() {
  config.parse_supabase(Some("https://p.supabase.co/"), Some("k"))
  |> should.equal(Some(config.Supabase("https://p.supabase.co", "k")))
  config.parse_supabase(Some("http://p.supabase.co"), Some("k"))
  |> should.equal(None)
  config.parse_supabase(Some("https://p.supabase.co/x"), Some("k"))
  |> should.equal(None)
  config.parse_supabase(Some("https://user@evil.example"), Some("k"))
  |> should.equal(None)
  config.parse_supabase(Some("https://p.supabase.co"), None)
  |> should.equal(None)
}

pub fn accounts_are_off_when_bound_to_the_network_test() {
  account.enabled(config.Config(..cfg(), host: "0.0.0.0"))
  |> should.equal(None)
  account.enabled(cfg()) |> should.be_some
}

pub fn late_writes_do_not_undo_a_sign_out_test() {
  let conn = db()
  signed_in(conn)
  let assert Ok(Some(s)) = account_store.get(conn)
  let assert Ok(Nil) = account_store.clear(conn)
  // A profile save or token refresh that finishes after the sign-out.
  let assert Ok(Nil) =
    account_store.update_existing(
      conn,
      account_store.Session(..s, handle: "Lumen"),
    )
  account_store.get(conn) |> should.equal(Ok(None))
}

pub fn emailed_link_signs_in_through_the_callback_test() {
  let conn = db()
  // The email request carries the callback address and the challenge, never
  // the verifier.
  let otp = fn(req: Request) {
    let assert Ok(Some(verifier)) = account_store.pending_pkce(conn, 1000)
    case
      string.contains(req.url, "/auth/v1/otp?redirect_to=")
      && string.contains(req.url, "api%2Faccount%2Fcallback")
      && string.contains(req.body, supabase.challenge_for(verifier))
      && !string.contains(req.body, verifier)
    {
      True -> Ok(#(200, "{}"))
      False -> Error(Nil)
    }
  }
  let #(status, _) =
    account.email_start(conn, cfg(), otp, "{\"email\":\"a@example.com\"}", 1000)
  status |> should.equal(200)

  account.complete_browser_sign_in(
    conn,
    cfg(),
    sender([
      #("grant_type=pkce", #(200, session_json)),
      #("/rest/v1/profiles", #(200, profile_json)),
    ]),
    "code-from-link",
    1100,
  )
  |> should.equal(Ok(Nil))
  let assert Ok(Some(_)) = account_store.get(conn)
}

pub fn a_refused_refresh_keeps_a_session_another_refresh_rotated_test() {
  let conn = db()
  signed_in(conn)
  let assert Ok(Some(old)) = account_store.get(conn)
  // A second request refreshed first and stored a rotated token. This
  // request's refresh of the old token is then refused.
  let racing = fn(req: Request) {
    case string.contains(req.url, "grant_type=refresh_token") {
      True -> {
        let assert Ok(Nil) =
          account_store.put(
            conn,
            account_store.Session(
              ..old,
              access_token: "access-race",
              refresh_token: "refresh-race",
              expires_at: 20_000,
            ),
          )
        Ok(#(
          400,
          "{\"error_code\":\"refresh_token_already_used\",\"msg\":\"Invalid Refresh Token\"}",
        ))
      }
      False -> Error(Nil)
    }
  }
  let #(_, reply) = account.status(conn, cfg(), racing, 9000)
  json.to_string(reply)
  |> string.contains("\"signed_in\":true")
  |> should.be_true
  let assert Ok(Some(kept)) = account_store.get(conn)
  kept.refresh_token |> should.equal("refresh-race")
}
