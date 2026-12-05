import api/client.{type CatalogMetadata}
import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type AugmentStage, type ExplorerQuery, type ExplorerResponse, type MetaComp,
  type PivotDimension, type SavedBookmark, type StagedAugmentPick,
  type StatBucket, ByAugment, ByCarryTrio, ByHolder, ByItem, ByTrait, ByUnit,
  Stage21, Stage32, Stage42, StatBucket,
}
import hexglass/explorer_query
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenObservant, LumenSleeping}
import ui/primitives
import views/explorer
import views/filter_picker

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
    catalog: CatalogMetadata,
    carry_search: String,
    carry_index: Int,
    query: ExplorerQuery,
    response: ExplorerResponse,
    response_is_current: Bool,
    loading: Bool,
    error: Option(String),
    error_controls: primitives.ErrorControls(msg),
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
    on_remove_filter: fn(Int) -> msg,
    on_toggle_clean_sample: msg,
    on_select_pivot: fn(PivotDimension) -> msg,
    on_drill_down: fn(String) -> msg,
    on_focus_result: fn(Option(String)) -> msg,
    on_carry_search: fn(String) -> msg,
    on_highlight_carry: fn(Int) -> msg,
    on_select_carry: fn(String) -> msg,
    on_backspace: msg,
    on_retry: msg,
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
              attribute.attribute("title", case cfg.is_tauri {
                True -> "Desktop app only (Alt+X toggles click-through)"
                False -> "Toggle interactive / locked HUD state"
              }),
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
              attribute.attribute("aria-label", "Item lookup"),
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
        attribute.aria_expanded(cfg.explorer_drawer_open),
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
            drawer_shortcuts(cfg),
          ],
          [
            view_carry_search(cfg),
            view_drawer_filters(cfg),
            html.div([attribute.class("hg-scope-group")], [
              primitives.pivot_tab(
                "ITEMS",
                cfg.query.pivot == ByItem,
                cfg.on_select_pivot(ByItem),
              ),
              primitives.builds_tab(cfg.query, cfg.on_select_pivot),
              primitives.pivot_tab(
                "UNITS",
                cfg.query.pivot == ByUnit,
                cfg.on_select_pivot(ByUnit),
              ),
              primitives.pivot_tab(
                "TRAITS",
                cfg.query.pivot == ByTrait,
                cfg.on_select_pivot(ByTrait),
              ),
              primitives.holders_tab(cfg.query, cfg.on_select_pivot),
            ]),
            html.div([attribute.class("hg-scope-group hg-muted")], [
              primitives.kbd_hint("1–5"),
              html.text("views"),
              primitives.kbd_hint("↑↓"),
              html.text("rows"),
              primitives.kbd_hint("Esc"),
              html.text("close"),
            ]),
            view_drawer_results(cfg),
          ],
        )
    },
  ])
}

fn key_action(
  cfg: HudConfig(msg),
  outside_text: Bool,
  action: fn(String) -> Option(msg),
) -> attribute.Attribute(msg) {
  event.advanced("keydown", {
    use key <- decode.field("key", decode.string)
    use tag <- decode.optional_field(
      "target",
      "",
      decode.optionally_at(["tagName"], "", decode.string),
    )
    use alt <- decode.optional_field("altKey", False, decode.bool)
    use ctrl <- decode.optional_field("ctrlKey", False, decode.bool)
    use meta <- decode.optional_field("metaKey", False, decode.bool)
    use composing <- decode.optional_field("isComposing", False, decode.bool)
    let typing =
      outside_text
      && list.contains(["INPUT", "TEXTAREA", "SELECT"], string.uppercase(tag))
    case typing || alt || ctrl || meta || composing, action(key) {
      False, Some(msg) -> decode.success(event.handler(msg, True, True))
      _, _ ->
        decode.failure(
          event.handler(cfg.on_focus_result(None), False, False),
          "unhandled drawer key",
        )
    }
  })
}

fn drawer_shortcuts(cfg: HudConfig(msg)) -> attribute.Attribute(msg) {
  key_action(cfg, True, fn(key) {
    case key {
      "1" -> Some(ByItem)
      "2" ->
        explorer_query.single_unit_filter_id(cfg.query.filters)
        |> option.map(ByCarryTrio)
      "3" -> Some(ByUnit)
      "4" -> Some(ByTrait)
      "5" ->
        explorer_query.single_board_item_filter_id(cfg.query.filters)
        |> option.map(ByHolder)
      _ -> None
    }
    |> option.map(cfg.on_select_pivot)
  })
}

fn view_carry_search(cfg: HudConfig(msg)) -> Element(msg) {
  let units = case string.trim(cfg.carry_search) {
    "" -> []
    search ->
      filter_picker.filter_units(cfg.catalog.units, search) |> list.take(5)
  }
  let count = list.length(units)
  let index = int.clamp(cfg.carry_index, 0, int.max(0, count - 1))
  let active = units |> list.drop(index) |> list.first
  let actions = fn(key) {
    case key, count, active {
      "ArrowDown", count, _ if count > 0 ->
        Some(cfg.on_highlight_carry(int.min(index + 1, count - 1)))
      "ArrowUp", count, _ if count > 0 ->
        Some(cfg.on_highlight_carry(int.max(index - 1, 0)))
      "Enter", _, Ok(unit) -> Some(cfg.on_select_carry(unit.api_name))
      "Backspace", _, _ if cfg.carry_search == "" && cfg.query.filters != [] ->
        Some(cfg.on_backspace)
      _, _, _ -> None
    }
  }
  html.div([attribute.class("hg-hud-carry-picker")], [
    html.input([
      attribute.class("hg-cmd-input hg-bookmark-input"),
      attribute.attribute("data-test-id", "hud-carry-search"),
      attribute.attribute("role", "combobox"),
      attribute.aria_label("Find a carry"),
      attribute.attribute("aria-autocomplete", "list"),
      attribute.aria_expanded(count > 0),
      attribute.attribute("aria-controls", "hud-carry-options"),
      case active {
        Ok(_) ->
          attribute.attribute("aria-activedescendant", carry_option_id(index))
        Error(_) -> attribute.none()
      },
      attribute.attribute("autocomplete", "off"),
      attribute.placeholder("Find a carry…"),
      attribute.value(cfg.carry_search),
      event.on_input(cfg.on_carry_search),
      key_action(cfg, False, actions),
    ]),
    html.div(
      [
        attribute.id("hud-carry-options"),
        attribute.attribute("role", "listbox"),
        attribute.aria_label("Matching carries"),
        attribute.hidden(count == 0),
      ],
      list.index_map(units, fn(unit, i) {
        html.div(
          [
            attribute.id(carry_option_id(i)),
            attribute.class("hg-hud-carry-option"),
            attribute.attribute("data-test-id", "hud-carry-" <> unit.api_name),
            attribute.attribute("role", "option"),
            attribute.attribute("aria-selected", case i == index {
              True -> "true"
              False -> "false"
            }),
            event.on_click(cfg.on_select_carry(unit.api_name)),
          ],
          [
            html.span([attribute.attribute("aria-hidden", "true")], [
              icons.unit_portrait(unit.name, unit.icon, unit.cost, 1),
            ]),
            html.text(unit.name),
          ],
        )
      }),
    ),
    case count == 0 && string.trim(cfg.carry_search) != "" {
      True ->
        html.span(
          [attribute.class("hg-muted"), attribute.attribute("role", "status")],
          [html.text("No matching carries.")],
        )
      False -> element.none()
    },
  ])
}

fn carry_option_id(index: Int) -> String {
  "hud-carry-option-" <> int.to_string(index)
}

fn view_drawer_filters(cfg: HudConfig(msg)) -> Element(msg) {
  html.div([attribute.class("hg-hud-drawer-filters")], [
    html.form(
      [
        attribute.class("hg-dsl-row"),
        event.on_submit(fn(_) { cfg.on_submit_filters }),
      ],
      [
        html.input([
          attribute.class("hg-cmd-input hg-bookmark-input"),
          attribute.attribute("data-test-id", "hud-explorer-input"),
          attribute.aria_label("Advanced Explorer filters"),
          attribute.placeholder("Advanced filters: +ezreal[-radiant]#3"),
          attribute.value(cfg.command_input),
          event.on_input(cfg.on_command_input),
          key_action(cfg, False, fn(key) {
            case
              key == "Backspace"
              && cfg.command_input == ""
              && cfg.query.filters != []
            {
              True -> Some(cfg.on_backspace)
              False -> None
            }
          }),
        ]),
        case explorer.autocomplete_suggestion(cfg.command_input, cfg.catalog) {
          Some(completed) ->
            html.button(
              [
                attribute.type_("button"),
                attribute.class("hg-tab"),
                event.on_click(cfg.on_command_input(completed)),
              ],
              [html.text("COMPLETE")],
            )
          None -> element.none()
        },
        primitives.clean_sample_chip(
          cfg.query,
          "hud-clean-sample",
          cfg.on_toggle_clean_sample,
        ),
      ],
    ),
    case cfg.command_error {
      Some(message) -> drawer_status("hud-dsl-error", message)
      None -> element.none()
    },
    case cfg.query.filters {
      [] -> element.none()
      filters ->
        html.div(
          [attribute.class("hg-scope-group")],
          list.append(
            list.index_map(filters, fn(filter, index) {
              explorer.view_filter_pill(filter, index, cfg.on_remove_filter)
            }),
            [
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab hg-tab--danger"),
                  attribute.attribute("data-test-id", "hud-explorer-clear"),
                  event.on_click(cfg.on_clear_filters),
                ],
                [html.text("CLEAR")],
              ),
            ],
          ),
        )
    },
  ])
}

fn drawer_status(id: String, message: String) -> Element(msg) {
  html.p(
    [
      attribute.class("num hg-muted"),
      attribute.attribute("role", "status"),
      attribute.attribute("data-test-id", id),
    ],
    [html.text(message)],
  )
}

fn view_drawer_results(cfg: HudConfig(msg)) -> Element(msg) {
  let rows = list.take(cfg.response.rows, 8)
  let unsupported_pivot = cfg.query.pivot == ByAugment
  let can_drill =
    !unsupported_pivot
    && cfg.response_is_current
    && !cfg.loading
    && cfg.error == None
  let choose_carry = cfg.query.pivot == ByItem && cfg.query.filters == []
  let pivot = case cfg.query.pivot {
    ByItem -> "items"
    ByCarryTrio(_) -> "builds"
    ByHolder(_) -> "holders"
    ByUnit -> "units"
    ByTrait -> "traits"
    ByAugment -> "results"
  }
  let content = case
    unsupported_pivot,
    cfg.error,
    choose_carry,
    cfg.loading,
    cfg.response_is_current
  {
    True, _, _, _, _ -> [
      drawer_status(
        "hud-explorer-unsupported-pivot",
        "Augments are available in Explorer. Choose a carry or switch views here.",
      ),
    ]
    _, Some(error), _, _, _ -> [
      primitives.error_strip(error, cfg.on_retry, cfg.error_controls),
    ]
    _, _, True, _, _ -> [
      drawer_status(
        "hud-explorer-choose-carry",
        "Choose a carry to compare its items and builds.",
      ),
    ]
    _, _, _, True, current -> [
      drawer_status("hud-explorer-loading", "Loading " <> pivot <> "…"),
      case current && rows != [] {
        True -> view_mini_table(rows, False, cfg)
        False -> element.none()
      },
    ]
    _, _, _, False, True if cfg.response.baseline_games == 0 -> [
      drawer_status(
        "hud-explorer-no-games",
        "No matching games. Try removing a filter.",
      ),
    ]
    _, _, _, False, True -> [
      drawer_status(
        "hud-explorer-cohort",
        int.to_string(cfg.response.baseline_games) <> " cohort games",
      ),
      case rows {
        [] ->
          drawer_status(
            "hud-explorer-no-rows",
            "Games found, but no matching "
              <> pivot
              <> ". Try another view or remove a filter.",
          )
        _ -> view_mini_table(rows, True, cfg)
      },
    ]
    _, _, _, False, False -> []
  }
  html.div(
    [
      attribute.class("hg-hud-results"),
      attribute.attribute("data-test-id", "hud-explorer-results"),
      attribute.attribute("role", "region"),
      attribute.aria_label("Explorer " <> pivot),
      attribute.attribute(
        "aria-busy",
        case cfg.loading && !choose_carry && !unsupported_pivot {
          True -> "true"
          False -> "false"
        },
      ),
      attribute.tabindex(-1),
      key_action(cfg, True, fn(key) {
        case key, can_drill && !choose_carry, list.first(rows) {
          "ArrowDown", True, Ok(first) ->
            Some(cfg.on_focus_result(Some(first.entity_id)))
          _, _, _ -> None
        }
      }),
    ],
    content,
  )
}

fn view_mini_table(
  rows: List(StatBucket),
  actionable: Bool,
  cfg: HudConfig(msg),
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-hud-mini-table"),
      attribute.attribute("data-test-id", "hud-explorer-rows"),
    ],
    list.index_map(rows, fn(row, index) {
      let focus = fn(index) {
        rows
        |> list.drop(index)
        |> list.first
        |> option.from_result
        |> option.map(fn(row) { row.entity_id })
        |> cfg.on_focus_result
      }
      let row = case cfg.query.pivot {
        ByHolder(_) -> {
          let name =
            list.find(cfg.catalog.units, fn(unit) {
              string.lowercase(unit.api_name) == string.lowercase(row.entity_id)
            })
            |> result.map(fn(unit) { unit.name })
            |> result.unwrap(row.display_name)
          StatBucket(..row, display_name: name)
        }
        _ -> row
      }
      view_mini_row(row, actionable, cfg.query.pivot, [
        attribute.tabindex(case index {
          0 -> 0
          _ -> -1
        }),
        event.on_click(cfg.on_drill_down(row.entity_id)),
        key_action(cfg, True, fn(key) {
          case key, actionable {
            "ArrowDown", True ->
              Some(focus(int.min(index + 1, list.length(rows) - 1)))
            "ArrowUp", True -> Some(focus(int.max(0, index - 1)))
            "Enter", True -> Some(cfg.on_drill_down(row.entity_id))
            _, _ -> None
          }
        }),
      ])
    }),
  )
}

fn view_mini_row(
  row: StatBucket,
  actionable: Bool,
  pivot: PivotDimension,
  actions: List(attribute.Attribute(msg)),
) -> Element(msg) {
  let row_cls = case primitives.low_sample_row_class(row.sample_size) {
    "" -> "hg-hud-mini-row"
    low -> "hg-hud-mini-row " <> low
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class(row_cls),
      attribute.attribute("data-test-id", "hud-row-" <> row.entity_id),
      attribute.disabled(!actionable),
      ..case actionable {
        True -> actions
        False -> []
      }
    ],
    [
      html.span([attribute.class("hg-hud-recipe-name")], [
        html.text(row.display_name),
      ]),
      html.span([attribute.class("num hg-hud-mini-stats")], [
        html.text(primitives.format_2dp(row.avg_place) <> " "),
        html.span(
          [
            attribute.class("num"),
            attribute.attribute("data-test-id", "hud-shrunk-" <> row.entity_id),
          ],
          [html.text(primitives.format_2dp(row.shrunk_place) <> " shrunk")],
        ),
        html.span(
          [
            attribute.class("num"),
            attribute.title("Share of cohort games containing this result"),
            attribute.attribute("data-test-id", "hud-pick-" <> row.entity_id),
          ],
          [html.text(primitives.format_2dp(row.pick_rate) <> "% pick")],
        ),
        html.span([attribute.class("num hg-muted")], [
          html.text("n=" <> int.to_string(row.sample_size)),
        ]),
        case pivot {
          ByHolder(_) -> primitives.delta_badge(row.delta)
          _ -> element.none()
        },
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
