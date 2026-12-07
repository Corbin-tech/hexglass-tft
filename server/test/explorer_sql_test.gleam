import db/explorer_sql
import db/local_profile
import db/migrate
import db/player_profile_sql
import gleam/float
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByAugment, ByCarryTrio, ByItem, ByTrait, ByUnit, ExcludeUnit,
  ExplorerQuery, HasItem, HasUnit, IntBounds, LocalPersonal, MasterPlus,
  SortByAvgPlace, SortByDelta,
}
import hexglass/query_parser
import hexglass/stats
import ingest/riot_match.{RiotMatchPayload, RiotUnit}
import sqlight

fn ingest_ezreal_copies(
  conn: sqlight.Connection,
  match_id: String,
  placement: Int,
  first: List(String),
  second: List(String),
) -> Nil {
  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      conn,
      RiotMatchPayload(match_id, "19.1", 100, 1100, [
        riot_match.RiotParticipant(
          "p1",
          placement,
          [
            RiotUnit("ezreal", 2, first, None),
            RiotUnit("ezreal", 1, second, None),
          ],
          [],
          riot_match.unknown_participant_stats(),
        ),
      ]),
      "p1",
      AllRanks,
      LocalPersonal,
    )
  Nil
}

pub fn explorer_holders_count_each_unit_once_per_item_holding_board_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let insert = fn(id, placement, units) {
    let assert Ok(0) =
      riot_match.ingest_and_reconcile(
        conn,
        RiotMatchPayload(id, "19.1", 100, 1100, [
          riot_match.RiotParticipant(
            "p1",
            placement,
            units,
            [],
            riot_match.unknown_participant_stats(),
          ),
        ]),
        "p1",
        AllRanks,
        LocalPersonal,
      )
    Nil
  }
  let unit = fn(id, items) { RiotUnit(id, 1, items, None) }
  insert("win", 1, [
    unit("ezreal", ["shojin", "shojin"]),
    unit("ezreal", ["shojin"]),
    unit("ahri", ["shojin"]),
    unit("jinx", ["ie"]),
  ])
  insert("loss", 7, [unit("ezreal", ["ie"]), unit("ahri", ["shojin"])])
  insert("outside", 4, [unit("ezreal", ["ie"])])
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      [HasItem("SHOJIN", None)],
      domain.ByHolder("SHOJIN"),
      1,
      SortByDelta,
    )
  let assert Ok(response) = explorer_sql.execute(conn, query)
  response.baseline_games |> should.equal(2)
  response.baseline_avg_place |> should.equal(4.0)
  response.rows
  |> list.map(fn(row) {
    #(row.entity_id, row.sample_size, row.pick_rate, row.avg_place, row.delta)
  })
  |> should.equal([
    #("ezreal", 1, 50.0, 1.0, -3.0),
    #("ahri", 2, 100.0, 4.0, 0.0),
  ])
  let assert Ok(empty) =
    explorer_sql.execute(conn, ExplorerQuery(..query, min_sample: 3))
  empty.rows |> should.equal([])
  empty.baseline_games |> should.equal(2)
  empty.baseline_avg_place |> should.equal(4.0)
  let assert Ok(mismatched) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, pivot: domain.ByHolder("ie")),
    )
  mismatched.rows |> should.equal([])
  mismatched.baseline_games |> should.equal(2)
}

pub fn explorer_holders_match_the_cohort_of_a_holder_drill_down_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "split", 7, ["ie"], ["shojin"])
  ingest_ezreal_copies(conn, "matched", 1, ["ie", "shojin"], [])
  let filters = query_parser.parse_tokens("item:shojin +ezreal:2[ie]")
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      filters,
      domain.ByHolder("shojin"),
      1,
      SortByDelta,
    )
  let assert Ok(holders) = explorer_sql.execute(conn, query)
  holders.baseline_games |> should.equal(2)
  let assert [ezreal] = holders.rows
  ezreal.entity_id |> should.equal("ezreal")
  ezreal.sample_size |> should.equal(1)
  ezreal.pick_rate |> should.equal(50.0)
  let assert Ok(drilled) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        ..query,
        filters: [HasItem("shojin", Some("ezreal")), ..filters],
        pivot: ByItem,
      ),
    )
  ezreal.sample_size |> should.equal(drilled.baseline_games)
  ezreal.avg_place |> should.equal(drilled.baseline_avg_place)
}

pub fn explorer_item_count_bounds_count_only_equippable_items_on_one_copy_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let token = "TFT_Consumable_Radiant"
  ingest_ezreal_copies(conn, "two", 7, ["ie", "bt", token], ["shojin"])
  ingest_ezreal_copies(conn, "three", 1, ["ie", "ie", "bt", token], [])
  ingest_ezreal_copies(conn, "four", 4, ["ie", "bt", "shojin", "guinsoo"], [])
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      [],
      ByItem,
      1,
      SortByDelta,
    )
  let count_matches = fn(dsl) {
    let filters = query_parser.parse_tokens(dsl)
    let assert Ok(response) =
      explorer_sql.execute(conn, ExplorerQuery(..query, filters:))
    #(response.baseline_games, response.baseline_avg_place)
  }
  count_matches("+ezreal[]#3") |> should.equal(#(1, 1.0))
  count_matches("+ezreal[]#2-3") |> should.equal(#(2, 4.0))
}

pub fn explorer_empty_holder_items_keep_filtered_baseline_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "win", 1, [], ["ie"])
  ingest_ezreal_copies(conn, "loss", 7, [], ["shojin"])
  let two_stars = IntBounds(Some(2), Some(2))
  let query =
    ExplorerQuery(
      patch: Some("19.1"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [HasUnit("ezreal", two_stars, IntBounds(None, None), [], [])],
      pivot: ByItem,
      min_sample: 1,
      sort_by: SortByDelta,
    )
  let assert Ok(response) = explorer_sql.execute(conn, query)
  response.baseline_games |> should.equal(2)
  response.baseline_avg_place |> should.equal(4.0)
  response.baseline_top4_rate |> should.equal(50.0)
  response.baseline_win_rate |> should.equal(50.0)
  response.rows |> should.equal([])
}

pub fn holder_item_filter_requires_the_qualifying_unit_copy_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "split", 7, ["ie", "bt"], ["shojin"])
  ingest_ezreal_copies(conn, "matching", 2, ["ie", "shojin"], ["bt"])
  ingest_ezreal_copies(conn, "excluded", 4, ["ie", "shojin", "guinsoo"], [])
  let unit =
    HasUnit(
      "ezreal",
      IntBounds(Some(2), Some(2)),
      IntBounds(Some(2), Some(3)),
      ["ie"],
      ["guinsoo"],
    )
  let query =
    ExplorerQuery(
      patch: Some("19.1"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [unit, HasItem("SHOJIN", Some("EZREAL"))],
      pivot: ByItem,
      min_sample: 1,
      sort_by: SortByDelta,
    )
  let assert Ok(drilled) = explorer_sql.execute(conn, query)
  drilled.baseline_games |> should.equal(1)
  drilled.baseline_avg_place |> should.equal(2.0)
  drilled.rows
  |> list.map(fn(row) { row.entity_id })
  |> list.sort(string.compare)
  |> should.equal(["ie", "shojin"])

  let assert Ok(removed) =
    explorer_sql.execute(conn, ExplorerQuery(..query, filters: [unit]))
  removed.baseline_games |> should.equal(2)
  let assert Ok(empty) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        unit,
        HasItem("shojin", Some("ezreal")),
        HasItem("bt", Some("ezreal")),
      ]),
    )
  empty.baseline_games |> should.equal(0)
  empty.rows |> should.equal([])
}

pub fn item_families_and_clean_sample_match_the_correct_scope_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let radiant = "TFT5_Item_SpearOfShojinRadiant"
  let artifact = "TFT4_Item_OrnnMuramana"
  ingest_ezreal_copies(conn, "clean-holder", 1, ["ie", "bt", "shojin"], [
    radiant,
  ])
  ingest_ezreal_copies(conn, "radiant-holder", 2, ["ie", "bt", radiant], [
    artifact,
  ])
  ingest_ezreal_copies(
    conn,
    "short-holder",
    3,
    ["shojin", "TFT_Consumable_Radiant"],
    ["TFT_Item_Chalice"],
  )
  ingest_ezreal_copies(conn, "artifact-holder", 6, ["ie", artifact], [])
  let run = fn(dsl) {
    let #(filters, errors) = query_parser.parse_tokens_strict(dsl)
    errors |> should.equal([])
    let assert Ok(response) =
      explorer_sql.execute(
        conn,
        ExplorerQuery(
          None,
          AllRanks,
          LocalPersonal,
          filters,
          ByItem,
          1,
          SortByDelta,
        ),
      )
    #(response.baseline_games, response.baseline_avg_place)
  }
  run("family:ornn") |> should.equal(#(2, 4.0))
  run("-radiant") |> should.equal(#(2, 4.5))
  run("+ezreal:2[family:radiant]") |> should.equal(#(1, 2.0))
  run("+ezreal:2[-radiant]#3") |> should.equal(#(1, 1.0))
  run("+ezreal:2 clean:sample@ezreal") |> should.equal(#(1, 1.0))
  run("clean:sample") |> should.equal(#(1, 3.0))
  run("family:support") |> should.equal(#(1, 3.0))
  run("+ezreal:2[family:support]") |> should.equal(#(0, 4.5))
}

pub fn clean_sample_counts_only_equippable_items_on_the_same_copy_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let token = "TFT_Consumable_Radiant"
  ingest_ezreal_copies(conn, "short", 7, ["ie", "bt", token], ["shojin"])
  ingest_ezreal_copies(conn, "clean", 1, ["ie", "bt", "shojin"], ["ie"])
  ingest_ezreal_copies(
    conn,
    "clean-with-token",
    3,
    ["ie", "bt", "shojin", token],
    [],
  )
  list.each(["clean:sample@ezreal", "+ezreal:2 clean:sample@ezreal"], fn(dsl) {
    let #(filters, errors) = query_parser.parse_tokens_strict(dsl)
    errors |> should.equal([])
    let assert Ok(response) =
      explorer_sql.execute(
        conn,
        ExplorerQuery(
          None,
          AllRanks,
          LocalPersonal,
          filters,
          ByItem,
          1,
          SortByDelta,
        ),
      )
    response.baseline_games |> should.equal(2)
    response.baseline_avg_place |> should.equal(2.0)
  })
}

pub fn holder_items_stay_bound_with_teammate_and_repeated_holder_filters_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "split", 7, ["ie"], ["shojin"])
  ingest_ezreal_copies(conn, "one", 4, ["shojin"], ["ie"])
  ingest_ezreal_copies(conn, "both", 2, ["shojin"], ["shojin"])
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx)
       SELECT match_id, puuid, 'jinx', 1, 0, 2 FROM matches",
      conn,
    )
  let unbounded = IntBounds(None, None)
  let ezreal = fn(stars) {
    HasUnit("ezreal", IntBounds(Some(stars), Some(stars)), unbounded, [], [])
  }
  let filters = [
    ezreal(2),
    HasUnit("jinx", unbounded, unbounded, [], []),
    HasItem("SHOJIN", Some("EZREAL")),
  ]
  let query =
    ExplorerQuery(
      patch: Some("19.1"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters:,
      pivot: ByItem,
      min_sample: 1,
      sort_by: SortByDelta,
    )

  let assert Ok(with_teammate) = explorer_sql.execute(conn, query)
  with_teammate.baseline_games |> should.equal(2)
  with_teammate.baseline_avg_place |> should.equal(3.0)

  let assert Ok(with_both_holders) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [ezreal(1), ..filters]),
    )
  with_both_holders.baseline_games |> should.equal(1)
  with_both_holders.baseline_avg_place |> should.equal(2.0)
}

pub fn explorer_constraints_require_one_unit_copy_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "split", 4, ["ie", "ie"], ["shojin"])
  ingest_ezreal_copies(conn, "split", 4, ["ie", "ie"], ["shojin"])
  let unbounded = IntBounds(None, None)
  let two = IntBounds(Some(2), Some(2))
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      [],
      ByItem,
      1,
      SortByDelta,
    )
  let assert Ok(split) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        HasUnit("ezreal", unbounded, unbounded, ["ie", "ie", "shojin"], []),
      ]),
    )
  split.baseline_games |> should.equal(0)
  split.rows |> should.equal([])

  let assert Ok(wrong_stars) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        HasUnit("ezreal", two, two, ["shojin"], []),
      ]),
    )
  wrong_stars.baseline_games |> should.equal(0)

  let assert Ok(bound) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        HasUnit("ezreal", two, two, ["ie", "ie"], ["shojin"]),
      ]),
    )
  bound.baseline_games |> should.equal(1)
  let assert [item] = bound.rows
  item.entity_id |> should.equal("ie")
  item.sample_size |> should.equal(1)

  let assert Ok(bound_by_stars) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        HasUnit("ezreal", two, unbounded, [], []),
      ]),
    )
  let assert [item] = bound_by_stars.rows
  item.entity_id |> should.equal("ie")

  // T-130: local rows show only for a connected (verified) account.
  let assert Ok(Nil) =
    local_profile.set(
      conn,
      local_profile.LocalProfile("p1", "Player", "NA", "NA1"),
      1,
    )
  let assert Ok(profile) =
    player_profile_sql.fetch_player_profile(
      conn,
      "Player#NA",
      "NA1",
      fn(_, _, _) { Ok("p1") },
      fn(_, _) { Error(Nil) },
    )
  let assert [board] = profile.matches
  let assert [two_star, one_star] = board.units
  list.length(two_star.items) |> should.equal(2)
  list.length(one_star.items) |> should.equal(1)
}

pub fn explorer_builds_rank_only_equippable_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let token = "TFT_Consumable_Radiant"
  ingest_ezreal_copies(conn, "two", 7, ["ie", "bt", token], ["shojin"])
  ingest_ezreal_copies(conn, "three", 1, ["ie", "ie", "bt", token], [])
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      query_parser.parse_tokens("+ezreal"),
      ByCarryTrio("ezreal"),
      1,
      SortByDelta,
    )
  let assert Ok(response) = explorer_sql.execute(conn, query)
  response.baseline_games |> should.equal(2)
  let assert [trio] = response.rows
  trio.entity_id |> should.equal("bt+ie+ie")
  trio.sample_size |> should.equal(1)
  trio.avg_place |> should.equal(1.0)
}

pub fn explorer_builds_keep_same_champion_copies_separate_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  ingest_ezreal_copies(conn, "split", 8, ["ie", "ie"], ["shojin"])
  ingest_ezreal_copies(conn, "full", 2, ["ie", "ie", "bt"], [
    "shojin", "nashors", "rabadons",
  ])
  ingest_ezreal_copies(conn, "identical", 6, ["ie", "ie", "bt"], [
    "ie", "ie", "bt",
  ])
  let unbounded = IntBounds(None, None)
  let query =
    ExplorerQuery(
      Some("19.1"),
      AllRanks,
      LocalPersonal,
      [HasUnit("ezreal", unbounded, unbounded, [], [])],
      ByCarryTrio("ezreal"),
      1,
      SortByDelta,
    )
  let assert Ok(resp) = explorer_sql.execute(conn, query)
  resp.baseline_games |> should.equal(3)
  list.length(resp.rows) |> should.equal(2)
  let assert Ok(ie) =
    list.find(resp.rows, fn(row) { row.entity_id == "bt+ie+ie" })
  ie.sample_size |> should.equal(2)
  ie.avg_place |> should.equal(4.0)
  let assert Ok(ap) =
    list.find(resp.rows, fn(row) { row.entity_id == "nashors+rabadons+shojin" })
  ap.sample_size |> should.equal(1)

  let two = IntBounds(Some(2), Some(2))
  let assert Ok(two_star) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(..query, filters: [
        HasUnit("ezreal", two, unbounded, [], []),
      ]),
    )
  let assert [build] = two_star.rows
  build.entity_id |> should.equal("bt+ie+ie")
}

fn seed_memory_db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id) VALUES
        ('M1', 'p1', '18.7', 3, 1, 'local_personal', 100, 1100),
        ('M2', 'p1', '18.7', 3, 2, 'local_personal', 200, 1100),
        ('M3', 'p1', '18.7', 3, 6, 'local_personal', 300, 1090),
        ('M4', 'p1', '18.6', 3, 8, 'local_personal', 50, 1160);

      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
        ('M1', 'p1', 'ahri', 2, 3),
        ('M2', 'p1', 'ahri', 2, 3),
        ('M3', 'p1', 'ahri', 1, 2),
        ('M3', 'p1', 'lux',  2, 1),
        ('M4', 'p1', 'ahri', 2, 3);

      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('M1', 'p1', 'ahri', 'shojin', 0),
        ('M1', 'p1', 'ahri', 'rabadons', 1),
        ('M1', 'p1', 'ahri', 'nashors', 2),
        ('M2', 'p1', 'ahri', 'nashors', 0),
        ('M2', 'p1', 'ahri', 'shojin', 1),
        ('M2', 'p1', 'ahri', 'rabadons', 2),
        ('M3', 'p1', 'ahri', 'bt', 0),
        ('M3', 'p1', 'ahri', 'shojin', 1);

      INSERT INTO match_augments VALUES
        ('M1', 'p1', '2-1', 'pandoras', 1),
        ('M1', 'p1', '2-1', 'cursed_crown', 0),
        ('M2', 'p1', '2-1', 'pandoras', 1),
        ('M3', 'p1', '2-1', 'cursed_crown', 1);
      ",
      conn,
    )
  conn
}

pub fn explorer_by_augment_respects_patch_and_was_picked_test() {
  let conn = seed_memory_db()
  let query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: MasterPlus,
      scope: LocalPersonal,
      filters: [],
      pivot: ByAugment,
      min_sample: 1,
      sort_by: SortByDelta,
    )

  let assert Ok(resp) = explorer_sql.execute(conn, query)
  resp.baseline_games |> should.equal(3)
  resp.baseline_avg_place |> should.equal(3.0)

  let assert [first, second] = resp.rows
  first.entity_id |> should.equal("pandoras")
  first.sample_size |> should.equal(2)
  first.avg_place |> should.equal(1.5)
  first.delta |> should.equal(-1.5)

  second.entity_id |> should.equal("cursed_crown")
  second.sample_size |> should.equal(1)
  second.avg_place |> should.equal(6.0)
}

pub fn explorer_by_carry_trio_with_unit_bounds_and_exclusions_test() {
  let conn = seed_memory_db()
  let query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [
        HasUnit(
          "ahri",
          IntBounds(Some(2), None),
          IntBounds(Some(3), Some(3)),
          ["shojin"],
          ["bt"],
        ),
        ExcludeUnit("lux"),
      ],
      pivot: ByCarryTrio("ahri"),
      min_sample: 1,
      sort_by: SortByDelta,
    )

  let assert Ok(resp) = explorer_sql.execute(conn, query)
  resp.baseline_games |> should.equal(2)
  list.length(resp.rows) |> should.equal(1)

  let assert [trio] = resp.rows
  trio.entity_id |> should.equal("nashors+rabadons+shojin")
  trio.sample_size |> should.equal(2)
  trio.avg_place |> should.equal(1.5)
}

pub fn explorer_build_filter_requires_duplicate_items_on_the_holder_test() {
  let conn = seed_memory_db()
  let assert Ok(Nil) =
    sqlight.exec(
      "UPDATE match_unit_items SET item_id = 'shojin'
       WHERE match_id = 'M1' AND unit_id = 'ahri' AND item_id = 'rabadons';
       UPDATE match_units SET item_count = 3 WHERE match_id = 'M3' AND unit_id = 'ahri';
       INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
         ('M3', 'p1', 'ahri', 'nashors', 2),
         ('M3', 'p1', 'lux', 'shojin', 0);",
      conn,
    )
  let query =
    ExplorerQuery(
      Some("18.7"),
      AllRanks,
      LocalPersonal,
      [
        HasUnit(
          "ahri",
          IntBounds(None, None),
          IntBounds(Some(3), Some(3)),
          ["shojin", "shojin", "nashors"],
          [],
        ),
      ],
      ByCarryTrio("ahri"),
      1,
      SortByDelta,
    )
  let assert Ok(resp) = explorer_sql.execute(conn, query)
  resp.baseline_games |> should.equal(1)
  let assert [trio] = resp.rows
  trio.entity_id |> should.equal("nashors+shojin+shojin")
  trio.sample_size |> should.equal(1)
}

pub fn explorer_item_pivot_is_holder_bound_only_for_one_positive_unit_test() {
  let conn = seed_memory_db()
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('M3', 'p1', 'lux', 'lux_only', 0),
        ('M3', 'p1', 'ahri', 'shojin', 2)",
      conn,
    )
  let query =
    ExplorerQuery(
      Some("18.7"),
      AllRanks,
      LocalPersonal,
      [],
      ByItem,
      1,
      SortByDelta,
    )
  let bounds = IntBounds(None, None)
  let ahri = HasUnit("ahri", bounds, bounds, [], [])
  let lux = HasUnit("lux", bounds, bounds, [], [])
  let assert Ok(bound) =
    explorer_sql.execute(conn, ExplorerQuery(..query, filters: [ahri]))
  bound.baseline_games |> should.equal(3)
  let assert Ok(shojin) =
    list.find(bound.rows, fn(row) { row.entity_id == "shojin" })
  shojin.sample_size |> should.equal(3)
  shojin.pick_rate |> should.equal(100.0)
  list.any(bound.rows, fn(row) { row.entity_id == "lux_only" })
  |> should.be_false

  let assert Ok(unbound) = explorer_sql.execute(conn, query)
  unbound.baseline_games |> should.equal(3)
  list.any(unbound.rows, fn(row) { row.entity_id == "lux_only" })
  |> should.be_true
  let assert Ok(multi) =
    explorer_sql.execute(conn, ExplorerQuery(..query, filters: [ahri, lux]))
  multi.baseline_games |> should.equal(1)
  list.any(multi.rows, fn(row) { row.entity_id == "lux_only" })
  |> should.be_true
  list.any(multi.rows, fn(row) { row.entity_id == "bt" }) |> should.be_true
}

pub fn explorer_board_wide_items_count_each_board_once_per_item_test() {
  let conn = seed_memory_db()
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES ('M3', 'p1', 'lux', 'shojin', 0)",
      conn,
    )
  let query =
    ExplorerQuery(
      Some("18.7"),
      AllRanks,
      LocalPersonal,
      [],
      ByItem,
      1,
      SortByDelta,
    )
  let assert Ok(resp) = explorer_sql.execute(conn, query)
  resp.baseline_games |> should.equal(3)
  let assert Ok(shojin) =
    list.find(resp.rows, fn(row) { row.entity_id == "shojin" })
  shojin.sample_size |> should.equal(3)
  shojin.pick_rate |> should.equal(100.0)
  shojin.avg_place |> should.equal(3.0)
}

/// Regression: ordering must use the Bayesian-shrunk estimate, not the raw
/// average, so a single-game outlier (raw avg 1.0) cannot outrank a solid
/// multi-game sample (raw avg 2.0) at the top of the table.
pub fn explorer_sort_is_not_skewed_by_low_sample_outliers_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES
        ('O1', 'p1', '19.1', 3, 1, 'local_personal', 100),
        ('S1', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S2', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S3', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S4', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S5', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S6', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('F1', 'p1', '19.1', 3, 8, 'local_personal', 100);

      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
        ('O1', 'p1', 'outlier', 1, 1),
        ('S1', 'p1', 'solid', 2, 2),
        ('S2', 'p1', 'solid', 2, 2),
        ('S3', 'p1', 'solid', 2, 2),
        ('S4', 'p1', 'solid', 2, 2),
        ('S5', 'p1', 'solid', 2, 2),
        ('S6', 'p1', 'solid', 2, 2),
        ('F1', 'p1', 'filler', 1, 1);
      ",
      conn,
    )

  let query =
    ExplorerQuery(
      patch: Some("19.1"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByUnit,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    )

  let assert Ok(resp) = explorer_sql.execute(conn, query)
  let assert [first, ..] = resp.rows
  // Raw ordering would put the 1-game 'outlier' (avg 1.0) on top;
  // the shrunk estimate ranks the 6-game 'solid' (avg 2.0) first.
  first.entity_id |> should.equal("solid")
  first.sample_size |> should.equal(6)
}

pub fn explorer_filters_by_game_mode_test() {
  let conn = seed_memory_db()
  let base_query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByUnit,
      min_sample: 1,
      sort_by: SortByDelta,
    )

  let assert Ok(ranked) =
    explorer_sql.execute_for_mode(conn, base_query, domain.RankedMode)
  ranked.baseline_games |> should.equal(2)

  // 95% CI + worst-case shrunk place flow through the payload
  // (Category 2 audit polish item 4). Ahri's two ranked placements (1, 2)
  // give sample variance 0.5 -> CI half-width ~0.98; worst case adds half
  // the CI on top of the shrunk estimate.
  let assert [ahri, ..] = ranked.rows
  ahri.sample_size |> should.equal(2)
  { ahri.ci95 >. 0.97 && ahri.ci95 <. 0.99 } |> should.be_true
  { ahri.worst_case >=. ahri.shrunk_place } |> should.be_true
  { ahri.worst_case <=. 8.0 } |> should.be_true

  let assert Ok(normal) =
    explorer_sql.execute_for_mode(conn, base_query, domain.NormalMode)
  normal.baseline_games |> should.equal(1)

  let assert Ok(double_up) =
    explorer_sql.execute_for_mode(
      conn,
      ExplorerQuery(..base_query, patch: None),
      domain.DoubleUpMode,
    )
  double_up.baseline_games |> should.equal(1)

  // T-154: a queue with no synced matches returns no rows (never invented).
  let assert Ok(hyper_roll) =
    explorer_sql.execute_for_mode(
      conn,
      ExplorerQuery(..base_query, patch: None),
      domain.HyperRollMode,
    )
  hyper_roll.baseline_games |> should.equal(0)
  hyper_roll.rows |> should.equal([])
}

pub fn explorer_by_item_catalog_and_by_trait_breakpoint_snapping_test() {
  let conn = seed_memory_db()
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
        ('M1', 'p1', 'TFT19_KDA', 4),
        ('M2', 'p1', 'TFT19_KDA', 4);
      ",
      conn,
    )

  let item_query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByItem,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    )
  let assert Ok(item_resp) = explorer_sql.execute(conn, item_query)
  { list.length(item_resp.rows) >= 120 } |> should.be_true

  let trait_query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByTrait,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    )
  let assert Ok(trait_resp) = explorer_sql.execute(conn, trait_query)
  list.any(trait_resp.rows, fn(r) { r.entity_id == "TFT19_KDA:3" })
  |> should.be_true
  list.any(trait_resp.rows, fn(r) { r.entity_id == "TFT19_KDA:4" })
  |> should.be_false
}

// T-113: the SQL sort and the shown shrunk value use one prior weight.
pub fn sort_prior_matches_shared_prior_weight_test() {
  let q =
    explorer_sql.compile(ExplorerQuery(
      patch: None,
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByUnit,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    ))
  let prior = float.to_string(stats.default_prior_weight)
  string.contains(q.sql, "b.base_avg * " <> prior) |> should.be_true
  string.contains(q.sql, "(" <> prior <> " + COUNT(*))") |> should.be_true
}

// T-110: ByAugment rows carry the curated display name, never the raw ID.
pub fn by_augment_rows_use_display_names_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
       VALUES ('M1', 'p', '19.1', 0, 2, 'local_personal', 1);
       INSERT INTO match_augments (match_id, puuid, stage, augment_id, was_picked)
       VALUES ('M1', 'p', '2-1', 'tft19_augment_spoilsofwari', 1);",
      conn,
    )
  let assert Ok(resp) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        patch: None,
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByAugment,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  let assert [row] = resp.rows
  row.entity_id |> should.equal("tft19_augment_spoilsofwari")
  row.display_name |> should.equal("Spoils of War I")
}

// UX-1 (b): lowercase DSL tokens match mixed-case ledger IDs.
pub fn explorer_case_insensitive_filter_matches_mixed_case_ids_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
      VALUES ('M1', 'p1', '19.1', 3, 1, 'local_personal', 100);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count)
      VALUES ('M1', 'p1', 'TFT19_Ahri', 2, 1);
      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx)
      VALUES ('M1', 'p1', 'TFT19_Ahri', 'TFT_Item_Bloodthirster', 0);
      ",
      conn,
    )

  let assert Ok(resp) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        patch: Some("19.1"),
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [
          HasUnit(
            "tft19_ahri",
            IntBounds(None, None),
            IntBounds(None, None),
            [],
            [],
          ),
        ],
        pivot: ByUnit,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  resp.baseline_games |> should.equal(1)
  let assert [row] = resp.rows
  row.entity_id |> should.equal("TFT19_Ahri")
}

// UX-1 (a): ByTrait pivot preserves shrunk ordering so a 1-game outlier
// cannot outrank a solid multi-game trait.
pub fn explorer_by_trait_sort_uses_shrunk_estimate_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES
        ('O1', 'p1', '19.1', 3, 1, 'local_personal', 100),
        ('S1', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S2', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S3', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S4', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S5', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('S6', 'p1', '19.1', 3, 2, 'local_personal', 100),
        ('F1', 'p1', '19.1', 3, 8, 'local_personal', 100);
      INSERT INTO match_traits (match_id, puuid, trait_id, tier_level) VALUES
        ('O1', 'p1', 'TFT19_Pentakill', 3),
        ('S1', 'p1', 'TFT19_KDA', 3),
        ('S2', 'p1', 'TFT19_KDA', 3),
        ('S3', 'p1', 'TFT19_KDA', 3),
        ('S4', 'p1', 'TFT19_KDA', 3),
        ('S5', 'p1', 'TFT19_KDA', 3),
        ('S6', 'p1', 'TFT19_KDA', 3),
        ('F1', 'p1', 'TFT19_Heartsteel', 3);
      ",
      conn,
    )

  let assert Ok(resp) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        patch: Some("19.1"),
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByTrait,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )
  let assert [first, ..] = resp.rows
  first.entity_id |> should.equal("TFT19_KDA:3")
}

pub fn explorer_by_item_excludes_placeholder_and_trait_items_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at)
      VALUES ('M1', 'p1', '19.1', 3, 2, 'local_personal', 100);
      INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
        ('M1', 'p1', 'TFT19_Ahri', 'TFT_Item_Bloodthirster', 0),
        ('M1', 'p1', 'TFT19_Ahri', 'TFT_Emblem_CHANGEME', 1),
        ('M1', 'p1', 'TFT19_Ahri', 'DA_Heavenscale19_DangerousItem', 2),
        ('M1', 'p1', 'TFT19_Ahri', 'DA_Heavenscale19_HeavenlyPrayer', 3),
        ('M1', 'p1', 'TFT19_Ahri', 'DA_Bard19_UniqueItem', 4);
      ",
      conn,
    )

  let assert Ok(resp) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        patch: Some("19.1"),
        rank_floor: AllRanks,
        scope: LocalPersonal,
        filters: [],
        pivot: ByItem,
        min_sample: 1,
        sort_by: SortByAvgPlace,
      ),
    )

  let ids = list.map(resp.rows, fn(r) { r.entity_id })
  list.contains(ids, "TFT_Item_Bloodthirster") |> should.be_true
  list.contains(ids, "TFT_Emblem_CHANGEME") |> should.be_false
  list.contains(ids, "DA_Heavenscale19_DangerousItem") |> should.be_false
  list.contains(ids, "DA_Heavenscale19_HeavenlyPrayer") |> should.be_false
  list.contains(ids, "DA_Bard19_UniqueItem") |> should.be_false
}
