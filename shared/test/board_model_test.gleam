import gleam/float
import gleam/list
import gleeunit/should
import hexglass/board_model.{AugmentOfferRecord, BoardFeatures}

/// T-138 gate: IRLS convergence test for conditional-logit Bradley-Terry with
/// board covariates.
pub fn conditional_logit_irls_convergence_test() {
  let strong =
    board_model.to_vector(BoardFeatures(
      board_value: 45.0,
      trait_tier_sum: 8.0,
      item_count: 9.0,
      five_cost_density: 0.3,
      level: 9.0,
      gold_left: 12.0,
    ))
  let mid =
    board_model.to_vector(BoardFeatures(
      board_value: 30.0,
      trait_tier_sum: 5.0,
      item_count: 6.0,
      five_cost_density: 0.1,
      level: 8.0,
      gold_left: 4.0,
    ))
  let weak =
    board_model.to_vector(BoardFeatures(
      board_value: 16.0,
      trait_tier_sum: 3.0,
      item_count: 3.0,
      five_cost_density: 0.0,
      level: 7.0,
      gold_left: 0.0,
    ))

  let lobbies =
    list.flatten([
      list.repeat([strong, mid, weak], 8),
      list.repeat([mid, strong, weak], 2),
    ])

  let zero_ll =
    board_model.conditional_logit_log_likelihood(lobbies, list.repeat(0.0, 6))
  let weights = board_model.fit_conditional_logit_irls(lobbies, 6, 0.1, 25)
  let fitted_ll = board_model.conditional_logit_log_likelihood(lobbies, weights)

  { fitted_ll >. zero_ll +. 1.0 } |> should.be_true

  let s_strong = board_model.score_board(weights, strong)
  let s_mid = board_model.score_board(weights, mid)
  let s_weak = board_model.score_board(weights, weak)
  { s_strong >. s_mid && s_mid >. s_weak } |> should.be_true
}

/// T-138 gate: Offer-conditional augment stratification removes Simpson's
/// paradox confounding across stages/bundles and applies EB shrinkage.
pub fn augment_offer_conditional_stratification_test() {
  let records =
    list.flatten([
      list.repeat(AugmentOfferRecord("aug_a", "2-1", "b1", True, 2), 2),
      list.repeat(AugmentOfferRecord("aug_a", "2-1", "b1", False, 3), 6),
      list.repeat(AugmentOfferRecord("aug_a", "4-2", "b2", True, 5), 6),
      list.repeat(AugmentOfferRecord("aug_a", "4-2", "b2", False, 6), 2),
    ])

  let assert [est] = board_model.analyze_augment_offers(records, 3.0)
  est.offers_n |> should.equal(16)
  est.picks_n |> should.equal(8)
  est.strata_used |> should.equal(2)
  float.loosely_equals(est.pick_rate_given_offered, 50.0, tolerating: 0.01)
  |> should.be_true

  float.loosely_equals(est.stratified_delta, -1.0, tolerating: 0.0001)
  |> should.be_true
  float.loosely_equals(est.shrunk_delta, -0.5, tolerating: 0.0001)
  |> should.be_true
}
