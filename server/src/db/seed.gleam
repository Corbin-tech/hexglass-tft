import db/bookmarks_store
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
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
  Ok(inserted)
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
    <> "{\"apiName\":\"TFT_Item_PowerGauntlet\",\"name\":\"Guardbreaker\",\"icon\":\"\"},"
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
  let indexed_units =
    list.index_map(board_units, fn(u, idx) { #(u.0, u.1, u.2, idx) })
  use _ <- result.try(
    list.try_each(indexed_units, fn(u) {
      let #(uid, stars, icount, unit_idx) = u
      sqlight.query(
        "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES (?, ?, ?, ?, ?, ?)",
        on: conn,
        with: [
          sqlight.text(match_id),
          sqlight.text(puuid),
          sqlight.text(uid),
          sqlight.int(stars),
          sqlight.int(icount),
          sqlight.int(unit_idx),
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
  use _ <- result.try(bookmarks_store.upsert_bookmark(conn, bm1, 1))
  bookmarks_store.upsert_bookmark(conn, bm2, 2)
}

pub fn format_seed_notice(inserted: Int) -> String {
  case inserted {
    0 -> "Hexglass DB ready (existing matches preserved)."
    n ->
      "Seeded " <> int.to_string(n) <> " Set 19 demo matches into hexglass.db."
  }
}
