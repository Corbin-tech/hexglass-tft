import app/model.{CycleTheme, ThemeGraphite, ThemeNocturne, ThemeObsidian}
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{TierA, TierB, TierC, TierS}
import hexglass/set19_catalog
import hexglass/unit_intel
import hexglass_client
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
  string.contains(with_img, "★★★") |> should.be_true
  string.contains(with_img, "hg-unit-stars--max") |> should.be_true

  // Set 19 units resolve to bundled official shop-card art, not Data Dragon.
  let local_art =
    icons.unit_portrait("Taric", "", 1, 1)
    |> element.to_string
  string.contains(local_art, "/img/units/taric.png") |> should.be_true
  string.contains(local_art, "hg-unit-img--remote") |> should.be_false

  // Non-Set-19 names keep the Data Dragon face with the remote crop.
  let ddragon_splash =
    icons.unit_portrait("Aatrox", "", 4, 1)
    |> element.to_string
  string.contains(ddragon_splash, "/img/champion/Aatrox.png")
  |> should.be_true
  string.contains(ddragon_splash, "hg-unit-img--remote") |> should.be_true

  let fallback =
    icons.unit_portrait("", "", 1, 1)
    |> element.to_string
  string.contains(fallback, "hg-unit-fallback") |> should.be_true
  string.contains(fallback, "??") |> should.be_true
}

pub fn every_set19_unit_resolves_to_bundled_art_test() {
  // Every authored Set 19 champion (all 94, including Sona, Locke, Karthus,
  // Evelynn, Kayn, and both Akali variants) must resolve to bundled official art.
  let roster = unit_intel.all_set19_units()
  list.length(roster) |> should.equal(94)
  list.each(roster, fn(u) {
    let html = icons.unit_portrait(u.name, "", u.cost, 1) |> element.to_string
    let slug = icons.unit_slug(u.name)
    string.contains(html, "/img/units/" <> slug <> ".png")
    |> should.be_true
    string.contains(html, "hg-unit-img--remote") |> should.be_false
    string.contains(html, "hg-unit-fallback") |> should.be_false
  })
}

pub fn unit_image_url_maps_set19_units_to_bundled_art_test() {
  icons.unit_image_url("Taric") |> should.equal("/img/units/taric.png")
  icons.unit_image_url("Akali (K/DA)")
  |> should.equal("/img/units/akalikda.png")
  icons.unit_image_url("Akali (TD)")
  |> should.equal("/img/units/akalitd.png")
  icons.unit_image_url("Nunu & Willump")
  |> should.equal("/img/units/nunuwillump.png")
  icons.unit_image_url("K'Sante") |> should.equal("/img/units/ksante.png")
  icons.unit_image_url("Smeech") |> should.equal("/img/units/smeech.png")
  icons.unit_image_url("Sona") |> should.equal("/img/units/sona.png")
  icons.unit_image_url("Locke") |> should.equal("/img/units/locke.png")
  icons.unit_image_url("Karthus") |> should.equal("/img/units/karthus.png")
  icons.unit_image_url("Baron Nashor")
  |> should.equal("/img/units/baronnashor.png")
  // Non-Set-19 names keep the legacy Data Dragon fallback.
  icons.unit_image_url("Aatrox")
  |> should.equal(
    "https://ddragon.leagueoflegends.com/cdn/16.23.1/img/champion/Aatrox.png",
  )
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
    primitives.shrunk_stat_cell(3.2, 3.85, 18, 0.42, 4.06)
    |> element.to_string
  string.contains(cell_html, "Raw: 3.20 | Adjusted (n=18): 3.85")
  |> should.be_true
  // Category 2 audit polish item 4: CI + worst-case surfaced on the tooltip.
  string.contains(cell_html, "95% CI ±0.42 | Worst-case 4.06")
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

pub fn item_icon_url_covers_components_artifacts_and_radiants_test() {
  let sword = icons.item_icon_url("B.F. Sword")
  string.contains(sword, "DA_Component_BFSword.png") |> should.be_true

  let zhonya = icons.item_icon_url("Zhonya's Paradox")
  string.contains(zhonya, "DA_Artifact_ZhonyasParadox.png") |> should.be_true

  let rad_shojin = icons.item_icon_url("Radiant Spear of Shojin")
  string.contains(rad_shojin, "DA_SpearOfShojinRadiant.png")
  |> should.be_true
  string.contains(rad_shojin, "/img/tft-item/https") |> should.be_false

  // Previously broken / missing items now resolve to exact Data Dragon 16.23.1 PNGs
  string.contains(
    icons.item_icon_url("Radiant Hand of Justice"),
    "DA_HandOfJusticeRadiant.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Radiant Giant Slayer"),
    "DA_GiantSlayer_Radiant.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Radiant Red Buff"),
    "DA_RedBuffRadiant.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Gambler's Blade"),
    "DA_Artifact_GamblersBlade.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Horizon Focus"),
    "DA_Artifact_HorizonFocus.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Titanic Hydra"),
    "DA_Artifact_TitanicHydra.png",
  )
  |> should.be_true
  string.contains(
    icons.item_icon_url("Tactician's Crown"),
    "DA_TacticiansCrown.png",
  )
  |> should.be_true
}

pub fn every_set19_item_resolves_to_verified_ddragon_url_test() {
  list.each(set19_catalog.all_set19_items(), fn(item) {
    let by_name = icons.item_icon_url(item.name)
    let by_id = icons.item_icon_url(item.api_name)
    string.contains(by_name, "/img/tft-item/DA_") |> should.be_true
    string.contains(by_id, "/img/tft-item/DA_") |> should.be_true
    by_name |> should.equal(by_id)
  })
}

pub fn artifact_and_emblem_item_icons_resolve_test() {
  let lich = icons.item_icon_url("Lich Bane (Artifact)")
  string.contains(lich, "DA_Artifact_LichBane.png") |> should.be_true

  let despair = icons.item_icon_url("Mogul's Mail")
  string.contains(despair, "DA_Artifact_MogulsMail.png") |> should.be_true

  let jazz_emb = icons.item_icon_url("Jazz Emblem (+1)")
  string.contains(jazz_emb, "DA_Jazz19_Emblem.png") |> should.be_true

  let kda_emb = icons.item_icon_url("TFT19_Item_KDAEmblemItem")
  string.contains(kda_emb, "DA_KDA19_Emblem.png") |> should.be_true
}

// T-148 (B-09): every Artifact item resolves to a Data Dragon 16.23.1 image
// that exists (fixture: every artifact image name in tft-item.json) or
// to the monogram fallback (""). A wrong path is blocked by the CDN (ORB)
// and shows a broken image on OFF-META.
const ddragon_artifact_images = [
  "DA_Artifact_AegisOfDawn",
  "DA_Artifact_AegisOfDusk",
  "DA_Artifact_BlightingJewel",
  "DA_Artifact_CappaJuice",
  "DA_Artifact_Dawncore",
  "DA_Artifact_DeathsDefiance",
  "DA_Artifact_EternalPact",
  "DA_Artifact_Fishbones",
  "DA_Artifact_ForbiddenIdol",
  "DA_Artifact_GamblersBlade",
  "DA_Artifact_GoldCollector",
  "DA_Artifact_HellfireHatchet",
  "DA_Artifact_HorizonFocus",
  "DA_Artifact_Hullcrusher",
  "DA_Artifact_InfinityForce",
  "DA_Artifact_LichBane",
  "DA_Artifact_LightshieldCrest",
  "DA_Artifact_LudensTempest",
  "DA_Artifact_Manazane",
  "DA_Artifact_Mittens",
  "DA_Artifact_MogulsMail",
  "DA_Artifact_NavoriFlickerblade",
  "DA_Artifact_RapidFireCannon",
  "DA_Artifact_SeekersArmguard",
  "DA_Artifact_SilvermereDawn",
  "DA_Artifact_StatikkShiv",
  "DA_Artifact_TheIndomitable",
  "DA_Artifact_TitanicHydra",
  "DA_Artifact_VoidGauntlet",
  "DA_Artifact_WitsEnd",
  "DA_Artifact_ZhonyasParadox",
  "DA_Item_Artifact_TalismanOfAscension",
]

pub fn artifact_items_resolve_to_real_ddragon_images_test() {
  set19_catalog.all_set19_items()
  |> list.filter(fn(i) { i.category == set19_catalog.ArtifactItem })
  |> list.each(fn(i) {
    let url = icons.item_icon_url(i.api_name)
    case url {
      "" -> Nil
      _ -> {
        let file =
          url
          |> string.split("/")
          |> list.last
          |> fn(r) {
            case r {
              Ok(f) -> string.replace(f, ".png", "")
              Error(_) -> ""
            }
          }
        case list.contains(ddragon_artifact_images, file) {
          True -> Nil
          False -> panic as { i.api_name <> " -> missing image " <> file }
        }
      }
    }
  })
}
