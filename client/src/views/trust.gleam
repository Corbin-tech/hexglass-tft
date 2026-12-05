//// T-153: public trust page (`#/trust`): how Hexglass stays inside Riot's
//// rules, how its numbers are computed, and a factual, dated feature
//// comparison. Content source: the 2026-12-02 competitor research
//// (`docs/research/COMPETITOR_LANDSCAPE.md`, now in git history).

import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html

pub const comparison_as_of = "2026-12-02"

pub fn view() -> Element(msg) {
  html.section(
    [
      attribute.class("hg-trust"),
      attribute.attribute("data-test-id", "trust-page"),
    ],
    [
      html.h2([attribute.class("hg-detail-title")], [
        html.text("TRUST · COMPLIANCE, METHOD, COMPARISON"),
      ]),
      card("NO MEMORY READS, POST-GAME ONLY", "trust-compliance", [
        bullets([
          "Hexglass never reads, hooks or injects into the League client or game memory. A build check fails if memory APIs appear in the desktop code.",
          "Data comes from Riot's public APIs (account, league and match data) and, on the desktop, only the League client's own game-phase signal, to know when a game has ended.",
          "No live scouting and no real-time \"pick this now\" advice. During augment selection the overlay only logs your pick.",
          "Augment win rates are never built from public data. Augment stats come only from your own local log or an opt-in study group.",
          "Your personal data stays on this computer, served from 127.0.0.1. The Riot API key never reaches the browser.",
        ]),
        html.p([attribute.class("hg-muted")], [
          html.text(
            "Summary, not a quote, of Riot's developer policies: products may not show win rates for Legend augments, overlays may not track or predict opponents during play or reveal hidden information, no automated input, and Riot IDs replace summoner names. Since 6 October 2026 Riot blocks game-memory reads by unknown third-party apps. The source is the policy pages at developer.riotgames.com.",
          ),
        ]),
      ]),
      card("HOW THE NUMBERS WORK", "trust-method", [
        bullets([
          "AVG is the mean placement. ADJUSTED moves results from smaller samples toward the overall baseline, so a 3-game 1.00 does not outrank a 300-game 3.50.",
          "Rows with fewer than 50 games carry a LOW badge. Comps with fewer than 20 games cannot rank above B tier.",
          "Every stat cell shows its own sample size (n). A dash means there is no data, never a guess.",
          "Comp roles come from what each unit builds. Match-recap leaks are tagged RULE (exact) or HEURISTIC (an estimate).",
          "Planned: Wilson lower bounds and multiple-comparison flags for small samples (roadmap T-134).",
        ]),
      ]),
      card("FEATURE COMPARISON", "trust-comparison", [
        html.p([attribute.class("hg-muted")], [
          html.text(
            "As of "
            <> comparison_as_of
            <> " (Set 19 launch), from Hexglass's own research notes. Features change often; check each site.",
          ),
        ]),
        comparison_table(),
      ]),
    ],
  )
}

fn card(
  title: String,
  test_id: String,
  children: List(Element(msg)),
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", test_id),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [html.text(title)]),
      ]),
      ..children
    ],
  )
}

fn bullets(lines: List(String)) -> Element(msg) {
  html.ul(
    [attribute.class("hg-tips-list")],
    list.map(lines, fn(line) { html.li([], [html.text(line)]) }),
  )
}

const columns = [
  "Hexglass", "tactics.tools", "MetaTFT", "Mobalytics", "Blitz", "tftsense",
]

/// Rows from the research matrix. "Yes" / "No" / "Partial" plus a short
/// qualifier where the research notes one.
fn rows() -> List(#(String, List(String))) {
  [
    #("Explorer / raw stats", [
      "Yes", "Yes (best-in-class)", "Yes", "Yes", "Yes", "No",
    ]),
    #("Augment win rates", [
      "Own log / group only", "No (removed by Riot)", "No", "Partial",
      "Page exists", "No",
    ]),
    #("Post-game review", [
      "Yes (recap + leaks)", "Yes", "Yes", "Yes", "Partial",
      "Yes (leaks finder)",
    ]),
    #("Team builder", ["Collab builder", "Yes", "Yes", "Yes", "Yes", "Yes"]),
    #("In-game overlay", [
      "Logger + HUD", "No", "Yes", "Yes", "Yes", "Yes (screen reading)",
    ]),
    #("Live in-game advice", [
      "No (by design)", "No", "Yes", "Yes", "Yes", "Yes (full coach)",
    ]),
    #("Data source", [
      "Riot API + client game phase", "Riot API", "Riot API + client overlay",
      "Riot API + Overwolf", "Riot-approved app", "Screen reading, no memory",
    ]),
  ]
}

fn comparison_table() -> Element(msg) {
  html.div([attribute.class("hg-table-wrap")], [
    html.table([attribute.class("hg-table hg-trust-table")], [
      html.thead([], [
        html.tr([], [
          html.th([attribute.attribute("scope", "col")], [html.text("Feature")]),
          ..list.map(columns, fn(c) {
            html.th([attribute.attribute("scope", "col")], [html.text(c)])
          })
        ]),
      ]),
      html.tbody(
        [],
        list.map(rows(), fn(row) {
          let #(feature, cells) = row
          html.tr([], [
            html.th([attribute.attribute("scope", "row")], [html.text(feature)]),
            ..list.map(cells, fn(cell) { html.td([], [html.text(cell)]) })
          ])
        }),
      ),
    ]),
  ])
}
