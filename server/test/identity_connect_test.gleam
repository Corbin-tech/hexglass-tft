//// T-131: identity connect flows (offline: Riot lookups are injected).

import db/identity_store
import db/migrate
import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, Some}
import gleam/string
import gleeunit/should
import hexglass/domain
import ingest/riot_account.{ResolvedAccount}
import ingest/riot_http
import sqlight
import web/handlers

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn resolver(_platform, name, tag, _key: Option(String)) {
  Ok(ResolvedAccount(puuid: "puuid-" <> name, game_name: name, tag_line: tag))
}

fn the_account(conn) -> identity_store.ConnectedAccount {
  let assert Ok([a]) = identity_store.accounts(conn, "local")
  a
}

pub fn connect_with_key_stores_a_verified_dev_key_account_test() {
  let conn = db()
  let #(status, body) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"region\":\"na1\",\"dev_key\":\"RGAPI-secret-123\"}",
      resolver,
      100,
    )
  status |> should.equal(200)
  let a = the_account(conn)
  a.puuid |> should.equal("puuid-Hex")
  a.platform |> should.equal("NA1")
  a.verification_method |> should.equal(domain.VerifiedByDevKey)
  identity_store.unlocks_private(a) |> should.be_true
  // The dev key is used once and never stored or echoed.
  string.contains(json.to_string(body), "RGAPI") |> should.be_false
  let assert Ok([n]) =
    sqlight.query(
      "SELECT COUNT(*) FROM connected_accounts
       WHERE coalesce(game_name, '') || coalesce(tag_line, '') || route || platform LIKE '%RGAPI%'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  n |> should.equal(0)
}

pub fn manual_connect_never_unlocks_private_data_test() {
  let conn = db()
  let #(status, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Smurf#EUW\",\"region\":\"EUW1\",\"source\":\"manual\"}",
      resolver,
      100,
    )
  status |> should.equal(200)
  let a = the_account(conn)
  a.verification_method |> should.equal(domain.ManualClaim)
  identity_store.unlocks_private(a) |> should.be_false
}

pub fn lcu_connect_uses_the_client_puuid_without_riot_calls_test() {
  let conn = db()
  let no_riot = fn(_, _, _, _) { panic as "LCU connect must not call Riot" }
  let #(status, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Desk#NA1\",\"region\":\"NA1\",\"source\":\"lcu\",\"puuid\":\"lcu-puuid\"}",
      no_riot,
      100,
    )
  status |> should.equal(200)
  let a = the_account(conn)
  a.puuid |> should.equal("lcu-puuid")
  a.verification_method |> should.equal(domain.VerifiedByLcu)
  // Without the client's PUUID the LCU path is refused.
  let #(bad, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Desk#NA1\",\"source\":\"lcu\"}",
      no_riot,
      100,
    )
  bad |> should.equal(400)
}

pub fn expired_dev_key_reports_key_state_test() {
  let conn = db()
  let expired = fn(_, _, _, _) { Error(riot_http.Unauthorized) }
  let #(status, body) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"dev_key\":\"RGAPI-old\"}",
      expired,
      100,
    )
  status |> should.equal(401)
  string.contains(json.to_string(body), "\"key_state\":\"expired\"")
  |> should.be_true
  identity_store.accounts(conn, "local") |> should.equal(Ok([]))
}

pub fn icon_challenge_upgrades_an_account_once_test() {
  let conn = db()
  let #(_, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"source\":\"manual\"}",
      resolver,
      100,
    )
  let start_icon = 5
  let icon_is = fn(icon) { fn(_, _, _: Option(String)) { Ok(icon) } }
  let #(started, start_body) =
    handlers.identity_verify_icon(
      conn,
      "{\"riot_id\":\"hex#na1\",\"step\":\"start\"}",
      icon_is(start_icon),
      1000,
    )
  started |> should.equal(200)
  let assert Ok(target) =
    json.parse(json.to_string(start_body), decode.at(["icon_id"], decode.int))
  { target != start_icon } |> should.be_true

  // Still the old icon: rejected, account unchanged.
  let #(wrong, _) =
    handlers.identity_verify_icon(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"step\":\"check\"}",
      icon_is(start_icon),
      1010,
    )
  wrong |> should.equal(409)
  identity_store.unlocks_private(the_account(conn)) |> should.be_false

  // The requested icon: verified.
  let #(ok, _) =
    handlers.identity_verify_icon(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"step\":\"check\"}",
      icon_is(target),
      1020,
    )
  ok |> should.equal(200)
  let a = the_account(conn)
  a.verification_method |> should.equal(domain.VerifiedByIconChallenge)
  a.verified_at |> should.equal(Some(1020))
  // The challenge is closed.
  let #(again, _) =
    handlers.identity_verify_icon(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"step\":\"check\"}",
      icon_is(target),
      1030,
    )
  again |> should.equal(404)
}

pub fn icon_challenge_expires_test() {
  let conn = db()
  let #(_, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"source\":\"manual\"}",
      resolver,
      100,
    )
  let assert Ok(target) =
    identity_store.start_icon_challenge(conn, "local", "puuid-Hex", 5, 1000)
  identity_store.complete_icon_challenge(
    conn,
    "local",
    "puuid-Hex",
    target,
    1000 + identity_store.challenge_ttl + 1,
  )
  |> should.equal(Ok(identity_store.ChallengeExpired))
  // Unknown accounts cannot start a challenge.
  let #(status, _) =
    handlers.identity_verify_icon(
      conn,
      "{\"riot_id\":\"Nobody#NA1\"}",
      fn(_, _, _) { Ok(1) },
      1000,
    )
  status |> should.equal(404)
}
