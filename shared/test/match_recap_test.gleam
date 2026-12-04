//// T-152: each post-game leak rule on small fixtures.

import gleam/json
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/codec
import hexglass/domain.{MatchHistoryEntry, MatchHistoryTrait, MatchHistoryUnit}
import hexglass/match_recap.{HeuristicLeak, RuleLeak}

fn u(id: String, name: String, cost: Int, star: Int, items: List(String)) {
  MatchHistoryUnit(unit_id: id, name:, cost:, star_level: star, items:)
}

fn entry(placement: Int, units) {
  MatchHistoryEntry(
    match_id: "M1",
    patch: "19.1",
    placement:,
    played_at: 1,
    units:,
    traits: [
      MatchHistoryTrait("TFT19_Bodyguard", 2),
      MatchHistoryTrait("Jazz", 0),
    ],
    queue_id: 1100,
    augments: [],
  )
}

pub fn unlevelled_carry_rule_test() {
  let leaks =
    match_recap.unlevelled_carry([
      u("TFT19_Jax", "Jax", 2, 1, ["A", "B", "C"]),
      u("TFT19_Nasus", "Nasus", 2, 2, ["D"]),
    ])
  let assert [leak] = leaks
  leak.kind |> should.equal(RuleLeak)
  leak.title |> should.equal("Main carry Jax ended 1★")
  // A 2-star carry is fine.
  match_recap.unlevelled_carry([u("TFT19_Jax", "Jax", 2, 2, ["A", "B"])])
  |> should.equal([])
}

pub fn items_on_cheap_units_heuristic_test() {
  let leaks =
    match_recap.items_on_cheap_units([
      u("TFT19_Jax", "Jax", 2, 2, ["A", "B"]),
      u("TFT19_Rakan", "Rakan", 4, 2, []),
    ])
  let assert [leak] = leaks
  leak.kind |> should.equal(HeuristicLeak)
  match_recap.items_on_cheap_units([u("TFT19_Rakan", "Rakan", 4, 2, ["A"])])
  |> should.equal([])
}

pub fn one_short_trait_heuristic_test() {
  // Kobuko alone is 1 Hyperpop; Hyperpop's first breakpoint is 2.
  let leaks =
    match_recap.one_short_traits([u("TFT19_Kobuko", "Kobuko", 1, 2, [])])
  list.any(leaks, fn(l) {
    l.kind == HeuristicLeak && l.title == "One unit short of 2 Hyperpop"
  })
  |> should.be_true
  match_recap.one_short_traits([]) |> should.equal([])
}

pub fn small_final_board_heuristic_test() {
  let small = entry(6, [u("TFT19_Jax", "Jax", 2, 2, [])])
  let assert [leak] = match_recap.small_final_board(small)
  leak.kind |> should.equal(HeuristicLeak)
  // A top-4 finish never gets this leak.
  match_recap.small_final_board(entry(2, [u("TFT19_Jax", "Jax", 2, 2, [])]))
  |> should.equal([])
}

pub fn recap_lists_active_traits_and_latest_match_test() {
  let older = MatchHistoryEntry(..entry(3, []), match_id: "OLD", played_at: 1)
  let newer = MatchHistoryEntry(..entry(7, []), match_id: "NEW", played_at: 9)
  let assert Ok(r) = match_recap.latest([older, newer])
  r.match_id |> should.equal("NEW")
  r.placement |> should.equal(7)
  // Inactive traits (tier 0) are left out; IDs become display names.
  r.active_traits |> should.equal([#("Bodyguard", 2)])
  match_recap.latest([]) |> should.equal(Error(Nil))
}

// T-154: MatchHistoryEntry.queue_id survives the JSON codec, and rows from
// older servers (no queue_id) decode as ranked (1100).
pub fn match_entry_queue_id_round_trips_test() {
  let profile =
    domain.PlayerProfileResponse(
      summary: domain.PlayerSummary(
        game_name: "P",
        tag_line: "NA1",
        region: "NA1",
        rank_label: "GOLD",
        lp: 10,
        games: 1,
        avg_place: 4.0,
        top4_rate: 100.0,
        win_rate: 0.0,
      ),
      matches: [MatchHistoryEntry(..entry(4, []), queue_id: 1160)],
    )
  let raw = codec.encode_player_profile_response(profile) |> json.to_string
  json.parse(raw, codec.player_profile_response_decoder())
  |> should.equal(Ok(profile))
  let old_raw = string.replace(raw, ",\"queue_id\":1160", "")
  let assert Ok(old) =
    json.parse(old_raw, codec.player_profile_response_decoder())
  let assert [m] = old.matches
  m.queue_id |> should.equal(1100)
  domain.game_mode_from_queue_id(1130) |> should.equal(domain.HyperRollMode)
}
