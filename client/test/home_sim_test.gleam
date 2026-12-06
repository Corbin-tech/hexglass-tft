import api/client as api
import app/model.{
  CatalogLoaded, CompsLoaded, ConditionalComps, ExplorerLoaded,
  ExplorerWorkspace, HomeView, LeaderboardLoaded, MetaComps, NewsFeed,
  RouteHashChanged, SelectPatch, SelectPivot, ToggleViewMode,
} as app_model
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByAugment, ByHolder, ByItem, ByUnit, CompsResponse, ExplorerQuery,
  ExplorerResponse, HasItem, HasUnit, LeaderboardResponse, LocalPersonal,
  NewsResponse, SortByAvgPlace, StatBucket,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import rsvp
import support_dom

/// T-059 acceptance: the app lands on a flat HOME hero with two-tone
/// wordmark, trust line, live KPI strip, grouped nav and a patch badge.
pub fn home_landing_renders_hero_and_nav_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)

  let model = simulate.model(sim)
  model.mode |> should.equal(HomeView)

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("home-hero"))
  |> should.be_true
  query.has(in: view, matching: query.class("hg-hero-word-glass"))
  |> should.be_true
  query.has(
    in: view,
    matching: query.text(
      "Compare TFT comps and items. See what worked in your matches.",
    ),
  )
  |> should.be_true
  query.has(in: view, matching: query.class("hg-trust-line"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("home-kpi-strip"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("home-search-trigger"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("home-ladder-card"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("home-news-card"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("patch-badge"))
  |> should.be_true

  // Consolidated 6-hub topbar nav: HOME | COMPS | EXPLORER | LADDER | PROFILE | NEWS
  let assert Ok(_) =
    list.try_each(
      ["home", "comps", "explorer", "ladder", "profile", "news"],
      fn(tab) {
        case query.has(in: view, matching: query.test_id("nav-" <> tab)) {
          True -> Ok(Nil)
          False -> Error(Nil)
        }
      },
    )
}

pub fn consolidated_hub_subnav_routes_correctly_test() {
  // COMPS hub exposes META COMPS, OFF-META, COLLAB, and AUGMENTS sub-tabs
  let comps_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-comps")))
  let comps_view = simulate.view(comps_sim)
  query.has(in: comps_view, matching: query.test_id("hub-subnav-comps"))
  |> should.be_true
  query.has(in: comps_view, matching: query.test_id("nav-off-meta"))
  |> should.be_true
  query.has(in: comps_view, matching: query.test_id("nav-collab"))
  |> should.be_true
  query.has(in: comps_view, matching: query.test_id("nav-augments"))
  |> should.be_true

  // UX-7 (c): the active topbar tab and the active hub subnav tab carry
  // aria-current="page"; inactive siblings do not.
  query.find(
    in: comps_view,
    matching: query.element(
      matching: query.test_id("nav-comps")
      |> query.and(query.attribute("aria-current", "page")),
    ),
  )
  |> should.be_ok
  query.find(
    in: comps_view,
    matching: query.element(
      matching: query.test_id("nav-meta-comps")
      |> query.and(query.attribute("aria-current", "page")),
    ),
  )
  |> should.be_ok
  query.has(
    in: comps_view,
    matching: query.test_id("nav-off-meta")
      |> query.and(query.attribute("aria-current", "page")),
  )
  |> should.be_false

  let off_meta_sim =
    comps_sim
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-off-meta")),
    )
  simulate.model(off_meta_sim).mode |> should.equal(ConditionalComps)

  // PROFILE hub exposes MY PROFILE and STUDY GROUP sub-tabs
  let profile_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(on: query.element(matching: query.test_id("nav-profile")))
  let profile_view = simulate.view(profile_sim)
  query.has(in: profile_view, matching: query.test_id("hub-subnav-profile"))
  |> should.be_true
  query.has(in: profile_view, matching: query.test_id("nav-study"))
  |> should.be_true

  let study_sim =
    profile_sim
    |> simulate.click(on: query.element(matching: query.test_id("nav-study")))
  simulate.model(study_sim).mode |> should.equal(app_model.StudyGroup)
}

/// T-059 acceptance: hero CTAs deep-link into the product views.
pub fn home_ctas_navigate_to_views_test() {
  let comps_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-browse-comps")),
    )
  simulate.model(comps_sim).mode |> should.equal(MetaComps)

  let explorer_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-open-explorer")),
    )
  simulate.model(explorer_sim).mode |> should.equal(ExplorerWorkspace)
}

/// T-059 acceptance: the Riot disclaimer footer renders in full-app mode
/// and never in the Compact HUD.
pub fn footer_renders_in_app_but_not_hud_test() {
  let app_sim = simulate.start(hexglass_client.app(), Nil)
  query.has(in: simulate.view(app_sim), matching: query.test_id("app-footer"))
  |> should.be_true
  query.has(
    in: simulate.view(app_sim),
    matching: query.test_id("footer-link-comps"),
  )
  |> should.be_true

  // Full Riot boilerplate stays hover-readable via the title tooltip even when
  // the single-line legal bar ellipsizes on narrow windows (audit item 5).
  query.has(
    in: simulate.view(app_sim),
    matching: query.attribute(
      "title",
      "Hexglass isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing League of Legends. League of Legends™ and Teamfight Tactics™ are trademarks or registered trademarks of Riot Games, Inc.",
    ),
  )
  |> should.be_true

  let hud_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ToggleViewMode)
  query.has(in: simulate.view(hud_sim), matching: query.test_id("app-footer"))
  |> should.be_false
}

/// T-060 acceptance: PATCH chips keep Explorer and Comps in lockstep and
/// update the query so stale-patch rows never mix with live-patch meta.
pub fn patch_selector_updates_query_and_comps_in_lockstep_test() {
  let seeded_query =
    ExplorerQuery(
      patch: None,
      rank_floor: AllRanks,
      scope: LocalPersonal,
      filters: [],
      pivot: ByAugment,
      min_sample: 1,
      sort_by: SortByAvgPlace,
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(
      ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 50.0, 12.5, []))),
    )
    |> simulate.message(CompsLoaded(Ok(CompsResponse(0, []))))
    |> simulate.click(
      on: query.element(matching: query.test_id("nav-explorer")),
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("explorer-more-filters")),
    )
    |> simulate.click(on: query.element(matching: query.test_id("patch-live")))

  let model = simulate.model(sim)
  model.selected_patch |> should.equal(Some("19.1"))
  model.query.patch |> should.equal(Some("19.1"))
  model.query.filters |> should.equal(seeded_query.filters)

  let all_sim =
    sim
    |> simulate.click(on: query.element(matching: query.test_id("patch-all")))
  let all_model = simulate.model(all_sim)
  all_model.selected_patch |> should.equal(None)
  all_model.query.patch |> should.equal(None)
}

/// Direct message form of the patch selection (used by bookmarks & HUD).
pub fn select_patch_message_updates_query_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectPatch(Some("19.1")))
  simulate.model(sim).query.patch |> should.equal(Some("19.1"))
}

/// T-069 acceptance: route slug round-trip preserves every full-app view across
/// reloads and never traps reload inside CompactOverlayHud.
pub fn route_slug_roundtrip_test() {
  hexglass_client.route_to_slug(MetaComps)
  |> hexglass_client.parse_route
  |> should.equal(MetaComps)

  hexglass_client.route_to_slug(ExplorerWorkspace)
  |> hexglass_client.parse_route
  |> should.equal(ExplorerWorkspace)

  hexglass_client.route_to_slug(app_model.CompactOverlayHud)
  |> hexglass_client.parse_route
  |> should.equal(app_model.CompactOverlayHud)
}

/// T-069 acceptance: initial HOME hydration renders em-dash placeholders rather
/// than flashing dummy 0 / 4.50 metrics before API data arrives.
pub fn home_hydration_avoids_zero_flash_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  let view = simulate.view(sim)
  query.has(in: view, matching: query.text("—")) |> should.be_true
}

/// Audit polish item 3: the URL hash mirrors route slugs (#/comps, #/explorer)
/// so browser Back/Forward navigates the app naturally.
pub fn route_hash_parse_test() {
  hexglass_client.parse_hash("#/comps") |> should.equal(MetaComps)
  hexglass_client.parse_hash("#/explorer")
  |> should.equal(ExplorerWorkspace)
  hexglass_client.parse_hash("#off-meta")
  |> should.equal(ConditionalComps)
  hexglass_client.parse_hash("") |> should.equal(HomeView)
  hexglass_client.parse_hash("#/unknown-view") |> should.equal(HomeView)
}

/// Unknown hash routes: only slugs the app ships count as known; the empty
/// hash and query/section suffixes are still real routes.
pub fn known_hash_route_test() {
  hexglass_client.known_hash_route("") |> should.be_true
  hexglass_client.known_hash_route("#/") |> should.be_true
  hexglass_client.known_hash_route("#/home") |> should.be_true
  hexglass_client.known_hash_route("#/comps") |> should.be_true
  hexglass_client.known_hash_route("#/comps?comp=some-comp") |> should.be_true
  hexglass_client.known_hash_route("#/fundamentals/04") |> should.be_true
  hexglass_client.known_hash_route("#/unknown-view") |> should.be_false
  hexglass_client.known_hash_route("#/nope?code=X") |> should.be_false
}

/// Following a hash route that matches no known view lands on Home with a
/// one-shot status notice, rendered with the app's action-notice convention.
pub fn unknown_hash_route_opens_home_with_notice_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(MetaComps))
    |> simulate.message(RouteHashChanged("#/no-such-view"))

  let model = simulate.model(sim)
  model.mode |> should.equal(HomeView)
  model.action_notice
  |> should.equal(Some("Unknown route — opened Home"))

  // The notice is visible on the Home route via the standard status strip.
  query.has(in: simulate.view(sim), matching: query.test_id("action-notice"))
  |> should.be_true
}

/// An unknown hash while already on Home still surfaces the notice (the URL
/// changed but the view could not follow it).
pub fn unknown_hash_route_on_home_still_notifies_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(RouteHashChanged("#/still-not-a-view"))

  let model = simulate.model(sim)
  model.mode |> should.equal(HomeView)
  model.action_notice
  |> should.equal(Some("Unknown route — opened Home"))
}

/// The notice is one-shot: the next navigation clears it.
pub fn unknown_route_notice_cleared_on_next_navigation_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(RouteHashChanged("#/no-such-view"))
    |> simulate.message(app_model.SelectViewMode(NewsFeed))

  simulate.model(sim).action_notice |> should.equal(None)
}

/// Known hash routes navigate silently — no notice for real slugs, the empty
/// hash, or an explicit #/home.
pub fn known_hash_routes_stay_silent_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(RouteHashChanged("#/comps"))

  let model = simulate.model(sim)
  model.mode |> should.equal(MetaComps)
  model.action_notice |> should.equal(None)

  let home_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(RouteHashChanged("#/home"))
  let home_model = simulate.model(home_sim)
  home_model.mode |> should.equal(HomeView)
  home_model.action_notice |> should.equal(None)

  let empty_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(RouteHashChanged(""))
  simulate.model(empty_sim).action_notice |> should.equal(None)
}

/// UX-7 (a): the ladder snapshot card branches loading / loaded-empty / error
/// instead of rendering a perpetual "Loading regional Challenger standings…".
pub fn home_ladder_card_branches_loading_empty_error_test() {
  // In flight: the loading copy is honest.
  let fresh = simulate.start(hexglass_client.app(), Nil)
  query.has(
    in: simulate.view(fresh),
    matching: query.text("Loading regional Challenger standings..."),
  )
  |> should.be_true

  // Loaded empty: say so, never keep loading.
  let empty_sim =
    fresh
    |> simulate.message(
      LeaderboardLoaded(Ok(LeaderboardResponse("ALL", [], "riot"))),
    )
  let empty_view = simulate.view(empty_sim)
  query.has(in: empty_view, matching: query.test_id("home-ladder-empty"))
  |> should.be_true
  query.has(
    in: empty_view,
    matching: query.text("No Challenger standings yet for ALL."),
  )
  |> should.be_true
  query.has(
    in: empty_view,
    matching: query.text("Loading regional Challenger standings..."),
  )
  |> should.be_false

  // Failed fetch: the error strip with RETRY replaces both.
  let errored_view =
    empty_sim
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
  query.has(in: errored_view, matching: query.test_id("panel-error"))
  |> should.be_true
  query.has(in: errored_view, matching: query.test_id("panel-retry"))
  |> should.be_true
  query.has(
    in: errored_view,
    matching: query.text("Couldn't reach the local server — is it running?"),
  )
  |> should.be_true
  query.has(in: errored_view, matching: query.test_id("home-ladder-empty"))
  |> should.be_false
}

/// Switching ladder region after a failed load starts a fresh request, so the
/// previous region's failure banner goes with it.
pub fn ladder_region_switch_clears_the_ladder_failure_test() {
  let state =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
    |> simulate.message(app_model.SelectLeaderboardRegion("euw1"))
    |> simulate.model
  state.error |> should.equal(None)
}

/// UX-7 (b): after a completed zero-game load, AVG PLACE / TOP 4 show em-dash
/// instead of fake-precision 0.00, while GAMES TRACKED keeps its true 0.
pub fn home_zero_cohort_kpi_em_dash_test() {
  let view =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(
      ExplorerLoaded(Ok(ExplorerResponse(0, 4.5, 50.0, 12.5, []))),
    )
    |> simulate.view
  let html = element.to_string(view)

  string.contains(html, "4.50") |> should.be_false
  string.contains(html, "50.00%") |> should.be_false
  // AVG PLACE / TOP 4 tiles show the em-dash; GAMES TRACKED keeps true 0.
  query.has(
    in: view,
    matching: query.class("hg-kpi-value")
      |> query.and(query.text("—")),
  )
  |> should.be_true
  query.has(
    in: view,
    matching: query.class("hg-kpi-value") |> query.and(query.text("0")),
  )
  |> should.be_true
}

pub fn home_retry_tracks_each_failed_request_until_it_recovers_test() {
  let failed =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(ExplorerLoaded(Error(rsvp.NetworkError)))
    |> simulate.message(CompsLoaded(Error(rsvp.NetworkError)))
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
    |> simulate.message(app_model.NewsLoaded(Error(rsvp.NetworkError)))
  let failed_html = failed |> simulate.view |> element.to_string
  support_dom.count_occurrences(failed_html, "data-test-id=\"panel-retry\"")
  |> should.equal(1)
  string.contains(failed_html, "No match data to show yet.") |> should.be_false
  string.contains(failed_html, "No comps indexed yet") |> should.be_false
  string.contains(failed_html, "No patch updates loaded yet.")
  |> should.be_false

  let retrying = failed |> simulate.message(app_model.RetryHome)
  let state = simulate.model(retrying)
  #(
    state.loading,
    state.comps_loading,
    state.leaderboard_loading,
    state.news_loading,
  )
  // Comps wait for the live patch, which is still resolving at boot: no
  // request goes out, so the flag stays clear.
  |> should.equal(#(True, False, True, True))
  let partial =
    retrying
    |> simulate.message(
      ExplorerLoaded(Ok(ExplorerResponse(20, 4.5, 50.0, 12.5, []))),
    )
    |> simulate.message(CompsLoaded(Ok(CompsResponse(0, []))))
    |> simulate.message(
      LeaderboardLoaded(Ok(LeaderboardResponse("ALL", [], "riot"))),
    )
    |> simulate.message(app_model.NewsLoaded(Error(rsvp.NetworkError)))
  let partial_html = partial |> simulate.view |> element.to_string
  string.contains(partial_html, "load news.") |> should.be_true
  string.contains(partial_html, "No patch updates loaded yet.")
  |> should.be_false
  let retried = partial |> simulate.message(app_model.RetryHome)
  let state = simulate.model(retried)
  #(
    state.loading,
    state.comps_loading,
    state.leaderboard_loading,
    state.news_loading,
  )
  |> should.equal(#(False, False, False, True))
  let recovered_html =
    retried
    |> simulate.message(app_model.NewsLoaded(Ok(NewsResponse([], ""))))
    |> simulate.view
    |> element.to_string
  string.contains(recovered_html, "No patch updates loaded yet.")
  |> should.be_true
  string.contains(recovered_html, "panel-retry") |> should.be_false
}

/// UX-7 (c): below-fold card titles are real <h2> headings and both HOME grid
/// sections (plus the KPI strip) carry accessible names.
pub fn home_card_headings_and_accessible_names_test() {
  let view = simulate.view(simulate.start(hexglass_client.app(), Nil))

  query.find_all(
    in: view,
    matching: query.element(
      matching: query.tag("h2")
      |> query.and(query.class("hg-home-card-title")),
    ),
  )
  |> list.length
  |> should.equal(4)

  query.has(
    in: view,
    matching: query.attribute("aria-label", "Top comps and match trends"),
  )
  |> should.be_true
  query.has(
    in: view,
    matching: query.attribute("aria-label", "Ladder and patch notes snapshots"),
  )
  |> should.be_true
  query.has(
    in: view,
    matching: query.attribute("aria-label", "Match statistics summary"),
  )
  |> should.be_true
}

pub fn home_holder_trend_drills_into_items_for_the_same_holder_test() {
  let item = "TFT_Item_SpearOfShojin"
  let unit = "TFT19_Ezreal"
  let loaded =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.AddGuidedFilter(HasItem(item, None)))
    |> simulate.message(SelectPivot(ByHolder(item)))
    |> simulate.message(app_model.SelectViewMode(HomeView))
    |> simulate.message(
      ExplorerLoaded(
        Ok(
          ExplorerResponse(100, 4.5, 50.0, 12.5, [
            StatBucket(
              unit,
              "Ezreal",
              20,
              3.5,
              -1.0,
              4.0,
              65.0,
              20.0,
              20.0,
              0.4,
              4.6,
            ),
          ]),
        ),
      ),
    )
  let drilled =
    simulate.click(
      loaded,
      on: query.element(matching: query.test_id("home-trend-" <> unit)),
    )
  let model = simulate.model(drilled)
  model.mode |> should.equal(ExplorerWorkspace)
  model.query.pivot |> should.equal(ByItem)
  model.query.min_sample |> should.equal(1)
  let assert [
    HasItem(board_item, None),
    HasUnit(holder, _, _, _, _),
    HasItem(holder_item, Some(item_holder)),
  ] = model.query.filters
  #(board_item, holder, holder_item, item_holder)
  |> should.equal(#(item, unit, item, unit))
}

/// UX-7 (e): trend thumbnails resolve the real unit cost from the fetched
/// catalog (Neeko = 1) and fall back to the data-cost="0" neutral sentinel for
/// unknown ids — never the old hardcoded cost-3 blue.
pub fn home_trend_thumbnails_use_catalog_cost_test() {
  let catalog =
    api.CatalogMetadata(
      units: [api.UnitOption("TFT19_Neeko", "Neeko", 1, "", [], None)],
      traits: [],
      items: [],
      augments: [],
    )
  let rows = [
    StatBucket(
      "TFT19_Neeko",
      "TFT19_Neeko",
      120,
      4.0,
      -0.5,
      4.2,
      55.0,
      20.0,
      5.0,
      0.3,
      4.7,
    ),
    StatBucket(
      "TFT19_Ghost",
      "TFT19_Ghost",
      80,
      5.0,
      0.2,
      5.1,
      40.0,
      12.0,
      3.0,
      0.4,
      5.6,
    ),
  ]
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(CatalogLoaded(Ok(catalog)))
    |> simulate.message(SelectPivot(ByUnit))
    |> simulate.message(
      ExplorerLoaded(Ok(ExplorerResponse(200, 4.5, 50.0, 12.5, rows))),
    )
    |> simulate.view
    |> element.to_string

  string.contains(html, "hg-unit-frame--cost-1") |> should.be_true
  string.contains(html, "data-cost=\"0\"") |> should.be_true
  string.contains(html, "hg-unit-frame--cost-3") |> should.be_false
  string.contains(html, ">Neeko</span>") |> should.be_true
  string.contains(html, ">Ghost</span>") |> should.be_true
  string.contains(html, ">TFT19_") |> should.be_false
}

/// R4-9: the full Riot non-endorsement sentence lives outside the title
/// tooltip — the visual (ellipsis-clipped) copy is aria-hidden and a
/// visually-hidden span carries the full text for screen readers, exactly
/// once, so nothing is hover-only and nothing double-announces.
pub fn footer_legal_full_text_without_hover_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.view
    |> element.to_string

  let legal_block = support_dom.segment_between(html, "hg-footer-legal", "</p>")
  string.contains(legal_block, "aria-hidden=\"true\"") |> should.be_true
  string.contains(legal_block, "hg-sr-only") |> should.be_true
  // Title attribute + aria-hidden visual copy + sr-only copy: the sentence is
  // present three times in the markup, exactly once for screen readers.
  support_dom.count_occurrences(legal_block, "endorsed by Riot Games")
  |> should.equal(3)
}

/// R4-5: the theme toggle's accessible name states the action and the current
/// theme, not just the palette name.
pub fn theme_toggle_accessible_name_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.view
    |> element.to_string
  string.contains(html, "aria-label=\"Change color theme (current: BRASS)\"")
  |> should.be_true
}

/// A refresh that fails after a successful load keeps the last standings on
/// screen; the error strip above says what failed.
pub fn home_ladder_keeps_last_standings_when_refresh_fails_test() {
  let entry =
    domain.LeaderboardEntry(
      rank: 1,
      game_name: "Stale Player",
      tag_line: "EUW",
      region: "EUW1",
      lp: 1200,
      tier_label: "CHALLENGER",
      games: 0,
      avg_place: 0.0,
      top4_rate: 0.0,
      win_rate: 0.0,
      top_units: [],
    )
  let view =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(
      LeaderboardLoaded(Ok(LeaderboardResponse("ALL", [entry], "riot"))),
    )
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
  query.has(in: view, matching: query.text("Stale Player"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("panel-retry"))
  |> should.be_true
  query.has(in: view, matching: query.text("Ladder couldn’t be loaded."))
  |> should.be_false
}

/// Dismissing an error shared by every failed panel keeps a Retry on Home.
pub fn home_keeps_retry_after_dismissing_a_shared_error_test() {
  let failed =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
    |> simulate.message(app_model.NewsLoaded(Error(rsvp.NetworkError)))
  query.has(in: simulate.view(failed), matching: query.test_id("home-retry"))
  |> should.be_false
  let view =
    failed
    |> simulate.message(app_model.DismissError(
      "Couldn't reach the local server — is it running?",
    ))
    |> simulate.view
  query.has(in: view, matching: query.test_id("panel-retry"))
  |> should.be_false
  query.has(in: view, matching: query.test_id("home-retry"))
  |> should.be_true
}

/// A failure with no Home panel of its own (here a comp guide load) still
/// shows on Home; a panel's own failure is not repeated in the strip.
pub fn home_shows_errors_that_no_panel_covers_test() {
  let guide_failed =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.CompGuideLoaded(Error(rsvp.NetworkError)))
  query.has(
    in: simulate.view(guide_failed),
    matching: query.test_id("panel-error"),
  )
  |> should.be_true

  let news_failed_html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.NewsLoaded(Error(rsvp.NetworkError)))
    |> simulate.view
    |> element.to_string
  support_dom.count_occurrences(
    news_failed_html,
    "data-test-id=\"panel-retry\"",
  )
  |> should.equal(1)
}
