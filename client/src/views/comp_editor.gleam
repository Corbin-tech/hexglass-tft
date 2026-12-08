//// "My comps": the player's saved comps and the editor for one comp.
//// The editor is one page in three parts — board, details, guide — with the
//// problems that block saving listed beside the Save button.

import api/client.{type ItemOption, type TraitOption, type UnitOption}
import app/comp_editor.{type Msg, type State} as editor
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/community.{type Comp, type CompUnit}
import hexglass/domain.{type AccountStatus}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/mascot
import ui/primitives

pub type Config(msg) {
  Config(
    state: State,
    units: List(UnitOption),
    items: List(ItemOption),
    traits: List(TraitOption),
    account: Option(AccountStatus),
    /// The text last copied, to confirm a copied share code.
    last_copied: String,
    on_copy: fn(String) -> msg,
    wrap: fn(Msg) -> msg,
    on_open_profile: msg,
  )
}

/// The catalog lists a champion's traits by display name; comps store
/// trait ids, so names are swapped for ids here.
pub fn champions(
  units: List(UnitOption),
  traits: List(TraitOption),
) -> List(editor.Champion) {
  list.map(units, fn(u) {
    editor.Champion(
      id: u.api_name,
      name: u.name,
      cost: u.cost,
      traits: list.filter_map(u.traits, fn(name) {
        list.find(traits, fn(t) { t.name == name })
        |> result.map(fn(t) { t.api_name })
      }),
    )
  })
}

pub fn view(cfg: Config(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-ce"),
      attribute.attribute("data-test-id", "my-comps"),
    ],
    case cfg.account {
      Some(a) if a.signed_in && !a.needs_handle ->
        case cfg.state.screen {
          editor.Listing -> view_listing(cfg)
          editor.Editing(comp_id) -> view_editor(cfg, comp_id)
        }
      Some(a) if a.signed_in ->
        gate(
          cfg,
          "Pick a handle first",
          "Your handle is shown on comps you publish.",
          "PICK A HANDLE",
        )
      Some(a) if a.configured ->
        gate(
          cfg,
          "Sign in to create comps",
          "Comps you create are saved to your Hexglass account.",
          "SIGN IN",
        )
      _ -> [
        primitives.lumen_empty_state(
          mascot.LumenSleeping,
          "Accounts aren't set up",
          "Creating comps needs a Hexglass account, which this install doesn't have configured.",
        ),
      ]
    },
  )
}

fn gate(
  cfg: Config(msg),
  title: String,
  detail: String,
  action: String,
) -> List(Element(msg)) {
  [
    html.div([attribute.class("hg-detail-card hg-ce-gate")], [
      html.h2([attribute.class("hg-detail-title")], [html.text(title)]),
      html.p([attribute.class("hg-muted")], [html.text(detail)]),
      primitives.action_button(
        action,
        primitives.PrimaryAction,
        "my-comps-sign-in",
        cfg.on_open_profile,
      ),
    ]),
  ]
}

fn notice(state: State) -> Element(msg) {
  case state.notice {
    Some(text) ->
      html.p(
        [
          attribute.class("hg-muted hg-ce-notice"),
          attribute.attribute("data-test-id", "comp-editor-notice"),
          attribute.attribute("role", "status"),
        ],
        [html.text(text)],
      )
    None -> element.none()
  }
}

// ── Listing ─────────────────────────────────────────────────────────────────

fn view_listing(cfg: Config(msg)) -> List(Element(msg)) {
  let state = cfg.state
  [
    html.div([attribute.class("hg-ce-head")], [
      html.h1([attribute.class("hg-detail-title")], [html.text("My comps")]),
      primitives.action_button(
        "NEW COMP",
        primitives.PrimaryAction,
        "comp-new",
        cfg.wrap(editor.StartNew),
      ),
    ]),
    notice(state),
    case state.mine, state.loading {
      None, True -> primitives.result_skeleton("Loading your comps", 3, 3)
      None, False | Some([]), _ ->
        primitives.lumen_empty_state(
          mascot.LumenObservant,
          "No comps yet",
          "Build a board, pick each champion's items and add a short guide. Start with NEW COMP.",
        )
      Some(comps), _ ->
        html.ul(
          [attribute.class("hg-ce-list")],
          list.map(comps, fn(c) { view_row(cfg, c) }),
        )
    },
  ]
}

fn view_row(cfg: Config(msg), comp: Comp) -> Element(msg) {
  let d = comp.draft
  let confirming = cfg.state.confirm_delete == Some(comp.id)
  html.li(
    [
      attribute.class("hg-ce-row"),
      attribute.attribute("data-test-id", "my-comp-row"),
    ],
    [
      html.div([attribute.class("hg-ce-row-main")], [
        html.span([attribute.class("hg-ce-row-name")], [html.text(d.name)]),
        html.span([attribute.class("num hg-muted")], [
          html.text(
            string.uppercase(community.archetype_label(d.archetype))
            <> " · "
            <> string.uppercase(community.visibility_to_string(d.visibility))
            <> " · PATCH "
            <> d.patch
            <> case comp.is_hidden {
              True -> " · HIDDEN BY MODERATION"
              False -> ""
            }
            <> case community.guide_is_empty(d.guide) {
              True -> " · NO GUIDE"
              False -> ""
            },
          ),
        ]),
      ]),
      html.div(
        [attribute.class("hg-ce-row-units")],
        list.map(d.units, fn(u) { small_portrait(cfg, u) }),
      ),
      html.span([attribute.class("num hg-muted hg-ce-row-likes")], [
        html.text(int.to_string(comp.like_count) <> " LIKES"),
      ]),
      html.div([attribute.class("hg-ce-row-actions")], case confirming {
        False -> [
          // Private comps can't be opened by anyone else, so no code.
          case d.visibility {
            community.Private -> element.none()
            _ ->
              primitives.action_button(
                case cfg.last_copied == comp.id {
                  True -> "COPIED"
                  False -> "COPY SHARE CODE"
                },
                primitives.QuietAction,
                "my-comp-share",
                cfg.on_copy(comp.id),
              )
          },
          primitives.action_button(
            "EDIT",
            primitives.QuietAction,
            "my-comp-edit",
            cfg.wrap(editor.Edit(comp)),
          ),
          primitives.action_button(
            "DELETE",
            primitives.QuietAction,
            "my-comp-delete",
            cfg.wrap(editor.AskDelete(comp.id)),
          ),
        ]
        True -> [
          html.span([attribute.class("hg-muted")], [
            html.text("Delete this comp and its guide?"),
          ]),
          primitives.action_button(
            "DELETE",
            primitives.DangerAction,
            "my-comp-delete-confirm",
            cfg.wrap(editor.ConfirmDelete),
          ),
          primitives.action_button(
            "KEEP",
            primitives.QuietAction,
            "my-comp-delete-cancel",
            cfg.wrap(editor.CancelDelete),
          ),
        ]
      }),
    ],
  )
}

fn unit_of(cfg: Config(msg), id: String) -> UnitOption {
  case list.find(cfg.units, fn(u) { u.api_name == id }) {
    Ok(u) -> u
    Error(Nil) ->
      client.UnitOption(
        api_name: id,
        name: id,
        cost: 1,
        icon: "",
        traits: [],
        unlock_condition: None,
      )
  }
}

fn item_of(cfg: Config(msg), id: String) -> ItemOption {
  case list.find(cfg.items, fn(i) { i.api_name == id }) {
    Ok(i) -> i
    Error(Nil) -> client.ItemOption(api_name: id, name: id, icon: "")
  }
}

fn small_portrait(cfg: Config(msg), u: CompUnit) -> Element(msg) {
  let opt = unit_of(cfg, u.unit_id)
  icons.unit_target_portrait(opt.name, opt.icon, opt.cost, u.star_target)
}

// ── Editor ──────────────────────────────────────────────────────────────────

fn view_editor(
  cfg: Config(msg),
  comp_id: Option(String),
) -> List(Element(msg)) {
  let state = cfg.state
  let problems = editor.problems(state, champions(cfg.units, cfg.traits))
  [
    html.div([attribute.class("hg-ce-head")], [
      html.h1([attribute.class("hg-detail-title")], [
        html.text(case comp_id {
          Some(_) -> "Edit comp"
          None -> "New comp"
        }),
      ]),
      primitives.action_button(
        "← MY COMPS",
        primitives.QuietAction,
        "comp-editor-back",
        cfg.wrap(editor.OpenList),
      ),
    ]),
    view_board(cfg),
    view_details(cfg),
    view_guide(cfg),
    html.div(
      [
        attribute.class("hg-ce-savebar"),
        attribute.attribute("data-test-id", "comp-editor-savebar"),
      ],
      [
        case state.show_problems, problems {
          True, [_, ..] ->
            html.ul(
              [
                attribute.class("hg-ce-problems"),
                attribute.attribute("role", "alert"),
                attribute.attribute("data-test-id", "comp-editor-problems"),
              ],
              list.map(problems, fn(p) {
                html.li([], [html.text(community.problem_text(p))])
              }),
            )
          _, _ ->
            html.span([attribute.class("hg-muted")], [
              html.text(case state.saving, state.dirty {
                True, _ -> "Saving…"
                False, True -> "Unsaved changes"
                False, False -> ""
              }),
            ])
        },
        notice(state),
        primitives.action_button(
          case comp_id {
            Some(_) -> "SAVE CHANGES"
            None -> "SAVE COMP"
          },
          primitives.PrimaryAction,
          "comp-editor-save",
          cfg.wrap(editor.Save),
        ),
      ],
    ),
  ]
}

fn step(number: String, title: String, hint: String) -> Element(msg) {
  html.div([attribute.class("hg-hud-card-head")], [
    html.span([attribute.class("num hg-section-label")], [
      html.text(number <> " · " <> title),
    ]),
    html.span([attribute.class("hg-muted")], [html.text(hint)]),
  ])
}

fn view_board(cfg: Config(msg)) -> Element(msg) {
  let state = cfg.state
  let d = state.draft
  let on_board = list.map(d.units, fn(u) { u.unit_id })
  let matches =
    editor.matching_champions(
      champions(cfg.units, cfg.traits),
      state.champion_query,
    )
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "comp-editor-board"),
    ],
    [
      step(
        "1",
        "BOARD",
        int.to_string(list.length(d.units))
          <> " / "
          <> int.to_string(community.max_units)
          <> " champions",
      ),
      case d.units {
        [] ->
          html.p([attribute.class("hg-muted")], [
            html.text(
              "Pick champions below. The first one you add becomes the main carry; you can change that.",
            ),
          ])
        units ->
          html.div(
            [attribute.class("hg-ce-board")],
            list.map(units, fn(u) { view_board_unit(cfg, u) }),
          )
      },
      case state.selected {
        Some(id) ->
          case list.find(d.units, fn(u) { u.unit_id == id }) {
            Ok(u) -> view_inspector(cfg, u)
            Error(Nil) -> element.none()
          }
        None -> element.none()
      },
      primitives.text_field(
        primitives.TextField(
          label: "Search champions",
          test_id: "comp-editor-champion-search",
          placeholder: "Search champions",
          value: state.champion_query,
          on_input: fn(q) { cfg.wrap(editor.ChampionQueryChanged(q)) },
        ),
        "hg-ce-search",
      ),
      html.div(
        [
          attribute.class("hg-ce-picker"),
          attribute.attribute("data-test-id", "comp-editor-picker"),
        ],
        case matches {
          [] -> [
            html.p([attribute.class("hg-muted")], [
              html.text("No champion matches that search."),
            ]),
          ]
          found ->
            list.map(found, fn(c) {
              let opt = unit_of(cfg, c.id)
              let placed = list.contains(on_board, c.id)
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-ce-pick"),
                  attribute.attribute("data-test-id", "comp-editor-pick"),
                  attribute.attribute("aria-pressed", case placed {
                    True -> "true"
                    False -> "false"
                  }),
                  attribute.attribute(
                    "aria-label",
                    c.name
                      <> ", "
                      <> int.to_string(c.cost)
                      <> " cost"
                      <> case placed {
                      True -> ", on the board"
                      False -> ""
                    },
                  ),
                  event.on_click(cfg.wrap(editor.AddChampion(c.id))),
                ],
                [
                  icons.unit_portrait(opt.name, opt.icon, opt.cost, 0),
                  html.span([attribute.class("hg-mc-unit-name")], [
                    html.text(c.name),
                  ]),
                ],
              )
            })
        },
      ),
    ],
  )
}

fn view_board_unit(cfg: Config(msg), u: CompUnit) -> Element(msg) {
  let d = cfg.state.draft
  let opt = unit_of(cfg, u.unit_id)
  let selected = cfg.state.selected == Some(u.unit_id)
  let tags =
    [
      #(d.primary_carry_id == u.unit_id, "MAIN CARRY"),
      #(
        d.primary_carry_id != u.unit_id
          && list.contains(d.core_unit_ids, u.unit_id),
        "CORE",
      ),
    ]
    |> list.filter(fn(t) { t.0 })
    |> list.map(fn(t) { t.1 })
  html.button(
    [
      attribute.type_("button"),
      attribute.class("hg-ce-unit"),
      attribute.attribute("data-test-id", "comp-editor-unit"),
      attribute.attribute("aria-pressed", case selected {
        True -> "true"
        False -> "false"
      }),
      attribute.attribute("aria-label", "Edit " <> opt.name),
      event.on_click(cfg.wrap(editor.SelectChampion(u.unit_id))),
    ],
    [
      html.span([attribute.class("num hg-ce-unit-tag")], [
        html.text(string.join(tags, " · ")),
      ]),
      icons.unit_target_portrait(opt.name, opt.icon, opt.cost, u.star_target),
      html.span([attribute.class("hg-mc-unit-name")], [html.text(opt.name)]),
      icons.bis_item_strip(
        list.map(u.item_ids, fn(id) {
          let item = item_of(cfg, id)
          #(item.name, item.icon)
        }),
      ),
    ],
  )
}

fn group(label: String, controls: List(Element(msg))) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-ce-group"),
      attribute.attribute("role", "group"),
      attribute.attribute("aria-label", label),
    ],
    [
      html.span([attribute.class("num hg-section-label")], [html.text(label)]),
      html.div([attribute.class("hg-ce-group-controls")], controls),
    ],
  )
}

fn view_inspector(cfg: Config(msg), u: CompUnit) -> Element(msg) {
  let state = cfg.state
  let d = state.draft
  let opt = unit_of(cfg, u.unit_id)
  let id = u.unit_id
  let is_carry = d.primary_carry_id == id
  let full = list.length(u.item_ids) >= community.max_items_per_unit
  let q = string.lowercase(string.trim(state.item_query))
  let item_matches = case q {
    "" -> []
    _ ->
      cfg.items
      |> list.filter(fn(i) { string.contains(string.lowercase(i.name), q) })
      |> list.take(8)
  }
  html.div(
    [
      attribute.class("hg-ce-inspector"),
      attribute.attribute("data-test-id", "comp-editor-inspector"),
    ],
    [
      html.div([attribute.class("hg-ce-head")], [
        html.span([attribute.class("hg-detail-title")], [html.text(opt.name)]),
        primitives.action_button(
          "REMOVE FROM BOARD",
          primitives.QuietAction,
          "comp-editor-remove",
          cfg.wrap(editor.RemoveChampion(id)),
        ),
      ]),
      group("ROLE", [
        primitives.choice_button(
          "MAIN CARRY",
          is_carry,
          "comp-editor-main-carry",
          cfg.wrap(editor.MakeCarry(id)),
        ),
        ..list.map(
          [
            #("carry", "CARRY"),
            #("tank", "TANK"),
            #("support", "SUPPORT"),
            #("", "NONE"),
          ],
          fn(r) {
            primitives.choice_button(
              r.1,
              u.role == r.0,
              "",
              cfg.wrap(editor.RoleChosen(id, r.0)),
            )
          },
        )
      ]),
      group(
        "STAR TARGET",
        list.map([#(0, "NONE"), #(2, "2★"), #(3, "3★")], fn(s) {
          primitives.choice_button(
            s.1,
            u.star_target == s.0,
            "",
            cfg.wrap(editor.StarsChosen(id, s.0)),
          )
        }),
      ),
      group("COUNTS AS THIS COMP", [
        primitives.choice_button(
          "CORE CHAMPION",
          list.contains(d.core_unit_ids, id),
          "comp-editor-core",
          cfg.wrap(editor.ToggleCore(id)),
        ),
        html.span([attribute.class("hg-muted")], [
          html.text(
            "A game counts toward this comp's stats when every core champion was fielded.",
          ),
        ]),
      ]),
      group(
        "ITEMS · " <> int.to_string(list.length(u.item_ids)) <> " / 3",
        list.flatten([
          list.map(u.item_ids, fn(item_id) {
            let item = item_of(cfg, item_id)
            html.button(
              [
                attribute.type_("button"),
                attribute.class("hg-ce-item"),
                attribute.attribute("data-test-id", "comp-editor-item"),
                attribute.attribute("aria-label", "Remove " <> item.name),
                event.on_click(cfg.wrap(editor.RemoveItem(id, item_id))),
              ],
              [
                icons.item_icon(item.name, item.icon),
                html.span([], [html.text(item.name)]),
                html.span([attribute.attribute("aria-hidden", "true")], [
                  html.text("×"),
                ]),
              ],
            )
          }),
          case full {
            True -> []
            False -> [
              primitives.text_field(
                primitives.TextField(
                  label: "Search items for " <> opt.name,
                  test_id: "comp-editor-item-search",
                  placeholder: "Search items",
                  value: state.item_query,
                  on_input: fn(v) { cfg.wrap(editor.ItemQueryChanged(v)) },
                ),
                "hg-ce-search",
              ),
            ]
          },
        ]),
      ),
      case item_matches, q {
        [], "" -> element.none()
        [], _ ->
          html.p([attribute.class("hg-muted")], [
            html.text("No item matches that search."),
          ])
        found, _ ->
          html.div(
            [attribute.class("hg-ce-item-results")],
            list.map(found, fn(i) {
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-ce-item"),
                  attribute.attribute("data-test-id", "comp-editor-item-option"),
                  event.on_click(cfg.wrap(editor.AddItem(id, i.api_name))),
                ],
                [
                  icons.item_icon(i.name, i.icon),
                  html.span([], [html.text(i.name)]),
                ],
              )
            }),
          )
      },
    ],
  )
}

fn view_details(cfg: Config(msg)) -> Element(msg) {
  let d = cfg.state.draft
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "comp-editor-details"),
    ],
    [
      step("2", "DETAILS", ""),
      primitives.text_field(
        primitives.TextField(
          label: "Comp name",
          test_id: "comp-editor-name",
          placeholder: "Comp name, for example Jazz Ahri",
          value: d.name,
          on_input: fn(v) { cfg.wrap(editor.NameChanged(v)) },
        ),
        "hg-ce-name",
      ),
      group(
        "PLAYSTYLE",
        list.map(community.archetypes, fn(a) {
          primitives.choice_button(
            string.uppercase(a.1),
            d.archetype == a.0,
            "",
            cfg.wrap(editor.ArchetypeChosen(a.0)),
          )
        }),
      ),
      group("WHO CAN SEE IT", [
        primitives.choice_button(
          "PUBLIC",
          d.visibility == community.Public,
          "comp-editor-public",
          cfg.wrap(editor.VisibilityChosen(community.Public)),
        ),
        primitives.choice_button(
          "LINK ONLY",
          d.visibility == community.Unlisted,
          "comp-editor-unlisted",
          cfg.wrap(editor.VisibilityChosen(community.Unlisted)),
        ),
        primitives.choice_button(
          "ONLY ME",
          d.visibility == community.Private,
          "comp-editor-private",
          cfg.wrap(editor.VisibilityChosen(community.Private)),
        ),
        html.span([attribute.class("hg-muted")], [
          html.text(case d.visibility {
            community.Public -> "Listed in Browse under your handle."
            community.Unlisted ->
              "Not listed. Anyone with the link can open it."
            community.Private -> "Only you can open it."
          }),
        ]),
      ]),
    ],
  )
}

fn view_guide(cfg: Config(msg)) -> Element(msg) {
  let state = cfg.state
  let g = state.draft.guide
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "comp-editor-guide"),
    ],
    [
      step(
        "3",
        "GUIDE",
        "Optional. One point per line; leave a section empty to skip it.",
      ),
      html.div([attribute.class("hg-ce-guide-short")], [
        labelled(
          "When to roll",
          primitives.text_field(
            primitives.TextField(
              label: "When to roll",
              test_id: "comp-editor-tempo",
              placeholder: "For example: level 8 at 4-2, roll to 20 gold",
              value: g.tempo_window,
              on_input: fn(v) { cfg.wrap(editor.TempoChanged(v)) },
            ),
            "",
          ),
        ),
        labelled(
          "Early item holder",
          primitives.text_field(
            primitives.TextField(
              label: "Early item holder",
              test_id: "comp-editor-holder",
              placeholder: "Who holds the carry's items early",
              value: g.item_holder,
              on_input: fn(v) { cfg.wrap(editor.HolderChanged(v)) },
            ),
            "",
          ),
        ),
      ]),
      html.div(
        [attribute.class("hg-ce-guide-sections")],
        list.map(editor.sections, fn(s) {
          labelled(
            s.1,
            html.textarea(
              [
                attribute.class("hg-cmd-input hg-ce-lines"),
                attribute.attribute("aria-label", s.1),
                attribute.attribute(
                  "data-test-id",
                  "comp-editor-section-"
                    <> string.lowercase(string.replace(s.1, " ", "-")),
                ),
                attribute.placeholder(s.2),
                attribute.rows(3),
                event.on_input(fn(v) {
                  cfg.wrap(editor.GuideSectionChanged(s.0, v))
                }),
              ],
              editor.section_text(state, s.0),
            ),
          )
        }),
      ),
    ],
  )
}

fn labelled(label: String, control: Element(msg)) -> Element(msg) {
  html.label([attribute.class("hg-ce-field")], [
    html.span([attribute.class("num hg-section-label")], [
      html.text(string.uppercase(label)),
    ]),
    control,
  ])
}
