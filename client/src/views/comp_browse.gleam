//// Browse: community comps with their creator's items and guide, how they
//// have done in synced matches, and like / bookmark toggles.

import api/client.{type ItemOption, type UnitOption}
import app/comp_browse.{type Msg, type State} as browse
import app/comp_editor
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/community.{type CompUnit, type Listing}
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
    account: Option(AccountStatus),
    wrap: fn(Msg) -> msg,
    on_open_profile: msg,
  )
}

/// `#(id, name)` for every champion, as the browse state wants them.
pub fn champions(units: List(UnitOption)) -> List(#(String, String)) {
  list.map(units, fn(u) { #(u.api_name, u.name) })
}

fn signed_in(cfg: Config(msg)) -> Bool {
  case cfg.account {
    Some(a) -> a.signed_in
    None -> False
  }
}

pub fn view(cfg: Config(msg)) -> Element(msg) {
  let configured = case cfg.account {
    Some(a) -> a.configured
    None -> False
  }
  html.section(
    [
      attribute.class("hg-cb"),
      attribute.attribute("data-test-id", "comp-browse"),
    ],
    case configured {
      False -> [
        primitives.lumen_empty_state(
          mascot.LumenSleeping,
          "Community comps aren't set up",
          "Browsing comps from other players needs the Hexglass comp service, which this install doesn't have configured.",
        ),
      ]
      True -> [
        view_filters(cfg),
        case cfg.state.shelf {
          browse.Group -> view_group_add(cfg)
          _ -> element.none()
        },
        notice(cfg.state),
        view_results(cfg),
      ]
    },
  )
}

fn notice(state: State) -> Element(msg) {
  case state.notice {
    Some(text) ->
      html.p(
        [
          attribute.class("hg-muted hg-ce-notice"),
          attribute.attribute("data-test-id", "comp-browse-notice"),
          attribute.attribute("role", "status"),
        ],
        [html.text(text)],
      )
    None -> element.none()
  }
}

const sorts = [
  #(community.MostLiked, "MOST LIKED"),
  #(community.Trending, "TRENDING"),
  #(community.Newest, "NEW"),
  #(community.MostPlayed, "MOST PLAYED"),
]

fn view_filters(cfg: Config(msg)) -> Element(msg) {
  let state = cfg.state
  let everyone = state.shelf == browse.Everyone
  html.div([attribute.class("hg-cb-filters")], [
    html.div([attribute.class("hg-cb-filter-row")], [
      primitives.filter_field(
        "SHOW",
        html.div([attribute.class("hg-scope-group hg-segmented")], [
          primitives.choice_button(
            "ALL COMPS",
            everyone,
            "browse-shelf-all",
            cfg.wrap(browse.ShelfChosen(browse.Everyone)),
          ),
          primitives.choice_button(
            "BOOKMARKED",
            state.shelf == browse.Bookmarked,
            "browse-shelf-bookmarked",
            cfg.wrap(browse.ShelfChosen(browse.Bookmarked)),
          ),
          primitives.choice_button(
            "STUDY GROUP",
            state.shelf == browse.Group,
            "browse-shelf-group",
            cfg.wrap(browse.ShelfChosen(browse.Group)),
          ),
        ]),
      ),
      case everyone {
        False -> element.none()
        True ->
          primitives.filter_field(
            "SORT",
            html.div(
              [attribute.class("hg-scope-group hg-segmented")],
              list.map(sorts, fn(s) {
                primitives.choice_button(
                  s.1,
                  state.sort == s.0,
                  "browse-sort-" <> community.sort_to_string(s.0),
                  cfg.wrap(browse.SortChosen(s.0)),
                )
              }),
            ),
          )
      },
    ]),
    case everyone {
      False -> element.none()
      True ->
        html.div([attribute.class("hg-cb-filter-row")], [
          primitives.filter_field(
            "PLAYSTYLE",
            html.div(
              [attribute.class("hg-scope-group hg-segmented")],
              list.map(community.archetypes, fn(a) {
                primitives.choice_button(
                  string.uppercase(a.1),
                  state.archetype == a.0,
                  "browse-playstyle-" <> a.0,
                  cfg.wrap(browse.ArchetypeChosen(a.0)),
                )
              }),
            ),
          ),
        ])
    },
    case everyone {
      False -> element.none()
      True ->
        html.form(
          [
            attribute.class("hg-cb-search"),
            attribute.attribute("role", "search"),
            event.on_submit(fn(_) { cfg.wrap(browse.Searched) }),
          ],
          [
            primitives.text_field(
              primitives.TextField(
                label: "Comp name",
                test_id: "browse-name",
                placeholder: "Comp name",
                value: state.name,
                on_input: fn(v) { cfg.wrap(browse.NameTyped(v)) },
              ),
              "",
            ),
            primitives.text_field(
              primitives.TextField(
                label: "Champion on the board",
                test_id: "browse-champion",
                placeholder: "Champion",
                value: state.champion,
                on_input: fn(v) { cfg.wrap(browse.ChampionTyped(v)) },
              ),
              "",
            ),
            primitives.text_field(
              primitives.TextField(
                label: "Creator handle",
                test_id: "browse-creator",
                placeholder: "Creator handle",
                value: state.creator,
                on_input: fn(v) { cfg.wrap(browse.CreatorTyped(v)) },
              ),
              "",
            ),
            primitives.submit_button("SEARCH", "browse-search"),
            case browse.filtered(state) {
              True ->
                primitives.action_button(
                  "CLEAR",
                  primitives.QuietAction,
                  "browse-clear",
                  cfg.wrap(browse.Cleared),
                )
              False -> element.none()
            },
          ],
        )
    },
  ])
}

/// Adds a comp to the study group shelf by its share code.
fn view_group_add(cfg: Config(msg)) -> Element(msg) {
  html.div([attribute.class("hg-cb-filters")], [
    html.p([attribute.class("hg-muted")], [
      html.text(
        "Comps your study group is working on, kept on this device. Each member adds a comp by pasting its share code; the author copies it from MY COMPS. Link-only comps work, private ones don't.",
      ),
    ]),
    html.form(
      [
        attribute.class("hg-cb-search"),
        attribute.attribute("data-test-id", "group-comp-form"),
        event.on_submit(fn(_) { cfg.wrap(browse.GroupAdded) }),
      ],
      [
        primitives.text_field(
          primitives.TextField(
            label: "Comp share code",
            test_id: "group-comp-code",
            placeholder: "Paste a comp share code",
            value: cfg.state.code,
            on_input: fn(v) { cfg.wrap(browse.CodeTyped(v)) },
          ),
          "",
        ),
        primitives.submit_button("ADD TO GROUP", "group-comp-add"),
      ],
    ),
  ])
}

fn view_results(cfg: Config(msg)) -> Element(msg) {
  let state = cfg.state
  case state.items, state.loading {
    None, True -> primitives.result_skeleton("Loading comps", 4, 3)
    None, False -> element.none()
    Some([]), _ ->
      case state.shelf, signed_in(cfg), browse.filtered(state) {
        browse.Bookmarked, False, _ ->
          html.div([attribute.class("hg-detail-card hg-ce-gate")], [
            html.h2([attribute.class("hg-detail-title")], [
              html.text("Sign in to keep bookmarks"),
            ]),
            html.p([attribute.class("hg-muted")], [
              html.text("Bookmarks are saved to your Hexglass account."),
            ]),
            primitives.action_button(
              "SIGN IN",
              primitives.PrimaryAction,
              "browse-sign-in",
              cfg.on_open_profile,
            ),
          ])
        browse.Bookmarked, True, _ ->
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "No bookmarks yet",
            "Bookmark a comp to keep it here.",
          )
        browse.Group, _, _ ->
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "No group comps yet",
            "Paste a share code above to add the first one.",
          )
        browse.Everyone, _, True ->
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "No comps match",
            "Try fewer filters, or clear them.",
          )
        browse.Everyone, _, False ->
          primitives.lumen_empty_state(
            mascot.LumenObservant,
            "No public comps yet",
            "Comps that players publish from MY COMPS appear here.",
          )
      }
    Some(items), _ ->
      html.ul(
        [
          attribute.class("hg-cb-list"),
          attribute.attribute("aria-busy", case state.loading {
            True -> "true"
            False -> "false"
          }),
        ],
        list.map(items, fn(l) { card(cfg, l, "li") }),
      )
  }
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

fn pct(rate: Float) -> String {
  primitives.format_2dp(rate *. 100.0) <> "%"
}

fn stat(label: String, value: String, hero: Bool) -> Element(msg) {
  html.div(
    [
      attribute.class(case hero {
        True -> "hg-comp-stat hg-mc-stat--hero"
        False -> "hg-comp-stat"
      }),
    ],
    [
      html.span([attribute.class("hg-muted")], [html.text(label)]),
      html.span([attribute.class("num")], [html.text(value)]),
    ],
  )
}

fn view_stats(l: Listing) -> Element(msg) {
  case l.played.games {
    0 ->
      html.div(
        [
          attribute.class("hg-comp-stats hg-mc-stats hg-mc-no-stats"),
          attribute.attribute(
            "title",
            "Placement stats appear once synced matches field this comp's core champions.",
          ),
        ],
        [
          html.span([attribute.class("num hg-section-label")], [
            html.text("NO STATS YET"),
          ]),
          html.span([attribute.class("hg-muted")], [
            html.text("No synced games with this comp"),
          ]),
        ],
      )
    games ->
      html.div([attribute.class("hg-comp-stats hg-mc-stats")], [
        stat("AVG PLACE", primitives.format_2dp(l.played.avg_place), True),
        stat("TOP 4", pct(l.played.top4_rate), False),
        stat("WIN", pct(l.played.win_rate), False),
        html.div([attribute.class("hg-comp-stat")], [
          html.span([attribute.class("hg-muted")], [html.text("GAMES")]),
          html.span([attribute.class("num hg-cb-games")], [
            html.text(int.to_string(games)),
            primitives.low_n_badge(games),
          ]),
        ]),
      ])
  }
}

fn mark_button(
  cfg: Config(msg),
  l: Listing,
  mark: browse.Mark,
) -> Element(msg) {
  let #(on, label, slug, name) = case mark {
    browse.Like -> #(
      l.liked,
      case l.liked {
        True -> "LIKED"
        False -> "LIKE"
      }
        <> " · "
        <> int.to_string(l.comp.like_count),
      "like",
      "Like " <> l.comp.draft.name,
    )
    browse.Bookmark -> #(
      l.bookmarked,
      case l.bookmarked {
        True -> "BOOKMARKED"
        False -> "BOOKMARK"
      },
      "bookmark",
      "Bookmark " <> l.comp.draft.name,
    )
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class(case on {
        True -> "hg-tab hg-tab--active num"
        False -> "hg-tab num"
      }),
      attribute.attribute("aria-pressed", case on {
        True -> "true"
        False -> "false"
      }),
      attribute.attribute("aria-label", name),
      attribute.attribute("data-test-id", "comp-" <> slug <> "-" <> l.comp.id),
      event.on_click(cfg.wrap(browse.MarkToggled(mark, l.comp.id))),
    ],
    [html.text(label)],
  )
}

/// One comp. `tag` is the element it is wrapped in ("li" in the list,
/// "div" when featured on the Comps page).
pub fn card(cfg: Config(msg), l: Listing, tag: String) -> Element(msg) {
  let d = l.comp.draft
  let open = cfg.state.open == Some(l.comp.id)
  let creator = case l.creator_handle {
    "" -> element.none()
    handle ->
      html.button(
        [
          attribute.type_("button"),
          attribute.class("hg-cb-creator"),
          attribute.attribute("title", "Show comps by " <> handle),
          attribute.attribute("data-test-id", "comp-creator-" <> l.comp.id),
          event.on_click(cfg.wrap(browse.CreatorPicked(handle))),
        ],
        [html.text("by " <> handle)],
      )
  }
  element.element(
    tag,
    [
      attribute.class("hg-cb-card"),
      attribute.attribute("data-test-id", "browse-comp"),
    ],
    [
      html.div([attribute.class("hg-cb-card-top")], [
        html.div([attribute.class("hg-ce-row-main")], [
          html.h3([attribute.class("hg-cb-name")], [html.text(d.name)]),
          html.div([attribute.class("hg-cb-meta")], [
            creator,
            html.span([attribute.class("num hg-muted")], [
              html.text(
                string.uppercase(community.archetype_label(d.archetype))
                <> " · PATCH "
                <> d.patch,
              ),
            ]),
          ]),
        ]),
        view_stats(l),
      ]),
      html.div(
        [
          attribute.class("hg-ce-row-units hg-cb-units"),
          attribute.attribute("role", "group"),
          attribute.attribute("aria-label", d.name <> " board"),
        ],
        list.map(d.units, fn(u) {
          let opt = unit_of(cfg, u.unit_id)
          icons.unit_target_portrait(
            opt.name,
            opt.icon,
            opt.cost,
            u.star_target,
          )
        }),
      ),
      html.div([attribute.class("hg-ce-row-actions")], [
        html.button(
          [
            attribute.type_("button"),
            attribute.class("hg-tab hg-tab--primary"),
            attribute.attribute("aria-expanded", case open {
              True -> "true"
              False -> "false"
            }),
            attribute.attribute("data-test-id", "comp-open-" <> l.comp.id),
            event.on_click(cfg.wrap(browse.GuideToggled(l.comp.id))),
          ],
          [
            html.text(case open {
              True -> "HIDE GUIDE"
              False -> "ITEMS & GUIDE"
            }),
          ],
        ),
        mark_button(cfg, l, browse.Like),
        mark_button(cfg, l, browse.Bookmark),
        case cfg.state.shelf {
          browse.Group ->
            primitives.action_button(
              "REMOVE FROM GROUP",
              primitives.QuietAction,
              "group-comp-remove-" <> l.comp.id,
              cfg.wrap(browse.GroupRemoved(l.comp.id)),
            )
          _ -> element.none()
        },
      ]),
      case open {
        True -> view_detail(cfg, l)
        False -> element.none()
      },
    ],
  )
}

fn role_label(u: CompUnit, carry: String) -> String {
  case u.unit_id == carry, u.role {
    True, _ -> "MAIN CARRY"
    _, "carry" -> "CARRY"
    _, "tank" -> "TANK"
    _, "support" -> "SUPPORT"
    _, _ -> ""
  }
}

fn view_detail(cfg: Config(msg), l: Listing) -> Element(msg) {
  let d = l.comp.draft
  let g = d.guide
  let itemised = list.filter(d.units, fn(u) { u.item_ids != [] })
  let short = fn(label: String, value: String) {
    case value {
      "" -> element.none()
      v ->
        html.p([attribute.class("hg-cb-fact")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text(label),
          ]),
          html.text(v),
        ])
    }
  }
  html.div([attribute.class("hg-cb-detail")], [
    html.div([attribute.class("hg-cb-col")], [
      html.span([attribute.class("num hg-section-label")], [
        html.text("ITEMS · PICKED BY THE CREATOR"),
      ]),
      case itemised {
        [] ->
          html.p([attribute.class("hg-muted")], [
            html.text("The creator didn't pick items for this comp."),
          ])
        _ ->
          html.ul(
            [attribute.class("hg-cb-items")],
            list.map(itemised, fn(u) {
              let opt = unit_of(cfg, u.unit_id)
              html.li([attribute.class("hg-cb-item-row")], [
                html.span([attribute.class("hg-cb-item-unit")], [
                  html.text(opt.name),
                  html.span([attribute.class("num hg-muted")], [
                    html.text(role_label(u, d.primary_carry_id)),
                  ]),
                ]),
                icons.bis_item_strip(
                  list.map(u.item_ids, fn(id) {
                    let item = item_of(cfg, id)
                    #(item.name, item.icon)
                  }),
                ),
              ])
            }),
          )
      },
    ]),
    html.div([attribute.class("hg-cb-col")], case community.guide_is_empty(g) {
      True -> [
        html.span([attribute.class("num hg-section-label")], [
          html.text("GUIDE"),
        ]),
        html.p([attribute.class("hg-muted")], [
          html.text("The creator hasn't written a guide for this comp."),
        ]),
      ]
      False ->
        list.flatten([
          [
            short("WHEN TO ROLL", g.tempo_window),
            short("EARLY ITEM HOLDER", g.item_holder),
          ],
          list.map(comp_editor.sections, fn(s) {
            case comp_editor.section_lines(g, s.0) {
              [] -> element.none()
              lines ->
                html.div([attribute.class("hg-cb-section")], [
                  html.span([attribute.class("num hg-section-label")], [
                    html.text(string.uppercase(s.1)),
                  ]),
                  html.ul(
                    [attribute.class("hg-cb-lines")],
                    list.map(lines, fn(line) { html.li([], [html.text(line)]) }),
                  ),
                ])
            }
          }),
          [
            case g.written_for_patch != "" && g.written_for_patch != d.patch {
              True ->
                html.p([attribute.class("hg-muted")], [
                  html.text(
                    "Guide written for patch " <> g.written_for_patch <> ".",
                  ),
                ])
              False -> element.none()
            },
          ],
        ])
    }),
  ])
}

/// The most liked public comp, for the top of the Comps page.
pub fn featured(cfg: Config(msg), on_browse: msg) -> Element(msg) {
  case cfg.state.featured {
    None -> element.none()
    Some(l) ->
      html.section(
        [
          attribute.class("hg-cb-featured"),
          attribute.attribute("data-test-id", "comp-featured"),
          attribute.attribute("aria-label", "Most liked community comp"),
        ],
        [
          html.div([attribute.class("hg-ce-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("MOST LIKED COMMUNITY COMP"),
            ]),
            primitives.action_button(
              "BROWSE ALL",
              primitives.QuietAction,
              "comp-featured-browse",
              on_browse,
            ),
          ]),
          card(cfg, l, "div"),
          // A refused like or bookmark (signed out, your own comp) says why.
          notice(cfg.state),
        ],
      )
  }
}
