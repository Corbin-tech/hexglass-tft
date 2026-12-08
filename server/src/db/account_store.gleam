//// The community account signed in on this machine (at most one) and the
//// pending browser sign-in. Session tokens live only in the local SQLite
//// file; no handler returns them to the web view.

import gleam/dynamic/decode
import gleam/option.{type Option, None, Some}
import gleam/result
import sqlight.{type Connection, type Error}

pub type Session {
  Session(
    user_id: String,
    email: String,
    access_token: String,
    refresh_token: String,
    /// Unix seconds when the access token stops working.
    expires_at: Int,
    /// Cached profile; empty until first read from the community database.
    handle: String,
    display_name: String,
  )
}

pub fn get(conn: Connection) -> Result(Option(Session), Error) {
  let dec = {
    use user_id <- decode.field(0, decode.string)
    use email <- decode.field(1, decode.string)
    use access_token <- decode.field(2, decode.string)
    use refresh_token <- decode.field(3, decode.string)
    use expires_at <- decode.field(4, decode.int)
    use handle <- decode.field(5, decode.string)
    use display_name <- decode.field(6, decode.string)
    decode.success(Session(
      user_id:,
      email:,
      access_token:,
      refresh_token:,
      expires_at:,
      handle:,
      display_name:,
    ))
  }
  use rows <- result.try(sqlight.query(
    "SELECT user_id, email, access_token, refresh_token, expires_at, handle, display_name
     FROM account_session WHERE id = 1",
    conn,
    [],
    dec,
  ))
  case rows {
    [s, ..] -> Ok(Some(s))
    [] -> Ok(None)
  }
}

pub fn put(conn: Connection, s: Session) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT OR REPLACE INTO account_session
       (id, user_id, email, access_token, refresh_token, expires_at, handle, display_name)
     VALUES (1, ?, ?, ?, ?, ?, ?, ?)",
    conn,
    [
      sqlight.text(s.user_id),
      sqlight.text(s.email),
      sqlight.text(s.access_token),
      sqlight.text(s.refresh_token),
      sqlight.int(s.expires_at),
      sqlight.text(s.handle),
      sqlight.text(s.display_name),
    ],
    decode.success(Nil),
  )
  |> result.replace(Nil)
}

/// Updates the stored session only while that same account is still signed
/// in. A refresh or profile save that finishes after a sign-out therefore
/// cannot bring the session back.
pub fn update_existing(conn: Connection, s: Session) -> Result(Nil, Error) {
  sqlight.query(
    "UPDATE account_session
        SET email = ?, access_token = ?, refresh_token = ?, expires_at = ?,
            handle = ?, display_name = ?
      WHERE id = 1 AND user_id = ?",
    conn,
    [
      sqlight.text(s.email),
      sqlight.text(s.access_token),
      sqlight.text(s.refresh_token),
      sqlight.int(s.expires_at),
      sqlight.text(s.handle),
      sqlight.text(s.display_name),
      sqlight.text(s.user_id),
    ],
    decode.success(Nil),
  )
  |> result.replace(Nil)
}

pub fn clear(conn: Connection) -> Result(Nil, Error) {
  sqlight.exec("DELETE FROM account_session", conn)
}

/// Removes the session only while it still holds `refresh_token`. A refresh
/// that ran at the same time and rotated the token keeps its new session.
pub fn clear_if_refresh_token(
  conn: Connection,
  refresh_token: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "DELETE FROM account_session WHERE refresh_token = ?",
    on: conn,
    with: [sqlight.text(refresh_token)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// Stores the one pending browser sign-in, replacing any earlier one.
pub fn put_pkce(
  conn: Connection,
  verifier: String,
  now: Int,
) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT OR REPLACE INTO account_pkce (id, verifier, created_at) VALUES (1, ?, ?)",
    conn,
    [sqlight.text(verifier), sqlight.int(now)],
    decode.success(Nil),
  )
  |> result.replace(Nil)
}

/// Seconds a browser sign-in may take before its verifier is discarded.
/// Matches how long an emailed sign-in link stays valid, so a link the
/// service still accepts is never refused here.
pub const pkce_ttl_seconds = 3600

/// The pending verifier, left in place. `None` when there is none or it is
/// older than `pkce_ttl_seconds` (an expired one is deleted).
pub fn pending_pkce(
  conn: Connection,
  now: Int,
) -> Result(Option(String), Error) {
  let dec = {
    use verifier <- decode.field(0, decode.string)
    use created_at <- decode.field(1, decode.int)
    decode.success(#(verifier, created_at))
  }
  use rows <- result.try(sqlight.query(
    "SELECT verifier, created_at FROM account_pkce WHERE id = 1",
    conn,
    [],
    dec,
  ))
  case rows {
    [#(verifier, created_at), ..] if now - created_at <= pkce_ttl_seconds ->
      Ok(Some(verifier))
    [] -> Ok(None)
    _ -> sqlight.exec("DELETE FROM account_pkce", conn) |> result.replace(None)
  }
}

/// Spends `verifier`: true only for the one caller that removed it.
pub fn spend_pkce(conn: Connection, verifier: String) -> Result(Bool, Error) {
  sqlight.query(
    "DELETE FROM account_pkce WHERE id = 1 AND verifier = ? RETURNING id",
    conn,
    [sqlight.text(verifier)],
    decode.success(Nil),
  )
  |> result.map(fn(rows) { rows != [] })
}
