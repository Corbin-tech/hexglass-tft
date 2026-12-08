import config
import db/comp_guides
import db/comp_positioning_sql
import db/comps_sql
import db/migrate
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain
import http_testing as testing
import sqlight
import web/handlers
import web/router

/// Qualifying-game fixture for the Jazz/Smeech comp signature: 24 top-4
/// games with final-board positions (14 carry-left-corner, 8 carry-right-
/// corner, 2 carry-mid), one placement-6 game (excluded by the placement
/// <= 4 gate) and one position-less top-4 game (excluded from consensus
/// math). Both STANDARD (24) and CORNER (22) clear the n >= 20 data floor.
fn seed_positioning_db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)

  // 24 qualifying games + 1 excluded placement + 1 position-less.
  let game_specs =
    list.flatten([
      // 14 games: carry left corner (0,0).
      list.repeat(#("L", 0), 14),
      // 8 games: carry right corner (0,6).
      list.repeat(#("R", 6), 8),
      // 2 games: carry mid board (0,3).
      list.repeat(#("M", 3), 2),
    ])
    |> list.index_map(fn(spec, idx) {
      let #(tag, carry_col) = spec
      let match_id = "POS_" <> tag <> "_" <> int_pad(idx)
      #(match_id, carry_col, idx)
    })

  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('EXCL_1', 'p1', '19.1', 3, 6, 'public_riot', 100, 1100),
        ('NOPOS_1', 'p1', '19.1', 3, 2, 'public_riot', 150, 1100);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col) VALUES
        ('NOPOS_1', 'p1', 'TFT19_Smeech', 2, 3, NULL, NULL);
      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('NOPOS_1', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0);
      INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
        ('NOPOS_1', 'p1', 'TFT19_Jazz', 4);
      ",
      conn,
    )

  let _ =
    list.try_each(game_specs, fn(spec) {
      let #(match_id, carry_col, idx) = spec
      let placement = case idx % 4 {
        0 -> 1
        1 -> 2
        2 -> 3
        _ -> 4
      }
      let vi_row = case idx % 2 {
        0 -> 3
        _ -> 2
      }
      let assert Ok(Nil) = sqlight.exec("
        INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
          ('" <> match_id <> "', 'p1', '19.1', 3, " <> int_to_string(placement) <> ", 'public_riot', " <> int_to_string(
          200 + idx,
        ) <> ", 1100);
        INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col) VALUES
          ('" <> match_id <> "', 'p1', 'TFT19_Smeech', 2, 3, 0, " <> int_to_string(
          carry_col,
        ) <> "),
          ('" <> match_id <> "', 'p1', 'TFT19_Vi', 2, 0, " <> int_to_string(
          vi_row,
        ) <> ", 3),
          ('" <> match_id <> "', 'p1', 'TFT19_Bard', 2, 1, 1, 1);
        INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
          ('" <> match_id <> "', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0);
        INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
          ('" <> match_id <> "', 'p1', 'TFT19_Jazz', 4);
        ", conn)
      Ok(Nil)
    })
  conn
}

fn int_to_string(n: Int) -> String {
  int.to_string(n)
}

pub fn positioning_matches_clustering_trait_priority_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id)
         VALUES ('TRAITS', 'p1', '19.1', 3, 2, 'public_riot', 100, 1100);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col)
         VALUES ('TRAITS', 'p1', 'TFT19_Smeech', 2, 3, 0, 0);
       INSERT INTO match_traits (match_id, puuid, trait_id, tier_level, num_units) VALUES
         ('TRAITS', 'p1', 'TFT19_KDA', 2, 5),
         ('TRAITS', 'p1', 'TFT19_Jazz', 4, 3),
         ('TRAITS', 'p1', 'TFT19_Unique', 6, 8);",
      conn,
    )
  let assert Ok(comps) =
    comps_sql.list_comps(conn, None, domain.AllRanks, domain.PublicRiotApi)
  let assert [comp] = comps.comps
  comp.comp_id |> should.equal("TFT19_KDA::TFT19_Smeech")

  let assert Ok(positioning) =
    comp_positioning_sql.positioning_for_comp(conn, comp.comp_id, None)
  positioning.sample_games |> should.equal(1)
}

fn int_pad(n: Int) -> String {
  case n < 10 {
    True -> "0" <> int_to_string(n)
    False -> int_to_string(n)
  }
}

fn find_variant(
  variants: List(domain.PositioningVariant),
  name: String,
) -> Result(domain.PositioningVariant, Nil) {
  list.find(variants, fn(v) { v.name == name })
}

fn find_unit(
  units: List(domain.PositionedUnit),
  unit_id: String,
) -> Result(domain.PositionedUnit, Nil) {
  list.find(units, fn(u) { u.unit_id == unit_id })
}

pub fn consensus_positioning_standard_and_corner_test() {
  let conn = seed_positioning_db()
  let assert Ok(resp) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "TFT19_Jazz::TFT19_Smeech",
      None,
    )

  resp.comp_id |> should.equal("TFT19_Jazz::TFT19_Smeech")
  resp.provenance |> should.equal(domain.ConsensusData)
  // 24 position-bearing top-4 games; the placement-6 and position-less games
  // are excluded.
  resp.sample_games |> should.equal(24)

  // STANDARD: all 24 qualifying games.
  let assert Ok(standard) = find_variant(resp.variants, "STANDARD")
  standard.sample_n |> should.equal(24)
  let assert Ok(carry) = find_unit(standard.positioned_units, "TFT19_Smeech")
  carry.board_row |> should.equal(0)
  carry.board_col |> should.equal(0)
  carry.role |> should.equal(domain.Carry)
  // Modal cell share: 14 of 24 games.
  carry.consensus_pct |> should.equal(Some(58.333333333333336))
  // Vi is frontline: modal row 3 (12 games at (3,3) vs 12 at (2,3) -> tie
  // broken deterministically toward the front row).
  let assert Ok(vi) = find_unit(standard.positioned_units, "TFT19_Vi")
  vi.board_row |> should.equal(3)
  vi.board_col |> should.equal(3)
  vi.role |> should.equal(domain.Frontline)
  float.loosely_equals(
    option.unwrap(vi.consensus_pct, 0.0),
    50.0,
    tolerating: 0.001,
  )
  |> should.be_true
  // Bard sits adjacent to the carry: utility role.
  let assert Ok(bard) = find_unit(standard.positioned_units, "TFT19_Bard")
  bard.role |> should.equal(domain.Utility)

  // CORNER: only the games where the carry ends in an outer column
  // (14 left-corner + 8 right-corner = 22 of 24; clears the n >= 20 floor).
  let assert Ok(corner) = find_variant(resp.variants, "CORNER")
  corner.sample_n |> should.equal(22)
  let assert Ok(corner_carry) =
    find_unit(corner.positioned_units, "TFT19_Smeech")
  corner_carry.board_col |> should.equal(0)
  // Modal share inside the CORNER subset: 14 of 22.
  float.loosely_equals(
    option.unwrap(corner_carry.consensus_pct, 0.0),
    63.6364,
    tolerating: 0.01,
  )
  |> should.be_true
}

pub fn consensus_positioning_patch_filter_test() {
  let conn = seed_positioning_db()
  // Add a same-signature game on a different patch: excluded by patch filter.
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('OTHER_PATCH', 'p1', '18.9', 3, 1, 'public_riot', 999, 1100);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col) VALUES
        ('OTHER_PATCH', 'p1', 'TFT19_Smeech', 2, 3, 0, 0),
        ('OTHER_PATCH', 'p1', 'TFT19_Vi', 2, 0, 3, 3);
      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('OTHER_PATCH', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0);
      INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
        ('OTHER_PATCH', 'p1', 'TFT19_Jazz', 4);
      ",
      conn,
    )

  // Unfiltered: 25 qualifying games.
  let assert Ok(all) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "TFT19_Jazz::TFT19_Smeech",
      None,
    )
  all.sample_games |> should.equal(25)

  // Patch filter: only the 24 Patch 19.1 games.
  let assert Ok(filtered) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "TFT19_Jazz::TFT19_Smeech",
      Some("19.1"),
    )
  filtered.sample_games |> should.equal(24)
}

/// Below the n >= 20 data floor the server returns the authored archetype
/// template (both variants, zero samples, honest TEMPLATE provenance).
pub fn template_positioning_when_below_data_floor_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('FEW_1', 'p1', '19.1', 3, 1, 'public_riot', 100, 1100),
        ('FEW_2', 'p1', '19.1', 3, 2, 'public_riot', 200, 1100),
        ('FEW_3', 'p1', '19.1', 3, 3, 'public_riot', 300, 1100);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col) VALUES
        ('FEW_1', 'p1', 'TFT19_Smeech', 2, 3, 0, 0),
        ('FEW_1', 'p1', 'TFT19_Vi', 2, 0, 3, 3),
        ('FEW_2', 'p1', 'TFT19_Smeech', 2, 3, 0, 0),
        ('FEW_2', 'p1', 'TFT19_Vi', 2, 0, 3, 3),
        ('FEW_3', 'p1', 'TFT19_Smeech', 2, 3, 0, 0),
        ('FEW_3', 'p1', 'TFT19_Vi', 2, 0, 3, 3);
      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('FEW_1', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0),
        ('FEW_2', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0),
        ('FEW_3', 'p1', 'TFT19_Smeech', 'TFT_Item_GuinsoosRageblade', 0);
      INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
        ('FEW_1', 'p1', 'TFT19_Jazz', 4),
        ('FEW_2', 'p1', 'TFT19_Jazz', 4),
        ('FEW_3', 'p1', 'TFT19_Jazz', 4);
      ",
      conn,
    )

  let assert Ok(resp) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "TFT19_Jazz::TFT19_Smeech",
      None,
    )

  resp.provenance |> should.equal(domain.TemplateOnly)
  resp.sample_games |> should.equal(3)
  // BOTH variants always ship (decision diversity), at zero samples.
  let assert Ok(standard) = find_variant(resp.variants, "STANDARD")
  standard.sample_n |> should.equal(0)
  let assert Ok(corner) = find_variant(resp.variants, "CORNER")
  corner.sample_n |> should.equal(0)
  // Template roles: carry back corner, frontline rows 2-3.
  let assert Ok(carry) = find_unit(standard.positioned_units, "TFT19_Smeech")
  carry.role |> should.equal(domain.Carry)
  should.be_true(
    carry.board_row <= 1 && { carry.board_col == 0 || carry.board_col == 6 },
  )
  carry.consensus_pct |> should.equal(None)
  let assert Ok(vi) = find_unit(standard.positioned_units, "TFT19_Vi")
  vi.role |> should.equal(domain.Frontline)
  should.be_true(vi.board_row >= 2 && vi.board_row <= 3)
  // The CORNER variant mirrors the carry to the opposite side.
  let assert Ok(corner_carry) =
    find_unit(corner.positioned_units, "TFT19_Smeech")
  should.be_true(corner_carry.board_col != carry.board_col)
}

/// The authored template is a pure deterministic function of the archetype:
/// same inputs -> same layout, both variants named STANDARD / CORNER.
pub fn authored_template_deterministic_test() {
  let guide = comp_guides.guide_for_comp("TFT19_Jazz::TFT19_Smeech")
  let units = [
    comp_guides.TemplateUnit("TFT19_Smeech", "Smeech", True),
    comp_guides.TemplateUnit("TFT19_Vi", "Vi", False),
    comp_guides.TemplateUnit("TFT19_Bard", "Bard", False),
  ]
  let a =
    comp_guides.positioning_template("TFT19_Jazz::TFT19_Smeech", guide, units)
  let b =
    comp_guides.positioning_template("TFT19_Jazz::TFT19_Smeech", guide, units)
  a |> should.equal(b)

  let assert Ok(standard) = find_variant(a, "STANDARD")
  let assert Ok(corner) = find_variant(a, "CORNER")
  should.be_true(list.length(standard.positioned_units) == 3)
  should.be_true(list.length(corner.positioned_units) == 3)
  // Every unit carries a role and an in-range cell.
  should.be_true(
    list.all(
      list.append(standard.positioned_units, corner.positioned_units),
      fn(u) {
        u.board_row >= 0
        && u.board_row <= 3
        && u.board_col >= 0
        && u.board_col <= 6
      },
    ),
  )
}

/// Unknown comps still render a template (day-one source for EVERY comp).
pub fn positioning_unknown_comp_renders_template_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(resp) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "TFT19_Mystery::TFT19_X",
      None,
    )
  resp.provenance |> should.equal(domain.TemplateOnly)
  resp.sample_games |> should.equal(0)
  let assert Ok(_) = find_variant(resp.variants, "STANDARD")
  let assert Ok(_) = find_variant(resp.variants, "CORNER")
}

/// End-to-end: GET /api/comps/positioning through the real router (loopback
/// guard + security headers included) against a seeded in-memory DB.
pub fn positioning_endpoint_test() {
  let conn = seed_positioning_db()
  let resp =
    router.handle_request(
      testing.get("/api/comps/positioning?comp_id=TFT19_Jazz::TFT19_Smeech", []),
      handlers.Context(
        conn: conn,
        local_puuid: "local_player",
        config: config.local(),
      ),
    )
  resp.status |> should.equal(200)
  let body = testing.string_body(resp)
  string.contains(body, "\"variants\"") |> should.be_true
  string.contains(body, "\"STANDARD\"") |> should.be_true
  string.contains(body, "\"CORNER\"") |> should.be_true
  string.contains(body, "\"provenance\":\"consensus\"") |> should.be_true
  string.contains(body, "\"board_row\":0") |> should.be_true

  // Patch filter narrows the consensus sample.
  let resp2 =
    router.handle_request(
      testing.get(
        "/api/comps/positioning?comp_id=TFT19_Jazz::TFT19_Smeech&patch=19.1",
        [],
      ),
      handlers.Context(
        conn: conn,
        local_puuid: "local_player",
        config: config.local(),
      ),
    )
  resp2.status |> should.equal(200)
}
