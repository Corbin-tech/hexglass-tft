import api/client.{type CatalogMetadata}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/domain.{
  type CompsResponse, type ExplorerResponse, type LeaderboardEntry,
  type LeaderboardResponse, type MetaComp, type NewsItem, type NewsResponse,
  type PivotDimension, ByItem, ByUnit,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/glyphs
import ui/icons
import ui/mascot
import ui/primitives

/// Flat HUD-style tactical homepage (T-059 / Sitewide Homepage Redesign):
/// compact command header with inline ⌘K search, strict primary/secondary CTA
/// hierarchy, live KPI strip, Top Comps with Set 19 carry portraits, clickable
/// Top Trends, plus live Ladder & Patch Notes snapshots.
/// Zero gradients, zero inline styles, radius <= 4px.
pub type HomeConfig(msg) {
  HomeConfig(
    active_patch: String,
    demo_data: Bool,
    loading: Bool,
    leaderboard_loading: Bool,
    leaderboard_error: Option(String),
    error_controls: primitives.ErrorControls(msg),
    catalog: CatalogMetadata,
    loaded_pivot: PivotDimension,
    response: ExplorerResponse,
    comps_response: CompsResponse,
    leaderboard_response: LeaderboardResponse,
    news_response: NewsResponse,
    on_retry_ladder: msg,
    on_open_comps: msg,
    on_open_explorer: msg,
    on_open_profile: msg,
    on_open_fundamentals: msg,
    on_open_ladder: msg,
    on_open_news: msg,
    on_open_omnibox: msg,
    on_open_comp_guide: fn(MetaComp) -> msg,
    on_explore_trend: fn(String) -> msg,
    on_open_player: fn(String, String, String) -> msg,
  )
}

fn abs_delta(f: Float) -> Float {
  case f <. 0.0 {
    True -> 0.0 -. f
    False -> f
  }
}

pub fn view(cfg: HomeConfig(msg)) -> Element(msg) {
  html.main([attribute.class("hg-main hg-home")], [
    view_hero(cfg),
    view_kpi_strip(cfg),
    view_home_grid(cfg),
    view_snapshot_grid(cfg),
  ])
}

fn view_hero(cfg: HomeConfig(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-hero"),
      attribute.attribute("data-test-id", "home-hero"),
    ],
    [
      html.div([attribute.class("hg-hero-top")], [
        html.span([attribute.class("hg-hero-kicker")], [
          html.span([attribute.class("hg-hero-kicker-dot")], [html.text("■")]),
          html.text(
            "TFT SET 19 · PRISMATIC TOUR · PATCH "
            <> cfg.active_patch
            <> case cfg.demo_data {
              True -> " · DEMO DATA (sample rows until live data syncs)"
              False -> " · LIVE DATA"
            },
          ),
        ]),
        html.div([attribute.class("hg-hero-util-links")], [
          html.button(
            [
              attribute.class("hg-hero-link num"),
              attribute.attribute("data-test-id", "home-cta-set-up-profile"),
              event.on_click(cfg.on_open_profile),
            ],
            [html.text("SET UP PROFILE")],
          ),
          html.span([attribute.class("hg-nav-divider")], []),
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-hero-link hg-tab--glyph num"),
              attribute.attribute("data-test-id", "home-cta-read-fundamentals"),
              event.on_click(cfg.on_open_fundamentals),
            ],
            [glyphs.icon(glyphs.GlyphFundamentals), html.text("FIELD MANUAL")],
          ),
        ]),
      ]),
      html.div([attribute.class("hg-hero-main")], [
        html.div([attribute.class("hg-hero-brand-col")], [
          html.div([attribute.class("hg-hero-lockup")], [
            html.span([attribute.class("hg-hero-wordmark num")], [
              html.span([attribute.class("hg-hero-word-hex")], [
                html.text("HEX"),
              ]),
              html.span([attribute.class("hg-hero-word-glass")], [
                html.text("GLASS"),
              ]),
            ]),
            html.span([attribute.class("hg-hero-mascot")], [
              mascot.lumen_companion(mascot.LumenObservant),
            ]),
          ]),
          html.h1([attribute.class("hg-hero-tagline")], [
            html.text(
              "Compare TFT comps and items. See what worked in your matches.",
            ),
          ]),
        ]),
        html.div([attribute.class("hg-hero-ctas")], [
          hero_cta(
            "hg-hero-cta hg-hero-cta--primary",
            "browse-comps",
            "BROWSE COMPS",
            cfg.on_open_comps,
          ),
          hero_cta(
            "hg-hero-cta",
            "open-explorer",
            "OPEN EXPLORER",
            cfg.on_open_explorer,
          ),
        ]),
      ]),
      html.button(
        [
          attribute.class("hg-hero-search"),
          attribute.attribute("data-test-id", "home-search-trigger"),
          event.on_click(cfg.on_open_omnibox),
        ],
        [
          html.span([attribute.class("hg-hero-search-left")], [
            glyphs.icon(glyphs.GlyphSearch),
            html.span([], [
              html.text(
                "Search Set 19 champions, meta comps, or Challenger players...",
              ),
            ]),
          ]),
          primitives.kbd_hint("⌘K"),
        ],
      ),
      html.span([attribute.class("hg-trust-line num")], [
        html.text(
          "RIOT-API COMPLIANT · ZERO MEMORY READS · NO OVERWOLF · UPDATED EVERY PATCH",
        ),
      ]),
    ],
  )
}

fn hero_cta(
  cls: String,
  test_id: String,
  label: String,
  msg: msg,
) -> Element(msg) {
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", "home-cta-" <> test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}

fn view_kpi_strip(cfg: HomeConfig(msg)) -> Element(msg) {
  let comps_indexed = list.length(cfg.comps_response.comps)
  let hydrating = cfg.loading && cfg.response.baseline_games == 0
  let empty_cohort = cfg.response.baseline_games == 0
  html.section(
    [
      attribute.class("hg-kpi-strip"),
      attribute.attribute("aria-label", "Match statistics summary"),
      attribute.attribute("data-test-id", "home-kpi-strip"),
    ],
    case hydrating {
      True -> [
        kpi_tile("GAMES TRACKED", "—"),
        kpi_tile("BASELINE AVG PLACE", "—"),
        kpi_tile("BASELINE TOP 4", "—"),
        kpi_tile("COMPS INDEXED", "—"),
      ]
      False -> [
        kpi_tile("GAMES TRACKED", int.to_string(cfg.response.baseline_games)),
        kpi_tile("BASELINE AVG PLACE", case empty_cohort {
          True -> "—"
          False -> primitives.format_2dp(cfg.response.baseline_avg_place)
        }),
        kpi_tile("BASELINE TOP 4", case empty_cohort {
          True -> "—"
          False -> primitives.format_2dp(cfg.response.baseline_top4_rate) <> "%"
        }),
        kpi_tile("COMPS INDEXED", int.to_string(comps_indexed)),
      ]
    },
  )
}

fn kpi_tile(label: String, value: String) -> Element(msg) {
  html.div([attribute.class("hg-kpi-tile")], [
    html.span([attribute.class("hg-kpi-label")], [html.text(label)]),
    html.span([attribute.class("hg-kpi-value num")], [html.text(value)]),
  ])
}

fn view_home_grid(cfg: HomeConfig(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-home-grid"),
      attribute.attribute("aria-label", "Top comps and match trends"),
    ],
    [
      view_top_comps_card(cfg),
      view_trending_card(cfg),
    ],
  )
}

fn view_snapshot_grid(cfg: HomeConfig(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-home-grid"),
      attribute.attribute("aria-label", "Ladder and patch notes snapshots"),
    ],
    [
      view_ladder_snapshot_card(cfg),
      view_news_snapshot_card(cfg),
    ],
  )
}

fn view_top_comps_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let top_comps = list.take(cfg.comps_response.comps, 4)
  html.div(
    [
      attribute.class("hg-home-card"),
      attribute.attribute("data-test-id", "home-comps-card"),
    ],
    [
      html.div([attribute.class("hg-home-card-head")], [
        glyphs.icon(glyphs.GlyphComps),
        html.h2([attribute.class("hg-home-card-title")], [
          html.text("TOP COMPS · PATCH " <> cfg.active_patch),
        ]),
        html.button(
          [
            attribute.class("hg-home-card-more"),
            event.on_click(cfg.on_open_comps),
          ],
          [html.text("VIEW ALL")],
        ),
      ]),
      case top_comps {
        [] ->
          html.p([attribute.class("hg-home-empty")], [
            html.text("No comps indexed yet — Lumen is listening."),
          ])
        comps ->
          html.div(
            [attribute.class("hg-home-comp-list")],
            list.map(comps, fn(comp) {
              home_comp_row(comp, cfg.on_open_comp_guide)
            }),
          )
      },
    ],
  )
}

fn home_comp_row(comp: MetaComp, on_open: fn(MetaComp) -> msg) -> Element(msg) {
  let carry_portrait = case
    list.find(comp.units, fn(u) {
      string.lowercase(u.unit_id) == string.lowercase(comp.primary_carry_id)
    })
  {
    Ok(u) -> icons.unit_portrait(u.display_name, u.icon_path, u.cost, 1)
    Error(_) ->
      case comp.units {
        [first, ..] ->
          icons.unit_portrait(
            first.display_name,
            first.icon_path,
            first.cost,
            1,
          )
        [] -> element.none()
      }
  }
  html.button(
    [
      attribute.class(
        "hg-home-comp-row " <> primitives.low_sample_row_class(comp.sample_size),
      ),
      attribute.attribute("data-test-id", "home-comp-" <> comp.comp_id),
      event.on_click(on_open(comp)),
    ],
    [
      icons.tier_badge(comp.tier),
      html.span([attribute.class("hg-home-unit-thumb")], [carry_portrait]),
      html.span([attribute.class("hg-home-comp-name")], [html.text(comp.name)]),
      html.span([attribute.class("hg-home-comp-stats")], [
        html.span([attribute.class("num")], [
          html.text("AVG " <> primitives.format_2dp(comp.avg_place)),
        ]),
        html.span([attribute.class("num")], [
          html.text("TOP4 " <> primitives.format_2dp(comp.top4_rate) <> "%"),
        ]),
        html.span([attribute.class("num")], [
          html.text("N " <> int.to_string(comp.sample_size)),
        ]),
        primitives.low_n_badge(comp.sample_size),
      ]),
    ],
  )
}

fn view_trending_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let trending =
    cfg.response.rows
    // T-094: rank by shrunk delta with a sample floor, so 1-game noise never
    // leads the card.
    |> list.filter(fn(r) { r.sample_size >= 5 })
    |> list.sort(fn(a, b) {
      let base = cfg.response.baseline_avg_place
      float.compare(
        abs_delta(b.shrunk_place -. base),
        abs_delta(a.shrunk_place -. base),
      )
    })
    |> list.take(4)
  html.div(
    [
      attribute.class("hg-home-card"),
      attribute.attribute("data-test-id", "home-trends-card"),
    ],
    [
      html.div([attribute.class("hg-home-card-head")], [
        glyphs.icon(glyphs.GlyphExplorer),
        html.h2([attribute.class("hg-home-card-title")], [
          html.text("TOP TRENDS · LARGEST DELTAS"),
        ]),
        html.button(
          [
            attribute.class("hg-home-card-more"),
            event.on_click(cfg.on_open_explorer),
          ],
          [html.text("EXPLORE")],
        ),
      ]),
      case trending {
        [] ->
          html.p([attribute.class("hg-home-empty")], [
            html.text("No match data to show yet."),
          ])
        rows ->
          html.div(
            [attribute.class("hg-home-comp-list")],
            list.map(rows, fn(row) {
              let unit_cost = case
                list.find(cfg.catalog.units, fn(u) {
                  string.lowercase(u.api_name)
                  == string.lowercase(row.entity_id)
                })
              {
                Ok(u) -> u.cost
                Error(_) -> 0
              }
              let thumb = case cfg.loaded_pivot {
                ByUnit ->
                  html.span([attribute.class("hg-home-unit-thumb")], [
                    icons.unit_portrait(row.display_name, "", unit_cost, 1),
                  ])
                ByItem -> icons.item_icon(row.display_name, "")
                _ -> element.none()
              }
              html.button(
                [
                  attribute.class(
                    "hg-home-comp-row hg-home-trend-row "
                    <> primitives.low_sample_row_class(row.sample_size),
                  ),
                  attribute.attribute(
                    "data-test-id",
                    "home-trend-" <> row.entity_id,
                  ),
                  event.on_click(cfg.on_explore_trend(row.entity_id)),
                ],
                [
                  thumb,
                  html.span([attribute.class("hg-home-comp-name")], [
                    html.text(row.display_name),
                  ]),
                  primitives.delta_badge(row.delta),
                  html.span([attribute.class("num hg-home-trend-n")], [
                    html.text("N " <> int.to_string(row.sample_size)),
                  ]),
                  primitives.low_n_badge(row.sample_size),
                ],
              )
            }),
          )
      },
    ],
  )
}

fn view_ladder_snapshot_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let leaders = list.take(cfg.leaderboard_response.entries, 3)
  html.div(
    [
      attribute.class("hg-home-card"),
      attribute.attribute("data-test-id", "home-ladder-card"),
    ],
    [
      html.div([attribute.class("hg-home-card-head")], [
        glyphs.icon(glyphs.GlyphLadder),
        html.h2([attribute.class("hg-home-card-title")], [
          html.text("CHALLENGER LADDER · TOP 3"),
        ]),
        html.button(
          [
            attribute.class("hg-home-card-more"),
            event.on_click(cfg.on_open_ladder),
          ],
          [html.text("VIEW LADDER")],
        ),
      ]),
      case cfg.leaderboard_error, cfg.leaderboard_loading, leaders {
        Some(err), _, [] ->
          primitives.error_strip(err, cfg.on_retry_ladder, cfg.error_controls)
        None, True, [] ->
          html.p([attribute.class("hg-home-empty")], [
            html.text("Loading regional Challenger standings..."),
          ])
        None, False, [] ->
          html.p(
            [
              attribute.class("hg-home-empty"),
              attribute.attribute("data-test-id", "home-ladder-empty"),
            ],
            [
              html.text(
                "No Challenger standings yet for "
                <> cfg.leaderboard_response.region
                <> ".",
              ),
            ],
          )
        _, _, rows ->
          html.div(
            [attribute.class("hg-home-comp-list")],
            list.map(rows, fn(e) { home_ladder_row(e, cfg.on_open_player) }),
          )
      },
    ],
  )
}

fn home_ladder_row(
  e: LeaderboardEntry,
  on_open: fn(String, String, String) -> msg,
) -> Element(msg) {
  let unit_thumb = case e.top_units {
    [first, ..] ->
      html.span([attribute.class("hg-home-unit-thumb")], [
        icons.unit_portrait(first.name, "", first.cost, 1),
      ])
    [] -> element.none()
  }
  html.button(
    [
      attribute.class("hg-home-comp-row"),
      attribute.attribute(
        "data-test-id",
        "home-ladder-rank-" <> int.to_string(e.rank),
      ),
      event.on_click(on_open(e.game_name, e.tag_line, e.region)),
    ],
    [
      html.span([attribute.class("num hg-rank-pill")], [
        html.text("#" <> int.to_string(e.rank)),
      ]),
      html.span([attribute.class("num hg-region-tag")], [html.text(e.region)]),
      html.span([attribute.class("hg-home-comp-name")], [
        html.text(e.game_name),
      ]),
      unit_thumb,
      html.span([attribute.class("hg-home-comp-stats")], [
        html.span([attribute.class("num hg-lp-cell")], [
          html.text(int.to_string(e.lp) <> " LP"),
        ]),
        html.span([attribute.class("num")], [
          html.text(case e.avg_place == 0.0 {
            True -> "AVG —"
            False -> "AVG " <> primitives.format_2dp(e.avg_place)
          }),
        ]),
      ]),
    ],
  )
}

fn view_news_snapshot_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let items = list.take(cfg.news_response.items, 3)
  html.div(
    [
      attribute.class("hg-home-card"),
      attribute.attribute("data-test-id", "home-news-card"),
    ],
    [
      html.div([attribute.class("hg-home-card-head")], [
        glyphs.icon(glyphs.GlyphNews),
        html.h2([attribute.class("hg-home-card-title")], [
          html.text("PATCH & META NOTES · SET 19"),
        ]),
        html.button(
          [
            attribute.class("hg-home-card-more"),
            event.on_click(cfg.on_open_news),
          ],
          [html.text("ALL NEWS")],
        ),
      ]),
      case items {
        [] ->
          html.p([attribute.class("hg-home-empty")], [
            html.text("No patch updates loaded yet."),
          ])
        rows ->
          html.div(
            [attribute.class("hg-home-comp-list")],
            list.map(rows, fn(item) { home_news_row(item, cfg.on_open_news) }),
          )
      },
    ],
  )
}

fn home_news_row(item: NewsItem, on_open: msg) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-home-comp-row"),
      attribute.attribute("data-test-id", "home-news-" <> item.id),
      event.on_click(on_open),
    ],
    [
      html.span([attribute.class("num hg-news-cat")], [
        html.text(item.category),
      ]),
      html.span([attribute.class("hg-home-comp-name")], [html.text(item.title)]),
      html.span([attribute.class("num hg-muted")], [html.text(item.date_label)]),
    ],
  )
}
