import api/client.{type UnitOption}
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hexglass/domain.{type LeaderboardEntry, type MetaComp}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenFocused, LumenObservant}
import ui/primitives
import views/fundamentals

pub type OmniboxConfig(msg) {
  OmniboxConfig(
    query: String,
    comps: List(MetaComp),
    units: List(UnitOption),
    players: List(LeaderboardEntry),
    active_index: Int,
    on_move: fn(Int) -> msg,
    on_tab: fn(Bool) -> msg,
    on_query_input: fn(String) -> msg,
    on_close: msg,
    on_jump_comp: fn(MetaComp) -> msg,
    on_jump_unit: fn(String) -> msg,
    on_jump_player: fn(String, String, String) -> msg,
    on_jump_manual: fn(String) -> msg,
  )
}

type SearchOption(msg) {
  SearchOption(
    test_id: String,
    action: msg,
    content: Element(msg),
    badge: String,
  )
}

/// Global Cmd/Ctrl+K omnibox searching Comps, catalog Set 19 Units, Players,
/// and Field Manual chapters with combobox/listbox semantics and Enter activation.
pub fn view(cfg: OmniboxConfig(msg)) -> Element(msg) {
  let needle = string.lowercase(string.trim(cfg.query))

  let matched_comps =
    cfg.comps
    |> list.filter(fn(c) {
      needle == ""
      || string.contains(string.lowercase(c.name), needle)
      || list.any(c.units, fn(u) {
        string.contains(string.lowercase(u.display_name), needle)
      })
    })
    |> list.take(4)

  let matched_units =
    cfg.units
    |> list.filter(fn(u) {
      needle == ""
      || string.contains(string.lowercase(u.name), needle)
      || string.contains(string.lowercase(u.api_name), needle)
    })
    |> list.take(5)

  let matched_players =
    cfg.players
    |> list.filter(fn(p) {
      needle == ""
      || string.contains(string.lowercase(p.game_name), needle)
      || string.contains(string.lowercase(p.tag_line), needle)
    })
    |> list.take(3)

  let matched_manual =
    fundamentals.manual_topics()
    |> list.filter(fn(t) {
      needle != ""
      && {
        string.contains(string.lowercase(t.label), needle)
        || string.contains(string.lowercase(t.toc), needle)
        || string.contains(string.lowercase(t.keywords), needle)
        || string.contains("manual", needle)
        || string.contains("fundamentals", needle)
      }
    })
    |> list.take(4)

  let groups = [
    #(
      "FIELD MANUAL",
      list.map(matched_manual, fn(t) {
        SearchOption(
          "omni-manual-" <> t.index,
          cfg.on_jump_manual(t.index),
          html.span([attribute.class("hg-entity-cell")], [
            html.span([attribute.class("num hg-fund-index")], [
              html.text(t.index),
            ]),
            html.text(t.label),
          ]),
          "FIELD MANUAL",
        )
      }),
    ),
    #(
      "COMPS",
      list.map(matched_comps, fn(c) {
        SearchOption(
          "omni-comp-" <> c.comp_id,
          cfg.on_jump_comp(c),
          html.span([attribute.class("hg-entity-cell")], [
            icons.tier_badge(c.tier),
            html.text(c.name),
          ]),
          "GUIDE",
        )
      }),
    ),
    #(
      "SET 19 CHAMPIONS",
      list.map(matched_units, fn(u) {
        SearchOption(
          "omni-unit-" <> u.api_name,
          cfg.on_jump_unit(u.api_name),
          html.span([attribute.class("hg-entity-cell")], [
            html.span([attribute.attribute("aria-hidden", "true")], [
              icons.unit_portrait(u.name, u.icon, u.cost, 1),
            ]),
            html.text(u.name),
          ]),
          "EXPLORER",
        )
      }),
    ),
    #(
      "CHALLENGER LADDER",
      list.map(matched_players, fn(p) {
        SearchOption(
          "omni-player-" <> p.game_name <> "-" <> p.tag_line,
          cfg.on_jump_player(p.game_name, p.tag_line, p.region),
          html.span([], [
            html.text(
              p.game_name <> "#" <> p.tag_line <> " (" <> p.region <> ")",
            ),
          ]),
          "PROFILE",
        )
      }),
    ),
  ]
  let indexed_groups = index_groups(groups, 0)
  let options = indexed_groups |> list.flat_map(fn(group) { group.1 })
  let count = list.length(options)
  let active_index = int.max(0, int.min(cfg.active_index, count - 1))
  let active = case list.drop(options, active_index) {
    [#(index, item), ..] -> Some(#(index, item))
    [] -> None
  }
  let #(active_attrs, submit) = case active {
    Some(#(index, item)) -> #(
      [attribute.attribute("aria-activedescendant", option_id(index))],
      item.action,
    )
    None -> #([], cfg.on_close)
  }

  html.div(
    [
      attribute.class("hg-modal-backdrop"),
      attribute.attribute("data-test-id", "omnibox-modal"),
    ],
    [
      // Click-to-close catch-all BEHIND the dialog: clicks inside the modal
      // never reach it, clicks on the dimmed backdrop dismiss (audit R4-3).
      html.div(
        [
          attribute.class("hg-modal-backdrop-hit"),
          attribute.attribute("data-test-id", "omnibox-backdrop-close"),
          event.on_click(cfg.on_close),
        ],
        [],
      ),
      html.div(
        [
          attribute.class("hg-modal hg-modal--dismissible"),
          attribute.attribute("role", "dialog"),
          attribute.attribute("aria-modal", "true"),
          attribute.attribute("aria-label", "Hexglass Global Search"),
        ],
        [
          html.div([attribute.class("hg-modal-header")], [
            html.span([attribute.class("hg-brand-lockup")], [
              mascot.lumen_companion(LumenFocused),
              html.span([attribute.class("num hg-section-label")], [
                html.text("LUMEN // GLOBAL SEARCH"),
              ]),
            ]),
            html.div([attribute.class("hg-toolbar")], [
              primitives.kbd_hint("⌘K"),
              primitives.kbd_hint("↑/↓"),
              primitives.kbd_hint("Enter"),
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab"),
                  attribute.attribute("data-test-id", "omnibox-close-btn"),
                  event.on_click(cfg.on_close),
                  event.advanced("keydown", {
                    use key <- decode.field("key", decode.string)
                    case key {
                      "Tab" ->
                        decode.success(event.handler(
                          cfg.on_tab(False),
                          True,
                          True,
                        ))
                      _ ->
                        decode.failure(
                          event.handler(cfg.on_close, False, False),
                          "Tab",
                        )
                    }
                  }),
                ],
                [html.text("ESC")],
              ),
            ]),
          ]),
          html.div([attribute.class("hg-modal-body")], [
            html.form(
              [
                attribute.attribute("data-test-id", "omnibox-form"),
                event.on_submit(fn(_) { submit }),
              ],
              [
                html.input([
                  attribute.class("hg-cmd-input"),
                  attribute.attribute("role", "combobox"),
                  attribute.attribute(
                    "aria-label",
                    "Search Set 19 comps, champions, players, or the Field Manual",
                  ),
                  attribute.attribute("aria-expanded", case count > 0 {
                    True -> "true"
                    False -> "false"
                  }),
                  attribute.attribute("aria-controls", "hg-omnibox-listbox"),
                  attribute.attribute("aria-autocomplete", "list"),
                  attribute.attribute("data-test-id", "omnibox-input"),
                  attribute.placeholder(
                    "Search Set 19 comps, champions, manual, or Challenger players...",
                  ),
                  attribute.value(cfg.query),
                  event.on_input(cfg.on_query_input),
                  search_keys(cfg, active_index, count),
                  ..active_attrs
                ]),
              ],
            ),
            html.div(
              [
                attribute.id("hg-omnibox-listbox"),
                attribute.attribute("role", "listbox"),
                attribute.attribute("aria-label", "Search results"),
                attribute.class("hg-logger-results"),
              ],
              [
                case options {
                  [] ->
                    primitives.lumen_empty_state(
                      LumenObservant,
                      "NO MATCHES",
                      "Try a Set 19 champion (Ahri, Ezreal, Sona), comp, manual topic, or Challenger tag.",
                    )
                  _ ->
                    element.fragment(
                      list.filter_map(indexed_groups, fn(group) {
                        let #(label, items) = group
                        case items {
                          [] -> Error(Nil)
                          _ ->
                            Ok(
                              html.div(
                                [
                                  attribute.attribute("role", "group"),
                                  attribute.attribute("aria-label", label),
                                  attribute.class("hg-logger-results"),
                                ],
                                [
                                  html.span(
                                    [
                                      attribute.class("num hg-muted"),
                                      attribute.attribute("aria-hidden", "true"),
                                    ],
                                    [html.text(label)],
                                  ),
                                  ..list.map(items, fn(entry) {
                                    view_option(entry.1, entry.0, active_index)
                                  })
                                ],
                              ),
                            )
                        }
                      }),
                    )
                },
              ],
            ),
          ]),
        ],
      ),
    ],
  )
}

fn index_groups(
  groups: List(#(String, List(a))),
  start: Int,
) -> List(#(String, List(#(Int, a)))) {
  case groups {
    [] -> []
    [#(label, items), ..rest] -> [
      #(
        label,
        list.index_map(items, fn(item, index) { #(start + index, item) }),
      ),
      ..index_groups(rest, start + list.length(items))
    ]
  }
}

fn option_id(index: Int) -> String {
  "hg-omnibox-option-" <> int.to_string(index)
}

fn view_option(
  item: SearchOption(msg),
  index: Int,
  active: Int,
) -> Element(msg) {
  let selected = index == active
  html.button(
    [
      attribute.type_("button"),
      attribute.tabindex(-1),
      attribute.id(option_id(index)),
      attribute.attribute("role", "option"),
      attribute.attribute("aria-selected", case selected {
        True -> "true"
        False -> "false"
      }),
      attribute.classes([
        #("hg-logger-row hg-logger-pick-btn", True),
        #("hg-omnibox-option--active", selected),
      ]),
      attribute.attribute("data-test-id", item.test_id),
      event.on_click(item.action),
    ],
    [
      item.content,
      html.span([attribute.class("num hg-muted")], [html.text(item.badge)]),
    ],
  )
}

fn search_keys(
  cfg: OmniboxConfig(msg),
  active: Int,
  count: Int,
) -> attribute.Attribute(msg) {
  event.advanced("keydown", {
    use key <- decode.field("key", decode.string)
    case key, count {
      "Tab", _ -> decode.success(event.handler(cfg.on_tab(True), True, True))
      "ArrowDown", n if n > 0 ->
        decode.success(event.handler(
          cfg.on_move(int.min(active + 1, n - 1)),
          True,
          True,
        ))
      "ArrowUp", n if n > 0 ->
        decode.success(event.handler(
          cfg.on_move(int.max(active - 1, 0)),
          True,
          True,
        ))
      _, _ ->
        decode.failure(event.handler(cfg.on_close, False, False), "search key")
    }
  })
}
