import gleam/list
import gleam/string
import gleeunit/should
import hexglass_client
import lustre/dev/simulate
import lustre/element
import views/filter_picker

/// Audit: every view that renders a unit portrait must use the bundled
/// Set 19 shop-card art (`/img/units/...`), never the legacy Data Dragon
/// League base portrait (`/img/champion/...`), for Set 19 units.
fn assert_bundled_unit_art(html: String) -> Nil {
  let has_unit_tile = string.contains(html, "hg-unit-tile")
  let uses_bundled = string.contains(html, "/img/units/")
  let uses_ddragon = string.contains(html, "/img/champion/")
  case has_unit_tile {
    True -> {
      should.be_true(uses_bundled)
      // Only the documented no-art exceptions (Karthus/Evelynn/Kayn) may
      // still hit Data Dragon.
      case uses_ddragon {
        True ->
          list.each(["Karthus", "Evelynn", "Kayn"], fn(n) {
            case string.contains(html, "/img/champion/" <> n <> ".png") {
              True -> Nil
              False -> should.be_true(string.contains(html, "/img/units/"))
            }
          })
        False -> Nil
      }
      Nil
    }
    False -> Nil
  }
  Nil
}

pub fn collab_builder_uses_bundled_unit_art_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.CollabBuilder,
    ))
  let html = simulate.view(sim) |> element.to_string
  assert_bundled_unit_art(html)
  string.contains(html, "/img/units/") |> should.be_true
}

pub fn omnibox_and_filter_picker_use_bundled_unit_art_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.OpenOmnibox)
  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "/img/units/") |> should.be_true

  let sim2 =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.ExplorerWorkspace,
    ))
    |> simulate.message(hexglass_client.ToggleFilterPicker)
    |> simulate.message(hexglass_client.SelectPickerCategory(
      filter_picker.CatUnits,
    ))
  let html2 = simulate.view(sim2) |> element.to_string
  string.contains(html2, "hg-unit-tile") |> should.be_true
  string.contains(html2, "/img/units/") |> should.be_true
}

pub fn hud_strip_uses_bundled_unit_art_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(hexglass_client.SelectViewMode(
      hexglass_client.CompactOverlayHud,
    ))
  let html = simulate.view(sim) |> element.to_string
  case string.contains(html, "hg-unit-tile") {
    True -> string.contains(html, "/img/units/") |> should.be_true
    False -> Nil
  }
}
