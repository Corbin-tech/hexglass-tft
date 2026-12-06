import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type ExplorerQuery, type PivotDimension, ByCarryTrio, ByHolder,
}
import hexglass/explorer_query
import hexglass/stats
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/mascot.{type LumenPose}

pub fn clean_sample_chip(
  query: ExplorerQuery,
  test_id: String,
  on_toggle: msg,
) -> Element(msg) {
  let active = list.any(query.filters, explorer_query.is_clean_sample)
  let disabled =
    !active && !result.is_ok(explorer_query.clean_sample_filter(query.filters))
  let label = case active {
    True -> "true"
    False -> "false"
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class("hg-tab"),
      attribute.attribute("aria-pressed", label),
      attribute.attribute("data-test-id", test_id),
      attribute.disabled(disabled),
      attribute.title(case disabled {
        True -> "Keep at most one unit filter to apply Clean sample"
        False ->
          "No artifacts, radiants, or emblems; a selected holder must have exactly 3 items"
      }),
      event.on_click(on_toggle),
    ],
    [
      html.text(case active {
        True -> "Clean sample: On"
        False -> "Clean sample"
      }),
    ],
  )
}

pub type DeltaTone {
  StrongGain
  Gain
  Neutral
  Loss
  HeavyLoss
}

pub fn classify_delta(delta: Float) -> DeltaTone {
  case delta {
    d if d <=. -0.35 -> StrongGain
    d if d <=. -0.1 -> Gain
    d if d >=. 0.35 -> HeavyLoss
    d if d >=. 0.1 -> Loss
    _ -> Neutral
  }
}

fn delta_tone_class(tone: DeltaTone) -> String {
  case tone {
    StrongGain -> "num hg-delta hg-delta--strong-gain"
    Gain -> "num hg-delta hg-delta--gain"
    Neutral -> "num hg-delta hg-delta--neutral"
    Loss -> "num hg-delta hg-delta--loss"
    HeavyLoss -> "num hg-delta hg-delta--heavy-loss"
  }
}

pub fn delta_badge(delta: Float) -> Element(msg) {
  let tone = classify_delta(delta)
  let prefix = case delta >. 0.0 {
    True -> "+"
    False -> ""
  }
  html.span([attribute.class(delta_tone_class(tone))], [
    html.text(prefix <> format_2dp(delta)),
  ])
}

pub fn stat_cell(value: Float) -> Element(msg) {
  html.td([attribute.class("num")], [html.text(format_2dp(value))])
}

pub fn pct_cell(value: Float) -> Element(msg) {
  html.td([attribute.class("num")], [html.text(format_2dp(value) <> "%")])
}

/// T-134: Percentage rate cell showing point estimate with 95% Wilson lower
/// bound in the accessible tooltip (and inline `lb` readout when n > 0).
pub fn pct_wilson_cell(rate_pct: Float, sample_size: Int) -> Element(msg) {
  let #(lo, hi) = stats.wilson_interval_pct(rate_pct, sample_size)
  let tip =
    format_2dp(rate_pct)
    <> "% (95% Wilson CI: "
    <> format_2dp(lo)
    <> "%–"
    <> format_2dp(hi)
    <> "%, LB "
    <> format_2dp(lo)
    <> "%, n="
    <> int.to_string(sample_size)
    <> ")"
  html.td([attribute.class("num"), attribute.attribute("title", tip)], [
    html.text(format_2dp(rate_pct) <> "%"),
  ])
}

/// T-134: Benjamini-Hochberg FDR survivor badge (`q = 0.05`).
pub fn above_noise_chip() -> Element(msg) {
  html.span(
    [
      attribute.class("num hg-badge-live"),
      attribute.attribute("data-test-id", "bh-above-noise"),
      attribute.attribute(
        "title",
        "Statistically significant after Benjamini-Hochberg FDR control (q = 0.05)",
      ),
    ],
    [html.text("✓ above noise")],
  )
}

pub fn low_sample_row_class(sample_size: Int) -> String {
  case stats.is_low_sample(sample_size) {
    True -> "hg-row--low-sample"
    False -> ""
  }
}

/// T-094 & T-134: the crisp LOW badge shown beside `n` when n < 50, carrying
/// the MDE-aware sample explanation in its tooltip.
pub fn low_n_badge(sample_size: Int) -> Element(msg) {
  case stats.is_low_sample(sample_size) {
    True ->
      html.span(
        [
          attribute.class("num hg-low-n-badge"),
          attribute.attribute("title", stats.mde_sample_label(sample_size)),
        ],
        [html.text("LOW")],
      )
    False -> element.none()
  }
}

pub fn pivot_tab(label: String, active: Bool, on_click: msg) -> Element(msg) {
  choice_button(label, active, "", on_click)
}

/// One option in a filter or view group. Announces its selected state; pass
/// "" for `test_id` when the button needs no test hook.
pub fn choice_button(
  label: String,
  active: Bool,
  test_id: String,
  on_click: msg,
) -> Element(msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    with_test_id(test_id, [
      attribute.type_("button"),
      attribute.class(cls),
      attribute.attribute("aria-pressed", bool_str(active)),
      event.on_click(on_click),
    ]),
    [html.text(label)],
  )
}

pub type ActionTone {
  QuietAction
  PrimaryAction
  DangerAction
}

/// A button that does something rather than selecting an option.
pub fn action_button(
  label: String,
  tone: ActionTone,
  test_id: String,
  on_click: msg,
) -> Element(msg) {
  let cls = case tone {
    QuietAction -> "hg-tab"
    PrimaryAction -> "hg-tab hg-tab--primary"
    DangerAction -> "hg-tab hg-tab--danger"
  }
  html.button(
    with_test_id(test_id, [
      attribute.type_("button"),
      attribute.class(cls),
      event.on_click(on_click),
    ]),
    [html.text(label)],
  )
}

/// A single-line text input. `label` is its accessible name; `modifier` adds
/// a layout class ("" for none). Inputs with their own keyboard handling
/// (Explorer query, search dialog, augment logger) stay local.
pub type TextField(msg) {
  TextField(
    label: String,
    test_id: String,
    placeholder: String,
    value: String,
    on_input: fn(String) -> msg,
  )
}

pub fn text_field(field: TextField(msg), modifier: String) -> Element(msg) {
  let class = case modifier {
    "" -> "hg-cmd-input"
    m -> "hg-cmd-input " <> m
  }
  html.input(
    with_test_id(field.test_id, [
      attribute.class(class),
      attribute.attribute("aria-label", field.label),
      attribute.placeholder(field.placeholder),
      attribute.value(field.value),
      event.on_input(field.on_input),
    ]),
  )
}

/// The submit button of a form; the form's `on_submit` handles the action.
pub fn submit_button(label: String, test_id: String) -> Element(msg) {
  html.button(
    with_test_id(test_id, [
      attribute.type_("submit"),
      attribute.class("hg-tab hg-tab--primary"),
    ]),
    [html.text(label)],
  )
}

fn with_test_id(
  test_id: String,
  attrs: List(attribute.Attribute(msg)),
) -> List(attribute.Attribute(msg)) {
  case test_id {
    "" -> attrs
    id -> [attribute.attribute("data-test-id", id), ..attrs]
  }
}

fn bool_str(b: Bool) -> String {
  case b {
    True -> "true"
    False -> "false"
  }
}

pub fn builds_tab(
  query: ExplorerQuery,
  on_select: fn(PivotDimension) -> msg,
) -> Element(msg) {
  gated_pivot_tab(
    "BUILDS",
    "pivot-builds",
    "Add one unit filter to see its 3-item builds",
    query.pivot,
    explorer_query.single_unit_filter_id(query.filters)
      |> option.map(ByCarryTrio),
    on_select,
  )
}

pub fn holders_tab(
  query: ExplorerQuery,
  on_select: fn(PivotDimension) -> msg,
) -> Element(msg) {
  gated_pivot_tab(
    "HOLDERS",
    "pivot-holders",
    "Add one board-wide item filter to see who held it",
    query.pivot,
    explorer_query.single_board_item_filter_id(query.filters)
      |> option.map(ByHolder),
    on_select,
  )
}

fn gated_pivot_tab(
  label: String,
  test_id: String,
  hint: String,
  current: PivotDimension,
  target: option.Option(PivotDimension),
  on_select: fn(PivotDimension) -> msg,
) -> Element(msg) {
  let attributes = case target {
    Some(pivot) -> {
      let cls = case pivot == current {
        True -> "hg-tab hg-tab--active"
        False -> "hg-tab"
      }
      [attribute.class(cls), event.on_click(on_select(pivot))]
    }
    None -> [
      attribute.class("hg-tab"),
      attribute.disabled(True),
      attribute.title(hint),
    ]
  }
  html.button([attribute.attribute("data-test-id", test_id), ..attributes], [
    html.text(label),
  ])
}

pub fn filter_pill(
  label: String,
  is_exclude: Bool,
  on_remove: msg,
) -> Element(msg) {
  let cls = case is_exclude {
    True -> "hg-pill hg-pill--exclude"
    False -> "hg-pill"
  }
  html.span([attribute.class(cls)], [
    html.text(label),
    html.button(
      [
        attribute.class("hg-pill-close"),
        attribute.attribute("aria-label", "Remove " <> label),
        event.on_click(on_remove),
      ],
      [html.text("x")],
    ),
  ])
}

pub fn kbd_hint(keys: String) -> Element(msg) {
  html.kbd([attribute.class("hg-kbd")], [html.text(keys)])
}

pub fn format_2dp(value: Float) -> String {
  let scaled = float.round(value *. 100.0)
  let abs_val = int.absolute_value(scaled)
  let whole = abs_val / 100
  let frac = abs_val % 100
  let sign = case scaled < 0 {
    True -> "-"
    False -> ""
  }
  let frac_str = case frac < 10 {
    True -> "0" <> int.to_string(frac)
    False -> int.to_string(frac)
  }
  sign <> int.to_string(whole) <> "." <> frac_str
}

/// Bayesian-shrunk placement cell with accessible tooltip showing raw vs
/// shrunk math, the 95% confidence half-width and the conservative
/// worst-case shrunk place (Category 2 audit polish item 4).
pub fn shrunk_stat_cell(
  raw_place: Float,
  shrunk_place: Float,
  sample_size: Int,
  ci95: Float,
  worst_case: Float,
) -> Element(msg) {
  let tip =
    "Raw: "
    <> format_2dp(raw_place)
    <> " | Adjusted (n="
    <> int.to_string(sample_size)
    <> "): "
    <> format_2dp(shrunk_place)
    <> " | 95% CI ±"
    <> format_2dp(ci95)
    <> " | Worst-case "
    <> format_2dp(worst_case)
  html.td([attribute.class("num"), attribute.attribute("title", tip)], [
    html.text(format_2dp(shrunk_place)),
  ])
}

/// Quantized 10-segment placement distribution micro-bar (Win / Top4 / Bot4)
/// using pure CSS token classes (zero inline styles, zero gradients).
pub fn placement_bar(top4_rate: Float, win_rate: Float) -> Element(msg) {
  let win_segs = clamp_segs(float.round(win_rate /. 10.0))
  let top4_total = clamp_segs(float.round(top4_rate /. 10.0))
  let top4_segs = int.max(top4_total, win_segs)
  let tip =
    "Win: "
    <> format_2dp(win_rate)
    <> "% | Top 4: "
    <> format_2dp(top4_rate)
    <> "%"

  let segs = build_bar_segments(0, win_segs, top4_segs, [])
  html.span(
    [attribute.class("hg-pbar"), attribute.attribute("title", tip)],
    segs,
  )
}

fn clamp_segs(n: Int) -> Int {
  case n {
    x if x < 0 -> 0
    x if x > 10 -> 10
    x -> x
  }
}

fn build_bar_segments(
  idx: Int,
  win_segs: Int,
  top4_segs: Int,
  acc: List(Element(msg)),
) -> List(Element(msg)) {
  case idx >= 10 {
    True -> acc
    False -> {
      let cls = case idx < win_segs, idx < top4_segs {
        True, _ -> "hg-pbar-seg hg-pbar-seg--win"
        False, True -> "hg-pbar-seg hg-pbar-seg--top4"
        False, False -> "hg-pbar-seg hg-pbar-seg--bot4"
      }
      let next = build_bar_segments(idx + 1, win_segs, top4_segs, acc)
      [html.span([attribute.class(cls)], []), ..next]
    }
  }
}

/// Branded Lumen empty/loading state card (T-038).
pub fn lumen_empty_state(
  pose: LumenPose,
  title: String,
  subtitle: String,
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-empty-state"),
      attribute.attribute("data-test-id", "lumen-empty-state"),
      // Loading and empty states must be announced to assistive tech.
      attribute.attribute("role", "status"),
      attribute.attribute("aria-live", "polite"),
    ],
    [
      mascot.lumen_companion(pose),
      html.div([attribute.class("hg-empty-state-copy")], [
        html.span([attribute.class("num hg-empty-state-title")], [
          html.text(title),
        ]),
        html.span([attribute.class("hg-muted")], [html.text(subtitle)]),
      ]),
    ],
  )
}

pub fn refresh_indicator() -> Element(msg) {
  html.span(
    [
      attribute.class("num hg-refresh-indicator"),
      attribute.attribute("role", "status"),
      attribute.attribute("data-test-id", "refresh-indicator"),
    ],
    [
      html.span(
        [
          attribute.class("hg-refresh-dot"),
          attribute.attribute("aria-hidden", "true"),
        ],
        [],
      ),
      html.text("SYNCING…"),
    ],
  )
}

pub fn result_skeleton(label: String, rows: Int, columns: Int) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-skel-grid"),
      attribute.attribute("role", "status"),
      attribute.attribute("aria-label", label),
      attribute.attribute("data-test-id", "result-skeleton"),
    ],
    list.repeat(
      html.div(
        [
          attribute.class("hg-skel-row"),
          attribute.attribute("aria-hidden", "true"),
        ],
        [
          html.span([attribute.class("hg-skel")], []),
          ..list.repeat(
            html.span([attribute.class("num hg-skel")], []),
            columns,
          )
        ],
      ),
      rows,
    ),
  )
}

pub type ErrorControls(msg) {
  ErrorControls(hidden: Option(String), on_dismiss: fn(String) -> msg)
}

/// T-108: a failed fetch message with a RETRY button.
pub fn error_strip(
  message: String,
  on_retry: msg,
  controls: ErrorControls(msg),
) -> Element(msg) {
  case controls.hidden {
    Some(hidden) if hidden == message -> element.none()
    _ ->
      html.div(
        [
          attribute.class("hg-error-strip"),
          attribute.attribute("role", "alert"),
          attribute.attribute("data-test-id", "panel-error"),
        ],
        [
          html.span([attribute.class("num")], [html.text(message)]),
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-error-retry"),
              attribute.attribute("data-test-id", "panel-retry"),
              event.on_click(on_retry),
            ],
            [html.text("RETRY")],
          ),
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-pill-close"),
              attribute.attribute("aria-label", "Dismiss error"),
              attribute.attribute("data-test-id", "panel-dismiss"),
              event.on_click(controls.on_dismiss(message)),
            ],
            [html.text("×")],
          ),
        ],
      )
  }
}

/// Short label for a unit's comp role (T-125). The parent column sets the
/// role color.
pub fn role_tag(role: String) -> Element(msg) {
  let label = case role {
    "ad_carry" -> "AD"
    "ap_carry" -> "AP"
    "tank" -> "TANK"
    "util" -> "UTIL"
    _ -> ""
  }
  case label {
    "" -> element.none()
    _ ->
      html.span(
        [attribute.class("hg-role-tag"), attribute.title(role_title(role))],
        [
          html.span(
            [
              attribute.class("hg-role-pip"),
              attribute.attribute("aria-hidden", "true"),
            ],
            [],
          ),
          html.text(label),
        ],
      )
  }
}

/// Column heading for a core unit in a lineup: the role spelled out, colored by
/// the surrounding `hg-role--*` class. Units without a role render nothing.
pub fn role_heading(role: String) -> Element(msg) {
  let label = case role {
    "ad_carry" -> "AD CARRY"
    "ap_carry" -> "AP CARRY"
    "tank" -> "TANK"
    "util" -> "UTILITY"
    _ -> ""
  }
  case label {
    "" -> element.none()
    _ -> html.span([attribute.class("hg-role-heading")], [html.text(label)])
  }
}

fn role_title(role: String) -> String {
  case role {
    "ad_carry" -> "AD carry"
    "ap_carry" -> "AP carry"
    "tank" -> "Main tank"
    _ -> "Utility"
  }
}

/// T-154: one chip per game mode (domain.game_modes), shared by Explorer,
/// Comps and the profile. Test IDs: `mode-all`, `mode-double-up`, ...
pub fn game_mode_chips(
  active: domain.GameMode,
  on_select: fn(domain.GameMode) -> msg,
) -> Element(msg) {
  html.div(
    [attribute.class("hg-scope-group hg-segmented")],
    list.map(domain.game_modes, fn(mode) {
      let is_active = mode == active
      html.button(
        [
          attribute.class(case is_active {
            True -> "hg-tab hg-tab--active"
            False -> "hg-tab"
          }),
          attribute.attribute("aria-pressed", case is_active {
            True -> "true"
            False -> "false"
          }),
          attribute.attribute(
            "data-test-id",
            "mode-"
              <> string.replace(domain.game_mode_to_string(mode), "_", "-"),
          ),
          event.on_click(on_select(mode)),
        ],
        [html.text(domain.game_mode_label(mode))],
      )
    }),
  )
}

/// T-154: honest empty state for a queue with no synced matches. Never
/// shows numbers (no synthesized rows).
pub fn queue_empty_state(mode: domain.GameMode) -> Element(msg) {
  html.div([attribute.attribute("data-test-id", "queue-empty-state")], [
    lumen_empty_state(
      mascot.LumenSleeping,
      "NO " <> domain.game_mode_label(mode) <> " MATCHES SYNCED YET",
      "Hexglass shows real matches only. None in this scope come from the "
        <> domain.game_mode_label(mode)
        <> " queue yet.",
    ),
  ])
}

/// Shared modal dialog shell: one place for the dialog role, modality and
/// accessible name. `modifier` is an extra `hg-modal--*` class or "".
pub fn dialog(
  label: String,
  modifier: String,
  children: List(Element(msg)),
) -> Element(msg) {
  let class = case modifier {
    "" -> "hg-modal"
    m -> "hg-modal " <> m
  }
  html.div(
    [
      attribute.class(class),
      attribute.attribute("role", "dialog"),
      attribute.attribute("aria-modal", "true"),
      attribute.attribute("aria-label", label),
    ],
    children,
  )
}

/// A labelled filter: the caption names what the segmented control changes.
pub fn filter_field(label: String, control: Element(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-filter-field"),
      attribute.attribute("role", "group"),
      attribute.attribute("aria-label", label),
    ],
    [
      html.span(
        [
          attribute.class("hg-filter-label"),
          attribute.attribute("aria-hidden", "true"),
        ],
        [html.text(label)],
      ),
      control,
    ],
  )
}
