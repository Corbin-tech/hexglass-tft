//// T-133: study-group bundles without identities.
////
//// A v2 bundle is a signed NDJSON payload: a header line
//// (`study_group.BundleHeader`) and match lines tagged with the sender's
//// `member_id` (a per-group keyed hash of the PUUID). The writer never emits
//// a PUUID or Riot ID; the reader refuses bundles that contain one, refuses
//// a wrong secret version or a bad signature, checks the sender's bundle
//// chain, and skips retired members. See `docs/research/STORAGE_IDENTITY.md`
//// §D.

import db/transaction
import gleam/dynamic/decode
import gleam/list
import gleam/option.{Some}
import gleam/result
import gleam/string
import hexglass/study_group.{type BundleHeader, BundleHeader}
import sqlight.{type Connection, type Error}
import sync/group_sync.{type AnonymizedMatch}
import sync/signed_sync.{type SignedEnvelope}

/// Legacy v1 bundles (no header, `anon_player_hash` lines) are accepted
/// until 2027-03-01 00:00 UTC, one transition window.
pub const legacy_v1_until = 1_803_859_200

pub type BundleError {
  /// The bundle names another secret version (rotation = ejection).
  WrongSecretVersion(expected: Int, got: Int)
  /// The signature does not match the payload.
  TamperedBundle
  /// The payload carries a real identity field (PUUID or Riot ID).
  RawIdentityField(key: String)
  /// The bundle does not follow the sender's previous bundle.
  OutOfOrder
  LegacyWindowClosed
  InvalidBundle(reason: String)
  StoreFailed
}

pub type ImportReport {
  ImportReport(
    group_id: String,
    member_id: String,
    inserted: Int,
    /// The same bundle was imported before (replay): nothing was added.
    duplicate: Bool,
    /// The sender is retired locally: their rows are not imported.
    retired: Bool,
  )
}

fn store_error(_e: Error) -> BundleError {
  StoreFailed
}

fn last_bundle_hash(
  conn: Connection,
  group_id: String,
  member_id: String,
  direction: String,
) -> Result(String, Error) {
  use rows <- result.try(sqlight.query(
    "SELECT bundle_hash FROM group_bundles
     WHERE group_id = ? AND member_id = ? AND direction = ?
     ORDER BY created_at DESC, rowid DESC LIMIT 1",
    on: conn,
    with: [
      sqlight.text(group_id),
      sqlight.text(member_id),
      sqlight.text(direction),
    ],
    expecting: decode.at([0], decode.string),
  ))
  case rows {
    [h, ..] -> Ok(h)
    [] -> Ok("")
  }
}

fn record_bundle(
  conn: Connection,
  hash: String,
  header: BundleHeader,
  direction: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT OR IGNORE INTO group_bundles (bundle_hash, group_id, member_id, direction, created_at)
     VALUES (?, ?, ?, ?, ?)",
    on: conn,
    with: [
      sqlight.text(hash),
      sqlight.text(header.group_id),
      sqlight.text(header.member_id),
      sqlight.text(direction),
      sqlight.int(header.created_at),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

fn exists(
  conn: Connection,
  sql: String,
  params: List(sqlight.Value),
) -> Result(Bool, Error) {
  use rows <- result.try(sqlight.query(
    sql,
    on: conn,
    with: params,
    expecting: decode.at([0], decode.int),
  ))
  Ok(rows != [0])
}

/// Builds and signs this player's bundle for a group. The payload carries
/// only the keyed `member_id`, never the PUUID or a Riot ID.
pub fn export_bundle(
  conn: Connection,
  group_id: String,
  secret: String,
  secret_version: Int,
  puuid: String,
  matches: List(AnonymizedMatch),
  now: Int,
) -> Result(SignedEnvelope, Error) {
  let member_id = signed_sync.member_id(secret, group_id, puuid)
  use prev <- result.try(last_bundle_hash(conn, group_id, member_id, "out"))
  let header =
    BundleHeader(
      group_id:,
      secret_version:,
      created_at: now,
      member_id:,
      prev_bundle_hash: prev,
    )
  let lines = group_sync.export_lines_v2(matches, member_id)
  let payload = case lines {
    "" -> study_group.encode_bundle_header(header)
    _ -> study_group.encode_bundle_header(header) <> "\n" <> lines
  }
  let envelope = signed_sync.sign_ndjson(group_id, secret, payload)
  use _ <- result.try(join_active_profile(conn, group_id, secret_version, now))
  use _ <- result.try(record_bundle(
    conn,
    signed_sync.bundle_hash(payload),
    header,
    "out",
  ))
  Ok(envelope)
}

/// The first identity key found in a payload, if any.
pub fn find_identity_key(payload: String) -> Result(String, Nil) {
  list.find(study_group.forbidden_identity_keys, fn(k) {
    string.contains(payload, "\"" <> k <> "\":")
    || string.contains(payload, "\"" <> k <> "\" :")
  })
}

/// Verifies and imports a received bundle. `secret_of` returns the group
/// secret for a version; `current_version` is the version this install uses.
pub fn import_bundle(
  conn: Connection,
  envelope: SignedEnvelope,
  secret_of: fn(Int) -> Result(String, Nil),
  current_version: Int,
  now: Int,
) -> Result(ImportReport, BundleError) {
  use _ <- result.try(case find_identity_key(envelope.ndjson_payload) {
    Ok(key) -> Error(RawIdentityField(key))
    Error(Nil) -> Ok(Nil)
  })
  let lines =
    envelope.ndjson_payload
    |> string.split("\n")
    |> list.map(string.trim)
    |> list.filter(fn(l) { l != "" })
  case lines {
    [] -> Error(InvalidBundle("empty bundle"))
    [first, ..rest] ->
      case study_group.decode_bundle_header(first) {
        Ok(header) ->
          import_v2(conn, envelope, header, rest, secret_of, current_version)
        Error(Nil) -> import_v1(conn, envelope, secret_of, current_version, now)
      }
  }
}

fn import_v2(
  conn: Connection,
  envelope: SignedEnvelope,
  header: BundleHeader,
  match_lines: List(String),
  secret_of: fn(Int) -> Result(String, Nil),
  current_version: Int,
) -> Result(ImportReport, BundleError) {
  use _ <- result.try(case header.group_id == envelope.group_id {
    True -> Ok(Nil)
    False -> Error(InvalidBundle("header group differs from envelope"))
  })
  use _ <- result.try(case header.secret_version == current_version {
    True -> Ok(Nil)
    False -> Error(WrongSecretVersion(current_version, header.secret_version))
  })
  use secret <- result.try(
    secret_of(header.secret_version)
    |> result.replace_error(WrongSecretVersion(
      current_version,
      header.secret_version,
    )),
  )
  use _ <- result.try(case signed_sync.verify_envelope(secret, envelope) {
    True -> Ok(Nil)
    False -> Error(TamperedBundle)
  })
  let hash = signed_sync.bundle_hash(envelope.ndjson_payload)
  let report =
    ImportReport(
      group_id: header.group_id,
      member_id: header.member_id,
      inserted: 0,
      duplicate: False,
      retired: False,
    )
  use conn <- transaction.write_with(conn, store_error)
  use seen <- result.try(
    exists(conn, "SELECT COUNT(*) FROM group_bundles WHERE bundle_hash = ?", [
      sqlight.text(hash),
    ])
    |> result.map_error(store_error),
  )
  case seen {
    True -> Ok(ImportReport(..report, duplicate: True))
    False -> {
      use last <- result.try(
        last_bundle_hash(conn, header.group_id, header.member_id, "in")
        |> result.map_error(store_error),
      )
      use _ <- result.try(case last == "" || header.prev_bundle_hash == last {
        True -> Ok(Nil)
        False -> Error(OutOfOrder)
      })
      use matches <- result.try(
        group_sync.parse_lines_v2(match_lines)
        |> result.replace_error(InvalidBundle("unreadable match line")),
      )
      // Every line must belong to the member named in the header.
      use _ <- result.try(
        case
          list.all(matches, fn(m) { m.anon_player_hash == header.member_id })
        {
          True -> Ok(Nil)
          False -> Error(InvalidBundle("line member differs from header"))
        },
      )
      use retired <- result.try(
        exists(
          conn,
          "SELECT COUNT(*) FROM retired_member_ids WHERE group_id = ? AND member_id = ?",
          [sqlight.text(header.group_id), sqlight.text(header.member_id)],
        )
        |> result.map_error(store_error),
      )
      use inserted <- result.try(case retired {
        True -> Ok(0)
        False ->
          group_sync.insert_all_in_transaction(
            conn,
            matches,
            Some(header.group_id),
          )
          |> result.map_error(store_error)
      })
      use _ <- result.try(
        join_active_profile(
          conn,
          header.group_id,
          header.secret_version,
          header.created_at,
        )
        |> result.map_error(store_error),
      )
      use _ <- result.try(
        remember_member(conn, header) |> result.map_error(store_error),
      )
      use _ <- result.try(
        record_bundle(conn, hash, header, "in") |> result.map_error(store_error),
      )
      Ok(ImportReport(..report, inserted:, retired:))
    }
  }
}

fn import_v1(
  conn: Connection,
  envelope: SignedEnvelope,
  secret_of: fn(Int) -> Result(String, Nil),
  current_version: Int,
  now: Int,
) -> Result(ImportReport, BundleError) {
  use _ <- result.try(case now <= legacy_v1_until {
    True -> Ok(Nil)
    False -> Error(LegacyWindowClosed)
  })
  use secret <- result.try(
    secret_of(current_version)
    |> result.replace_error(WrongSecretVersion(current_version, 0)),
  )
  use _ <- result.try(case signed_sync.verify_envelope(secret, envelope) {
    True -> Ok(Nil)
    False -> Error(TamperedBundle)
  })
  use _ <- result.try(
    join_active_profile(conn, envelope.group_id, current_version, now)
    |> result.map_error(store_error),
  )
  use inserted <- result.try(
    group_sync.import_ndjson_for_group(
      conn,
      envelope.ndjson_payload,
      Some(envelope.group_id),
    )
    |> result.map_error(InvalidBundle),
  )
  Ok(ImportReport(
    group_id: envelope.group_id,
    member_id: "",
    inserted:,
    duplicate: False,
    retired: False,
  ))
}

/// Makes the active profile a member of a group (it holds the group secret:
/// it imported or exported a bundle). Membership decides which group rows
/// the profile sees.
pub fn join_active_profile(
  conn: Connection,
  group_id: String,
  secret_version: Int,
  now: Int,
) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "INSERT INTO groups (id, name, secret_version, created_at) VALUES (?, ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET secret_version = excluded.secret_version",
    on: conn,
    with: [
      sqlight.text(group_id),
      sqlight.text(group_id),
      sqlight.int(secret_version),
      sqlight.int(now),
    ],
    expecting: decode.dynamic,
  ))
  sqlight.query(
    "INSERT OR IGNORE INTO profile_groups (profile_id, group_id, joined_at)
     SELECT id, ?, ? FROM profiles WHERE is_active = 1",
    on: conn,
    with: [sqlight.text(group_id), sqlight.int(now)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// Removes a profile from a group; the rows stay, but this profile stops
/// seeing them.
pub fn leave_group(
  conn: Connection,
  profile_id: String,
  group_id: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "DELETE FROM profile_groups WHERE profile_id = ? AND group_id = ?",
    on: conn,
    with: [sqlight.text(profile_id), sqlight.text(group_id)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

fn remember_member(
  conn: Connection,
  header: BundleHeader,
) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "INSERT INTO groups (id, name, secret_version, created_at) VALUES (?, ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET secret_version = excluded.secret_version",
    on: conn,
    with: [
      sqlight.text(header.group_id),
      sqlight.text(header.group_id),
      sqlight.int(header.secret_version),
      sqlight.int(header.created_at),
    ],
    expecting: decode.dynamic,
  ))
  sqlight.query(
    "INSERT OR IGNORE INTO group_members (group_id, member_id, display_label) VALUES (?, ?, ?)",
    on: conn,
    with: [
      sqlight.text(header.group_id),
      sqlight.text(header.member_id),
      sqlight.text(study_group.default_member_label(header.member_id)),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// A locally chosen pen name for a member (never their Riot ID).
pub fn set_member_label(
  conn: Connection,
  group_id: String,
  member_id: String,
  label: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "UPDATE group_members SET display_label = ? WHERE group_id = ? AND member_id = ?",
    on: conn,
    with: [sqlight.text(label), sqlight.text(group_id), sqlight.text(member_id)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

/// Honors local deletion: drops every row of that member in that group and
/// remembers the member id so their bundles are never re-imported.
pub fn retire_member(
  conn: Connection,
  group_id: String,
  member_id: String,
  now: Int,
) -> Result(Nil, Error) {
  use conn <- transaction.write(conn)
  let scope =
    "SELECT match_id FROM matches WHERE source_scope = 'group_synced' AND group_id = ?1 AND puuid = ?2"
  let p = [sqlight.text(group_id), sqlight.text(member_id)]
  use _ <- result.try(
    list.try_each(
      ["match_units", "match_unit_items", "match_traits", "match_augments"],
      fn(table) {
        sqlight.query(
          "DELETE FROM "
            <> table
            <> " WHERE puuid = ?2 AND match_id IN ("
            <> scope
            <> ")",
          on: conn,
          with: p,
          expecting: decode.dynamic,
        )
        |> result.replace(Nil)
      },
    ),
  )
  use _ <- result.try(sqlight.query(
    "DELETE FROM matches WHERE source_scope = 'group_synced' AND group_id = ?1 AND puuid = ?2",
    on: conn,
    with: p,
    expecting: decode.dynamic,
  ))
  use _ <- result.try(sqlight.query(
    "DELETE FROM group_members WHERE group_id = ?1 AND member_id = ?2",
    on: conn,
    with: p,
    expecting: decode.dynamic,
  ))
  sqlight.query(
    "INSERT OR IGNORE INTO retired_member_ids (group_id, member_id, retired_at) VALUES (?, ?, ?)",
    on: conn,
    with: [sqlight.text(group_id), sqlight.text(member_id), sqlight.int(now)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

pub fn bundle_error_message(e: BundleError) -> String {
  case e {
    WrongSecretVersion(expected, got) ->
      "Bundle uses secret version "
      <> string.inspect(got)
      <> "; this install uses "
      <> string.inspect(expected)
    TamperedBundle -> "Bundle signature does not match"
    RawIdentityField(key) -> "Bundle contains a raw identity field: " <> key
    OutOfOrder -> "Bundle does not follow the sender's previous bundle"
    LegacyWindowClosed -> "Legacy v1 bundles are no longer accepted"
    InvalidBundle(reason) -> "Invalid bundle: " <> reason
    StoreFailed -> "Could not store the bundle"
  }
}
