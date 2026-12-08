import api/client as api
import app/model.{CatalogLoaded, ExplorerLoaded, LoadBookmark} as app_model
import gleam/dynamic
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{
  AllRanks, ByUnit, DoubleUpMode, ExcludeItem, ExcludeUnit, ExplorerQuery,
  ExplorerResponse, HasAugment, HasItem, HasTrait, HasUnit, IntBounds,
  PublicRiotApi, RankedMode, SavedBookmark, SortByAvgPlace, SortByDelta, Stage21,
  StatBucket,
}
import hexglass/query_parser
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/effect
import lustre/element
import rsvp
import support_dom
import views/explorer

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
    |> simulate.message(app_model.BookmarkLabelChanged("Canonical"))
    |> simulate.message(app_model.SaveCurrentBookmark)
  let assert [bookmark] = simulate.model(saved).bookmarks
  let loaded =
    saved
    |> simulate.message(app_model.ClearAllFilters)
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
  simulate.model(sim).explorer_dsl_error |> should.equal(None)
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
  simulate.model(submitted).explorer_dsl_error
  |> should.equal(Some("Couldn't resolve: !missing, +a, item:shojin@unknown, +"))
  query.has(
    in: simulate.view(submitted),
    matching: query.test_id("dsl-error-pill"),
  )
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
    matching: query.test_id("dsl-error-pill")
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
      value: "trait:TFT20_MissingTrait:2 item:TFT_Item_Example@tFt20_NewUnit trait:missingtrait trait:TFT19_",
    )
    |> simulate.submit(
      on: query.element(matching: query.test_id("dsl-form")),
      fields: [],
    )

  simulate.model(sim).query.filters
  |> should.equal([
    HasTrait("TFT20_MissingTrait", 2, None),
    HasItem("TFT_Item_Example", Some("tFt20_NewUnit")),
  ])
  simulate.model(sim).explorer_dsl_error
  |> should.equal(Some("Couldn't resolve: trait:missingtrait, trait:TFT19_"))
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
  simulate.model(sim).explorer_dsl_error
  |> should.equal(Some(
    "Couldn't resolve: +TFT_Item_SpearOfShojin, trait:TFT19_Item_New, aug:TFT_Item_New, item:TFT19_Bodyguard, item:TFT_Item_New@TFT_Item_Other",
  ))
  query.has(in: simulate.view(sim), matching: query.test_id("dsl-error-pill"))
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
    |> simulate.message(app_model.SelectPivot(domain.ByAugment))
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
        "Raw: 3.50 | Adjusted (n=18): 3.85 | 95% CI ±0.42 | Worst-case 4.06",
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

pub fn items_pivot_labels_and_drills_into_the_single_holder_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(app_model.SelectPivot(domain.ByItem))
    |> simulate.message(
      ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 50.0, 12.5, []))),
    )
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
  let drill = app_model.DrillDownRow(item)
  let unit_filter =
    HasUnit("TFT19_Ezreal", two_stars, item_count, ["TFT_Item_InfinityEdge"], [
      "TFT_Item_GuinsoosRageblade",
    ])
  simulate.model(simulate.message(open, drill)).query.filters
  |> should.equal([HasItem(item, None)])

  let bound =
    open
    |> simulate.message(app_model.AddGuidedFilter(unit_filter))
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
  |> should.equal([unit_filter, HasItem(item, Some("TFT19_Ezreal"))])
  simulate.model(simulate.message(drilled, app_model.RemoveFilter(1))).query.filters
  |> should.equal([unit_filter])

  let multi =
    bound
    |> simulate.message(
      app_model.AddGuidedFilter(HasUnit("TFT19_Ahri", bounds, bounds, [], [])),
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

pub fn clean_sample_and_guided_item_families_persist_test() {
  with_storage(fn() {
    let open =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.click(
        on: query.element(matching: query.test_id("nav-explorer")),
      )
    let choose = fn(sim, id) {
      simulate.click(sim, on: query.element(matching: query.test_id(id)))
    }
    let board = choose(open, "clean-sample")
    simulate.model(board).query.filters
    |> should.equal([domain.CleanSample(None)])
    let off = choose(board, "clean-sample")
    simulate.model(off).query.filters |> should.equal([])
    let unit =
      HasUnit(
        "TFT19_Ezreal",
        IntBounds(Some(2), Some(2)),
        IntBounds(None, None),
        ["TFT_Item_InfinityEdge", "TFT_Item_InfinityEdge"],
        [],
      )
    let holder =
      off
      |> simulate.message(app_model.AddGuidedFilter(unit))
      |> choose("clean-sample")
    simulate.model(holder).query.filters
    |> should.equal([unit, domain.CleanSample(Some("TFT19_Ezreal"))])
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.query.filters |> should.equal(simulate.model(holder).query.filters)
    let picker =
      holder
      |> simulate.message(app_model.ToggleFilterPicker)
      |> choose("picker-cat-items")
      |> choose("picker-family-excl-radiant")
    simulate.model(picker).query.filters
    |> list.last
    |> should.equal(Ok(domain.ItemFamilyFilter(domain.Radiant, True)))
    let holder_family = choose(picker, "picker-family-holder-inc-emblem")
    list.first(simulate.model(holder_family).query.filters)
    |> should.equal(Ok(
      HasUnit(..unit, required_items: [
        "TFT_Item_InfinityEdge", "TFT_Item_InfinityEdge", "family:emblem",
      ]),
    ))
    let cleaned = choose(holder_family, "clean-sample")
    list.any(simulate.model(cleaned).query.filters, fn(filter) {
      filter == domain.ItemFamilyFilter(domain.Radiant, True)
    })
    |> should.be_true
  })
}

pub fn holders_tab_tracks_one_board_item_and_roundtrips_test() {
  with_storage(fn() {
    let start =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
    let tab = query.test_id("pivot-holders")
    let disabled = tab |> query.and(query.attribute("disabled", ""))
    let holder_only =
      simulate.message(
        start,
        app_model.AddGuidedFilter(HasItem("shojin", Some("ezreal"))),
      )
    query.has(in: simulate.view(holder_only), matching: disabled)
    |> should.be_true
    let eligible =
      simulate.message(
        start,
        app_model.AddGuidedFilter(HasItem("shojin", None)),
      )
    let multiple =
      simulate.message(eligible, app_model.AddGuidedFilter(HasItem("ie", None)))
    query.has(in: simulate.view(multiple), matching: disabled) |> should.be_true
    let selected = simulate.click(eligible, on: query.element(matching: tab))
    let selected_query = simulate.model(selected).query
    selected_query.pivot |> should.equal(domain.ByHolder("shojin"))
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.query.pivot |> should.equal(selected_query.pivot)
    let assert Ok(shared) =
      explorer.ShareView(
        query: selected_query,
        region: "ALL",
        mode: domain.AllModes,
        sub_filter: "all",
      )
      |> explorer.encode_share_view
      |> explorer.decode_share_view
    shared.query.pivot |> should.equal(selected_query.pivot)
    let loaded =
      simulate.message(
        selected,
        ExplorerLoaded(
          Ok(
            ExplorerResponse(5, 4.5, 50.0, 20.0, [
              StatBucket(
                "ezreal",
                "Ezreal",
                3,
                3.0,
                -1.5,
                4.2,
                70.0,
                30.0,
                60.0,
                0.8,
                4.8,
              ),
            ]),
          ),
        ),
      )
    let clicked =
      simulate.click(
        loaded,
        on: query.element(matching: query.test_id("row-ezreal")),
      )
    simulate.model(clicked).query.pivot |> should.equal(domain.ByItem)
    let loading = simulate.message(loaded, app_model.SelectPivot(ByUnit))
    let stale =
      simulate.click(
        loading,
        on: query.element(matching: query.test_id("row-ezreal")),
      )
    simulate.model(stale).query |> should.equal(simulate.model(loading).query)
    let removed = simulate.message(selected, app_model.RemoveFilter(0))
    simulate.model(removed).query.pivot |> should.equal(domain.ByUnit)
  })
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
        app_model.StatusLoaded(Ok(api.StatusInfo("19.2", False, False, False))),
      )
    let selected = simulate.click(ready, on: query.element(matching: builds))
    let selected_query = simulate.model(selected).query
    selected_query.pivot |> should.equal(domain.ByCarryTrio("TFT19_Ezreal"))
    let request =
      capture_explorer_request(fn() {
        let #(_, request_effect) =
          hexglass_client.update(
            simulate.model(ready),
            app_model.SelectPivot(selected_query.pivot),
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
    let assert Ok(shared) =
      explorer.ShareView(selected_query, "NA1", domain.AllModes, "all")
      |> explorer.encode_share_view
      |> explorer.decode_share_view
    shared.query.pivot |> should.equal(selected_query.pivot)
    shared.query.filters |> should.equal(selected_query.filters)

    let saved =
      selected
      |> simulate.message(app_model.BookmarkLabelChanged("Ezreal Builds"))
      |> simulate.message(app_model.SaveCurrentBookmark)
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
      |> simulate.message(
        ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 50.0, 12.5, []))),
      )
      |> simulate.message(app_model.DrillDownRow("a+a+b"))
      |> simulate.message(app_model.DrillDownRow("a+a+b"))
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
      |> simulate.message(app_model.OmniboxJumpUnit("TFT19_Ahri"))
    simulate.model(retargeted).query.pivot
    |> should.equal(domain.ByCarryTrio("TFT19_Ahri"))

    let removed = selected |> simulate.message(app_model.RemoveFilter(0))
    simulate.model(removed).query.pivot |> should.equal(domain.ByItem)
    query.has(in: simulate.view(removed), matching: disabled) |> should.be_true

    let multi =
      selected
      |> simulate.message(
        app_model.AddGuidedFilter(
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
      app_model.StatusLoaded(Ok(api.StatusInfo("19.2", False, False, False)))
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
      |> simulate.message(
        ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 50.0, 12.5, []))),
      )
    let drill =
      app_model.DrillDownRow(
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
      |> simulate.message(app_model.BookmarkLabelChanged("Drilled build"))
      |> simulate.message(app_model.SaveCurrentBookmark)
    let assert [bookmark] = simulate.model(saved).bookmarks
    let bookmark_json = codec.encode_bookmark(bookmark) |> json.to_string
    let assert Ok(decoded) = json.parse(bookmark_json, codec.bookmark_decoder())
    let cleared = simulate.message(saved, app_model.ClearAllFilters)
    explorer_request_for(simulate.model(cleared), LoadBookmark(decoded))
    |> should.equal(expected)
  })
}

fn explorer_request_for(
  model: app_model.Model,
  message: app_model.Msg,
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
      app_model.StatusLoaded(Ok(api.StatusInfo("19.2", False, False, False))),
    )

  simulate.model(loaded).query.patch |> should.equal(Some("19.2"))
  simulate.model(loaded).selected_patch |> should.equal(Some("19.2"))
  query.has(
    in: simulate.view(simulate.message(
      loaded,
      app_model.ToggleExplorerMoreFilters,
    )),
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
      app_model.StatusLoaded(Ok(api.StatusInfo("19.3", False, False, False))),
    )
  simulate.model(pinned).query.patch |> should.equal(Some("18.6"))
  simulate.model(pinned).selected_patch |> should.equal(Some("18.6"))
}

pub fn bookmark_delete_waits_for_undo_and_restores_on_failure_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
    |> simulate.message(app_model.BookmarkLabelChanged("Saved query"))
    |> simulate.message(app_model.SaveCurrentBookmark)
  let assert [saved] = simulate.model(sim).bookmarks
  let pending = simulate.message(sim, app_model.DeleteBookmark(saved.id))
  let first_timer = simulate.model(pending).bookmark_delete_token
  simulate.model(pending).bookmarks |> should.equal([saved])
  let undone =
    simulate.click(
      pending,
      on: query.element(matching: query.test_id("bookmark-undo-" <> saved.id)),
    )
  let again = simulate.message(undone, app_model.DeleteBookmark(saved.id))
  let expired =
    simulate.message(
      again,
      app_model.CommitBookmarkDelete(saved.id, first_timer),
    )
  query.has(
    in: simulate.view(expired),
    matching: query.test_id("bookmark-undo-" <> saved.id),
  )
  |> should.be_true

  let deleting =
    simulate.message(
      expired,
      app_model.CommitBookmarkDelete(
        saved.id,
        simulate.model(again).bookmark_delete_token,
      ),
    )
  query.has(
    in: simulate.view(deleting),
    matching: query.test_id("bookmark-undo-" <> saved.id),
  )
  |> should.be_false
  let failed =
    simulate.message(
      deleting,
      app_model.BookmarkDeleted(saved.id, Error(rsvp.NetworkError)),
    )
  simulate.model(failed).bookmarks |> should.equal([saved])
  query.has(
    in: simulate.view(failed),
    matching: query.class("hg-bookmark-item--pending"),
  )
  |> should.be_false
  let done =
    simulate.click(
      failed,
      on: query.element(matching: query.test_id("bookmark-retry-" <> saved.id)),
    )
    |> simulate.message(app_model.BookmarkDeleted(saved.id, Ok(saved.id)))
  simulate.model(done).bookmarks |> should.equal([])
  let re_saved =
    done
    |> simulate.message(app_model.BookmarkLabelChanged(saved.label))
    |> simulate.message(app_model.SaveCurrentBookmark)
  let assert [fresh] = simulate.model(re_saved).bookmarks
  fresh.id |> should.not_equal(saved.id)
}

pub fn fresh_explorer_follows_status_without_overriding_patch_choice_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  let model = simulate.model(sim)
  model.query.scope |> should.equal(PublicRiotApi)
  model.query.pivot |> should.equal(ByUnit)
  model.query.min_sample |> should.equal(20)
  model.query.patch |> should.equal(Some(domain.set19_active_patch))

  let status =
    app_model.StatusLoaded(Ok(api.StatusInfo("19.2", False, False, False)))
  let live = simulate.message(sim, status)
  simulate.model(live).query.patch |> should.equal(Some("19.2"))
  simulate.model(live).selected_patch |> should.equal(Some("19.2"))
  let stale =
    live
    |> simulate.message(app_model.ExplorerLoadedWithSeq(
      model.explorer_request_seq,
      Ok(ExplorerResponse(99, 4.1, 50.0, 12.5, [])),
    ))
  simulate.model(stale).response.baseline_games |> should.equal(0)

  let all =
    sim
    |> simulate.message(app_model.SelectPatch(None))
    |> simulate.message(status)
  simulate.model(all).query.patch |> should.equal(None)
  simulate.model(all).selected_patch |> should.equal(None)

  let offline =
    simulate.message(sim, app_model.StatusLoaded(Error(rsvp.BadBody)))
  simulate.model(offline).live_status_pending |> should.be_false
  simulate.model(offline).query.patch
  |> should.equal(Some(domain.set19_active_patch))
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
        0.25,
        4.25,
      ),
      StatBucket(
        "outlier",
        "Outlier",
        1,
        1.0,
        -3.5,
        4.18,
        100.0,
        100.0,
        1.0,
        1.8,
        5.2,
      ),
    ])
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(app_model.SelectPivot(ByUnit))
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
  simulate.model(raw).query.sort_by |> should.equal(domain.SortByWinRate)
  let raw =
    simulate.message(
      raw,
      ExplorerLoaded(Ok(
        ExplorerResponse(..response, rows: list.reverse(response.rows)),
      )),
    )
  let assert [first, _] = simulate.model(raw).response.rows
  first.entity_id |> should.equal("outlier")
  let delta = click_header(raw, "Delta")
  simulate.model(delta).query.sort_by |> should.equal(SortByDelta)
  let delta = simulate.message(delta, ExplorerLoaded(Ok(response)))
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

  let backwards =
    sim
    |> simulate.event(on: dsl_input, name: "keydown", data: [
      #("key", json.string("Tab")),
      #("shiftKey", json.bool(True)),
    ])
  simulate.model(backwards).command_input |> should.equal("+ah")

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
  let trigger = query.test_id("explorer-more-filters")
  query.has(
    in: simulate.view(sim),
    matching: trigger
      |> query.and(query.attribute("aria-expanded", "false")),
  )
  |> should.be_true
  query.has(in: simulate.view(sim), matching: query.test_id("exp-region-oc1"))
  |> should.be_false
  query.has(in: simulate.view(sim), matching: query.test_id("min-sample-20"))
  |> should.be_true
  let sim =
    sim
    |> simulate.click(on: query.element(matching: trigger))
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
    matching: query.attribute("id", "hg-explorer-more-filters")
      |> query.and(query.attribute("role", "group")),
  )
  |> should.be_true
  query.has(
    in: simulate.view(sim),
    matching: query.test_id("explorer-trends-strip"),
  )
  |> should.be_true
  query.has(
    in: simulate.view(sim),
    matching: trigger
      |> query.and(query.attribute("aria-expanded", "true")),
  )
  |> should.be_true
  let closed = simulate.message(sim, app_model.GlobalEscapePressed)
  query.has(
    in: simulate.view(closed),
    matching: query.test_id("exp-region-oc1"),
  )
  |> should.be_false
  simulate.model(closed).explorer_region |> should.equal("OC1")
  simulate.model(closed).explorer_show_trends |> should.be_true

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

pub fn initial_boot_loading_shows_result_skeleton_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )

  simulate.model(sim).loading |> should.be_true
  simulate.model(sim).explorer_has_response |> should.be_false
  query.find(
    in: simulate.view(sim),
    matching: query.element(matching: query.test_id("result-skeleton")),
  )
  |> should.be_ok
}

pub fn explorer_refresh_tracks_only_the_applied_response_test() {
  let initial =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
  let indicator = query.test_id("refresh-indicator")
  let busy_table =
    query.class("hg-table-wrap")
    |> query.and(query.class("hg-refreshing"))
    |> query.and(query.attribute("aria-busy", "true"))
  query.has(in: simulate.view(initial), matching: indicator)
  |> should.be_false

  let response = ExplorerResponse(12, 4.5, 50.0, 12.5, [])
  let ready = simulate.message(initial, ExplorerLoaded(Ok(response)))
  query.has(in: simulate.view(ready), matching: indicator)
  |> should.be_false

  let revision = simulate.model(ready).explorer_response_revision
  let pending = simulate.message(ready, app_model.RetryExplorer)
  let seq = simulate.model(pending).explorer_request_seq
  let late =
    simulate.message(
      pending,
      app_model.ExplorerLoadedWithSeq(seq - 1, Ok(response)),
    )
  let late_view = simulate.view(late)
  query.has(
    in: late_view,
    matching: indicator |> query.and(query.attribute("role", "status")),
  )
  |> should.be_true
  query.has(in: late_view, matching: busy_table) |> should.be_true
  simulate.model(late).explorer_response_revision |> should.equal(revision)

  let success =
    simulate.message(late, app_model.ExplorerLoadedWithSeq(seq, Ok(response)))
  query.has(in: simulate.view(success), matching: indicator)
  |> should.be_false
  query.has(in: simulate.view(success), matching: busy_table)
  |> should.be_false
  simulate.model(success).explorer_response_revision
  |> should.equal(revision + 1)

  let failed =
    simulate.message(
      late,
      app_model.ExplorerLoadedWithSeq(seq, Error(rsvp.NetworkError)),
    )
  query.has(in: simulate.view(failed), matching: indicator)
  |> should.be_false
  query.has(in: simulate.view(failed), matching: query.test_id("panel-error"))
  |> should.be_true
  simulate.model(failed).explorer_response_revision |> should.equal(revision)
}

pub fn bookmarked_explorer_query_hydrates_before_applying_fresh_response_test() {
  let #(model, _) = hexglass_client.init(Nil)
  let #(model, _) =
    hexglass_client.update(
      model,
      app_model.StatusLoaded(Ok(api.StatusInfo("19.2", False, False, False))),
    )
  let bookmark = SavedBookmark("swr", "Cached", False, model.query)
  let cached = ExplorerResponse(12, 4.2, 50.0, 12.5, [])
  let newer = ExplorerResponse(99, 4.1, 51.0, 13.5, [])
  let other = ExplorerResponse(32, 4.3, 52.0, 14.5, [])
  let first_seq = model.explorer_request_seq
  let #(model, _) =
    hexglass_client.update(
      model,
      app_model.ExplorerLoadedWithSeq(first_seq, Ok(cached)),
    )
  let #(second, _) =
    hexglass_client.update(model, app_model.SelectMinSample(50))
  let #(second, _) =
    hexglass_client.update(
      second,
      app_model.ExplorerLoadedWithSeq(second.explorer_request_seq, Ok(other)),
    )
  let #(pending, _) = hexglass_client.update(second, LoadBookmark(bookmark))
  pending.response |> should.equal(cached)
  pending.loaded_explorer_query
  |> should.equal(Some(#(pending.query, pending.game_mode)))
  pending.loading |> should.be_true
  pending.explorer_response_revision
  |> should.equal(second.explorer_response_revision)
  explorer_request_for(second, LoadBookmark(bookmark))
  |> should.equal(json.to_string(codec.encode_explorer_query(bookmark.query)))

  let #(stale, _) =
    hexglass_client.update(
      pending,
      app_model.ExplorerLoadedWithSeq(first_seq, Ok(other)),
    )
  stale |> should.equal(pending)

  let #(fresh, _) =
    hexglass_client.update(
      stale,
      app_model.ExplorerLoadedWithSeq(pending.explorer_request_seq, Ok(newer)),
    )
  fresh.loading |> should.be_false
  fresh.response |> should.equal(newer)
  fresh.explorer_response_revision
  |> should.equal(pending.explorer_response_revision + 1)

  let #(switched_mode, _) =
    hexglass_client.update(fresh, app_model.SelectGameMode(DoubleUpMode))
  let #(switched_mode, _) =
    hexglass_client.update(
      switched_mode,
      app_model.ExplorerLoadedWithSeq(
        switched_mode.explorer_request_seq,
        Ok(other),
      ),
    )
  let #(back, _) =
    hexglass_client.update(
      switched_mode,
      app_model.SelectGameMode(fresh.game_mode),
    )
  back.response |> should.equal(newer)
}

/// Screen-flash fix: re-querying from an EMPTY prior cohort (e.g. DIAMOND+ /
/// MASTER+ with 0 rows) must keep the previous honest empty state on screen
/// while loading instead of swapping the whole workspace to the boot-time
/// skeleton and back. RANK and MIN buttons share the loading path.
pub fn refetch_from_empty_cohort_does_not_flash_skeleton_test() {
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
  // ...and the workspace must NOT swap to the boot skeleton while loading.
  query.find(
    in: simulate.view(rank_switched),
    matching: query.element(matching: query.test_id("result-skeleton")),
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
    matching: query.element(matching: query.test_id("result-skeleton")),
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

// T-141: below 980px the bookmarks sidebar is a drawer. It starts collapsed,
// and the toggle opens it (CSS hides the drawer body unless --open).
pub fn explorer_sidebar_drawer_toggles_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
  let closed = simulate.view(sim) |> element.to_string
  string.contains(closed, "class=\"hg-sidebar\"") |> should.be_true
  string.contains(closed, "aria-expanded=\"false\"") |> should.be_true

  let opened =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("explorer-sidebar-toggle")),
    )
    |> simulate.view
    |> element.to_string
  string.contains(opened, "hg-sidebar hg-sidebar--open") |> should.be_true
  string.contains(opened, "aria-expanded=\"true\"") |> should.be_true
}

// T-149: the full Explorer view (including patch, sort, mode, sub-filter and
// region) survives code → hash → code, and old HG1 codes still load.
pub fn explorer_share_view_round_trips_test() {
  let assert Ok(base) =
    explorer.decode_share_view("HG1|public_riot|unit|all|20|ALL|")
  let view =
    explorer.ShareView(
      query: domain.ExplorerQuery(
        ..base.query,
        patch: Some("19.1"),
        sort_by: domain.SortByTop4Rate,
        rank_floor: domain.DiamondPlus,
        min_sample: 50,
        filters: query_parser.parse_tokens(
          "+ezreal[shojin,-radiant]#3 !item:thiefsgloves",
        ),
      ),
      region: "EUW1",
      mode: domain.RankedMode,
      sub_filter: "3g",
    )
  let code = explorer.encode_share_view(view)
  explorer.decode_share_view(code) |> should.equal(Ok(view))
  // Through the URL hash (percent-encoded) and back.
  let hash = "#/explorer?code=" <> api.query_value(code)
  hexglass_client.parse_hash(hash) |> should.equal(app_model.ExplorerWorkspace)
  hexglass_client.hash_share_code(hash) |> should.equal(Some(code))
  // A full pasted link works too.
  hexglass_client.hash_share_code("http://localhost:1234/" <> hash)
  |> should.equal(Some(code))
}

pub fn invalid_share_code_shows_error_strip_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(app_model.ExplorerShareInputChanged("HG9|nope"))
    |> simulate.message(app_model.LoadExplorerShareCode)
    |> simulate.view
    |> element.to_string
  string.contains(html, "share-code-error") |> should.be_true
  string.contains(html, "hg-error-strip") |> should.be_true
  string.contains(html, "Invalid share code") |> should.be_true
}

pub fn share_panel_copy_buttons_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("share-copy-code")),
    )
  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "COPIED") |> should.be_true
  string.contains(html, "share-copy-link") |> should.be_true
}
