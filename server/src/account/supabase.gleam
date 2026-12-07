//// Supabase Auth and profile calls for the community account.
////
//// Every function takes a `Sender`, so tests run offline. Only the project's
//// publishable key is used; the service-role key is never read or sent.

import config.{type Supabase}
import gleam/bit_array
import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/uri

pub type Request {
  Request(
    method: String,
    url: String,
    headers: List(#(String, String)),
    body: String,
  )
}

/// Sends a request and returns `#(status, body)`, or `Error(Nil)` when the
/// network call itself failed.
pub type Sender =
  fn(Request) -> Result(#(Int, String), Nil)

pub type AuthError {
  /// The request never got an answer.
  Network
  /// Supabase refused: wrong or expired code, taken handle, expired session.
  Rejected(status: Int, code: String, message: String)
  /// A 2xx answer that did not have the expected shape.
  BadResponse
}

/// A session as returned by Supabase Auth.
pub type Tokens {
  Tokens(
    user_id: String,
    email: String,
    access_token: String,
    refresh_token: String,
    expires_in: Int,
  )
}

pub type Profile {
  Profile(handle: String, display_name: String)
}

@external(erlang, "hexglass_http_ffi", "http_send")
fn ffi_http_send(
  method: String,
  url: String,
  headers: List(#(String, String)),
  body: String,
  timeout_ms: Int,
) -> Result(#(Int, String), String)

@external(erlang, "hexglass_crypto_ffi", "random_bytes")
fn random_bytes(n: Int) -> BitArray

@external(erlang, "hexglass_crypto_ffi", "sha256")
fn sha256(data: BitArray) -> BitArray

/// The real sender: HTTPS with certificate checks, 10 s timeout.
pub fn live_sender(req: Request) -> Result(#(Int, String), Nil) {
  ffi_http_send(req.method, req.url, req.headers, req.body, 10_000)
  |> result.replace_error(Nil)
}

/// A fresh PKCE verifier (43 URL-safe characters from 32 random bytes).
pub fn new_verifier() -> String {
  bit_array.base64_url_encode(random_bytes(32), False)
}

pub fn challenge_for(verifier: String) -> String {
  bit_array.base64_url_encode(sha256(bit_array.from_string(verifier)), False)
}

/// The page the system browser opens to sign in with `provider`.
pub fn authorize_url(
  sb: Supabase,
  provider: String,
  redirect_to: String,
  verifier: String,
) -> String {
  sb.url
  <> "/auth/v1/authorize?provider="
  <> uri.percent_encode(provider)
  <> "&redirect_to="
  <> uri.percent_encode(redirect_to)
  <> "&code_challenge="
  <> challenge_for(verifier)
  <> "&code_challenge_method=s256"
}

fn anon_headers(sb: Supabase) -> List(#(String, String)) {
  [#("apikey", sb.anon_key), #("accept", "application/json")]
}

fn user_headers(sb: Supabase, access_token: String) -> List(#(String, String)) {
  [#("authorization", "Bearer " <> access_token), ..anon_headers(sb)]
}

fn send(sender: Sender, req: Request) -> Result(String, AuthError) {
  case sender(req) {
    Error(Nil) -> Error(Network)
    Ok(#(status, body)) if status >= 200 && status < 300 -> Ok(body)
    Ok(#(status, body)) -> Error(rejection(status, body))
  }
}

/// Auth errors use `error_code` + `msg`; database errors use `code` +
/// `message`. Anything else keeps only the status.
fn rejection(status: Int, body: String) -> AuthError {
  // Auth sends `code` as a number and the database as a string.
  let text = decode.one_of(decode.string, [decode.success("")])
  let dec = {
    use error_code <- decode.optional_field("error_code", "", text)
    use code <- decode.optional_field("code", "", text)
    use msg <- decode.optional_field("msg", "", text)
    use message <- decode.optional_field("message", "", text)
    use description <- decode.optional_field("error_description", "", text)
    decode.success(Rejected(
      status:,
      code: first_non_empty([error_code, code]),
      message: first_non_empty([msg, message, description]),
    ))
  }
  json.parse(body, dec)
  |> result.unwrap(Rejected(status:, code: "", message: ""))
}

fn first_non_empty(values: List(String)) -> String {
  case values {
    [] -> ""
    [v, ..rest] ->
      case v {
        "" -> first_non_empty(rest)
        _ -> v
      }
  }
}

fn tokens_decoder() -> decode.Decoder(Tokens) {
  use access_token <- decode.field("access_token", decode.string)
  use refresh_token <- decode.field("refresh_token", decode.string)
  use expires_in <- decode.optional_field("expires_in", 3600, decode.int)
  use #(user_id, email) <- decode.field("user", {
    use id <- decode.field("id", decode.string)
    use email <- decode.optional_field(
      "email",
      "",
      decode.one_of(decode.string, [decode.success("")]),
    )
    decode.success(#(id, email))
  })
  decode.success(Tokens(
    user_id:,
    email:,
    access_token:,
    refresh_token:,
    expires_in:,
  ))
}

fn parse_tokens(body: String) -> Result(Tokens, AuthError) {
  case json.parse(body, tokens_decoder()) {
    Ok(t) if t.access_token != "" && t.refresh_token != "" && t.user_id != "" ->
      Ok(t)
    _ -> Error(BadResponse)
  }
}

/// Emails a sign-in link and one-time code. A new address creates the
/// account. The link returns to `redirect_to` with a code that only
/// `verifier` can trade for a session.
pub fn email_code_start(
  sender: Sender,
  sb: Supabase,
  email: String,
  redirect_to: String,
  verifier: String,
) -> Result(Nil, AuthError) {
  let body =
    json.object([
      #("email", json.string(email)),
      #("create_user", json.bool(True)),
      #("code_challenge", json.string(challenge_for(verifier))),
      #("code_challenge_method", json.string("s256")),
    ])
  send(
    sender,
    Request(
      "POST",
      sb.url <> "/auth/v1/otp?redirect_to=" <> uri.percent_encode(redirect_to),
      anon_headers(sb),
      json.to_string(body),
    ),
  )
  |> result.replace(Nil)
}

pub fn email_code_verify(
  sender: Sender,
  sb: Supabase,
  email: String,
  code: String,
) -> Result(Tokens, AuthError) {
  let body =
    json.object([
      #("type", json.string("email")),
      #("email", json.string(email)),
      #("token", json.string(code)),
    ])
  send(
    sender,
    Request(
      "POST",
      sb.url <> "/auth/v1/verify",
      anon_headers(sb),
      json.to_string(body),
    ),
  )
  |> result.try(parse_tokens)
}

/// Trades the code from the browser redirect for a session. Fails unless
/// `verifier` is the one whose challenge started that sign-in.
pub fn exchange_code(
  sender: Sender,
  sb: Supabase,
  auth_code: String,
  verifier: String,
) -> Result(Tokens, AuthError) {
  let body =
    json.object([
      #("auth_code", json.string(auth_code)),
      #("code_verifier", json.string(verifier)),
    ])
  send(
    sender,
    Request(
      "POST",
      sb.url <> "/auth/v1/token?grant_type=pkce",
      anon_headers(sb),
      json.to_string(body),
    ),
  )
  |> result.try(parse_tokens)
}

pub fn refresh(
  sender: Sender,
  sb: Supabase,
  refresh_token: String,
) -> Result(Tokens, AuthError) {
  let body = json.object([#("refresh_token", json.string(refresh_token))])
  send(
    sender,
    Request(
      "POST",
      sb.url <> "/auth/v1/token?grant_type=refresh_token",
      anon_headers(sb),
      json.to_string(body),
    ),
  )
  |> result.try(parse_tokens)
}

/// Ends this session on the server. Other devices stay signed in.
pub fn sign_out(
  sender: Sender,
  sb: Supabase,
  access_token: String,
) -> Result(Nil, AuthError) {
  send(
    sender,
    Request(
      "POST",
      sb.url <> "/auth/v1/logout?scope=local",
      user_headers(sb, access_token),
      "{}",
    ),
  )
  |> result.replace(Nil)
}

fn profile_decoder() -> decode.Decoder(Profile) {
  use handle <- decode.field("handle", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  decode.success(Profile(handle:, display_name:))
}

/// One call to the database API as the signed-in user. `path` starts after
/// `/rest/v1/` and must already be percent-encoded; `prefer` is "" for none.
/// Row access is decided by the database's own rules, not here.
pub fn rest(
  sender: Sender,
  sb: Supabase,
  access_token: String,
  method: String,
  path: String,
  prefer: String,
  body: String,
) -> Result(String, AuthError) {
  let headers = case prefer {
    "" -> user_headers(sb, access_token)
    p -> [#("prefer", p), ..user_headers(sb, access_token)]
  }
  send(sender, Request(method, sb.url <> "/rest/v1/" <> path, headers, body))
}

fn profile_url(sb: Supabase, user_id: String) -> String {
  sb.url
  <> "/rest/v1/profiles?id=eq."
  <> uri.percent_encode(user_id)
  <> "&select=handle,display_name"
}

/// The signed-in user's profile row; `None` if it does not exist yet.
pub fn get_profile(
  sender: Sender,
  sb: Supabase,
  access_token: String,
  user_id: String,
) -> Result(Option(Profile), AuthError) {
  use body <- result.try(send(
    sender,
    Request("GET", profile_url(sb, user_id), user_headers(sb, access_token), ""),
  ))
  case json.parse(body, decode.list(profile_decoder())) {
    Ok([p, ..]) -> Ok(Some(p))
    Ok([]) -> Ok(None)
    Error(_) -> Error(BadResponse)
  }
}

/// Changes the handle and display name. A taken handle is rejected by the
/// database with code `23505`, a malformed one with `23514`.
pub fn update_profile(
  sender: Sender,
  sb: Supabase,
  access_token: String,
  user_id: String,
  profile: Profile,
) -> Result(Profile, AuthError) {
  let body =
    json.object([
      #("handle", json.string(profile.handle)),
      #("display_name", json.string(profile.display_name)),
    ])
  use body <- result.try(send(
    sender,
    Request(
      "PATCH",
      profile_url(sb, user_id),
      [#("prefer", "return=representation"), ..user_headers(sb, access_token)],
      json.to_string(body),
    ),
  ))
  case json.parse(body, decode.list(profile_decoder())) {
    Ok([p, ..]) -> Ok(p)
    _ -> Error(BadResponse)
  }
}
