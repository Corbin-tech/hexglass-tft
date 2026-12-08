import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import hexglass/collab_solver.{type CollabCandidate}
import hexglass/comp_roles
import hexglass/curated_comps
import hexglass/domain.{
  type BisItemStat, type CompTier, type CompUnit, type CompsResponse,
  type DataScope, type GameMode, type MetaComp, AllModes, GroupSynced,
  LocalPersonal, PublicRiotApi, TierA, TierB, TierC, TierS,
}
import hexglass/ratings
import hexglass/set19_catalog
import hexglass/stats
import hexglass/unit_intel
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/keyed
import lustre/event
import ui/icons
import ui/mascot.{LumenSleeping}
import ui/primitives

pub type CompsConfig(msg) {
  CompsConfig(
    /// Shown above the first comp (the most liked community comp).
    featured: Element(msg),
    scope: DataScope,
    response: CompsResponse,
    tier_filter: Option(CompTier),
    x_tier_only: Bool,
    force_list_only: Bool,
    visible_count: Int,
    expanded_comp_id: Option(String),
    loading: Bool,
    response_revision: Int,
    error: Option(String),
    error_controls: primitives.ErrorControls(msg),
    /// T-150: a deep-linked comp that is not in the list.
    notice: Option(String),
    selected_patch: Option(String),
    active_patch: String,
    game_mode: GameMode,
    on_select_mode: fn(GameMode) -> msg,
    on_select_scope: fn(DataScope) -> msg,
    on_select_patch: fn(Option(String)) -> msg,
    on_select_tier: fn(Option(CompTier)) -> msg,
    on_select_x_tier: msg,
    on_toggle_force_list: msg,
    on_load_more: msg,
    on_toggle_expand: fn(String) -> msg,
    on_open_guide: fn(MetaComp) -> msg,
    on_open_in_explorer: fn(MetaComp) -> msg,
    on_explore_unit: fn(String) -> msg,
  )
}

fn build_set19_cost_index() -> Dict(String, Int) {
  let base =
    list.fold(collab_solver.set19_collab_pool(), dict.new(), fn(acc, u) {
      acc
      |> dict.insert(string.lowercase(u.unit_id), u.cost)
      |> dict.insert(string.lowercase(u.name), u.cost)
    })
  base
  |> dict.insert("tft19_sona", 7)
  |> dict.insert("sona", 7)
  |> dict.insert("tft19_smeech", 7)
  |> dict.insert("smeech", 7)
  |> dict.insert("tft19_baronnashor", 7)
  |> dict.insert("baron nashor", 7)
  |> dict.insert("tft19_rakan", 7)
  |> dict.insert("rakan", 7)
}

pub fn view(cfg: CompsConfig(msg)) -> Element(msg) {
  let tier_filtered = case cfg.tier_filter {
    None -> cfg.response.comps
    Some(tier) -> list.filter(cfg.response.comps, fn(c) { c.tier == tier })
  }
  let visible_comps = case cfg.force_list_only {
    False -> tier_filtered
    True ->
      tier_filtered
      |> list.filter(fn(c) { c.tier == TierS || c.tier == TierA })
      // Measured comps rank by adjusted placement; comps with no games keep
      // their curated order after them.
      |> list.sort(fn(a, b) {
        case a.sample_size == 0, b.sample_size == 0 {
          True, True -> order.Eq
          True, False -> order.Gt
          False, True -> order.Lt
          False, False -> float.compare(a.shrunk_place, b.shrunk_place)
        }
      })
  }
  let total_matching = list.length(visible_comps)
  let shown_comps = list.take(visible_comps, cfg.visible_count)
  let shown_count = list.length(shown_comps)
  let cost_index = case cfg.x_tier_only || shown_comps == [] {
    True -> dict.new()
    False -> build_set19_cost_index()
  }

  let force_banner = case cfg.force_list_only {
    True -> [
      html.div(
        [
          attribute.class("hg-force-banner"),
          attribute.attribute("data-test-id", "comps-force-banner"),
        ],
        [
          html.span([attribute.class("num hg-section-label")], [
            html.text("PER-PATCH FORCE MENU"),
          ]),
          html.span([attribute.class("hg-muted")], [
            html.text(
              "Ranked by adjusted placement. A comp's value depends on how contested it is, your items, and your health.",
            ),
          ]),
        ],
      ),
    ]
    False -> []
  }

  let refreshing = cfg.loading && cfg.response_revision > 0
  let revision = int.to_string(cfg.response_revision)
  let comp_cards = case cfg.loading && !refreshing, shown_comps {
    True, [] -> [
      #("loading", primitives.result_skeleton("Loading meta comps", 6, 4)),
    ]
    False, [] if cfg.game_mode != AllModes && cfg.response.total_games == 0 -> [
      #("empty", primitives.queue_empty_state(cfg.game_mode)),
    ]
    False, [] -> [
      #(
        "empty",
        primitives.lumen_empty_state(
          LumenSleeping,
          "NO MATCHING COMPS",
          "No comps match the active scope or tier filter. Try switching to Public Riot or ALL tiers.",
        ),
      ),
    ]
    _, comps ->
      list.map(comps, fn(comp) {
        #(
          revision <> ":" <> comp.comp_id,
          view_comp_card(comp, cost_index, cfg),
        )
      })
  }

  let load_more = case total_matching > shown_count {
    True -> [
      #(
        "load-more",
        html.div([attribute.class("hg-empty-action-wrap")], [
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-action-btn"),
              attribute.attribute("data-test-id", "comps-load-more-btn"),
              attribute.attribute(
                "aria-label",
                "Load more comps ("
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
        ]),
      ),
    ]
    False -> []
  }

  let list_children = case cfg.x_tier_only {
    True -> [#("x-tier", view_x_tier_section(cfg))]
    False ->
      list.flatten([
        [#("featured", cfg.featured)],
        list.map(force_banner, fn(banner) { #("force", banner) }),
        comp_cards,
        load_more,
        [#("meta", view_meta_snapshot(cfg, visible_comps))],
      ])
  }

  // T-145: a failed fetch shows the shared error strip with RETRY (same
  // pattern as explorer and off-meta), and rows from the last good fetch
  // are dimmed so they do not read as fresh.
  let error_strip = case cfg.error {
    Some(err) ->
      primitives.error_strip(
        "Comps failed to load: " <> err,
        cfg.on_select_scope(cfg.scope),
        cfg.error_controls,
      )
    None -> element.none()
  }
  let notice = case cfg.notice {
    Some(text) ->
      html.div(
        [
          attribute.class("hg-cond-note"),
          attribute.attribute("data-test-id", "comps-link-notice"),
          attribute.attribute("role", "status"),
        ],
        [html.text(text)],
      )
    None -> element.none()
  }
  html.section([attribute.class("hg-comps-wrap")], [
    html.div([], [view_toolbar(cfg), error_strip, notice, view_legend(cfg)]),
    keyed.div(
      [
        attribute.classes([
          #("hg-comps-list", True),
          #("hg-refreshing", refreshing),
          #("hg-stale", option.is_some(cfg.error)),
        ]),
        attribute.aria_busy(refreshing),
      ],
      list_children,
    ),
  ])
}

fn patch_btn(
  label: String,
  patch: Option(String),
  active: Option(String),
  test_id: String,
  on_select: fn(Option(String)) -> msg,
) -> Element(msg) {
  primitives.choice_button(label, patch == active, test_id, on_select(patch))
}

fn view_toolbar(cfg: CompsConfig(msg)) -> Element(msg) {
  let shown = comp_count(cfg)
  html.div(
    [
      attribute.class("hg-comps-toolbar hg-mc-toolbar"),
      // A plain group: every filter stays its own Tab stop.
      attribute.attribute("role", "group"),
      attribute.attribute("aria-label", "Comp filters"),
    ],
    [
      primitives.filter_field(
        "SOURCE",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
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
      ),
      // Game-mode chips (Category 2 audit polish item 1): one shared
      // RANKED | NORMAL | DOUBLE UP filter persisted across reloads.
      primitives.filter_field(
        "QUEUE",
        primitives.game_mode_chips(cfg.game_mode, cfg.on_select_mode),
      ),
      primitives.filter_field(
        "TIER",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
          tier_filter_btn(
            "ALL",
            None,
            cfg.tier_filter,
            cfg.x_tier_only,
            "tier-all",
            cfg.on_select_tier,
          ),
          tier_filter_btn(
            "S",
            Some(TierS),
            cfg.tier_filter,
            cfg.x_tier_only,
            "tier-s",
            cfg.on_select_tier,
          ),
          tier_filter_btn(
            "A",
            Some(TierA),
            cfg.tier_filter,
            cfg.x_tier_only,
            "tier-a",
            cfg.on_select_tier,
          ),
          tier_filter_btn(
            "B",
            Some(TierB),
            cfg.tier_filter,
            cfg.x_tier_only,
            "tier-b",
            cfg.on_select_tier,
          ),
          tier_filter_btn(
            "C",
            Some(TierC),
            cfg.tier_filter,
            cfg.x_tier_only,
            "tier-c",
            cfg.on_select_tier,
          ),
          html.button(
            [
              attribute.class(case cfg.x_tier_only {
                True -> "hg-tab hg-tab--active"
                False -> "hg-tab"
              }),
              attribute.attribute("aria-pressed", bool_str(cfg.x_tier_only)),
              attribute.attribute("data-test-id", "tier-x"),
              event.on_click(cfg.on_select_x_tier),
            ],
            [html.text("X")],
          ),
        ]),
      ),
      primitives.filter_field(
        "VIEW",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
          html.button(
            [
              attribute.class(case cfg.force_list_only && !cfg.x_tier_only {
                True -> "hg-tab hg-tab--active"
                False -> "hg-tab"
              }),
              attribute.attribute(
                "aria-pressed",
                bool_str(cfg.force_list_only && !cfg.x_tier_only),
              ),
              attribute.attribute("data-test-id", "comps-force-list-btn"),
              event.on_click(cfg.on_toggle_force_list),
            ],
            [html.text("FORCE LIST")],
          ),
        ]),
      ),
      primitives.filter_field(
        "PATCH",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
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
      ),
      html.div([attribute.class("hg-baseline-stats hg-mc-count")], [
        case cfg.loading && cfg.response_revision > 0 {
          True -> primitives.refresh_indicator()
          False -> element.none()
        },
        case cfg.x_tier_only {
          True -> element.none()
          False ->
            html.span(
              [
                attribute.class("hg-baseline-metric"),
                attribute.attribute("data-test-id", "comps-result-count"),
                // Announce the new count when a filter changes it.
                attribute.attribute("role", "status"),
              ],
              [
                html.span([attribute.class("num")], [
                  html.text(case cfg.loading && cfg.response_revision == 0 {
                    True -> "—"
                    False -> int.to_string(shown)
                  }),
                ]),
                html.span([attribute.class("hg-muted")], [
                  html.text(" COMPS"),
                ]),
              ],
            )
        },
        html.span([attribute.class("hg-baseline-metric")], [
          html.span([attribute.class("num")], [
            html.text(case cfg.loading && cfg.response_revision == 0 {
              True -> "—"
              False -> int.to_string(cfg.response.total_games)
            }),
          ]),
          html.span([attribute.class("hg-muted")], [html.text(" GAMES")]),
        ]),
      ]),
    ],
  )
}

/// Comps matching the active tier / force-list filters.
fn comp_count(cfg: CompsConfig(msg)) -> Int {
  let tier_filtered = case cfg.tier_filter {
    None -> cfg.response.comps
    Some(tier) -> list.filter(cfg.response.comps, fn(c) { c.tier == tier })
  }
  case cfg.force_list_only {
    False -> list.length(tier_filtered)
    True ->
      list.count(tier_filtered, fn(c) { c.tier == TierS || c.tier == TierA })
  }
}

fn view_comp_card(
  comp: MetaComp,
  cost_index: Dict(String, Int),
  cfg: CompsConfig(msg),
) -> Element(msg) {
  let is_expanded = cfg.expanded_comp_id == Some(comp.comp_id)

  html.article(
    [
      attribute.classes([
        #("hg-mc-card hg-comp-card", True),
        #(
          primitives.low_sample_row_class(comp.sample_size),
          comp.sample_size > 0,
        ),
        #("hg-rise", True),
      ]),
      attribute.attribute("data-test-id", "comp-card-" <> comp.comp_id),
    ],
    [
      html.div([attribute.class("hg-mc-body")], [
        html.div([attribute.class("hg-mc-head")], [
          html.div([attribute.class("hg-comp-identity hg-mc-identity")], [
            icons.tier_badge(comp.tier),
            html.div([attribute.class("hg-comp-title-block")], [
              html.div([attribute.class("hg-cond-title-line")], [
                // h2: each comp card is a peer section of the list view.
                html.h2([attribute.class("hg-comp-name")], [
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
                case
                  ratings.is_contested_disagreement(
                    comp.avg_place,
                    comp.play_rate,
                    comp.top4_rate,
                  )
                {
                  True ->
                    html.span(
                      [
                        attribute.class("num hg-low-n-badge"),
                        attribute.attribute(
                          "data-test-id",
                          "comp-contested-" <> comp.comp_id,
                        ),
                        attribute.attribute(
                          "title",
                          "Contested: Top-4 Share outperforms raw avg placement due to mirror drag",
                        ),
                      ],
                      [html.text("CONTESTED")],
                    )
                  False -> element.none()
                },
              ]),
              html.div(
                [attribute.class("hg-comp-traits")],
                list.map(comp.traits, fn(t) {
                  icons.trait_badge(t.display_name, t.icon_path, t.tier_level)
                }),
              ),
              case cfg.force_list_only, comp.force_conditions {
                True, [_, ..] ->
                  html.div(
                    [attribute.class("hg-force-chips")],
                    list.map(comp.force_conditions, fn(cond) {
                      html.span([attribute.class("num hg-force-chip")], [
                        html.text(cond),
                      ])
                    }),
                  )
                _, _ -> element.none()
              },
            ]),
          ]),
          // Adjusted placement is the card's one headline number; the raw
          // average, Top-4 share and play rate live in the expanded details.
          case comp.sample_size {
            0 ->
              html.div(
                [
                  attribute.class("hg-comp-stats hg-mc-stats hg-mc-no-stats"),
                  attribute.attribute(
                    "data-test-id",
                    "comp-no-stats-" <> comp.comp_id,
                  ),
                  attribute.attribute(
                    "title",
                    "Placement stats appear once synced matches field this comp's core units.",
                  ),
                ],
                [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("NO STATS YET"),
                  ]),
                  html.span([attribute.class("hg-muted")], [
                    html.text("No synced games with this comp"),
                  ]),
                ],
              )
            _ ->
              html.div([attribute.class("hg-comp-stats hg-mc-stats")], [
                html.div(
                  [
                    attribute.class("hg-comp-stat hg-mc-stat--hero"),
                    attribute.attribute(
                      "title",
                      "Average placement, adjusted for sample size",
                    ),
                  ],
                  [
                    html.span([attribute.class("hg-muted")], [
                      html.text("ADJ PLACE"),
                    ]),
                    html.span([attribute.class("num")], [
                      html.text(primitives.format_2dp(comp.shrunk_place)),
                    ]),
                  ],
                ),
                stat_pair("TOP 4", primitives.format_2dp(comp.top4_rate) <> "%"),
                stat_pair("WIN", primitives.format_2dp(comp.win_rate) <> "%"),
                sample_stat_pair(comp.sample_size),
              ])
          },
          html.div([attribute.class("hg-comp-actions")], [
            primitives.action_button(
              "GUIDE",
              primitives.PrimaryAction,
              "comp-guide-" <> comp.comp_id,
              cfg.on_open_guide(comp),
            ),
            html.button(
              [
                attribute.class("hg-tab"),
                attribute.attribute("aria-pressed", bool_str(is_expanded)),
                attribute.attribute("aria-expanded", bool_str(is_expanded)),
                attribute.attribute(
                  "data-test-id",
                  "comp-expand-" <> comp.comp_id,
                ),
                event.on_click(cfg.on_toggle_expand(comp.comp_id)),
              ],
              [
                html.text(case is_expanded {
                  True -> "HIDE DETAILS"
                  False -> "DETAILS"
                }),
              ],
            ),
            primitives.action_button(
              "EXPLORE",
              primitives.QuietAction,
              "comp-explore-" <> comp.comp_id,
              cfg.on_open_in_explorer(comp),
            ),
          ]),
        ]),
        // One row, never wrapped: below the readable minimum only this rail
        // scrolls sideways. tabindex makes the scroll area keyboard-reachable.
        html.div(
          [
            attribute.class("hg-comp-units hg-mc-roster"),
            attribute.attribute("role", "group"),
            attribute.attribute("aria-label", comp.name <> " lineup"),
            attribute.attribute("tabindex", "0"),
            attribute.attribute("data-test-id", "comp-roster-" <> comp.comp_id),
          ],
          comp.units
            |> comp_roles.display_order
            |> list.map(fn(u) { view_comp_unit(u, cost_index) }),
        ),
      ]),
      case is_expanded {
        True ->
          html.div([], [
            case comp.sample_size {
              0 -> element.none()
              _ -> view_secondary_stats(comp)
            },
            view_bis_drawer(comp),
          ])
        False -> element.none()
      },
    ],
  )
}

/// One legend for the whole list, so cards do not repeat the explanation.
fn view_legend(cfg: CompsConfig(msg)) -> Element(msg) {
  case cfg.x_tier_only {
    True -> element.none()
    False ->
      html.div(
        [
          attribute.class("hg-mc-legend"),
          attribute.attribute("data-test-id", "comps-legend"),
        ],
        [
          html.span([], [html.text("CORE UNITS FIRST")]),
          html.span([attribute.class("hg-mc-legend-item")], [
            html.span([attribute.class("hg-star-target")], [html.text("2★")]),
            html.span([attribute.class("hg-star-target hg-star-target--max")], [
              html.text("3★"),
            ]),
            html.text("UPGRADE TARGET"),
          ]),
          html.span([], [html.text("BORDER = COST")]),
          html.span([], [html.text("ITEMS = CREATOR'S PICKS")]),
        ],
      )
  }
}

fn view_secondary_stats(comp: MetaComp) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-mc-secondary"),
      attribute.attribute("data-test-id", "comp-secondary-" <> comp.comp_id),
    ],
    [
      stat_pair("AVG PLACE", primitives.format_2dp(comp.avg_place)),
      stat_pair(
        "T4 SHARE",
        primitives.format_2dp(ratings.top4_share_pct(
          comp.play_rate,
          comp.top4_rate,
        ))
          <> "%",
      ),
      stat_pair("PLAY RATE", primitives.format_2dp(comp.play_rate) <> "%"),
    ],
  )
}

fn resolve_set19_cost(unit: CompUnit, cost_index: Dict(String, Int)) -> Int {
  dict.get(cost_index, string.lowercase(unit.unit_id))
  |> result.lazy_or(fn() {
    dict.get(cost_index, string.lowercase(unit.display_name))
  })
  |> result.unwrap(unit.cost)
}

fn comp_archetype_label(comp: MetaComp) -> String {
  case curated_comps.find(comp.comp_id) {
    Ok(curated) -> curated_comps.archetype_label(curated)
    Error(Nil) -> comp_roles.level_label(comp.units)
  }
}

fn view_comp_unit(
  unit: CompUnit,
  cost_index: Dict(String, Int),
) -> Element(msg) {
  let cost = resolve_set19_cost(unit, cost_index)
  // The items under a unit are the comp creator's picks, emblems included.
  let bis_pairs =
    list.map(unit.bis_items, fn(item) { #(item.display_name, item.icon_path) })

  // Core units (those with a role) carry a role heading above the portrait;
  // the rest keep an empty heading slot so every portrait shares a baseline.
  let role_class = case unit.role {
    "" -> " hg-mc-unit"
    role -> " hg-role--" <> role <> " hg-mc-unit hg-mc-unit--core"
  }
  html.div([attribute.class("hg-comp-unit-col" <> role_class)], [
    html.div([attribute.class("hg-mc-unit-role")], [
      primitives.role_heading(unit.role),
    ]),
    // Only units the comp must upgrade get a star target (comp_roles).
    icons.unit_target_portrait(
      unit.display_name,
      unit.icon_path,
      cost,
      unit.star_target,
    ),
    html.span(
      [
        attribute.class("hg-mc-unit-name"),
        // Long names ellipsize in the 64px column; hover reveals the rest.
        attribute.title(unit.display_name),
      ],
      [html.text(unit.display_name)],
    ),
    case bis_pairs != [] {
      True -> icons.bis_item_strip(bis_pairs)
      False -> element.none()
    },
  ])
}

fn is_regular_meta_item(item: BisItemStat) -> Bool {
  let lower_id = string.lowercase(item.item_id)
  let lower_name = string.lowercase(item.display_name)
  let is_conditional =
    string.contains(lower_id, "ornn")
    || string.contains(lower_id, "artifact")
    || string.contains(lower_id, "radiant")
    || string.contains(lower_id, "emblem")
    || string.contains(lower_id, "spatula")
    || string.contains(lower_id, "fryingpan")
    || string.contains(lower_id, "tactician")
    || string.contains(lower_name, "radiant")
    || string.contains(lower_name, "emblem")
    || string.contains(lower_name, "artifact")
    || string.contains(lower_name, "spatula")
    || string.contains(lower_name, "tactician")
  case is_conditional {
    True -> False
    False ->
      set19_catalog.classify_item(item.item_id, item.display_name)
      == set19_catalog.RegularItem
  }
}

fn filter_regular_meta_items(items: List(BisItemStat)) -> List(BisItemStat) {
  list.filter(items, is_regular_meta_item)
}

fn view_bis_drawer(comp: MetaComp) -> Element(msg) {
  let carries_with_items =
    comp.units
    |> list.filter_map(fn(u) {
      case u.bis_items {
        [] -> Error(Nil)
        items -> Ok(#(u, items))
      }
    })
  let carry_groups =
    list.map(carries_with_items, fn(pair) {
      let #(carry, items) = pair
      html.div([attribute.class("hg-bis-group")], [
        html.div([attribute.class("hg-bis-header")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text(carry.display_name <> " · " <> unit_items_heading(carry)),
          ]),
        ]),
        html.div(
          [attribute.class("hg-bis-list")],
          list.map(items, view_bis_item_row),
        ),
      ])
    })

  let tank_group = case filter_regular_meta_items(comp.tank_bis) {
    [] -> []
    items -> [
      html.div(
        [
          attribute.class("hg-bis-group"),
          attribute.attribute("data-test-id", "comp-tank-bis-" <> comp.comp_id),
        ],
        [
          html.div([attribute.class("hg-bis-header")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("FRONTLINE · TANK BIS"),
            ]),
          ]),
          html.div(
            [attribute.class("hg-bis-list")],
            list.map(items, view_bis_item_row),
          ),
        ],
      ),
    ]
  }

  let utility_group = case filter_regular_meta_items(comp.utility_items) {
    [] -> []
    items -> [
      html.div(
        [
          attribute.class("hg-bis-group"),
          attribute.attribute(
            "data-test-id",
            "comp-utility-bis-" <> comp.comp_id,
          ),
        ],
        [
          html.div([attribute.class("hg-bis-header")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text(case comp.utility_holder {
                "" -> "UTILITY · SHRED & ANTI-HEAL"
                holder -> "UTILITY · BEST HOLDER: " <> holder
              }),
            ]),
          ]),
          html.div(
            [attribute.class("hg-bis-list")],
            list.map(items, view_bis_item_row),
          ),
        ],
      ),
    ]
  }

  let sections = list.flatten([carry_groups, tank_group, utility_group])

  html.div(
    [
      attribute.class("hg-comp-drawer"),
      attribute.attribute("data-test-id", "comp-drawer-" <> comp.comp_id),
    ],
    case sections {
      [] -> [
        html.span([attribute.class("hg-muted")], [
          html.text("No item data for this comp yet."),
        ]),
      ]
      groups -> groups
    },
  )
}

fn unit_items_heading(unit: CompUnit) -> String {
  case unit.is_carry, unit.is_tank {
    True, _ -> "CARRY ITEMS"
    _, True -> "TANK ITEMS"
    _, _ -> "ITEMS"
  }
}

fn view_bis_item_row(item: BisItemStat) -> Element(msg) {
  html.div(
    [
      attribute.class(
        "hg-bis-row "
        <> case item.sample_size {
          0 -> ""
          n -> primitives.low_sample_row_class(n)
        },
      ),
    ],
    [
      html.div([attribute.class("hg-bis-name")], [
        icons.item_icon(item.display_name, item.icon_path),
        html.span([], [html.text(item.display_name)]),
        case stats.item_substitution_class(item.item_id) {
          Some(cls) ->
            html.span(
              [
                attribute.class("num hg-muted"),
                attribute.attribute(
                  "title",
                  "Substitutable item class: " <> cls,
                ),
              ],
              [html.text("· " <> cls)],
            )
          None -> element.none()
        },
      ]),
      // Creator-picked items carry no measured stats.
      case item.sample_size {
        0 -> element.none()
        _ ->
          html.div([attribute.class("hg-bis-metrics")], [
            html.span([attribute.class("num")], [
              html.text(primitives.format_2dp(item.avg_place)),
            ]),
            primitives.delta_badge(item.delta),
            html.span([attribute.class("num hg-muted")], [
              html.text("n=" <> int.to_string(item.sample_size)),
            ]),
            // crisp LOW badge beside n on sub-50-sample rows.
            primitives.low_n_badge(item.sample_size),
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
      html.span([attribute.class("hg-muted")], [html.text("GAMES")]),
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
  primitives.choice_button(label, scope == active, test_id, on_select(scope))
}

fn tier_filter_btn(
  label: String,
  target: Option(CompTier),
  active: Option(CompTier),
  x_tier_only: Bool,
  test_id: String,
  on_select: fn(Option(CompTier)) -> msg,
) -> Element(msg) {
  primitives.choice_button(
    label,
    !x_tier_only && target == active,
    test_id,
    on_select(target),
  )
}

fn view_x_tier_section(cfg: CompsConfig(msg)) -> Element(msg) {
  let costs = [1, 2, 3, 4, 5, 7]
  let observed_index =
    cfg.response.comps
    |> list.flat_map(fn(c) { c.units })
    |> list.filter(fn(u) { u.bis_items != [] })
    |> list.fold(dict.new(), fn(acc, u) {
      let id_key = string.lowercase(u.unit_id)
      let name_key = string.lowercase(u.display_name)
      let acc = case dict.has_key(acc, id_key) {
        True -> acc
        False -> dict.insert(acc, id_key, u)
      }
      case dict.has_key(acc, name_key) {
        True -> acc
        False -> dict.insert(acc, name_key, u)
      }
    })

  html.section(
    [
      attribute.class("hg-xtier-section"),
      attribute.attribute("data-test-id", "x-tier-section"),
    ],
    [
      html.div([attribute.class("hg-xtier-head")], [
        html.h2([attribute.class("num hg-section-label")], [
          html.text("X-TIER · SET 19 PER-COST UNIT BIS BY DELTA"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text("CLICK ANY UNIT TO OPEN IN EXPLORER"),
        ]),
      ]),
      ..list.map(costs, fn(cost) {
        view_x_tier_cost_card(cost, observed_index, cfg.on_explore_unit)
      })
    ],
  )
}

fn view_x_tier_cost_card(
  cost: Int,
  observed_index: Dict(String, CompUnit),
  on_explore_unit: fn(String) -> msg,
) -> Element(msg) {
  let units = unit_intel.units_by_cost(cost)
  let title = int.to_string(cost) <> "-COST BIS"

  html.article(
    [
      attribute.class("hg-xtier-card"),
      attribute.attribute("data-test-id", "x-tier-cost-" <> int.to_string(cost)),
    ],
    [
      html.div([attribute.class("hg-xtier-card-head")], [
        html.div([attribute.class("hg-xtier-card-title")], [
          icons.grade_crest("X"),
          html.h3([attribute.class("num")], [html.text(title)]),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text(int.to_string(list.length(units)) <> " UNITS"),
        ]),
      ]),
      html.div(
        [attribute.class("hg-xtier-grid")],
        list.map(units, fn(u) {
          view_x_tier_unit_tile(u, observed_index, on_explore_unit)
        }),
      ),
    ],
  )
}

fn view_x_tier_unit_tile(
  unit: CollabCandidate,
  observed_index: Dict(String, CompUnit),
  on_explore_unit: fn(String) -> msg,
) -> Element(msg) {
  let matched =
    dict.get(observed_index, string.lowercase(unit.unit_id))
    |> result.lazy_or(fn() {
      dict.get(observed_index, string.lowercase(unit.name))
    })

  let bis_pairs = case matched {
    Ok(obs) ->
      list.map(obs.bis_items, fn(item) { #(item.display_name, item.icon_path) })
    Error(_) -> list.map(unit.bis_items, fn(name) { #(name, "") })
  }

  html.button(
    [
      attribute.class("hg-xtier-unit"),
      attribute.attribute("data-test-id", "x-tier-unit-" <> unit.unit_id),
      event.on_click(on_explore_unit(unit.unit_id)),
    ],
    [
      icons.unit_portrait(unit.name, "", unit.cost, 1),
      html.div([attribute.class("hg-xtier-unit-meta")], [
        html.span([attribute.class("hg-xtier-unit-name")], [
          html.text(unit.name),
        ]),
        icons.bis_item_strip(bis_pairs),
      ]),
    ],
  )
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}

/// T-143: a short filtered list used to leave most of the page empty. Below
/// fewer than 6 cards, show the most played lines and the best top-4 lines
/// (n ≥ 50 only) from the same comps response. No new data is fetched.
fn view_meta_snapshot(
  cfg: CompsConfig(msg),
  visible: List(MetaComp),
) -> Element(msg) {
  let count = list.length(visible)
  case count == 0 || count >= 6 {
    True -> element.none()
    False -> {
      let most_played =
        cfg.response.comps
        |> list.sort(fn(a, b) { float.compare(b.play_rate, a.play_rate) })
        |> list.take(3)
      let best_top4 =
        cfg.response.comps
        |> list.filter(fn(c) { c.sample_size >= 50 })
        |> list.sort(fn(a, b) { float.compare(b.top4_rate, a.top4_rate) })
        |> list.take(3)
      html.section(
        [
          attribute.class("hg-unit-intel-card hg-meta-snapshot"),
          attribute.attribute("data-test-id", "comps-meta-snapshot"),
        ],
        [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("META SNAPSHOT · ALL TIERS"),
            ]),
          ]),
          html.div([attribute.class("hg-meta-snapshot-cols")], [
            snapshot_column(
              "MOST PLAYED",
              most_played,
              fn(c) { primitives.format_2dp(c.play_rate) <> "%" },
              cfg,
            ),
            snapshot_column(
              "BEST TOP 4 (n ≥ 50)",
              best_top4,
              fn(c) { primitives.format_2dp(c.top4_rate) <> "%" },
              cfg,
            ),
          ]),
        ],
      )
    }
  }
}

fn snapshot_column(
  label: String,
  comps: List(MetaComp),
  value: fn(MetaComp) -> String,
  cfg: CompsConfig(msg),
) -> Element(msg) {
  html.div([attribute.class("hg-meta-snapshot-col")], [
    html.span([attribute.class("num hg-muted")], [html.text(label)]),
    case comps {
      [] ->
        html.span([attribute.class("hg-muted")], [
          html.text("No lines with enough games yet."),
        ])
      _ ->
        html.div(
          [],
          list.map(comps, fn(c) {
            html.button(
              [
                attribute.type_("button"),
                attribute.class(
                  "hg-meta-snapshot-row "
                  <> primitives.low_sample_row_class(c.sample_size),
                ),
                event.on_click(cfg.on_open_guide(c)),
              ],
              [
                html.span([], [html.text(c.name)]),
                html.span([attribute.class("num")], [html.text(value(c))]),
              ],
            )
          }),
        )
    },
  ])
}
