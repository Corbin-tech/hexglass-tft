import db/augment_store
import db/transaction
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import hexglass/domain.{type DataScope, type RankTier}
import sqlight.{type Connection, type Error}

pub type RiotUnit {
  RiotUnit(character_id: String, tier: Int, item_names: List(String))
}

pub type RiotTrait {
  RiotTrait(name: String, tier_current: Int)
}

pub type RiotParticipant {
  RiotParticipant(
    puuid: String,
    placement: Int,
    units: List(RiotUnit),
    traits: List(RiotTrait),
  )
}

pub type RiotMatchPayload {
  RiotMatchPayload(
    match_id: String,
    patch: String,
    game_end_unix: Int,
    participants: List(RiotParticipant),
  )
}

pub fn decode_match_json(
  raw: String,
) -> Result(RiotMatchPayload, json.DecodeError) {
  let unit_dec = {
    use character_id <- decode.field("character_id", decode.string)
    use tier <- decode.field("tier", decode.int)
    use item_names <- decode.field("itemNames", decode.list(decode.string))
    decode.success(RiotUnit(character_id:, tier:, item_names:))
  }

  let trait_dec = {
    use name <- decode.field("name", decode.string)
    use tier_current <- decode.field("tier_current", decode.int)
    decode.success(RiotTrait(name:, tier_current:))
  }

  let participant_dec = {
    use puuid <- decode.field("puuid", decode.string)
    use placement <- decode.field("placement", decode.int)
    use units <- decode.field("units", decode.list(unit_dec))
    use traits <- decode.field("traits", decode.list(trait_dec))
    decode.success(RiotParticipant(puuid:, placement:, units:, traits:))
  }

  let payload_dec = {
    use match_id <- decode.field("match_id", decode.string)
    use patch <- decode.field("patch", decode.string)
    use game_end_unix <- decode.field("game_end_unix", decode.int)
    use participants <- decode.field(
      "participants",
      decode.list(participant_dec),
    )
    decode.success(RiotMatchPayload(
      match_id:,
      patch:,
      game_end_unix:,
      participants:,
    ))
  }

  json.parse(raw, payload_dec)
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
      use _ <- result.try(insert_participant(
        conn,
        payload.match_id,
        payload.patch,
        payload.game_end_unix,
        rank_tier,
        scope,
        participant,
      ))

      use open_sessions <- result.try(augment_store.find_matching_open_sessions(
        conn,
        participant.puuid,
        payload.game_end_unix,
      ))

      case open_sessions {
        [session, ..] -> {
          use _ <- result.try(augment_store.reconcile_session(
            conn,
            session.session_id,
            payload.match_id,
            participant.puuid,
          ))
          Ok(acc + 1)
        }
        [] -> Ok(acc)
      }
    }),
  )

  Ok(reconciled_count)
}

fn insert_participant(
  conn: Connection,
  match_id: String,
  patch: String,
  played_at: Int,
  rank_tier: RankTier,
  scope: DataScope,
  participant: RiotParticipant,
) -> Result(Nil, Error) {
  use conn <- transaction.write(conn)
  use inserted <- result.try(sqlight.query(
    "INSERT OR IGNORE INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
     VALUES (?, ?, ?, ?, ?, ?, ?) RETURNING match_id",
    on: conn,
    with: [
      sqlight.text(match_id),
      sqlight.text(participant.puuid),
      sqlight.text(patch),
      sqlight.int(domain.rank_tier_to_int(rank_tier)),
      sqlight.int(participant.placement),
      sqlight.text(domain.scope_to_string(scope)),
      sqlight.int(played_at),
    ],
    expecting: decode.at([0], decode.string),
  ))

  case inserted {
    [] -> Ok(Nil)
    _ -> insert_board(conn, match_id, participant)
  }
}

fn insert_board(
  conn: Connection,
  match_id: String,
  participant: RiotParticipant,
) -> Result(Nil, Error) {
  use _ <- result.try(
    participant.units
    |> list.index_map(fn(unit, unit_idx) { #(unit, unit_idx) })
    |> list.try_each(fn(pair) {
      let #(u, unit_idx) = pair
      use _ <- result.try(sqlight.query(
        "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(match_id),
          sqlight.text(participant.puuid),
          sqlight.text(u.character_id),
          sqlight.int(u.tier),
          sqlight.int(list.length(u.item_names)),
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

  list.try_each(participant.traits, fn(t) {
    case t.tier_current > 0 {
      True ->
        sqlight.query(
          "INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES (?, ?, ?, ?)",
          on: conn,
          with: [
            sqlight.text(match_id),
            sqlight.text(participant.puuid),
            sqlight.text(t.name),
            sqlight.int(t.tier_current),
          ],
          expecting: decode.dynamic,
        )
        |> result.replace(Nil)
      False -> Ok(Nil)
    }
  })
}
