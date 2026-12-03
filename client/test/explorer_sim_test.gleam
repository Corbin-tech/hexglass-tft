import api/client as api
import gleam/dynamic
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, ByUnit, ExcludeItem, ExcludeUnit, ExplorerQuery, ExplorerResponse,
  HasAugment, HasItem, HasTrait, HasUnit, IntBounds, PublicRiotApi,
  SavedBookmark, SortByAvgPlace, SortByDelta, Stage21, StatBucket,
}
import hexglass_client.{CatalogLoaded, ExplorerLoaded, LoadBookmark}
import lustre/dev/query
import lustre/dev/simulate
import lustre/effect
import rsvp

@external(javascript, "./storage_test_ffi.mjs", "with_storage")
fn with_storage(run: fn() -> a) -> a

@external(javascript, "./storage_test_ffi.mjs", "capture_explorer_request")
fn capture_explorer_request(run: fn() -> Nil) -> String

pub fn dsl_submit_renders_pills_and_backspace_pops_last_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))
  let dsl_form = query.element(matching: query.test_id("dsl-form"))

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(on: dsl_input, value: "+ahri:2+ !item:shojin")
    |> simulate.submit(on: dsl_form, fields: [])

  let model = simulate.model(sim)
  model.query.filters
  |> should.equal([
    HasUnit(
      "TFT19_Ahri",
      IntBounds(Some(2), None),
      IntBounds(None, None),
      [],
      [],
    ),
    ExcludeItem("TFT_Item_SpearOfShojin"),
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

pub fn dsl_resolves_catalog_commands_and_preserves_bookmark_ids_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))
  let dsl_form = query.element(matching: query.test_id("dsl-form"))
  let catalog =
    api.CatalogMetadata(
      units: [
        api.UnitOption("Unit_Other", "TFT19_Ezreal", 1, "", [], None),
        api.UnitOption("Unit_Prefix", "Ezreal Academy", 1, "", [], None),
      ],
      items: [],
      traits: [api.TraitOption("Trait_Xylophone", "Xylophone", "", False)],
      augments: [api.AugmentOption("Aug_MixedCase", "Golden Gift", "gold")],
    )
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(CatalogLoaded(Ok(catalog)))
    |> simulate.input(
      on: dsl_input,
      value: "+tft19_ezreal !ezreal ITEM:shojin@ezreal trait:x aug:2-1:\"Golden Gift\"",
    )
    |> simulate.submit(on: dsl_form, fields: [])

  let filters = [
    HasUnit(
      "TFT19_Ezreal",
      IntBounds(None, None),
      IntBounds(None, None),
      [],
      [],
    ),
    ExcludeUnit("TFT19_Ezreal"),
    HasItem("TFT_Item_SpearOfShojin", Some("TFT19_Ezreal")),
    HasTrait("Trait_Xylophone", 1, None),
    HasAugment("Aug_MixedCase", Some(Stage21)),
  ]
  simulate.model(sim).query.filters |> should.equal(filters)
  let saved =
    sim
    |> simulate.message(hexglass_client.BookmarkLabelChanged("Canonical"))
    |> simulate.message(hexglass_client.SaveCurrentBookmark)
  let assert [bookmark] = simulate.model(saved).bookmarks
  let loaded =
    saved
    |> simulate.message(hexglass_client.ClearAllFilters)
    |> simulate.message(LoadBookmark(bookmark))
  simulate.model(loaded).query.filters |> should.equal(filters)
}

pub fn dsl_reports_unresolved_tokens_inline_test() {
  let dsl_input = query.element(matching: query.test_id("dsl-input"))
  let dsl_form = query.element(matching: query.test_id("dsl-form"))
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.submit(on: dsl_form, fields: [])
  simulate.model(sim).query.filters |> should.equal([])
  simulate.model(sim).command_error |> should.equal(None)
  let submitted =
    sim
    |> simulate.input(
      on: dsl_input,
      value: "+ezreal !missing +a item:shojin@unknown +",
    )
    |> simulate.submit(on: dsl_form, fields: [])

  list.length(simulate.model(submitted).query.filters) |> should.equal(1)
  simulate.model(submitted).command_input
  |> should.equal("!missing +a item:shojin@unknown +")
  simulate.model(submitted).command_error
  |> should.equal(Some("Couldn't resolve: !missing, +a, item:shojin@unknown, +"))
  query.has(in: simulate.view(submitted), matching: query.test_id("dsl-error"))
  |> should.be_true
}

pub fn dsl_resolves_unit_item_constraints_and_reports_bad_tokens_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("dsl-input")),
      value: "+ezreal[shojin] +ahri[shojin,-unknownitem] +ezreal[shojin]#3-1 +ahri[-shojin]",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("dsl-form")),
      fields: [],
    )
  let bounds = IntBounds(None, None)
  simulate.model(sim).query.filters
  |> should.equal([
    HasUnit("TFT19_Ezreal", bounds, bounds, ["TFT_Item_SpearOfShojin"], []),
    HasUnit("TFT19_Ahri", bounds, bounds, [], ["TFT_Item_SpearOfShojin"]),
  ])
  query.has(
    in: simulate.view(sim),
    matching: query.test_id("dsl-error")
      |> query.and(query.text(
        "Couldn't resolve: +ahri[shojin,-unknownitem], +ezreal[shojin]#3-1",
      )),
  )
  |> should.be_true
}

pub fn dsl_accepts_uncataloged_canonical_ids_without_rewriting_them_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("dsl-input")),
      value: "trait:TFT19_Bodyguard:2 item:TFT_Item_Example@tFt20_NewUnit trait:bodyguard trait:TFT19_",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("dsl-form")),
      fields: [],
    )

  simulate.model(sim).query.filters
  |> should.equal([
    HasTrait("TFT19_Bodyguard", 2, None),
    HasItem("TFT_Item_Example", Some("tFt20_NewUnit")),
  ])
  simulate.model(sim).command_error
  |> should.equal(Some("Couldn't resolve: trait:bodyguard, trait:TFT19_"))
}

pub fn dsl_canonical_passthrough_rejects_mismatched_filter_kinds_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("dsl-input")),
      value: "+TFT_Item_SpearOfShojin trait:TFT19_Item_New aug:TFT_Item_New item:TFT19_Bodyguard item:TFT_Item_New@TFT_Item_Other item:TFT19_Item_New aug:tft19_augment_FixtureFuture",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("dsl-form")),
      fields: [],
    )

  simulate.model(sim).query.filters
  |> should.equal([
    HasItem("TFT19_Item_New", None),
    HasAugment("tft19_augment_FixtureFuture", None),
  ])
  simulate.model(sim).command_error
  |> should.equal(Some(
    "Couldn't resolve: +TFT_Item_SpearOfShojin, trait:TFT19_Item_New, aug:TFT_Item_New, item:TFT19_Bodyguard, item:TFT_Item_New@TFT_Item_Other",
  ))
  query.has(in: simulate.view(sim), matching: query.test_id("dsl-error"))
  |> should.be_true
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
    |> simulate.message(hexglass_client.SelectPivot(domain.ByAugment))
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

  query.has(
    in: simulate.view(sim),
    matching: query.tag("th") |> query.and(query.text("Pick %")),
  )
  |> should.be_true
  query.find(
    in: simulate.view(sim),
    matching: query.descendant(
      of: low_row,
      matching: query.tag("td")
        |> query.and(query.class("num"))
        |> query.and(query.text("15.00%")),
    ),
  )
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

pub fn items_pivot_labels_and_drills_into_the_single_holder_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(hexglass_client.SelectPivot(domain.ByItem))
  query.has(
    in: simulate.view(open),
    matching: query.test_id("items-pivot-caption")
      |> query.and(query.text("Items anywhere on board")),
  )
  |> should.be_true

  let bounds = IntBounds(None, None)
  let two_stars = IntBounds(Some(2), Some(2))
  let item_count = IntBounds(Some(1), Some(3))
  let item = "TFT_Item_SpearOfShojin"
  let drill = hexglass_client.DrillDownRow(item)
  simulate.model(simulate.message(open, drill)).query.filters
  |> should.equal([HasItem(item, None)])

  let bound =
    open
    |> simulate.message(
      hexglass_client.AddGuidedFilter(
        HasUnit(
          "TFT19_Ezreal",
          two_stars,
          item_count,
          [
            "TFT_Item_InfinityEdge",
          ],
          ["TFT_Item_GuinsoosRageblade"],
        ),
      ),
    )
  query.has(
    in: simulate.view(bound),
    matching: query.test_id("items-pivot-caption")
      |> query.and(query.text("Items on Ezreal")),
  )
  |> should.be_true
  let drilled =
    bound
    |> simulate.message(drill)
    |> simulate.message(drill)
  simulate.model(drilled).query.filters
  |> should.equal([
    HasUnit(
      "TFT19_Ezreal",
      two_stars,
      item_count,
      [
        "TFT_Item_InfinityEdge",
        item,
      ],
      ["TFT_Item_GuinsoosRageblade"],
    ),
  ])

  let multi =
    bound
    |> simulate.message(
      hexglass_client.AddGuidedFilter(
        HasUnit("TFT19_Ahri", bounds, bounds, [], []),
      ),
    )
  query.has(
    in: simulate.view(multi),
    matching: query.test_id("items-pivot-caption")
      |> query.and(query.text("Items anywhere on board")),
  )
  |> should.be_true
  list.last(simulate.model(simulate.message(multi, drill)).query.filters)
  |> should.equal(Ok(HasItem(item, None)))
}

pub fn builds_tab_tracks_single_holder_and_roundtrips_test() {
  with_storage(fn() {
    let sim =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.click(
        on: query.element(matching: query.test_id("nav-explorer")),
      )
    let builds = query.test_id("pivot-builds")
    let disabled =
      builds
      |> query.and(query.attribute("disabled", ""))
      |> query.and(query.attribute(
        "title",
        "Add one unit filter to see its 3-item builds",
      ))
    query.has(in: simulate.view(sim), matching: disabled) |> should.be_true

    let filtered =
      sim
      |> simulate.input(
        on: query.element(matching: query.test_id("dsl-input")),
        value: "+ezreal !ahri",
      )
      |> simulate.submit(
        on: query.element(matching: query.test_id("dsl-form")),
        fields: [],
      )
    query.has(in: simulate.view(filtered), matching: disabled)
    |> should.be_false
    let ready =
      simulate.message(
        filtered,
        hexglass_client.StatusLoaded(Ok(api.StatusInfo("19.2", False, False))),
      )
    let selected = simulate.click(ready, on: query.element(matching: builds))
    let selected_query = simulate.model(selected).query
    selected_query.pivot |> should.equal(domain.ByCarryTrio("TFT19_Ezreal"))
    let request =
      capture_explorer_request(fn() {
        let #(_, request_effect) =
          hexglass_client.update(
            simulate.model(ready),
            hexglass_client.SelectPivot(selected_query.pivot),
          )
        effect.perform(
          request_effect,
          fn(_) { Nil },
          fn(_, _) { Nil },
          fn(_) { Nil },
          dynamic.nil,
          fn(_, _) { Nil },
          fn(_, _) { Nil },
          fn(_) { Nil },
        )
      })
    request
    |> string.contains(
      "\"pivot\":{\"kind\":\"carry_trio\",\"unit_id\":\"TFT19_Ezreal\"}",
    )
    |> should.be_true

    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.query.pivot |> should.equal(selected_query.pivot)
    reloaded.query.filters |> should.equal(selected_query.filters)

    let saved =
      selected
      |> simulate.message(hexglass_client.BookmarkLabelChanged("Ezreal Builds"))
      |> simulate.message(hexglass_client.SaveCurrentBookmark)
    let assert [bookmark] = simulate.model(saved).bookmarks
    let bookmark_json = codec.encode_bookmark(bookmark) |> json.to_string
    let assert Ok(decoded) = json.parse(bookmark_json, codec.bookmark_decoder())
    simulate.model(simulate.message(sim, LoadBookmark(decoded))).query.pivot
    |> should.equal(domain.ByCarryTrio("TFT19_Ezreal"))
    simulate.model(simulate.message(
      sim,
      LoadBookmark(
        SavedBookmark(
          ..decoded,
          query: ExplorerQuery(..decoded.query, filters: []),
        ),
      ),
    )).query.pivot
    |> should.equal(domain.ByItem)

    let drilled =
      selected
      |> simulate.message(hexglass_client.DrillDownRow("a+a+b"))
      |> simulate.message(hexglass_client.DrillDownRow("a+a+b"))
    simulate.model(drilled).query.filters
    |> should.equal([
      HasUnit(
        "TFT19_Ezreal",
        IntBounds(None, None),
        IntBounds(Some(3), Some(3)),
        ["a", "a", "b"],
        [],
      ),
      ExcludeUnit("TFT19_Ahri"),
    ])
    simulate.model(drilled).query.pivot
    |> should.equal(domain.ByCarryTrio("TFT19_Ezreal"))

    let retargeted =
      selected
      |> simulate.message(hexglass_client.OmniboxJumpUnit("TFT19_Ahri"))
    simulate.model(retargeted).query.pivot
    |> should.equal(domain.ByCarryTrio("TFT19_Ahri"))

    let removed = selected |> simulate.message(hexglass_client.RemoveFilter(0))
    simulate.model(removed).query.pivot |> should.equal(domain.ByItem)
    query.has(in: simulate.view(removed), matching: disabled) |> should.be_true

    let multi =
      selected
      |> simulate.message(
        hexglass_client.AddGuidedFilter(
          HasUnit(
            "TFT19_Lux",
            IntBounds(None, None),
            IntBounds(None, None),
            [],
            [],
          ),
        ),
      )
    simulate.model(multi).query.pivot |> should.equal(domain.ByItem)
    query.has(in: simulate.view(multi), matching: disabled) |> should.be_true
  })
}

pub fn build_drilldown_requests_survive_reload_and_bookmark_test() {
  with_storage(fn() {
    let status =
      hexglass_client.StatusLoaded(Ok(api.StatusInfo("19.2", False, False)))
    let sim =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.click(
        on: query.element(matching: query.test_id("nav-explorer")),
      )
      |> simulate.message(status)
      |> simulate.input(
        on: query.element(matching: query.test_id("dsl-input")),
        value: "+ezreal:2+[shojin,-guinsoo]#1-3",
      )
      |> simulate.submit(
        on: query.element(matching: query.test_id("dsl-form")),
        fields: [],
      )
      |> simulate.click(
        on: query.element(matching: query.test_id("pivot-builds")),
      )
    let drill =
      hexglass_client.DrillDownRow(
        "TFT_Item_InfinityEdge+TFT_Item_InfinityEdge+TFT_Item_SpearOfShojin",
      )
    let expected = explorer_request_for(simulate.model(sim), drill)
    let assert Ok(drilled_query) =
      json.parse(expected, codec.explorer_query_decoder())
    drilled_query.filters
    |> should.equal([
      HasUnit(
        "TFT19_Ezreal",
        IntBounds(Some(2), None),
        IntBounds(Some(3), Some(3)),
        [
          "TFT_Item_SpearOfShojin",
          "TFT_Item_InfinityEdge",
          "TFT_Item_InfinityEdge",
        ],
        ["TFT_Item_GuinsoosRageblade"],
      ),
    ])

    let #(reloaded, _) = hexglass_client.init(Nil)
    explorer_request_for(reloaded, status) |> should.equal(expected)

    let saved =
      sim
      |> simulate.message(drill)
      |> simulate.message(hexglass_client.BookmarkLabelChanged("Drilled build"))
      |> simulate.message(hexglass_client.SaveCurrentBookmark)
    let assert [bookmark] = simulate.model(saved).bookmarks
    let bookmark_json = codec.encode_bookmark(bookmark) |> json.to_string
    let assert Ok(decoded) = json.parse(bookmark_json, codec.bookmark_decoder())
    let cleared = simulate.message(saved, hexglass_client.ClearAllFilters)
    explorer_request_for(simulate.model(cleared), LoadBookmark(decoded))
    |> should.equal(expected)
  })
}

fn explorer_request_for(
  model: hexglass_client.Model,
  message: hexglass_client.Msg,
) -> String {
  capture_explorer_request(fn() {
    let #(_, request_effect) = hexglass_client.update(model, message)
    effect.perform(
      request_effect,
      fn(_) { Nil },
      fn(_, _) { Nil },
      fn(_) { Nil },
      dynamic.nil,
      fn(_, _) { Nil },
      fn(_, _) { Nil },
      fn(_) { Nil },
    )
  })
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

  // A follow-live bookmark uses status, not the patch that was saved with it.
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
    |> simulate.message(
      hexglass_client.StatusLoaded(Ok(api.StatusInfo("19.2", False, False))),
    )

  simulate.model(loaded).query.patch |> should.equal(Some("19.2"))
  simulate.model(loaded).selected_patch |> should.equal(Some("19.2"))
  query.has(
    in: simulate.view(loaded),
    matching: query.test_id("patch-live")
      |> query.and(query.class("hg-tab--active")),
  )
  |> should.be_true
  simulate.model(loaded).query.pivot |> should.equal(ByUnit)
  simulate.model(loaded).query.sort_by |> should.equal(SortByDelta)

  let pinned =
    loaded
    |> simulate.message(
      LoadBookmark(SavedBookmark("bm_pinned", "Pinned", False, pinned_query)),
    )
    |> simulate.message(
      hexglass_client.StatusLoaded(Ok(api.StatusInfo("19.3", False, False))),
    )
  simulate.model(pinned).query.patch |> should.equal(Some("18.6"))
  simulate.model(pinned).selected_patch |> should.equal(Some("18.6"))
}

pub fn fresh_explorer_follows_status_without_overriding_patch_choice_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  let model = simulate.model(sim)
  model.query.scope |> should.equal(PublicRiotApi)
  model.query.pivot |> should.equal(ByUnit)
  model.query.min_sample |> should.equal(20)
  model.query.patch |> should.equal(Some(domain.set19_active_patch))

  let status =
    hexglass_client.StatusLoaded(Ok(api.StatusInfo("19.2", False, False)))
  let live = simulate.message(sim, status)
  simulate.model(live).query.patch |> should.equal(Some("19.2"))
  simulate.model(live).selected_patch |> should.equal(Some("19.2"))
  let stale =
    live
    |> simulate.message(hexglass_client.ExplorerQueryReturned(
      model.query,
      Ok(ExplorerResponse(99, 4.1, 50.0, 12.5, [])),
    ))
  simulate.model(stale).response.baseline_games |> should.equal(0)

  let all =
    sim
    |> simulate.message(hexglass_client.SelectPatch(None))
    |> simulate.message(status)
  simulate.model(all).query.patch |> should.equal(None)
  simulate.model(all).selected_patch |> should.equal(None)

  let offline =
    simulate.message(sim, hexglass_client.StatusLoaded(Error(rsvp.BadBody)))
  simulate.model(offline).live_status_pending |> should.be_false
  simulate.model(offline).query.patch
  |> should.equal(Some(domain.set19_active_patch))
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

pub fn place_and_delta_headers_rank_by_shrunk_place_test() {
  let response =
    ExplorerResponse(100, 4.5, 55.0, 14.0, [
      StatBucket(
        "consistent",
        "Consistent",
        60,
        3.9,
        -0.6,
        4.0,
        52.0,
        10.0,
        60.0,
      ),
      StatBucket("outlier", "Outlier", 1, 1.0, -3.5, 4.18, 100.0, 100.0, 1.0),
    ])
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(hexglass_client.SelectPivot(ByUnit))
    |> simulate.message(ExplorerLoaded(Ok(response)))
  let assert [first, _] = simulate.model(sim).response.rows
  first.entity_id |> should.equal("consistent")

  let click_header = fn(sim, label) {
    simulate.click(
      sim,
      on: query.element(
        matching: query.tag("button") |> query.and(query.text(label)),
      ),
    )
  }
  let raw = click_header(sim, "Win %")
  let assert [first, _] = simulate.model(raw).response.rows
  first.entity_id |> should.equal("outlier")
  let delta = click_header(raw, "Delta")
  simulate.model(delta).query.sort_by |> should.equal(SortByDelta)
  let assert [first, _] = simulate.model(delta).response.rows
  first.entity_id |> should.equal("consistent")
  let place = click_header(click_header(delta, "Win %"), "Place")
  simulate.model(place).query.sort_by |> should.equal(SortByAvgPlace)
  let assert [first, _] = simulate.model(place).response.rows
  first.entity_id |> should.equal("consistent")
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
