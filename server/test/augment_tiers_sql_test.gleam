import config
import db/augment_tiers_sql
import db/group_store
import db/migrate
import gleam/float
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/augment_tiers.{type AugmentTierEntry}
import hexglass/domain.{type AugmentTierStats}
import http_testing as testing
import sqlight
import web/handlers
import web/router

/// Offline fixture ledger: three local_personal matches for the local player,
/// one other-player match that MUST NOT leak into the personal scope, and one
/// group_synced match. Augment `tft19_augment_pandorasitems` is offered 3x and
/// picked 2x in the personal scope; `tft19_augment_cursedcrown` is
/// offered+declined once.
fn seed_tiers_db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('M1', 'local_player', '19.1', 3, 1, 'local_personal', 100, 1100),
        ('M2', 'local_player', '19.1', 3, 3, 'local_personal', 200, 1100),
        ('M3', 'local_player', '18.9', 3, 2, 'local_personal', 300, 1100),
        ('M4', 'other_player', '19.1', 3, 8, 'local_personal', 400, 1100),
        ('G1', 'grp_a',        '19.1', 3, 4, 'group_synced', 500, 1100);

      INSERT INTO match_augments (match_id, puuid, stage, augment_id, was_picked) VALUES
        ('M1', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('M1', 'local_player', '2-1', 'tft19_augment_cursedcrown', 0),
        ('M1', 'local_player', '3-2', 'tft19_augment_pandorasitems', 1),
        ('M2', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0),
        ('M2', 'local_player', '3-2', 'tft19_augment_healingorbsii', 1),
        ('M3', 'local_player', '2-1', 'tft19_augment_buriedtreasuresii', 1),
        ('M4', 'other_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('G1', 'grp_a',        '2-1', 'tft19_augment_cyberneticuplinkiii', 1);
      ",
      conn,
    )
  // T-133: group rows count only for groups the active profile joined.
  let assert Ok(Nil) =
    sqlight.exec(
      "UPDATE matches SET group_id = 'g1' WHERE source_scope = 'group_synced'",
      conn,
    )
  let assert Ok(Nil) = group_store.join_active_profile(conn, "g1", 1, 0)
  conn
}

fn find_row(
  rows: List(domain.AugmentTierStats),
  augment_id: String,
) -> Result(domain.AugmentTierStats, Nil) {
  list.find(rows, fn(r: AugmentTierStats) { r.augment_id == augment_id })
}

fn index_of(rows: List(AugmentTierStats), augment_id: String) -> Int {
  find_index(rows, augment_id, 0)
}

fn find_index(rows: List(AugmentTierStats), augment_id: String, i: Int) -> Int {
  case rows {
    [] -> -1
    [r, ..rest] ->
      case r.augment_id == augment_id {
        True -> i
        False -> find_index(rest, augment_id, i + 1)
      }
  }
}

fn silver_a_section(rows: List(AugmentTierStats)) -> List(AugmentTierStats) {
  list.filter(rows, fn(r) { r.rarity == "silver" && r.curated_tier == "A" })
}

/// Curated silver / tier A augment ids in editorial catalog order.
fn curated_silver_a_ids() -> List(String) {
  augment_tiers_sql.curated_entries()
  |> list.filter(fn(e: AugmentTierEntry) {
    e.rarity == "silver" && e.curated_tier == "A"
  })
  |> list.map(fn(e: AugmentTierEntry) { e.augment_id })
}

pub fn augment_tiers_personal_scope_math_test() {
  let conn = seed_tiers_db()
  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      None,
      "all",
    )

  // Personal scope = the local player's rows only; group + other-player rows
  // are excluded.
  resp.scope |> should.equal("personal")
  resp.patch |> should.equal("all")
  let assert Ok(pandoras) = find_row(resp.rows, "tft19_augment_pandorasitems")
  pandoras.offers_n |> should.equal(3)
  pandoras.picks_n |> should.equal(2)
  float.loosely_equals(pandoras.pick_rate, 66.6667, tolerating: 0.001)
  |> should.be_true
  // Wilson interval for 2/3 sits inside (0, 1) around the point estimate.
  let #(lo, hi) = pandoras.pick_rate_wilson
  should.be_true(lo >=. 0.0 && lo <. 0.6667 && hi >. 0.6667 && hi <=. 1.0)
  // Offer-conditional: the 2-1 and 3-2 picks are both from M1 (placement 1),
  // the declined offer is M2 (placement 3).
  pandoras.avg_place_picked |> should.equal(1.0)
  pandoras.avg_place_declined |> should.equal(3.0)
  pandoras.offer_conditional_delta |> should.equal(-2.0)
  // EB-shrunk delta is attenuated toward zero relative to the raw delta.
  should.be_true(pandoras.shrunk_delta >. -2.0 && pandoras.shrunk_delta <=. 0.0)
  pandoras.sample_size |> should.equal(3)
  pandoras.is_low_sample |> should.be_true
  // Curated catalog fields flow through (silver / tier A in the catalog).
  pandoras.name |> should.equal("Pandora's Items")
  pandoras.rarity |> should.equal("silver")
  pandoras.curated_tier |> should.equal("A")
  pandoras.stage |> should.equal("all")

  // The other player's pick must NOT leak into the personal scope ledger.
  let assert Ok(cursed) = find_row(resp.rows, "tft19_augment_cursedcrown")
  cursed.offers_n |> should.equal(1)
  cursed.picks_n |> should.equal(0)
  cursed.pick_rate |> should.equal(0.0)
  cursed.avg_place_declined |> should.equal(1.0)
  cursed.offer_conditional_delta |> should.equal(0.0)
  cursed.rarity |> should.equal("prismatic")
  cursed.curated_tier |> should.equal("S")

  // Ledger discipline: augments logged only in other scopes carry zero
  // offers here (the curated row still renders, per the merge contract);
  // local rows on other stages / patches DO show in the unfiltered view.
  let assert Ok(uplink) =
    find_row(resp.rows, "tft19_augment_cyberneticuplinkiii")
  uplink.offers_n |> should.equal(0)
  uplink.picks_n |> should.equal(0)
  let assert Ok(orbsii) = find_row(resp.rows, "tft19_augment_healingorbsii")
  orbsii.offers_n |> should.equal(1)
  orbsii.picks_n |> should.equal(1)
  let assert Ok(buried) = find_row(resp.rows, "tft19_augment_buriedtreasuresii")
  buried.offers_n |> should.equal(1)
  buried.picks_n |> should.equal(1)
}

pub fn augment_tiers_personal_scope_filters_by_puuid_test() {
  let conn = seed_tiers_db()
  // A different local puuid sees zero ledger rows: the personal ledger is
  // keyed to the locally verified player (lookup != login).
  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "someone_else",
      None,
      "all",
    )
  let assert Ok(pandoras) = find_row(resp.rows, "tft19_augment_pandorasitems")
  pandoras.offers_n |> should.equal(0)
  pandoras.picks_n |> should.equal(0)
  let assert Ok(cursed) = find_row(resp.rows, "tft19_augment_cursedcrown")
  cursed.offers_n |> should.equal(0)
}

pub fn augment_tiers_group_scope_test() {
  let conn = seed_tiers_db()
  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.GroupSynced,
      "local_player",
      None,
      "all",
    )

  resp.scope |> should.equal("group")
  let assert Ok(uplink) =
    find_row(resp.rows, "tft19_augment_cyberneticuplinkiii")
  uplink.offers_n |> should.equal(1)
  uplink.picks_n |> should.equal(1)
  uplink.avg_place_picked |> should.equal(4.0)
  // Personal-ledger augments carry zero offers in the group scope (the
  // curated row itself still renders).
  let assert Ok(pandoras) = find_row(resp.rows, "tft19_augment_pandorasitems")
  pandoras.offers_n |> should.equal(0)
}

pub fn augment_tiers_patch_and_stage_filters_test() {
  let conn = seed_tiers_db()
  // Patch filter keeps 19.1 rows only (M3's 18.9 row drops out).
  let assert Ok(patch_resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      Some("19.1"),
      "all",
    )
  patch_resp.patch |> should.equal("19.1")
  let assert Ok(buried) =
    find_row(patch_resp.rows, "tft19_augment_buriedtreasuresii")
  buried.offers_n |> should.equal(0)

  // Stage filter: 2-1 only aggregates 2-1 offers.
  let assert Ok(stage_resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      Some("19.1"),
      "2-1",
    )
  let assert Ok(pandoras) =
    find_row(stage_resp.rows, "tft19_augment_pandorasitems")
  pandoras.stage |> should.equal("2-1")
  pandoras.offers_n |> should.equal(2)
  pandoras.picks_n |> should.equal(1)
  // healingorbsii was only logged at 3-2: zero 2-1 offers.
  let assert Ok(orbsii) =
    find_row(stage_resp.rows, "tft19_augment_healingorbsii")
  orbsii.offers_n |> should.equal(0)
}

pub fn augment_tiers_curated_only_rows_render_test() {
  let conn = seed_tiers_db()
  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      None,
      "all",
    )

  // The full 54-entry curated catalog always renders, ledger or not.
  let catalog_ids =
    augment_tiers_sql.curated_entries()
    |> list.map(fn(e: AugmentTierEntry) { e.augment_id })
  list.length(catalog_ids) |> should.equal(54)
  let all_present =
    catalog_ids
    |> list.all(fn(id) {
      case find_row(resp.rows, id) {
        Ok(_) -> True
        Error(_) -> False
      }
    })
  all_present |> should.be_true
  { list.length(resp.rows) >= 54 } |> should.be_true

  // A curated augment with zero ledger rows renders as curated-only.
  let assert Ok(levelup) = find_row(resp.rows, "tft19_augment_levelup")
  levelup.offers_n |> should.equal(0)
  levelup.picks_n |> should.equal(0)
  levelup.pick_rate |> should.equal(0.0)
  levelup.sample_size |> should.equal(0)
  levelup.is_low_sample |> should.be_true
  levelup.curated_tier |> should.equal("S")
  levelup.rarity |> should.equal("prismatic")

  // An empty ledger scope still yields the full curated catalog at n=0.
  let assert Ok(empty_resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.GroupSynced,
      "local_player",
      None,
      "4-2",
    )
  let assert Ok(still_curated) =
    find_row(empty_resp.rows, "tft19_augment_pandorasitems")
  still_curated.offers_n |> should.equal(0)
  empty_resp.rows
  |> list.all(fn(r) { r.offers_n == 0 })
  |> should.be_true
}

/// Honesty ordering (T-081): within a curated tier section, rows with
/// picks_n >= 10 re-rank to the front by Wilson lower bound of pick rate
/// (shrunk delta as the tiebreak); rows below that floor keep the curated
/// editorial order.
pub fn augment_tiers_honesty_re_rank_test() {
  let conn = seed_tiers_db()
  // rollingfordaysi (curated LAST silver A): 12 offers, all picked — highest
  // Wilson LB. healingorbsi (silver A): 12 offers, 10 picked. pandorasitems
  // (curated FIRST silver A): 14 offers, 10 picked — lower LB than both.
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('R01', 'local_player', '19.1', 3, 1, 'local_personal', 600, 1100),
        ('R02', 'local_player', '19.1', 3, 2, 'local_personal', 700, 1100),
        ('R03', 'local_player', '19.1', 3, 3, 'local_personal', 800, 1100),
        ('R04', 'local_player', '19.1', 3, 4, 'local_personal', 900, 1100),
        ('R05', 'local_player', '19.1', 3, 5, 'local_personal', 1000, 1100),
        ('R06', 'local_player', '19.1', 3, 6, 'local_personal', 1100, 1100),
        ('R07', 'local_player', '19.1', 3, 7, 'local_personal', 1200, 1100),
        ('R08', 'local_player', '19.1', 3, 8, 'local_personal', 1300, 1100),
        ('R09', 'local_player', '19.1', 3, 1, 'local_personal', 1400, 1100),
        ('R10', 'local_player', '19.1', 3, 2, 'local_personal', 1500, 1100),
        ('R11', 'local_player', '19.1', 3, 3, 'local_personal', 1600, 1100),
        ('R12', 'local_player', '19.1', 3, 4, 'local_personal', 1700, 1100);

      INSERT INTO match_augments (match_id, puuid, stage, augment_id, was_picked) VALUES
        ('R01', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R02', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R03', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R04', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R05', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R06', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R07', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R08', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R09', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R10', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R11', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R12', 'local_player', '2-1', 'tft19_augment_rollingfordaysi', 1),
        ('R01', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R02', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R03', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R04', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R05', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R06', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R07', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R08', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R09', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R10', 'local_player', '2-1', 'tft19_augment_healingorbsi', 1),
        ('R11', 'local_player', '2-1', 'tft19_augment_healingorbsi', 0),
        ('R12', 'local_player', '2-1', 'tft19_augment_healingorbsi', 0),
        ('R01', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R02', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R03', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R04', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R05', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R06', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R07', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R08', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R09', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R10', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0),
        ('R11', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0),
        ('R12', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0);
      ",
      conn,
    )

  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      None,
      "2-1",
    )

  let assert Ok(rolling) = find_row(resp.rows, "tft19_augment_rollingfordaysi")
  rolling.offers_n |> should.equal(12)
  rolling.picks_n |> should.equal(12)
  let assert Ok(orbs) = find_row(resp.rows, "tft19_augment_healingorbsi")
  orbs.offers_n |> should.equal(12)
  orbs.picks_n |> should.equal(10)
  let assert Ok(pandoras) = find_row(resp.rows, "tft19_augment_pandorasitems")
  pandoras.offers_n |> should.equal(14)
  pandoras.picks_n |> should.equal(10)

  // All three cross the picks_n >= 10 data floor, so the silver A section is
  // ordered by Wilson lower bound: 12/12 > 10/12 > 10/14.
  let section = silver_a_section(resp.rows)
  let idx_rolling = index_of(section, "tft19_augment_rollingfordaysi")
  let idx_orbs = index_of(section, "tft19_augment_healingorbsi")
  let idx_pandoras = index_of(section, "tft19_augment_pandorasitems")
  should.be_true(idx_rolling < idx_orbs && idx_orbs < idx_pandoras)
}

/// Rows below the picks_n >= 10 floor keep curated editorial order exactly.
pub fn augment_tiers_low_pick_rows_keep_curated_order_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  // Fresh fixture: pandorasitems picked 9 of 12 (below the floor) — no other
  // silver A augment has any ledger rows, so the silver A section must equal
  // the curated catalog order verbatim.
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('R01', 'local_player', '19.1', 3, 1, 'local_personal', 600, 1100),
        ('R02', 'local_player', '19.1', 3, 2, 'local_personal', 700, 1100),
        ('R03', 'local_player', '19.1', 3, 3, 'local_personal', 800, 1100),
        ('R04', 'local_player', '19.1', 3, 4, 'local_personal', 900, 1100),
        ('R05', 'local_player', '19.1', 3, 5, 'local_personal', 1000, 1100),
        ('R06', 'local_player', '19.1', 3, 6, 'local_personal', 1100, 1100),
        ('R07', 'local_player', '19.1', 3, 7, 'local_personal', 1200, 1100),
        ('R08', 'local_player', '19.1', 3, 8, 'local_personal', 1300, 1100),
        ('R09', 'local_player', '19.1', 3, 1, 'local_personal', 1400, 1100),
        ('R10', 'local_player', '19.1', 3, 2, 'local_personal', 1500, 1100),
        ('R11', 'local_player', '19.1', 3, 3, 'local_personal', 1600, 1100),
        ('R12', 'local_player', '19.1', 3, 4, 'local_personal', 1700, 1100);

      INSERT INTO match_augments (match_id, puuid, stage, augment_id, was_picked) VALUES
        ('R01', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R02', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R03', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R04', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R05', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R06', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R07', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R08', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R09', 'local_player', '2-1', 'tft19_augment_pandorasitems', 1),
        ('R10', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0),
        ('R11', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0),
        ('R12', 'local_player', '2-1', 'tft19_augment_pandorasitems', 0);
      ",
      conn,
    )

  let assert Ok(resp) =
    augment_tiers_sql.list_augment_tiers(
      conn,
      domain.LocalPersonal,
      "local_player",
      None,
      "2-1",
    )
  let assert Ok(pandoras) = find_row(resp.rows, "tft19_augment_pandorasitems")
  pandoras.picks_n |> should.equal(9)

  let section = silver_a_section(resp.rows)
  let section_ids =
    section |> list.map(fn(r: AugmentTierStats) { r.augment_id })
  section_ids |> should.equal(curated_silver_a_ids())
}

/// End-to-end: GET /api/augments/tiers through the real router (loopback
/// guard + security headers included) against a seeded in-memory DB.
pub fn augment_tiers_endpoint_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let resp =
    router.handle_request(
      testing.get("/api/augments/tiers?scope=personal&stage=2-1", []),
      handlers.Context(
        conn: conn,
        local_puuid: "local_player",
        config: config.local(),
      ),
    )
  resp.status |> should.equal(200)
  let body = testing.string_body(resp)
  string.contains(body, "\"scope\":\"personal\"") |> should.be_true
  // Curated catalog rows always render, ledger or not.
  string.contains(body, "\"curated_tier\":\"S\"") |> should.be_true
  string.contains(body, "\"pick_rate_wilson\"") |> should.be_true

  // Unknown stages and scopes fall back to personal / all.
  let resp2 =
    router.handle_request(
      testing.get("/api/augments/tiers", []),
      handlers.Context(
        conn: conn,
        local_puuid: "local_player",
        config: config.local(),
      ),
    )
  resp2.status |> should.equal(200)

  let group_resp =
    router.handle_request(
      testing.get("/api/augments/tiers?scope=group", []),
      handlers.Context(
        conn: conn,
        local_puuid: "local_player",
        config: config.local(),
      ),
    )
  group_resp.status |> should.equal(200)
}
