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

fn c(
  id: String,
  name: String,
  cost: Int,
  traits: List(String),
  role: UnitRole,
) -> CollabCandidate {
  let bis = case role {
    ApCarry -> ["Spear of Shojin", "Jeweled Gauntlet", "Nashor's Tooth"]
    AdCarry -> ["Guinsoo's Rageblade", "Infinity Edge", "Last Whisper"]
    Frontline -> ["Warmog's Armor", "Gargoyle Stoneplate", "Redemption"]
    Utility -> ["Spear of Shojin", "Morellonomicon", "Statikk Shiv"]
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
/// accurate costs and traits for Collab synergy solving.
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
    c("TFT19_Neeko", "Neeko", 1, ["K/DA", "Encore"], Frontline),
    c("TFT19_Olaf", "Olaf", 1, ["Pentakill", "Rock", "Juggernaut"], Frontline),
    c("TFT19_Sett", "Sett", 1, ["Heartsteel", "Frontman"], Frontline),
    c("TFT19_Taric", "Taric", 1, ["Classical", "Juggernaut"], Frontline),
    c("TFT19_Varus", "Varus", 1, ["Encore", "Trickshot"], AdCarry),
    c("TFT19_Yunara", "Yunara", 1, ["Ionic Spark", "Swiftstriker"], AdCarry),
    c("TFT19_Ziggs", "Ziggs", 1, ["Hyperpop", "Arcanist"], ApCarry),
    c("TFT19_Zoe", "Zoe", 1, ["Hyperpop", "Prodigy"], ApCarry),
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
    c("TFT19_Jax", "Jax", 2, ["EDM", "Bodyguard"], Frontline),
    c("TFT19_Karthus", "Karthus", 2, ["Pentakill", "Arcanist"], ApCarry),
    c("TFT19_Lucian", "Lucian", 2, ["Encore", "Hitmaker"], AdCarry),
    c("TFT19_Lulu", "Lulu", 2, ["Hyperpop", "Prodigy"], Utility),
    c("TFT19_Lux", "Lux", 2, ["Ionic Spark", "Arcanist"], ApCarry),
    c("TFT19_Nasus", "Nasus", 2, ["Rock", "Bodyguard"], Frontline),
    c("TFT19_Qiyana", "Qiyana", 2, ["True Damage", "Slayer"], AdCarry),
    c("TFT19_RenataGlasc", "Renata Glasc", 2, ["Manager", "Arcanist"], Utility),
    c("TFT19_Renekton", "Renekton", 2, ["Rock", "Frontman"], Frontline),
    c("TFT19_Samira", "Samira", 2, ["Country", "Trickshot"], AdCarry),
    c("TFT19_Seraphine", "Seraphine", 2, ["Hyperpop", "Choreographer"], Utility),
    c("TFT19_Tristana", "Tristana", 2, ["Beach Pop", "Hitmaker"], AdCarry),
    // 3-cost (16)
    c("TFT19_Amumu", "Amumu", 3, ["Emo", "Bodyguard"], Frontline),
    c("TFT19_Bard", "Bard", 3, ["Jazz", "Swiftstriker"], Utility),
    c("TFT19_Braum", "Braum", 3, ["Illbeats", "Juggernaut"], Frontline),
    c("TFT19_Briar", "Briar", 3, ["Ionic Spark", "Slayer"], AdCarry),
    c("TFT19_Draven", "Draven", 3, ["Illbeats", "Trickshot"], AdCarry),
    c("TFT19_Ekko", "Ekko", 3, ["True Damage", "Juggernaut"], Frontline),
    c("TFT19_Evelynn", "Evelynn", 3, ["K/DA", "Renegade"], ApCarry),
    c("TFT19_Galio", "Galio", 3, ["Classical", "Frontman"], Frontline),
    c("TFT19_KSante", "K'Sante", 3, ["Heartsteel", "Bodyguard"], Frontline),
    c("TFT19_KaiSa", "Kai'Sa", 3, ["K/DA", "Swiftstriker"], AdCarry),
    c("TFT19_Malzahar", "Malzahar", 3, ["Prodigy", "Arcanist"], ApCarry),
    c("TFT19_Senna", "Senna", 3, ["True Damage", "Hitmaker"], AdCarry),
    c("TFT19_Swain", "Swain", 3, ["Rock", "Frontman"], Frontline),
    c("TFT19_Syndra", "Syndra", 3, ["Classical", "Arcanist"], ApCarry),
    c("TFT19_Tibbers", "Tibbers", 3, ["Ionic Spark", "Bodyguard"], Frontline),
    c("TFT19_Viego", "Viego", 3, ["Pentakill", "Slayer"], AdCarry),
    // 4-cost (22)
    c("TFT19_Ahri", "Ahri", 4, ["K/DA", "Choreographer"], ApCarry),
    c("TFT19_Alistar", "Alistar", 4, ["Country", "Bodyguard"], Frontline),
    c("TFT19_Alune", "Alune", 4, ["Heartsteel", "Manager", "Prodigy"], ApCarry),
    c("TFT19_Aurora", "Aurora", 4, ["Ionic Spark", "Renegade"], ApCarry),
    c("TFT19_Garen", "Garen", 4, ["Synthwave", "Bodyguard"], Frontline),
    c("TFT19_Graves", "Graves", 4, ["Beach Pop", "Slayer"], AdCarry),
    c("TFT19_Jhin", "Jhin", 4, ["Classical", "Encore"], AdCarry),
    c("TFT19_Jinx", "Jinx", 4, ["Ionic Spark", "Hitmaker"], AdCarry),
    c("TFT19_Kayle", "Kayle", 4, ["Pentakill", "Swiftstriker"], ApCarry),
    c("TFT19_Leona", "Leona", 4, ["K/DA", "Bodyguard"], Frontline),
    c("TFT19_Locke", "Locke", 4, ["Rock", "Renegade"], ApCarry),
    c("TFT19_Mel", "Mel", 4, ["R&B", "Arcanist"], ApCarry),
    c("TFT19_Shyvana", "Shyvana", 4, ["Ionic Spark", "Frontman"], Frontline),
    c("TFT19_Thresh", "Thresh", 4, ["Classical", "Frontman"], Frontline),
    c("TFT19_Vayne", "Vayne", 4, ["Beach Pop", "Swiftstriker"], AdCarry),
    c("TFT19_Wukong", "Wukong", 4, ["Gu Feng", "Frontman"], Frontline),
    c("TFT19_Xayah", "Xayah", 4, ["Gu Feng", "Hitmaker"], AdCarry),
    c("TFT19_Yasuo", "Yasuo", 4, ["True Damage", "Choreographer"], AdCarry),
    c("TFT19_Yone", "Yone", 4, ["Heartsteel", "Slayer"], AdCarry),
    c("TFT19_Yorick", "Yorick", 4, ["Pentakill", "Juggernaut"], Frontline),
    c("TFT19_Yuumi", "Yuumi", 4, ["Illbeats", "Encore"], Utility),
    c("TFT19_Zac", "Zac", 4, ["EDM", "Juggernaut"], Frontline),
    // 5-cost (19)
    c("TFT19_AkaliKDA", "Akali (K/DA)", 5, ["K/DA", "Renegade"], AdCarry),
    c("TFT19_AkaliTD", "Akali (TD)", 5, ["True Damage", "Freestyle"], ApCarry),
    c("TFT19_Aphelios", "Aphelios", 5, ["Heartsteel", "Trickshot"], AdCarry),
    c("TFT19_DrMundo", "Dr. Mundo", 5, ["Record Mogul", "Manager"], Frontline),
    c("TFT19_Gwen", "Gwen", 5, ["Ionic Spark", "Melodic Heart"], ApCarry),
    c("TFT19_Janna", "Janna", 5, ["Windblessed", "Gu Feng", "Prodigy"], Utility),
    c("TFT19_LeeSin", "Lee Sin", 5, ["Gu Feng", "Slayer"], AdCarry),
    c("TFT19_MissFortune", "Miss Fortune", 5, ["8-Bit", "Hitmaker"], AdCarry),
    c(
      "TFT19_Mordekaiser",
      "Mordekaiser",
      5,
      ["Pentakill", "Frontman"],
      Frontline,
    ),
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
    "Spear of Shojin",
    "Guinsoo's Rageblade",
    "Archangel's Staff",
  ])
}

/// Verified TFT Set 19: Prismatic Tour trait breakpoints.
pub fn trait_breakpoints(trait_name: String) -> List(Int) {
  case trait_name {
    "Collab" -> [3, 5, 7]
    "Heartsteel" -> [1, 3, 5, 7]
    "True Damage" -> [3, 5, 6]
    "K/DA" -> [3, 5, 7, 10]
    "Pentakill" -> [3, 5, 7]
    "Ionic Spark" -> [3, 5, 7, 10]
    "Rock" -> [3, 4, 5, 7]
    "Classical" -> [2, 4, 6]
    "Beach Pop" -> [2, 4, 6, 8]
    "Hyperpop" -> [2, 3, 4, 5]
    "Illbeats" -> [2, 3, 4]
    "Jazz" -> [2, 3, 4]
    "Gu Feng" -> [2, 3, 4]
    "Choreographer" -> [2, 3, 4, 5]
    "Encore" | "Hitmaker" -> [2, 4]
    "EDM" -> [2]
    "R&B" -> [1, 2]
    "Manager" -> [2, 3]
    "Producer"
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

/// Deterministic breakpoint-aware synergy solver that evaluates the best
/// 3-of-5 (or all-5 when synergy is stronger) Collab subset, builds a full
/// Level 8 Tempo board and a full 10-unit Level 10 Sona Capstone board with
/// Producer trait optimization.
pub fn build_custom_comps(
  selected_collab_ids: List(String),
) -> List(CustomCollabComp) {
  let pool = set19_collab_pool()
  let selected =
    list.filter(pool, fn(u) { list.contains(selected_collab_ids, u.unit_id) })

  case selected {
    [] -> []
    units -> {
      // Pick the highest-synergy Collab subset (best 3-of-N vs all-N)
      let best_collab = pick_best_collab_subset(units)
      let best_collab_ids = list.map(best_collab, fn(u) { u.unit_id })
      let primary_carry = pick_primary_carry(best_collab)
      let remaining =
        list.filter(pool, fn(u) { !list.contains(best_collab_ids, u.unit_id) })

      // Level 8 Tempo board: fill to 8 total units using breakpoint-completing supports
      let tempo_needed = int.max(1, 8 - list.length(best_collab))
      let tempo_supports =
        pick_breakpoint_supports(best_collab, remaining, tempo_needed, [])
      let all_tempo = list.append(best_collab, tempo_supports)
      let tempo_traits = count_traits(all_tempo, list.length(best_collab), "")

      let main_trait = case tempo_traits {
        [TraitCount("Collab", _), TraitCount(second, _), ..] -> second
        [TraitCount(first, _), ..] -> first
        [] -> "Collab"
      }

      let subset_note = case list.length(best_collab) < list.length(units) {
        True ->
          "Selected best "
          <> int.to_string(list.length(best_collab))
          <> " of "
          <> int.to_string(list.length(units))
          <> " Collab units for peak trait synergy. "
        False -> ""
      }

      let tempo_comp =
        CustomCollabComp(
          id: "collab_tempo_" <> string.lowercase(primary_carry.name),
          name: "Collab " <> main_trait <> " " <> primary_carry.name,
          archetype_label: "Fast 8 Collab Tempo ("
            <> int.to_string(list.length(all_tempo))
            <> " Units)",
          primary_carry_id: primary_carry.unit_id,
          primary_carry_name: primary_carry.name,
          collab_units: best_collab,
          support_units: tempo_supports,
          active_traits: tempo_traits,
          carry_bis: primary_carry.bis_items,
          sona_unlock_note: subset_note
            <> "Field "
            <> int.to_string(list.length(best_collab))
            <> " Collab units early to stack 20 combat inspirations for 7-cost Sona.",
        )

      // Level 10 Sona Capstone board: full 10 units (best_collab + supports + 7-cost Sona)
      let cap_needed_non_sona = int.max(1, 9 - list.length(best_collab))
      let cap_non_sona_supports =
        pick_breakpoint_supports(
          best_collab,
          remaining,
          cap_needed_non_sona,
          [],
        )
      let cap_board_without_sona =
        list.append(best_collab, cap_non_sona_supports)
      let producer_trait = pick_producer_trait(cap_board_without_sona)
      let cap_supports = list.append(cap_non_sona_supports, [sona_capstone()])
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
          carry_bis: sona_capstone().bis_items,
          sona_unlock_note: subset_note
            <> "Level 10 (10 units): Unlock Sona after 20 Collab inspirations; Sona Producer features "
            <> producer_trait
            <> " (+1 trait breakpoint).",
        )

      [tempo_comp, sona_cap_comp]
    }
  }
}

/// Evaluates all 3-unit subsets (when 4+ Collab units are entered) against the
/// full selected set and picks whichever maximizes trait synergy & breakpoints.
pub fn pick_best_collab_subset(
  selected: List(CollabCandidate),
) -> List(CollabCandidate) {
  case list.length(selected) <= 3 {
    True -> selected
    False -> {
      let triples = combinations_of_3(selected)
      let candidates = [selected, ..triples]
      let ranked =
        candidates
        |> list.map(fn(sub) { #(score_collab_subset(sub), sub) })
        |> list.sort(fn(a, b) { int.compare(b.0, a.0) })
      case ranked {
        [#(_, best), ..] -> best
        [] -> selected
      }
    }
  }
}

fn score_collab_subset(subset: List(CollabCandidate)) -> Int {
  let n = list.length(subset)
  let collab_bp = active_breakpoint("Collab", n)
  let counts = raw_trait_counts(subset)
  let shared_synergy =
    dict.to_list(counts)
    |> list.fold(0, fn(acc, pair) {
      let #(t, cnt) = pair
      let bp = active_breakpoint(t, cnt)
      let overlap_pts = case cnt >= 2 {
        True -> cnt * 8
        False -> 0
      }
      acc + bp * 6 + overlap_pts
    })
  let balance_bonus = case has_frontline(subset) && has_carry(subset) {
    True -> 10
    False -> 0
  }
  let avg_cost_pts =
    list.fold(subset, 0, fn(acc, u) { acc + u.cost }) * 2 / int.max(1, n)
  // 5-Collab only beats a tight 3-unit synergy core when it actually hits 5 Collab + strong overlaps
  let collab_pts = case collab_bp >= 5 {
    True -> 16
    False ->
      case collab_bp >= 3 {
        True -> 12
        False -> 0
      }
  }
  collab_pts + shared_synergy + balance_bonus + avg_cost_pts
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
/// prioritizing traits where +1 unlocks a higher Set 19 breakpoint.
pub fn pick_producer_trait(board: List(CollabCandidate)) -> String {
  let counts = raw_trait_counts(board)
  let ranked =
    dict.to_list(counts)
    |> list.filter(fn(pair) { pair.0 != "Collab" && pair.0 != "Producer" })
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

fn has_carry(units: List(CollabCandidate)) -> Bool {
  list.any(units, fn(u) { u.role == ApCarry || u.role == AdCarry })
}

fn pick_breakpoint_supports(
  current_board: List(CollabCandidate),
  candidates: List(CollabCandidate),
  needed: Int,
  acc: List(CollabCandidate),
) -> List(CollabCandidate) {
  case needed <= 0 || candidates == [] {
    True -> list.reverse(acc)
    False -> {
      let current_counts = raw_trait_counts(current_board)
      let need_frontline = !has_frontline(current_board)

      let best =
        candidates
        |> list.map(fn(u) {
          let score = score_support_candidate(u, current_counts, need_frontline)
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
          pick_breakpoint_supports(next_board, next_candidates, needed - 1, [
            picked,
            ..acc
          ])
        }
        [] -> list.reverse(acc)
      }
    }
  }
}

fn score_support_candidate(
  u: CollabCandidate,
  current_counts: dict.Dict(String, Int),
  need_frontline: Bool,
) -> Int {
  let trait_score =
    list.fold(u.traits, 0, fn(sum, t) {
      let before = case dict.get(current_counts, t) {
        Ok(n) -> n
        Error(_) -> 0
      }
      let after = before + 1
      let bp_before = active_breakpoint(t, before)
      let bp_after = active_breakpoint(t, after)
      let completion_bonus = case bp_after > bp_before {
        // Huge bonus for completing an actual Set 19 breakpoint (e.g. 2->3 True Damage / Heartsteel)
        True -> 12 + bp_after * 2
        False ->
          case before > 0 {
            // Moderate progress toward a 3-piece breakpoint
            True -> 4
            False -> 0
          }
      }
      sum + completion_bonus
    })

  let role_bonus = case u.role, need_frontline {
    Frontline, True -> 6
    Frontline, False -> 1
    _, _ -> 0
  }

  trait_score + role_bonus + u.cost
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
    ApCarry | AdCarry -> 20
    Frontline -> 8
    Utility -> 4
  }
  role_weight + u.cost * 3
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
