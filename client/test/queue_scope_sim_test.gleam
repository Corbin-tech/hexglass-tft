//// T-154: every surface scopes honestly by queue. A queue with no synced
//// matches shows the empty state and no numbers.

import app/model as app_model
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

fn html_of(sim) -> String {
  simulate.view(sim) |> element.to_string
}

pub fn explorer_double_up_with_no_rows_shows_empty_state_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.message(app_model.SelectGameMode(domain.DoubleUpMode))
    |> simulate.message(
      app_model.ExplorerLoaded(
        Ok(domain.ExplorerResponse(0, 0.0, 0.0, 0.0, [])),
      ),
    )
    |> html_of
  string.contains(html, "NO DOUBLE UP MATCHES SYNCED YET") |> should.be_true
  string.contains(html, "mode-hyper-roll") |> should.be_true
}

pub fn comps_hyper_roll_with_no_rows_shows_empty_state_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.SelectGameMode(domain.HyperRollMode))
    |> simulate.message(app_model.CompsLoaded(Ok(domain.CompsResponse(0, []))))
    |> html_of
  string.contains(html, "NO HYPER ROLL MATCHES SYNCED YET") |> should.be_true
}

pub fn ladder_shows_ranked_queue_chip_test() {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.click(on: query.element(matching: query.test_id("nav-ladder")))
  |> html_of
  |> string.contains("QUEUE · RANKED")
  |> should.be_true
}
