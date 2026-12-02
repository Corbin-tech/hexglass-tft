import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{
  type BisItemStat, type CompTier, type CompUnit, type CompsResponse,
  type DataScope, type MetaComp, GroupSynced, LocalPersonal, PublicRiotApi,
  TierA, TierB, TierC, TierS,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenFocused, LumenSleeping}
import ui/primitives

pub type CompsConfig(msg) {
  CompsConfig(
    scope: DataScope,
    response: CompsResponse,
    tier_filter: Option(CompTier),
    expanded_comp_id: Option(String),
    loading: Bool,
    error: Option(String),
    selected_patch: Option(String),
    active_patch: String,
    on_select_scope: fn(DataScope) -> msg,
    on_select_patch: fn(Option(String)) -> msg,
    on_select_tier: fn(Option(CompTier)) -> msg,
    on_toggle_expand: fn(String) -> msg,
    on_open_guide: fn(MetaComp) -> msg,
    on_open_in_explorer: fn(MetaComp) -> msg,
  )
}

pub fn view(cfg: CompsConfig(msg)) -> Element(msg) {
  let visible_comps = case cfg.tier_filter {
    None -> cfg.response.comps
    Some(tier) -> list.filter(cfg.response.comps, fn(c) { c.tier == tier })
  }

  html.section([attribute.class("hg-comps-wrap")], [
    view_toolbar(cfg),
    case cfg.loading, visible_comps {
      True, [] ->
        primitives.lumen_empty_state(
          LumenFocused,
          "CALIBRATING META LINES",
          "Clustering Set 19 boards and BiS items...",
        )
      False, [] ->
        primitives.lumen_empty_state(
          LumenSleeping,
          "NO MATCHING COMPS",
          "No comps match the active scope or tier filter. Try switching to Public Riot or ALL tiers.",
        )
      _, comps ->
        html.div(
          [attribute.class("hg-comps-list")],
          list.map(comps, fn(comp) { view_comp_card(comp, cfg) }),
        )
    },
  ])
}

fn patch_btn(
  label: String,
  patch: Option(String),
  active: Option(String),
  test_id: String,
  on_select: fn(Option(String)) -> msg,
) -> Element(msg) {
  let is_active = case patch, active {
    Some(p), Some(a) -> p == a
    None, None -> True
    _, _ -> False
  }
  let cls = case is_active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(patch)),
    ],
    [html.text(label)],
  )
}

fn view_toolbar(cfg: CompsConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-comps-toolbar hg-comps-toolbar--4col")], [
    html.div([attribute.class("hg-scope-group")], [
      scope_btn(
        "PUBLIC RIOT",
        PublicRiotApi,
        cfg.scope,
        "comps-scope-public",
        cfg.on_select_scope,
      ),
      scope_btn(
        "LOCAL PERSONAL",
        LocalPersonal,
        cfg.scope,
        "comps-scope-local",
        cfg.on_select_scope,
      ),
      scope_btn(
        "GROUP",
        GroupSynced,
        cfg.scope,
        "comps-scope-group",
        cfg.on_select_scope,
      ),
    ]),
    html.div([attribute.class("hg-scope-group")], [
      tier_filter_btn(
        "ALL",
        None,
        cfg.tier_filter,
        "tier-all",
        cfg.on_select_tier,
      ),
      tier_filter_btn(
        "S",
        Some(TierS),
        cfg.tier_filter,
        "tier-s",
        cfg.on_select_tier,
      ),
      tier_filter_btn(
        "A",
        Some(TierA),
        cfg.tier_filter,
        "tier-a",
        cfg.on_select_tier,
      ),
      tier_filter_btn(
        "B",
        Some(TierB),
        cfg.tier_filter,
        "tier-b",
        cfg.on_select_tier,
      ),
      tier_filter_btn(
        "C",
        Some(TierC),
        cfg.tier_filter,
        "tier-c",
        cfg.on_select_tier,
      ),
    ]),
    html.div([attribute.class("hg-scope-group")], [
      patch_btn(
        "LIVE " <> cfg.active_patch,
        Some(cfg.active_patch),
        cfg.selected_patch,
        "comps-patch-live",
        cfg.on_select_patch,
      ),
      patch_btn(
        "ALL PATCHES",
        None,
        cfg.selected_patch,
        "comps-patch-all",
        cfg.on_select_patch,
      ),
    ]),
    html.div([attribute.class("hg-baseline-stats")], [
      html.span([attribute.class("hg-baseline-metric")], [
        html.span([attribute.class("hg-muted")], [html.text("GAMES ")]),
        html.span([attribute.class("num")], [
          html.text(case cfg.loading && cfg.response.total_games == 0 {
            True -> "—"
            False -> int.to_string(cfg.response.total_games)
          }),
        ]),
      ]),
      case cfg.error {
        Some(err) ->
          html.span(
            [attribute.class("num hg-status-pill hg-status-pill--err")],
            [html.text(err)],
          )
        None -> element.none()
      },
    ]),
  ])
}

fn view_comp_card(comp: MetaComp, cfg: CompsConfig(msg)) -> Element(msg) {
  let is_expanded = cfg.expanded_comp_id == Some(comp.comp_id)

  html.article(
    [
      attribute.class("hg-comp-card"),
      attribute.attribute("data-test-id", "comp-card-" <> comp.comp_id),
    ],
    [
      html.div([attribute.class("hg-comp-row")], [
        html.div([attribute.class("hg-comp-identity")], [
          icons.tier_badge(comp.tier),
          html.div([attribute.class("hg-comp-title-block")], [
            html.div([attribute.class("hg-cond-title-line")], [
              html.div([attribute.class("hg-comp-name")], [
                html.text(comp.name),
              ]),
              html.span(
                [
                  attribute.class("num hg-arch-badge"),
                  attribute.attribute(
                    "data-test-id",
                    "comp-arch-" <> comp.comp_id,
                  ),
                ],
                [html.text(comp_archetype_label(comp))],
              ),
            ]),
            html.div(
              [attribute.class("hg-comp-traits")],
              list.map(comp.traits, fn(t) {
                icons.trait_badge(t.display_name, t.icon_path, t.tier_level)
              }),
            ),
          ]),
        ]),
        html.div(
          [attribute.class("hg-comp-units")],
          list.map(comp.units, view_comp_unit),
        ),
        html.div([attribute.class("hg-comp-stats")], [
          stat_pair("AVG", primitives.format_2dp(comp.avg_place)),
          stat_pair("SHRUNK", primitives.format_2dp(comp.shrunk_place)),
          stat_pair("TOP4", primitives.format_2dp(comp.top4_rate) <> "%"),
          stat_pair("WIN", primitives.format_2dp(comp.win_rate) <> "%"),
          stat_pair("PLAY", primitives.format_2dp(comp.play_rate) <> "%"),
          sample_stat_pair(comp.sample_size),
        ]),
        html.div([attribute.class("hg-comp-actions")], [
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "comp-guide-" <> comp.comp_id),
              event.on_click(cfg.on_open_guide(comp)),
            ],
            [html.text("GUIDE")],
          ),
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute(
                "data-test-id",
                "comp-expand-" <> comp.comp_id,
              ),
              event.on_click(cfg.on_toggle_expand(comp.comp_id)),
            ],
            [
              html.text(case is_expanded {
                True -> "HIDE BIS"
                False -> "BIS"
              }),
            ],
          ),
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute(
                "data-test-id",
                "comp-explore-" <> comp.comp_id,
              ),
              event.on_click(cfg.on_open_in_explorer(comp)),
            ],
            [html.text("EXPLORE")],
          ),
        ]),
      ]),
      case is_expanded {
        True -> view_bis_drawer(comp)
        False -> element.none()
      },
    ],
  )
}

fn resolve_set19_cost(unit: CompUnit) -> Int {
  let lower_id = string.lowercase(unit.unit_id)
  let lower_name = string.lowercase(unit.display_name)
  case lower_id, lower_name {
    "tft19_sona", _ | _, "sona" -> 7
    "tft19_smeech", _ | _, "smeech" -> 7
    "tft19_baronnashor", _ | _, "baron nashor" -> 7
    "tft19_rakan", _ | _, "rakan" -> 7
    _, _ ->
      case
        list.find(collab_solver.set19_collab_pool(), fn(u) {
          string.lowercase(u.unit_id) == lower_id
          || string.lowercase(u.name) == lower_name
        })
      {
        Ok(found) -> found.cost
        Error(_) -> unit.cost
      }
  }
}

fn comp_archetype_label(comp: MetaComp) -> String {
  let primary = case
    list.find(comp.units, fn(u) {
      string.lowercase(u.unit_id) == string.lowercase(comp.primary_carry_id)
    })
  {
    Ok(u) -> Ok(u)
    Error(_) -> list.find(comp.units, fn(u) { u.is_carry })
  }
  let carry_cost = case primary {
    Ok(u) -> resolve_set19_cost(u)
    Error(_) -> 4
  }
  case carry_cost {
    1 -> "LVL 5 REROLL"
    2 -> "LVL 6 REROLL"
    3 -> "LVL 7 REROLL"
    4 -> "FAST 8"
    5 -> "FAST 9"
    _ -> "FAST 10"
  }
}

fn view_comp_unit(unit: CompUnit) -> Element(msg) {
  let cost = resolve_set19_cost(unit)
  let base_star = float.round(unit.avg_star)
  let star_int = case unit.is_carry, cost {
    True, c if c <= 3 -> int.max(3, base_star)
    True, _ -> int.max(2, base_star)
    False, _ -> base_star
  }
  let bis_pairs =
    list.map(unit.bis_items, fn(item) { #(item.display_name, item.icon_path) })

  html.div([attribute.class("hg-comp-unit-col")], [
    icons.unit_portrait(unit.display_name, unit.icon_path, cost, star_int),
    case unit.is_carry && bis_pairs != [] {
      True -> icons.bis_item_strip(bis_pairs)
      False -> element.none()
    },
  ])
}

fn view_bis_drawer(comp: MetaComp) -> Element(msg) {
  let carries_with_items = list.filter(comp.units, fn(u) { u.bis_items != [] })

  html.div(
    [
      attribute.class("hg-comp-drawer"),
      attribute.attribute("data-test-id", "comp-drawer-" <> comp.comp_id),
    ],
    case carries_with_items {
      [] -> [
        html.span([attribute.class("hg-muted")], [
          html.text("No item telemetry recorded for this comp yet."),
        ]),
      ]
      carries ->
        list.map(carries, fn(carry) {
          html.div([attribute.class("hg-bis-group")], [
            html.div([attribute.class("hg-bis-header")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text(carry.display_name <> " · BIS ITEMS"),
              ]),
            ]),
            html.div(
              [attribute.class("hg-bis-list")],
              list.map(carry.bis_items, view_bis_item_row),
            ),
          ])
        })
    },
  )
}

fn view_bis_item_row(item: BisItemStat) -> Element(msg) {
  html.div([attribute.class("hg-bis-row")], [
    html.div([attribute.class("hg-bis-name")], [
      icons.item_icon(item.display_name, item.icon_path),
      html.span([], [html.text(item.display_name)]),
    ]),
    html.div([attribute.class("hg-bis-metrics")], [
      html.span([attribute.class("num")], [
        html.text(primitives.format_2dp(item.avg_place)),
      ]),
      primitives.delta_badge(item.delta),
      html.span([attribute.class("num hg-muted")], [
        html.text("n=" <> int.to_string(item.sample_size)),
      ]),
    ]),
  ])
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
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(scope)),
    ],
    [html.text(label)],
  )
}

fn tier_filter_btn(
  label: String,
  target: Option(CompTier),
  active: Option(CompTier),
  test_id: String,
  on_select: fn(Option(CompTier)) -> msg,
) -> Element(msg) {
  let cls = case target == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(target)),
    ],
    [html.text(label)],
  )
}
