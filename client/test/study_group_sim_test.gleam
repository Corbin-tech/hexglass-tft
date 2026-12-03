import app/model.{
  ExplorerWorkspace, OpenGroupScopeInExplorer, PlaybookNotesChanged,
  PlaybookTitleChanged, PublishPlaybook, SelectViewMode, StudyGroup,
} as app_model
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ByAugment, GroupSynced}
import hexglass_client
import lustre/dev/query
import lustre/dev/simulate
import lustre/element

pub fn study_group_hub_publish_and_group_ledger_handoff_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(StudyGroup))

  let initial_count = list.length(simulate.model(sim).study_group.playbooks)

  let view = simulate.view(sim)
  query.has(in: view, matching: query.test_id("study-group-view"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("study-group-ladder"))
  |> should.be_true
  query.has(in: view, matching: query.test_id("study-pooled-augments"))
  |> should.be_true

  let published =
    sim
    |> simulate.message(PlaybookTitleChanged("Fast 8 Mecha Ahri"))
    |> simulate.message(PlaybookNotesChanged("Slam Blue Buff early."))
    |> simulate.message(PublishPlaybook)

  list.length(simulate.model(published).study_group.playbooks)
  |> should.equal(initial_count + 1)

  // T-030: Collaborative match review board compare + stage note
  let annotated =
    published
    |> simulate.message(app_model.ReviewStageChanged("5-1"))
    |> simulate.message(app_model.ReviewCommentChanged(
      "Corner Yuumi opposite Thresh hook.",
    ))
    |> simulate.message(app_model.AddMatchStageNote("rev_na1_s19_001"))

  let rev_view = simulate.view(annotated)
  query.has(in: rev_view, matching: query.test_id("study-match-reviews"))
  |> should.be_true
  query.has(in: rev_view, matching: query.test_id("review-sig-rev_na1_s19_001"))
  |> should.be_true
  query.has(
    in: rev_view,
    matching: query.text("Corner Yuumi opposite Thresh hook."),
  )
  |> should.be_true

  let explored = simulate.message(annotated, OpenGroupScopeInExplorer)
  let m = simulate.model(explored)
  m.mode |> should.equal(ExplorerWorkspace)
  m.query.scope |> should.equal(GroupSynced)
  m.query.pivot |> should.equal(ByAugment)
}

/// Finding 5: every text input in the study hub carries an accessible name
/// (placeholder-only names fail WCAG accessible-name rules).
pub fn study_inputs_have_accessible_names_test() {
  let sim =
    simulate.start(hexglass_client.app(), Nil)
    |> simulate.message(SelectViewMode(StudyGroup))

  let html = simulate.view(sim) |> element.to_string
  string.contains(html, "aria-label=\"Review stage (e.g. 3-2, 4-2)\"")
  |> should.be_true
  string.contains(html, "aria-label=\"Review note\"") |> should.be_true
  string.contains(html, "aria-label=\"New playbook title\"") |> should.be_true
  string.contains(html, "aria-label=\"Playbook tempo notes\"")
  |> should.be_true
}
