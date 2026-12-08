import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{MatchHistoryEntry, MatchHistoryTrait, MatchHistoryUnit}
import hexglass/game_review
import hexglass/player_review

pub fn player_review_counts_unit_once_per_match_test() {
  let ahri = MatchHistoryUnit("TFT19_Ahri", "Ahri", 4, 2, [])
  let review =
    player_review.analyze(
      [
        MatchHistoryEntry("first", "19.1", 1, 100, [ahri, ahri], [], [], 1100),
        MatchHistoryEntry("last", "19.1", 8, 200, [ahri], [], [], 1100),
      ],
      0,
    )
  let assert [unit] = review.top_units
  unit.unit_id |> should.equal("TFT19_Ahri")
  unit.games |> should.equal(2)
  unit.avg_place |> should.equal(4.5)
  unit.top4_rate |> should.equal(50.0)
  unit.win_rate |> should.equal(50.0)
}

pub fn game_review_detects_econ_items_and_tempo_verdicts_test() {
  let strong_match =
    MatchHistoryEntry(
      match_id: "NA1_9001",
      patch: "19.1",
      placement: 1,
      played_at: 1_700_000_000,
      units: [
        MatchHistoryUnit("TFT19_Ahri", "Ahri", 4, 2, [
          "Spear of Shojin",
          "Jeweled Gauntlet",
          "Nashor's Tooth",
        ]),
        MatchHistoryUnit("TFT19_Leona", "Leona", 4, 2, [
          "Warmog's Armor",
          "Ionic Spark",
          "Sunfire Cape",
        ]),
        MatchHistoryUnit("TFT19_AkaliKDA", "Akali (K/DA)", 5, 2, [
          "Infinity Edge",
        ]),
        MatchHistoryUnit("TFT19_Neeko", "Neeko", 1, 2, []),
        MatchHistoryUnit("TFT19_Lillia", "Lillia", 1, 2, []),
        MatchHistoryUnit("TFT19_Gragas", "Gragas", 2, 2, []),
        MatchHistoryUnit("TFT19_Seraphine", "Seraphine", 2, 2, []),
        MatchHistoryUnit("TFT19_Evelynn", "Evelynn", 3, 2, []),
        MatchHistoryUnit("TFT19_Janna", "Janna", 5, 1, []),
      ],
      traits: [MatchHistoryTrait("K/DA", 7), MatchHistoryTrait("Bodyguard", 2)],
      queue_id: 1100,
      augments: ["Pandora's Items"],
    )

  let report = game_review.review_match(strong_match)
  report.econ_grade |> should.equal("S")
  report.has_anti_heal |> should.be_true
  report.has_shred_sunder |> should.be_true
  report.estimated_level |> should.equal(9)
  report.item_audit_warnings |> should.equal([])
  { list.length(report.pivot_options) >= 2 } |> should.be_true
  { list.length(report.max_cap_notes) >= 3 } |> should.be_true

  let review = player_review.analyze([strong_match], 400)
  list.any(review.axes, fn(a) {
    a.label == "ITEMS" && string.contains(a.detail, "Shred/Sunder")
  })
  |> should.be_true
}

pub fn game_review_flags_contested_carry_and_untransferred_holder_test() {
  let weak_match =
    MatchHistoryEntry(
      match_id: "NA1_9002",
      patch: "19.1",
      placement: 7,
      played_at: 1_700_001_000,
      units: [
        MatchHistoryUnit("TFT19_Ahri", "Ahri", 4, 1, [
          "Spear of Shojin",
          "Jeweled Gauntlet",
        ]),
        MatchHistoryUnit("TFT19_Zoe", "Zoe", 1, 2, [
          "Nashor's Tooth",
          "Rabadon's Deathcap",
        ]),
        MatchHistoryUnit("TFT19_Neeko", "Neeko", 1, 2, []),
        MatchHistoryUnit("TFT19_Lillia", "Lillia", 1, 1, []),
        MatchHistoryUnit("TFT19_Gragas", "Gragas", 2, 1, []),
        MatchHistoryUnit("TFT19_Seraphine", "Seraphine", 2, 1, []),
        MatchHistoryUnit("TFT19_Evelynn", "Evelynn", 3, 1, []),
      ],
      traits: [MatchHistoryTrait("K/DA", 5)],
      queue_id: 1100,
      augments: [],
    )

  let report = game_review.review_match(weak_match)
  string.contains(report.contested_summary, "Ahri stayed 1*") |> should.be_true
  list.any(report.item_audit_warnings, fn(w) {
    string.contains(w, "Zoe") && string.contains(w, "still holds")
  })
  |> should.be_true
  list.any(report.item_audit_warnings, fn(w) {
    string.contains(w, "No Shred or Sunder")
  })
  |> should.be_true
}
