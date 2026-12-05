import app/bookmarks
import app/model
import gleam/dict
import gleeunit/should
import hexglass/domain.{SavedBookmark}
import hexglass_client
import lustre/dev/simulate

@external(javascript, "./storage_test_ffi.mjs", "with_storage")
fn with_storage(run: fn() -> a) -> a

fn start_with(bookmarks: List(domain.SavedBookmark)) {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(model.BookmarksLoaded(Ok(bookmarks)))
}

fn bookmark(id: String) -> domain.SavedBookmark {
  let query = simulate.start(hexglass_client.app(), Nil) |> simulate.model
  SavedBookmark(
    id:,
    label: "Saved " <> id,
    follow_live_patch: True,
    query: query.query,
  )
}

pub fn closing_during_the_undo_window_still_deletes_the_bookmark_test() {
  with_storage(fn() {
    let kept = bookmark("bm_kept")
    let doomed = bookmark("bm_doomed")
    let _closed_during_undo =
      start_with([kept, doomed])
      |> simulate.message(model.DeleteBookmark(doomed.id))

    // Reopened: the unfinished deletion is restored and stays hidden.
    let reopened = simulate.start(hexglass_client.app(), Nil)
    simulate.model(reopened).bookmark_deletions
    |> should.equal(dict.from_list([#(doomed.id, bookmarks.Interrupted)]))

    // Once bookmarks load, the delete is sent; the server's answer removes it.
    let resumed =
      reopened |> simulate.message(model.BookmarksLoaded(Ok([kept, doomed])))
    dict.get(simulate.model(resumed).bookmark_deletions, doomed.id)
    |> should.equal(Ok(bookmarks.Deleting))
    let deleted =
      resumed
      |> simulate.message(model.BookmarkDeleted(doomed.id, Ok(doomed.id)))
      |> simulate.model
    deleted.bookmarks |> should.equal([kept])

    let after = simulate.start(hexglass_client.app(), Nil) |> simulate.model
    after.bookmark_deletions |> should.equal(dict.new())
  })
}

pub fn closing_mid_request_resends_the_delete_on_next_start_test() {
  with_storage(fn() {
    let doomed = bookmark("bm_doomed")
    let _closed_mid_request =
      start_with([doomed])
      |> simulate.message(model.DeleteBookmark(doomed.id))
      |> simulate.message(model.CommitBookmarkDelete(doomed.id, 1))

    let resumed =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.BookmarksLoaded(Ok([doomed])))
      |> simulate.model
    dict.get(resumed.bookmark_deletions, doomed.id)
    |> should.equal(Ok(bookmarks.Deleting))
  })
}

pub fn an_undone_deletion_stays_restored_after_reload_test() {
  with_storage(fn() {
    let kept = bookmark("bm_kept")
    let _undone =
      start_with([kept])
      |> simulate.message(model.DeleteBookmark(kept.id))
      |> simulate.message(model.UndoBookmarkDelete(kept.id))

    let reopened =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.BookmarksLoaded(Ok([kept])))
      |> simulate.model
    reopened.bookmark_deletions |> should.equal(dict.new())
    reopened.bookmarks |> should.equal([kept])
  })
}

pub fn a_restored_deletion_the_server_already_finished_is_dropped_test() {
  with_storage(fn() {
    let kept = bookmark("bm_kept")
    let _closed =
      start_with([kept, bookmark("bm_gone")])
      |> simulate.message(model.DeleteBookmark("bm_gone"))

    let reopened =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.BookmarksLoaded(Ok([kept])))
      |> simulate.model
    reopened.bookmark_deletions |> should.equal(dict.new())
    let after = simulate.start(hexglass_client.app(), Nil) |> simulate.model
    after.bookmark_deletions |> should.equal(dict.new())
  })
}
