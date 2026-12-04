//// T-100: the local player's identity, set through `POST /api/profile/local`
//// and used for the personal ledger (staged augment picks, reconcile,
//// personal augment tiers). T-130: backed by the active profile's connected
//// accounts (`identity_store`).

import db/identity_store
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain
import sqlight.{type Connection, type Error}

pub type LocalProfile {
  LocalProfile(
    puuid: String,
    game_name: String,
    tag_line: String,
    region: String,
  )
}

/// T-130: the active profile's most recently verified account that unlocks
/// private data (previously the single `local_profile` row, which the v2
/// migration copied into `connected_accounts`).
pub fn get(conn: Connection) -> Result(Option(LocalProfile), Error) {
  use profile <- result.try(identity_store.active_profile(conn))
  use accts <- result.try(identity_store.accounts(conn, profile.id))
  case list.find(accts, identity_store.unlocks_private) {
    Ok(a) ->
      Ok(
        Some(LocalProfile(
          puuid: a.puuid,
          game_name: a.game_name,
          tag_line: a.tag_line,
          region: a.platform,
        )),
      )
    Error(_) -> Ok(None)
  }
}

/// `POST /api/profile/local` is an explicit connect gesture: the Riot ID was
/// resolved with the user's own Riot key, so the account is stored on the
/// active profile as dev-key verified. Viewing or searching a profile never
/// calls this.
pub fn set(conn: Connection, p: LocalProfile, now: Int) -> Result(Nil, Error) {
  use profile <- result.try(identity_store.active_profile(conn))
  identity_store.connect_account(
    conn,
    identity_store.ConnectedAccount(
      profile_id: profile.id,
      puuid: p.puuid,
      route: identity_store.route_for_platform(p.region),
      platform: string.uppercase(p.region),
      game_name: p.game_name,
      tag_line: p.tag_line,
      last_resolved_at: Some(now),
      verification_method: domain.VerifiedByDevKey,
      verified_at: Some(now),
    ),
  )
}

/// The stored local PUUID, or `fallback` (the demo seed's `local_player`).
pub fn puuid_or(conn: Connection, fallback: String) -> String {
  case get(conn) {
    Ok(Some(p)) -> p.puuid
    _ -> fallback
  }
}
