import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import hexglass/board_review
import hexglass/comp_roles
import hexglass/curated_comps
import hexglass/domain.{
  type CompGuide, type CompPositioning, type ItemInsight, type MetaComp,
  type PositionedUnit, CompGuide, Flex,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/primitives

pub type DetailConfig(msg) {
  DetailConfig(
    comp: MetaComp,
    guide: Option(CompGuide),
    positioning: Option(CompPositioning),
    positioning_variant: String,
    on_back: msg,
    on_select_positioning_variant: fn(String) -> msg,
    on_open_in_explorer: fn(MetaComp) -> msg,
    /// T-150: the deep link to this comp (`#/comps?comp=<id>`).
    share_url: String,
    last_copied: String,
    on_copy: fn(String) -> msg,
    /// Opens the comp editor on a copy of this comp.
    on_save_as_mine: msg,
  )
}

/// Immediate local fallback guide so the detail view opens with zero blank flash
/// while `/api/comps/guide` resolves.
pub fn fallback_guide(comp: MetaComp) -> CompGuide {
  CompGuide(
    comp_id: comp.comp_id,
    archetype: Flex,
    tempo_window: "Stabilize 4-2 @ Lvl 8",
    starting_board: ["Strongest 2* Frontline", "Matched Carry Holder"],
    item_holder: "2-Cost Tempo Holder",
    item_priority: [
      "Tear of the Goddess",
      "B.F. Sword",
      "Recurve Bow",
      "Giant's Belt",
    ],
    tips: [
      "Stage 2: Play upgraded pairs and slam flexible carry or frontline items.",
      "Stage 4: Roll on 4-2 at Level 8 to stabilize around your primary carry.",
    ],
    unlock_notes: [],
    opener_tips: [
      "Play 2* frontline + matched backline item holder through Stage 2–3.",
    ],
    holder_chains: [
      "Transfer completed carry items off <= 2-cost holders onto your 4-cost/5-cost carry on 4-2.",
    ],
    max_cap_tips: [
      "Level 9/10 Cap: Replace 1-cost trait bots with 2* 5-cost frontline and utility.",
    ],
  )
}

pub fn view(cfg: DetailConfig(msg)) -> Element(msg) {
  let comp = cfg.comp
  // Until the authored guide resolves, the local fallback stands in — any
  // card it feeds is marked PROVISIONAL so generic defaults are never
  // mistaken for measured telemetry.
  let guide_is_fallback = cfg.guide == option.None
  let guide = case cfg.guide {
    option.Some(g) -> g
    option.None -> fallback_guide(comp)
  }

  html.section(
    [
      attribute.class("hg-detail-wrap"),
      attribute.attribute("data-test-id", "comp-detail-view"),
    ],
    [
      html.div([attribute.class("hg-detail-topbar")], [
        html.div([attribute.class("hg-comp-identity")], [
          primitives.action_button(
            "<- BACK",
            primitives.QuietAction,
            "comp-detail-back-btn",
            cfg.on_back,
          ),
          primitives.action_button(
            case cfg.last_copied == cfg.share_url {
              True -> "COPIED"
              False -> "COPY LINK"
            },
            primitives.QuietAction,
            "comp-detail-copy-link",
            cfg.on_copy(cfg.share_url),
          ),
          primitives.action_button(
            "SAVE AS MY COMP",
            primitives.QuietAction,
            "comp-detail-save-as-mine",
            cfg.on_save_as_mine,
          ),
          icons.tier_badge(comp.tier),
          // h2: the comp name is the page heading of the detail view.
          html.h2([attribute.class("hg-detail-title")], [
            html.text(comp.name),
          ]),
          html.span(
            [
              attribute.class("num hg-arch-badge"),
              attribute.attribute("data-test-id", "comp-detail-archetype"),
            ],
            // The data-driven plan (reroll level / fast 8/9) wins over the
            // authored guide's archetype, which fits only its own carry.
            [
              html.text(case curated_comps.find(comp.comp_id) {
                Ok(curated) -> curated_comps.archetype_label(curated)
                Error(Nil) ->
                  comp_roles.game_plan(comp.units, comp.primary_trait_id).level_label
              }),
            ],
          ),
          // The authored tempo is accurate only for a carry-specific guide.
          case guide.archetype {
            domain.Flex -> element.none()
            _ ->
              html.span([attribute.class("num hg-status-pill")], [
                html.text(guide.tempo_window),
              ])
          },
        ]),
        html.div([attribute.class("hg-comp-actions")], [
          primitives.action_button(
            "OPEN IN EXPLORER",
            primitives.PrimaryAction,
            "comp-detail-explore-btn",
            cfg.on_open_in_explorer(comp),
          ),
        ]),
      ]),
      html.div([attribute.class("hg-detail-grid")], [
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("STARTING BOARD & EARLY GAME"),
            ]),
            case guide_is_fallback {
              True -> provisional_badge("guide-provisional-starting-board")
              False -> element.none()
            },
            html.span([attribute.class("num hg-muted")], [
              html.text("HOLDER: " <> guide.item_holder),
            ]),
          ]),
          html.div(
            [attribute.class("hg-detail-chips")],
            list.map(guide.starting_board, fn(unit_name) {
              html.span([attribute.class("hg-pill")], [html.text(unit_name)])
            }),
          ),
          html.div([attribute.class("hg-detail-subhead")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("FINAL TRAITS"),
            ]),
          ]),
          html.div(
            [attribute.class("hg-detail-chips")],
            list.map(comp.traits, fn(t) {
              icons.trait_badge(t.display_name, t.icon_path, t.tier_level)
            }),
          ),
          case comp.force_conditions {
            [] -> element.none()
            conds ->
              html.div([], [
                html.div([attribute.class("hg-detail-subhead")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("PLAY CONDITIONS"),
                  ]),
                ]),
                html.div(
                  [
                    attribute.class("hg-force-chips"),
                    attribute.attribute(
                      "data-test-id",
                      "comp-detail-force-conditions",
                    ),
                  ],
                  list.map(conds, fn(cond) {
                    html.span([attribute.class("num hg-force-chip")], [
                      html.text(cond),
                    ])
                  }),
                ),
              ])
          },
        ]),
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("ITEM PRIORITY (CAROUSEL)"),
            ]),
            case guide_is_fallback {
              True -> provisional_badge("guide-provisional-item-priority")
              False -> element.none()
            },
          ]),
          html.div(
            [attribute.class("hg-prio-chain")],
            list.index_map(guide.item_priority, fn(item_name, idx) {
              html.span([attribute.class("hg-prio-step")], [
                case idx > 0 {
                  True ->
                    html.span([attribute.class("num hg-muted")], [
                      html.text(" > "),
                    ])
                  False -> element.none()
                },
                html.span([attribute.class("hg-pill")], [
                  icons.item_icon(item_name, ""),
                  html.text(item_name),
                ]),
              ])
            }),
          ),
          view_thiefs_gloves(comp.thiefs_gloves),
          html.div([attribute.class("hg-detail-subhead")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("ITEMS BY UNIT"),
            ]),
          ]),
          html.div(
            [attribute.class("hg-bis-list")],
            comp.units
              |> list.filter(fn(u) { u.bis_items != [] })
              |> list.flat_map(fn(u) {
                list.map(u.bis_items, fn(item) {
                  html.div(
                    [
                      attribute.class(
                        "hg-bis-row hg-role--"
                        <> u.role
                        <> " "
                        <> case item.sample_size {
                          0 -> ""
                          n -> primitives.low_sample_row_class(n)
                        },
                      ),
                    ],
                    [
                      html.div([attribute.class("hg-bis-name")], [
                        icons.item_icon(item.display_name, item.icon_path),
                        primitives.role_tag(u.role),
                        html.span([], [
                          html.text(
                            u.display_name <> " · " <> item.display_name,
                          ),
                        ]),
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
                            // crisp LOW badge at full contrast beside n on
                            // every sub-50-sample telemetry row.
                            primitives.low_n_badge(item.sample_size),
                          ])
                      },
                    ],
                  )
                })
              }),
          ),
          case comp.tank_bis {
            [] -> element.none()
            tank_items ->
              html.div([], [
                html.div([attribute.class("hg-detail-subhead")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("BEST TANK ITEMS (FRONTLINE)"),
                  ]),
                ]),
                html.div(
                  [
                    attribute.class("hg-bis-list"),
                    attribute.attribute("data-test-id", "comp-detail-tank-bis"),
                  ],
                  list.map(tank_items, fn(item) {
                    html.div(
                      [
                        attribute.class(
                          "hg-bis-row "
                          <> primitives.low_sample_row_class(item.sample_size),
                        ),
                      ],
                      [
                        html.div([attribute.class("hg-bis-name")], [
                          icons.item_icon(item.display_name, item.icon_path),
                          html.span([], [html.text(item.display_name)]),
                        ]),
                        html.div([attribute.class("hg-bis-metrics")], [
                          html.span([attribute.class("num")], [
                            html.text(primitives.format_2dp(item.avg_place)),
                          ]),
                          primitives.delta_badge(item.delta),
                          html.span([attribute.class("num hg-muted")], [
                            html.text("n=" <> int.to_string(item.sample_size)),
                          ]),
                          // crisp LOW badge at full contrast
                          // beside n on every sub-50-sample telemetry row.
                          primitives.low_n_badge(item.sample_size),
                        ]),
                      ],
                    )
                  }),
                ),
              ])
          },
          case comp.utility_items {
            [] -> element.none()
            util_items ->
              html.div([], [
                html.div([attribute.class("hg-detail-subhead")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text("UTILITY ITEMS (SHRED / ANTI-HEAL)"),
                  ]),
                  case comp.utility_holder {
                    "" -> element.none()
                    holder ->
                      html.span(
                        [
                          attribute.class("num hg-muted"),
                          attribute.attribute(
                            "data-test-id",
                            "comp-detail-utility-holder",
                          ),
                        ],
                        [html.text("BEST HOLDER: " <> holder)],
                      )
                  },
                ]),
                html.div(
                  [
                    attribute.class("hg-bis-list"),
                    attribute.attribute(
                      "data-test-id",
                      "comp-detail-utility-bis",
                    ),
                  ],
                  list.map(util_items, fn(item) {
                    html.div(
                      [
                        attribute.class(
                          "hg-bis-row "
                          <> primitives.low_sample_row_class(item.sample_size),
                        ),
                      ],
                      [
                        html.div([attribute.class("hg-bis-name")], [
                          icons.item_icon(item.display_name, item.icon_path),
                          html.span([], [html.text(item.display_name)]),
                        ]),
                        html.div([attribute.class("hg-bis-metrics")], [
                          html.span([attribute.class("num")], [
                            html.text(primitives.format_2dp(item.avg_place)),
                          ]),
                          primitives.delta_badge(item.delta),
                          html.span([attribute.class("num hg-muted")], [
                            html.text("n=" <> int.to_string(item.sample_size)),
                          ]),
                          // crisp LOW badge at full contrast
                          // beside n on every sub-50-sample telemetry row.
                          primitives.low_n_badge(item.sample_size),
                        ]),
                      ],
                    )
                  }),
                ),
              ])
          },
        ]),
        // A curated comp's written guide is its plan; the derived plan and
        // contest math need measured boards.
        case curated_comps.find(comp.comp_id) {
          Ok(_) -> element.none()
          Error(Nil) ->
            view_game_plan(comp_roles.game_plan(
              comp.units,
              comp.primary_trait_id,
            ))
        },
        case comp.sample_size {
          0 -> element.none()
          _ -> view_contest_and_pool_card(comp)
        },
        html.div([attribute.class("hg-detail-card hg-detail-card--wide")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("HOW TO PLAY (STAGE-BY-STAGE TIPS)"),
            ]),
          ]),
          // The flex guide's tips assume a fast-8 comp; the GAME PLAN card
          // covers leveling for comps with no carry-specific guide.
          case guide.archetype {
            domain.Flex ->
              html.p([attribute.class("hg-muted")], [
                html.text("See GAME PLAN above for this comp's leveling."),
              ])
            _ ->
              html.ul(
                [attribute.class("hg-tip-list")],
                list.map(guide.tips, fn(tip) {
                  html.li([attribute.class("hg-tip-item")], [html.text(tip)])
                }),
              )
          },
          case guide.unlock_notes {
            [] -> element.none()
            notes ->
              html.div([attribute.class("hg-unlock-callout")], [
                html.span([attribute.class("num hg-section-label")], [
                  html.text("SET 19 UNLOCK CALLOUTS"),
                ]),
                html.ul(
                  [attribute.class("hg-tip-list")],
                  list.map(notes, fn(note) {
                    html.li([attribute.class("hg-tip-item")], [
                      icons.unlock_tag(note),
                      html.text(" " <> note),
                    ])
                  }),
                ),
              ])
          },
        ]),
        case
          guide.opener_tips != []
          || guide.holder_chains != []
          || guide.max_cap_tips != []
        {
          False -> element.none()
          True ->
            html.div(
              [
                attribute.class("hg-detail-card hg-detail-card--wide"),
                attribute.attribute("data-test-id", "comp-detail-enrichment"),
              ],
              [
                html.div([attribute.class("hg-hud-card-head")], [
                  html.h3([attribute.class("num hg-section-label")], [
                    html.text(
                      "OPENERS · ITEM-HOLDER CHAINS · MAX-CAP (LVL 9/10)",
                    ),
                  ]),
                  case guide_is_fallback {
                    True -> provisional_badge("guide-provisional-openers")
                    False -> element.none()
                  },
                ]),
                view_guide_sublist("BEST OPENERS", guide.opener_tips),
                view_guide_sublist("ITEM-HOLDER CHAINS", guide.holder_chains),
                view_guide_sublist(
                  "MAX-CAP & LEVEL 9/10 TRANSITIONS",
                  guide.max_cap_tips,
                ),
              ],
            )
        },
        case cfg.positioning {
          option.None -> element.none()
          option.Some(positioning) -> view_positioning(cfg, comp, positioning)
        },
      ]),
    ],
  )
}

/// T-083: RECOMMENDED POSITIONING — a 4x7 clip-path hex grid of the player's
/// own half (row 0 = back row nearest the bench, rendered at the bottom).
/// STANDARD | CORNER variants are both always offered (multiple options,
/// never a single command); consensus chips + provenance keep the source
/// honest. Reference page only — no live in-game prescriptions.
fn view_positioning(
  cfg: DetailConfig(msg),
  comp: MetaComp,
  positioning: CompPositioning,
) -> Element(msg) {
  let variant = case
    list.find(positioning.variants, fn(v) { v.name == cfg.positioning_variant })
  {
    Ok(v) -> v
    Error(Nil) ->
      case positioning.variants {
        [first, ..] -> first
        [] ->
          domain.PositioningVariant(
            name: "STANDARD",
            positioned_units: [],
            sample_n: 0,
          )
      }
  }
  let provenance_label = case positioning.provenance {
    domain.ConsensusData -> "CONSENSUS"
    domain.TemplateOnly -> "TEMPLATE"
  }
  html.div(
    [
      attribute.class("hg-detail-card hg-detail-card--wide"),
      attribute.attribute("data-test-id", "pos-section"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.h3([attribute.class("num hg-section-label")], [
          html.text("RECOMMENDED POSITIONING"),
        ]),
        // Both variants always offered; the active one is highlighted.
        html.div([attribute.class("hg-pos-variant-tabs")], [
          positioning_variant_tab(cfg, "STANDARD"),
          positioning_variant_tab(cfg, "CORNER"),
        ]),
        html.span(
          [
            attribute.class("num hg-pos-provenance"),
            attribute.attribute("data-test-id", "pos-provenance"),
          ],
          [
            html.text(
              provenance_label <> " · n=" <> int.to_string(variant.sample_n),
            ),
          ],
        ),
      ]),
      // An empty variant (a named layout with no measured boards behind it)
      // must not render as a silently all-empty 28-hex board: show the
      // honest empty-state note instead.
      case variant.positioned_units {
        [] ->
          html.p(
            [
              attribute.class("hg-pos-empty"),
              attribute.attribute("data-test-id", "pos-empty-note"),
            ],
            [
              html.text(
                "No positioning telemetry recorded for this variant yet.",
              ),
            ],
          )
        _ ->
          html.div(
            [attribute.class("hg-pos-board")],
            list.flat_map([3, 2, 1, 0], fn(row) {
              [view_pos_row(comp, variant.positioned_units, row)]
            }),
          )
      },
      // The legend explains the board's colour coding; without a board it
      // would float unanchored, so it hides with the empty note.
      case variant.positioned_units {
        [] -> element.none()
        _ ->
          html.div([attribute.class("hg-pos-legend")], [
            html.span(
              [attribute.class("hg-pos-legend-chip hg-pos-role--carry")],
              [
                html.text("CARRY"),
              ],
            ),
            html.span(
              [attribute.class("hg-pos-legend-chip hg-pos-role--frontline")],
              [
                html.text("FRONTLINE"),
              ],
            ),
            html.span(
              [attribute.class("hg-pos-legend-chip hg-pos-role--utility")],
              [
                html.text("UTILITY"),
              ],
            ),
            html.span([attribute.class("num hg-muted")], [
              html.text(
                "ROW 0 = BACK LINE · VS ASSASSIN: CORNER THE CARRY AND BODY-BLOCK WITH 2 FRONTLINE",
              ),
            ]),
          ])
      },
    ],
  )
}

fn positioning_variant_tab(
  cfg: DetailConfig(msg),
  name: String,
) -> Element(msg) {
  let is_active = cfg.positioning_variant == name
  let cls = case is_active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("aria-pressed", bool_str(is_active)),
      event.on_click(cfg.on_select_positioning_variant(name)),
    ],
    [html.text(name)],
  )
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}

/// One board row; odd data rows (front-adjacent) keep the hex offset rhythm.
fn view_pos_row(
  comp: MetaComp,
  units: List(PositionedUnit),
  row: Int,
) -> Element(msg) {
  let row_class = case row % 2 == 1 {
    True -> "hg-pos-row hg-pos-row--offset"
    False -> "hg-pos-row"
  }
  html.div(
    [attribute.class(row_class)],
    list.map([0, 1, 2, 3, 4, 5, 6], fn(col) {
      case
        list.find(units, fn(u) { u.board_row == row && u.board_col == col })
      {
        Ok(unit) -> view_pos_cell(comp, unit, row, col, True)
        Error(Nil) -> view_pos_cell(comp, unit_missing(), row, col, False)
      }
    }),
  )
}

fn unit_missing() -> PositionedUnit {
  domain.PositionedUnit(
    unit_id: "",
    name: "",
    board_row: 0,
    board_col: 0,
    star_target: 0,
    role: domain.Utility,
    consensus_pct: option.None,
  )
}

fn view_pos_cell(
  comp: MetaComp,
  unit: PositionedUnit,
  row: Int,
  col: Int,
  occupied: Bool,
) -> Element(msg) {
  let role_class = case unit.role {
    domain.Carry -> "hg-pos-role--carry"
    domain.Frontline -> "hg-pos-role--frontline"
    domain.Utility -> "hg-pos-role--utility"
  }
  let cell_class = case occupied {
    True -> "hg-hex-cell hg-hex-cell--occupied " <> role_class
    False -> "hg-hex-cell hg-hex-cell--empty"
  }
  html.div(
    [
      attribute.class(cell_class),
      attribute.attribute(
        "data-test-id",
        "pos-cell-" <> int.to_string(row) <> "-" <> int.to_string(col),
      ),
    ],
    case occupied {
      False -> []
      True -> {
        // Portrait cost/icon resolve from the comp unit list; the name-based
        // splash fallback covers units outside it.
        let #(icon_url, cost) = case
          list.find(comp.units, fn(u) { u.unit_id == unit.unit_id })
        {
          Ok(u) -> #(u.icon_path, u.cost)
          Error(Nil) -> #("", 1)
        }
        [
          icons.unit_portrait(unit.name, icon_url, cost, unit.star_target),
          case unit.consensus_pct {
            option.Some(pct) ->
              html.span([attribute.class("num hg-pos-consensus")], [
                html.text(primitives.format_2dp(pct) <> "%"),
              ])
            option.None -> element.none()
          },
        ]
      }
    },
  )
}

fn view_guide_sublist(title: String, items: List(String)) -> Element(msg) {
  case items {
    [] -> element.none()
    rows ->
      html.div([attribute.class("hg-detail-subhead")], [
        html.span([attribute.class("num hg-section-label")], [html.text(title)]),
        html.ul(
          [attribute.class("hg-tip-list")],
          list.map(rows, fn(r) {
            html.li([attribute.class("hg-tip-item")], [html.text(r)])
          }),
        ),
      ])
  }
}

/// Data-driven game plan: leveling pattern, the units to upgrade, and the
/// cheap units of the comp's main trait to open with.
fn view_game_plan(plan: comp_roles.GamePlan) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card hg-detail-card--wide"),
      attribute.attribute("data-test-id", "comp-game-plan"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.h3([attribute.class("num hg-section-label")], [
          html.text("GAME PLAN"),
        ]),
        html.span([attribute.class("num hg-cond-badge")], [
          html.text(plan.level_label),
        ]),
      ]),
      html.div([attribute.class("hg-detail-subhead")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("UPGRADE TARGETS"),
        ]),
      ]),
      html.div(
        [attribute.class("hg-detail-chips")],
        list.map(plan.star_targets, fn(t) {
          html.span([attribute.class("num hg-pill")], [html.text(t)])
        }),
      ),
      case plan.early_units {
        [] -> element.none()
        early ->
          html.div([], [
            html.div([attribute.class("hg-detail-subhead")], [
              html.span([attribute.class("num hg-section-label")], [
                html.text("EARLY UNITS"),
              ]),
            ]),
            html.div(
              [attribute.class("hg-detail-chips")],
              list.map(early, fn(name) {
                html.span([attribute.class("hg-pill")], [html.text(name)])
              }),
            ),
          ])
      },
      html.div([attribute.class("hg-detail-subhead")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("LEVELING"),
        ]),
      ]),
      html.ul(
        [attribute.class("hg-tip-list")],
        list.map(plan.steps, fn(step) {
          html.li([attribute.class("hg-tip-item")], [html.text(step)])
        }),
      ),
    ],
  )
}

/// Thief's Gloves verdict for this comp, from the ledger: good when the
/// comp places at least 0.15 better with it, avoid when 0.15 worse, else
/// neutral. Under 3 games the sample is too small to call.
fn view_thiefs_gloves(insight: Option(ItemInsight)) -> Element(msg) {
  case insight {
    None -> element.none()
    Some(tg) -> {
      let stats =
        " · avg "
        <> primitives.format_2dp(tg.avg_place)
        <> " · n="
        <> int.to_string(tg.sample_size)
      let verdict = case tg.sample_size < 3, tg.delta {
        True, _ -> "too few games to call" <> stats
        False, d if d <=. -0.15 ->
          "good in this comp, best on " <> tg.holder_name <> stats
        False, d if d >=. 0.15 -> "avoid in this comp" <> stats
        False, _ -> "neutral here, best on " <> tg.holder_name <> stats
      }
      html.div(
        [
          attribute.class("hg-detail-subhead"),
          attribute.attribute("data-test-id", "comp-detail-thiefs-gloves"),
        ],
        [
          html.span([attribute.class("num hg-section-label")], [
            html.text("THIEF'S GLOVES"),
          ]),
          html.span([attribute.class("num hg-muted")], [html.text(verdict)]),
          primitives.delta_badge(tg.delta),
        ],
      )
    }
  }
}

/// The local fallback guide is a stand-in, never measured telemetry: cards
/// it feeds carry this badge so generic defaults are never mistaken for
/// data (honest-sample discipline, applied to prose).
/// T-137: Contest & Shared-Pool Roll Math card showing expected lobby
/// contesters `Binomial(7, pick_share)` and expected gold per carry copy.
fn view_contest_and_pool_card(comp: MetaComp) -> Element(msg) {
  let carry_cost = case
    list.find(comp.units, fn(u) { u.unit_id == comp.primary_carry_id })
  {
    Ok(u) -> u.cost
    Error(_) -> 4
  }
  let pool = board_review.pool_size_for_cost(carry_cost)
  let pick_share = comp.play_rate /. 100.0
  let exp_contesters = board_review.expected_contesters(pick_share)
  let p_contested =
    board_review.prob_at_least_one_contester(pick_share) *. 100.0
  let #(distinct, tier_odds, level_label) = case carry_cost {
    1 -> #(14, 0.45, "L5")
    2 -> #(13, 0.4, "L6")
    3 -> #(13, 0.4, "L7")
    4 -> #(13, 0.2667, "L8")
    _ -> #(8, 0.15, "L9")
  }
  let gold_open =
    board_review.expected_gold_per_copy(pool, distinct, tier_odds, 0, 0)
  let gold_contested =
    board_review.expected_gold_per_copy(pool, distinct, tier_odds, 4, 2)
  html.div(
    [
      attribute.class("hg-detail-card hg-detail-card--wide"),
      attribute.attribute("data-test-id", "comp-pool-contest-card"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.h3([attribute.class("num hg-section-label")], [
          html.text("CONTEST & SHARED-POOL ROLL MATH"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text(
            int.to_string(carry_cost)
            <> "-COST POOL ("
            <> int.to_string(pool)
            <> " COPIES) @ "
            <> level_label,
          ),
        ]),
      ]),
      html.div([attribute.class("hg-comp-stats")], [
        html.div([attribute.class("hg-comp-stat")], [
          html.span([attribute.class("hg-muted")], [html.text("EXP CONTESTERS")]),
          html.span([attribute.class("num")], [
            html.text(primitives.format_2dp(exp_contesters)),
          ]),
        ]),
        html.div([attribute.class("hg-comp-stat")], [
          html.span([attribute.class("hg-muted")], [html.text("P(>=1 CONTEST)")]),
          html.span([attribute.class("num")], [
            html.text(primitives.format_2dp(p_contested) <> "%"),
          ]),
        ]),
        html.div([attribute.class("hg-comp-stat")], [
          html.span([attribute.class("hg-muted")], [html.text("OPEN GOLD/COPY")]),
          html.span([attribute.class("num")], [
            html.text(primitives.format_2dp(gold_open) <> "g"),
          ]),
        ]),
        html.div([attribute.class("hg-comp-stat")], [
          html.span([attribute.class("hg-muted")], [
            html.text("4 TAKEN GOLD/COPY"),
          ]),
          html.span([attribute.class("num")], [
            html.text(primitives.format_2dp(gold_contested) <> "g"),
          ]),
        ]),
      ]),
    ],
  )
}

fn provisional_badge(test_id: String) -> Element(msg) {
  html.span(
    [
      attribute.class("num hg-provisional-badge"),
      attribute.attribute("data-test-id", test_id),
      attribute.attribute(
        "title",
        "Generic guidance — no measured guide for this comp yet",
      ),
    ],
    [html.text("PROVISIONAL")],
  )
}
