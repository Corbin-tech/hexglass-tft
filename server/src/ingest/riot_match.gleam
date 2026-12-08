import db/augment_store
import db/transaction
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{type DataScope, type RankTier, PublicRiotApi}
import hexglass/riot_ids
import sqlight.{type Connection, type Error}

pub type RiotUnit {
  RiotUnit(
    character_id: String,
    tier: Int,
    item_names: List(String),
    /// Final-board cell as normalized `(board_row, board_col)` — row 0 is
    /// the back row nearest the player's own bench, rows cover only the
    /// player's own half, columns span 0-6. `None` = unknown.
    position: option.Option(#(Int, Int)),
  )
}

pub type RiotTrait {
  /// `num_units` is Riot's trait count (star levels for K/DA). 0 = absent.
  RiotTrait(name: String, tier_current: Int, num_units: Int)
}

/// Match-v1 participant tempo telemetry. `None` means the payload did not
/// carry the field, and it is stored as NULL (unknown), never as 0.
pub type RiotParticipantStats {
  RiotParticipantStats(
    gold_left: Option(Int),
    last_round: Option(Int),
    level: Option(Int),
    time_eliminated: Option(Float),
    players_eliminated: Option(Int),
    total_damage_to_players: Option(Int),
  )
}

pub type RiotParticipant {
  RiotParticipant(
    puuid: String,
    placement: Int,
    units: List(RiotUnit),
    traits: List(RiotTrait),
    stats: RiotParticipantStats,
  )
}

/// Participant telemetry with every field unknown.
pub fn unknown_participant_stats() -> RiotParticipantStats {
  RiotParticipantStats(None, None, None, None, None, None)
}

pub type RiotMatchPayload {
  RiotMatchPayload(
    match_id: String,
    patch: String,
    game_end_unix: Int,
    queue_id: Int,
    participants: List(RiotParticipant),
  )
}

/// T-082 position-field finding (verified live 2026-12-02 on 12 ranked Set 19
/// matches): Riot's TFT Match-v1 units carry only `character_id`,
/// `itemNames`, `name` (empty), `rarity` and `tier`. There is NO `position`
/// object (an open request upstream: RiotGames/developer-relations#186), so
/// this decode stays OPTIONAL and works if Riot ever ships the field.
///
/// Canonical mapping (matching the roadmap's expected semantics, and the
/// documented CoordinateDTO shape if it ever lands on units): the payload
/// reports `position: {"x": <col 0-6>, "y": <row 0-3>}` on the player's OWN
/// half with row 0 = back row nearest the own bench. Out-of-range values are
/// treated as unknown (NULL) rather than stored garbage.
fn unit_decoder() -> decode.Decoder(RiotUnit) {
  use character_id <- decode.field("character_id", decode.string)
  use tier <- decode.field("tier", decode.int)
  use item_names <- decode.optional_field(
    "itemNames",
    [],
    decode.list(decode.string),
  )
  use raw_position <- decode.optional_field(
    "position",
    option.None,
    decode.optional(position_decoder()),
  )
  decode.success(RiotUnit(
    character_id: riot_ids.unit_id(character_id),
    tier:,
    item_names: list.map(item_names, riot_ids.item_id),
    position: normalize_position(raw_position),
  ))
}

fn position_decoder() -> decode.Decoder(#(Int, Int)) {
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  decode.success(#(y, x))
}

/// Keeps only in-range own-half cells: rows 0-3, columns 0-6.
fn normalize_position(
  raw: option.Option(#(Int, Int)),
) -> option.Option(#(Int, Int)) {
  case raw {
    option.Some(#(row, col)) ->
      case row >= 0 && row <= 3 && col >= 0 && col <= 6 {
        True -> option.Some(#(row, col))
        False -> option.None
      }
    option.None -> option.None
  }
}

fn trait_decoder() -> decode.Decoder(RiotTrait) {
  use name <- decode.field("name", decode.string)
  use tier_current <- decode.field("tier_current", decode.int)
  use num_units <- decode.optional_field("num_units", 0, decode.int)
  decode.success(RiotTrait(
    name: riot_ids.trait_id(name),
    tier_current:,
    num_units:,
  ))
}

fn participant_decoder() -> decode.Decoder(RiotParticipant) {
  use puuid <- decode.field("puuid", decode.string)
  use placement <- decode.field("placement", decode.int)
  use units <- decode.field("units", decode.list(unit_decoder()))
  use traits <- decode.field("traits", decode.list(trait_decoder()))
  let int_stat = decode.optional(decode.int)
  // JSON may carry a whole number for a float field.
  let float_stat =
    decode.optional(
      decode.one_of(decode.float, [decode.int |> decode.map(int.to_float)]),
    )
  use gold_left <- decode.optional_field("gold_left", None, int_stat)
  use last_round <- decode.optional_field("last_round", None, int_stat)
  use level <- decode.optional_field("level", None, int_stat)
  use time_eliminated <- decode.optional_field(
    "time_eliminated",
    None,
    float_stat,
  )
  use players_eliminated <- decode.optional_field(
    "players_eliminated",
    None,
    int_stat,
  )
  use total_damage_to_players <- decode.optional_field(
    "total_damage_to_players",
    None,
    int_stat,
  )
  decode.success(RiotParticipant(
    puuid:,
    placement:,
    units:,
    traits:,
    stats: RiotParticipantStats(
      gold_left:,
      last_round:,
      level:,
      time_eliminated:,
      players_eliminated:,
      total_damage_to_players:,
    ),
  ))
}

pub fn decode_match_json(
  raw: String,
) -> Result(RiotMatchPayload, json.DecodeError) {
  let payload_dec = {
    use match_id <- decode.field("match_id", decode.string)
    use patch <- decode.field("patch", decode.string)
    use game_end_unix <- decode.field("game_end_unix", decode.int)
    use queue_id <- decode.optional_field("queue_id", 1100, decode.int)
    use participants <- decode.field(
      "participants",
      decode.list(participant_decoder()),
    )
    decode.success(RiotMatchPayload(
      match_id:,
      patch:,
      game_end_unix:,
      queue_id:,
      participants:,
    ))
  }

  json.parse(raw, payload_dec)
}

/// Returns the Set 19 patch label (for example `"19.1"`) for a match.
///
/// Verified live 2026-12-02: `info.game_version` is
/// `"TFT Unreal Version ?.?.?.?"` and carries no numbers, so it cannot give
/// a patch. Only a `19.x` token is trusted (no other major can be a Set 19
/// patch). Every other value falls back to the active patch.
/// shortcut: every live Set 19 match is labelled with the active patch.
/// Upgrade when patch 19.2 ships: map `game_datetime` to a patch calendar.
pub fn extract_patch_from_version(raw: String) -> String {
  let numeric =
    raw
    |> string.replace("(", " ")
    |> string.split(" ")
    |> list.find_map(fn(token) {
      case string.split(token, ".") {
        ["19", minor, ..] ->
          case int.parse(minor) {
            Ok(_) -> Ok("19." <> minor)
            Error(_) -> Error(Nil)
          }
        _ -> Error(Nil)
      }
    })
  case numeric {
    Ok(patch) -> patch
    Error(Nil) -> domain.set19_active_patch
  }
}

/// Decodes an official Riot TFT Match-v1 JSON payload (`metadata` + `info`),
/// returning `#(tft_set_number, RiotMatchPayload)`. Never decodes augments.
pub fn decode_riot_v1_match_json(
  raw: String,
) -> Result(#(Int, RiotMatchPayload), json.DecodeError) {
  let metadata_dec = {
    use match_id <- decode.field("match_id", decode.string)
    decode.success(match_id)
  }

  let info_dec = {
    use game_datetime <- decode.field("game_datetime", decode.int)
    use game_version <- decode.optional_field(
      "game_version",
      domain.set19_active_patch,
      decode.string,
    )
    use queue_id <- decode.optional_field("queue_id", 1100, decode.int)
    use tft_set_number <- decode.optional_field(
      "tft_set_number",
      19,
      decode.int,
    )
    use participants <- decode.field(
      "participants",
      decode.list(participant_decoder()),
    )
    decode.success(#(
      game_datetime,
      game_version,
      queue_id,
      tft_set_number,
      participants,
    ))
  }

  let envelope_dec = {
    use match_id <- decode.field("metadata", metadata_dec)
    use #(game_datetime, game_version, queue_id, tft_set_number, participants) <- decode.field(
      "info",
      info_dec,
    )
    let played_at = case game_datetime > 10_000_000_000 {
      True -> game_datetime / 1000
      False -> game_datetime
    }
    let patch = extract_patch_from_version(game_version)
    decode.success(#(
      tft_set_number,
      RiotMatchPayload(
        match_id:,
        patch:,
        game_end_unix: played_at,
        queue_id:,
        participants:,
      ),
    ))
  }

  json.parse(raw, envelope_dec)
}

/// T-101: reconcile the local player's newest match. `fetch_latest` returns
/// the raw official Match-v1 JSON (`metadata` + `info`) of that player's
/// newest match, or an error message. A second run reconciles 0 (idempotent).
pub fn reconcile_latest(
  conn: Connection,
  puuid: String,
  fetch_latest: fn(String) -> Result(String, String),
) -> Result(Int, String) {
  use raw <- result.try(fetch_latest(puuid))
  case decode_riot_v1_match_json(raw) {
    Error(_) -> Error("invalid Riot Match-v1 payload")
    Ok(#(19, payload)) ->
      ingest_and_reconcile(
        conn,
        payload,
        puuid,
        domain.AllRanks,
        domain.LocalPersonal,
      )
      |> result.map_error(fn(_) { "reconciliation failed" })
    Ok(_) -> Ok(0)
  }
}

/// Idempotently ingests a Riot Match-v1 participant record and reconciles any
/// open local augment session matching (puuid, game_end_unix window).
pub fn ingest_and_reconcile(
  conn: Connection,
  payload: RiotMatchPayload,
  target_puuid: String,
  rank_tier: RankTier,
  scope: DataScope,
) -> Result(Int, Error) {
  let matching_participants =
    list.filter(payload.participants, fn(p) { p.puuid == target_puuid })

  use reconciled_count <- result.try(
    list.try_fold(matching_participants, 0, fn(acc, participant) {
      use conn <- transaction.write(conn)
      use _ <- result.try(insert_participant_rows(
        conn,
        payload.match_id,
        payload.patch,
        payload.game_end_unix,
        payload.queue_id,
        rank_tier,
        scope,
        participant,
      ))

      use reconciled <- result.try(augment_store.reconcile_match_in_transaction(
        conn,
        payload.match_id,
        participant.puuid,
        payload.game_end_unix,
      ))
      case reconciled {
        True -> Ok(acc + 1)
        False -> Ok(acc)
      }
    }),
  )

  Ok(reconciled_count)
}

/// Idempotently ingests all participants from a live Riot Match-v1 match into
/// the `public_riot` scope. Strictly never writes to `match_augments`.
/// Returns the number of newly inserted participant rows.
/// `rank_of` gives each participant's rank (T-096): a crawl knows only its
/// seed players' tier, and the rest of the lobby is unknown (`AllRanks`).
pub fn ingest_public_match(
  conn: Connection,
  payload: RiotMatchPayload,
  rank_of: fn(String) -> RankTier,
) -> Result(Int, Error) {
  list.try_fold(payload.participants, 0, fn(acc, participant) {
    use inserted <- result.try(insert_participant(
      conn,
      payload.match_id,
      payload.patch,
      payload.game_end_unix,
      payload.queue_id,
      rank_of(participant.puuid),
      PublicRiotApi,
      participant,
    ))
    case inserted {
      True -> Ok(acc + 1)
      False -> Ok(acc)
    }
  })
}

fn match_participant_exists(
  conn: Connection,
  match_id: String,
  puuid: String,
) -> Result(Bool, Error) {
  use rows <- result.try(sqlight.query(
    "SELECT 1 FROM matches WHERE match_id = ? AND puuid = ? LIMIT 1",
    on: conn,
    with: [sqlight.text(match_id), sqlight.text(puuid)],
    expecting: decode.at([0], decode.int),
  ))
  Ok(rows != [])
}

/// Writes one participant's match, unit, item and trait rows in a single
/// transaction (T-095): a failure part way through leaves no partial board,
/// so a retry ingests the full board instead of skipping it.
fn insert_participant(
  conn: Connection,
  match_id: String,
  patch: String,
  played_at: Int,
  queue_id: Int,
  rank_tier: RankTier,
  scope: DataScope,
  participant: RiotParticipant,
) -> Result(Bool, Error) {
  use conn <- transaction.write(conn)
  insert_participant_rows(
    conn,
    match_id,
    patch,
    played_at,
    queue_id,
    rank_tier,
    scope,
    participant,
  )
}

fn insert_participant_rows(
  conn: Connection,
  match_id: String,
  patch: String,
  played_at: Int,
  queue_id: Int,
  rank_tier: RankTier,
  scope: DataScope,
  participant: RiotParticipant,
) -> Result(Bool, Error) {
  use exists <- result.try(match_participant_exists(
    conn,
    match_id,
    participant.puuid,
  ))
  case exists {
    True -> Ok(False)
    False -> {
      use _ <- result.try(sqlight.query(
        "INSERT OR IGNORE INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id, gold_left, last_round, level, time_eliminated, players_eliminated, total_damage_to_players)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(match_id),
          sqlight.text(participant.puuid),
          sqlight.text(patch),
          sqlight.int(domain.rank_tier_to_int(rank_tier)),
          sqlight.int(participant.placement),
          sqlight.text(domain.scope_to_string(scope)),
          sqlight.int(played_at),
          sqlight.int(queue_id),
          sqlight.nullable(sqlight.int, participant.stats.gold_left),
          sqlight.nullable(sqlight.int, participant.stats.last_round),
          sqlight.nullable(sqlight.int, participant.stats.level),
          sqlight.nullable(sqlight.float, participant.stats.time_eliminated),
          sqlight.nullable(sqlight.int, participant.stats.players_eliminated),
          sqlight.nullable(
            sqlight.int,
            participant.stats.total_damage_to_players,
          ),
        ],
        expecting: decode.dynamic,
      ))

      use _ <- result.try(
        participant.units
        |> list.index_map(fn(unit, unit_idx) { #(unit, unit_idx) })
        |> list.try_each(fn(pair) {
          let #(u, unit_idx) = pair
          use _ <- result.try(sqlight.query(
            "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col, unit_idx) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            on: conn,
            with: [
              sqlight.text(match_id),
              sqlight.text(participant.puuid),
              sqlight.text(u.character_id),
              sqlight.int(u.tier),
              sqlight.int(list.length(u.item_names)),
              position_param(u.position, 0),
              position_param(u.position, 1),
              sqlight.int(unit_idx),
            ],
            expecting: decode.dynamic,
          ))

          u.item_names
          |> list.index_map(fn(item_id, idx) { #(item_id, idx) })
          |> list.try_each(fn(pair) {
            let #(item_id, slot_idx) = pair
            sqlight.query(
              "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
              on: conn,
              with: [
                sqlight.text(match_id),
                sqlight.text(participant.puuid),
                sqlight.text(u.character_id),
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
        list.try_each(participant.traits, fn(t) {
          case t.tier_current > 0 {
            True ->
              sqlight.query(
                "INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units) VALUES (?, ?, ?, ?, ?)",
                on: conn,
                with: [
                  sqlight.text(match_id),
                  sqlight.text(participant.puuid),
                  sqlight.text(t.name),
                  sqlight.int(t.tier_current),
                  sqlight.int(t.num_units),
                ],
                expecting: decode.dynamic,
              )
              |> result.replace(Nil)
            False -> Ok(Nil)
          }
        }),
      )

      Ok(True)
    }
  }
}

/// Binds the row (idx 0) or column (idx 1) half of an optional board
/// position; unknown positions bind SQL NULL.
fn position_param(position: Option(#(Int, Int)), idx: Int) -> sqlight.Value {
  case position, idx {
    Some(#(row, _)), 0 -> sqlight.int(row)
    Some(#(_, col)), _ -> sqlight.int(col)
    None, _ -> sqlight.null()
  }
}
