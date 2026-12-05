import app/drafts
import app/model
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass/query_parser
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import rsvp

@external(javascript, "./storage_test_ffi.mjs", "roundtrip_filters")
fn roundtrip_filters(value: String) -> String

@external(javascript, "./storage_test_ffi.mjs", "roundtrip_pref")
fn roundtrip_pref(key: String, value: String) -> String

@external(javascript, "./storage_test_ffi.mjs", "with_storage")
fn with_storage(run: fn() -> a) -> a

pub fn drafts_survive_reload_and_logger_clears_only_on_success_test() {
  with_storage(fn() {
    let #(initial, _) = hexglass_client.init(Nil)
    let #(edited, _) =
      hexglass_client.update(initial, model.PlaybookTitleChanged("Board notes"))
    let #(edited, _) =
      hexglass_client.update(
        edited,
        model.PlaybookNotesChanged("First line\nSecond line"),
      )
    let #(edited, _) =
      hexglass_client.update(edited, model.ReviewStageChanged("3-2"))
    let #(edited, _) =
      hexglass_client.update(
        edited,
        model.ReviewCommentChanged("Save this review"),
      )
    let #(edited, _) =
      hexglass_client.update(edited, model.LoggerSelectStage(domain.Stage32))
    let #(edited, _) =
      hexglass_client.update(edited, model.LoggerAddUnpicked("first_offer"))
    let #(_, _) =
      hexglass_client.update(edited, model.LoggerQueryChanged("search text"))

    let #(loaded, _) = hexglass_client.init(Nil)
    loaded.playbook_title_input |> should.equal("Board notes")
    loaded.playbook_notes_input |> should.equal("First line\nSecond line")
    loaded.review_stage_input |> should.equal("3-2")
    loaded.review_comment_input |> should.equal("Save this review")
    let #(open, _) = hexglass_client.update(loaded, model.OpenAugmentLogger)
    open.logger_query |> should.equal("search text")
    open.logger_stage |> should.equal(domain.Stage32)
    open.logger_unpicked |> should.equal(["first_offer"])
    let #(pending, _) =
      hexglass_client.update(open, model.LoggerCommitPick("a_pick"))
    let assert [pick] = pending.session_picks
    let draft =
      drafts.LoggerDraft(domain.Stage32, "search text", ["first_offer"])
    let #(failed, _) =
      hexglass_client.update(
        pending,
        model.LoggerPickStaged(
          pending.logger_draft_revision,
          pick,
          draft,
          Error(rsvp.NetworkError),
        ),
      )
    failed.session_picks |> should.equal([])
    failed.logger_query |> should.equal("search text")
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.logger_query |> should.equal("search text")
    let #(retry, _) =
      hexglass_client.update(failed, model.LoggerCommitPick("a_pick"))
    let #(_, _) =
      hexglass_client.update(
        retry,
        model.LoggerPickStaged(
          retry.logger_draft_revision,
          pick,
          draft,
          Ok("saved"),
        ),
      )
    let #(after_success, _) = hexglass_client.init(Nil)
    after_success.logger_has_draft |> should.be_false
  })
}

pub fn reopening_after_committing_restored_stage_three_two_defaults_to_four_two_test() {
  with_storage(fn() {
    let #(initial, _) = hexglass_client.init(Nil)
    let #(_, _) =
      hexglass_client.update(initial, model.LoggerSelectStage(domain.Stage32))
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.session_picks |> should.equal([])
    let #(opened, _) = hexglass_client.update(reloaded, model.OpenAugmentLogger)
    let #(pending, _) =
      hexglass_client.update(opened, model.LoggerCommitPick("chosen"))
    let assert [pick] = pending.session_picks
    pick.stage |> should.equal(domain.Stage32)
    let #(saved, _) =
      hexglass_client.update(
        pending,
        model.LoggerPickStaged(
          pending.logger_draft_revision,
          pick,
          drafts.LoggerDraft(domain.Stage32, "", []),
          Ok("saved"),
        ),
      )
    let #(reopened, _) = hexglass_client.update(saved, model.OpenAugmentLogger)
    reopened.logger_stage |> should.equal(domain.Stage42)
    let #(popup, _) = hexglass_client.update(saved, model.OpenAugmentPopup([]))
    popup.augment_popup_stage |> should.equal(domain.Stage42)
  })
}

pub fn backfilling_an_earlier_augment_does_not_move_the_popup_stage_back_test() {
  with_storage(fn() {
    let logged =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.OpenAugmentLogger)
      |> simulate.message(model.LoggerSelectStage(domain.Stage32))
      |> simulate.message(model.LoggerCommitPick("second-stage"))
      |> simulate.message(model.OpenAugmentLogger)
      |> simulate.message(model.LoggerSelectStage(domain.Stage21))
      |> simulate.message(model.LoggerCommitPick("backfilled"))
    let state = simulate.model(logged)
    list.map(state.session_picks, fn(pick) { pick.stage })
    |> should.equal([domain.Stage32, domain.Stage21])
    let picked =
      logged
      |> simulate.message(model.OpenAugmentPopup(["third-stage"]))
      |> simulate.message(model.PopupPickAugment("third-stage"))
      |> simulate.model
    list.map(picked.session_picks, fn(pick) { pick.stage })
    |> should.equal([domain.Stage32, domain.Stage21, domain.Stage42])
  })
}

pub fn session_only_study_submissions_keep_text_recoverable_after_reload_test() {
  with_storage(fn() {
    let sim = simulate.start(hexglass_client.app(), Nil)
    let submitted =
      sim
      |> simulate.message(model.PlaybookTitleChanged("Board notes"))
      |> simulate.message(model.PlaybookNotesChanged("Keep this playbook"))
      |> simulate.message(model.PublishPlaybook)
      |> simulate.message(model.ReviewStageChanged("5-1"))
      |> simulate.message(model.ReviewCommentChanged("Keep this review note"))
      |> simulate.message(model.AddMatchStageNote("rev_na1_s19_001"))
    let submitted = simulate.model(submitted)
    submitted.playbook_title_input |> should.equal("")
    submitted.review_comment_input |> should.equal("")
    let #(reloaded, _) = hexglass_client.init(Nil)
    reloaded.study_group |> should.equal(simulate.model(sim).study_group)
    reloaded.playbook_title_input |> should.equal("Board notes")
    reloaded.playbook_notes_input |> should.equal("Keep this playbook")
    reloaded.review_stage_input |> should.equal("5-1")
    reloaded.review_comment_input |> should.equal("Keep this review note")
    let #(stage_changed, _) =
      hexglass_client.update(submitted, model.ReviewStageChanged("3-2"))
    stage_changed.review_stage_input |> should.equal("3-2")
    let #(recovered, _) = hexglass_client.init(Nil)
    recovered.review_stage_input |> should.equal("5-1")
    recovered.review_comment_input |> should.equal("Keep this review note")
  })
}

pub fn restored_logger_stage_and_removed_offers_are_used_when_logging_a_pick_test() {
  with_storage(fn() {
    let start = fn() { simulate.start(hexglass_client.app(), Nil) }
    let recovered =
      start()
      |> simulate.message(model.OpenAugmentLogger)
      |> simulate.message(model.LoggerSelectStage(domain.Stage42))
      |> simulate.message(model.LoggerAddUnpicked("mistake"))
      |> simulate.message(model.LoggerAddUnpicked("real_offer"))
      |> simulate.message(model.CloseAugmentLogger)
    simulate.model(recovered).logger_stage |> should.equal(domain.Stage42)

    let opened = start() |> simulate.message(model.OpenAugmentLogger)
    simulate.model(opened).session_picks |> should.equal([])
    simulate.model(opened).logger_stage |> should.equal(domain.Stage42)
    let corrected =
      opened
      |> simulate.click(
        on: query.element(matching: query.test_id(
          "logger-remove-unpicked-mistake",
        )),
      )
    simulate.model(corrected).logger_unpicked |> should.equal(["real_offer"])

    let committed =
      start()
      |> simulate.message(model.OpenAugmentLogger)
      |> simulate.message(model.LoggerCommitPick("chosen"))
    let assert [pick] = simulate.model(committed).session_picks
    pick.stage |> should.equal(domain.Stage42)
    pick.offered_augment_ids |> should.equal(["chosen", "real_offer"])
  })
}

pub fn only_named_drafts_roundtrip_under_their_caps_test() {
  let draft = "{\"notes\":\"" <> string.repeat("n", 120) <> "\\nnext line\"}"
  list.each(
    [
      #("hexglass_logger_draft", 16_384),
      #("hexglass_playbook_draft", 262_144),
      #("hexglass_review_draft", 262_144),
    ],
    fn(entry) {
      let #(key, cap) = entry
      roundtrip_pref(key, draft) |> should.equal(draft)
      let at_cap = string.repeat("x", cap)
      roundtrip_pref(key, at_cap) |> should.equal(at_cap)
      roundtrip_pref(key, string.repeat("x", cap + 1)) |> should.equal("")
    },
  )
  roundtrip_pref("hexglass_dev_key", "not stored") |> should.equal("")
  roundtrip_pref("hexglass_unknown_draft", draft) |> should.equal("")
}

pub fn long_filter_queries_restore_only_whole_tokens_test() {
  let token = build_filter_token()
  let fitting = list.repeat(token, 23) |> string.join(" ")
  let last = token
  let loaded = roundtrip_filters(fitting <> " " <> last)
  loaded |> should.equal(fitting)
  query_parser.parse_tokens(loaded)
  |> should.equal(query_parser.parse_tokens(fitting))
}

pub fn filter_that_cannot_fit_on_its_own_is_not_persisted_test() {
  let oversized = "+TFT19_" <> string.repeat("a", 2048)
  roundtrip_filters(oversized) |> should.equal("")
}

pub fn three_full_build_filters_survive_the_old_storage_limit_test() {
  let builds = list.repeat(build_filter_token(), 3) |> string.join(" ")
  let loaded = roundtrip_filters(builds)
  loaded |> should.equal(builds)
  query_parser.parse_tokens(loaded) |> list.length |> should.equal(3)
}

fn build_filter_token() -> String {
  "+TFT19_Champion123[TFT_Item_InfinityEdge,TFT_Item_InfinityEdge,TFT_Item_SpearOfShojin]#3"
}

pub fn long_study_and_review_drafts_come_back_after_reload_test() {
  with_storage(fn() {
    let notes = string.repeat("Scout the lobby, then \"roll\" at 4-1.\n", 1500)
    let comment = string.repeat("Held econ too long. ", 2000)
    let sim =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.PlaybookTitleChanged("Long notes"))
      |> simulate.message(model.PlaybookNotesChanged(notes))
      |> simulate.message(model.ReviewStageChanged("4-1"))
      |> simulate.message(model.ReviewCommentChanged(comment))
    simulate.model(sim).action_notice |> should.equal(None)

    let reloaded = simulate.start(hexglass_client.app(), Nil) |> simulate.model
    reloaded.playbook_title_input |> should.equal("Long notes")
    reloaded.playbook_notes_input |> should.equal(notes)
    reloaded.review_stage_input |> should.equal("4-1")
    reloaded.review_comment_input |> should.equal(comment)
  })
}

pub fn a_draft_too_long_to_store_is_reported_not_silently_dropped_test() {
  with_storage(fn() {
    let sim =
      simulate.start(hexglass_client.app(), Nil)
      |> simulate.message(model.PlaybookNotesChanged("kept"))
      |> simulate.message(
        model.PlaybookNotesChanged(string.repeat("x", 262_145)),
      )
    simulate.model(sim).action_notice
    |> should.equal(Some(hexglass_client.draft_not_saved_notice_text))
    let shortened =
      sim |> simulate.message(model.PlaybookNotesChanged("short again"))
    simulate.model(shortened).action_notice |> should.equal(None)
    let reloaded = simulate.start(hexglass_client.app(), Nil) |> simulate.model
    reloaded.playbook_notes_input |> should.equal("short again")
  })
}
