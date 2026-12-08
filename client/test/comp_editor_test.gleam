//// Comp editor rules: board edits, carry/core defaults, save gating.

import app/comp_editor.{Champion} as editor
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/community

fn champions() {
  [
    Champion("TFT19_Ahri", "Ahri", 4, ["Jazz", "Mage"]),
    Champion("TFT19_Sona", "Sona", 2, ["Jazz"]),
    Champion("TFT19_Zed", "Zed", 5, ["Mage"]),
  ]
}

fn run(state, msgs) {
  list.fold(msgs, state, fn(s, m) { editor.update(s, m, champions()).0 })
}

fn start() {
  run(editor.init(19, "19.1"), [editor.StartNew])
}

pub fn first_champion_becomes_carry_and_core_test() {
  let s = run(start(), [editor.AddChampion("TFT19_Ahri")])
  s.draft.primary_carry_id |> should.equal("TFT19_Ahri")
  s.draft.core_unit_ids |> should.equal(["TFT19_Ahri"])
  s.selected |> should.equal(Some("TFT19_Ahri"))
  s.dirty |> should.be_true
}

pub fn removing_the_carry_clears_carry_and_core_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.AddChampion("TFT19_Sona"),
      editor.RemoveChampion("TFT19_Ahri"),
    ])
  s.draft.primary_carry_id |> should.equal("")
  s.draft.core_unit_ids |> should.equal([])
  editor.problems(s, champions())
  |> list.contains(community.NoCarry)
  |> should.be_true
}

pub fn a_champion_holds_at_most_three_items_and_is_added_once_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.AddChampion("TFT19_Ahri"),
      editor.AddItem("TFT19_Ahri", "a"),
      editor.AddItem("TFT19_Ahri", "a"),
      editor.AddItem("TFT19_Ahri", "b"),
      editor.AddItem("TFT19_Ahri", "c"),
      editor.RemoveItem("TFT19_Ahri", "a"),
    ])
  list.length(s.draft.units) |> should.equal(1)
  let assert [unit] = s.draft.units
  unit.item_ids |> should.equal(["a", "b"])
}

pub fn traits_come_from_the_board_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.AddChampion("TFT19_Sona"),
      editor.AddChampion("TFT19_Zed"),
    ])
  let draft = editor.current_draft(s, champions())
  draft.traits |> should.equal([#("Jazz", 2), #("Mage", 2)])
  draft.primary_trait_id |> should.equal("Jazz")
}

pub fn save_is_blocked_until_the_draft_is_valid_test() {
  let s = run(start(), [editor.AddChampion("TFT19_Ahri")])
  let #(blocked, action) = editor.update(s, editor.Save, champions())
  action |> should.equal(editor.NoAction)
  blocked.show_problems |> should.be_true

  let named = run(s, [editor.NameChanged("Jazz Ahri")])
  let #(saving, action) = editor.update(named, editor.Save, champions())
  saving.saving |> should.be_true
  let assert editor.SaveComp(draft, None) = action
  draft.name |> should.equal("Jazz Ahri")
  // A second click while saving does nothing.
  editor.update(saving, editor.Save, champions()).1
  |> should.equal(editor.NoAction)
}

pub fn guide_text_is_split_into_lines_on_save_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.NameChanged("Jazz Ahri"),
      editor.GuideSectionChanged(editor.Tips, "Roll at 8.\n\n  Hold Sona.  "),
    ])
  editor.current_draft(s, champions()).guide.tips
  |> should.equal(["Roll at 8.", "Hold Sona."])
}

pub fn a_saved_comp_is_edited_in_place_and_a_guide_warning_keeps_text_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.NameChanged("Jazz Ahri"),
      editor.GuideSectionChanged(editor.Tips, "Roll at 8."),
      editor.TempoChanged("Level 8 at 4-2"),
    ])
  let draft = editor.current_draft(s, champions())
  let stored =
    community.Comp(
      id: "c1",
      owner_id: "u1",
      draft: community.Draft(..draft, guide: community.empty_guide()),
      like_count: 0,
      bookmark_count: 0,
      is_hidden: False,
      updated_at: "",
    )
  let warned =
    run(s, [editor.Saved(Ok(#(stored, Some("The guide wasn't saved."))))])
  warned.screen |> should.equal(editor.Editing(Some("c1")))
  editor.section_text(warned, editor.Tips) |> should.equal("Roll at 8.")
  warned.dirty |> should.be_true
  // Saving again updates the same comp instead of creating a second.
  let assert editor.SaveComp(retry, Some("c1")) =
    editor.update(warned, editor.Save, champions()).1
  retry.guide.tempo_window |> should.equal("Level 8 at 4-2")
  retry.guide.tips |> should.equal(["Roll at 8."])
}

pub fn delete_asks_first_test() {
  let s = run(start(), [editor.AskDelete("c1")])
  editor.update(s, editor.CancelDelete, champions()).1
  |> should.equal(editor.NoAction)
  editor.update(s, editor.ConfirmDelete, champions()).1
  |> should.equal(editor.DeleteComp("c1"))
}

pub fn champion_search_matches_names_cheapest_first_test() {
  editor.matching_champions(champions(), "")
  |> list.map(fn(c) { c.name })
  |> should.equal(["Sona", "Ahri", "Zed"])
  editor.matching_champions(champions(), " ze")
  |> list.map(fn(c) { c.name })
  |> should.equal(["Zed"])
}

pub fn switching_account_drops_the_open_comp_and_list_test() {
  let s =
    run(start(), [
      editor.AddChampion("TFT19_Ahri"),
      editor.NameChanged("Private board"),
      editor.MineLoaded(Ok([])),
      editor.AccountChanged,
    ])
  s.screen |> should.equal(editor.Listing)
  s.draft.name |> should.equal("")
  s.mine |> should.equal(None)
}
