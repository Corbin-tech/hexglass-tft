import app/model.{
  CloseOmnibox, CollabCostFilterSelected, CollabSearchChanged, ConnectPlayer,
  OpenOmnibox, PlayerProfile, PlayerProfileLoaded, PlayerRegionSelected,
  PlayerRiotIdChanged, SelectViewMode,
} as app_model
import gleam/http/response
import gleam/option
import gleam/string
import gleeunit/should
import hexglass/domain.{
  type PlayerProfileResponse, MatchHistoryEntry, MatchHistoryTrait,
  MatchHistoryUnit, PlayerProfileResponse, PlayerSummary,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element
import rsvp

pub fn failed_lookup_does_not_show_the_previously_loaded_players_matches_test() {
  let known =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(ConnectPlayer)
    |> simulate.message(PlayerProfileLoaded(Ok(sample_profile())))
  let old_match = query.test_id("match-row-NA1_S19_001")
  query.has(in: simulate.view(known), matching: old_match) |> should.be_true
  let unknown =
    known
    |> simulate.message(PlayerRiotIdChanged("Unknown#NA1"))
    |> simulate.message(ConnectPlayer)
    |> simulate.message(
      PlayerProfileLoaded(
        Error(rsvp.HttpError(response.new(404) |> response.set_body(""))),
      ),
    )
  simulate.model(unknown).player_profile |> should.equal(option.None)
  query.has(in: simulate.view(unknown), matching: old_match) |> should.be_false
  query.has(in: simulate.view(unknown), matching: query.test_id("panel-error"))
  |> should.be_true
}

fn sample_profile() -> PlayerProfileResponse {
  PlayerProfileResponse(
    summary: PlayerSummary(
      game_name: "HexPlayer",
      tag_line: "NA1",
      region: "NA1",
      rank_label: "MASTER",
      lp: 420,
      games: 2,
      avg_place: 2.5,
      top4_rate: 100.0,
      win_rate: 50.0,
    ),
    matches: [
      MatchHistoryEntry(
        match_id: "NA1_S19_001",
        patch: "19.1",
        placement: 1,
        played_at: 1_764_600_000,
        units: [
          MatchHistoryUnit(
            unit_id: "TFT19_Ezreal",
            name: "Ezreal",
            cost: 2,
            star_level: 3,
            items: ["Spear of Shojin", "Infinity Edge"],
          ),
          MatchHistoryUnit(
            unit_id: "TFT19_Yuumi",
            name: "Yuumi",
            cost: 4,
            star_level: 2,
            items: ["Blue Buff"],
          ),
        ],
        traits: [MatchHistoryTrait(name: "Arcade", tier_level: 3)],
        queue_id: 1100,
        augments: ["Pandora's Items"],
      ),
    ],
  )
}

pub fn player_profile_connect_and_render_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(PlayerRiotIdChanged("HexPlayer#NA1"))
    |> simulate.message(PlayerRegionSelected("NA1"))
    |> simulate.message(ConnectPlayer)
    |> simulate.message(PlayerProfileLoaded(Ok(sample_profile())))

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("player-profile-view"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("profile-summary-strip"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("profile-review-card"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("profile-climb-graph"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("profile-most-played"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("played-unit-TFT19_Ezreal"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("match-row-NA1_S19_001"))
  |> should.be_true

  // Compact HUD renders dedicated compact topbar (no overflow nav tabs)
  let hud_sim = simulate.message(sim, app_model.ToggleViewMode)
  let hud_view = simulate.view(hud_sim)
  query.has(in: hud_view, matching: query.test_id("hud-topbar"))
  |> should.be_true
  query.has(in: hud_view, matching: query.test_id("open-omnibox-btn"))
  |> should.be_false
}

pub fn collab_search_and_omnibox_toggle_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(OpenOmnibox)

  simulate.model(sim).omnibox_open |> should.be_true

  let closed = simulate.message(sim, CloseOmnibox)
  simulate.model(closed).omnibox_open |> should.be_false

  let filtered =
    closed
    |> simulate.message(SelectViewMode(app_model.CollabBuilder))
    |> simulate.message(CollabSearchChanged("yuumi"))
    |> simulate.message(CollabCostFilterSelected(option.Some(4)))

  query.has(
    in: simulate.view(filtered),
    matching: query.test_id("collab-pick-TFT19_Yuumi"),
  )
  |> should.be_true
}

/// A zero-game profile has no measured averages: the summary strip must show
/// em-dashes, never fabricated 0.00 precision (finding 3).
pub fn zero_game_profile_shows_em_dash_not_fake_zeros_test() {
  let zero = sample_profile()
  let zero_summary =
    PlayerProfileResponse(
      ..zero,
      summary: PlayerSummary(..zero.summary, games: 0),
    )
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(PlayerRiotIdChanged("HexPlayer#NA1"))
    |> simulate.message(ConnectPlayer)
    |> simulate.message(PlayerProfileLoaded(Ok(zero_summary)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, ">0.00<") |> should.be_false
  string.contains(html, ">0.00%<") |> should.be_false
  // GAMES keeps its true count of 0; AVG/TOP4/WIN read as unknown.
  string.contains(html, ">0<") |> should.be_true
  string.contains(html, ">—<") |> should.be_true
}

/// Finding 5/8: text inputs carry accessible names; the climb graph is a
/// named image, not an anonymous stretched svg.
pub fn profile_inputs_and_climb_graph_have_accessible_names_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(PlayerRiotIdChanged("HexPlayer#NA1"))
    |> simulate.message(ConnectPlayer)
    |> simulate.message(PlayerProfileLoaded(Ok(sample_profile())))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "aria-label=\"Riot ID\"") |> should.be_true
  string.contains(html, "role=\"img\"") |> should.be_true
  string.contains(html, "aria-label=\"Estimated LP trend across 1 games")
  |> should.be_true
}

// T-152: the profile shows a recap of the newest match with tagged leaks.
pub fn profile_shows_latest_match_recap_test() {
  let base = sample_profile()
  let bad_game =
    MatchHistoryEntry(
      match_id: "NA1_S19_002",
      patch: "19.1",
      placement: 7,
      played_at: 1_764_700_000,
      units: [
        MatchHistoryUnit(
          unit_id: "TFT19_Jax",
          name: "Jax",
          cost: 2,
          star_level: 1,
          items: ["Bloodthirster", "Titan's Resolve"],
        ),
      ],
      traits: [MatchHistoryTrait(name: "TFT19_Bodyguard", tier_level: 1)],
      queue_id: 1100,
      augments: [],
    )
  let html =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(
      PlayerProfileLoaded(Ok(
        PlayerProfileResponse(..base, matches: [bad_game, ..base.matches]),
      )),
    )
    |> simulate.view
    |> element.to_string
  string.contains(html, "profile-match-recap") |> should.be_true
  string.contains(html, "#7") |> should.be_true
  string.contains(html, "Main carry Jax ended 1★") |> should.be_true
  string.contains(html, ">RULE<") |> should.be_true
  string.contains(html, ">HEURISTIC<") |> should.be_true
  string.contains(html, "LP Δ —") |> should.be_true
}

// T-154: the profile history scopes by queue; an empty queue says so and
// shows no numbers from other queues.
pub fn profile_queue_filter_shows_empty_state_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(PlayerProfile))
    |> simulate.message(PlayerProfileLoaded(Ok(sample_profile())))
  string.contains(element.to_string(simulate.view(sim)), "mode-double-up")
  |> should.be_true
  let html =
    sim
    |> simulate.message(app_model.SelectProfileQueue(domain.DoubleUpMode))
    |> simulate.view
    |> element.to_string
  string.contains(html, "NO DOUBLE UP MATCHES SYNCED YET") |> should.be_true
  string.contains(html, "profile-match-recap") |> should.be_false
}
