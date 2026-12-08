//// T-108: a failed fetch shows a panel message and RETRY, never a blank view.

import api/client
import app/model.{LeaderboardLoaded, NewsLoaded} as app_model
import gleam/http/response
import gleam/list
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

pub fn first_run_skips_profile_failure_and_explicit_lookup_gets_friendly_404_test() {
  let initial = simulate.start(hexglass_client.app(), Nil)
  simulate.model(initial).player_loading |> should.be_false
  let missing =
    app_model.PlayerProfileLoaded(
      Error(rsvp.HttpError(response.new(404) |> response.set_body(""))),
    )
  let boot = simulate.message(initial, missing)
  query.has(in: simulate.view(boot), matching: query.test_id("panel-error"))
  |> should.be_false
  let failed =
    boot
    |> simulate.message(app_model.SelectViewMode(app_model.PlayerProfile))
    |> simulate.message(app_model.ConnectPlayer)
    |> simulate.message(missing)
  query.has(
    in: simulate.view(failed),
    matching: query.text(
      "We couldn't find that Riot ID in NA1 — check the name and tag.",
    ),
  )
  |> should.be_true
  let dismissed =
    simulate.click(
      failed,
      on: query.element(matching: query.test_id("panel-dismiss")),
    )
  query.has(
    in: simulate.view(dismissed),
    matching: query.test_id("panel-error"),
  )
  |> should.be_false
}

pub fn only_current_pending_explorer_request_shows_slow_status_then_retry_test() {
  let initial =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
    |> simulate.message(app_model.RetryExplorer)
  let seq = simulate.model(initial).explorer_request_seq
  let status =
    query.test_id("refresh-indicator")
    |> query.and(query.text("Still working…"))
  let stale = simulate.message(initial, app_model.ExplorerStillWorking(seq - 1))
  query.has(in: simulate.view(stale), matching: status) |> should.be_false
  let slow = simulate.message(stale, app_model.ExplorerStillWorking(seq))
  query.has(in: simulate.view(slow), matching: status) |> should.be_true
  let failed =
    simulate.message(
      slow,
      app_model.ExplorerLoadedWithSeq(seq, Error(rsvp.NetworkError)),
    )
  query.has(in: simulate.view(failed), matching: status) |> should.be_false
  query.has(in: simulate.view(failed), matching: query.test_id("panel-retry"))
  |> should.be_true
}

pub fn ladder_fetch_failure_shows_message_and_retry_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-ladder")))
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
  let html = element.to_string(simulate.view(sim))
  string.contains(html, "reach the local server") |> should.be_true
  string.contains(html, "panel-retry") |> should.be_true
}

pub fn news_bad_body_shows_bad_response_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-news")))
    |> simulate.message(NewsLoaded(Error(rsvp.BadBody)))
  let html = element.to_string(simulate.view(sim))
  string.contains(html, "sent a response we couldn") |> should.be_true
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
  string.contains(html, "LIVE DATA") |> should.be_false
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
    |> simulate.message(
      app_model.IdentityLoaded(
        Ok(
          domain.LocalIdentity("local", "Local", [
            domain.IdentityAccount(
              "Me",
              "NA1",
              "NA1",
              domain.VerifiedByDevKey,
              True,
            ),
          ]),
        ),
      ),
    )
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
  string.contains(html, "Comps failed to load: Couldn") |> should.be_true
  string.contains(html, "panel-retry") |> should.be_true
}

pub fn augments_fetch_failure_shows_strip_and_retry_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
    |> element.to_string
  string.contains(html, "reach the local server") |> should.be_true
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

// T-147: every route slug is reachable from the topbar (incl. the MORE
// menu) or the footer.
pub fn every_route_is_linked_from_topbar_or_footer_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-more")))
    |> simulate.view
    |> element.to_string
  let links = [
    #("home", ["nav-home", "footer-link-home"]),
    #("augments", ["nav-augments", "footer-link-augments"]),
    #("comps", ["nav-comps", "footer-link-comps"]),
    #("off-meta", ["nav-off-meta", "footer-link-off-meta"]),
    #("collab", ["nav-collab", "footer-link-collab"]),
    #("ladder", ["nav-ladder", "footer-link-ladder"]),
    #("profile", ["nav-profile", "footer-link-profile"]),
    #("study", ["nav-study", "footer-link-study"]),
    #("news", ["nav-news", "footer-link-news"]),
    #("fundamentals", ["nav-field-manual", "footer-link-fundamentals"]),
    #("explorer", ["nav-explorer", "footer-link-explorer"]),
    #("trust", ["nav-trust", "footer-link-trust"]),
    #("about", ["nav-about", "footer-link-about"]),
  ]
  list.each(links, fn(entry) {
    let #(slug, ids) = entry
    // The slug must parse to a real route (not the HOME fallback) ...
    case slug {
      "home" -> Nil
      _ ->
        { hexglass_client.parse_route(slug) != app_model.HomeView }
        |> should.be_true
    }
    // ... and both the topbar and the footer must link it.
    list.each(ids, fn(id) {
      string.contains(html, "data-test-id=\"" <> id <> "\"")
      |> should.be_true
    })
  })
}

// T-153: the trust page renders its three sections from #/trust.
pub fn trust_page_renders_test() {
  hexglass_client.parse_route("trust") |> should.equal(app_model.TrustView)
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged("#/trust"))
    |> simulate.view
    |> element.to_string
  string.contains(html, "trust-compliance") |> should.be_true
  string.contains(html, "trust-method") |> should.be_true
  string.contains(html, "trust-comparison") |> should.be_true
  string.contains(html, "As of 2026-12-02") |> should.be_true
}

// The about page renders from #/about and links to the trust page.
pub fn about_page_renders_test() {
  hexglass_client.parse_route("about") |> should.equal(app_model.AboutView)
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged("#/about"))
    |> simulate.view
    |> element.to_string
  string.contains(html, "about-page") |> should.be_true
  string.contains(html, "about-open-trust") |> should.be_true
}
