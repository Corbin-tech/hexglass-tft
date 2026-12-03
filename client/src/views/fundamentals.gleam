import gleam/list
import gleam/option.{type Option, None, Some}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/mascot

/// FUNDAMENTALS field manual: ten short sections on how TFT is actually won.
/// Matches the site-wide full-width tactical HUD shell (sticky topbar + filter
/// bar + consistent 10px card grid, `.hg-tab` pills, and left-aligned prose /
/// right-aligned numeric tables).
pub type FundConfig(msg) {
  FundConfig(
    active_patch: String,
    active_section: Option(String),
    on_select_section: fn(Option(String)) -> msg,
    on_back_home: msg,
    on_open_comps: msg,
    on_open_explorer: msg,
    on_open_profile: msg,
  )
}

type Cell {
  Txt(String)
  Num(String)
}

type Block {
  TipList(List(String))
  Table(test_id: String, headers: List(#(String, Bool)), rows: List(List(Cell)))
}

type Section {
  Section(
    id: String,
    index: String,
    toc: String,
    label: String,
    lede: String,
    blocks: List(Block),
    wide: Bool,
  )
}

pub fn view(cfg: FundConfig(msg)) -> Element(msg) {
  let visible_sections = case cfg.active_section {
    None -> sections()
    Some(idx) ->
      sections()
      |> list.filter(fn(s) { s.index == idx })
  }

  html.section(
    [
      attribute.class("hg-fund-wrap"),
      attribute.attribute("data-test-id", "fundamentals-view"),
    ],
    [
      view_topbar(cfg),
      view_toc_bar(cfg),
      html.div([attribute.class("hg-fund-body")], [
        view_golden_rules(),
        html.div(
          [attribute.class("hg-fund-grid")],
          list.map(visible_sections, fn(s) {
            let expanded = cfg.active_section != None
            section_el(s, expanded)
          }),
        ),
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
            attribute.class("hg-tab"),
            attribute.attribute("data-test-id", "fund-back-home"),
            event.on_click(cfg.on_back_home),
          ],
          [html.text("<- HOME")],
        ),
        html.span([attribute.class("hg-fund-mascot")], [
          mascot.lumen_companion(mascot.LumenFocused),
        ]),
        html.span([attribute.class("hg-detail-title")], [
          html.text("FIELD MANUAL · SET 19 FUNDAMENTALS"),
        ]),
        html.span([attribute.class("num hg-arch-badge")], [
          html.text("PATCH " <> cfg.active_patch),
        ]),
      ]),
      html.div([attribute.class("hg-comp-actions")], [
        cta("fund-cta-comps", "COMPS", cfg.on_open_comps),
        cta("fund-cta-explorer", "EXPLORER", cfg.on_open_explorer),
        cta("fund-cta-profile", "6-AXIS REVIEW", cfg.on_open_profile),
      ]),
    ],
  )
}

fn view_toc_bar(cfg: FundConfig(msg)) -> Element(msg) {
  let all_cls = case cfg.active_section {
    None -> "hg-tab hg-tab--active num"
    Some(_) -> "hg-tab num"
  }
  html.nav(
    [
      attribute.class("hg-fund-toc-bar"),
      attribute.attribute("data-test-id", "fund-toc"),
    ],
    [
      html.button(
        [
          attribute.class(all_cls),
          attribute.attribute("data-test-id", "fund-toc-all"),
          event.on_click(cfg.on_select_section(None)),
        ],
        [html.text("ALL 10")],
      ),
      ..list.map(sections(), fn(s) {
        let is_active = cfg.active_section == Some(s.index)
        let cls = case is_active {
          True -> "hg-tab hg-tab--active num"
          False -> "hg-tab num"
        }
        let target = case is_active {
          True -> None
          False -> Some(s.index)
        }
        html.button(
          [
            attribute.class(cls),
            attribute.attribute("data-test-id", "fund-toc-" <> s.index),
            event.on_click(cfg.on_select_section(target)),
          ],
          [html.text(s.index <> " " <> s.toc)],
        )
      })
    ],
  )
}

fn view_golden_rules() -> Element(msg) {
  let rules = [
    #("ECON", "Interest caps at 50g (+5g/round)"),
    #("HP", "Spend before you die, not after"),
    #("ROLL", "Roll to stabilize, never to zero"),
    #("STREAK", "Streaks pay — protect them"),
    #("ITEMS", "Slam early, perfect later"),
    #("SCOUT", "Position last, every round"),
  ]
  html.section(
    [
      attribute.class("hg-fund-rules"),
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

fn cta(test_id: String, label: String, msg: msg) -> Element(msg) {
  html.button(
    [
      attribute.class("hg-tab"),
      attribute.attribute("data-test-id", test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}

fn section_el(s: Section, force_wide: Bool) -> Element(msg) {
  let cls = case s.wide || force_wide {
    True -> "hg-detail-card hg-fund-section hg-fund-section--wide"
    False -> "hg-detail-card hg-fund-section"
  }
  html.section(
    [
      attribute.class(cls),
      attribute.attribute("id", s.id),
      attribute.attribute("data-test-id", "fund-section-" <> s.index),
    ],
    [
      html.div([attribute.class("hg-fund-section-head")], [
        html.span([attribute.class("num hg-fund-index")], [html.text(s.index)]),
        html.span([attribute.class("num hg-section-label")], [
          html.text(s.label),
        ]),
      ]),
      html.p([attribute.class("hg-fund-lede")], [html.text(s.lede)]),
      html.div(
        [attribute.class("hg-fund-blocks")],
        list.map(s.blocks, block_el),
      ),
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
    Table(test_id, headers, rows) ->
      html.div(
        [
          attribute.class("hg-table-wrap hg-fund-table-wrap"),
          attribute.attribute("data-test-id", test_id),
        ],
        [
          html.table([attribute.class("hg-table hg-fund-table")], [
            html.thead([], [
              html.tr(
                [],
                list.map(headers, fn(pair) {
                  let #(label, is_num) = pair
                  let cls = case is_num {
                    True -> "num"
                    False -> ""
                  }
                  html.th([attribute.class(cls)], [html.text(label)])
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
  }
}

fn sections() -> List(Section) {
  [
    Section(
      id: "fund-01",
      index: "01",
      toc: "ECONOMY",
      label: "ECONOMY & INTEREST",
      lede: "Gold compounds. The 10g–50g interest breakpoints are the foundation — everything else is converting gold into board strength.",
      blocks: [
        TipList([
          "Interest pays +1g per full 10g held, capped at +5g/round at 50g+.",
          "Banking past 50g earns zero extra interest — convert excess gold into XP, pairs, or rolls.",
          "Spend when fights are close, HP drops below ~25, or a spend converts into a concrete spike (2★ carry, key level).",
          "HP is a resource too: trading 10 HP for 20g only pays if you convert it back into a top 4 later.",
          "Plan two components ahead before every carousel — item economy starts on Stage 2 carousel.",
        ]),
      ],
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
          "Streaks pay bonus gold: 2–3 streak → +1g/round, 4 streak → +2g/round, 5+ streak → +3g/round.",
          "Level early to extend a win streak. Protect a loss streak instead: avoid rolling while loss streaking unless HP is critical.",
          "Scout every round. If three or more players are leveling early, your standard timing is now slow.",
          "HP guide: above ~60 you can greed levels, below ~40 start spending, below ~25 roll to live.",
          "A 5-streak also denies bonus gold to opponents — streaking is econ for you and tempo denial for the lobby.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-03",
      index: "03",
      toc: "LEVELING",
      label: "LEVELING PATTERNS",
      lede: "Each 4 XP costs 4g. Standard stage benchmarks exist so you don't have to guess — deviate only with a clear signal.",
      blocks: [
        Table(
          test_id: "fund-table-leveling",
          headers: [
            #("STAGE", False),
            #("STANDARD", True),
            #("WHEN TO DEVIATE", False),
          ],
          rows: [
            [
              Txt("2-1"),
              Num("LVL 4"),
              Txt("Skip if loss-streaking or 1g reroll"),
            ],
            [
              Txt("2-5"),
              Num("LVL 5"),
              Txt("Push early to protect a 3-win streak"),
            ],
            [
              Txt("3-2"),
              Num("LVL 6"),
              Txt("Hold Lvl 6 for 2-cost reroll lines"),
            ],
            [
              Txt("3-5 / 4-1"),
              Num("LVL 7"),
              Txt("Hold Lvl 7 for 3-cost reroll lines"),
            ],
            [
              Txt("4-2"),
              Num("LVL 8"),
              Txt("Fast 8 rolldown to stabilize 4-cost core"),
            ],
            [
              Txt("5-1 / 5-2"),
              Num("LVL 9"),
              Txt("Push with 40+ HP to cap around 5-costs"),
            ],
          ],
        ),
        TipList([
          "Never level into below 20g unless protecting a winstreak — two levels cost as much as a 2★ carry upgrade.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-05",
      index: "05",
      toc: "ROLLING",
      label: "ROLLING: WHEN & HOW FAR",
      lede: "Roll to stabilize, not to zero. Every roll is 2g — count rolls in gold, not in feelings.",
      blocks: [
        TipList([
          "Stop rolling once you hit your 2★ carry and a 2★ frontline — then re-econ back to 50g.",
          "Reroll comps: roll down at your spike (L5/L6/L7) when 1–2 copies away; interest and streaks refill you once stable.",
          "Fast 8: roll at L8 on 4-2 down to ~20–30g, not 0g — you still need gold for the Level 9 push.",
          "Fast 9 / 10: do not roll at 8 unless dying. Push levels instead — your power is board size and 5-cost odds.",
          "On a win streak, level instead of rolling; on a loss streak, hold gold unless HP drops below ~25.",
          "If you must roll at low HP, stop on the first spike (one 2★) and reassess — partial hits save placements.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-04",
      index: "04",
      toc: "ARCHETYPES",
      label: "COMP ARCHETYPES & SHOP ODDS · SET 19",
      lede: "Pick the archetype that matches your items, augments and lobby — then play its tempo, not your preferred one.",
      blocks: [
        Table(
          test_id: "fund-table-archetypes",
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
              Txt("L5 · 1g 45%"),
              Txt("1g 3★"),
              Txt("Rare in Set 19 — only if uncontested and items fit"),
              Txt("3★ 1-costs + 4-cost tanks"),
            ],
            [
              Txt("2-COST REROLL · LVL 6"),
              Txt("L6 · 2g 40%"),
              Txt("2g 3★"),
              Txt("Heartsteel Ezreal · LVL 6 REROLL"),
              Txt("3★ Ezreal + 7 Heartsteel / Alune"),
            ],
            [
              Txt("3-COST REROLL · LVL 7"),
              Txt("L7–L8 · 3g 30–32%"),
              Txt("3g 3★"),
              Txt("Play if hit early and uncontested"),
              Txt("3★ 3-cost + 5-cost legendaries"),
            ],
            [
              Txt("FAST 8"),
              Txt("Roll 4-2 at L8"),
              Txt("4g 2★"),
              Txt("K/DA Ahri · FAST 8"),
              Txt("2★ 4-costs + K/DA Akali"),
            ],
            [
              Txt("FAST 9"),
              Txt("Push 9 at 5-1"),
              Txt("4–5g 2★"),
              Txt("Jazz Smeech · FAST 9 — 9 traits unlock Smeech"),
              Txt("2★ 5-cost chase + Smeech"),
            ],
            [
              Txt("FAST 10 · COLLAB"),
              Txt("Push 10"),
              Txt("5g + 7-cost"),
              Txt("Collab Sona · LVL 10 — 15+ inspirations"),
              Txt("Producer Sona + best 8"),
            ],
            [
              Txt("VERTICAL"),
              Txt("Stabilize 4-1 at L8"),
              Txt("Trait capstone"),
              Txt("EDM Vi · VERTICAL"),
              Txt("Capstone + 5-costs, minimal splash"),
            ],
            [
              Txt("FLEX"),
              Txt("Standard"),
              Txt("Best hit"),
              Txt("Always available"),
              Txt("Whatever the lobby gives you"),
            ],
          ],
        ),
        Table(
          test_id: "fund-odds-table",
          headers: [
            #("LEVEL", False),
            #("1G", True),
            #("2G", True),
            #("3G", True),
            #("4G", True),
            #("5G", True),
          ],
          rows: [
            [
              Txt("LVL 5"),
              Num("45%"),
              Num("33%"),
              Num("20%"),
              Num("2%"),
              Num("0%"),
            ],
            [
              Txt("LVL 6"),
              Num("30%"),
              Num("40%"),
              Num("25%"),
              Num("5%"),
              Num("0%"),
            ],
            [
              Txt("LVL 7"),
              Num("19%"),
              Num("35%"),
              Num("30%"),
              Num("15%"),
              Num("1%"),
            ],
            [
              Txt("LVL 8"),
              Num("15%"),
              Num("30%"),
              Num("32%"),
              Num("20%"),
              Num("3%"),
            ],
            [
              Txt("LVL 9"),
              Num("9%"),
              Num("18%"),
              Num("30%"),
              Num("28%"),
              Num("15%"),
            ],
            [
              Txt("LVL 10"),
              Num("2%"),
              Num("8%"),
              Num("25%"),
              Num("40%"),
              Num("25%"),
            ],
          ],
        ),
        TipList([
          "Approximate shop odds per slot. 1-costs peak at L5, 2-costs at L6, 3-costs at L7–L8, 4-costs at L9–L10, 5-costs at L9 (15%) rising to L10 (25%).",
        ]),
      ],
      wide: True,
    ),
    Section(
      id: "fund-06",
      index: "06",
      toc: "AUGMENTS",
      label: "AUGMENTS: ECON VS COMBAT",
      lede: "Augments arrive at 2-1, 3-2, and 4-2 across randomized Silver, Gold, and Prismatic tiers. Take combat when ahead, econ when behind.",
      blocks: [
        TipList([
          "Combat augment when: you are ahead, win streaking, or your board already spikes — multiply what works.",
          "Econ augment when: behind, loss streaking, or playing a reroll / Fast 9–10 comp that needs gold to hit.",
          "Item augments bridge gaps: components now, BiS later. Trait augments add combat power while unlocking breakpoints.",
          "2-1 sets your direction; 3-2 solves your current weakness or doubles down; 4-2 caps your weakest axis (damage, frontline, or econ).",
          "Set 19: Collab & econ/XP augments strongly decide whether you can reach Level 10 for 7-cost Producer Sona.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-07",
      index: "07",
      toc: "MAX CAP",
      label: "MAX CAP & BOARD SHAPE",
      lede: "Max cap is the strongest 8–10 units your archetype allows — not every random 5-cost in the shop.",
      blocks: [
        TipList([
          "Reroll max cap: 3★ your carry, 2★ the core, then add 4-cost frontline and 5-costs; drop low-value trait bots late.",
          "Fast 8/9 max cap: 2★ your 4-cost, chase 2★ 5-costs at L9 (15%/slot) or L10 (25%/slot) — chase only with 30g+ banked.",
          "Vertical: cap around the trait capstone (EDM Vi, K/DA Akali) plus best 5-costs sharing two traits.",
          "Balance: roughly 3+ frontline and 3–4 damage/utility units at L8. All damage dies to one wrap; all tanks stall out.",
          "At L9 drop your lowest-impact trait; at L10 play the 7-cost capstone plus your best 8 — board value beats trait count.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-08",
      index: "08",
      toc: "CONTEST",
      label: "CONTESTED LOBBIES & PIVOTS",
      lede: "Pools are small: 10 copies of each 4-cost, 9 of each 5-cost. Two players on the same carry starve each other.",
      blocks: [
        TipList([
          "Scout the lobby at 3-2 before committing. Never force a reroll comp that is contested — you will hit late and bleed HP.",
          "Contested on Fast 8: out-tempo them — roll a turn earlier on 4-1, or take an econ augment to hit the carry first.",
          "Fast 9 comps cannot be forced while contested: with 9 copies per 5-cost, two players cannot both 2★ the same carry.",
          "Pivot when: your carry is missing by 4-5, your items fit an uncontested 4-cost instead, or 2+ players contest your line.",
          "Late pivots are placement salvage: sell the holder and play the strongest 2★ board you hit — a 5th beats a forced 8th.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-09",
      index: "09",
      toc: "POSITIONING",
      label: "POSITIONING & BACKLINE ACCESS",
      lede: "Position last, every round. Most Stage 5+ fights are decided in the final 3 seconds before combat.",
      blocks: [
        TipList([
          "Scout the top two — and anyone who just beat you — before every Stage 5+ fight, and adjust each round.",
          "Wrap = free backline access. Against dashers and Slayers, corner your carry and anchor a tank on the wrap flank.",
          "Prevent backline access: field a 3-deep frontline, corner carries, and avoid clumping into AoE casters.",
          "Counter-position: align your main tank in front of their carry, and place your carry on the safer diagonal.",
          "If you cannot win the matchup, position to kill extra units and lose by the smallest margin — HP is placement.",
        ]),
      ],
      wide: False,
    ),
    Section(
      id: "fund-10",
      index: "10",
      toc: "ITEMS",
      label: "ITEM ECONOMY (CARRY · TANK · UTILITY)",
      lede: "Slam early and itemize the lobby. Fit Sunder/Shred and Anti-Heal every game so tanky frontlines cannot stall you out.",
      blocks: [
        TipList([
          "AD vs AP: AD carries (Infinity Edge / Last Whisper / Striker's Flail) chew through high-HP tanks; AP carries (Spear of Shojin / Jeweled Gauntlet / Nashor's) burst squishies.",
          "Armor Sunder (Last Whisper / Evenshroud) vs MR Shred (Ionic Spark / Void Staff): always match your carry's damage type by Stage 4.",
          "Anti-Heal (Sunfire Cape / Morellonomicon / Red Buff): mandatory every game into Warmog's, Spirit Visage, and omnivamp frontlines.",
          "Slam early: a completed flexible item (Spear of Shojin, Striker's Flail, Warmog's) on Stage 2 saves 15–25 HP over holding components.",
          "Holders: place carry items on a 2-cost tempo unit (Seraphine, Ezreal) early and transfer cleanly to your 4/5/7-cost carry on hit.",
          "Utility Holders: move Morellonomicon, Red Buff, Ionic Spark, or Evenshroud onto a secondary AoE spreader or tank once your main carry has 3 items.",
        ]),
      ],
      wide: True,
    ),
  ]
}
