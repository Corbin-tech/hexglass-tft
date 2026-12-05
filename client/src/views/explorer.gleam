import api/client.{type CatalogMetadata}
import app/bookmarks.{
  type Deletion, DeleteFailed, Deleting, Interrupted, UndoWindow,
}
import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/domain.{
  type CompsResponse, type DataScope, type ExplorerFilter, type ExplorerQuery,
  type ExplorerResponse, type GameMode, type PivotDimension, type RankTier,
  type SavedBookmark, type SortColumn, type StatBucket, AllModes, AllRanks,
  ByAugment, ByCarryTrio, ByHolder, ByItem, ByTrait, ByUnit, DiamondPlus,
  EmeraldPlus, ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit,
  GroupSynced, LocalPersonal, MasterPlus, PublicRiotApi, SortByAvgPlace,
  SortByDelta, SortBySampleSize, SortByTop4Rate, SortByWinRate,
}
import hexglass/explorer_query
import hexglass/query_parser
import hexglass/set19_catalog
import hexglass/stats
import hexglass/unit_intel
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/keyed
import lustre/event
import ui/icons.{GoldBadge, PrismaticBadge, SilverBadge}
import ui/mascot.{LumenObservant, LumenSleeping}
import ui/primitives
import views/filter_picker.{type FilterCategory}

pub type ViewConfig(msg) {
  ViewConfig(
    command_input: String,
    query: ExplorerQuery,
    loaded_pivot: PivotDimension,
    response: ExplorerResponse,
    comps_response: CompsResponse,
    catalog: CatalogMetadata,
    picker_open: Bool,
    picker_category: FilterCategory,
    picker_query: String,
    bookmarks: List(SavedBookmark),
    bookmark_label_input: String,
    bookmark_follow_live: Bool,
    loading: Bool,
    /// True once a response has been received this session: re-queries then
    /// keep the prior table/empty state on screen instead of flashing the
    /// boot-time "QUERYING" mascot while the fetch is in flight.
    has_prior_response: Bool,
    response_revision: Int,
    error: Option(String),
    error_controls: primitives.ErrorControls(msg),
    waiting_long: Bool,
    dsl_error: Option(String),
    share_error: Option(String),
    on_retry: msg,
    on_command_input: fn(String) -> msg,
    on_command_keydown: fn(String) -> msg,
    on_submit_filters: msg,
    on_remove_filter: fn(Int) -> msg,
    on_clear_filters: msg,
    on_toggle_picker: msg,
    on_select_picker_category: fn(FilterCategory) -> msg,
    on_picker_query_input: fn(String) -> msg,
    on_add_guided_filter: fn(ExplorerFilter) -> msg,
    on_add_guided_holder_family: fn(domain.ItemFamily, Bool) -> msg,
    on_toggle_clean_sample: msg,
    on_select_scope: fn(DataScope) -> msg,
    game_mode: GameMode,
    on_select_mode: fn(GameMode) -> msg,
    on_select_pivot: fn(PivotDimension) -> msg,
    sub_filter: String,
    on_select_sub_filter: fn(String) -> msg,
    region: String,
    on_select_region: fn(String) -> msg,
    show_trends: Bool,
    on_toggle_trends: msg,
    filters_more_open: Bool,
    on_toggle_more_filters: msg,
    /// T-141: at ≤980px the bookmarks sidebar is a drawer above the results.
    sidebar_open: Bool,
    on_toggle_sidebar: msg,
    share_code_input: String,
    /// T-149: the full page URL that restores this view, and the text most
    /// recently copied (the matching COPY button reads COPIED).
    share_url: String,
    last_copied: String,
    on_copy: fn(String) -> msg,
    on_share_code_input: fn(String) -> msg,
    on_load_share_code: msg,
    on_select_rank_floor: fn(RankTier) -> msg,
    on_select_min_sample: fn(Int) -> msg,
    on_select_patch: fn(Option(String)) -> msg,
    selected_patch: Option(String),
    active_patch: String,
    on_select_sort: fn(SortColumn) -> msg,
    on_drill_down: fn(String) -> msg,
    on_bookmark_label_input: fn(String) -> msg,
    on_toggle_bookmark_live: fn(Bool) -> msg,
    on_save_bookmark: msg,
    on_load_bookmark: fn(SavedBookmark) -> msg,
    on_delete_bookmark: fn(String) -> msg,
    bookmark_deletions: Dict(String, Deletion),
    on_undo_delete_bookmark: fn(String) -> msg,
  )
}

pub fn view(cfg: ViewConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-workspace")], [
    view_bookmarks_sidebar(cfg),
    html.main(
      [
        attribute.classes([
          #("hg-main", True),
          #("hg-explorer--filters-open", cfg.filters_more_open),
        ]),
      ],
      [
        view_baseline_bar(cfg),
        view_filter_bar(cfg),
        html.div([attribute.class("hg-explorer-scroll")], [
          view_trends_strip(cfg),
          view_unit_intel_card(cfg),
          view_items_caption(cfg),
          html.div(
            [
              attribute.classes([
                #("hg-table-wrap", True),
                #("hg-refreshing", cfg.loading && cfg.has_prior_response),
              ]),
              attribute.aria_busy(cfg.loading && cfg.has_prior_response),
            ],
            [view_explorer_table(cfg)],
          ),
        ]),
      ],
    ),
  ])
}

fn view_items_caption(cfg: ViewConfig(msg)) -> Element(msg) {
  case cfg.query.pivot {
    ByItem -> {
      let label = case explorer_query.single_unit_filter_id(cfg.query.filters) {
        Some(unit_id) -> {
          let name = case
            list.find(cfg.catalog.units, fn(unit) {
              string.lowercase(unit.api_name) == string.lowercase(unit_id)
            })
          {
            Ok(unit) -> unit.name
            Error(_) -> clean_entity_name(unit_id)
          }
          "Items on " <> name
        }
        None -> "Items anywhere on board"
      }
      html.p(
        [
          attribute.class("num hg-muted"),
          attribute.attribute("data-test-id", "items-pivot-caption"),
        ],
        [html.text(label)],
      )
    }
    _ -> element.none()
  }
}

fn view_bookmarks_sidebar(cfg: ViewConfig(msg)) -> Element(msg) {
  let open_class = case cfg.sidebar_open {
    True -> "hg-sidebar hg-sidebar--open"
    False -> "hg-sidebar"
  }
  html.aside([attribute.class(open_class)], [
    html.div([attribute.class("hg-sidebar-header")], [
      html.span([attribute.class("num hg-section-label")], [
        html.text("BOOKMARKS"),
      ]),
      html.span([attribute.class("num hg-muted")], [
        html.text(int.to_string(list.length(cfg.bookmarks))),
      ]),
      // Shown only at ≤980px (surface.css), where the sidebar is a drawer.
      html.button(
        [
          attribute.type_("button"),
          attribute.class("hg-tab hg-sidebar-toggle"),
          attribute.attribute("data-test-id", "explorer-sidebar-toggle"),
          attribute.attribute("aria-expanded", case cfg.sidebar_open {
            True -> "true"
            False -> "false"
          }),
          event.on_click(cfg.on_toggle_sidebar),
        ],
        [
          html.text(case cfg.sidebar_open {
            True -> "HIDE"
            False -> "SHOW"
          }),
        ],
      ),
    ]),
    html.form(
      [
        attribute.class("hg-bookmark-form"),
        attribute.attribute("data-test-id", "bookmark-form"),
        event.on_submit(fn(_) { cfg.on_save_bookmark }),
      ],
      [
        html.input([
          attribute.class("hg-cmd-input hg-bookmark-input"),
          attribute.attribute("data-test-id", "bookmark-label-input"),
          attribute.placeholder("Save current query..."),
          attribute.value(cfg.bookmark_label_input),
          event.on_input(cfg.on_bookmark_label_input),
        ]),
        html.div([attribute.class("hg-bookmark-controls")], [
          html.label([attribute.class("hg-check-label")], [
            html.input([
              attribute.type_("checkbox"),
              attribute.checked(cfg.bookmark_follow_live),
              attribute.attribute("data-test-id", "bookmark-live-toggle"),
              event.on_check(cfg.on_toggle_bookmark_live),
            ]),
            html.span([], [html.text("Follow live patch")]),
          ]),
          html.button(
            [
              attribute.type_("submit"),
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "bookmark-save-btn"),
            ],
            [html.text("SAVE")],
          ),
        ]),
      ],
    ),
    html.div(
      [attribute.class("hg-bookmark-list")],
      list.map(cfg.bookmarks, fn(bm) { view_bookmark_item(bm, cfg) }),
    ),
    view_share_code_panel(cfg),
  ])
}

fn view_bookmark_item(bm: SavedBookmark, cfg: ViewConfig(msg)) -> Element(msg) {
  let deletion = dict.get(cfg.bookmark_deletions, bm.id)
  let pending = case deletion {
    Ok(UndoWindow(_)) | Ok(Deleting) | Ok(Interrupted) -> True
    _ -> False
  }
  html.div(
    [
      attribute.classes([
        #("hg-bookmark-item", True),
        #("hg-bookmark-item--pending", pending),
      ]),
    ],
    [
      html.button(
        [
          attribute.class("hg-bookmark-load"),
          attribute.attribute("data-test-id", "bookmark-load-" <> bm.id),
          attribute.disabled(pending),
          event.on_click(cfg.on_load_bookmark(bm)),
        ],
        [
          html.span([attribute.class("hg-bookmark-name")], [html.text(bm.label)]),
          case bm.follow_live_patch {
            True ->
              html.span([attribute.class("num hg-badge-live")], [
                html.text("LIVE"),
              ])
            False -> element.none()
          },
        ],
      ),
      html.button(
        [
          attribute.class("hg-pill-close"),
          attribute.attribute("data-test-id", "bookmark-delete-" <> bm.id),
          attribute.attribute("aria-label", "Delete " <> bm.label),
          attribute.disabled(pending),
          event.on_click(cfg.on_delete_bookmark(bm.id)),
        ],
        [html.text("x")],
      ),
      case deletion {
        Ok(UndoWindow(_)) ->
          bookmark_delete_notice(
            "status",
            bm.label <> " will be deleted.",
            "Undo",
            "bookmark-undo-" <> bm.id,
            cfg.on_undo_delete_bookmark(bm.id),
          )
        Ok(DeleteFailed) ->
          bookmark_delete_notice(
            "alert",
            "Couldn't delete " <> bm.label <> ".",
            "Retry",
            "bookmark-retry-" <> bm.id,
            cfg.on_delete_bookmark(bm.id),
          )
        _ -> element.none()
      },
    ],
  )
}

fn bookmark_delete_notice(
  role: String,
  message: String,
  action: String,
  test_id: String,
  on_action: msg,
) -> Element(msg) {
  html.div([attribute.class("hg-undo-toast")], [
    html.span([attribute.attribute("role", role)], [html.text(message)]),
    html.button(
      [
        attribute.type_("button"),
        attribute.class("hg-action-btn"),
        attribute.attribute("data-test-id", test_id),
        event.on_click(on_action),
      ],
      [html.text(action)],
    ),
  ])
}

fn view_baseline_bar(cfg: ViewConfig(msg)) -> Element(msg) {
  let resp = cfg.response
  html.section([attribute.class("hg-explorer-head")], [
    html.div([attribute.class("hg-baseline-bar")], [
      html.div([attribute.class("hg-scope-group hg-segmented")], [
        scope_btn(
          "PUBLIC RIOT",
          PublicRiotApi,
          cfg.query.scope,
          "scope-public",
          cfg.on_select_scope,
        ),
        scope_btn(
          "LOCAL PERSONAL",
          LocalPersonal,
          cfg.query.scope,
          "scope-local",
          cfg.on_select_scope,
        ),
        scope_btn(
          "GROUP",
          GroupSynced,
          cfg.query.scope,
          "scope-group",
          cfg.on_select_scope,
        ),
      ]),
      // Game-mode chips (Category 2 audit polish item 1): shared RANKED |
      // NORMAL | DOUBLE UP filter, persisted across reloads.
      primitives.game_mode_chips(cfg.game_mode, cfg.on_select_mode),
      html.div(
        [
          attribute.class("hg-scope-group hg-segmented"),
          attribute.attribute("data-test-id", "explorer-inline-pivots"),
        ],
        [
          html.span([attribute.class("num hg-muted")], [html.text("VIEW BY")]),
          primitives.pivot_tab(
            "UNITS",
            cfg.query.pivot == ByUnit,
            cfg.on_select_pivot(ByUnit),
          ),
          primitives.pivot_tab(
            "ITEMS",
            cfg.query.pivot == ByItem,
            cfg.on_select_pivot(ByItem),
          ),
          primitives.pivot_tab(
            "TRAITS",
            cfg.query.pivot == ByTrait,
            cfg.on_select_pivot(ByTrait),
          ),
          primitives.pivot_tab(
            "AUGMENTS*",
            cfg.query.pivot == ByAugment,
            cfg.on_select_pivot(ByAugment),
          ),
          primitives.builds_tab(cfg.query, cfg.on_select_pivot),
          primitives.holders_tab(cfg.query, cfg.on_select_pivot),
        ],
      ),
    ]),
    case cfg.error {
      Some(err) -> primitives.error_strip(err, cfg.on_retry, cfg.error_controls)
      None -> element.none()
    },
    case cfg.loading, cfg.waiting_long, cfg.has_prior_response {
      True, True, _ ->
        html.span(
          [
            attribute.class("num hg-refresh-indicator"),
            attribute.attribute("role", "status"),
            attribute.attribute("data-test-id", "refresh-indicator"),
          ],
          [html.text("Still working…")],
        )
      True, False, True -> primitives.refresh_indicator()
      _, _, _ -> element.none()
    },
    html.div(
      [
        attribute.class("hg-kpi-grid"),
        attribute.attribute("data-test-id", "explorer-kpi-strip"),
      ],
      case resp.baseline_games == 0 {
        True -> [
          kpi_tile("COHORT GAMES", case cfg.loading && !cfg.has_prior_response {
            True -> "—"
            False -> "0"
          }),
          kpi_tile("BASELINE AVG", "—"),
          kpi_tile("TOP 4 RATE", "—"),
          kpi_tile("WIN RATE", "—"),
        ]
        False -> [
          kpi_tile("COHORT GAMES", int.to_string(resp.baseline_games)),
          kpi_tile(
            "BASELINE AVG",
            primitives.format_2dp(resp.baseline_avg_place),
          ),
          kpi_tile(
            "TOP 4 RATE",
            primitives.format_2dp(resp.baseline_top4_rate) <> "%",
          ),
          kpi_tile(
            "WIN RATE",
            primitives.format_2dp(resp.baseline_win_rate) <> "%",
          ),
        ]
      },
    ),
  ])
}

fn kpi_tile(label: String, value: String) -> Element(msg) {
  html.div([attribute.class("hg-kpi-tile")], [
    html.span([attribute.class("num hg-muted")], [html.text(label)]),
    html.span([attribute.class("num hg-kpi-val")], [html.text(value)]),
  ])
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

fn rank_btn(
  label: String,
  rank: RankTier,
  active: RankTier,
  test_id: String,
  on_select: fn(RankTier) -> msg,
) -> Element(msg) {
  let cls = case rank == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(on_select(rank)),
    ],
    [html.text(label)],
  )
}

fn sample_btn(n: Int, active: Int, on_select: fn(Int) -> msg) -> Element(msg) {
  let cls = case n == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", "min-sample-" <> int.to_string(n)),
      event.on_click(on_select(n)),
    ],
    [html.text("n>=" <> int.to_string(n))],
  )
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

fn view_filter_bar(cfg: ViewConfig(msg)) -> Element(msg) {
  html.section([attribute.class("hg-filter-bar")], [
    html.div([attribute.class("hg-dsl-row")], [
      html.button(
        [
          attribute.class(case cfg.picker_open {
            True -> "hg-tab hg-tab--active"
            False -> "hg-tab"
          }),
          attribute.attribute("data-test-id", "toggle-filter-picker-btn"),
          event.on_click(cfg.on_toggle_picker),
        ],
        [html.text("+ ADD FILTER")],
      ),
      html.form(
        [
          attribute.class("hg-dsl-form"),
          attribute.attribute("data-test-id", "dsl-form"),
          event.on_submit(fn(_) { cfg.on_submit_filters }),
        ],
        [
          html.input([
            attribute.class("hg-cmd-input"),
            attribute.attribute("data-test-id", "dsl-input"),
            attribute.attribute("aria-label", "Explorer query input"),
            attribute.placeholder(
              "Filter DSL: +ezreal[shojin,-radiant]#3  [Tab to complete · Enter]",
            ),
            attribute.value(cfg.command_input),
            event.on_input(cfg.on_command_input),
            event.advanced("keydown", {
              use key <- decode.field("key", decode.string)
              use shift <- decode.optional_field("shiftKey", False, decode.bool)
              case
                key,
                shift,
                autocomplete_suggestion(cfg.command_input, cfg.catalog)
              {
                "Tab", False, Some(completed) ->
                  decode.success(event.handler(
                    cfg.on_command_input(completed),
                    True,
                    False,
                  ))
                _, _, _ ->
                  decode.success(event.handler(
                    cfg.on_command_keydown(key),
                    False,
                    False,
                  ))
              }
            }),
          ]),
        ],
      ),
      case autocomplete_suggestion(cfg.command_input, cfg.catalog) {
        Some(suggestion) ->
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "dsl-autocomplete-chip"),
              event.on_click(cfg.on_command_input(suggestion)),
            ],
            [html.text("TAB -> " <> string.trim(suggestion))],
          )
        None -> element.none()
      },
      case cfg.query.filters {
        [] -> element.none()
        _ ->
          html.button(
            [
              attribute.class("hg-tab hg-tab--danger"),
              attribute.attribute("data-test-id", "clear-filters-btn"),
              event.on_click(cfg.on_clear_filters),
            ],
            [html.text("CLEAR")],
          )
      },
    ]),
    case cfg.dsl_error {
      Some(msg) ->
        html.div([attribute.class("hg-pill-row")], [
          html.span(
            [
              attribute.class("num hg-status-pill hg-status-pill--err"),
              attribute.attribute("data-test-id", "dsl-error-pill"),
            ],
            [html.text(msg)],
          ),
        ])
      None -> element.none()
    },
    case cfg.picker_open {
      True ->
        filter_picker.view(filter_picker.PickerConfig(
          category: cfg.picker_category,
          query: cfg.picker_query,
          catalog: cfg.catalog,
          on_select_category: cfg.on_select_picker_category,
          on_query_input: cfg.on_picker_query_input,
          on_add_filter: cfg.on_add_guided_filter,
          on_add_holder_family: cfg.on_add_guided_holder_family,
          holder: explorer_query.single_unit_filter_id(cfg.query.filters),
          on_close: cfg.on_toggle_picker,
        ))
      False -> element.none()
    },
    html.div([attribute.class("hg-controls-bar")], [
      html.div([attribute.class("hg-scope-group hg-segmented")], [
        html.span([attribute.class("hg-muted")], [html.text("RANK")]),
        rank_btn(
          "ALL",
          AllRanks,
          cfg.query.rank_floor,
          "rank-all",
          cfg.on_select_rank_floor,
        ),
        rank_btn(
          "EMERALD+",
          EmeraldPlus,
          cfg.query.rank_floor,
          "rank-emerald",
          cfg.on_select_rank_floor,
        ),
        rank_btn(
          "DIAMOND+",
          DiamondPlus,
          cfg.query.rank_floor,
          "rank-diamond",
          cfg.on_select_rank_floor,
        ),
        rank_btn(
          "MASTER+",
          MasterPlus,
          cfg.query.rank_floor,
          "rank-master",
          cfg.on_select_rank_floor,
        ),
      ]),
      html.div([attribute.class("hg-scope-group hg-segmented")], [
        html.span([attribute.class("hg-muted")], [html.text("MIN")]),
        sample_btn(1, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(5, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(20, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(50, cfg.query.min_sample, cfg.on_select_min_sample),
      ]),
      view_more_filters_toggle(cfg),
    ]),
    view_more_filters(cfg),
    view_sub_filter_bar(cfg),
    primitives.clean_sample_chip(
      cfg.query,
      "clean-sample",
      cfg.on_toggle_clean_sample,
    ),
    case cfg.query.filters {
      [] -> view_dynamic_quick_start(cfg)
      filters ->
        html.div(
          [attribute.class("hg-pill-row")],
          list.index_map(filters, fn(filter, idx) {
            view_filter_pill(filter, idx, cfg.on_remove_filter)
          }),
        )
    },
  ])
}

fn view_more_filters_toggle(cfg: ViewConfig(msg)) -> Element(msg) {
  html.button(
    [
      attribute.type_("button"),
      attribute.classes([
        #("hg-tab hg-explorer-more", True),
        #("hg-tab--active", cfg.filters_more_open),
      ]),
      attribute.attribute("aria-expanded", case cfg.filters_more_open {
        True -> "true"
        False -> "false"
      }),
      attribute.attribute("aria-controls", "hg-explorer-more-filters"),
      attribute.attribute("data-test-id", "explorer-more-filters"),
      event.on_click(cfg.on_toggle_more_filters),
    ],
    [html.text("MORE FILTERS ▾")],
  )
}

fn view_more_filters(cfg: ViewConfig(msg)) -> Element(msg) {
  case cfg.filters_more_open {
    False -> element.none()
    True ->
      html.div(
        [
          attribute.id("hg-explorer-more-filters"),
          attribute.class("hg-explorer-more-panel"),
          attribute.attribute("role", "group"),
          attribute.attribute("aria-label", "More Explorer filters"),
        ],
        [
          html.div([attribute.class("hg-scope-group hg-segmented")], [
            html.span([attribute.class("hg-muted")], [html.text("PATCH")]),
            patch_btn(
              "LIVE " <> cfg.active_patch,
              Some(cfg.active_patch),
              cfg.selected_patch,
              "patch-live",
              cfg.on_select_patch,
            ),
            patch_btn(
              "ALL",
              None,
              cfg.selected_patch,
              "patch-all",
              cfg.on_select_patch,
            ),
          ]),
          html.div(
            [
              attribute.class("hg-scope-group hg-segmented"),
              attribute.attribute("data-test-id", "explorer-region-group"),
            ],
            [
              html.span([attribute.class("hg-muted")], [html.text("REGION")]),
              ..list.map(["ALL", ..domain.platform_regions], fn(reg) {
                html.button(
                  [
                    attribute.class(case cfg.region == reg {
                      True -> "hg-tab hg-tab--active"
                      False -> "hg-tab"
                    }),
                    attribute.attribute(
                      "data-test-id",
                      "exp-region-" <> string.lowercase(reg),
                    ),
                    event.on_click(cfg.on_select_region(reg)),
                  ],
                  [html.text(reg)],
                )
              })
            ],
          ),
          html.button(
            [
              attribute.class(case cfg.show_trends {
                True -> "hg-tab hg-tab--active"
                False -> "hg-tab"
              }),
              attribute.attribute("data-test-id", "explorer-trends-toggle"),
              event.on_click(cfg.on_toggle_trends),
            ],
            [html.text("TRENDS")],
          ),
        ],
      )
  }
}

/// Dynamically builds Quick Start buttons from top-performing units and traits
/// in the live comps cohort, falling back cleanly when no comps are loaded yet.
fn view_dynamic_quick_start(cfg: ViewConfig(msg)) -> Element(msg) {
  let top_units =
    cfg.comps_response.comps
    |> list.fold([], fn(acc, comp) {
      case
        list.any(acc, fn(pair: #(String, String)) {
          pair.1 == comp.primary_carry_id
        })
      {
        True -> acc
        False -> {
          let label = case
            list.find(comp.units, fn(u) { u.unit_id == comp.primary_carry_id })
          {
            Ok(u) -> u.display_name
            Error(_) -> clean_entity_name(comp.primary_carry_id)
          }
          list.append(acc, [#(label, comp.primary_carry_id)])
        }
      }
    })
    |> list.take(3)

  let top_traits =
    cfg.comps_response.comps
    |> list.fold([], fn(acc, comp) {
      case
        list.any(acc, fn(item: #(String, String, Int)) {
          item.1 == comp.primary_trait_id
        })
      {
        True -> acc
        False -> {
          let #(tname, tier) = case comp.traits {
            [first, ..] -> #(first.display_name, first.tier_level)
            [] -> #(clean_entity_name(comp.primary_trait_id), 2)
          }
          list.append(acc, [
            #(
              tname <> " " <> int.to_string(tier) <> "+",
              comp.primary_trait_id,
              tier,
            ),
          ])
        }
      }
    })
    |> list.take(2)

  let buttons = case top_units, top_traits {
    [], [] -> [
      preset_unit_btn("Ahri", "TFT19_Ahri", cfg.on_add_guided_filter),
      preset_unit_btn("Ezreal", "TFT19_Ezreal", cfg.on_add_guided_filter),
      preset_unit_btn("Smeech", "TFT19_Smeech", cfg.on_add_guided_filter),
      preset_unit_btn("Sona", "TFT19_Sona", cfg.on_add_guided_filter),
      preset_trait_btn("K/DA 3+", "TFT19_KDA", 3, cfg.on_add_guided_filter),
    ]
    us, ts ->
      list.append(
        list.map(us, fn(u) {
          preset_unit_btn(u.0, u.1, cfg.on_add_guided_filter)
        }),
        list.map(ts, fn(t) {
          preset_trait_btn(t.0, t.1, t.2, cfg.on_add_guided_filter)
        }),
      )
  }

  html.div(
    [
      attribute.class("hg-preset-row"),
      attribute.attribute("data-test-id", "explorer-quick-presets"),
    ],
    [
      html.span([attribute.class("num hg-muted")], [
        html.text("TOP PERFORMING"),
      ]),
      ..buttons
    ],
  )
}

/// Computes an inline Tab-autocomplete suggestion for the last token of the
/// Explorer Filter DSL input across Set 19 units, items, traits, and augments.
pub fn autocomplete_suggestion(
  input: String,
  catalog: CatalogMetadata,
) -> Option(String) {
  let trimmed_end = string.trim_end(input)
  case trimmed_end == "" || string.ends_with(input, " ") {
    True -> None
    False -> {
      let parts = string.split(trimmed_end, " ")
      case list.reverse(parts) {
        [] -> None
        [last, ..rev_prefix] -> {
          let prefix = case rev_prefix {
            [] -> ""
            _ -> string.join(list.reverse(rev_prefix), " ") <> " "
          }
          case match_dsl_token(last, catalog) {
            Some(completed) if completed != last ->
              Some(prefix <> completed <> " ")
            _ -> None
          }
        }
      }
    }
  }
}

fn match_dsl_token(token: String, catalog: CatalogMetadata) -> Option(String) {
  let lower = string.lowercase(token)
  case
    string.starts_with(lower, "item:"),
    string.starts_with(lower, "!item:"),
    string.starts_with(lower, "trait:"),
    string.starts_with(lower, "!trait:"),
    string.starts_with(lower, "aug:"),
    string.starts_with(lower, "!aug:")
  {
    True, _, _, _, _, _ ->
      find_item_slug(string.drop_start(lower, 5), catalog)
      |> option.map(fn(s) { "item:" <> s })
    _, True, _, _, _, _ ->
      find_item_slug(string.drop_start(lower, 6), catalog)
      |> option.map(fn(s) { "!item:" <> s })
    _, _, True, _, _, _ ->
      find_trait_slug(string.drop_start(lower, 6), catalog)
      |> option.map(fn(s) { "trait:" <> s })
    _, _, _, True, _, _ ->
      find_trait_slug(string.drop_start(lower, 7), catalog)
      |> option.map(fn(s) { "!trait:" <> s })
    _, _, _, _, True, _ ->
      find_augment_slug(string.drop_start(lower, 4), catalog)
      |> option.map(fn(s) { "aug:" <> s })
    _, _, _, _, _, True ->
      find_augment_slug(string.drop_start(lower, 5), catalog)
      |> option.map(fn(s) { "!aug:" <> s })
    _, _, _, _, _, _ -> {
      let #(sign, raw_needle) = case
        string.starts_with(lower, "+"),
        string.starts_with(lower, "!")
      {
        True, _ -> #("+", string.drop_start(lower, 1))
        _, True -> #("!", string.drop_start(lower, 1))
        _, _ -> #("+", lower)
      }
      case string.length(raw_needle) < 2 {
        True -> None
        False ->
          find_unit_slug(raw_needle, catalog)
          |> option.map(fn(s) { sign <> s })
      }
    }
  }
}

fn slugify(raw: String) -> String {
  raw
  |> string.lowercase
  |> string.replace("tft19_", "")
  |> string.replace("tft_item_", "")
  |> string.replace(" ", "")
  |> string.replace("'", "")
  |> string.replace("/", "")
}

fn find_unit_slug(needle: String, catalog: CatalogMetadata) -> Option(String) {
  let from_cat =
    list.find(catalog.units, fn(u) {
      string.starts_with(slugify(u.name), needle)
      || string.starts_with(slugify(u.api_name), needle)
    })
  case from_cat {
    Ok(u) -> Some(slugify(u.name))
    Error(_) ->
      case
        list.find(unit_intel.all_set19_units(), fn(u) {
          string.starts_with(slugify(u.name), needle)
        })
      {
        Ok(u) -> Some(slugify(u.name))
        Error(_) -> None
      }
  }
}

fn find_item_slug(needle: String, catalog: CatalogMetadata) -> Option(String) {
  case needle == "" {
    True -> None
    False ->
      case
        list.find(set19_catalog.all_set19_items(), fn(i) {
          string.starts_with(slugify(i.name), needle)
          || string.contains(slugify(i.name), needle)
        })
      {
        Ok(i) -> Some(slugify(i.name))
        Error(_) ->
          case
            list.find(catalog.items, fn(i) {
              string.contains(slugify(i.name), needle)
            })
          {
            Ok(i) -> Some(slugify(i.name))
            Error(_) -> None
          }
      }
  }
}

fn find_trait_slug(needle: String, catalog: CatalogMetadata) -> Option(String) {
  case needle == "" {
    True -> None
    False ->
      case
        list.find(set19_catalog.all_set19_trait_names(), fn(t) {
          string.starts_with(slugify(t), needle)
        })
      {
        Ok(t) -> Some(slugify(t))
        Error(_) ->
          case
            list.find(catalog.traits, fn(t) {
              string.starts_with(slugify(t.name), needle)
            })
          {
            Ok(t) -> Some(slugify(t.name))
            Error(_) -> None
          }
      }
  }
}

fn find_augment_slug(
  needle: String,
  catalog: CatalogMetadata,
) -> Option(String) {
  case needle == "" {
    True -> None
    False ->
      case
        list.find(catalog.augments, fn(a) {
          string.contains(slugify(a.name), needle)
          || string.contains(slugify(a.api_name), needle)
        })
      {
        Ok(a) -> Some(slugify(a.name))
        Error(_) -> None
      }
  }
}

fn preset_unit_btn(
  label: String,
  unit_id: String,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-tab"),
      attribute.attribute("data-test-id", "preset-" <> unit_id),
      event.on_click(
        on_add(
          domain.HasUnit(
            unit_id,
            domain.IntBounds(None, None),
            domain.IntBounds(None, None),
            [],
            [],
          ),
        ),
      ),
    ],
    [html.text("+" <> label)],
  )
}

fn preset_trait_btn(
  label: String,
  trait_id: String,
  tier: Int,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-tab"),
      attribute.attribute("data-test-id", "preset-" <> trait_id),
      event.on_click(on_add(domain.HasTrait(trait_id, tier, None))),
    ],
    [html.text("+" <> label)],
  )
}

pub fn view_filter_pill(
  filter: ExplorerFilter,
  idx: Int,
  on_remove: fn(Int) -> msg,
) -> Element(msg) {
  let label =
    query_parser.format_filter(filter)
    |> string.replace("TFT19_", "")
    |> string.replace("TFT_Item_", "")
    |> string.replace("tft19_augment_", "")
  let is_exclude = case filter {
    ExcludeUnit(_) | ExcludeTrait(_) | ExcludeItem(_) | ExcludeAugment(_) ->
      True
    domain.ItemFamilyFilter(_, excluded) -> excluded
    _ -> False
  }
  primitives.filter_pill(label, is_exclude, on_remove(idx))
}

fn view_unit_intel_card(cfg: ViewConfig(msg)) -> Element(msg) {
  let focused_unit_id =
    list.find_map(cfg.query.filters, fn(f) {
      case f {
        domain.HasUnit(uid, _, _, _, _) -> Ok(uid)
        _ -> Error(Nil)
      }
    })
  case focused_unit_id {
    Error(_) -> element.none()
    Ok(uid) ->
      case unit_intel.analyze(uid) {
        None -> element.none()
        Some(intel) ->
          html.section(
            [
              attribute.class("hg-unit-intel-card"),
              attribute.attribute("data-test-id", "explorer-unit-intel"),
            ],
            [
              html.div([attribute.class("hg-hud-card-head")], [
                html.div([attribute.class("hg-entity-cell")], [
                  icons.unit_portrait(intel.name, "", intel.cost, 2),
                  html.span([attribute.class("hg-detail-title")], [
                    html.text(intel.name),
                  ]),
                  html.span([attribute.class("num hg-arch-badge")], [
                    html.text(intel.role_label),
                  ]),
                ]),
                html.div(
                  [attribute.class("hg-comp-traits")],
                  list.map(intel.core_traits, fn(pair) {
                    let #(tname, bps) = pair
                    let bp_str =
                      bps |> list.map(int.to_string) |> string.join("/")
                    html.span([attribute.class("hg-trait-badge")], [
                      html.span([], [html.text(tname)]),
                      html.span([attribute.class("num hg-muted")], [
                        html.text("· " <> bp_str),
                      ]),
                    ])
                  }),
                ),
              ]),
              html.div([attribute.class("hg-unit-intel-grid")], [
                html.div([attribute.class("hg-intel-col")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("PLAY WITH (PARTNER UNITS)"),
                  ]),
                  html.div(
                    [attribute.class("hg-comp-units")],
                    list.map(intel.partner_units, fn(p) {
                      html.button(
                        [
                          attribute.class("hg-intel-partner-btn"),
                          attribute.attribute(
                            "data-test-id",
                            "intel-partner-" <> p.unit_id,
                          ),
                          event.on_click(
                            cfg.on_add_guided_filter(
                              domain.HasUnit(
                                p.unit_id,
                                domain.IntBounds(None, None),
                                domain.IntBounds(None, None),
                                [],
                                [],
                              ),
                            ),
                          ),
                        ],
                        [
                          icons.unit_portrait(p.name, "", p.cost, 1),
                          html.span([attribute.class("num hg-muted")], [
                            html.text(p.name),
                          ]),
                        ],
                      )
                    }),
                  ),
                ]),
                html.div([attribute.class("hg-intel-col")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("BEST 3-ITEM COMBOS (PAIRED BIS)"),
                  ]),
                  html.div(
                    [attribute.class("hg-bis-list")],
                    list.map(intel.best_item_combos, fn(combo) {
                      let #(title, items) = combo
                      html.div([attribute.class("hg-bis-row")], [
                        html.span([attribute.class("hg-comp-name")], [
                          html.text(title),
                        ]),
                        icons.bis_item_strip(
                          list.map(items, fn(it) { #(it, "") }),
                        ),
                      ])
                    }),
                  ),
                ]),
                html.div([attribute.class("hg-intel-col")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("BEST ORNN ARTIFACTS"),
                  ]),
                  html.div(
                    [attribute.class("hg-bis-list")],
                    list.map(intel.best_artifacts, fn(art) {
                      let #(art_name, note) = art
                      html.div(
                        [
                          attribute.class("hg-bis-row"),
                          attribute.attribute("title", note),
                        ],
                        [
                          html.span([attribute.class("hg-bis-name")], [
                            icons.item_icon(art_name, ""),
                            html.span([], [html.text(art_name)]),
                          ]),
                          html.span([attribute.class("hg-muted")], [
                            html.text(note),
                          ]),
                        ],
                      )
                    }),
                  ),
                ]),
              ]),
            ],
          )
      }
  }
}

fn view_explorer_table(cfg: ViewConfig(msg)) -> Element(msg) {
  case cfg.loading, cfg.response.rows {
    // Screen-flash fix: a re-query (RANK / MIN / pivot switch) from an empty
    // prior cohort keeps the previous honest empty state on screen; only the
    // initial boot (no response yet) shows the skeleton.
    True, [] ->
      case cfg.has_prior_response {
        True -> view_empty_cohort(cfg)
        False ->
          primitives.result_skeleton(
            case cfg.waiting_long {
              True -> "Still working…"
              False -> "Loading Explorer results"
            },
            8,
            8,
          )
      }
    False, [] -> view_empty_cohort(cfg)
    _, raw_rows -> {
      let rows =
        apply_sub_filter(
          cfg.loaded_pivot,
          cfg.sub_filter,
          raw_rows,
          cfg.catalog,
        )
      case rows {
        [] ->
          html.div([attribute.class("hg-empty-action-wrap")], [
            primitives.lumen_empty_state(
              LumenSleeping,
              "NO ROWS IN THIS SUB-FILTER",
              "Switch back to ALL or broaden your filters to see matching entities.",
            ),
            html.button(
              [
                attribute.class("hg-tab hg-tab--active"),
                attribute.attribute("data-test-id", "subfilter-reset-btn"),
                event.on_click(cfg.on_select_sub_filter("all")),
              ],
              [html.text("SHOW ALL")],
            ),
          ])
        _ -> {
          let bh_survivors =
            stats.bh_significant_buckets(rows, stats.default_bh_q)
          keyed.element("table", [attribute.class("hg-table")], [
            #(
              "header",
              html.thead([], [
                html.tr([], [
                  html.th([], [html.text("Entity (click row to drill down)")]),
                  sort_header(
                    "Place",
                    SortByAvgPlace,
                    cfg.query.sort_by,
                    cfg.on_select_sort,
                  ),
                  sort_header(
                    "Delta",
                    SortByDelta,
                    cfg.query.sort_by,
                    cfg.on_select_sort,
                  ),
                  html.th([], [html.text("Adjusted")]),
                  sort_header(
                    "Top 4",
                    SortByTop4Rate,
                    cfg.query.sort_by,
                    cfg.on_select_sort,
                  ),
                  sort_header(
                    "Win %",
                    SortByWinRate,
                    cfg.query.sort_by,
                    cfg.on_select_sort,
                  ),
                  html.th([], [html.text("Dist")]),
                  sort_header(
                    "n",
                    SortBySampleSize,
                    cfg.query.sort_by,
                    cfg.on_select_sort,
                  ),
                  html.th([], [html.text("Pick %")]),
                ]),
              ]),
            ),
            #(
              int.to_string(cfg.response_revision),
              keyed.element(
                "tbody",
                [],
                list.map(rows, fn(row) {
                  #(
                    row.entity_id,
                    view_stat_row(
                      row,
                      list.contains(bh_survivors, row.entity_id),
                      cfg,
                    ),
                  )
                }),
              ),
            ),
          ])
        }
      }
    }
  }
}

/// Honest zero-cohort states: the Riot-TOS restricted notice for public
/// augment stats, or the no-matching-rows guide with RESET FILTERS. Rendered
/// both when the loaded cohort is empty and while a re-query is in flight so
/// the workspace never flashes to a boot-time loading screen mid-session.
fn view_empty_cohort(cfg: ViewConfig(msg)) -> Element(msg) {
  case cfg.query.scope == PublicRiotApi && cfg.query.pivot == ByAugment {
    True ->
      html.div([attribute.class("hg-empty-action-wrap")], [
        primitives.lumen_empty_state(
          LumenObservant,
          "PUBLIC AUGMENT STATS RESTRICTED (RIOT TOS)",
          "Per Riot policy, augment stats are only available in Local Personal or Group scopes.",
        ),
        html.div([attribute.class("hg-scope-group hg-segmented")], [
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "empty-switch-units"),
              event.on_click(cfg.on_select_pivot(ByUnit)),
            ],
            [html.text("VIEW PUBLIC UNITS")],
          ),
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "empty-switch-local"),
              event.on_click(cfg.on_select_scope(LocalPersonal)),
            ],
            [html.text("SWITCH TO LOCAL PERSONAL")],
          ),
        ]),
      ])
    False if cfg.game_mode != AllModes && cfg.response.baseline_games == 0 ->
      primitives.queue_empty_state(cfg.game_mode)
    False ->
      html.div([attribute.class("hg-empty-action-wrap")], [
        primitives.lumen_empty_state(
          LumenSleeping,
          "NO MATCHING COHORT ROWS",
          "Try lowering Min Sample (n>=1), switching pivot, or clearing active filters.",
        ),
        case cfg.query.filters {
          [] -> element.none()
          _ ->
            html.button(
              [
                attribute.class("hg-tab hg-tab--active"),
                event.on_click(cfg.on_clear_filters),
              ],
              [html.text("RESET FILTERS")],
            )
        },
      ])
  }
}

fn view_sub_filter_bar(cfg: ViewConfig(msg)) -> Element(msg) {
  let options = case cfg.query.pivot {
    ByItem -> [
      #("ALL", "all"),
      #("REGULAR", "regular"),
      #("ARTIFACTS", "artifact"),
      #("RADIANT", "radiant"),
      #("EMBLEMS", "emblem"),
      #("SUPPORT", "support"),
    ]
    ByTrait -> [
      #("ALL", "all"),
      #("BRONZE", "bronze"),
      #("SILVER", "silver"),
      #("GOLD", "gold"),
      #("PRISMATIC", "prismatic"),
    ]
    ByAugment -> [
      #("ALL", "all"),
      #("SILVER", "silver"),
      #("GOLD", "gold"),
      #("PRISMATIC", "prismatic"),
    ]
    ByUnit | ByHolder(_) -> [
      #("ALL", "all"),
      #("1g", "1"),
      #("2g", "2"),
      #("3g", "3"),
      #("4g", "4"),
      #("5g", "5"),
      #("7g", "7"),
    ]
    ByCarryTrio(_) -> []
  }
  case options {
    [] -> element.none()
    opts ->
      html.div(
        [
          attribute.class("hg-scope-group hg-segmented"),
          attribute.attribute("data-test-id", "explorer-sub-filters"),
        ],
        [
          html.span([attribute.class("hg-muted")], [html.text("FILTER")]),
          ..list.map(opts, fn(pair) {
            let #(label, val) = pair
            let active = cfg.sub_filter == val
            html.button(
              [
                attribute.class(case active {
                  True -> "hg-tab hg-tab--active"
                  False -> "hg-tab"
                }),
                attribute.attribute("data-test-id", "subfilter-" <> val),
                event.on_click(cfg.on_select_sub_filter(val)),
              ],
              [html.text(label)],
            )
          })
        ],
      )
  }
}

fn apply_sub_filter(
  pivot: PivotDimension,
  sub_filter: String,
  rows: List(StatBucket),
  catalog: CatalogMetadata,
) -> List(StatBucket) {
  case sub_filter {
    "" | "all" -> rows
    want ->
      list.filter(rows, fn(row) {
        case pivot {
          ByItem -> {
            let cat =
              set19_catalog.classify_item(row.entity_id, row.display_name)
            set19_catalog.item_category_to_string(cat) == want
          }
          ByTrait -> {
            let #(trait_id, bp) = case string.split(row.entity_id, ":") {
              [id, t_str] ->
                case int.parse(t_str) {
                  Ok(t) -> #(id, t)
                  Error(_) -> #(id, 1)
                }
              _ -> #(row.entity_id, 1)
            }
            let name = case
              list.find(catalog.traits, fn(t) {
                string.lowercase(t.api_name) == string.lowercase(trait_id)
              })
            {
              Ok(t) -> t.name
              Error(_) -> clean_entity_name(trait_id)
            }
            let tier = set19_catalog.trait_tier_for_count(name, bp)
            set19_catalog.trait_tier_to_string(tier) == want
          }
          ByAugment -> {
            let tier = case
              list.find(catalog.augments, fn(a) {
                string.lowercase(a.api_name) == string.lowercase(row.entity_id)
              })
            {
              Ok(a) -> string.lowercase(a.tier)
              Error(_) -> "silver"
            }
            tier == want
          }
          ByUnit | ByHolder(_) -> {
            let lower_id = string.lowercase(row.entity_id)
            let cost = case
              list.find(catalog.units, fn(u) {
                string.lowercase(u.api_name) == lower_id
              })
            {
              Ok(u) -> u.cost
              Error(_) ->
                case
                  list.find(unit_intel.all_set19_units(), fn(u) {
                    string.lowercase(u.unit_id) == lower_id
                  })
                {
                  Ok(u) -> u.cost
                  Error(_) -> 0
                }
            }
            int.to_string(cost) == want
          }
          ByCarryTrio(_) -> True
        }
      })
  }
}

fn sort_header(
  label: String,
  col: SortColumn,
  active: SortColumn,
  on_sort: fn(SortColumn) -> msg,
) -> Element(msg) {
  let cls = case col == active {
    True -> "hg-sort-btn hg-sort-btn--active"
    False -> "hg-sort-btn"
  }
  html.th([], [
    html.button([attribute.class(cls), event.on_click(on_sort(col))], [
      html.text(label),
    ]),
  ])
}

/// Enter opens the drill-down view for keyboard users, mirroring the row's
/// click handler. Rows are never text inputs, so no typing guard is needed;
/// the failure placeholder handler is never dispatched (failed decodes are
/// dropped by the runtime, as in the HUD's roving tabindex).
fn row_enter_action(msg: msg) -> attribute.Attribute(msg) {
  event.advanced("keydown", {
    use key <- decode.field("key", decode.string)
    case key {
      "Enter" -> decode.success(event.handler(msg, True, True))
      _ -> decode.failure(event.handler(msg, False, False), "Enter")
    }
  })
}

fn view_stat_row(
  row: StatBucket,
  above_noise: Bool,
  cfg: ViewConfig(msg),
) -> Element(msg) {
  let base_cls = case primitives.low_sample_row_class(row.sample_size) {
    "" -> "hg-row--clickable hg-rise"
    low -> "hg-row--clickable hg-rise " <> low
  }
  let dash_cell = html.td([attribute.class("num hg-muted")], [html.text("—")])
  let metric_cells = case row.sample_size == 0 {
    True -> [
      dash_cell,
      dash_cell,
      dash_cell,
      dash_cell,
      dash_cell,
      dash_cell,
    ]
    False -> [
      primitives.stat_cell(row.avg_place),
      html.td([attribute.class("num")], [primitives.delta_badge(row.delta)]),
      primitives.shrunk_stat_cell(
        row.avg_place,
        row.shrunk_place,
        row.sample_size,
        row.ci95,
        row.worst_case,
      ),
      primitives.pct_wilson_cell(row.top4_rate, row.sample_size),
      primitives.pct_wilson_cell(row.win_rate, row.sample_size),
      html.td([attribute.class("num")], [
        primitives.placement_bar(row.top4_rate, row.win_rate),
      ]),
    ]
  }
  html.tr(
    [
      attribute.class(base_cls),
      attribute.attribute("data-test-id", "row-" <> row.entity_id),
      // Keyboard parity: rows are focusable and Enter drills down exactly
      // like a click (WCAG 2.1.1).
      attribute.tabindex(0),
      event.on_click(cfg.on_drill_down(row.entity_id)),
      row_enter_action(cfg.on_drill_down(row.entity_id)),
    ],
    list.flatten([
      [
        html.td([], [
          html.div([attribute.class("hg-entity-cell")], [
            view_entity_cell(
              cfg.loaded_pivot,
              row,
              cfg.catalog,
              cfg.comps_response,
            ),
            case above_noise {
              True -> primitives.above_noise_chip()
              False -> element.none()
            },
          ]),
        ]),
      ],
      metric_cells,
      [
        sample_cell(row.sample_size),
        case row.sample_size {
          0 -> dash_cell
          _ -> primitives.pct_cell(row.pick_rate)
        },
      ],
    ]),
  )
}

/// Sample-size cell with the crisp LOW badge for n < 50 (T-068 parity) and
/// MDE-aware tooltip (T-134).
fn sample_cell(n: Int) -> Element(msg) {
  let is_low = primitives.low_sample_row_class(n) != ""
  let mde_tip = stats.mde_sample_label(n)
  html.td(
    [
      attribute.class("num hg-sample-cell"),
      attribute.attribute("title", mde_tip),
    ],
    [
      html.span([attribute.class("hg-sample-val")], [
        html.span([attribute.class("num")], [html.text(int.to_string(n))]),
        case is_low {
          True ->
            html.span(
              [
                attribute.class("num hg-low-n-badge"),
                attribute.attribute("title", mde_tip),
              ],
              [html.text("LOW")],
            )
          False -> element.none()
        },
      ]),
    ],
  )
}

fn view_entity_cell(
  pivot: PivotDimension,
  row: StatBucket,
  catalog: CatalogMetadata,
  comps: CompsResponse,
) -> Element(msg) {
  case pivot {
    ByUnit | ByHolder(_) -> {
      let lower_id = string.lowercase(row.entity_id)
      let #(name, icon_url, cost) = case
        list.find(catalog.units, fn(u) {
          string.lowercase(u.api_name) == lower_id
        })
      {
        Ok(u) -> #(u.name, u.icon, u.cost)
        Error(_) -> #(clean_entity_name(row.display_name), "", 3)
      }
      let bis_items = find_unit_bis_items(comps, row.entity_id)
      html.div([attribute.class("hg-entity-cell")], [
        icons.unit_portrait(name, icon_url, cost, 1),
        html.span([], [html.text(name)]),
        case bis_items {
          [] -> element.none()
          items -> icons.bis_item_strip(items)
        },
      ])
    }

    ByItem -> {
      let lower_id = string.lowercase(row.entity_id)
      let #(name, icon_url) = case
        list.find(catalog.items, fn(i) {
          string.lowercase(i.api_name) == lower_id
        })
      {
        Ok(i) -> #(i.name, i.icon)
        Error(_) ->
          case
            list.find(set19_catalog.all_set19_items(), fn(i) {
              string.lowercase(i.api_name) == lower_id
            })
          {
            Ok(i) -> #(i.name, "")
            Error(_) -> #(clean_entity_name(row.display_name), "")
          }
      }
      html.div([attribute.class("hg-entity-cell")], [
        icons.item_icon(name, icon_url),
        html.span([], [html.text(name)]),
      ])
    }

    ByTrait -> {
      let #(trait_id, tier_level) = case string.split(row.entity_id, ":") {
        [id, t_str] ->
          case int.parse(t_str) {
            Ok(t) -> #(id, t)
            Error(_) -> #(id, 1)
          }
        _ -> #(row.entity_id, 1)
      }
      let #(name, icon_url) = case
        list.find(catalog.traits, fn(t) {
          string.lowercase(t.api_name) == string.lowercase(trait_id)
        })
      {
        Ok(t) -> #(t.name, t.icon)
        Error(_) -> #(clean_entity_name(row.display_name), "")
      }
      html.div([attribute.class("hg-entity-cell")], [
        icons.trait_badge(name, icon_url, tier_level),
      ])
    }

    ByAugment -> {
      let #(name, badge_tier) = case
        list.find(catalog.augments, fn(a) {
          string.lowercase(a.api_name) == string.lowercase(row.entity_id)
        })
      {
        Ok(a) -> #(a.name, case a.tier {
          "prismatic" -> PrismaticBadge
          "gold" -> GoldBadge
          _ -> SilverBadge
        })
        Error(_) -> #(row.display_name, SilverBadge)
      }
      html.div([attribute.class("hg-entity-cell")], [
        icons.augment_badge(name, "", badge_tier),
      ])
    }

    ByCarryTrio(_) -> {
      let item_pairs =
        string.split(row.entity_id, "+")
        |> list.map(fn(item_id) {
          case list.find(catalog.items, fn(i) { i.api_name == item_id }) {
            Ok(i) -> #(i.name, i.icon)
            Error(_) -> #(item_id, "")
          }
        })
      html.div([attribute.class("hg-entity-cell")], [
        icons.bis_item_strip(item_pairs),
        html.span([], [html.text(row.display_name)]),
      ])
    }
  }
}

fn clean_entity_name(raw: String) -> String {
  case string.split(raw, "_") {
    [] -> raw
    parts ->
      case list.last(parts) {
        Ok(last) -> last
        Error(_) -> raw
      }
  }
}

fn find_unit_bis_items(
  comps: CompsResponse,
  unit_id: String,
) -> List(#(String, String)) {
  comps.comps
  |> list.flat_map(fn(c) { c.units })
  |> list.find(fn(u) { u.unit_id == unit_id && u.bis_items != [] })
  |> fn(res) {
    case res {
      Ok(u) -> list.map(u.bis_items, fn(i) { #(i.display_name, i.icon_path) })
      Error(_) -> []
    }
  }
}

fn view_trends_strip(cfg: ViewConfig(msg)) -> Element(msg) {
  let sub_rows =
    apply_sub_filter(
      cfg.loaded_pivot,
      cfg.sub_filter,
      cfg.response.rows,
      cfg.catalog,
    )
  let observed_rows = list.filter(sub_rows, fn(r) { r.sample_size >= 5 })
  case cfg.show_trends, observed_rows {
    False, _ | _, [] -> element.none()
    True, rows -> {
      let gainers =
        rows
        |> list.sort(fn(a, b) { float.compare(a.delta, b.delta) })
        |> list.take(3)
      let fallers =
        rows
        |> list.sort(fn(a, b) { float.compare(b.delta, a.delta) })
        |> list.take(3)
      html.section(
        [
          attribute.class("hg-unit-intel-card"),
          attribute.attribute("data-test-id", "explorer-trends-strip"),
        ],
        [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text(
                "PATCH "
                <> option.unwrap(cfg.selected_patch, cfg.active_patch)
                <> " · "
                <> cfg.region
                <> " DELTA TRENDS",
              ),
            ]),
            html.span([attribute.class("num hg-muted")], [
              html.text("CLICK ANY ENTITY TO DRILL DOWN"),
            ]),
          ]),
          html.div([attribute.class("hg-unit-intel-grid")], [
            html.div([attribute.class("hg-intel-col")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("TOP GAINERS (BEST DELTA)"),
              ]),
              html.div(
                [attribute.class("hg-bis-list")],
                list.map(gainers, fn(r) { view_trend_row(r, cfg.on_drill_down) }),
              ),
            ]),
            html.div([attribute.class("hg-intel-col")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("BIGGEST FALLERS (WORST DELTA)"),
              ]),
              html.div(
                [attribute.class("hg-bis-list")],
                list.map(fallers, fn(r) { view_trend_row(r, cfg.on_drill_down) }),
              ),
            ]),
          ]),
        ],
      )
    }
  }
}

fn view_trend_row(
  row: StatBucket,
  on_drill: fn(String) -> msg,
) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-played-row"),
      event.on_click(on_drill(row.entity_id)),
    ],
    [
      html.span([], [html.text(clean_entity_name(row.display_name))]),
      html.span([attribute.class("hg-bis-metrics")], [
        primitives.delta_badge(row.delta),
        html.span([attribute.class("num hg-muted")], [
          html.text("n=" <> int.to_string(row.sample_size)),
        ]),
      ]),
    ],
  )
}

fn view_share_code_panel(cfg: ViewConfig(msg)) -> Element(msg) {
  let code =
    encode_share_view(ShareView(
      query: cfg.query,
      region: cfg.region,
      mode: cfg.game_mode,
      sub_filter: cfg.sub_filter,
    ))
  let copy_btn = fn(label: String, text: String, test_id: String) {
    html.button(
      [
        attribute.type_("button"),
        attribute.class("hg-tab"),
        attribute.attribute("data-test-id", test_id),
        event.on_click(cfg.on_copy(text)),
      ],
      [
        html.text(case cfg.last_copied == text && text != "" {
          True -> "COPIED"
          False -> label
        }),
      ],
    )
  }
  html.div(
    [
      attribute.class("hg-bookmark-form"),
      attribute.attribute("data-test-id", "explorer-share-panel"),
    ],
    [
      html.span([attribute.class("num hg-section-label")], [
        html.text("SHARE VIEW CODE"),
      ]),
      html.input([
        attribute.class("hg-cmd-input hg-bookmark-input"),
        attribute.attribute("data-test-id", "share-code-current"),
        attribute.readonly(True),
        attribute.value(code),
      ]),
      html.div([attribute.class("hg-bookmark-controls")], [
        copy_btn("COPY CODE", code, "share-copy-code"),
        copy_btn("COPY LINK", cfg.share_url, "share-copy-link"),
      ]),
      html.form(
        [
          attribute.class("hg-bookmark-controls"),
          attribute.attribute("data-test-id", "share-code-form"),
          event.on_submit(fn(_) { cfg.on_load_share_code }),
        ],
        [
          html.input([
            attribute.class("hg-cmd-input hg-bookmark-input"),
            attribute.attribute("data-test-id", "share-code-input"),
            attribute.placeholder("Paste HG2|... code or link"),
            attribute.value(cfg.share_code_input),
            event.on_input(cfg.on_share_code_input),
          ]),
          html.button(
            [
              attribute.type_("submit"),
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "share-code-load-btn"),
            ],
            [html.text("LOAD")],
          ),
        ],
      ),
      // T-149: an invalid code shows the shared error strip, not a quiet pill.
      case cfg.share_error {
        Some(err) ->
          html.div([attribute.attribute("data-test-id", "share-code-error")], [
            primitives.error_strip(
              err,
              cfg.on_load_share_code,
              cfg.error_controls,
            ),
          ])
        None -> element.none()
      },
    ],
  )
}

/// T-149: everything needed to restore an Explorer view from a URL.
pub type ShareView {
  ShareView(
    query: ExplorerQuery,
    region: String,
    mode: GameMode,
    sub_filter: String,
  )
}

/// Encodes the full Explorer view as
/// `HG2|scope|mode|pivot|rank|min|patch|sort|sub|region|filters`
/// (`patch` is `live` when the view follows the live patch).
pub fn encode_share_view(v: ShareView) -> String {
  let q = v.query
  let pivot_s = case q.pivot {
    ByUnit -> "unit"
    ByItem -> "item"
    ByTrait -> "trait"
    ByAugment -> "augment"
    ByCarryTrio(_) -> "builds"
    ByHolder(_) -> "holders"
  }
  let rank_s = case q.rank_floor {
    AllRanks -> "all"
    EmeraldPlus -> "emerald"
    DiamondPlus -> "diamond"
    MasterPlus -> "master"
    domain.GrandmasterPlus -> "grandmaster"
    domain.Challenger -> "challenger"
  }
  let sort_s = case q.sort_by {
    SortByAvgPlace -> "avg"
    domain.SortByDelta -> "delta"
    domain.SortByTop4Rate -> "top4"
    domain.SortByWinRate -> "win"
    domain.SortBySampleSize -> "n"
  }
  let dsl =
    q.filters
    |> list.map(query_parser.format_filter)
    |> string.join(" ")
  string.join(
    [
      "HG2",
      domain.scope_to_string(q.scope),
      domain.game_mode_to_string(v.mode),
      pivot_s,
      rank_s,
      int.to_string(q.min_sample),
      option.unwrap(q.patch, "live"),
      sort_s,
      v.sub_filter,
      v.region,
      dsl,
    ],
    "|",
  )
}

/// Decodes an `HG2` code, or an older `HG1|scope|pivot|rank|min|region|filters`
/// code (mode ALL, live patch, default sort and sub-filter).
pub fn decode_share_view(raw: String) -> Result(ShareView, Nil) {
  case string.split(string.trim(raw), "|") {
    [
      "HG2",
      scope_s,
      mode_s,
      pivot_s,
      rank_s,
      min_s,
      patch_s,
      sort_s,
      sub_s,
      region_s,
      ..dsl_parts
    ] -> {
      let #(query, region) =
        decode_core(scope_s, pivot_s, rank_s, min_s, region_s, dsl_parts)
      let patch = case string.trim(patch_s) {
        "" | "live" -> None
        p -> Some(p)
      }
      let sort_by = case string.lowercase(sort_s) {
        "delta" -> domain.SortByDelta
        "top4" -> domain.SortByTop4Rate
        "win" -> domain.SortByWinRate
        "n" -> domain.SortBySampleSize
        _ -> SortByAvgPlace
      }
      let sub_filter = case string.trim(sub_s) {
        "" -> "all"
        sub -> sub
      }
      Ok(ShareView(
        query: domain.ExplorerQuery(..query, patch:, sort_by:),
        region:,
        mode: domain.game_mode_from_string(string.lowercase(mode_s)),
        sub_filter:,
      ))
    }
    ["HG1", scope_s, pivot_s, rank_s, min_s, region_s, ..dsl_parts] -> {
      let #(query, region) =
        decode_core(scope_s, pivot_s, rank_s, min_s, region_s, dsl_parts)
      Ok(ShareView(query:, region:, mode: domain.AllModes, sub_filter: "all"))
    }
    _ -> Error(Nil)
  }
}

fn decode_core(
  scope_s: String,
  pivot_s: String,
  rank_s: String,
  min_s: String,
  region_s: String,
  dsl_parts: List(String),
) -> #(ExplorerQuery, String) {
  let scope = case string.lowercase(scope_s) {
    "public_riot" -> PublicRiotApi
    "group_synced" -> GroupSynced
    _ -> LocalPersonal
  }
  let rank_floor = case string.lowercase(rank_s) {
    "emerald" -> EmeraldPlus
    "diamond" -> DiamondPlus
    "master" -> MasterPlus
    "grandmaster" -> domain.GrandmasterPlus
    "challenger" -> domain.Challenger
    _ -> AllRanks
  }
  let min_sample = case int.parse(min_s) {
    Ok(n) if n == 1 || n == 5 || n == 20 || n == 50 -> n
    _ -> 1
  }
  let clean_region = string.uppercase(string.trim(region_s))
  let region = case list.contains(domain.platform_regions, clean_region) {
    True -> clean_region
    False -> "ALL"
  }
  let filters = case string.trim(string.join(dsl_parts, "|")) {
    "" -> []
    dsl -> query_parser.parse_tokens(dsl)
  }
  let pivot = case string.lowercase(pivot_s) {
    "unit" -> ByUnit
    "item" -> ByItem
    "trait" -> ByTrait
    "holders" ->
      explorer_query.single_board_item_filter_id(filters)
      |> option.map(ByHolder)
      |> option.unwrap(ByUnit)
    "builds" ->
      case explorer_query.single_unit_filter_id(filters) {
        Some(unit_id) -> ByCarryTrio(unit_id)
        None -> ByItem
      }
    _ -> ByAugment
  }
  #(
    domain.ExplorerQuery(
      patch: None,
      rank_floor:,
      scope:,
      filters:,
      pivot:,
      min_sample:,
      sort_by: SortByAvgPlace,
    ),
    region,
  )
}
