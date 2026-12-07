import config
import db/comp_guides
import db/comps_sql
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, DoubleUpMode, LocalPersonal, NormalMode, RankedMode,
}
import hexglass/set19_catalog
import http_testing as testing
import sqlight
import web/handlers.{Context}
import web/router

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
  list.length(top_comp.tank_bis) |> should.equal(3)
  list.length(top_comp.utility_items) |> should.equal(3)
  list.each(top_comp.tank_bis, fn(item) { item.delta |> should.equal(0.0) })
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
       ) items ON items.unit_id = u.unit_id
       WHERE u.match_id = 'NA1_S19_01'",
      on: conn,
      with: [],
      expecting: decode.dynamic,
    )

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let assert [top_comp, ..] = resp.comps
  let assert [observed, ..] = top_comp.tank_bis
  observed.item_id |> should.equal("TFT_Item_NightHarvester")
  { observed.delta <. 0.0 } |> should.be_true
  list.any(resp.comps, fn(comp) {
    let ids = list.map(comp.utility_items, fn(item) { item.item_id })
    list.contains(ids, "TFT_Item_RapidFireCannon")
    && list.contains(ids, "TFT_Item_SpectralGauntlet")
    && !list.contains(ids, "TFT_Item_RedBuff")
  })
  |> should.be_true
}

pub fn comps_includes_seven_cost_frontline_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let assert Ok(_) =
    sqlight.query(
      "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
       SELECT match_id, puuid, 'TFT19_BaronNashor', 1, 3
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
  let barons =
    list.flat_map(resp.comps, fn(comp) {
      list.filter(comp.units, fn(unit) { unit.unit_id == "TFT19_BaronNashor" })
    })
  let assert [baron, ..] = barons
  baron.is_carry |> should.be_false
  baron.is_tank |> should.be_true
}

/// Category 2 audit QA acceptance: EVERY flagged carry — not just the primary
/// — ships a complete 3-item BiS strip. Zero-item secondary carries are padded
/// from role defaults instead of rendering empty strips.
pub fn every_carry_has_three_bis_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(12) = seed.seed_demo_if_empty(conn)

  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let carries =
    list.flat_map(resp.comps, fn(c) {
      list.filter(c.units, fn(u) { u.is_carry })
    })
  // Secondary carries exist in the demo boards (primary + item holders).
  { list.length(carries) > 1 } |> should.be_true
  list.each(carries, fn(u) { list.length(u.bis_items) |> should.equal(3) })
}

/// Category 2 audit polish item 3: demo seed rows carry mixed queue IDs so the
/// RANKED | NORMAL | DOUBLE UP filter is testable offline without a Riot key.
pub fn seed_tags_mixed_queue_ids_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(12) = seed.seed_demo_if_empty(conn)

  let assert Ok(ranked) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      AllRanks,
      LocalPersonal,
      RankedMode,
    )
  ranked.total_games |> should.equal(9)

  let assert Ok(normal) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      AllRanks,
      LocalPersonal,
      NormalMode,
    )
  normal.total_games |> should.equal(2)

  let assert Ok(double_up) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      AllRanks,
      LocalPersonal,
      DoubleUpMode,
    )
  double_up.total_games |> should.equal(1)
}

pub fn comps_bis_ranks_individual_items_not_trios_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES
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
  |> should.equal(["bt", "ie", "shojin"])
}

pub fn comps_bis_counts_identical_items_once_per_board_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES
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
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())

  let req = testing.get("/api/comps?scope=local_personal", [])
  let resp = router.handle_request(req, ctx)
  resp.status |> should.equal(200)

  let body = testing.string_body(resp)
  let assert Ok(decoded) = json.parse(body, codec.comps_response_decoder())
  // The endpoint serves the curated list; demo seed rows carry no stats.
  decoded.total_games |> should.equal(0)
  list.length(decoded.comps) |> should.equal(25)

  let guide_req =
    testing.get("/api/comps/guide?comp_id=curated::sona-max-cap", [])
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

pub fn derived_starting_boards_do_not_require_locked_units_test() {
  [
    "TFT19_KDA::TFT19_Ahri",
    "TFT19_Jazz::TFT19_Smeech",
    "TFT19_EDM::TFT19_Vi",
    "TFT19_Collab::TFT19_Sona",
    "TFT19_Heartsteel::TFT19_Ezreal",
    "TFT19_Classical::TFT19_Vladimir",
    "TFT19_Rock::TFT19_Olaf",
  ]
  |> list.each(fn(comp_id) {
    let guide = comp_guides.guide_for_comp(comp_id)
    list.each(guide.starting_board, fn(unit_name) {
      #(comp_id, unit_name, set19_catalog.lookup_unlock_condition(unit_name))
      |> should.equal(#(comp_id, unit_name, None))
    })
  })
}

pub fn comp_guides_include_early_game_unlock_callouts_test() {
  // Ahri opener recommends Seraphine -> Seraphine unlock must appear alongside K/DA Akali
  let ahri = comp_guides.guide_for_comp("TFT19_KDA::TFT19_Ahri")
  list.any(ahri.unlock_notes, fn(n) { string.contains(n, "Seraphine") })
  |> should.be_true
  list.any(ahri.unlock_notes, fn(n) { string.contains(n, "K/DA Akali") })
  |> should.be_true

  // Heartsteel Ezreal includes Alune unlock
  let ez = comp_guides.guide_for_comp("TFT19_Heartsteel::TFT19_Ezreal")
  list.any(ez.unlock_notes, fn(n) { string.contains(n, "Alune") })
  |> should.be_true

  // Vi is a regular 5-cost, so the EDM guide must not invent an unlock quest.
  let vi = comp_guides.guide_for_comp("TFT19_EDM::TFT19_Vi")
  list.any(vi.unlock_notes, fn(n) { string.contains(n, "Vi (5-cost)") })
  |> should.be_false
}

pub fn meta_comps_exclude_artifacts_radiants_and_emblems_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)

  // Seeded DB contains Artifacts, Radiant items, and Emblems for Data Explorer,
  // but Meta Comps must only surface standard repeatable craftable items.
  let assert Ok(resp) =
    comps_sql.list_comps(conn, None, AllRanks, LocalPersonal)
  let all_meta_items =
    list.flat_map(resp.comps, fn(c) {
      list.flatten([
        list.flat_map(c.units, fn(u) { u.bis_items }),
        c.tank_bis,
        c.utility_items,
      ])
    })

  { all_meta_items != [] } |> should.be_true
  list.each(all_meta_items, fn(it) {
    let lower_id = string.lowercase(it.item_id)
    let lower_name = string.lowercase(it.display_name)
    string.contains(lower_id, "ornn") |> should.be_false
    string.contains(lower_id, "artifact") |> should.be_false
    string.contains(lower_id, "radiant") |> should.be_false
    string.contains(lower_id, "emblem") |> should.be_false
    string.contains(lower_id, "spatula") |> should.be_false
    string.contains(lower_name, "radiant") |> should.be_false
    string.contains(lower_name, "emblem") |> should.be_false
  })
}

// Comps page: the primary trait is the one with the most units, traits show
// their in-game names and active breakpoint counts, unique traits are hidden,
// and only key units get a star target.
pub fn comp_traits_and_star_targets_use_live_counts_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('C1', 'p', '19.1', 0, 1, 'local_personal', 1);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
         ('C1', 'p', 'TFT19_Ahri', 2, 3), ('C1', 'p', 'TFT19_Leona', 2, 1),
         ('C1', 'p', 'TFT19_Lillia', 2, 0);
       INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units) VALUES
         ('C1', 'p', 'TFT19_Bodyguard', 1, 2),
         ('C1', 'p', 'TFT19_Choreographer', 3, 4),
         ('C1', 'p', 'TFT19_Garen_UniqueTrait', 1, 1),
         ('C1', 'p', 'TFT19_RnB', 2, 2);",
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  comp.name |> should.equal("Choreographer Ahri")
  comp.traits
  |> list.map(fn(t) { #(t.display_name, t.tier_level) })
  |> should.equal([#("Choreographer", 4), #("Bodyguard", 2), #("R&B", 2)])
  comp.units
  |> list.map(fn(u) { #(u.unit_id, u.star_target) })
  |> should.equal([
    #("TFT19_Ahri", 2),
    #("TFT19_Leona", 2),
    #("TFT19_Lillia", 0),
  ])
}

// Comps page: a comp lists only traits active in at least half its games,
// not the union of every variant board.
pub fn comp_traits_need_majority_of_games_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let game = fn(id, extra) {
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('"
    <> id
    <> "', 'p', '19.1', 0, 2, 'local_personal', 1);
     INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_Ahri', 2, 3);
     INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_KDA', 2, 5)"
    <> extra
    <> ";"
  }
  let assert Ok(Nil) =
    sqlight.exec(
      game("M1", ", ('M1', 'p', 'TFT19_Rock', 1, 3)")
        <> game("M2", "")
        <> game("M3", ""),
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  comp.traits
  |> list.map(fn(t) { t.display_name })
  |> should.equal(["K/DA"])
}

// Comp guide: authored guides match the comp's carry, not just its trait,
// so K/DA Gragas reroll never gets the fast-8 K/DA Ahri guide.
pub fn authored_guide_matches_carry_not_trait_test() {
  let gragas = comp_guides.guide_for_comp("TFT19_KDA::TFT19_Gragas")
  list.any(gragas.tips, fn(t) { string.contains(t, "Ahri") }) |> should.be_false
  let ahri = comp_guides.guide_for_comp("TFT19_KDA::TFT19_Ahri")
  list.any(ahri.tips, fn(t) { string.contains(t, "Ahri") }) |> should.be_true
}

// Comps page: the carry's BiS are real build items (never Thief's Gloves),
// the main tank gets a full BiS strip, and Thief's Gloves is reported as a
// separate per-comp insight.
pub fn bis_skips_thiefs_gloves_and_tank_gets_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let game = fn(id, place, graves_items) {
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('"
    <> id
    <> "', 'p', '19.1', 0, "
    <> place
    <> ", 'local_personal', 1);
     INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
       ('"
    <> id
    <> "', 'p', 'TFT19_Graves', 2, 3), ('"
    <> id
    <> "', 'p', 'TFT19_Zac', 2, 1);
     INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_BeachPop', 3, 7);
     INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES "
    <> graves_items
    <> ", ('"
    <> id
    <> "', 'p', 'TFT19_Zac', 'TFT_Item_WarmogsArmor', 0);"
  }
  let three = fn(id) {
    "('" <> id <> "', 'p', 'TFT19_Graves', 'TFT_Item_ThiefsGloves', 0)"
  }
  let build = fn(id) {
    "('" <> id <> "', 'p', 'TFT19_Graves', 'TFT_Item_InfinityEdge', 0),
     ('" <> id <> "', 'p', 'TFT19_Graves', 'TFT_Item_LastWhisper', 1),
     ('" <> id <> "', 'p', 'TFT19_Graves', 'TFT_Item_GuinsoosRageblade', 2)"
  }
  let assert Ok(Nil) =
    sqlight.exec(
      game("G1", "1", three("G1"))
        <> game("G2", "2", three("G2"))
        <> game("G3", "3", three("G3"))
        <> game("G4", "4", build("G4"))
        <> game("G5", "5", build("G5")),
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  let assert Ok(graves) =
    list.find(comp.units, fn(u) { u.unit_id == "TFT19_Graves" })
  list.map(graves.bis_items, fn(i) { i.item_id })
  |> list.contains("TFT_Item_ThiefsGloves")
  |> should.be_false
  list.length(graves.bis_items) |> should.equal(3)
  let assert Ok(zac) = list.find(comp.units, fn(u) { u.unit_id == "TFT19_Zac" })
  // Zac holds tank items, so he is the main tank, never a carry.
  zac.is_carry |> should.be_false
  zac.is_tank |> should.be_true
  zac.star_target |> should.equal(2)
  list.length(zac.bis_items) |> should.equal(3)
  list.map(zac.bis_items, fn(i) { i.item_id })
  |> list.contains("TFT_Item_WarmogsArmor")
  |> should.be_true
  let assert Some(tg) = comp.thiefs_gloves
  tg.holder_name |> should.equal("Graves")
  tg.sample_size |> should.equal(3)
  tg.avg_place |> should.equal(2.0)
}

// Comps page: a unit that holds items in one stray game is not a carry; a
// secondary carry must appear in at least 30% of the comp's games.
pub fn stray_item_holder_is_not_a_secondary_carry_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let game = fn(id, extra_unit) {
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('"
    <> id
    <> "', 'p', '19.1', 0, 3, 'local_personal', 1);
     INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_Jinx', 2, 3)"
    <> extra_unit
    <> ";
     INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_Jazz', 2, 3);"
  }
  let assert Ok(Nil) =
    sqlight.exec(
      game("J1", ", ('J1', 'p', 'TFT19_Rakan', 1, 3)")
        <> game("J2", "")
        <> game("J3", "")
        <> game("J4", "")
        <> game("J5", ""),
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  comp.units
  |> list.filter(fn(u) { u.is_carry })
  |> list.map(fn(u) { u.unit_id })
  |> should.equal(["TFT19_Jinx"])
}

// Comps page: when the most-itemized unit is a frontline with tank items,
// it is the tank and the itemized damage unit is the carry.
pub fn frontline_primary_is_treated_as_tank_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
         VALUES ('K1', 'p', '19.1', 0, 2, 'local_personal', 1);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
         ('K1', 'p', 'TFT19_Gragas', 3, 3), ('K1', 'p', 'TFT19_Seraphine', 3, 2);
       INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units)
         VALUES ('K1', 'p', 'TFT19_KDA', 5, 13);",
      conn,
    )
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  comp.units
  |> list.filter(fn(u) { u.is_carry })
  |> list.map(fn(u) { u.unit_id })
  |> should.equal(["TFT19_Seraphine"])
  let assert Ok(gragas) =
    list.find(comp.units, fn(u) { u.unit_id == "TFT19_Gragas" })
  gragas.is_tank |> should.be_true
  list.length(gragas.bis_items) |> should.equal(3)
}

// T-125: roles come from item builds. Bruiser Jax with Bloodthirster and
// Titan's is the AD carry, Renata with Blue Buff is the AP carry, and Nasus
// with defensive items is the main tank. Carries are listed first.
pub fn roles_follow_item_builds_and_carries_lead_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let item = fn(id, unit, item, slot) {
    "('" <> id <> "', 'p', '" <> unit <> "', '" <> item <> "', " <> slot <> ")"
  }
  let game = fn(id, place) {
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('"
    <> id
    <> "', 'p', '19.1', 0, "
    <> place
    <> ", 'local_personal', 1);
     INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
       ('"
    <> id
    <> "', 'p', 'TFT19_Nasus', 2, 3),
       ('"
    <> id
    <> "', 'p', 'TFT19_Jax', 2, 3),
       ('"
    <> id
    <> "', 'p', 'TFT19_RenataGlasc', 2, 3);
     INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units)
       VALUES ('"
    <> id
    <> "', 'p', 'TFT19_Bodyguard', 2, 4);
     INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES "
    <> item(id, "TFT19_Jax", "TFT_Item_HextechGunblade", "0")
    <> ", "
    <> item(id, "TFT19_Jax", "TFT_Item_Bloodthirster", "1")
    <> ", "
    <> item(id, "TFT19_Jax", "TFT_Item_TitansResolve", "2")
    <> ", "
    <> item(id, "TFT19_RenataGlasc", "TFT_Item_BlueBuff", "0")
    <> ", "
    <> item(id, "TFT19_RenataGlasc", "TFT_Item_SpearOfShojin", "1")
    <> ", "
    <> item(id, "TFT19_Nasus", "TFT_Item_DragonsClaw", "0")
    <> ", "
    <> item(id, "TFT19_Nasus", "TFT_Item_WarmogsArmor", "1")
    <> ", "
    <> item(id, "TFT19_Nasus", "TFT_Item_BrambleVest", "2")
    <> ";"
  }
  let assert Ok(Nil) =
    sqlight.exec(game("J1", "1") <> game("J2", "3") <> game("J3", "5"), conn)
  let assert Ok(resp) =
    comps_sql.list_comps_for_mode(
      conn,
      None,
      domain.AllRanks,
      domain.LocalPersonal,
      domain.AllModes,
    )
  let assert [comp] = resp.comps
  let roles = list.map(comp.units, fn(u) { #(u.unit_id, u.role) })
  list.take(roles, 2)
  |> list.sort(fn(a, b) { string.compare(a.0, b.0) })
  |> should.equal([
    #("TFT19_Jax", "ad_carry"),
    #("TFT19_RenataGlasc", "ap_carry"),
  ])
  list.key_find(roles, "TFT19_Nasus") |> should.equal(Ok("tank"))
  let assert Ok(nasus) =
    list.find(comp.units, fn(u) { u.unit_id == "TFT19_Nasus" })
  nasus.is_tank |> should.be_true
  nasus.is_carry |> should.be_false
}
