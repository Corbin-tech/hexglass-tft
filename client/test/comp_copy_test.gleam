//// "Save as my comp": boards from elsewhere become valid editor drafts.

import app/comp_copy
import app/comp_editor
import gleam/int
import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import hexglass/collab_solver
import hexglass/community

pub fn a_collab_board_becomes_a_saveable_draft_test() {
  let assert [board, ..] =
    collab_solver.build_custom_comps([
      "TFT19_Neeko", "TFT19_Kayn", "TFT19_Yunara",
    ])
  let draft =
    comp_copy.from_collab(board, "19.1", fn(name) {
      case name {
        "Guinsoo's Rageblade" -> Ok("TFT_Item_GuinsoosRageblade")
        _ -> Error(Nil)
      }
    })
  community.problems(draft) |> should.equal([])
  draft.core_unit_ids |> should.equal([board.primary_carry_id])
  // The carry keeps the star target the board card shows.
  let reroll = case string.contains(board.archetype_label, "REROLL") {
    True -> 3
    False -> 2
  }
  list.map(draft.units, fn(u) {
    #(u.unit_id == board.primary_carry_id, u.star_target)
  })
  |> list.unique
  |> list.sort(fn(a, b) { int.compare(a.1, b.1) })
  |> should.equal([#(False, 0), #(True, reroll)])
  // Item names the catalog doesn't know are dropped, never saved as ids.
  list.flat_map(draft.units, fn(u) { u.item_ids })
  |> list.all(fn(id) { id == "TFT_Item_GuinsoosRageblade" })
  |> should.be_true
  list.all(draft.units, fn(u) {
    list.contains(["", "carry", "tank", "support"], u.role)
  })
  |> should.be_true
}

pub fn an_account_change_starts_a_new_editor_session_test() {
  let before = comp_editor.init(19, "19.1")
  let #(after, _) = comp_editor.update(before, comp_editor.AccountChanged, [])
  // Replies carry the session they were asked in; a stale one no longer
  // matches and is dropped by the shell.
  after.account_session |> should.equal(before.account_session + 1)
  after.mine |> should.equal(option.None)
}
