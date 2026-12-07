import api/client as api
import app/bookmarks
import app/comp_browse
import app/comp_copy
import app/comp_editor
import app/drafts
import app/model.{
  type Model, type Msg, type Theme, type ViewMode, AcceptLcuOffer,
  AccountCheckSignedIn, AccountCodeChanged, AccountCodeSent, AccountDiscord,
  AccountDiscordUrl, AccountEdit, AccountEmailChanged, AccountHandleChanged,
  AccountLoaded, AccountNameChanged, AccountSaveProfile, AccountSendCode,
  AccountSignOut, AccountUseOtherEmail, AccountVerifyCode, AddGuidedFilter,
  AddGuidedHolderFamily, AddMatchStageNote, AdjustCollabInspirations,
  AugmentStaged, AugmentTiersLoaded, AugmentTiersLoadedForQuery, AugmentsView,
  BookmarkDeleted, BookmarkLabelChanged, BookmarkSaved, BookmarksLoaded,
  BrowseComps, CatalogLoaded, ClearAllFilters, ClearCollabUnits,
  CloseAugmentLogger, CloseAugmentPopup, CloseCompGuide, CloseMatchReview,
  CloseOmnibox, CollabBuilder, CollabCostFilterSelected, CollabSearchChanged,
  CommandInputChanged, CommandKeyDown, CompBrowseMsg, CompEditorMsg,
  CompEditorReply, CompGuideLoaded, CompPositioningLoaded, CompactOverlayHud,
  CompsLoaded, CompsPatchReturned, ConditionalComps, ConditionalCompsLoaded,
  ConditionalCompsLoadedForScope, ConnectPlayer, CopyText, CycleTheme,
  DeleteBookmark, DismissLcuOffer, DrillDownRow, ExplorerLoaded,
  ExplorerLoadedWithSeq, ExplorerShareInputChanged, ExplorerWorkspace,
  Fundamentals, FundamentalsQueryChanged, GlobalEscapePressed, HomeExploreTrend,
  HomeView, HudBackspace, HudCarrySearchChanged, HudDrillDown, HudFocusResult,
  HudHighlightCarry, HudRecipeQueryChanged, HudSelectCarry, HudSelectPivot,
  IdentityConnected, IdentityLoaded, LcuSummonerFound, Leaderboard,
  LeaderboardLoaded, LeaderboardLoadedForRegion, LeaderboardSearchChanged,
  LoadBookmark, LoadExplorerShareCode, LoadMoreComps, LoadMoreLeaderboard,
  LoggerAddUnpicked, LoggerCommitPick, LoggerKeyDown, LoggerQueryChanged,
  LoggerSelectStage, MetaComps, Model, MyComps, NewsFeed, NewsLoaded,
  OmniboxJumpUnit, OmniboxQueryChanged, OpenAugmentInExplorer, OpenAugmentLogger,
  OpenAugmentPopup, OpenCollabInExplorer, OpenCompGuide, OpenCompInExplorer,
  OpenConditionalInExplorer, OpenFundamentalsSection, OpenGroupScopeInExplorer,
  OpenLeaderboardPlayer, OpenMatchReview, OpenOmnibox, PickerQueryChanged,
  PlaybookNotesChanged, PlaybookTitleChanged, PlayerProfile, PlayerProfileLoaded,
  PlayerRegionSelected, PlayerRiotIdChanged, PopupPickAugment, PublishPlaybook,
  RemoveFilter, RetryExplorer, ReviewCommentChanged, ReviewStageChanged,
  RouteHashChanged, SaveCollabBoard, SaveCurrentBookmark, SaveMetaCompAsMine,
  SelectAugmentsRarity, SelectAugmentsScope, SelectAugmentsStage,
  SelectCollabSonaTrait, SelectCompsTierFilter, SelectCompsXTier,
  SelectConditionalKind, SelectExplorerRegion, SelectExplorerSubFilter,
  SelectFundamentalsMode, SelectFundamentalsSection, SelectGameMode,
  SelectHudOpacity, SelectLeaderboardRegion, SelectMinSample, SelectPatch,
  SelectPickerCategory, SelectPivot, SelectPositioningVariant,
  SelectProfileQueue, SelectRankFloor, SelectScope, SelectSort, SelectViewMode,
  SetLocalProfile, StatusLoaded, StudyGroup, SubmitCommandFilters,
  TauriClickThroughSynced, TauriCollabPrefill, TauriOcrPrefill, TauriOcrSynced,
  TauriOverlayConfig, ThemeGraphite, ThemeNocturne, ThemeObsidian,
  ToggleBookmarkFollowLive, ToggleCleanSample, ToggleClickThrough,
  ToggleCollabUnit, ToggleCompExpanded, ToggleCompsForceList,
  ToggleExplorerSidebar, ToggleExplorerTrends, ToggleFilterPicker,
  ToggleHudChrome, ToggleHudExplorerDrawer, ToggleHudModule, ToggleNavMore,
  ToggleOcrOptIn, ToggleViewMode, TrustView,
}
import explorer_dsl
import gleam/dict.{type Dict}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/uri
import hexglass/codec
import hexglass/community
import hexglass/domain.{
  type ExplorerFilter, type ExplorerQuery, type MetaComp, type PivotDimension,
  AllRanks, ArtifactDependent, ByAugment, ByCarryTrio, ByHolder, ByItem, ByTrait,
  ByUnit, CompsResponse, ConditionalCompsResponse, ExplorerQuery,
  ExplorerResponse, HasAugment, HasItem, HasTrait, HasUnit, HeroAugmentDependent,
  IntBounds, LeaderboardResponse, LocalPersonal, NewsResponse, SavedBookmark,
  SortByAvgPlace, SpatDependent, Stage21, StagedAugmentPick,
  TraitAugmentDependent,
}
import hexglass/explorer_query
import hexglass/query_parser
import hexglass/set19_catalog
import hexglass/study_group
import lustre
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/keyed
import lustre/event
import rsvp
import ui/glyphs.{
  type Glyph, GlyphCollab, GlyphComps, GlyphExplorer, GlyphFundamentals,
  GlyphHome, GlyphHud, GlyphItems, GlyphLadder, GlyphNews, GlyphOffMeta,
  GlyphProfile, GlyphSearch, GlyphStudy, GlyphTheme,
}
import ui/mascot
import ui/primitives
import views/account_card
import views/augment_logger
import views/augment_popup
import views/augment_tiers
import views/collab_builder
import views/comp_browse as comp_browse_view
import views/comp_detail
import views/comp_editor as comp_editor_view
import views/comps
import views/conditional_comps
import views/explorer
import views/filter_picker.{CatUnits}
import views/footer
import views/fundamentals
import views/game_review
import views/home
import views/hud_strip.{
  type HudModules, type HudOpacity, HudModules, Opacity100, Opacity70, Opacity85,
  ToggleAugments, ToggleBookmarks, ToggleCompItems, ToggleRecipes,
}
import views/leaderboard.{QueueRanked, SortByRank}
import views/news_feed
import views/omnibox
import views/player_profile
import views/study_group_hub
import views/trust

@external(javascript, "./keyboard_ffi.mjs", "register_global_keys")
fn register_global_keys(
  on_open_omnibox: fn() -> Nil,
  on_toggle_hud_explorer: fn() -> Nil,
  on_toggle_view_mode: fn() -> Nil,
  on_open_augment_logger: fn() -> Nil,
  on_open_augment_popup: fn() -> Nil,
  on_escape: fn() -> Nil,
  on_slash: fn() -> Nil,
  on_digit: fn(Int) -> Nil,
) -> Nil

@external(javascript, "./keyboard_ffi.mjs", "focus_test_id")
fn focus_test_id(test_id: String) -> Nil

@external(javascript, "./keyboard_ffi.mjs", "omnibox_return_focus")
fn omnibox_return_focus(fallback_id: String, use_active: Bool) -> fn() -> Nil

@external(javascript, "./keyboard_ffi.mjs", "scroll_omnibox_option")
fn scroll_omnibox_option() -> Nil

@external(javascript, "./keyboard_ffi.mjs", "explorer_row_focus")
fn explorer_row_focus() -> #(fn() -> Nil, fn() -> Nil)

@external(javascript, "./interaction_ffi.mjs", "bookmark_id")
fn bookmark_id() -> String

@external(javascript, "./interaction_ffi.mjs", "delay")
fn delay(milliseconds: Int, callback: fn() -> Nil) -> Nil

@external(javascript, "./storage_ffi.mjs", "load_pref")
fn load_pref(key: String, fallback: String) -> String

@external(javascript, "./storage_ffi.mjs", "save_pref")
fn save_pref(key: String, value: String) -> Nil

@external(javascript, "./storage_ffi.mjs", "save_draft")
fn save_draft(key: String, value: String) -> Bool

@external(javascript, "./route_hash_ffi.mjs", "current_route_hash")
fn current_route_hash() -> String

@external(javascript, "./route_hash_ffi.mjs", "sync_route_hash")
fn sync_route_hash(slug: String) -> Nil

@external(javascript, "./route_hash_ffi.mjs", "replace_route_hash")
fn replace_route_hash(hash: String) -> Nil

@external(javascript, "./route_hash_ffi.mjs", "page_base_url")
fn page_base_url() -> String

@external(javascript, "./route_hash_ffi.mjs", "copy_text")
fn copy_text(text: String) -> Nil

@external(javascript, "./route_hash_ffi.mjs", "register_hash_change")
fn register_hash_change(on_hash_change: fn(String) -> Nil) -> Nil

@external(javascript, "./tauri_event_ffi.mjs", "register_tauri_overlay_events")
fn register_tauri_overlay_events(
  on_toggle_drawer: fn() -> Nil,
  on_open_logger: fn() -> Nil,
  on_ocr_prefill: fn() -> Nil,
  on_collab_prefill: fn() -> Nil,
  on_click_through: fn(Bool) -> Nil,
  on_overlay_config: fn(Int, Bool, Bool) -> Nil,
) -> Nil

@external(javascript, "./tauri_event_ffi.mjs", "register_lcu_summoner")
fn register_lcu_summoner(on_summoner: fn(String, String, String) -> Nil) -> Nil

/// Pre-launch audit: inside the packaged overlay, external
/// <a target="_blank"> links are routed through the Tauri opener plugin
/// (the webview denies external navigation); a no-op in the browser.
@external(javascript, "./tauri_event_ffi.mjs", "register_external_link_opener")
fn register_external_link_opener() -> Nil

@external(javascript, "./tauri_event_ffi.mjs", "invoke_set_click_through")
fn invoke_set_click_through(enabled: Bool, on_confirmed: fn(Bool) -> Nil) -> Nil

@external(javascript, "./tauri_event_ffi.mjs", "invoke_set_ocr_opt_in")
fn invoke_set_ocr_opt_in(enabled: Bool, on_confirmed: fn(Bool) -> Nil) -> Nil

@external(javascript, "./tauri_event_ffi.mjs", "is_mac_platform")
fn is_mac_platform() -> Bool

@external(javascript, "./tauri_event_ffi.mjs", "is_tauri_shell")
fn is_tauri_shell() -> Bool

@external(javascript, "./api_base_ffi.mjs", "set_configured_api_port")
fn set_configured_api_port(port: Int) -> Nil

pub fn app() -> lustre.App(Nil, Model, Msg) {
  lustre.application(init, update_synced, view)
}

pub fn main() {
  let assert Ok(_) = lustre.start(app(), "#app", Nil)
  Nil
}

@external(javascript, "./interaction_ffi.mjs", "open_external")
fn open_external(url: String) -> Nil

fn global_keys_effect() -> Effect(Msg) {
  effect.from(fn(dispatch) {
    register_global_keys(
      fn() { dispatch(OpenOmnibox) },
      fn() { dispatch(ToggleHudExplorerDrawer) },
      fn() { dispatch(ToggleViewMode) },
      fn() { dispatch(OpenAugmentLogger) },
      fn() { dispatch(OpenAugmentPopup([])) },
      fn() { dispatch(GlobalEscapePressed) },
      fn() { dispatch(model.OmniboxShortcut) },
      fn(digit) { dispatch(model.RouteShortcut(digit)) },
    )
  })
}

/// UX-2: bridge all five Tauri overlay:* shell events and initial overlay config
/// into Lustre messages. No-ops safely in plain browser builds and unit tests.
fn tauri_events_effect() -> Effect(Msg) {
  effect.from(fn(dispatch) {
    register_tauri_overlay_events(
      fn() { dispatch(ToggleHudExplorerDrawer) },
      fn() { dispatch(OpenAugmentLogger) },
      fn() { dispatch(TauriOcrPrefill) },
      fn() { dispatch(TauriCollabPrefill) },
      fn(enabled) { dispatch(TauriClickThroughSynced(enabled)) },
      fn(port, click_through, ocr_enabled) {
        dispatch(TauriOverlayConfig(port, click_through, ocr_enabled))
      },
    )
    register_lcu_summoner(fn(game, tag, puuid) {
      dispatch(LcuSummonerFound(game, tag, puuid))
    })
    register_external_link_opener()
  })
}

fn set_click_through_effect(enabled: Bool) -> Effect(Msg) {
  effect.from(fn(dispatch) {
    invoke_set_click_through(enabled, fn(confirmed) {
      dispatch(TauriClickThroughSynced(confirmed))
    })
  })
}

fn set_ocr_opt_in_effect(enabled: Bool) -> Effect(Msg) {
  effect.from(fn(dispatch) {
    invoke_set_ocr_opt_in(enabled, fn(confirmed) {
      dispatch(TauriOcrSynced(confirmed))
    })
  })
}

fn focus_effect(test_id: String) -> Effect(Msg) {
  effect.from(fn(_dispatch) { focus_test_id(test_id) })
}

/// Audit polish item 3: listen for browser Back/Forward hashchange events and
/// route them into the app so the URL hash and active view stay in lockstep.
fn route_hash_effect() -> Effect(Msg) {
  effect.from(fn(dispatch) {
    register_hash_change(fn(raw) { dispatch(RouteHashChanged(raw)) })
  })
}

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let saved_scope = load_pref("hexglass_explorer_scope", "")
  let saved_patch =
    load_pref("hexglass_explorer_patch", case saved_scope {
      "" -> "live"
      _ -> "all"
    })
  let patch_follows_live = saved_patch == "live"
  let patch = case saved_patch {
    "live" -> Some(domain.set19_active_patch)
    "all" -> None
    value -> Some(value)
  }
  let initial_query = load_saved_explorer_query(saved_scope, patch)
  // A deep-linked hash (#/comps) wins over the stored route; otherwise we
  // hydrate the last persisted tab from localStorage (T-069 + audit item 3).
  let initial_hash = current_route_hash()
  let saved_mode = case initial_hash {
    "" -> parse_route(load_pref("hexglass_route", "home"))
    hash -> parse_hash(hash)
  }
  // A deep link to a route we do not ship still opens Home — say so instead
  // of silently swapping the URL's view. Cleared on the next navigation.
  let initial_notice = case known_hash_route(initial_hash) {
    True -> None
    False -> Some(unknown_route_notice_text)
  }
  let initial_fund_section = case saved_mode {
    Fundamentals -> parse_hash_section(initial_hash)
    _ -> None
  }
  let empty_resp = ExplorerResponse(0, 4.5, 50.0, 12.5, [])
  let empty_comps = CompsResponse(0, [])
  let empty_cond = ConditionalCompsResponse(0, 4.5, [])
  let fallback = filter_picker.fallback_catalog()
  let saved_theme = parse_theme(load_pref("hexglass_theme", "obsidian"))
  let profile_pref = load_pref("hexglass_profile_id", "")
  let saved_riot_id = case profile_pref {
    "" -> "HexPlayer#NA1"
    id -> id
  }
  let #(playbook_title, playbook_notes) =
    load_text_draft(drafts.playbook_key, #("", ""))
  let #(review_stage, review_comment) =
    load_text_draft(drafts.review_key, #("4-2", ""))
  let saved_logger =
    json.parse(load_pref(drafts.logger_key, ""), drafts.logger_decoder())
  let logger = result.unwrap(saved_logger, drafts.LoggerDraft(Stage21, "", []))
  let saved_region =
    validate_region(load_pref("hexglass_profile_region", "NA1"))
  // Shared game-mode filter (RANKED | NORMAL | DOUBLE UP), persisted so a
  // reload keeps the mode across both EXPLORER and COMPS (audit item 1).
  let saved_game_mode =
    domain.game_mode_from_string(load_pref("hexglass_explorer_mode", "all"))
  let saved_hud_opacity =
    parse_hud_opacity(load_pref("hexglass_hud_opacity", "100"))
  let model =
    Model(
      mode: saved_mode,
      theme: saved_theme,
      click_through: False,
      restore_click_through: False,
      command_input: "",
      query: initial_query,
      loaded_pivot: initial_query.pivot,
      loaded_explorer_query: None,
      explorer_sub_filter: "all",
      explorer_region: "ALL",
      explorer_show_trends: False,
      explorer_sidebar_open: load_pref("hexglass_explorer_sidebar", "0") == "1",
      nav_more_open: False,
      filters_more_open: False,
      last_copied: "",
      pending_comp_id: None,
      comps_notice: None,
      collab_notice: None,
      action_notice: initial_notice,
      profile_queue: domain.AllModes,
      identity: None,
      identity_notice: None,
      account: None,
      editor: comp_editor.init(19, domain.set19_active_patch),
      browse: comp_browse.init(),
      account_step: account_card.EnterEmail,
      account_email: "",
      account_code: "",
      account_handle: "",
      account_name: "",
      account_editing: False,
      account_busy: False,
      account_notice: None,
      lcu_offer: None,
      explorer_share_input: "",
      explorer_dsl_error: None,
      explorer_fetch_error: None,
      home_trend_failed_art: [],
      explorer_share_error: None,
      explorer_request_seq: 1,
      explorer_response_revision: 0,
      explorer_cache: dict.new(),
      explorer_has_response: False,
      response: empty_resp,
      catalog: fallback,
      picker_open: False,
      picker_category: CatUnits,
      picker_query: "",
      comps_response: empty_comps,
      comps_response_revision: 0,
      comps_tier_filter: None,
      comps_x_tier: False,
      comps_force_list: False,
      comps_visible_count: 25,
      expanded_comp_id: None,
      selected_comp: None,
      selected_comp_guide: None,
      comp_positioning: None,
      comp_positioning_variant: "STANDARD",
      comps_loading: True,
      comps_fetch_error: None,
      conditional_response: empty_cond,
      conditional_kind_filter: None,
      conditional_loading: True,
      conditional_fetched_scope: None,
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
      leaderboard_loading: True,
      leaderboard_fetched: False,
      leaderboard_error: None,
      leaderboard_response: LeaderboardResponse("ALL", [], "riot"),
      news_response: NewsResponse([], ""),
      news_loading: True,
      news_fetch_error: None,
      news_fetched: False,
      augment_tiers: domain.AugmentTiersResponse(
        scope: "personal",
        patch: domain.set19_active_patch,
        rows: [],
      ),
      augment_tiers_loading: True,
      augment_tiers_fetched_for: None,
      augment_tiers_error: None,
      augment_tiers_rarity: "silver",
      augment_tiers_stage: "all",
      augment_tiers_scope: LocalPersonal,
      player_riot_id: saved_riot_id,
      player_region: saved_region,
      player_profile: None,
      selected_match_review: None,
      player_loading: profile_pref != "",
      player_lookup_enabled: profile_pref != "",
      omnibox_open: False,
      omnibox_return_focus: None,
      omnibox_query: "",
      omnibox_active_index: 0,
      bookmarks: [],
      bookmark_deletions: load_pending_bookmark_deletes(),
      bookmark_delete_token: 0,
      bookmark_label_input: "",
      bookmark_follow_live: True,
      hud_opacity: saved_hud_opacity,
      hud_modules: parse_hud_modules(load_pref("hexglass_hud_prefs", "1011")),
      hud_explorer_open: False,
      hud_carry_search: "",
      hud_carry_index: 0,
      hud_build_undo: None,
      hud_restore_drawer_click_through: False,
      hud_chrome_open: False,
      ocr_opt_in: False,
      augment_popup_open: False,
      augment_popup_stage: Stage21,
      augment_popup_offers: [],
      study_group: study_group.initial_group_state(),
      playbook_title_input: playbook_title,
      playbook_notes_input: playbook_notes,
      review_stage_input: review_stage,
      review_comment_input: review_comment,
      hud_recipe_query: "",
      augment_catalog: fallback.augments,
      logger_open: False,
      logger_stage: logger.stage,
      logger_query: logger.query,
      logger_unpicked: logger.unpicked,
      logger_has_draft: result.is_ok(saved_logger),
      logger_draft_revision: 0,
      session_id: "session_live_1",
      session_picks: [],
      fundamentals_section: initial_fund_section,
      fundamentals_mode: "topics",
      fundamentals_query: "",
      active_patch: domain.set19_active_patch,
      demo_data: False,
      local_profile_name: None,
      selected_patch: initial_query.patch,
      patch_follows_live:,
      live_status_pending: True,
      game_mode: saved_game_mode,
      loading: True,
      explorer_waiting_long: False,
      error: None,
      dismissed_error: None,
    )
  // T-150: `#/comps?comp=<id>` opens that comp once the list arrives.
  // The link's scope wins, so a public comp opens for a local-scope viewer.
  let model = case saved_mode, hash_query_param(initial_hash, "comp") {
    MetaComps, Some(id) ->
      Model(
        ..model,
        pending_comp_id: Some(id),
        query: case hash_scope(initial_hash) {
          Some(scope) -> ExplorerQuery(..model.query, scope: scope)
          None -> model.query
        },
      )
    _, _ -> model
  }
  // T-151: `#/collab?code=…` restores a shared board.
  let model = case saved_mode, hash_share_code(initial_hash) {
    CollabBuilder, Some(code) -> apply_board_code(model, code)
    _, _ -> model
  }
  // T-149: a `#/explorer?code=…` link restores that exact Explorer view.
  let model = case saved_mode, hash_share_code(initial_hash) {
    ExplorerWorkspace, Some(code) ->
      case explorer.decode_share_view(code) {
        Ok(v) -> apply_share_view(model, v)
        Error(_) ->
          Model(..model, explorer_share_error: Some(invalid_share_code_message))
      }
    _, _ -> model
  }
  let fx =
    effect.batch([
      global_keys_effect(),
      tauri_events_effect(),
      route_hash_effect(),
      api.fetch_status(StatusLoaded),
      fetch_current_explorer(model),
      fetch_current_comps(model),
      fetch_current_conditionals(model),
      api.fetch_leaderboard("ALL", fn(res) {
        LeaderboardLoadedForRegion("ALL", res)
      }),
      api.fetch_news(NewsLoaded),
      api.fetch_identity(IdentityLoaded),
      api.fetch_account(AccountLoaded),
      fetch_current_augment_tiers(model),
      fetch_current_player(model),
      api.fetch_bookmarks(BookmarksLoaded),
      api.fetch_catalog_metadata(CatalogLoaded),
    ])
  #(model, fx)
}

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  let #(next, fx) = update_model(model, msg)
  let next = case
    model.mode != next.mode
    || model.error != next.error
    || model.augment_tiers_error != next.augment_tiers_error
    || model.leaderboard_error != next.leaderboard_error
    || model.explorer_share_error != next.explorer_share_error
  {
    True -> Model(..next, dismissed_error: None)
    False -> next
  }
  let next = case model.mode != next.mode {
    True -> Model(..next, filters_more_open: False)
    False -> next
  }
  #(next, fx)
}

fn update_model(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    model.DismissError(message) -> #(
      Model(..model, dismissed_error: Some(message)),
      effect.none(),
    )
    ToggleViewMode -> {
      let next_mode = case model.mode {
        CompactOverlayHud -> ExplorerWorkspace
        _ -> CompactOverlayHud
      }
      save_route(next_mode)
      #(Model(..model, mode: next_mode), effect.none())
    }

    CycleTheme -> {
      let next = next_theme(model.theme)
      save_pref("hexglass_theme", theme_attr(next))
      #(Model(..model, theme: next), effect.none())
    }

    SelectViewMode(next_mode) -> {
      save_route(next_mode)
      let model =
        Model(
          ..model,
          nav_more_open: False,
          comps_notice: None,
          action_notice: None,
          comps_loading: model.comps_loading || next_mode == MetaComps,
          news_loading: model.news_loading || next_mode == NewsFeed,
          conditional_loading: model.conditional_loading
            || next_mode == ConditionalComps,
          augment_tiers_loading: model.augment_tiers_loading
            || next_mode == AugmentsView,
          player_loading: model.player_loading
            || { next_mode == PlayerProfile && model.player_lookup_enabled },
        )
      let next_fund_section = case next_mode {
        Fundamentals -> model.fundamentals_section
        _ -> None
      }
      let next_lb_loading = case next_mode {
        Leaderboard -> True
        _ -> model.leaderboard_loading
      }
      let next_lb_err = case next_mode {
        Leaderboard -> None
        _ -> model.leaderboard_error
      }
      #(
        Model(
          ..model,
          mode: next_mode,
          error: None,
          leaderboard_loading: next_lb_loading,
          leaderboard_error: next_lb_err,
          fundamentals_section: next_fund_section,
          selected_comp: None,
          selected_comp_guide: None,
          comp_positioning: None,
          comp_positioning_variant: "STANDARD",
        ),
        case next_mode {
          // The featured comp is re-read: it may have been published,
          // unpublished or deleted since the page was last open.
          MetaComps ->
            effect.batch([
              fetch_current_comps(model),
              fetch_featured(model.browse),
            ])
          MyComps -> api.fetch_my_comps(my_comps_loaded(model.editor))
          BrowseComps ->
            effect.from(fn(dispatch) {
              dispatch(CompBrowseMsg(comp_browse.Opened))
            })
          ConditionalComps -> fetch_current_conditionals(model)
          Leaderboard -> {
            let region = model.leaderboard_region
            api.fetch_leaderboard(region, fn(res) {
              LeaderboardLoadedForRegion(region, res)
            })
          }
          NewsFeed -> api.fetch_news(NewsLoaded)
          AugmentsView -> fetch_current_augment_tiers(model)
          PlayerProfile -> fetch_current_player(model)
          _ -> effect.none()
        },
      )
    }

    SelectFundamentalsSection(sec) -> {
      sync_fundamentals_hash(sec)
      #(
        Model(..model, fundamentals_section: sec, fundamentals_mode: "topics"),
        effect.none(),
      )
    }

    SelectFundamentalsMode(mode) -> #(
      Model(..model, fundamentals_mode: mode),
      effect.none(),
    )

    FundamentalsQueryChanged(q) -> #(
      Model(..model, fundamentals_query: q),
      effect.none(),
    )

    OpenFundamentalsSection(sec) -> {
      save_pref("hexglass_route", "fundamentals")
      sync_fundamentals_hash(Some(sec))
      #(
        Model(
          ..model,
          mode: Fundamentals,
          omnibox_open: False,
          omnibox_return_focus: None,
          omnibox_query: "",
          fundamentals_section: Some(sec),
          fundamentals_mode: "topics",
          fundamentals_query: "",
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
      let next_mode = parse_hash(raw)
      let next_sec = parse_hash_section(raw)
      case next_mode, hash_share_code(raw) {
        // T-149: a pasted or navigated Explorer link restores its view.
        ExplorerWorkspace, Some(code) -> follow_explorer_link(model, code)
        CollabBuilder, Some(code) ->
          case code == collab_code(model) && model.mode == CollabBuilder {
            True -> #(model, effect.none())
            False -> {
              let #(m, fx) = case model.mode == CollabBuilder {
                True -> #(model, effect.none())
                False -> update(model, SelectViewMode(CollabBuilder))
              }
              #(apply_board_code(m, code), fx)
            }
          }
        MetaComps, _ ->
          case hash_query_param(raw, "comp"), model.selected_comp {
            Some(id), Some(open) if open.comp_id == id -> #(
              model,
              effect.none(),
            )
            Some(id), _ -> {
              let #(m, fx) = case model.mode == MetaComps {
                True -> #(model, effect.none())
                False -> update(model, SelectViewMode(MetaComps))
              }
              let m = Model(..m, pending_comp_id: Some(id))
              // A link from another scope switches scope (which refetches the
              // comps); the comp opens when that list arrives.
              let #(m2, fx2) = case hash_scope(raw) {
                Some(scope) if scope != m.query.scope ->
                  update(m, SelectScope(scope))
                _ -> open_pending_comp(m)
              }
              #(m2, effect.batch([fx, fx2]))
            }
            None, Some(_) -> update(model, CloseCompGuide)
            None, None ->
              case model.mode == MetaComps {
                True -> #(model, effect.none())
                False -> update(model, SelectViewMode(MetaComps))
              }
          }
        _, _ ->
          case next_mode == model.mode, next_mode {
            True, Fundamentals -> #(
              Model(..model, fundamentals_section: next_sec),
              effect.none(),
            )
            // Already there: an unknown hash still deserves feedback.
            True, _ -> #(unknown_route_notice(model, raw), effect.none())
            False, Fundamentals -> {
              let #(m, fx) = update(model, SelectViewMode(Fundamentals))
              #(Model(..m, fundamentals_section: next_sec), fx)
            }
            // SelectViewMode clears any prior notice, so re-apply it after.
            False, _ -> {
              let #(m, fx) = update(model, SelectViewMode(next_mode))
              #(unknown_route_notice(m, raw), fx)
            }
          }
      }
    }

    ToggleClickThrough -> {
      let next = !model.click_through
      #(Model(..model, click_through: next), set_click_through_effect(next))
    }

    CommandInputChanged(val) -> #(
      Model(..model, command_input: val, explorer_dsl_error: None),
      effect.none(),
    )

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
      let #(parsed, unresolved) =
        explorer_dsl.resolve(model.command_input, model.catalog)
      let command_error = case unresolved {
        [] -> None
        _ -> Some("Couldn't resolve: " <> string.join(unresolved, ", "))
      }
      let model =
        Model(
          ..model,
          command_input: string.join(unresolved, " "),
          explorer_dsl_error: command_error,
        )
      case parsed {
        [] -> #(model, effect.none())
        _ -> {
          let next_filters = list.append(model.query.filters, parsed)
          let next_query = ExplorerQuery(..model.query, filters: next_filters)
          run_explorer_query(Model(..model, query: next_query))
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

    AddGuidedHolderFamily(family, excluded) -> {
      case explorer_query.single_unit_filter_id(model.query.filters) {
        None -> #(model, effect.none())
        Some(_) -> {
          let item = set19_catalog.family_ref(family)
          let add_family = fn(items) {
            case list.contains(items, item) {
              True -> items
              False -> list.append(items, [item])
            }
          }
          let filters =
            list.map(model.query.filters, fn(filter) {
              case filter, excluded {
                HasUnit(..), True ->
                  HasUnit(
                    ..filter,
                    excluded_items: add_family(filter.excluded_items),
                  )
                HasUnit(..), False ->
                  HasUnit(
                    ..filter,
                    required_items: add_family(filter.required_items),
                  )
                _, _ -> filter
              }
            })
          let query = ExplorerQuery(..model.query, filters: filters)
          run_explorer_query(Model(..model, query: query, picker_query: ""))
        }
      }
    }

    ToggleCleanSample -> {
      let filters = model.query.filters
      let next = case list.any(filters, explorer_query.is_clean_sample) {
        True ->
          Ok(
            list.filter(filters, fn(filter) {
              !explorer_query.is_clean_sample(filter)
            }),
          )
        False ->
          explorer_query.clean_sample_filter(filters)
          |> result.map(fn(filter) { list.append(filters, [filter]) })
      }
      case next {
        Ok(filters) ->
          run_explorer_query(
            Model(
              ..model,
              query: ExplorerQuery(..model.query, filters: filters),
            ),
          )
        Error(_) -> #(model, effect.none())
      }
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

    SelectProfileQueue(queue) -> #(
      Model(..model, profile_queue: queue),
      effect.none(),
    )

    CopyText(text) -> {
      copy_text(text)
      #(Model(..model, last_copied: text), effect.none())
    }

    ToggleNavMore -> #(
      Model(..model, nav_more_open: !model.nav_more_open),
      effect.none(),
    )

    model.ToggleExplorerMoreFilters -> {
      let open = !model.filters_more_open
      #(Model(..model, filters_more_open: open), case open {
        True -> focus_effect("patch-live")
        False -> effect.none()
      })
    }

    model.RouteShortcut(digit) -> {
      case shortcut_available(model), list.drop(primary_routes(), digit - 1) {
        True, [#(_, _, route), ..] if digit >= 1 && digit <= 6 ->
          update(model, SelectViewMode(route))
        _, _ -> #(model, effect.none())
      }
    }

    model.OmniboxShortcut ->
      case shortcut_available(model) {
        True -> update(model, OpenOmnibox)
        False -> #(model, effect.none())
      }

    ToggleExplorerSidebar -> {
      let open = !model.explorer_sidebar_open
      save_pref("hexglass_explorer_sidebar", case open {
        True -> "1"
        False -> "0"
      })
      #(Model(..model, explorer_sidebar_open: open), effect.none())
    }

    ExplorerShareInputChanged(val) -> #(
      Model(..model, explorer_share_input: val, explorer_share_error: None),
      effect.none(),
    )

    LoadExplorerShareCode -> {
      // T-149: accepts a bare code or a full `…#/explorer?code=…` link.
      let raw = model.explorer_share_input
      let code = case hash_share_code(raw) {
        Some(c) -> c
        None -> raw
      }
      case explorer.decode_share_view(code) {
        Ok(v) ->
          run_explorer_query(
            Model(
              ..apply_share_view(model, v),
              explorer_share_input: "",
              explorer_share_error: None,
            ),
          )
        Error(_) -> #(
          Model(..model, explorer_share_error: Some(invalid_share_code_message)),
          effect.none(),
        )
      }
    }

    RetryExplorer -> run_explorer_query(model)

    model.RetryHome -> retry_home(model)

    model.HomeTrendArtFailed(url) -> #(
      Model(..model, home_trend_failed_art: [url, ..model.home_trend_failed_art]),
      effect.none(),
    )

    model.ExplorerStillWorking(seq) -> #(
      case seq == model.explorer_request_seq && model.loading {
        True -> Model(..model, explorer_waiting_long: True)
        False -> model
      },
      effect.none(),
    )

    SelectScope(scope) -> {
      let next_query = ExplorerQuery(..model.query, scope: scope)
      let next_model =
        Model(
          ..model,
          query: next_query,
          comps_visible_count: 25,
          comps_loading: True,
          conditional_loading: True,
        )
      save_explorer_query(next_model)
      let #(next_model, request) = revalidate_explorer(next_model)
      #(
        next_model,
        effect.batch([
          request,
          fetch_current_comps(next_model),
          fetch_current_conditionals(next_model),
        ]),
      )
    }

    SelectRankFloor(rank) -> {
      let next_query = ExplorerQuery(..model.query, rank_floor: rank)
      let next_model =
        Model(
          ..model,
          query: next_query,
          comps_visible_count: 25,
          comps_loading: True,
        )
      save_explorer_query(next_model)
      let #(next_model, request) = revalidate_explorer(next_model)
      #(
        next_model,
        effect.batch([
          request,
          fetch_current_comps(next_model),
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
      run_patch_query(
        Model(
          ..model,
          query: next_query,
          selected_patch: patch,
          patch_follows_live: patch == Some(model.active_patch),
        ),
      )
    }

    StatusLoaded(result) -> {
      let active_patch = case result {
        Ok(status) -> status.active_patch
        Error(_) -> model.active_patch
      }
      let next_model = Model(..model, active_patch:, live_status_pending: False)
      let next_model = case result {
        Ok(status) -> Model(..next_model, demo_data: status.demo_data)
        Error(_) -> next_model
      }
      case model.patch_follows_live {
        True ->
          run_patch_query(
            Model(
              ..next_model,
              query: ExplorerQuery(..model.query, patch: Some(active_patch)),
              selected_patch: Some(active_patch),
            ),
          )
        False -> #(next_model, effect.none())
      }
    }

    SelectSort(col) -> {
      // UX-1: server shrunk ORDER BY is authoritative — do not re-sort client
      // rows by raw avg_place (which would let 1-game outliers top the table).
      let next_query = ExplorerQuery(..model.query, sort_by: col)
      run_explorer_query(Model(..model, query: next_query))
    }

    DrillDownRow(entity_id) -> {
      case model.loaded_pivot {
        ByHolder(_)
          if model.loading
          || model.error != None
          || model.query.pivot != model.loaded_pivot
        -> #(model, effect.none())
        _ -> {
          let next_filters =
            filters_for_drill_down(model.query, model.loaded_pivot, entity_id)
          let next_query = ExplorerQuery(..model.query, filters: next_filters)
          run_drill_down_query(Model(..model, query: next_query))
        }
      }
    }

    HomeExploreTrend(entity_id) -> {
      let pivot = model.loaded_pivot
      case pivot {
        ByHolder(_)
          if model.loading
          || model.explorer_fetch_error != None
          || model.query.pivot != pivot
        -> #(model, effect.none())
        _ -> {
          let query = case pivot {
            ByHolder(_) -> model.query
            _ -> ExplorerQuery(..model.query, filters: [])
          }
          let filters = filters_for_drill_down(query, pivot, entity_id)
          let next_query = ExplorerQuery(..query, filters:, min_sample: 1)
          run_drill_down_query(
            Model(..model, mode: ExplorerWorkspace, query: next_query),
          )
        }
      }
    }

    SelectCompsTierFilter(tier) -> #(
      Model(
        ..model,
        comps_tier_filter: tier,
        comps_x_tier: False,
        comps_visible_count: 25,
      ),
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
        comps_visible_count: 25,
      ),
      effect.none(),
    )

    LoadMoreComps -> #(
      Model(..model, comps_visible_count: model.comps_visible_count + 25),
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
        omnibox_return_focus: None,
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
          pivot: pivot_for_unit_jump(model.query.pivot, ByItem),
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
          pivot: pivot_for_unit_jump(model.query.pivot, ByUnit),
          min_sample: 1,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    ToggleCollabUnit(unit_id) -> {
      // The picker header promises PICK 3-6: adding is refused at the cap so
      // the "N / 6 SELECTED" counter can never exceed 6 (audit R4-1).
      let next_ids = case list.contains(model.collab_selected_ids, unit_id) {
        True -> list.filter(model.collab_selected_ids, fn(id) { id != unit_id })
        False ->
          case list.length(model.collab_selected_ids) >= 6 {
            True -> model.collab_selected_ids
            False -> list.append(model.collab_selected_ids, [unit_id])
          }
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
          pivot: pivot_for_unit_jump(model.query.pivot, ByItem),
          min_sample: 1,
        )
      run_explorer_query(
        Model(..model, mode: ExplorerWorkspace, query: next_query),
      )
    }

    SelectLeaderboardRegion(reg) -> #(
      Model(
        ..model,
        leaderboard_region: reg,
        leaderboard_visible_count: 20,
        leaderboard_loading: True,
        leaderboard_fetched: model.leaderboard_fetched
          && reg == model.leaderboard_region,
        leaderboard_response: case reg == model.leaderboard_region {
          True -> model.leaderboard_response
          False -> LeaderboardResponse(reg, [], "riot")
        },
        leaderboard_error: None,
        error: error_without(model.error, model.leaderboard_error),
      ),
      api.fetch_leaderboard(reg, fn(res) {
        LeaderboardLoadedForRegion(reg, res)
      }),
    )

    LeaderboardSearchChanged(val) -> #(
      Model(..model, leaderboard_search: val, leaderboard_visible_count: 20),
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
          player_lookup_enabled: True,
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
      let model =
        Model(
          ..model,
          player_region: safe_reg,
          player_loading: model.player_lookup_enabled,
          error: None,
        )
      #(model, fetch_current_player(model))
    }

    // T-131: "CONNECT AS MINE" is the explicit connect gesture.
    SetLocalProfile -> #(
      Model(..model, error: None, identity_notice: None),
      api.connect_identity(
        model.player_riot_id,
        model.player_region,
        "riot",
        "",
        IdentityConnected,
      ),
    )

    IdentityLoaded(Ok(identity)) -> #(
      Model(
        ..model,
        identity: Some(identity),
        local_profile_name: verified_name(identity),
      ),
      effect.none(),
    )

    IdentityLoaded(Error(_)) -> #(model, effect.none())

    SaveMetaCompAsMine ->
      case model.selected_comp {
        Some(comp) ->
          open_editor_with(
            model,
            comp_copy.from_meta(
              comp,
              model.selected_comp_guide,
              model.active_patch,
            ),
          )
        None -> #(model, effect.none())
      }
    SaveCollabBoard(board) ->
      open_editor_with(
        model,
        comp_copy.from_collab(board, model.active_patch, fn(name) {
          model.catalog.items
          |> list.find(fn(i) { i.name == name })
          |> result.map(fn(i) { i.api_name })
        }),
      )

    CompEditorMsg(editor_msg) -> {
      let #(editor, action) =
        comp_editor.update(
          model.editor,
          editor_msg,
          comp_editor_view.champions(model.catalog.units, model.catalog.traits),
        )
      #(Model(..model, editor:), case action {
        comp_editor.NoAction -> effect.none()
        comp_editor.LoadMine -> api.fetch_my_comps(my_comps_loaded(editor))
        comp_editor.SaveComp(draft, comp_id) ->
          api.save_comp(draft, comp_id, fn(res) {
            CompEditorReply(
              editor.account_session,
              comp_editor.Saved(result.map_error(
                res,
                api.identity_error_message,
              )),
            )
          })
        comp_editor.DeleteComp(comp_id) ->
          api.delete_comp(comp_id, fn(res) {
            CompEditorReply(
              editor.account_session,
              comp_editor.Deleted(
                res
                |> result.replace(comp_id)
                |> result.map_error(api.identity_error_message),
              ),
            )
          })
      })
    }

    CompBrowseMsg(browse_msg) -> {
      let #(browse, action) =
        comp_browse.update(
          model.browse,
          browse_msg,
          comp_browse_view.champions(model.catalog.units),
        )
      let model = Model(..model, browse:)
      case browse_msg, model.mode {
        // A creator clicked on the featured card opens Browse on their comps.
        comp_browse.CreatorPicked(_), mode if mode != BrowseComps ->
          update(model, SelectViewMode(BrowseComps))
        _, _ -> #(model, browse_effect(action))
      }
    }

    // A reply to a request made before the account changed is dropped: it
    // could put the previous account's comps back on screen.
    CompEditorReply(account_session, reply) ->
      case account_session == model.editor.account_session {
        True -> update(model, CompEditorMsg(reply))
        False -> #(model, effect.none())
      }

    AccountLoaded(Ok(account)) -> {
      let was_signed_in = case model.account {
        Some(a) -> a.signed_in
        None -> False
      }
      // Signing in from signed-out keeps the editor: a board copied before
      // signing in belongs to nobody else, and signing out already cleared
      // anything the previous account had open.
      let same_account = case model.account {
        Some(a) if a.signed_in -> account.signed_in && a.email == account.email
        _ -> True
      }
      // Another account must not see the previous one's comps.
      let editor = case same_account {
        True -> model.editor
        False ->
          comp_editor.update(model.editor, comp_editor.AccountChanged, []).0
      }
      // Likes and bookmarks are per account, so Browse starts over.
      let same_viewer = case model.account {
        Some(a) -> a.signed_in == account.signed_in && a.email == account.email
        None -> False
      }
      let browse = case same_viewer {
        True -> model.browse
        False ->
          comp_browse.update(model.browse, comp_browse.AccountChanged, []).0
      }
      let #(browse, browse_action) = case account.configured, model.mode {
        True, BrowseComps if browse.items == None ->
          comp_browse.update(
            browse,
            comp_browse.Opened,
            comp_browse_view.champions(model.catalog.units),
          )
        _, _ -> #(browse, comp_browse.NoAction)
      }
      let featured_fx = case account.configured, browse.featured {
        True, None -> fetch_featured(browse)
        _, _ -> effect.none()
      }
      let step = case account.signed_in, model.account_step {
        // Still waiting on the browser: keep the prompt up.
        False, account_card.WaitingForBrowser if model.account_busy ->
          account_card.WaitingForBrowser
        True, _ -> account_card.EnterEmail
        False, step -> step
      }
      let notice = case account.signed_in, model.account_step {
        False, account_card.WaitingForBrowser if model.account_busy ->
          Some("Not signed in yet. Finish in your browser, then try again.")
        True, _ if !was_signed_in && model.account_busy -> Some("Signed in.")
        _, _ -> None
      }
      #(
        Model(
          ..model,
          account: Some(account),
          account_step: step,
          account_code: "",
          account_handle: case account.needs_handle {
            True -> ""
            False -> account.handle
          },
          account_name: case account.needs_handle {
            True -> ""
            False -> account.display_name
          },
          account_editing: False,
          account_busy: False,
          account_notice: notice,
          editor:,
          browse:,
        ),
        // The list is asked for here as well as on tab switches: a reload
        // on `#/my-comps` never selects the tab.
        effect.batch([
          case account.signed_in, model.mode {
            True, MyComps -> api.fetch_my_comps(my_comps_loaded(editor))
            _, _ -> effect.none()
          },
          browse_effect(browse_action),
          featured_fx,
        ]),
      )
    }
    AccountLoaded(Error(err)) -> #(
      Model(
        ..model,
        account_busy: False,
        account_notice: case model.account_busy {
          True -> Some(api.identity_error_message(err))
          False -> model.account_notice
        },
      ),
      effect.none(),
    )
    AccountEmailChanged(v) -> #(Model(..model, account_email: v), effect.none())
    AccountCodeChanged(v) -> #(Model(..model, account_code: v), effect.none())
    AccountHandleChanged(v) -> #(
      Model(..model, account_handle: v),
      effect.none(),
    )
    AccountNameChanged(v) -> #(Model(..model, account_name: v), effect.none())
    AccountSendCode ->
      case model.account_busy || string.trim(model.account_email) == "" {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, account_busy: True, account_notice: None),
          api.account_email_start(model.account_email, AccountCodeSent),
        )
      }
    AccountCodeSent(Ok(email)) -> #(
      Model(
        ..model,
        account_busy: False,
        account_step: account_card.EnterCode(email),
        account_code: "",
        account_notice: None,
      ),
      effect.none(),
    )
    AccountCodeSent(Error(err)) -> #(
      Model(
        ..model,
        account_busy: False,
        account_notice: Some(api.identity_error_message(err)),
      ),
      effect.none(),
    )
    AccountVerifyCode ->
      case model.account_step, model.account_busy {
        account_card.EnterCode(email), False -> #(
          Model(..model, account_busy: True, account_notice: None),
          api.account_email_verify(email, model.account_code, AccountLoaded),
        )
        _, _ -> #(model, effect.none())
      }
    AccountUseOtherEmail -> #(
      Model(
        ..model,
        account_step: account_card.EnterEmail,
        account_code: "",
        account_busy: False,
        account_notice: None,
      ),
      effect.none(),
    )
    AccountDiscord ->
      case model.account_busy {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, account_busy: True, account_notice: None),
          api.account_discord_start(AccountDiscordUrl),
        )
      }
    AccountDiscordUrl(Ok(url)) -> #(
      Model(
        ..model,
        account_busy: False,
        account_step: account_card.WaitingForBrowser,
      ),
      effect.from(fn(_) { open_external(url) }),
    )
    AccountDiscordUrl(Error(err)) -> #(
      Model(
        ..model,
        account_busy: False,
        account_notice: Some(api.identity_error_message(err)),
      ),
      effect.none(),
    )
    AccountCheckSignedIn -> #(
      Model(..model, account_busy: True, account_notice: None),
      api.fetch_account(AccountLoaded),
    )
    AccountEdit -> #(
      Model(..model, account_editing: True, account_notice: None),
      effect.none(),
    )
    AccountSaveProfile ->
      case model.account_busy {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, account_busy: True, account_notice: None),
          api.account_update_profile(
            model.account_handle,
            model.account_name,
            AccountLoaded,
          ),
        )
      }
    AccountSignOut -> #(
      Model(..model, account_busy: True, account_notice: None),
      api.account_sign_out(AccountLoaded),
    )

    IdentityConnected(Ok(identity)) -> #(
      Model(
        ..model,
        identity: Some(identity),
        local_profile_name: verified_name(identity),
        identity_notice: Some("Account connected."),
        lcu_offer: None,
      ),
      effect.none(),
    )

    IdentityConnected(Error(err)) -> #(
      Model(..model, identity_notice: Some(api.identity_error_message(err))),
      effect.none(),
    )

    LcuSummonerFound(game, tag, puuid) -> {
      // Offer only accounts that are not connected yet.
      let known = case model.identity {
        Some(i) ->
          list.any(i.accounts, fn(a) {
            string.lowercase(a.game_name <> "#" <> a.tag_line)
            == string.lowercase(game <> "#" <> tag)
          })
        None -> False
      }
      case known {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, lcu_offer: Some(#(game, tag, puuid))),
          effect.none(),
        )
      }
    }

    AcceptLcuOffer ->
      case model.lcu_offer {
        Some(#(game, tag, puuid)) -> #(
          model,
          api.connect_identity(
            game <> "#" <> tag,
            model.player_region,
            "lcu",
            puuid,
            IdentityConnected,
          ),
        )
        None -> #(model, effect.none())
      }

    DismissLcuOffer -> #(Model(..model, lcu_offer: None), effect.none())

    ConnectPlayer -> {
      save_pref("hexglass_profile_id", model.player_riot_id)
      save_pref("hexglass_profile_region", model.player_region)
      #(
        Model(
          ..model,
          selected_match_review: None,
          player_loading: True,
          player_lookup_enabled: True,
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

    OpenOmnibox -> open_omnibox(model, None)

    model.OpenOmniboxFrom(opener) -> open_omnibox(model, Some(opener))

    CloseOmnibox -> {
      let restore = case model.omnibox_return_focus {
        Some(restore) -> effect.before_paint(fn(_, _) { restore() })
        None -> effect.none()
      }
      #(
        Model(
          ..model,
          omnibox_open: False,
          omnibox_query: "",
          omnibox_return_focus: None,
        ),
        restore,
      )
    }

    GlobalEscapePressed ->
      case
        model.omnibox_open,
        model.augment_popup_open,
        model.logger_open,
        model.picker_open,
        model.hud_explorer_open
      {
        True, _, _, _, _ -> update(model, CloseOmnibox)
        _, True, _, _, _ -> update(model, CloseAugmentPopup)
        _, _, True, _, _ -> update(model, CloseAugmentLogger)
        _, _, _, _, True if model.mode == CompactOverlayHud ->
          close_hud_drawer(model)
        _, _, _, True, _ -> #(
          Model(..model, picker_open: False, picker_query: ""),
          effect.none(),
        )
        _, _, _, _, True -> close_hud_drawer(model)
        False, False, False, False, False if model.filters_more_open -> #(
          Model(..model, filters_more_open: False),
          focus_effect("explorer-more-filters"),
        )
        False, False, False, False, False ->
          case model.mode {
            Fundamentals -> {
              sync_fundamentals_hash(None)
              #(
                Model(
                  ..model,
                  fundamentals_section: None,
                  fundamentals_query: "",
                ),
                effect.none(),
              )
            }
            _ -> #(model, effect.none())
          }
      }

    OmniboxQueryChanged(val) -> #(
      Model(..model, omnibox_query: val, omnibox_active_index: 0),
      effect.none(),
    )

    model.OmniboxMove(index) -> #(
      Model(..model, omnibox_active_index: index),
      effect.before_paint(fn(_, _) { scroll_omnibox_option() }),
    )

    model.OmniboxTab(focus_close) -> #(
      model,
      focus_effect(case focus_close {
        True -> "omnibox-close-btn"
        False -> "omnibox-input"
      }),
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
          pivot: pivot_for_unit_jump(model.query.pivot, ByItem),
          min_sample: 1,
        )
      run_explorer_query(
        Model(
          ..model,
          mode: ExplorerWorkspace,
          omnibox_open: False,
          omnibox_return_focus: None,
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
          let bookmark =
            SavedBookmark(
              id: bookmark_id(),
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
        True -> ExplorerQuery(..bm.query, patch: Some(model.active_patch))
        False -> bm.query
      }
      run_patch_query(
        Model(
          ..model,
          mode: ExplorerWorkspace,
          query: effective_query,
          selected_patch: effective_query.patch,
          patch_follows_live: bm.follow_live_patch,
        ),
      )
    }

    DeleteBookmark(id) -> {
      case
        list.any(model.bookmarks, fn(b) { b.id == id }),
        dict.get(model.bookmark_deletions, id)
      {
        True, Ok(bookmarks.DeleteFailed) -> send_bookmark_delete(model, id)
        True, Error(_) -> {
          let token = model.bookmark_delete_token + 1
          #(
            Model(..model, bookmark_delete_token: token)
              |> set_bookmark_deletions(dict.insert(
                model.bookmark_deletions,
                id,
                bookmarks.UndoWindow(token),
              )),
            delayed(5000, model.CommitBookmarkDelete(id, token)),
          )
        }
        _, _ -> #(model, effect.none())
      }
    }

    model.UndoBookmarkDelete(id) ->
      case dict.get(model.bookmark_deletions, id) {
        Ok(bookmarks.UndoWindow(_)) -> #(
          set_bookmark_deletions(
            model,
            dict.delete(model.bookmark_deletions, id),
          ),
          effect.none(),
        )
        _ -> #(model, effect.none())
      }

    model.CommitBookmarkDelete(id, token) ->
      case dict.get(model.bookmark_deletions, id) {
        Ok(bookmarks.UndoWindow(current)) if token == current ->
          send_bookmark_delete(model, id)
        _ -> #(model, effect.none())
      }

    SelectHudOpacity(op) -> {
      save_pref("hexglass_hud_opacity", encode_hud_opacity(op))
      #(Model(..model, hud_opacity: op), effect.none())
    }

    ToggleHudChrome -> #(
      Model(..model, hud_chrome_open: !model.hud_chrome_open),
      effect.none(),
    )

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
      case next_open {
        True -> #(
          Model(
            ..model,
            mode: CompactOverlayHud,
            hud_explorer_open: True,
            hud_restore_drawer_click_through: model.click_through,
            click_through: False,
            hud_carry_search: "",
            hud_carry_index: 0,
          ),
          effect.batch([
            set_click_through_effect(False),
            focus_effect("hud-carry-search"),
          ]),
        )
        False -> close_hud_drawer(model)
      }
    }

    HudCarrySearchChanged(search) -> #(
      Model(..model, hud_carry_search: search, hud_carry_index: 0),
      effect.none(),
    )

    HudHighlightCarry(index) -> #(
      Model(..model, hud_carry_index: index),
      effect.none(),
    )

    HudSelectCarry(unit_id) -> {
      let filters = hud_carry_filters(model.query.filters, unit_id)
      let #(model, fetch) =
        update(
          Model(
            ..model,
            query: ExplorerQuery(..model.query, filters:),
            hud_carry_search: "",
            hud_carry_index: 0,
            hud_build_undo: None,
          ),
          SelectPivot(ByItem),
        )
      #(model, effect.batch([fetch, focus_effect("hud-explorer-results")]))
    }

    HudSelectPivot(pivot) -> {
      let #(model, fetch) = update(model, SelectPivot(pivot))
      #(model, effect.batch([fetch, focus_effect("hud-explorer-results")]))
    }

    HudFocusResult(entity_id) -> #(
      model,
      focus_effect(case entity_id {
        Some(id) -> "hud-row-" <> id
        None -> "hud-explorer-results"
      }),
    )

    HudDrillDown(entity_id) -> {
      let can_drill =
        model.hud_explorer_open
        && model.query.pivot != ByAugment
        && hud_response_is_current(model)
        && !model.loading
        && model.error == None
        && list.any(list.take(model.response.rows, 8), fn(row) {
          row.entity_id == entity_id
        })
      case can_drill {
        False -> #(model, effect.none())
        True -> {
          let before = model.query.filters
          let filters =
            filters_for_drill_down(model.query, model.loaded_pivot, entity_id)
          let undo = case model.loaded_pivot, filters == before {
            _, True -> model.hud_build_undo
            ByCarryTrio(_), False -> {
              let original = case model.hud_build_undo {
                Some(#(original, refined)) if refined == before -> original
                _ -> before
              }
              Some(#(original, filters))
            }
            _, False -> None
          }
          let #(model, fetch) =
            run_drill_down_query(
              Model(
                ..model,
                query: ExplorerQuery(..model.query, filters:),
                hud_build_undo: undo,
              ),
            )
          #(model, effect.batch([fetch, focus_effect("hud-explorer-results")]))
        }
      }
    }

    HudBackspace ->
      case model.hud_build_undo {
        Some(#(original, refined)) if refined == model.query.filters ->
          run_explorer_query(
            Model(
              ..model,
              query: ExplorerQuery(..model.query, filters: original),
              hud_build_undo: None,
            ),
          )
        _ ->
          case list.length(model.query.filters) {
            0 -> #(model, effect.none())
            count -> update(model, RemoveFilter(count - 1))
          }
      }

    ToggleOcrOptIn -> {
      let next = !model.ocr_opt_in
      #(Model(..model, ocr_opt_in: next), set_ocr_opt_in_effect(next))
    }

    OpenAugmentPopup(offers) -> {
      let next_stage = augment_logger.next_stage(model.session_picks)
      #(
        Model(
          ..model,
          augment_popup_open: True,
          augment_popup_offers: offers,
          augment_popup_stage: next_stage,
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
          stage: model.augment_popup_stage,
          picked_augment_id: picked_id,
          offered_augment_ids: offers,
          captured_at_unix: 0,
        )
      let next_picks = list.append(model.session_picks, [pick])
      #(
        Model(
          ..model,
          session_picks: next_picks,
          logger_stage: case model.logger_has_draft {
            True -> model.logger_stage
            False -> augment_logger.next_stage(next_picks)
          },
          augment_popup_open: False,
          click_through: model.restore_click_through,
        ),
        api.stage_augment_pick(pick, AugmentStaged),
      )
    }

    PlaybookTitleChanged(val) -> #(
      Model(..model, playbook_title_input: val)
        |> save_text_draft(drafts.playbook_key, val, model.playbook_notes_input),
      effect.none(),
    )

    PlaybookNotesChanged(val) -> #(
      Model(..model, playbook_notes_input: val)
        |> save_text_draft(drafts.playbook_key, model.playbook_title_input, val),
      effect.none(),
    )

    PublishPlaybook -> {
      let author = option.unwrap(model.local_profile_name, "Local Player")
      let updated =
        study_group.add_playbook(
          model.study_group,
          model.playbook_title_input,
          author,
          "TFT19_Ezreal",
          model.playbook_notes_input,
        )
      case updated == model.study_group {
        True -> #(model, effect.none())
        False -> #(
          Model(
            ..model,
            study_group: updated,
            playbook_title_input: "",
            playbook_notes_input: "",
          ),
          effect.none(),
        )
      }
    }

    ReviewStageChanged(val) -> {
      let #(_, saved_comment) = load_text_draft(drafts.review_key, #("", ""))
      let next = Model(..model, review_stage_input: val)
      let next = case model.review_comment_input == "" && saved_comment != "" {
        True -> next
        False ->
          save_text_draft(
            next,
            drafts.review_key,
            val,
            model.review_comment_input,
          )
      }
      #(next, effect.none())
    }

    ReviewCommentChanged(val) -> #(
      Model(..model, review_comment_input: val)
        |> save_text_draft(drafts.review_key, model.review_stage_input, val),
      effect.none(),
    )

    AddMatchStageNote(review_id) -> {
      let author = option.unwrap(model.local_profile_name, "Local Player")
      let updated =
        study_group.add_stage_note(
          model.study_group,
          review_id,
          model.review_stage_input,
          author,
          model.review_comment_input,
        )
      case updated == model.study_group {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, study_group: updated, review_comment_input: ""),
          effect.none(),
        )
      }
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
      let next_stage = case model.logger_has_draft {
        True -> model.logger_stage
        False -> augment_logger.next_stage(model.session_picks)
      }
      #(
        Model(
          ..model,
          logger_open: True,
          logger_stage: next_stage,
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
        click_through: model.restore_click_through,
      ),
      effect.none(),
    )

    LoggerQueryChanged(val) -> #(
      save_logger_draft(Model(..model, logger_query: val)),
      effect.none(),
    )

    LoggerSelectStage(stage) -> #(
      save_logger_draft(Model(..model, logger_stage: stage)),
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
        save_logger_draft(
          Model(..model, logger_unpicked: next_unpicked, logger_query: ""),
        ),
        effect.none(),
      )
    }

    model.LoggerRemoveUnpicked(aug_id) -> #(
      save_logger_draft(
        Model(
          ..model,
          logger_unpicked: list.filter(model.logger_unpicked, fn(id) {
            id != aug_id
          }),
        ),
      ),
      effect.none(),
    )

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
      let model = save_logger_draft(model)
      let draft = logger_draft(model)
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
      let next_stage = augment_logger.next_stage(next_picks)
      #(
        Model(
          ..model,
          session_picks: next_picks,
          logger_stage: next_stage,
          logger_open: False,
          logger_query: "",
          logger_unpicked: [],
          logger_has_draft: False,
          click_through: model.restore_click_through,
        ),
        api.stage_augment_pick(pick, model.LoggerPickStaged(
          model.logger_draft_revision,
          pick,
          draft,
          _,
        )),
      )
    }

    model.LoggerPickStaged(revision, pick, draft, response) -> {
      let current = revision == model.logger_draft_revision
      case response {
        Ok(_) -> {
          case current {
            True -> save_pref(drafts.logger_key, "")
            False -> Nil
          }
          update(model, AugmentStaged(response))
        }
        Error(_) -> {
          let #(before, after) =
            list.split_while(model.session_picks, fn(item) { item != pick })
          let remaining = list.append(before, list.drop(after, 1))
          let model = Model(..model, session_picks: remaining)
          let model = case current {
            True ->
              Model(
                ..model,
                logger_stage: draft.stage,
                logger_query: draft.query,
                logger_unpicked: draft.unpicked,
                logger_has_draft: True,
              )
            False -> model
          }
          update(model, AugmentStaged(response))
        }
      }
    }

    ExplorerLoaded(Ok(resp)) -> #(
      Model(
        ..apply_explorer_response(model, resp),
        explorer_response_revision: model.explorer_response_revision + 1,
        loading: False,
        explorer_waiting_long: False,
        explorer_fetch_error: None,
        error: None,
      ),
      preserve_explorer_row_focus(),
    )

    ExplorerLoaded(Error(err)) -> #(
      Model(
        ..model,
        loading: False,
        explorer_waiting_long: False,
        explorer_fetch_error: Some(api.friendly_error(api.GeneralRequest, err)),
        error: Some(api.friendly_error(api.GeneralRequest, err)),
      ),
      effect.none(),
    )

    CompsPatchReturned(patch, result) ->
      case patch == model.selected_patch {
        True -> update(model, CompsLoaded(result))
        False -> #(model, effect.none())
      }

    ExplorerLoadedWithSeq(seq, res) ->
      case seq == model.explorer_request_seq, res {
        False, _ -> #(model, effect.none())
        True, Error(_) -> update(model, ExplorerLoaded(res))
        True, Ok(resp) ->
          update(
            Model(
              ..model,
              explorer_cache: dict.insert(
                model.explorer_cache,
                explorer_cache_key(model),
                resp,
              ),
            ),
            ExplorerLoaded(res),
          )
      }

    TauriOverlayConfig(port, click_through, ocr_enabled) -> {
      set_configured_api_port(port)
      #(
        Model(..model, click_through: click_through, ocr_opt_in: ocr_enabled),
        // The first account check ran before the shell reported its port.
        api.fetch_account(AccountLoaded),
      )
    }

    TauriClickThroughSynced(enabled) -> #(
      Model(..model, click_through: enabled),
      effect.none(),
    )

    TauriOcrSynced(enabled) -> #(
      Model(..model, ocr_opt_in: enabled),
      effect.none(),
    )

    TauriOcrPrefill -> update(model, OpenAugmentPopup([]))

    TauriCollabPrefill -> update(model, SelectViewMode(CollabBuilder))

    CompsLoaded(Ok(resp)) ->
      open_pending_comp(
        Model(
          ..model,
          comps_response: resp,
          comps_response_revision: model.comps_response_revision + 1,
          comps_loading: False,
          comps_fetch_error: None,
          error: None,
        ),
      )

    CompsLoaded(Error(err)) -> #(
      Model(
        ..model,
        comps_loading: False,
        comps_fetch_error: Some(api.friendly_error(api.GeneralRequest, err)),
        error: Some(api.friendly_error(api.GeneralRequest, err)),
      ),
      effect.none(),
    )

    CompGuideLoaded(Ok(guide)) -> #(
      Model(..model, selected_comp_guide: Some(guide)),
      effect.none(),
    )

    CompGuideLoaded(Error(err)) -> #(
      Model(..model, error: Some(api.friendly_error(api.GeneralRequest, err))),
      effect.none(),
    )

    CompPositioningLoaded(Ok(positioning)) -> #(
      Model(..model, comp_positioning: Some(positioning)),
      effect.none(),
    )

    CompPositioningLoaded(Error(_)) -> #(
      Model(
        ..model,
        comp_positioning: None,
        action_notice: Some("Positioning data could not be loaded."),
      ),
      effect.none(),
    )

    SelectPositioningVariant(variant) -> #(
      case list.contains(["STANDARD", "CORNER"], variant) {
        True -> Model(..model, comp_positioning_variant: variant)
        False -> model
      },
      effect.none(),
    )

    ConditionalCompsLoadedForScope(scope, res) ->
      case scope == model.query.scope {
        True -> update(model, ConditionalCompsLoaded(res))
        False -> #(model, effect.none())
      }

    ConditionalCompsLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        conditional_response: resp,
        conditional_loading: False,
        conditional_fetched_scope: Some(model.query.scope),
        error: None,
      ),
      effect.none(),
    )

    ConditionalCompsLoaded(Error(err)) -> #(
      Model(
        ..model,
        conditional_loading: False,
        error: Some(api.friendly_error(api.GeneralRequest, err)),
      ),
      effect.none(),
    )

    LeaderboardLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        leaderboard_response: resp,
        leaderboard_loading: False,
        leaderboard_fetched: True,
        leaderboard_error: None,
        error: error_without(model.error, model.leaderboard_error),
      ),
      effect.none(),
    )

    LeaderboardLoaded(Error(err)) -> {
      let msg = api.friendly_error(api.GeneralRequest, err)
      #(
        Model(
          ..model,
          leaderboard_loading: False,
          leaderboard_error: Some(msg),
          error: Some(msg),
        ),
        effect.none(),
      )
    }

    LeaderboardLoadedForRegion(req_region, res) ->
      case req_region == model.leaderboard_region {
        False -> #(model, effect.none())
        True -> update(model, LeaderboardLoaded(res))
      }

    NewsLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        news_response: resp,
        news_loading: False,
        news_fetched: True,
        news_fetch_error: None,
        error: error_without(model.error, model.news_fetch_error),
      ),
      effect.none(),
    )

    NewsLoaded(Error(err)) -> #(
      Model(
        ..model,
        news_loading: False,
        news_fetch_error: Some(api.friendly_error(api.GeneralRequest, err)),
        error: Some(api.friendly_error(api.GeneralRequest, err)),
      ),
      effect.none(),
    )

    AugmentTiersLoadedForQuery(query, res) ->
      case query == augment_tiers_key(model) {
        True -> update(model, AugmentTiersLoaded(res))
        False -> #(model, effect.none())
      }

    AugmentTiersLoaded(Ok(resp)) -> #(
      Model(
        ..model,
        augment_tiers: resp,
        augment_tiers_loading: False,
        augment_tiers_fetched_for: Some(augment_tiers_key(model)),
        augment_tiers_error: None,
      ),
      effect.none(),
    )

    AugmentTiersLoaded(Error(err)) -> #(
      Model(
        ..model,
        augment_tiers_loading: False,
        augment_tiers_error: Some(api.friendly_error(api.GeneralRequest, err)),
      ),
      effect.none(),
    )

    SelectAugmentsRarity(rarity) -> #(
      Model(..model, augment_tiers_rarity: rarity),
      effect.none(),
    )

    SelectAugmentsStage(stage) -> {
      let model =
        Model(
          ..model,
          augment_tiers_stage: stage,
          augment_tiers_loading: True,
          augment_tiers_error: None,
        )
      #(model, fetch_current_augment_tiers(model))
    }

    SelectAugmentsScope(scope) -> {
      let model =
        Model(
          ..model,
          augment_tiers_scope: scope,
          augment_tiers_loading: True,
          augment_tiers_error: None,
        )
      #(model, fetch_current_augment_tiers(model))
    }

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

    PlayerProfileLoaded(Error(err)) ->
      case model.player_lookup_enabled {
        False -> #(Model(..model, player_loading: False), effect.none())
        True -> #(
          Model(
            ..model,
            player_loading: False,
            player_profile: None,
            selected_match_review: None,
            error: Some(api.friendly_error(
              api.PlayerLookup(model.player_region),
              err,
            )),
          ),
          effect.none(),
        )
      }

    BookmarksLoaded(Ok(items)) -> {
      let optimistic =
        list.filter(model.bookmarks, fn(bookmark) {
          !list.any(items, fn(item) { item.id == bookmark.id })
        })
      Model(..model, bookmarks: list.append(optimistic, items))
      |> resume_interrupted_bookmark_deletes
    }

    BookmarksLoaded(Error(_)) -> #(
      Model(..model, action_notice: Some("Bookmarks could not be loaded.")),
      effect.none(),
    )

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

    CatalogLoaded(Error(_)) -> #(
      Model(
        ..model,
        action_notice: Some("Catalog metadata could not be loaded."),
      ),
      effect.none(),
    )

    AugmentStaged(Ok(_)) -> #(
      Model(..model, action_notice: None),
      effect.none(),
    )
    AugmentStaged(Error(_)) -> #(
      Model(..model, action_notice: Some("Could not log the augment pick.")),
      effect.none(),
    )

    BookmarkSaved(Ok(_)) -> #(
      Model(..model, action_notice: None),
      effect.none(),
    )
    BookmarkSaved(Error(_)) -> #(
      Model(..model, action_notice: Some("Could not save the bookmark.")),
      effect.none(),
    )

    BookmarkDeleted(id, result) ->
      case dict.get(model.bookmark_deletions, id), result {
        Ok(bookmarks.Deleting), Ok(_) -> #(
          Model(
            ..model,
            bookmarks: list.filter(model.bookmarks, fn(b) { b.id != id }),
          )
            |> set_bookmark_deletions(dict.delete(model.bookmark_deletions, id)),
          effect.none(),
        )
        Ok(bookmarks.Deleting), Error(_) -> #(
          set_bookmark_deletions(
            model,
            dict.insert(model.bookmark_deletions, id, bookmarks.DeleteFailed),
          ),
          effect.none(),
        )
        _, _ -> #(model, effect.none())
      }

    SelectGameMode(mode) -> {
      save_pref("hexglass_explorer_mode", domain.game_mode_to_string(mode))
      let #(next_model, request) =
        revalidate_explorer(
          Model(
            ..model,
            game_mode: mode,
            comps_visible_count: 25,
            comps_loading: True,
          ),
        )
      #(
        next_model,
        effect.batch([
          request,
          fetch_current_comps(next_model),
        ]),
      )
    }
  }
}

fn open_omnibox(model: Model, opener: Option(String)) -> #(Model, Effect(Msg)) {
  case model.omnibox_open {
    True -> #(model, effect.none())
    False -> {
      let fallback = case model.mode {
        CompactOverlayHud -> "hud-omnibox-btn"
        _ -> "open-omnibox-btn"
      }
      #(
        Model(
          ..model,
          omnibox_open: True,
          omnibox_return_focus: Some(omnibox_return_focus(
            option.unwrap(opener, fallback),
            opener == None,
          )),
          omnibox_query: "",
          omnibox_active_index: 0,
        ),
        focus_effect("omnibox-input"),
      )
    }
  }
}

fn preserve_explorer_row_focus() -> Effect(Msg) {
  let #(capture, restore) = explorer_row_focus()
  effect.batch([
    effect.from(fn(_) { capture() }),
    effect.before_paint(fn(_, _) { restore() }),
  ])
}

fn delayed(milliseconds: Int, msg: Msg) -> Effect(Msg) {
  effect.from(fn(dispatch) { delay(milliseconds, fn() { dispatch(msg) }) })
}

fn load_text_draft(
  key: String,
  fallback: #(String, String),
) -> #(String, String) {
  json.parse(load_pref(key, ""), drafts.text_decoder())
  |> result.unwrap(fallback)
}

fn save_text_draft(
  model: Model,
  key: String,
  first: String,
  second: String,
) -> Model {
  save_draft(key, drafts.encode_text(first, second))
  |> note_draft_saved(model, _)
}

/// A draft that cannot be written would leave an older copy to come back on
/// reload, so say so instead of failing silently.
fn note_draft_saved(model: Model, saved: Bool) -> Model {
  case saved, model.action_notice {
    False, _ -> Model(..model, action_notice: Some(draft_not_saved_notice_text))
    True, Some(notice) if notice == draft_not_saved_notice_text ->
      Model(..model, action_notice: None)
    True, _ -> model
  }
}

fn logger_draft(model: Model) -> drafts.LoggerDraft {
  drafts.LoggerDraft(
    model.logger_stage,
    model.logger_query,
    model.logger_unpicked,
  )
}

fn save_logger_draft(model: Model) -> Model {
  save_draft(drafts.logger_key, drafts.encode_logger(logger_draft(model)))
  |> note_draft_saved(
    Model(
      ..model,
      logger_has_draft: True,
      logger_draft_revision: model.logger_draft_revision + 1,
    ),
    _,
  )
}

fn send_bookmark_delete(model: Model, id: String) -> #(Model, Effect(Msg)) {
  #(
    set_bookmark_deletions(
      model,
      dict.insert(model.bookmark_deletions, id, bookmarks.Deleting),
    ),
    api.delete_bookmark(id, BookmarkDeleted(id, _)),
  )
}

const pending_bookmark_deletes_key = "hexglass_bookmark_deletes"

/// Stores every deletion the server has not confirmed yet, so closing the page
/// during the undo window (or mid-request) still deletes the bookmark on the
/// next start instead of losing the deletion.
fn set_bookmark_deletions(
  model: Model,
  deletions: Dict(String, bookmarks.Deletion),
) -> Model {
  dict.to_list(deletions)
  |> list.filter_map(fn(entry) {
    case entry {
      #(_, bookmarks.DeleteFailed) -> Error(Nil)
      #(id, _) -> Ok(id)
    }
  })
  |> list.sort(string.compare)
  |> string.join(" ")
  |> save_pref(pending_bookmark_deletes_key, _)
  Model(..model, bookmark_deletions: deletions)
}

fn load_pending_bookmark_deletes() -> Dict(String, bookmarks.Deletion) {
  load_pref(pending_bookmark_deletes_key, "")
  |> string.split(" ")
  |> list.filter(fn(id) { id != "" })
  |> list.map(fn(id) { #(id, bookmarks.Interrupted) })
  |> dict.from_list
}

/// Sends each restored deletion once the bookmark list is known; ids the server
/// no longer has were already deleted and are dropped.
fn resume_interrupted_bookmark_deletes(model: Model) -> #(Model, Effect(Msg)) {
  let interrupted =
    dict.to_list(model.bookmark_deletions)
    |> list.filter_map(fn(entry) {
      case entry {
        #(id, bookmarks.Interrupted) -> Ok(id)
        _ -> Error(Nil)
      }
    })
  let #(model, effects) =
    list.fold(interrupted, #(model, []), fn(acc, id) {
      let #(model, effects) = acc
      case list.any(model.bookmarks, fn(b) { b.id == id }) {
        True -> {
          let #(model, request) = send_bookmark_delete(model, id)
          #(model, [request, ..effects])
        }
        False -> #(
          set_bookmark_deletions(
            model,
            dict.delete(model.bookmark_deletions, id),
          ),
          effects,
        )
      }
    })
  #(model, effect.batch(effects))
}

/// The shared error once `source` has recovered: cleared only when it is
/// that source's own failure, so another source's error stays visible.
fn error_without(
  error: Option(String),
  source: Option(String),
) -> Option(String) {
  case source {
    Some(_) if error == source -> None
    _ -> error
  }
}

fn retry_home(model: Model) -> #(Model, Effect(Msg)) {
  let #(model, explorer) = case model.explorer_fetch_error, model.loading {
    Some(_), False -> revalidate_explorer(model)
    _, _ -> #(model, effect.none())
  }
  let #(model, comps) = case model.comps_fetch_error, model.comps_loading {
    Some(_), False ->
      // No request goes out while the live patch is still resolving, so
      // nothing would clear the loading flag; that load refetches comps.
      case model.patch_follows_live && model.live_status_pending {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, comps_loading: True),
          fetch_current_comps(model),
        )
      }
    _, _ -> #(model, effect.none())
  }
  let #(model, news) = case model.news_fetch_error, model.news_loading {
    Some(_), False -> #(
      Model(..model, news_loading: True),
      api.fetch_news(NewsLoaded),
    )
    _, _ -> #(model, effect.none())
  }
  let #(model, ladder) = case
    model.leaderboard_error,
    model.leaderboard_loading
  {
    Some(_), False -> #(
      Model(..model, leaderboard_loading: True),
      api.fetch_leaderboard(
        model.leaderboard_region,
        LeaderboardLoadedForRegion(model.leaderboard_region, _),
      ),
    )
    _, _ -> #(model, effect.none())
  }
  #(model, effect.batch([explorer, comps, news, ladder]))
}

fn run_explorer_query(model: Model) -> #(Model, Effect(Msg)) {
  let query = model.query
  let query =
    ExplorerQuery(..query, pivot: valid_pivot(query.pivot, query.filters))
  let undo = case model.hud_build_undo {
    Some(#(_, refined)) if refined == query.filters -> model.hud_build_undo
    _ -> None
  }
  let model = Model(..model, query:, hud_build_undo: undo)
  save_route(model.mode)
  save_explorer_query(model)
  revalidate_explorer(model)
}

fn revalidate_explorer(model: Model) -> #(Model, Effect(Msg)) {
  let model = case dict.get(model.explorer_cache, explorer_cache_key(model)) {
    Ok(response) -> apply_explorer_response(model, response)
    Error(Nil) -> model
  }
  let model =
    Model(
      ..model,
      explorer_request_seq: model.explorer_request_seq + 1,
      loading: True,
      explorer_waiting_long: False,
      error: None,
    )
  #(model, fetch_current_explorer(model))
}

fn apply_explorer_response(
  model: Model,
  response: domain.ExplorerResponse,
) -> Model {
  Model(
    ..model,
    loaded_pivot: model.query.pivot,
    loaded_explorer_query: Some(#(model.query, model.game_mode)),
    response:,
    explorer_has_response: True,
  )
}

fn explorer_cache_key(model: Model) -> String {
  json.to_string(codec.encode_explorer_query(model.query))
  <> ":"
  <> domain.game_mode_to_string(model.game_mode)
}

fn close_hud_drawer(model: Model) -> #(Model, Effect(Msg)) {
  let restored = model.hud_restore_drawer_click_through
  #(
    Model(..model, hud_explorer_open: False, click_through: restored),
    effect.batch([
      set_click_through_effect(restored),
      focus_effect("hud-explorer-toggle"),
    ]),
  )
}

fn hud_response_is_current(model: Model) -> Bool {
  model.loaded_explorer_query == Some(#(model.query, model.game_mode))
}

fn hud_carry_filters(
  filters: List(ExplorerFilter),
  unit_id: String,
) -> List(ExplorerFilter) {
  let selected = string.lowercase(unit_id)
  let old_holders =
    list.filter_map(filters, fn(filter) {
      case filter {
        HasUnit(id, ..) if id != "" -> Ok(string.lowercase(id))
        _ -> Error(Nil)
      }
    })
  let replaced = fn(holder) {
    let id = string.lowercase(holder)
    id != selected && list.contains(old_holders, id)
  }
  let remaining =
    list.filter(filters, fn(filter) {
      case filter {
        HasUnit(..) -> False
        HasItem(_, Some(holder)) | domain.CleanSample(Some(holder)) ->
          !replaced(holder)
        _ -> True
      }
    })
  list.append(remaining, [
    HasUnit(unit_id, IntBounds(None, None), IntBounds(None, None), [], []),
  ])
}

fn pivot_for_unit_jump(
  current: PivotDimension,
  default: PivotDimension,
) -> PivotDimension {
  case current {
    ByCarryTrio(_) -> current
    _ -> default
  }
}

fn valid_pivot(
  pivot: PivotDimension,
  filters: List(ExplorerFilter),
) -> PivotDimension {
  case pivot {
    ByCarryTrio(_) -> builds_pivot(filters)
    ByHolder(_) -> holders_pivot(filters)
    _ -> pivot
  }
}

fn builds_pivot(filters: List(ExplorerFilter)) -> PivotDimension {
  case explorer_query.single_unit_filter_id(filters) {
    Some(unit_id) -> ByCarryTrio(unit_id)
    None -> ByItem
  }
}

fn holders_pivot(filters: List(ExplorerFilter)) -> PivotDimension {
  explorer_query.single_board_item_filter_id(filters)
  |> option.map(ByHolder)
  |> option.unwrap(ByUnit)
}

fn run_drill_down_query(model: Model) -> #(Model, Effect(Msg)) {
  case model.loaded_pivot {
    ByHolder(_) -> update(model, SelectPivot(ByItem))
    _ -> run_explorer_query(model)
  }
}

fn run_patch_query(model: Model) -> #(Model, Effect(Msg)) {
  let #(model, explorer) =
    run_explorer_query(
      Model(..model, comps_loading: True, comps_visible_count: 25),
    )
  let #(model, augments) = case model.mode {
    AugmentsView -> {
      let model = Model(..model, augment_tiers_loading: True)
      #(model, fetch_current_augment_tiers(model))
    }
    _ -> #(model, effect.none())
  }
  #(model, effect.batch([explorer, fetch_current_comps(model), augments]))
}

fn fetch_current_explorer(model: Model) -> Effect(Msg) {
  case model.patch_follows_live && model.live_status_pending {
    True -> effect.none()
    False ->
      effect.batch([
        api.fetch_explorer(model.query, model.game_mode, ExplorerLoadedWithSeq(
          model.explorer_request_seq,
          _,
        )),
        delayed(4000, model.ExplorerStillWorking(model.explorer_request_seq)),
      ])
  }
}

fn fetch_current_player(model: Model) -> Effect(Msg) {
  case model.player_lookup_enabled {
    False -> effect.none()
    True ->
      api.fetch_player_profile(
        model.player_riot_id,
        model.player_region,
        PlayerProfileLoaded,
      )
  }
}

fn fetch_current_conditionals(model: Model) -> Effect(Msg) {
  let scope = model.query.scope
  api.fetch_conditional_comps(scope, ConditionalCompsLoadedForScope(scope, _))
}

fn augment_tiers_key(
  model: Model,
) -> #(domain.DataScope, Option(String), String) {
  #(model.augment_tiers_scope, model.selected_patch, model.augment_tiers_stage)
}

fn fetch_current_augment_tiers(model: Model) -> Effect(Msg) {
  let #(scope, patch, stage) as query = augment_tiers_key(model)
  api.fetch_augment_tiers(scope, patch, stage, AugmentTiersLoadedForQuery(
    query,
    _,
  ))
}

fn fetch_current_comps(model: Model) -> Effect(Msg) {
  case model.patch_follows_live && model.live_status_pending {
    True -> effect.none()
    False ->
      api.fetch_comps(
        model.query.scope,
        model.query.rank_floor,
        model.selected_patch,
        model.game_mode,
        CompsPatchReturned(model.selected_patch, _),
      )
  }
}

fn filters_for_drill_down(
  query: ExplorerQuery,
  pivot: PivotDimension,
  entity_id: String,
) -> List(ExplorerFilter) {
  let append = fn(filter) { list.append(query.filters, [filter]) }
  case pivot {
    ByUnit ->
      append(
        HasUnit(entity_id, IntBounds(None, None), IntBounds(None, None), [], []),
      )
    ByHolder(item) -> {
      let unit_present =
        list.any(query.filters, fn(filter) {
          case filter {
            HasUnit(id, ..) ->
              string.lowercase(id) == string.lowercase(entity_id)
            _ -> False
          }
        })
      let filters = case unit_present {
        True -> query.filters
        False ->
          append(
            HasUnit(
              entity_id,
              IntBounds(None, None),
              IntBounds(None, None),
              [],
              [],
            ),
          )
      }
      let item_filter = HasItem(item, Some(entity_id))
      case list.contains(filters, item_filter) {
        True -> filters
        False -> list.append(filters, [item_filter])
      }
    }
    ByItem ->
      case explorer_query.single_unit_filter_id(query.filters) {
        None -> append(HasItem(entity_id, None))
        Some(holder) -> {
          let filter = HasItem(entity_id, Some(holder))
          case list.contains(query.filters, filter) {
            True -> query.filters
            False -> append(filter)
          }
        }
      }
    ByTrait ->
      append(case string.split(entity_id, ":") {
        [trait_id, tier_str] ->
          case int.parse(tier_str) {
            Ok(tier) -> HasTrait(trait_id, tier, None)
            Error(_) -> HasTrait(trait_id, 1, None)
          }
        _ -> HasTrait(entity_id, 1, None)
      })
    ByAugment -> append(HasAugment(entity_id, None))
    ByCarryTrio(holder) ->
      list.map(query.filters, fn(filter) {
        case filter {
          HasUnit(unit_id, stars, item_count, required, excluded)
            if unit_id == holder
          ->
            HasUnit(
              unit_id,
              stars,
              IntBounds(
                Some(int.max(3, option.unwrap(item_count.min, 3))),
                Some(int.min(3, option.unwrap(item_count.max, 3))),
              ),
              merge_required_items(required, string.split(entity_id, "+")),
              excluded,
            )
          _ -> filter
        }
      })
  }
}

fn merge_required_items(
  required: List(String),
  build: List(String),
) -> List(String) {
  list.fold(list.unique(build), required, fn(items, item) {
    let count = fn(ids) { list.count(ids, fn(id) { id == item }) }
    list.append(
      items,
      list.repeat(item, int.max(0, count(build) - count(items))),
    )
  })
}

pub fn view(model: Model) -> Element(Msg) {
  let error_controls = panel_error_controls(model)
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
    TrustView -> trust.view()
    HomeView ->
      home.view(home.HomeConfig(
        active_patch: model.active_patch,
        demo_data: model.demo_data,
        loading: model.loading,
        explorer_error: model.explorer_fetch_error,
        comps_loading: model.comps_loading,
        comps_error: model.comps_fetch_error,
        news_loading: model.news_loading,
        news_error: model.news_fetch_error,
        leaderboard_loading: model.leaderboard_loading
          && !model.leaderboard_fetched,
        leaderboard_error: model.leaderboard_error,
        error_controls:,
        catalog: model.catalog,
        failed_art: model.home_trend_failed_art,
        loaded_pivot: model.loaded_pivot,
        response: model.response,
        comps_response: model.comps_response,
        leaderboard_response: model.leaderboard_response,
        news_response: model.news_response,
        on_retry: model.RetryHome,
        on_art_error: model.HomeTrendArtFailed,
        on_open_comps: SelectViewMode(MetaComps),
        on_open_explorer: SelectViewMode(ExplorerWorkspace),
        on_open_profile: SelectViewMode(PlayerProfile),
        on_open_fundamentals: SelectViewMode(Fundamentals),
        on_open_ladder: SelectViewMode(Leaderboard),
        on_open_news: SelectViewMode(NewsFeed),
        on_open_omnibox: model.OpenOmniboxFrom("home-search-trigger"),
        on_open_comp_guide: OpenCompGuide,
        on_explore_trend: HomeExploreTrend,
        on_open_player: OpenLeaderboardPlayer,
      ))
    AugmentsView ->
      augment_tiers.view(augment_tiers.TiersConfig(
        response: model.augment_tiers,
        loading: model.augment_tiers_loading,
        has_prior_response: model.augment_tiers_fetched_for
          == Some(augment_tiers_key(model)),
        error: model.augment_tiers_error,
        error_controls:,
        rarity_segment: model.augment_tiers_rarity,
        stage_filter: model.augment_tiers_stage,
        scope: model.augment_tiers_scope,
        on_select_rarity: SelectAugmentsRarity,
        on_select_stage: SelectAugmentsStage,
        on_select_scope: SelectAugmentsScope,
        on_open_in_explorer: OpenAugmentInExplorer,
      ))
    BrowseComps -> comp_browse_view.view(browse_config(model))
    MyComps ->
      comp_editor_view.view(comp_editor_view.Config(
        state: model.editor,
        units: model.catalog.units,
        items: model.catalog.items,
        traits: model.catalog.traits,
        account: model.account,
        wrap: CompEditorMsg,
        on_open_profile: SelectViewMode(PlayerProfile),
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
            share_url: page_base_url()
              <> comp_hash(comp.comp_id, model.query.scope),
            last_copied: model.last_copied,
            on_copy: CopyText,
            on_save_as_mine: SaveMetaCompAsMine,
          ))
        None ->
          comps.view(comps.CompsConfig(
            featured: comp_browse_view.featured(
              browse_config(model),
              SelectViewMode(BrowseComps),
            ),
            scope: model.query.scope,
            response: model.comps_response,
            tier_filter: model.comps_tier_filter,
            x_tier_only: model.comps_x_tier,
            force_list_only: model.comps_force_list,
            visible_count: model.comps_visible_count,
            expanded_comp_id: model.expanded_comp_id,
            loading: model.comps_loading,
            response_revision: model.comps_response_revision,
            error: model.error,
            error_controls:,
            notice: model.comps_notice,
            selected_patch: model.selected_patch,
            active_patch: model.active_patch,
            game_mode: model.game_mode,
            on_select_mode: SelectGameMode,
            on_select_patch: SelectPatch,
            on_select_scope: SelectScope,
            on_select_tier: SelectCompsTierFilter,
            on_select_x_tier: SelectCompsXTier,
            on_toggle_force_list: ToggleCompsForceList,
            on_load_more: LoadMoreComps,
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
        has_prior_response: model.conditional_fetched_scope
          == Some(model.query.scope),
        error: model.error,
        error_controls:,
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
        on_save_board: SaveCollabBoard,
        share_url: page_base_url() <> collab_hash(model),
        last_copied: model.last_copied,
        on_copy: CopyText,
        notice: model.collab_notice,
      ))
    Leaderboard ->
      leaderboard.view(leaderboard.LeaderboardConfig(
        region: model.leaderboard_region,
        search_query: model.leaderboard_search,
        sort_by: model.leaderboard_sort,
        queue: model.leaderboard_queue,
        visible_count: model.leaderboard_visible_count,
        loading: model.leaderboard_loading,
        has_prior_response: model.leaderboard_fetched,
        has_error: option.is_some(model.leaderboard_error),
        response: model.leaderboard_response,
        on_select_region: SelectLeaderboardRegion,
        on_search_input: LeaderboardSearchChanged,
        on_load_more: LoadMoreLeaderboard,
        on_open_player: OpenLeaderboardPlayer,
      ))
    NewsFeed ->
      news_feed.view(
        model.news_response,
        model.news_loading,
        model.news_fetched,
      )
    Fundamentals ->
      fundamentals.view(fundamentals.FundConfig(
        active_patch: model.active_patch,
        active_section: model.fundamentals_section,
        view_mode: model.fundamentals_mode,
        search_query: model.fundamentals_query,
        on_select_section: SelectFundamentalsSection,
        on_select_mode: SelectFundamentalsMode,
        on_search_input: FundamentalsQueryChanged,
        on_back_home: SelectViewMode(HomeView),
        on_open_comps: SelectViewMode(MetaComps),
        on_open_collab: SelectViewMode(CollabBuilder),
        on_open_augments: SelectViewMode(AugmentsView),
        on_open_off_meta: SelectViewMode(ConditionalComps),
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
          element.fragment([
            player_profile.view(player_profile.ProfileConfig(
              riot_id_input: model.player_riot_id,
              region: model.player_region,
              profile: model.player_profile,
              loading: model.player_loading,
              error: case model.error == model.dismissed_error {
                True -> None
                False -> model.error
              },
              on_riot_id_input: PlayerRiotIdChanged,
              on_select_region: PlayerRegionSelected,
              on_connect: ConnectPlayer,
              local_profile: model.local_profile_name,
              on_set_local: SetLocalProfile,
              on_explore_unit: OmniboxJumpUnit,
              on_review_match: OpenMatchReview,
              on_open_manual_section: OpenFundamentalsSection,
              queue: model.profile_queue,
              on_select_queue: SelectProfileQueue,
              identity: model.identity,
              identity_notice: model.identity_notice,
              lcu_offer: model.lcu_offer,
              on_accept_lcu: AcceptLcuOffer,
              on_dismiss_lcu: DismissLcuOffer,
            )),
            account_card.view(account_card.AccountConfig(
              account: model.account,
              step: model.account_step,
              email_input: model.account_email,
              code_input: model.account_code,
              handle_input: model.account_handle,
              name_input: model.account_name,
              editing: model.account_editing,
              busy: model.account_busy,
              notice: model.account_notice,
              on_email_input: AccountEmailChanged,
              on_code_input: AccountCodeChanged,
              on_handle_input: AccountHandleChanged,
              on_name_input: AccountNameChanged,
              on_send_code: AccountSendCode,
              on_verify_code: AccountVerifyCode,
              on_use_other_email: AccountUseOtherEmail,
              on_discord: AccountDiscord,
              on_check_signed_in: AccountCheckSignedIn,
              on_edit: AccountEdit,
              on_save_profile: AccountSaveProfile,
              on_sign_out: AccountSignOut,
            )),
          ])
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
        has_prior_response: model.explorer_has_response,
        response_revision: model.explorer_response_revision,
        error: model.error,
        error_controls:,
        waiting_long: model.explorer_waiting_long,
        dsl_error: model.explorer_dsl_error,
        share_error: model.explorer_share_error,
        on_retry: RetryExplorer,
        on_command_input: CommandInputChanged,
        on_command_keydown: CommandKeyDown,
        on_submit_filters: SubmitCommandFilters,
        on_remove_filter: RemoveFilter,
        on_clear_filters: ClearAllFilters,
        on_toggle_picker: ToggleFilterPicker,
        on_select_picker_category: SelectPickerCategory,
        on_picker_query_input: PickerQueryChanged,
        on_add_guided_filter: AddGuidedFilter,
        on_add_guided_holder_family: AddGuidedHolderFamily,
        on_toggle_clean_sample: ToggleCleanSample,
        on_select_scope: SelectScope,
        on_select_pivot: SelectPivot,
        sub_filter: model.explorer_sub_filter,
        on_select_sub_filter: SelectExplorerSubFilter,
        region: model.explorer_region,
        on_select_region: SelectExplorerRegion,
        show_trends: model.explorer_show_trends,
        filters_more_open: model.filters_more_open,
        on_toggle_more_filters: model.ToggleExplorerMoreFilters,
        on_toggle_trends: ToggleExplorerTrends,
        sidebar_open: model.explorer_sidebar_open,
        on_toggle_sidebar: ToggleExplorerSidebar,
        share_code_input: model.explorer_share_input,
        share_url: page_base_url() <> explorer_hash(model),
        last_copied: model.last_copied,
        on_copy: CopyText,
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
        bookmark_deletions: model.bookmark_deletions,
        on_undo_delete_bookmark: model.UndoBookmarkDelete,
      ))
    CompactOverlayHud ->
      hud_strip.view(hud_strip.HudConfig(
        click_through: model.click_through,
        opacity: model.hud_opacity,
        modules: model.hud_modules,
        active_comp: active_hud_comp(model),
        explorer_drawer_open: model.hud_explorer_open,
        chrome_open: model.hud_chrome_open,
        is_mac: is_mac_platform(),
        is_tauri: is_tauri_shell(),
        ocr_opt_in: model.ocr_opt_in,
        command_input: model.command_input,
        command_error: model.explorer_dsl_error,
        catalog: model.catalog,
        carry_search: model.hud_carry_search,
        carry_index: model.hud_carry_index,
        query: model.query,
        response: model.response,
        response_is_current: hud_response_is_current(model),
        loading: model.loading,
        error: model.error,
        error_controls:,
        session_picks: model.session_picks,
        bookmarks: model.bookmarks,
        recipe_query: model.hud_recipe_query,
        on_select_opacity: SelectHudOpacity,
        on_toggle_module: ToggleHudModule,
        on_toggle_chrome: ToggleHudChrome,
        on_toggle_explorer_drawer: ToggleHudExplorerDrawer,
        on_toggle_ocr: ToggleOcrOptIn,
        on_open_augment_popup: OpenAugmentPopup([]),
        on_open_omnibox: model.OpenOmniboxFrom("hud-omnibox-btn"),
        on_command_input: CommandInputChanged,
        on_submit_filters: SubmitCommandFilters,
        on_clear_filters: ClearAllFilters,
        on_remove_filter: RemoveFilter,
        on_toggle_clean_sample: ToggleCleanSample,
        on_select_pivot: HudSelectPivot,
        on_drill_down: HudDrillDown,
        on_focus_result: HudFocusResult,
        on_carry_search: HudCarrySearchChanged,
        on_highlight_carry: HudHighlightCarry,
        on_select_carry: HudSelectCarry,
        on_backspace: HudBackspace,
        on_retry: RetryExplorer,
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
        on_remove_unpicked: model.LoggerRemoveUnpicked,
        on_close: CloseAugmentLogger,
      ))
    False -> element.none()
  }

  let omni_modal = case model.omnibox_open {
    True ->
      omnibox.view(omnibox.OmniboxConfig(
        query: model.omnibox_query,
        comps: model.comps_response.comps,
        units: model.catalog.units,
        players: model.leaderboard_response.entries,
        active_index: model.omnibox_active_index,
        on_move: model.OmniboxMove,
        on_tab: model.OmniboxTab,
        on_query_input: OmniboxQueryChanged,
        on_close: CloseOmnibox,
        on_jump_comp: OpenCompGuide,
        on_jump_unit: OmniboxJumpUnit,
        on_jump_player: OpenLeaderboardPlayer,
        on_jump_manual: OpenFundamentalsSection,
      ))
    False -> element.none()
  }

  let aug_popup_modal = case model.augment_popup_open {
    True ->
      augment_popup.view(augment_popup.PopupConfig(
        stage: model.augment_popup_stage,
        offered_ids: model.augment_popup_offers,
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
        on_open_home: SelectViewMode(HomeView),
        on_open_augments: SelectViewMode(AugmentsView),
        on_open_comps: SelectViewMode(MetaComps),
        on_open_off_meta: SelectViewMode(ConditionalComps),
        on_open_collab: SelectViewMode(CollabBuilder),
        on_open_ladder: SelectViewMode(Leaderboard),
        on_open_profile: SelectViewMode(PlayerProfile),
        on_open_study: SelectViewMode(StudyGroup),
        on_open_news: SelectViewMode(NewsFeed),
        on_open_fundamentals: SelectViewMode(Fundamentals),
        on_open_explorer: SelectViewMode(ExplorerWorkspace),
        on_open_trust: SelectViewMode(TrustView),
      ))
  }

  html.div(
    [
      attribute.class(shell_class),
      attribute.attribute("data-theme", theme_attr(model.theme)),
    ],
    [
      view_topbar(model),
      keyed.element("main", [attribute.class("hg-shell-body")], [
        // One h1 names the active route for screen readers and the document
        // outline; visually hidden so the design stays untouched.
        #(
          "heading",
          html.h1([attribute.class("hg-sr-only")], [
            html.text(route_heading(model.mode)),
          ]),
        ),
        #("subnav", view_hub_subnav(model)),
        #("error", view_panel_error(model)),
        #("notice", view_action_notice(model)),
        #(
          route_to_slug(model.mode),
          html.div(
            [
              attribute.class("hg-view-frame"),
            ],
            [body],
          ),
        ),
      ]),
      footer_el,
      modal,
      omni_modal,
      aug_popup_modal,
    ],
  )
}

/// Screen-reader page heading: names the active route for the document
/// outline (WCAG 2.4.1) without adding visible chrome.
fn route_heading(mode: ViewMode) -> String {
  case mode {
    HomeView -> "Home"
    AugmentsView -> "Augment tier list"
    MetaComps -> "Meta comps"
    MyComps -> "My comps"
    BrowseComps -> "Browse comps"
    ConditionalComps -> "Off-meta comps"
    CollabBuilder -> "Collab board builder"
    Leaderboard -> "Ladder"
    PlayerProfile -> "Player profile"
    StudyGroup -> "Study group hub"
    NewsFeed -> "TFT news"
    Fundamentals -> "Fundamentals"
    ExplorerWorkspace -> "Explorer"
    TrustView -> "Trust and methodology"
    CompactOverlayHud -> "HUD"
  }
}

/// Pre-launch audit: one-shot, route-wide feedback for actions that have no
/// view-local error surface (bookmark saves/deletes, augment logging,
/// catalog/bookmark loads). Announced politely, cleared on navigation.
fn view_action_notice(model: Model) -> Element(Msg) {
  case model.action_notice {
    Some(notice) ->
      html.div(
        [
          attribute.class("hg-cond-note"),
          attribute.attribute("role", "status"),
          attribute.attribute("aria-live", "polite"),
          attribute.attribute("data-test-id", "action-notice"),
        ],
        [html.text(notice)],
      )
    None -> element.none()
  }
}

/// T-108: views that do not render `model.error` themselves get one error
/// strip with RETRY (which re-runs that view's fetch).
fn view_panel_error(model: Model) -> Element(Msg) {
  let controls = panel_error_controls(model)
  case model.mode, model.error {
    // Home panels show their own fetch failures; any other failure (player
    // lookup, comp guide) has no panel, so it shows here.
    HomeView, Some(message) ->
      case
        list.contains(
          [
            model.explorer_fetch_error,
            model.comps_fetch_error,
            model.news_fetch_error,
            model.leaderboard_error,
          ],
          Some(message),
        )
      {
        True -> element.none()
        False ->
          primitives.error_strip(message, SelectViewMode(HomeView), controls)
      }
    Leaderboard, Some(message)
    | NewsFeed, Some(message)
    | PlayerProfile, Some(message)
    -> primitives.error_strip(message, SelectViewMode(model.mode), controls)
    // T-145: a failed comp guide fetch retries the guide itself.
    MetaComps, Some(message) ->
      case model.selected_comp {
        Some(comp) ->
          primitives.error_strip(
            "Comp guide failed to load: " <> message,
            OpenCompGuide(comp),
            controls,
          )
        None -> element.none()
      }
    _, _ -> element.none()
  }
}

fn panel_error_controls(model: Model) -> primitives.ErrorControls(Msg) {
  primitives.ErrorControls(model.dismissed_error, model.DismissError)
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

fn parse_hud_opacity(raw: String) -> HudOpacity {
  case string.trim(raw) {
    "85" -> Opacity85
    "70" -> Opacity70
    _ -> Opacity100
  }
}

fn encode_hud_opacity(op: HudOpacity) -> String {
  case op {
    Opacity100 -> "100"
    Opacity85 -> "85"
    Opacity70 -> "70"
  }
}

pub fn route_to_slug(mode: ViewMode) -> String {
  case mode {
    HomeView -> "home"
    AugmentsView -> "augments"
    MetaComps -> "comps"
    MyComps -> "my-comps"
    BrowseComps -> "browse"
    ConditionalComps -> "off-meta"
    CollabBuilder -> "collab"
    Leaderboard -> "ladder"
    PlayerProfile -> "profile"
    StudyGroup -> "study"
    NewsFeed -> "news"
    Fundamentals -> "fundamentals"
    ExplorerWorkspace -> "explorer"
    TrustView -> "trust"
    CompactOverlayHud -> "hud"
  }
}

pub fn parse_route(raw: String) -> ViewMode {
  case string.lowercase(string.trim(raw)) {
    "augments" -> AugmentsView
    "comps" -> MetaComps
    "my-comps" -> MyComps
    "browse" -> BrowseComps
    "off-meta" -> ConditionalComps
    "collab" -> CollabBuilder
    "ladder" -> Leaderboard
    "profile" -> PlayerProfile
    "study" -> StudyGroup
    "news" -> NewsFeed
    "fundamentals" -> Fundamentals
    "explorer" -> ExplorerWorkspace
    "trust" -> TrustView
    "hud" -> CompactOverlayHud
    _ -> HomeView
  }
}

fn save_route(mode: ViewMode) -> Nil {
  save_pref("hexglass_route", route_to_slug(mode))
  sync_route_hash(route_to_slug(mode))
}

fn sync_fundamentals_hash(sec: Option(String)) -> Nil {
  case sec {
    Some(idx) -> sync_route_hash("fundamentals/" <> idx)
    None -> sync_route_hash("fundamentals")
  }
}

fn hash_segments(raw: String) -> List(String) {
  let path = case string.split_once(raw, "?") {
    Ok(#(p, _)) -> p
    Error(_) -> raw
  }
  path
  |> string.trim
  |> string.replace(each: "#", with: "")
  |> string.split("/")
  |> list.filter(fn(s) { string.trim(s) != "" })
}

/// Audit polish item 3: parse a raw `window.location.hash` (e.g. `#/comps` or
/// `#/fundamentals/04`) into a view mode so browser Back/Forward and deep
/// links navigate accurately.
pub fn parse_hash(raw: String) -> ViewMode {
  case hash_segments(raw) {
    [first, ..] -> parse_route(first)
    [] -> HomeView
  }
}

/// Extract an optional section index from a `#/fundamentals/<idx>` hash.
pub fn parse_hash_section(raw: String) -> Option(String) {
  case hash_segments(raw) {
    ["fundamentals", sec, ..] -> Some(string.trim(sec))
    _ -> None
  }
}

/// One-shot status copy shown when a hash route matches no known view and
/// the app falls back to Home.
pub const unknown_route_notice_text = "Unknown route — opened Home"

pub const draft_not_saved_notice_text = "This draft is too long to keep after a reload. Shorten it to save it locally."

/// True when `raw` names a view Hexglass ships: an empty hash, or a first
/// segment that round-trips through the slug table. Unknown slugs (`#/nope`)
/// fall back to Home in `parse_hash`/`parse_route` without being "known".
pub fn known_hash_route(raw: String) -> Bool {
  case hash_segments(raw) {
    [] -> True
    [first, ..] -> {
      let slug = string.lowercase(string.trim(first))
      route_to_slug(parse_route(slug)) == slug
    }
  }
}

/// Unknown hash routes otherwise open Home silently; surface the standard
/// one-shot action notice so the fallback is visible. The next navigation
/// (`SelectViewMode`) clears it.
fn unknown_route_notice(model: Model, raw: String) -> Model {
  case known_hash_route(raw) {
    True -> model
    False -> Model(..model, action_notice: Some(unknown_route_notice_text))
  }
}

fn load_saved_explorer_query(
  saved_scope: String,
  patch: Option(String),
) -> ExplorerQuery {
  let scope = case string.lowercase(saved_scope) {
    "local_personal" -> LocalPersonal
    "group_synced" -> domain.GroupSynced
    _ -> domain.PublicRiotApi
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
  let min_sample = case int.parse(load_pref("hexglass_explorer_min", "20")) {
    Ok(n) if n == 1 || n == 5 || n == 20 || n == 50 -> n
    _ -> 20
  }
  let filters = case string.trim(load_pref("hexglass_explorer_filters", "")) {
    "" -> []
    raw -> query_parser.parse_tokens(raw)
  }
  let pivot = case
    string.lowercase(load_pref("hexglass_explorer_pivot", "unit"))
  {
    "augment" -> ByAugment
    "item" -> ByItem
    "trait" -> ByTrait
    "builds" -> builds_pivot(filters)
    "holders" -> holders_pivot(filters)
    _ -> ByUnit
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

fn save_explorer_query(model: Model) -> Nil {
  let q = model.query
  save_pref("hexglass_explorer_scope", domain.scope_to_string(q.scope))
  let pivot_str = case q.pivot {
    ByUnit -> "unit"
    ByItem -> "item"
    ByTrait -> "trait"
    ByAugment -> "augment"
    ByCarryTrio(_) -> "builds"
    ByHolder(_) -> "holders"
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
  let patch = case model.patch_follows_live {
    True -> "live"
    False -> option.unwrap(q.patch, "all")
  }
  save_pref("hexglass_explorer_patch", patch)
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
    "OC1" | "OCE" -> "OC1"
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

fn nav_tab(glyph: Glyph, label: String, active: Bool, msg: Msg) -> Element(Msg) {
  let cls = case active {
    True -> "hg-tab hg-tab--glyph hg-tab--active"
    False -> "hg-tab hg-tab--glyph"
  }
  let base_attrs = [
    attribute.class(cls),
    attribute.attribute("data-test-id", "nav-" <> string.lowercase(label)),
    event.on_click(msg),
  ]
  let attrs = case active {
    True -> [attribute.attribute("aria-current", "page"), ..base_attrs]
    False -> base_attrs
  }
  html.button(attrs, [glyphs.icon(glyph), html.text(label)])
}

fn primary_routes() -> List(#(Glyph, String, ViewMode)) {
  [
    #(GlyphHome, "HOME", HomeView),
    #(GlyphComps, "COMPS", MetaComps),
    #(GlyphExplorer, "EXPLORER", ExplorerWorkspace),
    #(GlyphLadder, "LADDER", Leaderboard),
    #(GlyphProfile, "PROFILE", PlayerProfile),
    #(GlyphNews, "NEWS", NewsFeed),
  ]
}

fn shortcut_available(model: Model) -> Bool {
  model.mode != CompactOverlayHud
  && !model.omnibox_open
  && !model.augment_popup_open
  && !model.logger_open
}

/// T-147: secondary routes that have no primary topbar tab. Every route is
/// then reachable from the topbar (the footer links them too).
fn view_nav_more(model: Model) -> Element(Msg) {
  let items = [
    #(GlyphItems, "AUGMENTS", "augments", AugmentsView),
    #(GlyphOffMeta, "OFF-META", "off-meta", ConditionalComps),
    #(GlyphCollab, "COLLAB", "collab", CollabBuilder),
    #(GlyphStudy, "STUDY", "study", StudyGroup),
    #(GlyphFundamentals, "FIELD MANUAL", "field-manual", Fundamentals),
    #(GlyphHud, "TRUST", "trust", TrustView),
  ]
  let here = list.any(items, fn(i) { i.3 == model.mode })
  let cls = case here || model.nav_more_open {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.span([attribute.class("hg-nav-more")], [
    html.button(
      [
        attribute.type_("button"),
        attribute.class(cls),
        attribute.attribute("data-test-id", "nav-more"),
        attribute.attribute("aria-haspopup", "menu"),
        attribute.attribute("aria-expanded", case model.nav_more_open {
          True -> "true"
          False -> "false"
        }),
        event.on_click(ToggleNavMore),
      ],
      [html.text("MORE ▾")],
    ),
    case model.nav_more_open {
      False -> element.none()
      True ->
        html.div(
          [
            attribute.class("hg-nav-more-menu"),
            attribute.attribute("role", "menu"),
          ],
          list.map(items, fn(i) {
            let #(glyph, label, slug, mode) = i
            let active = mode == model.mode
            html.button(
              [
                attribute.type_("button"),
                attribute.class(case active {
                  True -> "hg-tab hg-tab--glyph hg-tab--active"
                  False -> "hg-tab hg-tab--glyph"
                }),
                attribute.attribute("role", "menuitem"),
                attribute.attribute("data-test-id", "nav-" <> slug),
                attribute.attribute("aria-current", case active {
                  True -> "page"
                  False -> "false"
                }),
                event.on_click(SelectViewMode(mode)),
              ],
              [glyphs.icon(glyph), html.text(label)],
            )
          }),
        )
    },
  ])
}

fn theme_toggle_btn(theme: Theme) -> Element(Msg) {
  html.button(
    [
      attribute.class("hg-tab hg-tab--glyph"),
      attribute.attribute("data-test-id", "theme-toggle-btn"),
      // The visible label is just the palette name; the accessible name must
      // also say what the control does and which theme is current (audit R4-5).
      attribute.attribute(
        "aria-label",
        "Change color theme (current: " <> theme_label(theme) <> ")",
      ),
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
  let base_attrs = [
    attribute.class(cls),
    attribute.attribute("data-test-id", test_id),
    event.on_click(msg),
  ]
  let attrs = case active {
    True -> [attribute.attribute("aria-current", "page"), ..base_attrs]
    False -> base_attrs
  }
  html.button(attrs, [glyphs.icon(glyph), html.text(label)])
}

fn view_hub_subnav(model: Model) -> Element(Msg) {
  case model.mode {
    MetaComps
    | MyComps
    | BrowseComps
    | ConditionalComps
    | CollabBuilder
    | AugmentsView ->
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
              GlyphSearch,
              "BROWSE",
              "nav-browse",
              model.mode == BrowseComps,
              SelectViewMode(BrowseComps),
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
            subnav_tab(
              GlyphComps,
              "MY COMPS",
              "nav-my-comps",
              model.mode == MyComps,
              SelectViewMode(MyComps),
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
        MyComps -> "HEXGLASS // MY COMPS"
        BrowseComps -> "HEXGLASS // BROWSE COMPS"
        ConditionalComps -> "HEXGLASS // OFF-META"
        CollabBuilder -> "HEXGLASS // COLLAB"
        Leaderboard -> "HEXGLASS // LADDER"
        PlayerProfile -> "HEXGLASS // PROFILE"
        StudyGroup -> "HEXGLASS // STUDY"
        NewsFeed -> "HEXGLASS // NEWS"
        Fundamentals -> "HEXGLASS // FIELD MANUAL"
        TrustView -> "HEXGLASS // TRUST"
        ExplorerWorkspace -> "HEXGLASS // EXPLORER"
        CompactOverlayHud -> "HEXGLASS // HUD"
      }
      let comps_hub_active = case model.mode {
        MetaComps
        | MyComps
        | BrowseComps
        | ConditionalComps
        | CollabBuilder
        | AugmentsView -> True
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
          element.fragment(
            list.flat_map(primary_routes(), fn(entry) {
              let #(glyph, label, route) = entry
              let active = case route {
                MetaComps -> comps_hub_active
                PlayerProfile -> profile_hub_active
                _ -> model.mode == route
              }
              let tab = nav_tab(glyph, label, active, SelectViewMode(route))
              case route {
                MetaComps | PlayerProfile -> [
                  html.span([attribute.class("hg-nav-divider")], []),
                  tab,
                ]
                _ -> [tab]
              }
            }),
          ),
          html.button(
            [
              attribute.class("hg-tab hg-tab--glyph"),
              attribute.attribute("data-test-id", "open-omnibox-btn"),
              event.on_click(model.OpenOmniboxFrom("open-omnibox-btn")),
            ],
            [
              glyphs.icon(GlyphSearch),
              html.text(case is_mac_platform() {
                True -> "SEARCH · ⌘K"
                False -> "SEARCH · Ctrl+K"
              }),
            ],
          ),
        ]),
        html.div([attribute.class("hg-toolbar hg-topbar-utils")], [
          view_nav_more(model),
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
          primitives.kbd_hint("/"),
          primitives.kbd_hint("1–6"),
          primitives.kbd_hint("Alt+T"),
        ]),
      ])
    }
  }
}

// ── T-149: Explorer views as URLs ─────────────────────────────────────────

const invalid_share_code_message = "Invalid share code: expected an HG2|… code or an Explorer link"

/// The `code` query value of a `#/explorer?code=…` hash (or of a full link
/// that contains one), percent-decoded.
pub fn hash_share_code(raw: String) -> Option(String) {
  hash_query_param(raw, "code")
}

/// One percent-decoded query value from a route hash such as
/// `#/comps?comp=<id>` (also works on a full link that contains the hash).
pub fn hash_query_param(raw: String, key: String) -> Option(String) {
  case string.split_once(raw, "?") {
    Error(_) -> None
    Ok(#(_, query)) ->
      query
      |> string.split("&")
      |> list.find_map(fn(pair) {
        case string.split_once(pair, "=") {
          Ok(#(k, value)) if k == key -> uri.percent_decode(value)
          _ -> Error(Nil)
        }
      })
      |> option.from_result
  }
}

/// T-150: the deep link hash for one comp.
pub fn comp_hash(comp_id: String, scope: domain.DataScope) -> String {
  "#/comps?comp="
  <> api.query_value(comp_id)
  <> "&scope="
  <> domain.scope_to_string(scope)
}

/// The `scope` of a deep link, when it names a known data scope.
fn hash_scope(raw: String) -> Option(domain.DataScope) {
  case hash_query_param(raw, "scope") {
    Some("public_riot") -> Some(domain.PublicRiotApi)
    Some("local_personal") -> Some(domain.LocalPersonal)
    Some("group_synced") -> Some(domain.GroupSynced)
    _ -> None
  }
}

/// Opens the comp a deep link asked for, once the comps list has it. A
/// missing comp leaves the list open with a notice instead of failing quietly.
fn open_pending_comp(model: Model) -> #(Model, Effect(Msg)) {
  case model.pending_comp_id {
    None -> #(model, effect.none())
    Some(id) ->
      case
        model.comps_loading,
        list.find(model.comps_response.comps, fn(c) { c.comp_id == id })
      {
        _, Ok(comp) ->
          update(
            Model(..model, pending_comp_id: None, comps_notice: None),
            OpenCompGuide(comp),
          )
        True, Error(_) -> #(model, effect.none())
        False, Error(_) -> #(
          Model(
            ..model,
            pending_comp_id: None,
            comps_notice: Some(
              "The linked comp is not in the current scope and patch. It may have dropped out of the meta, or the link came from another scope.",
            ),
          ),
          effect.none(),
        )
      }
  }
}

/// The route hash that restores the current Explorer view.
pub fn explorer_hash(model: Model) -> String {
  "#/explorer?code="
  <> api.query_value(explorer.encode_share_view(share_view_of(model)))
}

fn share_view_of(model: Model) -> explorer.ShareView {
  explorer.ShareView(
    query: model.query,
    region: model.explorer_region,
    mode: model.game_mode,
    sub_filter: model.explorer_sub_filter,
  )
}

fn apply_share_view(model: Model, v: explorer.ShareView) -> Model {
  Model(
    ..model,
    query: v.query,
    explorer_region: v.region,
    game_mode: v.mode,
    explorer_sub_filter: v.sub_filter,
    explorer_share_error: None,
  )
}

fn follow_explorer_link(model: Model, code: String) -> #(Model, Effect(Msg)) {
  case explorer.decode_share_view(code) {
    Error(_) -> {
      let #(m, fx) = case model.mode == ExplorerWorkspace {
        True -> #(model, effect.none())
        False -> update(model, SelectViewMode(ExplorerWorkspace))
      }
      #(Model(..m, explorer_share_error: Some(invalid_share_code_message)), fx)
    }
    Ok(v) ->
      case model.mode == ExplorerWorkspace && v == share_view_of(model) {
        // Our own hash sync: nothing to do.
        True -> #(model, effect.none())
        False -> {
          let #(m, fx) = case model.mode == ExplorerWorkspace {
            True -> #(model, effect.none())
            False -> update(model, SelectViewMode(ExplorerWorkspace))
          }
          let #(m2, fx2) = run_explorer_query(apply_share_view(m, v))
          #(m2, effect.batch([fx, fx2]))
        }
      }
  }
}

/// Runs `update`, then mirrors the Explorer view into the route hash with
/// `history.replaceState` so the address bar always restores what is shown.
fn update_synced(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  let #(next, fx) = update(model, msg)
  case next.mode, next.selected_comp {
    ExplorerWorkspace, _ -> replace_route_hash(explorer_hash(next))
    // T-151: a non-empty collab board lives in the link.
    CollabBuilder, _ ->
      case next.collab_selected_ids {
        [] -> replace_route_hash("#/collab")
        _ -> replace_route_hash(collab_hash(next))
      }
    // T-150: the open comp detail is a deep link; the list is `#/comps`.
    MetaComps, Some(comp) ->
      replace_route_hash(comp_hash(comp.comp_id, next.query.scope))
    MetaComps, None ->
      case next.pending_comp_id {
        Some(_) -> Nil
        None -> replace_route_hash("#/comps")
      }
    _, _ -> Nil
  }
  #(next, fx)
}

// ── T-151: collab board share codes ───────────────────────────────────────

fn collab_code(model: Model) -> String {
  collab_builder.encode_board(collab_builder.Board(
    selected_ids: model.collab_selected_ids,
    inspirations: model.collab_inspirations,
    sona_trait: model.collab_sona_trait,
  ))
}

pub fn collab_hash(model: Model) -> String {
  "#/collab?code=" <> api.query_value(collab_code(model))
}

/// Restores a shared board. An unreadable code falls back to the empty
/// board with a notice.
fn apply_board_code(model: Model, code: String) -> Model {
  case collab_builder.decode_board(code) {
    Ok(b) ->
      Model(
        ..model,
        collab_selected_ids: b.selected_ids,
        collab_inspirations: b.inspirations,
        collab_sona_trait: b.sona_trait,
        collab_notice: None,
      )
    Error(_) ->
      Model(
        ..model,
        collab_selected_ids: [],
        collab_inspirations: 0,
        collab_sona_trait: "",
        collab_notice: Some(
          "This board link could not be read, so the board starts empty.",
        ),
      )
  }
}

/// T-131: the Riot ID of the active profile's account that unlocks private
/// data (shown as "MY PROFILE").
fn verified_name(identity: domain.LocalIdentity) -> Option(String) {
  identity.accounts
  |> list.find(fn(a) { a.unlocks_private })
  |> result.map(fn(a) { a.game_name <> "#" <> a.tag_line })
  |> option.from_result
}

fn browse_config(model: Model) -> comp_browse_view.Config(Msg) {
  comp_browse_view.Config(
    state: model.browse,
    units: model.catalog.units,
    items: model.catalog.items,
    account: model.account,
    wrap: CompBrowseMsg,
    on_open_profile: SelectViewMode(PlayerProfile),
  )
}

fn browse_effect(action: comp_browse.Action) -> Effect(Msg) {
  let loaded = fn(request) {
    fn(res) {
      CompBrowseMsg(comp_browse.Loaded(
        request,
        result.map_error(res, api.identity_error_message),
      ))
    }
  }
  case action {
    comp_browse.NoAction -> effect.none()
    comp_browse.Load(request, query) -> api.fetch_browse(query, loaded(request))
    comp_browse.LoadBookmarks(request) ->
      api.fetch_comp_bookmarks(loaded(request))
    comp_browse.LoadGroup(request) -> api.fetch_group_comps(loaded(request))
    comp_browse.AddToGroup(comp_id) ->
      api.set_group_comp(comp_id, True, group_changed)
    comp_browse.RemoveFromGroup(comp_id) ->
      api.set_group_comp(comp_id, False, group_changed)
    comp_browse.SetMark(mark, comp_id, on) ->
      api.set_comp_mark(
        case mark {
          comp_browse.Like -> "like"
          comp_browse.Bookmark -> "bookmark"
        },
        comp_id,
        on,
        fn(res) {
          CompBrowseMsg(comp_browse.Marked(
            mark,
            comp_id,
            on,
            result.map_error(res, api.identity_error_message),
          ))
        },
      )
  }
}

fn group_changed(res: Result(Nil, rsvp.Error)) -> Msg {
  CompBrowseMsg(
    comp_browse.GroupChanged(result.map_error(res, api.identity_error_message)),
  )
}

/// The most liked public comp, for the Comps page.
fn fetch_featured(browse: comp_browse.State) -> Effect(Msg) {
  api.fetch_browse([#("sort", "liked")], fn(res) {
    CompBrowseMsg(comp_browse.FeaturedLoaded(
      browse.account_session,
      result.map_error(res, api.identity_error_message),
    ))
  })
}

fn my_comps_loaded(
  editor: comp_editor.State,
) -> fn(Result(List(community.Comp), rsvp.Error)) -> Msg {
  fn(res) {
    CompEditorReply(
      editor.account_session,
      comp_editor.MineLoaded(result.map_error(res, api.identity_error_message)),
    )
  }
}

/// Opens "My comps" on a new comp copied from another board.
fn open_editor_with(
  model: Model,
  draft: community.Draft,
) -> #(Model, Effect(Msg)) {
  let #(next, fx) = update(model, SelectViewMode(MyComps))
  let #(editor, _) =
    comp_editor.update(
      next.editor,
      comp_editor.StartFrom(draft),
      comp_editor_view.champions(next.catalog.units, next.catalog.traits),
    )
  #(Model(..next, editor:), fx)
}
