import gleam/list
import gleam/string
import hexglass/domain.{type NewsItem, type NewsResponse}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html

/// Compact DPM.LOL-inspired TFT News & Patch Notes strip.
pub fn view(news: NewsResponse) -> Element(msg) {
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
        [attribute.class("hg-news-list")],
        list.map(news.items, view_item),
      ),
    ],
  )
}

/// Strictly allows only https:// URLs to prevent javascript:/data: XSS vectors.
pub fn safe_https_url(raw: String) -> String {
  let trimmed = string.trim(raw)
  case string.starts_with(string.lowercase(trimmed), "https://") {
    True -> trimmed
    False -> "#"
  }
}

fn view_item(item: NewsItem) -> Element(msg) {
  html.a(
    [
      attribute.class("hg-news-item"),
      attribute.href(safe_https_url(item.url)),
      attribute.target("_blank"),
      attribute.rel("noopener noreferrer"),
    ],
    [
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
    ],
  )
}
