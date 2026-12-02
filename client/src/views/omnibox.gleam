import gleam/list
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{type LeaderboardEntry, type MetaComp}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot.{LumenFocused, LumenObservant}
import ui/primitives

pub type OmniboxConfig(msg) {
  OmniboxConfig(
    query: String,
    comps: List(MetaComp),
    players: List(LeaderboardEntry),
    on_query_input: fn(String) -> msg,
    on_close: msg,
    on_jump_comp: fn(MetaComp) -> msg,
    on_jump_unit: fn(String) -> msg,
    on_jump_leaderboard: msg,
  )
}

/// DPM.LOL-inspired global Ctrl+K omnibox searching Comps, Set 19 Units, and Players.
pub fn view(cfg: OmniboxConfig(msg)) -> Element(msg) {
  let needle = string.lowercase(string.trim(cfg.query))

  let matched_comps =
    cfg.comps
    |> list.filter(fn(c) {
      needle == "" || string.contains(string.lowercase(c.name), needle)
    })
    |> list.take(4)

  let matched_units =
    collab_solver.set19_collab_pool()
    |> list.filter(fn(u) {
      needle == "" || string.contains(string.lowercase(u.name), needle)
    })
    |> list.take(5)

  let matched_players =
    cfg.players
    |> list.filter(fn(p) {
      needle == "" || string.contains(string.lowercase(p.game_name), needle)
    })
    |> list.take(3)

  html.div(
    [
      attribute.class("hg-modal-backdrop"),
      attribute.attribute("data-test-id", "omnibox-modal"),
    ],
    [
      html.div([attribute.class("hg-modal")], [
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
                attribute.class("hg-tab"),
                attribute.attribute("data-test-id", "omnibox-close-btn"),
                event.on_click(cfg.on_close),
              ],
              [html.text("ESC")],
            ),
          ]),
        ]),
        html.div([attribute.class("hg-modal-body")], [
          html.input([
            attribute.class("hg-cmd-input"),
            attribute.attribute("data-test-id", "omnibox-input"),
            attribute.placeholder(
              "Search Set 19 comps, champions, or Challenger players...",
            ),
            attribute.value(cfg.query),
            event.on_input(cfg.on_query_input),
          ]),
          html.div([attribute.class("hg-logger-results")], [
            case matched_comps, matched_units, matched_players {
              [], [], [] ->
                primitives.lumen_empty_state(
                  LumenObservant,
                  "NO MATCHES",
                  "Try a Set 19 champion (Ahri, Ezreal, Sona), comp, or Challenger tag.",
                )
              _, _, _ -> element.none()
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
                        attribute.class("hg-logger-row hg-logger-pick-btn"),
                        attribute.attribute(
                          "data-test-id",
                          "omni-unit-" <> u.unit_id,
                        ),
                        event.on_click(cfg.on_jump_unit(u.unit_id)),
                      ],
                      [
                        html.span([attribute.class("hg-entity-cell")], [
                          icons.unit_portrait(u.name, "", u.cost, 1),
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
                        attribute.class("hg-logger-row hg-logger-pick-btn"),
                        attribute.attribute(
                          "data-test-id",
                          "omni-player-" <> p.game_name,
                        ),
                        event.on_click(cfg.on_jump_leaderboard),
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
                          html.text("LADDER"),
                        ]),
                      ],
                    )
                  })
                ])
            },
          ]),
        ]),
      ]),
    ],
  )
}
