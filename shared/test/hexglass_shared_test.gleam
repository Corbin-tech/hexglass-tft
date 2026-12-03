import gleam/float
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleeunit
import gleeunit/should
import hexglass/augment_tiers
import hexglass/codec
import hexglass/collab_solver
import hexglass/domain.{
  ByCarryTrio, DiamondPlus, ExcludeAugment, ExcludeItem, ExcludeTrait,
  ExcludeUnit, ExplorerQuery, ExplorerResponse, HasAugment, HasItem, HasTrait,
  HasUnit, IntBounds, LocalPersonal, SavedBookmark, SortByDelta, Stage21,
  Stage32, StagedAugmentPick, StatBucket,
}
import hexglass/player_review
import hexglass/query_parser
import hexglass/stats
import hexglass/study_group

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
  stats.assign_comp_tier(3.5, 68.0, 12) |> should.equal(domain.TierS)
  stats.assign_comp_tier(4.1, 54.0, 12) |> should.equal(domain.TierA)
  stats.assign_comp_tier(4.5, 44.0, 12) |> should.equal(domain.TierB)
  stats.assign_comp_tier(5.1, 30.0, 12) |> should.equal(domain.TierC)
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
      ),
    ])

  let encoded = codec.encode_comps_response(comps_resp) |> json.to_string
  let assert Ok(decoded) = json.parse(encoded, codec.comps_response_decoder())
  decoded |> should.equal(comps_resp)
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
