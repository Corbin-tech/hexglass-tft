import app/model.{
  CloseOmnibox, CollabCostFilterSelected, CollabSearchChanged, ConnectPlayer,
  OpenOmnibox, PlayerProfile, PlayerProfileLoaded, PlayerRegionSelected,
  PlayerRiotIdChanged, SelectViewMode,
} as app_model
import gleam/option
import gleeunit/should
import hexglass/domain.{
  type PlayerProfileResponse, MatchHistoryEntry, MatchHistoryTrait,
  MatchHistoryUnit, PlayerProfileResponse, PlayerSummary,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate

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
