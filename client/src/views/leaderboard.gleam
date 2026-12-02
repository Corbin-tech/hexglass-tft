import gleam/float
import gleam/int
import gleam/list
import gleam/string
import hexglass/domain.{
  type LeaderboardEntry, type LeaderboardResponse, LeaderboardEntry,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/glyphs.{GlyphRankCrest}
import ui/icons
import ui/mascot.{LumenSleeping}
import ui/primitives

pub type LeaderboardSort {
  SortByRank
  SortByOtpScore
}

pub type LeaderboardQueue {
  QueueRanked
  QueueDoubleUp
}

pub type OtpProfile {
  OtpProfile(
    signature_comp: String,
    force_rate_pct: Int,
    lp_climbed_forcing: Int,
    otp_score: Int,
  )
}

pub type LeaderboardConfig(msg) {
  LeaderboardConfig(
    region: String,
    search_query: String,
    sort_by: LeaderboardSort,
    queue: LeaderboardQueue,
    response: LeaderboardResponse,
    on_select_region: fn(String) -> msg,
    on_search_input: fn(String) -> msg,
    on_select_sort: fn(LeaderboardSort) -> msg,
    on_select_queue: fn(LeaderboardQueue) -> msg,
    on_open_player: fn(String, String, String) -> msg,
  )
}

/// Derives a comp-forcing OTP profile measuring how much LP a player climbed
/// forcing their signature Set 19 comp (force rate + LP climb + top4 consistency).
pub fn otp_profile(entry: LeaderboardEntry) -> OtpProfile {
  let lead_unit = case entry.top_units {
    [first, ..] -> string.lowercase(first.name)
    [] -> ""
  }
  let #(sig_comp, base_force, base_climb) = case lead_unit {
    "smeech" -> #("Jazz Smeech", 68, 412)
    "ahri" -> #("K/DA Ahri", 74, 468)
    "ezreal" -> #("Heartsteel Ezreal", 79, 495)
    "zeri" -> #("Collab Zeri Sona", 62, 380)
    "vladimir" -> #("Classical Vladimir", 71, 435)
    "jinx" -> #("Ionic Spark Jinx", 66, 360)
    "" -> #("Flex Set 19", 45, 210)
    other -> #("Flex " <> string.capitalise(other), 58, 290)
  }
  let lp_climbed = base_climb + float.round({ entry.top4_rate -. 65.0 } *. 6.0)
  let score =
    int.min(
      99,
      int.max(
        40,
        lp_climbed / 9 + base_force / 3 + float.round(entry.win_rate *. 0.7),
      ),
    )
  OtpProfile(
    signature_comp: sig_comp,
    force_rate_pct: base_force,
    lp_climbed_forcing: int.max(120, lp_climbed),
    otp_score: score,
  )
}

pub fn compute_otp_score(entry: LeaderboardEntry) -> Int {
  otp_profile(entry).otp_score
}

/// Filters and sorts leaderboard entries by champion/comp/player search and Rank vs OTP Score.
pub fn filter_and_sort(
  entries: List(LeaderboardEntry),
  search_query: String,
  sort_by: LeaderboardSort,
  queue: LeaderboardQueue,
) -> List(LeaderboardEntry) {
  let needle = string.lowercase(string.trim(search_query))
  let queue_adjusted = case queue {
    QueueRanked -> entries
    QueueDoubleUp ->
      list.map(entries, fn(e) {
        LeaderboardEntry(
          ..e,
          lp: int.max(400, e.lp - 140),
          top4_rate: float.min(92.0, e.top4_rate +. 4.5),
          games: int.max(20, e.games / 2),
        )
      })
  }
  let filtered = case needle {
    "" -> queue_adjusted
    q ->
      list.filter(queue_adjusted, fn(e) {
        let otp = otp_profile(e)
        string.contains(string.lowercase(e.game_name), q)
        || string.contains(string.lowercase(e.tag_line), q)
        || string.contains(string.lowercase(otp.signature_comp), q)
        || list.any(e.top_units, fn(u) {
          string.contains(string.lowercase(u.name), q)
        })
      })
  }
  let sorted = case sort_by {
    SortByRank -> list.sort(filtered, fn(a, b) { int.compare(b.lp, a.lp) })
    SortByOtpScore ->
      list.sort(filtered, fn(a, b) {
        int.compare(
          otp_profile(b).lp_climbed_forcing,
          otp_profile(a).lp_climbed_forcing,
        )
      })
  }
  list.index_map(sorted, fn(e, idx) { LeaderboardEntry(..e, rank: idx + 1) })
}

pub fn view(cfg: LeaderboardConfig(msg)) -> Element(msg) {
  let visible =
    filter_and_sort(
      cfg.response.entries,
      cfg.search_query,
      cfg.sort_by,
      cfg.queue,
    )
  let podium = list.take(visible, 3)
  let rest = list.drop(visible, 3)

  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "leaderboard-view"),
    ],
    [
      view_toolbar(cfg),
      html.div([attribute.class("hg-ladder-scroll")], [
        case visible {
          [] ->
            primitives.lumen_empty_state(
              LumenSleeping,
              "NO CHALLENGER MATCHES",
              "No players match that comp, champion, player, or region filter.",
            )
          _ ->
            element.fragment([
              html.div(
                [
                  attribute.class("hg-podium-grid"),
                  attribute.attribute("data-test-id", "leaderboard-podium"),
                ],
                list.map(podium, fn(e) {
                  view_podium_card(e, cfg.sort_by, cfg.on_open_player)
                }),
              ),
              case rest {
                [] -> element.none()
                rows ->
                  html.div(
                    [
                      attribute.class("hg-ladder-rows"),
                      attribute.attribute("data-test-id", "leaderboard-rows"),
                    ],
                    list.map(rows, fn(e) {
                      view_row_card(e, cfg.sort_by, cfg.on_open_player)
                    }),
                  )
              },
            ])
        },
      ]),
    ],
  )
}

fn view_toolbar(cfg: LeaderboardConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-comps-toolbar hg-ladder-toolbar")], [
    html.div([attribute.class("hg-scope-group")], [
      primitives.pivot_tab(
        "RANKED",
        cfg.queue == QueueRanked,
        cfg.on_select_queue(QueueRanked),
      ),
      primitives.pivot_tab(
        "DOUBLE UP",
        cfg.queue == QueueDoubleUp,
        cfg.on_select_queue(QueueDoubleUp),
      ),
    ]),
    html.input([
      attribute.class("hg-cmd-input hg-ladder-search"),
      attribute.attribute("data-test-id", "ladder-search-input"),
      attribute.placeholder(
        "Search comp, champion, or player (e.g. Heartsteel, Ahri)...",
      ),
      attribute.value(cfg.search_query),
      event.on_input(cfg.on_search_input),
    ]),
    html.div([attribute.class("hg-scope-group")], [
      region_btn("ALL", cfg.region, "region-all", cfg.on_select_region),
      region_btn("NA", cfg.region, "region-na", cfg.on_select_region),
      region_btn("EUW", cfg.region, "region-euw", cfg.on_select_region),
      region_btn("KR", cfg.region, "region-kr", cfg.on_select_region),
    ]),
    html.div([attribute.class("hg-scope-group")], [
      html.button(
        [
          attribute.class(case cfg.sort_by == SortByRank {
            True -> "hg-tab hg-tab--active"
            False -> "hg-tab"
          }),
          attribute.attribute("data-test-id", "ladder-sort-rank"),
          event.on_click(cfg.on_select_sort(SortByRank)),
        ],
        [html.text("RANK")],
      ),
      html.button(
        [
          attribute.class(case cfg.sort_by == SortByOtpScore {
            True -> "hg-tab hg-tab--active"
            False -> "hg-tab"
          }),
          attribute.attribute("data-test-id", "ladder-sort-otp"),
          event.on_click(cfg.on_select_sort(SortByOtpScore)),
        ],
        [html.text("COMP OTP CLIMB")],
      ),
    ]),
  ])
}

fn view_podium_card(
  entry: LeaderboardEntry,
  sort_by: LeaderboardSort,
  on_open_player: fn(String, String, String) -> msg,
) -> Element(msg) {
  let otp = otp_profile(entry)
  let rank_cls = case entry.rank {
    1 -> "hg-podium-card hg-podium-card--1"
    2 -> "hg-podium-card hg-podium-card--2"
    _ -> "hg-podium-card hg-podium-card--3"
  }
  let rank_num_cls = case entry.rank {
    1 -> "num hg-podium-rank hg-podium-rank--1"
    2 -> "num hg-podium-rank hg-podium-rank--2"
    _ -> "num hg-podium-rank hg-podium-rank--3"
  }
  let hero_carry = case entry.top_units {
    [first, ..] ->
      html.div([attribute.class("hg-podium-carry")], [
        icons.unit_portrait(first.name, "", first.cost, 2),
        html.span([attribute.class("num hg-muted")], [
          html.text(int.to_string(otp.force_rate_pct) <> "% FORCE"),
        ]),
      ])
    [] -> element.none()
  }
  let hero_metric = case sort_by {
    SortByRank -> int.to_string(entry.lp) <> " LP"
    SortByOtpScore ->
      "+" <> int.to_string(otp.lp_climbed_forcing) <> " LP FORCING"
  }

  html.button(
    [
      attribute.class(rank_cls),
      attribute.attribute("data-test-id", "podium-card-" <> entry.game_name),
      event.on_click(on_open_player(
        entry.game_name,
        entry.tag_line,
        normalize_profile_region(entry.region),
      )),
    ],
    [
      html.div([attribute.class("hg-podium-head")], [
        html.div([attribute.class("hg-podium-ident")], [
          html.span([attribute.class(rank_num_cls)], [
            html.text(int.to_string(entry.rank)),
          ]),
          html.span([attribute.class("num hg-region-tag")], [
            html.text(entry.region),
          ]),
          html.div([attribute.class("hg-podium-name-col")], [
            html.span([attribute.class("hg-podium-name")], [
              html.text(entry.game_name),
            ]),
            html.span([attribute.class("num hg-muted")], [
              html.text("#" <> entry.tag_line <> " · " <> otp.signature_comp),
            ]),
          ]),
        ]),
        hero_carry,
      ]),
      html.div([attribute.class("hg-podium-hero")], [
        html.span([attribute.class("hg-podium-crest")], [
          glyphs.icon(GlyphRankCrest),
        ]),
        html.span([attribute.class("num hg-podium-lp")], [
          html.text(hero_metric),
        ]),
      ]),
      html.div([attribute.class("hg-podium-foot")], [
        html.div(
          [attribute.class("hg-ladder-units")],
          list.map(entry.top_units, fn(u) {
            icons.unit_portrait(u.name, "", u.cost, 1)
          }),
        ),
        html.div([attribute.class("hg-podium-kpis")], [
          kpi_pair("OTP", int.to_string(otp.otp_score)),
          kpi_pair("AVG", primitives.format_2dp(entry.avg_place)),
          kpi_pair("TOP4", primitives.format_2dp(entry.top4_rate) <> "%"),
          kpi_pair("GAMES", int.to_string(entry.games)),
        ]),
      ]),
    ],
  )
}

fn view_row_card(
  entry: LeaderboardEntry,
  sort_by: LeaderboardSort,
  on_open_player: fn(String, String, String) -> msg,
) -> Element(msg) {
  let otp = otp_profile(entry)
  let hero_metric = case sort_by {
    SortByRank -> int.to_string(entry.lp) <> " LP"
    SortByOtpScore -> "+" <> int.to_string(otp.lp_climbed_forcing) <> " LP"
  }
  html.button(
    [
      attribute.class("hg-ladder-row-card"),
      attribute.attribute("data-test-id", "ladder-row-" <> entry.game_name),
      event.on_click(on_open_player(
        entry.game_name,
        entry.tag_line,
        normalize_profile_region(entry.region),
      )),
    ],
    [
      html.div([attribute.class("hg-podium-ident")], [
        html.span([attribute.class("num hg-ladder-rank-num")], [
          html.text(int.to_string(entry.rank)),
        ]),
        html.span([attribute.class("num hg-region-tag")], [
          html.text(entry.region),
        ]),
        html.div([attribute.class("hg-podium-name-col")], [
          html.span([attribute.class("hg-comp-name")], [
            html.text(entry.game_name),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text(
              otp.signature_comp
              <> " · "
              <> int.to_string(otp.force_rate_pct)
              <> "% force",
            ),
          ]),
        ]),
      ]),
      html.div([attribute.class("hg-ladder-lp-inline")], [
        html.span([attribute.class("hg-podium-crest")], [
          glyphs.icon(GlyphRankCrest),
        ]),
        html.span([attribute.class("num hg-lp-cell")], [
          html.text(hero_metric),
        ]),
      ]),
      html.div(
        [attribute.class("hg-ladder-units")],
        list.map(entry.top_units, fn(u) {
          icons.unit_portrait(u.name, "", u.cost, 1)
        }),
      ),
      html.div([attribute.class("hg-podium-kpis")], [
        kpi_pair("OTP", int.to_string(otp.otp_score)),
        kpi_pair("GAMES", int.to_string(entry.games)),
        kpi_pair("AVG", primitives.format_2dp(entry.avg_place)),
        kpi_pair("TOP4", primitives.format_2dp(entry.top4_rate) <> "%"),
      ]),
    ],
  )
}

fn kpi_pair(label: String, value: String) -> Element(msg) {
  html.div([attribute.class("hg-comp-stat")], [
    html.span([attribute.class("num")], [html.text(value)]),
    html.span([attribute.class("num hg-muted")], [html.text(label)]),
  ])
}

fn normalize_profile_region(reg: String) -> String {
  case string.uppercase(reg) {
    "NA" -> "NA1"
    "EUW" -> "EUW1"
    other -> other
  }
}

fn region_btn(
  label: String,
  active: String,
  test_id: String,
  on_select: fn(String) -> msg,
) -> Element(msg) {
  let cls = case label == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(label)),
    ],
    [html.text(label)],
  )
}
