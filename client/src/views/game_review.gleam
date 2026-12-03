import gleam/int
import gleam/list
import hexglass/domain.{type MatchHistoryEntry}
import hexglass/game_review.{
  type ReviewFinding, VerdictBad, VerdictGood, VerdictWarn,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons

pub type GameReviewConfig(msg) {
  GameReviewConfig(
    entry: MatchHistoryEntry,
    on_back: msg,
    on_explore_unit: fn(String) -> msg,
  )
}

pub fn view(cfg: GameReviewConfig(msg)) -> Element(msg) {
  let report = game_review.review_match(cfg.entry)
  let place_cls = case cfg.entry.placement {
    1 -> "num hg-place-badge hg-place-badge--win"
    p if p <= 4 -> "num hg-place-badge hg-place-badge--top4"
    _ -> "num hg-place-badge hg-place-badge--bot4"
  }

  html.section(
    [
      attribute.class("hg-detail-wrap"),
      attribute.attribute("data-test-id", "game-review-view"),
    ],
    [
      html.div([attribute.class("hg-detail-topbar")], [
        html.div([attribute.class("hg-scope-group")], [
          html.button(
            [
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "game-review-back-btn"),
              event.on_click(cfg.on_back),
            ],
            [html.text("<- BACK TO PROFILE")],
          ),
          html.span([attribute.class(place_cls)], [
            html.text("#" <> int.to_string(cfg.entry.placement)),
          ]),
          html.h2([attribute.class("hg-detail-title")], [
            html.text("MATCH REVIEW · PATCH " <> cfg.entry.patch),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text(cfg.entry.match_id),
          ]),
        ]),
        html.div([attribute.class("hg-scope-group")], [
          icons.grade_crest(report.econ_grade),
          html.span([attribute.class("num hg-arch-badge")], [
            html.text("LVL " <> int.to_string(report.estimated_level)),
          ]),
          html.span([attribute.class("num hg-arch-badge")], [
            html.text(int.to_string(report.board_gold_value) <> "G BOARD"),
          ]),
        ]),
      ]),
      html.div([attribute.class("hg-detail-grid")], [
        html.div([attribute.class("hg-detail-card hg-detail-card--wide")], [
          html.h3([attribute.class("num hg-section-label")], [
            html.text("FINAL BOARD SNAPSHOT (CLICK ANY UNIT TO EXPLORE)"),
          ]),
          html.div(
            [attribute.class("hg-comp-units")],
            list.map(cfg.entry.units, fn(u) {
              html.button(
                [
                  attribute.class("hg-intel-partner-btn"),
                  event.on_click(cfg.on_explore_unit(u.unit_id)),
                ],
                [
                  icons.unit_portrait(u.name, "", u.cost, u.star_level),
                  case u.items {
                    [] -> element.none()
                    items ->
                      icons.bis_item_strip(
                        list.map(items, fn(it) { #(it, "") }),
                      )
                  },
                ],
              )
            }),
          ),
          html.div(
            [attribute.class("hg-comp-traits")],
            list.map(cfg.entry.traits, fn(t) {
              icons.trait_badge(t.name, "", t.tier_level)
            }),
          ),
        ]),
        html.div(
          [
            attribute.class("hg-detail-card hg-detail-card--wide"),
            attribute.attribute("data-test-id", "game-review-findings"),
          ],
          [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("ECONOMY, ITEMIZATION & TEMPO AUDIT"),
            ]),
            html.div(
              [attribute.class("hg-axis-list")],
              list.map(report.findings, view_finding),
            ),
          ],
        ),
        html.div(
          [
            attribute.class("hg-detail-card"),
            attribute.attribute("data-test-id", "game-review-pivots"),
          ],
          [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("CONTESTED CARRY & PIVOT OPTIONS"),
            ]),
            html.p([attribute.class("hg-fund-lede")], [
              html.text(report.contested_summary),
            ]),
            html.ul(
              [attribute.class("hg-tips-list")],
              list.map(report.pivot_options, fn(opt) {
                html.li([], [html.text(opt)])
              }),
            ),
          ],
        ),
        html.div(
          [
            attribute.class("hg-detail-card"),
            attribute.attribute("data-test-id", "game-review-maxcap"),
          ],
          [
            html.h3([attribute.class("num hg-section-label")], [
              html.text("BOARD-STRENGTH & MAX-CAP AUDIT"),
            ]),
            html.ul(
              [attribute.class("hg-tips-list")],
              list.map(report.max_cap_notes, fn(n) {
                html.li([], [html.text(n)])
              }),
            ),
            html.h3([attribute.class("num hg-section-label")], [
              html.text("ITEM HOLDER AUDIT"),
            ]),
            case report.item_audit_warnings {
              [] ->
                html.span([attribute.class("hg-muted")], [
                  html.text(
                    "Clean itemization — no un-transferred <= 2-cost holders and both Shred & Anti-Heal covered.",
                  ),
                ])
              warnings ->
                html.ul(
                  [attribute.class("hg-tips-list")],
                  list.map(warnings, fn(w) { html.li([], [html.text(w)]) }),
                )
            },
          ],
        ),
      ]),
    ],
  )
}

fn view_finding(f: ReviewFinding) -> Element(msg) {
  // Dedicated verdict pill (token-only CSS), not borrowed tab/badge classes.
  let tone_cls = case f.tone {
    VerdictGood -> "num hg-verdict-pill hg-verdict-pill--good"
    VerdictWarn -> "num hg-verdict-pill hg-verdict-pill--warn"
    VerdictBad -> "num hg-verdict-pill hg-verdict-pill--bad"
  }
  html.div([attribute.class("hg-review-finding")], [
    html.div([attribute.class("hg-axis-head")], [
      html.span([attribute.class(tone_cls)], [html.text(f.category)]),
      html.span([attribute.class("hg-comp-name")], [html.text(f.title)]),
    ]),
    html.span([attribute.class("hg-muted")], [html.text(f.detail)]),
  ])
}
