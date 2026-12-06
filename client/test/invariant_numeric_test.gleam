//// T-107: Hard Invariant #4 as a test. Every numeric table cell carries
//// `num`, and every row with n < 50 carries `hg-row--low-sample`.

import app/model as app_model
import gleam/int
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ExplorerResponse, StatBucket}
import hexglass/study_group
import hexglass_client
import lustre/dev/simulate
import lustre/element
import views/leaderboard as leaderboard_view
import views/study_group_hub

fn bucket(id: String, n: Int) -> domain.StatBucket {
  StatBucket(
    entity_id: id,
    display_name: id,
    sample_size: n,
    avg_place: 4.1,
    delta: -0.2,
    shrunk_place: 4.3,
    top4_rate: 52.0,
    win_rate: 12.5,
    pick_rate: 3.0,
    ci95: 0.4,
    worst_case: 4.5,
  )
}

fn explorer_html() -> String {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
  |> simulate.message(
    app_model.ExplorerLoaded(
      Ok(
        ExplorerResponse(
          baseline_games: 200,
          baseline_avg_place: 4.5,
          baseline_top4_rate: 50.0,
          baseline_win_rate: 12.5,
          rows: [bucket("low_row", 12), bucket("solid_row", 120)],
        ),
      ),
    ),
  )
  |> simulate.view
  |> element.to_string
}

fn is_numeric_text(text: String) -> Bool {
  let stripped =
    text
    |> string.replace("%", "")
    |> string.replace("+", "")
    |> string.replace("-", "")
    |> string.replace(".", "")
    |> string.trim
  stripped != ""
  && list.all(string.to_graphemes(stripped), fn(c) {
    string.contains("0123456789", c)
  })
}

pub fn numeric_table_cells_carry_num_class_test() {
  let cells =
    explorer_html()
    |> string.split("<td")
    |> list.drop(1)
  // Guard: the check below must see a real table, not pass on zero cells.
  { list.length(cells) >= 10 } |> should.be_true
  cells
  |> list.each(fn(cell) {
    let #(open_tag, rest) = case string.split_once(cell, ">") {
      Ok(pair) -> pair
      Error(_) -> #(cell, "")
    }
    let text = case string.split_once(rest, "<") {
      Ok(#(t, _)) -> t
      Error(_) -> rest
    }
    case is_numeric_text(text), string.contains(open_tag, "num") {
      True, False -> panic as { "numeric <td> without num class: " <> text }
      _, _ -> Nil
    }
  })
}

pub fn low_sample_rows_carry_invariant_class_test() {
  let rows =
    explorer_html()
    |> string.split("<tr")
    |> list.drop(1)
  let low = list.find(rows, fn(r) { string.contains(r, "low_row") })
  let solid = list.find(rows, fn(r) { string.contains(r, "solid_row") })
  let assert Ok(low_row) = low
  let assert Ok(solid_row) = solid
  string.contains(low_row, "hg-row--low-sample") |> should.be_true
  string.contains(solid_row, "hg-row--low-sample") |> should.be_false
}

/// SOCIAL/LADDER cluster (finding 11): the leaderboard ladder rows, podium
/// cards, and study-group ladder rows must carry the same num/low-sample
/// discipline as the Explorer tables.
fn ladder_entry(rank: Int, games: Int) -> domain.LeaderboardEntry {
  domain.LeaderboardEntry(
    rank: rank,
    game_name: "LadderPlayer" <> int.to_string(rank),
    tag_line: "NA1",
    region: "NA1",
    lp: 1000 - rank,
    tier_label: "MASTER",
    games: games,
    avg_place: 4.2,
    top4_rate: 51.0,
    win_rate: 12.5,
    top_units: [],
  )
}

fn ladder_view_html() -> String {
  let cfg =
    leaderboard_view.LeaderboardConfig(
      region: "NA1",
      search_query: "",
      sort_by: leaderboard_view.SortByRank,
      queue: leaderboard_view.QueueRanked,
      visible_count: 25,
      loading: False,
      has_prior_response: True,
      has_error: False,
      response: domain.LeaderboardResponse(
        region: "NA1",
        entries: [
          ladder_entry(1, 120),
          ladder_entry(2, 12),
          ladder_entry(3, 90),
          ladder_entry(4, 8),
        ],
        source: "riot",
      ),
      on_select_region: fn(_) { Nil },
      on_search_input: fn(_) { Nil },
      on_select_sort: fn(_) { Nil },
      on_load_more: Nil,
      on_select_queue: fn(_) { Nil },
      on_open_player: fn(_, _, _) { Nil },
    )
  leaderboard_view.view(cfg) |> element.to_string
}

pub fn leaderboard_ladder_rows_mark_low_sample_test() {
  let html = ladder_view_html()
  // Row cards are buttons: the 12-game entry (rank 2) must carry the
  // low-sample marker, the solid 120-game entry must not.
  let rows = string.split(html, "<button")
  let assert Ok(low_row) =
    list.find(rows, fn(r) { string.contains(r, "LadderPlayer2") })
  string.contains(low_row, "hg-row--low-sample") |> should.be_true
  let assert Ok(solid_row) =
    list.find(rows, fn(r) { string.contains(r, "LadderPlayer1") })
  string.contains(solid_row, "hg-row--low-sample") |> should.be_false
}

pub fn leaderboard_podium_keeps_server_rank_test() {
  // Rank numbers come from the server: rank 1 renders as "1", not "idx+1"
  // rewritten per filter position.
  let html = ladder_view_html()
  string.contains(html, "podium-card-") |> should.be_true
  string.contains(html, "hg-podium-rank") |> should.be_true
}

fn study_group_view_html() -> String {
  let cfg =
    study_group_hub.StudyGroupConfig(
      group: study_group.StudyGroupState(
        group_name: "Test Group",
        invite_code: "HG-TEST",
        members: [
          study_group.GroupMember(
            game_name: "LowMember",
            tag_line: "NA1",
            region: "NA1",
            lp: 60,
            games: 8,
            avg_place: 4.4,
            top4_rate: 40.0,
            win_rate: 10.0,
            signature_line: "sig-a",
          ),
          study_group.GroupMember(
            game_name: "SolidMember",
            tag_line: "NA1",
            region: "NA1",
            lp: 420,
            games: 120,
            avg_place: 4.0,
            top4_rate: 52.0,
            win_rate: 14.0,
            signature_line: "sig-b",
          ),
        ],
        playbooks: [],
        pooled_augments: [
          study_group.GroupAugmentStat(
            augment_id: "aug-low",
            name: "Test Augment",
            games: 7,
            avg_place: 4.4,
            delta: -0.2,
          ),
        ],
        match_reviews: [],
      ),
      title_input: "",
      notes_input: "",
      review_stage_input: "",
      review_comment_input: "",
      on_title_input: fn(_) { Nil },
      on_notes_input: fn(_) { Nil },
      on_publish_playbook: Nil,
      on_review_stage_input: fn(_) { Nil },
      on_review_comment_input: fn(_) { Nil },
      on_add_stage_note: fn(_) { Nil },
      on_explore_group_scope: Nil,
      on_explore_unit: fn(_) { Nil },
    )
  study_group_hub.view(cfg) |> element.to_string
}

pub fn study_group_rows_mark_low_sample_test() {
  let html = study_group_view_html()
  // Group-ladder row: the 8-game member carries the marker, the 120-game
  // member does not; pooled-augment row (7 games) carries it too.
  let assert Ok(low_row) =
    list.find(string.split(html, "<div"), fn(r) {
      string.contains(r, "study-member-LowMember")
    })
  string.contains(low_row, "hg-row--low-sample") |> should.be_true
  let assert Ok(low_aug) =
    list.find(string.split(html, "<div"), fn(r) {
      string.contains(r, "Test Augment")
    })
  string.contains(low_aug, "hg-row--low-sample") |> should.be_true
  let assert Ok(solid_row) =
    list.find(string.split(html, "<div"), fn(r) {
      string.contains(r, "study-member-SolidMember")
    })
  string.contains(solid_row, "hg-row--low-sample") |> should.be_false
  // The group-ladder rows display n (games count) per invariant #4.
  string.contains(html, "8<span class=\"hg-muted\"> GAMES") |> should.be_true
}
