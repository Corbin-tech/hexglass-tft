import gleam/string
import hexglass/domain.{
  type CompGuide, CompGuide, Fast8, Fast9, Flex, SlowRoll6, Vertical,
}

/// Resolves a structured Set 19 CompGuide (archetype, starting board, item
/// priority chain, stage-by-stage tips, and Set 19 unlock callouts) for any comp.
pub fn guide_for_comp(comp_id: String) -> CompGuide {
  let lower = string.lowercase(comp_id)
  case
    string.contains(lower, "kda") || string.contains(lower, "ahri"),
    string.contains(lower, "jazz") || string.contains(lower, "smeech"),
    string.contains(lower, "edm") || string.contains(lower, "vi"),
    string.contains(lower, "collab") || string.contains(lower, "sona")
  {
    True, _, _, _ ->
      CompGuide(
        comp_id:,
        archetype: Fast8,
        tempo_window: "Roll 4-2 @ Lvl 8",
        starting_board: ["Lillia", "Evelynn", "Neeko", "Seraphine"],
        item_holder: "Seraphine",
        item_priority: [
          "Tear of the Goddess",
          "Needlessly Large Rod",
          "B.F. Sword",
          "Sparring Gloves",
        ],
        tips: [
          "Stage 2: Play K/DA star-level opener and slam Spear of Shojin on Seraphine.",
          "Stage 3: Preserve HP on 3-2 by upgrading frontline; avoid over-rolling before Level 8.",
          "Stage 4: Roll down at 4-2 for Ahri 2* and Choreographer frontline; position Ahri opposite enemy clump.",
          "Stage 5+: Push Level 9 to cap around 5-cost K/DA Akali once you hit 12 unique K/DA star levels.",
        ],
        unlock_notes: [
          "K/DA Akali: Field 12 unique star levels of K/DA without True Damage Akali unlocked.",
        ],
      )

    _, True, _, _ ->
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
      )

    _, _, True, _ ->
      CompGuide(
        comp_id:,
        archetype: Vertical,
        tempo_window: "Stabilize 4-1 @ Lvl 8",
        starting_board: ["Jax", "Lux", "Zac", "Gragas"],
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
      )

    _, _, _, True ->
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
          "Sona (7-cost): Reach Level 10 and inspire Collab champions 20 times during player combat.",
        ],
      )

    _, _, _, _ ->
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
      )
  }
}
