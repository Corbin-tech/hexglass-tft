import db/transaction
import gleam/bit_array
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{GroupSynced}
import sqlight.{type Connection, type Error}

@external(erlang, "hexglass_crypto_ffi", "hmac_sha256_hex")
fn ffi_hmac_sha256_hex(secret: BitArray, payload: BitArray) -> BitArray

pub type SyncedUnit {
  SyncedUnit(unit_id: String, star_level: Int, items: List(String))
}

pub type SyncedTrait {
  SyncedTrait(trait_id: String, tier_level: Int)
}

pub type SyncedAugment {
  SyncedAugment(stage: String, augment_id: String, was_picked: Bool)
}

pub type AnonymizedMatch {
  AnonymizedMatch(
    match_id: String,
    anon_player_hash: String,
    patch: String,
    rank_tier: Int,
    placement: Int,
    played_at: Int,
    units: List(SyncedUnit),
    traits: List(SyncedTrait),
    augments: List(SyncedAugment),
  )
}

/// Deterministic cryptographic anonymizer for study-group exports (strips raw
/// PUUID using HMAC-SHA256 keyed by `group_salt`, 128-bit hex tag).
pub fn anonymize_puuid(puuid: String, group_salt: String) -> String {
  let mac =
    ffi_hmac_sha256_hex(
      bit_array.from_string(group_salt),
      bit_array.from_string("hexglass:puuid:v2:" <> puuid),
    )
  let hex = case bit_array.to_string(mac) {
    Ok(h) -> string.slice(h, 0, 32)
    Error(_) -> ""
  }
  "grp_" <> hex
}

/// Exports anonymized matches as newline-delimited JSON (NDJSON).
pub fn export_ndjson(matches: List(AnonymizedMatch)) -> String {
  matches
  |> list.map(fn(m) { encode_match(m, "anon_player_hash") |> json.to_string })
  |> string.join("\n")
}

/// T-133: v2 match lines, tagged with the sender's `member_id`.
pub fn export_lines_v2(
  matches: List(AnonymizedMatch),
  member_id: String,
) -> String {
  matches
  |> list.map(fn(m) {
    encode_match(AnonymizedMatch(..m, anon_player_hash: member_id), "member_id")
    |> json.to_string
  })
  |> string.join("\n")
}

/// T-133: parses v2 match lines (`member_id` key).
pub fn parse_lines_v2(
  lines: List(String),
) -> Result(List(AnonymizedMatch), json.DecodeError) {
  lines
  |> list.map(string.trim)
  |> list.filter(fn(line) { line != "" })
  |> list.try_map(fn(line) { json.parse(line, match_decoder("member_id")) })
}

/// Parses an NDJSON study-group bundle into anonymized match records.
pub fn parse_ndjson(
  raw: String,
) -> Result(List(AnonymizedMatch), json.DecodeError) {
  raw
  |> string.split("\n")
  |> list.map(string.trim)
  |> list.filter(fn(line) { line != "" })
  |> list.try_map(fn(line) {
    json.parse(line, match_decoder("anon_player_hash"))
  })
}

/// Idempotently imports an NDJSON study-group bundle into SQLite under the
/// `group_synced` scope. Duplicate (match_id, anon_player_hash) rows are skipped.
/// Returns the count of newly inserted matches.
/// T-133: the legacy (v1) import, recording which group the rows came from.
pub fn import_ndjson_for_group(
  conn: Connection,
  raw: String,
  group_id: Option(String),
) -> Result(Int, String) {
  use matches <- result.try(
    parse_ndjson(raw)
    |> result.map_error(fn(_) { "Invalid NDJSON study-group bundle" }),
  )

  insert_all(conn, matches, group_id)
}

/// Inserts matches into the `group_synced` scope (duplicates are skipped).
/// Returns the count of new matches.
pub fn insert_all(
  conn: Connection,
  matches: List(AnonymizedMatch),
  group_id: Option(String),
) -> Result(Int, String) {
  insert_matches(matches, fn(m) {
    use conn <- transaction.write(conn)
    insert_synced_match(conn, m, group_id)
  })
  |> result.map_error(fn(_) { "Database insert failed" })
}

pub fn insert_all_in_transaction(
  conn: Connection,
  matches: List(AnonymizedMatch),
  group_id: Option(String),
) -> Result(Int, Error) {
  insert_matches(matches, fn(m) { insert_synced_match(conn, m, group_id) })
}

fn insert_matches(
  matches: List(AnonymizedMatch),
  insert: fn(AnonymizedMatch) -> Result(Bool, Error),
) -> Result(Int, Error) {
  list.try_fold(matches, 0, fn(inserted, m) {
    insert(m)
    |> result.map(fn(is_new) {
      case is_new {
        True -> inserted + 1
        False -> inserted
      }
    })
  })
}

fn insert_synced_match(
  conn: Connection,
  m: AnonymizedMatch,
  group_id: Option(String),
) -> Result(Bool, Error) {
  use inserted <- result.try(sqlight.query(
    "INSERT OR IGNORE INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, group_id)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?) RETURNING match_id",
    on: conn,
    with: [
      sqlight.text(m.match_id),
      sqlight.text(m.anon_player_hash),
      sqlight.text(m.patch),
      sqlight.int(m.rank_tier),
      sqlight.int(m.placement),
      sqlight.text(domain.scope_to_string(GroupSynced)),
      sqlight.int(m.played_at),
      case group_id {
        Some(g) -> sqlight.text(g)
        None -> sqlight.null()
      },
    ],
    expecting: decode.at([0], decode.string),
  ))

  case inserted {
    [] -> Ok(False)
    _ -> insert_board(conn, m) |> result.replace(True)
  }
}

fn insert_board(conn: Connection, m: AnonymizedMatch) -> Result(Nil, Error) {
  use _ <- result.try(
    m.units
    |> list.index_map(fn(unit, unit_idx) { #(unit, unit_idx) })
    |> list.try_each(fn(pair) {
      let #(u, unit_idx) = pair
      use _ <- result.try(sqlight.query(
        "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(m.match_id),
          sqlight.text(m.anon_player_hash),
          sqlight.text(u.unit_id),
          sqlight.int(u.star_level),
          sqlight.int(list.length(u.items)),
          sqlight.int(unit_idx),
        ],
        expecting: decode.dynamic,
      ))

      u.items
      |> list.index_map(fn(item_id, idx) { #(item_id, idx) })
      |> list.try_each(fn(pair) {
        let #(item_id, slot_idx) = pair
        sqlight.query(
          "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
          on: conn,
          with: [
            sqlight.text(m.match_id),
            sqlight.text(m.anon_player_hash),
            sqlight.text(u.unit_id),
            sqlight.text(item_id),
            sqlight.int(slot_idx),
            sqlight.int(unit_idx),
          ],
          expecting: decode.dynamic,
        )
        |> result.replace(Nil)
      })
    }),
  )

  use _ <- result.try(
    list.try_each(m.traits, fn(t) {
      sqlight.query(
        "INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES (?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(m.match_id),
          sqlight.text(m.anon_player_hash),
          sqlight.text(t.trait_id),
          sqlight.int(t.tier_level),
        ],
        expecting: decode.dynamic,
      )
      |> result.replace(Nil)
    }),
  )

  list.try_each(m.augments, fn(a) {
    let picked = case a.was_picked {
      True -> 1
      False -> 0
    }
    sqlight.query(
      "INSERT OR IGNORE INTO match_augments (match_id, puuid, stage, augment_id, was_picked) VALUES (?, ?, ?, ?, ?)",
      on: conn,
      with: [
        sqlight.text(m.match_id),
        sqlight.text(m.anon_player_hash),
        sqlight.text(a.stage),
        sqlight.text(a.augment_id),
        sqlight.int(picked),
      ],
      expecting: decode.dynamic,
    )
    |> result.replace(Nil)
  })
}

fn encode_match(m: AnonymizedMatch, player_key: String) -> json.Json {
  json.object([
    #("match_id", json.string(m.match_id)),
    #(player_key, json.string(m.anon_player_hash)),
    #("patch", json.string(m.patch)),
    #("rank_tier", json.int(m.rank_tier)),
    #("placement", json.int(m.placement)),
    #("played_at", json.int(m.played_at)),
    #(
      "units",
      json.array(m.units, fn(u) {
        json.object([
          #("unit_id", json.string(u.unit_id)),
          #("star_level", json.int(u.star_level)),
          #("items", json.array(u.items, json.string)),
        ])
      }),
    ),
    #(
      "traits",
      json.array(m.traits, fn(t) {
        json.object([
          #("trait_id", json.string(t.trait_id)),
          #("tier_level", json.int(t.tier_level)),
        ])
      }),
    ),
    #(
      "augments",
      json.array(m.augments, fn(a) {
        json.object([
          #("stage", json.string(a.stage)),
          #("augment_id", json.string(a.augment_id)),
          #("was_picked", json.bool(a.was_picked)),
        ])
      }),
    ),
  ])
}

fn match_decoder(player_key: String) -> decode.Decoder(AnonymizedMatch) {
  let unit_dec = {
    use unit_id <- decode.field("unit_id", decode.string)
    use star_level <- decode.field("star_level", decode.int)
    use items <- decode.field("items", decode.list(decode.string))
    decode.success(SyncedUnit(unit_id:, star_level:, items:))
  }
  let trait_dec = {
    use trait_id <- decode.field("trait_id", decode.string)
    use tier_level <- decode.field("tier_level", decode.int)
    decode.success(SyncedTrait(trait_id:, tier_level:))
  }
  let aug_dec = {
    use stage <- decode.field("stage", decode.string)
    use augment_id <- decode.field("augment_id", decode.string)
    use was_picked <- decode.field("was_picked", decode.bool)
    decode.success(SyncedAugment(stage:, augment_id:, was_picked:))
  }

  use match_id <- decode.field("match_id", decode.string)
  use anon_player_hash <- decode.field(player_key, decode.string)
  use patch <- decode.field("patch", decode.string)
  use rank_tier <- decode.field("rank_tier", decode.int)
  use placement <- decode.field("placement", decode.int)
  use played_at <- decode.field("played_at", decode.int)
  use units <- decode.field("units", decode.list(unit_dec))
  use traits <- decode.field("traits", decode.list(trait_dec))
  use augments <- decode.field("augments", decode.list(aug_dec))
  decode.success(AnonymizedMatch(
    match_id:,
    anon_player_hash:,
    patch:,
    rank_tier:,
    placement:,
    played_at:,
    units:,
    traits:,
    augments:,
  ))
}
