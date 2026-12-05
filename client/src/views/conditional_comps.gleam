import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import hexglass/domain.{
  type ConditionKind, type ConditionalComp, type ConditionalCompsResponse,
  type DataScope, ArtifactDependent, GroupSynced, HeroAugmentDependent,
  LocalPersonal, PublicRiotApi, SpatDependent, TraitAugmentDependent,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenFocused, LumenSleeping}
import ui/primitives

pub type ConditionalConfig(msg) {
  ConditionalConfig(
    scope: DataScope,
    response: ConditionalCompsResponse,
    kind_filter: Option(ConditionKind),
    loading: Bool,
    has_prior_response: Bool,
    error: Option(String),
    error_controls: primitives.ErrorControls(msg),
    on_select_scope: fn(DataScope) -> msg,
    on_select_kind: fn(Option(ConditionKind)) -> msg,
    on_open_in_explorer: fn(ConditionalComp) -> msg,
  )
}

pub fn view(cfg: ConditionalConfig(msg)) -> Element(msg) {
  let visible = case cfg.has_prior_response, cfg.kind_filter {
    False, _ -> []
    True, None -> cfg.response.comps
    True, Some(target) ->
      list.filter(cfg.response.comps, fn(c) { c.condition_kind == target })
  }

  // A failed fetch must never fall through to the "no matches" empty state:
  // that would claim the absence of data the request never delivered. The
  // strip's retry re-issues the fetch for the current scope (same path the
  // scope chips use), so it also clears the error on success.
  let error_strip = case cfg.error {
    Some(err) -> [
      primitives.error_strip(
        err,
        cfg.on_select_scope(cfg.scope),
        cfg.error_controls,
      ),
    ]
    None -> []
  }

  let body = case cfg.loading && !cfg.has_prior_response, visible {
    True, _ -> [
      primitives.lumen_empty_state(
        LumenFocused,
        "SCANNING OFF-META TRIGGERS",
        "Evaluating artifact, emblem, and augment lines...",
      ),
    ]
    False, [] ->
      case cfg.error {
        // The error strip above carries the failure; a "no matches" claim
        // here would be a guess about data we never received.
        Some(_) -> []
        None -> [
          primitives.lumen_empty_state(
            LumenSleeping,
            "NO CONDITIONAL LINES",
            "No off-meta comps match this trigger or scope. Try ALL triggers or Public Riot.",
          ),
        ]
      }
    _, comps -> [
      html.div(
        [
          attribute.classes([
            #("hg-comps-list", True),
            #("hg-refreshing", cfg.loading),
          ]),
          attribute.aria_busy(cfg.loading),
        ],
        list.map(comps, fn(c) { view_card(c, cfg) }),
      ),
    ]
  }

  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "conditional-comps-view"),
    ],
    [view_toolbar(cfg), ..list.append(error_strip, body)],
  )
}

fn view_toolbar(cfg: ConditionalConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-comps-toolbar")], [
    case cfg.loading && cfg.has_prior_response {
      True -> primitives.refresh_indicator()
      False -> element.none()
    },
    html.div([attribute.class("hg-scope-group hg-segmented")], [
      kind_btn("ALL", None, cfg.kind_filter, "cond-all", cfg.on_select_kind),
      kind_btn(
        "ARTIFACT",
        Some(ArtifactDependent),
        cfg.kind_filter,
        "cond-artifact",
        cfg.on_select_kind,
      ),
      kind_btn(
        "SPAT / EMBLEM",
        Some(SpatDependent),
        cfg.kind_filter,
        "cond-spat",
        cfg.on_select_kind,
      ),
      kind_btn(
        "HERO AUGMENT",
        Some(HeroAugmentDependent),
        cfg.kind_filter,
        "cond-hero",
        cfg.on_select_kind,
      ),
      kind_btn(
        "TRAIT AUGMENT",
        Some(TraitAugmentDependent),
        cfg.kind_filter,
        "cond-trait",
        cfg.on_select_kind,
      ),
    ]),
    html.div([attribute.class("hg-scope-group hg-segmented")], [
      scope_btn(
        "PUBLIC RIOT",
        PublicRiotApi,
        cfg.scope,
        "cond-scope-public",
        cfg.on_select_scope,
      ),
      scope_btn(
        "LOCAL",
        LocalPersonal,
        cfg.scope,
        "cond-scope-local",
        cfg.on_select_scope,
      ),
      scope_btn(
        "GROUP",
        GroupSynced,
        cfg.scope,
        "cond-scope-group",
        cfg.on_select_scope,
      ),
    ]),
  ])
}

fn view_card(
  comp: ConditionalComp,
  cfg: ConditionalConfig(msg),
) -> Element(msg) {
  let bis_preview = case comp.condition_kind {
    ArtifactDependent | SpatDependent -> [
      #(comp.trigger_entity_id, ""),
      ..list.map(comp.paired_bis_items, fn(i) { #(i, "") })
    ]
    _ -> list.map(comp.paired_bis_items, fn(i) { #(i, "") })
  }
  let has_details = comp.early_holders != [] || comp.play_tips != []
  html.article(
    [
      // Same card-as-row sample honesty as comps.gleam (hard invariant #4).
      attribute.class(
        "hg-comp-card " <> primitives.low_sample_row_class(comp.sample_size),
      ),
      attribute.attribute("data-test-id", "cond-card-" <> comp.comp_id),
    ],
    [
      html.div([attribute.class("hg-cond-row hg-card-stack")], [
        html.div([attribute.class("hg-comp-identity")], [
          html.div([attribute.class("hg-comp-unit-col")], [
            icons.unit_portrait(comp.carry_name, "", comp.carry_cost, 2),
            case bis_preview {
              [] -> element.none()
              items -> icons.bis_item_strip(items)
            },
          ]),
          html.div([attribute.class("hg-comp-title-block")], [
            html.div([attribute.class("hg-cond-title-line")], [
              // h2: each conditional card is a peer section of the list view.
              html.h2([attribute.class("hg-comp-name")], [
                html.text(comp.name),
              ]),
              html.span([attribute.class("num hg-cond-badge")], [
                html.text(domain.condition_kind_label(comp.condition_kind)),
              ]),
            ]),
            html.div([attribute.class("hg-cond-trigger")], [
              html.span([attribute.class("num hg-muted")], [
                html.text("TRIGGER: " <> comp.trigger_label),
              ]),
            ]),
            html.div([attribute.class("hg-cond-note")], [html.text(comp.note)]),
          ]),
        ]),
        // T-120: n = 0 means no measured games; show the comp as editorial.
        case comp.sample_size {
          0 ->
            html.div([attribute.class("hg-comp-stats")], [
              html.span(
                [
                  attribute.class("num hg-cond-badge"),
                  attribute.attribute(
                    "data-test-id",
                    "cond-editorial-" <> comp.comp_id,
                  ),
                  attribute.attribute(
                    "title",
                    "Editorial pick: no measured games yet",
                  ),
                ],
                [html.text("EDITORIAL")],
              ),
              stat_pair("AVG", "—"),
              stat_pair("TOP4", "—"),
              sample_stat_pair(0),
            ])
          _ ->
            html.div([attribute.class("hg-comp-stats")], [
              stat_pair("AVG", primitives.format_2dp(comp.avg_place)),
              html.div([attribute.class("hg-comp-stat")], [
                html.span([attribute.class("hg-muted")], [html.text("DELTA")]),
                primitives.delta_badge(comp.delta),
              ]),
              stat_pair("TOP4", primitives.format_2dp(comp.top4_rate) <> "%"),
              stat_pair("WIN", primitives.format_2dp(comp.win_rate) <> "%"),
              stat_pair("PLAY", primitives.format_2dp(comp.play_rate) <> "%"),
              sample_stat_pair(comp.sample_size),
            ])
        },
        html.div([attribute.class("hg-comp-actions")], [
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute(
                "data-test-id",
                "cond-explore-" <> comp.comp_id,
              ),
              event.on_click(cfg.on_open_in_explorer(comp)),
            ],
            [html.text("EXPLORE")],
          ),
        ]),
      ]),
      case has_details {
        False -> element.none()
        True ->
          html.div([attribute.class("hg-cond-details")], [
            case comp.early_holders {
              [] -> element.none()
              holders ->
                html.div(
                  [
                    attribute.class("hg-force-chips"),
                    attribute.attribute(
                      "data-test-id",
                      "cond-holders-" <> comp.comp_id,
                    ),
                  ],
                  [
                    html.span([attribute.class("num hg-muted")], [
                      html.text("EARLY HOLDERS:"),
                    ]),
                    ..list.map(holders, fn(h) {
                      html.span([attribute.class("num hg-force-chip")], [
                        html.text(h),
                      ])
                    })
                  ],
                )
            },
            case comp.play_tips {
              [] -> element.none()
              tips ->
                html.ul(
                  [attribute.class("hg-tips-list")],
                  list.map(tips, fn(t) { html.li([], [html.text(t)]) }),
                )
            },
          ])
      },
    ],
  )
}

fn stat_pair(label: String, val: String) -> Element(msg) {
  html.div([attribute.class("hg-comp-stat")], [
    html.span([attribute.class("hg-muted")], [html.text(label)]),
    html.span([attribute.class("num")], [html.text(val)]),
  ])
}

fn sample_stat_pair(n: Int) -> Element(msg) {
  let is_low = primitives.low_sample_row_class(n) != ""
  html.div(
    [
      attribute.class("hg-comp-stat"),
      attribute.attribute("title", case is_low {
        True -> "Low sample size (n < 50) — interpret with caution"
        False -> "Sample size"
      }),
    ],
    [
      html.span([attribute.class("hg-muted")], [html.text("N")]),
      html.span([attribute.class("hg-sample-val")], [
        html.span([attribute.class("num")], [html.text(int.to_string(n))]),
        case is_low {
          True ->
            html.span([attribute.class("num hg-low-n-badge")], [
              html.text("LOW"),
            ])
          False -> element.none()
        },
      ]),
    ],
  )
}

fn kind_btn(
  label: String,
  target: Option(ConditionKind),
  active: Option(ConditionKind),
  test_id: String,
  on_select: fn(Option(ConditionKind)) -> msg,
) -> Element(msg) {
  let is_active = target == active
  let cls = case is_active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("aria-pressed", bool_str(is_active)),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(target)),
    ],
    [html.text(label)],
  )
}

fn scope_btn(
  label: String,
  scope: DataScope,
  active: DataScope,
  test_id: String,
  on_select: fn(DataScope) -> msg,
) -> Element(msg) {
  let cls = case scope == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("aria-pressed", bool_str(scope == active)),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(scope)),
    ],
    [html.text(label)],
  )
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}
