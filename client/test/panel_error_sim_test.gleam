//// T-108: a failed fetch shows a panel message and RETRY, never a blank view.

import api/client
import app/model.{LeaderboardLoaded, NewsLoaded} as app_model
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import rsvp

pub fn error_label_maps_rsvp_errors_test() {
  client.error_label(rsvp.NetworkError) |> should.equal("API OFFLINE")
  client.error_label(rsvp.BadBody) |> should.equal("BAD RESPONSE")
}

pub fn ladder_fetch_failure_shows_message_and_retry_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-ladder")))
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
  let html = element.to_string(simulate.view(sim))
  string.contains(html, "API OFFLINE") |> should.be_true
  string.contains(html, "panel-retry") |> should.be_true
}

pub fn news_bad_body_shows_bad_response_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-news")))
    |> simulate.message(NewsLoaded(Error(rsvp.BadBody)))
  let html = element.to_string(simulate.view(sim))
  string.contains(html, "BAD RESPONSE") |> should.be_true
}

// T-093: while the API serves demo rows, the UI says so and never claims
// live telemetry.
pub fn demo_data_status_replaces_telemetry_live_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(
      app_model.StatusLoaded(
        Ok(client.StatusInfo(
          active_patch: "19.1",
          riot_api_configured: False,
          cdragon_cached: True,
          demo_data: True,
        )),
      ),
    )
    |> simulate.view
    |> element.to_string
  string.contains(html, "DEMO DATA") |> should.be_true
  string.contains(html, "TELEMETRY LIVE") |> should.be_false
}

// T-091: a demo ladder says DEMO, and unknown ledger stats read "—".
pub fn demo_ladder_shows_badge_and_unknown_stats_test() {
  let entry =
    domain.LeaderboardEntry(
      rank: 1,
      game_name: "Demo Player 1",
      tag_line: "DEMO",
      region: "NA1",
      lp: 1488,
      tier_label: "DEMO",
      games: 0,
      avg_place: 0.0,
      top4_rate: 0.0,
      win_rate: 0.0,
      top_units: [],
    )
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-ladder")))
    |> simulate.message(
      LeaderboardLoaded(
        Ok(domain.LeaderboardResponse(
          region: "ALL",
          entries: [entry],
          source: "demo",
        )),
      ),
    )
    |> simulate.view
    |> element.to_string
  string.contains(html, "ladder-demo-badge") |> should.be_true
  string.contains(html, "0.00%") |> should.be_false
}

// T-100: saving the looked-up Riot ID as the local profile shows it.
pub fn saved_local_profile_is_shown_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-profile")))
    |> simulate.message(app_model.LocalProfileSaved(Ok("Me#NA1")))
    |> simulate.view
    |> element.to_string
  string.contains(html, "profile-set-local") |> should.be_true
  string.contains(html, "MY PROFILE · Me#NA1") |> should.be_true
}

// T-145: comps and augments use the same error strip with RETRY.
pub fn comps_fetch_failure_shows_strip_and_retry_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
    |> element.to_string
  string.contains(html, "Comps failed to load: API OFFLINE") |> should.be_true
  string.contains(html, "panel-retry") |> should.be_true
}

pub fn augments_fetch_failure_shows_strip_and_retry_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
    |> element.to_string
  string.contains(html, "API OFFLINE") |> should.be_true
  string.contains(html, "panel-retry") |> should.be_true
}

// T-146: ladder region chips use the canonical platform IDs.
pub fn ladder_region_chips_use_platform_ids_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-ladder")))
    |> simulate.view
    |> element.to_string
  string.contains(html, "region-na1") |> should.be_true
  string.contains(html, "region-euw1") |> should.be_true
  string.contains(html, ">NA</button>") |> should.be_false
}
