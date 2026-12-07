import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hexglass/curated_comps
import hexglass/domain.{
  type CompArchetype, type CompGuide, CompGuide, Fast8, Fast9, Flex, SlowRoll5,
  SlowRoll6, SlowRoll7, Vertical,
}
import hexglass/set19_catalog
import hexglass/unit_intel

type GuideSpec {
  GuideSpec(
    archetype: CompArchetype,
    tempo_window: String,
    starting_board: List(String),
    item_holder: String,
    item_priority: List(String),
    tips: List(String),
    opener_tips: List(String),
    holder_chains: List(String),
    max_cap_tips: List(String),
    unlock_units: List(String),
  )
}

/// Resolves a structured Set 19 CompGuide (archetype, starting board, item
/// priority chain, stage-by-stage tips, Set 19 unlock callouts including
/// early-game unlockables, opener patterns, item-holder chains, and max-cap
/// Level 9/10 transition tables) for any comp.
pub fn guide_for_comp(comp_id: String) -> CompGuide {
  case curated_comps.find(comp_id) {
    Ok(comp) -> comp.guide
    Error(Nil) -> derived_guide(comp_id)
  }
}

fn derived_guide(comp_id: String) -> CompGuide {
  // Authored guides are written for one carry, so match the comp's carry
  // (the part after "::"). Cost-aware fallback guidance covers the rest of
  // the roster instead of flattening every line into the same fast-8 plan.
  let carry = case string.split_once(string.lowercase(comp_id), "::") {
    Ok(#(_, c)) -> c
    Error(_) -> string.lowercase(comp_id)
  }
  let #(base, extra_candidates) = case list.key_find(authored_specs(), carry) {
    Ok(spec) -> #(build_guide(comp_id, spec), spec.unlock_units)
    Error(_) -> {
      let extras = case unit_intel.analyze(carry) {
        Some(info) -> [info.name]
        None -> []
      }
      #(fallback_guide(comp_id, carry), extras)
    }
  }

  enrich_unlock_notes(base, extra_candidates)
}

fn build_guide(comp_id: String, spec: GuideSpec) -> CompGuide {
  CompGuide(
    comp_id:,
    archetype: spec.archetype,
    tempo_window: spec.tempo_window,
    starting_board: spec.starting_board,
    item_holder: spec.item_holder,
    item_priority: spec.item_priority,
    tips: spec.tips,
    unlock_notes: [],
    opener_tips: spec.opener_tips,
    holder_chains: spec.holder_chains,
    max_cap_tips: spec.max_cap_tips,
  )
}

fn fallback_guide(comp_id: String, carry: String) -> CompGuide {
  let #(carry_name, cost, role_label, carry_items, partners) = case
    unit_intel.analyze(carry)
  {
    Some(info) -> {
      let items = case info.best_item_combos {
        [#(_, bis), ..] -> bis
        [] -> []
      }
      #(info.name, info.cost, info.role_label, items, info.partner_units)
    }
    None -> #(carry_name_from_id(carry), 4, "AD CARRY", [], [])
  }
  let openers =
    partners
    |> list.filter(fn(u) { u.cost <= 3 && shop_unit(u.name) })
  let holder = case list.first(openers) {
    Ok(unit) -> unit.name
    Error(_) -> carry_name
  }
  let starting_board = case list.take(openers, 3) {
    [] -> [carry_name, "strongest 2-star frontliner", "flexible backliner"]
    units -> list.map(units, fn(u) { u.name })
  }
  let item_priority = case role_label {
    "AP CARRY" | "UTILITY" -> [
      "Tear of the Goddess", "Needlessly Large Rod", "Sparring Gloves",
      "Giant's Belt",
    ]
    "FRONTLINE" -> [
      "Giant's Belt", "Chain Vest", "Negatron Cloak", "Sparring Gloves",
    ]
    _ -> ["B.F. Sword", "Recurve Bow", "Sparring Gloves", "Negatron Cloak"]
  }
  let #(archetype, tempo_window, stage3_tip, stage4_tip) = case cost {
    1 -> #(
      SlowRoll5,
      "Slow roll @ 3-1 (Level 4/5)",
      "Stage 3: Stay at Level 5 and slow roll above 50g until the 1-cost core is 3*; only push levels after hitting.",
      "Stage 4: Level to 7 once the reroll is online, then add trait and utility units instead of rolling for expensive copies.",
    )
    2 -> #(
      SlowRoll6,
      "Slow roll @ 3-2 (Level 6)",
      "Stage 3: Hit Level 6 at 3-2 and slow roll above 50g for the 2-cost carry plus its paired frontline.",
      "Stage 4: Push levels after the 2-cost carry is 3*; do not donate your whole economy chasing low-impact supporting 3-stars.",
    )
    3 -> #(
      SlowRoll7,
      "Slow roll @ 4-1 (Level 7)",
      "Stage 3: Build economy on a strong item holder, then level to 7 around 3-5/4-1 for the 3-cost reroll window.",
      "Stage 4: Slow roll at Level 7 for the 3-cost carry 3* while keeping the upgraded frontline in the pool.",
    )
    5 | 7 -> #(
      Fast9,
      "Stabilize @ 4-2 (Level 8), cap @ Level 9/10",
      "Stage 3: Preserve HP and economy with the strongest inexpensive board; expensive capstones do not need early copies.",
      "Stage 4: Hit Level 8 at 4-2, stabilize around the supporting trait shell, then push 9 before hard-rolling for the capstone.",
    )
    _ -> #(
      Fast8,
      "Roll down @ 4-2 (Level 8)",
      "Stage 3: Preserve 50g interest behind the strongest upgraded opener; avoid rolling before the Level 8 window unless you are griefing HP.",
      "Stage 4: Roll at Level 8 on 4-2 for the 4-cost carry 2* and frontline 2*, then stop once the board is stable.",
    )
  }
  let item_line = case carry_items {
    [] -> "flexible best-in-slot items"
    items -> string.join(items, " / ")
  }

  CompGuide(
    comp_id:,
    archetype:,
    tempo_window:,
    starting_board:,
    item_holder: holder,
    item_priority:,
    tips: [
      "Stage 2: Play strongest board around "
        <> holder
        <> "; slam items that become "
        <> item_line
        <> " for "
        <> carry_name
        <> ".",
      stage3_tip,
      stage4_tip,
      "Stage 5+: Scout assassins, backline access, and the largest frontline every round; one hex of carry positioning is worth more than forcing a low-value trait.",
    ],
    unlock_notes: [],
    opener_tips: [
      "Best Opener: Upgrade inexpensive synergy units, use "
      <> holder
      <> " as the item holder, and only commit when components match "
      <> carry_name
      <> ".",
    ],
    holder_chains: [
      "Transfer Rule: "
      <> holder
      <> " holds early completed items; move them to "
      <> carry_name
      <> " when the real carry reaches 2*.",
    ],
    max_cap_tips: [
      "Level 9 Cap: Add a 2* 5-cost or unlockable capstone over a low-impact trait bot; Level 10 is reserved for 7-cost win conditions.",
    ],
  )
}

fn carry_name_from_id(carry: String) -> String {
  carry
  |> string.replace("tft19_", "")
  |> string.replace("_", " ")
}

fn shop_unit(name: String) -> Bool {
  case set19_catalog.lookup_unlock_condition(name) {
    Some(_) -> False
    None -> True
  }
}

fn authored_specs() -> List(#(String, GuideSpec)) {
  [
    #(
      "tft19_ahri",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Lillia", "Neeko", "Gragas", "Ekko"],
        item_holder: "Neeko",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "Sparring Gloves",
          "B.F. Sword",
        ],
        tips: [
          "Stage 2: Play K/DA or strongest AP opener and put Shojin/Jeweled Gauntlet components on Neeko; do not roll unless you are specifically unlocking Seraphine.",
          "Stage 3: Preserve 50g interest, hold Heartsteel pieces (Kayn/Sett/K'Sante), and only keep Jazz pieces when Lucian/Bard/Galio naturally upgrade.",
          "Stage 4: Roll at Level 8 on 4-2 for Ahri 2, Alune 2, and the Leona/Garen/K'Sante frontline; the proven shell is Heartsteel 3, Choreographer 3, and K/DA 4, not forced vertical K/DA.",
          "Stage 5+: Push 9 only after the 3/4-cost core is upgraded; cap with Smeech or a second AP carry if offered, but the baseline board is Yone/Garen/Leona/K'Sante/Viego/Ahri/Malzahar/Alune.",
        ],
        opener_tips: [
          "Best Opener: Lillia + Neeko + Gragas is the cleanest K/DA AP start; Ekko joins naturally and gives Prodigy/Juggernaut frontline value.",
        ],
        holder_chains: [
          "Transfer Rule: Neeko/Seraphine holds Spear of Shojin, Jeweled Gauntlet, and Striker's Flail until Ahri 2; Lillia/Gragas hands tank items to Garen or Leona.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Complete Ahri/Alune plus Leona/Garen/K'Sante/Yone/Viego/Malzahar before chasing luxury capstones; drop low-value K/DA bots before cutting frontline.",
        ],
        unlock_units: ["Seraphine", "Alune", "Smeech", "Akali (K/DA)"],
      ),
    ),
    #(
      "tft19_jhin",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Katarina", "Lucian", "Nasus", "K'Sante"],
        item_holder: "Lucian",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Recurve Bow", "Chain Vest",
        ],
        tips: [
          "Stage 2: Open Classical with Katarina/Lucian and itemize Lucian; put two items on Classical units as natural unlock progress for Nasus, Renata Glasc, and Samira.",
          "Stage 3: Keep every Classical copy and stack Captivate time for Thresh; do not roll unless the opener is collapsing.",
          "Stage 4: Roll at Level 8 on 4-2 for Jhin 2 + Thresh 2, then fight with exactly one champion in the first two rows when you are ready to unlock Vladimir.",
          "Stage 5+: Push 9 for Galio/Smeech and four Classical; Vladimir with AP leftovers is usually better than forcing a second AD carry.",
        ],
        opener_tips: [
          "Best Opener: Katarina/Lucian/Nasus gives Classical plus a real AD holder; K'Sante is the strongest early tank bridge into the level-8 shell.",
        ],
        holder_chains: [
          "Transfer Rule: Lucian or Samira holds Infinity Edge/Last Whisper/Deathblade until Jhin 2; Nasus or K'Sante passes tank items to Thresh.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Galio + Smeech is the premium cap because it adds frontline, Jazz, and a second threat without lowering Classical.",
        ],
        unlock_units: [
          "Nasus", "Renata Glasc", "Samira", "Thresh", "Vladimir", "Smeech",
        ],
      ),
    ),
    #(
      "tft19_smeech",
      GuideSpec(
        archetype: Fast9,
        tempo_window: "Stabilize @ 4-2 (Level 8), unlock @ Level 9",
        starting_board: ["Renekton", "Lucian", "Sett", "Ziggs"],
        item_holder: "Renekton",
        item_priority: [
          "B.F. Sword", "Giant's Belt", "Negatron Cloak", "Chain Vest",
        ],
        tips: [
          "Stage 2/3: Treat Smeech as a capstone, not a plan: play strongest multi-trait board, preserve HP, and collect cheap units that turn on extra non-unique traits.",
          "Stage 4: Stabilize at Level 8 with your real carry; count only active non-unique traits because solo-artist traits do not progress the quest.",
          "Level 9: Unlock Smeech when nine or more non-unique traits are active; once unlocked he stays available even if you later drop traits.",
          "Item Rule: Smeech is a melee diver with Sterak's Gage/Bloodthirster/Titan's Resolve, but he is often itemless behind your primary carry rather than a full three-item unit.",
        ],
        opener_tips: [
          "Best Opener: Any upgraded multi-trait board works; Lucian, Ziggs, Sett, and Renekton naturally touch several classes without committing your economy.",
        ],
        holder_chains: [
          "Transfer Rule: Renekton or another fighter holds Sterak's/Bloodthirster/Titan's components; only move them to Smeech if he is actually carrying rather than serving as the ninth-trait cap.",
        ],
        max_cap_tips: [
          "Level 9/10 Cap: Add Smeech after the main carry is stable. If unlocking him costs your frontline or delays Level 9 by a full stage, skip him.",
        ],
        unlock_units: ["Smeech", "Galio"],
      ),
    ),
    #(
      "tft19_sona",
      GuideSpec(
        archetype: Fast9,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 10",
        starting_board: [
          "game's Collab frontliner", "fast Collab attacker",
          "utility Collab unit", "strongest tank",
        ],
        item_holder: "fast Collab attacker",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "Negatron Cloak",
          "Sparring Gloves",
        ],
        tips: [
          "Pre-game: Collab is random every game. Scout which units have the trait before committing; the roster does not stay fixed between lobbies.",
          "Stage 2/3: Inspirations trigger after a Collab unit takes or deals 8 damage instances in a combat, so use the same units every round and include at least one durable frontliner.",
          "Stage 4: Stabilize at Level 8 with the random shell and keep feeding inspirations; 20 inspirations plus Level 10 are both required for Sona.",
          "Stage 5+: Build economy for Level 10 while preserving HP; Sona is a win condition, but dying at Level 9 with 20 inspirations is still a grief.",
        ],
        opener_tips: [
          "Best Opener: Play the exact Collab units offered this game, favoring fast attackers plus one durable unit that can reach 8 taken/dealt damage instances.",
        ],
        holder_chains: [
          "Transfer Rule: Stack attack speed/mana on the fastest Collab attacker first; Sona later wants Blue Buff/Adaptive Helm/Jeweled Gauntlet or strong AP leftovers.",
        ],
        max_cap_tips: [
          "Level 10 Cap: Sona plus Smeech/Rakan/Galio is the ceiling. At Level 9, use Smeech or a 5-cost support instead of rolling for Sona before she is unlocked.",
        ],
        unlock_units: ["Sona", "Smeech", "Rakan", "Galio"],
      ),
    ),
    #(
      "tft19_ziggs",
      GuideSpec(
        archetype: SlowRoll5,
        tempo_window: "Slow roll @ 3-1 (Level 4/5)",
        starting_board: ["Ziggs", "Kobuko", "Lulu", "Tristana"],
        item_holder: "Ziggs",
        item_priority: [
          "Recurve Bow", "Needlessly Large Rod", "Sparring Gloves",
          "Tear of the Goddess",
        ],
        tips: [
          "Stage 2: Itemize Ziggs immediately; a 2* Ziggs holding one item unlocks Kobuko and starts the Hyperpop engine.",
          "Stage 3: Roll at 3-1 on Level 4/5 for Ziggs 3 and Kobuko 3 while collecting Lulu/Tristana; do not level early and dilute the 1-cost pool.",
          "Stage 4: Push levels after Ziggs 3, then chase 900 Hyperpop Hype for Teemo instead of forcing vertical Hyperpop with weak stars.",
          "Combat Rule: Ziggs wants Guinsoo's Rageblade/Jeweled Gauntlet/Striker's Flail; Kobuko only needs enough tank items to buy repeated casts.",
        ],
        opener_tips: [
          "Best Opener: Ziggs with any Hyperpop or Arcanist pair; slam one completed item on him early because the Kobuko quest checks a 2* Ziggs holding one item.",
        ],
        holder_chains: [
          "Transfer Rule: Ziggs is the carry, not a holder. Teemo takes utility/AP leftovers late rather than stealing Ziggs' core three items.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Add Teemo after 900 Hype, then Arcanist/Frontman upgrades; Seraphine is a bonus unit generator, not a reason to grief your roll timing.",
        ],
        unlock_units: ["Kobuko", "Lulu", "Tristana", "Teemo", "Seraphine"],
      ),
    ),
    #(
      "tft19_teemo",
      GuideSpec(
        archetype: SlowRoll5,
        tempo_window: "Slow roll @ 3-1 (Level 4/5)",
        starting_board: ["Ziggs", "Kobuko", "Lulu", "Tristana"],
        item_holder: "Ziggs",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "Recurve Bow",
          "Sparring Gloves",
        ],
        tips: [
          "Stage 2/3: Teemo is the late reward for Hyperpop reroll; the early carry is still Ziggs 3 with Kobuko 3 tanking.",
          "Stage 3: Roll at Level 5 for the 1-cost core while Hyperpop casts generate Hype toward the 900-point Teemo quest.",
          "Stage 4+: Level after the core is online, unlock Teemo, and give him Blue Buff/Jeweled Gauntlet/Nashor's Tooth or AP leftovers.",
          "Positioning: Keep Teemo protected behind Kobuko/frontline; his value is repeated casts, not early tanking or corner greed.",
        ],
        opener_tips: [
          "Best Opener: Ziggs/Kobuko with Lulu as soon as she is unlocked; every Hyperpop cast is both board power and Teemo progress.",
        ],
        holder_chains: [
          "Transfer Rule: Ziggs keeps the primary attack/AP items. Teemo receives the second AP set, so do not strip a 3* Ziggs unless the game is already won.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Teemo plus five Hyperpop is strong only after Ziggs 3; otherwise prefer Arcanist and Frontman upgrades over trait count.",
        ],
        unlock_units: ["Kobuko", "Lulu", "Tristana", "Teemo"],
      ),
    ),
    #(
      "tft19_neeko",
      GuideSpec(
        archetype: SlowRoll5,
        tempo_window: "Slow roll @ 3-1 (Level 4/5)",
        starting_board: ["Lillia", "Neeko", "Gragas", "Seraphine"],
        item_holder: "Neeko",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "Sparring Gloves",
          "B.F. Sword",
        ],
        tips: [
          "Stage 2: If playing this line intentionally, roll four times before the Stage 2 carousel to unlock Seraphine, then stop rolling and rebuild economy.",
          "Stage 3: Slow roll at Level 5 for Neeko 3 and Lillia 3; K/DA counts total star levels, so each 3-star is worth more than adding another weak copy.",
          "Stage 4: Move to Level 6/7 for Gragas/Seraphine/Evelynn upgrades while pushing toward 15 K/DA star levels; K/DA Akali needs 12 unique K/DA star levels.",
          "Item Rule: Neeko wants Blue Buff/Nashor's Tooth/Striker's Flail; transfer or duplicate onto Evelynn 3 only when Evelynn is the real late carry.",
        ],
        opener_tips: [
          "Best Opener: Lillia + Neeko is the core; Seraphine joins after the four early refreshes and generates extra units as the game progresses.",
        ],
        holder_chains: [
          "Transfer Rule: Neeko usually keeps her items through the midgame. Move Blue Buff/Nashor/Striker's to Evelynn only once Evelynn 3 is realistic.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Add K/DA Akali after unlocking her or cap with Leona/Ekko frontline; chasing 21 K/DA star levels is a high-roll, not the default line.",
        ],
        unlock_units: ["Seraphine", "Evelynn", "Akali (K/DA)"],
      ),
    ),
    #(
      "tft19_evelynn",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2/4-1 (Level 6/7)",
        starting_board: ["Lillia", "Neeko", "Gragas", "Seraphine"],
        item_holder: "Neeko",
        item_priority: [
          "Needlessly Large Rod", "Sparring Gloves", "Tear of the Goddess",
          "B.F. Sword",
        ],
        tips: [
          "Stage 2/3: Build the K/DA reroll shell first; three unique K/DA or Renegade champions unlock Evelynn, so she is not available on turn one.",
          "Stage 3: Hit one-cost K/DA 3-stars at Level 5, then move to Level 6/7 and roll for Evelynn 3 without skipping frontline upgrades.",
          "Item Rule: Evelynn wants Jeweled Gauntlet/Hand of Justice/Spear of Shojin; Neeko can hold the same shell early because both are AP casters.",
          "Trait Rule: K/DA breakpoints count total star levels. Do not add a 1* K/DA bot over a strong frontliner merely because the trait icon is active.",
        ],
        opener_tips: [
          "Best Opener: Neeko carries AP items inside Lillia/Gragas K/DA while Renegade pieces are benched for the Evelynn quest.",
        ],
        holder_chains: [
          "Transfer Rule: Neeko/Seraphine holds Evelynn's AP items; move them when Evelynn 3 or a pair plus copies makes the reroll real.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: K/DA Akali is the ceiling once 12 unique K/DA star levels are reached; otherwise cap with Leona, Ekko, and K/DA star-level breakpoints.",
        ],
        unlock_units: ["Seraphine", "Evelynn", "Akali (K/DA)"],
      ),
    ),
    #(
      "tft19_renataglasc",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Renata Glasc", "Nasus", "Lillia", "Kennen"],
        item_holder: "Renata Glasc",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "B.F. Sword",
          "Recurve Bow",
        ],
        tips: [
          "Stage 2: Put two items on a Classical or Choreographer unit to unlock Renata; do not force her before the quest is complete.",
          "Stage 3: Level 6 at 3-2 and slow roll for Renata 3, Jax 2/3, and the Bodyguard shell; this comp is strongest when both sides of the board upgrade together.",
          "Item Rule: Renata's premium line is Archangel's Staff/Hextech Gunblade/Blue Buff; shorter fights do not justify awkward mixed damage items.",
          "Stage 4+: Push toward six Bodyguard after hitting Renata 3, and use Annie 2* with one item to unlock Tibbers as an extra wall.",
        ],
        opener_tips: [
          "Best Opener: Nasus/Classical opener with an early itemized Renata once unlocked; Lillia and Kennen bridge Bodyguard before the expensive units appear.",
        ],
        holder_chains: [
          "Transfer Rule: Renata is the AP carry. Jax receives fighter leftovers, while Nasus/Tibbers take the real tank items.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Complete six Bodyguard, then add a second carry or 5-cost utility; do not stay Level 6 so long that you miss the level cap.",
        ],
        unlock_units: ["Renata Glasc", "Nasus", "Tibbers"],
      ),
    ),
    #(
      "tft19_jax",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Jax", "Nasus", "Lillia", "Kennen"],
        item_holder: "Jax",
        item_priority: [
          "B.F. Sword", "Tear of the Goddess", "Recurve Bow", "Negatron Cloak",
        ],
        tips: [
          "Stage 2: Play Jax only with natural pairs and fighter components; he is a reroll carry, not a generic Bodyguard item soak.",
          "Stage 3: Level 6 at 3-2 and slow roll for Jax 3 plus Nasus/Lillia/Kennen frontline upgrades; Renata joins once her two-item Classical/Choreographer quest is done.",
          "Item Rule: Jax wants Bloodthirster/Spear of Shojin/Titan's Resolve; do not copy pure tank items onto him just because he is standing near the front.",
          "Stage 4+: After Jax 3, push levels for six Bodyguard and cap with Vi/Galio or a second carry rather than over-rolling support units.",
        ],
        opener_tips: [
          "Best Opener: Jax + Nasus/Lillia/Kennen gives early Bodyguard while preserving the exact units you want to 3-star.",
        ],
        holder_chains: [
          "Transfer Rule: Jax is the fighter carry from the start. Renata holds AP items later; tank items belong on Nasus, Tibbers, or Vi.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Vi plus six Bodyguard is the clean cap. Galio is excellent when Jazz/other active traits are already online.",
        ],
        unlock_units: ["Renata Glasc", "Nasus", "Tibbers", "Galio"],
      ),
    ),
    #(
      "tft19_renekton",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Renekton", "Taric", "Zoe", "Ashe"],
        item_holder: "Renekton",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Giant's Belt", "Recurve Bow",
        ],
        tips: [
          "Stage 2: Play Renekton only from natural pairs and AD/fighter components; put two items on a Beach Pop unit to unlock Ashe.",
          "Stage 3: Level 6 at 3-2 and slow roll for Renekton 3 plus Ashe/Taric upgrades; do not roll at Level 5 for a 2-cost carry.",
          "Item Rule: Renekton wants Infinity Edge/Hand of Justice/Bloodthirster. He is a drain-tank fighter, so pure tank items are usually a bait.",
          "Stage 4+: Push levels after hitting, then unlock Zac with five unique Beach Pop or Juggernaut champions and finish around Galio/Vi-style frontline caps.",
        ],
        opener_tips: [
          "Best Opener: Renekton/Taric/Zoe activates Beach Pop and Juggernaut without spending gold on units outside the reroll pool.",
        ],
        holder_chains: [
          "Transfer Rule: Renekton keeps fighter items; Ashe takes AD leftovers, while Taric/Zac hold real tank items.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Zac plus high-cost Frontman/Juggernaut upgrades is the cap. Seven Beach Pop is a high-roll, not the default target.",
        ],
        unlock_units: ["Ashe", "Zac", "Galio"],
      ),
    ),
    #(
      "tft19_ashe",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Ashe", "Taric", "Zoe", "Renekton"],
        item_holder: "Ashe",
        item_priority: [
          "B.F. Sword", "Recurve Bow", "Sparring Gloves", "Tear of the Goddess",
        ],
        tips: [
          "Stage 2: Ashe must be unlocked first by putting two items on a Beach Pop champion; use Zoe/Renekton as the early holder if needed.",
          "Stage 3: Level 6 at 3-2 and slow roll for Ashe 3, Renekton 3, and Taric 3 while keeping 50g whenever possible.",
          "Item Rule: Ashe wants Deathblade/Hand of Justice/Infinity Edge; Swiftstriker makes attack speed useful, but raw AD and crit are cleaner.",
          "Stage 4+: Push levels after hitting and use Beach Pop hexes deliberately: one champion of each cost on those hexes is the Taliyah quest.",
        ],
        opener_tips: [
          "Best Opener: Taric/Zoe/Renekton starts Beach Pop before Ashe is unlocked, then transfers the two-item quest progress into Ashe's reroll line.",
        ],
        holder_chains: [
          "Transfer Rule: Renekton or Zoe can hold components pre-unlock; Ashe becomes the primary AD carry once available and paired.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Add Zac, Taliyah, or seven Beach Pop only after Ashe 3; before that, vertical trait count is weaker than completing the reroll.",
        ],
        unlock_units: ["Ashe", "Zac", "Taliyah"],
      ),
    ),
    #(
      "tft19_taliyah",
      GuideSpec(
        archetype: Vertical,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 9",
        starting_board: ["Taric", "Zoe", "Renekton", "Ashe"],
        item_holder: "Zoe",
        item_priority: [
          "Tear of the Goddess", "Needlessly Large Rod", "Sparring Gloves",
          "Giant's Belt",
        ],
        tips: [
          "Stage 2/3: Play Beach Pop early and place units on the Beach hexes; unlocking Taliyah requires one champion of each cost standing on those hexes.",
          "Stage 4: Stabilize at Level 8 with Zac/frontline and a real AP holder; Taliyah is the vertical cap, not the reason to skip board strength.",
          "Item Rule: Taliyah wants Spear of Shojin/Jeweled Gauntlet/Striker's Flail; use Zoe or Syndra as the early AP holder.",
          "Level 9: Seven Beach Pop is strong when Zac/Ashe/Renekton are upgraded; otherwise cut low-value Beach bots for Frontman/Juggernaut.",
        ],
        opener_tips: [
          "Best Opener: Taric/Zoe/Renekton gives cheap Beach Pop and Juggernaut while tracking units of different costs for the eventual Taliyah positioning quest.",
        ],
        holder_chains: [
          "Transfer Rule: Zoe or Syndra holds Shojin/JG/Striker's until Taliyah; Renekton takes AD leftovers and Zac takes tank items.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Taliyah plus seven Beach Pop is the ceiling when the reroll units are upgraded; otherwise cap with 5-cost utility and a stronger frontline.",
        ],
        unlock_units: ["Ashe", "Zac", "Taliyah"],
      ),
    ),
    #(
      "tft19_vayne",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Varus", "Gnar", "Camille", "Olaf"],
        item_holder: "Varus",
        item_priority: [
          "Recurve Bow", "B.F. Sword", "Sparring Gloves", "Chain Vest",
        ],
        tips: [
          "Stage 2/3: Play Rock/Trickshot opener and stack star levels; Vayne unlocks at Level 7 from five unique star levels across those traits.",
          "Stage 4: Roll at Level 8 on 4-2 for Vayne 2 plus a four-Juggernaut or Rock frontline; Vayne is a scaling marksman, not a solo carry behind an empty front.",
          "Item Rule: Vayne wants Guinsoo's Rageblade/Kraken's Fury/Infinity Edge; transfer exact attack-speed items rather than generic AP caster pieces.",
          "Stage 5+: Cap with Pyke, Zac, or upgraded Rock units; do not force Trickshot count if it costs a second frontline row.",
        ],
        opener_tips: [
          "Best Opener: Varus/Gnar/Camille naturally builds Rock, Trickshot, and Slayer while holding every Vayne component cleanly.",
        ],
        holder_chains: [
          "Transfer Rule: Varus holds Guinsoo's/Kraken/IE until Vayne 2; Camille can hold fighter overflow but should not steal the marksman core.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Add Pyke or Zac over low-value Rock copies. Vayne 2 with a real frontline beats Vayne plus fragile trait bots.",
        ],
        unlock_units: ["Vayne", "Zac", "Pyke"],
      ),
    ),
    #(
      "tft19_jinx",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Yunara", "Annie", "Lux", "Lucian"],
        item_holder: "Yunara",
        item_priority: [
          "Recurve Bow", "B.F. Sword", "Sparring Gloves", "Needlessly Large Rod",
        ],
        tips: [
          "Stage 2/3: Open Ionic Spark with Yunara/Annie/Lux and put three items on an Ionic or Hitmaker unit at Level 7 to unlock Jinx.",
          "Stage 4: Roll at Level 8 on 4-2 for Jinx 2, a real frontline, and Lucian/Galio when playing the Jazz hybrid version.",
          "Item Rule: Jinx wants Guinsoo's Rageblade/Infinity Edge/Last Whisper; she is a conventional marksman despite Ionic Spark's AP-flavored splash.",
          "Stage 5+: Cap with Mel, Yuumi, Galio, or Smeech depending on the exact trait count; Ionic Spark fans progress Gwen but Gwen is not mandatory.",
        ],
        opener_tips: [
          "Best Opener: Yunara is the cleanest holder because she uses Jinx's exact attack-speed/AD package while starting Ionic Spark.",
        ],
        holder_chains: [
          "Transfer Rule: Yunara or Tristana holds Guinsoo's/IE/LW until Jinx unlocks and reaches 2*; Annie/Shyvana take tank items.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Add Smeech when the board naturally has nine non-unique traits; otherwise prioritize upgraded frontline and utility over forcing Gwen.",
        ],
        unlock_units: ["Jinx", "Gwen", "Smeech", "Galio"],
      ),
    ),
    #(
      "tft19_viego",
      GuideSpec(
        archetype: SlowRoll7,
        tempo_window: "Slow roll @ 4-1 (Level 7)",
        starting_board: ["Gnar", "Olaf", "Karthus", "Briar"],
        item_holder: "Briar",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Negatron Cloak", "Recurve Bow",
        ],
        tips: [
          "Stage 2/3: Open Pentakill/Slayer with fighter items on Briar or Camille; Viego is a 3-cost reroll, so preserve economy until Level 7.",
          "Stage 4: Slow roll at Level 7 for Viego 3 while collecting Pentakill/Slayer pairs; rolling at Level 6 is inefficient for this line.",
          "Item Rule: Viego wants Hand of Justice/Bloodthirster/Striker's Flail; healing and omnivamp matter because he fights inside the enemy board.",
          "Quest Rule: Six unique star levels across True Damage or Slayer unlock Yasuo, while nine Pentakill star levels unlock Mordekaiser.",
        ],
        opener_tips: [
          "Best Opener: Gnar/Olaf/Karthus starts Pentakill while Briar or Camille holds the fighter package.",
        ],
        holder_chains: [
          "Transfer Rule: Briar/Camille holds HoJ/BT/Striker's until Viego 2/3; tank items go to Amumu, Yorick, or your upgraded frontline.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Add Mordekaiser or Yasuo only after Viego 3; before that, expensive unlockables are worse than completing the reroll.",
        ],
        unlock_units: ["Yasuo", "Mordekaiser"],
      ),
    ),
    #(
      "tft19_qiyana",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Qiyana", "Kennen", "Gragas", "Evelynn"],
        item_holder: "Qiyana",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Negatron Cloak",
          "Tear of the Goddess",
        ],
        tips: [
          "Stage 2/3: Three unique K/DA or Renegade champions unlock Evelynn, so keep Gragas/Kennen/Qiyana pieces even before they all fit.",
          "Stage 3: Level 6 at 3-2 and slow roll for Qiyana 3 plus Evelynn upgrades; True Damage/Renegade rewards star quality more than wide boards.",
          "Item Rule: Qiyana wants Hand of Justice/Edge of Night/Deathblade because she dives; pure ranged crit items leave her too easy to burst.",
          "Stage 4+: Push levels after hitting and collect True Damage Bling for Akali (TD) or Slayer/True Damage star levels for Yasuo.",
        ],
        opener_tips: [
          "Best Opener: Qiyana/Kennen plus any K/DA or Renegade piece starts the quest web without sacrificing item synergy.",
        ],
        holder_chains: [
          "Transfer Rule: Qiyana keeps fighter/AD items. Evelynn receives AP leftovers; do not mix their item economies unless copies force the pivot.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: True Damage Akali or Yasuo is the high-end cap after their quests; otherwise add a real frontline and Renegade/K/DA breakpoints.",
        ],
        unlock_units: ["Evelynn", "Yasuo", "Akali (TD)"],
      ),
    ),
    #(
      "tft19_mordekaiser",
      GuideSpec(
        archetype: Vertical,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 9",
        starting_board: ["Gnar", "Olaf", "Karthus", "Viego"],
        item_holder: "Viego",
        item_priority: [
          "B.F. Sword", "Recurve Bow", "Sparring Gloves", "Negatron Cloak",
        ],
        tips: [
          "Stage 2/3: Pentakill star levels are the quest: nine unique star levels unlock Mordekaiser, so upgrade core Pentakill units instead of rotating random copies.",
          "Stage 4: Stabilize at Level 8 with Pentakill/Juggernaut frontline and itemized Viego or Kayle; do not hard-roll for Mordekaiser before the unlock.",
          "Item Rule: Mordekaiser wants Bloodthirster/Guinsoo's Rageblade/Hand of Justice as a melee fighter, not generic tank items.",
          "Stage 5+: Finish five/seven Pentakill only when the units are upgraded; otherwise use Yorick/Amumu/Juggernaut shell and treat Mordekaiser as the capstone.",
        ],
        opener_tips: [
          "Best Opener: Gnar/Olaf/Karthus starts Pentakill while Viego or Kayle holds the damage items that later fit Mordekaiser.",
        ],
        holder_chains: [
          "Transfer Rule: Viego holds Bloodthirster/Guinsoo's/HoJ until Mordekaiser 2; if Viego 3 is the real carry, duplicate items instead of stripping him.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Mordekaiser plus high Pentakill and Juggernaut is the ceiling. Vertical Pentakill without upgraded stars is worse than a hybrid frontline.",
        ],
        unlock_units: ["Kayle", "Mordekaiser"],
      ),
    ),
    #(
      "tft19_aphelios",
      GuideSpec(
        archetype: Vertical,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 9",
        starting_board: ["Kayn", "Sett", "Ezreal", "K'Sante"],
        item_holder: "Ezreal",
        item_priority: [
          "Recurve Bow", "B.F. Sword", "Sparring Gloves", "Giant's Belt",
        ],
        tips: [
          "Stage 2/3: Play natural Heartsteel and use Ezreal as the AD holder; Heartsteel is a stat/Bias trait, so there is no reason to grief HP for a cashout that does not exist.",
          "Quest Rule: Alune unlocks at Level 7 from four unique Heartsteel or Prodigy champions; Aphelios then unlocks from a 2* Alune or 2* Yone.",
          "Stage 4: Roll at Level 8 for K'Sante 2, Yone 2, and Alune 2 while holding the seven Heartsteel core. Do not over-roll for Aphelios before the unlock is actually complete.",
          "Bias Rule: Bias Aphelios as the primary carry once unlocked, then Alune or Yone depending on whether the board needs shop value or a second melee threat.",
        ],
        opener_tips: [
          "Best Opener: Kayn/Sett/Ezreal/K'Sante covers early Heartsteel, Slayer/Frontman/Bodyguard, and a clean AD item holder.",
        ],
        holder_chains: [
          "Transfer Rule: Ezreal holds Guinsoo's/Infinity Edge/Kraken's Fury until Aphelios is unlocked; Yone takes fighter leftovers and K'Sante takes tank items.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Seven Heartsteel plus Leona and Dr. Mundo for Manager/frontline; cut Kayn or Ezreal only when they are 1* and you have a stronger 2* legendary replacement.",
        ],
        unlock_units: ["Alune", "Aphelios"],
      ),
    ),
    #(
      "tft19_ezreal",
      GuideSpec(
        archetype: SlowRoll6,
        tempo_window: "Slow roll @ 3-2 (Level 6)",
        starting_board: ["Ezreal", "Lucian", "Nasus", "Sett"],
        item_holder: "Ezreal",
        item_priority: [
          "Tear of the Goddess", "B.F. Sword", "Sparring Gloves", "Giant's Belt",
        ],
        tips: [
          "Stage 2: Play Ezreal reroll only with natural Ezreal/Lucian/Nasus copies and Tear or Sword start; it is a mid-tier line, not a default Heartsteel fast-8 plan.",
          "Stage 3: Level 6 at 3-2 and slow roll for Ezreal 3, Lucian 3, and Nasus 3 while holding K'Sante for Bodyguard/Heartsteel.",
          "Item Rule: Ezreal wants Blue Buff/Infinity Edge/Striker's Flail; four Encore amplifies his repeated casts more than a slow one-cast crit build.",
          "Heartsteel Rule: Set 19 Heartsteel does not use Hearts or cashouts. Alune unlocks at Level 7 from four unique Heartsteel or Prodigy champions.",
        ],
        opener_tips: [
          "Best Opener: Ezreal/Lucian/Nasus/Sett naturally covers Encore, Heartsteel, and the frontline needed for the reroll.",
        ],
        holder_chains: [
          "Transfer Rule: Ezreal keeps the Blue Buff/IE/Striker's package. Lucian takes AD leftovers and Nasus/K'Sante take tank items.",
        ],
        max_cap_tips: [
          "Level 8/9 Cap: Add Galio, Jhin, and Yuumi for four Encore; Heartsteel Aphelios is a pivot only after Alune/Yone is genuinely online.",
        ],
        unlock_units: ["Alune", "Aphelios", "Galio"],
      ),
    ),
    #(
      "tft19_vladimir",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Katarina", "Lucian", "Nasus", "K'Sante"],
        item_holder: "Katarina",
        item_priority: [
          "Needlessly Large Rod", "B.F. Sword", "Tear of the Goddess",
          "Sparring Gloves",
        ],
        tips: [
          "Quest Rule: Vladimir unlocks at Level 8 or higher after a combat with only one champion in your first two rows; he is not tied to a hero augment or a three-combat solo-Taric loop.",
          "Stage 2/3: Play Classical/Jazz or strongest AP opener, stack Captivate for Thresh, and preserve economy for the Level 8 roll down.",
          "Stage 4: Unlock Vladimir while rolling for Jhin/Thresh/Classical shell, then restore a normal frontline after the quest is complete.",
          "Item Rule: Vladimir is an AP fighter/caster who likes Hextech Gunblade/Jeweled Gauntlet/Spear of Shojin; he is usually the second carry behind Jhin.",
        ],
        opener_tips: [
          "Best Opener: Katarina/Lucian/Nasus bridges Classical and lets you decide between AP Vladimir items and AD Jhin items by components.",
        ],
        holder_chains: [
          "Transfer Rule: Katarina or Mel holds Gunblade/JG/Shojin until Vladimir is unlocked; Lucian holds the separate AD package for Jhin.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Vladimir + Jhin + Thresh + Galio/Smeech is the premium Classical shell; do not cut the frontline permanently to repeat the unlock positioning.",
        ],
        unlock_units: ["Nasus", "Thresh", "Vladimir", "Smeech"],
      ),
    ),
    #(
      "tft19_xayah",
      GuideSpec(
        archetype: Fast9,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 9+",
        starting_board: ["Lillia", "Kennen", "K'Sante", "Lucian"],
        item_holder: "Lucian",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Tear of the Goddess", "Recurve Bow",
        ],
        tips: [
          "Stage 2/3: Play Gu Feng Xayah only from an early Xayah or a board strong enough to reach Level 7 without bleeding out; her unlock quests require her to stay fielded.",
          "Quest Rule: Wukong needs 25,000 allied damage with Xayah fielded, Janna needs 25 interest gold with Xayah fielded, and Lee Sin needs 40 player damage with Xayah fielded.",
          "Stage 4: Stabilize at Level 8, but do not miss interest breakpoints — Janna's quest is economy timing as much as combat strength.",
          "Item Rule: Xayah wants Infinity Edge/Spear of Shojin/Last Whisper; Lee Sin takes Sterak's/Bloodthirster/Edge of Night and Janna takes Shojin/Morello/Jeweled Gauntlet.",
        ],
        opener_tips: [
          "Best Opener: Lillia/Kennen/K'Sante/Lucian preserves HP while holding flexible AP/AD pieces until Xayah appears.",
        ],
        holder_chains: [
          "Transfer Rule: Lucian or Ashe can hold IE/Shojin/Last Whisper early; move them to Xayah 2 and give fighter items to Lee Sin rather than splitting AD across three units.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Dr. Mundo/Leona/Wukong/K'Sante front, Lee Sin flank, Xayah/Janna/Miss Fortune back; Gu Feng 4 plus Manager 3 is the proven cap.",
        ],
        unlock_units: ["Wukong", "Janna", "Lee Sin", "Alune"],
      ),
    ),
    #(
      "tft19_zeri",
      GuideSpec(
        archetype: Fast9,
        tempo_window: "Stabilize @ 4-2 (Level 8), cap @ Level 9",
        starting_board: ["Jax", "Ziggs", "Bard", "Galio"],
        item_holder: "Jax",
        item_priority: [
          "B.F. Sword", "Sparring Gloves", "Tear of the Goddess", "Recurve Bow",
        ],
        tips: [
          "Zeri Rule: Zeri is always available; there is no Zeri unlock quest. Play this as a Fast 9 legendary carry behind a real frontline.",
          "Stage 2/3: Jax/Ziggs/Bard/Galio is the natural Swiftstriker/Jazz opener and holds every Zeri item without committing to a 5-cost plan too early.",
          "Stage 4: Stabilize at Level 8 with upgraded frontline and one interim AD carrier; do not hard-roll specifically for Zeri before Level 9 unless the board is dying.",
          "Item Rule: Zeri wants Infinity Edge/Spear of Shojin/Last Whisper; Dr. Mundo takes tank items and Nunu & Willump takes magic/tank leftovers.",
        ],
        opener_tips: [
          "Best Opener: Jax plus Bard with Ziggs/Galio activates Swiftstriker/Jazz early and keeps the board wide enough for a Level 9 cap.",
        ],
        holder_chains: [
          "Transfer Rule: Jax holds IE/Shojin/Last Whisper until Zeri 2; do not leave the full legendary package on a 2-cost once the real carry is online.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Dr. Mundo/Nunu/Vi/Leona/Rell front with Zeri/Bard back; Swiftstriker 3 and a real five-unit frontline beat forcing extra marksman bots.",
        ],
        unlock_units: [],
      ),
    ),
    #(
      "tft19_vi",
      GuideSpec(
        archetype: Fast8,
        tempo_window: "Roll down @ 4-2 (Level 8)",
        starting_board: ["Jax", "Nasus", "Lillia", "Kennen"],
        item_holder: "Jax",
        item_priority: [
          "Giant's Belt", "Chain Vest", "Negatron Cloak", "B.F. Sword",
        ],
        tips: [
          "Vi Rule: Vi is a normal 5-cost EDM/Juggernaut unit, not an unlockable champion and not a three-item carry by default.",
          "Stage 2/3: Play the Bodyguard/Jax shell and preserve economy; Vi is a level-8/9 capstone who adds disruption and frontline, not the reason to open EDM.",
          "Stage 4: Roll at Level 8 for the real carry and upgraded frontline; take Vi when she appears if she improves Juggernaut/EDM or replaces a weak tank.",
          "Item Rule: Give Vi one tank or fighter leftover only after your main carry and main tank are complete.",
        ],
        opener_tips: [
          "Best Opener: Jax/Nasus/Lillia/Kennen is the natural Bodyguard shell that actually uses Vi later.",
        ],
        holder_chains: [
          "Transfer Rule: Jax keeps fighter items, Nasus/Tibbers keep tank items, and Vi takes leftovers rather than stripping either core.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Vi 2 plus six Bodyguard or a strong Juggernaut shell is the cap; EDM is a bonus trait, not a vertical build-around.",
        ],
        unlock_units: ["Renata Glasc", "Tibbers", "Galio"],
      ),
    ),
  ]
}

/// Automatically cross-checks early-game starting board units, item holders,
/// and comp capstones against `set19_catalog.unlockable_champions` so unlock
/// callouts never miss early-game unlockables (e.g., Seraphine in Ahri opener).
pub fn enrich_unlock_notes(
  guide: CompGuide,
  extra_units: List(String),
) -> CompGuide {
  let candidates =
    list.flatten([guide.starting_board, [guide.item_holder], extra_units])
  let discovered =
    candidates
    |> list.filter_map(fn(unit_name) {
      case set19_catalog.lookup_unlock_condition(unit_name) {
        Some(cond) -> Ok(cond)
        None -> Error(Nil)
      }
    })
  let merged =
    list.fold(discovered, guide.unlock_notes, fn(acc, note) {
      let lower_note = string.lowercase(note)
      let prefix = case string.split(lower_note, ":") {
        [p, ..] -> p
        [] -> lower_note
      }
      case
        list.any(acc, fn(existing) {
          string.starts_with(string.lowercase(existing), prefix)
        })
      {
        True -> acc
        False -> list.append(acc, [note])
      }
    })
  CompGuide(..guide, unlock_notes: merged)
}

// --- T-083: Authored Positioning Templates ---

/// A comp unit reduced to what the positioning template needs.
pub type TemplateUnit {
  TemplateUnit(unit_id: String, name: String, is_carry: Bool)
}

/// Authored per-archetype final-board layout (T-083): the day-one source for
/// EVERY comp, refined later by consensus aggregation when position-bearing
/// rows exist. Deterministic pure function of (comp_id, archetype, units) —
/// frontline center rows 2-3 (tank mid-front), primary carry back corner,
/// secondary carry opposite corner, utility adjacent to the carry.
/// Always returns BOTH variants (STANDARD | CORNER) at zero samples.
pub fn positioning_template(
  comp_id: String,
  guide: CompGuide,
  units: List(TemplateUnit),
) -> List(domain.PositioningVariant) {
  [
    template_variant(comp_id, guide, units, False, "STANDARD"),
    template_variant(comp_id, guide, units, True, "CORNER"),
  ]
}

fn template_variant(
  comp_id: String,
  guide: CompGuide,
  units: List(TemplateUnit),
  mirror: Bool,
  name: String,
) -> domain.PositioningVariant {
  // Stable corner side from the comp id hash; the CORNER variant mirrors it.
  let hash =
    comp_id
    |> string.to_utf_codepoints
    |> list.fold(0, fn(acc, cp) { acc + string.utf_codepoint_to_int(cp) })
  let left = hash % 2 == 0
  let use_left = case mirror {
    True -> !left
    False -> left
  }
  let corner_col = case use_left {
    True -> 0
    False -> 6
  }
  let opposite_col = 6 - corner_col
  let adjacent_col = case corner_col == 0 {
    True -> 1
    False -> 5
  }

  let positioned = case list.find(units, fn(u) { u.is_carry }) {
    Ok(carry) ->
      template_units_for(
        carry,
        units,
        guide,
        corner_col,
        opposite_col,
        adjacent_col,
      )
    Error(Nil) -> []
  }
  domain.PositioningVariant(
    name: name,
    positioned_units: positioned,
    sample_n: 0,
  )
}

fn template_units_for(
  carry: TemplateUnit,
  units: List(TemplateUnit),
  guide: CompGuide,
  corner_col: Int,
  opposite_col: Int,
  adjacent_col: Int,
) -> List(domain.PositionedUnit) {
  let others = units |> list.filter(fn(u) { u.unit_id != carry.unit_id })
  let front_n = int.min(frontline_count(guide.archetype), list.length(others))
  let frontline = list.drop(others, list.length(others) - front_n)
  let back = list.take(others, list.length(others) - front_n)

  // Center-weighted front slots, tank mid-front first.
  let front_slots = [
    #(3, 3),
    #(2, 3),
    #(3, 2),
    #(2, 2),
    #(3, 4),
    #(2, 4),
    #(3, 1),
    #(2, 1),
    #(3, 5),
    #(2, 5),
    #(3, 0),
    #(2, 0),
    #(3, 6),
    #(2, 6),
  ]

  [
    domain.PositionedUnit(
      unit_id: carry.unit_id,
      name: carry.name,
      board_row: 0,
      board_col: corner_col,
      star_target: star_target(guide.archetype, True),
      role: domain.Carry,
      consensus_pct: option.None,
    ),
  ]
  // Secondary carry opposite corner; utility adjacent to the carry; any
  // further back units fill remaining backline cells.
  |> list.append(back_slots(back, opposite_col, adjacent_col, guide.archetype))
  |> list.append(
    list.index_map(frontline, fn(u, idx) {
      let #(row, col) = case list.drop(front_slots, idx) {
        [s, ..] -> s
        [] -> #(2, 3)
      }
      domain.PositionedUnit(
        unit_id: u.unit_id,
        name: u.name,
        board_row: row,
        board_col: col,
        star_target: star_target(guide.archetype, False),
        role: domain.Frontline,
        consensus_pct: option.None,
      )
    }),
  )
}

/// Authored frontline width per archetype.
fn frontline_count(arch: CompArchetype) -> Int {
  case arch {
    SlowRoll5 | SlowRoll6 | SlowRoll7 -> 2
    Fast8 | Fast9 -> 4
    Vertical -> 3
    Flex -> 3
  }
}

/// Reroll archetypes chase a 3-star carry; everything else targets 2-star.
fn star_target(arch: CompArchetype, is_carry: Bool) -> Int {
  case arch, is_carry {
    SlowRoll5, True | SlowRoll6, True | SlowRoll7, True -> 3
    _, _ -> 2
  }
}

/// Backline roles: secondary carry (opposite corner), utility (adjacent to
/// the carry), then remaining back units spread on the back rows.
fn back_slots(
  back: List(TemplateUnit),
  opposite_col: Int,
  adjacent_col: Int,
  arch: CompArchetype,
) -> List(domain.PositionedUnit) {
  let cells = [
    #(0, opposite_col),
    #(1, adjacent_col),
    #(0, 0),
    #(1, 0),
    #(0, 6),
    #(1, 6),
  ]
  list.index_map(back, fn(u, idx) {
    let #(row, col) = case list.drop(cells, idx) {
      [c, ..] -> c
      [] -> #(1, 3)
    }
    let role = case idx {
      0 -> domain.Carry
      _ -> domain.Utility
    }
    domain.PositionedUnit(
      unit_id: u.unit_id,
      name: u.name,
      board_row: row,
      board_col: col,
      star_target: star_target(arch, False),
      role: role,
      consensus_pct: option.None,
    )
  })
}
