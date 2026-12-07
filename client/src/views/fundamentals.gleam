import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/player_review
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/mascot

/// FUNDAMENTALS field manual: ten Set 19 sections on how TFT is actually won.
/// Matches the site-wide full-width tactical HUD shell (sticky topbar + filter
/// bar + consistent 10px card grid, `.hg-tab` pills, and left-aligned prose /
/// tabular `.num` numeric tables).
pub type FundConfig(msg) {
  FundConfig(
    active_patch: String,
    active_section: Option(String),
    view_mode: String,
    search_query: String,
    on_select_section: fn(Option(String)) -> msg,
    on_select_mode: fn(String) -> msg,
    on_search_input: fn(String) -> msg,
    on_back_home: msg,
    on_open_comps: msg,
    on_open_collab: msg,
    on_open_augments: msg,
    on_open_off_meta: msg,
    on_open_explorer: msg,
    on_open_profile: msg,
  )
}

pub type ManualTopic {
  ManualTopic(index: String, toc: String, label: String, keywords: String)
}

/// Public index of all 10 Field Manual chapters for global Omnibox (`⌘K`) search.
pub fn manual_topics() -> List(ManualTopic) {
  [
    ManualTopic(
      "01",
      "ECONOMY",
      "Economy & Interest",
      "gold interest 50g econ income slow roll carousel",
    ),
    ManualTopic(
      "02",
      "TEMPO",
      "Tempo, Streaks & HP",
      "streak win loss hp damage formula stage scout",
    ),
    ManualTopic(
      "03",
      "LEVELING",
      "Leveling Patterns & XP Curve",
      "xp level 4 5 6 7 8 9 10 11 curve gu feng scroll",
    ),
    ManualTopic(
      "04",
      "ARCHETYPES",
      "Comp Archetypes, Shop Odds & Set 19 Unlocks",
      "shop odds bag pool size reroll fast 8 fast 9 fast 10 unlockables collab sona smeech ahri ezreal",
    ),
    ManualTopic(
      "05",
      "ROLLING",
      "Rolling: When & How Far",
      "rolldown stabilize 2-of-3 recovery slow roll 4-2",
    ),
    ManualTopic(
      "06",
      "AUGMENTS",
      "Augments, Prismatic Quests & Encounters",
      "augment silver gold prismatic quest emblem encounter collab",
    ),
    ManualTopic(
      "07",
      "MAX CAP",
      "Max Cap, 7-Costs & Board Shape",
      "cap 7-cost baron nashor sona smeech rakan gu feng level 11 frontline",
    ),
    ManualTopic(
      "08",
      "CONTEST",
      "Contested Lobbies & Pivots",
      "contested pool bag size pivot scout 3-2 4-1 duplicator",
    ),
    ManualTopic(
      "09",
      "POSITIONING",
      "Positioning, Scouting & Backline Access",
      "position scout wrap corner diagonal frontline matchmaking",
    ),
    ManualTopic(
      "10",
      "ITEMS",
      "Item Economy (Carry · Tank · Utility)",
      "items slam greed sunder shred anti-heal striker flail void staff spirit visage emblem reforge",
    ),
  ]
}

type Cell {
  Txt(String)
  Num(String)
  NumLeft(String)
}

type SectionLink {
  LinkComps
  LinkCollab
  LinkAugments
  LinkOffMeta
  LinkExplorer
  LinkProfile
}

type Block {
  TipList(List(String))
  Table(
    test_id: String,
    caption: String,
    headers: List(#(String, Bool)),
    rows: List(List(Cell)),
  )
  ClimberEdge(String)
}

type Section {
  Section(
    id: String,
    index: String,
    toc: String,
    label: String,
    lede: String,
    blocks: List(Block),
    links: List(#(String, SectionLink)),
    wide: Bool,
  )
}

type StageCard {
  StageCard(
    id: String,
    stage: String,
    title: String,
    checkpoints: List(String),
    related_sections: List(#(String, String)),
  )
}

pub fn view(cfg: FundConfig(msg)) -> Element(msg) {
  let needle = string.lowercase(string.trim(cfg.search_query))
  let all_sections = sections()
  let filtered_by_section = case cfg.active_section {
    None -> all_sections
    Some(idx) -> list.filter(all_sections, fn(s) { s.index == idx })
  }
  let visible_sections = case needle {
    "" -> filtered_by_section
    q -> list.filter(filtered_by_section, fn(s) { section_matches(s, q) })
  }

  let show_golden_rules =
    cfg.view_mode != "stage" && cfg.active_section == None && needle == ""

  html.section(
    [
      attribute.class("hg-fund-wrap"),
      attribute.attribute("data-test-id", "fundamentals-view"),
    ],
    [
      view_topbar(cfg),
      view_toc_bar(cfg),
      html.div([attribute.class("hg-fund-body")], [
        case show_golden_rules {
          True -> view_golden_rules()
          False -> element.none()
        },
        case cfg.view_mode == "stage" {
          True -> view_stage_mode(cfg, needle)
          False ->
            case visible_sections {
              [] -> view_empty_search(cfg)
              secs ->
                element.fragment([
                  html.div(
                    [attribute.class("hg-fund-grid")],
                    list.map(secs, fn(s) {
                      let expanded = cfg.active_section != None || needle != ""
                      section_el(s, expanded, cfg)
                    }),
                  ),
                  case cfg.active_section {
                    Some(idx) -> view_section_pager(idx, all_sections, cfg)
                    None -> element.none()
                  },
                ])
            }
        },
      ]),
    ],
  )
}

fn view_topbar(cfg: FundConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-topbar hg-fund-topbar"),
      attribute.attribute("data-test-id", "fund-hero"),
    ],
    [
      html.div([attribute.class("hg-comp-identity")], [
        html.button(
          [
            attribute.type_("button"),
            attribute.class("hg-tab"),
            attribute.attribute("data-test-id", "fund-back-home"),
            event.on_click(cfg.on_back_home),
          ],
          [html.text("<- HOME")],
        ),
        html.span([attribute.class("hg-fund-mascot")], [
          mascot.lumen_companion(mascot.LumenFocused),
        ]),
        html.h1([attribute.class("hg-detail-title")], [
          html.text("FIELD MANUAL · SET 19 FUNDAMENTALS"),
        ]),
        html.span([attribute.class("num hg-arch-badge")], [
          html.text("PATCH " <> cfg.active_patch),
        ]),
      ]),
      html.div([attribute.class("hg-comp-actions")], [
        cta("fund-cta-comps", "COMPS", cfg.on_open_comps),
        cta("fund-cta-explorer", "EXPLORER", cfg.on_open_explorer),
        cta(
          "fund-cta-profile",
          player_review.axis_label() <> " REVIEW",
          cfg.on_open_profile,
        ),
      ]),
    ],
  )
}

fn view_toc_bar(cfg: FundConfig(msg)) -> Element(msg) {
  let is_stage = cfg.view_mode == "stage"
  let all_active = !is_stage && cfg.active_section == None
  html.nav(
    [
      attribute.class("hg-fund-toc-bar"),
      attribute.attribute("aria-label", "Field Manual sections"),
      attribute.attribute("data-test-id", "fund-toc"),
    ],
    [
      html.div([attribute.class("hg-fund-mode-group")], [
        html.button(
          [
            attribute.type_("button"),
            attribute.class(tab_class(!is_stage)),
            attribute.attribute("aria-pressed", bool_str(!is_stage)),
            attribute.attribute("data-test-id", "fund-mode-topics"),
            event.on_click(cfg.on_select_mode("topics")),
          ],
          [html.text("BY TOPIC")],
        ),
        html.button(
          [
            attribute.type_("button"),
            attribute.class(tab_class(is_stage)),
            attribute.attribute("aria-pressed", bool_str(is_stage)),
            attribute.attribute("data-test-id", "fund-mode-stage"),
            event.on_click(cfg.on_select_mode("stage")),
          ],
          [html.text("BY STAGE")],
        ),
      ]),
      html.span([attribute.class("hg-nav-divider")], []),
      case is_stage {
        True ->
          html.span([attribute.class("num hg-muted")], [
            html.text("IN-GAME STAGE CHECKLISTS · STAGE 2 TO STAGE 5+"),
          ])
        False ->
          html.div([attribute.class("hg-fund-toc-pills")], [
            html.button(
              [
                attribute.type_("button"),
                attribute.class(tab_class(all_active)),
                attribute.attribute("aria-pressed", bool_str(all_active)),
                attribute.attribute("data-test-id", "fund-toc-all"),
                event.on_click(cfg.on_select_section(None)),
              ],
              [html.text("ALL 10")],
            ),
            ..list.map(sections(), fn(s) {
              let is_active = cfg.active_section == Some(s.index)
              let target = case is_active {
                True -> None
                False -> Some(s.index)
              }
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class(tab_class(is_active)),
                  attribute.attribute("aria-pressed", bool_str(is_active)),
                  attribute.attribute("data-test-id", "fund-toc-" <> s.index),
                  event.on_click(cfg.on_select_section(target)),
                ],
                [html.text(s.index <> " " <> s.toc)],
              )
            })
          ])
      },
      html.input([
        attribute.type_("search"),
        attribute.class("hg-cmd-input hg-fund-search"),
        attribute.attribute("aria-label", "Filter Field Manual rules"),
        attribute.attribute("data-test-id", "fund-search-input"),
        attribute.placeholder("Filter rules (e.g. streak, baron, 4-2)..."),
        attribute.value(cfg.search_query),
        event.on_input(cfg.on_search_input),
      ]),
    ],
  )
}

fn view_golden_rules() -> Element(msg) {
  let rules = [
    #("ECON", "Interest caps at 50g (+5g/round)"),
    #("HP", "Spend before you die, not after"),
    #("ROLL", "Roll to a spike — only hit 0g below 20 HP"),
    #("STREAK", "Streaks pay up to +3g at 6+ — protect them"),
    #("ITEMS", "Slam early, perfect later"),
    #("SCOUT", "Scout before slamming; position last from Stage 4+"),
  ]
  html.section(
    [
      attribute.class("hg-fund-rules"),
      attribute.attribute("aria-label", "Six golden rules"),
      attribute.attribute("data-test-id", "fund-golden-rules"),
    ],
    list.map(rules, fn(pair) {
      let #(tag, text) = pair
      html.div([attribute.class("hg-fund-rule")], [
        html.span([attribute.class("num hg-fund-rule-tag")], [html.text(tag)]),
        html.span([attribute.class("hg-fund-rule-text")], [html.text(text)]),
      ])
    }),
  )
}

fn view_stage_mode(cfg: FundConfig(msg), needle: String) -> Element(msg) {
  let cards =
    stage_cards()
    |> list.filter(fn(c) {
      needle == ""
      || string.contains(string.lowercase(c.stage), needle)
      || string.contains(string.lowercase(c.title), needle)
      || list.any(c.checkpoints, fn(cp) {
        string.contains(string.lowercase(cp), needle)
      })
    })
  case cards {
    [] -> view_empty_search(cfg)
    _ ->
      html.div(
        [
          attribute.class("hg-fund-grid"),
          attribute.attribute("data-test-id", "fund-stage-grid"),
        ],
        list.map(cards, fn(c) {
          html.section(
            [
              attribute.class("hg-detail-card hg-fund-section"),
              attribute.attribute("aria-labelledby", c.id <> "-title"),
              attribute.attribute("data-test-id", "fund-stage-" <> c.id),
            ],
            [
              html.h2(
                [
                  attribute.id(c.id <> "-title"),
                  attribute.class("hg-fund-section-head"),
                ],
                [
                  html.span([attribute.class("num hg-fund-index")], [
                    html.text(c.stage),
                  ]),
                  html.span([attribute.class("num hg-section-label")], [
                    html.text(c.title),
                  ]),
                ],
              ),
              html.ul(
                [attribute.class("hg-tip-list")],
                list.map(c.checkpoints, fn(tip) {
                  html.li([attribute.class("hg-tip-item")], [html.text(tip)])
                }),
              ),
              html.div(
                [attribute.class("hg-fund-section-actions")],
                list.map(c.related_sections, fn(pair) {
                  let #(sec_idx, label) = pair
                  html.button(
                    [
                      attribute.type_("button"),
                      attribute.class("hg-tab num"),
                      event.on_click(cfg.on_select_section(Some(sec_idx))),
                    ],
                    [html.text("READ " <> sec_idx <> " " <> label <> " ->")],
                  )
                }),
              ),
            ],
          )
        }),
      )
  }
}

fn view_empty_search(cfg: FundConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-empty-state"),
      attribute.attribute("data-test-id", "fund-search-empty"),
    ],
    [
      html.div([attribute.class("hg-empty-state-copy")], [
        html.span([attribute.class("num hg-empty-state-title")], [
          html.text("NO MATCHING RULES"),
        ]),
        html.span([attribute.class("hg-muted")], [
          html.text(
            "No section matched \"" <> cfg.search_query <> "\" — clear filter.",
          ),
        ]),
      ]),
      html.button(
        [
          attribute.type_("button"),
          attribute.class("hg-tab"),
          event.on_click(cfg.on_search_input("")),
        ],
        [html.text("CLEAR FILTER")],
      ),
    ],
  )
}

fn view_section_pager(
  active_idx: String,
  all: List(Section),
  cfg: FundConfig(msg),
) -> Element(msg) {
  let prev = find_prev(all, active_idx, None)
  let next = find_next(all, active_idx)
  html.nav(
    [
      attribute.class("hg-fund-pager"),
      attribute.attribute("aria-label", "Chapter navigation"),
      attribute.attribute("data-test-id", "fund-pager"),
    ],
    [
      case prev {
        Some(p) ->
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab num"),
              attribute.attribute("data-test-id", "fund-pager-prev"),
              event.on_click(cfg.on_select_section(Some(p.index))),
            ],
            [html.text("<- " <> p.index <> " " <> p.toc)],
          )
        None -> html.span([], [])
      },
      html.button(
        [
          attribute.type_("button"),
          attribute.class("hg-tab num"),
          event.on_click(cfg.on_select_section(None)),
        ],
        [html.text("ALL 10 SECTIONS")],
      ),
      case next {
        Some(n) ->
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab num"),
              attribute.attribute("data-test-id", "fund-pager-next"),
              event.on_click(cfg.on_select_section(Some(n.index))),
            ],
            [html.text(n.index <> " " <> n.toc <> " ->")],
          )
        None -> html.span([], [])
      },
    ],
  )
}

fn find_prev(
  items: List(Section),
  target: String,
  last: Option(Section),
) -> Option(Section) {
  case items {
    [] -> None
    [head, ..rest] ->
      case head.index == target {
        True -> last
        False -> find_prev(rest, target, Some(head))
      }
  }
}

fn find_next(items: List(Section), target: String) -> Option(Section) {
  case items {
    [] -> None
    [head, next, ..rest] ->
      case head.index == target {
        True -> Some(next)
        False -> find_next([next, ..rest], target)
      }
    [_] -> None
  }
}

fn cta(test_id: String, label: String, msg: msg) -> Element(msg) {
  html.button(
    [
      attribute.type_("button"),
      attribute.class("hg-tab"),
      attribute.attribute("data-test-id", test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}

fn tab_class(active: Bool) -> String {
  case active {
    True -> "hg-tab hg-tab--active num"
    False -> "hg-tab num"
  }
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}

fn resolve_link(link: SectionLink, cfg: FundConfig(msg)) -> msg {
  case link {
    LinkComps -> cfg.on_open_comps
    LinkCollab -> cfg.on_open_collab
    LinkAugments -> cfg.on_open_augments
    LinkOffMeta -> cfg.on_open_off_meta
    LinkExplorer -> cfg.on_open_explorer
    LinkProfile -> cfg.on_open_profile
  }
}

fn section_el(
  s: Section,
  force_wide: Bool,
  cfg: FundConfig(msg),
) -> Element(msg) {
  let cls = case s.wide || force_wide {
    True -> "hg-detail-card hg-fund-section hg-fund-section--wide"
    False -> "hg-detail-card hg-fund-section"
  }
  html.section(
    [
      attribute.class(cls),
      attribute.attribute("id", s.id),
      attribute.attribute("aria-labelledby", s.id <> "-title"),
      attribute.attribute("data-test-id", "fund-section-" <> s.index),
    ],
    [
      html.h2(
        [
          attribute.id(s.id <> "-title"),
          attribute.class("hg-fund-section-head"),
        ],
        [
          html.span([attribute.class("num hg-fund-index")], [html.text(s.index)]),
          html.span([attribute.class("num hg-section-label")], [
            html.text(s.label),
          ]),
        ],
      ),
      html.p([attribute.class("hg-fund-lede")], [html.text(s.lede)]),
      html.div(
        [attribute.class("hg-fund-blocks")],
        list.map(s.blocks, block_el),
      ),
      case s.links {
        [] -> element.none()
        links ->
          html.div(
            [attribute.class("hg-fund-section-actions")],
            list.map(links, fn(pair) {
              let #(label, target) = pair
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab num"),
                  event.on_click(resolve_link(target, cfg)),
                ],
                [html.text(label <> " ->")],
              )
            }),
          )
      },
    ],
  )
}

fn block_el(b: Block) -> Element(msg) {
  case b {
    TipList(tips) ->
      html.ul(
        [attribute.class("hg-tip-list")],
        list.map(tips, fn(tip) {
          html.li([attribute.class("hg-tip-item")], [html.text(tip)])
        }),
      )
    ClimberEdge(note) ->
      html.div([attribute.class("hg-fund-edge")], [
        html.span([attribute.class("num hg-fund-edge-tag")], [
          html.text("CLIMBER EDGE"),
        ]),
        html.span([attribute.class("hg-fund-edge-text")], [html.text(note)]),
      ])
    Table(test_id, caption, headers, rows) ->
      html.div(
        [
          attribute.class("hg-table-wrap hg-fund-table-wrap"),
          attribute.attribute("data-test-id", test_id),
        ],
        [
          html.table([attribute.class("hg-table hg-fund-table")], [
            html.caption([attribute.class("hg-sr-only")], [html.text(caption)]),
            html.thead([], [
              html.tr(
                [],
                list.map(headers, fn(pair) {
                  let #(label, is_num) = pair
                  let cls = case is_num {
                    True -> "num"
                    False -> ""
                  }
                  html.th(
                    [
                      attribute.attribute("scope", "col"),
                      attribute.class(cls),
                    ],
                    [html.text(label)],
                  )
                }),
              ),
            ]),
            html.tbody(
              [],
              list.map(rows, fn(row) { html.tr([], list.map(row, cell_el)) }),
            ),
          ]),
        ],
      )
  }
}

fn cell_el(c: Cell) -> Element(msg) {
  case c {
    Txt(t) -> html.td([], [html.text(t)])
    Num(t) -> html.td([attribute.class("num")], [html.text(t)])
    NumLeft(t) -> html.td([attribute.class("num hg-num-left")], [html.text(t)])
  }
}

fn section_matches(s: Section, q: String) -> Bool {
  string.contains(string.lowercase(s.index), q)
  || string.contains(string.lowercase(s.toc), q)
  || string.contains(string.lowercase(s.label), q)
  || string.contains(string.lowercase(s.lede), q)
  || list.any(s.blocks, fn(b) { block_matches(b, q) })
}

fn block_matches(b: Block, q: String) -> Bool {
  case b {
    TipList(tips) ->
      list.any(tips, fn(t) { string.contains(string.lowercase(t), q) })
    ClimberEdge(note) -> string.contains(string.lowercase(note), q)
    Table(_, caption, _, rows) ->
      string.contains(string.lowercase(caption), q)
      || list.any(rows, fn(row) {
        list.any(row, fn(cell) {
          let txt = case cell {
            Txt(t) | Num(t) | NumLeft(t) -> t
          }
          string.contains(string.lowercase(txt), q)
        })
      })
  }
}

fn stage_cards() -> List(StageCard) {
  [
    StageCard(
      id: "stage-2",
      stage: "STAGE 2",
      title: "OPENER, STREAK & FIRST SLAM",
      checkpoints: [
        "Read the 1-1 Opening Encounter: high-econ/Prismatic lobbies accelerate Fast 8/9 timers by 1–2 rounds; low-econ lobbies reward tempo and 2-cost reroll.",
        "Commit to a 2-1 direction: level to 4 with a strong 2★ opener or hold gold to protect a 5-loss streak into Krugs.",
        "Slam one flexible item (Spear of Shojin, Striker's Flail, Warmog's) if it fits 2+ late-game carries/tanks or protects a win streak.",
        "Check Set 19 unlock quests early (e.g. Seraphine needs 4 rerolls before 2-4 carousel; Ziggs/Xayah open Hyperpop and Gu Feng trees).",
      ],
      related_sections: [#("01", "ECONOMY"), #("02", "TEMPO"), #("10", "ITEMS")],
    ),
    StageCard(
      id: "stage-3",
      stage: "STAGE 3",
      title: "3-2 SCOUT, AUGMENT & STABILIZE",
      checkpoints: [
        "Scout the entire lobby on 3-2 before committing: never force a contested 2-cost or 3-cost reroll line.",
        "Standard leveling hits Level 6 on 3-2 and Level 7 on 3-5/4-1. 2-cost reroll holds Level 6 and slow-rolls (rolls excess gold above 50g).",
        "Use 3-2 Augment to fix your weakest axis — combat if ahead/win streaking, econ if behind or pushing Fast 9/10.",
        "Fit Armor Sunder or MR Shred and Anti-Heal by Stage 4 so high-HP frontlines cannot stall out your carry.",
      ],
      related_sections: [
        #("03", "LEVELING"),
        #("06", "AUGMENTS"),
        #("08", "CONTEST"),
      ],
    ),
    StageCard(
      id: "stage-4",
      stage: "STAGE 4",
      title: "4-1/4-2 ROLLDOWN & PIVOT CUTOFF",
      checkpoints: [
        "Patch 19.1 reverted Level 7 → 8 back to 60 XP — budget 4 extra gold compared to 56 XP patches before your 4-2 rolldown.",
        "Contested on Fast 8? Out-tempo by rolling a turn early on 4-1. Otherwise roll at 4-2 using the 2-of-3 Stabilization Rule (2★ tank, 2★ carry, or core synergy).",
        "Missed-rolldown recovery: if you hit 20g on 4-2 without your 2★ 4-cost, stop unless below 25 HP; stabilize on 1★ 4-cost + 2★ frontline and re-roll on 4-5/5-1.",
        "Pivot cutoff is 4-5: if your carry is missing or 2+ players contest you, transfer items onto the strongest uncontested 2★ 4-cost you hit.",
      ],
      related_sections: [
        #("04", "ARCHETYPES"),
        #("05", "ROLLING"),
        #("08", "CONTEST"),
      ],
    ),
    StageCard(
      id: "stage-5",
      stage: "STAGE 5+",
      title: "MAX CAP, 7-COSTS & FINAL POSITIONING",
      checkpoints: [
        "Push Level 9 on 5-1/5-2 with 40+ HP to chase 2★ 5-costs (15%/slot) or unlock 7-cost Jazz Smeech (Level 9 + 9 non-unique traits).",
        "Track 7-cost board slots: Producer Sona, Smeech, and Rakan use 1 slot (+ best 9 at L10); Baron Nashor uses 2 slots (+ best 8).",
        "Only activate Gu Feng (4) Scroll of the Beast for Level 11 if your board can survive — two straight player losses with it end your game.",
        "Track the 3-opponent matchmaking pool and position in the final 3 seconds: align main tank vs enemy carry and anchor a flank tank against wraps.",
      ],
      related_sections: [#("07", "MAX CAP"), #("09", "POSITIONING")],
    ),
  ]
}

fn sections() -> List(Section) {
  [
    Section(
      id: "fund-01",
      index: "01",
      toc: "ECONOMY",
      label: "ECONOMY & INTEREST",
      lede: "Gold compounds. Base income scales 2g → 5g by 2-2, and 10g–50g interest breakpoints fund every level and rolldown.",
      blocks: [
        TipList([
          "Interest pays +1g per full 10g held, capped at +5g/round at 50g+. Base round income reaches 5g on 2-2.",
          "Banking past 50g earns zero extra interest — slow-roll (roll excess above 50g) or push XP into concrete board spikes.",
          "Spend when fights are close, HP drops below ~25, or a spend converts into a concrete spike (2★ carry, key level).",
          "HP is a resource too: trading 10 HP for 20g only pays if you convert that gold back into a top 4 later.",
          "Plan two components ahead before every carousel (x-4) — item economy starts on Stage 2 carousel.",
        ]),
        ClimberEdge(
          "Selling an unplayed 1g pair on 2-1 to hit 10g earns +1g immediately and compounds to +4–6g by Krugs (2-7).",
        ),
      ],
      links: [#("CHECK ECON AXIS", LinkProfile)],
      wide: False,
    ),
    Section(
      id: "fund-02",
      index: "02",
      toc: "TEMPO",
      label: "TEMPO, STREAKS & HP",
      lede: "Tempo is HP + board + gold combined. The strongest player in the lobby sets the pace for everyone.",
      blocks: [
        TipList([
          "Streaks pay bonus gold: 2–4 streak → +1g/round, 5 streak → +2g/round, 6+ streak → +3g/round (for both wins and losses).",
          "Player damage formula: Stage base (0 / 2 / 6 / 7 / 10 / 12 / 17 for Stages 1–7) + 1 per surviving enemy unit.",
          "Level early to extend a win streak. Protect a Stage 2 loss streak instead: avoid rolling while loss streaking unless HP is critical.",
          "Scout every round. If three or more players are leveling early, your standard timing is now slow.",
          "HP guide: above ~60 you can greed levels, below ~40 start spending, below ~25 roll to live.",
        ]),
        ClimberEdge(
          "Breaking a 5+ win streak costs ~9g over the next three rounds plus HP; slamming an item or pushing L5 on 2-5 to protect it is usually +EV. Breaking an opponent's streak also denies their bonus gold.",
        ),
      ],
      links: [#("CHECK TEMPO AXIS", LinkProfile)],
      wide: False,
    ),
    Section(
      id: "fund-03",
      index: "03",
      toc: "LEVELING",
      label: "LEVELING PATTERNS & PATCH 19.1 XP CURVE",
      lede: "Passive XP is 2 XP/round and buying 4 XP costs 4g. Patch 19.1 reverted Level 7 → 8 from 56 back to 60 XP.",
      blocks: [
        Table(
          test_id: "fund-table-leveling",
          caption: "Standard TFT Set 19 leveling stages, XP costs, and deviation triggers",
          headers: [
            #("STAGE", False),
            #("TARGET", True),
            #("XP NEEDED", True),
            #("WIN / LOSS / REROLL DEVIATION", False),
          ],
          rows: [
            [
              NumLeft("2-1"),
              Num("LVL 4"),
              Num("6 XP"),
              Txt("Skip if loss-streaking or playing 1-cost reroll"),
            ],
            [
              NumLeft("2-5"),
              Num("LVL 5"),
              Num("10 XP"),
              Txt("Push on 2-3/2-5 to protect a 3-win streak"),
            ],
            [
              NumLeft("3-2"),
              Num("LVL 6"),
              Num("20 XP"),
              Txt("Hold L6 and slow-roll for 2-cost reroll lines"),
            ],
            [
              NumLeft("3-5 / 4-1"),
              Num("LVL 7"),
              Num("36 XP"),
              Txt("Hold L7 (43% 3-cost odds) for 3-cost reroll lines"),
            ],
            [
              NumLeft("4-2"),
              Num("LVL 8"),
              Num("60 XP"),
              Txt("Fast 8 rolldown (4-1 if contested); 7→8 is 60 XP in 19.1"),
            ],
            [
              NumLeft("5-1 / 5-2"),
              Num("LVL 9"),
              Num("68 XP"),
              Txt("Push with 40+ HP to cap around 5-costs or Smeech"),
            ],
            [
              NumLeft("6-1+"),
              Num("LVL 10–11"),
              Num("68 XP"),
              Txt(
                "L10 unlocks Producer Sona; L11 requires Gu Feng (4) Scroll of the Beast",
              ),
            ],
          ],
        ),
        TipList([
          "Never level into below 20g unless protecting a win streak — a wasted level costs as much as a 2★ carry upgrade.",
          "Set 19 Level 11: Gu Feng (4) Scroll of the Beast unlocks Level 11 after reaching Level 10, but two straight player-combat losses with it end your game.",
        ]),
      ],
      links: [#("BROWSE COMPS", LinkComps)],
      wide: True,
    ),
    Section(
      id: "fund-04",
      index: "04",
      toc: "ARCHETYPES",
      label: "COMP ARCHETYPES, SHOP ODDS & SET 19 UNLOCKS",
      lede: "Pick the archetype that matches your items, augments, and unlock quests — then play its tempo, not your preferred one.",
      blocks: [
        Table(
          test_id: "fund-table-archetypes",
          caption: "TFT Set 19 comp archetypes, roll windows, examples, and max cap",
          headers: [
            #("ARCHETYPE", False),
            #("ROLL / PUSH", False),
            #("CARRY", False),
            #("SET 19 EXAMPLE", False),
            #("MAX CAP", False),
          ],
          rows: [
            [
              Txt("1-COST REROLL · LVL 5"),
              NumLeft("L4–L5 · 1g 55–45%"),
              NumLeft("1g 3★"),
              Txt("Rare in Set 19 — only if uncontested and items fit"),
              Txt("3★ 1-costs + 4-cost tanks"),
            ],
            [
              Txt("2-COST REROLL · LVL 6"),
              NumLeft("L6 · 2g 40%"),
              NumLeft("2g 3★"),
              Txt("Encore Ezreal · LVL 6 REROLL"),
              Txt("3★ Ezreal + 4 Encore / Galio"),
            ],
            [
              Txt("3-COST REROLL · LVL 7"),
              NumLeft("L7 · 3g 43%"),
              NumLeft("3g 3★"),
              Txt("Play if hit early and uncontested (drops to 32% at L8)"),
              Txt("3★ 3-cost + 5-cost legendaries"),
            ],
            [
              Txt("FAST 8"),
              NumLeft("Roll 4-2 at L8"),
              NumLeft("4g 2★"),
              Txt("Choreographer Ahri · FAST 8"),
              Txt("2★ 4-costs + Alune / Smeech cap"),
            ],
            [
              Txt("FAST 9"),
              NumLeft("Push 9 at 5-1"),
              NumLeft("4–5g 2★"),
              Txt(
                "Jazz Smeech · FAST 9 — 9 active non-unique traits unlock Smeech",
              ),
              Txt("2★ 5-cost chase + Smeech"),
            ],
            [
              Txt("FAST 10 · COLLAB"),
              NumLeft("Push 10"),
              NumLeft("5g + 7g"),
              Txt("Collab Sona · LVL 10 — 20 inspirations"),
              Txt("Producer Sona + best 9 (10 slots)"),
            ],
            [
              Txt("VERTICAL"),
              NumLeft("Stabilize 4-1/4-2"),
              Txt("Trait capstone"),
              Txt("Pentakill Mordekaiser · VERTICAL (or K/DA / Ionic Spark)"),
              Txt("7-piece capstone + 5-costs, minimal splash"),
            ],
            [
              Txt("FLEX"),
              Txt("Standard"),
              Txt("Best hit"),
              Txt("Always available (EDM 2-piece Vi splash fits flex)"),
              Txt("Strongest 2★ 4/5-cost board lobby offers"),
            ],
          ],
        ),
        Table(
          test_id: "fund-odds-table",
          caption: "TFT Set 19 Patch 19.1 shop odds per slot from Level 4 to Level 11",
          headers: [
            #("LEVEL", False),
            #("1G (30)", True),
            #("2G (25)", True),
            #("3G (18)", True),
            #("4G (10)", True),
            #("5G+ (9)", True),
          ],
          rows: [
            [
              NumLeft("LVL 4"),
              Num("55%"),
              Num("30%"),
              Num("15%"),
              Num("0%"),
              Num("0%"),
            ],
            [
              NumLeft("LVL 5"),
              Num("45%"),
              Num("33%"),
              Num("20%"),
              Num("2%"),
              Num("0%"),
            ],
            [
              NumLeft("LVL 6"),
              Num("30%"),
              Num("40%"),
              Num("25%"),
              Num("5%"),
              Num("0%"),
            ],
            [
              NumLeft("LVL 7"),
              Num("16%"),
              Num("30%"),
              Num("43%"),
              Num("10%"),
              Num("1%"),
            ],
            [
              NumLeft("LVL 8"),
              Num("15%"),
              Num("20%"),
              Num("32%"),
              Num("30%"),
              Num("3%"),
            ],
            [
              NumLeft("LVL 9"),
              Num("10%"),
              Num("17%"),
              Num("25%"),
              Num("33%"),
              Num("15%"),
            ],
            [
              NumLeft("LVL 10"),
              Num("5%"),
              Num("10%"),
              Num("20%"),
              Num("40%"),
              Num("25%"),
            ],
            [
              NumLeft("LVL 11*"),
              Num("1%"),
              Num("2%"),
              Num("12%"),
              Num("50%"),
              Num("35%"),
            ],
          ],
        ),
        TipList([
          "Patch 19.1 shop odds & shared pool sizes (94 champions): 1g = 30, 2g = 25, 3g = 18, 4g = 10, 5g / 7g Legendaries = 9. *Level 11 requires Gu Feng (4) Scroll of the Beast.",
          "32 Unlockable Champions: finishing a unit's quest guarantees it in the rightmost shop slot on your next roll. Sold copies return to the pool; 4-/5-cost unlockables have reduced odds past 3 copies when few players have unlocked them.",
        ]),
      ],
      links: [
        #("OPEN COMPS HUB", LinkComps),
        #("COLLAB BUILDER", LinkCollab),
      ],
      wide: True,
    ),
    Section(
      id: "fund-05",
      index: "05",
      toc: "ROLLING",
      label: "ROLLING: WHEN & HOW FAR",
      lede: "Roll to stabilize, not to zero. Every shop refresh is 2g — count rolls in gold, not in feelings.",
      blocks: [
        TipList([
          "2-of-3 Stabilization Rule: stop rolling once you hit 2 of (1) 2★ main frontline, (2) 2★ main carry, or (3) core vertical/synergy spike — then re-econ back to 50g.",
          "Reroll comps: slow-roll above 50g at your peak level (L5/L6/L7) and roll down only when 1–2 copies away from 3★.",
          "Fast 8: roll at L8 on 4-2 down to ~20–30g, not 0g — you still need gold for the Level 9 push.",
          "Missed-rolldown recovery: if you reach 20g on 4-2 without your 2★ 4-cost, stop unless below 25 HP; stabilize on 1★ 4-cost + 2★ frontline and re-roll on 4-5/5-1.",
          "Fast 9 / 10: do not roll at 8 unless dying. Push levels instead — your power is board size and 5-cost/7-cost odds.",
        ]),
        ClimberEdge(
          "When rolling for a newly unlocked Set 19 champion, remember your first refresh after quest completion guarantees 1 copy in the rightmost slot — don't roll before the quest triggers.",
        ),
      ],
      links: [#("CHECK EXECUTION AXIS", LinkProfile)],
      wide: False,
    ),
    Section(
      id: "fund-06",
      index: "06",
      toc: "AUGMENTS",
      label: "AUGMENTS, PRISMATIC QUESTS & ENCOUNTERS",
      lede: "Augments arrive at 2-1, 3-2, and 4-2 across Silver, Gold, and Prismatic tiers. Balance econ and combat across the 3 slots.",
      blocks: [
        TipList([
          "3-Augment Balance Rule: aim for 1 Econ/Item + 2 Combat (or 1 Econ + 1 Item + 1 Combat). Double-econ only with a clear Fast 9/10 or 7-cost capstone out.",
          "2-1 sets your direction (save rerolls if offered a playable opener); 3-2 fixes your weakness; 4-2 caps combat power (spend rerolls aggressively here).",
          "Set 19 Prismatic Quests: Heartsteel, K/DA, Pentakill, True Damage, and Ionic Spark reach Prismatic ONLY via Prismatic Quest Augments — never by stacking Emblems alone.",
          "Set 19 Collab & Encounters: Collab rolls 1 of 40 preset 5–6 unit groups each game (econ/XP augments decide whether you reach L10 for Producer Sona). High-gold 1-1 Encounters accelerate Fast 8/9 timers by 1–2 rounds.",
          "True Damage A-Side / B-Side: flip to A-Side before fights you expect to win — winning on B-Side cuts banked Bling in half.",
        ]),
      ],
      links: [
        #("AUGMENTS TIER LIST", LinkAugments),
        #("AUGMENT DELTAS", LinkExplorer),
      ],
      wide: False,
    ),
    Section(
      id: "fund-07",
      index: "07",
      toc: "MAX CAP",
      label: "MAX CAP, 7-COSTS & BOARD SHAPE",
      lede: "Max cap is the strongest 8–10 units your archetype allows — not every random 5-cost in the shop.",
      blocks: [
        TipList([
          "Reroll max cap: 3★ your carry, 2★ the core, then add 4-cost frontline and 5-costs; drop low-value trait bots late.",
          "Fast 8/9 max cap: 2★ your 4-cost, then chase 2★ 5-costs at L9 (15%/slot) or L10 (25%/slot) with 30g+ banked.",
          "Vertical max cap: anchor around a true vertical capstone (Pentakill Mordekaiser, K/DA Akali, Ionic Spark Gwen) plus 5-costs sharing two traits.",
          "Board shape: roughly 3+ frontline and 3–4 damage/utility units at L8. All damage dies to one wrap; all tanks stall out.",
          "Set 19 7-Cost Capstones (all quest-gated): Producer Sona (L10), Jazz Smeech (L9), and Rakan (L8+) take 1 slot (capstone + best 9 at L10); Baron Nashor takes 2 team slots (Baron + best 8).",
        ]),
      ],
      links: [
        #("COLLAB BUILDER", LinkCollab),
        #("CHECK CONSISTENCY", LinkProfile),
      ],
      wide: False,
    ),
    Section(
      id: "fund-08",
      index: "08",
      toc: "CONTEST",
      label: "CONTESTED LOBBIES & PIVOTS",
      lede: "Shared pools are tight: 30 / 25 / 18 / 10 / 9 copies from 1-cost to 5-cost/7-cost. Scout before committing.",
      blocks: [
        TipList([
          "Scout the lobby at 3-2 before committing. Never force a 2-cost or 3-cost reroll line that is contested — 3-way contested 3-cost (18 copies) is a hard pivot.",
          "Contested on Fast 8 (10 copies per 4-cost): out-tempo by rolling a turn early on 4-1, or take an econ augment to hit first.",
          "5-cost / 7-cost pool math (9 copies each): two players can both 2★ the same Legendary (3 + 3 = 6 ≤ 9), but neither can 3★ (9 copies) if an opponent holds even 1 copy without a Champion Duplicator.",
          "Pivot cutoff: if your carry is missing by 4-5, your items fit an uncontested 4-cost, or 2+ players contest your line, pivot immediately.",
          "Late pivots are placement salvage: sell the holder and play the strongest 2★ board you hit — a 5th beats a forced 8th.",
        ]),
      ],
      links: [
        #("FIND UNCONTESTED LINES", LinkExplorer),
        #("CHECK FLEX AXIS", LinkProfile),
      ],
      wide: False,
    ),
    Section(
      id: "fund-09",
      index: "09",
      toc: "POSITIONING",
      label: "POSITIONING, SCOUTING & BACKLINE ACCESS",
      lede: "Position last from Stage 4+ onward. Most Stage 5+ fights are decided in the final 3 seconds before combat.",
      blocks: [
        TipList([
          "3-Checkpoint Scouting Cadence: scout 2-1 for openers/streaks, 3-2 for contested lines, and 4-2 onward for lobby spikes and your 3-opponent matchmaking pool.",
          "Same-side vs opposite-side: place single-target burst carries same-side to melt their frontline first, or opposite-side to dodge enemy AoE CC and assassins/Slayers.",
          "Wrap = free backline access. Against dashers and Slayers, corner your carry, anchor a flank tank on the wrap side, and keep a 3-deep frontline.",
          "Mana funnel vs spread: solo-frontline a tank holding Gargoyle Stoneplate or mana items to force an instant cast; spread into a 3-deep row against heavy AoE.",
          "If you cannot win a matchup, position to kill 1–2 extra units — each surviving enemy unit adds +1 player damage on top of stage base damage.",
        ]),
      ],
      links: [#("VIEW 4x7 HEX BOARDS", LinkComps)],
      wide: True,
    ),
    Section(
      id: "fund-10",
      index: "10",
      toc: "ITEMS",
      label: "ITEM ECONOMY (CARRY · TANK · UTILITY)",
      lede: "Slam early and itemize the lobby. Sunder, Shred, and Anti-Heal do not stack — fit one source of each by Stage 4.",
      blocks: [
        TipList([
          "4 Carry Archetypes: AD Backline (Infinity Edge / Last Whisper / Striker's Flail), Melee Fighter (Bloodthirster / Sterak's / Titan's Resolve), AP Mana Caster (Spear of Shojin / Jeweled Gauntlet / Nashor's), Tank (Warmog's / Gargoyle / Spirit Visage).",
          "Slam vs Greed Trigger: slam if the item fits 2+ late-game carries/tanks OR protects a 3+ win streak (saves 15–25 HP in Stage 2). Greed at most one carousel when holding a core pair on a loss streak.",
          "Frontline-First Rule: 2 tank items + 2 carry items outperforms 3 carry items + 0 tank items — dead frontlines give carries zero cast time.",
          "Debuffs do not stack: fit Armor Sunder (armor reduction: Last Whisper / Evenshroud) OR MR Shred (magic resist reduction: Ionic Spark / Void Staff) matching your carry, plus Anti-Heal (Sunfire Cape / Morellonomicon / Red Buff).",
          "Holders & Set 19 Reforging: place early carry items on an unlocked 2-cost tempo unit (e.g. Ezreal, Jax, Bard — note Seraphine is locked behind 4 pre-carousel rerolls). In Patch 19.1, Elusive and Craftable Emblems can be reforged into one another.",
          "Utility Holders: move Morellonomicon, Red Buff, Ionic Spark, or Evenshroud onto a secondary AoE spreader or tank once your main carry has 3 items.",
        ]),
        ClimberEdge(
          "Opening with an Ornn Artifact, Emblem, or Hero Augment? Check Hexglass Off-Meta conditional lines before slamming generic items.",
        ),
      ],
      links: [
        #("ITEM DELTAS IN EXPLORER", LinkExplorer),
        #("OFF-META ARTIFACT LINES", LinkOffMeta),
        #("CHECK ITEMS AXIS", LinkProfile),
      ],
      wide: True,
    ),
  ]
}
