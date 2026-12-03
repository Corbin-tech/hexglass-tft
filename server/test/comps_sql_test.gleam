import config
import db/comp_guides
import db/comps_sql
import db/migrate
import db/seed
import gleam/json
import gleam/list
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, DoubleUpMode, LocalPersonal, NormalMode, RankedMode,
}
import sqlight
import web/handlers.{Context}
import web/router
import wisp/testing

pub fn comps_clustering_and_bis_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(12) = seed.seed_demo_if_empty(conn)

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

  // EDM Vi includes Vi unlock
  let vi = comp_guides.guide_for_comp("TFT19_EDM::TFT19_Vi")
  list.any(vi.unlock_notes, fn(n) { string.contains(n, "Vi (5-cost)") })
  |> should.be_true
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
