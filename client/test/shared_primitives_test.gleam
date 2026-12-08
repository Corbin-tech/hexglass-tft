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

pub fn choice_button_announces_selection_and_test_id_test() {
  let on =
    primitives.choice_button("RANKED", True, "queue-ranked", Nil)
    |> element.to_string
  assert string.contains(on, "class=\"hg-tab hg-tab--active\"")
  assert string.contains(on, "aria-pressed=\"true\"")
  assert string.contains(on, "data-test-id=\"queue-ranked\"")
  let off = primitives.choice_button("ALL", False, "", Nil) |> element.to_string
  assert string.contains(off, "aria-pressed=\"false\"")
  assert !string.contains(off, "data-test-id")
}

pub fn action_button_maps_tone_to_class_without_pressed_state_test() {
  let danger =
    primitives.action_button("CLEAR", primitives.DangerAction, "clear", Nil)
    |> element.to_string
  assert string.contains(danger, "class=\"hg-tab hg-tab--danger\"")
  assert string.contains(danger, "type=\"button\"")
  assert !string.contains(danger, "aria-pressed")
  let primary =
    primitives.action_button("GUIDE", primitives.PrimaryAction, "", Nil)
    |> element.to_string
  assert string.contains(primary, "class=\"hg-tab hg-tab--primary\"")
}

pub fn text_field_sets_name_value_and_modifier_test() {
  let html =
    primitives.text_field(
      primitives.TextField(
        label: "Riot ID",
        test_id: "riot-id",
        placeholder: "GameName#TAG",
        value: "Hex#NA1",
        on_input: fn(_) { Nil },
      ),
      "hg-profile-id-input",
    )
    |> element.to_string
  assert string.contains(html, "class=\"hg-cmd-input hg-profile-id-input\"")
  assert string.contains(html, "aria-label=\"Riot ID\"")
  assert string.contains(html, "data-test-id=\"riot-id\"")
  assert string.contains(html, "placeholder=\"GameName#TAG\"")
}
