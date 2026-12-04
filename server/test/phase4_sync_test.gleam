import db/duckdb_adapter.{DuckDbBackend, SqliteBackend}
import db/explorer_sql
import db/group_store
import db/migrate
import gleam/dynamic/decode
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByAugment, ByCarryTrio, ExplorerQuery, GroupSynced, HasUnit,
  IntBounds, SortByDelta,
}
import sqlight
import sync/group_sync.{AnonymizedMatch, SyncedAugment, SyncedTrait, SyncedUnit}

pub fn group_sync_ndjson_roundtrip_and_deduplication_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) = group_store.join_active_profile(conn, "g1", 1, 0)

  let anon_hash = group_sync.anonymize_puuid("raw-secret-puuid", "study-salt")
  should.be_false(anon_hash == "raw-secret-puuid")
  // 128-bit HMAC-SHA256 hex tag ("grp_" + 32 hex chars) instead of 31-bit hash
  should.equal(string.length(anon_hash), 36)
  should.be_true(string.starts_with(anon_hash, "grp_"))
  should.be_false(
    anon_hash == group_sync.anonymize_puuid("raw-secret-puuid", "other-salt"),
  )

  let bundle =
    group_sync.export_ndjson([
      AnonymizedMatch(
        match_id: "NA1_GRP_1",
        anon_player_hash: anon_hash,
        patch: "18.7",
        rank_tier: 3,
        placement: 1,
        played_at: 1_795_720_000,
        units: [
          SyncedUnit("ahri", 2, ["shojin", "rabadons", "nashors"]),
          SyncedUnit("ahri", 1, ["bt"]),
        ],
        traits: [SyncedTrait("arcanist", 4)],
        augments: [
          SyncedAugment("2-1", "pandoras", True),
          SyncedAugment("2-1", "cursed_crown", False),
        ],
      ),
    ])

  // First import inserts 1 match
  let assert Ok(1) =
    group_sync.import_ndjson_for_group(conn, bundle, Some("g1"))

  // Second import of identical bundle deduplicates cleanly (0 new inserts)
  let assert Ok(0) =
    group_sync.import_ndjson_for_group(conn, bundle, Some("g1"))

  // Explorer query on GroupSynced scope reads the imported augment stats
  let query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: AllRanks,
      scope: GroupSynced,
      filters: [],
      pivot: ByAugment,
      min_sample: 1,
      sort_by: SortByDelta,
    )

  let sqlite_compiled = explorer_sql.compile(query)
  let duckdb_compiled = duckdb_adapter.compile_for_duckdb(query)
  duckdb_adapter.has_query_parity(sqlite_compiled, duckdb_compiled)
  |> should.be_true

  let assert Ok(sqlite_resp) =
    duckdb_adapter.execute(SqliteBackend(conn), query)
  let assert Ok(duckdb_resp) =
    duckdb_adapter.execute(DuckDbBackend(conn), query)
  sqlite_resp |> should.equal(duckdb_resp)
  sqlite_resp.baseline_games |> should.equal(1)

  let two = IntBounds(Some(2), Some(2))
  let assert Ok(builds) =
    explorer_sql.execute(
      conn,
      ExplorerQuery(
        ..query,
        filters: [
          HasUnit("ahri", two, IntBounds(None, None), [], ["bt"]),
        ],
        pivot: ByCarryTrio("ahri"),
      ),
    )
  let assert [trio] = builds.rows
  trio.entity_id |> should.equal("nashors+rabadons+shojin")
}

pub fn group_sync_import_rolls_back_a_failed_board_and_can_retry_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) = group_store.join_active_profile(conn, "g1", 1, 0)
  let bundle =
    group_sync.export_ndjson([
      AnonymizedMatch(
        "NA1_GRP_2",
        "grp_test",
        "19.1",
        0,
        4,
        100,
        [SyncedUnit("ezreal", 2, ["ie", "shojin"])],
        [],
        [],
      ),
    ])
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_item BEFORE INSERT ON match_unit_items
       WHEN NEW.slot_idx = 1 BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      conn,
    )
  let counts = fn() {
    sqlight.query(
      "SELECT COUNT(*) FROM matches
       UNION ALL SELECT COUNT(*) FROM match_units
       UNION ALL SELECT COUNT(*) FROM match_unit_items",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  }
  let assert Error(_) =
    group_sync.import_ndjson_for_group(conn, bundle, Some("g1"))
  counts() |> should.equal(Ok([0, 0, 0]))
  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER reject_item", conn)
  group_sync.import_ndjson_for_group(conn, bundle, Some("g1"))
  |> should.equal(Ok(1))
  group_sync.import_ndjson_for_group(conn, bundle, Some("g1"))
  |> should.equal(Ok(0))
  counts() |> should.equal(Ok([1, 1, 2]))
}
