//// T-097: decode tests against a real (anonymized) live Set 19 Match-v1
//// payload captured 2026-12-02. Puuids, Riot IDs, companions and the match
//// id are replaced. Every other field is exactly as Riot returned it.

import db/augment_store
import db/migrate
import gleam/bit_array
import gleam/dynamic
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass/set19_catalog
import hexglass/unit_intel
import ingest/riot_match
import sqlight

@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, dynamic.Dynamic)

fn live_payload() -> #(Int, riot_match.RiotMatchPayload) {
  let assert Ok(bits) = read_file("test/fixtures/riot_v1_live_set19.json")
  let assert Ok(raw) = bit_array.to_string(bits)
  let assert Ok(decoded) = riot_match.decode_riot_v1_match_json(raw)
  decoded
}

pub fn live_payload_decodes_as_set19_active_patch_test() {
  let #(set, payload) = live_payload()
  set |> should.equal(19)
  payload.queue_id |> should.equal(1100)
  list.length(payload.participants) |> should.equal(8)
  // Live game_version is "TFT Unreal Version ?.?.?.?": no usable numbers.
  payload.patch |> should.equal(domain.set19_active_patch)
}

pub fn live_payload_decodes_participant_telemetry_test() {
  let #(_, payload) = live_payload()
  let assert [first, ..] = payload.participants
  first.stats.gold_left |> should.equal(Some(1))
  first.stats.last_round |> should.equal(Some(35))
  first.stats.level |> should.equal(Some(10))
  let assert Some(time_eliminated) = first.stats.time_eliminated
  { time_eliminated >. 2103.0 } |> should.be_true
}

pub fn absent_participant_telemetry_decodes_as_unknown_test() {
  let assert Ok(payload) =
    riot_match.decode_match_json(
      "{\"match_id\":\"NA1_1\",\"patch\":\"19.1\",\"game_end_unix\":1,\"participants\":[{\"puuid\":\"p\",\"placement\":1,\"units\":[],\"traits\":[],\"time_eliminated\":2000}]}",
    )
  let assert [only] = payload.participants
  only.stats.level |> should.equal(None)
  only.stats.gold_left |> should.equal(None)
  only.stats.time_eliminated |> should.equal(Some(2000.0))
}

pub fn unreal_game_version_falls_back_to_active_patch_test() {
  riot_match.extract_patch_from_version("TFT Unreal Version ?.?.?.?")
  |> should.equal(domain.set19_active_patch)
  riot_match.extract_patch_from_version("Version 19.2.100.1 (Jan 05 2027)")
  |> should.equal("19.2")
  // A League client major is never a Set 19 patch.
  riot_match.extract_patch_from_version("Version 26.1.100.1 (Jan 05 2027)")
  |> should.equal(domain.set19_active_patch)
}

pub fn live_units_resolve_to_catalog_ids_test() {
  let #(_, payload) = live_payload()
  let catalog =
    unit_intel.all_set19_units()
    |> list.map(fn(u) { u.unit_id })
  payload.participants
  |> list.flat_map(fn(p) { p.units })
  |> list.each(fn(u) {
    case list.contains(catalog, u.character_id) {
      True -> Nil
      False -> panic as { "unit not in catalog: " <> u.character_id }
    }
  })
}

pub fn live_items_resolve_to_catalog_ids_test() {
  let #(_, payload) = live_payload()
  let catalog =
    set19_catalog.all_set19_items()
    |> list.map(fn(i) { i.api_name })
  payload.participants
  |> list.flat_map(fn(p) { p.units })
  |> list.flat_map(fn(u) { u.item_names })
  |> list.each(fn(item) {
    case list.contains(catalog, item) {
      True -> Nil
      False -> panic as { "item not in catalog: " <> item }
    }
  })
}

pub fn live_traits_use_internal_prefix_test() {
  let #(_, payload) = live_payload()
  payload.participants
  |> list.flat_map(fn(p) { p.traits })
  |> list.each(fn(t) { string.starts_with(t.name, "TFT19_") |> should.be_true })
}

pub fn live_units_carry_no_position_test() {
  let #(_, payload) = live_payload()
  payload.participants
  |> list.flat_map(fn(p) { p.units })
  |> list.all(fn(u) { u.position == None })
  |> should.be_true
}

pub fn live_payload_ingests_normalized_ids_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let #(_, payload) = live_payload()
  let assert Ok(added) =
    riot_match.ingest_public_match(conn, payload, fn(_) { domain.AllRanks })
  added |> should.equal(8)
  let assert Ok([raw_count]) =
    sqlight.query(
      "SELECT COUNT(*) FROM match_units WHERE unit_id LIKE 'DA\\_%' ESCAPE '\\'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  raw_count |> should.equal(0)
  let assert Ok([telemetry]) =
    sqlight.query(
      "SELECT COUNT(*) FROM matches WHERE gold_left IS NOT NULL AND last_round IS NOT NULL AND level IS NOT NULL AND time_eliminated IS NOT NULL",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  telemetry |> should.equal(8)
}

// T-096: only the seed player gets the seed tier; the rest of the lobby is
// stored as unknown rank (0), so rank-floored queries leave them out.
pub fn only_seed_players_get_the_seed_rank_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let #(_, payload) = live_payload()
  let rank_of = fn(puuid) {
    case puuid {
      "live_puuid_1" -> domain.Challenger
      _ -> domain.AllRanks
    }
  }
  let assert Ok(8) = riot_match.ingest_public_match(conn, payload, rank_of)
  let assert Ok([challengers]) =
    sqlight.query(
      "SELECT COUNT(*) FROM matches WHERE rank_tier = ?",
      on: conn,
      with: [sqlight.int(domain.rank_tier_to_int(domain.Challenger))],
      expecting: decode.at([0], decode.int),
    )
  challengers |> should.equal(1)
}

// T-101: reconcile the local player's newest match from Riot (fetcher
// injected so the test stays offline). A second run reconciles nothing.
pub fn reconcile_latest_is_idempotent_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(bits) = read_file("test/fixtures/riot_v1_live_set19.json")
  let assert Ok(raw) = bit_array.to_string(bits)
  let pick =
    domain.StagedAugmentPick(
      session_id: "sess_latest",
      stage: domain.Stage21,
      picked_augment_id: "tft19_augment_itemgrabbag",
      offered_augment_ids: ["tft19_augment_itemgrabbag"],
      captured_at_unix: 1_796_268_972 - 1200,
    )
  let assert Ok(_) = augment_store.stage_pick(conn, "live_puuid_1", pick)
  let fetch = fn(_puuid) { Ok(raw) }
  riot_match.reconcile_latest(conn, "live_puuid_1", fetch)
  |> should.equal(Ok(1))
  riot_match.reconcile_latest(conn, "live_puuid_1", fetch)
  |> should.equal(Ok(0))
  riot_match.reconcile_latest(conn, "live_puuid_1", fn(_) { Error("no match") })
  |> should.equal(Error("no match"))
}
