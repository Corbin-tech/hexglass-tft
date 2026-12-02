import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  BisItemStat, CompGuide, CompTrait, CompUnit, CompsResponse, Fast9, MetaComp,
  TierS,
}
import hexglass_client
import lustre/dev/simulate
import lustre/element

pub fn comp_detail_guide_open_hydrate_and_back_test() {
  let smeech_comp =
    MetaComp(
      comp_id: "TFT19_Jazz::TFT19_Smeech",
      name: "Jazz Smeech",
      tier: TierS,
      sample_size: 8,
      avg_place: 2.1,
      shrunk_place: 3.1,
      top4_rate: 87.5,
      win_rate: 37.5,
      play_rate: 25.0,
      primary_trait_id: "TFT19_Jazz",
      primary_carry_id: "TFT19_Smeech",
      traits: [CompTrait("TFT19_Jazz", "Jazz", "", 4)],
      units: [
        CompUnit(
          unit_id: "TFT19_Smeech",
          display_name: "Smeech",
          icon_path: "",
          cost: 7,
          avg_star: 2.0,
          is_carry: True,
          bis_items: [
            BisItemStat(
              item_id: "TFT_Item_GuinsoosRageblade",
              display_name: "Guinsoo's Rageblade",
              icon_path: "",
              sample_size: 5,
              avg_place: 1.8,
              delta: -0.3,
            ),
          ],
        ),
      ],
      tank_bis: [],
      utility_items: [],
      utility_holder: "Bard",
    )

  let guide =
    CompGuide(
      comp_id: "TFT19_Jazz::TFT19_Smeech",
      archetype: Fast9,
      tempo_window: "Push 9 @ 5-1 (70g+)",
      starting_board: ["Bard", "Ezreal", "Lucian", "Kennen"],
      item_holder: "Ezreal",
      item_priority: ["Recurve Bow", "B.F. Sword", "Needlessly Large Rod"],
      tips: ["Stage 2: Slam Guinsoo's Rageblade early on Ezreal."],
      unlock_notes: [
        "Smeech (7-cost): Reach Level 9 and activate 9 or more non-unique traits.",
      ],
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.MetaComps,
    ))
    |> simulate.message(
      hexglass_client.CompsLoaded(Ok(CompsResponse(12, [smeech_comp]))),
    )
    |> simulate.message(hexglass_client.OpenCompGuide(smeech_comp))
    |> simulate.message(hexglass_client.CompGuideLoaded(Ok(guide)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "comp-detail-view") |> should.be_true
  string.contains(html, "Fast 9") |> should.be_true
  string.contains(html, "Push 9 @ 5-1 (70g+)") |> should.be_true
  string.contains(html, "HOLDER: Ezreal") |> should.be_true
  string.contains(html, "Recurve Bow") |> should.be_true
  string.contains(html, "SET 19 UNLOCK CALLOUTS") |> should.be_true

  let back = sim |> simulate.message(hexglass_client.CloseCompGuide)
  simulate.model(back).selected_comp |> should.equal(None)
  simulate.model(back).selected_comp_guide |> should.equal(None)
}
