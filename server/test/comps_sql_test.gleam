import db/comps_sql
import db/migrate
import db/seed
import gleam/json
import gleam/list
import gleam/option.{None}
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
