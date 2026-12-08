import db/comp_guides
import db/comp_positioning_sql
import db/comps_sql
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None}
import gleeunit/should
import hexglass/curated_comps
import hexglass/domain.{AllModes, AllRanks, PublicRiotApi, TierS}
import sqlight

fn exec(conn: sqlight.Connection, sql: String) -> Nil {
  let assert Ok(_) =
    sqlight.query(sql, on: conn, with: [], expecting: decode.dynamic)
  Nil
}

pub fn curated_comps_ignore_demo_rows_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)

  let assert Ok(resp) =
    comps_sql.list_curated_comps(conn, None, AllRanks, PublicRiotApi, AllModes)
  resp.total_games |> should.equal(0)
  list.length(resp.comps) |> should.equal(25)
  list.all(resp.comps, fn(c) { c.sample_size == 0 }) |> should.be_true
}

pub fn curated_comp_stats_match_on_core_units_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  // Two real boards: one fields all of Jazz Ahri's core, one misses Mel.
  exec(
    conn,
    "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
     VALUES ('NA1_REAL_1', 'p1', '19.1', 6, 2, 'public_riot', 1),
            ('NA1_REAL_2', 'p2', '19.1', 6, 7, 'public_riot', 2)",
  )
  exec(
    conn,
    "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx)
     VALUES ('NA1_REAL_1', 'p1', 'TFT19_Ahri', 2, 3, 0),
            ('NA1_REAL_1', 'p1', 'TFT19_Mel', 2, 3, 1),
            ('NA1_REAL_1', 'p1', 'TFT19_Leona', 2, 3, 2),
            ('NA1_REAL_1', 'p1', 'TFT19_Garen', 1, 0, 3),
            ('NA1_REAL_2', 'p2', 'TFT19_Ahri', 2, 3, 0),
            ('NA1_REAL_2', 'p2', 'TFT19_Leona', 2, 3, 1)",
  )

  let assert Ok(resp) =
    comps_sql.list_curated_comps(conn, None, AllRanks, PublicRiotApi, AllModes)
  resp.total_games |> should.equal(2)
  let assert Ok(ahri) =
    list.find(resp.comps, fn(c) { c.comp_id == "curated::jazz-ahri" })
  ahri.name |> should.equal("Jazz Ahri")
  let assert Ok(zeri) =
    list.find(resp.comps, fn(c) { c.comp_id == "curated::zeri-fast-9" })
  let assert [first_trait, ..] = zeri.traits
  first_trait.trait_id |> should.equal(zeri.primary_trait_id)
  ahri.tier |> should.equal(TierS)
  ahri.sample_size |> should.equal(1)
  ahri.top4_rate |> should.equal(100.0)
  ahri.play_rate |> should.equal(50.0)

  // Items on units are the curator's picks, not telemetry.
  let assert Ok(carry) =
    list.find(ahri.units, fn(u) { u.unit_id == "TFT19_Ahri" })
  carry.is_carry |> should.be_true
  carry.star_target |> should.equal(2)
  list.map(carry.bis_items, fn(i) { i.display_name })
  |> should.equal(["Blue Buff", "Jeweled Gauntlet", "Rabadon's Deathcap"])
}

pub fn curated_comp_guide_and_positioning_test() {
  let guide = comp_guides.guide_for_comp("curated::hyperpop-reroll")
  guide.archetype |> should.equal(domain.SlowRoll5)
  list.length(guide.tips) |> should.equal(4)

  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(pos) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "curated::hyperpop-reroll",
      None,
    )
  pos.provenance |> should.equal(domain.TemplateOnly)
  list.length(pos.variants) |> should.equal(2)
  let assert [standard, ..] = pos.variants
  let assert Ok(kobuko) =
    list.find(standard.positioned_units, fn(u) { u.unit_id == "TFT19_Kobuko" })
  // The layout follows the curated role and star target, and names resolve
  // without a cached catalog.
  kobuko.role |> should.equal(domain.Frontline)
  kobuko.star_target |> should.equal(3)
  kobuko.board_row |> should.equal(3)
  kobuko.name |> should.equal("Kobuko")
}

pub fn curated_positioning_puts_melee_units_in_front_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(pos) =
    comp_positioning_sql.positioning_for_comp(conn, "curated::jazz-ahri", None)
  let assert [standard, ..] = pos.variants
  let assert Ok(viego) =
    list.find(standard.positioned_units, fn(u) { u.unit_id == "TFT19_Viego" })
  { viego.board_row >= 2 } |> should.be_true
  let assert Ok(ahri) =
    list.find(standard.positioned_units, fn(u) { u.unit_id == "TFT19_Ahri" })
  ahri.board_row |> should.equal(0)

  // Unlock-only units are not in the Collab pool but are still melee.
  let assert Ok(zeri) =
    comp_positioning_sql.positioning_for_comp(
      conn,
      "curated::zeri-fast-9",
      None,
    )
  let assert [zeri_standard, ..] = zeri.variants
  let assert Ok(smeech) =
    list.find(zeri_standard.positioned_units, fn(u) {
      u.unit_id == "TFT19_Smeech"
    })
  { smeech.board_row >= 2 } |> should.be_true
}

pub fn curated_positioning_gives_every_unit_its_own_hex_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  list.each(curated_comps.all(), fn(comp) {
    let assert Ok(pos) =
      comp_positioning_sql.positioning_for_comp(conn, comp.comp_id, None)
    list.each(pos.variants, fn(variant) {
      let cells =
        list.map(variant.positioned_units, fn(u) { #(u.board_row, u.board_col) })
      #(comp.comp_id, list.length(cells))
      |> should.equal(#(comp.comp_id, list.length(comp.units)))
      list.length(list.unique(cells)) |> should.equal(list.length(cells))
    })
  })
}
