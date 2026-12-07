//// T-118: authored Off-Meta comps may only name items that exist in the
//// Set 19 pool (`set19_catalog`, reconciled with Riot Data Dragon 16.23.1).

import db/conditional_comps_sql
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass/set19_catalog
import sqlight

pub fn conditional_comps_only_name_set19_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(resp) =
    conditional_comps_sql.list_conditional_comps(
      conn,
      domain.LocalPersonal,
      None,
    )
  let catalog = set19_catalog.all_set19_items()
  let ids = list.map(catalog, fn(i) { i.api_name })
  let names = list.map(catalog, fn(i) { i.name })

  list.each(resp.comps, fn(comp) {
    case comp.condition_kind {
      domain.ArtifactDependent ->
        case list.contains(ids, comp.trigger_entity_id) {
          True -> Nil
          False ->
            panic as {
              comp.comp_id
              <> " trigger not in Set 19: "
              <> comp.trigger_entity_id
            }
        }
      _ -> Nil
    }
    list.each(comp.paired_bis_items, fn(name) {
      case list.contains(names, name) {
        True -> Nil
        False ->
          panic as { comp.comp_id <> " BiS item not in Set 19: " <> name }
      }
    })
  })
}

pub fn conditional_comp_text_avoids_retired_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(resp) =
    conditional_comps_sql.list_conditional_comps(
      conn,
      domain.LocalPersonal,
      None,
    )
  let retired = ["Unending Despair", "Sniper's Focus", "Guardbreaker"]
  list.each(resp.comps, fn(comp) {
    let text =
      string.join(
        [comp.name, comp.trigger_label, comp.note, ..comp.play_tips],
        " ",
      )
    list.each(retired, fn(old) {
      case string.contains(text, old) {
        False -> Nil
        True -> panic as { comp.comp_id <> " still names " <> old }
      }
    })
  })
}

// Fixed alongside T-118: the extended-items seed runs on every boot.
// `match_unit_items` has no unique key, so `INSERT OR IGNORE` added a new
// copy of every demo item row on each server start.
pub fn seed_is_idempotent_across_boots_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let count = fn() {
    let assert Ok([n]) =
      sqlight.query(
        "SELECT COUNT(*) FROM match_unit_items",
        on: conn,
        with: [],
        expecting: decode.at([0], decode.int),
      )
    n
  }
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let first = count()
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)
  count() |> should.equal(first)
}

// T-119: a comp discovered from ledger rows uses the holder's role BiS, the
// catalog display name, and the real unit cost (no AP placeholder on a tank).
pub fn discovered_tank_comp_uses_real_content_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('L1', 'p', '19.1', 0, 3, 'local_personal', 1);
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx)
       VALUES ('L1', 'p', 'TFT19_Thresh', 'TFT_Item_Artifact_MogulsMail', 0);",
      conn,
    )
  let assert Ok(resp) =
    conditional_comps_sql.list_conditional_comps(
      conn,
      domain.LocalPersonal,
      None,
    )
  let assert Ok(comp) =
    list.find(resp.comps, fn(c) {
      c.comp_id == "TFT_Item_Artifact_MogulsMail::TFT19_Thresh"
    })
  comp.trigger_label |> should.equal("Mogul's Mail")
  comp.carry_name |> should.equal("Thresh")
  comp.carry_cost |> should.equal(4)
  list.contains(comp.paired_bis_items, "Spear of Shojin") |> should.be_false
  list.contains(comp.paired_bis_items, "Warmog's Armor") |> should.be_true
  comp.early_holders |> should.equal([])
}

// T-120: hand-written comps report measured stats, never invented ones.
pub fn authored_comps_report_measured_or_zero_stats_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('E1', 'p', '19.1', 0, 2, 'local_personal', 1);
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx)
       VALUES ('E1', 'p', 'TFT19_Ezreal', 'TFT_Item_Artifact_RapidFirecannon', 0);",
      conn,
    )
  let assert Ok(resp) =
    conditional_comps_sql.list_conditional_comps(
      conn,
      domain.LocalPersonal,
      None,
    )
  let assert Ok(ezreal) =
    list.find(resp.comps, fn(c) { c.comp_id == "cond_artifact_ezreal_rfc" })
  ezreal.sample_size |> should.equal(1)
  ezreal.avg_place |> should.equal(2.0)
  let assert Ok(leona) =
    list.find(resp.comps, fn(c) { c.comp_id == "cond_artifact_leona_moguls" })
  leona.sample_size |> should.equal(0)
  leona.avg_place |> should.equal(0.0)
  leona.top4_rate |> should.equal(0.0)
}
