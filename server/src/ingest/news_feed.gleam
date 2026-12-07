import hexglass/domain.{type NewsResponse, NewsItem, NewsResponse}

/// T-092: curated Set 19 news, patch notes and esports links. Every URL was
/// checked (HTTP 200, with a made-up path returning 404) on `as_of`. Re-check
/// the links and bump `as_of` when you edit this list.
pub const as_of = "2026-12-03"

/// Official Set 19: Prismatic Tour News, Patch Notes & TFT Esports Tournaments feed.
pub fn latest_news() -> NewsResponse {
  NewsResponse(
    items: [
      NewsItem(
        id: "news_vegas_open_2026",
        title: "TFT Vegas Open 2026 — 1,024-Player Set 19 LAN Open (Convergence Fest)",
        category: "TOURNAMENT",
        date_label: "Dec 11–13",
        pub_date: "2026-12-11",
        summary: "4th annual TFT Open returns to Las Vegas on Set 19: Prismatic Tour. Day 1: 128 lobbies of 8 -> Day 2: 256/128/64 Checkmate -> Day 3 Top 8 Checkmate (20 pts).",
        url: "https://teamfighttactics.leagueoflegends.com/en-us/news/esports/tft-vegas-open-2026-competitor-info/",
      ),
      NewsItem(
        id: "news_tacticians_gauntlet_2026",
        title: "Tactician's Gauntlet Online — 32-Player Tournaments Alongside Vegas Open",
        category: "TOURNAMENT",
        date_label: "Dec 11–13",
        pub_date: "2026-12-11",
        summary: "Online 32-player bracket runs starting 3 hours before TFT Vegas Open each day. Round 1 splits into 4 lobbies where Top 4 advance for exclusive competitive rewards.",
        url: "https://teamfighttactics.leagueoflegends.com/en-us/news/esports/compete-alongside-the-tft-vegas-open-in-the-tacticians-gauntlet/",
      ),
      NewsItem(
        id: "news_tacticians_crown_pro_circuit",
        title: "Enchanted Wilds Tactician's Crown & Set 19 TFT Pro Circuit Qualifiers",
        category: "ESPORTS",
        date_label: "Nov 13–15",
        pub_date: "2026-11-13",
        summary: "Top 40 global tacticians battled for the Crown; the top 32 players per region (AMER, EMEA, APAC) from Regional Finals locked in spots on Set 19's TFT Pro Circuit.",
        url: "https://teamfighttactics.leagueoflegends.com/en-us/news/esports/enchanted-wilds-tacticians-crown-primer/",
      ),
      NewsItem(
        id: "news_compete_tft_portal",
        title: "Compete TFT Official Portal — Compete Card & Set 19 Tactician's Trials",
        category: "TOURNAMENT",
        date_label: "Set 19",
        pub_date: "2026-12-02",
        summary: "Official Riot competitive hub to claim your Compete Card, check regional snapshot cutoffs, and register for Set 19 Tactician's Trials and Cups.",
        url: "https://competetft.com/",
      ),
      NewsItem(
        id: "news_set19_launch",
        title: "Set 19: Prismatic Tour launches live (Patch 19.1)",
        category: "SET 19",
        date_label: "Dec 2",
        pub_date: "2026-12-02",
        summary: "94 champions, 36 unlockables, four 7-costs (Baron Nashor, Rakan, Smeech, Sona), and the per-game randomized Collab trait.",
        url: "https://teamfighttactics.leagueoflegends.com/en-us/news/media/tft-set-19-prismatic-tour-overview/",
      ),
      NewsItem(
        id: "news_patch_19_1",
        title: "Patch 19.1 Notes — Unlocks, Band Traits & Ranked Reset",
        category: "PATCH",
        date_label: "Dec 1",
        pub_date: "2026-12-01",
        summary: "Full Set 19 launch balance, K/DA star-level breakpoints, True Damage A/B-Side Bling, and Heartsteel Bias mechanics.",
        url: "https://teamfighttactics.leagueoflegends.com/en-us/news/game-updates/teamfight-tactics-patch-19-1/",
      ),
      NewsItem(
        id: "news_riot_memory_policy",
        title: "Riot Third-Party Policy Update — Pure Pixel & Official API Only",
        category: "POLICY",
        date_label: "Nov 30",
        pub_date: "2026-11-30",
        summary: "Hexglass uses zero process memory reads; opt-in pixel OCR and official Riot APIs remain fully compliant.",
        url: "https://developer.riotgames.com/docs/tft",
      ),
    ],
    as_of: as_of,
  )
}
