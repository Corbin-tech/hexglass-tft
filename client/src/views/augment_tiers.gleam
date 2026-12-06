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
import ui/icons
import ui/mascot
import ui/primitives

pub type TiersConfig(msg) {
  TiersConfig(
    response: AugmentTiersResponse,
    loading: Bool,
    has_prior_response: Bool,
    error: Option(String),
    error_controls: primitives.ErrorControls(msg),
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
  let refreshing = cfg.loading && cfg.has_prior_response
  let current_rows = case cfg.has_prior_response {
    True -> cfg.response.rows
    False -> []
  }
  let rows =
    current_rows
    |> list.filter(fn(r) {
      string.lowercase(r.rarity) == string.lowercase(cfg.rarity_segment)
    })
  let scope_has_ledger =
    current_rows
    |> list.any(fn(r) { r.offers_n > 0 })

  html.section(
    [
      attribute.class("hg-aug-tiers-wrap"),
      attribute.attribute("data-test-id", "augment-tiers-view"),
    ],
    [
      html.div([attribute.class("hg-comps-toolbar hg-comps-toolbar--4col")], [
        primitives.filter_field(
          "RARITY",
          html.div(
            [
              attribute.class("hg-aug-tiers-seg hg-segmented"),
              attribute.attribute("role", "group"),
              attribute.attribute("aria-label", "Rarity segment"),
            ],
            [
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
            ],
          ),
        ),
        primitives.filter_field(
          "LEDGER",
          html.div(
            [
              attribute.class("hg-aug-tiers-seg hg-segmented"),
              attribute.attribute("role", "group"),
              attribute.attribute("aria-label", "Ledger scope"),
            ],
            [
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
            ],
          ),
        ),
        primitives.filter_field(
          "STAGE",
          html.div(
            [
              attribute.class("hg-aug-tiers-seg hg-segmented"),
              attribute.attribute("role", "group"),
              attribute.attribute("aria-label", "Stage filter"),
            ],
            [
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
            ],
          ),
        ),
        case cfg.has_prior_response {
          True ->
            html.span([attribute.class("num hg-muted hg-aug-tiers-meta")], [
              html.text(
                "PATCH "
                <> cfg.response.patch
                <> " · SCOPE "
                <> cfg.response.scope,
              ),
            ])
          False -> element.none()
        },
      ]),
      case cfg.loading, cfg.has_prior_response {
        True, True -> primitives.refresh_indicator()
        True, False ->
          html.div(
            [attribute.attribute("data-test-id", "augment-tiers-loading")],
            [
              primitives.lumen_empty_state(
                mascot.LumenFocused,
                "LOADING TIER LIST",
                "Reading the augment ledger for this scope and stage...",
              ),
            ],
          )
        False, _ ->
          case cfg.error {
            option.Some(err) ->
              // T-108 pattern: failed fetch gets an alert strip with a RETRY
              // that re-issues the fetch for the current scope/stage.
              primitives.error_strip(
                "Augment tiers failed to load: " <> err,
                cfg.on_select_scope(cfg.scope),
                cfg.error_controls,
              )
            option.None -> element.none()
          }
      },
      case cfg.loading && !cfg.has_prior_response, cfg.error, scope_has_ledger {
        False, option.None, False ->
          // Cold start: no ledger rows in this scope yet. Curated tiers
          // still render below; this banner explains where stats come from.
          // Suppressed while an error strip is showing (no double message).
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "NO LEDGER ROWS IN THIS SCOPE YET",
            "Log picks with Alt+A to build your personal tier list — curated editorial tiers below.",
          )
        _, _, _ -> element.none()
      },
      html.div(
        [
          attribute.classes([
            #("hg-aug-tiers-sections", True),
            #("hg-refreshing", refreshing),
          ]),
          attribute.aria_busy(cfg.loading),
        ],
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
          html.h2([attribute.class("num hg-section-label")], [
            html.text("TIER " <> tier),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text(int.to_string(list.length(tier_rows)) <> " AUGMENTS"),
          ]),
        ]),
        html.div(
          [
            attribute.class("hg-aug-tier-rows"),
            attribute.attribute("role", "table"),
            attribute.attribute("aria-label", "Tier " <> tier <> " augments"),
            attribute.attribute(
              "data-test-id",
              "augment-tier-section-" <> string.lowercase(tier),
            ),
          ],
          [
            html.div(
              [
                attribute.class("num hg-aug-tier-row hg-aug-tier-row--head"),
                attribute.attribute("role", "row"),
              ],
              list.map(
                [
                  #("AUGMENT", ""),
                  #("PICK RATE", "hg-aug-col-pick"),
                  #("AVG", ""),
                  #("VS DECLINED", ""),
                  #("PICKS / OFFERS", ""),
                  #("ACTION", "hg-sr-only"),
                ],
                fn(c) {
                  html.span(
                    [
                      attribute.class(c.1),
                      attribute.attribute("role", "columnheader"),
                    ],
                    [html.text(c.0)],
                  )
                },
              ),
            ),
            ..list.map(tier_rows, fn(row) { tier_row(cfg, row) })
          ],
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
  let #(lb, _hi) = row.pick_rate_wilson
  html.div(
    [
      attribute.class(row_class),
      attribute.attribute("role", "row"),
      attribute.attribute("data-augment-id", row.augment_id),
      attribute.attribute("title", row.note),
    ],
    [
      html.span(
        [
          attribute.class("hg-aug-tier-name"),
          attribute.attribute("role", "cell"),
        ],
        [
          html.text(row.name),
        ],
      ),
      html.span(
        [
          attribute.class("num hg-aug-tier-stat hg-aug-col-pick"),
          attribute.attribute("role", "cell"),
          attribute.attribute("data-test-id", "aug-stat-pick"),
        ],
        case row.offers_n > 0 {
          True -> [
            html.text(primitives.format_2dp(row.pick_rate) <> "%"),
            html.span(
              [
                attribute.class("hg-muted"),
                attribute.title("Wilson lower bound of the pick rate"),
              ],
              [html.text(" LB " <> primitives.format_2dp(lb *. 100.0) <> "%")],
            ),
          ]
          False -> [html.text("—")]
        },
      ),
      html.span(
        [
          attribute.class("num hg-aug-tier-stat"),
          attribute.attribute("role", "cell"),
          attribute.attribute("data-test-id", "aug-stat-avg"),
        ],
        [
          html.text(case row.picks_n > 0 {
            True -> primitives.format_2dp(row.avg_place_picked)
            False -> "—"
          }),
        ],
      ),
      // Shrunk offer-conditional delta (negative = gain), or an honest dash
      // when either side of the picked/declined split has no rows.
      html.span(
        [
          attribute.class("num hg-aug-tier-stat"),
          attribute.attribute("role", "cell"),
          attribute.attribute("data-test-id", "aug-stat-delta"),
        ],
        [
          case row.picks_n > 0 && row.offers_n > row.picks_n {
            True -> primitives.delta_badge(row.shrunk_delta)
            False -> html.text("—")
          },
        ],
      ),
      html.span(
        [
          attribute.class("num hg-aug-tier-stat"),
          attribute.attribute("role", "cell"),
        ],
        [
          html.text(
            int.to_string(row.picks_n) <> "/" <> int.to_string(row.offers_n),
          ),
          // LOW whenever the offer sample is under the 50-row floor — also
          // at n=0, where samples are worst (primitives.low_n_badge).
          primitives.low_n_badge(row.offers_n),
        ],
      ),
      html.span(
        [
          attribute.class("hg-aug-tier-action"),
          attribute.attribute("role", "cell"),
        ],
        [
          primitives.action_button(
            "EXPLORE →",
            primitives.QuietAction,
            "augment-explorer-handoff",
            cfg.on_open_in_explorer(row.augment_id),
          ),
        ],
      ),
    ],
  )
}

fn segmented_tab(label: String, active: Bool, on_click: msg) -> Element(msg) {
  // Shared pivot chip primitive: carries aria-pressed for the active state.
  primitives.pivot_tab(label, active, on_click)
}
