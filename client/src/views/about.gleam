//// Public About page (`#/about`): what Hexglass is, what it does, and the
//// rules it keeps. Methodology and the feature comparison live on `#/trust`.

import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/mascot

pub const repo_url = "https://github.com/Corbin-tech/Hexglass-tft"

pub fn view(on_open_trust: msg) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-trust hg-about"),
      attribute.attribute("data-test-id", "about-page"),
    ],
    [
      html.div([attribute.class("hg-about-head")], [
        mascot.lumen_companion(mascot.LumenObservant),
        html.h2([attribute.class("hg-detail-title")], [
          html.text("ABOUT HEXGLASS"),
        ]),
      ]),
      card("WHAT IT IS", "about-what", [
        html.p([], [
          html.text(
            "Hexglass is a free, local-first Teamfight Tactics companion. It turns public match data into comp, item and augment stats, and helps you review your own games after they end.",
          ),
        ]),
      ]),
      card("WHAT YOU CAN DO", "about-features", [
        bullets([
          "Compare meta and off-meta comps by placement, sample size and patch.",
          "Browse augment tiers and log your own augment picks.",
          "Slice raw stats in the Explorer.",
          "Review past matches, follow the ladder and read TFT news.",
          "Build boards with friends and share comps with a study group.",
        ]),
      ]),
      card("HOW IT PLAYS FAIR", "about-rules", [
        bullets([
          "Never reads or hooks game memory.",
          "Post-game only: no live opponent scouting, no real-time pick advice.",
          "Data comes from Riot's public APIs. Your personal data stays on your computer.",
        ]),
        html.button(
          [
            attribute.class("hg-footer-link"),
            attribute.attribute("data-test-id", "about-open-trust"),
            event.on_click(on_open_trust),
          ],
          [html.text("Read the full method on the Trust page →")],
        ),
      ]),
      card("OPEN SOURCE", "about-source", [
        html.p([], [
          html.text("Hexglass is built in the open. Code, issues and docs: "),
          html.a(
            [
              attribute.href(repo_url),
              attribute.target("_blank"),
              attribute.rel("noopener noreferrer"),
            ],
            [html.text("github.com/Corbin-tech/Hexglass-tft")],
          ),
          html.text("."),
        ]),
        html.p([attribute.class("hg-muted")], [
          html.text(
            "Hexglass isn't endorsed by Riot Games. Teamfight Tactics is a trademark of Riot Games, Inc.",
          ),
        ]),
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
