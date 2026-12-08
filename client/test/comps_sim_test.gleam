import app/model as app_model
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  type CompsResponse, BisItemStat, ByItem, CompTrait, CompUnit, CompsResponse,
  HasTrait, HasUnit, MetaComp, TierA, TierS,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import rsvp

fn sample_comps() -> CompsResponse {
  CompsResponse(total_games: 12, comps: [
    MetaComp(
      comp_id: "TFT18_Arcanist::TFT18_Ahri",
      name: "Arcanist Ahri",
      tier: TierS,
      sample_size: 4,
      avg_place: 2.0,
      shrunk_place: 3.25,
      top4_rate: 100.0,
      win_rate: 25.0,
      play_rate: 33.3,
      primary_trait_id: "TFT18_Arcanist",
      primary_carry_id: "TFT18_Ahri",
      traits: [CompTrait("TFT18_Arcanist", "Arcanist", "", 4)],
      units: [
        CompUnit(
          star_target: 0,
          is_tank: False,
          role: "",
          unit_id: "TFT18_Ahri",
          display_name: "Ahri",
          icon_path: "/assets/ahri.png",
          cost: 4,
          avg_star: 2.0,
          is_carry: True,
          bis_items: [
            BisItemStat(
              item_id: "TFT_Item_SpearOfShojin",
              display_name: "Spear of Shojin",
              icon_path: "/assets/shojin.png",
              sample_size: 2,
              avg_place: 1.5,
              delta: -0.5,
            ),
          ],
        ),
      ],
      tank_bis: [],
      utility_items: [],
      utility_holder: "Neeko",
      thiefs_gloves: None,
      force_conditions: ["UNCONTESTED", "NEEDS 4-COST HIT"],
    ),
    MetaComp(
      comp_id: "TFT18_Bruiser::TFT18_Vi",
      name: "Bruiser Vi",
      tier: TierA,
      sample_size: 3,
      avg_place: 3.67,
      shrunk_place: 4.14,
      top4_rate: 66.7,
      win_rate: 0.0,
      play_rate: 25.0,
      primary_trait_id: "TFT18_Bruiser",
      primary_carry_id: "TFT18_Vi",
      traits: [CompTrait("TFT18_Bruiser", "Bruiser", "", 4)],
      units: [
        CompUnit(
          star_target: 0,
          is_tank: False,
          role: "",
          unit_id: "TFT18_Vi",
          display_name: "Vi",
          icon_path: "",
          cost: 4,
          avg_star: 2.0,
          is_carry: True,
          bis_items: [],
        ),
      ],
      tank_bis: [],
      utility_items: [],
      utility_holder: "Jax",
      thiefs_gloves: None,
      force_conditions: ["CONTESTED · SCOUT"],
    ),
  ])
}

pub fn comps_refresh_keeps_prior_cards_and_empty_results_test() {
  let initial =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
  let indicator = query.test_id("refresh-indicator")
  let cold = query.test_id("result-skeleton")
  let card = query.test_id("comp-card-TFT18_Arcanist::TFT18_Ahri")
  let busy =
    query.class("hg-comps-list")
    |> query.and(query.class("hg-refreshing"))
    |> query.and(query.attribute("aria-busy", "true"))

  query.has(in: simulate.view(initial), matching: cold) |> should.be_true
  query.has(in: simulate.view(initial), matching: indicator) |> should.be_false

  let loaded =
    simulate.message(initial, app_model.CompsLoaded(Ok(sample_comps())))
  let revision = simulate.model(loaded).comps_response_revision
  let refreshing =
    simulate.message(loaded, app_model.SelectViewMode(app_model.MetaComps))
  let view = simulate.view(refreshing)
  query.has(in: view, matching: card) |> should.be_true
  query.has(in: view, matching: indicator) |> should.be_true
  query.has(in: view, matching: busy) |> should.be_true
  simulate.model(refreshing).comps_response_revision |> should.equal(revision)

  let failed =
    simulate.message(
      refreshing,
      app_model.CompsLoaded(Error(rsvp.NetworkError)),
    )
  query.has(in: simulate.view(failed), matching: indicator) |> should.be_false
  query.has(in: simulate.view(failed), matching: card) |> should.be_true
  simulate.model(failed).comps_response_revision |> should.equal(revision)

  let empty =
    simulate.message(
      refreshing,
      app_model.CompsLoaded(Ok(CompsResponse(0, []))),
    )
  query.has(in: simulate.view(empty), matching: indicator) |> should.be_false
  simulate.model(empty).comps_response_revision |> should.equal(revision + 1)
  let empty_refresh =
    simulate.message(empty, app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.view
  query.has(in: empty_refresh, matching: indicator) |> should.be_true
  query.has(in: empty_refresh, matching: cold) |> should.be_false
}

pub fn comps_view_tier_filter_and_bis_drawer_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))

  let html_all = simulate.view(sim) |> element.to_string
  string.contains(html_all, "Arcanist Ahri") |> should.be_true
  string.contains(html_all, "Bruiser Vi") |> should.be_true
  string.contains(html_all, "hg-tier-badge--s") |> should.be_true
  string.contains(html_all, "/assets/shojin.png") |> should.be_true

  // Filter to S-tier only
  let sim_s =
    sim
    |> simulate.message(app_model.SelectCompsTierFilter(Some(TierS)))
  let html_s = simulate.view(sim_s) |> element.to_string
  string.contains(html_s, "Arcanist Ahri") |> should.be_true
  // The card is gone; the all-tiers snapshot may still name the comp.
  string.contains(html_s, "comp-card-TFT18_Bruiser::TFT18_Vi")
  |> should.be_false

  // Expand BiS drawer for Arcanist Ahri
  let sim_open =
    sim_s
    |> simulate.message(app_model.ToggleCompExpanded(
      "TFT18_Arcanist::TFT18_Ahri",
    ))
  let html_open = simulate.view(sim_open) |> element.to_string
  string.contains(html_open, "Spear of Shojin") |> should.be_true
  string.contains(html_open, "-0.50") |> should.be_true

  // X-Tier does NOT appear on ALL; it appears only when clicking X to the right of C
  string.contains(html_all, "x-tier-section") |> should.be_false
  string.contains(html_all, "UNCONTESTED") |> should.be_false

  let sim_x = sim |> simulate.message(app_model.SelectCompsXTier)
  let html_x = simulate.view(sim_x) |> element.to_string
  string.contains(html_x, "x-tier-section") |> should.be_true
  string.contains(html_x, "x-tier-cost-1") |> should.be_true
  string.contains(html_x, "x-tier-cost-7") |> should.be_true
  string.contains(html_x, "1-COST BIS") |> should.be_true
  string.contains(html_x, "7-COST BIS") |> should.be_true
  string.contains(html_x, "Sona") |> should.be_true
  string.contains(html_x, "Arcanist Ahri") |> should.be_false

  // Toggle Force List mode
  let sim_force = sim |> simulate.message(app_model.ToggleCompsForceList)
  let html_force = simulate.view(sim_force) |> element.to_string
  string.contains(html_force, "comps-force-banner") |> should.be_true
  string.contains(html_force, "Arcanist Ahri") |> should.be_true
  string.contains(html_force, "UNCONTESTED") |> should.be_true
}

/// The BiS drawer header prints the real filtered item count (never the old
/// hardcoded "(3)"), and stateful toolbar chips carry aria-pressed.
pub fn bis_drawer_header_count_is_real_and_toggles_carry_aria_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.message(app_model.ToggleCompExpanded(
      "TFT18_Arcanist::TFT18_Ahri",
    ))

  let html = simulate.view(sim) |> element.to_string
  // Arcanist Ahri carries exactly one regular BiS item.
  string.contains(html, "CARRY BIS (1)") |> should.be_true
  string.contains(html, "CARRY BIS (3)") |> should.be_false

  // Stateful toolbar chips expose their pressed state to assistive tech.
  string.contains(html, "aria-pressed=\"true\"") |> should.be_true
  string.contains(html, "aria-pressed=\"false\"") |> should.be_true
}

pub fn open_comp_in_explorer_handoff_test() {
  let assert [ahri_comp, ..] = sample_comps().comps
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.OpenCompInExplorer(ahri_comp))

  let model = simulate.model(sim)
  model.mode |> should.equal(app_model.ExplorerWorkspace)
  model.query.pivot |> should.equal(ByItem)
  list.length(model.query.filters) |> should.equal(2)

  let assert [HasTrait(trait_id, _, _), HasUnit(unit_id, _, _, _, _)] =
    model.query.filters
  trait_id |> should.equal("TFT18_Arcanist")
  unit_id |> should.equal("TFT18_Ahri")
}

pub fn comps_view_strips_artifacts_radiants_and_emblems_test() {
  let dirty_comps =
    CompsResponse(total_games: 10, comps: [
      MetaComp(
        comp_id: "TFT19_KDA::TFT19_Ahri",
        name: "K/DA Ahri",
        tier: TierS,
        sample_size: 5,
        avg_place: 2.4,
        shrunk_place: 3.33,
        top4_rate: 100.0,
        win_rate: 20.0,
        play_rate: 50.0,
        primary_trait_id: "TFT19_KDA",
        primary_carry_id: "TFT19_Ahri",
        traits: [CompTrait("TFT19_KDA", "K/DA", "", 7)],
        units: [
          CompUnit(
            star_target: 0,
            is_tank: False,
            role: "",
            unit_id: "TFT19_Ahri",
            display_name: "Ahri",
            icon_path: "",
            cost: 4,
            avg_star: 2.0,
            is_carry: True,
            bis_items: [
              BisItemStat(
                item_id: "TFT_Item_SpearOfShojin",
                display_name: "Spear of Shojin",
                icon_path: "",
                sample_size: 4,
                avg_place: 2.0,
                delta: -0.4,
              ),
              BisItemStat(
                item_id: "TFT_Item_Artifact_LichBane",
                display_name: "Lich Bane",
                icon_path: "",
                sample_size: 2,
                avg_place: 1.5,
                delta: -0.9,
              ),
              BisItemStat(
                item_id: "TFT5_Item_SpearOfShojinRadiant",
                display_name: "Spear of Hirana",
                icon_path: "",
                sample_size: 1,
                avg_place: 1.0,
                delta: -1.4,
              ),
              BisItemStat(
                item_id: "TFT19_Item_KDAEmblemItem",
                display_name: "K/DA Emblem",
                icon_path: "",
                sample_size: 2,
                avg_place: 2.0,
                delta: -0.4,
              ),
            ],
          ),
        ],
        tank_bis: [
          BisItemStat(
            item_id: "TFT_Item_WarmogsArmor",
            display_name: "Warmog's Armor",
            icon_path: "",
            sample_size: 3,
            avg_place: 2.3,
            delta: -0.1,
          ),
          BisItemStat(
            item_id: "TFT_Item_Artifact_MogulsMail",
            display_name: "Mogul's Mail",
            icon_path: "",
            sample_size: 2,
            avg_place: 2.0,
            delta: -0.4,
          ),
        ],
        utility_items: [
          BisItemStat(
            item_id: "TFT_Item_Morellonomicon",
            display_name: "Morellonomicon",
            icon_path: "",
            sample_size: 3,
            avg_place: 2.2,
            delta: -0.2,
          ),
          BisItemStat(
            item_id: "TFT4_Item_OrnnZhonyasParadox",
            display_name: "Zhonya's Paradox",
            icon_path: "",
            sample_size: 1,
            avg_place: 1.5,
            delta: -0.9,
          ),
        ],
        utility_holder: "Neeko",
        thiefs_gloves: None,
        force_conditions: [],
      ),
    ])

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(dirty_comps)))
    |> simulate.message(app_model.ToggleCompExpanded("TFT19_KDA::TFT19_Ahri"))

  let html = simulate.view(sim) |> element.to_string
  // Regular craftable items remain
  string.contains(html, "Spear of Shojin") |> should.be_true
  string.contains(html, "Warmog") |> should.be_true
  string.contains(html, "Morellonomicon") |> should.be_true
  // Artifacts, Radiant items, and Emblems are stripped from card + BiS drawer
  string.contains(html, "Lich Bane") |> should.be_false
  string.contains(html, "Spear of Hirana") |> should.be_false
  string.contains(html, "K/DA Emblem") |> should.be_false
  string.contains(html, "Mogul's Mail") |> should.be_false
  string.contains(html, "Zhonya") |> should.be_false
}

// T-094: comp rows with n < 50 carry the low-sample class (Hard Invariant #4)
// on COMPS and on the HOME top-comps card.
pub fn low_sample_comps_carry_invariant_class_test() {
  let comps_html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.view
    |> element.to_string
  string.contains(comps_html, "hg-comp-card hg-row--low-sample")
  |> should.be_true

  let home_html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.message(app_model.SelectViewMode(app_model.HomeView))
    |> simulate.view
    |> element.to_string
  string.contains(home_html, "hg-home-comp-row hg-row--low-sample")
  |> should.be_true
  string.contains(home_html, "hg-low-n-badge") |> should.be_true
}

// T-125: a unit's comp role colors its column and shows a short tag.
pub fn comp_units_show_role_highlight_test() {
  let base = sample_comps()
  let comps =
    list.map(base.comps, fn(comp) {
      MetaComp(
        ..comp,
        units: list.map(comp.units, fn(u) {
          case u.unit_id {
            "TFT18_Ahri" -> CompUnit(..u, role: "ap_carry")
            _ -> u
          }
        }),
      )
    })
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(
      app_model.CompsLoaded(Ok(CompsResponse(..base, comps: comps))),
    )
    |> simulate.view
    |> element.to_string
  string.contains(html, "hg-comp-unit-col hg-role--ap_carry")
  |> should.be_true
  // The role is spelled out as text above the portrait, not color alone.
  string.contains(html, "hg-role-heading") |> should.be_true
  string.contains(html, ">AP CARRY</span>") |> should.be_true
  string.contains(html, "hg-role--tank") |> should.be_false
}

// Comp cards keep the lineup on a single dedicated rail at every width.
pub fn comp_rows_keep_lineup_on_one_rail_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.view
    |> element.to_string
  // The lineup is its own labelled, keyboard-reachable rail under the header.
  string.contains(html, "hg-comp-units hg-mc-roster") |> should.be_true
  string.contains(html, "data-test-id=\"comp-roster-") |> should.be_true
  string.contains(html, "tabindex=\"0\"") |> should.be_true
  // Adjusted placement is the headline; secondary stats wait in details.
  string.contains(html, "hg-mc-stat--hero") |> should.be_true
  string.contains(html, "T4 SHARE") |> should.be_false
}

// T-143: a short list (fewer than 6 cards) gains the meta snapshot block.
pub fn short_comp_list_shows_meta_snapshot_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.view
    |> element.to_string
  string.contains(html, "comps-meta-snapshot") |> should.be_true
  string.contains(html, "MOST PLAYED") |> should.be_true
}

// T-150: `#/comps?comp=<id>` opens the comp detail, whether the link comes
// before or after the comps list, and the detail offers COPY LINK.
pub fn comp_deep_link_opens_detail_test() {
  let link = "#/comps?comp=TFT18_Arcanist%3A%3ATFT18_Ahri"
  let after =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.message(app_model.RouteHashChanged(link))
  let before =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged(link))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
  list.each([after, before], fn(sim) {
    let model = simulate.model(sim)
    model.mode |> should.equal(app_model.MetaComps)
    let assert Some(comp) = model.selected_comp
    comp.comp_id |> should.equal("TFT18_Arcanist::TFT18_Ahri")
    simulate.view(sim)
    |> element.to_string
    |> string.contains("comp-detail-copy-link")
    |> should.be_true
  })
  hexglass_client.comp_hash("TFT18_Arcanist::TFT18_Ahri", domain.PublicRiotApi)
  |> hexglass_client.hash_query_param("comp")
  |> should.equal(Some("TFT18_Arcanist::TFT18_Ahri"))
}

pub fn missing_linked_comp_shows_notice_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged("#/comps?comp=nope"))
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
  simulate.model(sim).selected_comp |> should.equal(None)
  simulate.view(sim)
  |> element.to_string
  |> string.contains("comps-link-notice")
  |> should.be_true
}

// T-150: the comp → Explorer handoff lands on a shareable Explorer URL that
// carries the comp's filters.
pub fn comp_explorer_handoff_is_a_code_link_test() {
  let assert [comp, ..] = sample_comps().comps
  let model =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.OpenCompInExplorer(comp))
    |> simulate.model
  model.mode |> should.equal(app_model.ExplorerWorkspace)
  let hash = hexglass_client.explorer_hash(model)
  let assert Some(code) = hexglass_client.hash_share_code(hash)
  string.contains(string.lowercase(code), "ahri") |> should.be_true
  string.contains(string.lowercase(code), "arcanist") |> should.be_true
}

// T-150: a link from another scope switches to that scope, then opens.
pub fn comp_link_switches_scope_test() {
  let link =
    hexglass_client.comp_hash("TFT18_Arcanist::TFT18_Ahri", domain.GroupSynced)
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.RouteHashChanged(link))
  simulate.model(sim).query.scope |> should.equal(domain.GroupSynced)
  let opened =
    sim
    |> simulate.message(app_model.CompsLoaded(Ok(sample_comps())))
    |> simulate.model
  let assert Some(comp) = opened.selected_comp
  comp.comp_id |> should.equal("TFT18_Arcanist::TFT18_Ahri")
}

pub fn comps_list_paginates_large_responses_and_lazy_loads_portraits_test() {
  let assert [template, ..] = sample_comps().comps
  let many =
    list.repeat(Nil, 30)
    |> list.index_map(fn(_, idx) {
      let i = idx + 1
      let id = "TFT19_KDA::Comp" <> int.to_string(i)
      MetaComp(..template, comp_id: id, name: "Comp " <> int.to_string(i))
    })
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(
      app_model.CompsLoaded(Ok(CompsResponse(total_games: 300, comps: many))),
    )

  let initial_html = simulate.view(sim) |> element.to_string
  string.contains(initial_html, "comp-card-TFT19_KDA::Comp25")
  |> should.be_true
  string.contains(initial_html, "comp-card-TFT19_KDA::Comp26")
  |> should.be_false
  string.contains(initial_html, "comps-load-more-btn") |> should.be_true
  string.contains(initial_html, "LOAD MORE (25 / 30)") |> should.be_true
  string.contains(initial_html, "loading=\"lazy\"") |> should.be_true
  string.contains(initial_html, "decoding=\"async\"") |> should.be_true

  let expanded = simulate.message(sim, app_model.LoadMoreComps)
  let expanded_html = simulate.view(expanded) |> element.to_string
  string.contains(expanded_html, "comp-card-TFT19_KDA::Comp30")
  |> should.be_true
  string.contains(expanded_html, "comps-load-more-btn") |> should.be_false
}
