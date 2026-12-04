import app/model as app_model
import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import hexglass/domain.{ByItem, HasUnit}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import views/collab_builder

pub fn collab_builder_requires_three_units_before_showing_boards_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.CollabBuilder))
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Ahri")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Neeko")),
    )

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "Add at least 3 Collab champions (2/3)")
  |> should.be_true
  string.contains(html, "collab-recommended-boards") |> should.be_false
}

pub fn collab_builder_toggle_sona_picker_partial_banner_and_handoff_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.CollabBuilder))
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Ahri")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Neeko")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Ezreal")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Gnar")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("sona-trait-hyperpop")),
    )
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))

  let model = simulate.model(sim)
  list.length(model.collab_selected_ids) |> should.equal(4)
  model.collab_inspirations |> should.equal(20)
  model.collab_sona_trait |> should.equal("Hyperpop")

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "20/20") |> should.be_true
  string.contains(html, "4 OF 6 COLLAB CHAMPIONS ADDED") |> should.be_true
  string.contains(html, "COLLAB LOBBY RATING") |> should.be_true
  string.contains(html, "Hyperpop Sona") |> should.be_true
  string.contains(html, "FAST 10 SONA GAMEPLAN") |> should.be_true
  string.contains(html, "BEST COLLAB AUGMENTS") |> should.be_true

  // Clicking EXPLORE CARRY on the Sona capstone jumps to Explorer filtered on Sona
  let explored =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id(
        "collab-explore-collab_sona_cap_ahri",
      )),
    )

  let exp_model = simulate.model(explored)
  exp_model.mode |> should.equal(app_model.ExplorerWorkspace)
  exp_model.query.pivot |> should.equal(ByItem)
  let assert [HasUnit(unit_id, _, _, _, _)] = exp_model.query.filters
  unit_id |> should.equal("TFT19_Sona")
}

/// R4-1: the picker enforces the advertised PICK 3-6 cap — the 7th toggle is
/// refused, the counter never exceeds 6, unselected chips render disabled and
/// a pool-full note explains why.
pub fn collab_picker_caps_selection_at_six_test() {
  let pick = fn(id: String) {
    query.element(matching: query.test_id("collab-pick-" <> id))
  }
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.CollabBuilder))
    |> simulate.click(on: pick("TFT19_Elise"))
    |> simulate.click(on: pick("TFT19_Gnar"))
    |> simulate.click(on: pick("TFT19_Katarina"))
    |> simulate.click(on: pick("TFT19_Kayn"))
    |> simulate.click(on: pick("TFT19_Kennen"))
    |> simulate.click(on: pick("TFT19_Kobuko"))

  // The simulated click still dispatches on the now-disabled 7th chip (real
  // browsers swallow clicks on disabled buttons); the update guard must
  // refuse it either way.
  let capped = sim |> simulate.click(on: pick("TFT19_Lillia"))
  simulate.model(capped).collab_selected_ids
  |> list.length
  |> should.equal(6)

  let html = simulate.view(capped) |> element.to_string
  string.contains(html, "6 / 6 SELECTED") |> should.be_true
  string.contains(html, "7 / 6") |> should.be_false
  string.contains(html, "POOL FULL") |> should.be_true
  // NOTE: lustre's to_string sorts attributes alphabetically.
  string.contains(
    html,
    "aria-pressed=\"false\" class=\"hg-collab-chip\" data-test-id=\"collab-pick-TFT19_Lillia\" disabled",
  )
  |> should.be_true
  string.contains(
    html,
    "aria-pressed=\"true\" class=\"hg-collab-chip hg-collab-chip--active\" data-test-id=\"collab-pick-TFT19_Elise\" disabled",
  )
  |> should.be_false

  // Deselecting still works at the cap.
  let uncapped = capped |> simulate.click(on: pick("TFT19_Elise"))
  simulate.model(uncapped).collab_selected_ids
  |> list.length
  |> should.equal(5)
}

/// R4-2: toggles expose their state — unit chips and the Sona producer pills
/// carry aria-pressed (the cost tabs inherit it from primitives.pivot_tab).
pub fn collab_toggles_expose_aria_pressed_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.CollabBuilder))
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Ahri")),
    )

  let html = simulate.view(sim) |> element.to_string
  // NOTE: lustre's to_string sorts attributes alphabetically.
  string.contains(
    html,
    "aria-pressed=\"true\" class=\"hg-collab-chip hg-collab-chip--active\" data-test-id=\"collab-pick-TFT19_Ahri\"",
  )
  |> should.be_true
  string.contains(
    html,
    "aria-pressed=\"false\" class=\"hg-collab-chip\" data-test-id=\"collab-pick-TFT19_Neeko\"",
  )
  |> should.be_true

  // Sona producer pills render with the solver output (3+ picked).
  let with_results =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Neeko")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("collab-pick-TFT19_Ezreal")),
    )
  let results_html = simulate.view(with_results) |> element.to_string
  string.contains(
    results_html,
    "aria-pressed=\"true\" class=\"hg-tab hg-tab--active\" data-test-id=\"sona-trait-auto\"",
  )
  |> should.be_true
  string.contains(
    results_html,
    "aria-pressed=\"false\" class=\"hg-tab\" data-test-id=\"sona-trait-hyperpop\"",
  )
  |> should.be_true
}

// T-151: a board survives code → link → board, and a bad link falls back to
// the empty board with a notice.
pub fn collab_board_code_round_trips_test() {
  let board =
    collab_builder.Board(
      selected_ids: ["TFT19_Elise", "TFT19_Gnar", "TFT19_Katarina"],
      inspirations: 4,
      sona_trait: "Arcanist",
    )
  let code = collab_builder.encode_board(board)
  code |> should.equal("HC1|4|Arcanist|Elise,Gnar,Katarina")
  collab_builder.decode_board(code) |> should.equal(Ok(board))
  collab_builder.decode_board("HC1|99|-|Elise") |> should.equal(Error(Nil))
  collab_builder.decode_board("HC1|1|-|NotAUnit") |> should.equal(Error(Nil))

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged(
      "#/collab?code=HC1%7C4%7CArcanist%7CElise%2CGnar%2CKatarina",
    ))
  let model = simulate.model(sim)
  model.mode |> should.equal(app_model.CollabBuilder)
  model.collab_selected_ids
  |> should.equal(["TFT19_Elise", "TFT19_Gnar", "TFT19_Katarina"])
  model.collab_inspirations |> should.equal(4)
  hexglass_client.collab_hash(model)
  |> hexglass_client.hash_share_code
  |> should.equal(Ok(code) |> option_from_result)
  simulate.view(sim)
  |> element.to_string
  |> string.contains("collab-copy-share")
  |> should.be_true
}

pub fn bad_collab_link_starts_empty_with_notice_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged("#/collab?code=garbage"))
  simulate.model(sim).collab_selected_ids |> should.equal([])
  simulate.view(sim)
  |> element.to_string
  |> string.contains("collab-link-notice")
  |> should.be_true
}

fn option_from_result(r: Result(a, Nil)) -> option.Option(a) {
  option.from_result(r)
}
