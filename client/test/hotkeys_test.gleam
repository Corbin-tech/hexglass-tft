//// T-144: Browser hotkey parity tests — every advertised browser hotkey
//// (`Cmd+K`/`Ctrl+K`, `Alt+T`, `Alt+E`, `Alt+A`, `Alt+Shift+A`, `Escape`)
//// dispatches a live state transition in the Lustre application.

import app/model as app_model
import gleam/option.{Some}
import gleam/string
import gleeunit/should
import hexglass_client
import lustre/dev/simulate
import lustre/element

@external(javascript, "./hotkeys_test_ffi.mjs", "simulate_omnibox_return_focus")
fn simulate_omnibox_return_focus(
  capture: fn() -> fn() -> Nil,
) -> #(String, String, String)

pub fn omnibox_shortcut_remembers_original_focus_test() {
  simulate_omnibox_return_focus(fn() {
    let sim =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(app_model.OpenOmnibox)
    let assert Some(restore) = simulate.model(sim).omnibox_return_focus
    restore
  })
  |> should.equal(#("query", "search", "search"))
}

pub fn browser_hotkeys_dispatch_live_transitions_test() {
  // Alt+T -> ToggleViewMode switches between workspace and HUD.
  let sim_hud =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.ToggleViewMode)
  let hud_html = sim_hud |> simulate.view |> element.to_string
  string.contains(hud_html, "hud-strip") |> should.be_true
  // Alt+T is advertised on the HUD topbar and toggles back out.
  string.contains(hud_html, "Alt+T") |> should.be_true
  let sim_back = sim_hud |> simulate.message(app_model.ToggleViewMode)
  string.contains(sim_back |> simulate.view |> element.to_string, "hud-strip")
  |> should.be_false

  // Alt+A -> OpenAugmentLogger opens the logger modal; Escape closes it.
  let sim_logger =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenAugmentLogger)
  string.contains(
    sim_logger |> simulate.view |> element.to_string,
    "augment-logger",
  )
  |> should.be_true
  let sim_logger_closed =
    sim_logger |> simulate.message(app_model.GlobalEscapePressed)
  string.contains(
    sim_logger_closed |> simulate.view |> element.to_string,
    "augment-logger",
  )
  |> should.be_false

  // Alt+Shift+A -> OpenAugmentPopup([]) opens the popup; Escape closes it.
  let sim_popup =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenAugmentPopup([]))
  let popup_html = sim_popup |> simulate.view |> element.to_string
  string.contains(popup_html, "augment-tier-popup") |> should.be_true
  string.contains(popup_html, "Alt+Shift+A") |> should.be_true
  let sim_popup_closed =
    sim_popup |> simulate.message(app_model.GlobalEscapePressed)
  string.contains(
    sim_popup_closed |> simulate.view |> element.to_string,
    "augment-tier-popup",
  )
  |> should.be_false

  // Alt+E -> ToggleHudExplorerDrawer opens the in-overlay explorer drawer.
  let sim_drawer =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.ToggleHudExplorerDrawer)
  let drawer_html = sim_drawer |> simulate.view |> element.to_string
  string.contains(drawer_html, "hud-explorer-drawer") |> should.be_true
  string.contains(drawer_html, "Alt+E") |> should.be_true

  // Cmd+K / Ctrl+K -> OpenOmnibox opens the omnibox modal.
  let sim_omni =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenOmnibox)
  string.contains(
    sim_omni |> simulate.view |> element.to_string,
    "omnibox-input",
  )
  |> should.be_true
}
