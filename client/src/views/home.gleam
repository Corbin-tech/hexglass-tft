import gleam/float
import gleam/int
import gleam/list
import hexglass/domain.{type CompsResponse, type ExplorerResponse, type MetaComp}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/glyphs
import ui/icons
import ui/mascot
import ui/primitives

/// Flat HUD-style landing hero (T-059): kicker, two-tone wordmark, CTA row,
/// trust line, live KPI strip, top comps and trending rows. Zero gradients,
/// zero inline styles, radius <= 4px, tabular numerals everywhere.
pub type HomeConfig(msg) {
  HomeConfig(
    active_patch: String,
    loading: Bool,
    response: ExplorerResponse,
    comps_response: CompsResponse,
    on_open_comps: msg,
    on_open_explorer: msg,
    on_open_profile: msg,
    on_open_comp_guide: fn(MetaComp) -> msg,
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
  ])
}

fn view_hero(cfg: HomeConfig(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-hero"),
      attribute.attribute("data-test-id", "home-hero"),
    ],
    [
      html.span([attribute.class("hg-hero-kicker")], [
        html.span([attribute.class("hg-hero-kicker-dot")], [html.text("■")]),
        html.text(
          "TFT SET 19 · PRISMATIC TOUR · PATCH "
          <> cfg.active_patch
          <> " · TELEMETRY LIVE",
        ),
      ]),
      html.div([attribute.class("hg-hero-lockup")], [
        html.span([attribute.class("hg-hero-wordmark num")], [
          html.span([attribute.class("hg-hero-word-hex")], [html.text("HEX")]),
          html.span([attribute.class("hg-hero-word-glass")], [
            html.text("GLASS"),
          ]),
        ]),
        html.span([attribute.class("hg-hero-mascot")], [
          mascot.lumen_companion(mascot.LumenObservant),
        ]),
      ]),
      html.h1([attribute.class("hg-hero-tagline")], [
        html.text("Precision TFT telemetry, zero bloat."),
      ]),
      html.p([attribute.class("hg-hero-sub")], [
        html.text(
          "Comps, augments, items and post-game review — Bayesian-shrunk honest stats, served as a flat tactical HUD. Reads only official Riot APIs; never your game memory.",
        ),
      ]),
      html.div([attribute.class("hg-hero-ctas")], [
        hero_cta(
          "hg-hero-cta--primary",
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
        hero_cta(
          "hg-hero-cta",
          "set-up-profile",
          "SET UP PROFILE",
          cfg.on_open_profile,
        ),
      ]),
      html.span([attribute.class("hg-trust-line num")], [
        html.text(
          "RIOT-API COMPLIANT · NO MEMORY READS · NO OVERWOLF · UPDATED EVERY PATCH",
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
      attribute.class("hg-hero-cta " <> cls),
      attribute.attribute("data-test-id", "home-cta-" <> test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}

fn view_kpi_strip(cfg: HomeConfig(msg)) -> Element(msg) {
  let comps_indexed = list.length(cfg.comps_response.comps)
  let hydrating = cfg.loading && cfg.response.baseline_games == 0
  html.section(
    [
      attribute.class("hg-kpi-strip"),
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
        kpi_tile(
          "BASELINE AVG PLACE",
          primitives.format_2dp(cfg.response.baseline_avg_place),
        ),
        kpi_tile(
          "BASELINE TOP 4",
          primitives.format_2dp(cfg.response.baseline_top4_rate) <> "%",
        ),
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
  html.section([attribute.class("hg-home-grid")], [
    view_top_comps_card(cfg),
    view_trending_card(cfg),
  ])
}

fn view_top_comps_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let top_comps = list.take(cfg.comps_response.comps, 3)
  html.div([attribute.class("hg-home-card")], [
    html.div([attribute.class("hg-home-card-head")], [
      glyphs.icon(glyphs.GlyphComps),
      html.span([attribute.class("hg-home-card-title")], [
        html.text("TOP COMPS · SET 19"),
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
  ])
}

fn home_comp_row(comp: MetaComp, on_open: fn(MetaComp) -> msg) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-home-comp-row"),
      attribute.attribute("data-test-id", "home-comp-" <> comp.comp_id),
      event.on_click(on_open(comp)),
    ],
    [
      icons.tier_badge(comp.tier),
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
      ]),
    ],
  )
}

fn view_trending_card(cfg: HomeConfig(msg)) -> Element(msg) {
  let trending =
    cfg.response.rows
    |> list.sort(fn(a, b) {
      float.compare(abs_delta(b.delta), abs_delta(a.delta))
    })
    |> list.take(4)
  html.div([attribute.class("hg-home-card")], [
    html.div([attribute.class("hg-home-card-head")], [
      glyphs.icon(glyphs.GlyphExplorer),
      html.span([attribute.class("hg-home-card-title")], [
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
          html.text("No telemetry loaded yet — Lumen is listening."),
        ])
      rows ->
        html.div(
          [attribute.class("hg-home-comp-list")],
          list.map(rows, fn(row) {
            html.div(
              [
                attribute.class("hg-home-comp-row hg-home-trend-row"),
                attribute.attribute(
                  "data-test-id",
                  "home-trend-" <> row.entity_id,
                ),
              ],
              [
                html.span([attribute.class("hg-home-comp-name")], [
                  html.text(row.display_name),
                ]),
                primitives.delta_badge(row.delta),
                html.span([attribute.class("num hg-home-trend-n")], [
                  html.text("N " <> int.to_string(row.sample_size)),
                ]),
              ],
            )
          }),
        )
    },
  ])
}
