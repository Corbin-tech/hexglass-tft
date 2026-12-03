import gleam/int
import gleam/list
import gleam/string
import hexglass/domain.{type CompTier, TierA, TierB, TierC, TierS}
import hexglass/unit_intel
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg

pub type AugmentBadgeTier {
  SilverBadge
  GoldBadge
  PrismaticBadge
}

/// Computes a clean 2-character uppercase monogram fallback for offline icons.
pub fn monogram(name: String) -> String {
  let words =
    name
    |> string.trim
    |> string.split(" ")
    |> list.filter(fn(w) { w != "" })
  case words {
    [] -> "??"
    [single] ->
      single
      |> string.slice(0, 2)
      |> string.uppercase
    [first, second, ..] ->
      { string.slice(first, 0, 1) <> string.slice(second, 0, 1) }
      |> string.uppercase
  }
}

const ddragon_tft_version = "16.23.1"

/// Base path for the bundled official Set 19 in-game shop-card art (Riot's
/// TFT Unreal Data Dragon splashes, fetched by
/// `scripts/fetch_set19_unit_art.py` into `client/assets/img/units/`).
/// Splashes are 256x152 (~1.68:1) and face-centered by Riot, so the 48x30 and
/// 32x20 tiles crop only ~2.5% per side via `object-fit: cover`.
const local_unit_img_base = "/img/units/"

fn is_renderable_url(url: String) -> Bool {
  let trimmed = string.trim(url)
  string.starts_with(trimmed, "/")
  || string.starts_with(trimmed, "http://")
  || string.starts_with(trimmed, "https://")
}

/// Normalizes a unit display name to the bundled-art filename slug:
/// lowercase alphanumerics only ("Akali (K/DA)" -> "akalikda",
/// "Nunu & Willump" -> "nunuwillump", "K'Sante" -> "ksante").
pub fn unit_slug(name: String) -> String {
  name
  |> string.lowercase
  |> string.to_graphemes
  |> list.filter(fn(g) {
    string.contains("abcdefghijklmnopqrstuvwxyz0123456789", g)
  })
  |> string.concat
}

/// Resolves a unit display name to its portrait URL: the bundled official
/// Set 19 shop-card splash when the name matches a Set 19 champion, else the
/// legacy League Data Dragon face (for non-Set-19 names), else "" so
/// unmatchable names render the clean monogram fallback.
pub fn unit_image_url(name: String) -> String {
  let slug = unit_slug(name)
  case is_set19_unit(slug) {
    True -> local_unit_img_base <> slug <> ".png"
    False -> champion_splash_url(name)
  }
}

/// True when the slug matches one of the 94 authored Set 19 champions.
fn is_set19_unit(slug: String) -> Bool {
  list.any(unit_intel.all_set19_units(), fn(u) { unit_slug(u.name) == slug })
}

/// Maps a Set 19 champion display name to Riot's always-live Data Dragon
/// zoomed-in face-centered portrait (`img/champion/<Key>.png`). Returns ""
/// for pure TFT-original non-League units so they render a clean monogram.
pub fn champion_splash_url(name: String) -> String {
  let key = case string.lowercase(string.trim(name)) {
    "" -> ""
    "akali (k/da)" | "akali (td)" | "akali (true damage)" | "akali" -> "Akali"
    "dr. mundo" | "drmundo" -> "DrMundo"
    "k'sante" | "ksante" -> "KSante"
    "kai'sa" | "kaisa" -> "Kaisa"
    "lee sin" | "leesin" -> "LeeSin"
    "miss fortune" | "missfortune" -> "MissFortune"
    "nunu & willump" | "nunu" -> "Nunu"
    "renata glasc" | "renataglasc" -> "Renata"
    "twisted fate" | "twistedfate" -> "TwistedFate"
    "wukong" -> "MonkeyKing"
    // Pure TFT-original unit without any face portrait anywhere
    "locke" -> ""
    _ ->
      name
      |> string.trim
      |> string.replace(" ", "")
      |> string.replace("'", "")
      |> string.replace(".", "")
  }
  case key {
    "" -> ""
    k ->
      "https://ddragon.leagueoflegends.com/cdn/"
      <> ddragon_tft_version
      <> "/img/champion/"
      <> k
      <> ".png"
  }
}

/// Maps TFT champion cost into CSS token classes, supporting Set 19 7-cost units.
pub fn cost_frame_class(cost: Int) -> String {
  case cost {
    c if c >= 7 -> "hg-unit-frame hg-unit-frame--cost-7"
    c if c <= 1 -> "hg-unit-frame hg-unit-frame--cost-1"
    c if c >= 5 -> "hg-unit-frame hg-unit-frame--cost-5"
    c -> "hg-unit-frame hg-unit-frame--cost-" <> int.to_string(c)
  }
}

/// Compact badge for Set 19 unlockable champions with hover condition tooltip.
pub fn unlock_tag(condition: String) -> Element(msg) {
  html.span(
    [
      attribute.class("hg-unlock-tag"),
      attribute.attribute("title", "Unlock: " <> condition),
    ],
    [html.text("UNLOCK")],
  )
}

/// Compact badge for Set 19's per-game randomized Collab trait.
pub fn dynamic_trait_tag() -> Element(msg) {
  html.span(
    [
      attribute.class("hg-dynamic-tag"),
      attribute.attribute(
        "title",
        "Assigned to a different set of champions every game",
      ),
    ],
    [html.text("DYNAMIC")],
  )
}

/// Rectangular DPM.LOL-inspired cost-coded unit card with splash artwork and monogram fallback.
pub fn unit_portrait(
  name: String,
  icon_url: String,
  cost: Int,
  star_level: Int,
) -> Element(msg) {
  let resolved_url = case is_renderable_url(icon_url) {
    True -> string.trim(icon_url)
    False -> unit_image_url(name)
  }

  let media = case resolved_url {
    "" ->
      html.span([attribute.class("hg-unit-fallback")], [
        html.text(monogram(name)),
      ])
    url -> {
      // Bundled art is pre-cropped to the tile aspect (face centered); remote
      // Data Dragon squares keep the legacy upper-face crop.
      let img_class = case string.starts_with(url, "/") {
        True -> "hg-unit-img"
        False -> "hg-unit-img hg-unit-img--remote"
      }
      html.img([
        attribute.class(img_class),
        attribute.src(url),
        attribute.alt(name),
      ])
    }
  }

  let stars = case star_level {
    s if s >= 3 ->
      html.span([attribute.class("hg-unit-stars")], [html.text("3*")])
    2 -> html.span([attribute.class("hg-unit-stars")], [html.text("2*")])
    _ -> element.none()
  }

  html.div(
    [
      attribute.class("hg-unit-tile"),
      attribute.attribute("title", name),
      attribute.attribute("data-cost", int.to_string(cost)),
    ],
    [
      html.div([attribute.class(cost_frame_class(cost))], [media]),
      stars,
    ],
  )
}

/// Maps TFT item display names or API IDs to Riot Data Dragon TFT item artwork.
pub fn item_icon_url(name: String) -> String {
  // Strip parenthetical tags like " (Artifact)", " (+1)", " (Trait)", " (Hero)"
  let stripped = case string.split_once(string.trim(name), " (") {
    Ok(#(base, _)) -> base
    Error(_) -> string.trim(name)
  }
  let clean =
    stripped
    |> string.lowercase
    |> string.replace("'", "")
    |> string.replace(" ", "")
    |> string.replace("_", "")
    |> string.replace("-", "")
    |> string.replace("/", "")
  let api_key = case clean {
    "" -> ""
    // Base components (Carousel & recipes)
    "bfsword" | "b.f.sword" | "tftitembfsword" -> "TFT_Item_BFSword"
    "recurvebow" | "tftitemrecurvebow" -> "TFT_Item_RecurveBow"
    "needlesslylargerod" | "tftitemneedlesslylargerod" ->
      "TFT_Item_NeedlesslyLargeRod"
    "tearofthegoddess" | "tftitemtearofthegoddess" ->
      "TFT_Item_TearOfTheGoddess"
    "chainvest" | "tftitemchainvest" -> "TFT_Item_ChainVest"
    "negatroncloak" | "tftitemnegatroncloak" -> "TFT_Item_NegatronCloak"
    "giantsbelt" | "tftitemgiantsbelt" -> "TFT_Item_GiantsBelt"
    "sparringgloves" | "tftitemsparringgloves" -> "TFT_Item_SparringGloves"
    "spatula" | "tftitemspatula" -> "TFT_Item_Spatula"
    // Regular items
    "spearofshojin" | "tftitemspearofshojin" -> "TFT_Item_SpearOfShojin"
    "jeweledgauntlet" | "tftitemjeweledgauntlet" -> "TFT_Item_JeweledGauntlet"
    "infinityedge" | "tftiteminfinityedge" -> "TFT_Item_InfinityEdge"
    "guardbreaker" | "strikersflail" | "tftitempowergauntlet" ->
      "TFT_Item_PowerGauntlet"
    "guinsoosrageblade" | "rageblade" | "tftitemguinsoosrageblade" ->
      "TFT_Item_GuinsoosRageblade"
    "nashorstooth" | "tftitemleviathan" -> "TFT_Item_Leviathan"
    "lastwhisper" | "tftitemlastwhisper" -> "TFT_Item_LastWhisper"
    "warmogsarmor" | "warmogs" | "tftitemwarmogsarmor" ->
      "TFT_Item_WarmogsArmor"
    "gargoylestoneplate" | "tftitemgargoylestoneplate" ->
      "TFT_Item_GargoyleStoneplate"
    "spiritvisage" | "redemption" | "tftitemredemption" -> "TFT_Item_Redemption"
    "archangelsstaff" | "tftitemarchangelsstaff" -> "TFT_Item_ArchangelsStaff"
    "morellonomicon" | "tftitemmorellonomicon" -> "TFT_Item_Morellonomicon"
    "voidstaff" | "statikkshiv" | "tftitemstatikkshiv" -> "TFT_Item_StatikkShiv"
    "bluebuff" | "tftitembluebuff" -> "TFT_Item_BlueBuff"
    "rabadonsdeathcap" | "deathcap" | "tftitemrabadonsdeathcap" ->
      "TFT_Item_RabadonsDeathcap"
    "bloodthirster" | "tftitembloodthirster" -> "TFT_Item_Bloodthirster"
    "titansresolve" | "tftitemtitansresolve" -> "TFT_Item_TitansResolve"
    "handofjustice" | "tftitemunstableconcoction" ->
      "TFT_Item_UnstableConcoction"
    "sunfirecape" | "tftitemredbuff" -> "TFT_Item_RedBuff"
    "redbuff" | "tftitemrapidfirecannon" -> "TFT_Item_RapidFireCannon"
    "dragonsclaw" | "tftitemdragonsclaw" -> "TFT_Item_DragonsClaw"
    "bramblevest" | "tftitembramblevest" -> "TFT_Item_BrambleVest"
    "adaptivehelm" | "tftitemadaptivehelm" -> "TFT_Item_AdaptiveHelm"
    "giantslayer" | "tftitemmadredsbloodrazor" -> "TFT_Item_MadredsBloodrazor"
    "deathblade" | "tftitemdeathblade" -> "TFT_Item_Deathblade"
    "edgeofnight" | "tftitemguardianangel" -> "TFT_Item_GuardianAngel"
    "hextechgunblade" | "tftitemhextechgunblade" -> "TFT_Item_HextechGunblade"
    "crownguard" | "tftitemcrownguard" -> "TFT_Item_Crownguard"
    "evenshroud" | "tftitemspectralgauntlet" -> "TFT_Item_SpectralGauntlet"
    "ionicspark" | "tftitemionicspark" -> "TFT_Item_IonicSpark"
    "quicksilver" | "tftitemquicksilver" -> "TFT_Item_Quicksilver"
    "krakensfury" | "runaanshurricane" | "tftitemrunaanshurricane" ->
      "TFT_Item_RunaansHurricane"
    "steadfastheart" | "nightharvester" | "tftitemnightharvester" ->
      "TFT_Item_NightHarvester"
    "steraksgage" | "tftitemsteraksgage" -> "TFT_Item_SteraksGage"
    "thiefsgloves" | "tftitemthiefsgloves" -> "TFT_Item_ThiefsGloves"
    "protectorsvow" | "tftitemfrozenheart" -> "TFT_Item_FrozenHeart"
    // Ornn Artifacts (all 33 Set 19 artifacts)
    "zhonyasparadox" | "tft4itemornnzhonyasparadox" ->
      "TFT4_Item_OrnnZhonyasParadox"
    "manazane" | "tft4itemornnmuramana" -> "TFT4_Item_OrnnMuramana"
    "deathsdefiance" | "tft4itemornndeathsdefiance" ->
      "TFT4_Item_OrnnDeathsDefiance"
    "snipersfocus" | "tft9itemornnhorizonfocus" -> "TFT9_Item_OrnnHorizonFocus"
    "fishbones" | "tftitemartifactfishbones" -> "TFT_Item_Artifact_Fishbones"
    "witsend" | "tftitemartifactwitsend" -> "TFT_Item_Artifact_WitsEnd"
    "lichbane" | "tftitemartifactlichbane" -> "TFT_Item_Artifact_LichBane"
    "silvermeredawn" | "tftitemartifactsilvermeredawn" ->
      "TFT_Item_Artifact_SilvermereDawn"
    "hullcrusher" | "tft9itemornnhullbreaker" -> "TFT9_Item_OrnnHullbreaker"
    "goldcollector" | "tft4itemornnthecollector" -> "TFT4_Item_OrnnTheCollector"
    "blightingjewel" | "tftitemartifactblightingjewel" ->
      "TFT_Item_Artifact_BlightingJewel"
    "dawncore" | "tftitemartifactdawncore" -> "TFT_Item_Artifact_Dawncore"
    "eternalpact" | "tftitemartifacteternalpact" ->
      "TFT_Item_Artifact_EternalPact"
    "flickerblades" | "tftitemartifactflickerblades" ->
      "TFT_Item_Artifact_Flickerblades"
    "forbiddenidol" | "tftitemartifactforbiddenidol" ->
      "TFT_Item_Artifact_ForbiddenIdol"
    "gamblersblade" | "tftitemartifactgamblersblade" ->
      "TFT_Item_Artifact_GamblersBlade"
    "hellfirehatchet" | "tftitemartifacthellfirehatchet" ->
      "TFT_Item_Artifact_HellfireHatchet"
    "horizonfocus" | "tftitemartifacthorizonfocus" ->
      "TFT_Item_Artifact_HorizonFocus"
    "infinityforce" | "tft4itemornninfinityforce" ->
      "TFT4_Item_OrnnInfinityForce"
    "lightshieldcrest" | "tftitemartifactlightshieldcrest" ->
      "TFT_Item_Artifact_LightshieldCrest"
    "ludenstempest" | "tftitemartifactludenstempest" ->
      "TFT_Item_Artifact_LudensTempest"
    "mittens" | "tftitemartifactmittens" -> "TFT_Item_Artifact_Mittens"
    "mogulsmail" | "tftitemartifactmogulsmail" -> "TFT_Item_Artifact_MogulsMail"
    "prowlersclaw" | "tftitemartifactprowlersclaw" ->
      "TFT_Item_Artifact_ProwlersClaw"
    "rapidfirecannon" | "tftitemartifactrapidfirecannon" ->
      "TFT_Item_Artifact_RapidFirecannon"
    "seekersarmguard" | "tftitemartifactseekersarmguard" ->
      "TFT_Item_Artifact_SeekersArmguard"
    "spectralcutlass" | "tftitemartifactspectralcutlass" ->
      "TFT_Item_Artifact_SpectralCutlass"
    "suspicioustrenchcoat" | "tftitemartifactsuspicioustrenchcoat" ->
      "TFT_Item_Artifact_SuspiciousTrenchCoat"
    "talismanofascension" | "tftitemartifacttalismanofascension" ->
      "TFT_Item_Artifact_TalismanOfAscension"
    "trickstersglass" | "tft9itemornntrickstersglass" ->
      "TFT9_Item_OrnnTrickstersGlass"
    "unendingdespair" | "tftitemartifactunendingdespair" ->
      "TFT_Item_Artifact_UnendingDespair"
    "vampiricscepter" | "tftitemartifactvampiricscepter" ->
      "TFT_Item_Artifact_VampiricScepter"
    "aegisofdawn" | "tftitemartifactaegisofdawn" ->
      "TFT_Item_Artifact_AegisOfDawn"
    other ->
      case string.contains(other, "emblem") {
        // Set 19 trait emblems use the Spatula icon until Set 19 CDN emblem PNGs publish
        True -> "TFT_Item_Spatula"
        False ->
          case
            string.starts_with(stripped, "TFT5_Item_")
            || string.starts_with(stripped, "TFT_Item_")
            || string.starts_with(stripped, "TFT4_Item_")
            || string.starts_with(stripped, "TFT9_Item_")
          {
            True -> stripped
            False ->
              case string.starts_with(other, "radiant") {
                True -> {
                  let base = string.drop_start(other, 7)
                  case item_icon_url(base) {
                    "" -> ""
                    base_url ->
                      base_url
                      |> string.replace("/TFT_Item_", "/TFT5_Item_")
                      |> string.replace(".png", "Radiant.png")
                  }
                }
                False -> ""
              }
          }
      }
  }
  case api_key {
    "" -> ""
    k ->
      case string.starts_with(k, "https://") {
        True -> k
        False ->
          "https://ddragon.leagueoflegends.com/cdn/"
          <> ddragon_tft_version
          <> "/img/tft-item/"
          <> k
          <> ".png"
      }
  }
}

/// Compact 16x16 item icon with live TFT item artwork and monogram fallback.
pub fn item_icon(name: String, icon_url: String) -> Element(msg) {
  let resolved = case is_renderable_url(icon_url) {
    True -> string.trim(icon_url)
    False -> item_icon_url(name)
  }
  let media = case resolved {
    "" ->
      html.span([attribute.class("hg-item-fallback")], [
        html.text(monogram(name)),
      ])
    url ->
      html.img([
        attribute.class("hg-item-img"),
        attribute.src(url),
        attribute.alt(name),
        attribute.attribute("loading", "lazy"),
      ])
  }
  html.span(
    [attribute.class("hg-item-icon"), attribute.attribute("title", name)],
    [media],
  )
}

/// Horizontal micro-strip of up to 3 Best-in-Slot item icons.
pub fn bis_item_strip(items: List(#(String, String))) -> Element(msg) {
  html.div(
    [attribute.class("hg-item-strip")],
    items
      |> list.take(3)
      |> list.map(fn(pair) { item_icon(pair.0, pair.1) }),
  )
}

/// Trait chip with verified HTTPS icon or crisp geometric hex pip fallback (zero broken images).
pub fn trait_badge(
  name: String,
  icon_url: String,
  tier_level: Int,
) -> Element(msg) {
  let trimmed = string.trim(icon_url)
  let icon = case string.starts_with(trimmed, "https://") {
    True ->
      html.img([
        attribute.class("hg-trait-img"),
        attribute.src(trimmed),
        attribute.alt(name),
        attribute.attribute("loading", "lazy"),
      ])
    False ->
      svg.svg(
        [
          attribute.class("hg-trait-pip"),
          attribute.attribute("viewBox", "0 0 12 12"),
          attribute.attribute("aria-hidden", "true"),
        ],
        [
          svg.polygon([
            attribute.attribute("points", "6,1 11,3.5 11,8.5 6,11 1,8.5 1,3.5"),
          ]),
        ],
      )
  }
  html.span(
    [attribute.class("hg-trait-badge"), attribute.attribute("title", name)],
    [
      icon,
      html.span([attribute.class("num")], [html.text(int.to_string(tier_level))]),
      html.span([], [html.text(name)]),
    ],
  )
}

/// Augment chip with silver/gold/prismatic border token.
pub fn augment_badge(
  name: String,
  icon_url: String,
  tier: AugmentBadgeTier,
) -> Element(msg) {
  let tier_cls = case tier {
    SilverBadge -> "hg-augment-badge hg-augment-badge--silver"
    GoldBadge -> "hg-augment-badge hg-augment-badge--gold"
    PrismaticBadge -> "hg-augment-badge hg-augment-badge--prismatic"
  }
  let icon = case is_renderable_url(icon_url) {
    True ->
      html.img([
        attribute.class("hg-augment-img"),
        attribute.src(string.trim(icon_url)),
        attribute.alt(name),
        attribute.attribute("loading", "lazy"),
      ])
    False -> element.none()
  }
  html.span([attribute.class(tier_cls), attribute.attribute("title", name)], [
    icon,
    html.span([], [html.text(name)]),
  ])
}

/// Custom stylized Hexglass faceted shield crest for S / A / B / C meta tiers.
pub fn tier_badge(tier: CompTier) -> Element(msg) {
  let label = case tier {
    TierS -> "S"
    TierA -> "A"
    TierB -> "B"
    TierC -> "C"
  }
  grade_crest(label)
}

/// Unified faceted SVG shield crest for S+ / S / A / B / C / D tiers & review grades.
pub fn grade_crest(grade: String) -> Element(msg) {
  let cls = case string.uppercase(string.trim(grade)) {
    "S+" | "S" -> "hg-tier-badge hg-tier-badge--s hg-tier-crest"
    "A" -> "hg-tier-badge hg-tier-badge--a hg-tier-crest"
    "B" -> "hg-tier-badge hg-tier-badge--b hg-tier-crest"
    _ -> "hg-tier-badge hg-tier-badge--c hg-tier-crest"
  }
  html.span([attribute.class(cls), attribute.attribute("data-tier", grade)], [
    svg.svg(
      [
        attribute.class("hg-tier-crest-svg"),
        attribute.attribute("viewBox", "0 0 28 30"),
        attribute.attribute("aria-hidden", "true"),
      ],
      [
        svg.polygon([
          attribute.class("hg-tier-crest-outer"),
          attribute.attribute("points", "14,1 26,5 26,18 14,29 2,18 2,5"),
        ]),
        svg.polygon([
          attribute.class("hg-tier-crest-inner"),
          attribute.attribute(
            "points",
            "14,3.5 23.5,6.8 23.5,17 14,26 4.5,17 4.5,6.8",
          ),
        ]),
      ],
    ),
    html.span([attribute.class("num hg-tier-crest-label")], [html.text(grade)]),
  ])
}
