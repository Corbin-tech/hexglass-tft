import gleam/int
import gleam/list
import hexglass/study_group.{
  type GroupAugmentStat, type GroupMember, type GroupPlaybook,
  type SharedMatchReview, type StudyGroupState,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/primitives

pub type StudyGroupConfig(msg) {
  StudyGroupConfig(
    group: StudyGroupState,
    title_input: String,
    notes_input: String,
    review_stage_input: String,
    review_comment_input: String,
    on_title_input: fn(String) -> msg,
    on_notes_input: fn(String) -> msg,
    on_publish_playbook: msg,
    on_review_stage_input: fn(String) -> msg,
    on_review_comment_input: fn(String) -> msg,
    on_add_stage_note: fn(String) -> msg,
    on_explore_group_scope: msg,
    on_explore_unit: fn(String) -> msg,
  )
}

pub fn view(cfg: StudyGroupConfig(msg)) -> Element(msg) {
  let ladder = study_group.sorted_ladder(cfg.group.members)

  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "study-group-view"),
    ],
    [
      html.div([attribute.class("hg-comps-toolbar")], [
        html.div([attribute.class("hg-scope-group")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("STUDY GROUP HUB"),
          ]),
          html.span([attribute.class("hg-detail-title")], [
            html.text(cfg.group.group_name),
          ]),
          html.span([attribute.class("num hg-rank-pill")], [
            html.text("INVITE · " <> cfg.group.invite_code),
          ]),
        ]),
        html.div([attribute.class("hg-scope-group")], [
          html.button(
            [
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "study-open-group-explorer"),
              event.on_click(cfg.on_explore_group_scope),
            ],
            [html.text("OPEN GROUP LEDGER IN EXPLORER")],
          ),
        ]),
      ]),
      html.div([attribute.class("hg-profile-body")], [
        html.div([attribute.class("hg-review-grid")], [
          view_group_ladder(ladder),
          view_pooled_augments(cfg.group.pooled_augments),
        ]),
        html.p([attribute.class("hg-muted")], [
          html.text(
            "New playbooks and review notes appear in this session only. Your latest draft for each stays on this device.",
          ),
        ]),
        html.div([attribute.class("hg-review-grid")], [
          view_match_reviews_section(cfg),
        ]),
        html.div([attribute.class("hg-review-grid")], [
          view_playbooks_section(cfg),
        ]),
      ]),
    ],
  )
}

fn view_match_reviews_section(cfg: StudyGroupConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card hg-detail-card--wide"),
      attribute.attribute("data-test-id", "study-match-reviews"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("COLLABORATIVE MATCH REVIEW & BOARD COMPARE"),
        ]),
        html.span([attribute.class("num hg-stage-pill hg-stage-pill--done")], [
          html.text("SIGNED GROUP SYNC"),
        ]),
      ]),
      html.div(
        [attribute.class("hg-most-played-list")],
        list.map(cfg.group.match_reviews, fn(rev) {
          view_match_review_card(rev, cfg)
        }),
      ),
    ],
  )
}

fn view_match_review_card(
  rev: SharedMatchReview,
  cfg: StudyGroupConfig(msg),
) -> Element(msg) {
  html.article(
    [
      attribute.class("hg-aug-card"),
      attribute.attribute("data-test-id", "review-card-" <> rev.id),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.div([attribute.class("hg-scope-group")], [
          html.span([attribute.class("num hg-rank-pill")], [
            html.text("#" <> int.to_string(rev.placement)),
          ]),
          html.span([attribute.class("hg-comp-name")], [
            html.text(rev.player_name <> " · " <> rev.match_id),
          ]),
        ]),
        html.span(
          [
            attribute.class(case rev.signature_verified {
              True -> "num hg-stage-pill hg-stage-pill--done"
              False -> "num hg-stage-pill"
            }),
            attribute.attribute("data-test-id", "review-sig-" <> rev.id),
          ],
          [
            html.text(case rev.signature_verified {
              True -> "GROUP SYNC · VERIFIED"
              False -> "UNSIGNED"
            }),
          ],
        ),
      ]),
      html.div([attribute.class("hg-review-grid")], [
        html.div([attribute.class("hg-aug-personal-box")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("PLAYED BOARD"),
          ]),
          html.span([attribute.class("hg-cond-note")], [
            html.text(rev.board_summary),
          ]),
        ]),
        html.div([attribute.class("hg-aug-personal-box")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("REFERENCE CAP COMPARE"),
          ]),
          html.span([attribute.class("hg-cond-note")], [
            html.text(rev.reference_board),
          ]),
        ]),
      ]),
      html.div(
        [attribute.class("hg-most-played-list")],
        list.map(rev.stage_notes, fn(n) {
          html.div([attribute.class("hg-played-row")], [
            html.span([attribute.class("hg-scope-group")], [
              html.span([attribute.class("num hg-stage-pill")], [
                html.text(n.stage),
              ]),
              html.span([attribute.class("hg-comp-name")], [
                html.text(n.author <> ": "),
              ]),
              html.span([attribute.class("hg-cond-note")], [
                html.text(n.comment),
              ]),
            ]),
          ])
        }),
      ),
      html.form(
        [
          attribute.class("hg-study-form"),
          event.on_submit(fn(_) { cfg.on_add_stage_note(rev.id) }),
        ],
        [
          html.input([
            attribute.class("hg-cmd-input hg-bookmark-input"),
            attribute.attribute("data-test-id", "review-stage-input"),
            attribute.attribute("aria-label", "Review stage (e.g. 3-2, 4-2)"),
            attribute.placeholder("Stage (e.g. 3-2, 4-2, 5-1)"),
            attribute.value(cfg.review_stage_input),
            event.on_input(cfg.on_review_stage_input),
          ]),
          html.input([
            attribute.class("hg-cmd-input hg-bookmark-input"),
            attribute.attribute("data-test-id", "review-comment-input"),
            attribute.attribute("aria-label", "Review note"),
            attribute.placeholder("Add stage-annotated review note..."),
            attribute.value(cfg.review_comment_input),
            event.on_input(cfg.on_review_comment_input),
          ]),
          html.button(
            [
              attribute.type_("submit"),
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "review-note-submit"),
            ],
            [html.text("ADD NOTE")],
          ),
        ],
      ),
    ],
  )
}

fn view_group_ladder(members: List(GroupMember)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "study-group-ladder"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("GROUP CLIMB LADDER"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text(int.to_string(list.length(members)) <> " MEMBERS"),
        ]),
        case study_group.is_seeded_roster(members) {
          True ->
            html.span(
              [
                attribute.class("num hg-low-n-badge"),
                attribute.attribute("data-test-id", "study-demo-badge"),
                attribute.attribute(
                  "title",
                  "Seeded example roster: study-group sync is not connected yet",
                ),
              ],
              [html.text("DEMO")],
            )
          False -> element.none()
        },
      ]),
      html.div(
        [attribute.class("hg-most-played-list")],
        list.index_map(members, fn(m, idx) {
          html.div(
            [
              attribute.class(
                "hg-played-row " <> primitives.low_sample_row_class(m.games),
              ),
              attribute.attribute(
                "data-test-id",
                "study-member-" <> m.game_name,
              ),
            ],
            [
              html.span([attribute.class("hg-scope-group")], [
                html.span([attribute.class("num hg-rank-pill")], [
                  html.text("#" <> int.to_string(idx + 1)),
                ]),
                html.span([attribute.class("hg-comp-name")], [
                  html.text(m.game_name <> "#" <> m.tag_line),
                ]),
                html.span([attribute.class("hg-muted")], [
                  html.text(m.signature_line),
                ]),
              ]),
              html.span([attribute.class("num hg-played-metrics")], [
                html.text(
                  int.to_string(m.games)
                  <> "g · "
                  <> int.to_string(m.lp)
                  <> " LP · "
                  <> primitives.format_2dp(m.avg_place)
                  <> " avg · "
                  <> primitives.format_2dp(m.top4_rate)
                  <> "% T4",
                ),
                primitives.low_n_badge(m.games),
              ]),
            ],
          )
        }),
      ),
    ],
  )
}

fn view_pooled_augments(augments: List(GroupAugmentStat)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "study-pooled-augments"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("POOLED OPT-IN GROUP AUGMENT LEDGER"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text("GROUP SYNC ONLY"),
        ]),
      ]),
      html.div(
        [attribute.class("hg-most-played-list")],
        list.map(augments, fn(a) {
          html.div(
            [
              attribute.class(
                "hg-played-row " <> primitives.low_sample_row_class(a.games),
              ),
            ],
            [
              html.span([attribute.class("hg-comp-name")], [
                html.text(a.name),
              ]),
              html.span([attribute.class("num hg-hud-mini-stats")], [
                html.text(
                  int.to_string(a.games)
                  <> "g · "
                  <> primitives.format_2dp(a.avg_place)
                  <> " ",
                ),
                primitives.low_n_badge(a.games),
                primitives.delta_badge(a.delta),
              ]),
            ],
          )
        }),
      ),
    ],
  )
}

fn view_playbooks_section(cfg: StudyGroupConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card hg-detail-card--wide"),
      attribute.attribute("data-test-id", "study-playbooks-card"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("SHARED COMP PLAYBOOKS"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text(
            int.to_string(list.length(cfg.group.playbooks)) <> " PLAYBOOKS",
          ),
        ]),
      ]),
      html.form(
        [
          attribute.class("hg-study-form"),
          event.on_submit(fn(_) { cfg.on_publish_playbook }),
        ],
        [
          html.input([
            attribute.class("hg-cmd-input hg-bookmark-input"),
            attribute.attribute("data-test-id", "playbook-title-input"),
            attribute.attribute("aria-label", "New playbook title"),
            attribute.placeholder("New playbook title (e.g. Fast 8 Mecha Ahri)"),
            attribute.value(cfg.title_input),
            event.on_input(cfg.on_title_input),
          ]),
          html.input([
            attribute.class("hg-cmd-input hg-bookmark-input"),
            attribute.attribute("data-test-id", "playbook-notes-input"),
            attribute.attribute("aria-label", "Playbook tempo notes"),
            attribute.placeholder("Key tempo notes, openers, item priority..."),
            attribute.value(cfg.notes_input),
            event.on_input(cfg.on_notes_input),
          ]),
          html.button(
            [
              attribute.type_("submit"),
              attribute.class("hg-tab hg-tab--active"),
              attribute.attribute("data-test-id", "playbook-publish-btn"),
            ],
            [html.text("PUBLISH")],
          ),
        ],
      ),
      html.div(
        [attribute.class("hg-most-played-list")],
        list.map(cfg.group.playbooks, fn(pb) {
          view_playbook_row(pb, cfg.on_explore_unit)
        }),
      ),
    ],
  )
}

fn view_playbook_row(
  pb: GroupPlaybook,
  on_explore_unit: fn(String) -> msg,
) -> Element(msg) {
  html.article(
    [
      attribute.class("hg-aug-card"),
      attribute.attribute("data-test-id", "playbook-" <> pb.id),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.div([attribute.class("hg-scope-group")], [
          html.span([attribute.class("num hg-arch-badge")], [
            html.text(pb.archetype),
          ]),
          html.span([attribute.class("hg-comp-name")], [html.text(pb.title)]),
          html.span([attribute.class("hg-muted")], [
            html.text("by " <> pb.author),
          ]),
        ]),
        html.button(
          [
            attribute.class("hg-tab"),
            attribute.attribute("data-test-id", "playbook-explore-" <> pb.id),
            event.on_click(on_explore_unit(pb.comp_tag)),
          ],
          [html.text("EXPLORE LINE")],
        ),
      ]),
      html.div([attribute.class("hg-cond-note")], [html.text(pb.notes)]),
    ],
  )
}
