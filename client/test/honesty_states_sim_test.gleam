//// T-148: seeded study rosters carry a DEMO badge, and news and augments
//// show the Lumen loading state while their fetch is in flight.

import app/model as app_model
import gleam/string
import gleeunit/should
import hexglass/study_group
import hexglass_client
import lustre/dev/simulate
import lustre/element

fn view_of(mode: app_model.ViewMode) -> String {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(mode))
  |> simulate.view
  |> element.to_string
}

pub fn seeded_study_roster_shows_demo_badge_test() {
  study_group.is_seeded_roster(study_group.initial_group_state().members)
  |> should.be_true
  study_group.is_seeded_roster([]) |> should.be_false
  view_of(app_model.StudyGroup)
  |> string.contains("study-demo-badge")
  |> should.be_true
}

pub fn news_shows_lumen_loading_state_test() {
  let html = view_of(app_model.NewsFeed)
  string.contains(html, "FETCHING TFT NEWS") |> should.be_true
}

pub fn augments_loading_uses_lumen_state_test() {
  let html = view_of(app_model.AugmentsView)
  string.contains(html, "augment-tiers-loading") |> should.be_true
  string.contains(html, "LOADING TIER LIST") |> should.be_true
  string.contains(html, "LOADING TIER LIST…") |> should.be_false
}
