import lustre/attribute
import lustre/element.{type Element}
import lustre/element/svg

/// Character poses for Lumen — Hexglass's geometric Prism Owl mascot.
pub type LumenPose {
  LumenObservant
  LumenCrowned
  LumenSleeping
  LumenFocused
}

/// Compact 20x20 geometric Lumen owl-prism mark for the topbar wordmark lockup.
pub fn lumen_mark() -> Element(msg) {
  svg.svg(
    [
      attribute.class("hg-lumen-mark"),
      attribute.attribute("viewBox", "0 0 24 24"),
      attribute.attribute("aria-hidden", "true"),
      attribute.attribute("data-test-id", "lumen-wordmark"),
    ],
    [
      // Faceted hexagonal owl silhouette with ear tufts
      svg.polygon([
        attribute.class("hg-lumen-body"),
        attribute.attribute("points", "4,5 8,8 16,8 20,5 20,16 12,22 4,16"),
      ]),
      // Left eye (calm slate pupil)
      svg.circle([
        attribute.class("hg-lumen-eye"),
        attribute.attribute("cx", "9"),
        attribute.attribute("cy", "13"),
        attribute.attribute("r", "1.6"),
      ]),
      // Right eye (signature champagne-brass hexagonal monocle lens)
      svg.polygon([
        attribute.class("hg-lumen-lens"),
        attribute.attribute(
          "points",
          "15,10.2 17.5,11.6 17.5,14.4 15,15.8 12.5,14.4 12.5,11.6",
        ),
      ]),
      svg.circle([
        attribute.class("hg-lumen-glint"),
        attribute.attribute("cx", "15"),
        attribute.attribute("cy", "13"),
        attribute.attribute("r", "1.0"),
      ]),
      // Sharp geometric beak
      svg.polygon([
        attribute.class("hg-lumen-beak"),
        attribute.attribute("points", "11,15.5 13,15.5 12,18"),
      ]),
    ],
  )
}

/// Expressive 40x40 Lumen Prism Owl companion for Omnibox, HUD, and empty states.
pub fn lumen_companion(pose: LumenPose) -> Element(msg) {
  let pose_name = case pose {
    LumenObservant -> "observant"
    LumenCrowned -> "crowned"
    LumenSleeping -> "sleeping"
    LumenFocused -> "focused"
  }

  let crown = case pose {
    LumenCrowned ->
      svg.polygon([
        attribute.class("hg-lumen-lens"),
        attribute.attribute("points", "12,9 15,4 18,8 21,4 24,9"),
      ])
    _ -> element.none()
  }

  let eyes = case pose {
    LumenSleeping ->
      element.fragment([
        svg.line([
          attribute.class("hg-lumen-shutter"),
          attribute.attribute("x1", "11"),
          attribute.attribute("y1", "19"),
          attribute.attribute("x2", "15.5"),
          attribute.attribute("y2", "19"),
        ]),
        svg.line([
          attribute.class("hg-lumen-shutter"),
          attribute.attribute("x1", "20.5"),
          attribute.attribute("y1", "19"),
          attribute.attribute("x2", "25"),
          attribute.attribute("y2", "19"),
        ]),
      ])
    LumenFocused ->
      element.fragment([
        svg.rect([
          attribute.class("hg-lumen-eye"),
          attribute.attribute("x", "11.5"),
          attribute.attribute("y", "18"),
          attribute.attribute("width", "4"),
          attribute.attribute("height", "2"),
        ]),
        svg.polygon([
          attribute.class("hg-lumen-lens"),
          attribute.attribute(
            "points",
            "22.5,15.5 26,17.5 26,21 22.5,23 19,21 19,17.5",
          ),
        ]),
        svg.rect([
          attribute.class("hg-lumen-glint"),
          attribute.attribute("x", "21"),
          attribute.attribute("y", "18.5"),
          attribute.attribute("width", "3"),
          attribute.attribute("height", "1.4"),
        ]),
      ])
    _ ->
      element.fragment([
        svg.circle([
          attribute.class("hg-lumen-eye"),
          attribute.attribute("cx", "13.5"),
          attribute.attribute("cy", "19"),
          attribute.attribute("r", "2.1"),
        ]),
        svg.polygon([
          attribute.class("hg-lumen-lens"),
          attribute.attribute(
            "points",
            "22.5,15.2 26,17.2 26,21.2 22.5,23.2 19,21.2 19,17.2",
          ),
        ]),
        svg.circle([
          attribute.class("hg-lumen-glint"),
          attribute.attribute("cx", "22.5"),
          attribute.attribute("cy", "19.2"),
          attribute.attribute("r", "1.3"),
        ]),
      ])
  }

  svg.svg(
    [
      attribute.class("hg-lumen-companion hg-lumen-companion--" <> pose_name),
      attribute.attribute("viewBox", "0 0 36 36"),
      attribute.attribute("role", "img"),
      attribute.attribute(
        "aria-label",
        "Lumen the Prism Owl (" <> pose_name <> ")",
      ),
      attribute.attribute("data-test-id", "lumen-pose-" <> pose_name),
    ],
    [
      crown,
      // Outer owl body + geometric wings
      svg.polygon([
        attribute.class("hg-lumen-body"),
        attribute.attribute("points", "7,9 13,13 23,13 29,9 30,24 18,33 6,24"),
      ]),
      // Subtle geometric chest prism
      svg.polygon([
        attribute.class("hg-lumen-facet"),
        attribute.attribute("points", "18,23 23,27 18,31 13,27"),
      ]),
      eyes,
      // Beak
      svg.polygon([
        attribute.class("hg-lumen-beak"),
        attribute.attribute("points", "16.5,21.5 19.5,21.5 18,24.5"),
      ]),
    ],
  )
}
