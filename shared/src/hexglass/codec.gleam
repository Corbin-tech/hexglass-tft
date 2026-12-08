import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{None}
import hexglass/domain.{
  type AugmentStage, type AugmentTierStats, type AugmentTiersResponse,
  type BisItemStat, type CompArchetype, type CompGuide, type CompTier,
  type CompTrait, type CompUnit, type CompsResponse, type ConditionKind,
  type ConditionalComp, type ConditionalCompsResponse, type DataScope,
  type ExplorerFilter, type ExplorerQuery, type ExplorerResponse, type IntBounds,
  type ItemInsight, type LeaderboardEntry, type LeaderboardResponse,
  type LeaderboardUnit, type MatchHistoryEntry, type MatchHistoryTrait,
  type MatchHistoryUnit, type MetaComp, type NewsItem, type NewsResponse,
  type PivotDimension, type PlayerProfileResponse, type PlayerSummary,
  type RankTier, type SavedBookmark, type SortColumn, type StagedAugmentPick,
  type StatBucket, AllRanks, AugmentTierStats, AugmentTiersResponse, BisItemStat,
  ByAugment, ByCarryTrio, ByHolder, ByItem, ByTrait, ByUnit, Challenger,
  CompGuide, CompTrait, CompUnit, CompsResponse, ConditionalComp,
  ConditionalCompsResponse, DiamondPlus, EmeraldPlus, ExcludeAugment,
  ExcludeItem, ExcludeTrait, ExcludeUnit, ExplorerQuery, ExplorerResponse,
  GrandmasterPlus, GroupSynced, HasAugment, HasItem, HasTrait, HasUnit,
  IntBounds, ItemInsight, LeaderboardEntry, LeaderboardResponse, LeaderboardUnit,
  LocalPersonal, MasterPlus, MatchHistoryEntry, MatchHistoryTrait,
  MatchHistoryUnit, MetaComp, NewsItem, NewsResponse, PlayerProfileResponse,
  PlayerSummary, PublicRiotApi, SavedBookmark, SortByAvgPlace, SortByDelta,
  SortBySampleSize, SortByTop4Rate, SortByWinRate, Stage21, Stage32, Stage42,
  StagedAugmentPick, StatBucket,
}
import hexglass/set19_catalog

// --- Encoders ---

pub fn encode_explorer_query(q: ExplorerQuery) -> Json {
  json.object([
    #("patch", json.nullable(q.patch, json.string)),
    #("rank_floor", encode_rank_tier(q.rank_floor)),
    #("scope", encode_data_scope(q.scope)),
    #("filters", json.array(q.filters, encode_filter)),
    #("pivot", encode_pivot(q.pivot)),
    #("min_sample", json.int(q.min_sample)),
    #("sort_by", encode_sort_column(q.sort_by)),
  ])
}

pub fn encode_explorer_response(r: ExplorerResponse) -> Json {
  json.object([
    #("baseline_games", json.int(r.baseline_games)),
    #("baseline_avg_place", json.float(r.baseline_avg_place)),
    #("baseline_top4_rate", json.float(r.baseline_top4_rate)),
    #("baseline_win_rate", json.float(r.baseline_win_rate)),
    #("rows", json.array(r.rows, encode_stat_bucket)),
  ])
}

pub fn encode_bookmark(b: SavedBookmark) -> Json {
  json.object([
    #("id", json.string(b.id)),
    #("label", json.string(b.label)),
    #("follow_live_patch", json.bool(b.follow_live_patch)),
    #("query", encode_explorer_query(b.query)),
  ])
}

pub fn encode_staged_augment_pick(p: StagedAugmentPick) -> Json {
  json.object([
    #("session_id", json.string(p.session_id)),
    #("stage", json.string(domain.stage_to_string(p.stage))),
    #("picked_augment_id", json.string(p.picked_augment_id)),
    #("offered_augment_ids", json.array(p.offered_augment_ids, json.string)),
    #("captured_at_unix", json.int(p.captured_at_unix)),
  ])
}

fn encode_stat_bucket(b: StatBucket) -> Json {
  json.object([
    #("entity_id", json.string(b.entity_id)),
    #("display_name", json.string(b.display_name)),
    #("sample_size", json.int(b.sample_size)),
    #("avg_place", json.float(b.avg_place)),
    #("delta", json.float(b.delta)),
    #("shrunk_place", json.float(b.shrunk_place)),
    #("top4_rate", json.float(b.top4_rate)),
    #("win_rate", json.float(b.win_rate)),
    #("pick_rate", json.float(b.pick_rate)),
    #("ci95", json.float(b.ci95)),
    #("worst_case", json.float(b.worst_case)),
  ])
}

fn encode_int_bounds(b: IntBounds) -> Json {
  json.object([
    #("min", json.nullable(b.min, json.int)),
    #("max", json.nullable(b.max, json.int)),
  ])
}

fn encode_filter(f: ExplorerFilter) -> Json {
  case f {
    HasUnit(unit_id, stars, item_count, required_items, excluded_items) ->
      json.object([
        #("kind", json.string("has_unit")),
        #("unit_id", json.string(unit_id)),
        #("stars", encode_int_bounds(stars)),
        #("item_count", encode_int_bounds(item_count)),
        #("required_items", json.array(required_items, json.string)),
        #("excluded_items", json.array(excluded_items, json.string)),
      ])
    ExcludeUnit(unit_id) ->
      json.object([
        #("kind", json.string("exclude_unit")),
        #("unit_id", json.string(unit_id)),
      ])
    HasTrait(trait_id, min_tier, max_tier) ->
      json.object([
        #("kind", json.string("has_trait")),
        #("trait_id", json.string(trait_id)),
        #("min_tier", json.int(min_tier)),
        #("max_tier", json.nullable(max_tier, json.int)),
      ])
    ExcludeTrait(trait_id) ->
      json.object([
        #("kind", json.string("exclude_trait")),
        #("trait_id", json.string(trait_id)),
      ])
    HasItem(item_id, holder_unit_id) ->
      json.object([
        #("kind", json.string("has_item")),
        #("item_id", json.string(item_id)),
        #("holder_unit_id", json.nullable(holder_unit_id, json.string)),
      ])
    ExcludeItem(item_id) ->
      json.object([
        #("kind", json.string("exclude_item")),
        #("item_id", json.string(item_id)),
      ])
    domain.ItemFamilyFilter(family, excluded) ->
      json.object([
        #("kind", json.string("item_family")),
        #("family", json.string(set19_catalog.family_key(family))),
        #("excluded", json.bool(excluded)),
      ])
    domain.CleanSample(holder) ->
      json.object([
        #("kind", json.string("clean_sample")),
        #("holder", json.nullable(holder, json.string)),
      ])
    HasAugment(augment_id, stage) ->
      json.object([
        #("kind", json.string("has_augment")),
        #("augment_id", json.string(augment_id)),
        #(
          "stage",
          json.nullable(stage, fn(s) { json.string(domain.stage_to_string(s)) }),
        ),
      ])
    ExcludeAugment(augment_id) ->
      json.object([
        #("kind", json.string("exclude_augment")),
        #("augment_id", json.string(augment_id)),
      ])
  }
}

fn encode_pivot(p: PivotDimension) -> Json {
  case p {
    ByUnit -> json.object([#("kind", json.string("unit"))])
    ByItem -> json.object([#("kind", json.string("item"))])
    ByTrait -> json.object([#("kind", json.string("trait"))])
    ByAugment -> json.object([#("kind", json.string("augment"))])
    ByHolder(item_id) ->
      json.object([
        #("kind", json.string("holder")),
        #("item_id", json.string(item_id)),
      ])
    ByCarryTrio(unit_id) ->
      json.object([
        #("kind", json.string("carry_trio")),
        #("unit_id", json.string(unit_id)),
      ])
  }
}

fn encode_rank_tier(tier: RankTier) -> Json {
  let s = case tier {
    AllRanks -> "all"
    EmeraldPlus -> "emerald_plus"
    DiamondPlus -> "diamond_plus"
    MasterPlus -> "master_plus"
    GrandmasterPlus -> "grandmaster_plus"
    Challenger -> "challenger"
  }
  json.string(s)
}

fn encode_data_scope(scope: DataScope) -> Json {
  json.string(domain.scope_to_string(scope))
}

fn encode_sort_column(sort: SortColumn) -> Json {
  let s = case sort {
    SortByAvgPlace -> "avg_place"
    SortByDelta -> "delta"
    SortByTop4Rate -> "top4_rate"
    SortByWinRate -> "win_rate"
    SortBySampleSize -> "sample_size"
  }
  json.string(s)
}

// --- Decoders ---

pub fn explorer_query_decoder() -> Decoder(ExplorerQuery) {
  use patch <- decode.field("patch", decode.optional(decode.string))
  use rank_floor <- decode.field("rank_floor", rank_tier_decoder())
  use scope <- decode.field("scope", data_scope_decoder())
  use filters <- decode.field("filters", decode.list(filter_decoder()))
  use pivot <- decode.field("pivot", pivot_decoder())
  use min_sample <- decode.field("min_sample", decode.int)
  use sort_by <- decode.field("sort_by", sort_column_decoder())
  decode.success(ExplorerQuery(
    patch:,
    rank_floor:,
    scope:,
    filters:,
    pivot:,
    min_sample:,
    sort_by:,
  ))
}

pub fn explorer_response_decoder() -> Decoder(ExplorerResponse) {
  use baseline_games <- decode.field("baseline_games", decode.int)
  use baseline_avg_place <- decode.field("baseline_avg_place", decode.float)
  use baseline_top4_rate <- decode.field("baseline_top4_rate", decode.float)
  use baseline_win_rate <- decode.field("baseline_win_rate", decode.float)
  use rows <- decode.field("rows", decode.list(stat_bucket_decoder()))
  decode.success(ExplorerResponse(
    baseline_games:,
    baseline_avg_place:,
    baseline_top4_rate:,
    baseline_win_rate:,
    rows:,
  ))
}

pub fn bookmark_decoder() -> Decoder(SavedBookmark) {
  use id <- decode.field("id", decode.string)
  use label <- decode.field("label", decode.string)
  use follow_live_patch <- decode.field("follow_live_patch", decode.bool)
  use query <- decode.field("query", explorer_query_decoder())
  decode.success(SavedBookmark(id:, label:, follow_live_patch:, query:))
}

pub fn staged_augment_pick_decoder() -> Decoder(StagedAugmentPick) {
  use session_id <- decode.field("session_id", decode.string)
  use stage <- decode.field("stage", stage_decoder())
  use picked_augment_id <- decode.field("picked_augment_id", decode.string)
  use offered_augment_ids <- decode.field(
    "offered_augment_ids",
    decode.list(decode.string),
  )
  use captured_at_unix <- decode.field("captured_at_unix", decode.int)
  decode.success(StagedAugmentPick(
    session_id:,
    stage:,
    picked_augment_id:,
    offered_augment_ids:,
    captured_at_unix:,
  ))
}

fn stat_bucket_decoder() -> Decoder(StatBucket) {
  use entity_id <- decode.field("entity_id", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  use sample_size <- decode.field("sample_size", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use delta <- decode.field("delta", decode.float)
  use shrunk_place <- decode.field("shrunk_place", decode.float)
  use top4_rate <- decode.field("top4_rate", decode.float)
  use win_rate <- decode.field("win_rate", decode.float)
  use pick_rate <- decode.field("pick_rate", decode.float)
  // Optional with 0.0 defaults so payloads from pre-CI servers still decode.
  use ci95 <- decode.optional_field("ci95", 0.0, decode.float)
  use worst_case <- decode.optional_field("worst_case", 0.0, decode.float)
  decode.success(StatBucket(
    entity_id:,
    display_name:,
    sample_size:,
    avg_place:,
    delta:,
    shrunk_place:,
    top4_rate:,
    win_rate:,
    pick_rate:,
    ci95:,
    worst_case:,
  ))
}

fn int_bounds_decoder() -> Decoder(IntBounds) {
  use min <- decode.field("min", decode.optional(decode.int))
  use max <- decode.field("max", decode.optional(decode.int))
  decode.success(IntBounds(min:, max:))
}

fn filter_decoder() -> Decoder(ExplorerFilter) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "has_unit" -> {
      use unit_id <- decode.field("unit_id", decode.string)
      use stars <- decode.field("stars", int_bounds_decoder())
      use item_count <- decode.field("item_count", int_bounds_decoder())
      use required_items <- decode.field(
        "required_items",
        decode.list(decode.string),
      )
      use excluded_items <- decode.field(
        "excluded_items",
        decode.list(decode.string),
      )
      decode.success(HasUnit(
        unit_id:,
        stars:,
        item_count:,
        required_items:,
        excluded_items:,
      ))
    }
    "exclude_unit" -> {
      use unit_id <- decode.field("unit_id", decode.string)
      decode.success(ExcludeUnit(unit_id:))
    }
    "has_trait" -> {
      use trait_id <- decode.field("trait_id", decode.string)
      use min_tier <- decode.field("min_tier", decode.int)
      use max_tier <- decode.field("max_tier", decode.optional(decode.int))
      decode.success(HasTrait(trait_id:, min_tier:, max_tier:))
    }
    "exclude_trait" -> {
      use trait_id <- decode.field("trait_id", decode.string)
      decode.success(ExcludeTrait(trait_id:))
    }
    "has_item" -> {
      use item_id <- decode.field("item_id", decode.string)
      use holder_unit_id <- decode.field(
        "holder_unit_id",
        decode.optional(decode.string),
      )
      decode.success(HasItem(item_id:, holder_unit_id:))
    }
    "exclude_item" -> {
      use item_id <- decode.field("item_id", decode.string)
      decode.success(ExcludeItem(item_id:))
    }
    "item_family" -> {
      use family <- decode.field("family", decode.string)
      use excluded <- decode.field("excluded", decode.bool)
      case set19_catalog.parse_family(family) {
        Ok(family) -> decode.success(domain.ItemFamilyFilter(family, excluded))
        Error(_) -> decode.failure(ExcludeUnit(""), "ItemFamily")
      }
    }
    "clean_sample" -> {
      use holder <- decode.field("holder", decode.optional(decode.string))
      decode.success(domain.CleanSample(holder))
    }
    "has_augment" -> {
      use augment_id <- decode.field("augment_id", decode.string)
      use stage <- decode.field("stage", decode.optional(stage_decoder()))
      decode.success(HasAugment(augment_id:, stage:))
    }
    "exclude_augment" -> {
      use augment_id <- decode.field("augment_id", decode.string)
      decode.success(ExcludeAugment(augment_id:))
    }
    _ -> decode.failure(ExcludeUnit(""), "ExplorerFilter")
  }
}

fn pivot_decoder() -> Decoder(PivotDimension) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "unit" -> decode.success(ByUnit)
    "item" -> decode.success(ByItem)
    "trait" -> decode.success(ByTrait)
    "augment" -> decode.success(ByAugment)
    "holder" -> {
      use item_id <- decode.field("item_id", decode.string)
      decode.success(ByHolder(item_id))
    }
    "carry_trio" -> {
      use unit_id <- decode.field("unit_id", decode.string)
      decode.success(ByCarryTrio(unit_id:))
    }
    _ -> decode.failure(ByUnit, "PivotDimension")
  }
}

fn rank_tier_decoder() -> Decoder(RankTier) {
  use raw <- decode.then(decode.string)
  case raw {
    "all" -> decode.success(AllRanks)
    "emerald_plus" -> decode.success(EmeraldPlus)
    "diamond_plus" -> decode.success(DiamondPlus)
    "master_plus" -> decode.success(MasterPlus)
    "grandmaster_plus" -> decode.success(GrandmasterPlus)
    "challenger" -> decode.success(Challenger)
    _ -> decode.failure(AllRanks, "RankTier")
  }
}

fn data_scope_decoder() -> Decoder(DataScope) {
  use raw <- decode.then(decode.string)
  case raw {
    "public_riot" -> decode.success(PublicRiotApi)
    "local_personal" -> decode.success(LocalPersonal)
    "group_synced" -> decode.success(GroupSynced)
    _ -> decode.failure(LocalPersonal, "DataScope")
  }
}

fn sort_column_decoder() -> Decoder(SortColumn) {
  use raw <- decode.then(decode.string)
  case raw {
    "avg_place" -> decode.success(SortByAvgPlace)
    "delta" -> decode.success(SortByDelta)
    "top4_rate" -> decode.success(SortByTop4Rate)
    "win_rate" -> decode.success(SortByWinRate)
    "sample_size" -> decode.success(SortBySampleSize)
    _ -> decode.failure(SortByAvgPlace, "SortColumn")
  }
}

fn stage_decoder() -> Decoder(AugmentStage) {
  use raw <- decode.then(decode.string)
  case raw {
    "2-1" -> decode.success(Stage21)
    "3-2" -> decode.success(Stage32)
    "4-2" -> decode.success(Stage42)
    _ -> decode.failure(Stage21, "AugmentStage")
  }
}

// --- Comp Tier List & BiS Codecs ---

pub fn encode_comps_response(r: CompsResponse) -> Json {
  json.object([
    #("total_games", json.int(r.total_games)),
    #("comps", json.array(r.comps, encode_meta_comp)),
  ])
}

pub fn encode_meta_comp(c: MetaComp) -> Json {
  json.object([
    #("comp_id", json.string(c.comp_id)),
    #("name", json.string(c.name)),
    #("tier", json.string(domain.comp_tier_to_string(c.tier))),
    #("sample_size", json.int(c.sample_size)),
    #("avg_place", json.float(c.avg_place)),
    #("shrunk_place", json.float(c.shrunk_place)),
    #("top4_rate", json.float(c.top4_rate)),
    #("win_rate", json.float(c.win_rate)),
    #("play_rate", json.float(c.play_rate)),
    #("primary_trait_id", json.string(c.primary_trait_id)),
    #("primary_carry_id", json.string(c.primary_carry_id)),
    #("traits", json.array(c.traits, encode_comp_trait)),
    #("units", json.array(c.units, encode_comp_unit)),
    #("tank_bis", json.array(c.tank_bis, encode_bis_item_stat)),
    #("utility_items", json.array(c.utility_items, encode_bis_item_stat)),
    #("utility_holder", json.string(c.utility_holder)),
    #("force_conditions", json.array(c.force_conditions, json.string)),
    #("thiefs_gloves", json.nullable(c.thiefs_gloves, encode_item_insight)),
  ])
}

fn encode_comp_trait(t: CompTrait) -> Json {
  json.object([
    #("trait_id", json.string(t.trait_id)),
    #("display_name", json.string(t.display_name)),
    #("icon_path", json.string(t.icon_path)),
    #("tier_level", json.int(t.tier_level)),
  ])
}

fn encode_comp_unit(u: CompUnit) -> Json {
  json.object([
    #("unit_id", json.string(u.unit_id)),
    #("display_name", json.string(u.display_name)),
    #("icon_path", json.string(u.icon_path)),
    #("cost", json.int(u.cost)),
    #("avg_star", json.float(u.avg_star)),
    #("is_carry", json.bool(u.is_carry)),
    #("bis_items", json.array(u.bis_items, encode_bis_item_stat)),
    #("star_target", json.int(u.star_target)),
    #("is_tank", json.bool(u.is_tank)),
    #("role", json.string(u.role)),
  ])
}

fn encode_bis_item_stat(i: BisItemStat) -> Json {
  json.object([
    #("item_id", json.string(i.item_id)),
    #("display_name", json.string(i.display_name)),
    #("icon_path", json.string(i.icon_path)),
    #("sample_size", json.int(i.sample_size)),
    #("avg_place", json.float(i.avg_place)),
    #("delta", json.float(i.delta)),
  ])
}

pub fn comps_response_decoder() -> Decoder(CompsResponse) {
  use total_games <- decode.field("total_games", decode.int)
  use comps <- decode.field("comps", decode.list(meta_comp_decoder()))
  decode.success(CompsResponse(total_games:, comps:))
}

fn encode_item_insight(i: ItemInsight) -> Json {
  json.object([
    #("item_id", json.string(i.item_id)),
    #("holder_id", json.string(i.holder_id)),
    #("holder_name", json.string(i.holder_name)),
    #("sample_size", json.int(i.sample_size)),
    #("avg_place", json.float(i.avg_place)),
    #("delta", json.float(i.delta)),
  ])
}

fn item_insight_decoder() -> Decoder(ItemInsight) {
  use item_id <- decode.field("item_id", decode.string)
  use holder_id <- decode.field("holder_id", decode.string)
  use holder_name <- decode.field("holder_name", decode.string)
  use sample_size <- decode.field("sample_size", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use delta <- decode.field("delta", decode.float)
  decode.success(ItemInsight(
    item_id:,
    holder_id:,
    holder_name:,
    sample_size:,
    avg_place:,
    delta:,
  ))
}

pub fn meta_comp_decoder() -> Decoder(MetaComp) {
  use comp_id <- decode.field("comp_id", decode.string)
  use name <- decode.field("name", decode.string)
  use tier <- decode.field("tier", comp_tier_decoder())
  use sample_size <- decode.field("sample_size", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use shrunk_place <- decode.field("shrunk_place", decode.float)
  use top4_rate <- decode.field("top4_rate", decode.float)
  use win_rate <- decode.field("win_rate", decode.float)
  use play_rate <- decode.field("play_rate", decode.float)
  use primary_trait_id <- decode.field("primary_trait_id", decode.string)
  use primary_carry_id <- decode.field("primary_carry_id", decode.string)
  use traits <- decode.field("traits", decode.list(comp_trait_decoder()))
  use units <- decode.field("units", decode.list(comp_unit_decoder()))
  use tank_bis <- decode.optional_field(
    "tank_bis",
    [],
    decode.list(bis_item_stat_decoder()),
  )
  use utility_items <- decode.optional_field(
    "utility_items",
    [],
    decode.list(bis_item_stat_decoder()),
  )
  use utility_holder <- decode.optional_field(
    "utility_holder",
    "",
    decode.string,
  )
  use force_conditions <- decode.optional_field(
    "force_conditions",
    [],
    decode.list(decode.string),
  )
  use thiefs_gloves <- decode.optional_field(
    "thiefs_gloves",
    None,
    decode.optional(item_insight_decoder()),
  )
  decode.success(MetaComp(
    thiefs_gloves:,
    comp_id:,
    name:,
    tier:,
    sample_size:,
    avg_place:,
    shrunk_place:,
    top4_rate:,
    win_rate:,
    play_rate:,
    primary_trait_id:,
    primary_carry_id:,
    traits:,
    units:,
    tank_bis:,
    utility_items:,
    utility_holder:,
    force_conditions:,
  ))
}

fn comp_tier_decoder() -> Decoder(CompTier) {
  use raw <- decode.then(decode.string)
  decode.success(domain.comp_tier_from_string(raw))
}

fn comp_trait_decoder() -> Decoder(CompTrait) {
  use trait_id <- decode.field("trait_id", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  use icon_path <- decode.field("icon_path", decode.string)
  use tier_level <- decode.field("tier_level", decode.int)
  decode.success(CompTrait(trait_id:, display_name:, icon_path:, tier_level:))
}

fn comp_unit_decoder() -> Decoder(CompUnit) {
  use unit_id <- decode.field("unit_id", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  use icon_path <- decode.field("icon_path", decode.string)
  use cost <- decode.field("cost", decode.int)
  use avg_star <- decode.field("avg_star", decode.float)
  use is_carry <- decode.field("is_carry", decode.bool)
  use bis_items <- decode.field(
    "bis_items",
    decode.list(bis_item_stat_decoder()),
  )
  use star_target <- decode.optional_field("star_target", 0, decode.int)
  use is_tank <- decode.optional_field("is_tank", False, decode.bool)
  use role <- decode.optional_field("role", "", decode.string)
  decode.success(CompUnit(
    star_target:,
    is_tank:,
    role:,
    unit_id:,
    display_name:,
    icon_path:,
    cost:,
    avg_star:,
    is_carry:,
    bis_items:,
  ))
}

fn bis_item_stat_decoder() -> Decoder(BisItemStat) {
  use item_id <- decode.field("item_id", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  use icon_path <- decode.field("icon_path", decode.string)
  use sample_size <- decode.field("sample_size", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use delta <- decode.field("delta", decode.float)
  decode.success(BisItemStat(
    item_id:,
    display_name:,
    icon_path:,
    sample_size:,
    avg_place:,
    delta:,
  ))
}

pub fn encode_comp_guide(g: CompGuide) -> Json {
  json.object([
    #("comp_id", json.string(g.comp_id)),
    #("archetype", json.string(domain.comp_archetype_to_string(g.archetype))),
    #("tempo_window", json.string(g.tempo_window)),
    #("starting_board", json.array(g.starting_board, json.string)),
    #("item_holder", json.string(g.item_holder)),
    #("item_priority", json.array(g.item_priority, json.string)),
    #("tips", json.array(g.tips, json.string)),
    #("unlock_notes", json.array(g.unlock_notes, json.string)),
    #("opener_tips", json.array(g.opener_tips, json.string)),
    #("holder_chains", json.array(g.holder_chains, json.string)),
    #("max_cap_tips", json.array(g.max_cap_tips, json.string)),
  ])
}

pub fn comp_guide_decoder() -> Decoder(CompGuide) {
  use comp_id <- decode.field("comp_id", decode.string)
  use archetype <- decode.field("archetype", comp_archetype_decoder())
  use tempo_window <- decode.field("tempo_window", decode.string)
  use starting_board <- decode.field(
    "starting_board",
    decode.list(decode.string),
  )
  use item_holder <- decode.field("item_holder", decode.string)
  use item_priority <- decode.field("item_priority", decode.list(decode.string))
  use tips <- decode.field("tips", decode.list(decode.string))
  use unlock_notes <- decode.field("unlock_notes", decode.list(decode.string))
  use opener_tips <- decode.optional_field(
    "opener_tips",
    [],
    decode.list(decode.string),
  )
  use holder_chains <- decode.optional_field(
    "holder_chains",
    [],
    decode.list(decode.string),
  )
  use max_cap_tips <- decode.optional_field(
    "max_cap_tips",
    [],
    decode.list(decode.string),
  )
  decode.success(CompGuide(
    comp_id:,
    archetype:,
    tempo_window:,
    starting_board:,
    item_holder:,
    item_priority:,
    tips:,
    unlock_notes:,
    opener_tips:,
    holder_chains:,
    max_cap_tips:,
  ))
}

fn comp_archetype_decoder() -> Decoder(CompArchetype) {
  use raw <- decode.then(decode.string)
  decode.success(domain.comp_archetype_from_string(raw))
}

// --- Conditional / Off-Meta Comps Codecs ---

pub fn encode_conditional_comps_response(r: ConditionalCompsResponse) -> Json {
  json.object([
    #("baseline_games", json.int(r.baseline_games)),
    #("baseline_avg_place", json.float(r.baseline_avg_place)),
    #("comps", json.array(r.comps, encode_conditional_comp)),
  ])
}

pub fn encode_conditional_comp(c: ConditionalComp) -> Json {
  json.object([
    #("comp_id", json.string(c.comp_id)),
    #("name", json.string(c.name)),
    #(
      "condition_kind",
      json.string(domain.condition_kind_to_string(c.condition_kind)),
    ),
    #("trigger_entity_id", json.string(c.trigger_entity_id)),
    #("trigger_label", json.string(c.trigger_label)),
    #("carry_unit_id", json.string(c.carry_unit_id)),
    #("carry_name", json.string(c.carry_name)),
    #("carry_cost", json.int(c.carry_cost)),
    #("sample_size", json.int(c.sample_size)),
    #("avg_place", json.float(c.avg_place)),
    #("delta", json.float(c.delta)),
    #("top4_rate", json.float(c.top4_rate)),
    #("win_rate", json.float(c.win_rate)),
    #("play_rate", json.float(c.play_rate)),
    #("note", json.string(c.note)),
    #("paired_bis_items", json.array(c.paired_bis_items, json.string)),
    #("early_holders", json.array(c.early_holders, json.string)),
    #("play_tips", json.array(c.play_tips, json.string)),
  ])
}

pub fn conditional_comps_response_decoder() -> Decoder(ConditionalCompsResponse) {
  // Optional: the desktop app can run against an older local server that
  // predates this field; 0 renders as "no baseline yet".
  use baseline_games <- decode.optional_field("baseline_games", 0, decode.int)
  use baseline_avg_place <- decode.field("baseline_avg_place", decode.float)
  use comps <- decode.field("comps", decode.list(conditional_comp_decoder()))
  decode.success(ConditionalCompsResponse(
    baseline_games:,
    baseline_avg_place:,
    comps:,
  ))
}

pub fn conditional_comp_decoder() -> Decoder(ConditionalComp) {
  use comp_id <- decode.field("comp_id", decode.string)
  use name <- decode.field("name", decode.string)
  use condition_kind <- decode.field("condition_kind", condition_kind_decoder())
  use trigger_entity_id <- decode.field("trigger_entity_id", decode.string)
  use trigger_label <- decode.field("trigger_label", decode.string)
  use carry_unit_id <- decode.field("carry_unit_id", decode.string)
  use carry_name <- decode.field("carry_name", decode.string)
  use carry_cost <- decode.field("carry_cost", decode.int)
  use sample_size <- decode.field("sample_size", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use delta <- decode.field("delta", decode.float)
  use top4_rate <- decode.field("top4_rate", decode.float)
  use win_rate <- decode.field("win_rate", decode.float)
  use play_rate <- decode.field("play_rate", decode.float)
  use note <- decode.field("note", decode.string)
  use paired_bis_items <- decode.optional_field(
    "paired_bis_items",
    [],
    decode.list(decode.string),
  )
  use early_holders <- decode.optional_field(
    "early_holders",
    [],
    decode.list(decode.string),
  )
  use play_tips <- decode.optional_field(
    "play_tips",
    [],
    decode.list(decode.string),
  )
  decode.success(ConditionalComp(
    comp_id:,
    name:,
    condition_kind:,
    trigger_entity_id:,
    trigger_label:,
    carry_unit_id:,
    carry_name:,
    carry_cost:,
    sample_size:,
    avg_place:,
    delta:,
    top4_rate:,
    win_rate:,
    play_rate:,
    note:,
    paired_bis_items:,
    early_holders:,
    play_tips:,
  ))
}

fn condition_kind_decoder() -> Decoder(ConditionKind) {
  use raw <- decode.then(decode.string)
  decode.success(domain.condition_kind_from_string(raw))
}

// --- Leaderboard & News Codecs ---

pub fn encode_leaderboard_response(r: LeaderboardResponse) -> Json {
  json.object([
    #("region", json.string(r.region)),
    #("entries", json.array(r.entries, encode_leaderboard_entry)),
    #("source", json.string(r.source)),
  ])
}

fn encode_leaderboard_entry(e: LeaderboardEntry) -> Json {
  json.object([
    #("rank", json.int(e.rank)),
    #("game_name", json.string(e.game_name)),
    #("tag_line", json.string(e.tag_line)),
    #("region", json.string(e.region)),
    #("lp", json.int(e.lp)),
    #("tier_label", json.string(e.tier_label)),
    #("games", json.int(e.games)),
    #("avg_place", json.float(e.avg_place)),
    #("top4_rate", json.float(e.top4_rate)),
    #("win_rate", json.float(e.win_rate)),
    #("top_units", json.array(e.top_units, encode_leaderboard_unit)),
  ])
}

fn encode_leaderboard_unit(u: LeaderboardUnit) -> Json {
  json.object([
    #("unit_id", json.string(u.unit_id)),
    #("name", json.string(u.name)),
    #("cost", json.int(u.cost)),
  ])
}

pub fn leaderboard_response_decoder() -> Decoder(LeaderboardResponse) {
  use region <- decode.field("region", decode.string)
  use entries <- decode.field(
    "entries",
    decode.list(leaderboard_entry_decoder()),
  )
  use source <- decode.optional_field("source", "riot", decode.string)
  decode.success(LeaderboardResponse(region:, entries:, source:))
}

fn leaderboard_entry_decoder() -> Decoder(LeaderboardEntry) {
  use rank <- decode.field("rank", decode.int)
  use game_name <- decode.field("game_name", decode.string)
  use tag_line <- decode.field("tag_line", decode.string)
  use region <- decode.field("region", decode.string)
  use lp <- decode.field("lp", decode.int)
  use tier_label <- decode.field("tier_label", decode.string)
  use games <- decode.field("games", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use top4_rate <- decode.field("top4_rate", decode.float)
  use win_rate <- decode.field("win_rate", decode.float)
  use top_units <- decode.field(
    "top_units",
    decode.list(leaderboard_unit_decoder()),
  )
  decode.success(LeaderboardEntry(
    rank:,
    game_name:,
    tag_line:,
    region:,
    lp:,
    tier_label:,
    games:,
    avg_place:,
    top4_rate:,
    win_rate:,
    top_units:,
  ))
}

fn leaderboard_unit_decoder() -> Decoder(LeaderboardUnit) {
  use unit_id <- decode.field("unit_id", decode.string)
  use name <- decode.field("name", decode.string)
  use cost <- decode.field("cost", decode.int)
  decode.success(LeaderboardUnit(unit_id:, name:, cost:))
}

pub fn encode_news_response(r: NewsResponse) -> Json {
  json.object([
    #("items", json.array(r.items, encode_news_item)),
    #("as_of", json.string(r.as_of)),
  ])
}

fn encode_news_item(i: NewsItem) -> Json {
  json.object([
    #("id", json.string(i.id)),
    #("title", json.string(i.title)),
    #("category", json.string(i.category)),
    #("date_label", json.string(i.date_label)),
    #("pub_date", json.string(i.pub_date)),
    #("summary", json.string(i.summary)),
    #("url", json.string(i.url)),
  ])
}

pub fn news_response_decoder() -> Decoder(NewsResponse) {
  use items <- decode.field("items", decode.list(news_item_decoder()))
  use as_of <- decode.optional_field("as_of", "", decode.string)
  decode.success(NewsResponse(items:, as_of:))
}

fn news_item_decoder() -> Decoder(NewsItem) {
  use id <- decode.field("id", decode.string)
  use title <- decode.field("title", decode.string)
  use category <- decode.field("category", decode.string)
  use date_label <- decode.field("date_label", decode.string)
  // Pre-pub_date payloads (older servers) decode with "" so the feed still
  // renders; the display label remains authoritative for humans.
  use pub_date <- decode.optional_field("pub_date", "", decode.string)
  use summary <- decode.field("summary", decode.string)
  use url <- decode.field("url", decode.string)
  decode.success(NewsItem(
    id:,
    title:,
    category:,
    date_label:,
    pub_date:,
    summary:,
    url:,
  ))
}

// --- Player Profile & Match History Codecs (T-027) ---

pub fn encode_player_profile_response(r: PlayerProfileResponse) -> Json {
  json.object([
    #("summary", encode_player_summary(r.summary)),
    #("matches", json.array(r.matches, encode_match_history_entry)),
  ])
}

fn encode_player_summary(s: PlayerSummary) -> Json {
  json.object([
    #("game_name", json.string(s.game_name)),
    #("tag_line", json.string(s.tag_line)),
    #("region", json.string(s.region)),
    #("rank_label", json.string(s.rank_label)),
    #("lp", json.int(s.lp)),
    #("games", json.int(s.games)),
    #("avg_place", json.float(s.avg_place)),
    #("top4_rate", json.float(s.top4_rate)),
    #("win_rate", json.float(s.win_rate)),
  ])
}

fn encode_match_history_entry(m: MatchHistoryEntry) -> Json {
  json.object([
    #("match_id", json.string(m.match_id)),
    #("patch", json.string(m.patch)),
    #("placement", json.int(m.placement)),
    #("played_at", json.int(m.played_at)),
    #("units", json.array(m.units, encode_match_history_unit)),
    #("traits", json.array(m.traits, encode_match_history_trait)),
    #("augments", json.array(m.augments, json.string)),
    #("queue_id", json.int(m.queue_id)),
  ])
}

fn encode_match_history_unit(u: MatchHistoryUnit) -> Json {
  json.object([
    #("unit_id", json.string(u.unit_id)),
    #("name", json.string(u.name)),
    #("cost", json.int(u.cost)),
    #("star_level", json.int(u.star_level)),
    #("items", json.array(u.items, json.string)),
  ])
}

fn encode_match_history_trait(t: MatchHistoryTrait) -> Json {
  json.object([
    #("name", json.string(t.name)),
    #("tier_level", json.int(t.tier_level)),
  ])
}

pub fn player_profile_response_decoder() -> Decoder(PlayerProfileResponse) {
  use summary <- decode.field("summary", player_summary_decoder())
  use matches <- decode.field(
    "matches",
    decode.list(match_history_entry_decoder()),
  )
  decode.success(PlayerProfileResponse(summary:, matches:))
}

fn player_summary_decoder() -> Decoder(PlayerSummary) {
  use game_name <- decode.field("game_name", decode.string)
  use tag_line <- decode.field("tag_line", decode.string)
  use region <- decode.field("region", decode.string)
  use rank_label <- decode.field("rank_label", decode.string)
  use lp <- decode.field("lp", decode.int)
  use games <- decode.field("games", decode.int)
  use avg_place <- decode.field("avg_place", decode.float)
  use top4_rate <- decode.field("top4_rate", decode.float)
  use win_rate <- decode.field("win_rate", decode.float)
  decode.success(PlayerSummary(
    game_name:,
    tag_line:,
    region:,
    rank_label:,
    lp:,
    games:,
    avg_place:,
    top4_rate:,
    win_rate:,
  ))
}

fn match_history_entry_decoder() -> Decoder(MatchHistoryEntry) {
  use match_id <- decode.field("match_id", decode.string)
  use patch <- decode.field("patch", decode.string)
  use placement <- decode.field("placement", decode.int)
  use played_at <- decode.field("played_at", decode.int)
  use units <- decode.field("units", decode.list(match_history_unit_decoder()))
  use traits <- decode.field(
    "traits",
    decode.list(match_history_trait_decoder()),
  )
  use augments <- decode.field("augments", decode.list(decode.string))
  use queue_id <- decode.optional_field("queue_id", 1100, decode.int)
  decode.success(MatchHistoryEntry(
    match_id:,
    patch:,
    placement:,
    played_at:,
    units:,
    traits:,
    augments:,
    queue_id:,
  ))
}

fn match_history_unit_decoder() -> Decoder(MatchHistoryUnit) {
  use unit_id <- decode.field("unit_id", decode.string)
  use name <- decode.field("name", decode.string)
  use cost <- decode.field("cost", decode.int)
  use star_level <- decode.field("star_level", decode.int)
  use items <- decode.field("items", decode.list(decode.string))
  decode.success(MatchHistoryUnit(unit_id:, name:, cost:, star_level:, items:))
}

fn match_history_trait_decoder() -> Decoder(MatchHistoryTrait) {
  use name <- decode.field("name", decode.string)
  use tier_level <- decode.field("tier_level", decode.int)
  decode.success(MatchHistoryTrait(name:, tier_level:))
}

// --- T-081: Ledger-Driven Augment Tier List Codecs ---

pub fn encode_augment_tiers_response(r: AugmentTiersResponse) -> Json {
  json.object([
    #("scope", json.string(r.scope)),
    #("patch", json.string(r.patch)),
    #("rows", json.array(r.rows, encode_augment_tier_stats)),
  ])
}

fn encode_augment_tier_stats(s: AugmentTierStats) -> Json {
  json.object([
    #("augment_id", json.string(s.augment_id)),
    #("name", json.string(s.name)),
    #("rarity", json.string(s.rarity)),
    #("curated_tier", json.string(s.curated_tier)),
    #("stage_hint", json.string(s.stage_hint)),
    #("note", json.string(s.note)),
    #("stage", json.string(s.stage)),
    #("offers_n", json.int(s.offers_n)),
    #("picks_n", json.int(s.picks_n)),
    #("pick_rate", json.float(s.pick_rate)),
    #(
      "pick_rate_wilson",
      json.array([s.pick_rate_wilson.0, s.pick_rate_wilson.1], json.float),
    ),
    #("avg_place_picked", json.float(s.avg_place_picked)),
    #("avg_place_declined", json.float(s.avg_place_declined)),
    #("offer_conditional_delta", json.float(s.offer_conditional_delta)),
    #("shrunk_delta", json.float(s.shrunk_delta)),
    #("sample_size", json.int(s.sample_size)),
    #("is_low_sample", json.bool(s.is_low_sample)),
  ])
}

pub fn augment_tiers_response_decoder() -> Decoder(AugmentTiersResponse) {
  use scope <- decode.field("scope", decode.string)
  use patch <- decode.field("patch", decode.string)
  use rows <- decode.field("rows", decode.list(augment_tier_stats_decoder()))
  decode.success(AugmentTiersResponse(scope:, patch:, rows:))
}

fn augment_tier_stats_decoder() -> Decoder(AugmentTierStats) {
  use augment_id <- decode.field("augment_id", decode.string)
  use name <- decode.field("name", decode.string)
  use rarity <- decode.field("rarity", decode.string)
  use curated_tier <- decode.field("curated_tier", decode.string)
  use stage_hint <- decode.field("stage_hint", decode.string)
  use note <- decode.field("note", decode.string)
  use stage <- decode.field("stage", decode.string)
  use offers_n <- decode.field("offers_n", decode.int)
  use picks_n <- decode.field("picks_n", decode.int)
  use pick_rate <- decode.field("pick_rate", decode.float)
  use wilson <- decode.field("pick_rate_wilson", wilson_interval_decoder())
  use avg_place_picked <- decode.field("avg_place_picked", decode.float)
  use avg_place_declined <- decode.field("avg_place_declined", decode.float)
  use offer_conditional_delta <- decode.field(
    "offer_conditional_delta",
    decode.float,
  )
  use shrunk_delta <- decode.field("shrunk_delta", decode.float)
  use sample_size <- decode.field("sample_size", decode.int)
  use is_low_sample <- decode.field("is_low_sample", decode.bool)
  decode.success(AugmentTierStats(
    augment_id:,
    name:,
    rarity:,
    curated_tier:,
    stage_hint:,
    note:,
    stage:,
    offers_n:,
    picks_n:,
    pick_rate:,
    pick_rate_wilson: wilson,
    avg_place_picked:,
    avg_place_declined:,
    offer_conditional_delta:,
    shrunk_delta:,
    sample_size:,
    is_low_sample:,
  ))
}

fn wilson_interval_decoder() -> Decoder(#(Float, Float)) {
  use parts <- decode.then(decode.list(decode.float))
  case parts {
    [lo, hi] -> decode.success(#(lo, hi))
    _ -> decode.failure(#(0.0, 0.0), "pick_rate_wilson [lo, hi]")
  }
}

// --- T-083: Recommended Comp Positioning Codecs ---

pub fn encode_comp_positioning(p: domain.CompPositioning) -> Json {
  json.object([
    #("comp_id", json.string(p.comp_id)),
    #("variants", json.array(p.variants, encode_positioning_variant)),
    #("sample_games", json.int(p.sample_games)),
    #(
      "provenance",
      json.string(domain.positioning_provenance_to_string(p.provenance)),
    ),
  ])
}

fn encode_positioning_variant(v: domain.PositioningVariant) -> Json {
  json.object([
    #("name", json.string(v.name)),
    #(
      "positioned_units",
      json.array(v.positioned_units, encode_positioned_unit),
    ),
    #("sample_n", json.int(v.sample_n)),
  ])
}

fn encode_positioned_unit(u: domain.PositionedUnit) -> Json {
  json.object([
    #("unit_id", json.string(u.unit_id)),
    #("name", json.string(u.name)),
    #("board_row", json.int(u.board_row)),
    #("board_col", json.int(u.board_col)),
    #("star_target", json.int(u.star_target)),
    #("role", json.string(domain.position_role_to_string(u.role))),
    #("consensus_pct", json.nullable(u.consensus_pct, json.float)),
  ])
}

pub fn comp_positioning_decoder() -> Decoder(domain.CompPositioning) {
  use comp_id <- decode.field("comp_id", decode.string)
  use variants <- decode.field(
    "variants",
    decode.list(positioning_variant_decoder()),
  )
  use sample_games <- decode.field("sample_games", decode.int)
  use provenance_raw <- decode.field("provenance", decode.string)
  decode.success(domain.CompPositioning(
    comp_id:,
    variants:,
    sample_games:,
    provenance: domain.positioning_provenance_from_string(provenance_raw),
  ))
}

fn positioning_variant_decoder() -> Decoder(domain.PositioningVariant) {
  use name <- decode.field("name", decode.string)
  use positioned_units <- decode.field(
    "positioned_units",
    decode.list(positioned_unit_decoder()),
  )
  use sample_n <- decode.field("sample_n", decode.int)
  decode.success(domain.PositioningVariant(name:, positioned_units:, sample_n:))
}

fn positioned_unit_decoder() -> Decoder(domain.PositionedUnit) {
  use unit_id <- decode.field("unit_id", decode.string)
  use name <- decode.field("name", decode.string)
  use board_row <- decode.field("board_row", decode.int)
  use board_col <- decode.field("board_col", decode.int)
  use star_target <- decode.field("star_target", decode.int)
  use role_raw <- decode.field("role", decode.string)
  use consensus_pct <- decode.optional_field(
    "consensus_pct",
    None,
    decode.optional(decode.float),
  )
  decode.success(domain.PositionedUnit(
    unit_id:,
    name:,
    board_row:,
    board_col:,
    star_target:,
    role: domain.position_role_from_string(role_raw),
    consensus_pct:,
  ))
}

// --- T-130: local identity ---

pub fn encode_local_identity(i: domain.LocalIdentity) -> Json {
  json.object([
    #("profile_id", json.string(i.profile_id)),
    #("display_name", json.string(i.display_name)),
    #("accounts", json.array(i.accounts, encode_identity_account)),
  ])
}

fn encode_identity_account(a: domain.IdentityAccount) -> Json {
  json.object([
    #("game_name", json.string(a.game_name)),
    #("tag_line", json.string(a.tag_line)),
    #("platform", json.string(a.platform)),
    #(
      "verification_method",
      json.string(domain.verification_method_to_string(a.verification_method)),
    ),
    #("unlocks_private", json.bool(a.unlocks_private)),
  ])
}

pub fn local_identity_decoder() -> Decoder(domain.LocalIdentity) {
  use profile_id <- decode.field("profile_id", decode.string)
  use display_name <- decode.field("display_name", decode.string)
  use accounts <- decode.field(
    "accounts",
    decode.list(identity_account_decoder()),
  )
  decode.success(domain.LocalIdentity(profile_id:, display_name:, accounts:))
}

fn identity_account_decoder() -> Decoder(domain.IdentityAccount) {
  use game_name <- decode.field("game_name", decode.string)
  use tag_line <- decode.field("tag_line", decode.string)
  use platform <- decode.field("platform", decode.string)
  use method_s <- decode.field("verification_method", decode.string)
  use unlocks_private <- decode.field("unlocks_private", decode.bool)
  case domain.verification_method_from_string(method_s) {
    Ok(verification_method) ->
      decode.success(domain.IdentityAccount(
        game_name:,
        tag_line:,
        platform:,
        verification_method:,
        unlocks_private:,
      ))
    Error(_) ->
      decode.failure(
        domain.IdentityAccount("", "", "", domain.ManualClaim, False),
        "VerificationMethod",
      )
  }
}

pub fn encode_account_status(a: domain.AccountStatus) -> Json {
  json.object([
    #("configured", json.bool(a.configured)),
    #("signed_in", json.bool(a.signed_in)),
    #("email", json.string(a.email)),
    #("handle", json.string(a.handle)),
    #("display_name", json.string(a.display_name)),
    #("needs_handle", json.bool(a.needs_handle)),
  ])
}

pub fn account_status_decoder() -> Decoder(domain.AccountStatus) {
  use configured <- decode.field("configured", decode.bool)
  use signed_in <- decode.field("signed_in", decode.bool)
  use email <- decode.optional_field("email", "", decode.string)
  use handle <- decode.optional_field("handle", "", decode.string)
  use display_name <- decode.optional_field("display_name", "", decode.string)
  use needs_handle <- decode.optional_field("needs_handle", False, decode.bool)
  decode.success(domain.AccountStatus(
    configured:,
    signed_in:,
    email:,
    handle:,
    display_name:,
    needs_handle:,
  ))
}
