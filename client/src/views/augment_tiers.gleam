import gleam/int
import gleam/list
import gleam/option.{type Option}
import gleam/string
import hexglass/domain.{
  type AugmentTierStats, type AugmentTiersResponse, type DataScope, GroupSynced,
  LocalPersonal,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot
import ui/primitives

pub type TiersConfig(msg) {
  TiersConfig(
    response: AugmentTiersResponse,
    loading: Bool,
    error: Option(String),
    rarity_segment: String,
    stage_filter: String,
    scope: DataScope,
    on_select_rarity: fn(String) -> msg,
    on_select_stage: fn(String) -> msg,
    on_select_scope: fn(DataScope) -> msg,
    on_open_in_explorer: fn(String) -> msg,
  )
}

/// T-081 ledger-driven augment tier list. Curated editorial order stays the
/// default; ledger stats overlay honestly (pick-rate-given-offered with a
/// Wilson lower bound, offer-conditional placement delta). Reference page
/// only — the in-game popup stays curated + own-history (Riot TOS).
pub fn view(cfg: TiersConfig(msg)) -> Element(msg) {
  let rows =
    cfg.response.rows
    |> list.filter(fn(r) {
      string.lowercase(r.rarity) == string.lowercase(cfg.rarity_segment)
    })
  let scope_has_ledger =
    cfg.response.rows
    |> list.any(fn(r) { r.offers_n > 0 })

  html.section(
    [
      attribute.class("hg-aug-tiers-wrap"),
      attribute.attribute("data-test-id", "augment-tiers-view"),
    ],
    [
      html.div([attribute.class("hg-comps-toolbar hg-comps-toolbar--4col")], [
        html.div([attribute.class("hg-aug-tiers-seg")], [
          segmented_tab(
            "SILVER",
            string.lowercase(cfg.rarity_segment) == "silver",
            cfg.on_select_rarity("silver"),
          ),
          segmented_tab(
            "GOLD",
            string.lowercase(cfg.rarity_segment) == "gold",
            cfg.on_select_rarity("gold"),
          ),
          segmented_tab(
            "PRISMATIC",
            string.lowercase(cfg.rarity_segment) == "prismatic",
            cfg.on_select_rarity("prismatic"),
          ),
        ]),
        html.div([attribute.class("hg-aug-tiers-seg")], [
          segmented_tab(
            "PERSONAL",
            cfg.scope == LocalPersonal,
            cfg.on_select_scope(LocalPersonal),
          ),
          segmented_tab(
            "GROUP",
            cfg.scope == GroupSynced,
            cfg.on_select_scope(GroupSynced),
          ),
        ]),
        html.div([attribute.class("hg-aug-tiers-seg")], [
          segmented_tab(
            "ALL",
            cfg.stage_filter == "all",
            cfg.on_select_stage("all"),
          ),
          segmented_tab(
            "2-1",
            cfg.stage_filter == "2-1",
            cfg.on_select_stage("2-1"),
          ),
          segmented_tab(
            "3-2",
            cfg.stage_filter == "3-2",
            cfg.on_select_stage("3-2"),
          ),
          segmented_tab(
            "4-2",
            cfg.stage_filter == "4-2",
            cfg.on_select_stage("4-2"),
          ),
        ]),
        html.span([attribute.class("num hg-patch-badge")], [
          html.text(
            "PATCH " <> cfg.response.patch <> " · SCOPE " <> cfg.response.scope,
          ),
        ]),
      ]),
      case cfg.loading {
        True ->
          html.div(
            [
              attribute.class("hg-muted num"),
              attribute.attribute("data-test-id", "augment-tiers-loading"),
            ],
            [html.text("LOADING TIER LIST…")],
          )
        False ->
          case cfg.error {
            option.Some(err) ->
              html.div([attribute.class("hg-error-note")], [
                html.text("Augment tiers failed to load: " <> err),
              ])
            option.None -> element.none()
          }
      },
      case cfg.loading, scope_has_ledger {
        False, False ->
          // Cold start: no ledger rows in this scope yet. Curated tiers
          // still render below; this banner explains where stats come from.
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "NO LEDGER ROWS IN THIS SCOPE YET",
            "Log picks with Alt+A to build your personal tier list — curated editorial tiers below.",
          )
        _, _ -> element.none()
      },
      html.div(
        [attribute.class("hg-aug-tiers-sections")],
        list.flat_map(["S", "A", "B", "C"], fn(tier) {
          tier_section(cfg, rows, tier)
        }),
      ),
    ],
  )
}

fn tier_section(
  cfg: TiersConfig(msg),
  rows: List(AugmentTierStats),
  tier: String,
) -> List(Element(msg)) {
  let tier_rows =
    rows
    |> list.filter(fn(r) { string.uppercase(r.curated_tier) == tier })
  case tier_rows {
    [] -> []
    _ -> [
      html.div([attribute.class("hg-aug-tier-section")], [
        html.div([attribute.class("hg-aug-tier-head")], [
          icons.grade_crest(tier),
          html.span([attribute.class("num hg-section-label")], [
            html.text("TIER " <> tier),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text(int.to_string(list.length(tier_rows)) <> " AUGMENTS"),
          ]),
        ]),
        html.div(
          [
            attribute.class("hg-aug-tier-rows"),
            attribute.attribute(
              "data-test-id",
              "augment-tier-section-" <> string.lowercase(tier),
            ),
          ],
          list.map(tier_rows, fn(row) { tier_row(cfg, row) }),
        ),
      ]),
    ]
  }
}

fn tier_row(cfg: TiersConfig(msg), row: AugmentTierStats) -> Element(msg) {
  let row_class = case row.is_low_sample {
    True -> "hg-aug-tier-row hg-row--low-sample"
    False -> "hg-aug-tier-row"
  }
  let badge_tier = case string.lowercase(row.rarity) {
    "gold" -> icons.GoldBadge
    "prismatic" -> icons.PrismaticBadge
    _ -> icons.SilverBadge
  }
  let #(lb, _hi) = row.pick_rate_wilson
  html.div(
    [
      attribute.class(row_class),
      attribute.attribute("data-augment-id", row.augment_id),
      attribute.attribute("title", row.note),
    ],
    [
      icons.augment_badge(row.name, "", badge_tier),
      html.span([attribute.class("hg-aug-tier-name")], [
        html.text(row.name),
      ]),
      html.div([attribute.class("hg-aug-tier-stats")], [
        stat_cell(
          "PICK%",
          case row.offers_n > 0 {
            True ->
              primitives.format_2dp(row.pick_rate)
              <> "% · LB "
              <> primitives.format_2dp(lb *. 100.0)
              <> "%"
            False -> "—"
          },
          "pick",
        ),
        stat_cell(
          "AVG",
          case row.picks_n > 0 {
            True -> primitives.format_2dp(row.avg_place_picked)
            False -> "—"
          },
          "avg",
        ),
        stat_cell(
          "Δ VS DECLINED",
          case row.picks_n > 0 && row.offers_n > row.picks_n {
            True -> primitives.format_2dp(row.offer_conditional_delta)
            False -> "—"
          },
          "delta",
        ),
        html.span([attribute.class("hg-aug-tier-stat")], [
          html.span([attribute.class("num hg-muted")], [html.text("n ")]),
          html.span([attribute.class("num")], [
            html.text(
              int.to_string(row.picks_n) <> "/" <> int.to_string(row.offers_n),
            ),
          ]),
          case row.is_low_sample && row.offers_n > 0 {
            True ->
              html.span([attribute.class("hg-low-n-badge num")], [
                html.text("LOW"),
              ])
            False -> element.none()
          },
        ]),
      ]),
      html.button(
        [
          attribute.class("hg-tab"),
          attribute.attribute("data-test-id", "augment-explorer-handoff"),
          event.on_click(cfg.on_open_in_explorer(row.augment_id)),
        ],
        [html.text("OPEN IN EXPLORER")],
      ),
    ],
  )
}

fn stat_cell(label: String, value: String, test_id: String) -> Element(msg) {
  html.span([attribute.class("hg-aug-tier-stat")], [
    html.span([attribute.class("num hg-muted")], [html.text(label <> " ")]),
    html.span(
      [
        attribute.class("num"),
        attribute.attribute("data-test-id", "aug-stat-" <> test_id),
      ],
      [html.text(value)],
    ),
  ])
}

fn segmented_tab(label: String, active: Bool, on_click: msg) -> Element(msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button([attribute.class(cls), event.on_click(on_click)], [
    html.text(label),
  ])
}
