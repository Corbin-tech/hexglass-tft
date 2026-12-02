import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ByItem, HasUnit}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn collab_builder_toggle_sona_tracker_and_handoff_test() {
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
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))
    |> simulate.click(on: query.element(matching: query.test_id("sona-inc-5")))

  let model = simulate.model(sim)
  list.length(model.collab_selected_ids) |> should.equal(3)
  model.collab_inspirations |> should.equal(20)

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "20/20") |> should.be_true
  string.contains(html, "hg-stage-pill--done") |> should.be_true
  string.contains(html, "Fast 8 Collab Tempo") |> should.be_true
  string.contains(html, "Fast 10 Sona Capstone") |> should.be_true

  // Clicking EXPLORE CARRY jumps to Explorer filtered on Ahri
  let explored =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id(
        "collab-explore-collab_tempo_ahri",
      )),
    )

  let exp_model = simulate.model(explored)
  exp_model.mode |> should.equal(hexglass_client.ExplorerWorkspace)
  exp_model.query.pivot |> should.equal(ByItem)
  let assert [HasUnit(unit_id, _, _, _, _)] = exp_model.query.filters
  unit_id |> should.equal("TFT19_Ahri")
}
