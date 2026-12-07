//// Browse: community comps by likes, trend, date or games played, with
//// filters, likes and bookmarks. Pure state; the shell runs the `Action`.

import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/community.{type Listing, type Sort, Comp, Listing}

pub type Shelf {
  Everyone
  Bookmarked
  /// Comps the study group added by share code, kept on this device.
  Group
}

pub type Mark {
  Like
  Bookmark
}

pub type State {
  State(
    shelf: Shelf,
    sort: Sort,
    /// Filter boxes as typed; they apply on Search.
    name: String,
    champion: String,
    creator: String,
    /// Playstyle key, "" for any.
    archetype: String,
    /// Share code box on the group shelf.
    code: String,
    items: Option(List(Listing)),
    loading: Bool,
    notice: Option(String),
    /// The comp whose guide is open.
    open: Option(String),
    /// Goes up with every list request; a reply to an older one is dropped.
    request: Int,
    /// The most liked public comp, shown on the Comps page.
    featured: Option(Listing),
    /// Goes up when the account changes; replies from before are dropped.
    account_session: Int,
  )
}

pub type Msg {
  Opened
  ShelfChosen(Shelf)
  SortChosen(Sort)
  ArchetypeChosen(String)
  NameTyped(String)
  ChampionTyped(String)
  CreatorTyped(String)
  CreatorPicked(String)
  Searched
  Cleared
  GuideToggled(String)
  CodeTyped(String)
  GroupAdded
  GroupRemoved(comp_id: String)
  GroupChanged(result: Result(Nil, String))
  MarkToggled(Mark, String)
  Loaded(request: Int, result: Result(List(Listing), String))
  Marked(Mark, comp_id: String, on: Bool, result: Result(Nil, String))
  FeaturedLoaded(account_session: Int, result: Result(List(Listing), String))
  AccountChanged
}

pub type Action {
  NoAction
  /// `champion_id` is "" when the champion box is empty or matches nothing.
  Load(request: Int, query: List(#(String, String)))
  LoadBookmarks(request: Int)
  LoadGroup(request: Int)
  AddToGroup(comp_id: String)
  RemoveFromGroup(comp_id: String)
  SetMark(mark: Mark, comp_id: String, on: Bool)
}

pub fn init() -> State {
  State(
    shelf: Everyone,
    sort: community.MostLiked,
    name: "",
    champion: "",
    creator: "",
    archetype: "",
    code: "",
    items: None,
    loading: False,
    notice: None,
    open: None,
    request: 0,
    featured: None,
    account_session: 0,
  )
}

/// The champion whose name the box holds: an exact name first, otherwise
/// the first name that starts with it. `champions` is `#(id, name)`.
pub fn champion_id(
  typed: String,
  champions: List(#(String, String)),
) -> String {
  let want = string.lowercase(string.trim(typed))
  let named = fn(test_name: fn(String) -> Bool) {
    list.find(champions, fn(c) { test_name(string.lowercase(c.1)) })
  }
  case want {
    "" -> ""
    _ ->
      case named(fn(n) { n == want }), named(string.starts_with(_, want)) {
        Ok(c), _ | _, Ok(c) -> c.0
        _, _ -> ""
      }
  }
}

/// The comp id inside whatever was pasted: a bare share code or text
/// around one. Ids are 36 characters of hex and dashes.
pub fn share_code(typed: String) -> Result(String, Nil) {
  let is_code = fn(word: String) {
    string.length(word) == 36
    && list.map(string.split(word, "-"), string.length) == [8, 4, 4, 4, 12]
    && string.to_graphemes(word)
    |> list.all(string.contains("0123456789abcdef-", _))
  }
  string.lowercase(typed)
  |> string.to_graphemes
  |> list.map(fn(g) {
    case string.contains("0123456789abcdef-", g) {
      True -> g
      False -> " "
    }
  })
  |> string.concat
  |> string.split(" ")
  |> list.find(is_code)
}

/// True when a filter narrows the list.
pub fn filtered(state: State) -> Bool {
  string.trim(state.name) != ""
  || string.trim(state.champion) != ""
  || string.trim(state.creator) != ""
  || state.archetype != ""
}

fn query(
  state: State,
  champions: List(#(String, String)),
) -> List(#(String, String)) {
  [
    #("sort", community.sort_to_string(state.sort)),
    #("q", string.trim(state.name)),
    #("unit", champion_id(state.champion, champions)),
    #("creator", string.trim(state.creator) |> string.replace("@", "")),
    #("archetype", state.archetype),
  ]
  |> list.filter(fn(p) { p.1 != "" })
}

fn reload(
  state: State,
  champions: List(#(String, String)),
) -> #(State, Action) {
  let request = state.request + 1
  let typed_champion = string.trim(state.champion) != ""
  let next = State(..state, request:, loading: True, notice: None)
  case state.shelf, typed_champion, champion_id(state.champion, champions) {
    Bookmarked, _, _ -> #(next, LoadBookmarks(request))
    Group, _, _ -> #(next, LoadGroup(request))
    // Nothing to ask for: no champion has that name.
    Everyone, True, "" -> #(
      State(
        ..next,
        loading: False,
        items: Some([]),
        notice: Some(
          "No champion called \"" <> string.trim(state.champion) <> "\".",
        ),
      ),
      NoAction,
    )
    Everyone, _, _ -> #(next, Load(request, query(state, champions)))
  }
}

fn toggle(l: Listing, mark: Mark, on: Bool) -> Listing {
  let step = case on {
    True -> 1
    False -> -1
  }
  case mark {
    Like if l.liked != on ->
      Listing(
        ..l,
        liked: on,
        comp: Comp(..l.comp, like_count: l.comp.like_count + step),
      )
    Bookmark if l.bookmarked != on ->
      Listing(
        ..l,
        bookmarked: on,
        comp: Comp(..l.comp, bookmark_count: l.comp.bookmark_count + step),
      )
    _ -> l
  }
}

fn set_mark(state: State, mark: Mark, id: String, on: Bool) -> State {
  let apply = fn(l: Listing) {
    case l.comp.id == id {
      True -> toggle(l, mark, on)
      False -> l
    }
  }
  State(
    ..state,
    items: option.map(state.items, list.map(_, apply)),
    featured: option.map(state.featured, apply),
  )
}

pub fn update(
  state: State,
  msg: Msg,
  champions: List(#(String, String)),
) -> #(State, Action) {
  case msg {
    Opened -> reload(state, champions)
    // The other shelf's comps are cleared so they never show under this one.
    ShelfChosen(shelf) ->
      reload(State(..state, shelf:, open: None, items: None), champions)
    SortChosen(sort) -> reload(State(..state, sort:), champions)
    ArchetypeChosen(key) ->
      reload(
        State(..state, archetype: case key == state.archetype {
          True -> ""
          False -> key
        }),
        champions,
      )
    NameTyped(name) -> #(State(..state, name:), NoAction)
    ChampionTyped(champion) -> #(State(..state, champion:), NoAction)
    CreatorTyped(creator) -> #(State(..state, creator:), NoAction)
    CreatorPicked(creator) ->
      reload(State(..state, shelf: Everyone, creator:), champions)
    Searched -> reload(state, champions)
    Cleared ->
      reload(
        State(..state, name: "", champion: "", creator: "", archetype: ""),
        champions,
      )
    GuideToggled(id) -> #(
      State(..state, open: case state.open == Some(id) {
        True -> None
        False -> Some(id)
      }),
      NoAction,
    )
    CodeTyped(code) -> #(State(..state, code:), NoAction)
    GroupAdded ->
      case share_code(state.code) {
        Ok(id) -> #(State(..state, notice: None), AddToGroup(id))
        Error(Nil) -> #(
          State(
            ..state,
            notice: Some(
              "That isn't a share code. Copy one from My Comps with COPY SHARE CODE.",
            ),
          ),
          NoAction,
        )
      }
    GroupRemoved(id) -> #(
      State(
        ..state,
        notice: None,
        items: option.map(
          state.items,
          list.filter(_, fn(l) { l.comp.id != id }),
        ),
      ),
      RemoveFromGroup(id),
    )
    GroupChanged(Ok(Nil)) ->
      case state.shelf {
        Group -> reload(State(..state, code: ""), champions)
        _ -> #(State(..state, code: ""), NoAction)
      }
    GroupChanged(Error(message)) ->
      case state.shelf {
        // A refused removal puts the comp back.
        Group -> {
          let #(next, action) = reload(state, champions)
          #(State(..next, notice: Some(message)), action)
        }
        _ -> #(State(..state, notice: Some(message)), NoAction)
      }
    MarkToggled(mark, id) -> {
      let everything = case state.featured {
        Some(f) -> [f, ..option.unwrap(state.items, [])]
        None -> option.unwrap(state.items, [])
      }
      case list.find(everything, fn(l) { l.comp.id == id }) {
        Error(Nil) -> #(state, NoAction)
        Ok(l) -> {
          let on = case mark {
            Like -> !l.liked
            Bookmark -> !l.bookmarked
          }
          // Shown at once; put back if the comp service refuses.
          #(
            State(..set_mark(state, mark, id, on), notice: None),
            SetMark(mark, id, on),
          )
        }
      }
    }
    // A comp taken off the bookmarks shelf leaves it.
    Marked(Bookmark, id, False, Ok(Nil)) if state.shelf == Bookmarked -> #(
      State(
        ..state,
        items: option.map(
          state.items,
          list.filter(_, fn(l) { l.comp.id != id }),
        ),
      ),
      NoAction,
    )
    Marked(_, _, _, Ok(Nil)) -> #(state, NoAction)
    Marked(mark, id, on, Error(message)) -> #(
      State(..set_mark(state, mark, id, !on), notice: Some(message)),
      NoAction,
    )
    Loaded(request, _) if request != state.request -> #(state, NoAction)
    Loaded(_, Ok(items)) -> #(
      State(..state, items: Some(items), loading: False),
      NoAction,
    )
    Loaded(_, Error(message)) -> #(
      State(
        ..state,
        loading: False,
        notice: Some(message),
        // Bookmarks that can't be read (signed out) show the empty shelf.
        items: case state.shelf, state.items {
          Bookmarked, None -> Some([])
          _, items -> items
        },
      ),
      NoAction,
    )
    FeaturedLoaded(session, _) if session != state.account_session -> #(
      state,
      NoAction,
    )
    FeaturedLoaded(_, Ok([top, ..])) -> #(
      State(..state, featured: Some(top)),
      NoAction,
    )
    FeaturedLoaded(_, _) -> #(State(..state, featured: None), NoAction)
    // Likes and bookmarks belong to the account that was signed in.
    AccountChanged -> #(
      State(
        ..state,
        shelf: Everyone,
        items: None,
        featured: None,
        open: None,
        notice: None,
        loading: False,
        request: state.request + 1,
        account_session: state.account_session + 1,
      ),
      NoAction,
    )
  }
}
