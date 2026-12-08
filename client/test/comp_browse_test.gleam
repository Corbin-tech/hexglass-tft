//// Browse state: filters, stale replies, and likes shown at once.

import app/comp_browse.{Bookmark, Like, Load, LoadBookmarks, NoAction, SetMark}
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/community.{Comp, Draft, Listing}

const champions = [#("TFT19_Ahri", "Ahri"), #("TFT19_Akali", "Akali")]

fn listing(id: String, likes: Int) -> community.Listing {
  Listing(
    comp: Comp(
      id:,
      owner_id: "o",
      draft: Draft(
        name: "Comp " <> id,
        set_number: 19,
        patch: "19.1",
        archetype: "flex",
        primary_trait_id: "",
        primary_carry_id: "TFT19_Ahri",
        units: [],
        traits: [],
        core_unit_ids: ["TFT19_Ahri"],
        visibility: community.Public,
        guide: community.empty_guide(),
      ),
      like_count: likes,
      bookmark_count: 0,
      is_hidden: False,
      updated_at: "",
    ),
    creator_handle: "Bunny",
    creator_name: "Bunny",
    liked: False,
    bookmarked: False,
    played: community.never_played,
  )
}

fn loaded() -> comp_browse.State {
  let #(s, _) = comp_browse.update(comp_browse.init(), comp_browse.Opened, [])
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Loaded(s.request, Ok([listing("a", 3), listing("b", 0)])),
      [],
    )
  s
}

pub fn opening_asks_for_the_most_liked_comps_test() {
  let #(s, action) =
    comp_browse.update(comp_browse.init(), comp_browse.Opened, champions)
  s.loading |> should.be_true
  action |> should.equal(Load(1, [#("sort", "liked")]))
}

pub fn a_champion_name_becomes_its_id_in_the_request_test() {
  comp_browse.champion_id("ahri", champions) |> should.equal("TFT19_Ahri")
  comp_browse.champion_id("ak", champions) |> should.equal("TFT19_Akali")
  comp_browse.champion_id("zed", champions) |> should.equal("")

  let typed =
    comp_browse.State(
      ..comp_browse.init(),
      champion: " Ahri ",
      creator: "@Bunny",
      name: "jazz",
    )
  let #(_, action) = comp_browse.update(typed, comp_browse.Searched, champions)
  action
  |> should.equal(
    Load(1, [
      #("sort", "liked"),
      #("q", "jazz"),
      #("unit", "TFT19_Ahri"),
      #("creator", "Bunny"),
    ]),
  )
}

pub fn an_unknown_champion_shows_nothing_instead_of_everything_test() {
  let typed = comp_browse.State(..comp_browse.init(), champion: "zed")
  let #(s, action) = comp_browse.update(typed, comp_browse.Searched, champions)
  action |> should.equal(NoAction)
  s.items |> should.equal(Some([]))
  s.notice |> should.equal(Some("No champion called \"zed\"."))
}

pub fn a_reply_to_an_older_request_is_dropped_test() {
  let #(s, _) = comp_browse.update(comp_browse.init(), comp_browse.Opened, [])
  let #(s, _) =
    comp_browse.update(s, comp_browse.SortChosen(community.Newest), [])
  let #(s, _) =
    comp_browse.update(s, comp_browse.Loaded(1, Ok([listing("old", 1)])), [])
  s.items |> should.equal(None)
  s.loading |> should.be_true
}

pub fn a_like_shows_at_once_and_is_undone_if_refused_test() {
  let #(s, action) =
    comp_browse.update(loaded(), comp_browse.MarkToggled(Like, "a"), [])
  action |> should.equal(SetMark(Like, "a", True))
  let assert Some([a, ..]) = s.items
  #(a.liked, a.comp.like_count) |> should.equal(#(True, 4))

  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Marked(Like, "a", True, Error("Sign in to like comps.")),
      [],
    )
  let assert Some([a, ..]) = s.items
  #(a.liked, a.comp.like_count) |> should.equal(#(False, 3))
  s.notice |> should.equal(Some("Sign in to like comps."))
}

pub fn bookmarks_have_their_own_shelf_test() {
  let #(s, action) =
    comp_browse.update(loaded(), comp_browse.MarkToggled(Bookmark, "b"), [])
  action |> should.equal(SetMark(Bookmark, "b", True))
  let assert Some(items) = s.items
  list.map(items, fn(l) { l.bookmarked }) |> should.equal([False, True])

  let #(s, action) =
    comp_browse.update(s, comp_browse.ShelfChosen(comp_browse.Bookmarked), [])
  action |> should.equal(LoadBookmarks(s.request))
}

pub fn an_account_change_forgets_likes_and_bookmarks_test() {
  let before = loaded()
  let #(s, _) = comp_browse.update(before, comp_browse.AccountChanged, [])
  s.items |> should.equal(None)
  // A list asked for by the previous account no longer matches.
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Loaded(before.request, Ok([listing("a", 1)])),
      [],
    )
  s.items |> should.equal(None)
}

pub fn a_featured_comp_from_a_previous_account_is_dropped_test() {
  let before = comp_browse.init()
  let #(s, _) = comp_browse.update(before, comp_browse.AccountChanged, [])
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.FeaturedLoaded(before.account_session, Ok([listing("a", 9)])),
      [],
    )
  s.featured |> should.equal(None)
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.FeaturedLoaded(s.account_session, Ok([listing("a", 9)])),
      [],
    )
  s.featured |> should.equal(Some(listing("a", 9)))
}

pub fn a_comp_unbookmarked_on_the_bookmarks_shelf_leaves_it_test() {
  let #(s, _) =
    comp_browse.update(
      comp_browse.init(),
      comp_browse.ShelfChosen(comp_browse.Bookmarked),
      [],
    )
  let saved = Listing(..listing("a", 1), bookmarked: True)
  let #(s, _) =
    comp_browse.update(s, comp_browse.Loaded(s.request, Ok([saved])), [])
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.MarkToggled(comp_browse.Bookmark, saved.comp.id),
      [],
    )
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Marked(comp_browse.Bookmark, saved.comp.id, False, Ok(Nil)),
      [],
    )
  s.items |> should.equal(Some([]))
}

pub fn a_signed_out_bookmarks_shelf_never_shows_the_public_list_test() {
  let #(s, _) = comp_browse.update(comp_browse.init(), comp_browse.Opened, [])
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Loaded(s.request, Ok([listing("a", 1)])),
      [],
    )
  let #(s, _) =
    comp_browse.update(s, comp_browse.ShelfChosen(comp_browse.Bookmarked), [])
  s.items |> should.equal(None)
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Loaded(
        s.request,
        Error("Sign in to like and bookmark comps."),
      ),
      [],
    )
  s.items |> should.equal(Some([]))
  s.notice |> should.equal(Some("Sign in to like and bookmark comps."))
}

const code = "0b0e7a52-5d1c-4c57-9b8e-3f6f0f0a1c11"

pub fn a_share_code_is_found_inside_pasted_text_test() {
  comp_browse.share_code(code) |> should.equal(Ok(code))
  comp_browse.share_code("try this one: " <> code <> " (fast 8)")
  |> should.equal(Ok(code))
  comp_browse.share_code("0B0E7A52-5D1C-4C57-9B8E-3F6F0F0A1C11")
  |> should.equal(Ok(code))
  comp_browse.share_code("jazz ahri") |> should.equal(Error(Nil))
  comp_browse.share_code("") |> should.equal(Error(Nil))
}

pub fn the_group_shelf_adds_by_share_code_and_removes_test() {
  let #(s, action) =
    comp_browse.update(
      comp_browse.init(),
      comp_browse.ShelfChosen(comp_browse.Group),
      [],
    )
  action |> should.equal(comp_browse.LoadGroup(s.request))

  // Something that isn't a code is explained, not sent.
  let #(s, _) = comp_browse.update(s, comp_browse.CodeTyped("jazz ahri"), [])
  let #(s, action) = comp_browse.update(s, comp_browse.GroupAdded, [])
  action |> should.equal(NoAction)
  s.notice |> should.not_equal(None)

  let #(s, _) = comp_browse.update(s, comp_browse.CodeTyped(code), [])
  let #(s, action) = comp_browse.update(s, comp_browse.GroupAdded, [])
  action |> should.equal(comp_browse.AddToGroup(code))
  // Once added the box clears and the shelf is read again.
  let #(s, action) =
    comp_browse.update(s, comp_browse.GroupChanged(Ok(Nil)), [])
  s.code |> should.equal("")
  action |> should.equal(comp_browse.LoadGroup(s.request))

  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.Loaded(s.request, Ok([listing("a", 1)])),
      [],
    )
  let #(s, action) =
    comp_browse.update(s, comp_browse.GroupRemoved(listing("a", 1).comp.id), [])
  s.items |> should.equal(Some([]))
  action |> should.equal(comp_browse.RemoveFromGroup(listing("a", 1).comp.id))
}

pub fn a_refused_share_code_keeps_what_was_typed_test() {
  let #(s, _) =
    comp_browse.update(
      comp_browse.init(),
      comp_browse.ShelfChosen(comp_browse.Group),
      [],
    )
  let #(s, _) = comp_browse.update(s, comp_browse.CodeTyped(code), [])
  let #(s, _) =
    comp_browse.update(
      s,
      comp_browse.GroupChanged(Error("No comp with that share code.")),
      [],
    )
  s.code |> should.equal(code)
  s.notice |> should.equal(Some("No comp with that share code."))
}
