import gleam/int
import gleam/list
import gleam/option.{type Option}
import hexglass/domain.{type CompGuide, type MetaComp, CompGuide, Flex}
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
    on_back: msg,
    on_open_in_explorer: fn(MetaComp) -> msg,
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
  )
}

pub fn view(cfg: DetailConfig(msg)) -> Element(msg) {
  let comp = cfg.comp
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
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "comp-detail-back-btn"),
              event.on_click(cfg.on_back),
            ],
            [html.text("<- BACK")],
          ),
          icons.tier_badge(comp.tier),
          html.span([attribute.class("hg-detail-title")], [
            html.text(comp.name),
          ]),
          html.span(
            [
              attribute.class("num hg-arch-badge"),
              attribute.attribute("data-test-id", "comp-detail-archetype"),
            ],
            [html.text(domain.comp_archetype_to_string(guide.archetype))],
          ),
          html.span([attribute.class("num hg-status-pill")], [
            html.text(guide.tempo_window),
          ]),
        ]),
        html.div([attribute.class("hg-comp-actions")], [
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "comp-detail-explore-btn"),
              event.on_click(cfg.on_open_in_explorer(comp)),
            ],
            [html.text("OPEN IN EXPLORER")],
          ),
        ]),
      ]),
      html.div([attribute.class("hg-detail-grid")], [
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("STARTING BOARD & EARLY GAME"),
            ]),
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
        ]),
        html.div([attribute.class("hg-detail-card")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("ITEM PRIORITY (CAROUSEL)"),
            ]),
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
          html.div([attribute.class("hg-detail-subhead")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("CARRY BIS ITEMS"),
            ]),
          ]),
          html.div(
            [attribute.class("hg-bis-list")],
            comp.units
              |> list.filter(fn(u) { u.bis_items != [] })
              |> list.flat_map(fn(u) {
                list.map(u.bis_items, fn(item) {
                  html.div([attribute.class("hg-bis-row")], [
                    html.div([attribute.class("hg-bis-name")], [
                      icons.item_icon(item.display_name, item.icon_path),
                      html.span([], [
                        html.text(u.display_name <> " · " <> item.display_name),
                      ]),
                    ]),
                    html.div([attribute.class("hg-bis-metrics")], [
                      html.span([attribute.class("num")], [
                        html.text(primitives.format_2dp(item.avg_place)),
                      ]),
                      primitives.delta_badge(item.delta),
                      html.span([attribute.class("num hg-muted")], [
                        html.text("n=" <> int.to_string(item.sample_size)),
                      ]),
                    ]),
                  ])
                })
              }),
          ),
        ]),
        html.div([attribute.class("hg-detail-card hg-detail-card--wide")], [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("HOW TO PLAY (STAGE-BY-STAGE TIPS)"),
            ]),
          ]),
          html.ul(
            [attribute.class("hg-tip-list")],
            list.map(guide.tips, fn(tip) {
              html.li([attribute.class("hg-tip-item")], [html.text(tip)])
            }),
          ),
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
      ]),
    ],
  )
}
