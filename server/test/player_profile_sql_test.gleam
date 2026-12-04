//// T-090 / T-112: the profile belongs to the Riot ID that was asked for.

import db/migrate
import db/player_profile_sql
import gleam/list
import gleeunit/should
import sqlight

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('A1', 'puuid_a', '19.1', 0, 1, 'public_riot', 10),
              ('A2', 'puuid_a', '19.1', 0, 5, 'public_riot', 20),
              ('B1', 'puuid_b', '19.1', 0, 8, 'public_riot', 30);
       INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
       VALUES ('A1', 'puuid_a', 'TFT19_Ahri', 2, 2), ('B1', 'puuid_b', 'TFT19_Jinx', 3, 0);
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx)
       VALUES ('A1', 'puuid_a', 'TFT19_Ahri', 'TFT_Item_SpearOfShojin', 0),
              ('A1', 'puuid_a', 'TFT19_Ahri', 'TFT_Item_JeweledGauntlet', 1);
       INSERT INTO match_traits (match_id, puuid, trait_id, tier_level)
       VALUES ('A1', 'puuid_a', 'TFT19_KDA', 2);",
      conn,
    )
  conn
}

fn resolver(name, _tag, _region) {
  case name {
    "Alpha" -> Ok("puuid_a")
    "Bravo" -> Ok("puuid_b")
    _ -> Error(Nil)
  }
}

fn no_rank(_puuid, _region) {
  Error(Nil)
}

pub fn two_riot_ids_get_disjoint_profiles_test() {
  let conn = db()
  let assert Ok(a) =
    player_profile_sql.fetch_player_profile(
      conn,
      "Alpha#NA1",
      "NA1",
      resolver,
      no_rank,
    )
  let assert Ok(b) =
    player_profile_sql.fetch_player_profile(
      conn,
      "Bravo#NA1",
      "NA1",
      resolver,
      no_rank,
    )
  list.map(a.matches, fn(m) { m.match_id }) |> should.equal(["A2", "A1"])
  // T-154: rows carry their queue (the column defaults to ranked, 1100).
  list.map(a.matches, fn(m) { m.queue_id }) |> should.equal([1100, 1100])
  list.map(b.matches, fn(m) { m.match_id }) |> should.equal(["B1"])
  a.summary.games |> should.equal(2)
  a.summary.avg_place |> should.equal(3.0)
  // Units keep their item slot order after the batched join (T-112).
  let assert Ok(a1) = list.find(a.matches, fn(m) { m.match_id == "A1" })
  let assert [ahri] = a1.units
  ahri.items |> should.equal(["SpearOfShojin", "JeweledGauntlet"])
  let assert [_] = a1.traits
}

pub fn unknown_riot_id_is_empty_with_no_invented_rank_test() {
  let assert Ok(p) =
    player_profile_sql.fetch_player_profile(
      db(),
      "Nobody#EUW",
      "EUW1",
      resolver,
      no_rank,
    )
  p.summary.games |> should.equal(0)
  p.summary.rank_label |> should.equal("—")
  p.summary.lp |> should.equal(0)
  p.matches |> should.equal([])
}

pub fn rank_comes_only_from_the_rank_lookup_test() {
  let rank = fn(_puuid, _region) { Ok(#("DIAMOND II", 42)) }
  let assert Ok(p) =
    player_profile_sql.fetch_player_profile(
      db(),
      "Alpha#NA1",
      "NA1",
      resolver,
      rank,
    )
  p.summary.rank_label |> should.equal("DIAMOND II")
  p.summary.lp |> should.equal(42)
}
