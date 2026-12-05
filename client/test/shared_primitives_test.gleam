import gleam/string
import hexglass/domain
import lustre/element
import lustre/element/html
import ui/primitives

pub fn dialog_shell_sets_role_modality_and_name_test() {
  let html =
    primitives.dialog("Augment logger", "hg-modal--wide", [html.text("body")])
    |> element.to_string
  assert string.contains(html, "class=\"hg-modal hg-modal--wide\"")
  assert string.contains(html, "role=\"dialog\"")
  assert string.contains(html, "aria-modal=\"true\"")
  assert string.contains(html, "aria-label=\"Augment logger\"")
}

pub fn dialog_shell_without_modifier_has_base_class_test() {
  let html = primitives.dialog("Search", "", []) |> element.to_string
  assert string.contains(html, "class=\"hg-modal\"")
}

pub fn game_mode_chips_render_as_segmented_control_test() {
  let html =
    primitives.game_mode_chips(domain.AllModes, fn(_) { Nil })
    |> element.to_string
  assert string.contains(html, "hg-scope-group hg-segmented")
  assert string.contains(html, "aria-pressed=\"true\"")
}
