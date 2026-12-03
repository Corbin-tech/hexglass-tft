import app/model.{ExplorerLoaded, LoadBookmark} as app_model
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByUnit, DoubleUpMode, ExcludeItem, ExplorerQuery, ExplorerResponse,
  HasAugment, HasUnit, IntBounds, PublicRiotApi, RankedMode, SavedBookmark,
  SortByAvgPlace, SortByDelta, StatBucket,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import support_dom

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
          0.42,
          4.06,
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
          0.24,
          4.32,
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

  // Low-sample row renders the crisp LOW badge beside n (T-068 parity) instead
  // of whole-row greyscale dimming.
  query.find(
    in: simulate.view(sim),
    matching: query.descendant(
      of: query.element(matching: query.test_id("row-pandoras")),
      matching: query.class("hg-low-n-badge"),
    ),
  )
  |> should.be_ok

  // High-sample row never renders the LOW badge
  query.find(
    in: simulate.view(sim),
    matching: query.descendant(
      of: query.element(matching: query.test_id("row-healing_orbs")),
      matching: query.class("hg-low-n-badge"),
    ),
  )
  |> should.be_error

  // Shrunk stat tooltip surfaces the 95% CI and worst-case shrunk place so
  // sample uncertainty stays visible (Category 2 audit polish item 4).
  query.find(
    in: simulate.view(sim),
    matching: query.descendant(
      of: query.element(matching: query.test_id("row-pandoras")),
      matching: query.attribute(
        "title",
        "Raw: 3.50 | Shrunk (n=18): 3.85 | 95% CI ±0.42 | Worst-case 4.06",
      ),
    ),
  )
  |> should.be_ok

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

/// UX-1 (a): server shrunk ORDER BY is authoritative — client must NOT re-sort
/// by raw avg_place (so a 1-game outlier with raw 1.00 / shrunk 4.35 cannot
/// overtake a 60-game sample with raw 3.90 / shrunk 3.95).
pub fn sort_column_reorders_rows_test() {
  let sample_resp =
    ExplorerResponse(100, 4.2, 55.0, 14.0, [
      StatBucket(
        "steady",
        "Steady",
        60,
        3.9,
        -0.3,
        3.95,
        62.0,
        18.0,
        60.0,
        0.25,
        4.05,
      ),
      StatBucket(
        "outlier",
        "Outlier",
        1,
        1.0,
        -3.2,
        4.35,
        100.0,
        100.0,
        1.0,
        1.8,
        5.2,
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Ok(sample_resp)))

  simulate.model(sim).query.sort_by |> should.equal(SortByAvgPlace)
  let assert [first, second] = simulate.model(sim).response.rows
  first.entity_id |> should.equal("steady")
  second.entity_id |> should.equal("outlier")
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

/// Category 2 audit polish item 1: RANKED | NORMAL | DOUBLE UP mode chips live
/// in both EXPLORER and COMPS toolbars, share one persisted game mode, and
/// refetch both views in lockstep when switched.
pub fn game_mode_chips_filter_explorer_and_comps_test() {
  // EXPLORER: mode chips render; clicking RANKED updates the shared mode.
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("mode-ranked"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("mode-normal"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("mode-double-up"))
  |> should.be_true

  let ranked =
    sim
    |> simulate.click(on: query.element(matching: query.test_id("mode-ranked")))
  simulate.model(ranked).game_mode |> should.equal(RankedMode)

  // COMPS: chips render, reflect the shared mode, and switching there updates
  // it too.
  let comps_sim =
    ranked
    |> simulate.click(on: query.element(matching: query.test_id("nav-comps")))
  let active_ranked =
    query.element(
      matching: query.test_id("mode-ranked")
      |> query.and(query.class("hg-tab--active")),
    )
  query.find(in: simulate.view(comps_sim), matching: active_ranked)
  |> should.be_ok

  let double_up =
    comps_sim
    |> simulate.click(
      on: query.element(matching: query.test_id("mode-double-up")),
    )
  simulate.model(double_up).game_mode |> should.equal(DoubleUpMode)

  // Clearing back to ALL restores the unfiltered mode.
  let all =
    double_up
    |> simulate.click(on: query.element(matching: query.test_id("mode-all")))
  simulate.model(all).game_mode |> should.equal(domain.AllModes)
}

pub fn explorer_sub_filters_filter_items_and_units_test() {
  let items_resp =
    ExplorerResponse(40, 4.2, 55.0, 15.0, [
      StatBucket(
        "TFT_Item_SpearOfShojin",
        "Spear of Shojin",
        20,
        3.8,
        -0.4,
        3.9,
        65.0,
        20.0,
        50.0,
        0.3,
        4.1,
      ),
      StatBucket(
        "TFT4_Item_OrnnMuramana",
        "Manazane",
        10,
        3.4,
        -0.8,
        3.8,
        70.0,
        25.0,
        25.0,
        0.4,
        4.0,
      ),
      StatBucket(
        "TFT5_Item_SpearOfShojinRadiant",
        "Radiant Spear of Shojin",
        8,
        3.2,
        -1.0,
        3.7,
        75.0,
        30.0,
        20.0,
        0.4,
        3.9,
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(app_model.SelectPivot(domain.ByItem))
    |> simulate.message(ExplorerLoaded(Ok(items_resp)))
    |> simulate.click(
      on: query.element(matching: query.test_id("subfilter-artifact")),
    )

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("row-TFT4_Item_OrnnMuramana"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("row-TFT_Item_SpearOfShojin"))
  |> should.be_false
}

pub fn dsl_tab_autocomplete_completes_unit_and_item_tokens_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(on: dsl_input, value: "+ah")

  query.has(
    in: simulate.view(sim),
    matching: query.test_id("dsl-autocomplete-chip"),
  )
  |> should.be_true

  let completed =
    sim
    |> simulate.event(on: dsl_input, name: "keydown", data: [
      #("key", json.string("Tab")),
    ])

  simulate.model(completed).command_input |> should.equal("+ahri ")

  let item_completed =
    completed
    |> simulate.input(on: dsl_input, value: "item:shoj")
    |> simulate.event(on: dsl_input, name: "keydown", data: [
      #("key", json.string("Tab")),
    ])

  simulate.model(item_completed).command_input
  |> should.equal("item:spearofshojin ")
}

pub fn explorer_region_trends_and_share_code_test() {
  let sample_resp =
    ExplorerResponse(80, 4.2, 55.0, 15.0, [
      StatBucket(
        "TFT19_Ahri",
        "Ahri",
        30,
        3.3,
        -0.9,
        3.6,
        75.0,
        26.0,
        37.5,
        0.3,
        3.9,
      ),
      StatBucket(
        "TFT19_Gnar",
        "Gnar",
        25,
        5.1,
        0.9,
        4.8,
        32.0,
        4.0,
        31.2,
        0.3,
        5.1,
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(ExplorerLoaded(Ok(sample_resp)))
    |> simulate.click(
      on: query.element(matching: query.test_id("exp-region-oc1")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("explorer-trends-toggle")),
    )

  simulate.model(sim).explorer_region |> should.equal("OC1")
  simulate.model(sim).explorer_show_trends |> should.be_true
  query.has(
    in: simulate.view(sim),
    matching: query.test_id("explorer-trends-strip"),
  )
  |> should.be_true

  // Load a share code and verify query + region restore cleanly
  let loaded =
    sim
    |> simulate.input(
      on: query.element(matching: query.test_id("share-code-input")),
      value: "HG1|public_riot|item|diamond|5|KR|+ahri",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("share-code-form")),
      fields: [],
    )

  let m = simulate.model(loaded)
  m.query.scope |> should.equal(PublicRiotApi)
  m.query.pivot |> should.equal(domain.ByItem)
  m.query.rank_floor |> should.equal(domain.DiamondPlus)
  m.query.min_sample |> should.equal(5)
  m.explorer_region |> should.equal("KR")
}

pub fn ux1_invalid_dsl_share_code_picker_escape_and_stale_seq_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))
  let dsl_form = query.element(matching: query.test_id("dsl-form"))

  // Invalid DSL token renders inline error pill instead of silent no-op
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(on: dsl_input, value: "+ahri:9")
    |> simulate.submit(on: dsl_form, fields: [])

  query.has(in: simulate.view(sim), matching: query.test_id("dsl-error-pill"))
  |> should.be_true

  // Invalid share code renders inline error pill
  let bad_share =
    sim
    |> simulate.input(
      on: query.element(matching: query.test_id("share-code-input")),
      value: "BROKEN_CODE",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("share-code-form")),
      fields: [],
    )
  query.has(
    in: simulate.view(bad_share),
    matching: query.test_id("share-code-error"),
  )
  |> should.be_true

  // Filter picker closes on GlobalEscapePressed
  let picker_open =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("toggle-filter-picker-btn")),
    )
  simulate.model(picker_open).picker_open |> should.be_true
  let picker_closed =
    picker_open
    |> simulate.message(app_model.GlobalEscapePressed)
  simulate.model(picker_closed).picker_open |> should.be_false

  // Stale ExplorerLoadedWithSeq response is ignored
  let current_seq = simulate.model(sim).explorer_request_seq
  let stale_resp = ExplorerResponse(999, 2.0, 99.0, 50.0, [])
  let after_stale =
    sim
    |> simulate.message(app_model.ExplorerLoadedWithSeq(
      current_seq - 1,
      Ok(stale_resp),
    ))
  simulate.model(after_stale).response.baseline_games |> should.equal(0)
}

/// Boot-time loading (no explorer response received yet) keeps showing the
/// full "QUERYING SET 19 LEDGER" mascot state.
pub fn initial_boot_loading_shows_querying_mascot_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )

  simulate.model(sim).loading |> should.be_true
  simulate.model(sim).explorer_has_response |> should.be_false
  query.find(
    in: simulate.view(sim),
    matching: query.element(matching: query.text("QUERYING SET 19 LEDGER")),
  )
  |> should.be_ok
}

/// Screen-flash fix: re-querying from an EMPTY prior cohort (e.g. DIAMOND+ /
/// MASTER+ with 0 rows) must keep the previous honest empty state on screen
/// while loading instead of swapping the whole workspace to the boot-time
/// "QUERYING" mascot and back. RANK and MIN buttons share the loading path.
pub fn refetch_from_empty_cohort_does_not_flash_loading_mascot_test() {
  let empty_resp = ExplorerResponse(0, 0.0, 0.0, 0.0, [])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(ExplorerLoaded(Ok(empty_resp)))

  simulate.model(sim).loading |> should.be_false
  simulate.model(sim).explorer_has_response |> should.be_true
  // Prior cohort is honestly empty (LocalPersonal + Augments default).
  query.find(
    in: simulate.view(sim),
    matching: query.element(matching: query.text("NO MATCHING COHORT ROWS")),
  )
  |> should.be_ok

  // Switching RANK starts a re-query (loading) with the empty prior rows...
  let rank_switched =
    sim
    |> simulate.click(on: query.element(matching: query.test_id("rank-master")))
  simulate.model(rank_switched).loading |> should.be_true
  // ...and the workspace must NOT swap to the boot mascot while loading.
  query.find(
    in: simulate.view(rank_switched),
    matching: query.element(matching: query.text("QUERYING SET 19 LEDGER")),
  )
  |> should.be_error
  query.find(
    in: simulate.view(rank_switched),
    matching: query.element(matching: query.text("NO MATCHING COHORT ROWS")),
  )
  |> should.be_ok

  // MIN-sample buttons behave the same way (same loading path).
  let min_switched =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("min-sample-50")),
    )
  simulate.model(min_switched).loading |> should.be_true
  query.find(
    in: simulate.view(min_switched),
    matching: query.element(matching: query.text("QUERYING SET 19 LEDGER")),
  )
  |> should.be_error
  query.find(
    in: simulate.view(min_switched),
    matching: query.element(matching: query.text("NO MATCHING COHORT ROWS")),
  )
  |> should.be_ok

  // The KPI strip keeps the prior "0" cohort count during a re-query instead
  // of flickering to the boot placeholder "—".
  query.find(
    in: simulate.view(min_switched),
    matching: query.descendant(
      of: query.element(matching: query.test_id("explorer-kpi-strip")),
      matching: query.text("0"),
    ),
  )
  |> should.be_ok
}

/// R4-2/4/10: picker category tabs carry aria-pressed, the search input is
/// labelled, and trait rows no longer fabricate a hardcoded tier "2" next to
/// every trait.
pub fn filter_picker_aria_and_honest_trait_rows_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("toggle-filter-picker-btn")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("picker-cat-traits")),
    )

  let html = simulate.view(sim) |> element.to_string
  // NOTE: lustre's to_string sorts attributes alphabetically.
  string.contains(
    html,
    "aria-pressed=\"true\" class=\"hg-tab hg-tab--active\" data-test-id=\"picker-cat-traits\"",
  )
  |> should.be_true
  string.contains(
    html,
    "aria-pressed=\"false\" class=\"hg-tab\" data-test-id=\"picker-cat-units\"",
  )
  |> should.be_true
  string.contains(
    html,
    "aria-label=\"Search units, items, traits, or augments\"",
  )
  |> should.be_true

  // The trait badge renders icon + name only — no fabricated tier number.
  let badge =
    support_dom.segment_between(html, "hg-picker-row", "hg-picker-actions")
  string.contains(badge, "class=\"num\"") |> should.be_false
}
