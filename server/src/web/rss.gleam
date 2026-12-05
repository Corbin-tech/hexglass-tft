//// RSS 2.0 feed for the curated news list — the app's only editorial
//// content. Deploy-mode feature: feed readers fetch `/rss.xml`, which the
//// origin guard already admits (readers send no Origin header and the
//// route is a read-only GET). Each item carries a machine-readable
//// RFC 822 `<pubDate>` rendered from its ISO publication date; the feed
//// orders as authored.

import gleam/int
import gleam/list
import gleam/string
import gleam/string_tree.{type StringTree}
import hexglass/domain.{type NewsItem}
import ingest/news_feed

pub fn build(base_url: String) -> StringTree {
  let news = news_feed.latest_news()
  let channel_link = escape(base_url <> "/")
  let parts = [
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<rss version=\"2.0\">\n<channel>\n",
    "<title>Hexglass TFT News</title>\n",
    "<link>",
    channel_link,
    "</link>\n",
    "<description>Curated Teamfight Tactics Set 19 patch notes, tournaments and esports links from Hexglass.</description>\n",
    "<lastBuildDate>",
    rfc822_date(news_feed.as_of),
    "</lastBuildDate>\n",
    ..list.map(news.items, item_xml)
  ]
  string_tree.from_strings(list.append(parts, ["</channel>\n</rss>\n"]))
}

fn item_xml(item: NewsItem) -> String {
  let link = escape(item.url)
  "<item>\n<title>"
  <> escape(item.title)
  <> "</title>\n<link>"
  <> link
  <> "</link>\n<pubDate>"
  <> rfc822_date(item.pub_date)
  <> "</pubDate>\n<guid isPermaLink=\"true\">"
  <> link
  <> "</guid>\n<category>"
  <> escape(item.category)
  <> "</category>\n<description>"
  <> escape(item.date_label <> " — " <> item.summary)
  <> "</description>\n</item>\n"
}

/// XML entity escaping. `&` must be replaced first or the introduced
/// entities would be double-escaped.
pub fn escape(raw: String) -> String {
  raw
  |> string.replace("&", "&amp;")
  |> string.replace("<", "&lt;")
  |> string.replace(">", "&gt;")
  |> string.replace("\"", "&quot;")
  |> string.replace("'", "&apos;")
}

/// Renders an ISO `YYYY-MM-DD` date as RFC 822 (`Thu, 03 Dec 2026 00:00:00
/// GMT`), the format RSS 2.0 expects. Weekday via Sakamoto's algorithm.
/// Total on malformed inputs (falls back to the Unix epoch instead of crashing).
pub fn rfc822_date(iso_date: String) -> String {
  case string.split(iso_date, "-") {
    [year, month, day] ->
      case int.parse(year), int.parse(month), int.parse(day) {
        Ok(y), Ok(m), Ok(d) if m >= 1 && m <= 12 && d >= 1 && d <= 31 ->
          weekday_name(y, m, d)
          <> ", "
          <> two_digits(d)
          <> " "
          <> month_name(m)
          <> " "
          <> int.to_string(y)
          <> " 00:00:00 GMT"
        _, _, _ -> "Thu, 01 Jan 1970 00:00:00 GMT"
      }
    _ -> "Thu, 01 Jan 1970 00:00:00 GMT"
  }
}

/// RFC 822 requires a two-digit day (`03`, not `3`).
fn two_digits(n: Int) -> String {
  case n < 10 {
    True -> "0" <> int.to_string(n)
    False -> int.to_string(n)
  }
}

fn weekday_name(y: Int, m: Int, d: Int) -> String {
  let shifted = case m < 3 {
    True -> y - 1
    False -> y
  }
  let n =
    shifted
    + trunc_div(shifted, 4)
    - trunc_div(shifted, 100)
    + trunc_div(shifted, 400)
    + march_offset(m)
    + d
  let index = trunc_mod(n, 7)
  case index {
    0 -> "Sun"
    1 -> "Mon"
    2 -> "Tue"
    3 -> "Wed"
    4 -> "Thu"
    5 -> "Fri"
    _ -> "Sat"
  }
}

/// Sakamoto's month offsets (Jan..Dec).
fn march_offset(m: Int) -> Int {
  case m {
    1 -> 0
    2 -> 3
    3 -> 2
    4 -> 5
    5 -> 0
    6 -> 3
    7 -> 5
    8 -> 1
    9 -> 4
    10 -> 6
    11 -> 2
    _ -> 4
  }
}

fn trunc_div(a: Int, b: Int) -> Int {
  case int.divide(a, b) {
    Ok(quotient) -> quotient
    Error(Nil) -> 0
  }
}

fn trunc_mod(a: Int, b: Int) -> Int {
  case int.modulo(a, b) {
    Ok(remainder) -> remainder
    Error(Nil) -> 0
  }
}

fn month_name(m: Int) -> String {
  case m {
    1 -> "Jan"
    2 -> "Feb"
    3 -> "Mar"
    4 -> "Apr"
    5 -> "May"
    6 -> "Jun"
    7 -> "Jul"
    8 -> "Aug"
    9 -> "Sep"
    10 -> "Oct"
    11 -> "Nov"
    _ -> "Dec"
  }
}
