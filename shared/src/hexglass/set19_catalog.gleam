import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{type ItemFamily, Artifact, Emblem, Radiant, Support}

pub type ItemCategory {
  ComponentItem
  RegularItem
  ArtifactItem
  RadiantItem
  EmblemItem
  SupportItem
}

pub type Set19Item {
  Set19Item(api_name: String, name: String, category: ItemCategory)
}

pub type TraitTierKind {
  TraitInactive
  TraitBronze
  TraitSilver
  TraitGold
  TraitPrismatic
}

pub type UnlockableChampion {
  UnlockableChampion(
    unit_id: String,
    name: String,
    cost: Int,
    condition: String,
  )
}

pub fn item_category_to_string(cat: ItemCategory) -> String {
  case cat {
    ComponentItem -> "component"
    RegularItem -> "regular"
    ArtifactItem -> "artifact"
    RadiantItem -> "radiant"
    EmblemItem -> "emblem"
    SupportItem -> "support"
  }
}

pub fn classify_item(api_name: String, display_name: String) -> ItemCategory {
  let lower_id = string.lowercase(api_name)
  let lower_name = string.lowercase(display_name)
  case
    matches_family_id(Radiant, lower_id)
    || string.starts_with(lower_name, "radiant ")
    || string.starts_with(lower_name, "prismatic "),
    matches_family_id(Artifact, lower_id),
    matches_family_id(Emblem, lower_id) || string.contains(lower_name, "emblem"),
    matches_family_id(Support, lower_id),
    is_base_component(lower_id, lower_name)
  {
    True, _, _, _, _ -> RadiantItem
    _, True, _, _, _ -> ArtifactItem
    _, _, True, _, _ -> EmblemItem
    _, _, _, True, _ -> SupportItem
    _, _, _, _, True -> ComponentItem
    _, _, _, _, _ -> RegularItem
  }
}

pub fn filter_families() -> List(ItemFamily) {
  [Artifact, Radiant, Emblem, Support]
}

pub fn clean_sample_exclusions() -> List(ItemFamily) {
  [Artifact, Radiant, Emblem]
}

pub fn family_key(family: ItemFamily) -> String {
  case family {
    Artifact -> "artifact"
    Radiant -> "radiant"
    Emblem -> "emblem"
    Support -> "support"
  }
}

pub fn parse_family(key: String) -> Result(ItemFamily, Nil) {
  case string.lowercase(key) {
    "artifact" | "ornn" -> Ok(Artifact)
    "radiant" -> Ok(Radiant)
    "emblem" -> Ok(Emblem)
    "support" -> Ok(Support)
    _ -> Error(Nil)
  }
}

pub fn parse_family_ref(token: String) -> Result(ItemFamily, Nil) {
  case string.lowercase(token) {
    "family:" <> key -> parse_family(key)
    _ -> Error(Nil)
  }
}

pub fn family_ref(family: ItemFamily) -> String {
  "family:" <> family_key(family)
}

pub fn family_id_rules(family: ItemFamily) -> #(List(String), List(String)) {
  case family {
    Artifact -> #(["artifact", "ornn"], [])
    Radiant -> #(["radiant"], [])
    Emblem -> #(["emblem"], [])
    Support -> #(
      [],
      list.map(support_items(), fn(item) { string.lowercase(item.api_name) }),
    )
  }
}

fn matches_family_id(family: ItemFamily, lower_id: String) -> Bool {
  let #(parts, ids) = family_id_rules(family)
  list.any(parts, fn(part) { string.contains(lower_id, part) })
  || list.contains(ids, lower_id)
}

fn is_base_component(lower_id: String, lower_name: String) -> Bool {
  case lower_id, lower_name {
    "tft_item_bfsword", _ | _, "b.f. sword" -> True
    "tft_item_recurvebow", _ | _, "recurve bow" -> True
    "tft_item_needlesslylargerod", _ | _, "needlessly large rod" -> True
    "tft_item_tearofthegoddess", _ | _, "tear of the goddess" -> True
    "tft_item_chainvest", _ | _, "chain vest" -> True
    "tft_item_negatroncloak", _ | _, "negatron cloak" -> True
    "tft_item_giantsbelt", _ | _, "giant's belt" -> True
    "tft_item_sparringgloves", _ | _, "sparring gloves" -> True
    "tft_item_spatula", _ | _, "spatula" -> True
    _, _ -> False
  }
}

pub fn base_components() -> List(Set19Item) {
  [
    Set19Item("TFT_Item_BFSword", "B.F. Sword", ComponentItem),
    Set19Item("TFT_Item_RecurveBow", "Recurve Bow", ComponentItem),
    Set19Item(
      "TFT_Item_NeedlesslyLargeRod",
      "Needlessly Large Rod",
      ComponentItem,
    ),
    Set19Item("TFT_Item_TearOfTheGoddess", "Tear of the Goddess", ComponentItem),
    Set19Item("TFT_Item_ChainVest", "Chain Vest", ComponentItem),
    Set19Item("TFT_Item_NegatronCloak", "Negatron Cloak", ComponentItem),
    Set19Item("TFT_Item_GiantsBelt", "Giant's Belt", ComponentItem),
    Set19Item("TFT_Item_SparringGloves", "Sparring Gloves", ComponentItem),
    Set19Item("TFT_Item_Spatula", "Spatula", ComponentItem),
    Set19Item("TFT_Item_FryingPan", "Frying Pan", ComponentItem),
  ]
}

pub fn regular_items() -> List(Set19Item) {
  [
    Set19Item("TFT_Item_AdaptiveHelm", "Adaptive Helm", RegularItem),
    Set19Item("TFT_Item_ArchangelsStaff", "Archangel's Staff", RegularItem),
    Set19Item("TFT_Item_Bloodthirster", "Bloodthirster", RegularItem),
    Set19Item("TFT_Item_BlueBuff", "Blue Buff", RegularItem),
    Set19Item("TFT_Item_BrambleVest", "Bramble Vest", RegularItem),
    Set19Item("TFT_Item_Crownguard", "Crownguard", RegularItem),
    Set19Item("TFT_Item_Deathblade", "Deathblade", RegularItem),
    Set19Item("TFT_Item_DragonsClaw", "Dragon's Claw", RegularItem),
    Set19Item("TFT_Item_GuardianAngel", "Edge of Night", RegularItem),
    Set19Item("TFT_Item_SpectralGauntlet", "Evenshroud", RegularItem),
    Set19Item("TFT_Item_GargoyleStoneplate", "Gargoyle Stoneplate", RegularItem),
    Set19Item("TFT_Item_MadredsBloodrazor", "Giant Slayer", RegularItem),
    Set19Item("TFT_Item_PowerGauntlet", "Striker's Flail", RegularItem),
    Set19Item("TFT_Item_GuinsoosRageblade", "Guinsoo's Rageblade", RegularItem),
    Set19Item("TFT_Item_UnstableConcoction", "Hand of Justice", RegularItem),
    Set19Item("TFT_Item_HextechGunblade", "Hextech Gunblade", RegularItem),
    Set19Item("TFT_Item_InfinityEdge", "Infinity Edge", RegularItem),
    Set19Item("TFT_Item_IonicSpark", "Ionic Spark", RegularItem),
    Set19Item("TFT_Item_JeweledGauntlet", "Jeweled Gauntlet", RegularItem),
    Set19Item("TFT_Item_LastWhisper", "Last Whisper", RegularItem),
    Set19Item("TFT_Item_Morellonomicon", "Morellonomicon", RegularItem),
    Set19Item("TFT_Item_Leviathan", "Nashor's Tooth", RegularItem),
    Set19Item("TFT_Item_FrozenHeart", "Protector's Vow", RegularItem),
    Set19Item("TFT_Item_Quicksilver", "Quicksilver", RegularItem),
    Set19Item("TFT_Item_RabadonsDeathcap", "Rabadon's Deathcap", RegularItem),
    Set19Item("TFT_Item_RapidFireCannon", "Red Buff", RegularItem),
    Set19Item("TFT_Item_Redemption", "Spirit Visage", RegularItem),
    Set19Item("TFT_Item_RunaansHurricane", "Kraken's Fury", RegularItem),
    Set19Item("TFT_Item_SpearOfShojin", "Spear of Shojin", RegularItem),
    Set19Item("TFT_Item_StatikkShiv", "Void Staff", RegularItem),
    Set19Item("TFT_Item_NightHarvester", "Steadfast Heart", RegularItem),
    Set19Item("TFT_Item_SteraksGage", "Sterak's Gage", RegularItem),
    Set19Item("TFT_Item_RedBuff", "Sunfire Cape", RegularItem),
    Set19Item("TFT_Item_ThiefsGloves", "Thief's Gloves", RegularItem),
    Set19Item("TFT_Item_TitansResolve", "Titan's Resolve", RegularItem),
    Set19Item("TFT_Item_WarmogsArmor", "Warmog's Armor", RegularItem),
  ]
}

pub fn artifact_items() -> List(Set19Item) {
  [
    Set19Item(
      "TFT_Item_Artifact_BlightingJewel",
      "Blighting Jewel",
      ArtifactItem,
    ),
    Set19Item("TFT_Item_Artifact_Dawncore", "Dawncore", ArtifactItem),
    Set19Item("TFT4_Item_OrnnDeathsDefiance", "Death's Defiance", ArtifactItem),
    Set19Item("TFT_Item_Artifact_EternalPact", "Eternal Pact", ArtifactItem),
    Set19Item("TFT_Item_Artifact_Fishbones", "Fishbones", ArtifactItem),
    Set19Item("TFT_Item_Artifact_Flickerblades", "Flickerblades", ArtifactItem),
    Set19Item("TFT_Item_Artifact_ForbiddenIdol", "Forbidden Idol", ArtifactItem),
    Set19Item(
      "TFT_Item_Artifact_GamblersBlade",
      "Gambler's Blade",
      ArtifactItem,
    ),
    Set19Item("TFT4_Item_OrnnTheCollector", "Gold Collector", ArtifactItem),
    Set19Item(
      "TFT_Item_Artifact_HellfireHatchet",
      "Hellfire Hatchet",
      ArtifactItem,
    ),
    Set19Item("TFT_Item_Artifact_HorizonFocus", "Horizon Focus", ArtifactItem),
    Set19Item("TFT9_Item_OrnnHullbreaker", "Hullcrusher", ArtifactItem),
    Set19Item("TFT4_Item_OrnnInfinityForce", "Infinity Force", ArtifactItem),
    Set19Item("TFT_Item_Artifact_LichBane", "Lich Bane", ArtifactItem),
    Set19Item(
      "TFT_Item_Artifact_LightshieldCrest",
      "Lightshield Crest",
      ArtifactItem,
    ),
    Set19Item(
      "TFT_Item_Artifact_LudensTempest",
      "Luden's Tempest",
      ArtifactItem,
    ),
    Set19Item("TFT4_Item_OrnnMuramana", "Manazane", ArtifactItem),
    Set19Item("TFT_Item_Artifact_Mittens", "Mittens", ArtifactItem),
    Set19Item("TFT_Item_Artifact_MogulsMail", "Mogul's Mail", ArtifactItem),
    Set19Item(
      "TFT_Item_Artifact_RapidFirecannon",
      "Rapid Firecannon",
      ArtifactItem,
    ),
    Set19Item(
      "TFT_Item_Artifact_SeekersArmguard",
      "Seeker's Armguard",
      ArtifactItem,
    ),
    Set19Item(
      "TFT_Item_Artifact_SilvermereDawn",
      "Silvermere Dawn",
      ArtifactItem,
    ),
    Set19Item(
      "TFT_Item_Artifact_TalismanOfAscension",
      "Talisman of Ascension",
      ArtifactItem,
    ),
    Set19Item("TFT_Item_Artifact_WitsEnd", "Wit's End", ArtifactItem),
    Set19Item("TFT4_Item_OrnnZhonyasParadox", "Zhonya's Paradox", ArtifactItem),
    Set19Item("TFT_Item_Artifact_AegisOfDawn", "Aegis of Dawn", ArtifactItem),
    Set19Item("TFT_Item_Artifact_AegisOfDusk", "Aegis of Dusk", ArtifactItem),
    Set19Item("TFT_Item_Artifact_CappaJuice", "Cappa Juice", ArtifactItem),
    Set19Item("TFT_Item_Artifact_StatikkShiv", "Statikk Shiv", ArtifactItem),
    Set19Item(
      "TFT_Item_Artifact_TheIndomitable",
      "The Indomitable",
      ArtifactItem,
    ),
    Set19Item("TFT_Item_Artifact_TitanicHydra", "Titanic Hydra", ArtifactItem),
    Set19Item("TFT_Item_Artifact_VoidGauntlet", "Void Gauntlet", ArtifactItem),
  ]
}

pub fn radiant_items() -> List(Set19Item) {
  list.map(regular_items(), fn(item) {
    let suffix = string.replace(item.api_name, "TFT_Item_", "")
    Set19Item(
      api_name: "TFT5_Item_" <> suffix <> "Radiant",
      name: "Radiant " <> item.name,
      category: RadiantItem,
    )
  })
}

pub fn emblem_items() -> List(Set19Item) {
  [
    Set19Item("TFT19_Item_KDAEmblemItem", "K/DA Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_HeartsteelEmblemItem",
      "Heartsteel Emblem",
      EmblemItem,
    ),
    Set19Item("TFT19_Item_PentakillEmblemItem", "Pentakill Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_IonicSparkEmblemItem",
      "Ionic Spark Emblem",
      EmblemItem,
    ),
    Set19Item("TFT19_Item_ClassicalEmblemItem", "Classical Emblem", EmblemItem),
    Set19Item("TFT19_Item_BeachPopEmblemItem", "Beach Pop Emblem", EmblemItem),
    Set19Item("TFT19_Item_JazzEmblemItem", "Jazz Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_TrueDamageEmblemItem",
      "True Damage Emblem",
      EmblemItem,
    ),
    Set19Item("TFT19_Item_IllbeatsEmblemItem", "Illbeats Emblem", EmblemItem),
    Set19Item("TFT19_Item_RockEmblemItem", "Rock Emblem", EmblemItem),
    Set19Item("TFT19_Item_ArcanistEmblemItem", "Arcanist Emblem", EmblemItem),
    Set19Item("TFT19_Item_BodyguardEmblemItem", "Bodyguard Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_ChoreographerEmblemItem",
      "Choreographer Emblem",
      EmblemItem,
    ),
    Set19Item("TFT19_Item_FrontmanEmblemItem", "Frontman Emblem", EmblemItem),
    Set19Item("TFT19_Item_HitmakerEmblemItem", "Hitmaker Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_JuggernautEmblemItem",
      "Juggernaut Emblem",
      EmblemItem,
    ),
    Set19Item("TFT19_Item_ManagerEmblemItem", "Manager Emblem", EmblemItem),
    Set19Item("TFT19_Item_RenegadeEmblemItem", "Renegade Emblem", EmblemItem),
    Set19Item("TFT19_Item_SlayerEmblemItem", "Slayer Emblem", EmblemItem),
    Set19Item(
      "TFT19_Item_SwiftstrikerEmblemItem",
      "Swiftstriker Emblem",
      EmblemItem,
    ),
  ]
}

/// Spatula and Frying Pan craftables plus support items. They have no
/// Radiant form, so they stay out of `regular_items()`.
pub fn special_items() -> List(Set19Item) {
  list.append(
    [
      Set19Item("TFT_Item_TacticiansRing", "Tactician's Cape", RegularItem),
      Set19Item("TFT_Item_ForceOfNature", "Tactician's Crown", RegularItem),
      Set19Item("TFT_Item_TacticiansScepter", "Tactician's Shield", RegularItem),
    ],
    support_items(),
  )
}

fn support_items() -> List(Set19Item) {
  [
    Set19Item("TFT_Item_Chalice", "Chalice of Power", SupportItem),
    Set19Item("TFT_Item_RanduinsOmen", "Randuin's Omen", SupportItem),
    Set19Item("TFT_Item_ZekesHerald", "Zeke's Herald", SupportItem),
    Set19Item("TFT_Item_ZZRotPortal", "Zz'Rot Portal", SupportItem),
  ]
}

/// Internal Riot placeholders, trait-only quest/scroll tokens, and consumables
/// that should never surface as equippable items in the Explorer ITEMS table.
pub fn is_excluded_item(item_id: String) -> Bool {
  let lower = string.lowercase(string.trim(item_id))
  list.any(excluded_item_id_parts(), fn(part) { string.contains(lower, part) })
}

pub fn excluded_item_id_parts() -> List(String) {
  [
    "changeme", "dangerousitem", "heavenlyprayer", "uniqueitem",
    "prismaticquestitem", "heavenscale19_", "bard19_", "consumable",
    "greaterencore", "lesserencore", "luckyitemchest", "masterworkupgrade",
    "reforger", "scissorsalvager",
  ]
}

pub fn all_set19_items() -> List(Set19Item) {
  list.flatten([
    regular_items(),
    special_items(),
    artifact_items(),
    radiant_items(),
    emblem_items(),
    base_components(),
  ])
}

/// Snaps a raw trait unit count to its highest active Set 19 breakpoint.
pub fn snap_trait_breakpoint(trait_name: String, raw_count: Int) -> Int {
  collab_solver.active_breakpoint(trait_name, raw_count)
}

/// Classifies an active trait breakpoint into Bronze / Silver / Gold / Prismatic.
pub fn trait_tier_for_count(trait_name: String, count: Int) -> TraitTierKind {
  let bps = collab_solver.trait_breakpoints(trait_name)
  let achieved =
    bps
    |> list.filter(fn(bp) { bp <= count })
    |> list.length
  let total = list.length(bps)
  case achieved, total {
    0, _ -> TraitInactive
    1, 1 -> TraitGold
    a, t if t >= 4 && a >= t -> TraitPrismatic
    a, t if a >= t -> TraitGold
    1, _ -> TraitBronze
    2, _ -> TraitSilver
    _, _ -> TraitGold
  }
}

pub fn trait_tier_to_string(tier: TraitTierKind) -> String {
  case tier {
    TraitInactive -> "inactive"
    TraitBronze -> "bronze"
    TraitSilver -> "silver"
    TraitGold -> "gold"
    TraitPrismatic -> "prismatic"
  }
}

/// Canonical Set 19 unlockable champions (used by Comp Guides, Explorer, and Collab).
pub fn unlockable_champions() -> List(UnlockableChampion) {
  [
    UnlockableChampion(
      "TFT19_Kobuko",
      "Kobuko",
      1,
      "Kobuko (1-cost): Get Ziggs to 2 stars holding 1 item.",
    ),
    UnlockableChampion(
      "TFT19_Ashe",
      "Ashe",
      2,
      "Ashe (2-cost): Have a Beach Pop champion hold 2 items.",
    ),
    UnlockableChampion(
      "TFT19_Lulu",
      "Lulu",
      2,
      "Lulu (2-cost): Have Hyperpop champions cast 10 times with Hyperpop active.",
    ),
    UnlockableChampion(
      "TFT19_Nasus",
      "Nasus",
      2,
      "Nasus (2-cost): Have a Classical champion hold 2 items.",
    ),
    UnlockableChampion(
      "TFT19_RenataGlasc",
      "Renata Glasc",
      2,
      "Renata Glasc (2-cost): Have a Classical or Choreographer champion hold 2 items.",
    ),
    UnlockableChampion(
      "TFT19_Samira",
      "Samira",
      2,
      "Samira (2-cost): Have a Classical, Renegade, or Trickshot champion hold 2 items.",
    ),
    UnlockableChampion(
      "TFT19_Seraphine",
      "Seraphine",
      2,
      "Seraphine (2-cost): Refresh the shop 4 times before the Stage 2 carousel.",
    ),
    UnlockableChampion(
      "TFT19_Tristana",
      "Tristana",
      2,
      "Tristana (2-cost): Get 5 kills with Hyperpop active.",
    ),
    UnlockableChampion(
      "TFT19_Evelynn",
      "Evelynn",
      3,
      "Evelynn (3-cost): Have 3 unique K/DA or Renegade champions on your board.",
    ),
    UnlockableChampion(
      "TFT19_Galio",
      "Galio",
      3,
      "Galio (3-cost, Level 7+): Activate any 2 of Bodyguard, Juggernaut, or Frontman.",
    ),
    UnlockableChampion(
      "TFT19_Syndra",
      "Syndra",
      3,
      "Syndra (3-cost): Reach 5 unique star levels across Beach Pop or Choreographer champions.",
    ),
    UnlockableChampion(
      "TFT19_Tibbers",
      "Tibbers",
      3,
      "Tibbers (3-cost): Get Annie to 2 stars holding 1 item.",
    ),
    UnlockableChampion(
      "TFT19_Alistar",
      "Alistar",
      4,
      "Alistar (4-cost, Level 7+): Equip a Chain Vest on a Caster or Marksman.",
    ),
    UnlockableChampion(
      "TFT19_Alune",
      "Alune",
      4,
      "Alune (4-cost, Level 7+): Have 4 unique Heartsteel or Prodigy champions.",
    ),
    UnlockableChampion(
      "TFT19_Jinx",
      "Jinx",
      4,
      "Jinx (4-cost, Level 7+): Have an Ionic Spark or Hitmaker champion hold 3 items.",
    ),
    UnlockableChampion(
      "TFT19_Kayle",
      "Kayle",
      4,
      "Kayle (4-cost, Level 7+): Have 4 unique Pentakill or Swiftstriker champions.",
    ),
    UnlockableChampion(
      "TFT19_Vayne",
      "Vayne",
      4,
      "Vayne (4-cost, Level 7+): Reach 5 unique star levels across Rock or Trickshot champions.",
    ),
    UnlockableChampion(
      "TFT19_Yasuo",
      "Yasuo",
      4,
      "Yasuo (4-cost, Level 7+): Reach 6 unique star levels across True Damage or Slayer champions.",
    ),
    UnlockableChampion(
      "TFT19_Zac",
      "Zac",
      4,
      "Zac (4-cost, Level 7+): Have 5 unique Beach Pop or Juggernaut champions.",
    ),
    UnlockableChampion(
      "TFT19_Thresh",
      "Thresh",
      4,
      "Thresh (4-cost): Have enemies spend 275 seconds Captivated by Classical.",
    ),
    UnlockableChampion(
      "TFT19_Wukong",
      "Wukong",
      4,
      "Wukong (4-cost): Have allies deal 25,000 damage while Xayah is on the board.",
    ),
    UnlockableChampion(
      "TFT19_AkaliKDA",
      "Akali (K/DA)",
      5,
      "K/DA Akali (5-cost): Reach 12 unique star levels across K/DA champions without unlocking True Damage Akali.",
    ),
    UnlockableChampion(
      "TFT19_AkaliTD",
      "Akali (TD)",
      5,
      "True Damage Akali (5-cost): Earn 320 True Damage Bling without unlocking K/DA Akali.",
    ),
    UnlockableChampion(
      "TFT19_Aphelios",
      "Aphelios",
      5,
      "Aphelios (5-cost): Get Alune or Yone to 2 stars.",
    ),
    UnlockableChampion(
      "TFT19_Gwen",
      "Gwen",
      5,
      "Gwen (5-cost): Have Ionic Spark fans cheer 250 times.",
    ),
    UnlockableChampion(
      "TFT19_Janna",
      "Janna",
      5,
      "Janna (5-cost): Earn 25 interest gold while Xayah is on the board.",
    ),
    UnlockableChampion(
      "TFT19_LeeSin",
      "Lee Sin",
      5,
      "Lee Sin (5-cost): Deal 40 damage to players while Xayah is on the board.",
    ),
    UnlockableChampion(
      "TFT19_Mordekaiser",
      "Mordekaiser",
      5,
      "Mordekaiser (5-cost): Reach 9 unique star levels across Pentakill champions.",
    ),
    UnlockableChampion(
      "TFT19_Pyke",
      "Pyke",
      5,
      "Pyke (5-cost, Level 7+): End a combat with 85 or more gold.",
    ),
    UnlockableChampion(
      "TFT19_Taliyah",
      "Taliyah",
      5,
      "Taliyah (5-cost): Start combat with one champion of each cost on a Beach Pop hex.",
    ),
    UnlockableChampion(
      "TFT19_Teemo",
      "Teemo",
      5,
      "Teemo (5-cost): Collect 900 Hyperpop Hype.",
    ),
    UnlockableChampion(
      "TFT19_Vladimir",
      "Vladimir",
      5,
      "Vladimir (5-cost, Level 8+): Have only 1 champion in your first two rows.",
    ),
    UnlockableChampion(
      "TFT19_BaronNashor",
      "Baron Nashor",
      7,
      "Baron Nashor (7-cost): Collect all 5 members of Baron's ensemble and deal 60,000 damage with your strongest Malzahar.",
    ),
    UnlockableChampion(
      "TFT19_Rakan",
      "Rakan",
      7,
      "Rakan (7-cost, Level 8+): Win 4 combats in a row or lose 3 combats in a row.",
    ),
    UnlockableChampion(
      "TFT19_Smeech",
      "Smeech",
      7,
      "Smeech (7-cost, Level 9+): Have 9 or more non-unique traits active.",
    ),
    UnlockableChampion(
      "TFT19_Sona",
      "Sona",
      7,
      "Sona (7-cost, Level 10): Have Collab champions inspired 20 times during player combat.",
    ),
  ]
}

pub fn lookup_unlock_condition(unit_name_or_id: String) -> Option(String) {
  let needle = string.lowercase(string.trim(unit_name_or_id))
  case
    list.find(unlockable_champions(), fn(u) {
      string.lowercase(u.unit_id) == needle
      || string.lowercase(u.name) == needle
    })
  {
    Ok(found) -> Some(found.condition)
    Error(_) -> None
  }
}

pub fn all_set19_trait_names() -> List(String) {
  [
    "Collab", "K/DA", "Heartsteel", "Pentakill", "Ionic Spark", "True Damage",
    "Classical", "Beach Pop", "Hyperpop", "Illbeats", "Jazz", "Rock", "EDM",
    "Gu Feng", "R&B", "Arcanist", "Bodyguard", "Choreographer", "Encore",
    "Frontman", "Hitmaker", "Juggernaut", "Manager", "Prodigy", "Renegade",
    "Slayer", "Swiftstriker", "Trickshot",
  ]
}

/// What an item does for its holder, for role detection: damage builds
/// (AD / AP) mark carries, defensive builds mark tanks. Flex items (Titan's,
/// Gunblade, Hand of Justice, Guinsoo's, Sterak's, Quicksilver, Edge of
/// Night) count half towards damage.
pub type ItemKind {
  AdItem
  ApItem
  DefenseItem
  FlexItem
  OtherItem
}

pub fn item_kind(api_name: String) -> ItemKind {
  case api_name {
    "TFT_Item_InfinityEdge"
    | "TFT_Item_LastWhisper"
    | "TFT_Item_Bloodthirster"
    | "TFT_Item_Deathblade"
    | "TFT_Item_PowerGauntlet"
    | "TFT_Item_RunaansHurricane" -> AdItem
    "TFT_Item_JeweledGauntlet"
    | "TFT_Item_RabadonsDeathcap"
    | "TFT_Item_Leviathan"
    | "TFT_Item_ArchangelsStaff"
    | "TFT_Item_BlueBuff"
    | "TFT_Item_Morellonomicon"
    | "TFT_Item_StatikkShiv"
    | "TFT_Item_AdaptiveHelm" -> ApItem
    "TFT_Item_WarmogsArmor"
    | "TFT_Item_GargoyleStoneplate"
    | "TFT_Item_BrambleVest"
    | "TFT_Item_DragonsClaw"
    | "TFT_Item_Redemption"
    | "TFT_Item_FrozenHeart"
    | "TFT_Item_RedBuff"
    | "TFT_Item_SpectralGauntlet"
    | "TFT_Item_NightHarvester"
    | "TFT_Item_Crownguard"
    | "TFT_Item_IonicSpark" -> DefenseItem
    "TFT_Item_TitansResolve"
    | "TFT_Item_HextechGunblade"
    | "TFT_Item_UnstableConcoction"
    | "TFT_Item_GuinsoosRageblade"
    | "TFT_Item_SteraksGage"
    | "TFT_Item_Quicksilver"
    | "TFT_Item_GuardianAngel"
    | // Hybrid damage items: Shojin, Giant Slayer and Red Buff serve AD and AP
      // carries alike, so they do not decide the carry's damage type.
      "TFT_Item_SpearOfShojin"
    | "TFT_Item_MadredsBloodrazor"
    | "TFT_Item_RapidFireCannon" -> FlexItem
    _ -> OtherItem
  }
}

/// In-game display name for an internal trait ID (`TFT19_RnB` -> `R&B`,
/// `TFT19_IonicSpark` -> `Ionic Spark`). Unknown IDs fall back to the ID
/// without its `TFT19_` prefix.
pub fn trait_display_name(trait_id: String) -> String {
  let base = string.replace(trait_id, "TFT19_", "")
  case string.lowercase(base) {
    "collab" -> "Collab"
    "kda" | "k/da" -> "K/DA"
    "heartsteel" -> "Heartsteel"
    "pentakill" -> "Pentakill"
    "ionicspark" | "ionic spark" -> "Ionic Spark"
    "truedamage" | "true damage" -> "True Damage"
    "classical" -> "Classical"
    "beachpop" | "beach pop" -> "Beach Pop"
    "hyperpop" -> "Hyperpop"
    "illbeats" -> "Illbeats"
    "jazz" -> "Jazz"
    "rock" -> "Rock"
    "edm" -> "EDM"
    "gufeng" | "gu feng" -> "Gu Feng"
    "rnb" | "r&b" -> "R&B"
    "arcanist" -> "Arcanist"
    "bodyguard" -> "Bodyguard"
    "choreographer" -> "Choreographer"
    "encore" -> "Encore"
    "frontman" -> "Frontman"
    "hitmaker" -> "Hitmaker"
    "juggernaut" -> "Juggernaut"
    "manager" -> "Manager"
    "prodigy" -> "Prodigy"
    "renegade" -> "Renegade"
    "slayer" -> "Slayer"
    "swiftstriker" -> "Swiftstriker"
    "trickshot" -> "Trickshot"
    _ -> {
      let key = alnum_lower(base)
      case
        list.find(all_set19_trait_names(), fn(name) {
          alnum_lower(name) == key || { name == "R&B" && key == "rnb" }
        })
      {
        Ok(name) -> name
        Error(_) -> base
      }
    }
  }
}

/// Unit-unique traits (one champion each, such as `TFT19_Garen_UniqueTrait`
/// or Seraphine's form traits). Comp cards hide them.
pub fn is_unique_trait(trait_id: String) -> Bool {
  string.contains(trait_id, "Unique")
  || string.contains(trait_id, "Superstar")
  || string.contains(trait_id, "RisingStar")
  || string.contains(trait_id, "IndieTrait")
}

fn alnum_lower(raw: String) -> String {
  raw
  |> string.lowercase
  |> string.to_graphemes
  |> list.filter(fn(c) {
    string.contains("abcdefghijklmnopqrstuvwxyz0123456789", c)
  })
  |> string.concat
}
