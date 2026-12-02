import gleam/string
import gleeunit/should
import hexglass/domain.{TierA, TierB, TierC, TierS}
import hexglass_client.{CycleTheme, ThemeGraphite, ThemeNocturne, ThemeObsidian}
import lustre/dev/simulate
import lustre/element
import ui/glyphs.{GlyphComps, GlyphRankCrest, GlyphTheme}
import ui/icons.{GoldBadge, PrismaticBadge, SilverBadge}
import ui/mascot.{LumenCrowned, LumenFocused, LumenObservant, LumenSleeping}
import ui/primitives

pub fn monogram_fallback_test() {
  icons.monogram("Ahri") |> should.equal("AH")
  icons.monogram("Spear of Shojin") |> should.equal("SO")
  icons.monogram("") |> should.equal("??")
}

pub fn cost_frame_clamps_range_test() {
  icons.cost_frame_class(0)
  |> should.equal("hg-unit-frame hg-unit-frame--cost-1")
  icons.cost_frame_class(4)
  |> should.equal("hg-unit-frame hg-unit-frame--cost-4")
  icons.cost_frame_class(5)
  |> should.equal("hg-unit-frame hg-unit-frame--cost-5")
  icons.cost_frame_class(7)
  |> should.equal("hg-unit-frame hg-unit-frame--cost-7")

  let unlock_html =
    icons.unlock_tag("Level 9 and activate 9 traits") |> element.to_string
  string.contains(unlock_html, "hg-unlock-tag") |> should.be_true
  string.contains(unlock_html, "UNLOCK") |> should.be_true

  let dyn_html = icons.dynamic_trait_tag() |> element.to_string
  string.contains(dyn_html, "hg-dynamic-tag") |> should.be_true
  string.contains(dyn_html, "DYNAMIC") |> should.be_true
}

pub fn unit_portrait_renders_img_or_fallback_test() {
  let with_img =
    icons.unit_portrait("Ahri", "/assets/ahri.png", 4, 3)
    |> element.to_string
  string.contains(with_img, "hg-unit-frame--cost-4") |> should.be_true
  string.contains(with_img, "/assets/ahri.png") |> should.be_true
  string.contains(with_img, "3*") |> should.be_true

  let ddragon_splash =
    icons.unit_portrait("Ahri", "", 4, 1)
    |> element.to_string
  string.contains(ddragon_splash, "/img/champion/Ahri.png") |> should.be_true

  let smeech_fallback =
    icons.unit_portrait(
      "Smeech",
      "assets/characters/smeech/hud/smeech_square.png",
      7,
      1,
    )
    |> element.to_string
  string.contains(smeech_fallback, "hg-unit-fallback") |> should.be_true
  string.contains(smeech_fallback, "SM") |> should.be_true

  let fallback =
    icons.unit_portrait("", "", 1, 1)
    |> element.to_string
  string.contains(fallback, "hg-unit-fallback") |> should.be_true
  string.contains(fallback, "??") |> should.be_true
}

pub fn bis_item_strip_caps_at_three_items_test() {
  let html_str =
    icons.bis_item_strip([
      #("Spear of Shojin", "/assets/1.png"),
      #("Jeweled Gauntlet", "/assets/2.png"),
      #("Nashor's Tooth", "/assets/3.png"),
      #("Extra Fourth", "/assets/4.png"),
    ])
    |> element.to_string

  string.contains(html_str, "1.png") |> should.be_true
  string.contains(html_str, "3.png") |> should.be_true
  string.contains(html_str, "4.png") |> should.be_false
}

pub fn tier_and_augment_badges_render_classes_test() {
  let s_html = icons.tier_badge(TierS) |> element.to_string
  string.contains(s_html, "hg-tier-badge--s") |> should.be_true

  let a_html = icons.tier_badge(TierA) |> element.to_string
  string.contains(a_html, "hg-tier-badge--a") |> should.be_true

  let b_html = icons.tier_badge(TierB) |> element.to_string
  string.contains(b_html, "hg-tier-badge--b") |> should.be_true

  let c_html = icons.tier_badge(TierC) |> element.to_string
  string.contains(c_html, "hg-tier-badge--c") |> should.be_true

  let aug_s =
    icons.augment_badge("Pandora's Items", "", SilverBadge)
    |> element.to_string
  let aug_g =
    icons.augment_badge("Healing Orbs II", "", GoldBadge)
    |> element.to_string
  let aug_p =
    icons.augment_badge("Cybernetic Uplink III", "", PrismaticBadge)
    |> element.to_string
  string.contains(aug_s, "hg-augment-badge--silver") |> should.be_true
  string.contains(aug_g, "hg-augment-badge--gold") |> should.be_true
  string.contains(aug_p, "hg-augment-badge--prismatic") |> should.be_true
}

pub fn placement_bar_and_shrunk_tooltip_test() {
  let bar_html = primitives.placement_bar(60.0, 20.0) |> element.to_string
  string.contains(bar_html, "hg-pbar-seg--win") |> should.be_true
  string.contains(bar_html, "hg-pbar-seg--top4") |> should.be_true
  string.contains(bar_html, "hg-pbar-seg--bot4") |> should.be_true
  string.contains(bar_html, "Win: 20.00% | Top 4: 60.00%") |> should.be_true

  let cell_html =
    primitives.shrunk_stat_cell(3.2, 3.85, 18) |> element.to_string
  string.contains(cell_html, "Raw: 3.20 | Shrunk (n=18): 3.85")
  |> should.be_true
}

pub fn lumen_mascot_wordmark_and_poses_test() {
  let mark = mascot.lumen_mark() |> element.to_string
  string.contains(mark, "lumen-wordmark") |> should.be_true
  string.contains(mark, "hg-lumen-lens") |> should.be_true

  let obs = mascot.lumen_companion(LumenObservant) |> element.to_string
  string.contains(obs, "lumen-pose-observant") |> should.be_true

  let crw = mascot.lumen_companion(LumenCrowned) |> element.to_string
  string.contains(crw, "lumen-pose-crowned") |> should.be_true

  let slp = mascot.lumen_companion(LumenSleeping) |> element.to_string
  string.contains(slp, "hg-lumen-shutter") |> should.be_true

  let foc = mascot.lumen_companion(LumenFocused) |> element.to_string
  string.contains(foc, "lumen-pose-focused") |> should.be_true
}

pub fn custom_glyphs_grade_crest_and_theme_cycle_test() {
  let g1 = glyphs.icon(GlyphComps) |> element.to_string
  string.contains(g1, "data-glyph=\"comps\"") |> should.be_true
  let g2 = glyphs.icon(GlyphRankCrest) |> element.to_string
  string.contains(g2, "rank-crest") |> should.be_true
  let g3 = glyphs.icon(GlyphTheme) |> element.to_string
  string.contains(g3, "data-glyph=\"theme\"") |> should.be_true

  let s_plus = icons.grade_crest("S+") |> element.to_string
  string.contains(s_plus, "hg-tier-crest") |> should.be_true
  string.contains(s_plus, "S+") |> should.be_true

  let sim = simulate.start(hexglass_client.app(), Nil)
  simulate.model(sim).theme |> should.equal(ThemeObsidian)

  let s2 = simulate.message(sim, CycleTheme)
  simulate.model(s2).theme |> should.equal(ThemeNocturne)

  let s3 = simulate.message(s2, CycleTheme)
  simulate.model(s3).theme |> should.equal(ThemeGraphite)

  let s4 = simulate.message(s3, CycleTheme)
  simulate.model(s4).theme |> should.equal(ThemeObsidian)
}
