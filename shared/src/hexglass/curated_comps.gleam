//// Curated Set 19 comps shown on the Comps page. Lineups and tiers are
//// editorial (researched from public tier lists); the items on each unit are
//// the curator's picks, and the guides are written for Hexglass. Placement
//// stats are measured separately from synced matches that field a comp's
//// `core` units.

import gleam/list
import gleam/string
import hexglass/domain.{
  type CompArchetype, type CompGuide, type CompTier, CompGuide, Fast8, Fast9,
  SlowRoll5, SlowRoll6, SlowRoll7, TierA, TierB, TierC, TierS,
}

pub type CuratedUnit {
  CuratedUnit(
    unit_id: String,
    /// "ad_carry", "ap_carry", "tank", "util" or "".
    role: String,
    /// 0 = no star target.
    star_target: Int,
    item_ids: List(String),
  )
}

pub type CuratedComp {
  CuratedComp(
    comp_id: String,
    name: String,
    creator: String,
    tier: CompTier,
    archetype: CompArchetype,
    primary_trait_id: String,
    primary_carry_id: String,
    /// `#(trait_id, active_units)`.
    traits: List(#(String, Int)),
    /// Units a board must field to count as a game of this comp.
    core: List(String),
    units: List(CuratedUnit),
    guide: CompGuide,
  )
}

pub const creator_name = "Hexglass"

pub fn find(comp_id: String) -> Result(CuratedComp, Nil) {
  list.find(all(), fn(c) { c.comp_id == comp_id })
}

/// Short card badge: "FAST 9", "LVL 6 REROLL".
pub fn archetype_label(comp: CuratedComp) -> String {
  case comp.archetype {
    SlowRoll5 -> "LVL 5 REROLL"
    SlowRoll6 -> "LVL 6 REROLL"
    SlowRoll7 -> "LVL 7 REROLL"
    other -> string.uppercase(domain.comp_archetype_to_string(other))
  }
}

fn uid(name: String) -> String {
  "TFT19_" <> name
}

fn iid(short: String) -> String {
  case string.ends_with(short, "EmblemItem") {
    True -> "TFT19_Item_" <> short
    False -> "TFT_Item_" <> short
  }
}

fn u(
  name: String,
  role: String,
  star: Int,
  items: List(String),
) -> CuratedUnit {
  CuratedUnit(
    unit_id: uid(name),
    role:,
    star_target: star,
    item_ids: list.map(items, iid),
  )
}

fn plain(name: String) -> CuratedUnit {
  u(name, "", 0, [])
}

const tank_items = ["Crownguard", "GargoyleStoneplate", "WarmogsArmor"]

const tank_visage = ["Crownguard", "GargoyleStoneplate", "Redemption"]

const ap_burst = ["BlueBuff", "JeweledGauntlet", "RabadonsDeathcap"]

const ad_crit = ["InfinityEdge", "LastWhisper", "Deathblade"]

const ad_caster = ["InfinityEdge", "SpearOfShojin", "LastWhisper"]

const ad_speed = ["GuinsoosRageblade", "InfinityEdge", "LastWhisper"]

const mel_items = ["Morellonomicon", "StatikkShiv"]

fn comp(
  slug: String,
  name: String,
  tier: CompTier,
  archetype: CompArchetype,
  primary_trait: String,
  carry: String,
  traits: List(#(String, Int)),
  core: List(String),
  units: List(CuratedUnit),
  guide: fn(String) -> CompGuide,
) -> CuratedComp {
  let comp_id = "curated::" <> slug
  CuratedComp(
    comp_id:,
    name:,
    creator: creator_name,
    tier:,
    archetype:,
    primary_trait_id: uid(primary_trait),
    primary_carry_id: uid(carry),
    traits: list.map(traits, fn(t) { #(uid(t.0), t.1) }),
    core: list.map(core, uid),
    units:,
    guide: guide(comp_id),
  )
}

fn guide(
  archetype: CompArchetype,
  tempo: String,
  early_board: List(String),
  holder: String,
  components: List(String),
  stages: List(String),
  unlocks: List(String),
  openers: List(String),
  chains: List(String),
  cap: List(String),
) -> fn(String) -> CompGuide {
  fn(comp_id) {
    CompGuide(
      comp_id:,
      archetype:,
      tempo_window: tempo,
      starting_board: early_board,
      item_holder: holder,
      item_priority: components,
      tips: stages,
      unlock_notes: unlocks,
      opener_tips: openers,
      holder_chains: chains,
      max_cap_tips: cap,
    )
  }
}

const smeech_unlock = "Smeech: activate 9 non-unique traits at level 9."

const alune_unlock =
  "Alune: at level 7, field 4 unique Heartsteel or Prodigy champions."

const ashe_unlock = "Ashe: equip 2 items on a Beach Pop champion."

const teemo_unlock = "Teemo: collect 900 Hyperpop Hype."

const tristana_unlock = "Tristana: get 5 kills with Hyperpop active."

const seraphine_unlock = "Seraphine: reroll 4 times before the Stage 2 carousel."

const pyke_unlock = "Pyke: end a combat with 85+ gold at level 7 or higher."

const zac_unlock =
  "Zac: at level 7, field 5 unique Beach Pop or Juggernaut champions."

const kayle_unlock =
  "Kayle: at level 7, field 4 unique Pentakill or Swiftstriker champions."

const kda_akali_unlock =
  "K/DA Akali: field 12 different star levels of K/DA (before True Damage Akali is unlocked)."

const evelynn_unlock = "Evelynn: field 3 different K/DA or Renegade champions."

const vlad_unlock =
  "Vladimir: at level 8, field only 1 champion in your front two rows."

const galio_unlock =
  "Galio: at level 7, have 2 of Bodyguard, Juggernaut or Frontman active."

const nasus_unlock = "Nasus: equip 2 items on a Classical champion."

const renata_unlock =
  "Renata Glasc: equip 2 items on a Classical or Choreographer champion."

const syndra_unlock =
  "Syndra: field 5 unique star levels of Beach Pop or Choreographer champions."

const ap_components = [
  "Tear of the Goddess",
  "Needlessly Large Rod",
  "Sparring Gloves",
]

const ad_components = ["B.F. Sword", "Recurve Bow", "Sparring Gloves"]

const ad_caster_components = [
  "B.F. Sword",
  "Tear of the Goddess",
  "Sparring Gloves",
]

pub fn all() -> List(CuratedComp) {
  [
    // ---- S ----
    comp(
      "sona-max-cap",
      "Sona Max Cap",
      TierS,
      Fast9,
      "Jazz",
      "Sona",
      [
        #("Jazz", 3),
        #("KDA", 3),
        #("Arcanist", 2),
        #("Bodyguard", 2),
        #("Frontman", 2),
        #("Manager", 2),
        #("Swiftstriker", 2),
      ],
      ["Sona"],
      [
        u("Sona", "ap_carry", 0, ["BlueBuff", "JeweledGauntlet", "AdaptiveHelm"]),
        u("Zeri", "ad_carry", 0, ad_caster),
        u("DrMundo", "tank", 0, tank_items),
        u("Smeech", "", 0, ["Bloodthirster"]),
        u("Mel", "util", 0, mel_items),
        u("Leona", "", 2, []),
        plain("KSante"),
        plain("Galio"),
        plain("Swain"),
        plain("Bard"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2, then 10 for Sona",
        ["Bard", "Lillia", "Jax", "Illaoi"],
        "Your Collab units",
        ad_caster_components,
        [
          "Stage 2: play your strongest board around the Collab champions you were offered and keep health high.",
          "Stage 3: keep 3+ Collab champions on the board every player combat; each one counts toward Sona once per fight.",
          "Stage 4: activate two defensive classes at level 7 to unlock Galio, then roll at 8 only until Zeri and the Jazz frontline are two-star.",
          "Stage 5+: go 9 for Smeech, then 10. Sona replaces your weakest Collab unit.",
        ],
        [
          galio_unlock,
          "Sona: Collab champions inspire 20 times in player combat, and you reach level 10. 5 Collab units finish in 4 rounds; 3 take 7.",
          smeech_unlock,
        ],
        [
          "Only angle this from a strong Collab rollout, an econ augment or a win streak. Jazz + Bodyguard is the easiest shell to carry forward.",
        ],
        [
          "AD: Collab carry -> Zeri. Tank: any Bodyguard -> Dr. Mundo.",
          "Save Tear and Rod for Sona; she wants two mana items and cannot use Spear of Shojin.",
        ],
        [
          "Level 10 board: Sona, Zeri, Dr. Mundo, Smeech plus the 3 Jazz / 3 K/DA shell.",
        ],
      ),
    ),
    comp(
      "jazz-ahri",
      "Jazz Ahri",
      TierS,
      Fast9,
      "Jazz",
      "Ahri",
      [
        #("Choreographer", 3),
        #("KDA", 3),
        #("Arcanist", 2),
        #("Bodyguard", 2),
        #("Frontman", 2),
        #("Jazz", 2),
        #("Slayer", 2),
      ],
      ["Ahri", "Mel", "Leona"],
      [
        u("Ahri", "ap_carry", 2, ap_burst),
        u("Mel", "ap_carry", 0, [
          "SpearOfShojin",
          "Morellonomicon",
          "StatikkShiv",
        ]),
        u("Leona", "tank", 2, tank_items),
        plain("KSante"),
        plain("Garen"),
        plain("Galio"),
        plain("Swain"),
        plain("Viego"),
        plain("Smeech"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Ziggs", "Zoe", "Annie", "Swain"],
        "Ziggs, Zoe or Karthus",
        ap_components,
        [
          "Stage 2: play an AP opener and protect health. This board only pays off at level 9.",
          "Stage 3: level to 7. If you are bleeding, unlock Alune to stabilise.",
          "Stage 4: roll at 8 for Ahri 2 and Leona 2. Play Lucian or Bard in the slot Viego takes later.",
          "Stage 5+: go 9, add Viego and Smeech. The board is fixed; do not swap units.",
        ],
        [galio_unlock, smeech_unlock, "Optional - " <> alune_unlock],
        ["2 Arcanist + 2 Frontman with any AP item holder."],
        [
          "AP: Ziggs or Zoe -> Karthus -> Ahri. Second AP set goes on Mel.",
          "Hold one Viego for level 9: he gives Slayer and Choreographer.",
        ],
        [
          "If several players hold Ahri, move the same items onto Alune instead.",
        ],
      ),
    ),
    comp(
      "zeri-fast-9",
      "Zeri Fast 9",
      TierS,
      Fast9,
      "Swiftstriker",
      "Zeri",
      [
        #("Jazz", 3),
        #("Swiftstriker", 3),
        #("EDM", 2),
        #("Bodyguard", 2),
        #("Frontman", 2),
        #("Manager", 2),
      ],
      ["Zeri", "DrMundo", "Bard"],
      [
        u("Zeri", "ad_carry", 2, ad_caster),
        u("DrMundo", "tank", 0, tank_items),
        u("Nunu", "util", 0, ["Morellonomicon"]),
        u("Vi", "", 0, ["Bloodthirster"]),
        u("Smeech", "", 0, ["UnstableConcoction"]),
        plain("Leona"),
        plain("Galio"),
        plain("Jax"),
        plain("Bard"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Jax", "Bard", "Illaoi", "Lucian"],
        "Ziggs, Lucian or Ezreal",
        ad_caster_components,
        [
          "Stage 2: win-streak. This line needs gold and health more than any early upgrade.",
          "Stage 3: keep streaking with Swiftstriker + Jazz and level to 7 on 3-5.",
          "Stage 4: at 8, roll for Zeri 2 with her three items, then stop.",
          "Stage 5+: go 9 for Dr. Mundo, Vi and Smeech.",
        ],
        [
          galio_unlock,
          smeech_unlock <> " Hold Sett and Gragas to reach 9 traits.",
          "Vladimir variant - " <> vlad_unlock,
        ],
        [
          "Jax + Bard + Illaoi + any AD holder. Only commit if you are streaking by 2-5.",
        ],
        [
          "AD: Lucian or Ezreal -> Zeri. Tank: Galio -> Dr. Mundo.",
          "A Manager emblem goes on Bard.",
        ],
        ["With spare AP items, swap in Vladimir as a second carry at level 8."],
      ),
    ),
    // ---- A ----
    comp(
      "jazz-jinx",
      "Jazz Jinx",
      TierA,
      Fast9,
      "Jazz",
      "Jinx",
      [
        #("Jazz", 3),
        #("IonicSpark", 3),
        #("Arcanist", 2),
        #("Encore", 2),
        #("Frontman", 2),
        #("Hitmaker", 2),
        #("Illbeats", 2),
        #("Juggernaut", 2),
      ],
      ["Jinx", "Yuumi", "Shyvana"],
      [
        u("Jinx", "ad_carry", 0, ad_speed),
        u("Yuumi", "ap_carry", 0, ap_burst),
        u("Shyvana", "tank", 0, tank_items),
        u("Mel", "util", 0, [
          "Morellonomicon",
          "StatikkShiv",
          "RabadonsDeathcap",
        ]),
        u("Smeech", "", 0, [
          "Bloodthirster",
          "TitansResolve",
          "UnstableConcoction",
        ]),
        plain("Braum"),
        plain("Annie"),
        plain("Galio"),
        plain("Lucian"),
      ],
      guide(
        Fast9,
        "Level 7 early in Stage 3, 8 on 4-2, 9 on 5-2",
        ["Annie", "Braum", "Illaoi", "Lucian"],
        "Yunara or Ziggs",
        ad_components,
        [
          "Stage 2: slam AD items on an Ionic Spark or Hitmaker unit; you need a 3-item holder later.",
          "Stage 3: level to 7 with that 3-item unit on board to unlock Jinx.",
          "Stage 4: roll at 8 for Jinx, Shyvana and Yuumi.",
          "Stage 5+: go 9 for Smeech. This board is item-hungry, so use every component.",
        ],
        [
          "Jinx: field a 3-item Ionic Spark or Hitmaker champion at level 7.",
          galio_unlock,
          smeech_unlock,
        ],
        ["Annie + Braum front, Yunara or Ziggs holding items."],
        [
          "AD: Yunara -> Jinx. AP: Ziggs -> Yuumi. Tank: Braum -> Shyvana.",
          "A Jazz emblem works on anyone.",
        ],
        [
          "Needs a strong combat augment to finish first; otherwise play for top 4.",
        ],
      ),
    ),
    comp(
      "alune-ap-flex",
      "Alune AP Flex",
      TierA,
      Fast9,
      "Heartsteel",
      "Alune",
      [
        #("Manager", 3),
        #("Heartsteel", 3),
        #("KDA", 3),
        #("Bodyguard", 2),
        #("Choreographer", 2),
        #("Frontman", 2),
        #("Prodigy", 2),
      ],
      ["Alune", "Ahri", "Garen"],
      [
        u("Alune", "ap_carry", 0, [
          "BlueBuff",
          "JeweledGauntlet",
          "PowerGauntlet",
        ]),
        u("Ahri", "ap_carry", 0, [
          "SpearOfShojin",
          "JeweledGauntlet",
          "Morellonomicon",
        ]),
        u("Garen", "tank", 0, [
          "FrozenHeart",
          "GargoyleStoneplate",
          "WarmogsArmor",
        ]),
        u("Leona", "", 2, []),
        plain("KSante"),
        plain("Sett"),
        plain("DrMundo"),
        plain("Nunu"),
        plain("Malzahar"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Sett", "KSante", "Malzahar", "Karthus"],
        "Karthus, Katarina, or any Heartsteel / Prodigy unit",
        ap_components,
        [
          "Stage 2: hold cheap Heartsteel units. They are your Alune unlock.",
          "Stage 3: field 4 unique Heartsteel or Prodigy champions; Alune can enter the shop once you are level 7.",
          "Stage 4: roll at 8 for Alune plus a second carry: Ahri, Yone or Mel, whichever you hit.",
          "Stage 5+: go 9 and add Dr. Mundo and Nunu.",
        ],
        [alune_unlock],
        ["Sett + K'Sante + two Prodigy or Heartsteel units."],
        [
          "AP: Karthus -> Alune. Second set: Ahri (AP), or leftover AD on Yone.",
          "Prodigy or Choreographer emblem goes on Nunu.",
        ],
        [
          "The second carry is flexible. Build the frontline around the one you two-star.",
        ],
      ),
    ),
    comp(
      "classical-jazz",
      "Classical Jazz",
      TierA,
      Fast9,
      "Classical",
      "Jhin",
      [
        #("Classical", 4),
        #("Jazz", 3),
        #("Arcanist", 2),
        #("Bodyguard", 2),
        #("Encore", 2),
        #("Frontman", 2),
      ],
      ["Jhin", "Thresh", "Vladimir"],
      [
        u("Jhin", "ad_carry", 0, ad_crit),
        u("Thresh", "tank", 0, tank_items),
        u("Vladimir", "ap_carry", 0, [
          "SpearOfShojin",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Mel", "util", 0, mel_items),
        u("Smeech", "", 0, ["Bloodthirster"]),
        plain("Galio"),
        plain("KSante"),
        plain("Nasus"),
        plain("Lucian"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Katarina", "Qiyana", "Lillia", "Lucian"],
        "Katarina, Samira or Lucian",
        ad_components,
        [
          "Stage 2: put two items on Katarina; that one Classical holder unlocks both Nasus and Renata Glasc.",
          "Stage 3: keep a Classical unit alive and casting. Thresh's unlock is a timer that starts now.",
          "Stage 4: roll at 8 for Jhin 2. Thresh should be unlocked by now.",
          "Stage 5+: go 9 for Vladimir and Smeech.",
        ],
        [
          nasus_unlock,
          renata_unlock,
          galio_unlock,
          "Thresh: enemies spend 275 seconds Captivated by Classical units. Plan for it from Stage 2.",
          vlad_unlock,
          smeech_unlock,
        ],
        [
          "2 Classical + 2 Frontman. An item augment makes the three item sets realistic.",
        ],
        [
          "AD: Samira or Lucian -> Jhin. Tank: Nasus -> Thresh.",
          "Classical emblem goes on Smeech or Mel.",
        ],
        ["Without Thresh by Stage 4, pivot the AD items to another line."],
      ),
    ),
    comp(
      "kda-neeko-reroll",
      "K/DA Neeko Reroll",
      TierA,
      SlowRoll5,
      "KDA",
      "Neeko",
      [#("KDA", 15), #("Bodyguard", 2), #("Juggernaut", 2), #("Prodigy", 2)],
      ["Neeko", "Gragas", "Lillia"],
      [
        u("Neeko", "ap_carry", 3, [
          "JeweledGauntlet",
          "SpearOfShojin",
          "PowerGauntlet",
        ]),
        u("Gragas", "tank", 3, tank_visage),
        u("Seraphine", "util", 3, [
          "StatikkShiv",
          "Morellonomicon",
          "SpearOfShojin",
        ]),
        u("Ahri", "ap_carry", 2, [
          "RabadonsDeathcap",
          "JeweledGauntlet",
          "MadredsBloodrazor",
        ]),
        u("AkaliKDA", "", 0, ["UnstableConcoction"]),
        u("Lillia", "", 3, []),
        u("Leona", "", 2, []),
        plain("Ekko"),
        plain("KaiSa"),
      ],
      guide(
        SlowRoll5,
        "Slow roll at level 5 above 50 gold",
        ["Neeko", "Lillia", "Gragas", "Annie"],
        "Neeko and Lillia",
        ap_components,
        [
          "Stage 2: reroll 4 times on 2-1 or 2-2 at level 3 to unlock Seraphine, then build econ.",
          "Stage 3: slow roll at level 5 for Neeko 3, Lillia 3 and Gragas 3.",
          "Stage 4: once they are three-star, level to 7 and 8 and add Ahri and Leona.",
          "Stage 5+: K/DA Akali unlocks as star levels pile up. She takes the last slot.",
        ],
        [seraphine_unlock, kda_akali_unlock, evelynn_unlock],
        [
          "Neeko + Lillia + Gragas from the first shop; Annie holds the fourth slot until Seraphine is unlocked.",
        ],
        [
          "Items never move: AP on Neeko, tank on Gragas, then a second AP set on Seraphine.",
          "K/DA emblem goes on Seraphine.",
        ],
        [
          "15 K/DA comes from star levels, so every upgrade is also trait progress.",
        ],
      ),
    ),
    comp(
      "trickshot-vayne",
      "Trickshot Vayne",
      TierA,
      Fast9,
      "Trickshot",
      "Vayne",
      [
        #("Trickshot", 4),
        #("Juggernaut", 4),
        #("Pentakill", 3),
        #("Rock", 3),
        #("Illbeats", 2),
      ],
      ["Vayne", "TwistedFate", "Yorick"],
      [
        u("Vayne", "ad_carry", 0, [
          "GuinsoosRageblade",
          "InfinityEdge",
          "RunaansHurricane",
        ]),
        u("TwistedFate", "ap_carry", 0, [
          "GuinsoosRageblade",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Yorick", "tank", 0, tank_items),
        u("Draven", "", 0, ["LastWhisper"]),
        u("Pyke", "", 0, ["GuardianAngel"]),
        plain("Braum"),
        plain("Zac"),
        plain("Olaf"),
        plain("Gnar"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Gnar", "Olaf", "Braum", "Draven"],
        "Gnar, Samira or Kai'Sa",
        ad_components,
        [
          "Stage 2: play Rock or Trickshot units and slam AD items. Vayne's unlock counts their star levels.",
          "Stage 3: hold spare Juggernaut and Beach Pop units, then field 5 unique champions to unlock Zac.",
          "Stage 4: roll at 8 for Vayne 2 and Yorick 2.",
          "Stage 5+: sit above 85 gold once for Pyke on the way to 9, then add Twisted Fate.",
        ],
        [
          "Vayne: at level 7, field 5 unique star levels of Rock or Trickshot champions.",
          zac_unlock,
          pyke_unlock,
        ],
        ["Gnar + Olaf + Braum with Draven or Samira holding AD."],
        [
          "AD: Gnar or Samira -> Vayne. Tank: Braum -> Yorick.",
          "Illbeats emblem goes on Vayne or Kai'Sa.",
        ],
        ["Pyke is optional. Do not drop below your interest to chase him."],
      ),
    ),
    comp(
      "jazz-kayle",
      "Jazz Kayle",
      TierA,
      Fast9,
      "Jazz",
      "Kayle",
      [
        #("Jazz", 3),
        #("Pentakill", 3),
        #("Rock", 3),
        #("Arcanist", 2),
        #("Frontman", 2),
        #("Juggernaut", 2),
        #("Slayer", 2),
        #("Swiftstriker", 2),
      ],
      ["Kayle", "Yorick", "Mel"],
      [
        u("Kayle", "ap_carry", 0, [
          "GuinsoosRageblade",
          "JeweledGauntlet",
          "PowerGauntlet",
        ]),
        u("Yorick", "tank", 0, tank_items),
        u("Mel", "util", 0, mel_items),
        u("Smeech", "", 0, ["Bloodthirster"]),
        plain("Swain"),
        plain("Olaf"),
        plain("Galio"),
        plain("Camille"),
        plain("Bard"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Olaf", "Gnar", "Bard", "Illaoi"],
        "Gnar, Yunara or Karthus",
        ["Recurve Bow", "Needlessly Large Rod", "Sparring Gloves"],
        [
          "Stage 2: open Swiftstriker or Pentakill. Both count toward Kayle.",
          "Stage 3: field 4 unique Pentakill or Swiftstriker champions at level 7 to unlock Kayle before 4-1.",
          "Stage 4: roll at 8 for Kayle 2 and Yorick 2.",
          "Stage 5+: go 9 and add Yone to reach 9 traits for Smeech.",
        ],
        [galio_unlock, kayle_unlock, smeech_unlock],
        [
          "Olaf + Gnar + Bard + Illaoi covers the opener; two defensive class pairs unlock Galio at level 7.",
        ],
        [
          "AP attack speed: Yunara or Karthus -> Kayle. Tank: Olaf -> Yorick.",
          "A Jazz emblem works on anyone.",
        ],
        [
          "The level 9 board is fixed. Spend spare gold on two-stars, not on new units.",
        ],
      ),
    ),
    comp(
      "hyperpop-reroll",
      "Hyperpop Reroll",
      TierA,
      SlowRoll5,
      "Hyperpop",
      "Ziggs",
      [#("Hyperpop", 5), #("Arcanist", 2), #("Frontman", 2)],
      ["Ziggs", "Kobuko", "Lulu"],
      [
        u("Ziggs", "ap_carry", 3, [
          "GuinsoosRageblade",
          "JeweledGauntlet",
          "PowerGauntlet",
        ]),
        u("Kobuko", "tank", 3, tank_items),
        u("Seraphine", "util", 2, [
          "Morellonomicon",
          "StatikkShiv",
          "SpearOfShojin",
        ]),
        u("Teemo", "ap_carry", 2, [
          "RabadonsDeathcap",
          "MadredsBloodrazor",
          "ArchangelsStaff",
        ]),
        u("Lulu", "", 3, []),
        u("Tristana", "", 3, []),
        plain("Swain"),
      ],
      guide(
        SlowRoll5,
        "Slow roll at level 5 above 50 gold",
        ["Ziggs", "Swain", "Zoe", "Annie"],
        "Ziggs, then Kobuko",
        ["Recurve Bow", "Needlessly Large Rod", "Sparring Gloves"],
        [
          "Stage 2: reroll 4 times on 2-1 or 2-2 for Seraphine. Ziggs 2 with one item by 2-2 unlocks Kobuko; only then can Hyperpop itself activate.",
          "Stage 3: slow roll at level 5 for Ziggs 3 and Kobuko 3. Lulu and Tristana unlock on the way.",
          "Stage 4: level to 6 and 7 once the one-costs are done, and add Teemo.",
          "Stage 5+: level 8 for a second Frontman or Arcanist pair.",
        ],
        [
          seraphine_unlock,
          "Kobuko: field a 2-star Ziggs holding 1 item. If this is later than 2-3, leave the line.",
          "Lulu: Hyperpop champions cast 10 times with the trait active.",
          tristana_unlock,
          teemo_unlock,
        ],
        [
          "Ziggs pair by 2-1. Guinsoo's on Ziggs is the item that makes this work.",
        ],
        [
          "Items never move: Guinsoo's set on Ziggs, tank set on Kobuko, leftover AP on Seraphine then Teemo.",
        ],
        [
          "5 Hyperpop comes online with Teemo. Until then play 4 with Swain in front.",
        ],
      ),
    ),
    comp(
      "beach-pop-flex",
      "Beach Pop Flex",
      TierA,
      Fast9,
      "BeachPop",
      "Graves",
      [
        #("BeachPop", 7),
        #("Arcanist", 2),
        #("Classical", 2),
        #("Encore", 2),
        #("Juggernaut", 2),
        #("Renegade", 2),
      ],
      ["Graves", "Zac", "Taliyah"],
      [
        u("Graves", "ad_carry", 0, ["Quicksilver", "LastWhisper", "SteraksGage"]),
        u("Vladimir", "ap_carry", 0, [
          "BeachPopEmblemItem",
          "BlueBuff",
          "JeweledGauntlet",
        ]),
        u("Zac", "tank", 0, tank_items),
        u("Taliyah", "util", 0, [
          "SpearOfShojin",
          "Morellonomicon",
          "RabadonsDeathcap",
        ]),
        u("Pyke", "", 0, ["GuardianAngel"]),
        plain("Renekton"),
        plain("Taric"),
        plain("Jhin"),
        plain("Zoe"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Zoe", "Taric", "Renekton", "Lucian"],
        "Zoe or Lucian",
        ["B.F. Sword", "Tear of the Goddess", "Spatula"],
        [
          "Stage 2: only commit with a Beach Pop emblem or Spatula, and when nobody else is on Beach Pop.",
          "Stage 3: take one econ augment. You must end a fight above 85 gold at level 7 for Pyke.",
          "Stage 4: at level 8 field only one unit in the front two rows to unlock Vladimir, then roll.",
          "Stage 5+: place one unit of each cost on Beach Pop hexes for Taliyah and go 9.",
        ],
        [
          pyke_unlock,
          vlad_unlock,
          "Taliyah: start combat with a champion of each cost on a Beach Pop hex.",
          zac_unlock,
        ],
        ["Zoe + Taric + Renekton with Lucian holding AD."],
        [
          "AD bruiser: Lucian -> Graves. AP: Zoe -> Vladimir (or Yuumi with the emblem).",
          "The Beach Pop emblem goes on your AP carry.",
        ],
        [
          "Yuumi replaces Vladimir if you miss his unlock; items and emblem transfer as they are.",
        ],
      ),
    ),
    // ---- B ----
    comp(
      "bard-reroll",
      "Bard Reroll",
      TierB,
      SlowRoll7,
      "Jazz",
      "Bard",
      [
        #("Arcanist", 2),
        #("Bodyguard", 2),
        #("Frontman", 2),
        #("Jazz", 2),
        #("Swiftstriker", 2),
      ],
      ["Bard", "Amumu", "Mel"],
      [
        u("Bard", "ap_carry", 3, [
          "JeweledGauntlet",
          "PowerGauntlet",
          "Leviathan",
        ]),
        u("Amumu", "tank", 3, tank_visage),
        u("Mel", "util", 0, mel_items),
        plain("KSante"),
        plain("Jax"),
        plain("Galio"),
        plain("Swain"),
      ],
      guide(
        SlowRoll7,
        "Slow roll at level 7 above 50 gold",
        ["Bard", "Jax", "Illaoi", "Swain"],
        "Bard, or Karthus until you find him",
        ["Sparring Gloves", "Recurve Bow", "Needlessly Large Rod"],
        [
          "Stage 2: only enter with an early Bard or Amumu pair and his best items in hand.",
          "Stage 3: level to 6 on 3-2 and 7 on 3-5. Activate two of Bodyguard, Juggernaut or Frontman there to unlock Galio.",
          "Stage 4: slow roll at 7 for Bard 3 and Amumu 3.",
          "Stage 5+: level to 8 and add Mel for a second damage source.",
        ],
        [galio_unlock],
        ["Bard + Jax (Swiftstriker) with Illaoi and Swain in front."],
        [
          "Items never move: AP attack-speed set on Bard, tank set on Amumu, Morello on Mel.",
        ],
        [
          "A Jazz emblem on any unit turns on 3 Jazz without changing the board.",
        ],
      ),
    ),
    comp(
      "draven-viego-reroll",
      "Draven Viego Reroll",
      TierB,
      SlowRoll7,
      "Trickshot",
      "Draven",
      [
        #("Trickshot", 4),
        #("Pentakill", 3),
        #("Illbeats", 2),
        #("Juggernaut", 2),
        #("Slayer", 2),
      ],
      ["Draven", "Viego", "Braum"],
      [
        u("Draven", "ad_carry", 3, ad_caster),
        u("Viego", "ad_carry", 3, [
          "InfinityEdge",
          "GuardianAngel",
          "SteraksGage",
        ]),
        u("Braum", "tank", 3, tank_items),
        plain("Yone"),
        plain("Yorick"),
        plain("TwistedFate"),
        plain("Gnar"),
        plain("KaiSa"),
      ],
      guide(
        SlowRoll7,
        "Slow roll at level 7 above 50 gold",
        ["Gnar", "KaiSa", "Braum", "Draven"],
        "Draven, Viego or Kai'Sa",
        ad_components,
        [
          "Stage 2: slam AD items on Kai'Sa or Gnar. You need two full AD sets and a tank set.",
          "Stage 3: level to 6 on 3-2 and 7 on 3-5 while keeping 50 gold.",
          "Stage 4: slow roll at 7 for Draven 3, Viego 3 and Braum 3.",
          "Stage 5+: level to 8 for Yorick and Twisted Fate once two of the three are done.",
        ],
        [],
        [
          "Gnar + Kai'Sa (Trickshot) with Braum. Best when a Viego orb drops early.",
        ],
        [
          "AD: Kai'Sa -> Draven. Melee: Viego holds his own set from the first copy.",
          "Illbeats emblem goes on Viego or Kai'Sa.",
        ],
        ["Leftover AP components go on Twisted Fate."],
      ),
    ),
    comp(
      "renata-reroll",
      "Renata Reroll",
      TierB,
      SlowRoll6,
      "Bodyguard",
      "RenataGlasc",
      [#("Bodyguard", 6), #("Classical", 2)],
      ["RenataGlasc", "Nasus", "Jax"],
      [
        u("RenataGlasc", "ap_carry", 3, [
          "ArchangelsStaff",
          "HextechGunblade",
          "BlueBuff",
        ]),
        u("Jax", "ad_carry", 3, [
          "SpearOfShojin",
          "TitansResolve",
          "Bloodthirster",
        ]),
        u("Nasus", "tank", 3, tank_visage),
        plain("Leona"),
        plain("KSante"),
        plain("Lillia"),
        plain("Kennen"),
      ],
      guide(
        SlowRoll6,
        "Slow roll at level 6 above 50 gold",
        ["Katarina", "Lillia", "Kennen", "Jax"],
        "Katarina until Nasus and Renata unlock",
        ["Tear of the Goddess", "Needlessly Large Rod", "B.F. Sword"],
        [
          "Stage 2: put two items on Katarina; because she is Classical, that unlocks both Nasus and Renata Glasc. Sell her after they enter the pool.",
          "Stage 3: level to 6 on 3-2 and slow roll for Renata 3, Nasus 3 and Jax 3.",
          "Stage 4: level to 7 when two of the three are done; add K'Sante and Leona for 6 Bodyguard.",
          "Stage 5+: level to 8 and add the best utility unit you find.",
        ],
        [nasus_unlock, renata_unlock],
        [
          "Katarina item holder into Renata + Nasus (Classical) behind Lillia and Kennen (Bodyguard).",
        ],
        [
          "Items never move. Renata scales through long fights, so give her Archangel's first.",
          "Bodyguard emblem goes on Renata Glasc.",
        ],
        ["Eternal Pact or Blighting Jewel on Renata raises the ceiling a lot."],
      ),
    ),
    comp(
      "7-pentakill",
      "7 Pentakill",
      TierB,
      Fast9,
      "Pentakill",
      "Mordekaiser",
      [
        #("Pentakill", 7),
        #("Rock", 3),
        #("Arcanist", 2),
        #("Choreographer", 2),
        #("Juggernaut", 2),
        #("Swiftstriker", 2),
      ],
      ["Mordekaiser", "Kayle", "Yorick"],
      [
        u("Mordekaiser", "ad_carry", 0, [
          "GuinsoosRageblade",
          "GuardianAngel",
          "TitansResolve",
        ]),
        u("Kayle", "ap_carry", 0, [
          "GuinsoosRageblade",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Yorick", "tank", 0, tank_items),
        u("Locke", "util", 0, [
          "PentakillEmblemItem",
          "UnstableConcoction",
          "Bloodthirster",
        ]),
        plain("Olaf"),
        plain("Swain"),
        plain("Garen"),
        plain("Viego"),
        plain("Karthus"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Olaf", "Gnar", "Karthus", "Viego"],
        "Karthus, Gnar or Olaf",
        ["Recurve Bow", "Spatula", "Chain Vest"],
        [
          "Stage 2: play cheap Pentakill units and keep them. Mordekaiser's unlock counts their star levels.",
          "Stage 3: at level 7, field 4 unique Pentakill or Swiftstriker champions for Kayle; emblem holders count.",
          "Stage 4: roll at 8 for Kayle 2, Yorick 2 and two-star low-cost Pentakill units.",
          "Stage 5+: unlock Mordekaiser, go 9 and move the melee items onto him.",
        ],
        [
          kayle_unlock,
          "Mordekaiser: field 9 unique star levels of Pentakill.",
        ],
        [
          "Olaf + Gnar + Karthus. A Pentakill emblem means you skip a weak unit at 7.",
        ],
        [
          "AP attack speed: Karthus -> Kayle. Melee: Olaf or Viego -> Mordekaiser.",
          "Pentakill emblem on Locke or Garen; Swiftstriker emblem on Mordekaiser.",
        ],
        [
          "Playable without an emblem, but the ceiling is lower and Mordekaiser arrives late.",
        ],
      ),
    ),
    comp(
      "7-ionic-spark",
      "7 Ionic Spark",
      TierB,
      Fast9,
      "IonicSpark",
      "Jinx",
      [
        #("IonicSpark", 7),
        #("Arcanist", 2),
        #("Bodyguard", 2),
        #("Frontman", 2),
        #("Hitmaker", 2),
      ],
      ["Jinx", "Gwen", "Shyvana"],
      [
        u("Jinx", "ad_carry", 0, ad_speed),
        u("Gwen", "ap_carry", 0, [
          "BlueBuff",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Shyvana", "tank", 0, tank_items),
        u("MissFortune", "ad_carry", 0, [
          "Deathblade",
          "MadredsBloodrazor",
          "LastWhisper",
        ]),
        u("Mel", "util", 0, ["StatikkShiv"]),
        plain("Elise"),
        plain("Tibbers"),
        plain("Annie"),
        plain("Leona"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Elise", "Annie", "Yunara", "Braum"],
        "Elise or Yunara",
        ad_components,
        [
          "Stage 2: field 3 Ionic Spark as early as you can. Gwen's unlock is a cheer timer.",
          "Stage 3: give a 2-star Annie one item for Tibbers; a 3-item Spark unit at level 7 unlocks Jinx.",
          "Stage 4: roll at 8 for Jinx 2 and Shyvana 2.",
          "Stage 5+: go 9 and add Gwen. The Ionic Spark emblem on Miss Fortune or Leona is what takes the board to 7.",
        ],
        [
          "Gwen: Ionic Spark fans cheer 250 times. More Spark units on board means more cheers.",
          "Tibbers: field a 2-star Annie holding 1 item.",
          "Jinx: field a 3-item Ionic Spark or Hitmaker champion at level 7.",
        ],
        [
          "Elise + Annie + Yunara. An early Ionic Spark emblem speeds everything up.",
        ],
        [
          "AD: Yunara -> Jinx. AP: Elise -> Gwen. Tank: Braum -> Shyvana.",
          "Ionic Spark emblem on Miss Fortune, Leona or Rell.",
        ],
        [
          "Without +1 Ionic Spark you play 5 and a stronger unit instead of a weak seventh.",
        ],
      ),
    ),
    comp(
      "15-kda",
      "15 K/DA",
      TierB,
      Fast9,
      "KDA",
      "Ahri",
      [
        #("KDA", 16),
        #("Bodyguard", 2),
        #("Choreographer", 2),
        #("Renegade", 2),
        #("Trickshot", 2),
      ],
      ["Ahri", "KaiSa", "Evelynn"],
      [
        u("Ahri", "ap_carry", 2, ap_burst),
        u("KaiSa", "ad_carry", 3, [
          "RunaansHurricane",
          "InfinityEdge",
          "LastWhisper",
        ]),
        u("Evelynn", "ap_carry", 3, [
          "UnstableConcoction",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Leona", "tank", 2, tank_items),
        u("AkaliKDA", "", 0, [
          "SpearOfShojin",
          "JeweledGauntlet",
          "GuardianAngel",
        ]),
        u("Lillia", "", 3, []),
        u("Gragas", "", 2, []),
        plain("Garen"),
        plain("Samira"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Lillia", "Neeko", "Gragas", "KaiSa"],
        "Neeko, Evelynn, Gragas or Lillia",
        ap_components,
        [
          "Stage 2: collect K/DA copies; star levels are the trait. Three K/DA or Renegade units unlock Evelynn.",
          "Stage 3: keep pairs of Evelynn and Kai'Sa. Both are three-star targets.",
          "Stage 4: roll at 8 for Ahri 2 and Leona 2, finishing Evelynn 3 and Kai'Sa 3 along the way.",
          "Stage 5+: K/DA Akali unlocks at 12 star levels. Go 9 for Garen and Samira.",
        ],
        [
          evelynn_unlock,
          kda_akali_unlock,
          "Samira: equip 2 items on a Classical, Renegade or Trickshot champion. Kai'Sa's item set completes this naturally.",
        ],
        ["Lillia + Neeko + Gragas + Kai'Sa. Skip it without early K/DA copies."],
        [
          "AP: Neeko -> Ahri. AD: Kai'Sa holds her own set. Avoid Guinsoo's on Kai'Sa.",
          "K/DA emblem goes on Garen.",
        ],
        [
          "Three item sets are needed. Put the third on Evelynn before K/DA Akali.",
        ],
      ),
    ),
    // ---- C ----
    comp(
      "annie-karthus-reroll",
      "Annie Karthus Reroll",
      TierC,
      SlowRoll6,
      "Juggernaut",
      "Karthus",
      [#("Juggernaut", 6), #("KDA", 3), #("Pentakill", 3), #("Arcanist", 2)],
      ["Karthus", "Annie", "Seraphine"],
      [
        u("Karthus", "ap_carry", 3, [
          "JeweledGauntlet",
          "PowerGauntlet",
          "SpearOfShojin",
        ]),
        u("Annie", "tank", 3, tank_visage),
        u("Seraphine", "ap_carry", 3, [
          "StatikkShiv",
          "Morellonomicon",
          "BlueBuff",
        ]),
        u("Gragas", "", 3, []),
        u("Olaf", "", 3, []),
        plain("Yorick"),
        plain("Zac"),
        plain("Ekko"),
      ],
      guide(
        SlowRoll6,
        "Slow roll at level 6 above 50 gold",
        ["Annie", "Karthus", "Gragas", "Olaf"],
        "Karthus, Seraphine or Annie",
        ap_components,
        [
          "Stage 2: reroll 4 times on 2-3 at level 4 for Seraphine, then rebuild to 50 gold.",
          "Stage 3: level to 6 on 3-2 and slow roll for Karthus 3 and Annie 3.",
          "Stage 4: level to 7, then 8 when the two-costs are done; add Yorick and Zac.",
          "Stage 5+: leave Zac without items until the three-stars are finished. He is a frontline cap, not a roll target.",
        ],
        [seraphine_unlock, zac_unlock],
        [
          "Annie + Gragas + Olaf in front of Karthus. Needs many early Karthus or Annie copies.",
        ],
        [
          "Items never move: AP set on Karthus, tank set on Annie, second AP set on Seraphine.",
          "Arcanist emblem goes on Seraphine.",
        ],
        [
          "Two full AP sets are required; do not start the line with AD components.",
        ],
      ),
    ),
    // ---- Researched from ladder data ----
    comp(
      "renegade-qiyana",
      "Renegade Qiyana",
      TierA,
      SlowRoll6,
      "Renegade",
      "Qiyana",
      [
        #("Renegade", 4),
        #("TrueDamage", 3),
        #("Bodyguard", 2),
        #("Classical", 2),
        #("Illbeats", 2),
        #("Juggernaut", 2),
        #("Trickshot", 2),
      ],
      ["Qiyana", "Ekko", "Aurora"],
      [
        u("Qiyana", "ad_carry", 3, [
          "Deathblade",
          "GuardianAngel",
          "UnstableConcoction",
        ]),
        u("Ekko", "tank", 0, tank_visage),
        u("Samira", "ad_carry", 3, [
          "Deathblade",
          "LastWhisper",
          "SpearOfShojin",
        ]),
        u("Nasus", "", 3, []),
        plain("Kennen"),
        plain("Draven"),
        plain("Braum"),
        plain("Aurora"),
        plain("Pyke"),
      ],
      guide(
        SlowRoll6,
        "Slow roll at level 6 above 50 gold",
        ["Qiyana", "Katarina", "Kennen", "Draven"],
        "Katarina, then Qiyana",
        ["B.F. Sword", "Sparring Gloves", "Negatron Cloak"],
        [
          "Stage 2: play Qiyana with Katarina and Kennen. Put two items on Katarina; because she is Classical, that unlocks both Nasus and Samira.",
          "Stage 3: sell Katarina, move the items, level to 6 on 3-2 and slow roll for Qiyana 3, then Samira 3 and Nasus 3.",
          "Stage 4: level to 7 and 8; add Ekko, Braum and Aurora for 4 Renegade.",
          "Stage 5+: add Pyke at 9 if you banked 85 gold once.",
        ],
        [
          pyke_unlock,
          nasus_unlock,
          "Samira: equip 2 items on a Classical, Renegade or Trickshot champion.",
        ],
        [
          "Qiyana + Katarina + Kennen opener. Edge of Night on Qiyana is the key item.",
        ],
        [
          "Items never move from Qiyana. Tank items wait on Nasus and move to Ekko at level 7.",
          "Renegade emblem goes on Draven or Ekko.",
        ],
        [
          "Qiyana dives the back line; place her on the side opposite the enemy carry's bodyguards.",
        ],
      ),
    ),
    comp(
      "renegade-aurora",
      "Renegade Aurora",
      TierB,
      Fast9,
      "Renegade",
      "Aurora",
      [#("Renegade", 5), #("Juggernaut", 4), #("BeachPop", 3)],
      ["Aurora", "Graves", "Zac"],
      [
        u("Aurora", "ap_carry", 2, [
          "SpearOfShojin",
          "Morellonomicon",
          "RabadonsDeathcap",
        ]),
        u("Graves", "ad_carry", 2, [
          "UnstableConcoction",
          "SteraksGage",
          "PowerGauntlet",
        ]),
        u("Zac", "tank", 0, tank_visage),
        u("Pyke", "", 0, ["GuardianAngel"]),
        plain("Qiyana"),
        plain("Taric"),
        plain("Evelynn"),
        plain("Yorick"),
        plain("Vi"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Qiyana", "Taric", "Lillia", "Neeko"],
        "Qiyana (AD), then Evelynn (AP) once unlocked",
        ["Tear of the Goddess", "Needlessly Large Rod", "B.F. Sword"],
        [
          "Stage 2: Qiyana holds AD behind Taric. Play Lillia and Neeko with her so 3 unique K/DA or Renegade units unlock Evelynn.",
          "Stage 3: collect Juggernaut and Beach Pop units and field 5 for Zac.",
          "Stage 4: roll at 8 for Aurora 2, Graves 2 and Zac.",
          "Stage 5+: go 9 for Vi and Pyke.",
        ],
        [evelynn_unlock, zac_unlock, pyke_unlock],
        [
          "Qiyana + Lillia + Neeko + Taric unlock Evelynn without griefing the frontline.",
        ],
        [
          "AP: Evelynn -> Aurora. AD bruiser: Qiyana -> Graves. Tank: Taric -> Zac.",
          "Renegade emblem goes on Zac or Yorick.",
        ],
        [
          "Aurora needs mana first. Without Shojin or Blue Buff, play Graves as the main carry.",
        ],
      ),
    ),
    comp(
      "prodigy-malzahar",
      "Prodigy Malzahar",
      TierA,
      SlowRoll7,
      "Prodigy",
      "Malzahar",
      [#("Prodigy", 5), #("Juggernaut", 2)],
      ["Malzahar", "Amumu", "Ekko"],
      [
        u("Malzahar", "ap_carry", 3, [
          "JeweledGauntlet",
          "PowerGauntlet",
          "HextechGunblade",
        ]),
        u("Amumu", "tank", 3, [
          "GargoyleStoneplate",
          "Redemption",
          "WarmogsArmor",
        ]),
        u("Alune", "ap_carry", 0, [
          "SpearOfShojin",
          "Morellonomicon",
          "StatikkShiv",
        ]),
        u("Ekko", "", 3, []),
        plain("Neeko"),
        plain("Lux"),
        plain("Braum"),
        plain("Pyke"),
      ],
      guide(
        SlowRoll7,
        "Slow roll at level 7 above 50 gold",
        ["Neeko", "Lux", "Malzahar", "Braum"],
        "Lux until Malzahar, then Malzahar",
        ap_components,
        [
          "Stage 2: Neeko and Lux give 2 Prodigy early. Put AP items on Lux.",
          "Stage 3: level to 6 on 3-2 and 7 on 3-5 while keeping 50 gold. Four Prodigy units unlock Alune.",
          "Stage 4: slow roll at 7 for Malzahar 3, Amumu 3 and Ekko 3.",
          "Stage 5+: level to 8 for Alune with the second AP set, then Pyke.",
        ],
        [alune_unlock, pyke_unlock],
        ["Neeko + Lux + Braum with any Juggernaut."],
        [
          "AP: Lux -> Malzahar. Tank: Braum -> Amumu.",
          "A Prodigy emblem on Amumu is his best third item.",
        ],
        [
          "Malzahar's damage is over time, so healing and crit matter more than raw AP.",
        ],
      ),
    ),
    comp(
      "gu-feng-xayah",
      "Gu Feng Xayah",
      TierB,
      Fast9,
      "GuFeng",
      "Xayah",
      [
        #("GuFeng", 4),
        #("Manager", 3),
        #("Bodyguard", 2),
        #("Hitmaker", 2),
        #("Prodigy", 2),
      ],
      ["Xayah", "Wukong", "LeeSin"],
      [
        u("Xayah", "ad_carry", 2, ad_caster),
        u("Wukong", "tank", 2, [
          "GargoyleStoneplate",
          "Redemption",
          "WarmogsArmor",
        ]),
        u("LeeSin", "ad_carry", 0, [
          "GuardianAngel",
          "SteraksGage",
          "Bloodthirster",
        ]),
        u("Janna", "util", 0, ["SpearOfShojin", "Morellonomicon", "StatikkShiv"]),
        plain("Leona"),
        plain("Alune"),
        plain("KSante"),
        plain("MissFortune"),
        plain("DrMundo"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["KSante", "Sett", "Lucian", "Malzahar"],
        "Any AD caster: Lucian, Ezreal or Samira",
        ad_caster_components,
        [
          "Stage 2: play a Heartsteel + Bodyguard opener and econ. The Gu Feng units are all 4- and 5-costs.",
          "Stage 3: level to 7 on 3-5. Four Heartsteel or Prodigy units unlock Alune as a bridge.",
          "Stage 4: roll at 8 for Xayah 2. Once she is on board, her damage quest unlocks Wukong and interest/player-damage quests unlock Janna and Lee Sin.",
          "Stage 5+: go 9 for Lee Sin, Janna and Miss Fortune after Xayah has had rounds to progress those quests.",
        ],
        [
          alune_unlock,
          "Wukong: allies deal 25,000 damage while fielding Xayah.",
          "Janna: earn 25 gold of interest while fielding Xayah.",
          "Lee Sin: deal 40 player damage while fielding Xayah.",
        ],
        ["K'Sante + Sett in front with an AD caster holding Xayah's items."],
        [
          "AD: Lucian or Ezreal -> Xayah. Tank: K'Sante -> Wukong.",
          "Leftover melee items go on Lee Sin.",
        ],
        [
          "High win rate, low top-4 rate: this line needs level 9. Do not roll deep at 8.",
        ],
      ),
    ),
    comp(
      "true-damage-senna",
      "True Damage Senna",
      TierC,
      Fast8,
      "TrueDamage",
      "Senna",
      [
        #("TrueDamage", 5),
        #("Bodyguard", 2),
        #("Juggernaut", 2),
        #("Hitmaker", 2),
        #("Manager", 2),
      ],
      ["Senna", "Ekko", "Yasuo"],
      [
        u("Senna", "ad_carry", 3, ad_caster),
        u("Ekko", "tank", 2, tank_visage),
        u("Yasuo", "ad_carry", 2, [
          "Bloodthirster",
          "SteraksGage",
          "TitansResolve",
        ]),
        u("AkaliTD", "", 0, [
          "GuardianAngel",
          "UnstableConcoction",
          "JeweledGauntlet",
        ]),
        plain("Kennen"),
        plain("Braum"),
        plain("Leona"),
        plain("DrMundo"),
        plain("MissFortune"),
      ],
      guide(
        Fast8,
        "Level 7 on 3-5, 8 on 4-2",
        ["Kennen", "Senna", "Ekko", "Braum"],
        "Senna from her first copy",
        ad_caster_components,
        [
          "Stage 2: Kennen in front, AD items on any back-line unit until you find Senna.",
          "Stage 3: level to 7 and collect Senna and Ekko copies without rolling below 30 gold.",
          "Stage 4: roll at 8 for Yasuo 2, Senna 3 and Ekko 2.",
          "Stage 5+: True Damage Akali unlocks from 320 Bling. Go 9 for Dr. Mundo and Miss Fortune.",
        ],
        [
          "True Damage Akali: earn 320 True Damage Bling before K/DA Akali is unlocked.",
          "Yasuo: at level 7, field 6 unique star levels of True Damage or Slayer champions.",
        ],
        [
          "Kennen + Ekko + Senna. A True Damage emblem makes 5 reachable before Akali.",
        ],
        [
          "Senna keeps her items all game. Tank: Kennen -> Ekko.",
          "True Damage emblem goes on Leona or Braum.",
        ],
        [
          "Low top-4 rate on ladder. Play it when Senna copies come early and nobody else holds them.",
        ],
      ),
    ),
    comp(
      "illbeats-yuumi",
      "Illbeats Yuumi",
      TierC,
      Fast9,
      "Illbeats",
      "Yuumi",
      [
        #("Illbeats", 3),
        #("Jazz", 3),
        #("Frontman", 2),
        #("Encore", 2),
        #("Juggernaut", 2),
        #("Manager", 2),
      ],
      ["Yuumi", "Illaoi", "Yorick"],
      [
        u("Yuumi", "ap_carry", 2, [
          "SpearOfShojin",
          "JeweledGauntlet",
          "PowerGauntlet",
        ]),
        u("Illaoi", "tank", 3, [
          "GargoyleStoneplate",
          "Redemption",
          "WarmogsArmor",
        ]),
        u("TwistedFate", "ap_carry", 0, [
          "GuinsoosRageblade",
          "JeweledGauntlet",
          "RabadonsDeathcap",
        ]),
        u("Yorick", "", 2, []),
        plain("Leona"),
        plain("Bard"),
        plain("Galio"),
        plain("Braum"),
        plain("DrMundo"),
        plain("Lucian"),
      ],
      guide(
        Fast9,
        "Level 8 on 4-2, 9 on 5-2",
        ["Illaoi", "Lucian", "Sett", "Bard"],
        "Ziggs or any Arcanist",
        ap_components,
        [
          "Stage 2: Illaoi with Sett in front, Lucian and Bard behind for 2 Jazz.",
          "Stage 3: level to 7 on 3-5; keep Illaoi copies, she is a cheap three-star tank.",
          "Stage 4: roll at 8 for Yuumi 2 and Yorick 2.",
          "Stage 5+: go 9 for Twisted Fate and Dr. Mundo, 10 if the lobby allows.",
        ],
        [galio_unlock],
        ["Illaoi + Sett + Lucian + Bard."],
        [
          "AP: Ziggs -> Yuumi. Tank: Illaoi keeps her items.",
          "Illbeats emblem goes on Yorick or Leona.",
        ],
        [
          "Small ladder sample and a below-average placement. Treat it as a pivot when Yuumi copies are free.",
        ],
      ),
    ),
    comp(
      "juggernaut-ashe",
      "Juggernaut Ashe",
      TierA,
      SlowRoll6,
      "Juggernaut",
      "Ashe",
      [
        #("Juggernaut", 4),
        #("BeachPop", 3),
        #("Arcanist", 2),
        #("Choreographer", 2),
        #("Hyperpop", 2),
        #("Swiftstriker", 2),
      ],
      ["Ashe", "Annie", "Lulu"],
      [
        u("Ashe", "ad_carry", 3, ad_crit),
        u("Annie", "tank", 3, tank_items),
        u("Lulu", "ap_carry", 3, [
          "ArchangelsStaff",
          "BlueBuff",
          "SpearOfShojin",
        ]),
        plain("Ziggs"),
        plain("Taric"),
        plain("Syndra"),
        plain("Zac"),
        plain("Yorick"),
      ],
      guide(
        SlowRoll6,
        "Slow roll at level 6 above 50 gold",
        ["Ziggs", "Taric", "Annie", "Renekton"],
        "Any Beach Pop unit, then Ashe",
        ad_components,
        [
          "Stage 2: put two items on any Beach Pop champion to unlock Ashe, then move AD items onto her copies.",
          "Stage 3: slow roll at level 6 for Ashe 3 and Annie 3. Hyperpop casts unlock Lulu along the way.",
          "Stage 4: finish Ashe 3 before leveling. At level 7, field 5 unique Beach Pop or Juggernaut champions for Zac.",
          "Stage 5+: level to 8 for Yorick and a second Zac copy.",
        ],
        [
          ashe_unlock,
          zac_unlock,
          "Lulu: Hyperpop champions cast 10 times with the trait active.",
          syndra_unlock,
        ],
        [
          "Ziggs + Taric + Annie + Renekton: Beach Pop, Juggernaut and Hyperpop are all online.",
        ],
        [
          "AD: any Beach Pop holder -> Ashe. AP: Ziggs -> Lulu. Tank items stay on Annie.",
          "Juggernaut emblem goes on Taric.",
        ],
        [
          "Ashe is available as soon as her two-item Beach Pop quest is done; do not wait for Zac to roll for her.",
        ],
      ),
    ),
  ]
}
