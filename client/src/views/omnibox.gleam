import api/client.{type UnitOption}
import gleam/list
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
    on_query_input: fn(String) -> msg,
    on_close: msg,
    on_jump_comp: fn(MetaComp) -> msg,
    on_jump_unit: fn(String) -> msg,
    on_jump_player: fn(String, String, String) -> msg,
    on_jump_manual: fn(String) -> msg,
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

  let first_enter_msg = case
    matched_comps,
    matched_units,
    matched_players,
    matched_manual
  {
    [c, ..], _, _, _ -> cfg.on_jump_comp(c)
    [], [u, ..], _, _ -> cfg.on_jump_unit(u.api_name)
    [], [], [p, ..], _ -> cfg.on_jump_player(p.game_name, p.tag_line, p.region)
    [], [], [], [t, ..] -> cfg.on_jump_manual(t.index)
    [], [], [], [] -> cfg.on_close
  }

  let has_results =
    matched_comps != []
    || matched_units != []
    || matched_players != []
    || matched_manual != []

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
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab"),
                  attribute.attribute("data-test-id", "omnibox-close-btn"),
                  event.on_click(cfg.on_close),
                ],
                [html.text("ESC")],
              ),
            ]),
          ]),
          html.div([attribute.class("hg-modal-body")], [
            html.form(
              [
                attribute.attribute("data-test-id", "omnibox-form"),
                event.on_submit(fn(_) { first_enter_msg }),
              ],
              [
                html.input([
                  attribute.class("hg-cmd-input"),
                  attribute.attribute("role", "combobox"),
                  attribute.attribute(
                    "aria-label",
                    "Search Set 19 comps, champions, players, or the Field Manual",
                  ),
                  attribute.attribute("aria-expanded", case has_results {
                    True -> "true"
                    False -> "false"
                  }),
                  attribute.attribute("aria-controls", "hg-omnibox-listbox"),
                  attribute.attribute("data-test-id", "omnibox-input"),
                  attribute.placeholder(
                    "Search Set 19 comps, champions, manual, or Challenger players...",
                  ),
                  attribute.value(cfg.query),
                  event.on_input(cfg.on_query_input),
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
                case
                  matched_comps,
                  matched_units,
                  matched_players,
                  matched_manual
                {
                  [], [], [], [] ->
                    primitives.lumen_empty_state(
                      LumenObservant,
                      "NO MATCHES",
                      "Try a Set 19 champion (Ahri, Ezreal, Sona), comp, manual topic, or Challenger tag.",
                    )
                  _, _, _, _ -> element.none()
                },
                case matched_manual {
                  [] -> element.none()
                  ts ->
                    element.fragment([
                      html.span([attribute.class("num hg-muted")], [
                        html.text("FIELD MANUAL"),
                      ]),
                      ..list.map(ts, fn(t) {
                        html.button(
                          [
                            attribute.type_("button"),
                            attribute.attribute("role", "option"),
                            attribute.class("hg-logger-row hg-logger-pick-btn"),
                            attribute.attribute(
                              "data-test-id",
                              "omni-manual-" <> t.index,
                            ),
                            event.on_click(cfg.on_jump_manual(t.index)),
                          ],
                          [
                            html.span([attribute.class("hg-entity-cell")], [
                              html.span([attribute.class("num hg-fund-index")], [
                                html.text(t.index),
                              ]),
                              html.text(t.label),
                            ]),
                            html.span([attribute.class("num hg-muted")], [
                              html.text("FIELD MANUAL"),
                            ]),
                          ],
                        )
                      })
                    ])
                },
                case matched_comps {
                  [] -> element.none()
                  cs ->
                    element.fragment([
                      html.span([attribute.class("num hg-muted")], [
                        html.text("COMPS"),
                      ]),
                      ..list.map(cs, fn(c) {
                        html.button(
                          [
                            attribute.type_("button"),
                            attribute.attribute("role", "option"),
                            attribute.class("hg-logger-row hg-logger-pick-btn"),
                            attribute.attribute(
                              "data-test-id",
                              "omni-comp-" <> c.comp_id,
                            ),
                            event.on_click(cfg.on_jump_comp(c)),
                          ],
                          [
                            html.span([attribute.class("hg-entity-cell")], [
                              icons.tier_badge(c.tier),
                              html.text(c.name),
                            ]),
                            html.span([attribute.class("num hg-muted")], [
                              html.text("GUIDE"),
                            ]),
                          ],
                        )
                      })
                    ])
                },
                case matched_units {
                  [] -> element.none()
                  us ->
                    element.fragment([
                      html.span([attribute.class("num hg-muted")], [
                        html.text("SET 19 CHAMPIONS"),
                      ]),
                      ..list.map(us, fn(u) {
                        html.button(
                          [
                            attribute.type_("button"),
                            attribute.attribute("role", "option"),
                            attribute.class("hg-logger-row hg-logger-pick-btn"),
                            attribute.attribute(
                              "data-test-id",
                              "omni-unit-" <> u.api_name,
                            ),
                            event.on_click(cfg.on_jump_unit(u.api_name)),
                          ],
                          [
                            html.span([attribute.class("hg-entity-cell")], [
                              // Decorative beside the adjacent name text: hide
                              // the portrait's duplicated alt (audit R4-6).
                              html.span(
                                [attribute.attribute("aria-hidden", "true")],
                                [
                                  icons.unit_portrait(u.name, u.icon, u.cost, 1),
                                ],
                              ),
                              html.text(u.name),
                            ]),
                            html.span([attribute.class("num hg-muted")], [
                              html.text("EXPLORER"),
                            ]),
                          ],
                        )
                      })
                    ])
                },
                case matched_players {
                  [] -> element.none()
                  ps ->
                    element.fragment([
                      html.span([attribute.class("num hg-muted")], [
                        html.text("CHALLENGER LADDER"),
                      ]),
                      ..list.map(ps, fn(p) {
                        html.button(
                          [
                            attribute.type_("button"),
                            attribute.attribute("role", "option"),
                            attribute.class("hg-logger-row hg-logger-pick-btn"),
                            attribute.attribute(
                              "data-test-id",
                              "omni-player-" <> p.game_name <> "-" <> p.tag_line,
                            ),
                            event.on_click(cfg.on_jump_player(
                              p.game_name,
                              p.tag_line,
                              p.region,
                            )),
                          ],
                          [
                            html.span([], [
                              html.text(
                                p.game_name
                                <> "#"
                                <> p.tag_line
                                <> " ("
                                <> p.region
                                <> ")",
                              ),
                            ]),
                            html.span([attribute.class("num hg-muted")], [
                              html.text("PROFILE"),
                            ]),
                          ],
                        )
                      })
                    ])
                },
              ],
            ),
          ]),
        ],
      ),
    ],
  )
}
