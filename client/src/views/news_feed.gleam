import gleam/list
import gleam/string
import hexglass/domain.{type NewsItem, type NewsResponse}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import ui/mascot
import ui/primitives

/// Compact DPM.LOL-inspired TFT News & Patch Notes strip.
pub fn view(news: NewsResponse, loading: Bool, fetched: Bool) -> Element(msg) {
  let refreshing = loading && fetched
  html.aside(
    [
      attribute.class("hg-news-panel"),
      attribute.attribute("data-test-id", "tft-news-feed"),
    ],
    [
      html.div([attribute.class("hg-sidebar-header")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("RECENT TFT NEWS & PATCHES"),
        ]),
        case refreshing {
          True -> primitives.refresh_indicator()
          False -> element.none()
        },
        html.span(
          [
            attribute.class("num hg-badge-live"),
            attribute.attribute("data-test-id", "news-as-of"),
          ],
          [
            html.text(case news.as_of {
              "" -> "CURATED"
              date -> "CURATED · AS OF " <> date
            }),
          ],
        ),
      ]),
      html.div(
        [
          attribute.classes([
            #("hg-news-list", True),
            #("hg-refreshing", refreshing),
          ]),
          attribute.aria_busy(loading),
        ],
        case news.items {
          // T-148: Lumen loading state, like every other route.
          [] if loading && !fetched -> [
            primitives.lumen_empty_state(
              mascot.LumenFocused,
              "FETCHING TFT NEWS",
              "Loading the curated news and patch feed...",
            ),
          ]
          [] -> [
            primitives.lumen_empty_state(
              mascot.LumenSleeping,
              "NO NEWS YET",
              "There are no articles in this update. Check back after the next sync.",
            ),
          ]
          items -> list.map(items, view_item)
        },
      ),
    ],
  )
}

/// Strictly allows only https:// URLs; anything else returns "" so the
/// item renders as non-link text (never a dead `href="#"`).
pub fn safe_https_url(raw: String) -> String {
  let trimmed = string.trim(raw)
  case string.starts_with(string.lowercase(trimmed), "https://") {
    True -> trimmed
    False -> ""
  }
}

/// Only https:// URLs become links; anything else renders as plain text
/// with a short withheld-source note (never a dead `href="#"`).
fn view_item(item: NewsItem) -> Element(msg) {
  let meta = [
    html.div([attribute.class("hg-news-meta")], [
      html.span([attribute.class("num hg-news-cat")], [
        html.text(item.category),
      ]),
      html.span([attribute.class("num hg-muted")], [
        html.text(item.date_label),
      ]),
    ]),
    html.div([attribute.class("hg-news-title")], [html.text(item.title)]),
    html.div([attribute.class("hg-cond-note")], [html.text(item.summary)]),
  ]
  case safe_https_url(item.url) {
    "" ->
      html.article(
        [
          attribute.class("hg-news-item hg-news-item--unlinked"),
          attribute.attribute("data-test-id", "news-item-unlinked-" <> item.id),
        ],
        list.append(meta, [
          html.div([attribute.class("hg-cond-note")], [
            html.text("Source withheld — only https:// links are rendered."),
          ]),
        ]),
      )
    url ->
      html.a(
        [
          attribute.class("hg-news-item"),
          attribute.href(url),
          attribute.target("_blank"),
          attribute.rel("noopener noreferrer"),
        ],
        meta,
      )
  }
}
