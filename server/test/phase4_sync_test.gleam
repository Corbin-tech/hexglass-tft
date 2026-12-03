import db/duckdb_adapter.{DuckDbBackend, SqliteBackend}
import db/explorer_sql
import db/migrate
import gleam/option.{None, Some}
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

  let anon_hash = group_sync.anonymize_puuid("raw-secret-puuid", "study-salt")
  should.be_false(anon_hash == "raw-secret-puuid")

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
  let assert Ok(1) = group_sync.import_ndjson(conn, bundle)

  // Second import of identical bundle deduplicates cleanly (0 new inserts)
  let assert Ok(0) = group_sync.import_ndjson(conn, bundle)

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
