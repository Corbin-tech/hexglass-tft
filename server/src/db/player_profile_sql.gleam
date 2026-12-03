import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{
  type MatchHistoryTrait, type MatchHistoryUnit, type PlayerProfileResponse,
  MatchHistoryEntry, MatchHistoryTrait, MatchHistoryUnit, PlayerProfileResponse,
  PlayerSummary,
}
import sqlight.{type Connection}

/// Reads the player's local Set 19 match history ledger from SQLite and builds
/// a Tactics.tools-style profile summary + per-match board breakdown.
pub fn fetch_player_profile(
  conn: Connection,
  riot_id: String,
  region: String,
) -> Result(PlayerProfileResponse, sqlight.Error) {
  let #(game_name, tag_line) = split_riot_id(riot_id)
  let clean_region = case string.trim(region) {
    "" -> "NA1"
    r -> string.uppercase(r)
  }

  let match_dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use patch <- decode.field(2, decode.string)
    use placement <- decode.field(3, decode.int)
    use played_at <- decode.field(4, decode.int)
    decode.success(#(match_id, puuid, patch, placement, played_at))
  }

  use raw_matches <- result.try(sqlight.query(
    "SELECT match_id, puuid, patch, placement, played_at
     FROM matches
     WHERE source_scope = 'local_personal'
     ORDER BY played_at DESC, match_id DESC
     LIMIT 20",
    on: conn,
    with: [],
    expecting: match_dec,
  ))

  let matches =
    list.map(raw_matches, fn(row) {
      let #(match_id, puuid, patch, placement, played_at) = row
      let units = load_match_units(conn, match_id, puuid)
      let traits = load_match_traits(conn, match_id, puuid)
      let augments = load_match_augments(conn, match_id, puuid)
      MatchHistoryEntry(
        match_id:,
        patch:,
        placement:,
        played_at:,
        units:,
        traits:,
        augments:,
      )
    })

  let games = list.length(matches)
  let #(avg_place, top4_rate, win_rate) = case games {
    0 -> #(4.5, 0.0, 0.0)
    n -> {
      let total_place = list.fold(matches, 0, fn(acc, m) { acc + m.placement })
      let top4_count = list.count(matches, fn(m) { m.placement <= 4 })
      let win_count = list.count(matches, fn(m) { m.placement == 1 })
      #(
        int.to_float(total_place) /. int.to_float(n),
        int.to_float(top4_count) *. 100.0 /. int.to_float(n),
        int.to_float(win_count) *. 100.0 /. int.to_float(n),
      )
    }
  }

  let lp = estimate_lp(games, avg_place)
  let rank_label = case lp {
    n if n >= 700 -> "GRANDMASTER"
    n if n >= 300 -> "MASTER"
    n if n >= 100 -> "DIAMOND I"
    _ -> "EMERALD II"
  }

  Ok(PlayerProfileResponse(
    summary: PlayerSummary(
      game_name:,
      tag_line:,
      region: clean_region,
      rank_label:,
      lp:,
      games:,
      avg_place:,
      top4_rate:,
      win_rate:,
    ),
    matches:,
  ))
}

fn load_match_units(
  conn: Connection,
  match_id: String,
  puuid: String,
) -> List(MatchHistoryUnit) {
  let dec = {
    use unit_id <- decode.field(0, decode.string)
    use star_level <- decode.field(1, decode.int)
    use unit_idx <- decode.field(2, decode.int)
    decode.success(#(unit_id, star_level, unit_idx))
  }
  case
    sqlight.query(
      "SELECT unit_id, star_level, unit_idx FROM match_units
       WHERE match_id = ? AND puuid = ?
       ORDER BY star_level DESC, item_count DESC, unit_id ASC",
      on: conn,
      with: [sqlight.text(match_id), sqlight.text(puuid)],
      expecting: dec,
    )
  {
    Ok(rows) ->
      list.map(rows, fn(r) {
        let #(unit_id, star_level, unit_idx) = r
        let #(name, cost) = lookup_unit_meta(unit_id)
        let items = load_unit_items(conn, match_id, puuid, unit_id, unit_idx)
        MatchHistoryUnit(unit_id:, name:, cost:, star_level:, items:)
      })
    Error(_) -> []
  }
}

fn load_unit_items(
  conn: Connection,
  match_id: String,
  puuid: String,
  unit_id: String,
  unit_idx: Int,
) -> List(String) {
  let dec = decode.at([0], decode.string)
  case
    sqlight.query(
      "SELECT item_id FROM match_unit_items
       WHERE match_id = ? AND puuid = ? AND unit_id = ? AND unit_idx = ?
       ORDER BY slot_idx ASC",
      on: conn,
      with: [
        sqlight.text(match_id),
        sqlight.text(puuid),
        sqlight.text(unit_id),
        sqlight.int(unit_idx),
      ],
      expecting: dec,
    )
  {
    Ok(ids) -> list.map(ids, prettify_entity_id)
    Error(_) -> []
  }
}

fn load_match_traits(
  conn: Connection,
  match_id: String,
  puuid: String,
) -> List(MatchHistoryTrait) {
  let dec = {
    use trait_id <- decode.field(0, decode.string)
    use tier_level <- decode.field(1, decode.int)
    decode.success(MatchHistoryTrait(
      name: prettify_entity_id(trait_id),
      tier_level:,
    ))
  }
  case
    sqlight.query(
      "SELECT trait_id, tier_level FROM match_traits
       WHERE match_id = ? AND puuid = ?
       ORDER BY tier_level DESC, trait_id ASC",
      on: conn,
      with: [sqlight.text(match_id), sqlight.text(puuid)],
      expecting: dec,
    )
  {
    Ok(rows) -> rows
    Error(_) -> []
  }
}

fn load_match_augments(
  conn: Connection,
  match_id: String,
  puuid: String,
) -> List(String) {
  let dec = decode.at([0], decode.string)
  case
    sqlight.query(
      "SELECT augment_id FROM match_augments
       WHERE match_id = ? AND puuid = ? AND was_picked = 1
       ORDER BY stage ASC",
      on: conn,
      with: [sqlight.text(match_id), sqlight.text(puuid)],
      expecting: dec,
    )
  {
    Ok(ids) -> list.map(ids, prettify_entity_id)
    Error(_) -> []
  }
}

fn split_riot_id(raw: String) -> #(String, String) {
  let trimmed = string.trim(raw)
  case string.split_once(trimmed, "#") {
    Ok(#(name, tag)) if name != "" && tag != "" -> #(name, tag)
    _ ->
      case trimmed {
        "" -> #("HexPlayer", "NA1")
        name -> #(name, "NA1")
      }
  }
}

fn lookup_unit_meta(unit_id: String) -> #(String, Int) {
  let lower = string.lowercase(unit_id)
  case
    list.find(collab_solver.set19_collab_pool(), fn(c) {
      string.lowercase(c.unit_id) == lower
    })
  {
    Ok(found) -> #(found.name, found.cost)
    Error(_) ->
      case lower {
        "tft19_sona" -> #("Sona", 7)
        "tft19_baronnashor" -> #("Baron Nashor", 7)
        "tft19_rakan" -> #("Rakan", 7)
        "tft19_smeech" -> #("Smeech", 7)
        _ -> #(prettify_entity_id(unit_id), 3)
      }
  }
}

fn prettify_entity_id(raw: String) -> String {
  let stripped =
    raw
    |> string.replace("TFT19_Augment_", "")
    |> string.replace("tft19_augment_", "")
    |> string.replace("TFT19_Item_", "")
    |> string.replace("TFT_Item_", "")
    |> string.replace("TFT19_", "")
    |> string.replace("tft19_", "")
    |> string.replace("_", " ")
  case stripped {
    "" -> raw
    s -> s
  }
}

fn estimate_lp(games: Int, avg_place: Float) -> Int {
  case games {
    0 -> 0
    _ -> {
      let delta = 4.5 -. avg_place
      let bonus = float_to_int_approx(delta *. 220.0)
      int.max(0, 320 + bonus)
    }
  }
}

fn float_to_int_approx(x: Float) -> Int {
  case x >=. 0.0 {
    True ->
      case int.parse(string.split(string.inspect(x), ".") |> first_or("0")) {
        Ok(n) -> n
        Error(_) -> 0
      }
    False -> 0
  }
}

fn first_or(xs: List(String), fallback: String) -> String {
  case xs {
    [head, ..] -> head
    [] -> fallback
  }
}
