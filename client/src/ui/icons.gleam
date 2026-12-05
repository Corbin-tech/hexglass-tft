import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/string
import hexglass/domain.{type CompTier, TierA, TierB, TierC, TierS}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg
import lustre/event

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
/// Flat pattern match avoids rebuilding the 94-unit list and re-slugifying
/// every name on each portrait render.
fn is_set19_unit(slug: String) -> Bool {
  case slug {
    "ahri"
    | "akalikda"
    | "akalitd"
    | "alistar"
    | "alune"
    | "amumu"
    | "annie"
    | "aphelios"
    | "ashe"
    | "aurora"
    | "bard"
    | "baronnashor"
    | "braum"
    | "briar"
    | "camille"
    | "draven"
    | "drmundo"
    | "ekko"
    | "elise"
    | "evelynn"
    | "ezreal"
    | "galio"
    | "garen"
    | "gnar"
    | "gragas"
    | "graves"
    | "gwen"
    | "illaoi"
    | "janna"
    | "jax"
    | "jhin"
    | "jinx"
    | "kaisa"
    | "karthus"
    | "katarina"
    | "kayle"
    | "kayn"
    | "kennen"
    | "kobuko"
    | "ksante"
    | "leesin"
    | "leona"
    | "lillia"
    | "locke"
    | "lucian"
    | "lulu"
    | "lux"
    | "malzahar"
    | "mel"
    | "missfortune"
    | "mordekaiser"
    | "nasus"
    | "neeko"
    | "nidalee"
    | "nunuwillump"
    | "olaf"
    | "pyke"
    | "qiyana"
    | "rakan"
    | "rell"
    | "renataglasc"
    | "renekton"
    | "samira"
    | "senna"
    | "seraphine"
    | "sett"
    | "shyvana"
    | "smeech"
    | "sona"
    | "swain"
    | "syndra"
    | "taliyah"
    | "taric"
    | "teemo"
    | "thresh"
    | "tibbers"
    | "tristana"
    | "twistedfate"
    | "varus"
    | "vayne"
    | "vi"
    | "viego"
    | "vladimir"
    | "wukong"
    | "xayah"
    | "yasuo"
    | "yone"
    | "yorick"
    | "yunara"
    | "yuumi"
    | "zac"
    | "zeri"
    | "ziggs"
    | "zoe" -> True
    _ -> False
  }
}

/// Maps a Set 19 champion display name to Riot's always-live Data Dragon
/// zoomed-in face-centered portrait (`img/champion/<Key>.png`). Returns ""
/// for pure TFT-original non-League units so they render a clean monogram.
fn champion_splash_url(name: String) -> String {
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
  view_unit_portrait(name, resolved_url, cost, star_level, [])
}

pub fn unit_portrait_with_fallback(
  name: String,
  url: String,
  cost: Int,
  on_image_error: msg,
) -> Element(msg) {
  view_unit_portrait(name, url, cost, 1, [
    event.on("error", decode.success(on_image_error)),
  ])
}

fn view_unit_portrait(
  name: String,
  resolved_url: String,
  cost: Int,
  star_level: Int,
  img_attributes: List(attribute.Attribute(msg)),
) -> Element(msg) {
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
        attribute.attribute("loading", "lazy"),
        attribute.attribute("decoding", "async"),
        ..img_attributes
      ])
    }
  }

  let stars = case star_level {
    s if s >= 3 ->
      html.span(
        [
          attribute.class("hg-unit-stars hg-unit-stars--max"),
          attribute.title("Target 3★"),
        ],
        [html.text("★★★")],
      )
    2 ->
      html.span(
        [
          attribute.class("hg-unit-stars"),
          attribute.title("Target 2★"),
        ],
        [html.text("★★")],
      )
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

fn unit_media(name: String, icon_url: String) -> Element(msg) {
  let resolved_url = case is_renderable_url(icon_url) {
    True -> string.trim(icon_url)
    False -> unit_image_url(name)
  }

  case resolved_url {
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
        attribute.attribute("loading", "lazy"),
        attribute.attribute("decoding", "async"),
      ])
    }
  }
}

/// Portrait for a recommended lineup: `star_target` is the upgrade goal, shown
/// as a numeric corner chip (`2★` outlined, `3★` filled). 0 or 1 = no target.
pub fn unit_target_portrait(
  name: String,
  icon_url: String,
  cost: Int,
  star_target: Int,
) -> Element(msg) {
  let target = case star_target {
    s if s >= 3 -> Ok(#("3", "hg-star-target hg-star-target--max"))
    2 -> Ok(#("2", "hg-star-target"))
    _ -> Error(Nil)
  }
  html.div(
    [
      attribute.class("hg-unit-tile"),
      attribute.attribute("data-cost", int.to_string(cost)),
    ],
    [
      html.div([attribute.class(cost_frame_class(cost))], [
        unit_media(name, icon_url),
      ]),
      case target {
        Ok(#(n, class)) ->
          html.span(
            [
              attribute.class(class),
              attribute.attribute("role", "img"),
              attribute.attribute("aria-label", "Target: " <> n <> " stars"),
            ],
            [html.text(n <> "★")],
          )
        Error(Nil) -> element.none()
      },
    ],
  )
}

/// Maps TFT item display names or API IDs to Riot Data Dragon 16.23.1
/// official Set 19 item artwork (`img/tft-item/DA_*.png`).
/// Every filename below is verified against `16.23.1/data/en_US/tft-item.json`.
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
    |> string.replace(".", "")
    |> string.replace(" ", "")
    |> string.replace("_", "")
    |> string.replace("-", "")
    |> string.replace("/", "")
  let api_key = case clean {
    "" -> ""
    // Base components (all 10)
    "bfsword" | "tftitembfsword" | "dacomponentbfsword" ->
      "DA_Component_BFSword"
    "recurvebow" | "tftitemrecurvebow" | "dacomponentrecurvebow" ->
      "DA_Component_RecurveBow"
    "needlesslylargerod"
    | "tftitemneedlesslylargerod"
    | "dacomponentneedlesslylargerod" -> "DA_Component_NeedlesslyLargeRod"
    "tearofthegoddess"
    | "tftitemtearofthegoddess"
    | "dacomponenttearofthegoddess" -> "DA_Component_TearOfTheGoddess"
    "chainvest" | "tftitemchainvest" | "dacomponentchainvest" ->
      "DA_Component_ChainVest"
    "negatroncloak" | "tftitemnegatroncloak" | "dacomponentnegatroncloak" ->
      "DA_Component_NegatronCloak"
    "giantsbelt" | "tftitemgiantsbelt" | "dacomponentgiantsbelt" ->
      "DA_Component_GiantsBelt"
    "sparringgloves" | "tftitemsparringgloves" | "dacomponentsparringgloves" ->
      "DA_Component_SparringGloves"
    "spatula" | "tftitemspatula" | "dacomponentspatula" ->
      "DA_Component_Spatula"
    "fryingpan" | "tftitemfryingpan" | "dacomponentfryingpan" ->
      "DA_Component_FryingPan"
    // Regular craftable items (all 36)
    "adaptivehelm" | "tftitemadaptivehelm" | "daadaptivehelm" ->
      "DA_AdaptiveHelm"
    "archangelsstaff" | "tftitemarchangelsstaff" | "daarchangelsstaff" ->
      "DA_ArchangelsStaff"
    "bloodthirster" | "tftitembloodthirster" | "dabloodthirster" ->
      "DA_Bloodthirster"
    "bluebuff" | "tftitembluebuff" | "dabluebuff" -> "DA_BlueBuff"
    "bramblevest" | "tftitembramblevest" | "dabramblevest" -> "DA_BrambleVest"
    "crownguard" | "tftitemcrownguard" | "dacrownguard" -> "DA_Crownguard"
    "deathblade" | "tftitemdeathblade" | "dadeathblade" -> "DA_Deathblade"
    "dragonsclaw" | "tftitemdragonsclaw" | "dadragonsclaw" -> "DA_DragonsClaw"
    "edgeofnight" | "tftitemguardianangel" | "daedgeofnight" -> "DA_EdgeOfNight"
    "evenshroud" | "tftitemspectralgauntlet" | "daevenshroud" -> "DA_Evenshroud"
    "gargoylestoneplate"
    | "tftitemgargoylestoneplate"
    | "dagargoylestoneplate" -> "DA_GargoyleStoneplate"
    "giantslayer" | "tftitemmadredsbloodrazor" | "dagiantslayer" ->
      "DA_GiantSlayer"
    "guardbreaker"
    | "strikersflail"
    | "tftitempowergauntlet"
    | "dastrikersflail" -> "DA_StrikersFlail"
    "guinsoosrageblade"
    | "rageblade"
    | "tftitemguinsoosrageblade"
    | "daguinsoosrageblade" -> "DA_GuinsoosRageblade"
    "handofjustice" | "tftitemunstableconcoction" | "dahandofjustice" ->
      "DA_HandOfJustice"
    "hextechgunblade" | "tftitemhextechgunblade" | "dahextechgunblade" ->
      "DA_HextechGunblade"
    "infinityedge" | "tftiteminfinityedge" | "dainfinityedge" ->
      "DA_InfinityEdge"
    "ionicspark" | "tftitemionicspark" | "daionicspark" -> "DA_IonicSpark"
    "jeweledgauntlet" | "tftitemjeweledgauntlet" | "dajeweledgauntlet" ->
      "DA_JeweledGauntlet"
    "krakensfury"
    | "runaanshurricane"
    | "tftitemrunaanshurricane"
    | "dakrakensfury" -> "DA_KrakensFury"
    "lastwhisper" | "tftitemlastwhisper" | "dalastwhisper" -> "DA_LastWhisper"
    "morellonomicon" | "tftitemmorellonomicon" | "damorellonomicon" ->
      "DA_Morellonomicon"
    "nashorstooth" | "tftitemleviathan" | "danashorstooth" -> "DA_NashorsTooth"
    "protectorsvow" | "tftitemfrozenheart" | "daprotectorsvow" ->
      "DA_ProtectorsVow"
    "quicksilver" | "tftitemquicksilver" | "daquicksilver" -> "DA_Quicksilver"
    "rabadonsdeathcap"
    | "deathcap"
    | "tftitemrabadonsdeathcap"
    | "darabadonsdeathcap" -> "DA_RabadonsDeathcap"
    "redbuff" | "tftitemrapidfirecannon" | "daredbuff" -> "DA_RedBuff"
    "spearofshojin" | "tftitemspearofshojin" | "daspearofshojin" ->
      "DA_SpearOfShojin"
    "spiritvisage" | "redemption" | "tftitemredemption" | "daspiritvisage" ->
      "DA_SpiritVisage"
    "steadfastheart"
    | "nightharvester"
    | "tftitemnightharvester"
    | "dasteadfastheart" -> "DA_SteadfastHeart"
    "steraksgage" | "tftitemsteraksgage" | "dasteraksgage" -> "DA_SteraksGage"
    "sunfirecape" | "tftitemredbuff" | "dasunfirecape" -> "DA_SunfireCape"
    "thiefsgloves" | "tftitemthiefsgloves" | "dathiefsgloves" ->
      "DA_ThiefsGloves"
    "titansresolve" | "tftitemtitansresolve" | "datitansresolve" ->
      "DA_TitansResolve"
    "voidstaff" | "tftitemstatikkshiv" | "davoidstaff" -> "DA_VoidStaff"
    "warmogsarmor" | "warmogs" | "tftitemwarmogsarmor" | "dawarmogsarmor" ->
      "DA_WarmogsArmor"
    // Special / Tactician / Support items (all 7)
    "tacticianscrown" | "tftitemforceofnature" | "datacticianscrown" ->
      "DA_TacticiansCrown"
    "tacticianscape" | "tftitemtacticiansring" | "datacticianscape" ->
      "DA_TacticiansCape"
    "tacticiansshield" | "tftitemtacticiansscepter" | "datacticiansshield" ->
      "DA_TacticiansShield"
    "chaliceofpower" | "tftitemchalice" | "dachaliceofpower" ->
      "DA_ChaliceOfPower"
    "randuinsomen" | "tftitemranduinsomen" | "daranduinsomen" ->
      "DA_RanduinsOmen"
    "zekesherald" | "tftitemzekesherald" | "dazekesherald" -> "DA_ZekesHerald"
    "zzrotportal" | "tftitemzzrotportal" | "dazzrotportal" -> "DA_ZZRotPortal"
    // Radiant items (all 36 — exact Data Dragon 16.23.1 filenames)
    "radiantadaptivehelm"
    | "tft5itemadaptivehelmradiant"
    | "daadaptivehelmradiant" -> "DA_AdaptiveHelm_Radiant"
    "radiantarchangelsstaff"
    | "tft5itemarchangelsstaffradiant"
    | "daarchangelsstaffradiant" -> "DA_ArchangelsStaffRadiant"
    "radiantbloodthirster"
    | "tft5itembloodthirsterradiant"
    | "dabloodthirsterradiant" -> "DA_BloodthirsterRadiant"
    "radiantbluebuff" | "tft5itembluebuffradiant" | "dabluebuffradiant" ->
      "DA_BlueBuffRadiant"
    "radiantbramblevest"
    | "tft5itembramblevestradiant"
    | "dabramblevestradiant" -> "DA_BrambleVestRadiant"
    "radiantcrownguard"
    | "prismaticcrownguard"
    | "tft5itemcrownguardradiant"
    | "dacrownguardradiant" -> "DA_CrownguardRadiant"
    "radiantdeathblade" | "tft5itemdeathbladeradiant" | "dadeathbladeradiant" ->
      "DA_DeathbladeRadiant"
    "radiantdragonsclaw"
    | "tft5itemdragonsclawradiant"
    | "dadragonsclawradiant" -> "DA_DragonsClawRadiant"
    "radiantedgeofnight"
    | "tft5itemguardianangelradiant"
    | "daedgeofnightradiant" -> "DA_EdgeOfNightRadiant"
    "radiantevenshroud"
    | "tft5itemspectralgauntletradiant"
    | "daevenshroudradiant" -> "DA_EvenshroudRadiant"
    "radiantgargoylestoneplate"
    | "tft5itemgargoylestoneplateradiant"
    | "dagargoylestoneplateradiant" -> "DA_GargoyleStoneplate_Radiant"
    "radiantgiantslayer"
    | "tft5itemmadredsbloodrazorradiant"
    | "dagiantslayerradiant" -> "DA_GiantSlayer_Radiant"
    "radiantstrikersflail"
    | "radiantguardbreaker"
    | "tft5itempowergauntletradiant"
    | "dastrikersflailradiant" -> "DA_StrikersFlailRadiant"
    "radiantguinsoosrageblade"
    | "tft5itemguinsoosragebladeradiant"
    | "daguinsoosragebladeradiant" -> "DA_GuinsoosRagebladeRadiant"
    "radianthandofjustice"
    | "tft5itemunstableconcoctionradiant"
    | "dahandofjusticeradiant" -> "DA_HandOfJusticeRadiant"
    "radianthextechgunblade"
    | "tft5itemhextechgunbladeradiant"
    | "dahextechgunbladeradiant" -> "DA_HextechGunbladeRadiant"
    "radiantinfinityedge"
    | "tft5iteminfinityedgeradiant"
    | "dainfinityedgeradiant" -> "DA_InfinityEdgeRadiant"
    "radiantionicspark" | "tft5itemionicsparkradiant" | "daionicsparkradiant" ->
      "DA_IonicSparkRadiant"
    "radiantjeweledgauntlet"
    | "tft5itemjeweledgauntletradiant"
    | "dajeweledgauntletradiant" -> "DA_JeweledGauntletRadiant"
    "radiantkrakensfury"
    | "radiantrunaanshurricane"
    | "tft5itemrunaanshurricaneradiant"
    | "dakrakensfuryradiant" -> "DA_KrakensFury_Radiant"
    "radiantlastwhisper"
    | "tft5itemlastwhisperradiant"
    | "dalastwhisperradiant" -> "DA_LastWhisperRadiant"
    "radiantmorellonomicon"
    | "tft5itemmorellonomiconradiant"
    | "damorellonomiconradiant" -> "DA_MorellonomiconRadiant"
    "radiantnashorstooth"
    | "tft5itemleviathanradiant"
    | "danashorstoothradiant" -> "DA_NashorsToothRadiant"
    "radiantprotectorsvow"
    | "tft5itemfrozenheartradiant"
    | "daprotectorsvowradiant" -> "DA_ProtectorsVowRadiant"
    "radiantquicksilver"
    | "tft5itemquicksilverradiant"
    | "daquicksilverradiant" -> "DA_QuicksilverRadiant"
    "radiantrabadonsdeathcap"
    | "tft5itemrabadonsdeathcapradiant"
    | "darabadonsdeathcapradiant" -> "DA_RabadonsDeathcap_Radiant"
    "radiantredbuff" | "tft5itemrapidfirecannonradiant" | "daredbuffradiant" ->
      "DA_RedBuffRadiant"
    "radiantspearofshojin"
    | "tft5itemspearofshojinradiant"
    | "daspearofshojinradiant" -> "DA_SpearOfShojinRadiant"
    "radiantspiritvisage"
    | "radiantredemption"
    | "tft5itemredemptionradiant"
    | "daspiritvisageradiant" -> "DA_SpiritVisage_Radiant"
    "radiantsteadfastheart"
    | "radiantnightharvester"
    | "tft5itemnightharvesterradiant"
    | "dasteadfastheartradiant" -> "DA_SteadfastHeartRadiant"
    "radiantsteraksgage"
    | "tft5itemsteraksgageradiant"
    | "dasteraksgageradiant" -> "DA_SteraksGageRadiant"
    "radiantsunfirecape" | "tft5itemredbuffradiant" | "dasunfirecaperadiant" ->
      "DA_SunfireCape_Radiant"
    "radiantthiefsgloves"
    | "tft5itemthiefsglovesradiant"
    | "dathiefsglovesradiant" -> "DA_ThiefsGlovesRadiant"
    "radianttitansresolve"
    | "tft5itemtitansresolveradiant"
    | "datitansresolveradiant" -> "DA_TitansResolve_Radiant"
    "radiantvoidstaff"
    | "radiantstatikkshiv"
    | "tft5itemstatikkshivradiant"
    | "davoidstaffradiant" -> "DA_VoidStaffRadiant"
    "radiantwarmogsarmor"
    | "tft5itemwarmogsarmorradiant"
    | "dawarmogsarmorradiant" -> "DA_WarmogsArmorRadiant"
    // Ornn Artifacts (all 32 Set 19 artifacts — exact Data Dragon 16.23.1 filenames)
    "aegisofdawn" | "tftitemartifactaegisofdawn" | "daartifactaegisofdawn" ->
      "DA_Artifact_AegisOfDawn"
    "aegisofdusk" | "tftitemartifactaegisofdusk" | "daartifactaegisofdusk" ->
      "DA_Artifact_AegisOfDusk"
    "blightingjewel"
    | "tftitemartifactblightingjewel"
    | "daartifactblightingjewel" -> "DA_Artifact_BlightingJewel"
    "cappajuice" | "tftitemartifactcappajuice" | "daartifactcappajuice" ->
      "DA_Artifact_CappaJuice"
    "dawncore" | "tftitemartifactdawncore" | "daartifactdawncore" ->
      "DA_Artifact_Dawncore"
    "deathsdefiance"
    | "tft4itemornndeathsdefiance"
    | "daartifactdeathsdefiance" -> "DA_Artifact_DeathsDefiance"
    "eternalpact" | "tftitemartifacteternalpact" | "daartifacteternalpact" ->
      "DA_Artifact_EternalPact"
    "fishbones" | "tftitemartifactfishbones" | "daartifactfishbones" ->
      "DA_Artifact_Fishbones"
    "flickerblades"
    | "tftitemartifactflickerblades"
    | "daartifactnavoriflickerblade" -> "DA_Artifact_NavoriFlickerblade"
    "forbiddenidol"
    | "tftitemartifactforbiddenidol"
    | "daartifactforbiddenidol" -> "DA_Artifact_ForbiddenIdol"
    "gamblersblade"
    | "tftitemartifactgamblersblade"
    | "daartifactgamblersblade" -> "DA_Artifact_GamblersBlade"
    "goldcollector" | "tft4itemornnthecollector" | "daartifactgoldcollector" ->
      "DA_Artifact_GoldCollector"
    "hellfirehatchet"
    | "tftitemartifacthellfirehatchet"
    | "daartifacthellfirehatchet" -> "DA_Artifact_HellfireHatchet"
    "horizonfocus"
    | "snipersfocus"
    | "tftitemartifacthorizonfocus"
    | "tft9itemornnhorizonfocus"
    | "daartifacthorizonfocus" -> "DA_Artifact_HorizonFocus"
    "hullcrusher" | "tft9itemornnhullbreaker" | "daartifacthullcrusher" ->
      "DA_Artifact_Hullcrusher"
    "infinityforce" | "tft4itemornninfinityforce" | "daartifactinfinityforce" ->
      "DA_Artifact_InfinityForce"
    "lichbane" | "tftitemartifactlichbane" | "daartifactlichbane" ->
      "DA_Artifact_LichBane"
    "lightshieldcrest"
    | "tftitemartifactlightshieldcrest"
    | "daartifactlightshieldcrest" -> "DA_Artifact_LightshieldCrest"
    "ludenstempest"
    | "tftitemartifactludenstempest"
    | "daartifactludenstempest" -> "DA_Artifact_LudensTempest"
    "manazane" | "tft4itemornnmuramana" | "daartifactmanazane" ->
      "DA_Artifact_Manazane"
    "mittens" | "tftitemartifactmittens" | "daartifactmittens" ->
      "DA_Artifact_Mittens"
    "mogulsmail" | "tftitemartifactmogulsmail" | "daartifactmogulsmail" ->
      "DA_Artifact_MogulsMail"
    "rapidfirecannon"
    | "tftitemartifactrapidfirecannon"
    | "daartifactrapidfirecannon" -> "DA_Artifact_RapidFireCannon"
    "seekersarmguard"
    | "tftitemartifactseekersarmguard"
    | "daartifactseekersarmguard" -> "DA_Artifact_SeekersArmguard"
    "silvermeredawn"
    | "tftitemartifactsilvermeredawn"
    | "daartifactsilvermeredawn" -> "DA_Artifact_SilvermereDawn"
    "statikkshiv" | "tftitemartifactstatikkshiv" | "daartifactstatikkshiv" ->
      "DA_Artifact_StatikkShiv"
    "talismanofascension"
    | "tftitemartifacttalismanofascension"
    | "daitemartifacttalismanofascension" ->
      "DA_Item_Artifact_TalismanOfAscension"
    "theindomitable"
    | "tftitemartifacttheindomitable"
    | "daartifacttheindomitable" -> "DA_Artifact_TheIndomitable"
    "titanichydra" | "tftitemartifacttitanichydra" | "daartifacttitanichydra" ->
      "DA_Artifact_TitanicHydra"
    "voidgauntlet" | "tftitemartifactvoidgauntlet" | "daartifactvoidgauntlet" ->
      "DA_Artifact_VoidGauntlet"
    "witsend" | "tftitemartifactwitsend" | "daartifactwitsend" ->
      "DA_Artifact_WitsEnd"
    "zhonyasparadox"
    | "tft4itemornnzhonyasparadox"
    | "daartifactzhonyasparadox" -> "DA_Artifact_ZhonyasParadox"
    // Set 19 Trait Emblems (all 20 — official Data Dragon 16.23.1 emblem PNGs)
    "arcanistemblem" | "tft19itemarcanistemblemitem" | "daarcanist19emblem" ->
      "DA_Arcanist19_Emblem"
    "beachpopemblem" | "tft19itembeachpopemblemitem" | "daoceansong19emblem" ->
      "DA_Oceansong19_Emblem"
    "bodyguardemblem"
    | "tft19itembodyguardemblemitem"
    | "dabodyguard19emblem" -> "DA_Bodyguard19_Emblem"
    "choreographeremblem"
    | "tft19itemchoreographeremblemitem"
    | "dachoreographer19emblem" -> "DA_Choreographer19_Emblem"
    "classicalemblem"
    | "tft19itemclassicalemblemitem"
    | "davirtuosos19emblem" -> "DA_Virtuosos19_Emblem"
    "frontmanemblem" | "tft19itemfrontmanemblemitem" | "dafrontman19emblem" ->
      "DA_Frontman19_Emblem"
    "heartsteelemblem"
    | "tft19itemheartsteelemblemitem"
    | "daheartsteel19emblem" -> "DA_Heartsteel19_Emblem"
    "hitmakeremblem" | "tft19itemhitmakeremblemitem" | "dahitmaker19emblem" ->
      "DA_Hitmaker19_Emblem"
    "illbeatsemblem" | "tft19itemillbeatsemblemitem" | "daillbeats19emblem" ->
      "DA_IllBeats19_Emblem"
    "ionicsparkemblem"
    | "tft19itemionicsparkemblemitem"
    | "daionicspark19emblem" -> "DA_IonicSpark19_Emblem"
    "jazzemblem" | "tft19itemjazzemblemitem" | "dajazz19emblem" ->
      "DA_Jazz19_Emblem"
    "juggernautemblem"
    | "tft19itemjuggernautemblemitem"
    | "dajuggernaut19emblem" -> "DA_Juggernaut19_Emblem"
    "kdaemblem" | "tft19itemkdaemblemitem" | "dakda19emblem" ->
      "DA_KDA19_Emblem"
    "manageremblem" | "tft19itemmanageremblemitem" | "damanager19emblem" ->
      "DA_Manager19_Emblem"
    "pentakillemblem"
    | "tft19itempentakillemblemitem"
    | "dapentakill19emblem" -> "DA_Pentakill19_Emblem"
    "renegadeemblem" | "tft19itemrenegadeemblemitem" | "darenegade19emblem" ->
      "DA_Renegade19_Emblem"
    "rockemblem" | "tft19itemrockemblemitem" | "dademonvision19emblem" ->
      "DA_DemonVision19_Emblem"
    "slayeremblem" | "tft19itemslayeremblemitem" | "damosher19emblem" ->
      "DA_Mosher19_Emblem"
    "swiftstrikeremblem"
    | "tft19itemswiftstrikeremblemitem"
    | "daswiftstriker19emblem" -> "DA_Swiftstriker19_Emblem"
    "truedamageemblem"
    | "tft19itemtruedamageemblemitem"
    | "datruedamage19emblem" -> "DA_TrueDamage19_Emblem"
    other ->
      case string.contains(other, "emblem") {
        True -> "DA_Component_Spatula"
        False -> ""
      }
  }
  case api_key {
    "" -> ""
    k ->
      "https://ddragon.leagueoflegends.com/cdn/"
      <> ddragon_tft_version
      <> "/img/tft-item/"
      <> k
      <> ".png"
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
