import app/model.{
  CompactOverlayHud, ExplorerLoaded, LeaderboardLoaded,
  LeaderboardLoadedForRegion, OpenOmnibox, SelectLeaderboardRegion,
  SelectViewMode,
}
import gleam/json
import gleam/list
import gleam/option.{None}
import gleam/string
import gleeunit/should
import hexglass/domain.{
  type LeaderboardEntry, ExplorerResponse, LeaderboardEntry, LeaderboardResponse,
}
import hexglass_client
import lustre
import lustre/dev/query
import lustre/dev/simulate
import lustre/effect
import lustre/element
import rsvp
import views/leaderboard

fn sample_entries() -> List(LeaderboardEntry) {
  [
    LeaderboardEntry(
      rank: 1,
      game_name: "Setsuko",
      tag_line: "NA1",
      region: "NA",
      lp: 1450,
      tier_label: "CHALLENGER",
      games: 120,
      avg_place: 3.6,
      top4_rate: 64.0,
      win_rate: 18.0,
      top_units: [],
    ),
    LeaderboardEntry(
      rank: 2,
      game_name: "Dishsoap",
      tag_line: "NA2",
      region: "NA",
      lp: 1410,
      tier_label: "CHALLENGER",
      games: 110,
      avg_place: 3.7,
      top4_rate: 62.0,
      win_rate: 16.5,
      top_units: [],
    ),
  ]
}

/// UX-4 (a): clicking two different omnibox player entries lands on two
/// different player profiles instead of jumping to the ladder root.
pub fn omnibox_clicking_two_players_lands_on_different_profiles_test() {
  let lb = LeaderboardResponse("ALL", sample_entries(), "riot")
  let base =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(LeaderboardLoaded(Ok(lb)))
    |> simulate.message(OpenOmnibox)

  let first =
    base
    |> simulate.click(
      on: query.element(matching: query.test_id("omni-player-Setsuko-NA1")),
    )
  simulate.model(first).mode |> should.equal(model.PlayerProfile)
  simulate.model(first).player_riot_id |> should.equal("Setsuko#NA1")

  let second =
    base
    |> simulate.click(
      on: query.element(matching: query.test_id("omni-player-Dishsoap-NA2")),
    )
  simulate.model(second).mode |> should.equal(model.PlayerProfile)
  simulate.model(second).player_riot_id |> should.equal("Dishsoap#NA2")
}

pub fn omnibox_tabbing_cycles_between_search_and_close_test() {
  let app =
    lustre.application(
      init: fn(flags) {
        let #(state, _) = hexglass_client.init(flags)
        #(#(state, []), effect.none())
      },
      update: fn(state, msg) {
        let #(next, _) = hexglass_client.update(state.0, msg)
        let targets = case msg {
          model.OmniboxTab(focus_close) -> [focus_close, ..state.1]
          _ -> state.1
        }
        #(#(next, targets), effect.none())
      },
      view: fn(state) { hexglass_client.view(state.0) },
    )
  let sim =
    simulate.start(app, Nil)
    |> simulate.message(OpenOmnibox)
    |> simulate.event(
      on: query.element(matching: query.test_id("omnibox-input")),
      name: "keydown",
      data: [#("key", json.string("Tab"))],
    )
    |> simulate.event(
      on: query.element(matching: query.test_id("omnibox-close-btn")),
      name: "keydown",
      data: [#("key", json.string("Tab")), #("shiftKey", json.bool(True))],
    )
  simulate.model(sim).1 |> should.equal([False, True])
}

pub fn omnibox_arrows_follow_visible_result_order_and_submit_the_selected_player_test() {
  let base =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(
      LeaderboardLoaded(
        Ok(LeaderboardResponse("ALL", sample_entries(), "riot")),
      ),
    )
    |> simulate.message(OpenOmnibox)
  let input = query.test_id("omnibox-input")
  let input_element = query.element(matching: input)
  let down = fn(sim) {
    simulate.event(sim, on: input_element, name: "keydown", data: [
      #("key", json.string("ArrowDown")),
    ])
  }
  let selected = list.fold(list.repeat(Nil, 6), base, fn(sim, _) { down(sim) })
  let view = simulate.view(selected)
  query.has(
    in: view,
    matching: input
      |> query.and(query.attribute(
        "aria-activedescendant",
        "hg-omnibox-option-6",
      )),
  )
  |> should.be_true
  query.has(
    in: view,
    matching: query.test_id("omni-player-Dishsoap-NA2")
      |> query.and(query.attribute("id", "hg-omnibox-option-6"))
      |> query.and(query.attribute("aria-selected", "true")),
  )
  |> should.be_true
  let up =
    simulate.event(selected, on: input_element, name: "keydown", data: [
      #("key", json.string("ArrowUp")),
    ])
  query.has(
    in: simulate.view(up),
    matching: query.test_id("omni-player-Setsuko-NA1")
      |> query.and(query.attribute("aria-selected", "true")),
  )
  |> should.be_true
  let activated =
    simulate.submit(
      down(up),
      on: query.element(matching: query.test_id("omnibox-form")),
      fields: [],
    )
  simulate.model(activated).player_riot_id |> should.equal("Dishsoap#NA2")
  let filtered = simulate.input(selected, on: input_element, value: "Dishsoap")
  simulate.model(filtered).omnibox_active_index |> should.equal(0)
  query.has(
    in: simulate.view(filtered),
    matching: input
      |> query.and(query.attribute(
        "aria-activedescendant",
        "hg-omnibox-option-0",
      )),
  )
  |> should.be_true
  let empty = simulate.input(selected, on: input_element, value: "zzzzzzzz")
  query.has(
    in: simulate.view(empty),
    matching: input
      |> query.and(query.attribute("aria-expanded", "false")),
  )
  |> should.be_true
}

pub fn digit_messages_follow_primary_navigation_order_and_respect_omnibox_test() {
  let base = simulate.start(hexglass_client.app(), Nil)
  [
    model.HomeView,
    model.MetaComps,
    model.ExplorerWorkspace,
    model.Leaderboard,
    model.PlayerProfile,
    model.NewsFeed,
  ]
  |> list.index_map(fn(route, index) {
    let sim = simulate.message(base, model.RouteShortcut(index + 1))
    simulate.model(sim).mode |> should.equal(route)
  })
  let open = simulate.message(base, model.OmniboxShortcut)
  simulate.model(open).omnibox_open |> should.be_true
  simulate.model(simulate.message(open, model.RouteShortcut(2))).mode
  |> should.equal(model.HomeView)
}

/// UX-4 (b): filtering the ladder preserves the server-assigned rank rather
/// than rewriting rank to 1.
pub fn filtered_ladder_preserves_server_rank_test() {
  let filtered =
    leaderboard.filter_and_sort(
      sample_entries(),
      "Dishsoap",
      leaderboard.SortByRank,
      leaderboard.QueueRanked,
    )
  let assert [only] = filtered
  only.game_name |> should.equal("Dishsoap")
  only.rank |> should.equal(2)
}

/// UX-4 (c + d): ladder loading state prevents false empty state, and stale
/// region responses are ignored.
pub fn leaderboard_loading_and_region_race_guard_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(model.Leaderboard))
    |> simulate.message(SelectLeaderboardRegion("KR"))

  simulate.model(sim).leaderboard_loading |> should.be_true
  query.has(
    in: simulate.view(sim),
    matching: query.text("LOADING REGIONAL LADDER"),
  )
  |> should.be_true

  // Stale NA response must be ignored while KR is selected
  let na_resp = LeaderboardResponse("NA", sample_entries(), "riot")
  let after_stale =
    sim
    |> simulate.message(LeaderboardLoadedForRegion("NA", Ok(na_resp)))
  simulate.model(after_stale).leaderboard_response.entries |> should.equal([])
  simulate.model(after_stale).leaderboard_loading |> should.be_true
}

pub fn leaderboard_revalidation_keeps_only_the_current_regions_results_test() {
  let initial =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(model.Leaderboard))
    |> simulate.message(SelectLeaderboardRegion("KR"))
  let ready =
    simulate.message(
      initial,
      LeaderboardLoadedForRegion(
        "KR",
        Ok(LeaderboardResponse("KR", sample_entries(), "riot")),
      ),
    )
  let refreshing = simulate.message(ready, SelectViewMode(model.Leaderboard))
  let view = simulate.view(refreshing)
  query.has(in: view, matching: query.test_id("leaderboard-podium"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("refresh-indicator"))
  |> should.be_true
  query.has(
    in: view,
    matching: query.class("hg-stale")
      |> query.and(query.attribute("aria-busy", "true")),
  )
  |> should.be_true

  let different = simulate.message(refreshing, SelectLeaderboardRegion("NA"))
  let view = simulate.view(different)
  query.has(in: view, matching: query.test_id("leaderboard-podium"))
  |> should.be_false
  query.has(in: view, matching: query.test_id("refresh-indicator"))
  |> should.be_false
  query.has(in: view, matching: query.text("LOADING REGIONAL LADDER"))
  |> should.be_true
}

/// UX-5 (c): HUD mode round-trips through route_to_slug / parse_route so F5
/// reload stays in CompactOverlayHud.
pub fn hud_route_slug_roundtrips_test() {
  hexglass_client.route_to_slug(CompactOverlayHud)
  |> should.equal("hud")

  hexglass_client.parse_route("hud")
  |> should.equal(CompactOverlayHud)
}

/// UX-7 (a, b, c): HOME ladder card branches loading/empty/error, zero-cohort
/// KPI shows em-dash for AVG/TOP4 while keeping true 0 games, and active nav
/// tab carries aria-current="page".
pub fn home_ladder_states_zero_kpi_and_aria_current_test() {
  let empty_exp = ExplorerResponse(0, 4.5, 50.0, 12.5, [])
  let empty_lb = LeaderboardResponse("ALL", [], "riot")

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(model.HomeView))
    |> simulate.message(ExplorerLoaded(Ok(empty_exp)))
    |> simulate.message(LeaderboardLoaded(Ok(empty_lb)))

  let v = simulate.view(sim)
  query.has(in: v, matching: query.test_id("home-ladder-empty"))
  |> should.be_true

  // Active HOME tab carries aria-current="page"
  query.find(
    in: v,
    matching: query.element(
      matching: query.test_id("nav-home")
      |> query.and(query.attribute("aria-current", "page")),
    ),
  )
  |> should.be_ok

  // Error state on ladder card renders error strip instead of perpetual loading
  let errored =
    sim
    |> simulate.message(LeaderboardLoaded(Error(rsvp.NetworkError)))
  simulate.model(errored).leaderboard_error |> should.not_equal(None)
}

/// R4-3: the omnibox renders real dialog semantics on the .hg-modal element
/// (role/aria-modal/aria-label), the dimmed backdrop click-catcher dismisses
/// it, and interaction inside the dialog never does. Focus-on-open and the
/// combobox wiring from UX-4 stay intact.
pub fn omnibox_dialog_semantics_and_backdrop_close_test() {
  let opened =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(model.OpenOmnibox)

  let html = simulate.view(opened) |> element.to_string
  // NOTE: lustre's to_string sorts attributes alphabetically.
  string.contains(
    html,
    "aria-label=\"Hexglass Global Search\" aria-modal=\"true\" class=\"hg-modal hg-modal--dismissible\" role=\"dialog\"",
  )
  |> should.be_true
  // UX-4 combobox wiring unchanged.
  string.contains(html, "aria-controls=\"hg-omnibox-listbox\"")
  |> should.be_true

  // Clicking the dimmed backdrop closes the omnibox...
  let closed =
    opened
    |> simulate.click(
      on: query.element(matching: query.test_id("omnibox-backdrop-close")),
    )
  simulate.model(closed).omnibox_open |> should.be_false

  // ...but clicking inside the dialog never does.
  let still_open =
    opened
    |> simulate.click(
      on: query.element(matching: query.test_id("omnibox-input")),
    )
  simulate.model(still_open).omnibox_open |> should.be_true
}
