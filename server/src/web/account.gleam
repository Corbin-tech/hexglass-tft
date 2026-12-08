//// Community account endpoints: sign-in by emailed code or Discord, the
//// player's handle, and sign-out.
////
//// The local server is the only party that talks to the sign-in service and
//// the only place session tokens are kept. The web view sees an
//// `AccountStatus` and nothing else. Accounts are available in local mode
//// only: a server shared over a network has no single owner to sign in.

import account/supabase.{
  type AuthError, type Sender, type Tokens, BadResponse, Network, Rejected,
}
import config.{type Config, type Supabase}
import db/account_store.{type Session, Session}
import gleam/bool
import gleam/dynamic/decode
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/codec
import hexglass/domain
import sqlight.{type Connection}
import wisp.{type Request, type Response}

@external(erlang, "hexglass_http_ffi", "now_unix")
fn now_unix() -> Int

/// Refresh the access token when it has less than this many seconds left.
const refresh_margin_seconds = 120

/// Accounts need a server that only this machine can reach: bound to the
/// loopback interface with no trusted remote origins.
pub fn enabled(cfg: Config) -> Option(Supabase) {
  case cfg.trusted_origins, cfg.host {
    [], "127.0.0.1" | [], "localhost" | [], "::1" -> cfg.supabase
    _, _ -> None
  }
}

/// Where the browser returns after a Discord sign-in. Must be listed under
/// the project's allowed redirect URLs.
pub fn redirect_url(cfg: Config) -> String {
  "http://"
  <> config.default_host
  <> ":"
  <> int.to_string(cfg.port)
  <> "/api/account/callback"
}

fn error(status: Int, message: String) -> #(Int, Json) {
  #(status, json.object([#("error", json.string(message))]))
}

fn not_configured() -> #(Int, Json) {
  error(503, "Accounts are not set up on this install.")
}

const storage_failed = "Couldn't save the session on this machine."

/// Plain-language message for a failed call. `fallback` covers refusals with
/// no more specific wording.
fn auth_error(err: AuthError, fallback: String) -> #(Int, Json) {
  case err {
    Network ->
      error(
        502,
        "Couldn't reach the sign-in service. Check your connection and try again.",
      )
    BadResponse -> error(502, "The sign-in service sent an unexpected reply.")
    Rejected(status: 429, ..) ->
      error(429, "Too many attempts. Wait a minute and try again.")
    Rejected(code: "over_email_send_rate_limit", ..) ->
      error(429, "Too many codes requested. Wait a minute and try again.")
    Rejected(code: "23505", ..) -> error(409, "That handle is taken.")
    Rejected(code: "23514", ..) ->
      error(
        400,
        "Handles are 3–24 letters, numbers or underscores; names are 1–40 characters.",
      )
    Rejected(..) -> error(400, fallback)
  }
}

fn status_of(session: Option(Session)) -> domain.AccountStatus {
  case session {
    None -> domain.signed_out_account(True)
    Some(s) ->
      domain.AccountStatus(
        configured: True,
        signed_in: True,
        email: s.email,
        handle: s.handle,
        display_name: s.display_name,
        needs_handle: s.handle == "" || string.starts_with(s.handle, "player_"),
      )
  }
}

fn ok_status(session: Option(Session)) -> #(Int, Json) {
  #(200, codec.encode_account_status(status_of(session)))
}

/// Saves a new session from Supabase tokens, keeping `known` profile fields
/// and reading the profile when they are missing.
fn store_tokens(
  conn: Connection,
  sender: Sender,
  sb: Supabase,
  tokens: Tokens,
  known: Option(Session),
  now: Int,
) -> Result(Session, Nil) {
  let #(handle, display_name) = case known {
    Some(s) if s.user_id == tokens.user_id && s.handle != "" -> #(
      s.handle,
      s.display_name,
    )
    _ ->
      case
        supabase.get_profile(sender, sb, tokens.access_token, tokens.user_id)
      {
        Ok(Some(p)) -> #(p.handle, p.display_name)
        _ -> #("", "")
      }
  }
  let email = case tokens.email, known {
    "", Some(s) if s.user_id == tokens.user_id -> s.email
    e, _ -> e
  }
  let session =
    Session(
      user_id: tokens.user_id,
      email:,
      access_token: tokens.access_token,
      refresh_token: tokens.refresh_token,
      expires_at: now + tokens.expires_in,
      handle:,
      display_name:,
    )
  // A refresh must not bring back a session that was signed out meanwhile.
  case known {
    Some(_) -> account_store.update_existing(conn, session)
    None -> account_store.put(conn, session)
  }
  |> result.replace(session)
  |> result.replace_error(Nil)
}

pub type Current {
  SignedOut
  Current(Session)
  /// Signed in, but the token could not be refreshed right now.
  Offline(Session)
}

/// The stored session with a usable access token. An expired session that the
/// service refuses to refresh is removed.
pub fn current(
  conn: Connection,
  sender: Sender,
  sb: Supabase,
  now: Int,
) -> Result(Current, Nil) {
  use stored <- result.try(account_store.get(conn) |> result.replace_error(Nil))
  case stored {
    None -> Ok(SignedOut)
    Some(s) ->
      case s.expires_at - now > refresh_margin_seconds {
        True -> Ok(Current(s))
        False ->
          case supabase.refresh(sender, sb, s.refresh_token) {
            Ok(tokens) ->
              store_tokens(conn, sender, sb, tokens, Some(s), now)
              |> result.map(Current)
            Error(Rejected(status:, ..)) if status != 429 && status < 500 -> {
              // Supabase rotates refresh tokens, so a second refresh that
              // overlaps a first one is refused. Keep the session that the
              // first refresh stored.
              use _ <- result.try(
                account_store.clear_if_refresh_token(conn, s.refresh_token)
                |> result.replace_error(Nil),
              )
              case account_store.get(conn) {
                Ok(Some(newer)) -> Ok(Current(newer))
                Ok(None) -> Ok(SignedOut)
                Error(_) -> Error(Nil)
              }
            }
            Error(_) -> Ok(Offline(s))
          }
      }
  }
}

pub fn status(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
) -> #(Int, Json) {
  case enabled(cfg) {
    None -> #(
      200,
      codec.encode_account_status(domain.signed_out_account(False)),
    )
    Some(sb) ->
      case current(conn, sender, sb, now) {
        Error(Nil) -> error(500, storage_failed)
        Ok(SignedOut) -> ok_status(None)
        Ok(Offline(s)) -> ok_status(Some(s))
        Ok(Current(s)) ->
          case s.handle {
            // The profile read failed at sign-in; try again.
            "" ->
              case supabase.get_profile(sender, sb, s.access_token, s.user_id) {
                Ok(Some(p)) -> {
                  let updated =
                    Session(..s, handle: p.handle, display_name: p.display_name)
                  let _ = account_store.update_existing(conn, updated)
                  ok_status(Some(updated))
                }
                _ -> ok_status(Some(s))
              }
            _ -> ok_status(Some(s))
          }
      }
  }
}

fn clean_email(raw: String) -> Result(String, Nil) {
  let email = string.lowercase(string.trim(raw))
  case string.split(email, "@") {
    [local, domain_part] ->
      case
        local != ""
        && string.length(email) <= 254
        && string.contains(domain_part, ".")
        && !string.starts_with(domain_part, ".")
        && !string.ends_with(domain_part, ".")
        && !list.any([" ", "\t", "\n", "\r"], string.contains(email, _))
      {
        True -> Ok(email)
        False -> Error(Nil)
      }
    _ -> Error(Nil)
  }
}

fn clean_code(raw: String) -> Result(String, Nil) {
  let code = string.replace(string.trim(raw), " ", "")
  let len = string.length(code)
  case
    len >= 6
    && len <= 10
    && list.all(string.to_graphemes(code), string.contains("0123456789", _))
  {
    True -> Ok(code)
    False -> Error(Nil)
  }
}

const bad_email = "Enter a valid email address."

/// Emails a sign-in link and code. The link finishes through the callback,
/// so it gets a verifier like a Discord sign-in does.
pub fn email_start(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  body: String,
  now: Int,
) -> #(Int, Json) {
  use sb <- with_supabase(cfg)
  let dec = {
    use email <- decode.field("email", decode.string)
    decode.success(email)
  }
  case
    json.parse(body, dec)
    |> result.replace_error(Nil)
    |> result.try(clean_email)
  {
    Error(Nil) -> error(400, bad_email)
    Ok(email) -> {
      let verifier = supabase.new_verifier()
      case account_store.put_pkce(conn, verifier, now) {
        Error(_) -> error(500, storage_failed)
        Ok(Nil) ->
          case
            supabase.email_code_start(
              sender,
              sb,
              email,
              redirect_url(cfg),
              verifier,
            )
          {
            Ok(Nil) -> #(200, json.object([#("email", json.string(email))]))
            Error(e) ->
              auth_error(e, "Couldn't send a sign-in email to that address.")
          }
      }
    }
  }
}

pub fn email_verify(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  body: String,
  now: Int,
) -> #(Int, Json) {
  use sb <- with_supabase(cfg)
  let dec = {
    use email <- decode.field("email", decode.string)
    use code <- decode.field("code", decode.string)
    decode.success(#(email, code))
  }
  case json.parse(body, dec) {
    Error(_) -> error(400, "Invalid body: {email, code}")
    Ok(#(raw_email, raw_code)) ->
      case clean_email(raw_email), clean_code(raw_code) {
        Error(Nil), _ -> error(400, bad_email)
        _, Error(Nil) -> error(400, "Enter the code from the email.")
        Ok(email), Ok(code) ->
          case supabase.email_code_verify(sender, sb, email, code) {
            Error(e) ->
              auth_error(
                e,
                "That code is wrong or has expired. Request a new one.",
              )
            Ok(tokens) ->
              case store_tokens(conn, sender, sb, tokens, None, now) {
                Ok(s) -> ok_status(Some(s))
                Error(Nil) -> error(500, storage_failed)
              }
          }
      }
  }
}

/// Starts a Discord sign-in: remembers a fresh verifier and returns the page
/// for the system browser to open.
pub fn discord_start(conn: Connection, cfg: Config, now: Int) -> #(Int, Json) {
  use sb <- with_supabase(cfg)
  let verifier = supabase.new_verifier()
  case account_store.put_pkce(conn, verifier, now) {
    Error(_) -> error(500, storage_failed)
    Ok(Nil) -> #(
      200,
      json.object([
        #(
          "url",
          json.string(supabase.authorize_url(
            sb,
            "discord",
            redirect_url(cfg),
            verifier,
          )),
        ),
      ]),
    )
  }
}

/// Finishes a browser sign-in. `Ok` only when the code was issued for the
/// verifier this server created within the last hour, so a link
/// crafted by someone else cannot sign this machine in to their account.
/// The verifier is spent only by a code the service accepts: a stray or
/// hostile request to the callback cannot cancel a sign-in in progress.
pub fn complete_browser_sign_in(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  code: String,
  now: Int,
) -> Result(Nil, Nil) {
  use sb <- result.try(option.to_result(enabled(cfg), Nil))
  use <- guard_code(code)
  use pending <- result.try(
    account_store.pending_pkce(conn, now) |> result.replace_error(Nil),
  )
  use verifier <- result.try(option.to_result(pending, Nil))
  use tokens <- result.try(
    supabase.exchange_code(sender, sb, code, verifier)
    |> result.replace_error(Nil),
  )
  use spent <- result.try(
    account_store.spend_pkce(conn, verifier) |> result.replace_error(Nil),
  )
  use <- bool.guard(!spent, Error(Nil))
  store_tokens(conn, sender, sb, tokens, None, now) |> result.replace(Nil)
}

fn guard_code(
  code: String,
  next: fn() -> Result(Nil, Nil),
) -> Result(Nil, Nil) {
  case code != "" && string.length(code) <= 512 {
    True -> next()
    False -> Error(Nil)
  }
}

pub fn update_profile(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  body: String,
  now: Int,
) -> #(Int, Json) {
  use sb <- with_supabase(cfg)
  let dec = {
    use handle <- decode.field("handle", decode.string)
    use display_name <- decode.field("display_name", decode.string)
    decode.success(#(string.trim(handle), string.trim(display_name)))
  }
  case json.parse(body, dec) {
    Error(_) -> error(400, "Invalid body: {handle, display_name}")
    Ok(#(handle, display_name)) -> {
      let name_len = string.length(display_name)
      case
        domain.account_handle_valid(handle),
        string.starts_with(string.lowercase(handle), "player_"),
        name_len >= 1 && name_len <= 40
      {
        False, _, _ ->
          error(400, "Handles are 3–24 letters, numbers or underscores.")
        _, True, _ -> error(400, "Handles can't start with \"player_\".")
        _, _, False -> error(400, "Display names are 1–40 characters.")
        True, False, True ->
          case current(conn, sender, sb, now) {
            Error(Nil) -> error(500, storage_failed)
            Ok(SignedOut) -> error(401, "Sign in to edit your profile.")
            Ok(Offline(_)) -> auth_error(Network, "")
            Ok(Current(s)) ->
              case
                supabase.update_profile(
                  sender,
                  sb,
                  s.access_token,
                  s.user_id,
                  supabase.Profile(handle:, display_name:),
                )
              {
                Error(e) -> auth_error(e, "Couldn't save your profile.")
                Ok(p) -> {
                  let updated =
                    Session(..s, handle: p.handle, display_name: p.display_name)
                  // If the player signed out while this was saving, the
                  // session stays gone.
                  case
                    account_store.update_existing(conn, updated)
                    |> result.try(fn(_) { account_store.get(conn) })
                  {
                    Ok(stored) -> ok_status(stored)
                    Error(_) -> error(500, storage_failed)
                  }
                }
              }
          }
      }
    }
  }
}

/// Removes the local session first, so the machine is signed out even when
/// the service cannot be reached to end the session there.
pub fn sign_out(conn: Connection, cfg: Config, sender: Sender) -> #(Int, Json) {
  use sb <- with_supabase(cfg)
  let stored = account_store.get(conn) |> result.unwrap(None)
  case account_store.clear(conn) {
    Error(_) -> error(500, storage_failed)
    Ok(Nil) -> {
      case stored {
        Some(s) -> {
          let _ = supabase.sign_out(sender, sb, s.access_token)
          Nil
        }
        None -> Nil
      }
      ok_status(None)
    }
  }
}

fn with_supabase(
  cfg: Config,
  next: fn(Supabase) -> #(Int, Json),
) -> #(Int, Json) {
  case enabled(cfg) {
    Some(sb) -> next(sb)
    None -> not_configured()
  }
}

// ── HTTP wrappers ───────────────────────────────────────────────────────────

fn reply(pair: #(Int, Json)) -> Response {
  pair.1 |> json.to_string |> wisp.json_response(pair.0)
}

pub fn handle_status(conn: Connection, cfg: Config) -> Response {
  reply(status(conn, cfg, supabase.live_sender, now_unix()))
}

pub fn handle_email_start(
  req: Request,
  conn: Connection,
  cfg: Config,
) -> Response {
  use body <- wisp.require_string_body(req)
  reply(email_start(conn, cfg, supabase.live_sender, body, now_unix()))
}

pub fn handle_email_verify(
  req: Request,
  conn: Connection,
  cfg: Config,
) -> Response {
  use body <- wisp.require_string_body(req)
  reply(email_verify(conn, cfg, supabase.live_sender, body, now_unix()))
}

pub fn handle_discord_start(conn: Connection, cfg: Config) -> Response {
  reply(discord_start(conn, cfg, now_unix()))
}

pub fn handle_update_profile(
  req: Request,
  conn: Connection,
  cfg: Config,
) -> Response {
  use body <- wisp.require_string_body(req)
  reply(update_profile(conn, cfg, supabase.live_sender, body, now_unix()))
}

pub fn handle_sign_out(conn: Connection, cfg: Config) -> Response {
  reply(sign_out(conn, cfg, supabase.live_sender))
}

/// The page the browser lands on after Discord or an emailed link. It contains fixed text only;
/// nothing from the request is echoed.
pub fn handle_callback(
  req: Request,
  conn: Connection,
  cfg: Config,
) -> Response {
  let code =
    wisp.get_query(req)
    |> list.key_find("code")
    |> result.unwrap("")
  let #(status, heading, detail) = case
    complete_browser_sign_in(conn, cfg, supabase.live_sender, code, now_unix())
  {
    Ok(Nil) -> #(
      200,
      "Signed in",
      "You can close this tab and return to Hexglass.",
    )
    Error(Nil) -> #(
      400,
      "Sign-in didn't finish",
      "Return to Hexglass and start the sign-in again.",
    )
  }
  callback_page(status, heading, detail)
}

pub fn callback_page(status: Int, heading: String, detail: String) -> Response {
  wisp.html_response(
    "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
      <> "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
      <> "<title>Hexglass</title></head><body><h1>"
      <> heading
      <> "</h1><p>"
      <> detail
      <> "</p></body></html>",
    status,
  )
  |> wisp.set_header("content-security-policy", "default-src 'none'")
}
