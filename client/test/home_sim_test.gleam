import app/model.{
  CompsLoaded, ConditionalComps, ExplorerLoaded, ExplorerWorkspace, HomeView,
  MetaComps, SelectPatch, ToggleViewMode,
} as app_model
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/domain.{
  AllRanks, ByAugment, CompsResponse, ExplorerQuery, ExplorerResponse,
  LocalPersonal, SortByAvgPlace,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate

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
  |> should.equal(HomeView)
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
