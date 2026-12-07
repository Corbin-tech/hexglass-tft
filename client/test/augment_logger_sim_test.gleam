import app/model.{
  CompactOverlayHud, OpenAugmentLogger, ToggleClickThrough, ToggleViewMode,
}
import gleam/json
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{Stage21, Stage32, Stage42}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn augment_logger_2_1_to_4_2_keyboard_sequence_test() {
  let search_input =
    query.element(matching: query.test_id("logger-search-input"))

  // Start in Compact HUD with click-through locked
  let hud_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleViewMode)
    |> simulate.message(ToggleClickThrough)

  simulate.model(hud_sim).mode |> should.equal(CompactOverlayHud)
  simulate.model(hud_sim).click_through |> should.be_true

  // Verify HUD renders [LOCKED · Alt+X] indicator and 0/3 augment count
  query.has(
    in: simulate.view(hud_sim),
    matching: query.test_id("hud-lock-indicator")
      |> query.and(query.class("hg-hud-lock--locked")),
  )
  |> should.be_true

  // Stage 2-1: Open logger (unlocks click-through), Tab tags unpicked offer, Enter logs pick
  let after_2_1 =
    hud_sim
    |> simulate.message(OpenAugmentLogger)
    |> simulate.input(on: search_input, value: "cursed")
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Tab")),
    ])
    |> simulate.input(on: search_input, value: "pan")
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Enter")),
    ])

  let m1 = simulate.model(after_2_1)
  m1.logger_open |> should.be_false
  m1.click_through |> should.be_true
  m1.logger_stage |> should.equal(Stage32)
  let assert [pick1] = m1.session_picks
  pick1.stage |> should.equal(Stage21)
  pick1.picked_augment_id |> should.equal("tft19_augment_pandorasitems")
  pick1.session_id |> should.equal(m1.session_id)
  { pick1.captured_at_unix > 0 } |> should.be_true
  { m1.session_id != "session_live_1" } |> should.be_true
  list.contains(pick1.offered_augment_ids, "tft19_augment_cursedcrown")
  |> should.be_true

  // Stage 3-2: Open logger (auto-selects 3-2), Enter logs Healing Orbs II
  let after_3_2 =
    after_2_1
    |> simulate.message(OpenAugmentLogger)
    |> simulate.input(on: search_input, value: "healing")
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Enter")),
    ])

  let m2 = simulate.model(after_3_2)
  m2.logger_stage |> should.equal(Stage42)
  list.length(m2.session_picks) |> should.equal(2)

  // Stage 4-2: Open logger (auto-selects 4-2), Enter logs Cybernetic Uplink III
  let after_4_2 =
    after_3_2
    |> simulate.message(OpenAugmentLogger)
    |> simulate.input(on: search_input, value: "uplink iii")
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Enter")),
    ])

  let m3 = simulate.model(after_4_2)
  list.length(m3.session_picks) |> should.equal(3)
  let assert [_, _, pick3] = m3.session_picks
  pick3.stage |> should.equal(Stage42)
  pick3.picked_augment_id |> should.equal("tft19_augment_cyberneticuplinkiii")
}

pub fn augment_logger_results_live_region_and_stage_group_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleViewMode)
    |> simulate.message(OpenAugmentLogger)

  let html = simulate.view(sim) |> element.to_string
  // P3: the results region announces query updates politely.
  string.contains(html, "aria-live=\"polite\"") |> should.be_true
  // P1: the 2-1/3-2/4-2 chips are a labelled group with pressed states.
  string.contains(html, "aria-label=\"Augment stage\"") |> should.be_true
  string.contains(html, "aria-pressed=\"true\"") |> should.be_true
  string.contains(html, "aria-pressed=\"false\"") |> should.be_true

  let escaped =
    sim
    |> simulate.event(
      on: query.element(matching: query.test_id("logger-search-input")),
      name: "keydown",
      data: [#("key", json.string("Escape"))],
    )
  simulate.model(escaped).logger_open |> should.be_false
  list.length(simulate.model(escaped).session_picks) |> should.equal(0)
}

pub fn hud_recipe_lookup_and_escape_close_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleViewMode)
    |> simulate.click(
      on: query.element(matching: query.test_id("hud-lumen-toggle")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("hud-mod-recipes")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("hud-recipe-input")),
      value: "tear",
    )

  query.has(in: simulate.view(sim), matching: query.text("Spear of Shojin"))
  |> should.be_true

  // Escape closes Augment Logger without logging a pick
  let search_input =
    query.element(matching: query.test_id("logger-search-input"))
  let escaped =
    sim
    |> simulate.message(OpenAugmentLogger)
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Escape")),
    ])

  simulate.model(escaped).logger_open |> should.be_false
  list.length(simulate.model(escaped).session_picks) |> should.equal(0)
}

pub fn game_end_rotates_augment_session_and_clears_picks_test() {
  let search_input =
    query.element(matching: query.test_id("logger-search-input"))
  let picked =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(OpenAugmentLogger)
    |> simulate.input(on: search_input, value: "pan")
    |> simulate.event(on: search_input, name: "keydown", data: [
      #("key", json.string("Enter")),
    ])

  let before = simulate.model(picked)
  list.length(before.session_picks) |> should.equal(1)

  let after = simulate.message(picked, model.TauriGameEnded)
  let model_after = simulate.model(after)
  model_after.session_picks |> should.equal([])
  { model_after.session_id != before.session_id } |> should.be_true
  model_after.logger_stage |> should.equal(Stage21)
}
