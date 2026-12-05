import gleam/float
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/stats

/// T-136 gate: Shapley efficiency sum-property test (`phi(A) + phi(B) + phi(C) == v({A, B, C})`).
pub fn shapley_trio_sum_property_test() {
  // Coalition value function v(S): placement gain over empty build (v([]) = 0).
  // Includes non-additive synergy between Shojin + Jeweled Gauntlet.
  let v = fn(subset: List(String)) -> Float {
    let has = fn(id) { list.contains(subset, id) }
    let base =
      case has("shojin") {
        True -> 0.4
        False -> 0.0
      }
      +. case has("jg") {
        True -> 0.35
        False -> 0.0
      }
      +. case has("striker") {
        True -> 0.25
        False -> 0.0
      }
    let pair_syn = case has("shojin") && has("jg") {
      True -> 0.3
      False -> 0.0
    }
    let trio_syn = case has("shojin") && has("jg") && has("striker") {
      True -> 0.15
      False -> 0.0
    }
    base +. pair_syn +. trio_syn
  }

  let items = ["shojin", "jg", "striker"]
  let phis = stats.shapley_values(items, v)
  let total_phi = list.fold(phis, 0.0, fn(acc, p) { acc +. p.1 })
  let grand_coalition = v(items)

  // Exact sum property: sum(phi) == v({A, B, C}) = 1.45
  float.loosely_equals(total_phi, grand_coalition, tolerating: 1.0e-9)
  |> should.be_true
  float.loosely_equals(grand_coalition, 1.45, tolerating: 1.0e-9)
  |> should.be_true

  // Shojin (0.40 base + 0.15 pair + 0.05 trio = 0.60) > JG (0.55) > Striker (0.30)
  let assert Ok(phi_shojin) = list.key_find(phis, "shojin")
  let assert Ok(phi_jg) = list.key_find(phis, "jg")
  let assert Ok(phi_striker) = list.key_find(phis, "striker")
  float.loosely_equals(phi_shojin, 0.6, tolerating: 1.0e-6) |> should.be_true
  float.loosely_equals(phi_jg, 0.55, tolerating: 1.0e-6) |> should.be_true
  float.loosely_equals(phi_striker, 0.3, tolerating: 1.0e-6) |> should.be_true
}

/// T-136 gate: Pair co-occurrence lift & Fisher exact verified-number tests.
/// N = 200, n_a = 60, n_b = 60, n_ab = 30 -> lift = (30 * 200) / (60 * 60) = 1.667.
pub fn pair_lift_and_fisher_verified_numbers_test() {
  let syn = stats.compute_pair_synergy("shojin", "jg", 30, 60, 60, 200)
  float.loosely_equals(syn.lift, 1.6667, tolerating: 0.001) |> should.be_true
  float.loosely_equals(syn.confidence_a_to_b, 0.5, tolerating: 0.001)
  |> should.be_true
  // Strong positive co-occurrence (30 vs expected 18) is highly significant (p < 0.001).
  { syn.fisher_p <. 0.001 } |> should.be_true

  // Independent table: [[10, 10], [10, 10]] -> Fisher two-sided p = 1.0.
  float.loosely_equals(
    stats.fisher_exact_p(10, 10, 10, 10),
    1.0,
    tolerating: 1.0e-6,
  )
  |> should.be_true

  // Classic Lady Tasting Tea table: [[4, 0], [0, 4]] -> p = 2 / C(8,4) = 2/70 ≈ 0.02857.
  float.loosely_equals(
    stats.fisher_exact_p(4, 0, 0, 4),
    2.0 /. 70.0,
    tolerating: 1.0e-5,
  )
  |> should.be_true
}

/// T-136: Within-carry conditional Necessity delta (n >= 20 gate) and
/// substitutable item class labels.
pub fn necessity_delta_and_substitution_classes_test() {
  // Carry with item: avg 3.50 (25 games, 18 top4); without: avg 4.50 (30 games, 13 top4)
  // Necessity delta = without - with = +1.00 place gained.
  let nec = stats.compute_necessity_stat("shojin", 88, 18, 25, 135, 13, 30)
  nec.meets_sample_gate |> should.be_true
  float.loosely_equals(nec.necessity_delta, 4.5 -. 3.52, tolerating: 0.01)
  |> should.be_true
  { nec.top4_wilson_lb_delta >. 0.0 } |> should.be_true

  // Below n = 20 gate -> meets_sample_gate = False.
  let low = stats.compute_necessity_stat("shojin", 30, 8, 10, 90, 10, 20)
  low.meets_sample_gate |> should.be_false

  // Substitutable item classes.
  stats.item_substitution_class("TFT_Item_SpearOfShojin")
  |> should.equal(Some("Mana Gen"))
  stats.item_substitution_class("TFT_Item_BlueBuff")
  |> should.equal(Some("Mana Gen"))
  stats.item_substitution_class("TFT_Item_WarmogsArmor")
  |> should.equal(Some("Frontline Tank"))
  stats.item_substitution_class("Unknown_Item") |> should.equal(None)
}
