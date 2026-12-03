import api/client.{type AugmentOption, type CatalogMetadata} as api
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver.{type CustomCollabComp}
import hexglass/domain.{
  type AugmentStage, type AugmentTiersResponse, type CompGuide,
  type CompPositioning, type CompTier, type CompsResponse, type ConditionKind,
  type ConditionalComp, type ConditionalCompsResponse, type DataScope,
  type ExplorerFilter, type ExplorerQuery, type ExplorerResponse,
  type LeaderboardResponse, type MetaComp, type NewsResponse,
  type PivotDimension, type PlayerProfileResponse, type RankTier,
  type SavedBookmark, type SortColumn, type StagedAugmentPick, type StatBucket,
  AllRanks, ArtifactDependent, ByAugment, ByCarryTrio, ByItem, ByTrait, ByUnit,
  CompsResponse, ConditionalCompsResponse, ExplorerQuery, ExplorerResponse,
  HasAugment, HasItem, HasTrait, HasUnit, HeroAugmentDependent, IntBounds,
  LeaderboardResponse, LocalPersonal, NewsResponse, SavedBookmark,
  SortByAvgPlace, SortByDelta, SortBySampleSize, SortByTop4Rate, SortByWinRate,
  SpatDependent, Stage21, StagedAugmentPick, TraitAugmentDependent,
}
import hexglass/query_parser
import hexglass/set19_catalog
import hexglass/study_group.{type StudyGroupState}
import lustre
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import rsvp
import ui/glyphs.{
  type Glyph, GlyphCollab, GlyphComps, GlyphExplorer, GlyphHome, GlyphHud,
  GlyphItems, GlyphLadder, GlyphNews, GlyphOffMeta, GlyphProfile, GlyphSearch,
  GlyphStudy, GlyphTheme,
}
import ui/mascot
import ui/primitives
import views/augment_logger
import views/augment_popup
import views/augment_tiers
import views/collab_builder
import views/comp_detail
import views/comps
import views/conditional_comps
import views/explorer
import views/filter_picker.{type FilterCategory, CatUnits}
import views/footer
import views/fundamentals
import views/game_review
import views/home
import views/hud_strip.{
  type HudModuleToggle, type HudModules, type HudOpacity, HudModules, Opacity100,
  ToggleAugments, ToggleBookmarks, ToggleCompItems, ToggleRecipes,
}
import views/leaderboard.{
  type LeaderboardQueue, type LeaderboardSort, QueueRanked, SortByRank,
}
import views/news_feed
import views/omnibox
import views/player_profile
import views/study_group_hub

@external(javascript, "./keyboard_ffi.mjs", "register_global_keys")
fn register_global_keys(
  on_open_omnibox: fn() -> Nil,
  on_toggle_hud_explorer: fn() -> Nil,
  on_escape: fn() -> Nil,
) -> Nil

@external(javascript, "./storage_ffi.mjs", "load_pref")
fn load_pref(key: String, fallback: String) -> String

@external(javascript, "./storage_ffi.mjs", "save_pref")
fn save_pref(key: String, value: String) -> Nil

@external(javascript, "./route_hash_ffi.mjs", "current_route_hash")
fn current_route_hash() -> String

@external(javascript, "./route_hash_ffi.mjs", "sync_route_hash")
fn sync_route_hash(slug: String) -> Nil

@external(javascript, "./route_hash_ffi.mjs", "register_hash_change")
fn register_hash_change(on_hash_change: fn(String) -> Nil) -> Nil

pub type ViewMode {
  HomeView
  AugmentsView
  MetaComps
  ConditionalComps
  CollabBuilder
  Leaderboard
  PlayerProfile
  StudyGroup
  NewsFeed
  Fundamentals
  ExplorerWorkspace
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
    explorer_sub_filter: String,
    explorer_region: String,
    explorer_show_trends: Bool,
    explorer_share_input: String,
    response: ExplorerResponse,
    catalog: CatalogMetadata,
    picker_open: Bool,
    picker_category: FilterCategory,
    picker_query: String,
    comps_response: CompsResponse,
    comps_tier_filter: Option(CompTier),
    comps_x_tier: Bool,
    comps_force_list: Bool,
    expanded_comp_id: Option(String),
    selected_comp: Option(MetaComp),
    selected_comp_guide: Option(CompGuide),
    comp_positioning: Option(CompPositioning),
    comp_positioning_variant: String,
    comps_loading: Bool,
    conditional_response: ConditionalCompsResponse,
    conditional_kind_filter: Option(ConditionKind),
    conditional_loading: Bool,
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
    leaderboard_response: LeaderboardResponse,
    news_response: NewsResponse,
    augment_tiers: AugmentTiersResponse,
    augment_tiers_loading: Bool,
    augment_tiers_error: Option(String),
    augment_tiers_rarity: String,
    augment_tiers_stage: String,
    augment_tiers_scope: DataScope,
    player_riot_id: String,
    player_region: String,
    player_profile: Option(PlayerProfileResponse),
    selected_match_review: Option(domain.MatchHistoryEntry),
    player_loading: Bool,
    omnibox_open: Bool,
    omnibox_query: String,
    bookmarks: List(SavedBookmark),
    bookmark_label_input: String,
    bookmark_follow_live: Bool,
    hud_opacity: HudOpacity,
    hud_modules: HudModules,
    hud_explorer_open: Bool,
    ocr_opt_in: Bool,
    augment_popup_open: Bool,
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
    session_id: String,
    session_picks: List(StagedAugmentPick),
    fundamentals_section: Option(String),
    active_patch: String,
    demo_data: Bool,
    local_profile_name: Option(String),
    selected_patch: Option(String),
    /// Shared RANKED | NORMAL | DOUBLE UP game-mode filter (Category 2 audit
    /// polish item 1) kept in lockstep across EXPLORER + COMPS.
    game_mode: domain.GameMode,
    loading: Bool,
    error: Option(String),
  )
}

pub type Msg {
  ToggleViewMode
  CycleTheme
  SelectViewMode(ViewMode)
  SelectFundamentalsSection(Option(String))
  OpenFundamentalsSection(String)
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
  SelectPivot(PivotDimension)
  SelectExplorerSubFilter(String)
  SelectExplorerRegion(String)
  ToggleExplorerTrends
  ExplorerShareInputChanged(String)
  LoadExplorerShareCode
  SelectScope(DataScope)
  SelectRankFloor(RankTier)
  SelectMinSample(Int)
  SelectPatch(Option(String))
  SelectSort(SortColumn)
  StatusLoaded(Result(api.StatusInfo, rsvp.Error))
  DrillDownRow(String)
  HomeExploreTrend(String)
  SelectCompsTierFilter(Option(CompTier))
  SelectCompsXTier
  ToggleCompsForceList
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
  SelectLeaderboardSort(LeaderboardSort)
  SelectLeaderboardQueue(LeaderboardQueue)
  LoadMoreLeaderboard
  OpenLeaderboardPlayer(String, String, String)
  PlayerRiotIdChanged(String)
  PlayerRegionSelected(String)
  ConnectPlayer
  SetLocalProfile
  LocalProfileSaved(Result(String, rsvp.Error))
  OpenMatchReview(domain.MatchHistoryEntry)
  CloseMatchReview
  OpenOmnibox
  CloseOmnibox
  GlobalEscapePressed
  OmniboxQueryChanged(String)
  OmniboxJumpUnit(String)
  BookmarkLabelChanged(String)
  ToggleBookmarkFollowLive(Bool)
  SaveCurrentBookmark
  LoadBookmark(SavedBookmark)
  DeleteBookmark(String)
  SelectHudOpacity(HudOpacity)
  ToggleHudModule(HudModuleToggle)
  ToggleHudExplorerDrawer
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
  LoggerCommitPick(String)
  ExplorerLoaded(Result(ExplorerResponse, rsvp.Error))
  CompsLoaded(Result(CompsResponse, rsvp.Error))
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
  BookmarkSaved(Result(SavedBookmark, rsvp.Error))
  BookmarkDeleted(Result(String, rsvp.Error))
}

pub fn app() -> lustre.App(Nil, Model, Msg) {
  lustre.application(init, update, view)
}

pub fn main() {
  let assert Ok(_) = lustre.start(app(), "#app", Nil)
  Nil
}

fn global_keys_effect() -> Effect(Msg) {
  effect.from(fn(dispatch) {
    register_global_keys(
      fn() { dispatch(OpenOmnibox) },
      fn() { dispatch(ToggleHudExplorerDrawer) },
      fn() { dispatch(GlobalEscapePressed) },
    )
  })
}

/// Audit polish item 3: listen for browser Back/Forward hashchange events and
/// route them into the app so the URL hash and active view stay in lockstep.
fn route_hash_effect() -> Effect(Msg) {
  effect.from(fn(dispatch) {
    register_hash_change(fn(raw) { dispatch(RouteHashChanged(raw)) })
  })
}

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let initial_query = load_saved_explorer_query()
  // A deep-linked hash (#/comps) wins over the stored route; otherwise we
  // hydrate the last persisted tab from localStorage (T-069 + audit item 3).
  let saved_mode = case current_route_hash() {
    "" -> parse_route(load_pref("hexglass_route", "home"))
    hash -> parse_hash(hash)
  }
  let empty_resp = ExplorerResponse(0, 4.5, 50.0, 12.5, [])
  let empty_comps = CompsResponse(0, [])
  let empty_cond = ConditionalCompsResponse(4.5, [])
  let fallback = filter_picker.fallback_catalog()
  let saved_theme = parse_theme(load_pref("hexglass_theme", "obsidian"))
  let saved_riot_id = load_pref("hexglass_profile_id", "HexPlayer#NA1")
  let saved_region =
    validate_region(load_pref("hexglass_profile_region", "NA1"))
  // Shared game-mode filter (RANKED | NORMAL | DOUBLE UP), persisted so a
  // reload keeps the mode across both EXPLORER and COMPS (audit item 1).
  let saved_game_mode =
    domain.game_mode_from_string(load_pref("hexglass_explorer_mode", "all"))
  let model =
    Model(
      mode: saved_mode,
      theme: saved_theme,
      click_through: False,
      restore_click_through: False,
      command_input: "",
      query: initial_query,
      loaded_pivot: initial_query.pivot,
      explorer_sub_filter: "all",
      explorer_region: "ALL",
      explorer_show_trends: False,
      explorer_share_input: "",
      response: empty_resp,
      catalog: fallback,
      picker_open: False,
      picker_category: CatUnits,
      picker_query: "",
      comps_response: empty_comps,
      comps_tier_filter: None,
      comps_x_tier: False,
      comps_force_list: False,
      expanded_comp_id: None,
      selected_comp: None,
      selected_comp_guide: None,
      comp_positioning: None,
      comp_positioning_variant: "STANDARD",
      comps_loading: True,
      conditional_response: empty_cond,
      conditional_kind_filter: None,
      conditional_loading: True,
      collab_selected_ids: [],
      collab_inspirations: 0,
      collab_search_query: "",
      collab_cost_filter: None,
      collab_sona_trait: "",
      leaderboard_region: "ALL",
      leaderboard_search: "",
      leaderboard_sort: SortByRank,
      leaderboard_queue: QueueRanked,
      leaderboard_visible_count: 20,
      leaderboard_response: LeaderboardResponse("ALL", [], "riot"),
      news_response: NewsResponse([], ""),
      augment_tiers: domain.AugmentTiersResponse(
        scope: "personal",
        patch: domain.set19_active_patch,
        rows: [],
      ),
      augment_tiers_loading: True,
      augment_tiers_error: None,
      augment_tiers_rarity: "silver",
      augment_tiers_stage: "all",
      augment_tiers_scope: LocalPersonal,
      player_riot_id: saved_riot_id,
      player_region: saved_region,
      player_profile: None,
      selected_match_review: None,
      player_loading: True,
      omnibox_open: False,
      omnibox_query: "",
      bookmarks: [],
      bookmark_label_input: "",
      bookmark_follow_live: True,
      hud_opacity: Opacity100,
      hud_modules: parse_hud_modules(load_pref("hexglass_hud_prefs", "1011")),
      hud_explorer_open: False,
      ocr_opt_in: False,
      augment_popup_open: False,
      augment_popup_offers: [],
      study_group: study_group.initial_group_state(),
      playbook_title_input: "",
      playbook_notes_input: "",
      review_stage_input: "4-2",
      review_comment_input: "",
      hud_recipe_query: "",
      augment_catalog: fallback.augments,
      logger_open: False,
      logger_stage: Stage21,
      logger_query: "",
      logger_unpicked: [],
      session_id: "session_live_1",
      session_picks: [],
      fundamentals_section: None,
      active_patch: domain.set19_active_patch,
      demo_data: False,
      local_profile_name: None,
      selected_patch: initial_query.patch,
      game_mode: saved_game_mode,
      loading: True,
      error: None,
    )
  let fx =
    effect.batch([
      global_keys_effect(),
      route_hash_effect(),
      api.fetch_status(StatusLoaded),
      api.fetch_explorer(initial_query, saved_game_mode, ExplorerLoaded),
      api.fetch_comps(
        initial_query.scope,
        initial_query.rank_floor,
        initial_query.patch,
        saved_game_mode,
        CompsLoaded,
      ),
      api.fetch_conditional_comps(initial_query.scope, ConditionalCompsLoaded),
      api.fetch_leaderboard("ALL", LeaderboardLoaded),
      api.fetch_news(NewsLoaded),
      api.fetch_augment_tiers(
        LocalPersonal,
        initial_query.patch,
        "all",
        AugmentTiersLoaded,
      ),
      api.fetch_player_profile(saved_riot_id, saved_region, PlayerProfileLoaded),
      api.fetch_bookmarks(BookmarksLoaded),
      api.fetch_catalog_metadata(CatalogLoaded),
    ])
  #(model, fx)
}

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleViewMode -> {
      let next_mode = case model.mode {
        CompactOverlayHud -> ExplorerWorkspace
        _ -> CompactOverlayHud
      }
      #(Model(..model, mode: next_mode), effect.none())
    }

    CycleTheme -> {
      let next = next_theme(model.theme)
      save_pref("hexglass_theme", theme_attr(next))
      #(Model(..model, theme: next), effect.none())
    }

    SelectViewMode(next_mode) -> {
      save_route(next_mode)
      let next_fund_section = case next_mode {
        Fundamentals -> model.fundamentals_section
        _ -> None
      }
      #(
        Model(
          ..model,
          mode: next_mode,
          error: None,
          fundamentals_section: next_fund_section,
          selected_comp: None,
          selected_comp_guide: None,
          comp_positioning: None,
          comp_positioning_variant: "STANDARD",
        ),
        case next_mode {
          MetaComps ->
            api.fetch_comps(
              model.query.scope,
              model.query.rank_floor,
              model.selected_patch,
              model.game_mode,
              CompsLoaded,
            )
          ConditionalComps ->
            api.fetch_conditional_comps(
              model.query.scope,
              ConditionalCompsLoaded,
            )
          Leaderboard ->
            api.fetch_leaderboard(model.leaderboard_region, LeaderboardLoaded)
          NewsFeed -> api.fetch_news(NewsLoaded)
          AugmentsView ->
            api.fetch_augment_tiers(
              model.augment_tiers_scope,
              model.selected_patch,
              model.augment_tiers_stage,
              AugmentTiersLoaded,
            )
          PlayerProfile ->
            api.fetch_player_profile(
              model.player_riot_id,
              model.player_region,
              PlayerProfileLoaded,
            )
          _ -> effect.none()
        },
      )
    }

    SelectFundamentalsSection(sec) -> #(
      Model(..model, fundamentals_section: sec),
      effect.none(),
    )

    OpenFundamentalsSection(sec) -> {
      save_route(Fundamentals)
      #(
        Model(
          ..model,
          mode: Fundamentals,
          fundamentals_section: Some(sec),
          selected_comp: None,
          selected_comp_guide: None,
          comp_positioning: None,
          comp_positioning_variant: "STANDARD",
        ),
        effect.none(),
      )
    }

    RouteHashChanged(raw) -> {
      // Browser Back/Forward: follow the hash unless we are already there.
      // Delegates to SelectViewMode so the target view refreshes its data;
      // save_route re-syncing the same hash is a no-op (no event loop).
      let next_mode = parse_hash(raw)
      case next_mode == model.mode {
        True -> #(model, effect.none())
        False -> update(model, SelectViewMode(next_mode))
      }
    }

    ToggleClickThrough -> #(
      Model(..model, click_through: !model.click_through),
      effect.none(),
    )

    CommandInputChanged(val) -> #(
      Model(..model, command_input: val),
      effect.none(),
    )

    CommandKeyDown("Tab") ->
      case
        explorer.autocomplete_suggestion(model.command_input, model.catalog)
      {
        Some(completed) -> #(
          Model(..model, command_input: completed),
          effect.none(),
        )
        None -> #(model, effect.none())
      }

    CommandKeyDown("Backspace") ->
      case model.command_input == "", list.reverse(model.query.filters) {
        True, [_, ..rest_rev] -> {
          let next_query =
            ExplorerQuery(..model.query, filters: list.reverse(rest_rev))
          run_explorer_query(Model(..model, query: next_query))
        }
        _, _ -> #(model, effect.none())
      }

    CommandKeyDown(_) -> #(model, effect.none())

    SubmitCommandFilters -> {
      let parsed = query_parser.parse_tokens(model.command_input)
      case parsed {
        [] -> #(Model(..model, command_input: ""), effect.none())
        _ -> {
          let next_filters = list.append(model.query.filters, parsed)
          let next_query = ExplorerQuery(..model.query, filters: next_filters)
          run_explorer_query(
            Model(..model, command_input: "", query: next_query),
          )
        }
      }
    }

    RemoveFilter(idx) -> {
      let next_filters =
        model.query.filters
        |> list.index_fold([], fn(acc, item, i) {
          case i == idx {
            True -> acc
            False -> [item, ..acc]
          }
        })
        |> list.reverse
      let next_query = ExplorerQuery(..model.query, filters: next_filters)
      run_explorer_query(Model(..model, query: next_query))
    }

    ClearAllFilters -> {
      let next_query = ExplorerQuery(..model.query, filters: [])
      run_explorer_query(Model(..model, query: next_query))
    }

    ToggleFilterPicker -> #(
      Model(..model, picker_open: !model.picker_open, picker_query: ""),
      effect.none(),
    )

    SelectPickerCategory(cat) -> #(
      Model(..model, picker_category: cat),
      effect.none(),
    )

    PickerQueryChanged(val) -> #(
      Model(..model, picker_query: val),
      effect.none(),
    )

    AddGuidedFilter(filter) -> {
      let next_filters = list.append(model.query.filters, [filter])
      let next_query = ExplorerQuery(..model.query, filters: next_filters)
      run_explorer_query(Model(..model, query: next_query, picker_query: ""))
    }

    SelectPivot(dim) -> {
      let next_query = ExplorerQuery(..model.query, pivot: dim)
      run_explorer_query(
        Model(..model, query: next_query, explorer_sub_filter: "all"),
      )
    }

    SelectExplorerSubFilter(sub) -> #(
      Model(..model, explorer_sub_filter: sub),
      effect.none(),
    )

    SelectExplorerRegion(reg) -> #(
      Model(..model, explorer_region: reg),
      effect.none(),
    )

    ToggleExplorerTrends -> #(
      Model(..model, explorer_show_trends: !model.explorer_show_trends),
      effect.none(),
    )

    ExplorerShareInputChanged(val) -> #(
      Model(..model, explorer_share_input: val),
      effect.none(),
    )

    LoadExplorerShareCode ->
      case explorer.decode_share_code(model.explorer_share_input) {
        Ok(#(decoded_query, decoded_region)) ->
          run_explorer_query(
            Model(
              ..model,
              query: decoded_query,
              explorer_region: decoded_region,
              explorer_share_input: "",
            ),
          )
        Error(_) -> #(model, effect.none())
      }

    SelectScope(scope) -> {
      let next_query = ExplorerQuery(..model.query, scope: scope)
      save_explorer_query(next_query)
      let next_model =
        Model(
          ..model,
          query: next_query,
          loading: True,
          comps_loading: True,
          conditional_loading: True,
          error: None,
        )
      #(
        next_model,
        effect.batch([
          api.fetch_explorer(next_query, model.game_mode, ExplorerLoaded),
          api.fetch_comps(
            scope,
            next_query.rank_floor,
            model.selected_patch,
            model.game_mode,
            CompsLoaded,
          ),
          api.fetch_conditional_comps(scope, ConditionalCompsLoaded),
        ]),
      )
    }

    SelectRankFloor(rank) -> {
      let next_query = ExplorerQuery(..model.query, rank_floor: rank)
      save_explorer_query(next_query)
      let next_model =
        Model(
          ..model,
          query: next_query,
          loading: True,
          comps_loading: True,
          error: None,
        )
      #(
        next_model,
        effect.batch([
          api.fetch_explorer(next_query, model.game_mode, ExplorerLoaded),
          api.fetch_comps(
            next_query.scope,
            rank,
            model.selected_patch,
            model.game_mode,
            CompsLoaded,
          ),
        ]),
      )
    }

    SelectMinSample(n) -> {
      let next_query = ExplorerQuery(..model.query, min_sample: n)
      run_explorer_query(Model(..model, query: next_query))
    }

    SelectPatch(patch) -> {
      // Patch selector (LIVE / ALL): keeps Explorer + Comps in lockstep so
      // stale-patch rows can never silently mix with live-patch meta.
      let next_query = ExplorerQuery(..model.query, patch: patch)
      save_explorer_query(next_query)
      #(
        Model(..model, query: next_query, selected_patch: patch, loading: True),
        effect.batch([
          api.fetch_explorer(next_query, model.game_mode, ExplorerLoaded),
          api.fetch_comps(
            next_query.scope,
            next_query.rank_floor,
            patch,
            model.game_mode,
            CompsLoaded,
          ),
        ]),
      )
    }

    StatusLoaded(Ok(status)) -> #(
      Model(
        ..model,
        active_patch: status.active_patch,
        demo_data: status.demo_data,
      ),
      effect.none(),
    )

    StatusLoaded(Error(_)) -> #(model, effect.none())

    SelectSort(col) -> {
      let next_query = ExplorerQuery(..model.query, sort_by: col)
      let sorted_rows = sort_rows(model.response.rows, col)
      let next_resp = ExplorerResponse(..model.response, rows: sorted_rows)
      run_explorer_query(Model(..model, query: next_query, response: next_resp))
    }

    DrillDownRow(entity_id) -> {
      let new_filter = filter_for_drill_down(model.query.pivot, entity_id)
      let next_filters = list.append(model.query.filters, [new_filter])
      let next_query = ExplorerQuery(..model.query, filters: next_filters)
      run_explorer_query(Model(..model, query: next_query))
    }

    HomeExploreTrend(entity_id) -> {
      let new_filter = filter_for_drill_down(model.loaded_pivot, entity_id)
      let next_query =
        ExplorerQuery(..model.query, filters: [new_filter], min_sample: 1)
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    SelectCompsTierFilter(tier) -> #(
      Model(..model, comps_tier_filter: tier, comps_x_tier: False),
      effect.none(),
    )

    SelectCompsXTier -> #(
      Model(
        ..model,
        comps_x_tier: True,
        comps_tier_filter: None,
        comps_force_list: False,
      ),
      effect.none(),
    )

    ToggleCompsForceList -> #(
      Model(
        ..model,
        comps_force_list: !model.comps_force_list,
        comps_x_tier: False,
      ),
      effect.none(),
    )

    ToggleCompExpanded(comp_id) -> {
      let next_id = case model.expanded_comp_id == Some(comp_id) {
        True -> None
        False -> Some(comp_id)
      }
      #(Model(..model, expanded_comp_id: next_id), effect.none())
    }

    OpenCompGuide(comp) -> #(
      Model(
        ..model,
        mode: MetaComps,
        omnibox_open: False,
        omnibox_query: "",
        selected_comp: Some(comp),
        selected_comp_guide: None,
        comp_positioning: None,
        comp_positioning_variant: "STANDARD",
      ),
      effect.batch([
        api.fetch_comp_guide(comp.comp_id, CompGuideLoaded),
        api.fetch_comp_positioning(
          comp.comp_id,
          model.selected_patch,
          CompPositioningLoaded,
        ),
      ]),
    )

    CloseCompGuide -> #(
      Model(
        ..model,
        selected_comp: None,
        selected_comp_guide: None,
        comp_positioning: None,
        comp_positioning_variant: "STANDARD",
      ),
      effect.none(),
    )

    OpenCompInExplorer(comp) -> {
      let filters = [
        HasTrait(comp.primary_trait_id, 1, None),
        HasUnit(
          comp.primary_carry_id,
          IntBounds(None, None),
          IntBounds(None, None),
          [],
          [],
        ),
      ]
      let next_query =
        ExplorerQuery(
          ..model.query,
          filters: filters,
          pivot: ByItem,
          min_sample: 1,
        )
      run_explorer_query(
        Model(
          ..model,
          mode: ExplorerWorkspace,
          selected_comp: None,
          selected_comp_guide: None,
          comp_positioning: None,
          comp_positioning_variant: "STANDARD",
          query: next_query,
        ),
      )
    }

    SelectConditionalKind(kind) -> #(
      Model(..model, conditional_kind_filter: kind),
      effect.none(),
    )

    OpenConditionalInExplorer(comp) -> {
      let resolve_item_id = fn(name: String) {
        let lower = string.lowercase(name)
        case
          list.find(set19_catalog.all_set19_items(), fn(i) {
            string.lowercase(i.name) == lower
            || string.lowercase(i.api_name) == lower
          })
        {
          Ok(found) -> found.api_name
          Error(_) -> name
        }
      }
      let filters = case comp.condition_kind {
        ArtifactDependent | SpatDependent -> {
          let paired_filters =
            list.map(comp.paired_bis_items, fn(item_name) {
              HasItem(resolve_item_id(item_name), Some(comp.carry_unit_id))
            })
          list.flatten([
            [HasItem(comp.trigger_entity_id, Some(comp.carry_unit_id))],
            paired_filters,
            [
              HasUnit(
                comp.carry_unit_id,
                IntBounds(None, None),
                IntBounds(None, None),
                [],
                [],
              ),
            ],
          ])
        }
        HeroAugmentDependent | TraitAugmentDependent -> [
          HasAugment(comp.trigger_entity_id, None),
          HasUnit(
            comp.carry_unit_id,
            IntBounds(None, None),
            IntBounds(None, None),
            [],
            [],
          ),
        ]
      }
      let next_query =
        ExplorerQuery(
          ..model.query,
          filters: filters,
          pivot: ByUnit,
          min_sample: 1,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    ToggleCollabUnit(unit_id) -> {
      let next_ids = case list.contains(model.collab_selected_ids, unit_id) {
        True -> list.filter(model.collab_selected_ids, fn(id) { id != unit_id })
        False -> list.append(model.collab_selected_ids, [unit_id])
      }
      #(Model(..model, collab_selected_ids: next_ids), effect.none())
    }

    ClearCollabUnits -> #(
      Model(..model, collab_selected_ids: []),
      effect.none(),
    )

    AdjustCollabInspirations(delta) -> {
      let raw = model.collab_inspirations + delta
      let clamped = case raw {
        n if n < 0 -> 0
        n if n > 20 -> 20
        n -> n
      }
      #(Model(..model, collab_inspirations: clamped), effect.none())
    }

    CollabSearchChanged(val) -> #(
      Model(..model, collab_search_query: val),
      effect.none(),
    )

    CollabCostFilterSelected(cost) -> #(
      Model(..model, collab_cost_filter: cost),
      effect.none(),
    )

    SelectCollabSonaTrait(trait) -> #(
      Model(..model, collab_sona_trait: trait),
      effect.none(),
    )

    OpenCollabInExplorer(comp) -> {
      let next_query =
        ExplorerQuery(
          ..model.query,
          filters: [
            HasUnit(
              comp.primary_carry_id,
              IntBounds(None, None),
              IntBounds(None, None),
              [],
              [],
            ),
          ],
          pivot: ByItem,
          min_sample: 1,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    SelectLeaderboardRegion(reg) -> #(
      Model(..model, leaderboard_region: reg, leaderboard_visible_count: 20),
      api.fetch_leaderboard(reg, LeaderboardLoaded),
    )

    LeaderboardSearchChanged(val) -> #(
      Model(..model, leaderboard_search: val, leaderboard_visible_count: 20),
      effect.none(),
    )

    SelectLeaderboardSort(sort) -> #(
      Model(..model, leaderboard_sort: sort),
      effect.none(),
    )

    SelectLeaderboardQueue(queue) -> #(
      Model(..model, leaderboard_queue: queue),
      effect.none(),
    )

    LoadMoreLeaderboard -> #(
      Model(
        ..model,
        leaderboard_visible_count: int.min(
          100,
          model.leaderboard_visible_count + 20,
        ),
      ),
      effect.none(),
    )

    OpenLeaderboardPlayer(game_name, tag_line, region) -> {
      let riot_id = game_name <> "#" <> tag_line
      let safe_reg = validate_region(region)
      save_pref("hexglass_profile_id", riot_id)
      save_pref("hexglass_profile_region", safe_reg)
      #(
        Model(
          ..model,
          mode: PlayerProfile,
          player_riot_id: riot_id,
          player_region: safe_reg,
          player_loading: True,
        ),
        api.fetch_player_profile(riot_id, safe_reg, PlayerProfileLoaded),
      )
    }

    PlayerRiotIdChanged(val) -> #(
      Model(..model, player_riot_id: val),
      effect.none(),
    )

    PlayerRegionSelected(reg) -> {
      let safe_reg = validate_region(reg)
      save_pref("hexglass_profile_region", safe_reg)
      #(
        Model(..model, player_region: safe_reg, player_loading: True),
        api.fetch_player_profile(
          model.player_riot_id,
          safe_reg,
          PlayerProfileLoaded,
        ),
      )
    }

    SetLocalProfile -> #(
      Model(..model, error: None),
      api.set_local_profile(
        model.player_riot_id,
        model.player_region,
        LocalProfileSaved,
      ),
    )

    LocalProfileSaved(Ok(name)) -> #(
      Model(..model, local_profile_name: Some(name)),
      effect.none(),
    )

    LocalProfileSaved(Error(err)) -> #(
      Model(..model, error: Some(api.error_label(err))),
      effect.none(),
    )

    ConnectPlayer -> {
      save_pref("hexglass_profile_id", model.player_riot_id)
      save_pref("hexglass_profile_region", model.player_region)
      #(
        Model(
          ..model,
          selected_match_review: None,
          player_loading: True,
          error: None,
        ),
        api.fetch_player_profile(
          model.player_riot_id,
          model.player_region,
          PlayerProfileLoaded,
        ),
      )
    }

    OpenMatchReview(entry) -> #(
      Model(..model, selected_match_review: Some(entry)),
      effect.none(),
    )

    CloseMatchReview -> #(
      Model(..model, selected_match_review: None),
      effect.none(),
    )

    OpenOmnibox -> #(
      Model(..model, omnibox_open: True, omnibox_query: ""),
      effect.none(),
    )

    CloseOmnibox -> #(
      Model(..model, omnibox_open: False, omnibox_query: ""),
      effect.none(),
    )

    GlobalEscapePressed ->
      case
        model.omnibox_open,
        model.augment_popup_open,
        model.logger_open,
        model.hud_explorer_open
      {
        True, _, _, _ -> update(model, CloseOmnibox)
        _, True, _, _ -> update(model, CloseAugmentPopup)
        _, _, True, _ -> update(model, CloseAugmentLogger)
        _, _, _, True -> #(
          Model(..model, hud_explorer_open: False),
          effect.none(),
        )
        False, False, False, False -> #(model, effect.none())
      }

    OmniboxQueryChanged(val) -> #(
      Model(..model, omnibox_query: val),
      effect.none(),
    )

    OmniboxJumpUnit(unit_id) -> {
      let next_query =
        ExplorerQuery(
          ..model.query,
          filters: [
            HasUnit(
              unit_id,
              IntBounds(None, None),
              IntBounds(None, None),
              [],
              [],
            ),
          ],
          pivot: ByItem,
          min_sample: 1,
        )
      run_explorer_query(
        Model(
          ..model,
          mode: ExplorerWorkspace,
          omnibox_open: False,
          omnibox_query: "",
          query: next_query,
        ),
      )
    }

    BookmarkLabelChanged(val) -> #(
      Model(..model, bookmark_label_input: val),
      effect.none(),
    )

    ToggleBookmarkFollowLive(enabled) -> #(
      Model(..model, bookmark_follow_live: enabled),
      effect.none(),
    )

    SaveCurrentBookmark -> {
      let label = string.trim(model.bookmark_label_input)
      case label {
        "" -> #(model, effect.none())
        _ -> {
          let id =
            "bm_"
            <> int.to_string(list.length(model.bookmarks) + 1)
            <> "_"
            <> string.lowercase(string.replace(label, " ", "_"))
          let bookmark =
            SavedBookmark(
              id: id,
              label: label,
              follow_live_patch: model.bookmark_follow_live,
              query: model.query,
            )
          let next_bookmarks = [bookmark, ..model.bookmarks]
          #(
            Model(..model, bookmarks: next_bookmarks, bookmark_label_input: ""),
            api.save_bookmark(bookmark, BookmarkSaved),
          )
        }
      }
    }

    LoadBookmark(bm) -> {
      let effective_query = case bm.follow_live_patch {
        True -> ExplorerQuery(..bm.query, patch: None)
        False -> bm.query
      }
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: effective_query),
      )
    }

    DeleteBookmark(id) -> {
      let next_bookmarks = list.filter(model.bookmarks, fn(b) { b.id != id })
      #(
        Model(..model, bookmarks: next_bookmarks),
        api.delete_bookmark(id, BookmarkDeleted),
      )
    }

    SelectHudOpacity(op) -> #(Model(..model, hud_opacity: op), effect.none())

    ToggleHudModule(toggle) -> {
      let m = model.hud_modules
      let next = case toggle {
        ToggleCompItems -> HudModules(..m, show_comp_items: !m.show_comp_items)
        ToggleRecipes -> HudModules(..m, show_recipes: !m.show_recipes)
        ToggleAugments -> HudModules(..m, show_augments: !m.show_augments)
        ToggleBookmarks -> HudModules(..m, show_bookmarks: !m.show_bookmarks)
      }
      save_pref("hexglass_hud_prefs", encode_hud_modules(next))
      #(Model(..model, hud_modules: next), effect.none())
    }

    ToggleHudExplorerDrawer -> {
      let next_open = case model.mode {
        CompactOverlayHud -> !model.hud_explorer_open
        _ -> True
      }
      let next_click_through = case next_open {
        True -> False
        False -> model.click_through
      }
      #(
        Model(
          ..model,
          mode: CompactOverlayHud,
          hud_explorer_open: next_open,
          click_through: next_click_through,
        ),
        effect.none(),
      )
    }

    ToggleOcrOptIn -> #(
      Model(..model, ocr_opt_in: !model.ocr_opt_in),
      effect.none(),
    )

    OpenAugmentPopup(offers) -> {
      let next_stage =
        augment_logger.next_stage_for_count(list.length(model.session_picks))
      #(
        Model(
          ..model,
          augment_popup_open: True,
          augment_popup_offers: offers,
          logger_stage: next_stage,
          restore_click_through: model.click_through,
          click_through: False,
        ),
        effect.none(),
      )
    }

    CloseAugmentPopup -> #(
      Model(
        ..model,
        augment_popup_open: False,
        click_through: model.restore_click_through,
      ),
      effect.none(),
    )

    PopupPickAugment(picked_id) -> {
      let offers = case model.augment_popup_offers {
        [] -> [picked_id]
        xs ->
          case list.contains(xs, picked_id) {
            True -> xs
            False -> [picked_id, ..xs]
          }
      }
      let pick =
        StagedAugmentPick(
          session_id: model.session_id,
          stage: model.logger_stage,
          picked_augment_id: picked_id,
          offered_augment_ids: offers,
          captured_at_unix: 0,
        )
      let next_picks = list.append(model.session_picks, [pick])
      let next_stage =
        augment_logger.next_stage_for_count(list.length(next_picks))
      #(
        Model(
          ..model,
          session_picks: next_picks,
          logger_stage: next_stage,
          augment_popup_open: False,
          click_through: model.restore_click_through,
        ),
        api.stage_augment_pick(pick, AugmentStaged),
      )
    }

    PlaybookTitleChanged(val) -> #(
      Model(..model, playbook_title_input: val),
      effect.none(),
    )

    PlaybookNotesChanged(val) -> #(
      Model(..model, playbook_notes_input: val),
      effect.none(),
    )

    PublishPlaybook -> {
      let updated =
        study_group.add_playbook(
          model.study_group,
          model.playbook_title_input,
          model.player_riot_id,
          "TFT19_Ezreal",
          model.playbook_notes_input,
        )
      #(
        Model(
          ..model,
          study_group: updated,
          playbook_title_input: "",
          playbook_notes_input: "",
        ),
        effect.none(),
      )
    }

    ReviewStageChanged(val) -> #(
      Model(..model, review_stage_input: val),
      effect.none(),
    )

    ReviewCommentChanged(val) -> #(
      Model(..model, review_comment_input: val),
      effect.none(),
    )

    AddMatchStageNote(review_id) -> {
      let updated =
        study_group.add_stage_note(
          model.study_group,
          review_id,
          model.review_stage_input,
          model.player_riot_id,
          model.review_comment_input,
        )
      #(
        Model(..model, study_group: updated, review_comment_input: ""),
        effect.none(),
      )
    }

    OpenGroupScopeInExplorer -> {
      let next_query =
        ExplorerQuery(
          ..model.query,
          scope: domain.GroupSynced,
          pivot: ByAugment,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    HudRecipeQueryChanged(val) -> #(
      Model(..model, hud_recipe_query: val),
      effect.none(),
    )

    OpenAugmentLogger -> {
      let next_stage =
        augment_logger.next_stage_for_count(list.length(model.session_picks))
      #(
        Model(
          ..model,
          logger_open: True,
          logger_stage: next_stage,
          logger_query: "",
          logger_unpicked: [],
          restore_click_through: model.click_through,
          click_through: False,
        ),
        effect.none(),
      )
    }

    CloseAugmentLogger -> #(
      Model(
        ..model,
        logger_open: False,
        logger_query: "",
        logger_unpicked: [],
        click_through: model.restore_click_through,
      ),
      effect.none(),
    )

    LoggerQueryChanged(val) -> #(
      Model(..model, logger_query: val),
      effect.none(),
    )

    LoggerSelectStage(stage) -> #(
      Model(..model, logger_stage: stage),
      effect.none(),
    )

    LoggerAddUnpicked(aug_id) -> {
      let already = list.contains(model.logger_unpicked, aug_id)
      let next_unpicked = case
        already || list.length(model.logger_unpicked) >= 2
      {
        True -> model.logger_unpicked
        False -> list.append(model.logger_unpicked, [aug_id])
      }
      #(
        Model(..model, logger_unpicked: next_unpicked, logger_query: ""),
        effect.none(),
      )
    }

    LoggerKeyDown("Escape") -> update(model, CloseAugmentLogger)

    LoggerKeyDown("Tab") ->
      case
        augment_logger.search_augments(
          model.augment_catalog,
          model.logger_query,
        )
      {
        [top, ..] -> update(model, LoggerAddUnpicked(top.api_name))
        [] -> #(model, effect.none())
      }

    LoggerKeyDown("Enter") ->
      case
        augment_logger.search_augments(
          model.augment_catalog,
          model.logger_query,
        )
      {
        [top, ..] -> update(model, LoggerCommitPick(top.api_name))
        [] -> #(model, effect.none())
      }

    LoggerKeyDown(_) -> #(model, effect.none())

    LoggerCommitPick(picked_id) -> {
      let offers = case list.contains(model.logger_unpicked, picked_id) {
        True -> model.logger_unpicked
        False -> [picked_id, ..model.logger_unpicked]
      }
      let pick =
        StagedAugmentPick(
          session_id: model.session_id,
          stage: model.logger_stage,
          picked_augment_id: picked_id,
          offered_augment_ids: offers,
          captured_at_unix: 0,
        )
      let next_picks = list.append(model.session_picks, [pick])
      let next_stage =
        augment_logger.next_stage_for_count(list.length(next_picks))
      #(
        Model(
          ..model,
          session_picks: next_picks,
          logger_stage: next_stage,
          logger_open: False,
          logger_query: "",
          logger_unpicked: [],
          click_through: model.restore_click_through,
        ),
        api.stage_augment_pick(pick, AugmentStaged),
      )
    }

    ExplorerLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        loaded_pivot: model.query.pivot,
        response: ExplorerResponse(
          ..resp,
          rows: sort_rows(resp.rows, model.query.sort_by),
        ),
        loading: False,
        error: None,
      ),
      effect.none(),
    )

    ExplorerLoaded(Error(err)) -> #(
      Model(..model, loading: False, error: Some(api.error_label(err))),
      effect.none(),
    )

    CompsLoaded(Ok(resp)) -> #(
      Model(..model, comps_response: resp, comps_loading: False, error: None),
      effect.none(),
    )

    CompsLoaded(Error(err)) -> #(
      Model(..model, comps_loading: False, error: Some(api.error_label(err))),
      effect.none(),
    )

    CompGuideLoaded(Ok(guide)) -> #(
      Model(..model, selected_comp_guide: Some(guide)),
      effect.none(),
    )

    CompGuideLoaded(Error(err)) -> #(
      Model(..model, error: Some(api.error_label(err))),
      effect.none(),
    )

    CompPositioningLoaded(Ok(positioning)) -> #(
      Model(..model, comp_positioning: Some(positioning)),
      effect.none(),
    )

    CompPositioningLoaded(Error(_)) -> #(
      Model(..model, comp_positioning: None),
      effect.none(),
    )

    SelectPositioningVariant(variant) -> #(
      case list.contains(["STANDARD", "CORNER"], variant) {
        True -> Model(..model, comp_positioning_variant: variant)
        False -> model
      },
      effect.none(),
    )

    ConditionalCompsLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        conditional_response: resp,
        conditional_loading: False,
        error: None,
      ),
      effect.none(),
    )

    ConditionalCompsLoaded(Error(err)) -> #(
      Model(
        ..model,
        conditional_loading: False,
        error: Some(api.error_label(err)),
      ),
      effect.none(),
    )

    LeaderboardLoaded(Ok(resp)) -> #(
      Model(..model, leaderboard_response: resp),
      effect.none(),
    )

    LeaderboardLoaded(Error(err)) -> #(
      Model(..model, error: Some(api.error_label(err))),
      effect.none(),
    )

    NewsLoaded(Ok(resp)) -> #(
      Model(..model, news_response: resp),
      effect.none(),
    )

    NewsLoaded(Error(err)) -> #(
      Model(..model, error: Some(api.error_label(err))),
      effect.none(),
    )

    AugmentTiersLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        augment_tiers: resp,
        augment_tiers_loading: False,
        augment_tiers_error: None,
      ),
      effect.none(),
    )

    AugmentTiersLoaded(Error(err)) -> #(
      Model(
        ..model,
        augment_tiers_loading: False,
        augment_tiers_error: Some(api.error_label(err)),
      ),
      effect.none(),
    )

    SelectAugmentsRarity(rarity) -> #(
      Model(..model, augment_tiers_rarity: rarity),
      effect.none(),
    )

    SelectAugmentsStage(stage) -> #(
      Model(..model, augment_tiers_stage: stage, augment_tiers_loading: True),
      api.fetch_augment_tiers(
        model.augment_tiers_scope,
        model.selected_patch,
        stage,
        AugmentTiersLoaded,
      ),
    )

    SelectAugmentsScope(scope) -> #(
      Model(..model, augment_tiers_scope: scope, augment_tiers_loading: True),
      api.fetch_augment_tiers(
        scope,
        model.selected_patch,
        model.augment_tiers_stage,
        AugmentTiersLoaded,
      ),
    )

    OpenAugmentInExplorer(augment_id) -> {
      // Explorer handoff (existing HasAugment filter): pivot on augments in
      // the tier list's scope so ledger rows are visible.
      let next_query =
        ExplorerQuery(
          ..model.query,
          filters: [HasAugment(augment_id, None)],
          pivot: ByAugment,
          min_sample: 1,
          scope: model.augment_tiers_scope,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    PlayerProfileLoaded(Ok(resp)) -> #(
      Model(..model, player_profile: Some(resp), player_loading: False),
      effect.none(),
    )

    PlayerProfileLoaded(Error(err)) -> #(
      Model(..model, player_loading: False, error: Some(api.error_label(err))),
      effect.none(),
    )

    BookmarksLoaded(Ok(items)) -> #(
      Model(..model, bookmarks: items),
      effect.none(),
    )

    BookmarksLoaded(Error(_)) -> #(model, effect.none())

    CatalogLoaded(Ok(cat)) -> {
      let merged_units =
        list.fold(cat.units, model.catalog.units, fn(acc, incoming) {
          let lower_in = string.lowercase(incoming.api_name)
          case
            list.any(acc, fn(existing) {
              string.lowercase(existing.api_name) == lower_in
            })
          {
            True -> acc
            False -> list.append(acc, [incoming])
          }
        })
      let merged_augs =
        list.fold(cat.augments, model.augment_catalog, fn(acc, incoming) {
          let lower_in = string.lowercase(incoming.api_name)
          case
            list.any(acc, fn(existing) {
              string.lowercase(existing.api_name) == lower_in
            })
          {
            True -> acc
            False -> list.append(acc, [incoming])
          }
        })
      let merged =
        api.CatalogMetadata(
          units: merged_units,
          traits: case cat.traits {
            [] -> model.catalog.traits
            t -> t
          },
          items: case cat.items {
            [] -> model.catalog.items
            i -> i
          },
          augments: merged_augs,
        )
      #(
        Model(..model, catalog: merged, augment_catalog: merged.augments),
        effect.none(),
      )
    }

    CatalogLoaded(Error(_)) -> #(model, effect.none())

    AugmentStaged(Ok(_)) -> #(model, effect.none())
    AugmentStaged(Error(_)) -> #(model, effect.none())

    BookmarkSaved(Ok(_)) -> #(model, effect.none())
    BookmarkSaved(Error(_)) -> #(model, effect.none())

    BookmarkDeleted(Ok(_)) -> #(model, effect.none())
    BookmarkDeleted(Error(_)) -> #(model, effect.none())

    SelectGameMode(mode) -> {
      save_pref("hexglass_explorer_mode", domain.game_mode_to_string(mode))
      let next_model =
        Model(
          ..model,
          game_mode: mode,
          loading: True,
          comps_loading: True,
          error: None,
        )
      #(
        next_model,
        effect.batch([
          api.fetch_explorer(next_model.query, mode, ExplorerLoaded),
          api.fetch_comps(
            next_model.query.scope,
            next_model.query.rank_floor,
            model.selected_patch,
            mode,
            CompsLoaded,
          ),
        ]),
      )
    }
  }
}

fn run_explorer_query(model: Model) -> #(Model, Effect(Msg)) {
  save_route(model.mode)
  save_explorer_query(model.query)
  #(
    Model(..model, loading: True, error: None),
    api.fetch_explorer(model.query, model.game_mode, ExplorerLoaded),
  )
}

fn filter_for_drill_down(
  pivot: PivotDimension,
  entity_id: String,
) -> ExplorerFilter {
  case pivot {
    ByUnit ->
      HasUnit(entity_id, IntBounds(None, None), IntBounds(None, None), [], [])
    ByItem -> HasItem(entity_id, None)
    ByTrait ->
      case string.split(entity_id, ":") {
        [trait_id, tier_str] ->
          case int.parse(tier_str) {
            Ok(tier) -> HasTrait(trait_id, tier, None)
            Error(_) -> HasTrait(trait_id, 1, None)
          }
        _ -> HasTrait(entity_id, 1, None)
      }
    ByAugment -> HasAugment(entity_id, None)
    ByCarryTrio(unit_id) ->
      HasUnit(
        unit_id,
        IntBounds(None, None),
        IntBounds(Some(3), Some(3)),
        string.split(entity_id, "+"),
        [],
      )
  }
}

fn sort_rows(rows: List(StatBucket), col: SortColumn) -> List(StatBucket) {
  list.sort(rows, fn(a, b) {
    case col {
      SortByAvgPlace -> float.compare(a.avg_place, b.avg_place)
      SortByDelta -> float.compare(a.delta, b.delta)
      SortByTop4Rate -> float.compare(b.top4_rate, a.top4_rate)
      SortByWinRate -> float.compare(b.win_rate, a.win_rate)
      SortBySampleSize -> int.compare(b.sample_size, a.sample_size)
    }
  })
}

pub fn view(model: Model) -> Element(Msg) {
  let shell_class = case model.mode {
    CompactOverlayHud -> {
      let base =
        "hg-shell hg-shell--hud " <> hud_strip.opacity_class(model.hud_opacity)
      case model.hud_explorer_open {
        True -> base <> " hg-shell--hud--expanded"
        False -> base
      }
    }
    _ -> "hg-shell"
  }

  let body = case model.mode {
    HomeView ->
      home.view(home.HomeConfig(
        active_patch: model.active_patch,
        demo_data: model.demo_data,
        loading: model.loading,
        loaded_pivot: model.loaded_pivot,
        response: model.response,
        comps_response: model.comps_response,
        leaderboard_response: model.leaderboard_response,
        news_response: model.news_response,
        on_open_comps: SelectViewMode(MetaComps),
        on_open_explorer: SelectViewMode(ExplorerWorkspace),
        on_open_profile: SelectViewMode(PlayerProfile),
        on_open_fundamentals: SelectViewMode(Fundamentals),
        on_open_ladder: SelectViewMode(Leaderboard),
        on_open_news: SelectViewMode(NewsFeed),
        on_open_omnibox: OpenOmnibox,
        on_open_comp_guide: OpenCompGuide,
        on_explore_trend: HomeExploreTrend,
        on_open_player: OpenLeaderboardPlayer,
      ))
    AugmentsView ->
      augment_tiers.view(augment_tiers.TiersConfig(
        response: model.augment_tiers,
        loading: model.augment_tiers_loading,
        error: model.augment_tiers_error,
        rarity_segment: model.augment_tiers_rarity,
        stage_filter: model.augment_tiers_stage,
        scope: model.augment_tiers_scope,
        on_select_rarity: SelectAugmentsRarity,
        on_select_stage: SelectAugmentsStage,
        on_select_scope: SelectAugmentsScope,
        on_open_in_explorer: OpenAugmentInExplorer,
      ))
    MetaComps ->
      case model.selected_comp {
        Some(comp) ->
          comp_detail.view(comp_detail.DetailConfig(
            comp: comp,
            guide: model.selected_comp_guide,
            positioning: model.comp_positioning,
            positioning_variant: model.comp_positioning_variant,
            on_select_positioning_variant: SelectPositioningVariant,
            on_back: CloseCompGuide,
            on_open_in_explorer: OpenCompInExplorer,
          ))
        None ->
          comps.view(comps.CompsConfig(
            scope: model.query.scope,
            response: model.comps_response,
            tier_filter: model.comps_tier_filter,
            x_tier_only: model.comps_x_tier,
            force_list_only: model.comps_force_list,
            expanded_comp_id: model.expanded_comp_id,
            loading: model.comps_loading,
            error: model.error,
            selected_patch: model.selected_patch,
            active_patch: model.active_patch,
            game_mode: model.game_mode,
            on_select_mode: SelectGameMode,
            on_select_patch: SelectPatch,
            on_select_scope: SelectScope,
            on_select_tier: SelectCompsTierFilter,
            on_select_x_tier: SelectCompsXTier,
            on_toggle_force_list: ToggleCompsForceList,
            on_toggle_expand: ToggleCompExpanded,
            on_open_guide: OpenCompGuide,
            on_open_in_explorer: OpenCompInExplorer,
            on_explore_unit: OmniboxJumpUnit,
          ))
      }
    ConditionalComps ->
      conditional_comps.view(conditional_comps.ConditionalConfig(
        scope: model.query.scope,
        response: model.conditional_response,
        kind_filter: model.conditional_kind_filter,
        loading: model.conditional_loading,
        error: model.error,
        on_select_scope: SelectScope,
        on_select_kind: SelectConditionalKind,
        on_open_in_explorer: OpenConditionalInExplorer,
      ))
    CollabBuilder ->
      collab_builder.view(collab_builder.CollabConfig(
        selected_ids: model.collab_selected_ids,
        inspirations: model.collab_inspirations,
        search_query: model.collab_search_query,
        cost_filter: model.collab_cost_filter,
        sona_producer_trait: model.collab_sona_trait,
        on_search_input: CollabSearchChanged,
        on_select_cost: CollabCostFilterSelected,
        on_select_sona_trait: SelectCollabSonaTrait,
        on_toggle_unit: ToggleCollabUnit,
        on_clear_units: ClearCollabUnits,
        on_adjust_inspirations: AdjustCollabInspirations,
        on_open_in_explorer: OpenCollabInExplorer,
      ))
    Leaderboard ->
      leaderboard.view(leaderboard.LeaderboardConfig(
        region: model.leaderboard_region,
        search_query: model.leaderboard_search,
        sort_by: model.leaderboard_sort,
        queue: model.leaderboard_queue,
        visible_count: model.leaderboard_visible_count,
        response: model.leaderboard_response,
        on_select_region: SelectLeaderboardRegion,
        on_search_input: LeaderboardSearchChanged,
        on_select_sort: SelectLeaderboardSort,
        on_select_queue: SelectLeaderboardQueue,
        on_load_more: LoadMoreLeaderboard,
        on_open_player: OpenLeaderboardPlayer,
      ))
    NewsFeed -> news_feed.view(model.news_response)
    Fundamentals ->
      fundamentals.view(fundamentals.FundConfig(
        active_patch: model.active_patch,
        active_section: model.fundamentals_section,
        on_select_section: SelectFundamentalsSection,
        on_back_home: SelectViewMode(HomeView),
        on_open_comps: SelectViewMode(MetaComps),
        on_open_explorer: SelectViewMode(ExplorerWorkspace),
        on_open_profile: SelectViewMode(PlayerProfile),
      ))
    PlayerProfile ->
      case model.selected_match_review {
        Some(entry) ->
          game_review.view(game_review.GameReviewConfig(
            entry: entry,
            on_back: CloseMatchReview,
            on_explore_unit: OmniboxJumpUnit,
          ))
        None ->
          player_profile.view(player_profile.ProfileConfig(
            riot_id_input: model.player_riot_id,
            region: model.player_region,
            profile: model.player_profile,
            loading: model.player_loading,
            error: model.error,
            on_riot_id_input: PlayerRiotIdChanged,
            on_select_region: PlayerRegionSelected,
            on_connect: ConnectPlayer,
            local_profile: model.local_profile_name,
            on_set_local: SetLocalProfile,
            on_explore_unit: OmniboxJumpUnit,
            on_review_match: OpenMatchReview,
          ))
      }
    StudyGroup ->
      study_group_hub.view(study_group_hub.StudyGroupConfig(
        group: model.study_group,
        title_input: model.playbook_title_input,
        notes_input: model.playbook_notes_input,
        review_stage_input: model.review_stage_input,
        review_comment_input: model.review_comment_input,
        on_title_input: PlaybookTitleChanged,
        on_notes_input: PlaybookNotesChanged,
        on_publish_playbook: PublishPlaybook,
        on_review_stage_input: ReviewStageChanged,
        on_review_comment_input: ReviewCommentChanged,
        on_add_stage_note: AddMatchStageNote,
        on_explore_group_scope: OpenGroupScopeInExplorer,
        on_explore_unit: OmniboxJumpUnit,
      ))
    ExplorerWorkspace ->
      explorer.view(explorer.ViewConfig(
        command_input: model.command_input,
        query: model.query,
        loaded_pivot: model.loaded_pivot,
        response: model.response,
        comps_response: model.comps_response,
        catalog: model.catalog,
        picker_open: model.picker_open,
        picker_category: model.picker_category,
        picker_query: model.picker_query,
        bookmarks: model.bookmarks,
        bookmark_label_input: model.bookmark_label_input,
        bookmark_follow_live: model.bookmark_follow_live,
        loading: model.loading,
        error: model.error,
        on_command_input: CommandInputChanged,
        on_command_keydown: CommandKeyDown,
        on_submit_filters: SubmitCommandFilters,
        on_remove_filter: RemoveFilter,
        on_clear_filters: ClearAllFilters,
        on_toggle_picker: ToggleFilterPicker,
        on_select_picker_category: SelectPickerCategory,
        on_picker_query_input: PickerQueryChanged,
        on_add_guided_filter: AddGuidedFilter,
        on_select_scope: SelectScope,
        on_select_pivot: SelectPivot,
        sub_filter: model.explorer_sub_filter,
        on_select_sub_filter: SelectExplorerSubFilter,
        region: model.explorer_region,
        on_select_region: SelectExplorerRegion,
        show_trends: model.explorer_show_trends,
        on_toggle_trends: ToggleExplorerTrends,
        share_code_input: model.explorer_share_input,
        on_share_code_input: ExplorerShareInputChanged,
        on_load_share_code: LoadExplorerShareCode,
        on_select_rank_floor: SelectRankFloor,
        on_select_min_sample: SelectMinSample,
        game_mode: model.game_mode,
        on_select_mode: SelectGameMode,
        on_select_patch: SelectPatch,
        on_select_sort: SelectSort,
        selected_patch: model.selected_patch,
        active_patch: model.active_patch,
        on_drill_down: DrillDownRow,
        on_bookmark_label_input: BookmarkLabelChanged,
        on_toggle_bookmark_live: ToggleBookmarkFollowLive,
        on_save_bookmark: SaveCurrentBookmark,
        on_load_bookmark: LoadBookmark,
        on_delete_bookmark: DeleteBookmark,
      ))
    CompactOverlayHud ->
      hud_strip.view(hud_strip.HudConfig(
        click_through: model.click_through,
        opacity: model.hud_opacity,
        modules: model.hud_modules,
        active_comp: active_hud_comp(model),
        explorer_drawer_open: model.hud_explorer_open,
        ocr_opt_in: model.ocr_opt_in,
        command_input: model.command_input,
        query: model.query,
        response: model.response,
        session_picks: model.session_picks,
        bookmarks: model.bookmarks,
        recipe_query: model.hud_recipe_query,
        on_select_opacity: SelectHudOpacity,
        on_toggle_module: ToggleHudModule,
        on_toggle_explorer_drawer: ToggleHudExplorerDrawer,
        on_toggle_ocr: ToggleOcrOptIn,
        on_open_augment_popup: OpenAugmentPopup([]),
        on_open_omnibox: OpenOmnibox,
        on_command_input: CommandInputChanged,
        on_submit_filters: SubmitCommandFilters,
        on_clear_filters: ClearAllFilters,
        on_select_pivot: SelectPivot,
        on_drill_down: DrillDownRow,
        on_recipe_query: HudRecipeQueryChanged,
        on_open_logger: OpenAugmentLogger,
        on_toggle_click_through: ToggleClickThrough,
        on_expand_explorer: ToggleViewMode,
      ))
  }

  let modal = case model.logger_open {
    True ->
      augment_logger.view(augment_logger.LoggerConfig(
        stage: model.logger_stage,
        query: model.logger_query,
        catalog: model.augment_catalog,
        unpicked_offers: model.logger_unpicked,
        on_query_input: LoggerQueryChanged,
        on_keydown: LoggerKeyDown,
        on_select_stage: LoggerSelectStage,
        on_pick_augment: LoggerCommitPick,
        on_add_unpicked: LoggerAddUnpicked,
        on_close: CloseAugmentLogger,
      ))
    False -> element.none()
  }

  let omni_modal = case model.omnibox_open {
    True ->
      omnibox.view(omnibox.OmniboxConfig(
        query: model.omnibox_query,
        comps: model.comps_response.comps,
        players: model.leaderboard_response.entries,
        on_query_input: OmniboxQueryChanged,
        on_close: CloseOmnibox,
        on_jump_comp: OpenCompGuide,
        on_jump_unit: OmniboxJumpUnit,
        on_jump_leaderboard: SelectViewMode(Leaderboard),
      ))
    False -> element.none()
  }

  let aug_popup_modal = case model.augment_popup_open {
    True ->
      augment_popup.view(augment_popup.PopupConfig(
        stage: model.logger_stage,
        offered_ids: model.augment_popup_offers,
        personal_rows: model.response.rows,
        ocr_opt_in: model.ocr_opt_in,
        on_toggle_ocr: ToggleOcrOptIn,
        on_pick: PopupPickAugment,
        on_close: CloseAugmentPopup,
      ))
    False -> element.none()
  }

  let footer_el = case model.mode {
    CompactOverlayHud -> element.none()
    _ ->
      footer.view(footer.FooterConfig(
        active_patch: model.active_patch,
        on_open_comps: SelectViewMode(MetaComps),
        on_open_off_meta: SelectViewMode(ConditionalComps),
        on_open_collab: SelectViewMode(CollabBuilder),
        on_open_ladder: SelectViewMode(Leaderboard),
        on_open_profile: SelectViewMode(PlayerProfile),
        on_open_study: SelectViewMode(StudyGroup),
        on_open_news: SelectViewMode(NewsFeed),
        on_open_fundamentals: SelectViewMode(Fundamentals),
        on_open_explorer: SelectViewMode(ExplorerWorkspace),
      ))
  }

  html.div(
    [
      attribute.class(shell_class),
      attribute.attribute("data-theme", theme_attr(model.theme)),
    ],
    [
      view_topbar(model),
      html.div([attribute.class("hg-shell-body")], [
        view_hub_subnav(model),
        view_panel_error(model),
        body,
      ]),
      footer_el,
      modal,
      omni_modal,
      aug_popup_modal,
    ],
  )
}

/// T-108: views that do not render `model.error` themselves get one error
/// strip with RETRY (which re-runs that view's fetch).
fn view_panel_error(model: Model) -> Element(Msg) {
  case model.mode, model.error {
    HomeView, Some(message)
    | Leaderboard, Some(message)
    | NewsFeed, Some(message)
    | PlayerProfile, Some(message)
    -> primitives.error_strip(message, SelectViewMode(model.mode))
    _, _ -> element.none()
  }
}

fn active_hud_comp(model: Model) -> Option(MetaComp) {
  case model.selected_comp {
    Some(c) -> Some(c)
    None ->
      case model.comps_response.comps {
        [first, ..] -> Some(first)
        [] -> None
      }
  }
}

fn parse_hud_modules(raw: String) -> HudModules {
  case string.to_graphemes(string.trim(raw)) {
    [a, b, c, d] ->
      HudModules(
        show_comp_items: a == "1",
        show_recipes: b == "1",
        show_augments: c == "1",
        show_bookmarks: d == "1",
      )
    _ -> hud_strip.default_hud_modules()
  }
}

fn encode_hud_modules(m: HudModules) -> String {
  let bit = fn(v: Bool) {
    case v {
      True -> "1"
      False -> "0"
    }
  }
  bit(m.show_comp_items)
  <> bit(m.show_recipes)
  <> bit(m.show_augments)
  <> bit(m.show_bookmarks)
}

pub fn route_to_slug(mode: ViewMode) -> String {
  case mode {
    HomeView -> "home"
    AugmentsView -> "augments"
    MetaComps -> "comps"
    ConditionalComps -> "off-meta"
    CollabBuilder -> "collab"
    Leaderboard -> "ladder"
    PlayerProfile -> "profile"
    StudyGroup -> "study"
    NewsFeed -> "news"
    Fundamentals -> "fundamentals"
    ExplorerWorkspace -> "explorer"
    CompactOverlayHud -> "home"
  }
}

pub fn parse_route(raw: String) -> ViewMode {
  case string.lowercase(string.trim(raw)) {
    "augments" -> AugmentsView
    "comps" -> MetaComps
    "off-meta" -> ConditionalComps
    "collab" -> CollabBuilder
    "ladder" -> Leaderboard
    "profile" -> PlayerProfile
    "study" -> StudyGroup
    "news" -> NewsFeed
    "fundamentals" -> Fundamentals
    "explorer" -> ExplorerWorkspace
    _ -> HomeView
  }
}

fn save_route(mode: ViewMode) -> Nil {
  case mode {
    CompactOverlayHud -> Nil
    _ -> {
      save_pref("hexglass_route", route_to_slug(mode))
      sync_route_hash(route_to_slug(mode))
    }
  }
}

/// Audit polish item 3: parse a raw `window.location.hash` (e.g. `#/comps`)
/// into a view mode so browser Back/Forward can drive navigation. Empty or
/// unknown hashes fall back to HOME, matching `parse_route` semantics.
pub fn parse_hash(raw: String) -> ViewMode {
  raw
  |> string.trim
  |> string.replace(each: "#", with: "")
  |> string.replace(each: "/", with: "")
  |> parse_route
}

fn load_saved_explorer_query() -> ExplorerQuery {
  let scope = case
    string.lowercase(load_pref("hexglass_explorer_scope", "local_personal"))
  {
    "public_riot" -> domain.PublicRiotApi
    "group_synced" -> domain.GroupSynced
    _ -> LocalPersonal
  }
  let pivot = case
    string.lowercase(load_pref("hexglass_explorer_pivot", "augment"))
  {
    "unit" -> ByUnit
    "item" -> ByItem
    "trait" -> ByTrait
    _ -> ByAugment
  }
  let rank_floor = case
    string.lowercase(load_pref("hexglass_explorer_rank", "all"))
  {
    "emerald" -> domain.EmeraldPlus
    "diamond" -> domain.DiamondPlus
    "master" -> domain.MasterPlus
    "grandmaster" -> domain.GrandmasterPlus
    "challenger" -> domain.Challenger
    _ -> AllRanks
  }
  let min_sample = case int.parse(load_pref("hexglass_explorer_min", "1")) {
    Ok(n) if n == 5 || n == 20 || n == 50 -> n
    _ -> 1
  }
  let patch = case string.trim(load_pref("hexglass_explorer_patch", "")) {
    "" -> None
    p -> Some(p)
  }
  let filters = case string.trim(load_pref("hexglass_explorer_filters", "")) {
    "" -> []
    raw -> query_parser.parse_tokens(raw)
  }
  ExplorerQuery(
    patch: patch,
    rank_floor: rank_floor,
    scope: scope,
    filters: filters,
    pivot: pivot,
    min_sample: min_sample,
    sort_by: SortByAvgPlace,
  )
}

fn save_explorer_query(q: ExplorerQuery) -> Nil {
  save_pref("hexglass_explorer_scope", domain.scope_to_string(q.scope))
  let pivot_str = case q.pivot {
    ByUnit -> "unit"
    ByItem -> "item"
    ByTrait -> "trait"
    ByAugment -> "augment"
    ByCarryTrio(_) -> "item"
  }
  save_pref("hexglass_explorer_pivot", pivot_str)
  let rank_str = case q.rank_floor {
    AllRanks -> "all"
    domain.EmeraldPlus -> "emerald"
    domain.DiamondPlus -> "diamond"
    domain.MasterPlus -> "master"
    domain.GrandmasterPlus -> "grandmaster"
    domain.Challenger -> "challenger"
  }
  save_pref("hexglass_explorer_rank", rank_str)
  save_pref("hexglass_explorer_min", int.to_string(q.min_sample))
  save_pref("hexglass_explorer_patch", option.unwrap(q.patch, ""))
  let filters_dsl =
    q.filters
    |> list.map(query_parser.format_filter)
    |> string.join(" ")
  save_pref("hexglass_explorer_filters", filters_dsl)
}

fn parse_theme(raw: String) -> Theme {
  case string.lowercase(string.trim(raw)) {
    "nocturne" -> ThemeNocturne
    "graphite" -> ThemeGraphite
    _ -> ThemeObsidian
  }
}

fn validate_region(raw: String) -> String {
  case string.uppercase(string.trim(raw)) {
    "EUW1" | "EUW" -> "EUW1"
    "KR" -> "KR"
    _ -> "NA1"
  }
}

fn next_theme(theme: Theme) -> Theme {
  case theme {
    ThemeObsidian -> ThemeNocturne
    ThemeNocturne -> ThemeGraphite
    ThemeGraphite -> ThemeObsidian
  }
}

fn theme_attr(theme: Theme) -> String {
  case theme {
    ThemeObsidian -> "obsidian"
    ThemeNocturne -> "nocturne"
    ThemeGraphite -> "graphite"
  }
}

fn theme_label(theme: Theme) -> String {
  case theme {
    ThemeObsidian -> "BRASS"
    ThemeNocturne -> "VIOLET"
    ThemeGraphite -> "GRAPHITE"
  }
}

fn nav_tab(
  glyph: Glyph,
  label: String,
  active: Bool,
  msg: Msg,
) -> Element(Msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--glyph hg-tab--active"
    False -> "hg-tab hg-tab--glyph"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", "nav-" <> string.lowercase(label)),
      event.on_click(msg),
    ],
    [glyphs.icon(glyph), html.text(label)],
  )
}

fn theme_toggle_btn(theme: Theme) -> Element(Msg) {
  html.button(
    [
      attribute.class("hg-tab hg-tab--glyph"),
      attribute.attribute("data-test-id", "theme-toggle-btn"),
      attribute.attribute(
        "title",
        "Cycle Hexglass palette: Brass / Violet / Graphite",
      ),
      event.on_click(CycleTheme),
    ],
    [glyphs.icon(GlyphTheme), html.text(theme_label(theme))],
  )
}

fn subnav_tab(
  glyph: Glyph,
  label: String,
  test_id: String,
  active: Bool,
  msg: Msg,
) -> Element(Msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--glyph hg-tab--active"
    False -> "hg-tab hg-tab--glyph"
  }
  html.button(
    [
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(msg),
    ],
    [glyphs.icon(glyph), html.text(label)],
  )
}

fn view_hub_subnav(model: Model) -> Element(Msg) {
  case model.mode {
    MetaComps | ConditionalComps | CollabBuilder | AugmentsView ->
      html.nav(
        [
          attribute.class("hg-hub-subnav"),
          attribute.attribute("data-test-id", "hub-subnav-comps"),
          attribute.attribute("aria-label", "Comps Hub Navigation"),
        ],
        [
          html.div([attribute.class("hg-hub-subnav-tabs")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("COMPS HUB"),
            ]),
            subnav_tab(
              GlyphComps,
              "META COMPS",
              "nav-meta-comps",
              model.mode == MetaComps,
              SelectViewMode(MetaComps),
            ),
            subnav_tab(
              GlyphOffMeta,
              "OFF-META",
              "nav-off-meta",
              model.mode == ConditionalComps,
              SelectViewMode(ConditionalComps),
            ),
            subnav_tab(
              GlyphCollab,
              "COLLAB",
              "nav-collab",
              model.mode == CollabBuilder,
              SelectViewMode(CollabBuilder),
            ),
            subnav_tab(
              GlyphItems,
              "AUGMENTS",
              "nav-augments",
              model.mode == AugmentsView,
              SelectViewMode(AugmentsView),
            ),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text("SET 19 · META, CONDITIONAL LINES, COLLAB & AUGMENTS"),
          ]),
        ],
      )
    PlayerProfile | StudyGroup ->
      html.nav(
        [
          attribute.class("hg-hub-subnav"),
          attribute.attribute("data-test-id", "hub-subnav-profile"),
          attribute.attribute("aria-label", "Profile Hub Navigation"),
        ],
        [
          html.div([attribute.class("hg-hub-subnav-tabs")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("PROFILE HUB"),
            ]),
            subnav_tab(
              GlyphProfile,
              "MY PROFILE",
              "nav-my-profile",
              model.mode == PlayerProfile,
              SelectViewMode(PlayerProfile),
            ),
            subnav_tab(
              GlyphStudy,
              "STUDY GROUP",
              "nav-study",
              model.mode == StudyGroup,
              SelectViewMode(StudyGroup),
            ),
          ]),
          html.span([attribute.class("num hg-muted")], [
            html.text("PERSONAL REVIEW, MATCH HISTORY & STUDY PLAYBOOKS"),
          ]),
        ],
      )
    _ -> element.none()
  }
}

fn view_topbar(model: Model) -> Element(Msg) {
  case model.mode {
    CompactOverlayHud ->
      html.header(
        [
          attribute.class("hg-topbar hg-topbar--hud"),
          attribute.attribute("data-test-id", "hud-topbar"),
        ],
        [
          html.span([attribute.class("num hg-brand hg-brand-lockup")], [
            mascot.lumen_mark(),
            html.text("HEXGLASS // HUD"),
          ]),
          html.div([attribute.class("hg-toolbar")], [
            theme_toggle_btn(model.theme),
            nav_tab(GlyphHud, "FULL", False, ToggleViewMode),
            primitives.kbd_hint("Alt+T"),
          ]),
        ],
      )
    _ -> {
      let brand_text = case model.mode {
        HomeView -> "HEXGLASS // HOME"
        AugmentsView -> "HEXGLASS // AUGMENTS"
        MetaComps -> "HEXGLASS // COMPS"
        ConditionalComps -> "HEXGLASS // OFF-META"
        CollabBuilder -> "HEXGLASS // COLLAB"
        Leaderboard -> "HEXGLASS // LADDER"
        PlayerProfile -> "HEXGLASS // PROFILE"
        StudyGroup -> "HEXGLASS // STUDY"
        NewsFeed -> "HEXGLASS // NEWS"
        Fundamentals -> "HEXGLASS // MANUAL"
        ExplorerWorkspace -> "HEXGLASS // EXPLORER"
        CompactOverlayHud -> "HEXGLASS // HUD"
      }
      let comps_hub_active = case model.mode {
        MetaComps | ConditionalComps | CollabBuilder | AugmentsView -> True
        _ -> False
      }
      let profile_hub_active = case model.mode {
        PlayerProfile | StudyGroup -> True
        _ -> False
      }
      html.header([attribute.class("hg-topbar")], [
        html.div([attribute.class("hg-toolbar hg-topbar-nav")], [
          html.span([attribute.class("num hg-brand hg-brand-lockup")], [
            mascot.lumen_mark(),
            html.text(brand_text),
          ]),
          nav_tab(
            GlyphHome,
            "HOME",
            model.mode == HomeView,
            SelectViewMode(HomeView),
          ),
          html.span([attribute.class("hg-nav-divider")], []),
          nav_tab(
            GlyphComps,
            "COMPS",
            comps_hub_active,
            SelectViewMode(MetaComps),
          ),
          nav_tab(
            GlyphExplorer,
            "EXPLORER",
            model.mode == ExplorerWorkspace,
            SelectViewMode(ExplorerWorkspace),
          ),
          nav_tab(
            GlyphLadder,
            "LADDER",
            model.mode == Leaderboard,
            SelectViewMode(Leaderboard),
          ),
          html.span([attribute.class("hg-nav-divider")], []),
          nav_tab(
            GlyphProfile,
            "PROFILE",
            profile_hub_active,
            SelectViewMode(PlayerProfile),
          ),
          nav_tab(
            GlyphNews,
            "NEWS",
            model.mode == NewsFeed,
            SelectViewMode(NewsFeed),
          ),
          html.button(
            [
              attribute.class("hg-tab hg-tab--glyph"),
              attribute.attribute("data-test-id", "open-omnibox-btn"),
              event.on_click(OpenOmnibox),
            ],
            [glyphs.icon(GlyphSearch), html.text("SEARCH · ⌘K")],
          ),
        ]),
        html.div([attribute.class("hg-toolbar hg-topbar-utils")], [
          html.span(
            [
              attribute.class("hg-patch-badge num"),
              attribute.attribute("data-test-id", "patch-badge"),
              attribute.attribute("title", "Live patch from /api/status"),
            ],
            [html.text("PATCH " <> model.active_patch)],
          ),
          theme_toggle_btn(model.theme),
          nav_tab(GlyphHud, "HUD", False, ToggleViewMode),
          primitives.kbd_hint("Alt+T"),
        ]),
      ])
    }
  }
}
