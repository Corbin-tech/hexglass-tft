import app/model as app_model
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  type MetaComp, BisItemStat, CompGuide, CompTrait, CompUnit, CompsResponse,
  Fast9, MetaComp, TierS,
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
          star_target: 0,
          is_tank: False,
          role: "",
          unit_id: "TFT19_Smeech",
          display_name: "Smeech",
          icon_path: "",
          cost: 7,
          avg_star: 2.0,
          is_carry: True,
          bis_items: [
            BisItemStat(
              item_id: "TFT_Item_SteraksGage",
              display_name: "Sterak's Gage",
              icon_path: "",
              sample_size: 5,
              avg_place: 1.8,
              delta: -0.3,
            ),
          ],
        ),
      ],
      tank_bis: [
        BisItemStat(
          item_id: "TFT_Item_WarmogsArmor",
          display_name: "Warmog's Armor",
          icon_path: "",
          sample_size: 4,
          avg_place: 2.3,
          delta: -0.25,
        ),
      ],
      utility_items: [
        BisItemStat(
          item_id: "TFT_Item_LastWhisper",
          display_name: "Last Whisper",
          icon_path: "",
          sample_size: 3,
          avg_place: 2.2,
          delta: -0.35,
        ),
      ],
      utility_holder: "Bard",
      thiefs_gloves: None,
      force_conditions: ["HP / ECON-GATED"],
    )

  let guide =
    CompGuide(
      comp_id: "TFT19_Jazz::TFT19_Smeech",
      archetype: Fast9,
      tempo_window: "Push 9 @ 5-1 (70g+)",
      starting_board: ["Renekton", "Lucian", "Sett", "Ziggs"],
      item_holder: "Renekton",
      item_priority: ["B.F. Sword", "Giant's Belt", "Negatron Cloak"],
      tips: [
        "Stage 2: Hold Sterak's Gage components on Renekton while building trait count.",
      ],
      unlock_notes: [
        "Smeech (7-cost): Reach Level 9 and activate 9 or more non-unique traits.",
      ],
      opener_tips: [
        "Best Opener: upgraded multi-trait board with fighter items on Renekton.",
      ],
      holder_chains: ["Fighter Chain: Renekton (2g) -> Smeech (7g)."],
      max_cap_tips: ["Level 9 -> 10 Cap: Replace 1-cost bots with 2* 5-costs."],
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(
      app_model.CompsLoaded(Ok(CompsResponse(12, [smeech_comp]))),
    )
    |> simulate.message(app_model.OpenCompGuide(smeech_comp))
    |> simulate.message(app_model.CompGuideLoaded(Ok(guide)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "comp-detail-view") |> should.be_true
  // The badge shows the data-driven plan; the authored tempo stays.
  string.contains(html, "comp-detail-archetype") |> should.be_true
  string.contains(html, "Push 9 @ 5-1 (70g+)") |> should.be_true
  string.contains(html, "HOLDER: Renekton") |> should.be_true
  string.contains(html, "B.F. Sword") |> should.be_true
  string.contains(html, "DA_Component_BFSword.png") |> should.be_true
  string.contains(html, "comp-detail-tank-bis") |> should.be_true
  string.contains(html, "DA_WarmogsArmor.png") |> should.be_true
  string.contains(html, "comp-detail-utility-bis") |> should.be_true
  string.contains(html, "BEST HOLDER: Bard") |> should.be_true
  string.contains(html, "SET 19 UNLOCK CALLOUTS") |> should.be_true
  string.contains(html, "comp-detail-enrichment") |> should.be_true
  string.contains(html, "ITEM-HOLDER CHAINS") |> should.be_true
  string.contains(html, "MAX-CAP") |> should.be_true
  // A loaded (measured) guide never carries the provisional marker.
  string.contains(html, "PROVISIONAL") |> should.be_false

  let back = sim |> simulate.message(app_model.CloseCompGuide)
  simulate.model(back).selected_comp |> should.equal(None)
  simulate.model(back).selected_comp_guide |> should.equal(None)
}

fn meta_comp() -> MetaComp {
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
        star_target: 0,
        is_tank: False,
        role: "",
        unit_id: "TFT19_Smeech",
        display_name: "Smeech",
        icon_path: "",
        cost: 7,
        avg_star: 2.0,
        is_carry: True,
        bis_items: [],
      ),
      CompUnit(
        star_target: 0,
        is_tank: False,
        role: "",
        unit_id: "TFT19_Vi",
        display_name: "Vi",
        icon_path: "",
        cost: 5,
        avg_star: 2.0,
        is_carry: False,
        bis_items: [],
      ),
    ],
    tank_bis: [],
    utility_items: [],
    utility_holder: "Bard",
    thiefs_gloves: None,
    force_conditions: [],
  )
}

/// T-083: RECOMMENDED POSITIONING — 4x7 hex grid, both variants always
/// offered (STANDARD | CORNER), consensus chips, role legend, tip line, and
/// the honest provenance badge.
pub fn comp_detail_recommended_positioning_test() {
  let smeech_comp = meta_comp()
  let positioning =
    domain.CompPositioning(
      comp_id: smeech_comp.comp_id,
      sample_games: 24,
      provenance: domain.ConsensusData,
      variants: [
        domain.PositioningVariant(
          name: "STANDARD",
          sample_n: 24,
          positioned_units: [
            domain.PositionedUnit(
              unit_id: "TFT19_Smeech",
              name: "Smeech",
              board_row: 0,
              board_col: 0,
              star_target: 2,
              role: domain.Carry,
              consensus_pct: Some(75.0),
            ),
            domain.PositionedUnit(
              unit_id: "TFT19_Vi",
              name: "Vi",
              board_row: 3,
              board_col: 3,
              star_target: 2,
              role: domain.Frontline,
              consensus_pct: Some(50.0),
            ),
          ],
        ),
        domain.PositioningVariant(
          name: "CORNER",
          sample_n: 18,
          positioned_units: [
            domain.PositionedUnit(
              unit_id: "TFT19_Smeech",
              name: "Smeech",
              board_row: 0,
              board_col: 6,
              star_target: 2,
              role: domain.Carry,
              consensus_pct: Some(66.67),
            ),
          ],
        ),
      ],
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(
      app_model.CompsLoaded(
        Ok(
          domain.CompsResponse(12, [
            smeech_comp,
          ]),
        ),
      ),
    )
    |> simulate.message(app_model.OpenCompGuide(smeech_comp))
    |> simulate.message(app_model.CompPositioningLoaded(Ok(positioning)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "RECOMMENDED POSITIONING") |> should.be_true
  string.contains(html, "pos-section") |> should.be_true
  // Both variants are always offered (never a single command).
  string.contains(html, ">STANDARD<") |> should.be_true
  string.contains(html, ">CORNER<") |> should.be_true
  // 4x7 grid: 28 hex cells; occupied cells carry portraits.
  string.contains(html, "hg-hex-cell") |> should.be_true
  string.contains(html, "pos-cell-0-0") |> should.be_true
  string.contains(html, "pos-cell-3-3") |> should.be_true
  string.contains(html, "pos-cell-3-6") |> should.be_true
  // Consensus chips (num class) + sample honesty.
  string.contains(html, "75.00%") |> should.be_true
  string.contains(html, "n=24") |> should.be_true
  // Carry / Frontline / Utility legend + one positioning tip line.
  string.contains(html, "CARRY") |> should.be_true
  string.contains(html, "FRONTLINE") |> should.be_true
  string.contains(html, "UTILITY") |> should.be_true
  string.contains(html, "BODY-BLOCK") |> should.be_true
  // Honest provenance badge.
  string.contains(html, "CONSENSUS") |> should.be_true

  // Switching variants updates the grid.
  let sim2 =
    sim
    |> simulate.message(app_model.SelectPositioningVariant("CORNER"))
  let model = simulate.model(sim2)
  model.comp_positioning_variant |> should.equal("CORNER")
  let html2 = simulate.view(sim2) |> element.to_string
  string.contains(html2, "pos-cell-0-6") |> should.be_true
}

/// Template provenance renders the honest TEMPLATE badge when the ledger is
/// below the n >= 20 data floor.
pub fn comp_detail_positioning_template_provenance_test() {
  let smeech_comp = meta_comp()
  let positioning =
    domain.CompPositioning(
      comp_id: smeech_comp.comp_id,
      sample_games: 0,
      provenance: domain.TemplateOnly,
      variants: [
        domain.PositioningVariant(
          name: "STANDARD",
          sample_n: 0,
          positioned_units: [],
        ),
        domain.PositioningVariant(
          name: "CORNER",
          sample_n: 0,
          positioned_units: [],
        ),
      ],
    )
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(
      app_model.CompsLoaded(
        Ok(
          domain.CompsResponse(12, [
            smeech_comp,
          ]),
        ),
      ),
    )
    |> simulate.message(app_model.OpenCompGuide(smeech_comp))
    |> simulate.message(app_model.CompPositioningLoaded(Ok(positioning)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "TEMPLATE") |> should.be_true
  // Empty template variants never render a silently all-empty 28-cell grid:
  // the honest empty-state note takes the board's place.
  string.contains(html, "pos-empty-note") |> should.be_true
  string.contains(html, "No positioning telemetry recorded") |> should.be_true
  string.contains(html, "pos-cell-0-0") |> should.be_false
}

/// Until /api/comps/guide resolves, the local fallback guide's cards carry a
/// visible PROVISIONAL marker so invented defaults are never mistaken for
/// measured telemetry; the loaded guide clears it.
pub fn fallback_guide_cards_are_marked_provisional_test() {
  let comp = meta_comp()
  let pending =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(CompsResponse(12, [comp]))))
    |> simulate.message(app_model.OpenCompGuide(comp))
    |> simulate.view
    |> element.to_string
  // Fallback content still renders (zero blank flash)...
  string.contains(pending, "Strongest 2* Frontline") |> should.be_true
  // ...but every guide-derived card is visibly flagged as provisional.
  string.contains(pending, "guide-provisional-starting-board")
  |> should.be_true
  string.contains(pending, "guide-provisional-item-priority")
  |> should.be_true
  string.contains(pending, "guide-provisional-openers") |> should.be_true
}

// Comp guide: the game plan card lists upgrade targets from star targets.
pub fn game_plan_card_lists_upgrade_targets_test() {
  let comp = meta_comp()
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(CompsResponse(12, [comp]))))
    |> simulate.message(app_model.OpenCompGuide(comp))
    |> simulate.view
    |> element.to_string
  string.contains(html, "comp-game-plan") |> should.be_true
  string.contains(html, "UPGRADE TARGETS") |> should.be_true
  string.contains(html, "LEVELING") |> should.be_true
}

// Comp guide: Thief's Gloves gets its own verdict from the comp's games.
pub fn thiefs_gloves_verdict_renders_test() {
  let comp =
    domain.MetaComp(
      ..meta_comp(),
      thiefs_gloves: Some(domain.ItemInsight(
        item_id: "TFT_Item_ThiefsGloves",
        holder_id: "TFT19_Ziggs",
        holder_name: "Ziggs",
        sample_size: 14,
        avg_place: 3.4,
        delta: -0.6,
      )),
    )
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(app_model.SelectViewMode(app_model.MetaComps))
    |> simulate.message(app_model.CompsLoaded(Ok(CompsResponse(12, [comp]))))
    |> simulate.message(app_model.OpenCompGuide(comp))
    |> simulate.view
    |> element.to_string
  string.contains(html, "comp-detail-thiefs-gloves") |> should.be_true
  string.contains(html, "good in this comp, best on Ziggs") |> should.be_true
}
