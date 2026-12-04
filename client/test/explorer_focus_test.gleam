import gleeunit/should

@external(javascript, "./explorer_focus_test_ffi.mjs", "restored_explorer_row_focus")
fn restored_explorer_row_focus(user_moved_focus: Bool) -> Bool

pub fn restores_focus_only_when_a_remounted_row_lost_it_test() {
  restored_explorer_row_focus(False) |> should.be_true
  restored_explorer_row_focus(True) |> should.be_false
}
