import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver.{
  type CollabAugmentTip, type CollabCandidate, type CollabViability,
  type CustomCollabComp,
}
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
    sona_producer_trait: String,
    on_search_input: fn(String) -> msg,
    on_select_cost: fn(Option(Int)) -> msg,
    on_select_sona_trait: fn(String) -> msg,
    on_toggle_unit: fn(String) -> msg,
    on_clear_units: msg,
    on_adjust_inspirations: fn(Int) -> msg,
    on_open_in_explorer: fn(CustomCollabComp) -> msg,
    on_save_board: fn(CustomCollabComp) -> msg,
    /// T-151: the link that restores this board, the text most recently
    /// copied, and a notice for a link that could not be read.
    share_url: String,
    last_copied: String,
    on_copy: fn(String) -> msg,
    notice: Option(String),
  )
}

/// T-151: a shareable collab board.
pub type Board {
  Board(selected_ids: List(String), inspirations: Int, sona_trait: String)
}

/// Encodes a board as `HC1|<inspirations>|<sona trait or ->|<unit,unit,…>`
/// (unit IDs without the `TFT19_` prefix, to keep links short).
pub fn encode_board(b: Board) -> String {
  let units =
    b.selected_ids
    |> list.map(fn(id) { string.replace(id, "TFT19_", "") })
    |> string.join(",")
  let sona = case b.sona_trait {
    "" -> "-"
    t -> t
  }
  string.join(["HC1", int.to_string(b.inspirations), sona, units], "|")
}

/// Decodes a board code. Unknown units, an out-of-range inspiration count,
/// an unknown Sona trait or more than 6 units make the whole code invalid.
pub fn decode_board(raw: String) -> Result(Board, Nil) {
  let pool_ids =
    list.map(collab_solver.set19_collab_pool(), fn(u) { u.unit_id })
  case string.split(string.trim(raw), "|") {
    ["HC1", insp_s, sona_s, units_s] -> {
      let ids = case string.trim(units_s) {
        "" -> []
        s ->
          list.map(string.split(s, ","), fn(u) { "TFT19_" <> string.trim(u) })
      }
      let sona = case sona_s {
        "-" -> ""
        t -> t
      }
      let sona_ok =
        sona == "" || list.contains(collab_solver.sona_producer_options(), sona)
      case int.parse(insp_s) {
        Ok(insp) if insp >= 0 && insp <= 20 && sona_ok ->
          case
            list.length(ids) <= 6
            && list.all(ids, fn(id) { list.contains(pool_ids, id) })
            && list.length(list.unique(ids)) == list.length(ids)
          {
            True ->
              Ok(Board(selected_ids: ids, inspirations: insp, sona_trait: sona))
            False -> Error(Nil)
          }
        _ -> Error(Nil)
      }
    }
    _ -> Error(Nil)
  }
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
  let selected_units =
    list.filter(pool, fn(u) { list.contains(cfg.selected_ids, u.unit_id) })
  let selected_count = list.length(selected_units)
  let generated =
    collab_solver.build_custom_comps_with_sona(
      cfg.selected_ids,
      cfg.sona_producer_trait,
    )
  let viability = collab_solver.evaluate_collab_viability(cfg.selected_ids)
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
            html.text("COLLAB BUILDER"),
          ]),
          icons.dynamic_trait_tag(),
          html.span(
            [
              attribute.class("num hg-muted"),
              attribute.attribute("role", "status"),
              attribute.attribute("aria-atomic", "true"),
            ],
            [html.text(int.to_string(selected_count) <> " / 6 SELECTED")],
          ),
          case selected_count >= 6 {
            True ->
              html.span(
                [
                  attribute.class("num hg-muted"),
                  attribute.attribute("data-test-id", "collab-pool-full-note"),
                ],
                [
                  html.text("POOL FULL — DESELECT A CHAMPION TO ADD ANOTHER"),
                ],
              )
            False -> element.none()
          },
          case cfg.selected_ids {
            [] -> element.none()
            _ ->
              primitives.action_button(
                "CLEAR",
                primitives.DangerAction,
                "collab-clear-btn",
                cfg.on_clear_units,
              )
          },
          case cfg.selected_ids {
            [] -> element.none()
            _ ->
              primitives.action_button(
                case cfg.last_copied == cfg.share_url {
                  True -> "COPIED"
                  False -> "COPY SHARE LINK"
                },
                primitives.QuietAction,
                "collab-copy-share",
                cfg.on_copy(cfg.share_url),
              )
          },
          case cfg.notice {
            Some(text) ->
              html.span(
                [
                  attribute.class("hg-cond-note"),
                  attribute.attribute("data-test-id", "collab-link-notice"),
                  attribute.attribute("role", "status"),
                ],
                [html.text(text)],
              )
            None -> element.none()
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
          primitives.action_button(
            "+1",
            primitives.QuietAction,
            "sona-inc-1",
            cfg.on_adjust_inspirations(1),
          ),
          primitives.action_button(
            "+5",
            primitives.QuietAction,
            "sona-inc-5",
            cfg.on_adjust_inspirations(5),
          ),
          primitives.action_button(
            "RESET",
            primitives.QuietAction,
            "sona-reset",
            cfg.on_adjust_inspirations(-100),
          ),
        ]),
      ]),
      html.div([attribute.class("hg-collab-body")], [
        // 1. Anchored Champion Picker (never jumps off-screen when toggling units)
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("PICK 3–6 COLLAB CHAMPIONS"),
            ]),
            html.div(
              [
                attribute.class("hg-scope-group hg-segmented"),
                attribute.attribute("role", "group"),
                attribute.attribute("aria-label", "Cost"),
              ],
              [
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
              ],
            ),
          ]),
          case selected_units {
            [] -> element.none()
            units ->
              html.div([attribute.class("hg-collab-selected-bar")], [
                html.span([attribute.class("num hg-muted")], [
                  html.text("ACTIVE:"),
                ]),
                ..list.map(units, fn(u) {
                  html.button(
                    [
                      attribute.class("hg-tab hg-tab--active"),
                      event.on_click(cfg.on_toggle_unit(u.unit_id)),
                    ],
                    [html.text(u.name <> " ×")],
                  )
                })
              ])
          },
          primitives.text_field(
            primitives.TextField(
              label: "Filter collab champions by name or trait",
              test_id: "collab-search-input",
              placeholder: "Filter Set 19 champions by name or trait (e.g. Ezreal, Syndra, Rock)...",
              value: cfg.search_query,
              on_input: cfg.on_search_input,
            ),
            "",
          ),
          html.div(
            [attribute.class("hg-collab-picker-grid")],
            list.map(visible_pool, fn(u) {
              view_unit_toggle(
                u,
                list.contains(cfg.selected_ids, u.unit_id),
                selected_count >= 6,
                cfg.on_toggle_unit,
              )
            }),
          ),
        ]),
        // 2. Solver Output (clean single-flow layout: Rating + Sona Producer -> Boards -> Tips)
        case selected_count < 3 {
          True ->
            html.div(
              [
                attribute.class("hg-collab-hint"),
                attribute.attribute("data-test-id", "collab-min-gate"),
              ],
              [
                html.span([attribute.class("hg-muted")], [
                  html.text(
                    "Add at least 3 Collab champions ("
                    <> int.to_string(selected_count)
                    <> "/3) to generate Reroll, Fast 8 Tempo, and Fast 10 Sona boards.",
                  ),
                ]),
              ],
            )
          False ->
            html.div([attribute.class("hg-collab-results")], [
              case selected_count == 4 || selected_count == 5 {
                True ->
                  html.div(
                    [
                      attribute.class("hg-collab-partial-banner"),
                      attribute.attribute(
                        "data-test-id",
                        "collab-partial-banner",
                      ),
                    ],
                    [
                      html.span([attribute.class("num hg-section-label")], [
                        html.text(
                          int.to_string(selected_count)
                          <> " OF 6 COLLAB CHAMPIONS ADDED",
                        ),
                      ]),
                      html.span([attribute.class("hg-muted")], [
                        html.text(
                          "Solver automatically picks 3 or 5 Collab based on whichever builds the stronger 8-unit board.",
                        ),
                      ]),
                    ],
                  )
                False -> element.none()
              },
              view_compact_summary_card(viability, cfg),
              html.div(
                [
                  attribute.class("hg-collab-results"),
                  attribute.attribute(
                    "data-test-id",
                    "collab-recommended-boards",
                  ),
                ],
                list.map(generated, fn(c) { view_generated_comp(c, cfg) }),
              ),
              view_collab_coaching_cards(),
            ])
        },
      ]),
    ],
  )
}

fn view_compact_summary_card(
  v: CollabViability,
  cfg: CollabConfig(msg),
) -> Element(msg) {
  let effective_trait = case cfg.sona_producer_trait {
    "" -> "Auto Best"
    t -> t
  }
  let bis = collab_solver.sona_bis_for_trait(cfg.sona_producer_trait)
  html.div(
    [
      attribute.class("hg-detail-card hg-collab-viability"),
      attribute.attribute("data-test-id", "collab-viability-card"),
    ],
    [
      html.div([attribute.class("hg-collab-viability-inline")], [
        html.div([attribute.class("hg-scope-group")], [
          icons.grade_crest(v.grade),
          html.div([attribute.class("num hg-collab-score")], [
            html.text(int.to_string(v.score)),
            html.span([attribute.class("hg-muted")], [html.text("/100")]),
          ]),
          html.div([], [
            html.div([attribute.class("num hg-section-label")], [
              html.text("COLLAB LOBBY RATING"),
            ]),
            html.div([attribute.class("hg-comp-name")], [html.text(v.headline)]),
          ]),
        ]),
        html.div(
          [
            attribute.class("hg-scope-group"),
            attribute.attribute("data-test-id", "collab-sona-picker"),
          ],
          [
            html.span([attribute.class("num hg-muted")], [
              html.text("SONA (" <> string.uppercase(effective_trait) <> ")"),
            ]),
            icons.bis_item_strip(list.map(bis, fn(name) { #(name, "") })),
          ],
        ),
      ]),
      html.div([attribute.class("hg-scope-group hg-collab-sona-pills")], [
        html.span([attribute.class("num hg-muted")], [html.text("PRODUCER")]),
        html.button(
          [
            attribute.class(case cfg.sona_producer_trait == "" {
              True -> "hg-tab hg-tab--active"
              False -> "hg-tab"
            }),
            attribute.attribute(
              "aria-pressed",
              case cfg.sona_producer_trait == "" {
                True -> "true"
                False -> "false"
              },
            ),
            attribute.attribute("data-test-id", "sona-trait-auto"),
            event.on_click(cfg.on_select_sona_trait("")),
          ],
          [html.text("AUTO")],
        ),
        ..list.map(collab_solver.sona_producer_options(), fn(trait) {
          let active = cfg.sona_producer_trait == trait
          html.button(
            [
              attribute.class(case active {
                True -> "hg-tab hg-tab--active"
                False -> "hg-tab"
              }),
              attribute.attribute("aria-pressed", case active {
                True -> "true"
                False -> "false"
              }),
              attribute.attribute(
                "data-test-id",
                "sona-trait-" <> string.lowercase(trait),
              ),
              event.on_click(cfg.on_select_sona_trait(trait)),
            ],
            [html.text(trait)],
          )
        })
      ]),
    ],
  )
}

fn view_collab_coaching_cards() -> Element(msg) {
  html.div(
    [
      attribute.class("hg-collab-coach-grid"),
      attribute.attribute("data-test-id", "collab-coaching-cards"),
    ],
    [
      html.div([attribute.class("hg-detail-card")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("FAST 10 SONA GAMEPLAN"),
        ]),
        html.ul(
          [attribute.class("hg-tips-list")],
          list.map(collab_solver.fast10_sona_tips(), fn(tip) {
            html.li([], [html.text(tip)])
          }),
        ),
      ]),
      html.div([attribute.class("hg-detail-card")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("BEST COLLAB AUGMENTS"),
        ]),
        html.ul(
          [attribute.class("hg-tips-list")],
          list.map(collab_solver.best_collab_augments(), view_augment_tip),
        ),
      ]),
    ],
  )
}

fn view_augment_tip(tip: CollabAugmentTip) -> Element(msg) {
  html.li([], [
    html.span([attribute.class("num hg-arch-badge")], [
      html.text(string.uppercase(tip.tier)),
    ]),
    html.text(" " <> tip.name <> " — " <> tip.note),
  ])
}

fn view_unit_toggle(
  u: CollabCandidate,
  selected: Bool,
  at_cap: Bool,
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
      attribute.attribute("aria-pressed", case selected {
        True -> "true"
        False -> "false"
      }),
      // At the 6-selection cap the remaining chips are disabled; the update
      // handler guards the state regardless (audit R4-1).
      attribute.disabled(case selected {
        True -> False
        False -> at_cap
      }),
      event.on_click(on_toggle(u.unit_id)),
    ],
    [
      // Decorative beside the adjacent name text: hide the portrait (its alt
      // repeats the name) from the accessibility tree (audit R4-6).
      html.span([attribute.attribute("aria-hidden", "true")], [
        icons.unit_portrait(u.name, "", u.cost, 1),
      ]),
      html.div([attribute.class("hg-collab-chip-meta")], [
        html.span([attribute.class("hg-comp-name")], [html.text(u.name)]),
        html.span(
          [
            attribute.class("hg-muted hg-collab-chip-traits"),
            attribute.title(string.join(u.traits, " · ")),
          ],
          [html.text(string.join(u.traits, " · "))],
        ),
      ]),
    ],
  )
}

fn view_generated_comp(
  comp: CustomCollabComp,
  cfg: CollabConfig(msg),
) -> Element(msg) {
  let all_units = list.append(comp.collab_units, comp.support_units)
  let picked_ids = list.map(comp.collab_units, fn(u) { u.unit_id })
  let is_reroll = string.contains(comp.archetype_label, "REROLL")
  let is_sona_cap = comp.primary_carry_id == "TFT19_Sona"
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
        primitives.action_button(
          "EXPLORE CARRY →",
          primitives.QuietAction,
          "collab-explore-" <> comp.id,
          cfg.on_open_in_explorer(comp),
        ),
        primitives.action_button(
          "SAVE BOARD",
          primitives.QuietAction,
          "collab-save-" <> comp.id,
          cfg.on_save_board(comp),
        ),
      ]),
      html.div([attribute.class("hg-collab-comp-body")], [
        html.div(
          [attribute.class("hg-comp-traits")],
          list.map(comp.active_traits, fn(t) {
            icons.trait_badge(t.trait_name, "", t.count)
          }),
        ),
        // One row; scrolls sideways when narrow, so it is keyboard-focusable.
        html.div(
          [
            attribute.class("hg-comp-units hg-mc-roster hg-collab-roster"),
            attribute.attribute("tabindex", "0"),
            attribute.attribute("role", "group"),
            attribute.attribute("aria-label", comp.name <> " board"),
          ],
          list.map(all_units, fn(u) {
            let is_carry = u.unit_id == comp.primary_carry_id
            let is_pick = list.contains(picked_ids, u.unit_id)
            let star = case is_carry, is_reroll {
              True, True -> 3
              True, False -> 2
              False, _ -> 0
            }
            // The carry and your Collab picks get a heading; units the
            // solver added around them stay plain.
            let #(heading, cls) = case is_carry, is_pick {
              True, _ -> #("CARRY", " hg-mc-unit--core hg-collab-unit--carry")
              False, True -> #(
                "COLLAB",
                " hg-mc-unit--core hg-collab-unit--pick",
              )
              False, False -> #("", "")
            }
            html.div([attribute.class("hg-comp-unit-col hg-mc-unit" <> cls)], [
              html.div([attribute.class("hg-mc-unit-role")], [
                case heading {
                  "" -> element.none()
                  _ ->
                    html.span([attribute.class("hg-role-heading")], [
                      html.text(heading),
                    ])
                },
              ]),
              icons.unit_target_portrait(u.name, "", u.cost, star),
              html.span(
                [attribute.class("hg-mc-unit-name"), attribute.title(u.name)],
                [html.text(u.name)],
              ),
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
          case is_sona_cap {
            True -> icons.unlock_tag(comp.sona_unlock_note)
            False -> element.none()
          },
          html.text(case is_sona_cap {
            True -> " " <> comp.sona_unlock_note
            False -> comp.sona_unlock_note
          }),
        ]),
      ]),
    ],
  )
}
