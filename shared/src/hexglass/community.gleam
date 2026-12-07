//// Creator-owned comps and their guides: the shape the app edits and the
//// rules a draft must pass before it is saved. The same rules are enforced
//// again by the database, so these exist to explain problems early.

import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string

pub const max_units = 12

pub const max_items_per_unit = 3

pub const name_min = 3

pub const name_max = 60

pub const max_guide_lines = 12

pub const max_guide_chars = 6000

pub const max_short_text = 200

pub type Visibility {
  Public
  Unlisted
  Private
}

pub fn visibility_to_string(v: Visibility) -> String {
  case v {
    Public -> "public"
    Unlisted -> "unlisted"
    Private -> "private"
  }
}

pub fn visibility_from_string(raw: String) -> Visibility {
  case raw {
    "unlisted" -> Unlisted
    "private" -> Private
    _ -> Public
  }
}

/// Archetype keys as stored: the editor's "Playstyle" choices.
pub const archetypes = [
  #("fast_8", "Fast 8"),
  #("fast_9", "Fast 9"),
  #("slow_roll_5", "Lvl 5 reroll"),
  #("slow_roll_6", "Lvl 6 reroll"),
  #("slow_roll_7", "Lvl 7 reroll"),
  #("vertical", "Vertical"),
  #("flex", "Flex"),
]

pub fn archetype_label(key: String) -> String {
  list.key_find(archetypes, key) |> unwrap_or(key)
}

fn unwrap_or(r: Result(a, b), fallback: a) -> a {
  case r {
    Ok(v) -> v
    Error(_) -> fallback
  }
}

pub type CompUnit {
  CompUnit(
    unit_id: String,
    /// "carry", "tank", "support" or "".
    role: String,
    /// 0 = no star target.
    star_target: Int,
    /// The creator's item picks, at most three.
    item_ids: List(String),
  )
}

pub type Guide {
  Guide(
    tempo_window: String,
    item_holder: String,
    starting_board: List(String),
    item_priority: List(String),
    tips: List(String),
    unlock_notes: List(String),
    opener_tips: List(String),
    holder_chains: List(String),
    max_cap_tips: List(String),
    /// The comp's patch when the guide was last saved.
    written_for_patch: String,
  )
}

pub fn empty_guide() -> Guide {
  Guide("", "", [], [], [], [], [], [], [], "")
}

pub fn guide_is_empty(g: Guide) -> Bool {
  g.tempo_window == "" && g.item_holder == "" && list.is_empty(guide_lines(g))
}

fn guide_lines(g: Guide) -> List(String) {
  list.flatten([
    g.starting_board,
    g.item_priority,
    g.tips,
    g.unlock_notes,
    g.opener_tips,
    g.holder_chains,
    g.max_cap_tips,
  ])
}

/// What the creator edits. `traits` is derived from the board by the editor.
pub type Draft {
  Draft(
    name: String,
    set_number: Int,
    patch: String,
    archetype: String,
    primary_trait_id: String,
    primary_carry_id: String,
    units: List(CompUnit),
    /// `#(trait_id, active_units)`.
    traits: List(#(String, Int)),
    core_unit_ids: List(String),
    visibility: Visibility,
    guide: Guide,
  )
}

/// A saved comp as the app shows it.
pub type Comp {
  Comp(
    id: String,
    owner_id: String,
    draft: Draft,
    like_count: Int,
    bookmark_count: Int,
    is_hidden: Bool,
    updated_at: String,
  )
}

pub type Problem {
  NameLength
  NoUnits
  TooManyUnits
  DuplicateUnit
  NoCarry
  CarryNotOnBoard
  NoCoreUnits
  CoreNotOnBoard
  TooManyItems
  BadArchetype
  GuideLineTooLong
  GuideTooManyLines
  GuideTooLong
}

/// Plain-language text for a problem, shown beside the editor's Save button.
pub fn problem_text(p: Problem) -> String {
  case p {
    NameLength ->
      "Name the comp ("
      <> int.to_string(name_min)
      <> "–"
      <> int.to_string(name_max)
      <> " characters)."
    NoUnits -> "Add at least one champion."
    TooManyUnits ->
      "A board holds at most " <> int.to_string(max_units) <> " champions."
    DuplicateUnit -> "A champion is on the board twice."
    NoCarry -> "Mark one champion as the main carry."
    CarryNotOnBoard -> "The main carry is no longer on the board."
    NoCoreUnits ->
      "Mark at least one core champion. Games count toward this comp when every core champion was fielded."
    CoreNotOnBoard -> "A core champion is no longer on the board."
    TooManyItems -> "A champion holds at most three items."
    BadArchetype -> "Pick a playstyle."
    GuideLineTooLong ->
      "Guide lines are at most "
      <> int.to_string(max_short_text)
      <> " characters."
    GuideTooManyLines ->
      "Each guide section holds at most "
      <> int.to_string(max_guide_lines)
      <> " lines."
    GuideTooLong ->
      "Guide sections together are limited to "
      <> int.to_string(max_guide_chars)
      <> " characters."
  }
}

/// Every problem that blocks saving, in the order the editor lays fields out.
pub fn problems(d: Draft) -> List(Problem) {
  let ids = list.map(d.units, fn(u) { u.unit_id })
  let name_len = string.length(string.trim(d.name))
  let sections = [
    d.guide.starting_board,
    d.guide.item_priority,
    d.guide.tips,
    d.guide.unlock_notes,
    d.guide.opener_tips,
    d.guide.holder_chains,
    d.guide.max_cap_tips,
  ]
  let lines = guide_lines(d.guide)
  [
    #(name_len < name_min || name_len > name_max, NameLength),
    #(list.key_find(archetypes, d.archetype) == Error(Nil), BadArchetype),
    #(ids == [], NoUnits),
    #(list.length(ids) > max_units, TooManyUnits),
    #(list.length(list.unique(ids)) != list.length(ids), DuplicateUnit),
    #(
      list.any(d.units, fn(u) { list.length(u.item_ids) > max_items_per_unit }),
      TooManyItems,
    ),
    #(ids != [] && d.primary_carry_id == "", NoCarry),
    #(
      d.primary_carry_id != "" && !list.contains(ids, d.primary_carry_id),
      CarryNotOnBoard,
    ),
    #(ids != [] && d.core_unit_ids == [], NoCoreUnits),
    #(
      list.any(d.core_unit_ids, fn(id) { !list.contains(ids, id) }),
      CoreNotOnBoard,
    ),
    #(
      list.any([d.guide.tempo_window, d.guide.item_holder, ..lines], fn(line) {
        string.length(line) > max_short_text
      }),
      GuideLineTooLong,
    ),
    #(
      list.any(sections, fn(s) { list.length(s) > max_guide_lines }),
      GuideTooManyLines,
    ),
    #(
      list.fold(lines, 0, fn(total, line) {
        total + list.length(string.to_utf_codepoints(line))
      })
        > max_guide_chars,
      GuideTooLong,
    ),
  ]
  |> list.filter_map(fn(pair) {
    case pair.0 {
      True -> Ok(pair.1)
      False -> Error(Nil)
    }
  })
}

/// Trims text and drops blank guide lines so stored guides stay tidy.
pub fn tidy(d: Draft) -> Draft {
  let lines = fn(xs: List(String)) {
    xs |> list.map(string.trim) |> list.filter(fn(x) { x != "" })
  }
  let g = d.guide
  Draft(
    ..d,
    name: string.trim(d.name),
    guide: Guide(
      tempo_window: string.trim(g.tempo_window),
      item_holder: string.trim(g.item_holder),
      starting_board: lines(g.starting_board),
      item_priority: lines(g.item_priority),
      tips: lines(g.tips),
      unlock_notes: lines(g.unlock_notes),
      opener_tips: lines(g.opener_tips),
      holder_chains: lines(g.holder_chains),
      max_cap_tips: lines(g.max_cap_tips),
      written_for_patch: g.written_for_patch,
    ),
  )
}

// ── JSON ────────────────────────────────────────────────────────────────────

fn strings(xs: List(String)) -> Json {
  json.array(xs, json.string)
}

pub fn encode_unit(u: CompUnit) -> Json {
  json.object([
    #("unit_id", json.string(u.unit_id)),
    #("role", json.string(u.role)),
    #("star_target", json.int(u.star_target)),
    #("item_ids", strings(u.item_ids)),
  ])
}

pub fn unit_decoder() -> Decoder(CompUnit) {
  use unit_id <- decode.field("unit_id", decode.string)
  use role <- decode.optional_field("role", "", decode.string)
  use star_target <- decode.optional_field("star_target", 0, decode.int)
  use item_ids <- decode.optional_field(
    "item_ids",
    [],
    decode.list(decode.string),
  )
  decode.success(CompUnit(unit_id:, role:, star_target:, item_ids:))
}

pub fn encode_trait(t: #(String, Int)) -> Json {
  json.object([#("trait_id", json.string(t.0)), #("units", json.int(t.1))])
}

pub fn trait_decoder() -> Decoder(#(String, Int)) {
  use trait_id <- decode.field("trait_id", decode.string)
  use units <- decode.optional_field("units", 0, decode.int)
  decode.success(#(trait_id, units))
}

pub fn encode_guide(g: Guide) -> Json {
  json.object([
    #("tempo_window", json.string(g.tempo_window)),
    #("item_holder", json.string(g.item_holder)),
    #("starting_board", strings(g.starting_board)),
    #("item_priority", strings(g.item_priority)),
    #("tips", strings(g.tips)),
    #("unlock_notes", strings(g.unlock_notes)),
    #("opener_tips", strings(g.opener_tips)),
    #("holder_chains", strings(g.holder_chains)),
    #("max_cap_tips", strings(g.max_cap_tips)),
    #("written_for_patch", json.string(g.written_for_patch)),
  ])
}

pub fn guide_decoder() -> Decoder(Guide) {
  let text = fn(name, next) {
    decode.optional_field(name, "", decode.string, next)
  }
  let lines = fn(name, next) {
    decode.optional_field(name, [], decode.list(decode.string), next)
  }
  use tempo_window <- text("tempo_window")
  use item_holder <- text("item_holder")
  use starting_board <- lines("starting_board")
  use item_priority <- lines("item_priority")
  use tips <- lines("tips")
  use unlock_notes <- lines("unlock_notes")
  use opener_tips <- lines("opener_tips")
  use holder_chains <- lines("holder_chains")
  use max_cap_tips <- lines("max_cap_tips")
  use written_for_patch <- text("written_for_patch")
  decode.success(Guide(
    tempo_window:,
    item_holder:,
    starting_board:,
    item_priority:,
    tips:,
    unlock_notes:,
    opener_tips:,
    holder_chains:,
    max_cap_tips:,
    written_for_patch:,
  ))
}

/// The comp columns a client may write (the guide travels separately).
pub fn draft_columns(d: Draft) -> List(#(String, Json)) {
  [
    #("name", json.string(d.name)),
    #("set_number", json.int(d.set_number)),
    #("patch", json.string(d.patch)),
    #("archetype", json.string(d.archetype)),
    #("primary_trait_id", json.string(d.primary_trait_id)),
    #("primary_carry_id", json.string(d.primary_carry_id)),
    #("units", json.array(d.units, encode_unit)),
    #("traits", json.array(d.traits, encode_trait)),
    #("core_unit_ids", strings(d.core_unit_ids)),
    #("visibility", json.string(visibility_to_string(d.visibility))),
  ]
}

pub fn encode_draft(d: Draft) -> Json {
  json.object(
    list.append(draft_columns(d), [#("guide", encode_guide(d.guide))]),
  )
}

/// Reads a draft. `guide` may be absent, null, an object, or the one-element
/// list the database returns for an embedded guide.
pub fn draft_decoder() -> Decoder(Draft) {
  use name <- decode.field("name", decode.string)
  use set_number <- decode.field("set_number", decode.int)
  use patch <- decode.field("patch", decode.string)
  use archetype <- decode.field("archetype", decode.string)
  use primary_trait_id <- decode.optional_field(
    "primary_trait_id",
    "",
    decode.string,
  )
  use primary_carry_id <- decode.optional_field(
    "primary_carry_id",
    "",
    decode.string,
  )
  use units <- decode.field("units", decode.list(unit_decoder()))
  use traits <- decode.optional_field(
    "traits",
    [],
    decode.list(trait_decoder()),
  )
  use core_unit_ids <- decode.optional_field(
    "core_unit_ids",
    [],
    decode.list(decode.string),
  )
  use visibility <- decode.optional_field("visibility", "public", decode.string)
  use guide <- decode.optional_field("guide", None, optional_guide_decoder())
  decode.success(Draft(
    name:,
    set_number:,
    patch:,
    archetype:,
    primary_trait_id:,
    primary_carry_id:,
    units:,
    traits:,
    core_unit_ids:,
    visibility: visibility_from_string(visibility),
    guide: option.unwrap(guide, empty_guide()),
  ))
}

fn optional_guide_decoder() -> Decoder(Option(Guide)) {
  decode.one_of(decode.map(guide_decoder(), Some), [
    decode.map(decode.list(guide_decoder()), fn(gs) {
      case gs {
        [g, ..] -> Some(g)
        [] -> None
      }
    }),
    decode.success(None),
  ])
}

pub fn encode_comp(c: Comp) -> Json {
  json.object(
    list.flatten([
      [#("id", json.string(c.id)), #("owner_id", json.string(c.owner_id))],
      draft_columns(c.draft),
      [
        #("guide", encode_guide(c.draft.guide)),
        #("like_count", json.int(c.like_count)),
        #("bookmark_count", json.int(c.bookmark_count)),
        #("is_hidden", json.bool(c.is_hidden)),
        #("updated_at", json.string(c.updated_at)),
      ],
    ]),
  )
}

pub fn comp_decoder() -> Decoder(Comp) {
  use id <- decode.field("id", decode.string)
  use owner_id <- decode.optional_field("owner_id", "", decode.string)
  use like_count <- decode.optional_field("like_count", 0, decode.int)
  use bookmark_count <- decode.optional_field("bookmark_count", 0, decode.int)
  use is_hidden <- decode.optional_field("is_hidden", False, decode.bool)
  use updated_at <- decode.optional_field("updated_at", "", decode.string)
  use draft <- decode.then(draft_decoder())
  decode.success(Comp(
    id:,
    owner_id:,
    draft:,
    like_count:,
    bookmark_count:,
    is_hidden:,
    updated_at:,
  ))
}

// ── Browse ──────────────────────────────────────────────────────────────────

pub type Sort {
  MostLiked
  Trending
  Newest
  MostPlayed
}

pub fn sort_to_string(s: Sort) -> String {
  case s {
    MostLiked -> "liked"
    Trending -> "trending"
    Newest -> "new"
    MostPlayed -> "played"
  }
}

pub fn sort_from_string(raw: String) -> Sort {
  case raw {
    "trending" -> Trending
    "new" -> Newest
    "played" -> MostPlayed
    _ -> MostLiked
  }
}

/// Record of a comp in synced matches: boards that fielded every core
/// champion. All zero when no synced game matches.
pub type Played {
  Played(games: Int, avg_place: Float, top4_rate: Float, win_rate: Float)
}

pub const never_played = Played(0, 0.0, 0.0, 0.0)

/// Placements (1–8) of the boards that matched a comp.
pub fn played_from_placements(placements: List(Int)) -> Played {
  case list.length(placements) {
    0 -> never_played
    n -> {
      let total = int.to_float(n)
      let count = fn(keep: fn(Int) -> Bool) {
        int.to_float(list.length(list.filter(placements, keep)))
      }
      Played(
        games: n,
        avg_place: int.to_float(list.fold(placements, 0, int.add)) /. total,
        top4_rate: count(fn(p) { p <= 4 }) /. total,
        win_rate: count(fn(p) { p == 1 }) /. total,
      )
    }
  }
}

/// A comp in Browse: who made it, what the viewer has done with it, and how
/// it has done in synced matches.
pub type Listing {
  Listing(
    comp: Comp,
    creator_handle: String,
    creator_name: String,
    liked: Bool,
    bookmarked: Bool,
    played: Played,
  )
}

pub fn encode_listing(l: Listing) -> Json {
  json.object([
    #("comp", encode_comp(l.comp)),
    #("creator_handle", json.string(l.creator_handle)),
    #("creator_name", json.string(l.creator_name)),
    #("liked", json.bool(l.liked)),
    #("bookmarked", json.bool(l.bookmarked)),
    #("games", json.int(l.played.games)),
    #("avg_place", json.float(l.played.avg_place)),
    #("top4_rate", json.float(l.played.top4_rate)),
    #("win_rate", json.float(l.played.win_rate)),
  ])
}

fn number() -> Decoder(Float) {
  decode.one_of(decode.float, [decode.map(decode.int, int.to_float)])
}

pub fn listing_decoder() -> Decoder(Listing) {
  use comp <- decode.field("comp", comp_decoder())
  use creator_handle <- decode.optional_field(
    "creator_handle",
    "",
    decode.string,
  )
  use creator_name <- decode.optional_field("creator_name", "", decode.string)
  use liked <- decode.optional_field("liked", False, decode.bool)
  use bookmarked <- decode.optional_field("bookmarked", False, decode.bool)
  use games <- decode.optional_field("games", 0, decode.int)
  use avg_place <- decode.optional_field("avg_place", 0.0, number())
  use top4_rate <- decode.optional_field("top4_rate", 0.0, number())
  use win_rate <- decode.optional_field("win_rate", 0.0, number())
  decode.success(Listing(
    comp:,
    creator_handle:,
    creator_name:,
    liked:,
    bookmarked:,
    played: Played(games:, avg_place:, top4_rate:, win_rate:),
  ))
}
