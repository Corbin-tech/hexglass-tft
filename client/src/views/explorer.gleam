import api/client.{type CatalogMetadata}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/domain.{
  type CompsResponse, type DataScope, type ExplorerFilter, type ExplorerQuery,
  type ExplorerResponse, type PivotDimension, type RankTier, type SavedBookmark,
  type SortColumn, type StatBucket, AllRanks, ByAugment, ByCarryTrio, ByItem,
  ByTrait, ByUnit, DiamondPlus, EmeraldPlus, ExcludeAugment, ExcludeItem,
  ExcludeTrait, ExcludeUnit, GroupSynced, LocalPersonal, MasterPlus,
  PublicRiotApi, SortByAvgPlace, SortByDelta, SortBySampleSize, SortByTop4Rate,
  SortByWinRate,
}
import hexglass/explorer_query
import hexglass/query_parser
import hexglass/unit_intel
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons.{GoldBadge, PrismaticBadge, SilverBadge}
import ui/mascot.{LumenFocused, LumenObservant, LumenSleeping}
import ui/primitives
import views/filter_picker.{type FilterCategory}

pub type ViewConfig(msg) {
  ViewConfig(
    command_input: String,
    command_error: Option(String),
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
    error: Option(String),
    on_command_input: fn(String) -> msg,
    on_command_keydown: fn(String) -> msg,
    on_submit_filters: msg,
    on_remove_filter: fn(Int) -> msg,
    on_clear_filters: msg,
    on_toggle_picker: msg,
    on_select_picker_category: fn(FilterCategory) -> msg,
    on_picker_query_input: fn(String) -> msg,
    on_add_guided_filter: fn(ExplorerFilter) -> msg,
    on_select_scope: fn(DataScope) -> msg,
    on_select_pivot: fn(PivotDimension) -> msg,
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
  )
}

pub fn view(cfg: ViewConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-workspace")], [
    view_bookmarks_sidebar(cfg),
    html.main([attribute.class("hg-main")], [
      view_baseline_bar(cfg),
      view_filter_bar(cfg),
      html.div([attribute.class("hg-explorer-scroll")], [
        view_unit_intel_card(cfg),
        view_items_caption(cfg),
        view_explorer_table(cfg),
      ]),
    ]),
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
  html.aside([attribute.class("hg-sidebar")], [
    html.div([attribute.class("hg-sidebar-header")], [
      html.span([attribute.class("num hg-section-label")], [
        html.text("BOOKMARKS"),
      ]),
      html.span([attribute.class("num hg-muted")], [
        html.text(int.to_string(list.length(cfg.bookmarks))),
      ]),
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
  ])
}

fn view_bookmark_item(bm: SavedBookmark, cfg: ViewConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-bookmark-item")], [
    html.button(
      [
        attribute.class("hg-bookmark-load"),
        attribute.attribute("data-test-id", "bookmark-load-" <> bm.id),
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
        event.on_click(cfg.on_delete_bookmark(bm.id)),
      ],
      [html.text("x")],
    ),
  ])
}

fn view_baseline_bar(cfg: ViewConfig(msg)) -> Element(msg) {
  let resp = cfg.response
  html.section([attribute.class("hg-explorer-head")], [
    html.div([attribute.class("hg-baseline-bar")], [
      html.div([attribute.class("hg-scope-group")], [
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
      html.div(
        [
          attribute.class("hg-scope-group"),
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
        ],
      ),
      case cfg.error {
        Some(err) ->
          html.span(
            [attribute.class("num hg-status-pill hg-status-pill--err")],
            [html.text(err)],
          )
        None -> element.none()
      },
    ]),
    html.div(
      [
        attribute.class("hg-kpi-grid"),
        attribute.attribute("data-test-id", "explorer-kpi-strip"),
      ],
      case cfg.loading && resp.baseline_games == 0 {
        True -> [
          kpi_tile("COHORT GAMES", "—"),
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
    html.div([attribute.class("hg-controls-bar")], [
      html.div([attribute.class("hg-scope-group")], [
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
      html.div([attribute.class("hg-scope-group")], [
        html.span([attribute.class("hg-muted")], [html.text("MIN")]),
        sample_btn(1, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(5, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(20, cfg.query.min_sample, cfg.on_select_min_sample),
        sample_btn(50, cfg.query.min_sample, cfg.on_select_min_sample),
      ]),
      html.div([attribute.class("hg-scope-group")], [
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
    ]),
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
            attribute.placeholder(
              "Filter DSL: +ezreal[shojin,-guinsoo]#3 trait:collab:4  [Enter]",
            ),
            attribute.value(cfg.command_input),
            event.on_input(cfg.on_command_input),
            event.on_keydown(cfg.on_command_keydown),
          ]),
        ],
      ),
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
    case cfg.command_error {
      Some(message) ->
        html.p(
          [
            attribute.class("num hg-muted"),
            attribute.attribute("role", "status"),
            attribute.attribute("data-test-id", "dsl-error"),
          ],
          [html.text(message)],
        )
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
          on_close: cfg.on_toggle_picker,
        ))
      False -> element.none()
    },
    case cfg.query.filters {
      [] ->
        html.div(
          [
            attribute.class("hg-preset-row"),
            attribute.attribute("data-test-id", "explorer-quick-presets"),
          ],
          [
            html.span([attribute.class("num hg-muted")], [
              html.text("QUICK START"),
            ]),
            preset_unit_btn("Ahri", "TFT19_Ahri", cfg.on_add_guided_filter),
            preset_unit_btn("Ezreal", "TFT19_Ezreal", cfg.on_add_guided_filter),
            preset_unit_btn("Smeech", "TFT19_Smeech", cfg.on_add_guided_filter),
            preset_unit_btn("Sona", "TFT19_Sona", cfg.on_add_guided_filter),
            preset_trait_btn(
              "K/DA 3+",
              "TFT19_KDA",
              3,
              cfg.on_add_guided_filter,
            ),
          ],
        )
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

fn view_filter_pill(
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
    True, [] ->
      primitives.lumen_empty_state(
        LumenFocused,
        "QUERYING SET 19 LEDGER",
        "Computing Bayesian placement deltas and cohort statistics...",
      )
    False, [] ->
      case cfg.query.scope == PublicRiotApi && cfg.query.pivot == ByAugment {
        True ->
          html.div([attribute.class("hg-empty-action-wrap")], [
            primitives.lumen_empty_state(
              LumenObservant,
              "PUBLIC AUGMENT STATS RESTRICTED (RIOT TOS)",
              "Per Riot policy, augment stats are only available in Local Personal or Group scopes.",
            ),
            html.div([attribute.class("hg-scope-group")], [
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
    _, rows ->
      html.div([attribute.class("hg-table-wrap")], [
        html.table([attribute.class("hg-table")], [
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
              html.th([], [html.text("Shrunk")]),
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
          html.tbody([], list.map(rows, fn(row) { view_stat_row(row, cfg) })),
        ]),
      ])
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

fn view_stat_row(row: StatBucket, cfg: ViewConfig(msg)) -> Element(msg) {
  let base_cls = case primitives.low_sample_row_class(row.sample_size) {
    "" -> "hg-row--clickable"
    low -> "hg-row--clickable " <> low
  }
  html.tr(
    [
      attribute.class(base_cls),
      attribute.attribute("data-test-id", "row-" <> row.entity_id),
      event.on_click(cfg.on_drill_down(row.entity_id)),
    ],
    [
      html.td([], [
        view_entity_cell(cfg.loaded_pivot, row, cfg.catalog, cfg.comps_response),
      ]),
      primitives.stat_cell(row.avg_place),
      html.td([], [primitives.delta_badge(row.delta)]),
      primitives.shrunk_stat_cell(
        row.avg_place,
        row.shrunk_place,
        row.sample_size,
      ),
      primitives.pct_cell(row.top4_rate),
      primitives.pct_cell(row.win_rate),
      html.td([], [primitives.placement_bar(row.top4_rate, row.win_rate)]),
      primitives.int_cell(row.sample_size),
      primitives.pct_cell(row.pick_rate),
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
    ByUnit -> {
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
      let #(name, icon_url) = case
        list.find(catalog.items, fn(i) {
          string.lowercase(i.api_name) == string.lowercase(row.entity_id)
        })
      {
        Ok(i) -> #(i.name, i.icon)
        Error(_) -> #(clean_entity_name(row.display_name), "")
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
