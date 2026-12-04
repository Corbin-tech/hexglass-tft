//// T-130: the one place that decides what private data a read may see.
////
//// Private stores take a `ProfileScope`, which only `active` can build, so a
//// private query without a profile does not compile. Player lookups ask
//// `player_scopes`: a PUUID that is not a verified connected account of the
//// active profile sees public and group rows only. A public lookup is never
//// a login.

import db/identity_store
import gleam/int
import gleam/list
import gleam/result
import sqlight.{type Connection, type Error}

pub opaque type ProfileScope {
  ProfileScope(profile_id: String)
}

/// The scope of the active profile.
pub fn active(conn: Connection) -> Result(ProfileScope, Error) {
  use profile <- result.try(identity_store.active_profile(conn))
  Ok(ProfileScope(profile.id))
}

pub fn profile_id(scope: ProfileScope) -> String {
  scope.profile_id
}

/// What a lookup of one PUUID may read.
pub type PlayerScopes {
  /// `public_riot` and `group_synced` rows only.
  PublicOnly
  /// Also the profile's own `local_personal` rows.
  WithLocal(owner_profile_id: String)
}

pub fn player_scopes(
  conn: Connection,
  scope: ProfileScope,
  puuid: String,
) -> Result(PlayerScopes, Error) {
  use accts <- result.try(identity_store.accounts(conn, scope.profile_id))
  case
    list.any(accts, fn(a) {
      a.puuid == puuid && identity_store.unlocks_private(a)
    })
  {
    True -> Ok(WithLocal(scope.profile_id))
    False -> Ok(PublicOnly)
  }
}

/// SQL condition on `matches` (aliased `table`) for a lookup's scopes. When
/// local rows are allowed it uses the numbered parameter `?<owner_param>`
/// for the owner; bind `match_scope_params(scopes)` at that position.
pub fn match_scope_sql(
  table: String,
  scopes: PlayerScopes,
  owner_param: Int,
) -> String {
  let public =
    "("
    <> table
    <> ".source_scope = 'public_riot' OR "
    <> member_group(table)
    <> ")"
  case scopes {
    PublicOnly -> public
    WithLocal(_) ->
      "("
      <> public
      <> " OR ("
      <> table
      <> ".source_scope = 'local_personal' AND "
      <> table
      <> ".owner_profile_id = ?"
      <> int.to_string(owner_param)
      <> "))"
  }
}

const active_profile_sql = "(SELECT id FROM profiles WHERE is_active = 1)"

/// `group_synced` rows of groups the active profile belongs to.
fn member_group(table: String) -> String {
  "("
  <> table
  <> ".source_scope = 'group_synced' AND "
  <> table
  <> ".group_id IN (SELECT group_id FROM profile_groups WHERE profile_id = "
  <> active_profile_sql
  <> "))"
}

/// The rows of `matches` (aliased `table`) the active profile may count in
/// aggregates (Explorer, Comps, Off-meta, augment tiers): public rows, its
/// own `local_personal` rows, and `group_synced` rows of its groups. AND it
/// with the caller's `source_scope = ?` filter.
pub fn visible_rows_sql(table: String) -> String {
  "("
  <> table
  <> ".source_scope = 'public_riot' OR ("
  <> table
  <> ".source_scope = 'local_personal' AND "
  <> table
  <> ".owner_profile_id = "
  <> active_profile_sql
  <> ") OR "
  <> member_group(table)
  <> ")"
}

pub fn match_scope_params(scopes: PlayerScopes) -> List(sqlight.Value) {
  case scopes {
    PublicOnly -> []
    WithLocal(owner) -> [sqlight.text(owner)]
  }
}

/// The PUUID private features (augment ledger, reconcile) act for: the
/// active profile's most recently verified account that unlocks private
/// data, if any.
pub fn primary_puuid(
  conn: Connection,
  scope: ProfileScope,
) -> Result(Result(String, Nil), Error) {
  use accts <- result.try(identity_store.accounts(conn, scope.profile_id))
  Ok(
    accts
    |> list.find(identity_store.unlocks_private)
    |> result.map(fn(a) { a.puuid }),
  )
}
