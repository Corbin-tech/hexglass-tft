import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/augment_tiers
import hexglass/domain.{type MatchHistoryEntry, type PlayerProfileResponse}
import hexglass/match_recap
import hexglass/player_review.{
  type ClimbPoint, type PlayedTraitStat, type PlayedUnitStat, type ReviewAxis,
}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg
import lustre/event
import ui/glyphs.{
  type Glyph, GlyphConsistency, GlyphEcon, GlyphExec, GlyphFlex, GlyphItems,
  GlyphTempo,
}
import ui/icons
import ui/mascot.{LumenFocused, LumenObservant, LumenSleeping}
import ui/primitives

pub type ProfileConfig(msg) {
  ProfileConfig(
    riot_id_input: String,
    region: String,
    profile: Option(PlayerProfileResponse),
    loading: Bool,
    error: Option(String),
    on_riot_id_input: fn(String) -> msg,
    on_select_region: fn(String) -> msg,
    on_connect: msg,
    /// T-100: the stored local player, and the action that stores the
    /// current Riot ID as the local player.
    local_profile: Option(String),
    on_set_local: msg,
    on_explore_unit: fn(String) -> msg,
    on_review_match: fn(MatchHistoryEntry) -> msg,
    on_open_manual_section: fn(String) -> msg,
    /// T-154: queue filter for the match history.
    queue: domain.GameMode,
    on_select_queue: fn(domain.GameMode) -> msg,
    /// T-131: connected accounts and the connect flows.
    identity: Option(domain.LocalIdentity),
    dev_key: String,
    identity_notice: Option(String),
    icon_challenge: Option(#(String, Int)),
    lcu_offer: Option(#(String, String, String)),
    on_dev_key_input: fn(String) -> msg,
    on_start_icon: fn(String) -> msg,
    on_check_icon: fn(String) -> msg,
    on_accept_lcu: msg,
    on_dismiss_lcu: msg,
    dev_key_saved: Bool,
    dev_key_expired: Bool,
    /// Only the desktop app has an OS keychain to save the key in.
    can_remember_key: Bool,
    on_remember_key: msg,
    on_forget_key: msg,
  )
}

pub fn view(cfg: ProfileConfig(msg)) -> Element(msg) {
  html.section(
    [
      attribute.class("hg-comps-wrap"),
      attribute.attribute("data-test-id", "player-profile-view"),
    ],
    [
      html.div([attribute.class("hg-comps-toolbar")], [
        html.form(
          [
            attribute.class("hg-profile-connect-form"),
            event.on_submit(fn(_) { cfg.on_connect }),
          ],
          [
            html.span([attribute.class("num hg-section-label")], [
              html.text("RIOT ACCOUNT"),
            ]),
            html.input([
              attribute.class("hg-cmd-input hg-profile-id-input"),
              attribute.attribute("data-test-id", "profile-riot-id-input"),
              attribute.attribute("aria-label", "Riot ID"),
              attribute.placeholder("GameName#TAG (e.g. HexPlayer#NA1)"),
              attribute.value(cfg.riot_id_input),
              event.on_input(cfg.on_riot_id_input),
            ]),
            html.button(
              [
                attribute.type_("submit"),
                attribute.class("hg-tab hg-tab--active"),
                attribute.attribute("data-test-id", "profile-connect-btn"),
              ],
              // Looking a player up is never a login (T-130/T-131).
              [html.text("LOOK UP")],
            ),
            html.button(
              [
                attribute.type_("button"),
                attribute.class("hg-tab"),
                attribute.attribute("data-test-id", "profile-set-local"),
                attribute.attribute(
                  "title",
                  "Connect this Riot ID to your local profile (your key resolves it; your personal ledger then uses it)",
                ),
                event.on_click(cfg.on_set_local),
              ],
              [html.text("CONNECT AS MINE")],
            ),
            case cfg.local_profile {
              Some(name) ->
                html.span([attribute.class("num hg-muted")], [
                  html.text("MY PROFILE · " <> name),
                ])
              None -> element.none()
            },
          ],
        ),
        html.div(
          [attribute.class("hg-scope-group")],
          list.map(domain.platform_regions, fn(reg) {
            primitives.pivot_tab(
              reg,
              cfg.region == reg,
              cfg.on_select_region(reg),
            )
          }),
        ),
      ]),
      html.div([attribute.class("hg-profile-body")], [
        view_accounts_card(cfg),
        case cfg.profile {
          None ->
            case cfg.loading {
              True ->
                primitives.lumen_empty_state(
                  LumenFocused,
                  "SYNCING RIOT LEDGER",
                  "Loading Set 19 match history and "
                    <> string.lowercase(player_review.axis_label())
                    <> " performance review...",
                )
              False ->
                primitives.lumen_empty_state(
                  LumenObservant,
                  "CONNECT RIOT ID",
                  case cfg.error {
                    Some(msg) -> msg
                    None ->
                      "Enter your Riot ID (GameName#TAG) to load your Set 19 match history ledger."
                  },
                )
            }
          Some(full) -> {
            // T-154: scope the history by queue; a queue with no synced
            // matches shows an honest empty state, never numbers.
            let matches = case cfg.queue {
              domain.AllModes -> full.matches
              q ->
                list.filter(full.matches, fn(m) {
                  domain.game_mode_from_queue_id(m.queue_id) == q
                })
            }
            let resp = domain.PlayerProfileResponse(..full, matches: matches)
            let chips =
              primitives.game_mode_chips(cfg.queue, cfg.on_select_queue)
            let results = case cfg.queue != domain.AllModes && matches == [] {
              True ->
                element.fragment([
                  chips,
                  primitives.queue_empty_state(cfg.queue),
                ])
              False ->
                element.fragment([
                  chips,
                  {
                    let review =
                      player_review.analyze(resp.matches, resp.summary.lp)
                    element.fragment([
                      view_summary_strip(resp, review.overall_grade),
                      case match_recap.latest(resp.matches) {
                        Ok(r) -> view_match_recap(r, cfg.on_explore_unit)
                        Error(_) -> element.none()
                      },
                      html.div([attribute.class("hg-review-grid")], [
                        view_review_axes_card(
                          review.axes,
                          review.overall_grade,
                          cfg.on_open_manual_section,
                        ),
                        view_climb_graph_card(review.climb),
                      ]),
                      view_most_played_grid(
                        review.top_units,
                        review.top_traits,
                        cfg.on_explore_unit,
                      ),
                      case resp.matches {
                        [] ->
                          primitives.lumen_empty_state(
                            LumenSleeping,
                            "NO SET 19 MATCHES YET",
                            "Play a Set 19 game or connect a Riot ID to populate your ledger.",
                          )
                        matches ->
                          html.div(
                            [
                              attribute.class("hg-comps-list"),
                              attribute.attribute(
                                "data-test-id",
                                "profile-match-list",
                              ),
                            ],
                            list.map(matches, fn(m) {
                              view_match_card(m, cfg.on_review_match)
                            }),
                          )
                      },
                    ])
                  },
                ])
            }
            element.fragment([
              case cfg.loading {
                True -> primitives.refresh_indicator()
                False -> element.none()
              },
              html.div(
                [
                  attribute.classes([#("hg-refreshing", cfg.loading)]),
                  attribute.aria_busy(cfg.loading),
                ],
                [results],
              ),
            ])
          }
        },
      ]),
    ],
  )
}

fn view_summary_strip(
  resp: PlayerProfileResponse,
  overall_grade: String,
) -> Element(msg) {
  let s = resp.summary
  html.div(
    [
      attribute.class("hg-profile-kpi-strip"),
      attribute.attribute("data-test-id", "profile-summary-strip"),
    ],
    [
      html.div([attribute.class("hg-profile-identity")], [
        icons.grade_crest(overall_grade),
        html.span([attribute.class("hg-detail-title")], [
          html.text(s.game_name <> "#" <> s.tag_line),
        ]),
        html.span([attribute.class("num hg-rank-pill")], [
          // T-090: rank and LP come only from Riot; "—" means unknown.
          html.text(case s.rank_label {
            "—" -> s.region <> " · UNRANKED / UNKNOWN"
            label ->
              s.region
              <> " · "
              <> label
              <> " · "
              <> int.to_string(s.lp)
              <> " LP"
          }),
        ]),
      ]),
      html.div([attribute.class("hg-comp-stats")], [
        stat_col("GAMES", int.to_string(s.games)),
        // Zero games has no measured AVG/TOP4/WIN: render em-dashes, not
        // fabricated 0.00 precision (matches the HOME zero-cohort rule).
        stat_col("AVG", case s.games == 0 {
          True -> "—"
          False -> primitives.format_2dp(s.avg_place)
        }),
        stat_col("TOP4", case s.games == 0 {
          True -> "—"
          False -> primitives.format_2dp(s.top4_rate) <> "%"
        }),
        stat_col("WIN", case s.games == 0 {
          True -> "—"
          False -> primitives.format_2dp(s.win_rate) <> "%"
        }),
      ]),
    ],
  )
}

fn view_review_axes_card(
  axes: List(ReviewAxis),
  overall_grade: String,
  on_open_manual_section: fn(String) -> msg,
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "profile-review-card"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("HEXGLASS REVIEW // " <> player_review.axis_label()),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text("OVERALL " <> overall_grade),
        ]),
      ]),
      html.div(
        [attribute.class("hg-axis-list")],
        list.map(axes, fn(axis) { view_axis_row(axis, on_open_manual_section) }),
      ),
    ],
  )
}

fn axis_manual_section(label: String) -> String {
  case string.uppercase(label) {
    "ECONOMY" -> "01"
    "TEMPO" -> "02"
    "ITEMS" -> "10"
    "FLEX" -> "08"
    "EXECUTION" -> "05"
    "CONSISTENCY" -> "07"
    _ -> "01"
  }
}

fn view_axis_row(
  axis: ReviewAxis,
  on_open_manual_section: fn(String) -> msg,
) -> Element(msg) {
  let filled = int.max(1, int.min(10, axis.score / 10))
  let section_idx = axis_manual_section(axis.label)
  let segments =
    [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    |> list.map(fn(i) {
      let cls = case i <= filled {
        True ->
          case axis.grade {
            "S" -> "hg-pbar-seg hg-pbar-seg--win"
            "A" | "B" -> "hg-pbar-seg hg-pbar-seg--top4"
            _ -> "hg-pbar-seg hg-pbar-seg--bot4"
          }
        False -> "hg-pbar-seg hg-pbar-seg--bot4"
      }
      html.span([attribute.class(cls)], [])
    })

  html.div([attribute.class("hg-axis-row")], [
    html.div([attribute.class("hg-axis-head")], [
      icons.grade_crest(axis.grade),
      html.span([attribute.class("hg-axis-icon")], [
        glyphs.icon(axis_glyph(axis.label)),
      ]),
      html.span([attribute.class("num hg-comp-name")], [html.text(axis.label)]),
      html.span([attribute.class("num hg-muted")], [
        html.text(int.to_string(axis.score) <> "/100"),
      ]),
    ]),
    html.div([attribute.class("hg-axis-right")], [
      html.span([attribute.class("hg-muted")], [html.text(axis.detail)]),
      html.span([attribute.class("hg-pbar")], segments),
      html.button(
        [
          attribute.type_("button"),
          attribute.class("hg-tab num"),
          attribute.attribute(
            "data-test-id",
            "axis-manual-" <> string.lowercase(axis.label),
          ),
          attribute.attribute(
            "title",
            "Open Field Manual section " <> section_idx,
          ),
          event.on_click(on_open_manual_section(section_idx)),
        ],
        [html.text("FIELD MANUAL")],
      ),
    ]),
  ])
}

fn view_climb_graph_card(climb: List(ClimbPoint)) -> Element(msg) {
  let #(min_lp, max_lp, start_lp, end_lp) = case climb {
    [] -> #(0, 100, 0, 0)
    [first, ..] -> {
      let lps = list.map(climb, fn(p) { p.cumulative_lp })
      let lo = list.fold(lps, first.cumulative_lp, int.min)
      let hi = list.fold(lps, first.cumulative_lp, int.max)
      let last_lp = case list.last(lps) {
        Ok(v) -> v
        Error(_) -> first.cumulative_lp
      }
      #(int.max(0, lo - 20), hi + 20, first.cumulative_lp, last_lp)
    }
  }
  let span = int.max(1, max_lp - min_lp)
  let count = list.length(climb)
  let coords =
    list.index_map(climb, fn(pt, idx) {
      let x = case count <= 1 {
        True -> 150
        False -> 16 + idx * 268 / { count - 1 }
      }
      let y = 96 - { pt.cumulative_lp - min_lp } * 80 / span
      #(x, y, pt)
    })

  let polyline_points =
    coords
    |> list.map(fn(c) { int.to_string(c.0) <> "," <> int.to_string(c.1) })
    |> string.join(" ")

  let net_delta = end_lp - start_lp
  let delta_label = case net_delta >= 0 {
    True -> "+" <> int.to_string(net_delta) <> " LP"
    False -> int.to_string(net_delta) <> " LP"
  }

  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "profile-climb-graph"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("EST. LP TREND · FROM PLACEMENTS"),
        ]),
        html.span([attribute.class("num hg-rank-pill")], [
          html.text(delta_label),
        ]),
      ]),
      case climb {
        [] ->
          html.span([attribute.class("hg-muted")], [
            html.text("Play Set 19 games to see an estimated LP trend."),
          ])
        _ ->
          svg.svg(
            [
              attribute.class("hg-climb-svg"),
              attribute.attribute("viewBox", "0 0 300 112"),
              attribute.attribute("role", "img"),
              attribute.attribute(
                "aria-label",
                "Estimated LP trend across "
                  <> int.to_string(count)
                  <> " games: "
                  <> delta_label,
              ),
            ],
            [
              svg.polyline([
                attribute.class("hg-climb-line"),
                attribute.attribute("fill", "none"),
                attribute.attribute("points", polyline_points),
              ]),
              ..list.map(coords, fn(c) {
                let #(x, y, pt) = c
                let dot_cls = case pt.placement {
                  1 -> "hg-climb-dot hg-climb-dot--win"
                  p if p <= 4 -> "hg-climb-dot hg-climb-dot--top4"
                  _ -> "hg-climb-dot hg-climb-dot--bot4"
                }
                svg.circle([
                  attribute.class(dot_cls),
                  attribute.attribute("cx", int.to_string(x)),
                  attribute.attribute("cy", int.to_string(y)),
                  attribute.attribute("r", "3.5"),
                ])
              })
            ],
          )
      },
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-muted")], [
          html.text("START ~" <> int.to_string(start_lp) <> " LP"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text("NOW ~" <> int.to_string(end_lp) <> " LP"),
        ]),
      ]),
    ],
  )
}

fn view_most_played_grid(
  units: List(PlayedUnitStat),
  traits: List(PlayedTraitStat),
  on_explore_unit: fn(String) -> msg,
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-review-grid"),
      attribute.attribute("data-test-id", "profile-most-played"),
    ],
    [
      html.div([attribute.class("hg-detail-card")], [
        html.div([attribute.class("hg-hud-card-head")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("MOST-PLAYED UNITS"),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text("CLICK TO EXPLORE"),
          ]),
        ]),
        html.div(
          [attribute.class("hg-most-played-list")],
          list.map(units, fn(u) {
            html.button(
              [
                attribute.class(
                  "hg-played-row " <> primitives.low_sample_row_class(u.games),
                ),
                attribute.attribute("data-test-id", "played-unit-" <> u.unit_id),
                event.on_click(on_explore_unit(u.unit_id)),
              ],
              [
                html.span([attribute.class("hg-entity-cell")], [
                  icons.unit_portrait(u.name, "", u.cost, 1),
                  html.span([attribute.class("hg-comp-name")], [
                    html.text(u.name),
                  ]),
                ]),
                html.span([attribute.class("num hg-played-metrics")], [
                  html.text(
                    int.to_string(u.games)
                    <> "g · "
                    <> primitives.format_2dp(u.avg_place)
                    <> " avg · "
                    <> primitives.format_2dp(u.top4_rate)
                    <> "% T4",
                  ),
                ]),
              ],
            )
          }),
        ),
      ]),
      html.div([attribute.class("hg-detail-card")], [
        html.div([attribute.class("hg-hud-card-head")], [
          html.span([attribute.class("num hg-section-label")], [
            html.text("MOST-PLAYED TRAITS"),
          ]),
        ]),
        html.div(
          [attribute.class("hg-most-played-list")],
          list.map(traits, fn(t) {
            html.div(
              [
                attribute.class(
                  "hg-played-row " <> primitives.low_sample_row_class(t.games),
                ),
              ],
              [
                html.span([attribute.class("hg-comp-name")], [html.text(t.name)]),
                html.span([attribute.class("num hg-played-metrics")], [
                  html.text(
                    int.to_string(t.games)
                    <> "g · "
                    <> primitives.format_2dp(t.avg_place)
                    <> " avg · "
                    <> primitives.format_2dp(t.top4_rate)
                    <> "% T4",
                  ),
                ]),
              ],
            )
          }),
        ),
      ]),
    ],
  )
}

fn view_match_card(
  m: MatchHistoryEntry,
  on_review_match: fn(MatchHistoryEntry) -> msg,
) -> Element(msg) {
  let place_cls = case m.placement {
    1 -> "num hg-place-badge hg-place-badge--win"
    p if p <= 4 -> "num hg-place-badge hg-place-badge--top4"
    _ -> "num hg-place-badge hg-place-badge--bot4"
  }

  html.article(
    [
      attribute.class("hg-comp-card"),
      attribute.attribute("data-test-id", "match-row-" <> m.match_id),
    ],
    [
      html.div([attribute.class("hg-match-row")], [
        html.div([attribute.class("hg-match-meta")], [
          html.span([attribute.class(place_cls)], [
            html.text("#" <> int.to_string(m.placement)),
          ]),
          html.div([attribute.class("hg-comp-title-block")], [
            html.span([attribute.class("num hg-comp-name")], [
              html.text("PATCH " <> m.patch),
            ]),
            html.span([attribute.class("num hg-muted")], [
              html.text(m.match_id),
            ]),
            html.button(
              [
                attribute.class("hg-tab"),
                attribute.attribute(
                  "data-test-id",
                  "review-match-" <> m.match_id,
                ),
                event.on_click(on_review_match(m)),
              ],
              [html.text("REVIEW ->")],
            ),
          ]),
        ]),
        html.div(
          [attribute.class("hg-comp-units")],
          list.map(m.units, fn(u) {
            html.div([attribute.class("hg-comp-unit-col")], [
              icons.unit_portrait(u.name, "", u.cost, u.star_level),
              case u.items {
                [] -> element.none()
                items ->
                  icons.bis_item_strip(list.map(items, fn(it) { #(it, "") }))
              },
            ])
          }),
        ),
        html.div([attribute.class("hg-match-extras")], [
          html.div(
            [attribute.class("hg-comp-traits")],
            list.map(m.traits, fn(t) {
              icons.trait_badge(t.name, "", t.tier_level)
            }),
          ),
          case m.augments {
            [] -> element.none()
            augs ->
              html.div(
                [attribute.class("hg-comp-traits")],
                list.map(augs, fn(a) {
                  case augment_tiers.lookup_tier(a) {
                    Some(entry) -> {
                      let tier = case entry.rarity {
                        "prismatic" -> icons.PrismaticBadge
                        "gold" -> icons.GoldBadge
                        _ -> icons.SilverBadge
                      }
                      icons.augment_badge(entry.name, "", tier)
                    }
                    None ->
                      html.span([attribute.class("hg-pill")], [html.text(a)])
                  }
                }),
              )
          },
        ]),
      ]),
    ],
  )
}

fn axis_glyph(label: String) -> Glyph {
  case string.uppercase(label) {
    "ECONOMY" -> GlyphEcon
    "ITEMS" -> GlyphItems
    "FLEX" -> GlyphFlex
    "EXECUTION" -> GlyphExec
    "CONSISTENCY" -> GlyphConsistency
    _ -> GlyphTempo
  }
}

fn stat_col(label: String, value: String) -> Element(msg) {
  html.div([attribute.class("hg-comp-stat")], [
    html.span([attribute.class("num hg-muted")], [html.text(label)]),
    html.span([attribute.class("num")], [html.text(value)]),
  ])
}

/// T-152: post-game recap of the newest match (computed from the stored
/// board after the game; never live). Leaks are tagged RULE or HEURISTIC.
fn view_match_recap(
  r: match_recap.MatchRecap,
  on_explore_unit: fn(String) -> msg,
) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "profile-match-recap"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("LATEST MATCH RECAP"),
        ]),
        html.span([attribute.class("num")], [
          html.text("#" <> int.to_string(r.placement)),
        ]),
        html.span(
          [
            attribute.class("num hg-muted"),
            attribute.title("LP change per match is not tracked yet"),
          ],
          [html.text("LP Δ —")],
        ),
      ]),
      html.div(
        [attribute.class("hg-recap-board")],
        list.map(r.units, fn(u) {
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-recap-unit"),
              attribute.title(
                u.name
                <> " · "
                <> int.to_string(list.length(u.items))
                <> " items",
              ),
              event.on_click(on_explore_unit(u.unit_id)),
            ],
            [
              icons.unit_portrait(u.name, "", u.cost, u.star_level),
              case u.items {
                [] -> element.none()
                items ->
                  icons.bis_item_strip(list.map(items, fn(i) { #(i, "") }))
              },
            ],
          )
        }),
      ),
      html.div(
        [attribute.class("hg-comp-traits")],
        list.map(r.active_traits, fn(t) { icons.trait_badge(t.0, "", t.1) }),
      ),
      html.div([attribute.class("hg-recap-leaks")], case r.leaks {
        [] -> [
          html.span([attribute.class("hg-muted")], [
            html.text("No leaks found on the final board."),
          ]),
        ]
        leaks ->
          list.map(leaks, fn(l) {
            html.div(
              [
                attribute.class("hg-recap-leak"),
                attribute.attribute("data-test-id", "recap-leak"),
              ],
              [
                html.span([attribute.class("num hg-low-n-badge")], [
                  html.text(case l.kind {
                    match_recap.RuleLeak -> "RULE"
                    match_recap.HeuristicLeak -> "HEURISTIC"
                  }),
                ]),
                html.span([attribute.class("hg-comp-name")], [
                  html.text(l.title),
                ]),
                html.span([attribute.class("hg-muted")], [html.text(l.detail)]),
              ],
            )
          })
      }),
    ],
  )
}

/// T-131: the active profile's connected accounts, the optional dev key, the
/// icon challenge and the League-client offer. Connecting is always an
/// explicit button; viewing a profile never connects it.
fn view_accounts_card(cfg: ProfileConfig(msg)) -> Element(msg) {
  let accounts = case cfg.identity {
    Some(i) -> i.accounts
    None -> []
  }
  html.div(
    [
      attribute.class("hg-detail-card"),
      attribute.attribute("data-test-id", "profile-accounts-card"),
    ],
    [
      html.div([attribute.class("hg-hud-card-head")], [
        html.span([attribute.class("num hg-section-label")], [
          html.text("CONNECTED ACCOUNTS"),
        ]),
        html.span([attribute.class("num hg-muted")], [
          html.text(int.to_string(list.length(accounts))),
        ]),
      ]),
      case cfg.lcu_offer {
        Some(#(game, tag, _)) ->
          html.div(
            [
              attribute.class("hg-cond-note"),
              attribute.attribute("data-test-id", "lcu-offer"),
              attribute.attribute("role", "status"),
            ],
            [
              html.text(
                "Hexglass found "
                <> game
                <> "#"
                <> tag
                <> " on your League client.",
              ),
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab hg-tab--active"),
                  attribute.attribute("data-test-id", "lcu-offer-connect"),
                  event.on_click(cfg.on_accept_lcu),
                ],
                [html.text("CONNECT")],
              ),
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab"),
                  event.on_click(cfg.on_dismiss_lcu),
                ],
                [html.text("NOT NOW")],
              ),
            ],
          )
        None -> element.none()
      },
      case accounts {
        [] ->
          html.p([attribute.class("hg-muted")], [
            html.text(
              "No accounts yet. Look up your Riot ID, then CONNECT AS MINE. The desktop app can also connect the account logged in to your League client.",
            ),
          ])
        _ ->
          html.div(
            [attribute.class("hg-axis-list")],
            list.map(accounts, fn(a) { view_account_row(a, cfg) }),
          )
      },
      case cfg.icon_challenge {
        Some(#(riot_id, icon)) ->
          html.div(
            [
              attribute.class("hg-cond-note"),
              attribute.attribute("data-test-id", "icon-challenge"),
            ],
            [
              html.text(
                "Set your League profile icon to #"
                <> int.to_string(icon)
                <> " (a free starter icon), then check. You can change it back after.",
              ),
              html.button(
                [
                  attribute.type_("button"),
                  attribute.class("hg-tab hg-tab--active"),
                  attribute.attribute("data-test-id", "icon-challenge-check"),
                  event.on_click(cfg.on_check_icon(riot_id)),
                ],
                [html.text("CHECK")],
              ),
            ],
          )
        None -> element.none()
      },
      html.label([attribute.class("hg-check-label")], [
        html.span([attribute.class("num hg-muted")], [
          html.text(
            "RIOT DEV KEY (OPTIONAL; SENT ONLY TO RIOT THROUGH YOUR LOCAL SERVER)",
          ),
        ]),
        html.input([
          attribute.type_("password"),
          attribute.class("hg-cmd-input"),
          attribute.attribute("data-test-id", "identity-dev-key"),
          attribute.attribute("autocomplete", "off"),
          attribute.placeholder("RGAPI-…"),
          attribute.value(cfg.dev_key),
          event.on_input(cfg.on_dev_key_input),
        ]),
      ]),
      view_key_storage(cfg),
      case cfg.identity_notice {
        Some(text) ->
          html.p(
            [
              attribute.class("hg-muted"),
              attribute.attribute("data-test-id", "identity-notice"),
              attribute.attribute("role", "status"),
            ],
            [html.text(text)],
          )
        None -> element.none()
      },
    ],
  )
}

fn view_account_row(
  a: domain.IdentityAccount,
  cfg: ProfileConfig(msg),
) -> Element(msg) {
  let riot_id = a.game_name <> "#" <> a.tag_line
  let method = case a.verification_method {
    domain.VerifiedByLcu -> "LEAGUE CLIENT"
    domain.VerifiedByDevKey -> "DEV KEY"
    domain.VerifiedByIconChallenge -> "ICON CHECK"
    domain.ManualClaim -> "MANUAL"
  }
  html.div(
    [
      attribute.class("hg-played-row"),
      attribute.attribute("data-test-id", "identity-account"),
    ],
    [
      html.span([attribute.class("hg-comp-name")], [html.text(riot_id)]),
      html.span([attribute.class("num hg-muted")], [
        html.text(a.platform <> " · " <> method),
      ]),
      html.span([attribute.class("num hg-low-n-badge")], [
        html.text(case a.unlocks_private {
          True -> "PRIVATE DATA ON"
          False -> "LOOKUPS ONLY"
        }),
      ]),
      case a.verification_method {
        domain.VerifiedByIconChallenge | domain.VerifiedByLcu -> element.none()
        _ ->
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "identity-verify-icon"),
              event.on_click(cfg.on_start_icon(riot_id)),
            ],
            [html.text("VERIFY WITH ICON")],
          )
      },
    ],
  )
}

/// Keychain storage for the dev key: REMEMBER (desktop only) or FORGET, and
/// an expired notice (Riot dev keys last 24 hours).
fn view_key_storage(cfg: ProfileConfig(msg)) -> Element(msg) {
  let forget =
    html.button(
      [
        attribute.type_("button"),
        attribute.class("hg-tab"),
        attribute.attribute("data-test-id", "dev-key-forget"),
        event.on_click(cfg.on_forget_key),
      ],
      [html.text("FORGET KEY")],
    )
  case cfg.dev_key_saved, cfg.dev_key_expired, cfg.can_remember_key {
    True, True, _ ->
      html.p(
        [
          attribute.class("hg-cond-note"),
          attribute.attribute("data-test-id", "dev-key-expired"),
          attribute.attribute("role", "status"),
        ],
        [
          html.text(
            "Your saved key has probably expired (dev keys last 24 hours). Paste a new one.",
          ),
          forget,
        ],
      )
    True, False, _ ->
      html.p([attribute.class("hg-muted")], [
        html.text("Saved in your OS keychain. "),
        forget,
      ])
    False, _, True ->
      case string.trim(cfg.dev_key) {
        "" -> element.none()
        _ ->
          html.button(
            [
              attribute.type_("button"),
              attribute.class("hg-tab"),
              attribute.attribute("data-test-id", "dev-key-remember"),
              event.on_click(cfg.on_remember_key),
            ],
            [html.text("REMEMBER ON THIS COMPUTER")],
          )
      }
    False, _, False -> element.none()
  }
}
