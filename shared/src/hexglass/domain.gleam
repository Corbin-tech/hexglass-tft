import gleam/option.{type Option}

pub type AugmentStage {
  Stage21
  Stage32
  Stage42
}

pub type RankTier {
  AllRanks
  EmeraldPlus
  DiamondPlus
  MasterPlus
  GrandmasterPlus
  Challenger
}

pub type DataScope {
  /// Public Riot Match-v1 dataset (units, traits, items, placements)
  PublicRiotApi
  /// Local personal ledger (includes captured augment placements)
  LocalPersonal
  /// Opt-in self-hosted study group ledger
  GroupSynced
}

pub type IntBounds {
  IntBounds(min: Option(Int), max: Option(Int))
}

/// Core Explorer Filter AST — mirrors & extends Tactics.tools Advanced Explorer
pub type ExplorerFilter {
  HasUnit(
    unit_id: String,
    stars: IntBounds,
    item_count: IntBounds,
    required_items: List(String),
    excluded_items: List(String),
  )
  ExcludeUnit(unit_id: String)
  HasTrait(trait_id: String, min_tier: Int, max_tier: Option(Int))
  ExcludeTrait(trait_id: String)
  HasItem(item_id: String, holder_unit_id: Option(String))
  ExcludeItem(item_id: String)
  HasAugment(augment_id: String, stage: Option(AugmentStage))
  ExcludeAugment(augment_id: String)
}

pub type PivotDimension {
  ByUnit
  ByItem
  ByTrait
  ByAugment
  ByCarryTrio(unit_id: String)
}

pub type SortColumn {
  SortByAvgPlace
  SortByDelta
  SortByTop4Rate
  SortByWinRate
  SortBySampleSize
}

pub type ExplorerQuery {
  ExplorerQuery(
    patch: Option(String),
    rank_floor: RankTier,
    scope: DataScope,
    filters: List(ExplorerFilter),
    pivot: PivotDimension,
    min_sample: Int,
    sort_by: SortColumn,
  )
}

pub type SavedBookmark {
  SavedBookmark(
    id: String,
    label: String,
    /// When True, ignores saved patch and auto-rolls to current live patch
    follow_live_patch: Bool,
    query: ExplorerQuery,
  )
}

pub type StatBucket {
  StatBucket(
    entity_id: String,
    display_name: String,
    sample_size: Int,
    avg_place: Float,
    /// Negative delta = stronger placement than filtered baseline
    delta: Float,
    /// Bayesian-shrunk estimate to prevent low-n noise from dominating rankings
    shrunk_place: Float,
    top4_rate: Float,
    win_rate: Float,
    pick_rate: Float,
  )
}

pub type ExplorerResponse {
  ExplorerResponse(
    baseline_games: Int,
    baseline_avg_place: Float,
    baseline_top4_rate: Float,
    baseline_win_rate: Float,
    rows: List(StatBucket),
  )
}

/// Local augment capture staged before Riot Match-v1 finalizes
pub type StagedAugmentPick {
  StagedAugmentPick(
    session_id: String,
    stage: AugmentStage,
    picked_augment_id: String,
    offered_augment_ids: List(String),
    captured_at_unix: Int,
  )
}

pub fn rank_tier_to_int(tier: RankTier) -> Int {
  case tier {
    AllRanks -> 0
    EmeraldPlus -> 1
    DiamondPlus -> 2
    MasterPlus -> 3
    GrandmasterPlus -> 4
    Challenger -> 5
  }
}

pub fn rank_tier_from_int(n: Int) -> RankTier {
  case n {
    1 -> EmeraldPlus
    2 -> DiamondPlus
    3 -> MasterPlus
    4 -> GrandmasterPlus
    5 -> Challenger
    _ -> AllRanks
  }
}

pub fn scope_to_string(scope: DataScope) -> String {
  case scope {
    PublicRiotApi -> "public_riot"
    LocalPersonal -> "local_personal"
    GroupSynced -> "group_synced"
  }
}

pub fn stage_to_string(stage: AugmentStage) -> String {
  case stage {
    Stage21 -> "2-1"
    Stage32 -> "3-2"
    Stage42 -> "4-2"
  }
}

pub type CompTier {
  TierS
  TierA
  TierB
  TierC
}

pub type BisItemStat {
  BisItemStat(
    item_id: String,
    display_name: String,
    icon_path: String,
    sample_size: Int,
    avg_place: Float,
    delta: Float,
  )
}

pub type CompUnit {
  CompUnit(
    unit_id: String,
    display_name: String,
    icon_path: String,
    cost: Int,
    avg_star: Float,
    is_carry: Bool,
    bis_items: List(BisItemStat),
  )
}

pub type CompTrait {
  CompTrait(
    trait_id: String,
    display_name: String,
    icon_path: String,
    tier_level: Int,
  )
}

pub type MetaComp {
  MetaComp(
    comp_id: String,
    name: String,
    tier: CompTier,
    sample_size: Int,
    avg_place: Float,
    shrunk_place: Float,
    top4_rate: Float,
    win_rate: Float,
    play_rate: Float,
    primary_trait_id: String,
    primary_carry_id: String,
    traits: List(CompTrait),
    units: List(CompUnit),
    tank_bis: List(BisItemStat),
    utility_items: List(BisItemStat),
    utility_holder: String,
  )
}

pub type CompsResponse {
  CompsResponse(total_games: Int, comps: List(MetaComp))
}

pub fn comp_tier_to_string(tier: CompTier) -> String {
  case tier {
    TierS -> "S"
    TierA -> "A"
    TierB -> "B"
    TierC -> "C"
  }
}

pub fn comp_tier_from_string(raw: String) -> CompTier {
  case raw {
    "S" -> TierS
    "A" -> TierA
    "B" -> TierB
    _ -> TierC
  }
}

pub fn comp_tier_rank(tier: CompTier) -> Int {
  case tier {
    TierS -> 0
    TierA -> 1
    TierB -> 2
    TierC -> 3
  }
}

/// Active Set 19 (Prismatic Tour) launch patch identifier.
pub const set19_active_patch = "19.1"

/// Returns True for Set 19 7-cost headline units (Baron Nashor, Rakan, Smeech, Sona).
pub fn is_seven_cost(cost: Int) -> Bool {
  cost >= 7
}

pub type CompArchetype {
  SlowRoll5
  SlowRoll6
  SlowRoll7
  Fast8
  Fast9
  Vertical
  Flex
}

pub type CompGuide {
  CompGuide(
    comp_id: String,
    archetype: CompArchetype,
    tempo_window: String,
    starting_board: List(String),
    item_holder: String,
    item_priority: List(String),
    tips: List(String),
    unlock_notes: List(String),
  )
}

pub fn comp_archetype_to_string(arch: CompArchetype) -> String {
  case arch {
    SlowRoll5 -> "Lvl 5 Slow Roll"
    SlowRoll6 -> "Lvl 6 Reroll"
    SlowRoll7 -> "Lvl 7 Reroll"
    Fast8 -> "Fast 8"
    Fast9 -> "Fast 9"
    Vertical -> "Vertical"
    Flex -> "Flex"
  }
}

pub fn comp_archetype_from_string(raw: String) -> CompArchetype {
  case raw {
    "Lvl 5 Slow Roll" -> SlowRoll5
    "Lvl 6 Reroll" -> SlowRoll6
    "Lvl 7 Reroll" -> SlowRoll7
    "Fast 8" -> Fast8
    "Fast 9" -> Fast9
    "Vertical" -> Vertical
    _ -> Flex
  }
}

pub type ConditionKind {
  ArtifactDependent
  SpatDependent
  HeroAugmentDependent
  TraitAugmentDependent
}

pub type ConditionalComp {
  ConditionalComp(
    comp_id: String,
    name: String,
    condition_kind: ConditionKind,
    trigger_entity_id: String,
    trigger_label: String,
    carry_unit_id: String,
    carry_name: String,
    carry_cost: Int,
    sample_size: Int,
    avg_place: Float,
    delta: Float,
    top4_rate: Float,
    win_rate: Float,
    play_rate: Float,
    note: String,
  )
}

pub type ConditionalCompsResponse {
  ConditionalCompsResponse(
    baseline_avg_place: Float,
    comps: List(ConditionalComp),
  )
}

pub fn condition_kind_to_string(kind: ConditionKind) -> String {
  case kind {
    ArtifactDependent -> "artifact"
    SpatDependent -> "spat"
    HeroAugmentDependent -> "hero_augment"
    TraitAugmentDependent -> "trait_augment"
  }
}

pub fn condition_kind_from_string(raw: String) -> ConditionKind {
  case raw {
    "artifact" -> ArtifactDependent
    "spat" -> SpatDependent
    "hero_augment" -> HeroAugmentDependent
    _ -> TraitAugmentDependent
  }
}

pub fn condition_kind_label(kind: ConditionKind) -> String {
  case kind {
    ArtifactDependent -> "ARTIFACT"
    SpatDependent -> "SPAT / EMBLEM"
    HeroAugmentDependent -> "HERO AUGMENT"
    TraitAugmentDependent -> "TRAIT AUGMENT"
  }
}

pub type LeaderboardUnit {
  LeaderboardUnit(unit_id: String, name: String, cost: Int)
}

pub type LeaderboardEntry {
  LeaderboardEntry(
    rank: Int,
    game_name: String,
    tag_line: String,
    region: String,
    lp: Int,
    tier_label: String,
    games: Int,
    avg_place: Float,
    top4_rate: Float,
    win_rate: Float,
    top_units: List(LeaderboardUnit),
  )
}

pub type LeaderboardResponse {
  LeaderboardResponse(region: String, entries: List(LeaderboardEntry))
}

pub type NewsItem {
  NewsItem(
    id: String,
    title: String,
    category: String,
    date_label: String,
    summary: String,
    url: String,
  )
}

pub type NewsResponse {
  NewsResponse(items: List(NewsItem))
}

pub type MatchHistoryUnit {
  MatchHistoryUnit(
    unit_id: String,
    name: String,
    cost: Int,
    star_level: Int,
    items: List(String),
  )
}

pub type MatchHistoryTrait {
  MatchHistoryTrait(name: String, tier_level: Int)
}

pub type MatchHistoryEntry {
  MatchHistoryEntry(
    match_id: String,
    patch: String,
    placement: Int,
    played_at: Int,
    units: List(MatchHistoryUnit),
    traits: List(MatchHistoryTrait),
    augments: List(String),
  )
}

pub type PlayerSummary {
  PlayerSummary(
    game_name: String,
    tag_line: String,
    region: String,
    rank_label: String,
    lp: Int,
    games: Int,
    avg_place: Float,
    top4_rate: Float,
    win_rate: Float,
  )
}

pub type PlayerProfileResponse {
  PlayerProfileResponse(
    summary: PlayerSummary,
    matches: List(MatchHistoryEntry),
  )
}
