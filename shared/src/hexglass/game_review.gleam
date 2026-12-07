import gleam/int
import gleam/list
import gleam/string
import hexglass/domain.{type MatchHistoryEntry, type MatchHistoryUnit}
import hexglass/player_review

pub type VerdictTone {
  VerdictGood
  VerdictWarn
  VerdictBad
}

pub type ReviewFinding {
  ReviewFinding(
    category: String,
    tone: VerdictTone,
    title: String,
    detail: String,
  )
}

pub type GameReviewReport {
  GameReviewReport(
    match_id: String,
    placement: Int,
    estimated_level: Int,
    board_gold_value: Int,
    econ_grade: String,
    econ_verdict: String,
    has_anti_heal: Bool,
    has_shred_sunder: Bool,
    carry_item_verdict: String,
    tempo_verdict: String,
    contested_summary: String,
    pivot_options: List(String),
    max_cap_notes: List(String),
    item_audit_warnings: List(String),
    findings: List(ReviewFinding),
  )
}

/// Evaluates a single completed match on Economy (10g-50g interest breakpoints),
/// Itemization (Shred/Sunder, Anti-Heal, 3-item carry fit, un-transferred holders),
/// Stage Tempo (3-2 L6, 4-1 L7, 4-2 L8, 5-2 L9), Contested/Pivot options (2-3
/// viable lines for Riot decision-diversity), and Level 9/10 Max-Cap audit.
pub fn review_match(entry: MatchHistoryEntry) -> GameReviewReport {
  let est_level = int.max(1, list.length(entry.units))
  let gold_val = player_review.board_gold_value(entry.units)
  let high_cost_cnt = list.count(entry.units, fn(u) { u.cost >= 4 })
  let five_plus_cnt = list.count(entry.units, fn(u) { u.cost >= 5 })
  let upgraded_cnt = list.count(entry.units, fn(u) { u.star_level >= 2 })

  let has_anti_heal =
    list.any(entry.units, fn(u) {
      list.any(u.items, player_review.is_anti_heal_item)
    })
  let has_shred =
    list.any(entry.units, fn(u) {
      list.any(u.items, player_review.is_shred_or_sunder_item)
    })
  let full_carries =
    list.filter(entry.units, fn(u) {
      list.length(u.items) >= 3 && u.star_level >= 2
    })

  // Economy verdict (interest-breakpoint discipline)
  let #(econ_grade, econ_tone, econ_verdict) = case
    gold_val >= 60 && high_cost_cnt >= 3,
    gold_val >= 42 || high_cost_cnt >= 2
  {
    True, _ -> #(
      "S",
      VerdictGood,
      "Strong 50g interest discipline ("
        <> int.to_string(gold_val)
        <> "g board value with "
        <> int.to_string(high_cost_cnt)
        <> " high-cost units).",
    )
    False, True -> #(
      "B",
      VerdictWarn,
      "Solid mid-game economy ("
        <> int.to_string(gold_val)
        <> "g board), but holding 50g interest one stage longer unlocks higher cap.",
    )
    False, False -> #(
      "D",
      VerdictBad,
      "Low board value ("
        <> int.to_string(gold_val)
        <> "g) — avoid rolling below 30g-50g interest breakpoints before Stage 4-2.",
    )
  }

  // Itemization verdict (Shred/Sunder + Anti-Heal + 3-item carry)
  let #(item_tone, carry_item_verdict) = case
    has_shred,
    has_anti_heal,
    full_carries
  {
    True, True, [_, ..] -> #(
      VerdictGood,
      "Complete itemization: Shred/Sunder + Anti-Heal active alongside a 3-item 2*+ carry.",
    )
    False, _, _ -> #(
      VerdictWarn,
      "Missing Shred/Sunder (Last Whisper, Evenshroud, Ionic Spark, or Statikk Shiv) — frontline tanks stall your carry.",
    )
    True, False, _ -> #(
      VerdictWarn,
      "Missing Anti-Heal (Morellonomicon, Sunfire Cape, or Red Buff) — healing frontlines outlast late fights.",
    )
    True, True, [] -> #(
      VerdictWarn,
      "Utility items covered, but no 2*+ unit held 3 completed items; concentrate carry BiS earlier.",
    )
  }

  // Tempo verdict (stage level breakpoints: 3-2 L6, 4-1 L7, 4-2 L8, 5-2 L9)
  let #(tempo_tone, tempo_verdict) = case
    est_level >= 9 && upgraded_cnt >= 6,
    est_level >= 8 && upgraded_cnt >= 4
  {
    True, _ -> #(
      VerdictGood,
      "On-pace Fast 9/10 tempo (Lvl "
        <> int.to_string(est_level)
        <> " with "
        <> int.to_string(upgraded_cnt)
        <> " upgraded units).",
    )
    False, True -> #(
      VerdictGood,
      "Met 4-2 Level 8 benchmark (Lvl "
        <> int.to_string(est_level)
        <> ", "
        <> int.to_string(upgraded_cnt)
        <> " 2*+ units); push 9 on 5-2 with 40+ HP.",
    )
    False, False -> #(
      VerdictBad,
      "Behind stage tempo (ended Lvl "
        <> int.to_string(est_level)
        <> ", "
        <> int.to_string(upgraded_cnt)
        <> " 2*+ units) — hit Lvl 6 at 3-2 and Lvl 8 at 4-2 to preserve HP.",
    )
  }

  // T-062: Contested carry detection & 2-3 pivot options
  let one_star_itemized_carries =
    list.filter(entry.units, fn(u) {
      u.cost >= 4 && u.star_level == 1 && list.length(u.items) >= 2
    })
  let contested_summary = case one_star_itemized_carries, entry.placement >= 5 {
    [c, ..], _ ->
      c.name
      <> " stayed 1* with "
      <> int.to_string(list.length(c.items))
      <> " items — strong signal of a contested 4-cost rolldown or late Level 8 timing."
    [], True ->
      "Bot-4 finish ("
      <> int.to_string(entry.placement)
      <> "th) — scout Stage 3-5/4-1 before committing and keep an open secondary carry angle."
    [], False ->
      "Core carries hit 2* cleanly — keep flexible pivot options ready when lobbies contest your opener."
  }
  let pivot_options = suggest_pivot_options(entry.units)

  // T-062: Max-Cap & Trait audit
  let max_cap_notes = build_max_cap_notes(entry, est_level, five_plus_cnt)

  // T-062: Un-transferred <= 2-cost item holder audit
  let item_audit_warnings =
    build_item_audit_warnings(entry.units, est_level, has_shred, has_anti_heal)

  let findings = [
    ReviewFinding(
      "ECONOMY",
      econ_tone,
      "Interest Breakpoints & Board Cap",
      econ_verdict,
    ),
    ReviewFinding(
      "ITEMS",
      item_tone,
      "Shred / Sunder, Anti-Heal & Carry BiS",
      carry_item_verdict,
    ),
    ReviewFinding(
      "TEMPO",
      tempo_tone,
      "Stage Level & Board-Strength Curve",
      tempo_verdict,
    ),
  ]

  GameReviewReport(
    match_id: entry.match_id,
    placement: entry.placement,
    estimated_level: est_level,
    board_gold_value: gold_val,
    econ_grade: econ_grade,
    econ_verdict: econ_verdict,
    has_anti_heal: has_anti_heal,
    has_shred_sunder: has_shred,
    carry_item_verdict: carry_item_verdict,
    tempo_verdict: tempo_verdict,
    contested_summary: contested_summary,
    pivot_options: pivot_options,
    max_cap_notes: max_cap_notes,
    item_audit_warnings: item_audit_warnings,
    findings: findings,
  )
}

fn suggest_pivot_options(units: List(MatchHistoryUnit)) -> List(String) {
  let all_items =
    units
    |> list.flat_map(fn(u) { u.items })
    |> list.map(string.lowercase)
  let ap_bias =
    list.any(all_items, fn(i) {
      string.contains(i, "shojin")
      || string.contains(i, "jeweled")
      || string.contains(i, "archangel")
      || string.contains(i, "rabadon")
      || string.contains(i, "nashor")
    })
  let ad_bias =
    list.any(all_items, fn(i) {
      string.contains(i, "infinity")
      || string.contains(i, "last whisper")
      || string.contains(i, "rageblade")
      || string.contains(i, "deathblade")
    })
  case ap_bias, ad_bias {
    True, False -> [
      "Choreographer Ahri (Fast 8 Heartsteel/Jazz) — uses Shojin / Jeweled Gauntlet / Striker's cleanly.",
      "Hyperpop Ziggs into Teemo (Lvl 5 reroll) — best AP line when early Ziggs/Kobuko copies are natural.",
      "Collab Fast-10 Producer Sona — caps highest with mana/AP items if you high-roll Econ.",
    ]
    False, True -> [
      "Classical Jhin + Vladimir (Fast 8) — uses IE / Last Whisper / Deathblade and caps with Galio or Smeech.",
      "Ionic Spark Jinx + Shyvana (Fast 8 AD) — flexible uncontested pivot with AS/crit slams.",
      "Gu Feng Xayah + Wukong (Fast 8 Hitmaker) — strong secondary AD carry angle.",
    ]
    _, _ -> [
      "Jazz Smeech 9-Trait Flex (Fast 9/10) — absorbs mixed fighter, AP, and tank slams.",
      "Classical Jhin + Vladimir Duo-Carry — splits AD and AP items cleanly inside the same shell.",
      "Collab Flex into Level 10 Producer Sona — flexible capstone when lobby tempo is moderate.",
    ]
  }
}

fn build_max_cap_notes(
  entry: MatchHistoryEntry,
  est_level: Int,
  five_plus_cnt: Int,
) -> List(String) {
  let level_note = case est_level >= 9 {
    True ->
      "Reached Level "
      <> int.to_string(est_level)
      <> " (5-cost odds 10% at Lvl 9 / 25% at Lvl 10) with "
      <> int.to_string(five_plus_cnt)
      <> " 5g/7g cap units."
    False ->
      "Ended at Level "
      <> int.to_string(est_level)
      <> " — pushing Level 9 on 5-2 unlocks 10% 5-cost shop odds and 7-cost cap lines."
  }
  let cap_unit_note = case five_plus_cnt >= 2 {
    True ->
      "High late-game board cap ("
      <> int.to_string(five_plus_cnt)
      <> " 5-cost/7-cost units fielded)."
    False ->
      "Only "
      <> int.to_string(five_plus_cnt)
      <> " 5g/7g unit(s) fielded — swap 1-cost trait bots for 5-cost utility (Janna, Mordekaiser, Gwen) on Stage 5."
  }
  let trait_note = case list.length(entry.traits) >= 3 {
    True ->
      int.to_string(list.length(entry.traits))
      <> " active traits contributing combat stats; verify every trait hits an exact Set 19 breakpoint."
    False ->
      "Narrow trait web ("
      <> int.to_string(list.length(entry.traits))
      <> " active traits) — splash 2-piece utility traits (Bodyguard, Frontman, Encore, Prodigy) on Level 8-9."
  }
  [level_note, cap_unit_note, trait_note]
}

fn build_item_audit_warnings(
  units: List(MatchHistoryUnit),
  est_level: Int,
  has_shred: Bool,
  has_anti_heal: Bool,
) -> List(String) {
  let stuck_holders =
    list.filter_map(units, fn(u) {
      case
        est_level >= 7
        && u.cost <= 2
        && u.star_level < 3
        && list.length(u.items) >= 2
      {
        True ->
          Ok(
            u.name
            <> " ("
            <> int.to_string(u.cost)
            <> "-cost "
            <> int.to_string(u.star_level)
            <> "*) still holds "
            <> int.to_string(list.length(u.items))
            <> " items late — transfer onto a 4g/5g carry or 3* reroll unit.",
          )
        False -> Error(Nil)
      }
    })
  let shred_warn = case has_shred {
    True -> []
    False -> [
      "No Shred or Sunder item detected — add Last Whisper, Evenshroud, Ionic Spark, or Statikk Shiv.",
    ]
  }
  let heal_warn = case has_anti_heal {
    True -> []
    False -> [
      "No Anti-Heal item detected — add Morellonomicon, Sunfire Cape, or Red Buff by Stage 4.",
    ]
  }
  list.flatten([stuck_holders, shred_warn, heal_warn])
}
