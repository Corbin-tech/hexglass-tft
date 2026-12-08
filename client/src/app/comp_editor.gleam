//// The comp editor's state and rules, kept free of rendering and network
//// calls so every step can be tested. The view sends `Msg`s; `update`
//// answers with the next state and at most one `Action` for the app to run.

import gleam/dict
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/string
import hexglass/community.{
  type Comp, type CompUnit, type Draft, type Guide, CompUnit, Draft, Guide,
}

/// A champion the editor can place: id, name, cost and trait ids.
pub type Champion {
  Champion(id: String, name: String, cost: Int, traits: List(String))
}

pub type Screen {
  /// The player's saved comps.
  Listing
  /// Editing a new comp (`None`) or a saved one.
  Editing(comp_id: Option(String))
}

pub type GuideSection {
  StartingBoard
  ItemPriority
  Tips
  UnlockNotes
  OpenerTips
  HolderChains
  MaxCapTips
}

pub type State {
  State(
    screen: Screen,
    draft: Draft,
    /// The champion whose role, stars and items are being edited.
    selected: Option(String),
    champion_query: String,
    item_query: String,
    /// Guide sections as typed, one line per row; split on save.
    guide_text: List(#(GuideSection, String)),
    mine: Option(List(Comp)),
    loading: Bool,
    saving: Bool,
    /// True once the draft differs from what is saved.
    dirty: Bool,
    /// Problems are listed only after the first save attempt.
    show_problems: Bool,
    notice: Option(String),
    /// Goes up each time the account changes, so a reply to a request the
    /// previous account made can be told apart and dropped.
    account_session: Int,
    confirm_delete: Option(String),
  )
}

pub type Msg {
  OpenList
  StartNew
  StartFrom(Draft)
  Edit(Comp)
  NameChanged(String)
  ArchetypeChosen(String)
  VisibilityChosen(community.Visibility)
  ChampionQueryChanged(String)
  AddChampion(String)
  RemoveChampion(String)
  SelectChampion(String)
  RoleChosen(String, String)
  StarsChosen(String, Int)
  MakeCarry(String)
  ToggleCore(String)
  ItemQueryChanged(String)
  AddItem(String, String)
  RemoveItem(String, String)
  TempoChanged(String)
  HolderChanged(String)
  GuideSectionChanged(GuideSection, String)
  Save
  AskDelete(String)
  CancelDelete
  ConfirmDelete
  MineLoaded(Result(List(Comp), String))
  /// A different account (or none) is now signed in.
  AccountChanged
  Saved(Result(#(Comp, Option(String)), String))
  Deleted(Result(String, String))
}

pub type Action {
  NoAction
  LoadMine
  SaveComp(draft: Draft, comp_id: Option(String))
  DeleteComp(comp_id: String)
}

pub const sections = [
  #(StartingBoard, "Early board", "Champions to play before the final board."),
  #(ItemPriority, "Item priority", "Which items to build first, in order."),
  #(OpenerTips, "Opening", "What to pick up and hold in Stages 1–2."),
  #(
    HolderChains,
    "Item holders",
    "Who holds the carry's items until they arrive.",
  ),
  #(UnlockNotes, "Unlocks", "How to unlock any champions this comp needs."),
  #(Tips, "Key tips", "The few things that decide the game."),
  #(MaxCapTips, "Late game", "Upgrades once the board is complete."),
]

pub fn empty_draft(set_number: Int, patch: String) -> Draft {
  Draft(
    name: "",
    set_number:,
    patch:,
    archetype: "fast_8",
    primary_trait_id: "",
    primary_carry_id: "",
    units: [],
    traits: [],
    core_unit_ids: [],
    visibility: community.Public,
    guide: community.empty_guide(),
  )
}

pub fn init(set_number: Int, patch: String) -> State {
  State(
    screen: Listing,
    draft: empty_draft(set_number, patch),
    selected: None,
    champion_query: "",
    item_query: "",
    guide_text: guide_to_text(community.empty_guide()),
    mine: None,
    loading: False,
    saving: False,
    dirty: False,
    show_problems: False,
    notice: None,
    account_session: 0,
    confirm_delete: None,
  )
}

pub fn section_lines(g: Guide, s: GuideSection) -> List(String) {
  case s {
    StartingBoard -> g.starting_board
    ItemPriority -> g.item_priority
    Tips -> g.tips
    UnlockNotes -> g.unlock_notes
    OpenerTips -> g.opener_tips
    HolderChains -> g.holder_chains
    MaxCapTips -> g.max_cap_tips
  }
}

fn guide_to_text(g: Guide) -> List(#(GuideSection, String)) {
  list.map(sections, fn(s) { #(s.0, string.join(section_lines(g, s.0), "\n")) })
}

pub fn section_text(state: State, s: GuideSection) -> String {
  case list.key_find(state.guide_text, s) {
    Ok(text) -> text
    Error(Nil) -> ""
  }
}

fn text_to_guide(g: Guide, text: List(#(GuideSection, String))) -> Guide {
  let lines = fn(s) {
    case list.key_find(text, s) {
      Ok(t) -> string.split(t, "\n")
      Error(Nil) -> []
    }
  }
  Guide(
    ..g,
    starting_board: lines(StartingBoard),
    item_priority: lines(ItemPriority),
    tips: lines(Tips),
    unlock_notes: lines(UnlockNotes),
    opener_tips: lines(OpenerTips),
    holder_chains: lines(HolderChains),
    max_cap_tips: lines(MaxCapTips),
  )
}

/// The draft as it would be saved: guide text split into lines, traits and
/// the main trait worked out from the board.
pub fn current_draft(state: State, champions: List(Champion)) -> Draft {
  let d = state.draft
  let traits = board_traits(d.units, champions)
  community.tidy(
    Draft(
      ..d,
      traits:,
      primary_trait_id: case traits {
        [#(id, _), ..] -> id
        [] -> ""
      },
      guide: text_to_guide(d.guide, state.guide_text),
    ),
  )
}

/// Traits on the board with how many champions carry each, most first.
/// Traits held by a single champion are left out.
pub fn board_traits(
  units: List(CompUnit),
  champions: List(Champion),
) -> List(#(String, Int)) {
  units
  |> list.flat_map(fn(u) {
    case list.find(champions, fn(c) { c.id == u.unit_id }) {
      Ok(c) -> c.traits
      Error(Nil) -> []
    }
  })
  |> list.group(fn(t) { t })
  |> fold_counts
  |> list.filter(fn(t) { t.1 >= 2 })
  |> list.sort(fn(a, b) {
    break_tie(int.compare(b.1, a.1), string.compare(a.0, b.0))
  })
}

fn fold_counts(
  groups: dict.Dict(String, List(String)),
) -> List(#(String, Int)) {
  dict.to_list(groups) |> list.map(fn(g) { #(g.0, list.length(g.1)) })
}

fn break_tie(first: order.Order, second: order.Order) -> order.Order {
  case first {
    order.Eq -> second
    other -> other
  }
}

pub fn problems(
  state: State,
  champions: List(Champion),
) -> List(community.Problem) {
  community.problems(current_draft(state, champions))
}

fn edit(state: State, draft: Draft) -> State {
  State(..state, draft:, dirty: True, notice: None)
}

fn map_unit(d: Draft, id: String, f: fn(CompUnit) -> CompUnit) -> Draft {
  Draft(
    ..d,
    units: list.map(d.units, fn(u) {
      case u.unit_id == id {
        True -> f(u)
        False -> u
      }
    }),
  )
}

fn open(
  state: State,
  draft: Draft,
  comp_id: Option(String),
  dirty: Bool,
) -> State {
  State(
    ..state,
    screen: Editing(comp_id),
    draft:,
    selected: None,
    champion_query: "",
    item_query: "",
    guide_text: guide_to_text(draft.guide),
    saving: False,
    dirty:,
    show_problems: False,
    notice: None,
    confirm_delete: None,
  )
}

pub fn update(
  state: State,
  msg: Msg,
  champions: List(Champion),
) -> #(State, Action) {
  let d = state.draft
  case msg {
    OpenList -> #(
      State(..state, screen: Listing, loading: True, confirm_delete: None),
      LoadMine,
    )
    StartNew -> #(
      open(state, empty_draft(d.set_number, d.patch), None, False),
      NoAction,
    )
    // A copy of another board: new comp, the player's to change.
    StartFrom(draft) -> #(open(state, draft, None, True), NoAction)
    Edit(comp) -> #(open(state, comp.draft, Some(comp.id), False), NoAction)

    NameChanged(name) -> #(edit(state, Draft(..d, name:)), NoAction)
    ArchetypeChosen(archetype) -> #(
      edit(state, Draft(..d, archetype:)),
      NoAction,
    )
    VisibilityChosen(visibility) -> #(
      edit(state, Draft(..d, visibility:)),
      NoAction,
    )
    ChampionQueryChanged(q) -> #(State(..state, champion_query: q), NoAction)

    AddChampion(id) -> {
      let on_board = list.any(d.units, fn(u) { u.unit_id == id })
      case on_board || list.length(d.units) >= community.max_units {
        True -> #(State(..state, selected: Some(id)), NoAction)
        False -> {
          let first = d.units == []
          let draft =
            Draft(..d, units: list.append(d.units, [CompUnit(id, "", 0, [])]))
          // The first champion placed is the obvious carry and core; the
          // player can change both.
          let draft = case first {
            True -> make_carry(draft, id)
            False -> draft
          }
          #(
            State(..edit(state, draft), selected: Some(id), item_query: ""),
            NoAction,
          )
        }
      }
    }
    RemoveChampion(id) -> {
      let draft =
        Draft(
          ..d,
          units: list.filter(d.units, fn(u) { u.unit_id != id }),
          core_unit_ids: list.filter(d.core_unit_ids, fn(c) { c != id }),
          primary_carry_id: case d.primary_carry_id == id {
            True -> ""
            False -> d.primary_carry_id
          },
        )
      #(
        State(..edit(state, draft), selected: case state.selected == Some(id) {
          True -> None
          False -> state.selected
        }),
        NoAction,
      )
    }
    SelectChampion(id) -> #(
      State(..state, selected: Some(id), item_query: ""),
      NoAction,
    )
    RoleChosen(id, role) -> #(
      edit(state, map_unit(d, id, fn(u) { CompUnit(..u, role:) })),
      NoAction,
    )
    StarsChosen(id, stars) -> #(
      edit(state, map_unit(d, id, fn(u) { CompUnit(..u, star_target: stars) })),
      NoAction,
    )
    MakeCarry(id) -> #(edit(state, make_carry(d, id)), NoAction)
    ToggleCore(id) -> {
      let core = case list.contains(d.core_unit_ids, id) {
        True -> list.filter(d.core_unit_ids, fn(c) { c != id })
        False -> list.append(d.core_unit_ids, [id])
      }
      #(edit(state, Draft(..d, core_unit_ids: core)), NoAction)
    }
    ItemQueryChanged(q) -> #(State(..state, item_query: q), NoAction)
    AddItem(id, item) -> #(
      State(
        ..edit(
          state,
          map_unit(d, id, fn(u) {
            case list.length(u.item_ids) >= community.max_items_per_unit {
              True -> u
              False -> CompUnit(..u, item_ids: list.append(u.item_ids, [item]))
            }
          }),
        ),
        item_query: "",
      ),
      NoAction,
    )
    RemoveItem(id, item) -> #(
      edit(
        state,
        map_unit(d, id, fn(u) {
          CompUnit(..u, item_ids: remove_first(u.item_ids, item))
        }),
      ),
      NoAction,
    )
    TempoChanged(v) -> #(
      edit(state, Draft(..d, guide: Guide(..d.guide, tempo_window: v))),
      NoAction,
    )
    HolderChanged(v) -> #(
      edit(state, Draft(..d, guide: Guide(..d.guide, item_holder: v))),
      NoAction,
    )
    GuideSectionChanged(section, text) -> #(
      State(
        ..state,
        guide_text: list.key_set(state.guide_text, section, text),
        dirty: True,
        notice: None,
      ),
      NoAction,
    )

    Save ->
      case state.saving, state.screen, problems(state, champions) {
        False, Editing(comp_id), [] -> #(
          State(..state, saving: True, show_problems: False, notice: None),
          SaveComp(current_draft(state, champions), comp_id),
        )
        _, _, _ -> #(State(..state, show_problems: True), NoAction)
      }
    Saved(Ok(#(comp, warning))) -> {
      // A comp saved without its guide keeps the typed guide on screen, so
      // saving again sends it.
      let saved_draft = case warning {
        Some(_) -> Draft(..comp.draft, guide: d.guide)
        None -> comp.draft
      }
      #(
        State(
          ..open(state, saved_draft, Some(comp.id), False),
          selected: state.selected,
          mine: Some(put_comp(option.unwrap(state.mine, []), comp)),
          guide_text: case warning {
            Some(_) -> state.guide_text
            None -> guide_to_text(comp.draft.guide)
          },
          dirty: warning != None,
          notice: Some(option.unwrap(warning, "Saved.")),
        ),
        NoAction,
      )
    }
    Saved(Error(message)) -> #(
      State(..state, saving: False, notice: Some(message)),
      NoAction,
    )

    AskDelete(id) -> #(State(..state, confirm_delete: Some(id)), NoAction)
    CancelDelete -> #(State(..state, confirm_delete: None), NoAction)
    ConfirmDelete ->
      case state.confirm_delete {
        Some(id) -> #(State(..state, confirm_delete: None), DeleteComp(id))
        None -> #(state, NoAction)
      }
    Deleted(Ok(id)) -> #(
      State(
        ..state,
        screen: Listing,
        mine: option.map(state.mine, list.filter(_, fn(c) { c.id != id })),
        notice: Some("Comp deleted."),
      ),
      NoAction,
    )
    Deleted(Error(message)) -> #(
      State(..state, notice: Some(message)),
      NoAction,
    )
    AccountChanged -> #(
      State(
        ..init(d.set_number, d.patch),
        account_session: state.account_session + 1,
      ),
      NoAction,
    )
    MineLoaded(Ok(comps)) -> #(
      State(..state, mine: Some(comps), loading: False),
      NoAction,
    )
    MineLoaded(Error(message)) -> #(
      State(..state, loading: False, notice: Some(message)),
      NoAction,
    )
  }
}

fn make_carry(d: Draft, id: String) -> Draft {
  let d = map_unit(d, id, fn(u) { CompUnit(..u, role: "carry") })
  Draft(
    ..d,
    primary_carry_id: id,
    core_unit_ids: case list.contains(d.core_unit_ids, id) {
      True -> d.core_unit_ids
      False -> list.append(d.core_unit_ids, [id])
    },
  )
}

fn remove_first(xs: List(String), x: String) -> List(String) {
  case xs {
    [] -> []
    [first, ..rest] if first == x -> rest
    [first, ..rest] -> [first, ..remove_first(rest, x)]
  }
}

fn put_comp(comps: List(Comp), comp: Comp) -> List(Comp) {
  [comp, ..list.filter(comps, fn(c) { c.id != comp.id })]
}

/// Champions matching the picker's search, cheapest first. An empty search
/// lists everyone.
pub fn matching_champions(
  champions: List(Champion),
  query: String,
) -> List(Champion) {
  let q = string.lowercase(string.trim(query))
  champions
  |> list.filter(fn(c) {
    q == "" || string.contains(string.lowercase(c.name), q)
  })
  |> list.sort(fn(a, b) {
    break_tie(int.compare(a.cost, b.cost), string.compare(a.name, b.name))
  })
}
