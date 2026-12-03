import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ByItem, HasUnit}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn collab_builder_requires_three_units_before_showing_boards_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.CollabBuilder,
    ))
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
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.CollabBuilder,
    ))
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
  exp_model.mode |> should.equal(hexglass_client.ExplorerWorkspace)
  exp_model.query.pivot |> should.equal(ByItem)
  let assert [HasUnit(unit_id, _, _, _, _)] = exp_model.query.filters
  unit_id |> should.equal("TFT19_Sona")
}
