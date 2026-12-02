import gleam/list
import gleam/string
import hexglass/domain.{
  type LeaderboardResponse, LeaderboardEntry, LeaderboardResponse,
  LeaderboardUnit,
}

/// Returns the DPM.LOL-inspired regional Challenger / Grandmaster TFT leaderboard
/// with top-3 Set 19 unit strips per player.
pub fn list_leaderboard(region_filter: String) -> LeaderboardResponse {
  let clean_region = string.uppercase(string.trim(region_filter))
  let all = [
    LeaderboardEntry(
      rank: 1,
      game_name: "Dishsoap",
      tag_line: "NA1",
      region: "NA",
      lp: 1642,
      tier_label: "CHALLENGER",
      games: 118,
      avg_place: 3.31,
      top4_rate: 72.9,
      win_rate: 24.6,
      top_units: [
        LeaderboardUnit("TFT19_Smeech", "Smeech", 7),
        LeaderboardUnit("TFT19_Jhin", "Jhin", 4),
        LeaderboardUnit("TFT19_Thresh", "Thresh", 4),
      ],
    ),
    LeaderboardEntry(
      rank: 2,
      game_name: "Setsuko",
      tag_line: "NA1",
      region: "NA",
      lp: 1588,
      tier_label: "CHALLENGER",
      games: 142,
      avg_place: 3.44,
      top4_rate: 70.4,
      win_rate: 21.8,
      top_units: [
        LeaderboardUnit("TFT19_Zeri", "Zeri", 5),
        LeaderboardUnit("TFT19_Vi", "Vi", 5),
        LeaderboardUnit("TFT19_Sona", "Sona", 7),
      ],
    ),
    LeaderboardEntry(
      rank: 3,
      game_name: "Binteum",
      tag_line: "KR1",
      region: "KR",
      lp: 1715,
      tier_label: "CHALLENGER",
      games: 134,
      avg_place: 3.28,
      top4_rate: 73.9,
      win_rate: 25.4,
      top_units: [
        LeaderboardUnit("TFT19_Ahri", "Ahri", 4),
        LeaderboardUnit("TFT19_Yuumi", "Yuumi", 4),
        LeaderboardUnit("TFT19_Neeko", "Neeko", 1),
      ],
    ),
    LeaderboardEntry(
      rank: 4,
      game_name: "Double61",
      tag_line: "EUW",
      region: "EUW",
      lp: 1604,
      tier_label: "CHALLENGER",
      games: 109,
      avg_place: 3.39,
      top4_rate: 71.6,
      win_rate: 22.9,
      top_units: [
        LeaderboardUnit("TFT19_Ezreal", "Ezreal", 2),
        LeaderboardUnit("TFT19_Lucian", "Lucian", 2),
        LeaderboardUnit("TFT19_Jhin", "Jhin", 4),
      ],
    ),
    LeaderboardEntry(
      rank: 5,
      game_name: "Title",
      tag_line: "JP1",
      region: "KR",
      lp: 1540,
      tier_label: "CHALLENGER",
      games: 96,
      avg_place: 3.51,
      top4_rate: 68.8,
      win_rate: 19.8,
      top_units: [
        LeaderboardUnit("TFT19_Vladimir", "Vladimir", 5),
        LeaderboardUnit("TFT19_Thresh", "Thresh", 4),
        LeaderboardUnit("TFT19_Smeech", "Smeech", 7),
      ],
    ),
    LeaderboardEntry(
      rank: 6,
      game_name: "Voltariux",
      tag_line: "EUW",
      region: "EUW",
      lp: 1492,
      tier_label: "CHALLENGER",
      games: 121,
      avg_place: 3.58,
      top4_rate: 66.9,
      win_rate: 18.2,
      top_units: [
        LeaderboardUnit("TFT19_Jinx", "Jinx", 4),
        LeaderboardUnit("TFT19_Lux", "Lux", 2),
        LeaderboardUnit("TFT19_Annie", "Annie", 2),
      ],
    ),
  ]

  let filtered = case clean_region {
    "" | "ALL" -> all
    reg -> list.filter(all, fn(e) { e.region == reg })
  }

  let renumbered =
    list.index_map(filtered, fn(entry, idx) {
      LeaderboardEntry(..entry, rank: idx + 1)
    })

  LeaderboardResponse(
    region: case clean_region {
      "" -> "ALL"
      r -> r
    },
    entries: renumbered,
  )
}
