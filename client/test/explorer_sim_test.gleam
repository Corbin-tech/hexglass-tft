import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByUnit, ExcludeItem, ExplorerQuery, ExplorerResponse, HasAugment,
  HasUnit, IntBounds, PublicRiotApi, SavedBookmark, SortByAvgPlace, SortByDelta,
  StatBucket,
}
import hexglass_client.{ExplorerLoaded, LoadBookmark}
import lustre/dev/query
import lustre/dev/simulate

pub fn dsl_submit_renders_pills_and_backspace_pops_last_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))
  let dsl_form = query.element(matching: query.test_id("dsl-form"))

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(on: dsl_input, value: "+ahri:2+ !item:bt")
    |> simulate.submit(on: dsl_form, fields: [])

  let model = simulate.model(sim)
  model.query.filters
  |> should.equal([
    HasUnit("ahri", IntBounds(Some(2), None), IntBounds(None, None), [], []),
    ExcludeItem("bt"),
  ])

  let view = simulate.view(sim)
  query.has(in: view, matching: query.class("hg-pill--exclude"))
  |> should.be_true

  // Backspace on empty input pops the last filter pill
  let popped =
    sim
    |> simulate.event(on: dsl_input, name: "keydown", data: [
      #("key", json.string("Backspace")),
    ])

  list.length(simulate.model(popped).query.filters)
  |> should.equal(1)
}

pub fn pivot_scope_drilldown_and_low_sample_test() {
  let sample_resp =
    ExplorerResponse(
      baseline_games: 120,
      baseline_avg_place: 4.1,
      baseline_top4_rate: 58.3,
      baseline_win_rate: 16.6,
      rows: [
        StatBucket(
          "pandoras",
          "Pandora's Items",
          18,
          3.5,
          -0.6,
          3.85,
          72.2,
          22.2,
          15.0,
        ),
        StatBucket(
          "healing_orbs",
          "Healing Orbs II",
          64,
          4.2,
          0.1,
          4.18,
          51.5,
          12.5,
          53.3,
        ),
      ],
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("scope-public")),
    )
    |> simulate.message(ExplorerLoaded(Ok(sample_resp)))

  simulate.model(sim).query.scope |> should.equal(PublicRiotApi)

  // Low-sample row (n=18 < 50) carries hg-row--low-sample
  let low_row =
    query.element(
      matching: query.test_id("row-pandoras")
      |> query.and(query.class("hg-row--low-sample")),
    )
  query.find(in: simulate.view(sim), matching: low_row)
  |> should.be_ok

  // High-sample row (n=64 >= 50) does NOT carry hg-row--low-sample
  let high_row_low_cls =
    query.element(
      matching: query.test_id("row-healing_orbs")
      |> query.and(query.class("hg-row--low-sample")),
    )
  query.find(in: simulate.view(sim), matching: high_row_low_cls)
  |> should.be_error

  // Clicking a row drills down by appending a filter pill
  let drilled =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("row-pandoras")),
    )

  simulate.model(drilled).query.filters
  |> should.equal([HasAugment("pandoras", None)])
}

pub fn bookmark_save_and_follow_live_patch_test() {
  let label_input =
    query.element(matching: query.test_id("bookmark-label-input"))
  let bm_form = query.element(matching: query.test_id("bookmark-form"))

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(on: label_input, value: "Ahri Flex")
    |> simulate.submit(on: bm_form, fields: [])

  list.length(simulate.model(sim).bookmarks)
  |> should.equal(1)

  // Loading a follow_live_patch bookmark strips its saved patch to None
  let pinned_query =
    ExplorerQuery(
      patch: Some("18.6"),
      rank_floor: AllRanks,
      scope: PublicRiotApi,
      filters: [],
      pivot: ByUnit,
      min_sample: 5,
      sort_by: SortByDelta,
    )
  let live_bm = SavedBookmark("bm_live", "Live Patch Units", True, pinned_query)

  let loaded =
    sim
    |> simulate.message(LoadBookmark(live_bm))

  simulate.model(loaded).query.patch |> should.equal(None)
  simulate.model(loaded).query.pivot |> should.equal(ByUnit)
  simulate.model(loaded).query.sort_by |> should.equal(SortByDelta)
}

pub fn sort_column_reorders_rows_test() {
  let sample_resp =
    ExplorerResponse(100, 4.2, 55.0, 14.0, [
      StatBucket("a", "A", 60, 4.1, 0.2, 4.1, 52.0, 10.0, 60.0),
      StatBucket("b", "B", 60, 3.9, -0.3, 3.9, 62.0, 18.0, 60.0),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Ok(sample_resp)))

  simulate.model(sim).query.sort_by |> should.equal(SortByAvgPlace)
  let assert [first, _] = simulate.model(sim).response.rows
  first.entity_id |> should.equal("b")
}

pub fn guided_filter_picker_and_quick_controls_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("toggle-filter-picker-btn")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("picker-search-input")),
      value: "ahri",
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("picker-unit-2star-TFT19_Ahri")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("rank-diamond")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("min-sample-20")),
    )

  let model = simulate.model(sim)
  model.query.rank_floor |> should.equal(domain.DiamondPlus)
  model.query.min_sample |> should.equal(20)
  model.query.filters
  |> should.equal([
    HasUnit(
      "TFT19_Ahri",
      IntBounds(Some(2), None),
      IntBounds(None, None),
      [],
      [],
    ),
  ])

  let cleared =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("clear-filters-btn")),
    )
  simulate.model(cleared).query.filters |> should.equal([])
}
