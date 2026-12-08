import config
import db/comp_guides
import db/migrate
import db/seed
import gleam/json
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain
import http_testing as testing
import sqlight
import web/handlers.{Context}
import web/router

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

  // EDM Vi is a normal 5-cost and must not invent a Vi unlock quest
  let vi = comp_guides.guide_for_comp("TFT19_EDM::TFT19_Vi")
  list.any(vi.unlock_notes, fn(n) { string.contains(n, "Vi (5-cost)") })
  |> should.be_false
}

// Comps page: the primary trait is the one with the most units, traits show
// their in-game names and active breakpoint counts, unique traits are hidden,
// and only key units get a star target.

// Comps page: a comp lists only traits active in at least half its games,
// not the union of every variant board.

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

// Comps page: a unit that holds items in one stray game is not a carry; a
// secondary carry must appear in at least 30% of the comp's games.

// Comps page: when the most-itemized unit is a frontline with tank items,
// it is the tank and the itemized damage unit is the carry.

// T-125: roles come from item builds. Bruiser Jax with Bloodthirster and
// Titan's is the AD carry, Renata with Blue Buff is the AP carry, and Nasus
// with defensive items is the main tank. Carries are listed first.
