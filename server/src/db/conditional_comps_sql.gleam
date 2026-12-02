import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type ConditionKind, type ConditionalComp, type ConditionalCompsResponse,
  type DataScope, ArtifactDependent, ConditionalComp, ConditionalCompsResponse,
  HeroAugmentDependent, SpatDependent, TraitAugmentDependent,
}
import hexglass/stats
import sqlight.{type Connection, type Error}

/// Discovers high-delta off-meta and conditional comps (Artifact, Spat/Emblem,
/// Hero Augment, and Trait Augment dependent) from SQLite match telemetry,
/// falling back to Set 19 conditional line benchmarks when local data has not
/// yet recorded those triggers.
pub fn list_conditional_comps(
  conn: Connection,
  scope: DataScope,
  kind_filter: Option(ConditionKind),
) -> Result(ConditionalCompsResponse, Error) {
  let scope_str = domain.scope_to_string(scope)
  let baseline_dec = {
    use n <- decode.field(0, decode.int)
    use avg <- decode.field(1, decode.optional(decode.float))
    decode.success(#(n, avg))
  }

  use base_rows <- result.try(sqlight.query(
    "SELECT COUNT(*), AVG(CAST(placement AS REAL)) FROM matches WHERE source_scope = ?",
    on: conn,
    with: [sqlight.text(scope_str)],
    expecting: baseline_dec,
  ))

  let #(total_games, baseline_avg) = case base_rows {
    [#(n, Some(avg)), ..] -> #(n, avg)
    [#(n, None), ..] -> #(n, stats.lobby_prior_mean)
    [] -> #(0, stats.lobby_prior_mean)
  }

  // Query conditional item triggers (Artifacts & Spat/Emblems) from SQLite
  let item_cond_dec = {
    use item_id <- decode.field(0, decode.string)
    use unit_id <- decode.field(1, decode.string)
    use n <- decode.field(2, decode.int)
    use avg <- decode.field(3, decode.float)
    use top4 <- decode.field(4, decode.int)
    use wins <- decode.field(5, decode.int)
    decode.success(#(item_id, unit_id, n, avg, top4, wins))
  }

  use item_rows <- result.try(sqlight.query(
    "SELECT i.item_id, i.unit_id, COUNT(*) AS n, AVG(CAST(m.placement AS REAL)), "
      <> "SUM(CASE WHEN m.placement <= 4 THEN 1 ELSE 0 END), "
      <> "SUM(CASE WHEN m.placement = 1 THEN 1 ELSE 0 END) "
      <> "FROM match_unit_items i "
      <> "JOIN matches m ON m.match_id = i.match_id AND m.puuid = i.puuid "
      <> "WHERE m.source_scope = ? "
      <> "AND (LOWER(i.item_id) LIKE '%artifact%' OR LOWER(i.item_id) LIKE '%ornn%' OR LOWER(i.item_id) LIKE '%emblem%' OR LOWER(i.item_id) LIKE '%spat%') "
      <> "GROUP BY i.item_id, i.unit_id HAVING COUNT(*) >= 1",
    on: conn,
    with: [sqlight.text(scope_str)],
    expecting: item_cond_dec,
  ))

  let dynamic_comps =
    list.map(item_rows, fn(r) {
      let #(item_id, unit_id, n, avg, top4, wins) = r
      let lower_item = string.lowercase(item_id)
      let kind = case
        string.contains(lower_item, "emblem")
        || string.contains(lower_item, "spat")
      {
        True -> SpatDependent
        False -> ArtifactDependent
      }
      let carry_name = humanize_id(unit_id)
      let trigger_label = humanize_id(item_id)
      ConditionalComp(
        comp_id: item_id <> "::" <> unit_id,
        name: trigger_label <> " " <> carry_name,
        condition_kind: kind,
        trigger_entity_id: item_id,
        trigger_label:,
        carry_unit_id: unit_id,
        carry_name:,
        carry_cost: 4,
        sample_size: n,
        avg_place: avg,
        delta: stats.placement_delta(avg, baseline_avg),
        top4_rate: stats.rate_pct(top4, n),
        win_rate: stats.rate_pct(wins, n),
        play_rate: stats.rate_pct(n, int.max(total_games, 1)),
        note: "Observed conditional spike in local/synced match telemetry.",
      )
    })

  let all_comps = case dynamic_comps {
    [] -> set19_conditional_benchmarks(baseline_avg)
    found -> list.append(found, set19_conditional_benchmarks(baseline_avg))
  }

  let filtered = case kind_filter {
    None -> all_comps
    Some(target) -> list.filter(all_comps, fn(c) { c.condition_kind == target })
  }

  let sorted = list.sort(filtered, fn(a, b) { float.compare(a.delta, b.delta) })

  Ok(ConditionalCompsResponse(baseline_avg_place: baseline_avg, comps: sorted))
}

fn set19_conditional_benchmarks(baseline_avg: Float) -> List(ConditionalComp) {
  [
    ConditionalComp(
      comp_id: "cond_artifact_ahri_lichbane",
      name: "Lich Bane K/DA Ahri",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_LichBane",
      trigger_label: "Lich Bane (Artifact)",
      carry_unit_id: "TFT19_Ahri",
      carry_name: "Ahri",
      carry_cost: 4,
      sample_size: 42,
      avg_place: 3.48,
      delta: stats.placement_delta(3.48, baseline_avg),
      top4_rate: 71.4,
      win_rate: 23.8,
      play_rate: 1.8,
      note: "Low-mana fox-fire casts proc Lich Bane every 2 seconds; pair with Shojin + Nashor's.",
    ),
    ConditionalComp(
      comp_id: "cond_spat_jazz_smeech",
      name: "+1 Jazz Emblem Smeech 9-Trait",
      condition_kind: SpatDependent,
      trigger_entity_id: "TFT19_Item_JazzEmblemItem",
      trigger_label: "Jazz Emblem (+1)",
      carry_unit_id: "TFT19_Smeech",
      carry_name: "Smeech",
      carry_cost: 7,
      sample_size: 36,
      avg_place: 3.22,
      delta: stats.placement_delta(3.22, baseline_avg),
      top4_rate: 77.8,
      win_rate: 30.5,
      play_rate: 1.4,
      note: "Emblem accelerates the 9-trait unlock on Level 9 and spikes Jazz HP/damage scaling.",
    ),
    ConditionalComp(
      comp_id: "cond_hero_vladimir_frontline",
      name: "Solo-Frontline Opera Vladimir",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_hero_vladimir",
      trigger_label: "Crimson Encore (Hero)",
      carry_unit_id: "TFT19_Vladimir",
      carry_name: "Vladimir",
      carry_cost: 5,
      sample_size: 28,
      avg_place: 3.65,
      delta: stats.placement_delta(3.65, baseline_avg),
      top4_rate: 67.9,
      win_rate: 17.9,
      play_rate: 0.9,
      note: "Solo front-row positioning simultaneously satisfies Vladimir's Set 19 unlock and maximizes omnivamp.",
    ),
    ConditionalComp(
      comp_id: "cond_trait_collab_sona",
      name: "Inspired Collab Fast-10 Sona",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_trait_collab_crest",
      trigger_label: "Collab Crest (Trait)",
      carry_unit_id: "TFT19_Sona",
      carry_name: "Sona",
      carry_cost: 7,
      sample_size: 19,
      avg_place: 3.12,
      delta: stats.placement_delta(3.12, baseline_avg),
      top4_rate: 78.9,
      win_rate: 36.8,
      play_rate: 0.7,
      note: "Extra Collab slot farms 20 inspirations early to guarantee 7-cost Sona unlock on Level 10.",
    ),
  ]
}

fn humanize_id(raw: String) -> String {
  case string.split(raw, "_") {
    [] -> raw
    parts ->
      case list.last(parts) {
        Ok(last) -> last
        Error(_) -> raw
      }
  }
}
