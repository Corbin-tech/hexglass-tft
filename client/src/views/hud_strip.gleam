import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/domain.{
  type AugmentStage, type ExplorerQuery, type ExplorerResponse, type MetaComp,
  type PivotDimension, type SavedBookmark, type StagedAugmentPick,
  type StatBucket, ByAugment, ByItem, ByTrait, ByUnit, Stage21, Stage32, Stage42,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenObservant, LumenSleeping}
import ui/primitives

pub type HudOpacity {
  Opacity100
  Opacity85
  Opacity70
}

pub fn opacity_class(op: HudOpacity) -> String {
  case op {
    Opacity100 -> "hg-shell--hud-op-100"
    Opacity85 -> "hg-shell--hud-op-85"
    Opacity70 -> "hg-shell--hud-op-70"
  }
}

pub type ItemRecipe {
  ItemRecipe(name: String, components: String, note: String)
}

pub type HudModules {
  HudModules(
    show_comp_items: Bool,
    show_recipes: Bool,
    show_augments: Bool,
    show_bookmarks: Bool,
  )
}

pub type HudModuleToggle {
  ToggleCompItems
  ToggleRecipes
  ToggleAugments
  ToggleBookmarks
}

pub fn default_hud_modules() -> HudModules {
  HudModules(
    show_comp_items: True,
    show_recipes: False,
    show_augments: True,
    show_bookmarks: True,
  )
}

pub type HudConfig(msg) {
  HudConfig(
    click_through: Bool,
    opacity: HudOpacity,
    modules: HudModules,
    active_comp: Option(MetaComp),
    explorer_drawer_open: Bool,
    chrome_open: Bool,
    is_mac: Bool,
    is_tauri: Bool,
    ocr_opt_in: Bool,
    command_input: String,
    command_error: Option(String),
    query: ExplorerQuery,
    response: ExplorerResponse,
    session_picks: List(StagedAugmentPick),
    bookmarks: List(SavedBookmark),
    recipe_query: String,
    on_select_opacity: fn(HudOpacity) -> msg,
    on_toggle_module: fn(HudModuleToggle) -> msg,
    on_toggle_chrome: msg,
    on_toggle_explorer_drawer: msg,
    on_toggle_ocr: msg,
    on_open_augment_popup: msg,
    on_open_omnibox: msg,
    on_command_input: fn(String) -> msg,
    on_submit_filters: msg,
    on_clear_filters: msg,
    on_toggle_clean_sample: msg,
    on_select_pivot: fn(PivotDimension) -> msg,
    on_drill_down: fn(String) -> msg,
    on_recipe_query: fn(String) -> msg,
    on_open_logger: msg,
    on_toggle_click_through: msg,
    on_expand_explorer: msg,
  )
}

/// Static item recipe reference (zero live match data or prescriptive advice).
pub fn static_recipes() -> List(ItemRecipe) {
  [
    ItemRecipe("Spear of Shojin", "B.F. Sword + Tear", "Mana regen on attack"),
    ItemRecipe("Rabadon's Deathcap", "Rod + Rod", "Flat AP amplifier"),
    ItemRecipe("Nashor's Tooth", "Recurve Bow + Belt", "AS burst on cast"),
    ItemRecipe("Infinity Edge", "B.F. Sword + Glove", "Ability crit"),
    ItemRecipe("Last Whisper", "Recurve Bow + Glove", "Armor sunder"),
    ItemRecipe("Bloodthirster", "B.F. Sword + Cloak", "Omnivamp + shield"),
    ItemRecipe("Warmog's Armor", "Belt + Belt", "Flat max HP"),
    ItemRecipe(
      "Gargoyle Stoneplate",
      "Chain + Cloak",
      "Solo frontline armor/MR",
    ),
  ]
}

pub fn view(cfg: HudConfig(msg)) -> Element(msg) {
  let search_kbd = case cfg.is_mac {
    True -> "⌘K"
    False -> "Ctrl+K"
  }
  let lock_label = case cfg.click_through, cfg.is_tauri {
    True, True -> "[LOCKED · Alt+X]"
    True, False -> "[LOCKED]"
    False, True -> "[INTERACTIVE · Alt+X]"
    False, False -> "[INTERACTIVE]"
  }
  let lock_cls = case cfg.click_through {
    True -> "num hg-hud-lock hg-hud-lock--locked"
    False -> "num hg-hud-lock"
  }

  let filtered_recipes = filter_recipes(static_recipes(), cfg.recipe_query)

  html.section(
    [
      attribute.class("hg-hud-body"),
      attribute.attribute("data-test-id", "hud-strip"),
    ],
    [
      html.div([attribute.class("hg-hud-status-row")], [
        html.div([attribute.class("hg-brand-lockup")], [
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-hud-lumen-btn"),
              attribute.attribute("data-test-id", "hud-lumen-toggle"),
              attribute.attribute(
                "title",
                "Toggle HUD opacity & module controls",
              ),
              attribute.attribute("aria-expanded", case cfg.chrome_open {
                True -> "true"
                False -> "false"
              }),
              event.on_click(cfg.on_toggle_chrome),
            ],
            [
              mascot.lumen_companion(case cfg.click_through {
                True -> LumenSleeping
                False -> LumenObservant
              }),
            ],
          ),
          html.button(
            [
              attribute.type_("button"),
              attribute.class(lock_cls),
              attribute.attribute("data-test-id", "hud-lock-indicator"),
              event.on_click(cfg.on_toggle_click_through),
            ],
            [html.text(lock_label)],
          ),
        ]),
        html.div([attribute.class("hg-scope-group")], [
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "hud-omnibox-btn"),
              event.on_click(cfg.on_open_omnibox),
            ],
            [html.text(search_kbd)],
          ),
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "hud-expand-btn"),
              event.on_click(cfg.on_expand_explorer),
            ],
            [html.text("FULL")],
          ),
        ]),
      ]),
      case cfg.chrome_open {
        False -> element.none()
        True ->
          element.fragment([
            html.div(
              [
                attribute.class("hg-hud-opacity-row"),
                attribute.attribute("data-test-id", "hud-opacity-controls"),
              ],
              [
                html.span([attribute.class("num hg-section-label")], [
                  html.text("OPACITY"),
                ]),
                html.div([attribute.class("hg-scope-group")], [
                  opacity_btn(
                    "100%",
                    Opacity100,
                    cfg.opacity,
                    "hud-op-100",
                    cfg.on_select_opacity,
                  ),
                  opacity_btn(
                    "85%",
                    Opacity85,
                    cfg.opacity,
                    "hud-op-85",
                    cfg.on_select_opacity,
                  ),
                  opacity_btn(
                    "70%",
                    Opacity70,
                    cfg.opacity,
                    "hud-op-70",
                    cfg.on_select_opacity,
                  ),
                ]),
              ],
            ),
            view_module_toggles(cfg),
          ])
      },
      view_explorer_drawer(cfg),
      case cfg.modules.show_comp_items {
        True -> view_comp_items_card(cfg.active_comp)
        False -> element.none()
      },
      case cfg.modules.show_augments {
        False -> element.none()
        True ->
          html.div([attribute.class("hg-hud-card")], [
            html.div([attribute.class("hg-hud-card-head")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("SESSION AUGMENTS"),
              ]),
              html.span(
                [
                  attribute.class("num hg-hud-count"),
                  attribute.attribute("data-test-id", "hud-augment-count"),
                ],
                [
                  html.text(
                    int.to_string(list.length(cfg.session_picks)) <> "/3",
                  ),
                ],
              ),
            ]),
            html.div([attribute.class("hg-stage-row")], [
              stage_badge(Stage21, cfg.session_picks),
              stage_badge(Stage32, cfg.session_picks),
              stage_badge(Stage42, cfg.session_picks),
            ]),
            html.div([attribute.class("hg-hud-status-row")], [
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab hg-tab--active hg-hud-log-btn"),
                  attribute.attribute("data-test-id", "hud-open-logger-btn"),
                  event.on_click(cfg.on_open_logger),
                ],
                case cfg.is_tauri {
                  True -> [html.text("LOG "), primitives.kbd_hint("Alt+A")]
                  False -> [html.text("LOG AUGMENT")]
                },
              ),
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab hg-hud-log-btn"),
                  attribute.attribute("data-test-id", "hud-open-popup-btn"),
                  event.on_click(cfg.on_open_augment_popup),
                ],
                case cfg.is_tauri {
                  True -> [html.text("TIERS "), primitives.kbd_hint("Alt+⇧A")]
                  False -> [html.text("TIERS")]
                },
              ),
            ]),
            html.div([attribute.class("hg-hud-card-head")], [
              html.span([attribute.class("hg-muted")], [
                html.text("Pure-pixel OCR"),
              ]),
              html.button(
                [
                  attribute.class(case cfg.ocr_opt_in {
                    True -> "hg-tab hg-tab--active"
                    False -> "hg-tab"
                  }),
                  attribute.attribute("data-test-id", "hud-ocr-toggle"),
                  event.on_click(cfg.on_toggle_ocr),
                ],
                [
                  html.text(case cfg.ocr_opt_in {
                    True -> "OCR: ON"
                    False -> "OCR: OFF"
                  }),
                ],
              ),
            ]),
          ])
      },
      case cfg.modules.show_bookmarks {
        False -> element.none()
        True ->
          html.div([attribute.class("hg-hud-card")], [
            html.div([attribute.class("hg-hud-card-head")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("PINNED NOTES"),
              ]),
              html.span([attribute.class("hg-muted")], [
                html.text("STATIC REF"),
              ]),
            ]),
            case cfg.bookmarks {
              [] ->
                html.div([attribute.class("hg-muted")], [
                  html.text(
                    "Pin Explorer bookmarks for quick pre-game reference.",
                  ),
                ])
              items ->
                html.ul(
                  [attribute.class("hg-hud-list")],
                  list.map(list.take(items, 4), fn(bm) {
                    html.li([attribute.class("hg-hud-list-item")], [
                      html.span([], [html.text(bm.label)]),
                    ])
                  }),
                )
            },
          ])
      },
      case cfg.modules.show_recipes {
        False -> element.none()
        True ->
          html.div([attribute.class("hg-hud-card")], [
            html.div([attribute.class("hg-hud-card-head")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("ITEM RECIPES"),
              ]),
            ]),
            html.input([
              attribute.class("hg-cmd-input hg-bookmark-input"),
              attribute.attribute("data-test-id", "hud-recipe-input"),
              attribute.placeholder("Lookup item or component..."),
              attribute.value(cfg.recipe_query),
              event.on_input(cfg.on_recipe_query),
            ]),
            html.ul(
              [attribute.class("hg-hud-list")],
              list.map(list.take(filtered_recipes, 4), fn(r) {
                html.li(
                  [
                    attribute.class("hg-hud-recipe-item"),
                    attribute.attribute("title", r.note),
                  ],
                  [
                    html.span([attribute.class("hg-hud-recipe-left")], [
                      icons.item_icon(r.name, ""),
                      html.span([attribute.class("hg-hud-recipe-name")], [
                        html.text(r.name),
                      ]),
                    ]),
                    html.span([attribute.class("num hg-muted")], [
                      html.text(r.components),
                    ]),
                  ],
                )
              }),
            ),
          ])
      },
    ],
  )
}

fn view_module_toggles(cfg: HudConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-hud-opacity-row"),
      attribute.attribute("data-test-id", "hud-module-toggles"),
    ],
    [
      html.span([attribute.class("num hg-section-label")], [html.text("HUD")]),
      html.div([attribute.class("hg-scope-group")], [
        mod_btn(
          "COMP BIS",
          cfg.modules.show_comp_items,
          "hud-mod-comp-items",
          cfg.on_toggle_module(ToggleCompItems),
        ),
        mod_btn(
          "AUGS",
          cfg.modules.show_augments,
          "hud-mod-augments",
          cfg.on_toggle_module(ToggleAugments),
        ),
        mod_btn(
          "NOTES",
          cfg.modules.show_bookmarks,
          "hud-mod-bookmarks",
          cfg.on_toggle_module(ToggleBookmarks),
        ),
        mod_btn(
          "RECIPES",
          cfg.modules.show_recipes,
          "hud-mod-recipes",
          cfg.on_toggle_module(ToggleRecipes),
        ),
      ]),
    ],
  )
}

fn mod_btn(
  label: String,
  active: Bool,
  test_id: String,
  msg: msg,
) -> Element(msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}

fn view_comp_items_card(active_comp: Option(MetaComp)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-hud-card"),
      attribute.attribute("data-test-id", "hud-comp-items-card"),
    ],
    case active_comp {
      None -> [
        html.div([attribute.class("hg-hud-card-head")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("SELECTED COMP ITEMS"),
          ]),
        ]),
        html.span([attribute.class("hg-muted")], [
          html.text("Open a comp guide in COMPS to pin its carry BiS items."),
        ]),
      ]
      Some(comp) -> {
        let with_items = list.filter(comp.units, fn(u) { u.bis_items != [] })
        let carries = case with_items {
          [] -> list.filter(comp.units, fn(u) { u.is_carry }) |> list.take(2)
          xs -> list.take(xs, 3)
        }
        [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text(comp.name <> " · BIS"),
            ]),
            icons.tier_badge(comp.tier),
          ]),
          html.div(
            [attribute.class("hg-hud-list")],
            list.map(carries, fn(u) {
              let pairs =
                list.map(u.bis_items, fn(i) { #(i.display_name, i.icon_path) })
              html.div([attribute.class("hg-hud-recipe-item")], [
                html.span([attribute.class("hg-hud-recipe-left")], [
                  icons.unit_portrait(
                    u.display_name,
                    u.icon_path,
                    u.cost,
                    float.round(u.avg_star),
                  ),
                  html.span([attribute.class("hg-hud-recipe-name")], [
                    html.text(u.display_name),
                  ]),
                ]),
                icons.bis_item_strip(pairs),
              ])
            }),
          ),
        ]
      }
    },
  )
}

fn view_explorer_drawer(cfg: HudConfig(msg)) -> Element(msg) {
  let toggle_cls = case cfg.explorer_drawer_open {
    True -> "hg-tab hg-tab--active hg-hud-log-btn"
    False -> "hg-tab hg-hud-log-btn"
  }
  let toggle_label = case cfg.explorer_drawer_open {
    True -> "HIDE EXPLORER DRAWER "
    False -> "IN-OVERLAY EXPLORER "
  }

  html.div([attribute.class("hg-hud-card")], [
    html.button(
      [
        attribute.class(toggle_cls),
        attribute.attribute("data-test-id", "hud-explorer-toggle"),
        event.on_click(cfg.on_toggle_explorer_drawer),
      ],
      [
        html.text(toggle_label),
        primitives.kbd_hint("Alt+E"),
      ],
    ),
    case cfg.explorer_drawer_open {
      False -> element.none()
      True ->
        html.div(
          [
            attribute.class("hg-hud-drawer"),
            attribute.attribute("data-test-id", "hud-explorer-drawer"),
          ],
          [
            html.form(
              [
                attribute.class("hg-dsl-row"),
                event.on_submit(fn(_) { cfg.on_submit_filters }),
              ],
              [
                html.input([
                  attribute.class("hg-cmd-input hg-bookmark-input"),
                  attribute.attribute("data-test-id", "hud-explorer-input"),
                  attribute.placeholder("Filter: +ezreal[-radiant]#3"),
                  attribute.value(cfg.command_input),
                  event.on_input(cfg.on_command_input),
                ]),
                primitives.clean_sample_chip(
                  cfg.query,
                  "hud-clean-sample",
                  cfg.on_toggle_clean_sample,
                ),
                case cfg.query.filters {
                  [] -> element.none()
                  _ ->
                    html.button(
                      [
                        attribute.type_("button"),
                        attribute.class("hg-tab hg-tab--danger"),
                        attribute.attribute(
                          "data-test-id",
                          "hud-explorer-clear",
                        ),
                        event.on_click(cfg.on_clear_filters),
                      ],
                      [html.text("CLR")],
                    )
                },
              ],
            ),
            case cfg.command_error {
              Some(message) ->
                html.p(
                  [
                    attribute.class("num hg-muted"),
                    attribute.attribute("role", "status"),
                    attribute.attribute("data-test-id", "hud-dsl-error"),
                  ],
                  [html.text(message)],
                )
              None -> element.none()
            },
            html.div([attribute.class("hg-hud-card-head")], [
              html.div([attribute.class("hg-scope-group")], [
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
                  "AUGS",
                  cfg.query.pivot == ByAugment,
                  cfg.on_select_pivot(ByAugment),
                ),
                primitives.builds_tab(cfg.query, cfg.on_select_pivot),
              ]),
              html.span([attribute.class("num hg-muted")], [
                html.text(
                  int.to_string(cfg.response.baseline_games)
                  <> "g · "
                  <> primitives.format_2dp(cfg.response.baseline_avg_place),
                ),
              ]),
            ]),
            case cfg.response.rows {
              [] ->
                html.div([attribute.class("hg-muted")], [
                  html.text("No matching rows for current filter."),
                ])
              rows ->
                html.div(
                  [
                    attribute.class("hg-hud-mini-table"),
                    attribute.attribute("data-test-id", "hud-explorer-rows"),
                  ],
                  list.map(list.take(rows, 8), fn(row) {
                    view_mini_row(row, cfg.on_drill_down)
                  }),
                )
            },
          ],
        )
    },
  ])
}

fn view_mini_row(row: StatBucket, on_drill: fn(String) -> msg) -> Element(msg) {
  let row_cls = case primitives.low_sample_row_class(row.sample_size) {
    "" -> "hg-hud-mini-row"
    low -> "hg-hud-mini-row " <> low
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class(row_cls),
      attribute.attribute("data-test-id", "hud-row-" <> row.entity_id),
      event.on_click(on_drill(row.entity_id)),
    ],
    [
      html.span([attribute.class("hg-hud-recipe-name")], [
        html.text(row.display_name),
      ]),
      html.span([attribute.class("num hg-hud-mini-stats")], [
        html.text(primitives.format_2dp(row.avg_place) <> " "),
        primitives.delta_badge(row.delta),
        html.span([attribute.class("num hg-muted")], [
          html.text("n=" <> int.to_string(row.sample_size)),
        ]),
        primitives.low_n_badge(row.sample_size),
      ]),
    ],
  )
}

fn opacity_btn(
  label: String,
  target: HudOpacity,
  active: HudOpacity,
  test_id: String,
  on_select: fn(HudOpacity) -> msg,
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

fn stage_badge(
  stage: AugmentStage,
  picks: List(StagedAugmentPick),
) -> Element(msg) {
  let logged = list.any(picks, fn(p) { p.stage == stage })
  let cls = case logged {
    True -> "num hg-stage-pill hg-stage-pill--done"
    False -> "num hg-stage-pill"
  }
  html.span([attribute.class(cls)], [html.text(domain.stage_to_string(stage))])
}

fn filter_recipes(
  recipes: List(ItemRecipe),
  query: String,
) -> List(ItemRecipe) {
  let needle = string.lowercase(string.trim(query))
  case needle {
    "" -> recipes
    _ ->
      list.filter(recipes, fn(r) {
        string.contains(string.lowercase(r.name), needle)
        || string.contains(string.lowercase(r.components), needle)
      })
  }
}
