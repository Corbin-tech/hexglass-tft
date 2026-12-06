import db/transaction
import gleam/dynamic/decode
import gleam/list
import gleam/result
import hexglass/domain.{type StagedAugmentPick}
import sqlight.{type Connection, type Error}

pub type OpenSession {
  OpenSession(session_id: String, puuid: String, started_at: Int)
}

/// Persists a live in-game augment selection (picked = 1, unpicked offers = 0)
/// before a Riot Match-v1 match_id exists.
pub fn stage_pick(
  conn: Connection,
  puuid: String,
  pick: StagedAugmentPick,
) -> Result(String, Error) {
  use conn <- transaction.write(conn)
  use sessions <- result.try(sqlight.query(
    // T-130: a staged pick belongs to the active profile.
    "INSERT INTO local_augment_sessions (session_id, puuid, matched_match_id, started_at, owner_profile_id)
     SELECT ?, ?, NULL, ?, id FROM profiles WHERE is_active = 1
     ON CONFLICT(session_id) DO UPDATE SET puuid = excluded.puuid
     WHERE local_augment_sessions.owner_profile_id = excluded.owner_profile_id
       AND (local_augment_sessions.puuid = excluded.puuid
         OR (local_augment_sessions.puuid = 'local_player'
           AND local_augment_sessions.matched_match_id IS NULL))
     RETURNING session_id",
    on: conn,
    with: [
      sqlight.text(pick.session_id),
      sqlight.text(puuid),
      sqlight.int(pick.captured_at_unix),
    ],
    expecting: decode.at([0], decode.string),
  ))
  use _ <- result.try(case sessions {
    [] ->
      Error(sqlight.SqlightError(
        sqlight.GenericError,
        "session belongs to another player or profile",
        -1,
      ))
    _ -> Ok(Nil)
  })
  let stage_str = domain.stage_to_string(pick.stage)
  use _ <- result.try(sqlight.query(
    "DELETE FROM staged_augment_picks WHERE session_id = ? AND stage = ?",
    on: conn,
    with: [sqlight.text(pick.session_id), sqlight.text(stage_str)],
    expecting: decode.dynamic,
  ))
  let all_offers = case
    list.contains(pick.offered_augment_ids, pick.picked_augment_id)
  {
    True -> pick.offered_augment_ids
    False -> [pick.picked_augment_id, ..pick.offered_augment_ids]
  }

  use _ <- result.try(
    list.try_each(list.unique(all_offers), fn(aug_id) {
      let picked_int = case aug_id == pick.picked_augment_id {
        True -> 1
        False -> 0
      }
      sqlight.query(
        "INSERT INTO staged_augment_picks (session_id, stage, augment_id, was_picked, captured_at_unix, owner_profile_id)
         VALUES (?, ?, ?, ?, ?, (SELECT id FROM profiles WHERE is_active = 1))",
        on: conn,
        with: [
          sqlight.text(pick.session_id),
          sqlight.text(stage_str),
          sqlight.text(aug_id),
          sqlight.int(picked_int),
          sqlight.int(pick.captured_at_unix),
        ],
        expecting: decode.dynamic,
      )
      |> result.replace(Nil)
    }),
  )

  Ok(pick.session_id)
}

/// Finds open (unreconciled) local augment sessions for a player belonging
/// to the active profile whose start timestamp falls inside
/// [match_end_unix - 3600, match_end_unix - 300].
pub fn find_matching_open_sessions(
  conn: Connection,
  puuid: String,
  match_end_unix: Int,
) -> Result(List(OpenSession), Error) {
  let window_start = match_end_unix - 3600
  let window_end = match_end_unix - 300
  let row_decoder = {
    use session_id <- decode.field(0, decode.string)
    use p <- decode.field(1, decode.string)
    use started_at <- decode.field(2, decode.int)
    decode.success(OpenSession(session_id:, puuid: p, started_at:))
  }

  sqlight.query(
    "SELECT session_id, puuid, started_at
     FROM local_augment_sessions
     WHERE puuid = ? AND matched_match_id IS NULL AND started_at BETWEEN ? AND ?
       AND owner_profile_id = (SELECT id FROM profiles WHERE is_active = 1)
     ORDER BY started_at DESC",
    on: conn,
    with: [
      sqlight.text(puuid),
      sqlight.int(window_start),
      sqlight.int(window_end),
    ],
    expecting: row_decoder,
  )
}

/// Claims the newest eligible session once per match and player, and copies
/// its picks. The caller must hold a write transaction.
pub fn reconcile_match_in_transaction(
  conn: Connection,
  match_id: String,
  puuid: String,
  match_end_unix: Int,
) -> Result(Bool, Error) {
  use claimed <- result.try(sqlight.query(
    "SELECT 1 FROM local_augment_sessions
     WHERE matched_match_id = ? AND puuid = ? LIMIT 1",
    on: conn,
    with: [sqlight.text(match_id), sqlight.text(puuid)],
    expecting: decode.at([0], decode.int),
  ))
  case claimed {
    [_, ..] -> Ok(False)
    [] -> {
      use sessions <- result.try(find_matching_open_sessions(
        conn,
        puuid,
        match_end_unix,
      ))
      case sessions {
        [] -> Ok(False)
        [session, ..] ->
          reconcile_session(conn, session.session_id, match_id, puuid)
          |> result.replace(True)
      }
    }
  }
}

fn reconcile_session(
  conn: Connection,
  session_id: String,
  match_id: String,
  puuid: String,
) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "UPDATE local_augment_sessions SET matched_match_id = ?
     WHERE session_id = ?",
    on: conn,
    with: [sqlight.text(match_id), sqlight.text(session_id)],
    expecting: decode.dynamic,
  ))

  use _ <- result.try(sqlight.query(
    "INSERT OR IGNORE INTO match_augments (match_id, puuid, stage, augment_id, was_picked)
     SELECT ?, ?, stage, augment_id, was_picked
     FROM staged_augment_picks
     WHERE session_id = ?
       AND owner_profile_id = (SELECT id FROM profiles WHERE is_active = 1)",
    on: conn,
    with: [
      sqlight.text(match_id),
      sqlight.text(puuid),
      sqlight.text(session_id),
    ],
    expecting: decode.dynamic,
  ))

  Ok(Nil)
}
