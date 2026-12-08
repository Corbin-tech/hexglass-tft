import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string

pub type AugmentTierEntry {
  AugmentTierEntry(
    augment_id: String,
    name: String,
    rarity: String,
    curated_tier: String,
    stage_hint: String,
    note: String,
  )
}

fn aug(
  id: String,
  name: String,
  rarity: String,
  tier: String,
  stage: String,
  note: String,
) -> AugmentTierEntry {
  AugmentTierEntry(id, name, rarity, tier, stage, note)
}

/// Curated Set 19 (Prismatic Tour) augment catalog (54 augments) across
/// Silver, Gold, and Prismatic tiers. Names and mechanics are aligned to patch
/// 19.1; tiers remain editorial launch calls until personal/group ledger data
/// re-ranks them. Kept strictly separate from global scraped augment stats for
/// Riot TOS compliance.
pub fn set19_curated_tiers() -> List(AugmentTierEntry) {
  [
    // --- PRISMATIC ---
    aug(
      "tft19_augment_cursedcrown",
      "Cursed Crown",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "+2 team size, but double player damage on losses; strong only when HP/econ can absorb one bad fight.",
    ),
    aug(
      "tft19_augment_prismaticticket",
      "Prismatic Ticket",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "45% chance to refund each shop reroll; premium for Level 5/6/7 reroll lines and any 3-star cap.",
    ),
    aug(
      "tft19_augment_levelup",
      "Level Up!",
      "prismatic",
      "S",
      "2-1",
      "Buying XP grants 2 bonus XP plus 10 now; the cleanest Fast 8/9/10 tempo augment.",
    ),
    aug(
      "tft19_augment_hedgefund",
      "Hedge Fund",
      "prismatic",
      "S",
      "2-1",
      "Gain 22 gold and raise max interest to 10; premium economy for Fast 9 and Level 10 caps.",
    ),
    aug(
      "tft19_augment_livingforge",
      "Living Forge",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "Artifact anvil now and every 10 player combats; enables Lich Bane Ahri, Manazane Teemo, Fishbones Jinx, and RFC Smeech.",
    ),
    aug(
      "tft19_augment_radiantrelics",
      "Radiant Relics",
      "prismatic",
      "A",
      "3-2 / 4-2",
      "Choose 1 of 5 Radiant items plus a Magnetic Remover; best when your carry already has two correct items.",
    ),
    aug(
      "tft19_augment_shoppingspree",
      "Shopping Spree",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "Leveling grants level+1 shop refreshes and 7 gold; converts tempo into upgrades for Fast 8/9 and Sona caps.",
    ),
    aug(
      "tft19_augment_birthdaypresent",
      "Birthday Present",
      "prismatic",
      "S",
      "2-1",
      "Each level grants a 2-star champion of cost level-4 plus gold; enormous board tempo when you level aggressively.",
    ),
    aug(
      "tft19_augment_kdacrown",
      "K/DA Crown",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "Gain a K/DA Emblem, Needlessly Large Rod, and Neeko; accelerates 5/7/10 K/DA star-level boards.",
    ),
    aug(
      "tft19_augment_heartsteelcrown",
      "Heartsteel Crown",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "Gain a Heartsteel Emblem, Steadfast Heart, and K'Sante; accelerates 5/7 Heartsteel without inventing a cashout.",
    ),
    aug(
      "tft19_augment_truedamagecrown",
      "True Damage Crown",
      "prismatic",
      "B",
      "2-1 / 3-2",
      "Gain a True Damage Emblem, Infinity Edge, and Senna; useful when already oriented toward TD/Qiyana.",
    ),
    aug(
      "tft19_augment_pentakillcrown",
      "Pentakill Crown",
      "prismatic",
      "B",
      "2-1 / 3-2",
      "Gain a Pentakill Emblem, Recurve Bow, and Gnar; accelerates Pentakill breakpoints and Mordekaiser star-level progress.",
    ),
    aug(
      "tft19_augment_jazzcrown",
      "Jazz Crown",
      "prismatic",
      "B",
      "2-1 / 3-2",
      "Gain a Jazz Emblem, Spirit Visage, and Galio; one extra non-unique trait helps Smeech unlock boards.",
    ),
    aug(
      "tft19_augment_ionicsparkcrown",
      "Ionic Spark Crown",
      "prismatic",
      "B",
      "2-1 / 3-2",
      "Gain an Ionic Spark Emblem, Negatron Cloak, and Elise; accelerates 7/10 Ionic Spark and Gwen unlock boards.",
    ),
    aug(
      "tft19_augment_jeweledlotusii",
      "Jeweled Lotus II",
      "prismatic",
      "A",
      "3-2 / 4-2",
      "25% crit chance, 10% crit damage, and Precision; lets AP carries skip Jeweled Gauntlet for a third scaling item.",
    ),
    aug(
      "tft19_augment_luckygloves",
      "Lucky Gloves",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "Thief's Gloves roll ideal items and you gain two Sparring Gloves; strong on secondary carries and 3-star reroll boards.",
    ),
    aug(
      "tft19_augment_thegoldenegg",
      "The Golden Egg",
      "prismatic",
      "B",
      "2-1",
      "A huge loot egg after 11 rounds, accelerated by wins; high-roll economy when your opener is already strong.",
    ),
    aug(
      "tft19_augment_buriedtreasuresiii",
      "Buried Treasures III",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "One random component now and at the start of the next 6 rounds; reliable item volume for multi-carry boards.",
    ),
    // --- GOLD ---
    aug(
      "tft19_augment_portableforge",
      "Portable Forge",
      "gold",
      "S",
      "2-1 / 3-2 / 4-2",
      "Choose 1 of 4 Artifacts; the correct artifact pairing is a comp-defining spike, not a generic stat stick.",
    ),
    aug(
      "tft19_augment_clearmind",
      "Clear Mind",
      "gold",
      "S",
      "2-1",
      "Gain 3 XP after player combats with an empty bench; best Stage 2 economy opener when your units are already upgraded.",
    ),
    aug(
      "tft19_augment_clutteredmind",
      "Cluttered Mind",
      "gold",
      "S",
      "2-1",
      "Gain four 1-costs, then 3 XP after combats while your bench is full; flexible pair-holding and fast leveling.",
    ),
    aug(
      "tft19_augment_patientstudy",
      "Patient Study",
      "gold",
      "S",
      "2-1",
      "Gain 2 XP after wins or 3 XP after losses; premium passive leveling for Fast 8/9.",
    ),
    aug(
      "tft19_augment_cyberneticuplink",
      "Cybernetic Uplink",
      "gold",
      "A",
      "2-1 / 3-2",
      "Itemized champions gain 100 HP and 2 mana regen, plus a Tear; best on multi-item AP boards.",
    ),
    aug(
      "tft19_augment_pandorasitemsii",
      "Pandora's Items II",
      "gold",
      "S",
      "2-1 / 3-2",
      "Bench items randomize each round; gain two components and gold. Highest consistency for exact carry BiS.",
    ),
    aug(
      "tft19_augment_starpower",
      "Star Power",
      "gold",
      "S",
      "2-1 / 3-2",
      "2-starring K/DA champions grants free K/DA copies, starting with Lillia and Neeko; core vertical/reroll engine.",
    ),
    aug(
      "tft19_augment_rerollexe",
      "reroll.exe",
      "gold",
      "S",
      "2-1",
      "Gain a 2-star Ziggs plus stage refreshes scaling with Hyperpop Hype; immediate Hyperpop reroll direction.",
    ),
    aug(
      "tft19_augment_healingorbsii",
      "Healing Orbs II",
      "gold",
      "A",
      "2-1 / 3-2 / 4-2",
      "Nearby allies heal 575 when enemies die; strong with durable frontlines and repeated takedowns.",
    ),
    aug(
      "tft19_augment_jeweledlotus",
      "Jeweled Lotus",
      "gold",
      "A",
      "2-1 / 3-2 / 4-2",
      "15% crit chance and Precision; flexible spell-crit support for AP boards.",
    ),
    aug(
      "tft19_augment_knowyourenemy",
      "Know Your Enemy",
      "gold",
      "A",
      "3-2 / 4-2",
      "Scout your next opponent and gain damage amp, increased in shared-trait mirrors; strongest in contested metas.",
    ),
    aug(
      "tft19_augment_celestialblessingii",
      "Celestial Blessing II",
      "gold",
      "A",
      "3-2 / 4-2",
      "18% omnivamp and overheal shielding; best on sustained fighters and casters rather than burst-only boards.",
    ),
    aug(
      "tft19_augment_salvagebin",
      "Salvage Bin",
      "gold",
      "A",
      "2-1 / 3-2",
      "Completed items break into components when sold; preserves holder chains and enables aggressive early slams.",
    ),
    aug(
      "tft19_augment_slammin",
      "Slammin'",
      "gold",
      "A",
      "2-1",
      "Gain gold, then 2 XP after combats when your item bench is empty; rewards correct immediate slamming.",
    ),
    aug(
      "tft19_augment_heroicgrabbag",
      "Heroic Grab Bag",
      "gold",
      "A",
      "2-1 / 3-2",
      "Two Lesser Champion Duplicators plus gold; excellent for 2-star 4-costs and 3-star reroll carries.",
    ),
    aug(
      "tft19_augment_aimhigh",
      "Aim High",
      "gold",
      "A",
      "3-2 / 4-2",
      "Your first two purchases of unique unlockable 5-costs grant recommended items; premium legendary cap support.",
    ),
    aug(
      "tft19_augment_calculatedloss",
      "Calculated Loss",
      "gold",
      "B",
      "2-1",
      "Losses grant 2 gold and a free reroll; useful for controlled lose-streak openers, not a reason to grief HP.",
    ),
    aug(
      "tft19_augment_ascension",
      "Ascension",
      "gold",
      "A",
      "3-2 / 4-2",
      "After 12 seconds your team gains 35% damage amp; strongest with frontlines that reliably extend fights.",
    ),
    aug(
      "tft19_augment_lifeguardonduty",
      "Lifeguard on Duty",
      "gold",
      "B",
      "2-1",
      "Hero augment: strongest Renekton becomes an Attack Fighter who dives in when allies are endangered.",
    ),
    aug(
      "tft19_augment_tibbersicantseethestage",
      "Tibbers! I Can't See the Stage",
      "gold",
      "B",
      "2-1",
      "Hero augment plus Tibbers unlock: strongest Annie becomes a Magic Caster riding your strongest Tibbers.",
    ),
    // --- SILVER ---
    aug(
      "tft19_augment_componentbuffet",
      "Component Buffet",
      "silver",
      "S",
      "2-1",
      "Components become 4-choice anvils plus one component; best generic item-consistency opener.",
    ),
    aug(
      "tft19_augment_pandorasitems",
      "Pandora's Items",
      "silver",
      "A",
      "2-1",
      "Bench items randomize each round and gain one component; guarantees long-term access to exact BiS.",
    ),
    aug(
      "tft19_augment_rollingfordays",
      "Rolling For Days",
      "silver",
      "S",
      "2-1 / 3-2",
      "Gain 10 free shop refreshes; efficient tempo for upgraded boards and reroll carries.",
    ),
    aug(
      "tft19_augment_itemgrabbag",
      "Item Grab Bag",
      "silver",
      "A",
      "2-1",
      "Gain one random completed item; immediate combat power when the result is playable.",
    ),
    aug(
      "tft19_augment_ironassets",
      "Iron Assets",
      "silver",
      "A",
      "2-1",
      "Gain a component anvil and 3 gold; flexible opener with economy attached.",
    ),
    aug(
      "tft19_augment_partialascension",
      "Partial Ascension",
      "silver",
      "A",
      "2-1 / 3-2 / 4-2",
      "After 12 seconds your team gains 20% damage amp; solid for long-fight frontline boards.",
    ),
    aug(
      "tft19_augment_onetwosthree",
      "One Twos Three",
      "silver",
      "A",
      "2-1",
      "Gain two 1-costs, two 2-costs, and one 3-cost; excellent early trait-web and pair density.",
    ),
    aug(
      "tft19_augment_goodforsomething",
      "Good For Something",
      "silver",
      "B",
      "2-1",
      "Unitemized champions have a 45% chance to drop gold on death; early econ but low later combat value.",
    ),
    aug(
      "tft19_augment_healingorbs",
      "Healing Orbs",
      "silver",
      "A",
      "2-1 / 3-2",
      "Nearby allies heal 250 when enemies die; efficient early sustain.",
    ),
    aug(
      "tft19_augment_celestialblessing",
      "Celestial Blessing",
      "silver",
      "A",
      "2-1 / 3-2",
      "12% omnivamp with overheal shielding; best on sustained carries.",
    ),
    aug(
      "tft19_augment_branchingout",
      "Branching Out",
      "silver",
      "B",
      "2-1 / 3-2",
      "Gain a random Emblem; high variance, but useful when it completes a vertical or adds a Smeech trait.",
    ),
    aug(
      "tft19_augment_bitemarks",
      "Bite Marks",
      "silver",
      "B",
      "2-1",
      "Hero augment: strongest Elise becomes a Magic Assassin who recasts her bite on low-HP enemies after kills.",
    ),
    aug(
      "tft19_augment_heselectric",
      "He's Electric",
      "silver",
      "B",
      "2-1",
      "Hero augment: strongest Kennen becomes a Magic Assassin whose kills permanently add true damage.",
    ),
    aug(
      "tft19_augment_dancinnprancin",
      "Dancin' n' Prancin'",
      "silver",
      "B",
      "2-1",
      "Hero augment: strongest Lillia becomes a mobile Magic Fighter dealing stacking damage over time.",
    ),
    aug(
      "tft19_augment_axecrescendo",
      "Axe Crescendo",
      "silver",
      "B",
      "2-1",
      "Hero augment: strongest Olaf becomes a ranged Attack Marksman whose single-target casts scale up.",
    ),
    aug(
      "tft19_augment_punchline",
      "Punch Line",
      "silver",
      "B",
      "2-1",
      "Hero augment: strongest Sett becomes an Attack Fighter whose punch can execute and knock enemies away.",
    ),
  ]
}

/// Default 3-card Set 19 sample offer used when previewing the popup manually.
pub fn default_sample_offers() -> List(String) {
  [
    "tft19_augment_cursedcrown",
    "tft19_augment_pandorasitems",
    "tft19_augment_healingorbsii",
  ]
}

/// Case-insensitive lookup by API name or display name. Exact names win before
/// prefix/substring matching so "Pandora's Items" does not resolve to its
/// Gold/Prismatic upgrades.
pub fn lookup_tier(id_or_name: String) -> Option(AugmentTierEntry) {
  let needle = string.lowercase(string.trim(id_or_name))
  case needle {
    "" -> None
    _ -> {
      let entries = set19_curated_tiers()
      case
        list.find(entries, fn(e) {
          string.lowercase(e.augment_id) == needle
          || string.lowercase(e.name) == needle
        })
      {
        Ok(found) -> Some(found)
        Error(_) ->
          case
            list.find(entries, fn(e) {
              string.contains(string.lowercase(e.name), needle)
            })
          {
            Ok(found) -> Some(found)
            Error(_) -> None
          }
      }
    }
  }
}
