import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hexglass/augment_tiers
import hexglass/domain.{type AugmentStage, type StatBucket}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/icons
import ui/primitives

pub type PopupConfig(msg) {
  PopupConfig(
    stage: AugmentStage,
    offered_ids: List(String),
    personal_rows: List(StatBucket),
    ocr_opt_in: Bool,
    on_toggle_ocr: msg,
    on_pick: fn(String) -> msg,
    on_close: msg,
  )
}

pub fn view(cfg: PopupConfig(msg)) -> Element(msg) {
  let offers = case cfg.offered_ids {
    [] -> augment_tiers.default_sample_offers()
    ids -> list.take(ids, 3)
  }

  html.div(
    [
      attribute.class("hg-modal-backdrop"),
      attribute.attribute("data-test-id", "augment-tier-popup"),
    ],
    [
      html.div([attribute.class("hg-modal hg-modal--wide")], [
        html.div([attribute.class("hg-modal-header")], [
          html.div([attribute.class("hg-scope-group")], [
            html.span([attribute.class("num hg-brand")], [
              html.text(
                "AUGMENT TIER POPUP // " <> domain.stage_to_string(cfg.stage),
              ),
            ]),
            html.button(
              [
                attribute.class(case cfg.ocr_opt_in {
                  True -> "hg-tab hg-tab--active"
                  False -> "hg-tab"
                }),
                attribute.attribute("data-test-id", "popup-ocr-toggle"),
                event.on_click(cfg.on_toggle_ocr),
              ],
              [
                html.text(case cfg.ocr_opt_in {
                  True -> "OPT-IN PIXEL OCR: ON"
                  False -> "OPT-IN PIXEL OCR: OFF"
                }),
              ],
            ),
          ]),
          html.button(
            [
              attribute.class("hg-pill-close"),
              attribute.attribute("data-test-id", "popup-close-btn"),
              event.on_click(cfg.on_close),
            ],
            [html.text("x")],
          ),
        ]),
        html.div([attribute.class("hg-modal-body")], [
          html.div(
            [attribute.class("hg-aug-popup-grid")],
            list.map(offers, fn(aug_id) {
              view_offer_card(aug_id, cfg.personal_rows, cfg.on_pick)
            }),
          ),
          html.div([attribute.class("hg-modal-footer")], [
            primitives.kbd_hint("Alt+Shift+A"),
            html.span([attribute.class("hg-muted")], [
              html.text(
                "User-triggered pixel OCR · Curated Set 19 tiers + your personal/group ledger only",
              ),
            ]),
          ]),
        ]),
      ]),
    ],
  )
}

fn view_offer_card(
  aug_id: String,
  personal_rows: List(StatBucket),
  on_pick: fn(String) -> msg,
) -> Element(msg) {
  let #(name, rarity, tier, stage_hint, note) = case
    augment_tiers.lookup_tier(aug_id)
  {
    Some(entry) -> #(
      entry.name,
      entry.rarity,
      entry.curated_tier,
      entry.stage_hint,
      entry.note,
    )
    None -> #(
      aug_id,
      "gold",
      "B",
      "Any",
      "Unranked Set 19 augment; check personal ledger synergy.",
    )
  }

  let personal_stat =
    list.find(personal_rows, fn(row) {
      string.lowercase(row.entity_id) == string.lowercase(aug_id)
      || string.lowercase(row.display_name) == string.lowercase(name)
    })

  html.article(
    [
      attribute.class("hg-aug-card"),
      attribute.attribute("data-test-id", "popup-card-" <> aug_id),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        icons.grade_crest(tier),
        html.span([attribute.class("num hg-muted")], [
          html.text(string.uppercase(rarity) <> " · " <> stage_hint),
        ]),
      ]),
      html.div([attribute.class("hg-comp-name")], [html.text(name)]),
      html.div([attribute.class("hg-cond-note")], [html.text(note)]),
      html.div([attribute.class("hg-aug-personal-box")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("PERSONAL LEDGER"),
        ]),
        case personal_stat {
          Ok(st) ->
            html.div([attribute.class("hg-hud-card-head")], [
              html.span([attribute.class("num")], [
                html.text(
                  primitives.format_2dp(st.avg_place)
                  <> " avg · "
                  <> int.to_string(st.sample_size)
                  <> "g",
                ),
              ]),
              primitives.delta_badge(st.delta),
            ])
          Error(_) ->
            html.span([attribute.class("num hg-muted")], [
              html.text("No personal games yet"),
            ])
        },
      ]),
      html.button(
        [
          attribute.class("hg-tab hg-tab--active hg-hud-log-btn"),
          attribute.attribute("data-test-id", "popup-pick-" <> aug_id),
          event.on_click(on_pick(aug_id)),
        ],
        [html.text("PICK & LOG")],
      ),
    ],
  )
}
