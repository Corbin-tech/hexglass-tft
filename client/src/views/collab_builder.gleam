import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver.{type CollabCandidate, type CustomCollabComp}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/primitives

pub type CollabConfig(msg) {
  CollabConfig(
    selected_ids: List(String),
    inspirations: Int,
    search_query: String,
    cost_filter: Option(Int),
    on_search_input: fn(String) -> msg,
    on_select_cost: fn(Option(Int)) -> msg,
    on_toggle_unit: fn(String) -> msg,
    on_clear_units: msg,
    on_adjust_inspirations: fn(Int) -> msg,
    on_open_in_explorer: fn(CustomCollabComp) -> msg,
  )
}

pub fn view(cfg: CollabConfig(msg)) -> Element(msg) {
  let pool = collab_solver.set19_collab_pool()
  let needle = string.lowercase(string.trim(cfg.search_query))
  let visible_pool =
    list.filter(pool, fn(u) {
      let cost_ok = case cfg.cost_filter {
        None -> True
        Some(c) -> u.cost == c
      }
      let query_ok = case needle {
        "" -> True
        q ->
          string.contains(string.lowercase(u.name), q)
          || list.any(u.traits, fn(t) {
            string.contains(string.lowercase(t), q)
          })
      }
      cost_ok && query_ok
    })
  let generated = collab_solver.build_custom_comps(cfg.selected_ids)
  let sona_ready = cfg.inspirations >= 20

  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "collab-builder-view"),
    ],
    [
      html.div([attribute.class("hg-comps-toolbar")], [
        html.div([attribute.class("hg-scope-group")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("SET 19 COLLAB ROSTER"),
          ]),
          icons.dynamic_trait_tag(),
          html.span([attribute.class("num hg-muted")], [
            html.text(
              int.to_string(list.length(cfg.selected_ids))
              <> " SELECTED · "
              <> int.to_string(list.length(pool))
              <> " UNITS",
            ),
          ]),
          case cfg.selected_ids {
            [] -> element.none()
            _ ->
              html.button(
                [
                  attribute.class("hg-tab hg-tab--danger"),
                  attribute.attribute("data-test-id", "collab-clear-btn"),
                  event.on_click(cfg.on_clear_units),
                ],
                [html.text("CLEAR")],
              )
          },
        ]),
        html.div([attribute.class("hg-scope-group")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("SONA UNLOCK"),
          ]),
          html.span(
            [
              attribute.class(case sona_ready {
                True -> "num hg-stage-pill hg-stage-pill--done"
                False -> "num hg-stage-pill"
              }),
              attribute.attribute("data-test-id", "sona-inspiration-count"),
            ],
            [html.text(int.to_string(cfg.inspirations) <> "/20")],
          ),
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "sona-inc-1"),
              event.on_click(cfg.on_adjust_inspirations(1)),
            ],
            [html.text("+1")],
          ),
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "sona-inc-5"),
              event.on_click(cfg.on_adjust_inspirations(5)),
            ],
            [html.text("+5")],
          ),
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "sona-reset"),
              event.on_click(cfg.on_adjust_inspirations(-100)),
            ],
            [html.text("RESET")],
          ),
        ]),
      ]),
      html.div([attribute.class("hg-collab-body")], [
        case generated {
          [] ->
            html.div([attribute.class("hg-collab-hint")], [
              html.span([attribute.class("hg-muted")], [
                html.text(
                  "Select 1–5 Collab champions rolled in your game below to synthesize custom boards and a 7-cost Sona unlock path.",
                ),
              ]),
            ])
          comps ->
            html.div(
              [
                attribute.class("hg-collab-results"),
                attribute.attribute("data-test-id", "collab-recommended-boards"),
              ],
              list.map(comps, fn(c) { view_generated_comp(c, cfg) }),
            )
        },
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text(
                "TAP YOUR LOBBY'S COLLAB CHAMPIONS (OR ALT+SHIFT+C WITH OPT-IN OCR)",
              ),
            ]),
            html.div([attribute.class("hg-scope-group")], [
              primitives.pivot_tab(
                "ALL",
                cfg.cost_filter == None,
                cfg.on_select_cost(None),
              ),
              primitives.pivot_tab(
                "1g",
                cfg.cost_filter == Some(1),
                cfg.on_select_cost(Some(1)),
              ),
              primitives.pivot_tab(
                "2g",
                cfg.cost_filter == Some(2),
                cfg.on_select_cost(Some(2)),
              ),
              primitives.pivot_tab(
                "3g",
                cfg.cost_filter == Some(3),
                cfg.on_select_cost(Some(3)),
              ),
              primitives.pivot_tab(
                "4g",
                cfg.cost_filter == Some(4),
                cfg.on_select_cost(Some(4)),
              ),
              primitives.pivot_tab(
                "5g",
                cfg.cost_filter == Some(5),
                cfg.on_select_cost(Some(5)),
              ),
            ]),
          ]),
          html.input([
            attribute.class("hg-cmd-input"),
            attribute.attribute("data-test-id", "collab-search-input"),
            attribute.placeholder(
              "Filter all 90 Set 19 champions by name or trait (e.g. Ezreal, Yuumi, K/DA)...",
            ),
            attribute.value(cfg.search_query),
            event.on_input(cfg.on_search_input),
          ]),
          html.div(
            [attribute.class("hg-collab-picker-grid")],
            list.map(visible_pool, fn(u) {
              view_unit_toggle(
                u,
                list.contains(cfg.selected_ids, u.unit_id),
                cfg.on_toggle_unit,
              )
            }),
          ),
        ]),
      ]),
    ],
  )
}

fn view_unit_toggle(
  u: CollabCandidate,
  selected: Bool,
  on_toggle: fn(String) -> msg,
) -> Element(msg) {
  let cls = case selected {
    True -> "hg-collab-chip hg-collab-chip--active"
    False -> "hg-collab-chip"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", "collab-pick-" <> u.unit_id),
      event.on_click(on_toggle(u.unit_id)),
    ],
    [
      icons.unit_portrait(u.name, "", u.cost, 1),
      html.div([attribute.class("hg-collab-chip-meta")], [
        html.span([attribute.class("hg-comp-name")], [html.text(u.name)]),
        html.span([attribute.class("hg-muted")], [
          html.text(string.join(u.traits, " · ")),
        ]),
      ]),
    ],
  )
}

fn view_generated_comp(
  comp: CustomCollabComp,
  cfg: CollabConfig(msg),
) -> Element(msg) {
  let all_units = list.append(comp.collab_units, comp.support_units)
  html.article(
    [
      attribute.class("hg-comp-card"),
      attribute.attribute("data-test-id", "collab-comp-" <> comp.id),
    ],
    [
      html.div([attribute.class("hg-collab-comp-head")], [
        html.div([attribute.class("hg-comp-identity")], [
          html.span([attribute.class("num hg-arch-badge")], [
            html.text(comp.archetype_label),
          ]),
          html.span([attribute.class("hg-comp-name")], [html.text(comp.name)]),
        ]),
        html.button(
          [
            attribute.class("hg-tab hg-tab--active"),
            attribute.attribute("data-test-id", "collab-explore-" <> comp.id),
            event.on_click(cfg.on_open_in_explorer(comp)),
          ],
          [html.text("EXPLORE CARRY")],
        ),
      ]),
      html.div([attribute.class("hg-collab-comp-body")], [
        html.div(
          [attribute.class("hg-comp-traits")],
          list.map(comp.active_traits, fn(t) {
            icons.trait_badge(t.trait_name, "", t.count)
          }),
        ),
        html.div(
          [attribute.class("hg-comp-units")],
          list.map(all_units, fn(u) {
            let is_carry = u.unit_id == comp.primary_carry_id
            html.div([attribute.class("hg-comp-unit-col")], [
              icons.unit_portrait(u.name, "", u.cost, case is_carry {
                True -> 2
                False -> 1
              }),
              case is_carry {
                True ->
                  icons.bis_item_strip(
                    list.map(comp.carry_bis, fn(name) { #(name, "") }),
                  )
                False -> element.none()
              },
            ])
          }),
        ),
        html.div([attribute.class("hg-cond-note")], [
          icons.unlock_tag(comp.sona_unlock_note),
          html.text(" " <> comp.sona_unlock_note),
        ]),
      ]),
    ],
  )
}
