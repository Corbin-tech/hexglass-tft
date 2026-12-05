//// T-131: identity connect flows (offline: Riot lookups are injected).

import db/identity_store
import db/migrate
import gleam/json
import gleam/option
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

fn resolver(_platform, name, tag) {
  Ok(ResolvedAccount(puuid: "puuid-" <> name, game_name: name, tag_line: tag))
}

fn the_account(conn) -> identity_store.ConnectedAccount {
  let assert Ok([a]) = identity_store.accounts(conn, "local")
  a
}

pub fn connect_stores_a_verified_riot_account_test() {
  let conn = db()
  let #(status, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"Hex#NA1\",\"region\":\"na1\"}",
      resolver,
      100,
    )
  status |> should.equal(200)
  let a = the_account(conn)
  a.puuid |> should.equal("puuid-Hex")
  a.platform |> should.equal("NA1")
  a.verification_method |> should.equal(domain.VerifiedByDevKey)
  identity_store.unlocks_private(a) |> should.be_true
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
  let no_riot = fn(_, _, _) { panic as "LCU connect must not call Riot" }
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

pub fn rejected_server_key_stores_nothing_test() {
  let conn = db()
  let rejected = fn(_, _, _) { Error(riot_http.Unauthorized) }
  let #(status, body) =
    handlers.identity_connect(conn, "{\"riot_id\":\"Hex#NA1\"}", rejected, 100)
  status |> should.equal(401)
  string.contains(json.to_string(body), "HEXGLASS_RIOT_KEY") |> should.be_true
  identity_store.accounts(conn, "local") |> should.equal(Ok([]))
}

pub fn rtbf_account_is_forgotten_and_rejected_test() {
  let conn = db()
  let assert Ok(Nil) =
    identity_store.connect_account(
      conn,
      identity_store.ConnectedAccount(
        profile_id: "local",
        puuid: "gone-puuid",
        route: "americas",
        platform: "NA1",
        game_name: "OldName",
        tag_line: "NA1",
        last_resolved_at: option.Some(10),
        verification_method: domain.VerifiedByDevKey,
        verified_at: option.Some(10),
      ),
    )
  let rtbf_resolver = fn(_, _, _) {
    Ok(ResolvedAccount(
      puuid: "gone-puuid",
      game_name: "rtbf(999)",
      tag_line: "NA1",
    ))
  }
  let #(status, _) =
    handlers.identity_connect(
      conn,
      "{\"riot_id\":\"OldName#NA1\"}",
      rtbf_resolver,
      200,
    )
  status |> should.equal(404)
  identity_store.accounts(conn, "local") |> should.equal(Ok([]))
}
