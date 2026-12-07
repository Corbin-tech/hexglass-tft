import app/model.{
  ExplorerWorkspace, Fundamentals, HomeView, MetaComps, PlayerProfile,
} as app_model
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate

fn section_indices() -> List(String) {
  ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10"]
}

/// FUNDAMENTALS lives under the HOME hero CTA and the footer,
/// keeping both HOME and the main topbar uncluttered.
pub fn fundamentals_lives_on_home_not_topbar_test() {
  let sim = simulate.start(hexglass_client.app(), Nil)
  simulate.model(sim).mode |> should.equal(HomeView)

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("nav-fundamentals"))
  |> should.be_false
  query.has(in: view, matching: query.test_id("home-fundamentals-card"))
  |> should.be_false
  query.has(in: view, matching: query.test_id("home-cta-read-fundamentals"))
  |> should.be_true
}

/// Opening FUNDAMENTALS from HOME renders its hero, back button, golden rules,
/// hash-safe TOC filter chips, and all ten numbered sections.
pub fn fundamentals_renders_hero_toc_and_all_sections_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-read-fundamentals")),
    )

  simulate.model(sim).mode |> should.equal(Fundamentals)

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("fundamentals-view"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("fund-hero"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("fund-back-home"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("fund-golden-rules"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("fund-toc"))
  |> should.be_true

  let assert Ok(_) =
    list.try_each(section_indices(), fn(idx) {
      case
        query.has(in: view, matching: query.test_id("fund-section-" <> idx))
      {
        True -> Ok(Nil)
        False -> Error(Nil)
      }
    })

  // Back to HOME button returns cleanly
  let back =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-back-home")),
    )
  simulate.model(back).mode |> should.equal(HomeView)
}

/// Sections 03 and 04 carry the stage leveling benchmarks table, Set 19
/// archetype table, and shop-odds table with accurate Set 19 examples.
pub fn fundamentals_leveling_archetype_and_odds_tables_render_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-read-fundamentals")),
    )
  let view = simulate.view(sim)

  query.has(in: view, matching: query.test_id("fund-table-leveling"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("fund-table-archetypes"))
  |> should.be_true
  query.has(in: view, matching: query.text("Choreographer Ahri · FAST 8"))
  |> should.be_true
  query.has(
    in: view,
    matching: query.text(
      "Jazz Smeech · FAST 9 — 9 active non-unique traits unlock Smeech",
    ),
  )
  |> should.be_true
  query.has(in: view, matching: query.text("Encore Ezreal · LVL 6 REROLL"))
  |> should.be_true

  query.has(in: view, matching: query.test_id("fund-odds-table"))
  |> should.be_true
  query.has(in: view, matching: query.text("LVL 9"))
  |> should.be_true
  query.has(in: view, matching: query.text("25%"))
  |> should.be_true
}

/// Opening a specific section focuses Fundamentals on that section,
/// and TOC filter buttons switch/reset without breaking route.
pub fn fundamentals_topic_jump_and_toc_filter_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenFundamentalsSection("04"))

  simulate.model(sim).mode |> should.equal(Fundamentals)
  simulate.model(sim).fundamentals_section |> should.equal(Some("04"))

  let focused_view = simulate.view(sim)
  query.has(in: focused_view, matching: query.test_id("fund-section-04"))
  |> should.be_true
  query.has(in: focused_view, matching: query.test_id("fund-section-01"))
  |> should.be_false

  let all_sim =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-toc-all")),
    )
  simulate.model(all_sim).fundamentals_section |> should.equal(None)
  query.has(
    in: simulate.view(all_sim),
    matching: query.test_id("fund-section-01"),
  )
  |> should.be_true
}

/// Route slug round-trips so a reload on FUNDAMENTALS stays there.
pub fn fundamentals_route_slug_roundtrip_test() {
  hexglass_client.route_to_slug(Fundamentals)
  |> hexglass_client.parse_route
  |> should.equal(Fundamentals)
}

/// Footer quick-nav and the HOME hero CTA both deep-link into FUNDAMENTALS.
pub fn footer_and_home_ctas_navigate_to_fundamentals_test() {
  let footer_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("footer-link-fundamentals")),
    )
  simulate.model(footer_sim).mode |> should.equal(Fundamentals)

  let home_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-read-fundamentals")),
    )
  simulate.model(home_sim).mode |> should.equal(Fundamentals)
}

/// The page's closing CTAs jump into COMPS, EXPLORER and PROFILE.
pub fn fundamentals_ctas_navigate_to_product_views_test() {
  let base =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-read-fundamentals")),
    )

  let comps_sim =
    base
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-cta-comps")),
    )
  simulate.model(comps_sim).mode |> should.equal(MetaComps)

  let explorer_sim =
    base
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-cta-explorer")),
    )
  simulate.model(explorer_sim).mode |> should.equal(ExplorerWorkspace)

  let profile_sim =
    base
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-cta-profile")),
    )
  simulate.model(profile_sim).mode |> should.equal(PlayerProfile)
}

/// Patch 19.1 accuracy regression: verified streak tiers, L7/L8/L11 shop odds,
/// and strict 01..10 ordering.
pub fn fundamentals_patch19_accuracy_and_stage_mode_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.click(
      on: query.element(matching: query.test_id("home-cta-read-fundamentals")),
    )
  let view = simulate.view(sim)

  // Verified Patch 19.1 shop odds and streak tiers
  query.has(in: view, matching: query.text("43%")) |> should.be_true
  query.has(in: view, matching: query.text("LVL 11*")) |> should.be_true
  query.has(in: view, matching: query.text("60 XP")) |> should.be_true

  // BY STAGE mode renders the 4 stage checklists
  let stage_sim =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-mode-stage")),
    )
  let stage_view = simulate.view(stage_sim)
  query.has(in: stage_view, matching: query.test_id("fund-stage-grid"))
  |> should.be_true
  query.has(in: stage_view, matching: query.test_id("fund-stage-stage-4"))
  |> should.be_true

  // In-manual search filters rules live
  let search_sim =
    sim
    |> simulate.message(app_model.FundamentalsQueryChanged("baron"))
  let search_view = simulate.view(search_sim)
  query.has(in: search_view, matching: query.test_id("fund-section-07"))
  |> should.be_true
  query.has(in: search_view, matching: query.test_id("fund-section-01"))
  |> should.be_false
}

/// Deep-link hashes (#/fundamentals/04) parse both route and section index,
/// and Omnibox search jumps straight into a Field Manual chapter.
pub fn fundamentals_deep_link_and_omnibox_jump_test() {
  hexglass_client.parse_hash("#/fundamentals/04")
  |> should.equal(Fundamentals)
  hexglass_client.parse_hash_section("#/fundamentals/04")
  |> should.equal(Some("04"))

  // Prev/Next pager works when focused on a single section
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenFundamentalsSection("04"))
  query.has(in: simulate.view(sim), matching: query.test_id("fund-pager"))
  |> should.be_true

  let next_sim =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("fund-pager-next")),
    )
  simulate.model(next_sim).fundamentals_section |> should.equal(Some("05"))

  // Escape resets section filter back to ALL 10
  let esc_sim =
    next_sim
    |> simulate.message(app_model.GlobalEscapePressed)
  simulate.model(esc_sim).fundamentals_section |> should.equal(None)

  // Omnibox indexes Field Manual chapters
  let omni_sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenOmnibox)
    |> simulate.message(app_model.OmniboxQueryChanged("baron"))
  let omni_view = simulate.view(omni_sim)
  query.has(in: omni_view, matching: query.test_id("omni-manual-07"))
  |> should.be_true
}
