import app/model as app_model
import gleam/list
import gleam/option.{Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  type ConditionalCompsResponse, ArtifactDependent, ByUnit, ConditionalComp,
  ConditionalCompsResponse, HasAugment, HasItem, HasUnit, SpatDependent,
  TraitAugmentDependent,
}
import hexglass_client
import lustre/dev/simulate
import lustre/element
import rsvp

fn sample_conditionals() -> ConditionalCompsResponse {
  ConditionalCompsResponse(baseline_games: 20, baseline_avg_place: 4.5, comps: [
    ConditionalComp(
      comp_id: "cond_artifact_ahri_lichbane",
      name: "Lich Bane Choreographer Ahri",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_LichBane",
      trigger_label: "Lich Bane (Artifact)",
      carry_unit_id: "TFT19_Ahri",
      carry_name: "Ahri",
      carry_cost: 4,
      sample_size: 42,
      avg_place: 3.48,
      delta: -1.02,
      top4_rate: 71.4,
      win_rate: 23.8,
      play_rate: 1.8,
      note: "Low-mana fox-fire casts proc Lich Bane every 2s.",
      paired_bis_items: ["Spear of Shojin", "Jeweled Gauntlet"],
      early_holders: ["Neeko", "Seraphine", "Lux"],
      play_tips: ["Hold Lich Bane on Zoe or Seraphine until Ahri 2*."],
    ),
    ConditionalComp(
      comp_id: "cond_spat_smeech",
      name: "+1 Jazz Emblem Smeech",
      condition_kind: SpatDependent,
      trigger_entity_id: "TFT19_Item_JazzEmblemItem",
      trigger_label: "Jazz Emblem (+1)",
      carry_unit_id: "TFT19_Smeech",
      carry_name: "Smeech",
      carry_cost: 7,
      sample_size: 36,
      avg_place: 3.22,
      delta: -1.28,
      top4_rate: 77.8,
      win_rate: 30.5,
      play_rate: 1.4,
      note: "Emblem accelerates 9-trait unlock on Level 9.",
      paired_bis_items: ["Bloodthirster", "Titan's Resolve"],
      early_holders: ["Bard", "Ekko"],
      play_tips: ["Hit 9 traits on Level 9 to unlock Smeech."],
    ),
    ConditionalComp(
      comp_id: "cond_trait_heartsteel_aphelios",
      name: "Heartsteel Crown Aphelios",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_heartsteelcrown",
      trigger_label: "Heartsteel Crown (Trait)",
      carry_unit_id: "TFT19_Aphelios",
      carry_name: "Aphelios",
      carry_cost: 5,
      sample_size: 19,
      avg_place: 3.12,
      delta: -1.38,
      top4_rate: 78.9,
      win_rate: 36.8,
      play_rate: 0.7,
      note: "Crown accelerates the four-unique Heartsteel/Prodigy Alune quest.",
      paired_bis_items: ["Guinsoo's Rageblade", "Infinity Edge"],
      early_holders: ["Kayn", "Yone"],
      play_tips: [
        "Bias Aphelios at seven Heartsteel, then roll for Alune and Yone.",
      ],
    ),
  ])
}

pub fn conditional_comps_filter_and_explorer_handoff_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
    |> simulate.message(
      app_model.ConditionalCompsLoaded(Ok(sample_conditionals())),
    )

  let html_all = simulate.view(sim) |> element.to_string
  string.contains(html_all, "Lich Bane Choreographer Ahri") |> should.be_true
  string.contains(html_all, "+1 Jazz Emblem Smeech") |> should.be_true
  string.contains(html_all, "EARLY HOLDERS") |> should.be_true
  string.contains(html_all, "hg-low-n-badge") |> should.be_true
  string.contains(html_all, "hg-row--low-sample") |> should.be_true

  // Filter to Spat/Emblem only
  let sim_spat =
    sim
    |> simulate.message(app_model.SelectConditionalKind(Some(SpatDependent)))
  let html_spat = simulate.view(sim_spat) |> element.to_string
  string.contains(html_spat, "+1 Jazz Emblem Smeech") |> should.be_true
  string.contains(html_spat, "Lich Bane Choreographer Ahri") |> should.be_false

  // Handoff Artifact comp -> Explorer with Artifact + 2 paired BiS items + HasUnit
  let assert [artifact_comp, _, trait_aug_comp] = sample_conditionals().comps
  let sim_exp_item =
    sim
    |> simulate.message(app_model.OpenConditionalInExplorer(artifact_comp))
  let m1 = simulate.model(sim_exp_item)
  m1.mode |> should.equal(app_model.ExplorerWorkspace)
  m1.query.pivot |> should.equal(ByUnit)
  list.length(m1.query.filters) |> should.equal(4)
  let assert [
    HasItem(item_id, _),
    HasItem(bis1, _),
    HasItem(bis2, _),
    HasUnit(unit_id, _, _, _, _),
  ] = m1.query.filters
  item_id |> should.equal("TFT_Item_Artifact_LichBane")
  bis1 |> should.equal("TFT_Item_SpearOfShojin")
  bis2 |> should.equal("TFT_Item_JeweledGauntlet")
  unit_id |> should.equal("TFT19_Ahri")

  // Handoff Trait Augment comp -> Explorer with HasAugment + HasUnit
  let sim_exp_aug =
    sim
    |> simulate.message(app_model.OpenConditionalInExplorer(trait_aug_comp))
  let assert [HasAugment(aug_id, _), HasUnit(sona_id, _, _, _, _)] =
    simulate.model(sim_exp_aug).query.filters
  aug_id |> should.equal("tft19_augment_heartsteelcrown")
  sona_id |> should.equal("TFT19_Aphelios")
}

// T-120: a comp with no measured games renders as EDITORIAL with "—" stats.
pub fn unmeasured_comp_renders_editorial_test() {
  let resp = sample_conditionals()
  let editorial =
    domain.ConditionalCompsResponse(
      ..resp,
      comps: list.map(resp.comps, fn(c) {
        domain.ConditionalComp(..c, sample_size: 0, avg_place: 0.0)
      }),
    )
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
    |> simulate.message(app_model.ConditionalCompsLoaded(Ok(editorial)))
    |> simulate.view
    |> element.to_string
  string.contains(html, "EDITORIAL") |> should.be_true
  string.contains(html, "0.00%") |> should.be_false
}

/// A failed fetch renders the error strip with a RETRY path — never the
/// false "NO CONDITIONAL LINES" claim about data that was never delivered.
pub fn fetch_failure_shows_error_strip_not_empty_claim_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
    |> simulate.message(
      app_model.ConditionalCompsLoaded(Error(rsvp.NetworkError)),
    )

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "panel-error") |> should.be_true
  string.contains(html, "reach the local server") |> should.be_true
  string.contains(html, "NO CONDITIONAL LINES") |> should.be_false
}

// T-142: off-meta card rows carry the stacking hook used at ≤700px.
pub fn conditional_rows_carry_stack_hook_test() {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
  |> simulate.message(
    app_model.ConditionalCompsLoaded(Ok(sample_conditionals())),
  )
  |> simulate.view
  |> element.to_string
  |> string.contains("hg-cond-row hg-card-stack")
  |> should.be_true
}

// The toolbar reports how many lines the filter leaves, and each card leads
// with the condition and the placement gain over the baseline.
pub fn conditional_view_shows_count_condition_and_headline_test() {
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
    |> simulate.message(
      app_model.ConditionalCompsLoaded(Ok(sample_conditionals())),
    )
    |> simulate.view
    |> element.to_string
  string.contains(html, "data-test-id=\"cond-count\"") |> should.be_true
  string.contains(html, "BASELINE AVG") |> should.be_true
  string.contains(html, "aria-label=\"NEEDS\"") |> should.be_true
  string.contains(html, "hg-om-needs") |> should.be_true
  string.contains(html, "VS BASE") |> should.be_true
}

pub fn conditional_view_hides_prior_baseline_without_games_test() {
  let editorial_only =
    ConditionalCompsResponse(
      baseline_games: 0,
      baseline_avg_place: 4.5,
      comps: list.map(sample_conditionals().comps, fn(c) {
        ConditionalComp(..c, sample_size: 0)
      }),
    )
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.ConditionalComps))
    |> simulate.message(app_model.ConditionalCompsLoaded(Ok(editorial_only)))
    |> simulate.view
    |> element.to_string
  string.contains(html, "BASELINE AVG") |> should.be_true
  string.contains(html, ">4.50<") |> should.be_false
}
