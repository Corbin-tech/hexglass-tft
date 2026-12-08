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
          html.span([attribute.class("hg-detail-title hg-pf-name")], [
            html.text(cfg.group.group_name),
          ]),
          html.span([attribute.class("num hg-rank-pill")], [
            html.text("INVITE · " <> cfg.group.invite_code),
          ]),
        ]),
        html.div([attribute.class("hg-scope-group")], [
          primitives.action_button(
            "OPEN GROUP LEDGER IN EXPLORER",
            primitives.PrimaryAction,
            "study-open-group-explorer",
            cfg.on_explore_group_scope,
          ),
        ]),
      ]),
      html.div([attribute.class("hg-profile-body hg-pf hg-sg")], [
        html.div([attribute.class("hg-review-grid")], [
          view_group_ladder(ladder),
          view_pooled_augments(cfg.group.pooled_augments),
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
          html.text("MATCH REVIEWS"),
        ]),
        html.span([attribute.class("num hg-stage-pill hg-stage-pill--done")], [
          html.text("SIGNED GROUP SYNC"),
        ]),
      ]),
      session_note("Notes you add appear in this session only."),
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
            html.text("REFERENCE BOARD"),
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
          primitives.text_field(
            primitives.TextField(
              label: "Review stage (e.g. 3-2, 4-2)",
              test_id: "review-stage-input",
              placeholder: "Stage (e.g. 3-2, 4-2, 5-1)",
              value: cfg.review_stage_input,
              on_input: cfg.on_review_stage_input,
            ),
            "hg-bookmark-input",
          ),
          primitives.text_field(
            primitives.TextField(
              label: "Review note",
              test_id: "review-comment-input",
              placeholder: "Add stage-annotated review note...",
              value: cfg.review_comment_input,
              on_input: cfg.on_review_comment_input,
            ),
            "hg-bookmark-input",
          ),
          primitives.submit_button("ADD NOTE", "review-note-submit"),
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
          html.text("GROUP LADDER"),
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
              html.span([attribute.class("num hg-sg-metrics")], [
                metric(int.to_string(m.lp), "LP"),
                metric(primitives.format_2dp(m.avg_place), "AVG"),
                metric(primitives.format_2dp(m.top4_rate) <> "%", "TOP 4"),
                metric(int.to_string(m.games), "GAMES"),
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
          html.text("GROUP AUGMENTS"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text("OPT-IN · GROUP ONLY"),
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
              html.span([attribute.class("num hg-sg-metrics")], [
                primitives.delta_badge(a.delta),
                metric(primitives.format_2dp(a.avg_place), "AVG"),
                metric(int.to_string(a.games), "GAMES"),
                primitives.low_n_badge(a.games),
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
      session_note(
        "Playbooks you publish appear in this session only. Your latest draft stays on this device.",
      ),
      html.form(
        [
          attribute.class("hg-study-form"),
          event.on_submit(fn(_) { cfg.on_publish_playbook }),
        ],
        [
          primitives.text_field(
            primitives.TextField(
              label: "New playbook title",
              test_id: "playbook-title-input",
              placeholder: "New playbook title (e.g. Fast 8 Mecha Ahri)",
              value: cfg.title_input,
              on_input: cfg.on_title_input,
            ),
            "hg-bookmark-input",
          ),
          primitives.text_field(
            primitives.TextField(
              label: "Playbook tempo notes",
              test_id: "playbook-notes-input",
              placeholder: "Key tempo notes, openers, item priority...",
              value: cfg.notes_input,
              on_input: cfg.on_notes_input,
            ),
            "hg-bookmark-input",
          ),
          primitives.submit_button("PUBLISH", "playbook-publish-btn"),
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
        primitives.action_button(
          "EXPLORE LINE",
          primitives.QuietAction,
          "playbook-explore-" <> pb.id,
          on_explore_unit(pb.comp_tag),
        ),
      ]),
      html.div([attribute.class("hg-cond-note")], [html.text(pb.notes)]),
    ],
  )
}

/// One value with its unit as a quiet suffix, so rows need no column header.
fn metric(value: String, label: String) -> Element(msg) {
  html.span([attribute.class("hg-sg-metric")], [
    html.text(value),
    html.span([attribute.class("hg-muted")], [html.text(" " <> label)]),
  ])
}

fn session_note(text: String) -> Element(msg) {
  html.p([attribute.class("hg-muted hg-sg-note")], [html.text(text)])
}
