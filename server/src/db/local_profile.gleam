//// T-100: the local player's identity, set once through
//// `POST /api/profile/local` and used for the personal ledger (staged
//// augment picks, reconcile, personal augment tiers).

import gleam/dynamic/decode
import gleam/option.{type Option, None, Some}
import sqlight.{type Connection, type Error}

pub type LocalProfile {
  LocalProfile(
    puuid: String,
    game_name: String,
    tag_line: String,
    region: String,
  )
}

pub fn get(conn: Connection) -> Result(Option(LocalProfile), Error) {
  case
    sqlight.query(
      "SELECT puuid, game_name, tag_line, region FROM local_profile WHERE id = 1",
      on: conn,
      with: [],
      expecting: {
        use puuid <- decode.field(0, decode.string)
        use game_name <- decode.field(1, decode.string)
        use tag_line <- decode.field(2, decode.string)
        use region <- decode.field(3, decode.string)
        decode.success(LocalProfile(puuid:, game_name:, tag_line:, region:))
      },
    )
  {
    Ok([profile]) -> Ok(Some(profile))
    Ok(_) -> Ok(None)
    Error(e) -> Error(e)
  }
}

pub fn set(conn: Connection, p: LocalProfile, now: Int) -> Result(Nil, Error) {
  case
    sqlight.query(
      "INSERT INTO local_profile (id, puuid, game_name, tag_line, region, updated_at)
       VALUES (1, ?, ?, ?, ?, ?)
       ON CONFLICT(id) DO UPDATE SET puuid = excluded.puuid, game_name = excluded.game_name,
         tag_line = excluded.tag_line, region = excluded.region, updated_at = excluded.updated_at",
      on: conn,
      with: [
        sqlight.text(p.puuid),
        sqlight.text(p.game_name),
        sqlight.text(p.tag_line),
        sqlight.text(p.region),
        sqlight.int(now),
      ],
      expecting: decode.dynamic,
    )
  {
    Ok(_) -> Ok(Nil)
    Error(e) -> Error(e)
  }
}

/// The stored local PUUID, or `fallback` (the demo seed's `local_player`).
pub fn puuid_or(conn: Connection, fallback: String) -> String {
  case get(conn) {
    Ok(Some(p)) -> p.puuid
    _ -> fallback
  }
}
