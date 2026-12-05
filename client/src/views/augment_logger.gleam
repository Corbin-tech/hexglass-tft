import api/client.{type AugmentOption, AugmentOption}
import gleam/int
import gleam/list
import gleam/order
import gleam/string
import hexglass/augment_tiers
import hexglass/domain.{
  type AugmentStage, type StagedAugmentPick, Stage21, Stage32, Stage42,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/primitives

pub type LoggerConfig(msg) {
  LoggerConfig(
    stage: AugmentStage,
    query: String,
    catalog: List(AugmentOption),
    unpicked_offers: List(String),
    on_query_input: fn(String) -> msg,
    on_keydown: fn(String) -> msg,
    on_select_stage: fn(AugmentStage) -> msg,
    on_pick_augment: fn(String) -> msg,
    on_add_unpicked: fn(String) -> msg,
    on_remove_unpicked: fn(String) -> msg,
    on_close: msg,
  )
}

/// Full selectable Set 19 augment catalog (54 Silver/Gold/Prismatic augments).
pub fn fallback_augments() -> List(AugmentOption) {
  list.map(augment_tiers.set19_curated_tiers(), fn(e) {
    AugmentOption(e.augment_id, e.name, e.rarity)
  })
}

pub fn next_stage(picks: List(StagedAugmentPick)) -> AugmentStage {
  list.fold(picks, Stage21, fn(next, pick) {
    case next, pick.stage {
      Stage42, _ | _, Stage32 | _, Stage42 -> Stage42
      _, Stage21 -> Stage32
    }
  })
}

/// Ranked fuzzy matcher for 1.5s keyboard augment entry ("pan" -> Pandora's Items).
pub fn search_augments(
  catalog: List(AugmentOption),
  query: String,
) -> List(AugmentOption) {
  let needle = string.lowercase(string.trim(query))
  case needle {
    "" -> catalog
    _ ->
      catalog
      |> list.filter_map(fn(aug) {
        let lower_name = string.lowercase(aug.name)
        let lower_id = string.lowercase(aug.api_name)
        let score = score_match(needle, lower_name, lower_id)
        case score > 0 {
          True -> Ok(#(score, aug))
          False -> Error(Nil)
        }
      })
      |> list.sort(fn(a, b) {
        case int.compare(b.0, a.0) {
          order.Eq -> string.compare(a.1.name, b.1.name)
          other -> other
        }
      })
      |> list.map(fn(pair) { pair.1 })
  }
}

fn score_match(needle: String, name: String, id: String) -> Int {
  case string.starts_with(name, needle) {
    True -> 100
    False ->
      case string.contains(name, needle) {
        True -> 70
        False ->
          case acronym_matches(needle, name) {
            True -> 50
            False ->
              case string.contains(id, needle) {
                True -> 30
                False -> 0
              }
          }
      }
  }
}

fn acronym_matches(needle: String, name: String) -> Bool {
  let acronym =
    name
    |> string.split(" ")
    |> list.filter_map(fn(w) { string.first(w) })
    |> string.join("")
  string.starts_with(acronym, needle)
}

pub fn view(cfg: LoggerConfig(msg)) -> Element(msg) {
  let matches = search_augments(cfg.catalog, cfg.query) |> list.take(6)

  html.div(
    [
      attribute.class("hg-modal-backdrop"),
      attribute.attribute("data-test-id", "augment-logger-modal"),
    ],
    [
      html.div(
        [
          attribute.class("hg-modal"),
          attribute.attribute("role", "dialog"),
          attribute.attribute("aria-modal", "true"),
          attribute.attribute("aria-label", "Augment logger"),
        ],
        [
          html.div([attribute.class("hg-modal-header")], [
            html.span([attribute.class("num hg-brand")], [
              html.text(
                "AUGMENT LOGGER // " <> domain.stage_to_string(cfg.stage),
              ),
            ]),
            html.div([attribute.class("hg-toolbar")], [
              html.div(
                [
                  attribute.class("hg-stage-tab-group"),
                  attribute.attribute("role", "group"),
                  attribute.attribute("aria-label", "Augment stage"),
                ],
                [
                  stage_tab(Stage21, cfg.stage, cfg.on_select_stage),
                  stage_tab(Stage32, cfg.stage, cfg.on_select_stage),
                  stage_tab(Stage42, cfg.stage, cfg.on_select_stage),
                ],
              ),
              html.button(
                [
                  attribute.class("hg-pill-close"),
                  attribute.attribute("data-test-id", "logger-close-btn"),
                  attribute.attribute("aria-label", "Close"),
                  event.on_click(cfg.on_close),
                ],
                [html.text("x")],
              ),
            ]),
          ]),
          html.div([attribute.class("hg-modal-body")], [
            html.input([
              attribute.class("hg-cmd-input"),
              attribute.attribute("data-test-id", "logger-search-input"),
              attribute.attribute("aria-label", "Search augments"),
              attribute.placeholder(
                "Type augment (e.g. pan) -> [Enter] log pick | [Tab] tag unpicked offer | [Esc] close",
              ),
              attribute.value(cfg.query),
              event.on_input(cfg.on_query_input),
              event.on_keydown(cfg.on_keydown),
            ]),
            case cfg.unpicked_offers {
              [] -> element.none()
              offers ->
                html.div(
                  [
                    attribute.class("hg-pill-row"),
                    attribute.attribute("data-test-id", "logger-unpicked-row"),
                  ],
                  list.map(offers, fn(offer_id) {
                    html.span([attribute.class("hg-pill hg-pill--exclude")], [
                      html.text("unpicked:" <> offer_id),
                      html.button(
                        [
                          attribute.type_("button"),
                          attribute.class("hg-pill-close"),
                          attribute.attribute(
                            "aria-label",
                            "Remove unpicked offer " <> offer_id,
                          ),
                          attribute.attribute(
                            "data-test-id",
                            "logger-remove-unpicked-" <> offer_id,
                          ),
                          event.on_click(cfg.on_remove_unpicked(offer_id)),
                        ],
                        [html.text("×")],
                      ),
                    ])
                  }),
                )
            },
            html.div(
              [
                attribute.class("hg-logger-results"),
                // Results re-render as the query narrows: announce politely.
                attribute.attribute("aria-live", "polite"),
              ],
              list.map(matches, fn(aug) {
                html.div([attribute.class("hg-logger-row")], [
                  html.button(
                    [
                      attribute.class("hg-logger-pick-btn"),
                      attribute.attribute(
                        "data-test-id",
                        "logger-pick-" <> aug.api_name,
                      ),
                      event.on_click(cfg.on_pick_augment(aug.api_name)),
                    ],
                    [
                      html.span([], [html.text(aug.name)]),
                      html.span([attribute.class("num hg-muted")], [
                        html.text(string.uppercase(aug.tier)),
                      ]),
                    ],
                  ),
                  html.button(
                    [
                      attribute.class("hg-tab"),
                      attribute.attribute(
                        "data-test-id",
                        "logger-offer-" <> aug.api_name,
                      ),
                      event.on_click(cfg.on_add_unpicked(aug.api_name)),
                    ],
                    [html.text("+OFFER")],
                  ),
                ])
              }),
            ),
            html.div([attribute.class("hg-modal-footer")], [
              primitives.kbd_hint("Enter"),
              html.span([attribute.class("hg-muted")], [html.text("Log pick")]),
              primitives.kbd_hint("Tab"),
              html.span([attribute.class("hg-muted")], [
                html.text("Tag unpicked offer"),
              ]),
              primitives.kbd_hint("Esc"),
              html.span([attribute.class("hg-muted")], [html.text("Close")]),
            ]),
          ]),
        ],
      ),
    ],
  )
}

fn stage_tab(
  stage: AugmentStage,
  active: AugmentStage,
  on_select: fn(AugmentStage) -> msg,
) -> Element(msg) {
  let label = domain.stage_to_string(stage)
  primitives.pivot_tab(label, stage == active, on_select(stage))
}
