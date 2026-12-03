import app/model.{
  CloseAugmentPopup, ExplorerLoaded, OpenAugmentPopup, PopupPickAugment,
  ToggleOcrOptIn, ToggleViewMode,
}
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ExplorerResponse, Stage21, Stage32, StatBucket}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn augment_tier_popup_ocr_opt_in_and_pick_test() {
  let personal =
    ExplorerResponse(10, 4.1, 60.0, 20.0, [
      StatBucket(
        "tft19_augment_cursedcrown",
        "Cursed Crown",
        4,
        3.25,
        -0.85,
        3.6,
        75.0,
        25.0,
        40.0,
        0.85,
        4.03,
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Ok(personal)))
    |> simulate.message(ToggleViewMode)

  // Opt-in OCR defaults to OFF for Riot TOS compliance
  simulate.model(sim).ocr_opt_in |> should.be_false

  let opened =
    sim
    |> simulate.message(ToggleOcrOptIn)
    |> simulate.message(
      OpenAugmentPopup([
        "tft19_augment_cursedcrown",
        "tft19_augment_pandorasitems",
        "tft19_augment_healingorbsii",
      ]),
    )

  simulate.model(opened).ocr_opt_in |> should.be_true
  simulate.model(opened).augment_popup_open |> should.be_true

  let view = simulate.view(opened)
  query.has(in: view, matching: query.test_id("augment-tier-popup"))
  |> should.be_true
  query.has(
    in: view,
    matching: query.test_id("popup-card-tft19_augment_cursedcrown"),
  )
  |> should.be_true
  // T-106: in game the popup only logs the pick. No tier crest and no
  // personal stats are shown while the player chooses (Hard Invariant #1).
  query.has(in: view, matching: query.text("3.25 avg · 4g"))
  |> should.be_false
  let html = element.to_string(view)
  string.contains(html, "hg-tier-crest") |> should.be_false
  string.contains(html, "PERSONAL LEDGER") |> should.be_false

  // Picking Cursed Crown logs it at 2-1, tags the other 2 as offered, and closes popup
  let picked =
    opened
    |> simulate.message(PopupPickAugment("tft19_augment_cursedcrown"))

  let m = simulate.model(picked)
  m.augment_popup_open |> should.be_false
  m.logger_stage |> should.equal(Stage32)
  let assert [pick] = m.session_picks
  pick.stage |> should.equal(Stage21)
  pick.picked_augment_id |> should.equal("tft19_augment_cursedcrown")
  list.length(pick.offered_augment_ids) |> should.equal(3)

  // Re-open & close with CloseAugmentPopup
  let closed =
    picked
    |> simulate.message(OpenAugmentPopup([]))
    |> simulate.message(CloseAugmentPopup)
  simulate.model(closed).augment_popup_open |> should.be_false
}
