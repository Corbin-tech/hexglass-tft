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

fn sample_conditionals() -> ConditionalCompsResponse {
  ConditionalCompsResponse(baseline_avg_place: 4.5, comps: [
    ConditionalComp(
      comp_id: "cond_artifact_ahri",
      name: "Lich Bane K/DA Ahri",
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
    ),
    ConditionalComp(
      comp_id: "cond_trait_sona",
      name: "Inspired Collab Fast-10 Sona",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_trait_collab_crest",
      trigger_label: "Collab Crest (Trait)",
      carry_unit_id: "TFT19_Sona",
      carry_name: "Sona",
      carry_cost: 7,
      sample_size: 19,
      avg_place: 3.12,
      delta: -1.38,
      top4_rate: 78.9,
      win_rate: 36.8,
      play_rate: 0.7,
      note: "Extra Collab slot farms 20 inspirations early.",
    ),
  ])
}

pub fn conditional_comps_filter_and_explorer_handoff_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.ConditionalComps,
    ))
    |> simulate.message(
      hexglass_client.ConditionalCompsLoaded(Ok(sample_conditionals())),
    )

  let html_all = simulate.view(sim) |> element.to_string
  string.contains(html_all, "Lich Bane K/DA Ahri") |> should.be_true
  string.contains(html_all, "+1 Jazz Emblem Smeech") |> should.be_true
  string.contains(html_all, "hg-low-n-badge") |> should.be_true
  string.contains(html_all, "hg-row--low-sample") |> should.be_false

  // Filter to Spat/Emblem only
  let sim_spat =
    sim
    |> simulate.message(
      hexglass_client.SelectConditionalKind(Some(SpatDependent)),
    )
  let html_spat = simulate.view(sim_spat) |> element.to_string
  string.contains(html_spat, "+1 Jazz Emblem Smeech") |> should.be_true
  string.contains(html_spat, "Lich Bane K/DA Ahri") |> should.be_false

  // Handoff Artifact comp -> Explorer with HasItem + HasUnit
  let assert [artifact_comp, _, trait_aug_comp] = sample_conditionals().comps
  let sim_exp_item =
    sim
    |> simulate.message(hexglass_client.OpenConditionalInExplorer(artifact_comp))
  let m1 = simulate.model(sim_exp_item)
  m1.mode |> should.equal(hexglass_client.ExplorerWorkspace)
  m1.query.pivot |> should.equal(ByUnit)
  list.length(m1.query.filters) |> should.equal(2)
  let assert [HasItem(item_id, _), HasUnit(unit_id, _, _, _, _)] =
    m1.query.filters
  item_id |> should.equal("TFT_Item_Artifact_LichBane")
  unit_id |> should.equal("TFT19_Ahri")

  // Handoff Trait Augment comp -> Explorer with HasAugment + HasUnit
  let sim_exp_aug =
    sim
    |> simulate.message(hexglass_client.OpenConditionalInExplorer(
      trait_aug_comp,
    ))
  let assert [HasAugment(aug_id, _), HasUnit(sona_id, _, _, _, _)] =
    simulate.model(sim_exp_aug).query.filters
  aug_id |> should.equal("tft19_augment_trait_collab_crest")
  sona_id |> should.equal("TFT19_Sona")
}
