import gleam/list
import gleam/option.{type Option}
import gleam/string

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

pub type GameMode {
  AllModes
  RankedMode
  NormalMode
  DoubleUpMode
  /// T-154: Hyper Roll (queue 1130).
  HyperRollMode
}

/// T-154: every game mode in chip order.
pub const game_modes = [
  AllModes,
  RankedMode,
  NormalMode,
  DoubleUpMode,
  HyperRollMode,
]

pub fn game_mode_label(mode: GameMode) -> String {
  case mode {
    AllModes -> "ALL"
    RankedMode -> "RANKED"
    NormalMode -> "NORMAL"
    DoubleUpMode -> "DOUBLE UP"
    HyperRollMode -> "HYPER ROLL"
  }
}

/// The mode of a stored match's Riot queue ID (unknown queues map to ALL).
pub fn game_mode_from_queue_id(queue_id: Int) -> GameMode {
  case queue_id {
    1100 -> RankedMode
    1090 -> NormalMode
    1160 -> DoubleUpMode
    1130 -> HyperRollMode
    _ -> AllModes
  }
}

pub fn game_mode_to_queue_id(mode: GameMode) -> Option(Int) {
  case mode {
    AllModes -> option.None
    RankedMode -> option.Some(1100)
    NormalMode -> option.Some(1090)
    DoubleUpMode -> option.Some(1160)
    HyperRollMode -> option.Some(1130)
  }
}

pub fn game_mode_to_string(mode: GameMode) -> String {
  case mode {
    AllModes -> "all"
    RankedMode -> "ranked"
    NormalMode -> "normal"
    DoubleUpMode -> "double_up"
    HyperRollMode -> "hyper_roll"
  }
}

pub fn game_mode_from_string(raw: String) -> GameMode {
  case raw {
    "ranked" | "1100" -> RankedMode
    "normal" | "1090" -> NormalMode
    "double_up" | "doubleup" | "1160" -> DoubleUpMode
    "hyper_roll" | "hyperroll" | "turbo" | "1130" -> HyperRollMode
    _ -> AllModes
  }
}

pub type IntBounds {
  IntBounds(min: Option(Int), max: Option(Int))
}

pub type ItemFamily {
  Artifact
  Radiant
  Emblem
  Support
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
  ItemFamilyFilter(family: ItemFamily, excluded: Bool)
  CleanSample(holder: Option(String))
  HasAugment(augment_id: String, stage: Option(AugmentStage))
  ExcludeAugment(augment_id: String)
}

pub type PivotDimension {
  ByUnit
  ByItem
  ByTrait
  ByAugment
  ByCarryTrio(unit_id: String)
  ByHolder(item_id: String)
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
    /// 95% confidence interval half-width (`1.96 * sd / sqrt(n)`) for the
    /// placement estimate, surfaced in Explorer tooltips (audit polish item 4)
    ci95: Float,
    /// Conservative worst-case shrunk placement (`shrunk + 0.5 * CI`, capped
    /// at 8.0) so sample uncertainty stays visible to players
    worst_case: Float,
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
    /// Star level the comp needs on this unit (0 = no badge): see
    /// `hexglass/comp_roles`.
    star_target: Int,
    /// The comp's main tank (it gets a tank BiS strip).
    is_tank: Bool,
    /// Role tag from the unit's builds: "ad_carry", "ap_carry", "tank",
    /// "util" or "" (see `comp_roles.assign_roles`).
    role: String,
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
    force_conditions: List(String),
    /// How Thief's Gloves does in this comp's games (any holder), and who
    /// holds it best. `None` when no game in the comp used it.
    thiefs_gloves: Option(ItemInsight),
  )
}

/// An item's record inside one comp: games where any unit held it, their
/// average placement, the delta vs the comp's average, and the unit that
/// held it most.
pub type ItemInsight {
  ItemInsight(
    item_id: String,
    holder_id: String,
    holder_name: String,
    sample_size: Int,
    avg_place: Float,
    delta: Float,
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
    opener_tips: List(String),
    holder_chains: List(String),
    max_cap_tips: List(String),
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
    paired_bis_items: List(String),
    early_holders: List(String),
    play_tips: List(String),
  )
}

pub type ConditionalCompsResponse {
  ConditionalCompsResponse(
    /// Matches behind `baseline_avg_place`. Zero means the average is the
    /// lobby prior, not a measurement.
    baseline_games: Int,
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
  LeaderboardResponse(
    region: String,
    entries: List(LeaderboardEntry),
    /// T-091: "riot" (live or cached league-v1) or "demo" (placeholder
    /// roster, no key). An entry with `avg_place == 0.0` has no ledger games,
    /// so its avg / top-4 / win rates are unknown.
    source: String,
  )
}

pub type NewsItem {
  NewsItem(
    id: String,
    title: String,
    category: String,
    date_label: String,
    /// Machine-readable publication date, ISO-8601 `YYYY-MM-DD` (the
    /// display-only `date_label` above may be a range or set name).
    pub_date: String,
    summary: String,
    url: String,
  )
}

pub type NewsResponse {
  NewsResponse(
    items: List(NewsItem),
    /// T-092: the date the curated feed was last checked (links verified).
    as_of: String,
  )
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
    /// T-154: Riot queue ID (1100 ranked, 1090 normal, 1160 Double Up,
    /// 1130 Hyper Roll).
    queue_id: Int,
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

// --- T-081: Ledger-Driven Augment Tier List ---

/// One augment row in the tier list: curated editorial fields merged with
/// offer-conditional ledger aggregates. `pick_rate_wilson` is the Wilson score
/// interval (z = 1.96) of `pick_rate_given_offered` as fractions in [0, 1].
/// `offer_conditional_delta` = E[place | picked] − E[place | declined the same
/// offer] (negative is good); `shrunk_delta` is the same delta after
/// Empirical-Bayes shrinkage on both sides. `sample_size` is the offer count
/// (the denominator of the offer-conditional estimator).
pub type AugmentTierStats {
  AugmentTierStats(
    augment_id: String,
    name: String,
    rarity: String,
    curated_tier: String,
    stage_hint: String,
    note: String,
    stage: String,
    offers_n: Int,
    picks_n: Int,
    pick_rate: Float,
    pick_rate_wilson: #(Float, Float),
    avg_place_picked: Float,
    avg_place_declined: Float,
    offer_conditional_delta: Float,
    shrunk_delta: Float,
    sample_size: Int,
    is_low_sample: Bool,
  )
}

/// Response envelope for `GET /api/augments/tiers`. `scope` echoes the request
/// scope ("personal" | "group"); `patch` echoes the requested patch or "all".
pub type AugmentTiersResponse {
  AugmentTiersResponse(
    scope: String,
    patch: String,
    rows: List(AugmentTierStats),
  )
}

// --- T-083: Recommended Comp Positioning ---

/// Board role for a positioned unit. Multiple options are always offered
/// (STANDARD | CORNER variants) — never a single command (Riot policy).
pub type PositionRole {
  Carry
  Frontline
  Utility
}

pub fn position_role_to_string(role: PositionRole) -> String {
  case role {
    Carry -> "carry"
    Frontline -> "frontline"
    Utility -> "utility"
  }
}

pub fn position_role_from_string(raw: String) -> PositionRole {
  case raw {
    "carry" -> Carry
    "frontline" -> Frontline
    _ -> Utility
  }
}

/// One unit on the recommended 4x7 final board (the player's own half:
/// row 0 = back row nearest the bench, rows 0-3, columns 0-6).
/// `consensus_pct` is `Some(share)` only for data-backed rows (the % of
/// qualifying games where the unit sat on exactly this cell); template rows
/// carry `None`.
pub type PositionedUnit {
  PositionedUnit(
    unit_id: String,
    name: String,
    board_row: Int,
    board_col: Int,
    star_target: Int,
    role: PositionRole,
    consensus_pct: Option(Float),
  )
}

/// One named positioning variant. `sample_n` is the number of qualifying
/// games behind it (0 for authored templates).
pub type PositioningVariant {
  PositioningVariant(
    name: String,
    positioned_units: List(PositionedUnit),
    sample_n: Int,
  )
}

/// Where a positioning recommendation comes from: aggregated top-4 boards
/// (`ConsensusData`) or the authored per-archetype template (`TemplateOnly`).
pub type PositioningProvenance {
  ConsensusData
  TemplateOnly
}

pub fn positioning_provenance_to_string(p: PositioningProvenance) -> String {
  case p {
    ConsensusData -> "consensus"
    TemplateOnly -> "template"
  }
}

pub fn positioning_provenance_from_string(
  raw: String,
) -> PositioningProvenance {
  case raw {
    "consensus" -> ConsensusData
    _ -> TemplateOnly
  }
}

pub type CompPositioning {
  CompPositioning(
    comp_id: String,
    variants: List(PositioningVariant),
    sample_games: Int,
    provenance: PositioningProvenance,
  )
}

/// T-146: the one region vocabulary for every region chip (Riot platform
/// IDs). The server also accepts short aliases such as "NA" and "EUW".
pub const platform_regions = ["NA1", "EUW1", "KR", "OC1"]

// --- T-130: local profiles and connected accounts ---

/// How a Riot account was connected to a local profile. Only LCU and
/// Riot-resolved (`dev_key`) connections with a verified time unlock private
/// (`local_personal`) data; a manual claim never does.
pub type VerificationMethod {
  VerifiedByLcu
  VerifiedByDevKey
  ManualClaim
}

pub fn verification_method_to_string(m: VerificationMethod) -> String {
  case m {
    VerifiedByLcu -> "lcu"
    VerifiedByDevKey -> "dev_key"
    ManualClaim -> "manual"
  }
}

pub fn verification_method_from_string(
  raw: String,
) -> Result(VerificationMethod, Nil) {
  case raw {
    "lcu" -> Ok(VerifiedByLcu)
    "dev_key" -> Ok(VerifiedByDevKey)
    "manual" -> Ok(ManualClaim)
    _ -> Error(Nil)
  }
}

/// One connected Riot account as the client sees it. The PUUID stays on the
/// server; the Riot ID is a display cache.
pub type IdentityAccount {
  IdentityAccount(
    game_name: String,
    tag_line: String,
    platform: String,
    verification_method: VerificationMethod,
    unlocks_private: Bool,
  )
}

/// The active local profile and its connected accounts (`GET /api/identity`).
pub type LocalIdentity {
  LocalIdentity(
    profile_id: String,
    display_name: String,
    accounts: List(IdentityAccount),
  )
}

/// The community account signed in on this machine. Session tokens never
/// leave the local server, so this is everything the app knows about it.
pub type AccountStatus {
  AccountStatus(
    /// False when the server has no community project configured.
    configured: Bool,
    signed_in: Bool,
    email: String,
    handle: String,
    display_name: String,
    /// True until the player replaces the placeholder handle.
    needs_handle: Bool,
  )
}

pub fn signed_out_account(configured: Bool) -> AccountStatus {
  AccountStatus(
    configured:,
    signed_in: False,
    email: "",
    handle: "",
    display_name: "",
    needs_handle: False,
  )
}

/// Handles are 3–24 letters, digits or underscores (matches the database).
pub fn account_handle_valid(handle: String) -> Bool {
  let len = string.length(handle)
  len >= 3
  && len <= 24
  && list.all(string.to_graphemes(handle), fn(g) {
    string.contains(
      "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_",
      g,
    )
  })
}
