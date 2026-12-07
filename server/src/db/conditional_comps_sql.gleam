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
      name: "Lich Bane Choreographer Ahri",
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
      note: "Ahri's short cast loop weaves empowered attacks naturally; strongest in the level-8 Heartsteel/Jazz shell rather than forced K/DA vertical.",
      paired_bis_items: ["Spear of Shojin", "Jeweled Gauntlet"],
      early_holders: ["Neeko", "Seraphine", "Lux"],
      play_tips: [
        "Stage 2-3: Hold Lich Bane + mana on Neeko or unlocked Seraphine behind a real frontline.",
        "Stage 4-2: Roll at Level 8 for Ahri 2* plus Garen/Leona frontline; choose Heartsteel or Jazz based on natural units.",
        "Stage 5+: Cap with Alune, Smeech, or a second AP carry instead of forcing low-value K/DA trait bots.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_teemo_manazane",
      name: "Manazane Hyperpop Teemo",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT4_Item_OrnnMuramana",
      trigger_label: "Manazane (Artifact)",
      carry_unit_id: "TFT19_Teemo",
      carry_name: "Teemo",
      carry_cost: 5,
      sample_size: 38,
      avg_place: 3.55,
      delta: stats.placement_delta(3.55, baseline_avg),
      top4_rate: 68.4,
      win_rate: 21.1,
      play_rate: 1.5,
      note: "Manazane accelerates Teemo's repeat-cast pattern after the Hyperpop engine has already unlocked him.",
      paired_bis_items: ["Blue Buff", "Jeweled Gauntlet"],
      early_holders: ["Ziggs", "Lulu", "Lux"],
      play_tips: [
        "Stage 2-3: Play Hyperpop reroll normally; Ziggs is still the early carry and Hype generator.",
        "Unlock Teemo from 900 Hyperpop Hype, then move utility/AP artifacts onto him without stripping Ziggs 3*.",
        "Do not force this artifact on Syndra or other casters whose mana cadence does not use the reset efficiently.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_smeech_rfc",
      name: "Rapid Firecannon Smeech",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_RapidFirecannon",
      trigger_label: "Rapid Firecannon (Artifact)",
      carry_unit_id: "TFT19_Smeech",
      carry_name: "Smeech",
      carry_cost: 7,
      sample_size: 46,
      avg_place: 3.41,
      delta: stats.placement_delta(3.41, baseline_avg),
      top4_rate: 73.9,
      win_rate: 26.1,
      play_rate: 2.1,
      note: "Bonus range and range growth on takedowns let Smeech dive without being trapped behind enemy frontliners.",
      paired_bis_items: ["Sterak's Gage", "Bloodthirster"],
      early_holders: ["Renekton", "Camille", "Viego"],
      play_tips: [
        "Stage 2-4: Hold fighter items on Renekton/Camille/Viego while building a nine-non-unique-trait board.",
        "Unlock Smeech at Level 9, then transfer Sterak's/Bloodthirster/RFC only if he is a real damage carry.",
        "Do not put RFC on Ezreal or other already-long-range marksmen unless local data shows a genuine spike; range is not their bottleneck.",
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
      note: "Fishbones grants +2 range and makes attacks target random enemies, creating unpredictable backline pressure on Jinx.",
      paired_bis_items: ["Guinsoo's Rageblade", "Infinity Edge"],
      early_holders: ["Yunara", "Tristana", "Draven"],
      play_tips: [
        "Stage 2-3: Hold Fishbones + attack speed on Yunara or Tristana.",
        "Level 7: Put three items on an Ionic Spark or Hitmaker champion to unlock Jinx.",
        "Stage 4-2: Roll at Level 8 for Jinx 2* plus Shyvana/Tibbers frontline; random targeting is pressure, not guaranteed backline deletion.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_artifact_mundo_moguls",
      name: "Mogul's Mail Dr. Mundo",
      condition_kind: ArtifactDependent,
      trigger_entity_id: "TFT_Item_Artifact_MogulsMail",
      trigger_label: "Mogul's Mail (Artifact)",
      carry_unit_id: "TFT19_DrMundo",
      carry_name: "Dr. Mundo",
      carry_cost: 5,
      sample_size: 29,
      avg_place: 3.74,
      delta: stats.placement_delta(3.74, baseline_avg),
      top4_rate: 65.5,
      win_rate: 17.2,
      play_rate: 1.1,
      note: "Mundo's health scaling and long fights make him one of the cleanest Mogul's Mail holders once the board is already stable.",
      paired_bis_items: ["Warmog's Armor", "Spirit Visage"],
      early_holders: ["Lillia", "Kennen", "Nasus"],
      play_tips: [
        "Stage 2-3: Slam Mogul's Mail on a durable early Bodyguard only when your damage itemization is already secure.",
        "Stage 4+: Transfer to Mundo, Thresh, or Zac rather than forcing Leona; the artifact rewards the tank who survives longest.",
        "Keep enough damage on your real carry; econ from Mogul's Mail does not compensate for a board that cannot kill anything.",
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
      note: "Jazz Emblem adds another active non-unique trait, making the Level 9 Smeech quest substantially easier without sacrificing board strength.",
      paired_bis_items: ["Sterak's Gage", "Bloodthirster"],
      early_holders: ["Bard", "Lucian", "Galio"],
      play_tips: [
        "Stage 2-3: Put Jazz Emblem on a unit you already expect to play; a dead trait-bot can cost more HP than the quest is worth.",
        "Stage 4: Stabilize at Level 8 with your real carry while counting only active non-unique traits.",
        "Level 9: Unlock Smeech at nine traits; once unlocked, you may drop low-value trait pieces for a stronger frontline.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_spat_kda_akali",
      name: "+1 K/DA Emblem Akali Star-Level Spike",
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
      note: "K/DA scales off total star levels, not unit count; the emblem is valuable because it lets a strong non-KDA unit contribute to breakpoints.",
      paired_bis_items: ["Infinity Edge", "Hand of Justice"],
      early_holders: ["Gragas", "Leona", "Ekko"],
      play_tips: [
        "Put K/DA Emblem on a durable upgraded unit you plan to keep, not a temporary low-star trait bot.",
        "Reach 12 unique K/DA star levels to unlock Akali; 15/21 star levels are high-roll caps rather than default Level 7 plans.",
        "Do not field both Akali lines: unlocking one Akali blocks the other's quest.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_spat_heartsteel_aphelios",
      name: "+1 Heartsteel Emblem Aphelios",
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
      note: "Heartsteel in Set 19 is a stat/Bias trait, not a Heart-stack cashout trait; the emblem helps complete the Alune/Aphelios cap without dead units.",
      paired_bis_items: [
        "Guinsoo's Rageblade",
        "Infinity Edge",
        "Kraken's Fury",
      ],
      early_holders: ["Kayn", "Sett", "K'Sante"],
      play_tips: [
        "Reach Level 7 with four unique Heartsteel or Prodigy champions to unlock Alune.",
        "2-star Alune or Yone to unlock Aphelios, then bias Aphelios first and Alune second.",
        "Never play for a 100-Heart cashout: that mechanic is not in Set 19.",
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
      note: "The emblem lets a strong non-Pentakill unit contribute star levels toward Mordekaiser's nine-star unlock and the vertical breakpoint.",
      paired_bis_items: ["Bloodthirster", "Hand of Justice"],
      early_holders: ["Olaf", "Karthus", "Viego"],
      play_tips: [
        "Place Pentakill Emblem on an upgraded fighter or frontliner, not a unit you intend to sell at Level 8.",
        "Stabilize around Viego/Kayle/Yorick before pushing for Mordekaiser; nine Pentakill star levels are required first.",
        "Mordekaiser is a melee fighter: duplicate Bloodthirster/Guinsoo's/Hand of Justice instead of pure tank items when he carries.",
      ],
    ),
    // --- Hero Augment Comps ---
    ConditionalComp(
      comp_id: "cond_hero_renekton_lifeguard",
      name: "Lifeguard on Duty Renekton",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_lifeguardonduty",
      trigger_label: "Lifeguard on Duty (Hero)",
      carry_unit_id: "TFT19_Renekton",
      carry_name: "Renekton",
      carry_cost: 2,
      sample_size: 28,
      avg_place: 3.65,
      delta: stats.placement_delta(3.65, baseline_avg),
      top4_rate: 67.9,
      win_rate: 17.9,
      play_rate: 0.9,
      note: "Renekton sunbathes for attack damage before diving when an ally is endangered, so a durable main tank directly increases his damage window.",
      paired_bis_items: ["Infinity Edge", "Hand of Justice", "Deathblade"],
      early_holders: [],
      play_tips: [
        "Unlock Ashe early by putting two items on a Beach Pop unit, then slow-roll Level 6 for Renekton 3* + Ashe 3*.",
        "Start Renekton behind a real tank so he gains attack damage while sunbathing instead of diving instantly.",
        "Cap around seven Beach Pop or six Frontman depending on whether Ashe or the frontline is stronger.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_hero_elise_reroll",
      name: "Bite Marks Elise Reroll",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_bitemarks",
      trigger_label: "Bite Marks (Hero)",
      carry_unit_id: "TFT19_Elise",
      carry_name: "Elise",
      carry_cost: 1,
      sample_size: 25,
      avg_place: 3.72,
      delta: stats.placement_delta(3.72, baseline_avg),
      top4_rate: 68.0,
      win_rate: 16.0,
      play_rate: 0.8,
      note: "Bite Marks turns Elise into an AP reset assassin who jumps to low-health enemies after kills; she is not a drain-tank.",
      paired_bis_items: [
        "Jeweled Gauntlet",
        "Hand of Justice",
        "Striker's Flail",
      ],
      early_holders: [],
      play_tips: [
        "Hyper-roll at 3-1 for Elise 3* while keeping a second real frontline because the augment removes your normal tank Elise.",
        "Start Elise away from the enemy main tank so she can reset through weaker frontliners and reach the backline.",
        "Use Ionic Spark/Frontman supporting pieces, but itemize Elise AP first.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_hero_kennen_shock",
      name: "He's Electric Kennen Reroll",
      condition_kind: HeroAugmentDependent,
      trigger_entity_id: "tft19_augment_heselectric",
      trigger_label: "He's Electric (Hero)",
      carry_unit_id: "TFT19_Kennen",
      carry_name: "Kennen",
      carry_cost: 1,
      sample_size: 22,
      avg_place: 3.78,
      delta: stats.placement_delta(3.78, baseline_avg),
      top4_rate: 63.6,
      win_rate: 18.2,
      play_rate: 0.7,
      note: "He's Electric turns Kennen into a scaling AP assassin whose kills permanently add true damage to later lightning strikes.",
      paired_bis_items: [
        "Jeweled Gauntlet",
        "Hand of Justice",
        "Nashor's Tooth",
      ],
      early_holders: [],
      play_tips: [
        "Slow-roll at Level 5 for Kennen 3*; early kills matter because his bonus true damage scales across the whole game.",
        "Pair him with True Damage/Renegade access units, but keep another Bodyguard or tank because hero Kennen cannot hold the front alone.",
        "Do not itemize him with Warmog's/Ionic Spark as if he were still the base tank version.",
      ],
    ),
    // --- Trait Augment Comps ---
    ConditionalComp(
      comp_id: "cond_trait_heartsteel_aphelios",
      name: "Heartsteel Crown Aphelios",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_heartsteelcrown",
      trigger_label: "Heartsteel Crown (Trait)",
      carry_unit_id: "TFT19_Aphelios",
      carry_name: "Aphelios",
      carry_cost: 5,
      sample_size: 19,
      avg_place: 3.12,
      delta: stats.placement_delta(3.12, baseline_avg),
      top4_rate: 78.9,
      win_rate: 36.8,
      play_rate: 0.7,
      note: "Crown supplies emblem, item, and K'Sante, accelerating the four-unique Heartsteel/Prodigy Alune quest while preserving frontline quality.",
      paired_bis_items: [
        "Guinsoo's Rageblade",
        "Infinity Edge",
        "Kraken's Fury",
      ],
      early_holders: ["Kayn", "Sett", "K'Sante"],
      play_tips: [
        "Use the free K'Sante to reach four unique Heartsteel or Prodigy champions at Level 7 and unlock Alune.",
        "2-star Alune or Yone to unlock Aphelios; then bias Aphelios first and Alune second.",
        "Play for stat amplification and high Heartsteel breakpoints, not a cashout economy that does not exist in Set 19.",
      ],
    ),
    ConditionalComp(
      comp_id: "cond_trait_ionic_gwen",
      name: "Ionic Spark Crown Gwen",
      condition_kind: TraitAugmentDependent,
      trigger_entity_id: "tft19_augment_ionicsparkcrown",
      trigger_label: "Ionic Spark Crown (Trait)",
      carry_unit_id: "TFT19_Gwen",
      carry_name: "Gwen",
      carry_cost: 5,
      sample_size: 24,
      avg_place: 3.49,
      delta: stats.placement_delta(3.49, baseline_avg),
      top4_rate: 70.8,
      win_rate: 25.0,
      play_rate: 0.9,
      note: "Crown accelerates seven Ionic Spark while the trait's fan-cheer counter works toward Gwen's 250-cheer unlock.",
      paired_bis_items: [
        "Jeweled Gauntlet",
        "Guinsoo's Rageblade",
        "Hand of Justice",
      ],
      early_holders: ["Elise", "Annie", "Lux"],
      play_tips: [
        "Field Ionic Spark early and keep it active; Gwen unlocks from 250 fan cheers, not from counting individual shock procs.",
        "Use Annie 2* holding one item to unlock Tibbers and preserve frontline while Jinx/Gwen carry.",
        "At Level 9, seven Ionic Spark with Gwen + Jinx is the cap; drop low-value Ionic units if they cost frontline or hit too few cheers.",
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
