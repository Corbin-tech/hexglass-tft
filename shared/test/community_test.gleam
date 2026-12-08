import gleam/json
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/community.{CompUnit, Draft}

fn draft() -> community.Draft {
  Draft(
    name: "Jazz Ahri",
    set_number: 19,
    patch: "19.1",
    archetype: "fast_8",
    primary_trait_id: "TFT19_Jazz",
    primary_carry_id: "TFT19_Ahri",
    units: [
      CompUnit("TFT19_Ahri", "carry", 2, ["TFT_Item_JeweledGauntlet"]),
      CompUnit("TFT19_Sona", "support", 0, []),
    ],
    traits: [#("TFT19_Jazz", 2)],
    core_unit_ids: ["TFT19_Ahri"],
    visibility: community.Unlisted,
    guide: community.Guide(
      ..community.empty_guide(),
      tips: ["Roll at 8."],
      written_for_patch: "19.1",
    ),
  )
}

pub fn valid_draft_has_no_problems_test() {
  community.problems(draft()) |> should.equal([])
}

pub fn draft_round_trips_through_json_test() {
  let d = draft()
  json.parse(
    json.to_string(community.encode_draft(d)),
    community.draft_decoder(),
  )
  |> should.equal(Ok(d))
}

pub fn problems_match_the_database_rules_test() {
  let d = draft()
  community.problems(Draft(..d, name: " a "))
  |> should.equal([community.NameLength])
  community.problems(Draft(..d, archetype: "nope"))
  |> should.equal([community.BadArchetype])
  community.problems(
    Draft(..d, units: [], core_unit_ids: [], primary_carry_id: ""),
  )
  |> should.equal([community.NoUnits])
  community.problems(Draft(..d, primary_carry_id: "TFT19_Zed"))
  |> should.equal([community.CarryNotOnBoard])
  community.problems(Draft(..d, core_unit_ids: []))
  |> should.equal([community.NoCoreUnits])
  community.problems(Draft(..d, core_unit_ids: ["TFT19_Zed"]))
  |> should.equal([community.CoreNotOnBoard])
  community.problems(
    Draft(..d, units: list.append(d.units, [CompUnit("TFT19_Sona", "", 0, [])])),
  )
  |> should.equal([community.DuplicateUnit])
  community.problems(
    Draft(..d, units: [CompUnit("TFT19_Ahri", "carry", 2, ["a", "b", "c", "d"])]),
  )
  |> should.equal([community.TooManyItems])
}

pub fn guide_budget_counts_codepoints_across_all_list_sections_test() {
  let d = draft()
  let line = string.repeat("é", 100)
  let g =
    community.Guide(
      ..d.guide,
      tips: list.repeat(line, 12),
      item_priority: list.repeat(line, 12),
      max_cap_tips: list.repeat(line, 6),
    )
  community.problems(Draft(..d, guide: g)) |> should.equal([])
  community.problems(
    Draft(..d, guide: community.Guide(..g, opener_tips: ["x"])),
  )
  |> list.map(community.problem_text)
  |> should.equal(["Guide sections together are limited to 6000 characters."])
}

pub fn tidy_drops_blank_guide_lines_test() {
  let d = draft()
  let tidied =
    community.tidy(
      Draft(
        ..d,
        name: "  Jazz Ahri ",
        guide: community.Guide(..d.guide, tips: [" Roll at 8. ", "  ", ""]),
      ),
    )
  tidied.name |> should.equal("Jazz Ahri")
  tidied.guide.tips |> should.equal(["Roll at 8."])
}

pub fn comp_reads_a_database_row_with_embedded_guide_test() {
  let row =
    "{\"id\":\"c1\",\"owner_id\":\"u1\",\"name\":\"Jazz Ahri\",\"set_number\":19,\"patch\":\"19.1\",\"archetype\":\"fast_8\",\"primary_trait_id\":\"t\",\"primary_carry_id\":\"TFT19_Ahri\",\"units\":[{\"unit_id\":\"TFT19_Ahri\",\"role\":\"carry\",\"star_target\":2,\"item_ids\":[]}],\"traits\":[],\"core_unit_ids\":[\"TFT19_Ahri\"],\"unit_ids\":[\"TFT19_Ahri\"],\"visibility\":\"private\",\"like_count\":3,\"guide\":null}"
  let assert Ok(c) = json.parse(row, community.comp_decoder())
  c.like_count |> should.equal(3)
  c.draft.visibility |> should.equal(community.Private)
  community.guide_is_empty(c.draft.guide) |> should.be_true
}

pub fn played_counts_top4_and_wins_test() {
  community.played_from_placements([])
  |> should.equal(community.never_played)
  community.played_from_placements([1, 4, 5, 8])
  |> should.equal(community.Played(4, 4.5, 0.5, 0.25))
}

pub fn sort_round_trips_and_defaults_to_most_liked_test() {
  [
    community.MostLiked,
    community.Trending,
    community.Newest,
    community.MostPlayed,
  ]
  |> list.each(fn(s) {
    community.sort_from_string(community.sort_to_string(s)) |> should.equal(s)
  })
  community.sort_from_string("nonsense") |> should.equal(community.MostLiked)
}
