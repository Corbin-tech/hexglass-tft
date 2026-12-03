import gleam/list
import gleam/string
import gleeunit/should
import hexglass/collab_solver
import hexglass/domain.{
  ByItem, HasUnit, LeaderboardEntry, LeaderboardResponse, LeaderboardUnit,
  NewsItem, NewsResponse,
}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn set19_collab_costs_verified_test() {
  let pool = collab_solver.set19_collab_pool()
  let assert Ok(ezreal) = list.find(pool, fn(u) { u.unit_id == "TFT19_Ezreal" })
  ezreal.cost |> should.equal(2)

  let assert Ok(yuumi) = list.find(pool, fn(u) { u.unit_id == "TFT19_Yuumi" })
  yuumi.cost |> should.equal(4)

  let assert Ok(neeko) = list.find(pool, fn(u) { u.unit_id == "TFT19_Neeko" })
  neeko.cost |> should.equal(1)

  { list.length(pool) >= 20 } |> should.be_true
}

pub fn leaderboard_news_and_omnibox_jump_test() {
  let ladder =
    LeaderboardResponse(
      region: "ALL",
      entries: [
        LeaderboardEntry(
          rank: 1,
          game_name: "LadderTester",
          tag_line: "NA1",
          region: "NA",
          lp: 1642,
          tier_label: "CHALLENGER",
          games: 118,
          avg_place: 3.31,
          top4_rate: 72.9,
          win_rate: 24.6,
          top_units: [LeaderboardUnit("TFT19_Smeech", "Smeech", 7)],
        ),
      ],
      source: "riot",
    )
  let news =
    NewsResponse(
      items: [
        NewsItem(
          id: "n1",
          title: "Set 19: Prismatic Tour launches live",
          category: "SET 19",
          date_label: "Dec 2",
          summary: "94 champions and 32 unlockables.",
          url: "https://teamfighttactics.leagueoflegends.com/",
        ),
      ],
      as_of: "2026-12-03",
    )

  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.Leaderboard,
    ))
    |> simulate.message(hexglass_client.LeaderboardLoaded(Ok(ladder)))
    |> simulate.message(hexglass_client.NewsLoaded(Ok(news)))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "LadderTester") |> should.be_true
  string.contains(html, "1642 LP") |> should.be_true
  string.contains(html, "hg-unit-frame--cost-7") |> should.be_true
  // T-121: the main carry comes from real top_units, with no invented comp label.
  string.contains(html, "Smeech") |> should.be_true
  string.contains(html, "FORCE") |> should.be_false

  // News is now a dedicated full-width tab separate from Ladder
  let news_sim =
    sim
    |> simulate.message(hexglass_client.SelectViewMode(hexglass_client.NewsFeed))
  let news_html = simulate.view(news_sim) |> element.to_string
  string.contains(news_html, "Set 19: Prismatic Tour launches live")
  |> should.be_true

  // Open Ctrl+K omnibox, filter for Yuumi, and jump straight to Explorer
  let jumped =
    sim
    |> simulate.click(
      on: query.element(matching: query.test_id("open-omnibox-btn")),
    )
    |> simulate.input(
      on: query.element(matching: query.test_id("omnibox-input")),
      value: "yuumi",
    )
    |> simulate.click(
      on: query.element(matching: query.test_id("omni-unit-TFT19_Yuumi")),
    )

  let m = simulate.model(jumped)
  m.mode |> should.equal(hexglass_client.ExplorerWorkspace)
  m.omnibox_open |> should.be_false
  m.query.pivot |> should.equal(ByItem)
  let assert [HasUnit(unit_id, _, _, _, _)] = m.query.filters
  unit_id |> should.equal("TFT19_Yuumi")
}

pub fn categories_4_to_7_audit_regressions_test() {
  // 1. Redesigned HOME omits comparison matrix & standalone compliance wall
  let home_sim = simulate.start(hexglass_client.app(), Nil)
  let home_view = simulate.view(home_sim)
  query.has(in: home_view, matching: query.test_id("home-comparison-matrix"))
  |> should.be_false
  query.has(in: home_view, matching: query.test_id("home-compliance-card"))
  |> should.be_false
  query.has(in: home_view, matching: query.test_id("home-search-trigger"))
  |> should.be_true

  // 2. Top-100 Ladder previews 20 and LoadMoreLeaderboard steps to 40
  let ladder_sim =
    home_sim
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.Leaderboard,
    ))
  simulate.model(ladder_sim).leaderboard_visible_count |> should.equal(20)
  let more_sim =
    ladder_sim
    |> simulate.message(hexglass_client.LoadMoreLeaderboard)
  simulate.model(more_sim).leaderboard_visible_count |> should.equal(40)

  // 3. Per-match Game Review opens from Profile and returns cleanly
  let sample_match =
    domain.MatchHistoryEntry(
      match_id: "NA1_REVIEW_1",
      patch: "19.1",
      placement: 2,
      played_at: 1_760_000_000,
      units: [
        domain.MatchHistoryUnit("TFT19_Ahri", "Ahri", 2, 4, [
          "Spear of Shojin", "Jeweled Gauntlet", "Nashor's Tooth",
        ]),
      ],
      traits: [domain.MatchHistoryTrait("K/DA", 7)],
      augments: ["Pandora's Items"],
    )
  let review_sim =
    home_sim
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.PlayerProfile,
    ))
    |> simulate.message(hexglass_client.OpenMatchReview(sample_match))
  query.has(
    in: simulate.view(review_sim),
    matching: query.test_id("game-review-view"),
  )
  |> should.be_true

  let back_sim =
    review_sim
    |> simulate.message(hexglass_client.CloseMatchReview)
  query.has(
    in: simulate.view(back_sim),
    matching: query.test_id("game-review-view"),
  )
  |> should.be_false
}
