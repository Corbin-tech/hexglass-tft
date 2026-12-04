import gleam/int
import gleam/list
import gleam/string

pub type GroupPlaybook {
  GroupPlaybook(
    id: String,
    title: String,
    author: String,
    comp_tag: String,
    archetype: String,
    notes: String,
    key_units: List(String),
  )
}

pub type GroupMember {
  GroupMember(
    game_name: String,
    tag_line: String,
    region: String,
    lp: Int,
    games: Int,
    avg_place: Float,
    top4_rate: Float,
    win_rate: Float,
    signature_line: String,
  )
}

pub type GroupAugmentStat {
  GroupAugmentStat(
    augment_id: String,
    name: String,
    games: Int,
    avg_place: Float,
    delta: Float,
  )
}

pub type StageNote {
  StageNote(stage: String, author: String, comment: String)
}

pub type SharedMatchReview {
  SharedMatchReview(
    id: String,
    match_id: String,
    player_name: String,
    placement: Int,
    board_summary: String,
    reference_board: String,
    signature_verified: Bool,
    stage_notes: List(StageNote),
  )
}

pub type StudyGroupState {
  StudyGroupState(
    group_name: String,
    invite_code: String,
    members: List(GroupMember),
    playbooks: List(GroupPlaybook),
    pooled_augments: List(GroupAugmentStat),
    match_reviews: List(SharedMatchReview),
  )
}

/// Starter Set 19 Prismatic Tour study group workspace (opt-in local/group data).
pub fn initial_group_state() -> StudyGroupState {
  StudyGroupState(
    group_name: "Prismatic Tour Study Hall",
    invite_code: "HG-S19-TOUR",
    members: [
      GroupMember(
        "HexPlayer",
        "NA1",
        "NA1",
        540,
        24,
        3.42,
        66.7,
        20.8,
        "Arcade Ezreal / Yuumi",
      ),
      GroupMember(
        "Kestrel",
        "NA1",
        "NA1",
        615,
        31,
        3.29,
        71.0,
        22.6,
        "Fast 8 Mecha Ahri",
      ),
      GroupMember(
        "Vespera",
        "EUW",
        "EUW1",
        485,
        19,
        3.68,
        57.9,
        15.8,
        "Collab Sona Capstone",
      ),
      GroupMember(
        "Nori",
        "KR1",
        "KR",
        710,
        28,
        3.14,
        75.0,
        25.0,
        "Vertical Mecha Jhin",
      ),
    ],
    playbooks: [
      GroupPlaybook(
        id: "pb_arcade_reroll",
        title: "Lvl 6 Arcade Ezreal Reroll",
        author: "HexPlayer",
        comp_tag: "TFT19_Ezreal",
        archetype: "Lvl 6 Reroll",
        notes: "Hold Ezreal + Neeko on Stage 2; slow-roll 3-2 at 50g for Ezreal 3* before pushing 8 for Yuumi.",
        key_units: ["Ezreal", "Neeko", "Yuumi", "Bard"],
      ),
      GroupPlaybook(
        id: "pb_collab_sona",
        title: "Collab 0/20 Sona Fast 10",
        author: "Vespera",
        comp_tag: "TFT19_Yuumi",
        archetype: "Fast 9",
        notes: "Slam mana items early to farm 20 Inspirations by Stage 5-1; pivot cap around 7-cost Sona.",
        key_units: ["Yuumi", "Ahri", "Thresh", "Sona"],
      ),
    ],
    pooled_augments: [
      GroupAugmentStat(
        "tft19_augment_collabencore",
        "Collab Encore",
        18,
        3.11,
        -0.58,
      ),
      GroupAugmentStat(
        "tft19_augment_portableforge",
        "Portable Forge",
        22,
        3.27,
        -0.42,
      ),
      GroupAugmentStat(
        "tft19_augment_pandorasitems",
        "Pandora's Items",
        29,
        3.48,
        -0.21,
      ),
      GroupAugmentStat(
        "tft19_augment_cursedcrown",
        "Cursed Crown",
        14,
        3.21,
        -0.48,
      ),
    ],
    match_reviews: [
      SharedMatchReview(
        id: "rev_na1_s19_001",
        match_id: "NA1_S19_001",
        player_name: "HexPlayer#NA1",
        placement: 2,
        board_summary: "Ezreal 3* (Shojin, IE) · Yuumi 2* (Blue Buff) · Neeko 2* · Thresh 2*",
        reference_board: "Ezreal 3* (Shojin, IE, LW) · Yuumi 2* (Blue Buff, JG) · Sona 2* (7g)",
        signature_verified: True,
        stage_notes: [
          StageNote(
            "2-1",
            "Kestrel",
            "Good Pandora's Items slam; saved 18 HP into Stage 3.",
          ),
          StageNote(
            "4-2",
            "Nori",
            "Rolling to 20g on 4-2 locked Yuumi 2* — consider holding 30g for Fast 9 Sona cap.",
          ),
        ],
      ),
    ],
  )
}

/// T-148: True while the roster is still the seeded example members from
/// `initial_group_state` (no real study-group sync yet). The UI then shows a
/// DEMO badge so the made-up stats never read as real players.
pub fn is_seeded_roster(members: List(GroupMember)) -> Bool {
  let seeded =
    list.map(initial_group_state().members, fn(m) {
      m.game_name <> "#" <> m.tag_line
    })
  members != []
  && list.all(members, fn(m) {
    list.contains(seeded, m.game_name <> "#" <> m.tag_line)
  })
}

pub fn sorted_ladder(members: List(GroupMember)) -> List(GroupMember) {
  list.sort(members, fn(a, b) { int.compare(b.lp, a.lp) })
}

pub fn add_playbook(
  state: StudyGroupState,
  title: String,
  author: String,
  comp_tag: String,
  notes: String,
) -> StudyGroupState {
  let clean_title = string.trim(title)
  case clean_title {
    "" -> state
    _ -> {
      let id =
        "pb_"
        <> int.to_string(list.length(state.playbooks) + 1)
        <> "_"
        <> string.lowercase(string.replace(clean_title, " ", "_"))
      let pb =
        GroupPlaybook(
          id:,
          title: clean_title,
          author: case string.trim(author) {
            "" -> "HexPlayer"
            a -> a
          },
          comp_tag: case string.trim(comp_tag) {
            "" -> "TFT19_Ezreal"
            t -> t
          },
          archetype: "Group Note",
          notes: string.trim(notes),
          key_units: [],
        )
      StudyGroupState(..state, playbooks: [pb, ..state.playbooks])
    }
  }
}

pub fn add_stage_note(
  state: StudyGroupState,
  review_id: String,
  stage: String,
  author: String,
  comment: String,
) -> StudyGroupState {
  let clean_comment = string.trim(comment)
  case clean_comment {
    "" -> state
    _ -> {
      let note =
        StageNote(
          stage: case string.trim(stage) {
            "" -> "4-2"
            s -> s
          },
          author: case string.trim(author) {
            "" -> "HexPlayer"
            a -> a
          },
          comment: clean_comment,
        )
      let next_reviews =
        list.map(state.match_reviews, fn(rev) {
          case rev.id == review_id {
            True ->
              SharedMatchReview(
                ..rev,
                stage_notes: list.append(rev.stage_notes, [note]),
              )
            False -> rev
          }
        })
      StudyGroupState(..state, match_reviews: next_reviews)
    }
  }
}
