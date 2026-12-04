import db/bookmarks_store
import db/comps_cache
import db/scoped_queries
import gleam/dict
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  AllRanks, ByAugment, ByUnit, ExplorerQuery, LocalPersonal, SavedBookmark,
  SortByAvgPlace,
}
import ingest/cdragon
import sqlight.{type Connection, type Error}

/// Seeds realistic full 8-unit Set 19: Prismatic Tour demo matches across
/// `local_personal`, `public_riot` (strictly zero augments for Riot TOS), and
/// `group_synced`, auto-upgrading any legacy 1-unit/2-unit seed rows.
pub fn seed_demo_if_empty(conn: Connection) -> Result(Int, Error) {
  let count_dec = decode.at([0], decode.int)
  use total_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM matches WHERE source_scope = 'local_personal'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  use legacy_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM matches WHERE match_id LIKE 'NA1_DEMO_%'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  use local_unit_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM match_units WHERE match_id LIKE 'NA1_S19_%'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  let total = case total_rows {
    [n, ..] -> n
    [] -> 0
  }
  let legacy = case legacy_rows {
    [n, ..] -> n
    [] -> 0
  }
  let local_units = case local_unit_rows {
    [n, ..] -> n
    [] -> 0
  }

  let needs_local_upgrade = total > 0 && local_units > 0 && local_units < 48

  use inserted <- result.try(
    case total == 0 || { total > 0 && total == legacy } || needs_local_upgrade {
      False -> Ok(0)
      True -> {
        use _ <- result.try(case legacy > 0 {
          True -> clear_match_prefix(conn, "NA1_DEMO_%")
          False -> Ok(Nil)
        })
        use _ <- result.try(case needs_local_upgrade {
          True -> clear_match_prefix(conn, "NA1_S19_%")
          False -> Ok(Nil)
        })
        use _ <- result.try(seed_catalog(conn))
        use _ <- result.try(seed_matches(conn))
        use _ <- result.try(seed_bookmarks(conn))
        Ok(12)
      }
    },
  )

  use _ <- result.try(seed_public_if_empty(conn))
  use _ <- result.try(seed_group_if_empty(conn))
  use _ <- result.try(adopt_demo_group_rows(conn))
  use _ <- result.try(tag_demo_queue_ids(conn))
  use _ <- result.try(seed_extended_items_if_missing(conn))
  use _ <- result.try(mark_demo_rows(conn))
  // Seeding can write outside `transaction.write`, so the comps cache
  // generation is bumped here to keep test and boot-time payloads honest.
  comps_cache.bump()
  Ok(inserted)
}

/// T-093: every seeded match is a demo row. Runs on every boot and only
/// touches the seed ID prefixes, never ingested live matches.
fn mark_demo_rows(conn: Connection) -> Result(Nil, Error) {
  sqlight.exec(
    "UPDATE matches SET is_demo = 1 WHERE is_demo = 0 AND ("
      <> "match_id LIKE 'NA1\\_S19\\_%' ESCAPE '\\' OR "
      <> "match_id LIKE 'NA1\\_PUB19\\_%' ESCAPE '\\' OR "
      <> "match_id LIKE 'NA1\\_GRP19\\_%' ESCAPE '\\' OR "
      <> "match_id LIKE 'NA1\\_DEMO\\_%' ESCAPE '\\')",
    conn,
  )
}

/// Idempotently attaches representative Set 19 Ornn Artifacts, Radiant items,
/// and Emblems to secondary units on seeded demo matches so Data Explorer
/// `ARTIFACTS`, `RADIANT`, and `EMBLEMS` sub-filters display live stats
/// immediately offline.
fn seed_extended_items_if_missing(conn: Connection) -> Result(Nil, Error) {
  let extra_rows = [
    // Public Riot scope — Artifacts, Radiant items, Emblems on secondary units
    #(
      "NA1_PUB19_01",
      "pub_p1",
      "TFT19_AkaliKDA",
      "TFT_Item_Artifact_LichBane",
      0,
    ),
    #(
      "NA1_PUB19_02",
      "pub_p2",
      "TFT19_Leona",
      "TFT_Item_Artifact_MogulsMail",
      0,
    ),
    #(
      "NA1_PUB19_03",
      "pub_p3",
      "TFT19_AkaliKDA",
      "TFT5_Item_SpearOfShojinRadiant",
      0,
    ),
    #("NA1_PUB19_04", "pub_p4", "TFT19_Leona", "TFT19_Item_KDAEmblemItem", 0),
    #(
      "NA1_PUB19_06",
      "pub_p6",
      "TFT19_Aphelios",
      "TFT_Item_Artifact_RapidFirecannon",
      0,
    ),
    #("NA1_PUB19_07", "pub_p7", "TFT19_Yuumi", "TFT4_Item_OrnnMuramana", 0),
    #(
      "NA1_PUB19_08",
      "pub_p8",
      "TFT19_Aphelios",
      "TFT5_Item_InfinityEdgeRadiant",
      0,
    ),
    #(
      "NA1_PUB19_09",
      "pub_p9",
      "TFT19_Yuumi",
      "TFT19_Item_HeartsteelEmblemItem",
      0,
    ),
    #("NA1_PUB19_11", "pub_p11", "TFT19_Vi", "TFT_Item_Artifact_Fishbones", 0),
    #("NA1_PUB19_12", "pub_p12", "TFT19_Thresh", "TFT19_Item_JazzEmblemItem", 0),
    #(
      "NA1_PUB19_13",
      "pub_p13",
      "TFT19_Vi",
      "TFT5_Item_GuinsoosRagebladeRadiant",
      0,
    ),
    #(
      "NA1_PUB19_16",
      "pub_p16",
      "TFT19_Zeri",
      "TFT4_Item_OrnnZhonyasParadox",
      0,
    ),
    #(
      "NA1_PUB19_17",
      "pub_p17",
      "TFT19_Zeri",
      "TFT5_Item_JeweledGauntletRadiant",
      0,
    ),
    #(
      "NA1_PUB19_19",
      "pub_p19",
      "TFT19_Ahri",
      "TFT19_Item_IonicSparkEmblemItem",
      0,
    ),
    // Local Personal scope — Artifacts, Radiant items, Emblems on secondary units
    #(
      "NA1_S19_01",
      "local_player",
      "TFT19_AkaliKDA",
      "TFT_Item_Artifact_LichBane",
      0,
    ),
    #(
      "NA1_S19_02",
      "local_player",
      "TFT19_Leona",
      "TFT5_Item_SpearOfShojinRadiant",
      0,
    ),
    #("NA1_S19_03", "local_player", "TFT19_Vi", "TFT19_Item_JazzEmblemItem", 0),
    #(
      "NA1_S19_04",
      "local_player",
      "TFT19_Thresh",
      "TFT_Item_Artifact_MogulsMail",
      0,
    ),
    #(
      "NA1_S19_06",
      "local_player",
      "TFT19_Leona",
      "TFT19_Item_KDAEmblemItem",
      0,
    ),
    #(
      "NA1_S19_09",
      "local_player",
      "TFT19_Aphelios",
      "TFT_Item_Artifact_RapidFirecannon",
      0,
    ),
    #(
      "NA1_S19_10",
      "local_player",
      "TFT19_AkaliKDA",
      "TFT5_Item_JeweledGauntletRadiant",
      0,
    ),
    #("NA1_S19_12", "local_player", "TFT19_Zeri", "TFT4_Item_OrnnMuramana", 0),
  ]
  list.try_each(extra_rows, fn(row) {
    let #(match_id, puuid, unit_id, item_id, slot_idx) = row
    // `match_unit_items` has no unique key, so `INSERT OR IGNORE` would add
    // a copy on every boot. The NOT EXISTS guard keeps this step idempotent.
    sqlight.query(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx)
       SELECT u.match_id, u.puuid, u.unit_id, ?, ?, u.unit_idx
       FROM match_units u
       WHERE u.match_id = ? AND u.puuid = ? AND u.unit_id = ?
       AND NOT EXISTS (
         SELECT 1 FROM match_unit_items i
         WHERE i.match_id = u.match_id AND i.puuid = u.puuid
           AND i.unit_id = u.unit_id AND i.unit_idx = u.unit_idx AND i.item_id = ?
       )",
      on: conn,
      with: [
        sqlight.text(item_id),
        sqlight.int(slot_idx),
        sqlight.text(match_id),
        sqlight.text(puuid),
        sqlight.text(unit_id),
        sqlight.text(item_id),
      ],
      expecting: decode.dynamic,
    )
    |> result.replace(Nil)
  })
}

/// Tags a few demo seed rows with mixed queue IDs (Category 2 audit polish
/// item 3) so the RANKED | NORMAL | DOUBLE UP filter is immediately testable
/// offline without a Riot API key. Runs on every boot and is idempotent by
/// match ID; only ever touches demo seed IDs, never ingested live matches.
fn tag_demo_queue_ids(conn: Connection) -> Result(Nil, Error) {
  // Normal (1090): duplicate boards so every archetype keeps ranked rows.
  use _ <- result.try(sqlight.query(
    "UPDATE matches SET queue_id = 1090 WHERE match_id IN ('NA1_S19_04', 'NA1_S19_06', 'NA1_PUB19_05')",
    on: conn,
    with: [],
    expecting: decode.dynamic,
  ))
  use _ <- result.try(sqlight.query(
    "UPDATE matches SET queue_id = 1160 WHERE match_id IN ('NA1_S19_12', 'NA1_PUB19_20')",
    on: conn,
    with: [],
    expecting: decode.dynamic,
  ))
  Ok(Nil)
}

fn clear_match_prefix(conn: Connection, prefix: String) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "DELETE FROM match_augments WHERE match_id LIKE ?",
    on: conn,
    with: [sqlight.text(prefix)],
    expecting: decode.dynamic,
  ))
  use _ <- result.try(sqlight.query(
    "DELETE FROM match_traits WHERE match_id LIKE ?",
    on: conn,
    with: [sqlight.text(prefix)],
    expecting: decode.dynamic,
  ))
  use _ <- result.try(sqlight.query(
    "DELETE FROM match_unit_items WHERE match_id LIKE ?",
    on: conn,
    with: [sqlight.text(prefix)],
    expecting: decode.dynamic,
  ))
  use _ <- result.try(sqlight.query(
    "DELETE FROM match_units WHERE match_id LIKE ?",
    on: conn,
    with: [sqlight.text(prefix)],
    expecting: decode.dynamic,
  ))
  sqlight.query(
    "DELETE FROM matches WHERE match_id LIKE ?",
    on: conn,
    with: [sqlight.text(prefix)],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

fn seed_catalog(conn: Connection) -> Result(Nil, Error) {
  let payload =
    "{\"champions\":["
    <> "{\"apiName\":\"TFT19_Sona\",\"name\":\"Sona\",\"cost\":7,\"traits\":[\"Producer\",\"Collab\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Smeech\",\"name\":\"Smeech\",\"cost\":7,\"traits\":[\"Jazz\",\"Slayer\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_BaronNashor\",\"name\":\"Baron Nashor\",\"cost\":7,\"traits\":[\"One Monster Band\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Rakan\",\"name\":\"Rakan\",\"cost\":7,\"traits\":[\"Boy Band\",\"Choreographer\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Zeri\",\"name\":\"Zeri\",\"cost\":5,\"traits\":[\"Goth\",\"Swiftstriker\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Vi\",\"name\":\"Vi\",\"cost\":5,\"traits\":[\"EDM\",\"Juggernaut\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Vladimir\",\"name\":\"Vladimir\",\"cost\":5,\"traits\":[\"Classical\",\"Arcanist\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Ahri\",\"name\":\"Ahri\",\"cost\":4,\"traits\":[\"K/DA\",\"Choreographer\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Yuumi\",\"name\":\"Yuumi\",\"cost\":4,\"traits\":[\"Illbeats\",\"Encore\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Ezreal\",\"name\":\"Ezreal\",\"cost\":2,\"traits\":[\"Heartsteel\",\"Encore\"],\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Neeko\",\"name\":\"Neeko\",\"cost\":1,\"traits\":[\"K/DA\",\"Encore\"],\"icon\":\"\"}"
    <> "],\"traits\":["
    <> "{\"apiName\":\"TFT19_Collab\",\"name\":\"Collab\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_KDA\",\"name\":\"K/DA\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Jazz\",\"name\":\"Jazz\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_EDM\",\"name\":\"EDM\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Classical\",\"name\":\"Classical\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Heartsteel\",\"name\":\"Heartsteel\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Encore\",\"name\":\"Encore\",\"icon\":\"\"}"
    <> "],\"items\":["
    <> "{\"apiName\":\"TFT_Item_GuinsoosRageblade\",\"name\":\"Guinsoo's Rageblade\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_SpearOfShojin\",\"name\":\"Spear of Shojin\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_JeweledGauntlet\",\"name\":\"Jeweled Gauntlet\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_WarmogsArmor\",\"name\":\"Warmog's Armor\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_InfinityEdge\",\"name\":\"Infinity Edge\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_PowerGauntlet\",\"name\":\"Striker's Flail\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT_Item_Leviathan\",\"name\":\"Nashor's Tooth\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Augment_PandorasItems\",\"name\":\"Pandora's Items\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Augment_CyberneticUplinkIII\",\"name\":\"Cybernetic Uplink III\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Augment_HealingOrbsII\",\"name\":\"Healing Orbs II\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Augment_BuriedTreasuresII\",\"name\":\"Buried Treasures II\",\"icon\":\"\"},"
    <> "{\"apiName\":\"TFT19_Augment_SpoilsOfWarI\",\"name\":\"Spoils of War I\",\"icon\":\"\"}"
    <> "]}"
  cdragon.save_cached_catalog(
    conn,
    "en_us",
    Some("set19-seed-v3"),
    payload,
    1_733_090_000,
  )
}

fn kda_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Ahri", 2, 3),
    #("TFT19_Leona", 2, 2),
    #("TFT19_AkaliKDA", 2, 1),
    #("TFT19_KaiSa", 2, 0),
    #("TFT19_Evelynn", 2, 0),
    #("TFT19_Gragas", 2, 0),
    #("TFT19_Neeko", 2, 0),
    #("TFT19_Lillia", 2, 0),
  ]
}

fn heartsteel_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Ezreal", 3, 3),
    #("TFT19_Yuumi", 2, 2),
    #("TFT19_Aphelios", 2, 1),
    #("TFT19_Yone", 2, 0),
    #("TFT19_Alune", 2, 0),
    #("TFT19_KSante", 2, 0),
    #("TFT19_Sett", 2, 0),
    #("TFT19_Kayn", 2, 0),
  ]
}

fn jazz_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Smeech", 2, 3),
    #("TFT19_Vi", 2, 2),
    #("TFT19_Thresh", 2, 1),
    #("TFT19_Jhin", 2, 0),
    #("TFT19_Bard", 2, 0),
    #("TFT19_Galio", 2, 0),
    #("TFT19_Lucian", 2, 0),
    #("TFT19_Jax", 2, 0),
  ]
}

fn collab_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Sona", 2, 3),
    #("TFT19_Zeri", 2, 2),
    #("TFT19_Ahri", 2, 1),
    #("TFT19_Yuumi", 2, 0),
    #("TFT19_Thresh", 2, 0),
    #("TFT19_Swain", 2, 0),
    #("TFT19_Ezreal", 2, 0),
    #("TFT19_Neeko", 2, 0),
  ]
}

fn edm_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Vi", 2, 3),
    #("TFT19_Zac", 2, 2),
    #("TFT19_Jax", 2, 1),
    #("TFT19_Yorick", 2, 0),
    #("TFT19_Gragas", 2, 0),
    #("TFT19_Taric", 2, 0),
    #("TFT19_Olaf", 2, 0),
    #("TFT19_Ekko", 2, 0),
  ]
}

fn classical_board() -> List(#(String, Int, Int)) {
  [
    #("TFT19_Vladimir", 2, 3),
    #("TFT19_Thresh", 2, 2),
    #("TFT19_Jhin", 2, 1),
    #("TFT19_Syndra", 2, 0),
    #("TFT19_Galio", 2, 0),
    #("TFT19_Taric", 2, 0),
    #("TFT19_Katarina", 2, 0),
    #("TFT19_Malzahar", 2, 0),
  ]
}

/// Deterministic final-board layout generator (T-082): a PURE function of the
/// comp archetype board + match id, so repeated seed runs produce identical
/// layouts. Roles follow the archetype conventions: primary carry in a back
/// corner (corner side derived from the match id hash), secondary carry in
/// the opposite corner, utility adjacent to the carry, and zero-item
/// frontline units center-weighted across rows 2-3 (tank mid-front).
pub fn seed_board_layout(
  match_id: String,
  board_units: List(#(String, Int, Int)),
  carry_id: String,
) -> List(#(String, Int, Int)) {
  // Stable corner choice: fold the match id's UTF codepoints into a hash.
  let hash =
    match_id
    |> string.to_utf_codepoints
    |> list.fold(0, fn(acc, cp) { acc + string.utf_codepoint_to_int(cp) })
  let corner_col = case hash % 2 == 0 {
    True -> 0
    False -> 6
  }
  let opposite_col = 6 - corner_col
  let adjacent_col = case corner_col == 0 {
    True -> 1
    False -> 5
  }

  // Roles by item count: carry -> secondary (2 items) -> utility (1 item);
  // every remaining unit is frontline.
  let secondary =
    board_units
    |> list.find(fn(u) { u.0 != carry_id && u.2 >= 2 })
  let utility =
    board_units
    |> list.find(fn(u) {
      u.0 != carry_id && u.2 == 1 && result_could_be(secondary, u.0)
    })
  let frontline =
    board_units
    |> list.filter(fn(u) {
      u.0 != carry_id && !is_found(secondary, u.0) && !is_found(utility, u.0)
    })

  // Center-weighted front slots (rows 2-3): column 3 first, then symmetric
  // outward pairs; row 2 before row 3 within each column.
  let front_cols = [3, 2, 4, 1, 5, 0, 6]
  let front_slots = list.flat_map(front_cols, fn(c) { [#(2, c), #(3, c)] })

  let carry_pos = #(0, corner_col)
  let secondary_pos = #(0, opposite_col)
  let utility_pos = #(1, adjacent_col)

  let assigned =
    [#(carry_id, carry_pos)]
    |> list.append(case secondary {
      Ok(u) -> [#(u.0, secondary_pos)]
      Error(_) -> []
    })
    |> list.append(case utility {
      Ok(u) -> [#(u.0, utility_pos)]
      Error(_) -> []
    })

  let front_assignments =
    frontline
    |> list.index_map(fn(u, idx) {
      let slot = case idx < list.length(front_slots) {
        True ->
          case list.drop(front_slots, idx) {
            [s, ..] -> s
            [] -> #(2, 3)
          }
        // Degenerate overflow (>14 frontline units): keep spreading in range.
        False -> #(2, idx % 7)
      }
      #(u.0, slot)
    })

  let pos_by_unit =
    list.append(assigned, front_assignments)
    |> list.fold(dict.new(), fn(acc, pair) { dict.insert(acc, pair.0, pair.1) })

  board_units
  |> list.map(fn(u) {
    case dict.get(pos_by_unit, u.0) {
      Ok(#(row, col)) -> #(u.0, row, col)
      Error(_) -> #(u.0, 2, 3)
    }
  })
}

fn is_found(found: Result(#(String, Int, Int), Nil), unit_id: String) -> Bool {
  case found {
    Ok(u) -> u.0 == unit_id
    Error(_) -> False
  }
}

fn result_could_be(
  found: Result(#(String, Int, Int), Nil),
  unit_id: String,
) -> Bool {
  case found {
    Ok(u) -> u.0 != unit_id
    Error(_) -> True
  }
}

fn insert_board_match(
  conn: Connection,
  match_id: String,
  puuid: String,
  placement: Int,
  rank_tier: Int,
  scope: String,
  played_at: Int,
  board_units: List(#(String, Int, Int)),
  carry_id: String,
  carry_items: List(String),
  traits: List(#(String, Int)),
) -> Result(Nil, Error) {
  use _ <- result.try(sqlight.query(
    "INSERT OR IGNORE INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES (?, ?, '19.1', ?, ?, ?, ?)",
    on: conn,
    with: [
      sqlight.text(match_id),
      sqlight.text(puuid),
      sqlight.int(rank_tier),
      sqlight.int(placement),
      sqlight.text(scope),
      sqlight.int(played_at),
    ],
    expecting: decode.dynamic,
  ))
  // Deterministic final-board positions (T-082) — same layout on every seed.
  let layout = seed_board_layout(match_id, board_units, carry_id)
  let indexed_units =
    list.index_map(board_units, fn(u, idx) { #(u.0, u.1, u.2, idx) })
  use _ <- result.try(
    list.try_each(indexed_units, fn(u) {
      let #(uid, stars, icount, unit_idx) = u
      let #(board_row, board_col) = case
        list.find(layout, fn(cell) { cell.0 == uid })
      {
        Ok(#(_, row, col)) -> #(row, col)
        Error(_) -> #(2, 3)
      }
      sqlight.query(
        "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx, board_row, board_col) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(match_id),
          sqlight.text(puuid),
          sqlight.text(uid),
          sqlight.int(stars),
          sqlight.int(icount),
          sqlight.int(unit_idx),
          sqlight.int(board_row),
          sqlight.int(board_col),
        ],
        expecting: decode.dynamic,
      )
      |> result.replace(Nil)
    }),
  )
  use _ <- result.try(case list.find(indexed_units, fn(u) { u.0 == carry_id }) {
    Ok(unit) ->
      list.index_map(carry_items, fn(item_id, slot) { #(item_id, slot) })
      |> list.try_each(fn(pair) {
        sqlight.query(
          "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
          on: conn,
          with: [
            sqlight.text(match_id),
            sqlight.text(puuid),
            sqlight.text(carry_id),
            sqlight.text(pair.0),
            sqlight.int(pair.1),
            sqlight.int(unit.3),
          ],
          expecting: decode.dynamic,
        )
        |> result.replace(Nil)
      })
    Error(_) -> Ok(Nil)
  })
  list.try_each(traits, fn(tr) {
    let #(tid, tier_level) = tr
    sqlight.query(
      "INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES (?, ?, ?, ?)",
      on: conn,
      with: [
        sqlight.text(match_id),
        sqlight.text(puuid),
        sqlight.text(tid),
        sqlight.int(tier_level),
      ],
      expecting: decode.dynamic,
    )
    |> result.replace(Nil)
  })
}

fn seed_matches(conn: Connection) -> Result(Nil, Error) {
  let kda = kda_board()
  let hs = heartsteel_board()
  let jazz = jazz_board()
  let collab = collab_board()
  let edm = edm_board()
  let classical = classical_board()

  let sample_rows = [
    #(
      "NA1_S19_01",
      1,
      4,
      kda,
      "TFT19_Ahri",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_JeweledGauntlet",
        "TFT_Item_Leviathan",
      ],
      [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_healingorbsii",
      "tft19_augment_cyberneticuplinkiii",
    ),
    #(
      "NA1_S19_02",
      2,
      4,
      kda,
      "TFT19_Ahri",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_JeweledGauntlet",
        "TFT_Item_PowerGauntlet",
      ],
      [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_buriedtreasuresii",
      "tft19_augment_cyberneticuplinkiii",
    ),
    #(
      "NA1_S19_03",
      1,
      5,
      jazz,
      "TFT19_Smeech",
      [
        "TFT_Item_GuinsoosRageblade",
        "TFT_Item_InfinityEdge",
        "TFT_Item_PowerGauntlet",
      ],
      [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
      "tft19_augment_spoilsofwari",
      "tft19_augment_healingorbsii",
      "tft19_augment_cyberneticuplinkiii",
    ),
    #(
      "NA1_S19_04",
      2,
      5,
      jazz,
      "TFT19_Smeech",
      [
        "TFT_Item_GuinsoosRageblade",
        "TFT_Item_InfinityEdge",
        "TFT_Item_WarmogsArmor",
      ],
      [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_healingorbsii",
      "tft19_augment_buriedtreasuresii",
    ),
    #(
      "NA1_S19_05",
      4,
      4,
      edm,
      "TFT19_Vi",
      [
        "TFT_Item_WarmogsArmor",
        "TFT_Item_InfinityEdge",
        "TFT_Item_PowerGauntlet",
      ],
      [#("TFT19_EDM", 4), #("TFT19_Juggernaut", 4)],
      "tft19_augment_spoilsofwari",
      "tft19_augment_buriedtreasuresii",
      "tft19_augment_healingorbsii",
    ),
    #(
      "NA1_S19_06",
      2,
      5,
      kda,
      "TFT19_Ahri",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_JeweledGauntlet",
        "TFT_Item_Leviathan",
      ],
      [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_healingorbsii",
      "tft19_augment_cyberneticuplinkiii",
    ),
    #(
      "NA1_S19_07",
      6,
      4,
      classical,
      "TFT19_Vladimir",
      [
        "TFT_Item_JeweledGauntlet",
        "TFT_Item_SpearOfShojin",
        "TFT_Item_WarmogsArmor",
      ],
      [#("TFT19_Classical", 6), #("TFT19_Arcanist", 2)],
      "tft19_augment_spoilsofwari",
      "tft19_augment_buriedtreasuresii",
      "tft19_augment_healingorbsii",
    ),
    #(
      "NA1_S19_08",
      5,
      4,
      edm,
      "TFT19_Vi",
      [
        "TFT_Item_WarmogsArmor",
        "TFT_Item_GuinsoosRageblade",
        "TFT_Item_InfinityEdge",
      ],
      [#("TFT19_EDM", 4), #("TFT19_Juggernaut", 4)],
      "tft19_augment_buriedtreasuresii",
      "tft19_augment_healingorbsii",
      "tft19_augment_spoilsofwari",
    ),
    #(
      "NA1_S19_09",
      1,
      5,
      hs,
      "TFT19_Ezreal",
      [
        "TFT_Item_InfinityEdge",
        "TFT_Item_PowerGauntlet",
        "TFT_Item_SpearOfShojin",
      ],
      [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_cyberneticuplinkiii",
      "tft19_augment_healingorbsii",
    ),
    #(
      "NA1_S19_10",
      3,
      4,
      kda,
      "TFT19_Ahri",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_JeweledGauntlet",
        "TFT_Item_Leviathan",
      ],
      [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_healingorbsii",
      "tft19_augment_buriedtreasuresii",
    ),
    #(
      "NA1_S19_11",
      7,
      4,
      collab,
      "TFT19_Sona",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_GuinsoosRageblade",
        "TFT_Item_JeweledGauntlet",
      ],
      [#("TFT19_Collab", 5), #("TFT19_Encore", 2)],
      "tft19_augment_spoilsofwari",
      "tft19_augment_buriedtreasuresii",
      "tft19_augment_cyberneticuplinkiii",
    ),
    #(
      "NA1_S19_12",
      2,
      5,
      collab,
      "TFT19_Sona",
      [
        "TFT_Item_SpearOfShojin",
        "TFT_Item_GuinsoosRageblade",
        "TFT_Item_JeweledGauntlet",
      ],
      [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
      "tft19_augment_pandorasitems",
      "tft19_augment_healingorbsii",
      "tft19_augment_cyberneticuplinkiii",
    ),
  ]

  list.index_map(sample_rows, fn(row, idx) { #(row, idx) })
  |> list.try_each(fn(entry) {
    let #(
      #(
        match_id,
        placement,
        rank_tier,
        board,
        carry_id,
        items,
        traits,
        aug21,
        aug32,
        aug42,
      ),
      idx,
    ) = entry
    let played_at = 1_733_090_000 + idx * 2400
    use _ <- result.try(insert_board_match(
      conn,
      match_id,
      "local_player",
      placement,
      rank_tier,
      "local_personal",
      played_at,
      board,
      carry_id,
      items,
      traits,
    ))
    use _ <- result.try(insert_aug(conn, match_id, "local_player", "2-1", aug21))
    use _ <- result.try(insert_aug(conn, match_id, "local_player", "3-2", aug32))
    insert_aug(conn, match_id, "local_player", "4-2", aug42)
  })
}

/// Seeds full 8-unit Set 19 Patch 19.1 public Riot Match-v1 sample lobbies
/// (units, items, traits, placements — strictly ZERO augments for Riot TOS compliance).
fn seed_public_if_empty(conn: Connection) -> Result(Nil, Error) {
  let count_dec = decode.at([0], decode.int)
  use match_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM matches WHERE source_scope = 'public_riot'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  use unit_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM match_units WHERE match_id LIKE 'NA1_PUB19_%'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  let match_cnt = case match_rows {
    [n, ..] -> n
    [] -> 0
  }
  let unit_cnt = case unit_rows {
    [n, ..] -> n
    [] -> 0
  }
  case match_cnt > 0 && unit_cnt >= 100 {
    True -> Ok(Nil)
    False -> {
      use _ <- result.try(case match_cnt > 0 {
        True -> clear_match_prefix(conn, "NA1_PUB19_%")
        False -> Ok(Nil)
      })
      let kda = kda_board()
      let hs = heartsteel_board()
      let jazz = jazz_board()
      let collab = collab_board()

      let public_rows = [
        #(
          "NA1_PUB19_01",
          "pub_p1",
          1,
          5,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
        ),
        #(
          "NA1_PUB19_02",
          "pub_p2",
          2,
          5,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_PowerGauntlet",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
        ),
        #(
          "NA1_PUB19_03",
          "pub_p3",
          3,
          4,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_WarmogsArmor",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
        ),
        #(
          "NA1_PUB19_04",
          "pub_p4",
          2,
          4,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
        ),
        #(
          "NA1_PUB19_05",
          "pub_p5",
          4,
          4,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_WarmogsArmor",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
        ),
        #(
          "NA1_PUB19_06",
          "pub_p6",
          1,
          5,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
        ),
        #(
          "NA1_PUB19_07",
          "pub_p7",
          2,
          5,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
        ),
        #(
          "NA1_PUB19_08",
          "pub_p8",
          3,
          4,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_InfinityEdge",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
        ),
        #(
          "NA1_PUB19_09",
          "pub_p9",
          4,
          4,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
        ),
        #(
          "NA1_PUB19_10",
          "pub_p10",
          2,
          4,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2), #("TFT19_Slayer", 2)],
        ),
        #(
          "NA1_PUB19_11",
          "pub_p11",
          1,
          5,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
        ),
        #(
          "NA1_PUB19_12",
          "pub_p12",
          2,
          5,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_InfinityEdge",
            "TFT_Item_WarmogsArmor",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
        ),
        #(
          "NA1_PUB19_13",
          "pub_p13",
          3,
          4,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_WarmogsArmor",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
        ),
        #(
          "NA1_PUB19_14",
          "pub_p14",
          5,
          4,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_WarmogsArmor",
            "TFT_Item_InfinityEdge",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
        ),
        #(
          "NA1_PUB19_15",
          "pub_p15",
          4,
          4,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_InfinityEdge",
            "TFT_Item_WarmogsArmor",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2), #("TFT19_Classical", 2)],
        ),
        #(
          "NA1_PUB19_16",
          "pub_p16",
          1,
          5,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_JeweledGauntlet",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
        ),
        #(
          "NA1_PUB19_17",
          "pub_p17",
          2,
          5,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_JeweledGauntlet",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
        ),
        #(
          "NA1_PUB19_18",
          "pub_p18",
          5,
          4,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
        ),
        #(
          "NA1_PUB19_19",
          "pub_p19",
          3,
          4,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
        ),
        #(
          "NA1_PUB19_20",
          "pub_p20",
          6,
          4,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_WarmogsArmor",
            "TFT_Item_GuinsoosRageblade",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2), #("TFT19_Frontman", 2)],
        ),
      ]
      list.index_map(public_rows, fn(row, idx) { #(row, idx) })
      |> list.try_each(fn(entry) {
        let #(
          #(
            match_id,
            puuid,
            placement,
            rank_tier,
            board,
            carry_id,
            items,
            traits,
          ),
          idx,
        ) = entry
        let played_at = 1_733_100_000 + idx * 1800
        insert_board_match(
          conn,
          match_id,
          puuid,
          placement,
          rank_tier,
          "public_riot",
          played_at,
          board,
          carry_id,
          items,
          traits,
        )
      })
    }
  }
}

/// Seeds full 8-unit opt-in Study Group Set 19 matches and auto-upgrades older
/// 1-unit `NA1_GRP19_%` rows.
fn seed_group_if_empty(conn: Connection) -> Result(Nil, Error) {
  let count_dec = decode.at([0], decode.int)
  use match_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM matches WHERE source_scope = 'group_synced'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  use unit_rows <- result.try(sqlight.query(
    "SELECT COUNT(*) FROM match_units WHERE match_id LIKE 'NA1_GRP19_%'",
    on: conn,
    with: [],
    expecting: count_dec,
  ))
  let match_cnt = case match_rows {
    [n, ..] -> n
    [] -> 0
  }
  let unit_cnt = case unit_rows {
    [n, ..] -> n
    [] -> 0
  }
  case match_cnt > 0 && unit_cnt >= 32 {
    True -> Ok(Nil)
    False -> {
      use _ <- result.try(case match_cnt > 0 {
        True -> clear_match_prefix(conn, "NA1_GRP19_%")
        False -> Ok(Nil)
      })
      let kda = kda_board()
      let hs = heartsteel_board()
      let jazz = jazz_board()
      let collab = collab_board()

      let group_rows = [
        #(
          "NA1_GRP19_01",
          "grp_kestrel",
          1,
          5,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
          "tft19_augment_pandorasitems",
        ),
        #(
          "NA1_GRP19_02",
          "grp_nori",
          2,
          5,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2)],
          "tft19_augment_pandorasitems",
        ),
        #(
          "NA1_GRP19_03",
          "grp_vespera",
          2,
          4,
          collab,
          "TFT19_Sona",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_JeweledGauntlet",
          ],
          [#("TFT19_Collab", 5), #("TFT19_Encore", 2)],
          "tft19_augment_cyberneticuplinkiii",
        ),
        #(
          "NA1_GRP19_04",
          "grp_kestrel",
          3,
          5,
          jazz,
          "TFT19_Smeech",
          [
            "TFT_Item_GuinsoosRageblade",
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
          ],
          [#("TFT19_Jazz", 4), #("TFT19_EDM", 2)],
          "tft19_augment_healingorbsii",
        ),
        #(
          "NA1_GRP19_05",
          "grp_nori",
          1,
          5,
          hs,
          "TFT19_Ezreal",
          [
            "TFT_Item_InfinityEdge",
            "TFT_Item_PowerGauntlet",
            "TFT_Item_SpearOfShojin",
          ],
          [#("TFT19_Heartsteel", 7), #("TFT19_Encore", 2)],
          "tft19_augment_pandorasitems",
        ),
        #(
          "NA1_GRP19_06",
          "grp_vespera",
          4,
          4,
          kda,
          "TFT19_Ahri",
          [
            "TFT_Item_SpearOfShojin",
            "TFT_Item_JeweledGauntlet",
            "TFT_Item_Leviathan",
          ],
          [#("TFT19_KDA", 7), #("TFT19_Bodyguard", 2)],
          "tft19_augment_healingorbsii",
        ),
      ]
      list.index_map(group_rows, fn(row, idx) { #(row, idx) })
      |> list.try_each(fn(entry) {
        let #(
          #(
            match_id,
            puuid,
            placement,
            rank_tier,
            board,
            carry_id,
            items,
            traits,
            aug21,
          ),
          idx,
        ) = entry
        let played_at = 1_733_120_000 + idx * 2000
        use _ <- result.try(insert_board_match(
          conn,
          match_id,
          puuid,
          placement,
          rank_tier,
          "group_synced",
          played_at,
          board,
          carry_id,
          items,
          traits,
        ))
        insert_aug(conn, match_id, puuid, "2-1", aug21)
      })
    }
  }
}

fn insert_aug(
  conn: Connection,
  match_id: String,
  puuid: String,
  stage: String,
  augment_id: String,
) -> Result(Nil, Error) {
  sqlight.query(
    "INSERT OR IGNORE INTO match_augments (match_id, puuid, stage, augment_id, was_picked) VALUES (?, ?, ?, ?, 1)",
    on: conn,
    with: [
      sqlight.text(match_id),
      sqlight.text(puuid),
      sqlight.text(stage),
      sqlight.text(augment_id),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

fn seed_bookmarks(conn: Connection) -> Result(Nil, Error) {
  let bm1 =
    SavedBookmark(
      id: "bm_units_personal",
      label: "Set 19 Units (Patch 19.1)",
      follow_live_patch: True,
      query: ExplorerQuery(
        patch: None,
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByUnit,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  let bm2 =
    SavedBookmark(
      id: "bm_augments_personal",
      label: "Set 19 Augments (All Stages)",
      follow_live_patch: True,
      query: ExplorerQuery(
        patch: None,
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByAugment,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  use scope <- result.try(scoped_queries.active(conn))
  use _ <- result.try(bookmarks_store.upsert_bookmark(conn, scope, bm1, 1))
  bookmarks_store.upsert_bookmark(conn, scope, bm2, 2)
}

pub fn format_seed_notice(inserted: Int) -> String {
  case inserted {
    0 -> "Hexglass DB ready (existing matches preserved)."
    n ->
      "Seeded " <> int.to_string(n) <> " Set 19 demo matches into hexglass.db."
  }
}

/// T-133: demo group rows go in a demo group that the active profile
/// belongs to (group rows show only for member profiles).
fn adopt_demo_group_rows(conn: Connection) -> Result(Nil, Error) {
  sqlight.exec(
    "INSERT OR IGNORE INTO groups (id, name, secret_version, created_at)
       SELECT 'demo-group', 'Demo study group', 1, 0
       WHERE EXISTS (SELECT 1 FROM matches WHERE source_scope = 'group_synced' AND group_id IS NULL);
     UPDATE matches SET group_id = 'demo-group'
       WHERE source_scope = 'group_synced' AND group_id IS NULL;
     INSERT OR IGNORE INTO profile_groups (profile_id, group_id, joined_at)
       SELECT id, 'demo-group', 0 FROM profiles
       WHERE is_active = 1 AND EXISTS (SELECT 1 FROM groups WHERE id = 'demo-group');",
    conn,
  )
}
