import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hexglass/augment_tiers
import hexglass/domain.{type AugmentStage}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/primitives

pub type PopupConfig(msg) {
  PopupConfig(
    stage: AugmentStage,
    offered_ids: List(String),
    ocr_opt_in: Bool,
    on_toggle_ocr: msg,
    on_pick: fn(String) -> msg,
    on_close: msg,
  )
}

pub fn view(cfg: PopupConfig(msg)) -> Element(msg) {
  // No OCR-parsed offers yet (dev preview / OCR off): the grid falls back to
  // the curated sample offers. Those must never be mistaken for live offers,
  // so the modal carries a visible SAMPLE marker on the strip and each card.
  let is_sample = cfg.offered_ids == []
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
      html.div(
        [
          attribute.class("hg-modal hg-modal--wide"),
          attribute.attribute("role", "dialog"),
          attribute.attribute("aria-modal", "true"),
          attribute.attribute("aria-label", "Augment tier popup"),
        ],
        [
          html.div([attribute.class("hg-modal-header")], [
            html.div([attribute.class("hg-scope-group")], [
              html.span([attribute.class("num hg-brand")], [
                html.text(
                  "AUGMENT LOGGER // " <> domain.stage_to_string(cfg.stage),
                ),
              ]),
              html.button(
                [
                  attribute.class(case cfg.ocr_opt_in {
                    True -> "hg-tab hg-tab--active"
                    False -> "hg-tab"
                  }),
                  attribute.attribute("aria-pressed", bool_str(cfg.ocr_opt_in)),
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
                attribute.attribute("aria-label", "Close"),
                event.on_click(cfg.on_close),
              ],
              [html.text("x")],
            ),
          ]),
          html.div([attribute.class("hg-modal-body")], [
            case is_sample {
              True ->
                html.div(
                  [
                    attribute.class("hg-sample-note"),
                    attribute.attribute("data-test-id", "popup-sample-note"),
                  ],
                  [
                    html.span([attribute.class("num hg-sample-tag")], [
                      html.text("SAMPLE"),
                    ]),
                    html.span([attribute.class("hg-muted")], [
                      html.text(
                        "Demo offers, not your game — live offers appear here during a match (OCR opt-in).",
                      ),
                    ]),
                  ],
                )
              False -> element.none()
            },
            html.div(
              [attribute.class("hg-aug-popup-grid")],
              list.map(offers, fn(aug_id) {
                view_offer_card(aug_id, is_sample, cfg.on_pick)
              }),
            ),
            html.div([attribute.class("hg-modal-footer")], [
              primitives.kbd_hint("Alt+Shift+A"),
              html.span([attribute.class("hg-muted")], [
                html.text(
                  "Logs your pick only. Tiers and your stats are on the AUGMENTS page after the game.",
                ),
              ]),
            ]),
          ]),
        ],
      ),
    ],
  )
}

/// T-106: in game this is a logger only. It shows the augment name and
/// rarity so the player can log the pick, with no tier crest, editorial
/// note or personal stats during the choice (Hard Invariant #1). Tiers and
/// ledger stats live on the post-game AUGMENTS page.
fn view_offer_card(
  aug_id: String,
  is_sample: Bool,
  on_pick: fn(String) -> msg,
) -> Element(msg) {
  let #(name, rarity) = case augment_tiers.lookup_tier(aug_id) {
    Some(entry) -> #(entry.name, entry.rarity)
    None -> #(aug_id, "")
  }
  html.article(
    [
      attribute.class("hg-aug-card"),
      attribute.attribute("data-test-id", "popup-card-" <> aug_id),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-muted")], [
          html.text(string.uppercase(rarity)),
        ]),
        case is_sample {
          True ->
            html.span([attribute.class("num hg-sample-tag")], [
              html.text("SAMPLE"),
            ])
          False -> element.none()
        },
      ]),
      html.div([attribute.class("hg-comp-name")], [html.text(name)]),
      html.button(
        [
          attribute.class("hg-hud-log-btn hg-log-cta"),
          attribute.attribute("data-test-id", "popup-pick-" <> aug_id),
          event.on_click(on_pick(aug_id)),
        ],
        [html.text("LOG PICK")],
      ),
    ],
  )
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}
