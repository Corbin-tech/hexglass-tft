import db/comps_sql
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{AllRanks, LocalPersonal}
import sqlight
import web/handlers.{Context}
import web/router
import wisp/testing

pub fn comps_clustering_and_bis_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(12) = seed.seed_demo_if_empty(conn)
  let assert Ok(_) =
    sqlight.query(
      "UPDATE match_units SET item_count = 3
     WHERE match_id = 'NA1_S19_01' AND unit_id IN ('TFT19_Leona', 'TFT19_AkaliKDA')",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )
  let assert Ok(_) =
    sqlight.query(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx)
     SELECT u.match_id, u.puuid, u.unit_id,
       CASE u.unit_id WHEN 'TFT19_Leona' THEN tank.item_id ELSE utility.item_id END,
       tank.slot, u.unit_idx
     FROM match_units u
     CROSS JOIN (
       SELECT 'TFT_Item_WarmogsArmor' AS item_id, 0 AS slot
       UNION ALL SELECT 'TFT_Item_GargoyleStoneplate', 1
       UNION ALL SELECT 'TFT_Item_DragonsClaw', 2
     ) tank
     JOIN (
       SELECT 'TFT_Item_Morellonomicon' AS item_id, 0 AS slot
       UNION ALL SELECT 'TFT_Item_StatikkShiv', 1
       UNION ALL SELECT 'TFT_Item_LastWhisper', 2
     ) utility ON utility.slot = tank.slot
     WHERE u.match_id = 'NA1_S19_01' AND u.unit_id IN ('TFT19_Leona', 'TFT19_AkaliKDA')",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  resp.total_games |> should.equal(12)
  { list.length(resp.comps) >= 3 } |> should.be_true

  // Sorted by tier rank (S -> A -> B -> C), then shrunk_place ascending
  let assert [top_comp, ..] = resp.comps
  { top_comp.sample_size >= 3 } |> should.be_true
  { list.length(top_comp.units) >= 1 } |> should.be_true
  { list.length(top_comp.traits) >= 1 } |> should.be_true

  // Primary carry should have a complete 3-item BiS list plus tank/utility BiS
  let assert [carry, ..] = top_comp.units
  carry.is_carry |> should.be_true
  list.length(carry.bis_items) |> should.equal(3)
  list.length(top_comp.tank_bis) |> should.equal(3)
  list.length(top_comp.utility_items) |> should.equal(3)
  { top_comp.utility_holder != "" } |> should.be_true
  top_comp.utility_holder |> should.equal("Akali (K/DA)")
  list.any(top_comp.tank_bis, fn(item) {
    item.item_id == "TFT_Item_GargoyleStoneplate"
  })
  |> should.be_true
  list.any(top_comp.utility_items, fn(item) {
    item.item_id == "TFT_Item_Morellonomicon"
  })
  |> should.be_true
}

pub fn comps_without_tank_or_utility_observations_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [top_comp, ..] = resp.comps
  top_comp.tank_bis |> should.equal([])
  top_comp.utility_items |> should.equal([])
  top_comp.utility_holder |> should.equal("")
}

pub fn comps_classifies_canonical_item_ids_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let assert Ok(_) =
    sqlight.query(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx)
       SELECT u.match_id, u.puuid, u.unit_id, items.item_id, items.slot_idx, u.unit_idx
       FROM match_units u
       JOIN (
         SELECT 'TFT19_Leona' AS unit_id, 'TFT_Item_NightHarvester' AS item_id, 0 AS slot_idx
         UNION ALL SELECT 'TFT19_AkaliKDA', 'TFT_Item_SpectralGauntlet', 0
         UNION ALL SELECT 'TFT19_AkaliKDA', 'TFT_Item_RapidFireCannon', 1
       ) items ON items.unit_id = u.unit_id
       WHERE u.match_id = 'NA1_S19_01'",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [top_comp, ..] = resp.comps
  list.map(top_comp.tank_bis, fn(item) { item.item_id })
  |> should.equal(["TFT_Item_NightHarvester"])
  top_comp.utility_holder |> should.equal("Akali (K/DA)")
  list.map(top_comp.utility_items, fn(item) { item.item_id })
  |> list.sort(string.compare)
  |> should.equal(["TFT_Item_RapidFireCannon", "TFT_Item_SpectralGauntlet"])
}

pub fn comps_includes_seven_cost_frontline_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let assert Ok(_) =
    sqlight.query(
      "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx)
       SELECT match_id, puuid, 'TFT19_BaronNashor', 1, 1, 99
       FROM match_units
       WHERE match_id = 'NA1_S19_01' AND unit_id = 'TFT19_Leona'",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )
  let assert Ok(_) =
    sqlight.query(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx)
       SELECT match_id, puuid, unit_id, 'TFT_Item_WarmogsArmor', 0, unit_idx
       FROM match_units
       WHERE match_id = 'NA1_S19_01' AND unit_id = 'TFT19_BaronNashor'",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [top_comp, ..] = resp.comps
  list.map(top_comp.tank_bis, fn(item) { item.item_id })
  |> should.equal(["TFT_Item_WarmogsArmor"])
}

pub fn comps_bis_does_not_combine_items_from_two_copies_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches VALUES
         ('split', 'p', '19.1', 0, 1, 'local_personal', 100),
         ('full', 'p', '19.1', 0, 5, 'local_personal', 200);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES
         ('split', 'p', 'ezreal', 2, 2, 0),
         ('split', 'p', 'ezreal', 1, 1, 1),
         ('full', 'p', 'ezreal', 2, 3, 0);
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx) VALUES
         ('split', 'p', 'ezreal', 'ie', 0, 0),
         ('split', 'p', 'ezreal', 'bt', 1, 0),
         ('split', 'p', 'ezreal', 'shojin', 0, 1),
         ('full', 'p', 'ezreal', 'bramble', 0, 0),
         ('full', 'p', 'ezreal', 'warmog', 1, 0),
         ('full', 'p', 'ezreal', 'redbuff', 2, 0);",
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [comp] = resp.comps
  let assert [carry] = comp.units
  list.map(carry.bis_items, fn(item) { item.item_id })
  |> should.equal(["bramble", "redbuff", "warmog"])
}

pub fn comps_bis_counts_identical_trios_once_per_board_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches VALUES
         ('m1', 'p1', '19.1', 0, 1, 'local_personal', 100),
         ('m1', 'p2', '19.1', 0, 5, 'local_personal', 100),
         ('m2', 'p1', '19.1', 0, 6, 'local_personal', 200);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES
         ('m1', 'p1', 'ezreal', 2, 3, 0),
         ('m1', 'p1', 'ezreal', 1, 3, 1),
         ('m1', 'p2', 'ezreal', 2, 3, 0),
         ('m2', 'p1', 'ezreal', 2, 3, 0);
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx, unit_idx)
       SELECT u.match_id, u.puuid, u.unit_id, i.item_id, i.slot_idx, u.unit_idx
       FROM match_units u
       CROSS JOIN (
         SELECT 'bt' AS item_id, 0 AS slot_idx
         UNION ALL SELECT 'ie', 1
         UNION ALL SELECT 'shojin', 2
       ) i;",
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [comp] = resp.comps
  let assert [carry] = comp.units
  list.map(carry.bis_items, fn(item) {
    #(item.item_id, item.sample_size, item.avg_place)
  })
  |> should.equal([#("bt", 3, 4.0), #("ie", 3, 4.0), #("shojin", 3, 4.0)])
}

pub fn comps_http_endpoint_roundtrip_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let ctx = Context(conn: conn, local_puuid: "local_player")

  let req = testing.get("/api/comps?scope=local_personal", [])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(200)

  let body = testing.string_body(resp)
  let assert Ok(decoded) = json.parse(body, codec.comps_response_decoder())
  decoded.total_games |> should.equal(12)
  { list.length(decoded.comps) >= 3 } |> should.be_true

  let guide_req =
    testing.get("/api/comps/guide?comp_id=TFT19_Jazz::TFT19_Smeech", [])
  let guide_resp = router.handle_request(guide_req, ctx)
  guide_resp.status |> should.equal(200)
  let assert Ok(guide) =
    json.parse(testing.string_body(guide_resp), codec.comp_guide_decoder())
  guide.archetype |> should.equal(domain.Fast9)
  { list.length(guide.starting_board) >= 3 } |> should.be_true
  { list.length(guide.item_priority) >= 3 } |> should.be_true
  { list.length(guide.unlock_notes) >= 1 } |> should.be_true

  let cond_req =
    testing.get("/api/comps/conditional?scope=local_personal&kind=artifact", [])
  let cond_resp = router.handle_request(cond_req, ctx)
  cond_resp.status |> should.equal(200)
  let assert Ok(cond_decoded) =
    json.parse(
      testing.string_body(cond_resp),
      codec.conditional_comps_response_decoder(),
    )
  { list.length(cond_decoded.comps) >= 1 } |> should.be_true
}
