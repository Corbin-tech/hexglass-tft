import gleam/int
import gleam/option.{None}
import gleam/string
import gleeunit/should

import app/model as app_model
import hexglass/domain
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import rsvp

fn tier_row(
  augment_id: String,
  name: String,
  rarity: String,
  curated_tier: String,
  offers: Int,
  picks: Int,
) -> domain.AugmentTierStats {
  domain.AugmentTierStats(
    augment_id: augment_id,
    name: name,
    rarity: rarity,
    curated_tier: curated_tier,
    stage_hint: "2-1",
    note: "Curated editorial note.",
    stage: "all",
    offers_n: offers,
    picks_n: picks,
    pick_rate: case offers > 0 {
      True -> int.to_float(picks) *. 100.0 /. int.to_float(offers)
      False -> 0.0
    },
    pick_rate_wilson: #(0.246, 0.577),
    avg_place_picked: 3.9,
    avg_place_declined: 4.8,
    offer_conditional_delta: -0.9,
    shrunk_delta: -0.41,
    sample_size: offers,
    is_low_sample: offers < 50,
  )
}

fn sample_response() -> domain.AugmentTiersResponse {
  domain.AugmentTiersResponse(scope: "personal", patch: "19.1", rows: [
    tier_row(
      "tft19_augment_pandorasitems",
      "Pandora's Items",
      "silver",
      "A",
      30,
      12,
    ),
    tier_row("tft19_augment_levelup", "Level Up!", "prismatic", "S", 0, 0),
  ])
}

pub fn augment_tiers_view_renders_sections_stats_and_chips_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Ok(sample_response())))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "augment-tiers-view") |> should.be_true
  // Silver is the default rarity segment: the silver row renders, the
  // prismatic-only row does not.
  // Lustre escapes the apostrophe on serialization.
  string.contains(html, "Pandora&#39;s Items") |> should.be_true
  string.contains(html, "Level Up!") |> should.be_false
  // Tier sections in curated order with per-section counts.
  string.contains(html, "TIER A") |> should.be_true
  string.contains(html, "augment-tier-section-a") |> should.be_true
  // Honest stat cells: pick rate point estimate + Wilson lower bound.
  string.contains(html, "40.00%") |> should.be_true
  string.contains(html, " LB 24.60%") |> should.be_true
  string.contains(html, "aug-stat-avg") |> should.be_true
  string.contains(html, "aug-stat-delta") |> should.be_true
  string.contains(html, "PICKS / OFFERS") |> should.be_true
  // Invariant #4: low-sample rows carry the marker class + LOW badge.
  string.contains(html, "hg-row--low-sample") |> should.be_true
  string.contains(html, "hg-low-n-badge") |> should.be_true
  // Delta cell is toneful: shrunk delta -0.41 renders as a strong-gain badge.
  string.contains(html, "hg-delta--strong-gain") |> should.be_true
  string.contains(html, ">-0.41<") |> should.be_true
  // P1: segmented chips expose their active state to AT (aria-pressed) and
  // each chip row is a labelled group.
  string.contains(html, "aria-pressed=\"true\"") |> should.be_true
  string.contains(html, "aria-pressed=\"false\"") |> should.be_true
  string.contains(html, "aria-label=\"Rarity segment\"") |> should.be_true
  string.contains(html, "aria-label=\"Ledger scope\"") |> should.be_true
  string.contains(html, "aria-label=\"Stage filter\"") |> should.be_true
  // Scope toggle, stage filter chips, per-card Explorer handoff.
  string.contains(html, "PERSONAL") |> should.be_true
  string.contains(html, "GROUP") |> should.be_true
  string.contains(html, ">2-1<") |> should.be_true
  string.contains(html, ">ALL<") |> should.be_true
  string.contains(html, "augment-explorer-handoff") |> should.be_true
  string.contains(html, "PATCH 19.1") |> should.be_true
}

pub fn augment_tiers_rarity_segment_switch_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Ok(sample_response())))
    |> simulate.message(app_model.SelectAugmentsRarity("prismatic"))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "Level Up!") |> should.be_true
  string.contains(html, "Pandora&#39;s Items") |> should.be_false
  // Prismatic-only tier S section renders.
  string.contains(html, "TIER S") |> should.be_true
}

pub fn augment_tiers_stage_and_scope_filters_update_model_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Ok(sample_response())))
    |> simulate.message(app_model.SelectAugmentsStage("2-1"))

  let model = simulate.model(sim)
  model.augment_tiers_stage |> should.equal("2-1")

  let sim2 =
    sim
    |> simulate.message(app_model.SelectAugmentsScope(domain.GroupSynced))
  let model2 = simulate.model(sim2)
  model2.augment_tiers_scope |> should.equal(domain.GroupSynced)

  // Scope label echoes through the response once reloaded.
  let sim3 =
    sim2
    |> simulate.message(
      app_model.AugmentTiersLoaded(
        Ok(domain.AugmentTiersResponse(scope: "group", patch: "all", rows: [])),
      ),
    )
  let html = simulate.view(sim3) |> element.to_string
  string.contains(html, "SCOPE group") |> should.be_true
}

pub fn augment_tiers_cold_start_empty_state_test() {
  // Zero ledger rows in the scope: Lumen cold-start banner renders while the
  // curated tiers still show beneath it.
  let response =
    domain.AugmentTiersResponse(scope: "personal", patch: "19.1", rows: [
      tier_row(
        "tft19_augment_pandorasitems",
        "Pandora's Items",
        "silver",
        "A",
        0,
        0,
      ),
    ])
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Ok(response)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "lumen-empty-state") |> should.be_true
  string.contains(html, "Log picks with Alt+A") |> should.be_true
  // Curated rows still render at n=0 with honest dashes — and now the LOW
  // badge too (samples are worst at n=0; the badge no longer vanishes there).
  string.contains(html, "Pandora&#39;s Items") |> should.be_true
  string.contains(html, "aug-stat-pick") |> should.be_true
  string.contains(html, "hg-low-n-badge") |> should.be_true
}

pub fn augment_tiers_open_in_explorer_handoff_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
    |> simulate.message(app_model.AugmentTiersLoaded(Ok(sample_response())))
    |> simulate.message(app_model.OpenAugmentInExplorer(
      "tft19_augment_pandorasitems",
    ))

  let model = simulate.model(sim)
  model.mode
  |> should.equal(app_model.ExplorerWorkspace)
  // The Explorer query pivots on augments with the HasAugment filter preset.
  model.query.pivot |> should.equal(domain.ByAugment)
  model.query.filters
  |> should.equal([domain.HasAugment("tft19_augment_pandorasitems", None)])
  model.query.scope |> should.equal(domain.LocalPersonal)
}

pub fn augment_tiers_loading_and_error_states_test() {
  // Before the first AugmentTiersLoaded resolves, the loading marker renders.
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.AugmentsView))
  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "augment-tiers-loading") |> should.be_true

  // A failed load surfaces the T-108 error strip with a RETRY action, and
  // the "NO LEDGER ROWS" Lumen banner is suppressed (no double message).
  let sim2 =
    sim
    |> simulate.message(
      app_model.AugmentTiersLoaded(Error(rsvp.BadUrl("offline"))),
    )
  let html2 = simulate.view(sim2) |> element.to_string
  string.contains(html2, "failed to load") |> should.be_true
  string.contains(html2, "panel-error") |> should.be_true
  string.contains(html2, "panel-retry") |> should.be_true
  string.contains(html2, "lumen-empty-state") |> should.be_false

  // RETRY re-issues the current scope/stage fetch (loading flips back on).
  let sim3 =
    sim2
    |> simulate.click(on: query.element(matching: query.test_id("panel-retry")))
  simulate.model(sim3).augment_tiers_loading |> should.be_true
}
