import db/explorer_sql
import db/migrate
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByAugment, ByCarryTrio, ExcludeUnit, ExplorerQuery, HasUnit,
  IntBounds, LocalPersonal, MasterPlus, SortByDelta,
}
import sqlight

fn seed_memory_db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    sqlight.exec(
      "
      INSERT INTO matches VALUES
        ('M1', 'p1', '18.7', 3, 1, 'local_personal', 100),
        ('M2', 'p1', '18.7', 3, 2, 'local_personal', 200),
        ('M3', 'p1', '18.7', 3, 6, 'local_personal', 300),
        ('M4', 'p1', '18.6', 3, 8, 'local_personal', 50);

      INSERT INTO match_units VALUES
        ('M1', 'p1', 'ahri', 2, 3),
        ('M2', 'p1', 'ahri', 2, 3),
        ('M3', 'p1', 'ahri', 1, 2),
        ('M3', 'p1', 'lux',  2, 1),
        ('M4', 'p1', 'ahri', 2, 3);

      INSERT INTO match_unit_items VALUES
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
