import lustre/attribute
import lustre/element.{type Element}
import lustre/element/svg

/// Hexglass custom 24x24 geometric 1.5px-stroke hex-chamfered icon set (T-036).
pub type Glyph {
  GlyphHome
  GlyphComps
  GlyphOffMeta
  GlyphCollab
  GlyphLadder
  GlyphProfile
  GlyphStudy
  GlyphExplorer
  GlyphNews
  GlyphFundamentals
  GlyphSearch
  GlyphTheme
  GlyphHud
  GlyphRankCrest
  GlyphEcon
  GlyphItems
  GlyphFlex
  GlyphExec
  GlyphConsistency
  GlyphTempo
}

pub fn icon(glyph: Glyph) -> Element(msg) {
  let #(name, shapes) = case glyph {
    GlyphHome -> #("home", [
      svg.polygon([
        attribute.attribute(
          "points",
          "12,3 20,10 20,20 15,20 15,14 9,14 9,20 4,20 4,10",
        ),
      ]),
    ])
    GlyphComps -> #("comps", [
      svg.polygon([
        attribute.attribute("points", "12,3 20,7.5 20,16.5 12,21 4,16.5 4,7.5"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "3"),
        attribute.attribute("x2", "12"),
        attribute.attribute("y2", "21"),
      ]),
      svg.line([
        attribute.attribute("x1", "4"),
        attribute.attribute("y1", "12"),
        attribute.attribute("x2", "20"),
        attribute.attribute("y2", "12"),
      ]),
    ])
    GlyphOffMeta -> #("off-meta", [
      svg.polygon([
        attribute.attribute("points", "12,3 21,19 3,19"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "3"),
        attribute.attribute("x2", "16"),
        attribute.attribute("y2", "19"),
      ]),
    ])
    GlyphCollab -> #("collab", [
      svg.polygon([
        attribute.attribute("points", "8,5 13,8 13,14 8,17 3,14 3,8"),
      ]),
      svg.polygon([
        attribute.attribute("points", "16,7 21,10 21,16 16,19 11,16 11,10"),
      ]),
    ])
    GlyphLadder -> #("ladder", [
      svg.polygon([
        attribute.attribute("points", "4,18 6,7 12,12 18,7 20,18"),
      ]),
      svg.line([
        attribute.attribute("x1", "4"),
        attribute.attribute("y1", "21"),
        attribute.attribute("x2", "20"),
        attribute.attribute("y2", "21"),
      ]),
    ])
    GlyphProfile -> #("profile", [
      svg.polygon([
        attribute.attribute("points", "12,4 16,6.5 16,11.5 12,14 8,11.5 8,6.5"),
      ]),
      svg.polyline([
        attribute.attribute("points", "4,20 7,16 17,16 20,20"),
      ]),
    ])
    GlyphStudy -> #("study", [
      svg.polygon([
        attribute.attribute("points", "5,4 19,4 19,20 5,20"),
      ]),
      svg.line([
        attribute.attribute("x1", "9"),
        attribute.attribute("y1", "9"),
        attribute.attribute("x2", "15"),
        attribute.attribute("y2", "9"),
      ]),
      svg.line([
        attribute.attribute("x1", "9"),
        attribute.attribute("y1", "14"),
        attribute.attribute("x2", "15"),
        attribute.attribute("y2", "14"),
      ]),
    ])
    GlyphExplorer -> #("explorer", [
      svg.polygon([
        attribute.attribute("points", "4,5 20,5 14,12 14,19 10,17 10,12"),
      ]),
    ])
    GlyphFundamentals -> #("fundamentals", [
      svg.polygon([
        attribute.attribute("points", "12,3 20,7.5 20,16.5 12,21 4,16.5 4,7.5"),
      ]),
      svg.polyline([
        attribute.attribute("points", "7,15 10,11 13,13.5 17,8"),
      ]),
      svg.polygon([
        attribute.class("hg-glyph-fill"),
        attribute.attribute("points", "17,6.5 18.5,8 17,9.5 15.5,8"),
      ]),
    ])
    GlyphSearch -> #("search", [
      svg.polygon([
        attribute.attribute(
          "points",
          "10.5,4 16,7 16,13.5 10.5,16.5 5,13.5 5,7",
        ),
      ]),
      svg.line([
        attribute.attribute("x1", "15"),
        attribute.attribute("y1", "15"),
        attribute.attribute("x2", "20"),
        attribute.attribute("y2", "20"),
      ]),
    ])
    GlyphTheme -> #("theme", [
      svg.polygon([
        attribute.attribute("points", "12,3 20,8 20,16 12,21 4,16 4,8"),
      ]),
      svg.polygon([
        attribute.class("hg-glyph-fill"),
        attribute.attribute("points", "12,3 20,8 20,16 12,21"),
      ]),
    ])
    GlyphHud -> #("hud", [
      svg.rect([
        attribute.attribute("x", "3"),
        attribute.attribute("y", "4"),
        attribute.attribute("width", "18"),
        attribute.attribute("height", "16"),
      ]),
      svg.rect([
        attribute.class("hg-glyph-fill"),
        attribute.attribute("x", "13"),
        attribute.attribute("y", "7"),
        attribute.attribute("width", "5"),
        attribute.attribute("height", "10"),
      ]),
    ])
    GlyphNews -> #("news", [
      svg.polygon([
        attribute.attribute("points", "4,4 20,4 20,18 16,20 4,20"),
      ]),
      svg.line([
        attribute.attribute("x1", "8"),
        attribute.attribute("y1", "9"),
        attribute.attribute("x2", "16"),
        attribute.attribute("y2", "9"),
      ]),
      svg.line([
        attribute.attribute("x1", "8"),
        attribute.attribute("y1", "13"),
        attribute.attribute("x2", "16"),
        attribute.attribute("y2", "13"),
      ]),
      svg.line([
        attribute.attribute("x1", "8"),
        attribute.attribute("y1", "17"),
        attribute.attribute("x2", "13"),
        attribute.attribute("y2", "17"),
      ]),
    ])
    GlyphRankCrest -> #("rank-crest", [
      svg.polygon([
        attribute.attribute("points", "12,2 21,6 19,16 12,22 5,16 3,6"),
      ]),
      svg.polygon([
        attribute.class("hg-glyph-fill"),
        attribute.attribute("points", "12,6 16,10 12,17 8,10"),
      ]),
    ])
    GlyphEcon -> #("econ", [
      svg.polygon([
        attribute.attribute("points", "12,3 20,7.5 20,16.5 12,21 4,16.5 4,7.5"),
      ]),
      svg.polygon([
        attribute.class("hg-glyph-fill"),
        attribute.attribute("points", "12,8 15,12 12,16 9,12"),
      ]),
    ])
    GlyphItems -> #("items", [
      svg.polygon([
        attribute.attribute("points", "15,3 21,9 10,20 4,20 4,14"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "6"),
        attribute.attribute("x2", "18"),
        attribute.attribute("y2", "12"),
      ]),
    ])
    GlyphFlex -> #("flex", [
      svg.polyline([
        attribute.attribute("points", "4,7 12,12 20,7"),
      ]),
      svg.polyline([
        attribute.attribute("points", "4,17 12,12 20,17"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "3"),
        attribute.attribute("x2", "12"),
        attribute.attribute("y2", "21"),
      ]),
    ])
    GlyphExec -> #("exec", [
      svg.polygon([
        attribute.attribute("points", "12,4 19,8 19,16 12,20 5,16 5,8"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "2"),
        attribute.attribute("x2", "12"),
        attribute.attribute("y2", "7"),
      ]),
      svg.line([
        attribute.attribute("x1", "12"),
        attribute.attribute("y1", "17"),
        attribute.attribute("x2", "12"),
        attribute.attribute("y2", "22"),
      ]),
    ])
    GlyphConsistency -> #("consistency", [
      svg.polygon([
        attribute.attribute("points", "12,3 20,6 19,15 12,21 5,15 4,6"),
      ]),
      svg.polyline([
        attribute.attribute("points", "8.5,12 11,14.5 16,9.5"),
      ]),
    ])
    GlyphTempo -> #("tempo", [
      svg.polygon([
        attribute.attribute("points", "13,2 5,13 11,13 10,22 19,10 13,10"),
      ]),
    ])
  }

  svg.svg(
    [
      attribute.class("hg-glyph hg-glyph--" <> name),
      attribute.attribute("viewBox", "0 0 24 24"),
      attribute.attribute("aria-hidden", "true"),
      attribute.attribute("data-glyph", name),
    ],
    shapes,
  )
}
