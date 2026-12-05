import gleam/dict
import gleam/float
import gleeunit/should
import hexglass/board_review.{
  CapMetrics, DifficultyEasy, DifficultyHard, DifficultyInput, DifficultyMedium,
}

/// T-137 gate: Cap Score percentiles (`cap_place`, `cap_p90`, `reach9`) and
/// composite z-score ranking.
pub fn cap_score_percentiles_and_composite_test() {
  // Fast-9 high-cap comp: reaches L9 in 6/10 games, places well at L9.
  let fast9_games = [
    #(1, 9),
    #(1, 9),
    #(2, 9),
    #(2, 9),
    #(3, 9),
    #(4, 9),
    #(5, 8),
    #(6, 8),
    #(7, 8),
    #(8, 8),
  ]
  let m_fast9 = board_review.summarize_cap_metrics("fast9", fast9_games)
  // reach9 = 0.60, cap_place = (1+1+2+2+3+4)/6 = 13/6 ≈ 2.167, cap_p90 = 1.0
  float.loosely_equals(m_fast9.reach9, 0.6, tolerating: 0.001) |> should.be_true
  float.loosely_equals(m_fast9.cap_place, 13.0 /. 6.0, tolerating: 0.001)
  |> should.be_true
  float.loosely_equals(m_fast9.cap_p90, 1.0, tolerating: 0.001)
  |> should.be_true

  // Low-cap reroll comp: never reaches L9, worse p90 ceiling.
  let m_lowcap = CapMetrics("lowcap", 4.8, 3.0, 0.05)
  let scores = board_review.compute_cap_scores([m_fast9, m_lowcap])
  let assert Ok(s_fast9) = dict.get(scores, "fast9")
  let assert Ok(s_lowcap) = dict.get(scores, "lowcap")
  { s_fast9 >. s_lowcap } |> should.be_true
}

/// T-137 gate: Comp Difficulty Index worked example & EASY / MEDIUM / HARD bands.
pub fn difficulty_index_worked_examples_test() {
  let inputs = [
    // Low skill gap, low item dep, low variance -> EASY (<40)
    DifficultyInput("easy_reroll", 0.1, 0.1, 1.5, 0.1, 0.2),
    // Average across all 5 dimensions -> MEDIUM (~50)
    DifficultyInput("mid_fast8", 0.5, 0.5, 2.1, 0.4, 0.5),
    // High skill gap, high item dep, high variance, high contest penalty -> HARD (>60)
    DifficultyInput("hard_flex", 1.2, 1.1, 2.9, 0.9, 0.9),
  ]
  let ratings = board_review.compute_difficulty_indices(inputs)
  let assert Ok(r_easy) = dict.get(ratings, "easy_reroll")
  let assert Ok(r_mid) = dict.get(ratings, "mid_fast8")
  let assert Ok(r_hard) = dict.get(ratings, "hard_flex")

  r_easy.band |> should.equal(DifficultyEasy)
  r_mid.band |> should.equal(DifficultyMedium)
  r_hard.band |> should.equal(DifficultyHard)
  { r_easy.di <. 40.0 } |> should.be_true
  { r_mid.di >=. 40.0 && r_mid.di <=. 60.0 } |> should.be_true
  { r_hard.di >. 60.0 } |> should.be_true
  { r_hard.skill_gap_bar > r_easy.skill_gap_bar } |> should.be_true
}

/// T-137 gate: Shared-pool & contest math verified numbers.
/// 4-cost @ L8 (10 copies/unit, 13 distinct, 26.67% tier odds):
/// - ~10.26% expected copies/shop -> ~19.5g/copy uncontested
/// - at 4 copies taken -> ~+59% to +62% roll gold increase
/// - Binomial(7, pick_share) expected contesters = 7 * pick_share.
pub fn pool_math_and_contest_verified_numbers_test() {
  let pool = board_review.pool_size_for_cost(4)
  pool |> should.equal(10)

  let rate0 = board_review.expected_copies_per_shop(10, 13, 0.2667, 0, 0)
  float.loosely_equals(rate0, 0.1026, tolerating: 0.001) |> should.be_true

  let gold0 = board_review.expected_gold_per_copy(10, 13, 0.2667, 0, 0)
  float.loosely_equals(gold0, 19.5, tolerating: 0.1) |> should.be_true

  // With 4 target copies taken (and 2 other 4-costs out), expected gold jumps ~+59%.
  let gold4 = board_review.expected_gold_per_copy(10, 13, 0.2667, 4, 2)
  let pct_increase = { gold4 -. gold0 } /. gold0 *. 100.0
  float.loosely_equals(pct_increase, 59.0, tolerating: 2.0) |> should.be_true

  // Binomial(7, 0.20) expected contesters = 1.40; P(>=1) = 1 - 0.8^7 ≈ 0.7903.
  board_review.expected_contesters(0.2)
  |> float.loosely_equals(1.4, tolerating: 0.001)
  |> should.be_true
  board_review.prob_at_least_one_contester(0.2)
  |> float.loosely_equals(0.7903, tolerating: 0.001)
  |> should.be_true
}
