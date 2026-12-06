import gleam/string
import gleeunit/should
import lustre/element
import ui/icons

/// An empty URL means "the image failed": the portrait shows the monogram
/// and does not request the image again.
pub fn failed_portrait_renders_monogram_not_image_test() {
  let html =
    icons.unit_portrait_with_fallback("Ahri", "", 4, Nil)
    |> element.to_string
  string.contains(html, "hg-unit-fallback") |> should.be_true
  string.contains(html, "<img") |> should.be_false
}
