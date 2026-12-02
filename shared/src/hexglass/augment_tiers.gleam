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

/// Comprehensive selectable Set 19 (Prismatic Tour) augment catalog (54 augments)
/// across Silver, Gold, and Prismatic tiers. Kept strictly separate from global
/// scraped augment stats for Riot TOS compliance; personal & group ledger stats
/// are overlaid dynamically at render time.
pub fn set19_curated_tiers() -> List(AugmentTierEntry) {
  [
    // --- PRISMATIC (18) ---
    aug(
      "tft19_augment_cursedcrown",
      "Cursed Crown",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "+2 team size; snowballs Fast 8/9 boards when ahead on HP.",
    ),
    aug(
      "tft19_augment_cyberneticuplinkiii",
      "Cybernetic Uplink III",
      "prismatic",
      "S",
      "3-2 / 4-2",
      "Teamwide mana/HP on itemized units; premier AP & K/DA cap.",
    ),
    aug(
      "tft19_augment_prismaticticket",
      "Prismatic Ticket",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "Free reroll cadence for Lvl 6 Ezreal & Lvl 7 reroll carries.",
    ),
    aug(
      "tft19_augment_levelup",
      "Level Up!",
      "prismatic",
      "S",
      "2-1",
      "Bonus XP on purchase; fastest path to Level 10 Producer Sona.",
    ),
    aug(
      "tft19_augment_hedgefund",
      "Hedge Fund",
      "prismatic",
      "S",
      "2-1",
      "Uncapped interest + gold injection for Fast 9/10 caps.",
    ),
    aug(
      "tft19_augment_livingforge",
      "Living Forge",
      "prismatic",
      "S",
      "2-1",
      "Recurring Ornn Artifacts; enables high-delta off-meta carries.",
    ),
    aug(
      "tft19_augment_jeweledlotusiii",
      "Jeweled Lotus III",
      "prismatic",
      "A",
      "3-2 / 4-2",
      "Teamwide spell crit + crit chance; frees JG slot on AP carries.",
    ),
    aug(
      "tft19_augment_luckygloves",
      "Lucky Gloves",
      "prismatic",
      "A",
      "2-1 / 3-2",
      "Thief's Gloves always roll ideal items; huge tempo on secondary carries.",
    ),
    aug(
      "tft19_augment_radiantrelics",
      "Radiant Relics",
      "prismatic",
      "S",
      "3-2 / 4-2",
      "Choose 1 of 5 Radiant items + Magnetic Remover for primary carry.",
    ),
    aug(
      "tft19_augment_goldenegg",
      "Golden Egg",
      "prismatic",
      "A",
      "4-2",
      "High-HP cashout egg; wins lobbies from win-streak spots.",
    ),
    aug(
      "tft19_augment_marchofprogress",
      "March of Progress",
      "prismatic",
      "A",
      "2-1",
      "Passive XP every round; roll all gold for 3-star 3-costs at Level 7.",
    ),
    aug(
      "tft19_augment_binaryairdrop",
      "Binary Airdrop",
      "prismatic",
      "A",
      "3-2 / 4-2",
      "Units with 2 items gain a bonus completed item at combat start.",
    ),
    aug(
      "tft19_augment_cyberneticbulkiii",
      "Cybernetic Bulk III",
      "prismatic",
      "A",
      "3-2 / 4-2",
      "Flat HP to itemized units; top frontline stabilizer.",
    ),
    aug(
      "tft19_augment_buriedtreasuresiii",
      "Buried Treasures III",
      "prismatic",
      "A",
      "2-1",
      "6 random item components over the next 6 rounds.",
    ),
    aug(
      "tft19_augment_spoilsofwarIII",
      "Spoils of War III",
      "prismatic",
      "A",
      "2-1",
      "High-roll loot orbs on enemy takedowns for win-streak boards.",
    ),
    aug(
      "tft19_augment_newrecruit",
      "New Recruit",
      "prismatic",
      "S",
      "3-2 / 4-2",
      "+1 max team size and Champion Duplicator.",
    ),
    aug(
      "tft19_augment_kdacrown",
      "K/DA Crown",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "Grants K/DA Emblem + Ahri; unlocks vertical 7/10 K/DA.",
    ),
    aug(
      "tft19_augment_heartsteelcrown",
      "Heartsteel Crown",
      "prismatic",
      "S",
      "2-1 / 3-2",
      "Grants Heartsteel Emblem + Ezreal; accelerates 5/7 Heartsteel cashouts.",
    ),
    // --- GOLD (20) ---
    aug(
      "tft19_augment_portableforge",
      "Portable Forge",
      "gold",
      "S",
      "2-1 / 3-2",
      "Opens high-delta Artifact lines (Zhonya's Yuumi, Fishbones Ezreal).",
    ),
    aug(
      "tft19_augment_collabencore",
      "Collab Encore",
      "gold",
      "S",
      "2-1 / 3-2",
      "Accelerates 0/20 Inspiration unlock for 7-cost Sona.",
    ),
    aug(
      "tft19_augment_healingorbsii",
      "Healing Orbs II",
      "gold",
      "A",
      "3-2 / 4-2",
      "Reliable frontline sustain across Melee & EDM comps.",
    ),
    aug(
      "tft19_augment_richgetricher",
      "Rich Get Richer",
      "gold",
      "A",
      "2-1",
      "70g interest cap; clean Fast 8/9 and 7-cost unlock tempo.",
    ),
    aug(
      "tft19_augment_tinytitans",
      "Tiny Titans",
      "gold",
      "B",
      "2-1 / 3-2",
      "Safety cushion for lose-streak economy lines.",
    ),
    aug(
      "tft19_augment_arcadeoverdrive",
      "Arcade Overdrive",
      "gold",
      "A",
      "2-1 / 3-2",
      "Trait-specific tempo spike for vertical Encore Ezreal/Yuumi.",
    ),
    aug(
      "tft19_augment_buriedtreasuresii",
      "Buried Treasures II",
      "gold",
      "A",
      "2-1",
      "3 item components over the next 3 rounds; smooth early slams.",
    ),
    aug(
      "tft19_augment_clearmind",
      "Clear Mind",
      "gold",
      "S",
      "2-1",
      "Bonus XP with empty bench; strongest Stage 2-3 econ opener.",
    ),
    aug(
      "tft19_augment_clutteredmind",
      "Cluttered Mind",
      "gold",
      "A",
      "2-1",
      "Bonus XP with full bench; great for flexible pair-holding.",
    ),
    aug(
      "tft19_augment_patientstudy",
      "Patient Study",
      "gold",
      "A",
      "2-1",
      "Extra XP on win/loss; accelerates Fast 8 and Fast 9.",
    ),
    aug(
      "tft19_augment_pumpingupii",
      "Pumping Up II",
      "gold",
      "A",
      "2-1 / 3-2",
      "Scaling attack speed every round; premier Guinsoo/Swiftstriker combat.",
    ),
    aug(
      "tft19_augment_jeweledlotusii",
      "Jeweled Lotus II",
      "gold",
      "A",
      "3-2 / 4-2",
      "Abilities can critically strike; strong on Ahri, Sona, and Ezreal.",
    ),
    aug(
      "tft19_augment_harmacistii",
      "Harmacist II",
      "gold",
      "A",
      "3-2 / 4-2",
      "Omnivamp + excess heal converts to true damage.",
    ),
    aug(
      "tft19_augment_knowyourenemy",
      "Know Your Enemy",
      "gold",
      "A",
      "3-2 / 4-2",
      "Damage amp that spikes against shared-trait mirror lobbies.",
    ),
    aug(
      "tft19_augment_idealism",
      "Idealism",
      "gold",
      "A",
      "2-1 / 3-2",
      "Grants Hand of Justice + bonus damage amp to HoJ holders.",
    ),
    aug(
      "tft19_augment_truedamagecrest",
      "True Damage Crest",
      "gold",
      "S",
      "2-1 / 3-2",
      "Grants True Damage Emblem + Senna; unlocks 5/6 True Damage.",
    ),
    aug(
      "tft19_augment_pentakillcrest",
      "Pentakill Crest",
      "gold",
      "A",
      "2-1 / 3-2",
      "Grants Pentakill Emblem + Viego; accelerates Mordekaiser unlock.",
    ),
    aug(
      "tft19_augment_jazzcrest",
      "Jazz Crest",
      "gold",
      "S",
      "2-1 / 3-2",
      "Grants Jazz Emblem + Bard; fuels 9-trait Smeech unlock boards.",
    ),
    aug(
      "tft19_augment_illbeatscrest",
      "Illbeats Crest",
      "gold",
      "A",
      "2-1 / 3-2",
      "Grants Illbeats Emblem + Draven; hits 3/4 Illbeats early.",
    ),
    aug(
      "tft19_augment_ionicsparkcrest",
      "Ionic Spark Crest",
      "gold",
      "A",
      "2-1 / 3-2",
      "Grants Ionic Spark Emblem + Lux; accelerates Gwen cheer unlock.",
    ),
    // --- SILVER (16) ---
    aug(
      "tft19_augment_pandorasitems",
      "Pandora's Items",
      "silver",
      "A",
      "2-1",
      "Guarantees BiS carry slams without bleeding HP on carousel.",
    ),
    aug(
      "tft19_augment_spoilsofwarI",
      "Spoils of War I",
      "silver",
      "A",
      "2-1",
      "25% loot chance on takedowns; great with strong Stage 2 openers.",
    ),
    aug(
      "tft19_augment_unifiedresistancei",
      "Unified Resistance I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Bonus Armor/MR when 3+ units share the same row.",
    ),
    aug(
      "tft19_augment_silverveil",
      "Silver Veil",
      "silver",
      "A",
      "3-2 / 4-2",
      "CC immunity + attack speed; protects backline carries from Thresh/Vi.",
    ),
    aug(
      "tft19_augment_bestfriendsi",
      "Best Friends I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Pairs of adjacent units gain Attack Speed and Armor.",
    ),
    aug(
      "tft19_augment_cyberneticbulki",
      "Cybernetic Bulk I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Solid flat HP floor for itemized frontline units.",
    ),
    aug(
      "tft19_augment_cyberneticuplinki",
      "Cybernetic Uplink I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Mana regen + HP for itemized units; strong in AP flex.",
    ),
    aug(
      "tft19_augment_healingorbsi",
      "Healing Orbs I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Early frontline sustain on enemy deaths.",
    ),
    aug(
      "tft19_augment_itemgrabbagi",
      "Item Grab Bag I",
      "silver",
      "A",
      "2-1 / 3-2",
      "1 completed item + Reforger for immediate tempo.",
    ),
    aug(
      "tft19_augment_componentbuffet",
      "Component Buffet",
      "silver",
      "S",
      "2-1",
      "Turns random components into Component Anvils for clean BiS.",
    ),
    aug(
      "tft19_augment_goodforgolds",
      "Good For Something I",
      "silver",
      "A",
      "2-1",
      "Unitemized units drop gold on death; funds early econ.",
    ),
    aug(
      "tft19_augment_ironassets",
      "Iron Assets",
      "silver",
      "B",
      "2-1",
      "Component Anvil + 4 gold; reliable flexible opener.",
    ),
    aug(
      "tft19_augment_ones_twos_three",
      "Ones, Twos, Three",
      "silver",
      "A",
      "2-1",
      "Instant 1g, 2g, and 3g units for early trait webs.",
    ),
    aug(
      "tft19_augment_partialascension",
      "Partial Ascension",
      "silver",
      "B",
      "3-2 / 4-2",
      "Damage amp after 15s of combat; excels with tanky frontlines.",
    ),
    aug(
      "tft19_augment_pumpingupi",
      "Pumping Up I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Scaling attack speed every round; solid for AD/Guinsoo boards.",
    ),
    aug(
      "tft19_augment_rollingfordaysi",
      "Rolling For Days I",
      "silver",
      "A",
      "2-1 / 3-2",
      "Free shop refreshes to hit 2-star stabilized boards or reroll carries.",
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

/// Case-insensitive lookup by API name or display name.
pub fn lookup_tier(id_or_name: String) -> Option(AugmentTierEntry) {
  let needle = string.lowercase(string.trim(id_or_name))
  case needle {
    "" -> None
    _ ->
      case
        list.find(set19_curated_tiers(), fn(e) {
          string.lowercase(e.augment_id) == needle
          || string.lowercase(e.name) == needle
          || string.contains(string.lowercase(e.name), needle)
        })
      {
        Ok(found) -> Some(found)
        Error(_) -> None
      }
  }
}
