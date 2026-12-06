import db/demo
import db/scoped_queries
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
import hexglass/set19_catalog
import hexglass/stats
import hexglass/unit_intel
import sqlight.{type Connection, type Error}

/// Discovers high-delta off-meta and conditional comps (Artifact, Spat/Emblem,
/// Hero Augment, and Trait Augment dependent) from SQLite match telemetry,
/// merged with the Set 19 conditional benchmark catalog (play tips, early
/// artifact/emblem holders, and paired 2-item BiS).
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
    "SELECT COUNT(*), AVG(CAST(m.placement AS REAL)) FROM matches m WHERE m.source_scope = ? AND "
      <> scoped_queries.visible_rows_sql("m")
      <> " AND "
      <> demo.live_rows_only("m"),
    on: conn,
    with: [sqlight.text(scope_str)],
    expecting: baseline_dec,
  ))

  let #(total_games, baseline_avg) = case base_rows {
    [#(n, Some(avg)), ..] -> #(n, avg)
    [#(n, None), ..] -> #(n, stats.lobby_prior_mean)
    [] -> #(0, stats.lobby_prior_mean)
  }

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
      <> "WHERE m.source_scope = ? AND "
      <> scoped_queries.visible_rows_sql("m")
      <> " AND "
      <> demo.live_rows_only("m")
      <> " AND (LOWER(i.item_id) LIKE '%artifact%' OR LOWER(i.item_id) LIKE '%ornn%' OR LOWER(i.item_id) LIKE '%emblem%' OR LOWER(i.item_id) LIKE '%spat%') "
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
      // T-119: real names, cost and role BiS from the catalog; early holders
      // are other cheap units seen holding the same item, if any.
      let holder =
        list.find(unit_intel.all_set19_units(), fn(u) { u.unit_id == unit_id })
      let #(carry_name, carry_cost, role_bis) = case holder {
        Ok(u) -> #(u.name, u.cost, list.take(u.bis_items, 2))
        Error(_) -> #(humanize_id(unit_id), 0, [])
      }
      let trigger_label = case
        list.find(set19_catalog.all_set19_items(), fn(i) {
          string.lowercase(i.api_name) == lower_item
        })
      {
        Ok(found) -> found.name
        Error(_) -> humanize_id(item_id)
      }
      let early_holders =
        item_rows
        |> list.filter(fn(other) { other.0 == item_id && other.1 != unit_id })
        |> list.filter_map(fn(other) {
          case
            list.find(unit_intel.all_set19_units(), fn(u) {
              u.unit_id == other.1
            })
          {
            Ok(u) if u.cost <= 3 -> Ok(u.name)
            _ -> Error(Nil)
          }
        })
        |> list.take(3)
      ConditionalComp(
        comp_id: item_id <> "::" <> unit_id,
        name: trigger_label <> " " <> carry_name,
        condition_kind: kind,
        trigger_entity_id: item_id,
        trigger_label:,
        carry_unit_id: unit_id,
        carry_name:,
        carry_cost:,
        sample_size: n,
        avg_place: avg,
        delta: stats.placement_delta(avg, baseline_avg),
        top4_rate: stats.rate_pct(top4, n),
        win_rate: stats.rate_pct(wins, n),
        play_rate: stats.rate_pct(n, int.max(total_games, 1)),
        note: "Measured from matches where "
          <> carry_name
          <> " held "
          <> trigger_label
          <> ".",
        paired_bis_items: role_bis,
        early_holders:,
        play_tips: [
          "Slam the trigger item on an early holder on Stage 2 to preserve HP.",
          "Transfer onto " <> carry_name <> " on your Level 8 rolldown.",
        ],
      )
    })

  // T-120: hand-written comps carry measured stats, or n = 0 (editorial).
  let authored =
    set19_conditional_benchmarks(baseline_avg)
    |> list.map(measure(_, item_rows, baseline_avg, total_games))
  let all_comps = list.append(dynamic_comps, authored)

  let filtered = case kind_filter {
    None -> all_comps
    Some(target) -> list.filter(all_comps, fn(c) { c.condition_kind == target })
  }

  let sorted = list.sort(filtered, fn(a, b) { float.compare(a.delta, b.delta) })

  Ok(ConditionalCompsResponse(
    baseline_games: total_games,
    baseline_avg_place: baseline_avg,
    comps: sorted,
  ))
}

/// T-120: replaces an authored comp's stats with the ledger rows for its
/// trigger item on its carry. With no rows, every stat is 0 (n = 0) and the
/// client shows the comp as EDITORIAL. Augment-triggered comps stay editorial
/// until augment ledger rows exist for them.
fn measure(
  comp: ConditionalComp,
  item_rows: List(#(String, String, Int, Float, Int, Int)),
  baseline_avg: Float,
  total_games: Int,
) -> ConditionalComp {
  let trigger = string.lowercase(comp.trigger_entity_id)
  case
    list.find(item_rows, fn(r) {
      string.lowercase(r.0) == trigger && r.1 == comp.carry_unit_id
    })
  {
    Ok(#(_, _, n, avg, top4, wins)) ->
      ConditionalComp(
        ..comp,
        sample_size: n,
        avg_place: avg,
        delta: stats.placement_delta(avg, baseline_avg),
        top4_rate: stats.rate_pct(top4, n),
        win_rate: stats.rate_pct(wins, n),
        play_rate: stats.rate_pct(n, int.max(total_games, 1)),
      )
    Error(_) ->
      ConditionalComp(
        ..comp,
        sample_size: 0,
        avg_place: 0.0,
        delta: 0.0,
        top4_rate: 0.0,
        win_rate: 0.0,
        play_rate: 0.0,
      )
  }
}

fn set19_conditional_benchmarks(baseline_avg: Float) -> List(ConditionalComp) {
  [
    // --- Artifact-Dependent Comps ---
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
      paired_bis_items: ["Spear of Shojin", "Nashor's Tooth"],
      early_holders: ["Zoe", "Seraphine", "Lux"],
      play_tips: [
        "Stage 2-3: Hold Lich Bane + Shojin on Zoe or unlocked Seraphine to win-streak.",
        "Stage 4-2: Roll at Level 8 for Ahri 2* + Leona 2* and 5/7 K/DA.",
        "Stage 5+: Cap around 5-cost K/DA Akali once you hit 12 K/DA star levels.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_syndra_manazane",
      name: "Manazane Classical Syndra",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT4_Item_OrnnMuramana",
      trigger_label: "Manazane (Artifact)",
      carry_unit_id: "TFT19_Syndra",
      carry_name: "Syndra",
      carry_cost: 3,
      sample_size: 38,
      avg_place: 3.55,
      delta: stats.placement_delta(3.55, baseline_avg),
      top4_rate: 68.4,
      win_rate: 21.1,
      play_rate: 1.5,
      note: "Instant triple-cast opening ramps Syndra's scaling orbs before enemy frontline stabilizes.",
      paired_bis_items: ["Jeweled Gauntlet", "Rabadon's Deathcap"],
      early_holders: ["Ziggs", "Karthus", "Lux"],
      play_tips: [
        "Stage 2: Play Classical/Arcanist opener and hold Manazane on Ziggs or Lux.",
        "Stage 3-5 / 4-1: Slow-roll at Level 7 for Syndra 3* and Galio 3*.",
        "Stage 5+: Add Vladimir + Thresh for 4/6 Classical frontline.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_ezreal_rfc",
      name: "Rapid Firecannon Heartsteel Ezreal",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_RapidFirecannon",
      trigger_label: "Rapid Firecannon (Artifact)",
      carry_unit_id: "TFT19_Ezreal",
      carry_name: "Ezreal",
      carry_cost: 2,
      sample_size: 46,
      avg_place: 3.41,
      delta: stats.placement_delta(3.41, baseline_avg),
      top4_rate: 73.9,
      win_rate: 26.1,
      play_rate: 2.1,
      note: "Extra attack range that grows on every kill keeps Ezreal 3* safe in the corner while he cleans up the backline.",
      paired_bis_items: ["Infinity Edge", "Last Whisper"],
      early_holders: ["Varus", "Ashe", "Tristana"],
      play_tips: [
        "Stage 2: Hold Rapid Firecannon on Varus or Ezreal 1* while banking to 50g.",
        "Stage 3-2: Slow-roll at Level 6 for Ezreal 3* and Sett/K'Sante frontline.",
        "Stage 5+: Push Level 8/9 for 7 Heartsteel and Aphelios secondary carry.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_jinx_fishbones",
      name: "Fishbones Ionic Spark Jinx",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_Fishbones",
      trigger_label: "Fishbones (Artifact)",
      carry_unit_id: "TFT19_Jinx",
      carry_name: "Jinx",
      carry_cost: 4,
      sample_size: 31,
      avg_place: 3.62,
      delta: stats.placement_delta(3.62, baseline_avg),
      top4_rate: 67.7,
      win_rate: 19.4,
      play_rate: 1.2,
      note: "Doubled range + random backline snipes bypass enemy main tanks in Hitmaker/Ionic lines.",
      paired_bis_items: ["Guinsoo's Rageblade", "Infinity Edge"],
      early_holders: ["Yunara", "Tristana", "Draven"],
      play_tips: [
        "Stage 2-3: Hold Fishbones + Rageblade on Yunara or Tristana.",
        "Stage 4-2: Roll at Level 8 for Jinx 2* + Shyvana 2* + 5 Ionic Spark.",
        "Build Evenshroud or Last Whisper on frontline so backline snipes one-shot.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_leona_moguls",
      name: "Mogul's Mail Bodyguard Leona",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_MogulsMail",
      trigger_label: "Mogul's Mail (Artifact)",
      carry_unit_id: "TFT19_Leona",
      carry_name: "Leona",
      carry_cost: 4,
      sample_size: 29,
      avg_place: 3.74,
      delta: stats.placement_delta(3.74, baseline_avg),
      top4_rate: 65.5,
      win_rate: 17.2,
      play_rate: 1.1,
      note: "Bodyguard keeps Leona alive long enough to max Mogul's Mail resist stacks, and full stacks pay out gold every fight.",
      paired_bis_items: ["Warmog's Armor", "Gargoyle Stoneplate"],
      early_holders: ["Lillia", "Kennen", "Jax"],
      play_tips: [
        "Stage 2-3: Slam Mogul's Mail on Lillia or Jax with 2/4 Bodyguard.",
        "Pair with Ionic Spark on a secondary tank to shred enemy MR.",
        "Stage 4-2: Transfer onto Leona 2* and back with Ahri 2* for cleanup.",
      ],
    ),
    // --- Spat / Emblem Comps ---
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
      paired_bis_items: ["Bloodthirster", "Titan's Resolve"],
      early_holders: ["Bard", "Ekko", "Thresh"],
      play_tips: [
        "Stage 2-3: Hold Jazz Emblem on a flexible trait-bot while playing strongest board.",
        "Stage 4: Stabilize on Level 8 with 7-8 active traits; save gold for Level 9.",
        "Stage 5: Hit 9 active traits on Level 9 to unlock 7-cost Smeech and transfer fighter items.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_spat_kda_akali",
      name: "+1 K/DA Emblem Fast-9 Akali",
      condition_kind: SpatDependent,
      trigger_entity_id: "TFT19_Item_KDAEmblemItem",
      trigger_label: "K/DA Emblem (+1)",
      carry_unit_id: "TFT19_AkaliKDA",
      carry_name: "Akali (K/DA)",
      carry_cost: 5,
      sample_size: 34,
      avg_place: 3.35,
      delta: stats.placement_delta(3.35, baseline_avg),
      top4_rate: 76.5,
      win_rate: 26.5,
      play_rate: 1.3,
      note: "Reaches 7 K/DA at Level 7 and opens a realistic 10 K/DA prismatic win condition at Level 9/10.",
      paired_bis_items: ["Infinity Edge", "Hand of Justice"],
      early_holders: ["Evelynn", "Kai'Sa", "Yasuo"],
      play_tips: [
        "Put K/DA Emblem on a 4/5-cost frontline or secondary carry (e.g., Mordekaiser or Yasuo).",
        "Star up early K/DA units (Lillia/Neeko/Gragas) to hit 12 unique star levels for Akali unlock.",
        "Prioritize Red Buff / Morello for anti-heal alongside Ahri + Akali.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_spat_heartsteel_aphelios",
      name: "+1 Heartsteel Emblem 7-Heartsteel Cashout",
      condition_kind: SpatDependent,
      trigger_entity_id: "TFT19_Item_HeartsteelEmblemItem",
      trigger_label: "Heartsteel Emblem (+1)",
      carry_unit_id: "TFT19_Aphelios",
      carry_name: "Aphelios",
      carry_cost: 5,
      sample_size: 32,
      avg_place: 3.44,
      delta: stats.placement_delta(3.44, baseline_avg),
      top4_rate: 71.9,
      win_rate: 28.1,
      play_rate: 1.2,
      note: "Unlocks 5 Heartsteel by Stage 3-1 for massive Heart stacks and early Alune/Aphelios cap.",
      paired_bis_items: ["Guinsoo's Rageblade", "Infinity Edge"],
      early_holders: ["Kayn", "Sett", "K'Sante"],
      play_tips: [
        "Play 5 Heartsteel early and raise the stakes only when above 60 HP.",
        "Cash out at 100+ Hearts to unlock 4-cost Alune and pivot into 7 Heartsteel + Aphelios 2*.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_spat_pentakill_morde",
      name: "+1 Pentakill Emblem Mordekaiser",
      condition_kind: SpatDependent,
      trigger_entity_id: "TFT19_Item_PentakillEmblemItem",
      trigger_label: "Pentakill Emblem (+1)",
      carry_unit_id: "TFT19_Mordekaiser",
      carry_name: "Mordekaiser",
      carry_cost: 5,
      sample_size: 27,
      avg_place: 3.59,
      delta: stats.placement_delta(3.59, baseline_avg),
      top4_rate: 70.4,
      win_rate: 22.2,
      play_rate: 1.0,
      note: "Activates 7 Pentakill damage reduction + attack speed without running low-cost dead weight.",
      paired_bis_items: ["Crownguard", "Warmog's Armor"],
      early_holders: ["Olaf", "Karthus", "Viego"],
      play_tips: [
        "Place Pentakill Emblem on a high-value Frontman or Slayer (Wukong / Lee Sin).",
        "Stabilize around Kayle 2* + Yorick 2* at Level 8 before pushing 9 for Mordekaiser 2*.",
      ],
    ),
    // --- Hero Augment Comps ---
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
      paired_bis_items: ["Archangel's Staff", "Bloodthirster", "Warmog's Armor"],
      early_holders: ["Taric", "Galio"],
      play_tips: [
        "Position a solo Classical unit in Row 1 for 3 combats early to unlock Vladimir.",
        "Build Archangel's + Bloodthirster + Warmog's so Vladimir out-heals Stage 5 burst.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_hero_elise_reroll",
      name: "Frontman Elise Carry Reroll",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_hero_elise",
      trigger_label: "Spider Queen's Encore (Hero)",
      carry_unit_id: "TFT19_Elise",
      carry_name: "Elise",
      carry_cost: 1,
      sample_size: 25,
      avg_place: 3.72,
      delta: stats.placement_delta(3.72, baseline_avg),
      top4_rate: 68.0,
      win_rate: 16.0,
      play_rate: 0.8,
      note: "Transforms 1-cost Elise into a scaling drain-tank carry when paired with 4/6 Frontman.",
      paired_bis_items: ["Bloodthirster", "Titan's Resolve", "Sterak's Gage"],
      early_holders: [],
      play_tips: [
        "Loss-streak Stage 2 without leveling and hyper-roll at 3-1 for Elise 3* + Kobuko 3*.",
        "Add Ionic Spark + Anti-Heal on a secondary frontline unit to melt tanks.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_hero_kennen_shock",
      name: "True Damage Kennen Carry",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_hero_kennen",
      trigger_label: "Lightning Encore (Hero)",
      carry_unit_id: "TFT19_Kennen",
      carry_name: "Kennen",
      carry_cost: 1,
      sample_size: 22,
      avg_place: 3.78,
      delta: stats.placement_delta(3.78, baseline_avg),
      top4_rate: 63.6,
      win_rate: 18.2,
      play_rate: 0.7,
      note: "Hero Augment gives Kennen stun-chain AoE damage; reroll at Level 5 with True Damage + Bodyguard.",
      paired_bis_items: ["Ionic Spark", "Morellonomicon", "Warmog's Armor"],
      early_holders: [],
      play_tips: [
        "Slow-roll at Level 5 for Kennen 3* + Lillia 3* before pushing levels for 5 True Damage.",
        "Itemize Yasuo or Senna as secondary carry so you don't fall off on Stage 5.",
      ],
    ),
    // --- Trait Augment Comps ---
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
      paired_bis_items: [
        "Spear of Shojin",
        "Guinsoo's Rageblade",
        "Archangel's Staff",
      ],
      early_holders: ["Seraphine", "Lulu", "Ahri"],
      play_tips: [
        "Field 3 Collab by 2-1 and slam Shojin + Rageblade on an early AP holder.",
        "Hold 50g interest through Stage 3-4 and cap at Level 10 around Producer Sona.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_trait_ionic_gwen",
      name: "Ionic Spark Overcharge Gwen",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_trait_ionic_crest",
      trigger_label: "Ionic Spark Crest (Trait)",
      carry_unit_id: "TFT19_Gwen",
      carry_name: "Gwen",
      carry_cost: 5,
      sample_size: 24,
      avg_place: 3.49,
      delta: stats.placement_delta(3.49, baseline_avg),
      top4_rate: 70.8,
      win_rate: 25.0,
      play_rate: 0.9,
      note: "Hits 5 Ionic Spark early to trigger 20 combat shocks fast and unlock 5-cost Gwen.",
      paired_bis_items: ["Hand of Justice", "Jeweled Gauntlet", "Ionic Spark"],
      early_holders: ["Lux", "Briar", "Aurora"],
      play_tips: [
        "Field 5 Ionic Spark by Stage 3-2 so Gwen unlocks before your Stage 4-2 rolldown.",
        "Put Ionic Spark Emblem on a frontline disruptor (Wukong / Thresh) for maximum shock procs.",
      ],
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
