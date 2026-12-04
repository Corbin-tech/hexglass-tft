import app/model.{
  CompactOverlayHud, ExplorerLoaded, GlobalEscapePressed, SelectHudOpacity,
  ToggleHudExplorerDrawer, ToggleViewMode,
} as app_model
import gleam/json
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain.{
  ByAugment, ByCarryTrio, ByHolder, ByItem, ByTrait, ByUnit, CleanSample,
  ExplorerResponse, HasItem, HasTrait, HasUnit, StatBucket,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import rsvp
import views/hud_strip.{Opacity70, Opacity85}

@external(javascript, "./tauri_shortcut_test_ffi.mjs", "simulate_native_shortcut")
fn simulate_native_shortcut(initial: a, toggle: fn(a) -> a) -> #(a, a, a, Bool)

@external(javascript, "./storage_test_ffi.mjs", "with_storage")
fn with_storage(run: fn() -> a) -> a

fn key(sim, test_id: String, name: String) {
  simulate.event(
    sim,
    on: query.element(matching: query.test_id(test_id)),
    name: "keydown",
    data: [#("key", json.string(name))],
  )
}

fn hud_bucket(id: String) {
  StatBucket(id, "Test row", 8, 3.4, -0.45, 3.62, 75.0, 25.0, 66.7, 0.6, 3.92)
}

pub fn hud_holders_shortcut_requires_one_board_item_and_drills_to_items_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleHudExplorerDrawer)
  let disabled =
    query.test_id("pivot-holders") |> query.and(query.attribute("disabled", ""))
  query.has(in: simulate.view(open), matching: disabled) |> should.be_true
  simulate.model(key(open, "hud-explorer-drawer", "5")).query
  |> should.equal(simulate.model(open).query)
  let picked =
    open
    |> simulate.message(app_model.AddGuidedFilter(HasItem("shojin", None)))
    |> key("hud-explorer-drawer", "5")
  simulate.model(picked).query.pivot
  |> should.equal(ByHolder("shojin"))
  let loaded =
    simulate.message(
      picked,
      ExplorerLoaded(
        Ok(
          ExplorerResponse(12, 3.85, 66.7, 25.0, [
            hud_bucket("TFT19_Ezreal"),
          ]),
        ),
      ),
    )
  let drilled = key(loaded, "hud-row-TFT19_Ezreal", "Enter")
  simulate.model(drilled).query.pivot |> should.equal(ByItem)
  let assert [
    HasItem("shojin", None),
    HasUnit("TFT19_Ezreal", _, _, _, _),
    HasItem("shojin", Some("TFT19_Ezreal")),
  ] = simulate.model(drilled).query.filters
}

pub fn hud_keeps_saved_augments_until_an_explicit_pivot_selection_test() {
  with_storage(fn() {
    let explorer =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(app_model.SelectPivot(ByAugment))
      |> simulate.message(
        ExplorerLoaded(
          Ok(
            ExplorerResponse(12, 3.85, 66.7, 25.0, [
              hud_bucket("TFT_Augment_Test"),
            ]),
          ),
        ),
      )
    let open = simulate.message(explorer, ToggleHudExplorerDrawer)
    simulate.model(open).query |> should.equal(simulate.model(explorer).query)
    simulate.model(open).explorer_request_seq
    |> should.equal(simulate.model(explorer).explorer_request_seq)
    query.has(
      in: simulate.view(open),
      matching: query.test_id("hud-explorer-unsupported-pivot"),
    )
    |> should.be_true
    query.has(
      in: simulate.view(open),
      matching: query.test_id("hud-row-TFT_Augment_Test"),
    )
    |> should.be_false
    let drilled =
      simulate.message(open, app_model.HudDrillDown("TFT_Augment_Test"))
    simulate.model(drilled).query |> should.equal(simulate.model(open).query)
    let closed = simulate.message(open, GlobalEscapePressed)
    simulate.model(closed).query.pivot |> should.equal(ByAugment)
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.query.pivot |> should.equal(ByAugment)

    let changed =
      closed
      |> simulate.message(ToggleHudExplorerDrawer)
      |> key("hud-explorer-drawer", "1")
    simulate.model(changed).query.pivot |> should.equal(ByItem)
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.query.pivot |> should.equal(ByItem)
  })
}

pub fn hud_carry_and_pivot_shortcuts_reset_the_previous_view_sub_filter_test() {
  let selected =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectPivot(ByUnit))
    |> simulate.message(app_model.SelectExplorerSubFilter("4"))
    |> simulate.message(ToggleHudExplorerDrawer)
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-carry-search")),
      value: "ezreal",
    )
    |> key("hud-carry-search", "Enter")
  simulate.model(selected).query.pivot |> should.equal(ByItem)
  simulate.model(selected).explorer_sub_filter |> should.equal("all")

  let traits =
    selected
    |> simulate.message(app_model.SelectExplorerSubFilter("regular"))
    |> key("hud-explorer-drawer", "4")
  simulate.model(traits).query.pivot |> should.equal(ByTrait)
  simulate.model(traits).explorer_sub_filter |> should.equal("all")
}

pub fn hud_keyboard_selects_a_carry_and_replaces_old_holder_filters_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleHudExplorerDrawer)
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-explorer-input")),
      value: "+jinx +ahri item:TFT_Item_InfinityEdge@jinx clean:sample@ahri trait:TFT19_Arcanist",
    )
    |> simulate.message(app_model.SubmitCommandFilters)
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-carry-search")),
      value: "ezreal",
    )
  query.has(
    in: simulate.view(open),
    matching: query.test_id("hud-carry-search")
      |> query.and(query.attribute("role", "combobox")),
  )
  |> should.be_true
  let picked =
    open
    |> key("hud-carry-search", "ArrowDown")
    |> key("hud-carry-search", "Enter")
  let assert [HasTrait(_, _, _), HasUnit("TFT19_Ezreal", _, _, _, _)] =
    simulate.model(picked).query.filters
  simulate.model(picked).query.pivot |> should.equal(ByItem)
  let traits = key(picked, "hud-explorer-drawer", "4")
  simulate.model(traits).query.pivot |> should.equal(ByTrait)
  let typing =
    simulate.event(
      traits,
      on: query.element(matching: query.test_id("hud-explorer-drawer")),
      name: "keydown",
      data: [
        #("key", json.string("1")),
        #("target", json.object([#("tagName", json.string("INPUT"))])),
      ],
    )
  simulate.model(typing).query.pivot |> should.equal(ByTrait)
  let closed = simulate.message(traits, GlobalEscapePressed)
  simulate.model(closed).query |> should.equal(simulate.model(traits).query)
}

pub fn hud_keyboard_build_drill_down_backspace_keeps_carry_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleHudExplorerDrawer)
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-carry-search")),
      value: "ezreal",
    )
    |> key("hud-carry-search", "Enter")
    |> key("hud-explorer-drawer", "2")
  let build = "ie+ie+shojin"
  let loaded =
    open
    |> simulate.message(
      ExplorerLoaded(
        Ok(
          ExplorerResponse(12, 3.85, 66.7, 25.0, [
            hud_bucket("bt+ie+shojin"),
            hud_bucket(build),
          ]),
        ),
      ),
    )
  let drilled =
    loaded
    |> key("hud-row-bt+ie+shojin", "ArrowDown")
    |> key("hud-row-" <> build, "Enter")
  let assert [HasUnit("TFT19_Ezreal", _, _, ["ie", "ie", "shojin"], [])] =
    simulate.model(drilled).query.filters
  let undone = key(drilled, "hud-carry-search", "Backspace")
  let assert [HasUnit("TFT19_Ezreal", _, _, [], [])] =
    simulate.model(undone).query.filters
  simulate.model(undone).query |> should.equal(simulate.model(open).query)
  simulate.model(key(undone, "hud-carry-search", "Backspace")).query.filters
  |> should.equal([])
}

pub fn hud_differentiates_loading_empty_error_and_stale_rows_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleHudExplorerDrawer)
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-carry-search")),
      value: "ezreal",
    )
    |> key("hud-carry-search", "Enter")
  let has = fn(sim, id) {
    query.has(in: simulate.view(sim), matching: query.test_id(id))
  }
  has(open, "hud-explorer-loading") |> should.be_true
  let no_games =
    simulate.message(
      open,
      ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 0.0, 0.0, []))),
    )
  has(no_games, "hud-explorer-no-games") |> should.be_true
  let no_rows =
    simulate.message(
      open,
      ExplorerLoaded(Ok(ExplorerResponse(12, 3.85, 66.7, 25.0, []))),
    )
  has(no_rows, "hud-explorer-no-rows") |> should.be_true
  let loaded =
    simulate.message(
      open,
      ExplorerLoaded(
        Ok(ExplorerResponse(12, 3.85, 66.7, 25.0, [hud_bucket("ie")])),
      ),
    )
  has(loaded, "hud-row-ie") |> should.be_true
  has(loaded, "hud-pick-ie") |> should.be_true
  has(loaded, "hud-shrunk-ie") |> should.be_true
  let clicked =
    simulate.click(
      loaded,
      on: query.element(matching: query.test_id("hud-row-ie")),
    )
  let assert [HasUnit(_, _, _, _, _), HasItem("ie", Some("TFT19_Ezreal"))] =
    simulate.model(clicked).query.filters
  has(clicked, "hud-row-ie") |> should.be_false
  let failed =
    simulate.message(loaded, ExplorerLoaded(Error(rsvp.NetworkError)))
  has(failed, "panel-error") |> should.be_true
  let retried =
    simulate.click(
      failed,
      on: query.element(matching: query.test_id("panel-retry")),
    )
  has(retried, "hud-explorer-loading") |> should.be_true
  query.has(
    in: simulate.view(retried),
    matching: query.test_id("hud-row-ie")
      |> query.and(query.attribute("disabled", "")),
  )
  |> should.be_true
  let crossed = key(retried, "hud-explorer-drawer", "4")
  let after_old_reply =
    simulate.message(
      crossed,
      app_model.ExplorerLoadedWithSeq(
        simulate.model(retried).explorer_request_seq,
        Ok(ExplorerResponse(12, 3.85, 66.7, 25.0, [hud_bucket("ie")])),
      ),
    )
  has(after_old_reply, "hud-row-ie") |> should.be_false
  has(after_old_reply, "hud-explorer-loading") |> should.be_true
}

pub fn hud_drawer_toggles_clean_sample_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleViewMode)
    |> simulate.message(ToggleHudExplorerDrawer)
  let toggle = query.element(matching: query.test_id("hud-clean-sample"))
  let enabled = simulate.click(open, on: toggle)
  simulate.model(enabled).query.filters |> should.equal([CleanSample(None)])
  query.has(
    in: simulate.view(enabled),
    matching: query.test_id("hud-clean-sample")
      |> query.and(query.attribute("aria-pressed", "true")),
  )
  |> should.be_true
  simulate.model(simulate.click(enabled, on: toggle)).query.filters
  |> should.equal([])
}

pub fn hud_escape_closes_the_visible_drawer_before_the_hidden_explorer_picker_test() {
  let open =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
    |> simulate.message(app_model.ToggleFilterPicker)
    |> simulate.message(ToggleHudExplorerDrawer)
  let closed = simulate.message(open, GlobalEscapePressed)
  simulate.model(closed).hud_explorer_open |> should.be_false
  simulate.model(closed).picker_open |> should.be_true
}

pub fn hud_explorer_drawer_and_opacity_presets_test() {
  let resp =
    ExplorerResponse(12, 3.85, 66.7, 25.0, [
      StatBucket(
        "TFT19_Ezreal",
        "Ezreal",
        8,
        3.4,
        -0.45,
        3.62,
        75.0,
        25.0,
        66.7,
        0.6,
        3.92,
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Ok(resp)))
    |> simulate.message(ToggleViewMode)
    |> simulate.message(SelectHudOpacity(Opacity70))
    |> simulate.message(ToggleHudExplorerDrawer)

  let m = simulate.model(sim)
  m.mode |> should.equal(CompactOverlayHud)
  m.hud_opacity |> should.equal(Opacity70)
  m.hud_explorer_open |> should.be_true

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("hud-explorer-drawer"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("hud-row-TFT19_Ezreal"))
  |> should.be_true
  query.has(in: view, matching: query.class("hg-shell--hud-op-70"))
  |> should.be_true
  query.has(in: view, matching: query.class("hg-shell--hud--expanded"))
  |> should.be_true
  query.has(
    in: view,
    matching: query.test_id("pivot-builds")
      |> query.and(query.attribute("disabled", "")),
  )
  |> should.be_true

  // Clicking a drawer row drills down & switching opacity updates class
  let drilled =
    sim
    |> simulate.message(app_model.SelectPivot(ByItem))
    |> simulate.message(SelectHudOpacity(Opacity85))
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-explorer-input")),
      value: "+ezreal",
    )
    |> simulate.message(app_model.SubmitCommandFilters)

  let m2 = simulate.model(drilled)
  m2.hud_opacity |> should.equal(Opacity85)
  m2.query.pivot |> should.equal(ByItem)
  let assert [HasUnit("TFT19_Ezreal", _, _, _, _)] = m2.query.filters
  let builds =
    simulate.click(
      drilled,
      on: query.element(matching: query.test_id("pivot-builds")),
    )
  simulate.model(builds).query.pivot
  |> should.equal(ByCarryTrio("TFT19_Ezreal"))

  // Escape closes HUD Explorer drawer
  let closed = simulate.message(drilled, GlobalEscapePressed)
  simulate.model(closed).hud_explorer_open |> should.be_false
}

pub fn tauri_alt_e_does_not_double_toggle_and_bare_shortcuts_respect_focus_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  let #(opened, after_keydown, closed, guard_worked) =
    simulate_native_shortcut(sim, fn(sim) {
      simulate.message(sim, ToggleHudExplorerDrawer)
    })

  simulate.model(opened).mode |> should.equal(CompactOverlayHud)
  query.has(
    in: simulate.view(opened),
    matching: query.test_id("hud-explorer-drawer"),
  )
  |> should.be_true
  simulate.model(after_keydown).hud_explorer_open |> should.be_true
  simulate.model(closed).hud_explorer_open |> should.be_false
  guard_worked |> should.be_true
}

/// UX-2(c) + UX-5(a, c, d): drawer close restores prior click-through state,
/// mini rows carry hg-row--low-sample + n, HUD route round-trips, and Lumen
/// toggles compact chrome.
pub fn hud_drawer_restores_click_through_and_mini_row_low_sample_test() {
  let resp =
    ExplorerResponse(12, 3.85, 66.7, 25.0, [
      StatBucket(
        "TFT19_Ezreal",
        "Ezreal",
        8,
        3.4,
        -0.45,
        3.62,
        75.0,
        25.0,
        66.7,
        0.6,
        3.92,
      ),
    ])

  // HUD route persists across reload
  hexglass_client.route_to_slug(CompactOverlayHud)
  |> hexglass_client.parse_route
  |> should.equal(CompactOverlayHud)

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Ok(resp)))
    |> simulate.message(ToggleViewMode)
    |> simulate.message(app_model.TauriClickThroughSynced(True))
    |> simulate.message(ToggleHudExplorerDrawer)

  // Opening drawer clears click-through so user can interact
  simulate.model(sim).click_through |> should.be_false
  // Mini row carries hg-row--low-sample for n=8 < 50
  let low_mini =
    query.element(
      matching: query.test_id("hud-row-TFT19_Ezreal")
      |> query.and(query.class("hg-row--low-sample")),
    )
  query.find(in: simulate.view(sim), matching: low_mini) |> should.be_ok

  // Closing drawer restores prior click-through (True)
  let closed = simulate.message(sim, ToggleHudExplorerDrawer)
  simulate.model(closed).click_through |> should.be_true

  // Compact chrome starts collapsed and toggles via Lumen button
  query.has(
    in: simulate.view(closed),
    matching: query.test_id("hud-opacity-controls"),
  )
  |> should.be_false
  let expanded =
    closed
    |> simulate.click(
      on: query.element(matching: query.test_id("hud-lumen-toggle")),
    )
  query.has(
    in: simulate.view(expanded),
    matching: query.test_id("hud-opacity-controls"),
  )
  |> should.be_true
}
