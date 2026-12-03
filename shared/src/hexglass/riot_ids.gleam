//// Maps the live Riot Match-v1 Set 19 identifiers (`DA_` scheme) to the
//// internal catalog identifiers (`TFT19_`, `TFT_Item_`, `TFT5_Item_`, ...).
////
//// Verified 2026-12-02 against 12 live ranked Set 19 matches (94 distinct
//// units, 88 items, 47 traits): live payloads use `DA_KSante19`,
//// `DA_19_Ahri`, `DA_Bodyguard19`, `DA_Bloodthirster`,
//// `DA_Bodyguard19_Emblem` and similar. The catalog, seed, icons and every
//// aggregate join use the internal IDs, so ingest normalizes here, once.
//// An identifier that no rule knows passes through unchanged, so data is
//// never lost.

import gleam/list
import gleam/string

/// `DA_KSante19` -> `TFT19_KSante`, `DA_19_Ahri` -> `TFT19_Ahri`,
/// `DA_Seraphine19_Indie` -> `TFT19_Seraphine`.
pub fn unit_id(raw: String) -> String {
  case list.key_find(unit_aliases(), raw) {
    Ok(id) -> id
    Error(_) ->
      case string.starts_with(raw, "DA_") {
        False -> raw
        True -> {
          let rest = string.drop_start(raw, 3)
          let rest = case string.starts_with(rest, "19_") {
            True -> string.drop_start(rest, 3)
            False -> rest
          }
          case string.split_once(rest, "19") {
            Ok(#(base, _)) -> "TFT19_" <> base
            Error(_) -> "TFT19_" <> rest
          }
        }
      }
  }
}

/// `DA_Bodyguard19` -> `TFT19_Bodyguard`. Unique traits keep their suffix
/// (`DA_Garen19_UniqueTrait` -> `TFT19_Garen_UniqueTrait`).
pub fn trait_id(raw: String) -> String {
  case string.starts_with(raw, "DA_") {
    False -> raw
    True ->
      case string.split_once(string.drop_start(raw, 3), "19") {
        Ok(#(base, suffix)) -> "TFT19_" <> trait_base(base) <> suffix
        Error(_) -> raw
      }
  }
}

/// `DA_Bloodthirster` -> `TFT_Item_Bloodthirster`,
/// `DA_EdgeOfNight` -> `TFT_Item_GuardianAngel` (Riot legacy name),
/// `DA_EdgeOfNightRadiant` -> `TFT5_Item_GuardianAngelRadiant`,
/// `DA_Mosher19_Emblem` -> `TFT19_Item_SlayerEmblemItem`,
/// `DA_Artifact_Manazane` -> `TFT4_Item_OrnnMuramana`,
/// `DA_Component_GiantsBelt` -> `TFT_Item_GiantsBelt`.
pub fn item_id(raw: String) -> String {
  case string.starts_with(raw, "DA_") {
    False -> raw
    True -> {
      let rest = string.drop_start(raw, 3)
      case string.ends_with(rest, "19_Emblem") {
        True ->
          "TFT19_Item_" <> trait_base(string.drop_end(rest, 9)) <> "EmblemItem"
        False ->
          case
            string.starts_with(rest, "Item_Artifact_"),
            string.starts_with(rest, "Artifact_"),
            string.starts_with(rest, "Component_"),
            radiant_base(rest)
          {
            True, _, _, _ -> artifact_id(string.drop_start(rest, 14))
            _, True, _, _ -> artifact_id(string.drop_start(rest, 9))
            _, _, True, _ -> "TFT_Item_" <> string.drop_start(rest, 10)
            _, _, _, Ok(base) ->
              "TFT5_Item_" <> legacy_item_suffix(base) <> "Radiant"
            _, _, _, Error(_) ->
              // Unknown special items (for example `DA_ZZRotPortal`) stay
              // raw, which the catalog then shows as unknown.
              case string.contains(rest, "19") {
                True -> raw
                False -> "TFT_Item_" <> legacy_item_suffix(rest)
              }
          }
      }
    }
  }
}

fn radiant_base(rest: String) -> Result(String, Nil) {
  case string.ends_with(rest, "_Radiant"), string.ends_with(rest, "Radiant") {
    True, _ -> Ok(string.drop_end(rest, 8))
    False, True -> Ok(string.drop_end(rest, 7))
    False, False -> Error(Nil)
  }
}

fn artifact_id(name: String) -> String {
  case list.key_find(artifact_aliases(), name) {
    Ok(id) -> id
    Error(_) -> "TFT_Item_Artifact_" <> name
  }
}

fn legacy_item_suffix(name: String) -> String {
  case list.key_find(item_aliases(), name) {
    Ok(legacy) -> legacy
    Error(_) -> name
  }
}

fn trait_base(name: String) -> String {
  case list.key_find(trait_aliases(), name) {
    Ok(internal) -> internal
    Error(_) -> name
  }
}

fn unit_aliases() -> List(#(String, String)) {
  [
    #("DA_Akali_TrueDamage19", "TFT19_AkaliTD"),
    #("DA_Kaisa19", "TFT19_KaiSa"),
  ]
}

/// Live trait codename -> internal trait ID base (the display name with no
/// spaces, as the emblem IDs use). Source: Riot Data Dragon 16.23.1
/// `tft-trait.json` display names. Emblem IDs use other capitalization
/// (`DA_Oceansong19_Emblem`, `DA_IllBeats19_Emblem`).
fn trait_aliases() -> List(#(String, String)) {
  [
    #("Virtuosos", "Classical"),
    #("Mosher", "Slayer"),
    #("DemonVision", "Rock"),
    #("OceanSong", "BeachPop"),
    #("Oceansong", "BeachPop"),
    #("GlitterBomb", "Hyperpop"),
    #("Heavenscale", "GuFeng"),
    #("IllBeats", "Illbeats"),
  ]
}

/// Current item name -> Riot legacy internal name. Matched by display name
/// in CommunityDragon `latest` (`DA_` and `TFT_Item_` entries share names),
/// checked against Riot Data Dragon 16.23.1 `tft-item.json`.
fn item_aliases() -> List(#(String, String)) {
  [
    #("EdgeOfNight", "GuardianAngel"),
    #("Evenshroud", "SpectralGauntlet"),
    #("GiantSlayer", "MadredsBloodrazor"),
    #("HandOfJustice", "UnstableConcoction"),
    #("KrakensFury", "RunaansHurricane"),
    #("NashorsTooth", "Leviathan"),
    #("ProtectorsVow", "FrozenHeart"),
    #("RedBuff", "RapidFireCannon"),
    #("SpiritVisage", "Redemption"),
    #("SteadfastHeart", "NightHarvester"),
    #("StrikersFlail", "PowerGauntlet"),
    #("SunfireCape", "RedBuff"),
    #("VoidStaff", "StatikkShiv"),
    #("TacticiansCape", "TacticiansRing"),
    #("TacticiansCrown", "ForceOfNature"),
    #("TacticiansShield", "TacticiansScepter"),
    #("ChaliceOfPower", "Chalice"),
  ]
}

fn artifact_aliases() -> List(#(String, String)) {
  [
    #("DeathsDefiance", "TFT4_Item_OrnnDeathsDefiance"),
    #("GoldCollector", "TFT4_Item_OrnnTheCollector"),
    #("Hullcrusher", "TFT9_Item_OrnnHullbreaker"),
    #("InfinityForce", "TFT4_Item_OrnnInfinityForce"),
    #("Manazane", "TFT4_Item_OrnnMuramana"),
    #("NavoriFlickerblade", "TFT_Item_Artifact_Flickerblades"),
    #("RapidFireCannon", "TFT_Item_Artifact_RapidFirecannon"),
    #("ZhonyasParadox", "TFT4_Item_OrnnZhonyasParadox"),
  ]
}
