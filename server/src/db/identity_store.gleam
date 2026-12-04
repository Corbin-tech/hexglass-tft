//// T-130: local profiles and their connected Riot accounts.
////
//// A profile is "who is me" on this machine (no server, no account). A
//// connected account is a claim that a Riot PUUID belongs to a profile, with
//// how it was verified. The PUUID is the only durable player key; the Riot
//// ID is a display cache with a resolve time. See
//// `docs/research/STORAGE_IDENTITY.md` §B.3.

import gleam/dynamic/decode
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{type VerificationMethod}
import sqlight.{type Connection, type Error}

/// The profile the v2 migration creates and makes active.
pub const default_profile_id = "local"

pub type Profile {
  Profile(id: String, display_name: String, is_active: Bool)
}

pub type ConnectedAccount {
  ConnectedAccount(
    profile_id: String,
    puuid: String,
    route: String,
    platform: String,
    game_name: String,
    tag_line: String,
    last_resolved_at: Option(Int),
    verification_method: VerificationMethod,
    verified_at: Option(Int),
  )
}

/// Only a verified LCU, dev-key or icon-challenge connection unlocks private
/// (`local_personal`) data. A manual claim never does.
pub fn unlocks_private(account: ConnectedAccount) -> Bool {
  account.verification_method != domain.ManualClaim
  && option.is_some(account.verified_at)
}

/// True when the cached Riot ID is older than `ttl_seconds` (or was never
/// resolved), so it should be refreshed through account-v1.
pub fn display_cache_stale(
  account: ConnectedAccount,
  now: Int,
  ttl_seconds: Int,
) -> Bool {
  case account.last_resolved_at {
    None -> True
    Some(at) -> now - at > ttl_seconds
  }
}

/// Riot regional route for a platform ID (account-v1 and match-v1 routing).
pub fn route_for_platform(platform: String) -> String {
  case string.uppercase(string.trim(platform)) {
    "EUW1" | "EUN1" | "TR1" | "RU" | "ME1" -> "europe"
    "KR" | "JP1" -> "asia"
    "OC1" | "SG2" | "TW2" | "VN2" | "PH2" | "TH2" -> "sea"
    _ -> "americas"
  }
}

fn profile_decoder() -> decode.Decoder(Profile) {
  use id <- decode.field(0, decode.string)
  use display_name <- decode.field(1, decode.string)
  use active <- decode.field(2, decode.int)
  decode.success(Profile(id:, display_name:, is_active: active == 1))
}

/// The active profile. The v2 migration guarantees one exists.
pub fn active_profile(conn: Connection) -> Result(Profile, Error) {
  use rows <- result.try(sqlight.query(
    "SELECT id, display_name, is_active FROM profiles WHERE is_active = 1",
    on: conn,
    with: [],
    expecting: profile_decoder(),
  ))
  case rows {
    [p, ..] -> Ok(p)
    [] ->
      Error(sqlight.SqlightError(
        sqlight.GenericError,
        "no active profile (run migrations)",
        -1,
      ))
  }
}

pub fn list_profiles(conn: Connection) -> Result(List(Profile), Error) {
  sqlight.query(
    "SELECT id, display_name, is_active FROM profiles ORDER BY created_at, id",
    on: conn,
    with: [],
    expecting: profile_decoder(),
  )
}

pub fn create_profile(
  conn: Connection,
  id: String,
  display_name: String,
  now: Int,
) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT INTO profiles (id, display_name, created_at, is_active) VALUES (?, ?, ?, 0)",
    on: conn,
    with: [sqlight.text(id), sqlight.text(display_name), sqlight.int(now)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// Makes `id` the one active profile (both updates in one transaction).
pub fn activate(conn: Connection, id: String) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.exec("BEGIN IMMEDIATE", conn))
  let switched = {
    use _ <- result.try(sqlight.exec(
      "UPDATE profiles SET is_active = 0 WHERE is_active = 1",
      conn,
    ))
    use rows <- result.try(sqlight.query(
      "UPDATE profiles SET is_active = 1 WHERE id = ? RETURNING id",
      on: conn,
      with: [sqlight.text(id)],
      expecting: decode.at([0], decode.string),
    ))
    case rows {
      [_] -> Ok(Nil)
      _ ->
        Error(sqlight.SqlightError(
          sqlight.GenericError,
          "unknown profile " <> id,
          -1,
        ))
    }
  }
  case switched {
    Ok(Nil) -> sqlight.exec("COMMIT", conn)
    Error(e) -> {
      let _ = sqlight.exec("ROLLBACK", conn)
      Error(e)
    }
  }
}

/// Adds or refreshes a connected account (same profile and PUUID).
pub fn connect_account(
  conn: Connection,
  a: ConnectedAccount,
) -> Result(Nil, Error) {
  let opt_int = fn(o: Option(Int)) {
    case o {
      Some(v) -> sqlight.int(v)
      None -> sqlight.null()
    }
  }
  sqlight.query(
    "INSERT INTO connected_accounts
       (profile_id, puuid, route, platform, game_name, tag_line, last_resolved_at,
        verification_method, verified_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(profile_id, puuid) DO UPDATE SET
       route = excluded.route, platform = excluded.platform,
       game_name = excluded.game_name, tag_line = excluded.tag_line,
       last_resolved_at = excluded.last_resolved_at,
       verification_method = excluded.verification_method,
       verified_at = excluded.verified_at",
    on: conn,
    with: [
      sqlight.text(a.profile_id),
      sqlight.text(a.puuid),
      sqlight.text(a.route),
      sqlight.text(a.platform),
      sqlight.text(a.game_name),
      sqlight.text(a.tag_line),
      opt_int(a.last_resolved_at),
      sqlight.text(domain.verification_method_to_string(a.verification_method)),
      opt_int(a.verified_at),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// A profile's accounts, most recently verified first.
pub fn accounts(
  conn: Connection,
  profile_id: String,
) -> Result(List(ConnectedAccount), Error) {
  use rows <- result.try(
    sqlight.query(
      "SELECT profile_id, puuid, route, platform, coalesce(game_name, ''),
            coalesce(tag_line, ''), last_resolved_at, verification_method, verified_at
     FROM connected_accounts WHERE profile_id = ?
     ORDER BY verified_at IS NULL, verified_at DESC, puuid",
      on: conn,
      with: [sqlight.text(profile_id)],
      expecting: {
        use profile_id <- decode.field(0, decode.string)
        use puuid <- decode.field(1, decode.string)
        use route <- decode.field(2, decode.string)
        use platform <- decode.field(3, decode.string)
        use game_name <- decode.field(4, decode.string)
        use tag_line <- decode.field(5, decode.string)
        use last_resolved_at <- decode.field(6, decode.optional(decode.int))
        use method_s <- decode.field(7, decode.string)
        use verified_at <- decode.field(8, decode.optional(decode.int))
        decode.success(#(
          profile_id,
          puuid,
          route,
          platform,
          game_name,
          tag_line,
          last_resolved_at,
          method_s,
          verified_at,
        ))
      },
    ),
  )
  Ok(
    list.map(rows, fn(r) {
      ConnectedAccount(
        profile_id: r.0,
        puuid: r.1,
        route: r.2,
        platform: r.3,
        game_name: r.4,
        tag_line: r.5,
        last_resolved_at: r.6,
        verification_method: domain.verification_method_from_string(r.7)
          |> result.unwrap(domain.ManualClaim),
        verified_at: r.8,
      )
    }),
  )
}

/// Right to be forgotten: drops every association with a PUUID (connected
/// accounts on all profiles and the cached Riot ID).
pub fn forget_puuid(conn: Connection, puuid: String) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "DELETE FROM connected_accounts WHERE puuid = ?",
    on: conn,
    with: [sqlight.text(puuid)],
    expecting: decode.dynamic,
  ))
  sqlight.query(
    "DELETE FROM riot_names WHERE puuid = ?",
    on: conn,
    with: [sqlight.text(puuid)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// The active profile and its accounts, for `GET /api/identity`. PUUIDs
/// stay on the server.
pub fn local_identity(conn: Connection) -> Result(domain.LocalIdentity, Error) {
  use profile <- result.try(active_profile(conn))
  use accts <- result.try(accounts(conn, profile.id))
  Ok(domain.LocalIdentity(
    profile_id: profile.id,
    display_name: profile.display_name,
    accounts: list.map(accts, fn(a) {
      domain.IdentityAccount(
        game_name: a.game_name,
        tag_line: a.tag_line,
        platform: a.platform,
        verification_method: a.verification_method,
        unlocks_private: unlocks_private(a),
      )
    }),
  ))
}

// ── T-131: profile-icon challenge ─────────────────────────────────────────

/// Seconds a challenge stays open.
pub const challenge_ttl = 600

pub type IconChallengeResult {
  /// The icon matched: the account is now icon-challenge verified.
  IconVerified
  /// The account still shows another icon.
  WrongIcon(expected: Int)
  NoOpenChallenge
  ChallengeExpired
}

/// A starter icon (1..28, available to every account) that differs from the
/// account's current icon.
pub fn challenge_icon(current_icon: Int, now: Int) -> Int {
  let pick = now / 60 % 28 + 1
  case pick == current_icon {
    True -> pick % 28 + 1
    False -> pick
  }
}

/// Opens (or replaces) the challenge for a connected account and returns
/// the icon the player must set.
pub fn start_icon_challenge(
  conn: Connection,
  profile_id: String,
  puuid: String,
  current_icon: Int,
  now: Int,
) -> Result(Int, Error) {
  let icon = challenge_icon(current_icon, now)
  use _ <- result.try(sqlight.query(
    "INSERT OR REPLACE INTO icon_challenges (profile_id, puuid, icon_id, expires_at)
     VALUES (?, ?, ?, ?)",
    on: conn,
    with: [
      sqlight.text(profile_id),
      sqlight.text(puuid),
      sqlight.int(icon),
      sqlight.int(now + challenge_ttl),
    ],
    expecting: decode.dynamic,
  ))
  Ok(icon)
}

/// Checks the icon Riot now reports. A match stamps the account as
/// icon-challenge verified (one time; PUUIDs never change) and closes the
/// challenge.
pub fn complete_icon_challenge(
  conn: Connection,
  profile_id: String,
  puuid: String,
  observed_icon: Int,
  now: Int,
) -> Result(IconChallengeResult, Error) {
  use rows <- result.try(
    sqlight.query(
      "SELECT icon_id, expires_at FROM icon_challenges WHERE profile_id = ? AND puuid = ?",
      on: conn,
      with: [sqlight.text(profile_id), sqlight.text(puuid)],
      expecting: {
        use icon <- decode.field(0, decode.int)
        use expires_at <- decode.field(1, decode.int)
        decode.success(#(icon, expires_at))
      },
    ),
  )
  case rows {
    [] -> Ok(NoOpenChallenge)
    [#(_, expires_at), ..] if expires_at < now -> Ok(ChallengeExpired)
    [#(icon, _), ..] if icon != observed_icon -> Ok(WrongIcon(icon))
    [_, ..] -> {
      use _ <- result.try(sqlight.query(
        "UPDATE connected_accounts SET verification_method = 'icon_challenge', verified_at = ?
         WHERE profile_id = ? AND puuid = ?",
        on: conn,
        with: [sqlight.int(now), sqlight.text(profile_id), sqlight.text(puuid)],
        expecting: decode.dynamic,
      ))
      use _ <- result.try(sqlight.query(
        "DELETE FROM icon_challenges WHERE profile_id = ? AND puuid = ?",
        on: conn,
        with: [sqlight.text(profile_id), sqlight.text(puuid)],
        expecting: decode.dynamic,
      ))
      Ok(IconVerified)
    }
  }
}

/// The active profile's account with this Riot ID (case-insensitive).
pub fn find_account_by_riot_id(
  conn: Connection,
  profile_id: String,
  game_name: String,
  tag_line: String,
) -> Result(Result(ConnectedAccount, Nil), Error) {
  use accts <- result.try(accounts(conn, profile_id))
  Ok(
    list.find(accts, fn(a) {
      string.lowercase(a.game_name) == string.lowercase(game_name)
      && string.lowercase(a.tag_line) == string.lowercase(tag_line)
    }),
  )
}
