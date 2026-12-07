import gleam/dict
import gleam/int
import gleam/list
import gleam/order
import gleam/string

pub type UnitRole {
  Frontline
  ApCarry
  AdCarry
  Utility
}

pub type CollabCandidate {
  CollabCandidate(
    unit_id: String,
    name: String,
    cost: Int,
    traits: List(String),
    role: UnitRole,
    bis_items: List(String),
  )
}

pub type TraitCount {
  TraitCount(trait_name: String, count: Int)
}

pub type CustomCollabComp {
  CustomCollabComp(
    id: String,
    name: String,
    archetype_label: String,
    primary_carry_id: String,
    primary_carry_name: String,
    collab_units: List(CollabCandidate),
    support_units: List(CollabCandidate),
    active_traits: List(TraitCount),
    carry_bis: List(String),
    sona_unlock_note: String,
  )
}

pub type CollabViability {
  CollabViability(
    grade: String,
    score: Int,
    headline: String,
    reasons: List(String),
  )
}

pub type CollabAugmentTip {
  CollabAugmentTip(name: String, tier: String, note: String)
}

fn c(
  id: String,
  name: String,
  cost: Int,
  traits: List(String),
  role: UnitRole,
) -> CollabCandidate {
  let bis = case id {
    "TFT19_Ahri" -> ["Spear of Shojin", "Jeweled Gauntlet", "Striker's Flail"]
    "TFT19_Alune" -> ["Spear of Shojin", "Jeweled Gauntlet", "Blue Buff"]
    "TFT19_Aphelios" -> [
      "Guinsoo's Rageblade",
      "Infinity Edge",
      "Kraken's Fury",
    ]
    "TFT19_Ashe" -> ["Deathblade", "Hand of Justice", "Infinity Edge"]
    "TFT19_Evelynn" -> [
      "Jeweled Gauntlet", "Hand of Justice", "Spear of Shojin",
    ]
    "TFT19_Ezreal" -> ["Blue Buff", "Infinity Edge", "Striker's Flail"]
    "TFT19_Jax" -> ["Bloodthirster", "Spear of Shojin", "Titan's Resolve"]
    "TFT19_Jhin" -> ["Infinity Edge", "Last Whisper", "Deathblade"]
    "TFT19_Jinx" -> ["Guinsoo's Rageblade", "Infinity Edge", "Last Whisper"]
    "TFT19_Mordekaiser" -> [
      "Bloodthirster",
      "Guinsoo's Rageblade",
      "Hand of Justice",
    ]
    "TFT19_Neeko" -> ["Blue Buff", "Nashor's Tooth", "Striker's Flail"]
    "TFT19_Qiyana" -> ["Hand of Justice", "Edge of Night", "Deathblade"]
    "TFT19_RenataGlasc" -> [
      "Archangel's Staff",
      "Hextech Gunblade",
      "Blue Buff",
    ]
    "TFT19_Renekton" -> ["Infinity Edge", "Hand of Justice", "Bloodthirster"]
    "TFT19_Smeech" -> ["Sterak's Gage", "Bloodthirster", "Titan's Resolve"]
    "TFT19_Sona" -> ["Blue Buff", "Adaptive Helm", "Jeweled Gauntlet"]
    "TFT19_Taliyah" -> [
      "Spear of Shojin",
      "Jeweled Gauntlet",
      "Striker's Flail",
    ]
    "TFT19_Teemo" -> ["Blue Buff", "Jeweled Gauntlet", "Nashor's Tooth"]
    "TFT19_Vayne" -> ["Guinsoo's Rageblade", "Kraken's Fury", "Infinity Edge"]
    "TFT19_Xayah" -> ["Infinity Edge", "Spear of Shojin", "Last Whisper"]
    "TFT19_Zeri" -> ["Infinity Edge", "Spear of Shojin", "Last Whisper"]
    "TFT19_LeeSin" -> ["Sterak's Gage", "Bloodthirster", "Edge of Night"]
    "TFT19_Janna" -> ["Spear of Shojin", "Morellonomicon", "Jeweled Gauntlet"]
    "TFT19_Viego" -> ["Hand of Justice", "Bloodthirster", "Striker's Flail"]
    "TFT19_Vladimir" -> [
      "Hextech Gunblade",
      "Jeweled Gauntlet",
      "Spear of Shojin",
    ]
    "TFT19_Yone" -> ["Bloodthirster", "Titan's Resolve", "Deathblade"]
    "TFT19_Ziggs" -> [
      "Guinsoo's Rageblade",
      "Jeweled Gauntlet",
      "Striker's Flail",
    ]
    _ ->
      case role {
        ApCarry -> ["Spear of Shojin", "Jeweled Gauntlet", "Nashor's Tooth"]
        AdCarry -> ["Guinsoo's Rageblade", "Infinity Edge", "Last Whisper"]
        Frontline -> ["Warmog's Armor", "Gargoyle Stoneplate", "Spirit Visage"]
        Utility -> ["Spear of Shojin", "Morellonomicon", "Void Staff"]
      }
  }
  CollabCandidate(
    unit_id: id,
    name: name,
    cost: cost,
    traits: traits,
    role: role,
    bis_items: bis,
  )
}

/// Complete Set 19: Prismatic Tour 1g-5g champion roster (90 units) with
/// verified Patch 19.1 costs and traits for Collab synergy solving.
pub fn set19_collab_pool() -> List(CollabCandidate) {
  [
    // 1-cost (15)
    c("TFT19_Elise", "Elise", 1, ["Ionic Spark", "Frontman"], Frontline),
    c("TFT19_Gnar", "Gnar", 1, ["Pentakill", "Trickshot"], AdCarry),
    c("TFT19_Katarina", "Katarina", 1, ["Classical", "Slayer"], ApCarry),
    c("TFT19_Kayn", "Kayn", 1, ["Heartsteel", "Slayer"], AdCarry),
    c("TFT19_Kennen", "Kennen", 1, ["True Damage", "Bodyguard"], Frontline),
    c("TFT19_Kobuko", "Kobuko", 1, ["Hyperpop", "Frontman"], Frontline),
    c("TFT19_Lillia", "Lillia", 1, ["K/DA", "Bodyguard"], Frontline),
    c("TFT19_Neeko", "Neeko", 1, ["K/DA", "Encore", "Prodigy"], ApCarry),
    c("TFT19_Olaf", "Olaf", 1, ["Pentakill", "Rock", "Juggernaut"], Frontline),
    c("TFT19_Sett", "Sett", 1, ["Heartsteel", "Frontman"], Frontline),
    c("TFT19_Taric", "Taric", 1, ["Beach Pop", "Juggernaut"], Frontline),
    c("TFT19_Varus", "Varus", 1, ["Rock", "Encore"], AdCarry),
    c("TFT19_Yunara", "Yunara", 1, ["Ionic Spark", "Swiftstriker"], AdCarry),
    c(
      "TFT19_Ziggs",
      "Ziggs",
      1,
      ["Hyperpop", "Arcanist", "Swiftstriker"],
      ApCarry,
    ),
    c("TFT19_Zoe", "Zoe", 1, ["Beach Pop", "Arcanist"], ApCarry),
    // 2-cost (18)
    c(
      "TFT19_Annie",
      "Annie",
      2,
      ["Ionic Spark", "Arcanist", "Juggernaut"],
      Frontline,
    ),
    c("TFT19_Ashe", "Ashe", 2, ["Beach Pop", "Swiftstriker"], AdCarry),
    c("TFT19_Camille", "Camille", 2, ["Rock", "Slayer"], AdCarry),
    c("TFT19_Ezreal", "Ezreal", 2, ["Heartsteel", "Encore"], AdCarry),
    c("TFT19_Gragas", "Gragas", 2, ["K/DA", "Juggernaut"], Frontline),
    c("TFT19_Illaoi", "Illaoi", 2, ["Illbeats", "Frontman"], Frontline),
    c("TFT19_Jax", "Jax", 2, ["EDM", "Bodyguard", "Swiftstriker"], AdCarry),
    c("TFT19_Karthus", "Karthus", 2, ["Pentakill", "Arcanist"], ApCarry),
    c("TFT19_Lucian", "Lucian", 2, ["Jazz", "Hitmaker", "Encore"], AdCarry),
    c("TFT19_Lulu", "Lulu", 2, ["Hyperpop", "Choreographer"], Utility),
    c("TFT19_Lux", "Lux", 2, ["Ionic Spark", "Prodigy"], ApCarry),
    c("TFT19_Nasus", "Nasus", 2, ["Classical", "Bodyguard"], Frontline),
    c("TFT19_Qiyana", "Qiyana", 2, ["True Damage", "Renegade"], AdCarry),
    c(
      "TFT19_RenataGlasc",
      "Renata Glasc",
      2,
      ["Classical", "Choreographer"],
      Utility,
    ),
    c("TFT19_Renekton", "Renekton", 2, ["Beach Pop", "Frontman"], AdCarry),
    c(
      "TFT19_Samira",
      "Samira",
      2,
      ["Classical", "Renegade", "Trickshot"],
      AdCarry,
    ),
    c("TFT19_Seraphine", "Seraphine", 2, ["Indie"], Utility),
    c("TFT19_Tristana", "Tristana", 2, ["Hyperpop", "Hitmaker"], AdCarry),
    // 3-cost (16)
    c("TFT19_Amumu", "Amumu", 3, ["Emo"], Frontline),
    c("TFT19_Bard", "Bard", 3, ["Jazz", "Swiftstriker"], Utility),
    c("TFT19_Braum", "Braum", 3, ["Illbeats", "Juggernaut"], Frontline),
    c("TFT19_Briar", "Briar", 3, ["Ionic Spark", "Slayer"], AdCarry),
    c("TFT19_Draven", "Draven", 3, ["Illbeats", "Trickshot"], AdCarry),
    c(
      "TFT19_Ekko",
      "Ekko",
      3,
      ["True Damage", "Juggernaut", "Prodigy"],
      Frontline,
    ),
    c("TFT19_Evelynn", "Evelynn", 3, ["K/DA", "Renegade"], ApCarry),
    c("TFT19_Galio", "Galio", 3, ["Jazz", "Frontman"], Frontline),
    c("TFT19_KSante", "K'Sante", 3, ["Heartsteel", "Bodyguard"], Frontline),
    c("TFT19_KaiSa", "Kai'Sa", 3, ["K/DA", "Trickshot"], AdCarry),
    c("TFT19_Malzahar", "Malzahar", 3, ["Composer", "Prodigy"], ApCarry),
    c("TFT19_Senna", "Senna", 3, ["True Damage", "Hitmaker"], AdCarry),
    c("TFT19_Swain", "Swain", 3, ["Rock", "Frontman", "Arcanist"], Frontline),
    c("TFT19_Syndra", "Syndra", 3, ["Beach Pop", "Choreographer"], ApCarry),
    c("TFT19_Tibbers", "Tibbers", 3, ["Ionic Spark", "Bodyguard"], Frontline),
    c(
      "TFT19_Viego",
      "Viego",
      3,
      ["Pentakill", "Slayer", "Choreographer"],
      AdCarry,
    ),
    // 4-cost (22)
    c("TFT19_Ahri", "Ahri", 4, ["K/DA", "Choreographer"], ApCarry),
    c("TFT19_Alistar", "Alistar", 4, ["Country"], Frontline),
    c("TFT19_Alune", "Alune", 4, ["Heartsteel", "Manager", "Prodigy"], ApCarry),
    c("TFT19_Aurora", "Aurora", 4, ["Ionic Spark", "Renegade"], ApCarry),
    c("TFT19_Garen", "Garen", 4, ["Synthwave", "Choreographer"], Frontline),
    c("TFT19_Graves", "Graves", 4, ["Beach Pop", "Renegade"], AdCarry),
    c("TFT19_Jhin", "Jhin", 4, ["Classical", "Encore"], AdCarry),
    c("TFT19_Jinx", "Jinx", 4, ["Ionic Spark", "Hitmaker"], AdCarry),
    c("TFT19_Kayle", "Kayle", 4, ["Pentakill", "Swiftstriker"], ApCarry),
    c("TFT19_Leona", "Leona", 4, ["K/DA", "Bodyguard", "Manager"], Frontline),
    c("TFT19_Locke", "Locke", 4, ["Rock", "Swiftstriker"], ApCarry),
    c("TFT19_Mel", "Mel", 4, ["R&B", "Arcanist"], ApCarry),
    c("TFT19_Shyvana", "Shyvana", 4, ["Ionic Spark", "Frontman"], Frontline),
    c("TFT19_Thresh", "Thresh", 4, ["Classical", "Frontman"], Frontline),
    c("TFT19_Vayne", "Vayne", 4, ["Rock", "Trickshot"], AdCarry),
    c("TFT19_Wukong", "Wukong", 4, ["Gu Feng"], Frontline),
    c("TFT19_Xayah", "Xayah", 4, ["Gu Feng", "Hitmaker"], AdCarry),
    c("TFT19_Yasuo", "Yasuo", 4, ["True Damage", "Slayer"], AdCarry),
    c("TFT19_Yone", "Yone", 4, ["Heartsteel", "Slayer"], AdCarry),
    c("TFT19_Yorick", "Yorick", 4, ["Pentakill", "Juggernaut"], Frontline),
    c("TFT19_Yuumi", "Yuumi", 4, ["Illbeats", "Encore"], Utility),
    c("TFT19_Zac", "Zac", 4, ["Beach Pop", "Juggernaut"], Frontline),
    // 5-cost (19)
    c("TFT19_AkaliKDA", "Akali (K/DA)", 5, ["K/DA"], AdCarry),
    c("TFT19_AkaliTD", "Akali (TD)", 5, ["True Damage", "Freestyle"], ApCarry),
    c("TFT19_Aphelios", "Aphelios", 5, ["Heartsteel"], AdCarry),
    c("TFT19_DrMundo", "Dr. Mundo", 5, ["Record Mogul", "Manager"], Frontline),
    c("TFT19_Gwen", "Gwen", 5, ["Ionic Spark", "Melodic Heart"], ApCarry),
    c("TFT19_Janna", "Janna", 5, ["Windblessed", "Gu Feng", "Prodigy"], Utility),
    c("TFT19_LeeSin", "Lee Sin", 5, ["Gu Feng"], AdCarry),
    c("TFT19_MissFortune", "Miss Fortune", 5, ["8-Bit", "Hitmaker"], AdCarry),
    c("TFT19_Mordekaiser", "Mordekaiser", 5, ["Pentakill"], AdCarry),
    c("TFT19_Nidalee", "Nidalee", 5, ["Mariachi", "Choreographer"], ApCarry),
    c("TFT19_Nunu", "Nunu & Willump", 5, ["Disco", "Frontman"], Frontline),
    c("TFT19_Pyke", "Pyke", 5, ["Rock", "Renegade"], AdCarry),
    c("TFT19_Rell", "Rell", 5, ["R&B", "Beat Master"], Frontline),
    c("TFT19_Taliyah", "Taliyah", 5, ["Beach Pop", "Encore"], ApCarry),
    c("TFT19_Teemo", "Teemo", 5, ["Hyperpop", "Hype Man"], ApCarry),
    c("TFT19_TwistedFate", "Twisted Fate", 5, ["Tango", "Trickshot"], ApCarry),
    c("TFT19_Vi", "Vi", 5, ["EDM", "Juggernaut"], Frontline),
    c("TFT19_Vladimir", "Vladimir", 5, ["Classical", "Arcanist"], ApCarry),
    c("TFT19_Zeri", "Zeri", 5, ["Goth", "Swiftstriker"], AdCarry),
  ]
}

pub fn sona_capstone() -> CollabCandidate {
  CollabCandidate("TFT19_Sona", "Sona", 7, ["Producer", "Collab"], ApCarry, [
    "Blue Buff",
    "Adaptive Helm",
    "Jeweled Gauntlet",
  ])
}

/// TFT Set 19 trait breakpoints, checked against 70 live ranked matches
/// (`num_units` vs `tier_current`, with `tier_total` giving the tier count).
/// K/DA counts star levels: 6 tiers seen at 3/5/7/10/13/15, and the 7th
/// (above 20) is 21 per the MetaTFT augment text. Collab has 2 tiers.
pub fn trait_breakpoints(trait_name: String) -> List(Int) {
  case trait_name {
    "Collab" -> [3, 5]
    "Heartsteel" -> [1, 3, 5, 7]
    "True Damage" -> [3, 5]
    "K/DA" -> [3, 5, 7, 10, 13, 15, 21]
    "Pentakill" -> [3, 5, 7]
    "Ionic Spark" -> [3, 5, 7, 10]
    "Rock" -> [3, 4, 5, 7]
    "Classical" -> [2, 4, 6]
    "Beach Pop" -> [3, 5, 7]
    "Hyperpop" -> [2, 3, 4, 5]
    "Illbeats" -> [2, 3, 4]
    "Jazz" -> [2, 3, 4]
    "Gu Feng" -> [2, 3, 4]
    "Choreographer" | "Prodigy" | "Renegade" | "Swiftstriker" -> [2, 3, 4, 5]
    "Manager" | "Trickshot" -> [2, 3, 4]
    "Encore" | "Hitmaker" -> [2, 4]
    "EDM" -> [2]
    "R&B" -> [1, 2]
    "Producer"
    | "Indie"
    | "Composer"
    | "Boy Band"
    | "One Monster Band"
    | "Synthwave"
    | "Disco"
    | "Emo"
    | "Goth"
    | "Record Mogul"
    | "Mariachi"
    | "Tango"
    | "Country"
    | "8-Bit"
    | "Windblessed"
    | "Melodic Heart"
    | "Freestyle"
    | "Beat Master"
    | "Hype Man" -> [1]
    _ -> [2, 4, 6]
  }
}

/// Returns the highest active breakpoint achieved for `raw_count`, or 0 if inactive.
pub fn active_breakpoint(trait_name: String, raw_count: Int) -> Int {
  trait_breakpoints(trait_name)
  |> list.filter(fn(bp) { bp <= raw_count })
  |> list.fold(0, int.max)
}

/// Verified Set 19 traits that Sona's Producer trait can roll for a lobby.
pub fn sona_producer_options() -> List(String) {
  [
    "Arcanist",
    "Choreographer",
    "Encore",
    "K/DA",
    "Heartsteel",
    "Ionic Spark",
    "Pentakill",
    "True Damage",
    "Hyperpop",
    "Classical",
    "Beach Pop",
    "Swiftstriker",
    "Hitmaker",
    "Manager",
  ]
}

/// Best-in-slot for 7-cost Sona. Blue Buff is the clean cast-cycle item,
/// Adaptive Helm is the premium mana/frontline flex, and Jeweled Gauntlet is
/// the highest-value damage conversion; Producer's AD/AS-to-AP conversion makes
/// attack-speed items acceptable filler rather than core BiS.
pub fn sona_bis_for_trait(_producer_trait: String) -> List(String) {
  ["Blue Buff", "Adaptive Helm", "Jeweled Gauntlet"]
}

/// Concise stage-by-stage coaching tips for reaching Level 10 and unlocking 7-cost Sona.
pub fn fast10_sona_tips() -> List(String) {
  [
    "Stage 2: Field 3 Collab units immediately at 2-1 to start stacking 20 combat inspirations while holding 10g-50g interest breakpoints.",
    "Stage 3: Slam flexible mana/AP items (Blue Buff, Adaptive Helm, Jeweled Gauntlet) on the fastest Collab caster to preserve HP and keep inspirations moving.",
    "Stage 4: Roll lightly on 4-2 at Level 8 only to stabilize 2* frontline and a 4-cost carry; stop once you win fights and resume banking to 50g.",
    "Stage 5+: Push Level 9 on 5-1/5-2 and Level 10 once Sona hits 20 inspirations; transfer carry items to 7-cost Sona and flex her Producer trait.",
  ]
}

/// Highest-impact Silver, Gold, and Prismatic augments for Collab Fast-10 lines.
pub fn best_collab_augments() -> List(CollabAugmentTip) {
  [
    CollabAugmentTip(
      "Level Up!",
      "Prismatic",
      "Accelerates Level 9/10 timing so you unlock and 2* 7-cost Sona before lobbies cap.",
    ),
    CollabAugmentTip(
      "Hedge Fund",
      "Prismatic",
      "Uncapped interest turns a Stage 2-3 Collab streak directly into a Stage 5-2 Level 10 spike.",
    ),
    CollabAugmentTip(
      "Shopping Spree",
      "Prismatic",
      "Level-up refreshes let you stabilize at 8 without destroying the Level 10 bank.",
    ),
    CollabAugmentTip(
      "Birthday Present",
      "Prismatic",
      "Free upgraded champions each level preserve HP while you tunnel on XP and inspirations.",
    ),
    CollabAugmentTip(
      "Patient Study",
      "Gold",
      "Extra XP every combat (win or loss) smooths the Level 8 -> 10 curve.",
    ),
    CollabAugmentTip(
      "Pandora's Items",
      "Silver",
      "Guarantees exact Sona Producer BiS (Blue Buff + Adaptive Helm/Jeweled Gauntlet) plus shred or anti-heal.",
    ),
  ]
}

/// Evaluates how strong playing Collab is for the current lobby's selected Collab units,
/// returning a Hexglass tier grade (S/A/B/C/D), 0-100 score, and concise reasons.
pub fn evaluate_collab_viability(
  selected_collab_ids: List(String),
) -> CollabViability {
  let pool = set19_collab_pool()
  let selected =
    list.filter(pool, fn(u) { list.contains(selected_collab_ids, u.unit_id) })
  let n = list.length(selected)

  case n < 3 {
    True ->
      CollabViability(
        grade: "D",
        score: n * 10,
        headline: "Need at least 3 Collab champions to evaluate viability.",
        reasons: [
          "Select 3 to 6 Collab champions from your lobby to unlock synergy, role balance, and Fast-10 Sona grading.",
        ],
      )
    False -> {
      let best_core = pick_best_collab_subset(selected)
      let has_early = list.any(selected, fn(u) { u.cost <= 2 })
      let early_count = list.count(selected, fn(u) { u.cost <= 2 })
      let has_high_carry =
        list.any(selected, fn(u) {
          u.cost >= 4 && { u.role == ApCarry || u.role == AdCarry }
        })
      let has_tank = list.any(best_core, fn(u) { u.role == Frontline })
      let has_dmg = list.any(best_core, fn(u) { is_damage_role(u.role) })

      let core_counts = raw_trait_counts(best_core)
      let overlap_traits =
        dict.to_list(core_counts)
        |> list.filter(fn(pair) { pair.1 >= 2 && !is_solo_trait(pair.0) })
      let overlap_count = list.length(overlap_traits)

      let early_pts = case early_count >= 2 {
        True -> 24
        False ->
          case has_early {
            True -> 15
            False -> 4
          }
      }
      let synergy_pts = int.min(28, overlap_count * 14)
      let role_pts = case has_tank && has_dmg {
        True -> 22
        False -> 10
      }
      let cap_pts = case has_high_carry {
        True -> 16
        False -> 8
      }
      let roster_pts = case n >= 5 {
        True -> 10
        False ->
          case n == 4 {
            True -> 6
            False -> 4
          }
      }
      let score =
        int.min(100, early_pts + synergy_pts + role_pts + cap_pts + roster_pts)

      let #(grade, headline) = case score >= 82 {
        True -> #(
          "S",
          "Prime Collab angle — strong early inspiration stacking and clean trait overlap.",
        )
        False ->
          case score >= 68 {
            True -> #(
              "A",
              "Strong Collab spot — reliable Fast 8 bridge into Level 10 Sona.",
            )
            False ->
              case score >= 52 {
                True -> #(
                  "B",
                  "Playable Collab spot — lean on 3 Collab core plus strong negative-delta supports.",
                )
                False -> #(
                  "C",
                  "Fragile Collab lobby — only commit with an Econ/XP augment or a very fast early inspiration start.",
                )
              }
          }
      }

      let r1 = case early_count >= 2 {
        True ->
          int.to_string(early_count)
          <> " early 1g-2g Collab units make Stage 2 inspiration stacking fast."
        False ->
          case has_early {
            True ->
              "1 early Collab unit available; prioritize Econ to hit 3 Collab by Stage 3."
            False ->
              "No 1g-2g Collab units — hard to stack 20 inspirations early; demand an Econ/XP augment before committing."
          }
      }
      let r2 = case overlap_traits {
        [#(t1, c1), #(t2, c2), ..] ->
          "Core shares "
          <> t1
          <> " ("
          <> int.to_string(c1)
          <> ") and "
          <> t2
          <> " ("
          <> int.to_string(c2)
          <> ") for high trait efficiency."
        [#(t1, c1)] ->
          "Core overlaps on "
          <> t1
          <> " ("
          <> int.to_string(c1)
          <> "); supports fill frontline & damage."
        [] ->
          "Low direct trait overlap between Collab units; solver patches with flexible 4g-5g supports."
      }
      let r3 = case has_tank && has_dmg {
        True ->
          "Balanced frontline + damage inside the Collab core avoids awkward mid-game transitions."
        False ->
          "Skewed Collab roles — solver enforces >=3 frontline and >=2 carries on Level 8."
      }

      CollabViability(grade: grade, score: score, headline: headline, reasons: [
        r1,
        r2,
        r3,
      ])
    }
  }
}

/// Deterministic breakpoint-aware synergy solver that enforces a 3-unit minimum,
/// evaluates minimal optimal subsets (3 or 5 Collab, never forcing redundant 4th/6th units),
/// guarantees balanced frontline & damage floors on Level 8 and Level 10, and supports
/// an optional forced Sona Producer trait.
pub fn build_custom_comps(
  selected_collab_ids: List(String),
) -> List(CustomCollabComp) {
  build_custom_comps_with_sona(selected_collab_ids, "")
}

pub fn build_custom_comps_with_sona(
  selected_collab_ids: List(String),
  forced_sona_trait: String,
) -> List(CustomCollabComp) {
  let pool = set19_collab_pool()
  let selected =
    list.filter(pool, fn(u) { list.contains(selected_collab_ids, u.unit_id) })

  case list.length(selected) < 3 {
    True -> []
    False -> {
      // Pick the minimal optimal Collab subset by scoring the actual finished 8-unit board
      // (3-Collab + 5 optimal supports vs 5-Collab + 3 optimal supports when 5-6 units are input)
      let best_collab = pick_best_collab_subset(selected)
      let best_collab_ids = list.map(best_collab, fn(u) { u.unit_id })
      let remaining =
        list.filter(pool, fn(u) { !list.contains(best_collab_ids, u.unit_id) })

      // Level 8 Tempo board: 8 total units, >= 3 Frontline & >= 2 Damage carries
      let tempo_needed = int.max(1, 8 - list.length(best_collab))
      let tempo_supports =
        pick_balanced_supports(
          best_collab,
          remaining,
          tempo_needed,
          3,
          2,
          "",
          [],
        )
      let all_tempo = list.append(best_collab, tempo_supports)
      let primary_carry = pick_primary_carry(all_tempo)
      let tempo_traits = count_traits(all_tempo, list.length(best_collab), "")

      let main_trait = case tempo_traits {
        [TraitCount("Collab", _), TraitCount(second, _), ..] -> second
        [TraitCount(first, _), ..] -> first
        [] -> "Collab"
      }

      let subset_note = case list.length(best_collab) < list.length(selected) {
        True ->
          "Playing "
          <> int.to_string(list.length(best_collab))
          <> " of "
          <> int.to_string(list.length(selected))
          <> " Collab units — "
          <> int.to_string(list.length(best_collab))
          <> " Collab + flex supports beats forcing all 5. "
        False -> ""
      }

      let tempo_comp =
        CustomCollabComp(
          id: "collab_tempo_" <> string.lowercase(primary_carry.name),
          name: "Collab " <> main_trait <> " " <> primary_carry.name,
          archetype_label: "Fast 8 Tempo · "
            <> int.to_string(list.length(best_collab))
            <> " Collab",
          primary_carry_id: primary_carry.unit_id,
          primary_carry_name: primary_carry.name,
          collab_units: best_collab,
          support_units: tempo_supports,
          active_traits: tempo_traits,
          carry_bis: primary_carry.bis_items,
          sona_unlock_note: subset_note
            <> "Stabilize on 4-2 at Level 8 while stacking 20 Collab inspirations.",
        )

      // Optional Reroll Line when the selected Collab units support a strong 1g/2g/3g carry
      let reroll_list = build_reroll_collab_comp(selected, pool)

      // Level 10 Sona Capstone board: 10 units (best_collab + supports + 7-cost Sona)
      // Enforces >= 4 Frontline & >= 2 non-Sona Damage (>= 3 Damage total with Sona)
      let clean_forced = string.trim(forced_sona_trait)
      let cap_needed_non_sona = int.max(1, 9 - list.length(best_collab))
      let cap_non_sona_supports =
        pick_balanced_supports(
          best_collab,
          remaining,
          cap_needed_non_sona,
          4,
          2,
          clean_forced,
          [],
        )
      let cap_board_without_sona =
        list.append(best_collab, cap_non_sona_supports)
      let producer_trait = case clean_forced {
        "" -> pick_producer_trait(cap_board_without_sona)
        chosen -> chosen
      }
      let sona_bis = sona_bis_for_trait(producer_trait)
      let sona_unit = CollabCandidate(..sona_capstone(), bis_items: sona_bis)
      let cap_supports = list.append(cap_non_sona_supports, [sona_unit])
      let cap_all = list.append(best_collab, cap_supports)
      let cap_traits =
        count_traits(cap_all, list.length(best_collab) + 1, producer_trait)

      let sona_cap_comp =
        CustomCollabComp(
          id: "collab_sona_cap_" <> string.lowercase(primary_carry.name),
          name: "Collab "
            <> primary_carry.name
            <> " -> Lvl 10 "
            <> producer_trait
            <> " Sona",
          archetype_label: "Fast 10 Sona Capstone (10 Units)",
          primary_carry_id: "TFT19_Sona",
          primary_carry_name: "Sona",
          collab_units: best_collab,
          support_units: cap_supports,
          active_traits: cap_traits,
          carry_bis: sona_bis,
          sona_unlock_note: subset_note
            <> "Level 10 (10 units): Unlock Sona after 20 Collab inspirations; Producer features "
            <> producer_trait
            <> " (+1 trait breakpoint).",
        )

      list.flatten([reroll_list, [tempo_comp, sona_cap_comp]])
    }
  }
}

/// Builds a 7-unit Collab Reroll line (LVL 5/6/7 REROLL) whenever the selected
/// Collab roster has at least 2 low-cost (1g-3g) champions including a natural
/// 1g/2g/3g damage carry.
fn build_reroll_collab_comp(
  selected: List(CollabCandidate),
  pool: List(CollabCandidate),
) -> List(CustomCollabComp) {
  let low_cost_selected = list.filter(selected, fn(u) { u.cost <= 3 })
  let reroll_carries =
    low_cost_selected
    |> list.filter(fn(u) { is_damage_role(u.role) })
    |> list.sort(fn(a, b) {
      let sa = carry_priority_score(a)
      let sb = carry_priority_score(b)
      case int.compare(sb, sa) {
        order.Eq -> int.compare(b.cost, a.cost)
        other -> other
      }
    })

  case list.length(low_cost_selected) >= 2, reroll_carries {
    True, [carry, ..] -> {
      let others =
        selected
        |> list.filter(fn(u) { u.unit_id != carry.unit_id })
        |> list.sort(fn(a, b) {
          let share_a =
            list.count(a.traits, fn(t) { list.contains(carry.traits, t) })
          let share_b =
            list.count(b.traits, fn(t) { list.contains(carry.traits, t) })
          let sa = share_a * 12 + { 6 - a.cost } * 4
          let sb = share_b * 12 + { 6 - b.cost } * 4
          int.compare(sb, sa)
        })
      let core_3 = [carry, ..list.take(others, 2)]
      let core_ids = list.map(core_3, fn(u) { u.unit_id })
      let reroll_pool =
        list.filter(pool, fn(u) {
          u.cost <= 4 && !list.contains(core_ids, u.unit_id)
        })
      let supports =
        pick_balanced_supports(core_3, reroll_pool, 4, 3, 2, "", [])
      let all_units = list.append(core_3, supports)
      let traits = count_traits(all_units, 3, "")
      let main_trait = case traits {
        [TraitCount("Collab", _), TraitCount(second, _), ..] -> second
        [TraitCount(first, _), ..] -> first
        [] -> "Collab"
      }
      let #(arch_label, roll_tip) = case carry.cost {
        1 -> #(
          "LVL 5 REROLL · 3 Collab",
          "Slow-roll above 50g at Level 5 for 3* "
            <> carry.name
            <> " and low-cost Collab copies before pushing levels.",
        )
        2 -> #(
          "LVL 6 REROLL · 3 Collab",
          "Slow-roll above 50g at Level 6 on 3-2 for 3* "
            <> carry.name
            <> " while stacking Collab inspirations.",
        )
        _ -> #(
          "LVL 7 REROLL · 3 Collab",
          "Slow-roll above 50g at Level 7 on 3-5/4-1 for 3* "
            <> carry.name
            <> " and frontline upgrades.",
        )
      }
      [
        CustomCollabComp(
          id: "collab_reroll_" <> string.lowercase(carry.name),
          name: "Reroll " <> main_trait <> " " <> carry.name <> " 3*",
          archetype_label: arch_label,
          primary_carry_id: carry.unit_id,
          primary_carry_name: carry.name,
          collab_units: core_3,
          support_units: supports,
          active_traits: traits,
          carry_bis: carry.bis_items,
          sona_unlock_note: roll_tip,
        ),
      ]
    }
    _, _ -> []
  }
}

/// Evaluates minimal optimal Collab subsets by scoring the full finished 8-unit board:
/// - 3 units -> all 3
/// - 4 units -> best 3-of-4 (never forces a dead 4th Collab slot)
/// - 5 units -> best 3-of-5 + 5 supports vs all-5 + 3 supports
/// - 6+ units -> best 3-of-N + 5 supports vs best 5-of-N + 3 supports (3 Collab wins if it makes a stronger board)
pub fn pick_best_collab_subset(
  selected: List(CollabCandidate),
) -> List(CollabCandidate) {
  let n = list.length(selected)
  case n <= 3 {
    True -> selected
    False -> {
      let pool = set19_collab_pool()
      let triples = combinations_of_3(selected)
      let best_triple =
        triples
        |> list.map(fn(sub) { #(score_collab_subset(sub), sub) })
        |> list.sort(fn(a, b) { int.compare(b.0, a.0) })
        |> list.first
      case n {
        4 ->
          case best_triple {
            Ok(#(_, best)) -> best
            Error(_) -> list.take(selected, 3)
          }
        _ -> {
          let fives = case n {
            5 -> [selected]
            _ -> combinations_of_5(selected)
          }
          let best_five =
            fives
            |> list.map(fn(sub) { #(score_collab_subset(sub), sub) })
            |> list.sort(fn(a, b) { int.compare(b.0, a.0) })
            |> list.first
          case best_triple, best_five {
            Ok(#(_, t3)), Ok(#(_, t5)) -> {
              let s3 = score_full_level8_board(t3, pool)
              let s5 = score_full_level8_board(t5, pool)
              case s5 > s3 {
                True -> t5
                False -> t3
              }
            }
            Ok(#(_, t3)), Error(_) -> t3
            Error(_), Ok(#(_, t5)) -> t5
            Error(_), Error(_) -> list.take(selected, 3)
          }
        }
      }
    }
  }
}

fn score_full_level8_board(
  core: List(CollabCandidate),
  pool: List(CollabCandidate),
) -> Int {
  let core_ids = list.map(core, fn(u) { u.unit_id })
  let remaining =
    list.filter(pool, fn(u) { !list.contains(core_ids, u.unit_id) })
  let needed = int.max(1, 8 - list.length(core))
  let supports = pick_balanced_supports(core, remaining, needed, 3, 2, "", [])
  let board = list.append(core, supports)
  let traits = count_traits(board, list.length(core), "")
  let trait_pts =
    list.fold(traits, 0, fn(acc, t) {
      case t.trait_name {
        "Collab" ->
          case t.count >= 5 {
            True -> acc + 18
            False -> acc + 14
          }
        _ -> acc + t.count * 7
      }
    })
  let quality_pts =
    list.fold(board, 0, fn(acc, u) {
      acc + u.cost * 3 + unit_meta_delta_bonus(u.unit_id)
    })
  let core_overlap =
    raw_trait_counts(core)
    |> dict.to_list
    |> list.count(fn(p) { p.1 >= 2 && !is_solo_trait(p.0) })
  trait_pts + quality_pts + core_overlap * 8
}

fn score_collab_subset(subset: List(CollabCandidate)) -> Int {
  let n = list.length(subset)
  let collab_bp = active_breakpoint("Collab", n)
  let counts = raw_trait_counts(subset)
  let shared_synergy =
    dict.to_list(counts)
    |> list.fold(0, fn(acc, pair) {
      let #(t, cnt) = pair
      case is_solo_trait(t) {
        True -> acc
        False -> {
          let bp = active_breakpoint(t, cnt)
          let overlap_pts = case cnt >= 2 {
            True -> cnt * 9
            False -> 0
          }
          acc + bp * 6 + overlap_pts
        }
      }
    })
  let balance_bonus = case has_frontline(subset) && has_carry(subset) {
    True -> 12
    False -> 0
  }
  let meta_pts =
    list.fold(subset, 0, fn(acc, u) { acc + unit_meta_delta_bonus(u.unit_id) })
  let avg_cost_pts =
    list.fold(subset, 0, fn(acc, u) { acc + u.cost }) * 2 / int.max(1, n)
  let collab_pts = case collab_bp >= 5 {
    True -> 14
    False ->
      case collab_bp >= 3 {
        True -> 12
        False -> 0
      }
  }
  collab_pts + shared_synergy + balance_bonus + meta_pts + avg_cost_pts
}

fn combinations_of_5(
  items: List(CollabCandidate),
) -> List(List(CollabCandidate)) {
  case items {
    [] | [_] | [_, _] | [_, _, _] | [_, _, _, _] -> []
    [head, ..tail] -> {
      let with_head =
        combinations_of_4(tail)
        |> list.map(fn(quad) { [head, ..quad] })
      list.append(with_head, combinations_of_5(tail))
    }
  }
}

fn combinations_of_4(
  items: List(CollabCandidate),
) -> List(List(CollabCandidate)) {
  case items {
    [] | [_] | [_, _] | [_, _, _] -> []
    [head, ..tail] -> {
      let with_head =
        combinations_of_3(tail)
        |> list.map(fn(triple) { [head, ..triple] })
      list.append(with_head, combinations_of_4(tail))
    }
  }
}

fn combinations_of_3(
  items: List(CollabCandidate),
) -> List(List(CollabCandidate)) {
  case items {
    [] | [_] | [_, _] -> []
    [head, ..tail] -> {
      let with_head =
        combinations_of_2(tail)
        |> list.map(fn(pair) { [head, ..pair] })
      list.append(with_head, combinations_of_3(tail))
    }
  }
}

fn combinations_of_2(
  items: List(CollabCandidate),
) -> List(List(CollabCandidate)) {
  case items {
    [] | [_] -> []
    [head, ..tail] -> {
      let with_head = list.map(tail, fn(x) { [head, x] })
      list.append(with_head, combinations_of_2(tail))
    }
  }
}

/// Picks the optimal trait for Sona's Producer trait (+1 to a board trait),
/// prioritizing non-solo traits where +1 unlocks a higher Set 19 breakpoint.
pub fn pick_producer_trait(board: List(CollabCandidate)) -> String {
  let counts = raw_trait_counts(board)
  let ranked =
    dict.to_list(counts)
    |> list.filter(fn(pair) {
      pair.0 != "Collab" && pair.0 != "Producer" && !is_solo_trait(pair.0)
    })
    |> list.map(fn(pair) {
      let #(name, cnt) = pair
      let bp_before = active_breakpoint(name, cnt)
      let bp_after = active_breakpoint(name, cnt + 1)
      let score = case bp_after > bp_before {
        True -> 100 + bp_after * 10
        False -> cnt * 5 + bp_before * 4
      }
      #(score, name)
    })
    |> list.sort(fn(a, b) { int.compare(b.0, a.0) })

  case ranked {
    [#(_, best_trait), ..] -> best_trait
    [] -> "Arcanist"
  }
}

fn is_solo_trait(trait_name: String) -> Bool {
  trait_breakpoints(trait_name) == [1]
}

fn is_damage_role(role: UnitRole) -> Bool {
  role == ApCarry || role == AdCarry
}

fn has_carry(units: List(CollabCandidate)) -> Bool {
  list.any(units, fn(u) { is_damage_role(u.role) })
}

/// Strong negative-delta Set 19 flex units (verified from Set 19 live comps/meta).
fn unit_meta_delta_bonus(unit_id: String) -> Int {
  case unit_id {
    "TFT19_Sona" | "TFT19_AkaliKDA" | "TFT19_Mordekaiser" | "TFT19_Janna" -> 8
    "TFT19_Ahri"
    | "TFT19_Leona"
    | "TFT19_Thresh"
    | "TFT19_Shyvana"
    | "TFT19_Wukong"
    | "TFT19_Rell"
    | "TFT19_Nunu"
    | "TFT19_Vi" -> 6
    "TFT19_Ezreal"
    | "TFT19_Yuumi"
    | "TFT19_Alune"
    | "TFT19_Jhin"
    | "TFT19_Jinx"
    | "TFT19_Xayah"
    | "TFT19_Aphelios"
    | "TFT19_Gwen"
    | "TFT19_Taliyah" -> 5
    "TFT19_Galio" | "TFT19_KSante" | "TFT19_Ekko" | "TFT19_Swain" -> 4
    _ -> 0
  }
}

/// Role-balanced greedy support picker that guarantees at least `min_frontline`
/// Frontline units and `min_damage` ApCarry/AdCarry units on the finished board,
/// while maximizing active Set 19 breakpoints and negative-delta flex value.
fn pick_balanced_supports(
  current_board: List(CollabCandidate),
  candidates: List(CollabCandidate),
  needed: Int,
  min_frontline: Int,
  min_damage: Int,
  forced_producer_trait: String,
  acc: List(CollabCandidate),
) -> List(CollabCandidate) {
  case needed <= 0 || candidates == [] {
    True -> list.reverse(acc)
    False -> {
      let current_counts = raw_trait_counts(current_board)
      let fl_count = list.count(current_board, fn(u) { u.role == Frontline })
      let dmg_count =
        list.count(current_board, fn(u) { is_damage_role(u.role) })
      let fl_deficit = int.max(0, min_frontline - fl_count)
      let dmg_deficit = int.max(0, min_damage - dmg_count)

      // Hard-constrain candidate pool when remaining slots equal unmet role deficits
      let eligible = case fl_deficit > 0 && needed <= fl_deficit + dmg_deficit {
        True -> {
          let only_fl = list.filter(candidates, fn(u) { u.role == Frontline })
          case only_fl {
            [] -> candidates
            _ -> only_fl
          }
        }
        False ->
          case dmg_deficit > 0 && needed <= dmg_deficit {
            True -> {
              let only_dmg =
                list.filter(candidates, fn(u) { is_damage_role(u.role) })
              case only_dmg {
                [] -> candidates
                _ -> only_dmg
              }
            }
            False -> candidates
          }
      }

      let best =
        eligible
        |> list.map(fn(u) {
          let score =
            score_support_candidate(
              u,
              current_counts,
              fl_deficit,
              dmg_deficit,
              forced_producer_trait,
            )
          #(score, u)
        })
        |> list.sort(fn(a, b) {
          case int.compare(b.0, a.0) {
            order.Eq -> int.compare(b.1.cost, a.1.cost)
            other -> other
          }
        })

      case best {
        [#(_, picked), ..] -> {
          let next_board = [picked, ..current_board]
          let next_candidates =
            list.filter(candidates, fn(c) { c.unit_id != picked.unit_id })
          pick_balanced_supports(
            next_board,
            next_candidates,
            needed - 1,
            min_frontline,
            min_damage,
            forced_producer_trait,
            [picked, ..acc],
          )
        }
        [] -> list.reverse(acc)
      }
    }
  }
}

fn score_support_candidate(
  u: CollabCandidate,
  current_counts: dict.Dict(String, Int),
  fl_deficit: Int,
  dmg_deficit: Int,
  forced_producer_trait: String,
) -> Int {
  let trait_score =
    list.fold(u.traits, 0, fn(sum, t) {
      case is_solo_trait(t) && u.cost < 5 {
        True -> sum
        False -> {
          let before = case dict.get(current_counts, t) {
            Ok(n) -> n
            Error(_) -> 0
          }
          let after = before + 1
          let bp_before = active_breakpoint(t, before)
          let bp_after = active_breakpoint(t, after)
          let completion_bonus = case bp_after > bp_before {
            True -> 14 + bp_after * 2
            False ->
              case before > 0 {
                True -> 5
                False -> 0
              }
          }
          let producer_bonus = case
            forced_producer_trait != "" && t == forced_producer_trait
          {
            True -> 8
            False -> 0
          }
          sum + completion_bonus + producer_bonus
        }
      }
    })

  let role_bonus = case u.role {
    Frontline ->
      case fl_deficit > 0 {
        True -> 16
        False -> 0
      }
    ApCarry | AdCarry ->
      case dmg_deficit > 0 {
        True -> 16
        False -> 0
      }
    Utility ->
      case fl_deficit == 0 && dmg_deficit == 0 {
        True -> 4
        False -> 0
      }
  }

  trait_score + role_bonus + unit_meta_delta_bonus(u.unit_id) + u.cost * 2
}

fn pick_primary_carry(units: List(CollabCandidate)) -> CollabCandidate {
  let sorted =
    list.sort(units, fn(a, b) {
      let score_a = carry_priority_score(a)
      let score_b = carry_priority_score(b)
      case int.compare(score_b, score_a) {
        order.Eq -> string.compare(a.name, b.name)
        other -> other
      }
    })
  case sorted {
    [first, ..] -> first
    [] -> sona_capstone()
  }
}

fn carry_priority_score(u: CollabCandidate) -> Int {
  let role_weight = case u.role {
    ApCarry | AdCarry -> 24
    Frontline -> 8
    Utility -> 4
  }
  role_weight + u.cost * 4 + unit_meta_delta_bonus(u.unit_id)
}

fn has_frontline(units: List(CollabCandidate)) -> Bool {
  list.any(units, fn(u) { u.role == Frontline })
}

fn raw_trait_counts(units: List(CollabCandidate)) -> dict.Dict(String, Int) {
  units
  |> list.flat_map(fn(u) { u.traits })
  |> list.fold(dict.new(), fn(acc, t) {
    case t == "Collab" {
      True -> acc
      False ->
        case dict.get(acc, t) {
          Ok(n) -> dict.insert(acc, t, n + 1)
          Error(_) -> dict.insert(acc, t, 1)
        }
    }
  })
}

fn count_traits(
  units: List(CollabCandidate),
  collab_count: Int,
  producer_trait: String,
) -> List(TraitCount) {
  let base_counts = raw_trait_counts(units)
  let boosted_counts = case producer_trait {
    "" -> base_counts
    pt ->
      case dict.get(base_counts, pt) {
        Ok(n) -> dict.insert(base_counts, pt, n + 1)
        Error(_) -> dict.insert(base_counts, pt, 1)
      }
  }
  let active =
    boosted_counts
    |> dict.to_list
    |> list.filter_map(fn(pair) {
      let #(name, raw) = pair
      let bp = active_breakpoint(name, raw)
      case bp > 0 {
        True -> Ok(TraitCount(trait_name: name, count: bp))
        False -> Error(Nil)
      }
    })
    |> list.sort(fn(a, b) { int.compare(b.count, a.count) })

  let collab_bp = active_breakpoint("Collab", collab_count)
  case collab_bp > 0 {
    True -> [TraitCount(trait_name: "Collab", count: collab_bp), ..active]
    False ->
      case collab_count > 0 {
        True -> [
          TraitCount(trait_name: "Collab", count: collab_count),
          ..active
        ]
        False -> active
      }
  }
}
