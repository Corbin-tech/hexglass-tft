import gleam/float
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import hexglass/augment_tiers
import hexglass/codec
import hexglass/collab_solver
import hexglass/comp_roles
import hexglass/domain.{
  ByCarryTrio, ByHolder, DiamondPlus, ExcludeAugment, ExcludeItem, ExcludeTrait,
  ExcludeUnit, ExplorerQuery, ExplorerResponse, HasAugment, HasItem, HasTrait,
  HasUnit, IntBounds, LocalPersonal, SavedBookmark, SortByDelta, Stage21,
  Stage32, StagedAugmentPick, StatBucket,
}
import hexglass/player_review
import hexglass/query_parser
import hexglass/riot_ids
import hexglass/set19_catalog
import hexglass/stats
import hexglass/study_group
import hexglass/unit_intel

pub fn main() {
  gleeunit.main()
}

pub fn stats_math_test() {
  stats.placement_delta(3.8, 4.25)
  |> float.loosely_equals(-0.45, tolerating: 0.0001)
  |> should.be_true

  stats.bayesian_shrunk_place(10, 5, 4.5, 10.0)
  |> float.loosely_equals(55.0 /. 15.0, tolerating: 0.0001)
  |> should.be_true

  stats.rate_pct(3, 4)
  |> should.equal(75.0)

  stats.rate_pct(0, 0)
  |> should.equal(0.0)

  stats.is_low_sample(49)
  |> should.be_true

  stats.is_low_sample(50)
  |> should.be_false

  // Place-adjusted delta avoids high-play-rate dilution
  stats.adjusted_placement_delta(16, 8, 28, 10)
  |> float.loosely_equals(-4.0, tolerating: 0.0001)
  |> should.be_true

  // 95% CI & worst-case shrunk placement penalize tiny samples
  let ci_small = stats.ci95_half_width(4, 10, 2)
  let ci_large = stats.ci95_half_width(200, 1000, 100)
  { ci_small >. ci_large } |> should.be_true

  let wc = stats.worst_case_shrunk_place(10, 30, 5, 4.5, 10.0)
  { wc >. stats.bayesian_shrunk_place(10, 5, 4.5, 10.0) && wc <=. 8.0 }
  |> should.be_true
}

pub fn query_parser_dsl_test() {
  let filters =
    query_parser.parse_tokens(
      "+ahri:2+ !lux item:shojin@ahri !item:bt trait:arcanist:4 !trait:bruiser aug:2-1:pandoras !aug:cursed_crown",
    )

  filters
  |> should.equal([
    HasUnit("ahri", IntBounds(Some(2), None), IntBounds(None, None), [], []),
    ExcludeUnit("lux"),
    HasItem("shojin", Some("ahri")),
    ExcludeItem("bt"),
    HasTrait("arcanist", 4, None),
    ExcludeTrait("bruiser"),
    HasAugment("pandoras", Some(Stage21)),
    ExcludeAugment("cursed_crown"),
  ])
}

pub fn persisted_dsl_preserves_canonical_case_test() {
  let assert [unit, item, trait, augment] =
    query_parser.parse_tokens(
      "+TFT19_Ezreal ITEM:TFT_Item_SpearOfShojin@TFT19_Ezreal !TRAIT:TFT19_EDM aug:Aug_MixedCase",
    )
  unit
  |> should.equal(
    HasUnit(
      "TFT19_Ezreal",
      IntBounds(None, None),
      IntBounds(None, None),
      [],
      [],
    ),
  )
  item |> should.equal(HasItem("TFT_Item_SpearOfShojin", Some("TFT19_Ezreal")))
  trait |> should.equal(ExcludeTrait("TFT19_EDM"))
  augment |> should.equal(HasAugment("Aug_MixedCase", None))
  [unit, item, trait, augment]
  |> list.each(fn(filter) {
    query_parser.format_filter(filter)
    |> query_parser.parse_tokens
    |> should.equal([filter])
  })
}

pub fn unit_item_constraints_roundtrip_with_stars_test() {
  [
    #(
      "+TFT19_Ezreal:2+[TFT_Item_InfinityEdge,TFT_Item_InfinityEdge,TFT_Item_SpearOfShojin,-TFT_Item_GuinsoosRageblade]#3",
      HasUnit(
        "TFT19_Ezreal",
        IntBounds(Some(2), None),
        IntBounds(Some(3), Some(3)),
        [
          "TFT_Item_InfinityEdge",
          "TFT_Item_InfinityEdge",
          "TFT_Item_SpearOfShojin",
        ],
        ["TFT_Item_GuinsoosRageblade"],
      ),
    ),
    #(
      "+ezreal:3[shojin,-guinsoo]",
      HasUnit(
        "ezreal",
        IntBounds(Some(3), Some(3)),
        IntBounds(None, None),
        ["shojin"],
        ["guinsoo"],
      ),
    ),
    #(
      "+ezreal[]#1-3",
      HasUnit(
        "ezreal",
        IntBounds(None, None),
        IntBounds(Some(1), Some(3)),
        [],
        [],
      ),
    ),
    #(
      "+ezreal[]#0",
      HasUnit(
        "ezreal",
        IntBounds(None, None),
        IntBounds(Some(0), Some(0)),
        [],
        [],
      ),
    ),
    #(
      "+ezreal",
      HasUnit("ezreal", IntBounds(None, None), IntBounds(None, None), [], []),
    ),
  ]
  |> list.each(fn(entry) {
    let #(dsl, filter) = entry
    query_parser.parse_tokens(dsl) |> should.equal([filter])
    query_parser.format_filter(filter) |> should.equal(dsl)
  })
}

pub fn malformed_unit_items_report_the_original_token_test() {
  [
    "+ezreal[ie", "+ezrealie]", "+ezreal[[ie]]", "+ezreal[ie]junk",
    "+ezreal[ie,,shojin]", "+ezreal[ie,]", "+ezreal[-]", "+ezreal#3",
    "+ezreal[ie]#", "+ezreal[ie]#x", "+ezreal[ie]#-1", "+ezreal[ie]#3-1",
    "+ezreal[ie]#1-", "+ezreal[ie]#1-2-3",
  ]
  |> list.each(fn(dsl) {
    query_parser.parse_commands(dsl) |> should.equal([#(dsl, Error(Nil))])
  })
}

pub fn item_family_and_clean_sample_roundtrip_test() {
  let dsl =
    "family:artifact -radiant +ezreal[family:support,-family:emblem]#3 clean:sample@ezreal"
  let #(filters, errors) = query_parser.parse_tokens_strict(dsl)
  errors |> should.equal([])
  list.length(filters) |> should.equal(4)
  filters
  |> list.map(query_parser.format_filter)
  |> string.join(" ")
  |> should.equal(
    "family:artifact !family:radiant +ezreal[family:support,-family:emblem]#3 clean:sample@ezreal",
  )
  query_parser.parse_tokens_strict("family:unknown +ezreal[-family:unknown]").1
  |> should.equal(["family:unknown", "+ezreal[-family:unknown]"])
  let q =
    ExplorerQuery(
      None,
      DiamondPlus,
      LocalPersonal,
      filters,
      ByCarryTrio("ezreal"),
      1,
      SortByDelta,
    )
  let encoded = codec.encode_explorer_query(q) |> json.to_string
  json.parse(encoded, codec.explorer_query_decoder()) |> should.equal(Ok(q))
}

pub fn holders_pivot_codec_roundtrip_test() {
  let query =
    ExplorerQuery(
      None,
      DiamondPlus,
      LocalPersonal,
      [HasItem("shojin", None)],
      ByHolder("shojin"),
      1,
      SortByDelta,
    )
  let encoded = codec.encode_explorer_query(query) |> json.to_string
  json.parse(encoded, codec.explorer_query_decoder()) |> should.equal(Ok(query))
}

pub fn codec_roundtrip_test() {
  let query =
    ExplorerQuery(
      patch: Some("18.7"),
      rank_floor: DiamondPlus,
      scope: LocalPersonal,
      filters: [
        HasUnit(
          "ahri",
          IntBounds(Some(2), Some(3)),
          IntBounds(Some(3), Some(3)),
          ["shojin"],
          ["bt"],
        ),
        ExcludeTrait("bruiser"),
        HasItem("shojin", Some("ahri")),
        HasAugment("pandoras", Some(Stage21)),
      ],
      pivot: ByCarryTrio("ahri"),
      min_sample: 5,
      sort_by: SortByDelta,
    )

  let encoded = codec.encode_explorer_query(query) |> json.to_string
  let assert Ok(decoded) = json.parse(encoded, codec.explorer_query_decoder())
  decoded |> should.equal(query)

  let bookmark = SavedBookmark("bm_1", "Ahri Arcanist", True, query)
  let bm_json = codec.encode_bookmark(bookmark) |> json.to_string
  let assert Ok(bm_decoded) = json.parse(bm_json, codec.bookmark_decoder())
  bm_decoded |> should.equal(bookmark)

  let resp =
    ExplorerResponse(120, 4.1, 58.3, 16.6, [
      StatBucket(
        "pandoras",
        "Pandora's Items",
        18,
        3.5,
        -0.6,
        3.85,
        72.2,
        22.2,
        15.0,
        0.42,
        4.06,
      ),
    ])
  let resp_json = codec.encode_explorer_response(resp) |> json.to_string
  let assert Ok(resp_decoded) =
    json.parse(resp_json, codec.explorer_response_decoder())
  resp_decoded |> should.equal(resp)

  let staged =
    StagedAugmentPick(
      "sess_1",
      Stage32,
      "pandoras",
      ["pandoras", "cursed_crown", "healing_orbs"],
      1_795_700_000,
    )
  let staged_json = codec.encode_staged_augment_pick(staged) |> json.to_string
  let assert Ok(staged_decoded) =
    json.parse(staged_json, codec.staged_augment_pick_decoder())
  staged_decoded |> should.equal(staged)
}

pub fn comp_tier_scoring_and_codec_test() {
  stats.assign_comp_tier(3.5, 68.0, 25) |> should.equal(domain.TierS)
  stats.assign_comp_tier(4.1, 54.0, 25) |> should.equal(domain.TierA)
  stats.assign_comp_tier(4.5, 44.0, 25) |> should.equal(domain.TierB)
  stats.assign_comp_tier(5.1, 30.0, 25) |> should.equal(domain.TierC)
  // T-094: below n = 20 a comp can never be S or A, however strong.
  stats.assign_comp_tier(2.0, 100.0, 4) |> should.equal(domain.TierB)
  stats.assign_comp_tier(3.5, 68.0, 19) |> should.equal(domain.TierB)
  stats.assign_comp_tier(2.0, 100.0, 2) |> should.equal(domain.TierC)

  let comps_resp =
    domain.CompsResponse(total_games: 12, comps: [
      domain.MetaComp(
        comp_id: "TFT18_Arcanist::TFT18_Ahri",
        name: "Arcanist Ahri",
        tier: domain.TierS,
        sample_size: 4,
        avg_place: 2.0,
        shrunk_place: 3.25,
        top4_rate: 100.0,
        win_rate: 25.0,
        play_rate: 33.3,
        primary_trait_id: "TFT18_Arcanist",
        primary_carry_id: "TFT18_Ahri",
        traits: [
          domain.CompTrait(
            "TFT18_Arcanist",
            "Arcanist",
            "assets/arcanist.png",
            4,
          ),
        ],
        units: [
          domain.CompUnit(
            star_target: 0,
            is_tank: False,
            role: "",
            unit_id: "TFT18_Ahri",
            display_name: "Ahri",
            icon_path: "assets/ahri.png",
            cost: 4,
            avg_star: 2.0,
            is_carry: True,
            bis_items: [
              domain.BisItemStat(
                item_id: "TFT_Item_SpearOfShojin",
                display_name: "Spear of Shojin",
                icon_path: "assets/shojin.png",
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
        thiefs_gloves: Some(domain.ItemInsight(
          item_id: "TFT_Item_ThiefsGloves",
          holder_id: "TFT19_Ziggs",
          holder_name: "Ziggs",
          sample_size: 12,
          avg_place: 3.5,
          delta: -0.5,
        )),
        force_conditions: ["UNCONTESTED", "NEEDS 4-COST HIT @ 4-2"],
      ),
    ])

  let encoded = codec.encode_comps_response(comps_resp) |> json.to_string
  let assert Ok(decoded) = json.parse(encoded, codec.comps_response_decoder())
  decoded |> should.equal(comps_resp)

  let guide =
    domain.CompGuide(
      comp_id: "TFT19_KDA::TFT19_Ahri",
      archetype: domain.Fast8,
      tempo_window: "Roll 4-2 @ Lvl 8",
      starting_board: ["Lillia", "Seraphine"],
      item_holder: "Seraphine",
      item_priority: ["Tear of the Goddess", "Needlessly Large Rod"],
      tips: ["Stage 2: Slam Shojin on Seraphine."],
      unlock_notes: ["Seraphine (2-cost): Cast 12 spells."],
      opener_tips: ["Best Opener: 3 K/DA + 2 Bodyguard."],
      holder_chains: ["Seraphine (2g) -> Ahri (4g)."],
      max_cap_tips: ["Level 9: Add K/DA Akali."],
    )
  let guide_json = codec.encode_comp_guide(guide) |> json.to_string
  let assert Ok(guide_decoded) =
    json.parse(guide_json, codec.comp_guide_decoder())
  guide_decoded |> should.equal(guide)
}

pub fn player_review_climb_and_most_played_test() {
  let matches = [
    domain.MatchHistoryEntry(
      match_id: "NA1_S19_002",
      patch: "19.1",
      placement: 1,
      played_at: 1_764_601_000,
      units: [
        domain.MatchHistoryUnit("TFT19_Ezreal", "Ezreal", 2, 3, [
          "Spear of Shojin", "Infinity Edge",
        ]),
        domain.MatchHistoryUnit("TFT19_Yuumi", "Yuumi", 4, 2, ["Blue Buff"]),
      ],
      traits: [domain.MatchHistoryTrait("Arcade", 3)],
      queue_id: 1100,
      augments: ["Pandora's Items"],
    ),
    domain.MatchHistoryEntry(
      match_id: "NA1_S19_001",
      patch: "19.1",
      placement: 3,
      played_at: 1_764_600_000,
      units: [
        domain.MatchHistoryUnit("TFT19_Ezreal", "Ezreal", 2, 2, [
          "Spear of Shojin",
        ]),
        domain.MatchHistoryUnit("TFT19_Ahri", "Ahri", 4, 2, ["Blue Buff"]),
      ],
      traits: [domain.MatchHistoryTrait("Mecha", 4)],
      queue_id: 1160,
      augments: ["Healing Orbs II"],
    ),
  ]

  let review = player_review.analyze(matches, 400)
  list.length(review.axes) |> should.equal(6)
  list.length(review.climb) |> should.equal(2)
  let assert [first_pt, last_pt] = review.climb
  first_pt.match_id |> should.equal("NA1_S19_001")
  last_pt.cumulative_lp |> should.equal(400)

  let assert [top_unit, ..] = review.top_units
  top_unit.unit_id |> should.equal("TFT19_Ezreal")
  top_unit.games |> should.equal(2)
}

pub fn set19_augment_tiers_lookup_test() {
  let assert Some(cc) = augment_tiers.lookup_tier("tft19_augment_cursedcrown")
  cc.curated_tier |> should.equal("S")
  cc.name |> should.equal("Cursed Crown")

  let assert Some(pan) = augment_tiers.lookup_tier("Pandora's Items")
  pan.curated_tier |> should.equal("A")

  list.length(augment_tiers.default_sample_offers()) |> should.equal(3)
}

pub fn study_group_ladder_and_playbook_test() {
  let g = study_group.initial_group_state()
  let ladder = study_group.sorted_ladder(g.members)
  let assert [top, ..] = ladder
  top.game_name |> should.equal("Nori")

  let g2 =
    study_group.add_playbook(
      g,
      "Fast 8 Mecha Ahri",
      "HexPlayer",
      "TFT19_Ahri",
      "Hold Shojin on Lux opener.",
    )
  list.length(g2.playbooks) |> should.equal(list.length(g.playbooks) + 1)

  let g3 =
    study_group.add_stage_note(
      g2,
      "rev_na1_s19_001",
      "5-1",
      "HexPlayer",
      "Swap Yuumi to opposite corner against assassins.",
    )
  let assert [rev, ..] = g3.match_reviews
  list.length(rev.stage_notes) |> should.equal(3)
}

pub fn set19_trait_breakpoints_test() {
  // True Damage requires 3 (not 2)
  collab_solver.active_breakpoint("True Damage", 2) |> should.equal(0)
  collab_solver.active_breakpoint("True Damage", 3) |> should.equal(3)
  // Heartsteel is 1 -> 3 -> 5 -> 7
  collab_solver.active_breakpoint("Heartsteel", 1) |> should.equal(1)
  collab_solver.active_breakpoint("Heartsteel", 2) |> should.equal(1)
  collab_solver.active_breakpoint("Heartsteel", 3) |> should.equal(3)
  // K/DA & Pentakill require 3
  collab_solver.active_breakpoint("K/DA", 2) |> should.equal(0)
  collab_solver.active_breakpoint("K/DA", 3) |> should.equal(3)
}

pub fn set19_catalog_and_game_modes_test() {
  domain.game_mode_to_queue_id(domain.RankedMode) |> should.equal(Some(1100))
  domain.game_mode_to_queue_id(domain.NormalMode) |> should.equal(Some(1090))
  domain.game_mode_to_queue_id(domain.DoubleUpMode) |> should.equal(Some(1160))
  domain.game_mode_to_queue_id(domain.AllModes) |> should.equal(None)
  domain.game_mode_from_string("double_up") |> should.equal(domain.DoubleUpMode)

  list.length(set19_catalog.base_components()) |> should.equal(10)
  list.length(set19_catalog.regular_items()) |> should.equal(36)
  list.length(set19_catalog.artifact_items()) |> should.equal(32)
  list.length(set19_catalog.radiant_items()) |> should.equal(36)

  set19_catalog.classify_item(
    "TFT5_Item_SpearOfShojinRadiant",
    "Radiant Spear of Shojin",
  )
  |> should.equal(set19_catalog.RadiantItem)
  set19_catalog.classify_item(
    "TFT4_Item_OrnnZhonyasParadox",
    "Zhonya's Paradox",
  )
  |> should.equal(set19_catalog.ArtifactItem)
  set19_catalog.classify_item("TFT_Item_BFSword", "B.F. Sword")
  |> should.equal(set19_catalog.ComponentItem)

  set19_catalog.trait_tier_for_count("K/DA", 2)
  |> should.equal(set19_catalog.TraitInactive)
  set19_catalog.trait_tier_for_count("K/DA", 3)
  |> should.equal(set19_catalog.TraitBronze)
  set19_catalog.trait_tier_for_count("K/DA", 7)
  |> should.equal(set19_catalog.TraitGold)
  // K/DA has 7 live tiers (3/5/7/10/13/15/21): 10 is Gold, 21 is Prismatic.
  set19_catalog.trait_tier_for_count("K/DA", 10)
  |> should.equal(set19_catalog.TraitGold)
  set19_catalog.trait_tier_for_count("K/DA", 21)
  |> should.equal(set19_catalog.TraitPrismatic)

  case set19_catalog.lookup_unlock_condition("Seraphine") {
    Some(_) -> should.be_true(True)
    None -> should.be_true(False)
  }
}

/// Wilson score interval (ADVANCED_STATS.md §5.1) — verified reference numbers.
/// z = 1.96; 12/30 -> [0.246, 0.577]; 3/8 -> [0.137, 0.694];
/// 57/100 -> [0.472, 0.663]; 120/200 -> [0.531, 0.665].
pub fn wilson_interval_verified_numbers_test() {
  let #(lo, hi) = stats.wilson_interval(12, 30)
  float.loosely_equals(lo, 0.246, tolerating: 0.001) |> should.be_true
  float.loosely_equals(hi, 0.577, tolerating: 0.001) |> should.be_true

  let #(lo2, hi2) = stats.wilson_interval(3, 8)
  float.loosely_equals(lo2, 0.137, tolerating: 0.001) |> should.be_true
  float.loosely_equals(hi2, 0.694, tolerating: 0.001) |> should.be_true

  let #(lo3, hi3) = stats.wilson_interval(57, 100)
  float.loosely_equals(lo3, 0.472, tolerating: 0.001) |> should.be_true
  float.loosely_equals(hi3, 0.663, tolerating: 0.001) |> should.be_true

  let #(lo4, hi4) = stats.wilson_interval(120, 200)
  float.loosely_equals(lo4, 0.531, tolerating: 0.001) |> should.be_true
  float.loosely_equals(hi4, 0.665, tolerating: 0.001) |> should.be_true

  // Degenerate denominates stay total (never NaN / crash on either target).
  stats.wilson_interval(0, 0) |> should.equal(#(0.0, 0.0))

  // All-picked edge: p̂ = 1 clamps the upper bound to exactly 1.0.
  let #(lo_all, hi_all) = stats.wilson_interval(5, 5)
  float.loosely_equals(hi_all, 1.0, tolerating: 0.0001) |> should.be_true
  float.loosely_equals(lo_all, 0.5656, tolerating: 0.001) |> should.be_true

  let #(lo_zero, hi_zero) = stats.wilson_interval(0, 30)
  { lo_zero >=. 0.0 && hi_zero >. 0.0 } |> should.be_true
}

/// T-081 ledger-driven augment tier list: AugmentTiersResponse codec round-trip.
pub fn augment_tiers_response_roundtrip_test() {
  let response =
    domain.AugmentTiersResponse(scope: "personal", patch: "19.1", rows: [
      domain.AugmentTierStats(
        augment_id: "tft19_augment_pandorasitems",
        name: "Pandora's Items",
        rarity: "gold",
        curated_tier: "S",
        stage_hint: "2-1",
        note: "Free item rerolls every stage.",
        stage: "all",
        offers_n: 30,
        picks_n: 12,
        pick_rate: 40.0,
        pick_rate_wilson: #(0.246, 0.577),
        avg_place_picked: 3.9,
        avg_place_declined: 4.8,
        offer_conditional_delta: -0.9,
        shrunk_delta: -0.41,
        sample_size: 30,
        is_low_sample: True,
      ),
      domain.AugmentTierStats(
        augment_id: "tft19_augment_cursedcrown",
        name: "Cursed Crown",
        rarity: "prismatic",
        curated_tier: "S",
        stage_hint: "2-1 / 3-2",
        note: "+2 team size.",
        stage: "2-1",
        offers_n: 0,
        picks_n: 0,
        pick_rate: 0.0,
        pick_rate_wilson: #(0.0, 0.0),
        avg_place_picked: 0.0,
        avg_place_declined: 0.0,
        offer_conditional_delta: 0.0,
        shrunk_delta: 0.0,
        sample_size: 0,
        is_low_sample: True,
      ),
    ])

  let encoded = codec.encode_augment_tiers_response(response) |> json.to_string
  let assert Ok(decoded) =
    json.parse(encoded, codec.augment_tiers_response_decoder())
  decoded |> should.equal(response)
}

/// T-083 recommended comp positioning: CompPositioning codec round-trip
/// covering both provenances, all three roles, and optional consensus %.
pub fn comp_positioning_roundtrip_test() {
  let positioning =
    domain.CompPositioning(
      comp_id: "TFT19_Jazz::TFT19_Smeech",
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
            domain.PositionedUnit(
              unit_id: "TFT19_Bard",
              name: "Bard",
              board_row: 1,
              board_col: 1,
              star_target: 2,
              role: domain.Utility,
              consensus_pct: None,
            ),
          ],
        ),
        domain.PositioningVariant(
          name: "CORNER",
          sample_n: 0,
          positioned_units: [
            domain.PositionedUnit(
              unit_id: "TFT19_Smeech",
              name: "Smeech",
              board_row: 0,
              board_col: 6,
              star_target: 2,
              role: domain.Carry,
              consensus_pct: None,
            ),
          ],
        ),
      ],
      sample_games: 24,
      provenance: domain.ConsensusData,
    )

  let encoded = codec.encode_comp_positioning(positioning) |> json.to_string
  let assert Ok(decoded) = json.parse(encoded, codec.comp_positioning_decoder())
  decoded |> should.equal(positioning)

  // Template provenance round-trips too.
  let template =
    domain.CompPositioning(..positioning, provenance: domain.TemplateOnly)
  let template_json = codec.encode_comp_positioning(template) |> json.to_string
  let assert Ok(template_decoded) =
    json.parse(template_json, codec.comp_positioning_decoder())
  template_decoded |> should.equal(template)
}

pub fn collab_verified_traits_reroll_and_six_unit_subset_test() {
  let pool = collab_solver.set19_collab_pool()
  let assert Ok(taric) = list.find(pool, fn(u) { u.unit_id == "TFT19_Taric" })
  list.contains(taric.traits, "Beach Pop") |> should.be_true
  let assert Ok(zoe) = list.find(pool, fn(u) { u.unit_id == "TFT19_Zoe" })
  list.contains(zoe.traits, "Beach Pop") |> should.be_true
  let assert Ok(galio) = list.find(pool, fn(u) { u.unit_id == "TFT19_Galio" })
  list.contains(galio.traits, "Jazz") |> should.be_true
  let assert Ok(vayne) = list.find(pool, fn(u) { u.unit_id == "TFT19_Vayne" })
  list.contains(vayne.traits, "Rock") |> should.be_true
  let assert Ok(zac) = list.find(pool, fn(u) { u.unit_id == "TFT19_Zac" })
  list.contains(zac.traits, "Beach Pop") |> should.be_true

  // Low-cost Collab roster produces a Reroll Line alongside Fast 8 & Fast 10 Sona
  let reroll_comps =
    collab_solver.build_custom_comps([
      "TFT19_Ezreal",
      "TFT19_Neeko",
      "TFT19_Lillia",
    ])
  list.any(reroll_comps, fn(c) {
    c.archetype_label == "LVL 6 REROLL · 3 Collab"
  })
  |> should.be_true

  // 6 scattered Collab units can choose 3 Collab instead of forcing 5 if 3 builds a stronger board
  let six_scattered =
    collab_solver.build_custom_comps([
      "TFT19_Ahri",
      "TFT19_Neeko",
      "TFT19_Leona",
      "TFT19_Gnar",
      "TFT19_Illaoi",
      "TFT19_Samira",
    ])
  let assert Ok(tempo) =
    list.find(six_scattered, fn(c) {
      c.primary_carry_id != "TFT19_Sona"
      && c.archetype_label != "LVL 5 REROLL · 3 Collab"
      && c.archetype_label != "LVL 6 REROLL · 3 Collab"
      && c.archetype_label != "LVL 7 REROLL · 3 Collab"
    })
  {
    list.length(tempo.collab_units) == 3 || list.length(tempo.collab_units) == 5
  }
  |> should.be_true
}

// T-097: live Riot `DA_` identifiers map to internal catalog identifiers.
pub fn riot_ids_unit_mapping_test() {
  riot_ids.unit_id("DA_KSante19") |> should.equal("TFT19_KSante")
  riot_ids.unit_id("DA_19_Ahri") |> should.equal("TFT19_Ahri")
  riot_ids.unit_id("DA_Seraphine19_Indie") |> should.equal("TFT19_Seraphine")
  riot_ids.unit_id("DA_Akali_TrueDamage19") |> should.equal("TFT19_AkaliTD")
  riot_ids.unit_id("DA_Kaisa19") |> should.equal("TFT19_KaiSa")
  riot_ids.unit_id("TFT19_Ezreal") |> should.equal("TFT19_Ezreal")
}

pub fn riot_ids_trait_mapping_test() {
  riot_ids.trait_id("DA_Bodyguard19") |> should.equal("TFT19_Bodyguard")
  riot_ids.trait_id("DA_Mosher19") |> should.equal("TFT19_Slayer")
  riot_ids.trait_id("DA_Garen19_UniqueTrait")
  |> should.equal("TFT19_Garen_UniqueTrait")
  riot_ids.trait_id("TFT19_KDA") |> should.equal("TFT19_KDA")
}

pub fn riot_ids_item_mapping_test() {
  riot_ids.item_id("DA_Bloodthirster") |> should.equal("TFT_Item_Bloodthirster")
  riot_ids.item_id("DA_EdgeOfNight") |> should.equal("TFT_Item_GuardianAngel")
  riot_ids.item_id("DA_EdgeOfNightRadiant")
  |> should.equal("TFT5_Item_GuardianAngelRadiant")
  riot_ids.item_id("DA_RabadonsDeathcap_Radiant")
  |> should.equal("TFT5_Item_RabadonsDeathcapRadiant")
  riot_ids.item_id("DA_Mosher19_Emblem")
  |> should.equal("TFT19_Item_SlayerEmblemItem")
  riot_ids.item_id("DA_Artifact_Manazane")
  |> should.equal("TFT4_Item_OrnnMuramana")
  riot_ids.item_id("DA_Item_Artifact_TalismanOfAscension")
  |> should.equal("TFT_Item_Artifact_TalismanOfAscension")
  riot_ids.item_id("DA_Component_GiantsBelt")
  |> should.equal("TFT_Item_GiantsBelt")
  // Unknown set-specific specials pass through unchanged.
  riot_ids.item_id("DA_Heavenscale19_HeavenlyPrayer")
  |> should.equal("DA_Heavenscale19_HeavenlyPrayer")
  riot_ids.item_id("TFT_Item_InfinityEdge")
  |> should.equal("TFT_Item_InfinityEdge")
}

// T-117: catalog reconciled with Riot Data Dragon 16.23.1 and 70 live Set 19
// matches (560 boards).
pub fn set19_catalog_matches_live_data_test() {
  let name_of = fn(api) {
    let assert Ok(item) =
      list.find(set19_catalog.all_set19_items(), fn(i) { i.api_name == api })
    item.name
  }
  name_of("TFT_Item_StatikkShiv") |> should.equal("Void Staff")
  name_of("TFT_Item_PowerGauntlet") |> should.equal("Striker's Flail")
  name_of("TFT_Item_Redemption") |> should.equal("Spirit Visage")
  name_of("TFT_Item_RunaansHurricane") |> should.equal("Kraken's Fury")
  name_of("TFT5_Item_StatikkShivRadiant") |> should.equal("Radiant Void Staff")
  name_of("TFT19_Item_RenegadeEmblemItem") |> should.equal("Renegade Emblem")
  name_of("TFT_Item_TacticiansRing") |> should.equal("Tactician's Cape")

  let traits_of = fn(id) {
    let assert Ok(u) =
      list.find(unit_intel.all_set19_units(), fn(u) { u.unit_id == id })
    u.traits
  }
  traits_of("TFT19_Garen") |> should.equal(["Synthwave", "Choreographer"])
  traits_of("TFT19_Graves") |> should.equal(["Beach Pop", "Renegade"])
  traits_of("TFT19_KaiSa") |> should.equal(["K/DA", "Trickshot"])
  traits_of("TFT19_Locke") |> should.equal(["Rock", "Swiftstriker"])
  traits_of("TFT19_Yasuo") |> should.equal(["True Damage", "Slayer"])
}

pub fn riot_ids_data_dragon_aliases_test() {
  riot_ids.trait_id("DA_GlitterBomb19") |> should.equal("TFT19_Hyperpop")
  riot_ids.trait_id("DA_Heavenscale19") |> should.equal("TFT19_GuFeng")
  riot_ids.item_id("DA_Oceansong19_Emblem")
  |> should.equal("TFT19_Item_BeachPopEmblemItem")
  riot_ids.item_id("DA_IllBeats19_Emblem")
  |> should.equal("TFT19_Item_IllbeatsEmblemItem")
  riot_ids.item_id("DA_TacticiansCape")
  |> should.equal("TFT_Item_TacticiansRing")
  riot_ids.item_id("DA_Artifact_DeathsDefiance")
  |> should.equal("TFT4_Item_OrnnDeathsDefiance")
  riot_ids.item_id("DA_Artifact_StatikkShiv")
  |> should.equal("TFT_Item_Artifact_StatikkShiv")
}

// T-091: leaderboard source round-trips, and old payloads default to "riot".
pub fn leaderboard_source_roundtrip_test() {
  let resp =
    domain.LeaderboardResponse(region: "NA1", entries: [], source: "demo")
  let assert Ok(back) =
    codec.encode_leaderboard_response(resp)
    |> json.to_string
    |> json.parse(codec.leaderboard_response_decoder())
  back |> should.equal(resp)
  let assert Ok(old) =
    json.parse(
      "{\"region\":\"KR\",\"entries\":[]}",
      codec.leaderboard_response_decoder(),
    )
  old.source |> should.equal("riot")
}

// T-092: the curated feed carries its as-of date; old payloads decode to "".
pub fn news_as_of_roundtrip_test() {
  let resp = domain.NewsResponse(items: [], as_of: "2026-12-03")
  let assert Ok(back) =
    codec.encode_news_response(resp)
    |> json.to_string
    |> json.parse(codec.news_response_decoder())
  back |> should.equal(resp)
}

// Machine-readable publication dates: each news item carries an ISO
// `YYYY-MM-DD` pub_date alongside its display label, and pre-pub_date
// payloads decode with "" so older servers still render.
pub fn news_item_pub_date_roundtrip_test() {
  let item =
    domain.NewsItem(
      id: "n1",
      title: "Set 19: Prismatic Tour launches live",
      category: "SET 19",
      date_label: "Dec 2",
      pub_date: "2026-12-02",
      summary: "94 champions and 32 unlockables.",
      url: "https://example.com/",
    )
  let resp = domain.NewsResponse(items: [item], as_of: "2026-12-03")
  let assert Ok(back) =
    codec.encode_news_response(resp)
    |> json.to_string
    |> json.parse(codec.news_response_decoder())
  back |> should.equal(resp)

  // A payload from before pub_date shipped decodes the field as "".
  let legacy =
    "{\"items\":[{\"id\":\"n1\",\"title\":\"t\",\"category\":\"PATCH\","
    <> "\"date_label\":\"Dec 1\",\"summary\":\"s\",\"url\":\"https://x/\"}],"
    <> "\"as_of\":\"2026-12-03\"}"
  let assert Ok(old) = json.parse(legacy, codec.news_response_decoder())
  let assert [first] = old.items
  first.pub_date |> should.equal("")
}

// Comps page: live breakpoints (70 ranked matches, tier_total checked).
pub fn live_trait_breakpoints_test() {
  collab_solver.trait_breakpoints("K/DA")
  |> should.equal([3, 5, 7, 10, 13, 15, 21])
  collab_solver.trait_breakpoints("Collab") |> should.equal([3, 5])
  collab_solver.active_breakpoint("K/DA", 14) |> should.equal(13)
}

// Comps page: trait IDs render as their in-game names; unique traits are
// recognised so comp cards can hide them.
pub fn trait_display_names_test() {
  set19_catalog.trait_display_name("TFT19_RnB") |> should.equal("R&B")
  set19_catalog.trait_display_name("TFT19_IonicSpark")
  |> should.equal("Ionic Spark")
  set19_catalog.trait_display_name("TFT19_KDA") |> should.equal("K/DA")
  set19_catalog.trait_display_name("TFT19_Choreographer")
  |> should.equal("Choreographer")
  set19_catalog.is_unique_trait("TFT19_Garen_UniqueTrait") |> should.be_true
  set19_catalog.is_unique_trait("TFT19_Seraphine_SuperstarTrait")
  |> should.be_true
  set19_catalog.is_unique_trait("TFT19_Bodyguard") |> should.be_false
}

// Comps page: only key units get a star target. Fast-8 comps star the
// carries and the main tank at 2; reroll comps star their reroll targets at
// 3; K/DA reroll stars every <=3-cost K/DA unit at 3 (the trait counts stars).
pub fn star_targets_test() {
  let u = fn(id, cost, star, items, carry) {
    comp_roles.UnitStats(
      unit_id: id,
      cost: cost,
      avg_star: star,
      avg_items: items,
      is_carry: carry,
      is_tank: id == "TFT19_Leona" || id == "TFT19_Sett",
    )
  }
  // Fast 8: 4-cost carry with items, a 4-cost tank, filler.
  let fast8 = [
    u("TFT19_Jinx", 4, 2.0, 3.0, True),
    u("TFT19_Leona", 4, 2.0, 1.0, False),
    u("TFT19_Lillia", 1, 2.0, 0.0, False),
  ]
  comp_roles.star_targets(fast8, "Ionic Spark")
  |> should.equal([
    #("TFT19_Jinx", 2),
    #("TFT19_Leona", 2),
    #("TFT19_Lillia", 0),
  ])
  // Reroll: 2-cost carry at ~3 stars.
  let reroll = [
    u("TFT19_Ezreal", 2, 2.9, 3.0, True),
    u("TFT19_Sett", 1, 2.0, 0.0, False),
  ]
  comp_roles.star_targets(reroll, "Heartsteel")
  |> should.equal([#("TFT19_Ezreal", 3), #("TFT19_Sett", 2)])
  // K/DA reroll: every cheap K/DA unit wants 3 stars.
  let kda = [
    u("TFT19_Evelynn", 3, 2.8, 3.0, True),
    u("TFT19_Lillia", 1, 2.9, 0.0, False),
    u("TFT19_Neeko", 1, 2.9, 0.0, False),
    u("TFT19_Leona", 4, 2.0, 1.0, False),
  ]
  comp_roles.star_targets(kda, "K/DA")
  |> list.map(fn(p) { p.1 })
  |> should.equal([3, 3, 3, 2])
}

// Comp guide: the game plan comes from the comp's star targets.
pub fn comp_game_plan_test() {
  let unit = fn(id, name, cost, target, carry) {
    domain.CompUnit(
      unit_id: id,
      display_name: name,
      icon_path: "",
      cost: cost,
      avg_star: 2.0,
      is_carry: carry,
      bis_items: [],
      star_target: target,
      is_tank: False,
      role: "",
    )
  }
  let reroll =
    comp_roles.game_plan(
      [
        unit("TFT19_Evelynn", "Evelynn", 3, 3, True),
        unit("TFT19_Lillia", "Lillia", 1, 3, False),
        unit("TFT19_Leona", "Leona", 4, 2, False),
      ],
      "TFT19_KDA",
    )
  // Rolls start at the cheapest target group (Lillia, 1-cost: level 5).
  reroll.level_label |> should.equal("LVL 5 REROLL")
  list.any(reroll.steps, fn(s) { string.starts_with(s, "Level 7: slow-roll") })
  |> should.be_true
  reroll.star_targets
  |> should.equal(["Evelynn 3★", "Lillia 3★", "Leona 2★"])
  list.any(reroll.steps, fn(s) { string.contains(s, "star levels") })
  |> should.be_true
  list.contains(reroll.early_units, "Neeko") |> should.be_true

  let fast =
    comp_roles.game_plan(
      [unit("TFT19_Jinx", "Jinx", 4, 2, True)],
      "TFT19_IonicSpark",
    )
  fast.level_label |> should.equal("FAST 8")
}

// Comp roles come from what units build: damage builds are carries (AP or
// AD by item type), defensive builds are tanks, even for a "frontline"
// bruiser like Jax.
pub fn roles_follow_item_builds_test() {
  set19_catalog.item_kind("TFT_Item_InfinityEdge")
  |> should.equal(set19_catalog.AdItem)
  set19_catalog.item_kind("TFT_Item_JeweledGauntlet")
  |> should.equal(set19_catalog.ApItem)
  // Hybrid items never decide AD versus AP.
  set19_catalog.item_kind("TFT_Item_SpearOfShojin")
  |> should.equal(set19_catalog.FlexItem)
  set19_catalog.item_kind("TFT_Item_WarmogsArmor")
  |> should.equal(set19_catalog.DefenseItem)
  set19_catalog.item_kind("TFT_Item_TitansResolve")
  |> should.equal(set19_catalog.FlexItem)
  // Striker's Flail is damage-amp for both AP and AD crit carries.
  set19_catalog.item_kind("TFT_Item_PowerGauntlet")
  |> should.equal(set19_catalog.FlexItem)
  let p = fn(id, games, ad, ap, flex, def) {
    comp_roles.ItemProfile(
      unit_id: id,
      games: games,
      ad: ad,
      ap: ap,
      flex: flex,
      defense: def,
    )
  }
  comp_roles.assign_roles(
    [
      // Jax: Bloodthirster + Gunblade + Titan's in each of 10 games.
      p("TFT19_Jax", 10, 10.0, 0.0, 20.0, 0.0),
      // Renata: Blue Buff + Void Staff + Gunblade.
      p("TFT19_RenataGlasc", 10, 0.0, 20.0, 10.0, 0.0),
      // Nasus: Dragon's Claw + Spirit Visage + Warmog's.
      p("TFT19_Nasus", 10, 0.0, 0.0, 0.0, 30.0),
      p("TFT19_Lillia", 10, 0.0, 0.0, 0.0, 1.0),
      p("TFT19_Bard", 10, 0.0, 0.0, 0.0, 0.0),
    ],
    10,
  )
  |> should.equal([
    #("TFT19_Jax", "ad_carry"),
    #("TFT19_RenataGlasc", "ap_carry"),
    #("TFT19_Nasus", "tank"),
    #("TFT19_Lillia", ""),
    #("TFT19_Bard", "util"),
  ])

  // Ahri's Shojin/JG/Striker package is AP even though two of the items are flex.
  comp_roles.assign_roles([p("TFT19_Ahri", 10, 0.0, 10.0, 20.0, 0.0)], 10)
  |> should.equal([#("TFT19_Ahri", "ap_carry")])
}

// Comp cards list the carries, then the main tank, then utility units,
// keeping the incoming order within each group.
pub fn comp_display_order_test() {
  let unit = fn(id, role) {
    domain.CompUnit(
      unit_id: id,
      display_name: id,
      icon_path: "",
      cost: 1,
      avg_star: 2.0,
      is_carry: False,
      bis_items: [],
      star_target: 0,
      is_tank: False,
      role: role,
    )
  }
  comp_roles.display_order([
    unit("a", ""),
    unit("b", "util"),
    unit("c", "ap_carry"),
    unit("d", ""),
    unit("e", "tank"),
    unit("f", "ad_carry"),
  ])
  |> list.map(fn(u) { u.unit_id })
  |> should.equal(["c", "f", "e", "b", "a", "d"])
}

/// T-134 Honesty Engine: Wilson lower bound ranking, normal two-sided p-value,
/// Benjamini-Hochberg FDR at q = 0.05, and MDE-aware sample labels.
pub fn honesty_engine_t134_verified_numbers_test() {
  // Wilson lower bound prevents 1/1 = 100% from outranking 60/100 = 60%.
  let lb_one = stats.wilson_lower_pct(100.0, 1)
  let lb_solid = stats.wilson_lower_pct(60.0, 100)
  { lb_solid >. lb_one } |> should.be_true
  float.loosely_equals(lb_solid, 50.2, tolerating: 0.25) |> should.be_true

  // Two-sided normal p-value at z = 0 -> 1.0, z = 1.96 -> 0.05, z = 2.576 -> 0.01.
  float.loosely_equals(stats.two_sided_p_value(0.0), 1.0, tolerating: 0.0001)
  |> should.be_true
  float.loosely_equals(stats.two_sided_p_value(1.96), 0.05, tolerating: 0.001)
  |> should.be_true
  float.loosely_equals(stats.two_sided_p_value(2.576), 0.01, tolerating: 0.001)
  |> should.be_true

  // Benjamini-Hochberg step-up at q = 0.05 on m = 5 hypotheses:
  // Sorted p: 0.001 (<=0.01), 0.008 (<=0.02), 0.039 (>0.03), 0.041 (>0.04), 0.20 (>0.05)
  // Largest k with p_(k) <= (k/5)*0.05 is k = 2 -> ["a", "b"] survive.
  stats.benjamini_hochberg(
    [
      #("c", 0.039),
      #("a", 0.001),
      #("e", 0.2),
      #("b", 0.008),
      #("d", 0.041),
    ],
    0.05,
  )
  |> should.equal(["a", "b"])

  // MDE-aware sample label: n = 45 -> ±15pp top4.
  stats.mde_top4_pp(45) |> should.equal(15)
  stats.mde_sample_label(45)
  |> should.equal(
    "n=45 → differences smaller than ±15pp top4 are indistinguishable from noise",
  )

  // BH on Explorer StatBuckets: strong large-n signal survives, noisy row does not.
  let rows = [
    StatBucket("sig", "Sig", 200, 3.8, -0.7, 3.83, 62.0, 18.0, 20.0, 0.28, 3.97),
    StatBucket(
      "noise",
      "Noise",
      30,
      4.4,
      -0.1,
      4.42,
      51.0,
      12.0,
      5.0,
      0.8,
      4.82,
    ),
  ]
  stats.bh_significant_buckets(rows, 0.05) |> should.equal(["sig"])
}
