import gleam/string
import gleeunit/should
import lustre/element
import ui/primitives.{Gain, HeavyLoss, Loss, Neutral, StrongGain}

pub fn delta_classification_test() {
  primitives.classify_delta(-0.5) |> should.equal(StrongGain)
  primitives.classify_delta(-0.15) |> should.equal(Gain)
  primitives.classify_delta(0.0) |> should.equal(Neutral)
  primitives.classify_delta(0.2) |> should.equal(Loss)
  primitives.classify_delta(0.45) |> should.equal(HeavyLoss)
}

pub fn format_2dp_test() {
  primitives.format_2dp(3.8) |> should.equal("3.80")
  primitives.format_2dp(-0.05) |> should.equal("-0.05")
  primitives.format_2dp(0.0) |> should.equal("0.00")
  primitives.format_2dp(61.256) |> should.equal("61.26")
}

pub fn delta_badge_renders_tabular_class_and_sign_test() {
  let gain_html = primitives.delta_badge(-0.42) |> element.to_string
  should.be_true(string.contains(gain_html, "hg-delta--strong-gain"))
  should.be_true(string.contains(gain_html, "-0.42"))

  let loss_html = primitives.delta_badge(0.25) |> element.to_string
  should.be_true(string.contains(loss_html, "hg-delta--loss"))
  should.be_true(string.contains(loss_html, "+0.25"))
}

pub fn low_sample_class_test() {
  primitives.low_sample_row_class(12) |> should.equal("hg-row--low-sample")
  primitives.low_sample_row_class(50) |> should.equal("")
}
