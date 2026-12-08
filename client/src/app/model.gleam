//// T-116: the app's state and message types, split out of
//// `hexglass_client.gleam` so per-hub update and view modules can import
//// them with no import cycle. `hexglass_client` keeps init/update/view.

import api/client.{type AugmentOption, type CatalogMetadata} as api
import app/bookmarks.{type Deletion}
import app/comp_browse
import app/comp_editor
import app/drafts.{type LoggerDraft}
import gleam/dict.{type Dict}
import gleam/option.{type Option}
import hexglass/collab_solver.{type CustomCollabComp}
import hexglass/domain.{
  type AugmentStage, type AugmentTiersResponse, type CompGuide,
  type CompPositioning, type CompTier, type CompsResponse, type ConditionKind,
  type ConditionalComp, type ConditionalCompsResponse, type DataScope,
  type ExplorerFilter, type ExplorerQuery, type ExplorerResponse,
  type LeaderboardResponse, type MetaComp, type NewsResponse,
  type PivotDimension, type PlayerProfileResponse, type RankTier,
  type SavedBookmark, type SortColumn, type StagedAugmentPick,
}
import hexglass/study_group.{type StudyGroupState}
import rsvp
import views/account_card
import views/filter_picker.{type FilterCategory}
import views/hud_strip.{type HudModuleToggle, type HudModules, type HudOpacity}
import views/leaderboard.{type LeaderboardQueue, type LeaderboardSort}

pub type ViewMode {
  HomeView
  AugmentsView
  MetaComps
  MyComps
  BrowseComps
  ConditionalComps
  CollabBuilder
  Leaderboard
  PlayerProfile
  StudyGroup
  NewsFeed
  Fundamentals
  ExplorerWorkspace
  TrustView
  CompactOverlayHud
}

pub type Theme {
  ThemeObsidian
  ThemeNocturne
  ThemeGraphite
}

pub type Model {
  Model(
    mode: ViewMode,
    theme: Theme,
    click_through: Bool,
    restore_click_through: Bool,
    command_input: String,
    query: ExplorerQuery,
    loaded_pivot: PivotDimension,
    loaded_explorer_query: Option(#(ExplorerQuery, domain.GameMode)),
    explorer_sub_filter: String,
    explorer_region: String,
    explorer_show_trends: Bool,
    /// T-141: the bookmarks sidebar drawer is open (only matters at ≤980px).
    explorer_sidebar_open: Bool,
    /// T-147: the topbar MORE menu (secondary routes) is open.
    nav_more_open: Bool,
    filters_more_open: Bool,
    /// T-149: the text most recently copied to the clipboard.
    last_copied: String,
    /// T-150: a `#/comps?comp=<id>` link waiting for the comps list.
    pending_comp_id: Option(String),
    /// T-150: shown on the comps page when a linked comp is not in the list.
    comps_notice: Option(String),
    /// T-151: a collab board link that could not be read.
    collab_notice: Option(String),
    /// Pre-launch audit: one-shot action feedback (bookmark saves, augment
    /// logging, catalog/bookmark load failures) surfaced on every route.
    action_notice: Option(String),
    /// T-154: the profile match-history queue filter.
    profile_queue: domain.GameMode,
    /// T-131: the active local profile and its connected accounts.
    identity: Option(domain.LocalIdentity),
    identity_notice: Option(String),
    /// The community account and its sign-in form state.
    account: Option(domain.AccountStatus),
    account_step: account_card.AccountStep,
    account_email: String,
    account_code: String,
    account_handle: String,
    account_name: String,
    account_editing: Bool,
    account_busy: Bool,
    account_notice: Option(String),
    /// "My comps": the saved list and the comp being edited.
    editor: comp_editor.State,
    browse: comp_browse.State,
    /// The League client's logged-in account the desktop found:
    /// (game name, tag, puuid).
    lcu_offer: Option(#(String, String, String)),
    explorer_share_input: String,
    explorer_dsl_error: Option(String),
    explorer_fetch_error: Option(String),
    home_trend_failed_art: List(String),
    explorer_share_error: Option(String),
    explorer_request_seq: Int,
    explorer_response_revision: Int,
    explorer_cache: Dict(String, ExplorerResponse),
    /// True once any explorer response has been received this session. A
    /// re-query (RANK / MIN / pivot switch...) then keeps the prior table or
    /// empty state on screen while loading instead of flashing the boot-time
    /// loading skeleton.
    explorer_has_response: Bool,
    response: ExplorerResponse,
    catalog: CatalogMetadata,
    picker_open: Bool,
    picker_category: FilterCategory,
    picker_query: String,
    comps_response: CompsResponse,
    comps_response_revision: Int,
    comps_tier_filter: Option(CompTier),
    comps_x_tier: Bool,
    comps_force_list: Bool,
    comps_visible_count: Int,
    expanded_comp_id: Option(String),
    selected_comp: Option(MetaComp),
    selected_comp_guide: Option(CompGuide),
    comp_positioning: Option(CompPositioning),
    comp_positioning_variant: String,
    comps_loading: Bool,
    comps_fetch_error: Option(String),
    conditional_response: ConditionalCompsResponse,
    conditional_kind_filter: Option(ConditionKind),
    conditional_loading: Bool,
    conditional_fetched_scope: Option(DataScope),
    collab_selected_ids: List(String),
    collab_inspirations: Int,
    collab_search_query: String,
    collab_cost_filter: Option(Int),
    collab_sona_trait: String,
    leaderboard_region: String,
    leaderboard_search: String,
    leaderboard_sort: LeaderboardSort,
    leaderboard_queue: LeaderboardQueue,
    leaderboard_visible_count: Int,
    leaderboard_loading: Bool,
    leaderboard_fetched: Bool,
    leaderboard_error: Option(String),
    leaderboard_response: LeaderboardResponse,
    news_response: NewsResponse,
    /// T-148: a news fetch is in flight (drives the Lumen loading state).
    news_loading: Bool,
    news_fetch_error: Option(String),
    news_fetched: Bool,
    augment_tiers: AugmentTiersResponse,
    augment_tiers_loading: Bool,
    augment_tiers_fetched_for: Option(#(DataScope, Option(String), String)),
    augment_tiers_error: Option(String),
    augment_tiers_rarity: String,
    augment_tiers_stage: String,
    augment_tiers_scope: DataScope,
    player_riot_id: String,
    player_region: String,
    player_profile: Option(PlayerProfileResponse),
    selected_match_review: Option(domain.MatchHistoryEntry),
    player_loading: Bool,
    player_lookup_enabled: Bool,
    omnibox_open: Bool,
    omnibox_return_focus: Option(fn() -> Nil),
    omnibox_query: String,
    omnibox_active_index: Int,
    bookmarks: List(SavedBookmark),
    bookmark_deletions: Dict(String, Deletion),
    bookmark_delete_token: Int,
    bookmark_label_input: String,
    bookmark_follow_live: Bool,
    hud_opacity: HudOpacity,
    hud_modules: HudModules,
    hud_explorer_open: Bool,
    hud_restore_drawer_click_through: Bool,
    hud_carry_search: String,
    hud_carry_index: Int,
    hud_build_undo: Option(#(List(ExplorerFilter), List(ExplorerFilter))),
    hud_chrome_open: Bool,
    ocr_opt_in: Bool,
    augment_popup_open: Bool,
    augment_popup_stage: AugmentStage,
    augment_popup_offers: List(String),
    study_group: StudyGroupState,
    playbook_title_input: String,
    playbook_notes_input: String,
    review_stage_input: String,
    review_comment_input: String,
    hud_recipe_query: String,
    augment_catalog: List(AugmentOption),
    logger_open: Bool,
    logger_stage: AugmentStage,
    logger_query: String,
    logger_unpicked: List(String),
    logger_has_draft: Bool,
    logger_draft_revision: Int,
    session_id: String,
    session_picks: List(StagedAugmentPick),
    fundamentals_section: Option(String),
    fundamentals_mode: String,
    fundamentals_query: String,
    active_patch: String,
    demo_data: Bool,
    local_profile_name: Option(String),
    selected_patch: Option(String),
    patch_follows_live: Bool,
    live_status_pending: Bool,
    /// Shared RANKED | NORMAL | DOUBLE UP game-mode filter (Category 2 audit
    /// polish item 1) kept in lockstep across EXPLORER + COMPS.
    game_mode: domain.GameMode,
    loading: Bool,
    explorer_waiting_long: Bool,
    error: Option(String),
    dismissed_error: Option(String),
  )
}

pub type Msg {
  ToggleViewMode
  CycleTheme
  SelectViewMode(ViewMode)
  SelectFundamentalsSection(Option(String))
  OpenFundamentalsSection(String)
  SelectFundamentalsMode(String)
  FundamentalsQueryChanged(String)
  SelectGameMode(domain.GameMode)
  RouteHashChanged(String)
  ToggleClickThrough
  CommandInputChanged(String)
  CommandKeyDown(String)
  SubmitCommandFilters
  RemoveFilter(Int)
  ClearAllFilters
  ToggleFilterPicker
  SelectPickerCategory(FilterCategory)
  PickerQueryChanged(String)
  AddGuidedFilter(ExplorerFilter)
  AddGuidedHolderFamily(domain.ItemFamily, Bool)
  ToggleCleanSample
  SelectPivot(PivotDimension)
  SelectExplorerSubFilter(String)
  SelectExplorerRegion(String)
  ToggleExplorerTrends
  ToggleExplorerSidebar
  ToggleNavMore
  ToggleExplorerMoreFilters
  RouteShortcut(Int)
  OmniboxShortcut
  CopyText(String)
  SelectProfileQueue(domain.GameMode)
  IdentityLoaded(Result(domain.LocalIdentity, rsvp.Error))
  IdentityConnected(Result(domain.LocalIdentity, rsvp.Error))
  AccountLoaded(Result(domain.AccountStatus, rsvp.Error))
  AccountEmailChanged(String)
  AccountCodeChanged(String)
  AccountHandleChanged(String)
  AccountNameChanged(String)
  AccountSendCode
  AccountCodeSent(Result(String, rsvp.Error))
  AccountVerifyCode
  AccountUseOtherEmail
  AccountDiscord
  AccountDiscordUrl(Result(String, rsvp.Error))
  AccountCheckSignedIn
  AccountEdit
  AccountSaveProfile
  AccountSignOut
  CompEditorMsg(comp_editor.Msg)
  CompBrowseMsg(comp_browse.Msg)
  /// A reply from the comp service, with the editor's `account_session`
  /// at the time the request was sent.
  CompEditorReply(account_session: Int, reply: comp_editor.Msg)
  SaveMetaCompAsMine
  SaveCollabBoard(CustomCollabComp)
  LcuSummonerFound(String, String, String)
  AcceptLcuOffer
  DismissLcuOffer
  ExplorerShareInputChanged(String)
  LoadExplorerShareCode
  RetryExplorer
  ExplorerStillWorking(Int)
  DismissError(String)
  ExplorerLoadedWithSeq(Int, Result(ExplorerResponse, rsvp.Error))
  ConditionalCompsLoadedForScope(
    DataScope,
    Result(ConditionalCompsResponse, rsvp.Error),
  )
  AugmentTiersLoadedForQuery(
    #(DataScope, Option(String), String),
    Result(AugmentTiersResponse, rsvp.Error),
  )
  LeaderboardLoadedForRegion(String, Result(LeaderboardResponse, rsvp.Error))
  TauriOverlayConfig(Int, Bool, Bool)
  TauriClickThroughSynced(Bool)
  TauriOcrSynced(Bool)
  TauriOcrPrefill
  TauriCollabPrefill
  ToggleHudChrome
  SelectScope(DataScope)
  SelectRankFloor(RankTier)
  SelectMinSample(Int)
  SelectPatch(Option(String))
  SelectSort(SortColumn)
  StatusLoaded(Result(api.StatusInfo, rsvp.Error))
  DrillDownRow(String)
  HomeExploreTrend(String)
  RetryHome
  HomeTrendArtFailed(String)
  SelectCompsTierFilter(Option(CompTier))
  SelectCompsXTier
  ToggleCompsForceList
  LoadMoreComps
  ToggleCompExpanded(String)
  OpenCompGuide(MetaComp)
  CloseCompGuide
  OpenCompInExplorer(MetaComp)
  CompPositioningLoaded(Result(CompPositioning, rsvp.Error))
  SelectPositioningVariant(String)
  SelectConditionalKind(Option(ConditionKind))
  OpenConditionalInExplorer(ConditionalComp)
  ToggleCollabUnit(String)
  ClearCollabUnits
  AdjustCollabInspirations(Int)
  CollabSearchChanged(String)
  CollabCostFilterSelected(Option(Int))
  SelectCollabSonaTrait(String)
  OpenCollabInExplorer(CustomCollabComp)
  SelectLeaderboardRegion(String)
  LeaderboardSearchChanged(String)
  LoadMoreLeaderboard
  OpenLeaderboardPlayer(String, String, String)
  PlayerRiotIdChanged(String)
  PlayerRegionSelected(String)
  ConnectPlayer
  SetLocalProfile
  OpenMatchReview(domain.MatchHistoryEntry)
  CloseMatchReview
  OpenOmnibox
  OpenOmniboxFrom(String)
  CloseOmnibox
  GlobalEscapePressed
  OmniboxQueryChanged(String)
  OmniboxMove(Int)
  OmniboxTab(Bool)
  OmniboxJumpUnit(String)
  BookmarkLabelChanged(String)
  ToggleBookmarkFollowLive(Bool)
  SaveCurrentBookmark
  LoadBookmark(SavedBookmark)
  DeleteBookmark(String)
  UndoBookmarkDelete(String)
  CommitBookmarkDelete(String, Int)
  SelectHudOpacity(HudOpacity)
  ToggleHudModule(HudModuleToggle)
  ToggleHudExplorerDrawer
  HudCarrySearchChanged(String)
  HudHighlightCarry(Int)
  HudSelectCarry(String)
  HudSelectPivot(PivotDimension)
  HudFocusResult(Option(String))
  HudDrillDown(String)
  HudBackspace
  ToggleOcrOptIn
  OpenAugmentPopup(List(String))
  CloseAugmentPopup
  PopupPickAugment(String)
  PlaybookTitleChanged(String)
  PlaybookNotesChanged(String)
  PublishPlaybook
  ReviewStageChanged(String)
  ReviewCommentChanged(String)
  AddMatchStageNote(String)
  OpenGroupScopeInExplorer
  HudRecipeQueryChanged(String)
  OpenAugmentLogger
  CloseAugmentLogger
  LoggerQueryChanged(String)
  LoggerKeyDown(String)
  LoggerSelectStage(AugmentStage)
  LoggerAddUnpicked(String)
  LoggerRemoveUnpicked(String)
  LoggerCommitPick(String)
  ExplorerLoaded(Result(ExplorerResponse, rsvp.Error))
  CompsLoaded(Result(CompsResponse, rsvp.Error))
  CompsPatchReturned(Option(String), Result(CompsResponse, rsvp.Error))
  CompGuideLoaded(Result(CompGuide, rsvp.Error))
  ConditionalCompsLoaded(Result(ConditionalCompsResponse, rsvp.Error))
  LeaderboardLoaded(Result(LeaderboardResponse, rsvp.Error))
  NewsLoaded(Result(NewsResponse, rsvp.Error))
  AugmentTiersLoaded(Result(AugmentTiersResponse, rsvp.Error))
  SelectAugmentsRarity(String)
  SelectAugmentsStage(String)
  SelectAugmentsScope(DataScope)
  OpenAugmentInExplorer(String)
  PlayerProfileLoaded(Result(PlayerProfileResponse, rsvp.Error))
  BookmarksLoaded(Result(List(SavedBookmark), rsvp.Error))
  CatalogLoaded(Result(CatalogMetadata, rsvp.Error))
  AugmentStaged(Result(String, rsvp.Error))
  LoggerPickStaged(
    Int,
    StagedAugmentPick,
    LoggerDraft,
    Result(String, rsvp.Error),
  )
  BookmarkSaved(Result(SavedBookmark, rsvp.Error))
  BookmarkDeleted(String, Result(String, rsvp.Error))
}
