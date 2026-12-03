import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/string
import hexglass/collab_solver.{
  type CollabCandidate, AdCarry, ApCarry, CollabCandidate, Frontline, Utility,
}

pub type UnitIntel {
  UnitIntel(
    unit_id: String,
    name: String,
    cost: Int,
    role_label: String,
    core_traits: List(#(String, List(Int))),
    partner_units: List(CollabCandidate),
    best_item_combos: List(#(String, List(String))),
    best_artifacts: List(#(String, String)),
  )
}

fn seven_cost_roster() -> List(CollabCandidate) {
  [
    collab_solver.sona_capstone(),
    CollabCandidate("TFT19_Smeech", "Smeech", 7, ["Jazz", "Slayer"], AdCarry, [
      "Guinsoo's Rageblade",
      "Infinity Edge",
      "Last Whisper",
    ]),
    CollabCandidate(
      "TFT19_BaronNashor",
      "Baron Nashor",
      7,
      ["One Monster Band"],
      Frontline,
      ["Warmog's Armor", "Bloodthirster", "Titan's Resolve"],
    ),
    CollabCandidate(
      "TFT19_Rakan",
      "Rakan",
      7,
      ["Boy Band", "Choreographer"],
      Utility,
      ["Spear of Shojin", "Morellonomicon", "Warmog's Armor"],
    ),
  ]
}

/// Returns all 94 Set 19 champions (90 standard 1g–5g + 4 seven-cost capstones).
pub fn all_set19_units() -> List(CollabCandidate) {
  list.append(collab_solver.set19_collab_pool(), seven_cost_roster())
}

/// Returns every Set 19 champion of a given gold cost (1, 2, 3, 4, 5, or 7),
/// sorted alphabetically by name.
pub fn units_by_cost(cost: Int) -> List(CollabCandidate) {
  all_set19_units()
  |> list.filter(fn(u) { u.cost == cost })
  |> list.sort(fn(a, b) { string.compare(a.name, b.name) })
}

/// Computes instant Set 19 partner units, trait breakpoints, paired 3-item BiS
/// trios, and best Ornn Artifacts for any of the 94 Set 19 champions.
pub fn analyze(unit_id_or_name: String) -> Option(UnitIntel) {
  let needle = string.lowercase(string.trim(unit_id_or_name))
  let all_units =
    list.append(seven_cost_roster(), collab_solver.set19_collab_pool())

  let found =
    list.find(all_units, fn(u) {
      string.lowercase(u.unit_id) == needle
      || string.lowercase(u.name) == needle
      || string.ends_with(string.lowercase(u.unit_id), "_" <> needle)
    })

  case found {
    Error(_) -> None
    Ok(unit) -> {
      let core_traits =
        list.map(unit.traits, fn(t) { #(t, collab_solver.trait_breakpoints(t)) })

      let partners =
        all_units
        |> list.filter(fn(cand) { cand.unit_id != unit.unit_id })
        |> list.filter_map(fn(cand) {
          let shared =
            list.count(cand.traits, fn(t) { list.contains(unit.traits, t) })
          case shared > 0 {
            True -> Ok(#(shared * 10 + cand.cost, cand))
            False -> Error(Nil)
          }
        })
        |> list.sort(fn(a, b) {
          case int.compare(b.0, a.0) {
            order.Eq -> string.compare(a.1.name, b.1.name)
            other -> other
          }
        })
        |> list.take(6)
        |> list.map(fn(pair) { pair.1 })

      let #(role_label, combos, artifacts) = case unit.role {
        ApCarry -> #(
          "AP CARRY",
          [
            #("Spell Crit Trio", [
              "Spear of Shojin",
              "Jeweled Gauntlet",
              "Hand of Justice",
            ]),
            #("Mana Loop Trio", [
              "Spear of Shojin",
              "Nashor's Tooth",
              "Rabadon's Deathcap",
            ]),
          ],
          [
            #("Manazane", "Instant double-cast opener for burst AP wipes"),
            #("Zhonya's Paradox", "Stasis immunity to survive backline dive"),
            #("Blighting Jewel", "Magic damage shreds MR, then refunds mana"),
          ],
        )
        AdCarry -> #(
          "AD CARRY",
          [
            #("Crit Synergy Trio", [
              "Infinity Edge",
              "Last Whisper",
              "Giant Slayer",
            ]),
            #("Scaling Tempo Trio", [
              "Guinsoo's Rageblade",
              "Infinity Edge",
              "Bloodthirster",
            ]),
          ],
          [
            #("Rapid Firecannon", "+1 attack range that grows on each kill"),
            #("Gold Collector", "Execute threshold + extra gold snowball"),
            #("Death's Defiance", "Anti-burst bleed + omnivamp for AD carries"),
          ],
        )
        Frontline -> #(
          "FRONTLINE",
          [
            #("Main Tank Trio", [
              "Warmog's Armor",
              "Gargoyle Stoneplate",
              "Spirit Visage",
            ]),
            #("Anti-Burst Trio", [
              "Bramble Vest",
              "Dragon's Claw",
              "Steadfast Heart",
            ]),
          ],
          [
            #("Hullcrusher", "Massive HP & resistances when solo-frontlined"),
            #("Death's Defiance", "Staggers burst damage into omnivamp sustain"),
            #("Zhonya's Paradox", "Stasis stall to soak enemy carry cast"),
          ],
        )
        Utility -> #(
          "UTILITY",
          [
            #("Shred & Burn Trio", [
              "Spear of Shojin",
              "Morellonomicon",
              "Void Staff",
            ]),
            #("Support Tempo Trio", [
              "Blue Buff",
              "Adaptive Helm",
              "Spirit Visage",
            ]),
          ],
          [
            #("Manazane", "Rapid utility cast chain at combat start"),
            #(
              "Zhonya's Paradox",
              "Guarantees second cast through backline dive",
            ),
            #(
              "Lightshield Crest",
              "Shields the lowest-Health ally from your resists",
            ),
          ],
        )
      }

      Some(UnitIntel(
        unit_id: unit.unit_id,
        name: unit.name,
        cost: unit.cost,
        role_label:,
        core_traits:,
        partner_units: partners,
        best_item_combos: combos,
        best_artifacts: artifacts,
      ))
    }
  }
}
