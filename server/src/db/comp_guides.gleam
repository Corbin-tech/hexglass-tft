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
  // (the part after "::"). Matching on the trait sent e.g. K/DA Gragas
  // reroll to the fast-8 K/DA Ahri guide. Other comps get the flex guide,
  // and the client's data-driven GAME PLAN card covers their leveling.
  let carry = case string.split_once(string.lowercase(comp_id), "::") {
    Ok(#(_, c)) -> c
    Error(_) -> string.lowercase(comp_id)
  }
  let base = case
    carry == "tft19_ahri",
    carry == "tft19_smeech",
    carry == "tft19_vi",
    carry == "tft19_sona",
    carry == "tft19_ezreal",
    carry == "tft19_vladimir"
  {
    True, _, _, _, _, _ ->
      CompGuide(
        comp_id:,
        archetype: Fast8,
        tempo_window: "Roll 4-2 @ Lvl 8",
        starting_board: ["Lillia", "Gragas", "Neeko", "Annie"],
        item_holder: "Seraphine",
        item_priority: [
          "Tear of the Goddess",
          "Needlessly Large Rod",
          "B.F. Sword",
          "Sparring Gloves",
        ],
        tips: [
          "Stage 2: Play K/DA star-level opener and unlock Seraphine early to hold Spear of Shojin.",
          "Stage 3: Preserve HP on 3-2 by upgrading frontline; avoid over-rolling before Level 8.",
          "Stage 4: Roll down at 4-2 for Ahri 2* and Choreographer frontline; position Ahri opposite enemy clump.",
          "Stage 5+: Push Level 9 to cap around 5-cost K/DA Akali once you hit 12 unique K/DA star levels.",
        ],
        unlock_notes: [
          "K/DA Akali (5-cost): Field 12 unique star levels of K/DA without True Damage Akali unlocked.",
        ],
        opener_tips: [
          "Best Opener: 3 K/DA plus Annie (Lillia, Gragas, Neeko, Annie) — stabilizes Stage 2–3 without rolling. Seraphine replaces Annie once unlocked.",
          "Flex Opener: Zoe + Annie Arcanist tempo if you hit Tear + Rod early; do not plan around Hyperpop before Kobuko is unlocked.",
        ],
        holder_chains: [
          "AP Carry Chain: Zoe (1g) -> Seraphine (2g) -> Ahri (4g). Sell Seraphine on 4-2 so completed AP items never stall on a 2-cost.",
          "Tank Chain: Lillia (1g) -> Neeko (3g) -> 2* 4-cost Frontline; hold Ionic Spark on Neeko.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Add 5-cost K/DA Akali (or Sona/Janna utility) — 5-cost odds rise from 15%/slot at Lvl 9 to 25%/slot at Lvl 10.",
          "Breakpoint Stepper: Drop redundant 1-cost K/DA if you hit K/DA Emblem to fit 2* 5-cost frontline.",
        ],
      )

    _, True, _, _, _, _ ->
      CompGuide(
        comp_id:,
        archetype: Fast9,
        tempo_window: "Push 9 @ 5-1 (70g+)",
        starting_board: ["Bard", "Ezreal", "Lucian", "Kennen"],
        item_holder: "Ezreal",
        item_priority: [
          "Recurve Bow",
          "B.F. Sword",
          "Needlessly Large Rod",
          "Giant's Belt",
        ],
        tips: [
          "Stage 2: Play strongest tempo AD opener and slam Guinsoo's Rageblade early.",
          "Stage 3: Prioritize econ augments to skip a deep Level 8 rolldown if healthy.",
          "Stage 4: Hold cheap dual-trait units (Ezreal, Lucian, Rell) to prep the 9-trait unlock.",
          "Stage 5+: Hit Level 9 and field 9 non-unique traits for 1 round to unlock 7-cost Smeech, then transfer carry items.",
        ],
        unlock_notes: [
          "Smeech (7-cost): Reach Level 9 and activate 9 or more non-unique traits.",
        ],
        opener_tips: [
          "Best Opener: 3 Heartsteel or 2 Jazz + 2 Swiftstriker with Guinsoo's Rageblade slam for Stage 2 winstreak.",
          "Econ Rule: Only commit Fast 9 if you have 65+ HP or an XP/econ augment entering Stage 4.",
        ],
        holder_chains: [
          "AD Carry Chain: Lucian (2g) -> Ezreal (2g) -> 4-cost AD Bridge -> Smeech (7g). Keep a spare Ezreal copy on bench for clean transfer.",
          "Utility Chain: Bard (3g) holds Last Whisper / Red Buff through Stage 5+.",
        ],
        max_cap_tips: [
          "Level 9 -> 10 Cap: After unlocking Smeech, drop filler 1-cost trait bots for 2* 5-cost Frontmen + Juggernauts.",
          "2* 5-Cost Chase: Roll at Level 9 (15% 5-cost/slot) to stabilize 1* Smeech + 2* frontline, then push 10 (25%/slot) to cap.",
        ],
      )

    _, _, True, _, _, _ ->
      CompGuide(
        comp_id:,
        archetype: Vertical,
        tempo_window: "Stabilize 4-1 @ Lvl 8",
        starting_board: ["Jax", "Lux", "Sett", "Gragas"],
        item_holder: "Jax",
        item_priority: [
          "Giant's Belt",
          "B.F. Sword",
          "Negatron Cloak",
          "Chain Vest",
        ],
        tips: [
          "Stage 2: Open Juggernaut/EDM frontline and slam Warmog's Armor or Bloodthirster on Jax.",
          "Stage 3: Streak through Stage 3 with 2* frontline; pick combat augments that scale shields and omnivamp.",
          "Stage 4: Roll on 4-1/4-2 for EDM core and transition tank/fighter items onto 5-cost Vi.",
          "Stage 5+: Pair EDM Vi with Jazz or Juggernaut capstones for late-game durability.",
        ],
        unlock_notes: [],
        opener_tips: [
          "Best Opener: 2 EDM + 2 Bodyguard (Jax, Lux, Gragas) with an early fighter/bruiser slam; Vi is a regular 5-cost, not an unlockable.",
          "Tempo Check: Level to 6 on 3-2 to preserve winstreak HP into Stage 4.",
        ],
        holder_chains: [
          "Fighter Chain: Jax or Sett (2g) -> Yorick (4g) -> Vi (5g). Transfer fighter items immediately on hitting Vi at Level 8.",
          "Utility Chain: Lux (2g) -> secondary caster holds Morellonomicon / Evenshroud.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Add 2* 5-cost Jazz/Juggernaut capstone and drop low-value 1-cost trait bots.",
          "Breakpoint Stepper: Keep 4 EDM active; flex +2 Bodyguard or +2 Jazz depending on lobby AD vs AP damage.",
        ],
      )

    _, _, _, True, _, _ ->
      CompGuide(
        comp_id:,
        archetype: SlowRoll6,
        tempo_window: "Slow Roll 3-2 @ Lvl 6 -> Cap 10",
        starting_board: [
          "Collab Frontliner",
          "Collab Carry",
          "Secondary Synergy Unit",
          "Utility Support",
        ],
        item_holder: "Highest-Star Collab Carry",
        item_priority: [
          "Tear of the Goddess",
          "Recurve Bow",
          "B.F. Sword",
          "Sparring Gloves",
        ],
        tips: [
          "Stage 1-2: Scout your lobby's randomized Collab champions immediately and lock in the shared trait web.",
          "Stage 3: Field 3+ Collab units early so combat damage triggers Inspiration stacks every round.",
          "Stage 4: Stabilize around your upgraded Collab carry and farm free champion copies from Inspiration procs.",
          "Stage 5+: Push levels once stable; reaching Level 10 with 20 Collab inspirations unlocks 7-cost Sona.",
        ],
        unlock_notes: [
          "Sona (7-cost): Reach Level 10 and inspire Collab champions 20 times in player combat.",
        ],
        opener_tips: [
          "Best Opener: Field 3 Collab units by 2-3 to start stacking Inspirations every player combat.",
          "Econ Rule: Never roll below 50g in Stage 3 unless contesting a 2-cost Collab carry.",
        ],
        holder_chains: [
          "Sona Item Chain: 2-cost AP/Tempo Collab Carry -> 4-cost Bridge -> Sona (7g) at Level 10.",
          "Utility Chain: Non-carry Collab unit holds Ionic Spark / Statikk Shiv to amplify Sona's Producer casts.",
        ],
        max_cap_tips: [
          "Level 10 Cap: Unlock Producer Sona (7-cost) and align her featured trait to hit the next major band breakpoint.",
          "5-Cost Odds: Level 10 gives 25% 5-cost/slot — roll leftover gold for 2* 5-cost frontline alongside Sona.",
        ],
      )

    _, _, _, _, True, _ ->
      CompGuide(
        comp_id:,
        archetype: SlowRoll6,
        tempo_window: "Slow Roll 3-2 @ Lvl 6",
        starting_board: ["Sett", "Kayn", "Ezreal", "Yuumi"],
        item_holder: "Ezreal",
        item_priority: [
          "B.F. Sword",
          "Sparring Gloves",
          "Tear of the Goddess",
          "Recurve Bow",
        ],
        tips: [
          "Stage 2: Field 3 Heartsteel early to bank Hearts while slamming Spear of Shojin + Infinity Edge on Ezreal.",
          "Stage 3: Slow-roll above 50g at Level 6 for Ezreal 3* and upgraded Heartsteel frontline.",
          "Stage 4: At Level 7, field 4 unique Heartsteel or Prodigy champions to unlock Alune and spike your board.",
          "Stage 5+: Push Level 8/9 for 7 Heartsteel and transfer spare AP/utility items to Yuumi or Alune.",
        ],
        unlock_notes: [],
        opener_tips: [
          "Best Opener: 3 Heartsteel (Sett, Kayn, Ezreal) on 2-1; hold Prodigy units so Alune's four-trait-unit unlock is ready at Level 7.",
          "Pivot Signal: If Ezreal is heavily contested (3+ players), stop rolling at 2* Ezreal and push Fast 8 for Alune/Yuumi.",
        ],
        holder_chains: [
          "Primary Carry: Ezreal (2g) holds AD/Crit items permanently when 3*; otherwise transfer to 4/5-cost AD capstone.",
          "Secondary AP/Utility: Yuumi (4g) or Alune (4g) holds Red Buff / Morellonomicon.",
        ],
        max_cap_tips: [
          "Level 8 -> 9 Cap: Add 7 Heartsteel or splash 2* 5-cost Frontmen + Encore support after hitting Ezreal 3*.",
          "Cashout Discipline: Take a medium Heartsteel cashout at 40+ HP rather than greeding to 1 life.",
        ],
      )

    _, _, _, _, _, True ->
      CompGuide(
        comp_id:,
        archetype: Fast9,
        tempo_window: "Stabilize 4-2 @ Lvl 8 -> Cap 9",
        starting_board: ["Taric", "Katarina", "Zoe", "Amumu"],
        item_holder: "Zoe",
        item_priority: [
          "Giant's Belt",
          "Needlessly Large Rod",
          "Chain Vest",
          "Negatron Cloak",
        ],
        tips: [
          "Stage 2: Play Classical tempo and preserve HP; Vladimir's unlock cannot start before Level 8.",
          "Stage 3: Hold AP and bruiser/tank components while maintaining 50g economy.",
          "Stage 4: At Level 8, field only one champion in the front two rows to unlock Vladimir, then roll for the Classical core.",
          "Stage 5+: Cap around 5-costs and utility shred/anti-heal on secondary casters.",
        ],
        unlock_notes: [],
        opener_tips: [
          "Best Opener: Taric frontline with Katarina and an Arcanist backline; do not grief early HP trying to complete Vladimir's Level-8 unlock.",
          "HP Preservation: Slam Warmog's or Gargoyle on Taric early — transfers cleanly to Vladimir.",
        ],
        holder_chains: [
          "AP/Tank Chain: Taric (1g) / Zoe (1g) -> Vladimir (5g) at Level 8/9.",
          "Utility Chain: Secondary Classical/Arcanist unit holds Ionic Spark + Morellonomicon.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Pair 2* Vladimir with 2* 5-cost backline carry (Gwen / Janna / Sona) at 15% 5-cost odds.",
          "Breakpoint Stepper: Drop 1-cost Classical bots at Level 9 if 4 Classical + 5-cost soup outperforms 6 Classical.",
        ],
      )

    _, _, _, _, _, _ ->
      CompGuide(
        comp_id:,
        archetype: Flex,
        tempo_window: "Stabilize 4-2 @ Lvl 8",
        starting_board: [
          "Strongest 2* Frontline",
          "Matched Backline Item Holder",
        ],
        item_holder: "2-Cost Tempo Holder",
        item_priority: [
          "B.F. Sword",
          "Tear of the Goddess",
          "Recurve Bow",
          "Giant's Belt",
        ],
        tips: [
          "Stage 2: Play around upgraded 2* pairs and slam flexible carry or tank items early.",
          "Stage 3: Maintain 50g interest while holding key synergy units on bench.",
          "Stage 4: Roll at 4-2 on Level 8 to hit your primary 4-cost/5-cost carry and upgraded frontline.",
          "Stage 5+: Scout top-2 opponents and adjust positioning before pushing Level 9.",
        ],
        unlock_notes: [],
        opener_tips: [
          "Best Opener: Play 2* frontline + flexible AD or AP backline pair; slam universal items (Shojin, Striker's Flail, Warmog's).",
        ],
        holder_chains: [
          "Transfer Rule: Move completed carry items off <= 2-cost holders onto your 4-cost/5-cost carry on 4-2.",
        ],
        max_cap_tips: [
          "Level 9 Cap: Add 2* 5-cost utility/frontline (15%/slot at Lvl 9, 25%/slot at Lvl 10) over 1-cost trait bots.",
        ],
      )
  }

  let extra_candidates = case
    carry == "tft19_ezreal",
    carry == "tft19_vladimir"
  {
    True, _ -> ["Alune"]
    _, True -> ["Vladimir"]
    _, _ -> []
  }

  enrich_unlock_notes(base, extra_candidates)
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
