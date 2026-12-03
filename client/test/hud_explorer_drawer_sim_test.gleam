import gleeunit/should
import hexglass/domain.{
  ByCarryTrio, ByItem, ExplorerResponse, HasUnit, StatBucket,
}
import hexglass_client.{
  CompactOverlayHud, ExplorerLoaded, GlobalEscapePressed, SelectHudOpacity,
  ToggleHudExplorerDrawer, ToggleViewMode,
}
import lustre/dev/query
import lustre/dev/simulate
import views/hud_strip.{Opacity70, Opacity85}

@external(javascript, "./tauri_shortcut_test_ffi.mjs", "simulate_native_shortcut")
fn simulate_native_shortcut(initial: a, toggle: fn(a) -> a) -> #(a, a, a)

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
    |> simulate.message(hexglass_client.SelectPivot(ByItem))
    |> simulate.message(SelectHudOpacity(Opacity85))
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-explorer-input")),
      value: "+ezreal",
    )
    |> simulate.message(hexglass_client.SubmitCommandFilters)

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

pub fn tauri_alt_e_toggles_drawer_without_a_duplicate_browser_toggle_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  let #(opened, after_keydown, closed) =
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
}
