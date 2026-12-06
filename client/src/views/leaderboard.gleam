import gleam/int
import gleam/list
import gleam/order
import gleam/string
import hexglass/domain.{type LeaderboardEntry, type LeaderboardResponse}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/glyphs.{GlyphRankCrest}
import ui/icons
import ui/mascot.{LumenFocused, LumenSleeping}
import ui/primitives

/// T-121: rank by LP only. The made-up "comp OTP climb" sort was removed.
pub type LeaderboardSort {
  SortByRank
}

/// T-121: ranked only. The DOUBLE UP tab rewrote the ranked rows with
/// invented numbers and was removed until league-v1 Double Up data is wired.
pub type LeaderboardQueue {
  QueueRanked
}

pub type LeaderboardConfig(msg) {
  LeaderboardConfig(
    region: String,
    search_query: String,
    sort_by: LeaderboardSort,
    queue: LeaderboardQueue,
    visible_count: Int,
    loading: Bool,
    has_prior_response: Bool,
    has_error: Bool,
    response: LeaderboardResponse,
    on_select_region: fn(String) -> msg,
    on_search_input: fn(String) -> msg,
    on_select_sort: fn(LeaderboardSort) -> msg,
    on_select_queue: fn(LeaderboardQueue) -> msg,
    on_load_more: msg,
    on_open_player: fn(String, String, String) -> msg,
  )
}

/// Filters leaderboard entries by player or unit search and ranks them by LP.
pub fn filter_and_sort(
  entries: List(LeaderboardEntry),
  search_query: String,
  sort_by: LeaderboardSort,
  queue: LeaderboardQueue,
) -> List(LeaderboardEntry) {
  let needle = string.lowercase(string.trim(search_query))
  let QueueRanked = queue
  let filtered = case needle {
    "" -> entries
    q ->
      list.filter(entries, fn(e) {
        string.contains(string.lowercase(e.game_name), q)
        || string.contains(string.lowercase(e.tag_line), q)
        || list.any(e.top_units, fn(u) {
          string.contains(string.lowercase(u.name), q)
        })
      })
  }
  case sort_by {
    SortByRank ->
      list.sort(filtered, fn(a, b) {
        case int.compare(b.lp, a.lp) {
          order.Eq ->
            case int.compare(a.rank, b.rank) {
              order.Eq -> string.compare(a.game_name, b.game_name)
              other -> other
            }
          other -> other
        }
      })
  }
}

pub fn view(cfg: LeaderboardConfig(msg)) -> Element(msg) {
  let refreshing = cfg.loading && cfg.has_prior_response
  let all_matching =
    filter_and_sort(
      cfg.response.entries,
      cfg.search_query,
      cfg.sort_by,
      cfg.queue,
    )
  let total_matching = list.length(all_matching)
  let shown = list.take(all_matching, cfg.visible_count)
  let shown_count = list.length(shown)
  let podium = list.take(shown, 3)
  let rest = list.drop(shown, 3)

  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "leaderboard-view"),
    ],
    [
      view_toolbar(cfg, shown_count, total_matching),
      html.div(
        [
          attribute.classes([
            #("hg-ladder-scroll", True),
            #("hg-stale", refreshing),
          ]),
          attribute.aria_busy(cfg.loading),
        ],
        [
          case cfg.loading && !cfg.has_prior_response, shown {
            True, _ ->
              primitives.lumen_empty_state(
                LumenFocused,
                "LOADING REGIONAL LADDER",
                "Fetching Set 19 standings for " <> cfg.region <> "...",
              )
            False, [] if cfg.has_error && !cfg.has_prior_response ->
              element.none()
            False, [] ->
              case cfg.response.entries {
                [] ->
                  primitives.lumen_empty_state(
                    LumenSleeping,
                    "LADDER IS EMPTY",
                    "Riot has no Master+ players in this region yet (the apex ladder resets at set launch).",
                  )
                _ ->
                  primitives.lumen_empty_state(
                    LumenSleeping,
                    "NO MATCHING PLAYERS",
                    "No players match that comp, champion, player, or region filter.",
                  )
              }
            _, _ ->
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
                      [
                        view_rows_head(),
                        ..list.map(rows, fn(e) {
                          view_row_card(e, cfg.sort_by, cfg.on_open_player)
                        })
                      ],
                    )
                },
                case total_matching > shown_count {
                  True ->
                    html.div([attribute.class("hg-empty-action-wrap")], [
                      html.button(
                        [
                          // Action button, not a tab: pagination must not read
                          // as a selected view to assistive tech.
                          attribute.class("hg-action-btn"),
                          attribute.attribute(
                            "data-test-id",
                            "ladder-load-more-btn",
                          ),
                          attribute.attribute(
                            "aria-label",
                            "Load more ladder rows ("
                              <> int.to_string(shown_count)
                              <> " of "
                              <> int.to_string(total_matching)
                              <> " shown)",
                          ),
                          event.on_click(cfg.on_load_more),
                        ],
                        [
                          html.text(
                            "LOAD MORE ("
                            <> int.to_string(shown_count)
                            <> " / "
                            <> int.to_string(total_matching)
                            <> ")",
                          ),
                        ],
                      ),
                    ])
                  False -> element.none()
                },
              ])
          },
        ],
      ),
    ],
  )
}

fn view_toolbar(
  cfg: LeaderboardConfig(msg),
  shown: Int,
  total: Int,
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-comps-toolbar hg-ladder-toolbar"),
      attribute.attribute("role", "group"),
      attribute.attribute("aria-label", "Ladder filters"),
    ],
    [
      primitives.text_field(
        primitives.TextField(
          label: "Search ladder by player or champion",
          test_id: "ladder-search-input",
          placeholder: "Search player or champion (e.g. Ahri)",
          value: cfg.search_query,
          on_input: cfg.on_search_input,
        ),
        "hg-ladder-search",
      ),
      primitives.filter_field(
        "REGION",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
          region_btn("ALL", cfg.region, "region-all", cfg.on_select_region),
          ..list.map(domain.platform_regions, fn(reg) {
            region_btn(
              reg,
              cfg.region,
              "region-" <> string.lowercase(reg),
              cfg.on_select_region,
            )
          })
        ]),
      ),
      html.div([attribute.class("hg-ladder-meta")], [
        case cfg.loading && cfg.has_prior_response {
          True -> primitives.refresh_indicator()
          False -> element.none()
        },
        case cfg.response.source {
          "demo" ->
            html.span(
              [
                attribute.class("num hg-low-n-badge"),
                attribute.attribute("data-test-id", "ladder-demo-badge"),
                attribute.attribute(
                  "title",
                  "Placeholder roster: set HEXGLASS_RIOT_KEY for the live ladder",
                ),
              ],
              [html.text("DEMO")],
            )
          _ -> element.none()
        },
        html.span(
          [
            attribute.class("hg-baseline-metric"),
            attribute.attribute("data-test-id", "ladder-count"),
            attribute.attribute("role", "status"),
            attribute.attribute("aria-atomic", "true"),
          ],
          [
            html.span([attribute.class("num")], [
              html.text(case shown == total {
                True -> int.to_string(total)
                False -> int.to_string(shown) <> " / " <> int.to_string(total)
              }),
            ]),
            html.span([attribute.class("hg-muted")], [
              html.text(case total {
                1 -> "PLAYER"
                _ -> "PLAYERS"
              }),
            ]),
          ],
        ),
        // T-154: the ladder is ranked-only (Riot's league data synced here
        // covers the ranked queue), so say so instead of offering other queues.
        html.span(
          [
            attribute.class("num hg-ladder-queue"),
            attribute.attribute("data-test-id", "ladder-queue-chip"),
            attribute.title(
              "Ranked queue only: Double Up and Hyper Roll ladders are not synced",
            ),
          ],
          [html.text("QUEUE · RANKED")],
        ),
      ]),
    ],
  )
}

fn view_podium_card(
  entry: LeaderboardEntry,
  sort_by: LeaderboardSort,
  on_open_player: fn(String, String, String) -> msg,
) -> Element(msg) {
  let main_carry = main_carry_name(entry)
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
  let hero_metric = case sort_by {
    SortByRank -> int.to_string(entry.lp) <> " LP"
  }

  html.button(
    [
      attribute.class(
        rank_cls <> " " <> primitives.low_sample_row_class(entry.games),
      ),
      attribute.attribute(
        "data-test-id",
        "podium-card-"
          <> entry.game_name
          <> "-"
          <> entry.tag_line
          <> "-"
          <> entry.region,
      ),
      event.on_click(on_open_player(
        entry.game_name,
        entry.tag_line,
        normalize_profile_region(entry.region),
      )),
    ],
    [
      html.div([attribute.class("hg-podium-head")], [
        html.span([attribute.class(rank_num_cls)], [
          html.text(int.to_string(entry.rank)),
        ]),
        html.div([attribute.class("hg-podium-name-col")], [
          html.span([attribute.class("hg-podium-name")], [
            html.text(entry.game_name),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text(
              "#" <> entry.tag_line <> " · " <> entry.region <> main_carry,
            ),
          ]),
        ]),
        html.div([attribute.class("hg-podium-hero")], [
          html.span([attribute.class("hg-podium-crest")], [
            glyphs.icon(GlyphRankCrest),
          ]),
          html.span([attribute.class("num hg-podium-lp")], [
            html.text(hero_metric),
          ]),
        ]),
      ]),
      case entry.games, entry.top_units {
        0, [] -> element.none()
        _, _ ->
          html.div([attribute.class("hg-podium-foot")], [
            html.div(
              [attribute.class("hg-ladder-units")],
              list.map(entry.top_units, fn(u) {
                icons.unit_portrait(u.name, "", u.cost, 1)
              }),
            ),
            ledger_summary(entry),
          ])
      },
    ],
  )
}

/// `games` is Riot's ranked total (wins + losses); AVG and TOP 4 come from
/// the local ledger and exist only when `avg_place` is non-zero. Say that in
/// words rather than showing dashes.
fn ledger_summary(entry: LeaderboardEntry) -> Element(msg) {
  let games = kpi_pair("GAMES", int.to_string(entry.games))
  case entry.avg_place == 0.0 {
    True ->
      html.div([attribute.class("hg-podium-kpis")], [
        case entry.games {
          0 -> element.none()
          _ -> games
        },
        html.span([attribute.class("num hg-muted hg-ladder-nogames")], [
          html.text("NO LOCAL STATS"),
        ]),
      ])
    False ->
      html.div([attribute.class("hg-podium-kpis")], [
        kpi_pair("AVG", ledger_avg(entry)),
        kpi_pair("TOP 4", ledger_top4(entry)),
        games,
        primitives.low_n_badge(entry.games),
      ])
  }
}

fn view_row_card(
  entry: LeaderboardEntry,
  sort_by: LeaderboardSort,
  on_open_player: fn(String, String, String) -> msg,
) -> Element(msg) {
  let hero_metric = case sort_by {
    SortByRank -> int.to_string(entry.lp) <> " LP"
  }
  html.button(
    [
      attribute.class(
        "hg-ladder-row-card " <> primitives.low_sample_row_class(entry.games),
      ),
      attribute.attribute(
        "data-test-id",
        "ladder-row-"
          <> entry.game_name
          <> "-"
          <> entry.tag_line
          <> "-"
          <> entry.region,
      ),
      event.on_click(on_open_player(
        entry.game_name,
        entry.tag_line,
        normalize_profile_region(entry.region),
      )),
    ],
    [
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
          html.text(entry.tier_label <> main_carry_name(entry)),
        ]),
      ]),
      html.div(
        [attribute.class("hg-ladder-units")],
        list.map(entry.top_units, fn(u) {
          icons.unit_portrait(u.name, "", u.cost, 1)
        }),
      ),
      html.span([attribute.class("num hg-lp-cell")], [html.text(hero_metric)]),
      // No ledger rows for this player: say so once across the AVG and
      // TOP 4 columns instead of two dashes.
      ..list.append(
        case entry.avg_place == 0.0 {
          True -> [
            html.span(
              [attribute.class("num hg-muted hg-ladder-stat hg-ladder-nostats")],
              [html.text("NO LOCAL STATS")],
            ),
          ]
          False -> [
            row_stat(ledger_avg(entry), "average placement"),
            row_stat(ledger_top4(entry), "top 4 rate"),
          ]
        },
        [
          row_stat(
            case entry.games {
              0 -> "—"
              n -> int.to_string(n)
            },
            "ranked games",
          ),
        ],
      )
    ],
  )
}

// The column header is visual only, so each value carries its label as
// screen-reader text (aria-label is not supported on a plain span).
fn row_stat(value: String, label: String) -> Element(msg) {
  html.span([attribute.class("num hg-ladder-stat")], case value {
    "—" -> [
      html.span([attribute.attribute("aria-hidden", "true")], [html.text("—")]),
      html.span([attribute.class("hg-sr-only")], [html.text("No " <> label)]),
    ]
    v -> [
      html.text(v),
      html.span([attribute.class("hg-sr-only")], [html.text(" " <> label)]),
    ]
  })
}

fn view_rows_head() -> Element(msg) {
  html.div(
    [
      attribute.class("hg-ladder-row-head"),
      attribute.attribute("aria-hidden", "true"),
    ],
    list.map(
      ["#", "", "PLAYER", "MOST PLAYED", "LP", "AVG", "TOP 4", "GAMES"],
      fn(label) { html.span([], [html.text(label)]) },
    ),
  )
}

/// T-121: the player's most-played carry from real ledger rows, if any.
fn main_carry_name(entry: LeaderboardEntry) -> String {
  case entry.top_units {
    [first, ..] -> " · " <> first.name
    [] -> ""
  }
}

/// T-091: avg / top-4 come from our ledger; `avg_place == 0.0` = no games.
fn ledger_avg(entry: LeaderboardEntry) -> String {
  case entry.avg_place == 0.0 {
    True -> "—"
    False -> primitives.format_2dp(entry.avg_place)
  }
}

fn ledger_top4(entry: LeaderboardEntry) -> String {
  case entry.avg_place == 0.0 {
    True -> "—"
    False -> primitives.format_2dp(entry.top4_rate) <> "%"
  }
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
  primitives.choice_button(label, label == active, test_id, on_select(label))
}
