//// Browse, likes and bookmarks for community comps. Reading works signed
//// out (the publishable key only sees public, unhidden comps); liking and
//// bookmarking run as the signed-in player. Filter values are checked
//// against a strict alphabet before they are placed in a query.

import account/supabase.{type Sender}
import config.{type Config, type Supabase}
import db/account_store.{type Session}
import db/community_stats_sql
import db/group_comps_store
import gleam/dynamic/decode
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/uri
import hexglass/community.{type Comp, type Listing, type Sort, Listing}
import sqlight.{type Connection}
import web/account
import web/community as web
import wisp.{type Request, type Response}

@external(erlang, "hexglass_http_ffi", "now_unix")
fn now_unix() -> Int

pub type Filters {
  Filters(
    sort: Sort,
    unit: String,
    creator: String,
    patch: String,
    archetype: String,
    search: String,
  )
}

pub fn filters_from_query(params: List(#(String, String))) -> Filters {
  let get = fn(key) {
    list.key_find(params, key) |> result.unwrap("") |> string.trim
  }
  Filters(
    sort: community.sort_from_string(get("sort")),
    unit: get("unit"),
    creator: get("creator"),
    patch: get("patch"),
    archetype: get("archetype"),
    search: get("q"),
  )
}

const word = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"

fn only(value: String, alphabet: String, max: Int) -> Bool {
  value != ""
  && string.length(value) <= max
  && list.all(string.to_graphemes(value), string.contains(alphabet, _))
}

/// A name search as an `ilike` pattern. Letters, digits and spaces are
/// kept; anything else (punctuation, accents) becomes `*`, which matches
/// any run of characters, so "K/DA Neeko" still finds that exact name.
fn search_words(raw: String) -> String {
  let kept =
    string.trim(raw)
    |> string.to_graphemes
    |> list.take(40)
    |> list.map(fn(g) {
      case string.contains(word <> " ", g) {
        True -> g
        False -> "*"
      }
    })
    |> string.concat
  case string.replace(kept, "*", "") |> string.trim {
    "" -> ""
    _ -> kept
  }
}

const creator_select = "profiles!comps_owner_id_fkey!inner(handle,display_name)"

/// The PostgREST query for a browse request; invalid filters are ignored.
pub fn browse_path(f: Filters) -> String {
  filtered_path(f, [])
}

/// The same query narrowed to `ids`, for the comps trending this week.
fn filtered_path(f: Filters, ids: List(String)) -> String {
  let clauses =
    [
      case ids {
        [] -> Error(Nil)
        _ -> Ok("id=in.(" <> string.join(ids, ",") <> ")")
      },
      Ok("visibility=eq.public"),
      Ok("is_hidden=eq.false"),
      case only(f.unit, word, 60) {
        True -> Ok("unit_ids=cs.%7B" <> f.unit <> "%7D")
        False -> Error(Nil)
      },
      case only(f.creator, word, 24) {
        // `handle` is citext, so `eq` ignores case and `_` is a plain
        // character, not a wildcard.
        True -> Ok("profiles.handle=eq." <> f.creator)
        False -> Error(Nil)
      },
      case only(f.patch, "0123456789.", 5) {
        True -> Ok("patch=eq." <> f.patch)
        False -> Error(Nil)
      },
      case list.key_find(community.archetypes, f.archetype) {
        Ok(_) -> Ok("archetype=eq." <> f.archetype)
        Error(Nil) -> Error(Nil)
      },
      case search_words(f.search) {
        "" -> Error(Nil)
        words ->
          Ok(
            "name=ilike.*"
            <> string.replace(uri.percent_encode(words), "%2A", "*")
            <> "*",
          )
      },
      Ok(case f.sort {
        community.Newest -> "order=created_at.desc"
        _ -> "order=like_count.desc,created_at.desc"
      }),
      // "Most played" is ranked here from synced games, so it reads a
      // wider slice than the lists the comp service already ranks.
      Ok(case f.sort {
        community.MostPlayed -> "limit=200"
        _ -> "limit=60"
      }),
      Ok(web.select <> "," <> creator_select),
    ]
    |> list.filter_map(fn(c) { c })
  "comps?" <> string.join(clauses, "&")
}

type Viewer {
  Viewer(sb: Supabase, token: String, session: Option(Session))
}

fn with_viewer(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
  next: fn(Viewer) -> #(Int, Json),
) -> #(Int, Json) {
  case account.enabled(cfg) {
    None -> web.error(503, "Accounts are not set up on this install.")
    Some(sb) ->
      case account.current(conn, sender, sb, now) {
        Ok(account.Current(s)) -> next(Viewer(sb, s.access_token, Some(s)))
        // Signed out, or the session can't be refreshed right now: browse
        // as a visitor.
        _ -> next(Viewer(sb, sb.anon_key, None))
      }
  }
}

fn with_player(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
  next: fn(Supabase, Session) -> #(Int, Json),
) -> #(Int, Json) {
  use viewer <- with_viewer(conn, cfg, sender, now)
  case viewer.session {
    Some(s) -> next(viewer.sb, s)
    None -> web.error(401, "Sign in to like and bookmark comps.")
  }
}

type Row {
  Row(comp: Comp, handle: String, name: String)
}

fn row_decoder() -> decode.Decoder(Row) {
  use comp <- decode.then(community.comp_decoder())
  use creator <- decode.optional_field(
    "profiles",
    #("", ""),
    decode.one_of(
      {
        use handle <- decode.optional_field(
          "handle",
          "",
          decode.one_of(decode.string, [decode.success("")]),
        )
        use name <- decode.optional_field("display_name", "", decode.string)
        decode.success(#(handle, name))
      },
      [decode.success(#("", ""))],
    ),
  )
  decode.success(Row(comp:, handle: creator.0, name: creator.1))
}

fn id_list(body: String) -> Result(List(String), supabase.AuthError) {
  json.parse(body, decode.list(decode.at(["comp_id"], decode.string)))
  |> result.replace_error(supabase.BadResponse)
}

/// Comp ids the player has liked or bookmarked; empty for visitors and on
/// any failure (the list still loads, just without the marks).
fn marks(sender: Sender, viewer: Viewer, table: String) -> List(String) {
  case viewer.session {
    None -> []
    Some(s) ->
      supabase.rest(
        sender,
        viewer.sb,
        viewer.token,
        "GET",
        table <> "?select=comp_id&limit=1000&user_id=eq." <> s.user_id,
        "",
        "",
      )
      |> result.try(id_list)
      |> result.unwrap([])
  }
}

fn listings(
  conn: Connection,
  sender: Sender,
  viewer: Viewer,
  rows: List(Row),
) -> Result(List(Listing), #(Int, Json)) {
  let liked = marks(sender, viewer, "comp_likes")
  let bookmarked = marks(sender, viewer, "comp_bookmarks")
  use placements <- result.map(
    community_stats_sql.placements(
      conn,
      list.map(rows, fn(r) { r.comp.draft.core_unit_ids }),
    )
    |> result.replace_error(web.error(
      500,
      "Couldn't read your local match history.",
    )),
  )
  list.map2(rows, placements, fn(r, p) {
    Listing(
      comp: r.comp,
      creator_handle: r.handle,
      creator_name: r.name,
      liked: list.contains(liked, r.comp.id),
      bookmarked: list.contains(bookmarked, r.comp.id),
      played: community.played_from_placements(p),
    )
  })
}

fn listed(items: List(Listing)) -> #(Int, Json) {
  #(200, json.object([#("comps", json.array(items, community.encode_listing))]))
}

fn fetch_rows(
  sender: Sender,
  viewer: Viewer,
  path: String,
) -> Result(List(Row), #(Int, Json)) {
  case supabase.rest(sender, viewer.sb, viewer.token, "GET", path, "", "") {
    Error(e) -> Error(web.db_read_error(e))
    Ok(body) ->
      json.parse(body, decode.list(row_decoder()))
      |> result.replace_error(web.db_read_error(supabase.BadResponse))
  }
}

/// Ids of the comps with the most likes in the last week, best first.
fn trending_ids(sender: Sender, viewer: Viewer) -> Result(List(String), Nil) {
  supabase.rest(
    sender,
    viewer.sb,
    viewer.token,
    "POST",
    "rpc/trending_comps",
    "",
    "{\"days\":7,\"max_rows\":50}",
  )
  |> result.try(id_list)
  |> result.replace_error(Nil)
}

fn position(ids: List(String), id: String) -> Int {
  ids
  |> list.index_map(fn(x, i) { #(x, i) })
  |> list.key_find(id)
  |> result.unwrap(list.length(ids))
}

pub fn browse(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  filters: Filters,
  now: Int,
) -> #(Int, Json) {
  use viewer <- with_viewer(conn, cfg, sender, now)
  // Comps liked this week are asked for by id, so one with few lifetime
  // likes is not cut off by the most-liked page below.
  let trending = case filters.sort {
    community.Trending ->
      trending_ids(sender, viewer)
      |> result.map(list.filter(_, web.valid_id))
    _ -> Error(Nil)
  }
  let trending_rows = case trending {
    Ok([_, ..] as ids) ->
      fetch_rows(sender, viewer, filtered_path(filters, ids))
      |> result.unwrap([])
    _ -> []
  }
  case fetch_rows(sender, viewer, browse_path(filters)) {
    Error(failure) -> failure
    Ok(rows) -> {
      let rows =
        list.append(trending_rows, rows)
        |> list.fold([], fn(seen: List(Row), row: Row) {
          case list.any(seen, fn(r) { r.comp.id == row.comp.id }) {
            True -> seen
            False -> [row, ..seen]
          }
        })
        |> list.reverse
      case listings(conn, sender, viewer, rows) {
        Error(failure) -> failure
        Ok(items) ->
          listed(case filters.sort {
            community.MostPlayed ->
              list.sort(items, fn(a, b) {
                int.compare(b.played.games, a.played.games)
              })
            community.Trending ->
              case trending {
                // Comps liked this week first, in trend order; the rest keep
                // their most-liked order. `list.sort` is stable.
                Ok(ids) ->
                  list.sort(items, fn(a, b) {
                    int.compare(
                      position(ids, a.comp.id),
                      position(ids, b.comp.id),
                    )
                  })
                Error(Nil) -> items
              }
            _ -> items
          })
      }
    }
  }
}

/// The player's bookmarked comps, newest bookmark first.
pub fn bookmarks(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_player(conn, cfg, sender, now)
  let viewer = Viewer(sb, s.access_token, Some(s))
  let ids =
    supabase.rest(
      sender,
      sb,
      s.access_token,
      "GET",
      "comp_bookmarks?select=comp_id&order=created_at.desc&limit=200&user_id=eq."
        <> s.user_id,
      "",
      "",
    )
  case ids {
    Error(e) -> web.db_read_error(e)
    Ok(body) ->
      case id_list(body) {
        Error(e) -> web.db_read_error(e)
        Ok([]) -> listed([])
        Ok(ids) ->
          case
            fetch_rows(
              sender,
              viewer,
              "comps?id=in.("
                <> string.join(list.filter(ids, web.valid_id), ",")
                <> ")&"
                <> web.select
                <> ","
                <> string.replace(creator_select, "!inner", ""),
            )
          {
            Error(failure) -> failure
            Ok(rows) ->
              case listings(conn, sender, viewer, rows) {
                Error(failure) -> failure
                Ok(items) ->
                  items
                  |> list.sort(fn(a, b) {
                    int.compare(
                      position(ids, a.comp.id),
                      position(ids, b.comp.id),
                    )
                  })
                  |> listed
              }
          }
      }
  }
}

pub type Mark {
  Like
  Bookmark
}

fn mark_table(mark: Mark) -> String {
  case mark {
    Like -> "comp_likes"
    Bookmark -> "comp_bookmarks"
  }
}

/// Adds or removes the player's like or bookmark. Doing either twice is
/// fine: the result is the state asked for.
pub fn set_mark(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  mark: Mark,
  comp_id: String,
  on: Bool,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_player(conn, cfg, sender, now)
  case web.valid_id(comp_id) {
    False -> web.error(404, "Comp not found.")
    True -> {
      let table = mark_table(mark)
      let sent = case on {
        True ->
          supabase.rest(
            sender,
            sb,
            s.access_token,
            "POST",
            table <> "?on_conflict=user_id,comp_id",
            "resolution=ignore-duplicates",
            json.to_string(json.object([#("comp_id", json.string(comp_id))])),
          )
        False ->
          supabase.rest(
            sender,
            sb,
            s.access_token,
            "DELETE",
            table <> "?comp_id=eq." <> comp_id <> "&user_id=eq." <> s.user_id,
            "",
            "",
          )
      }
      case sent, mark {
        Ok(_), _ -> #(200, json.object([#("on", json.bool(on))]))
        // The database refuses likes on your own comp and on comps you
        // can't open.
        Error(supabase.Rejected(code: "42501", ..)), Like ->
          web.error(403, "You can't like this comp.")
        Error(e), _ -> web.db_error(e)
      }
    }
  }
}

fn shared_rows(
  sender: Sender,
  viewer: Viewer,
  comp_id: String,
) -> Result(List(Row), #(Int, Json)) {
  // `shared_comp` also returns link-only comps, which table reads never do.
  use rows <- result.map(fetch_rows(
    sender,
    viewer,
    "rpc/shared_comp?target="
      <> comp_id
      <> "&"
      <> web.select
      <> ","
      <> string.replace(creator_select, "!inner", ""),
  ))
  list.map(rows, fn(row) {
    case row.comp.draft.guide == community.empty_guide() {
      False -> row
      True -> Row(..row, comp: with_shared_guide(sender, viewer, row.comp))
    }
  })
}

/// A link-only comp's guide can't be read from the guides table by anyone
/// but its author, so it is asked for through `shared_comp_guide`.
fn with_shared_guide(sender: Sender, viewer: Viewer, comp: Comp) -> Comp {
  let guide =
    supabase.rest(
      sender,
      viewer.sb,
      viewer.token,
      "GET",
      "rpc/shared_comp_guide?target=" <> comp.id,
      "",
      "",
    )
    |> result.replace_error(Nil)
    |> result.try(fn(body) {
      json.parse(body, decode.list(community.guide_decoder()))
      |> result.replace_error(Nil)
    })
  case guide {
    Ok([guide, ..]) ->
      community.Comp(..comp, draft: community.Draft(..comp.draft, guide:))
    _ -> comp
  }
}

/// The comps on the study group shelf, newest first. A comp that was
/// deleted or made private since it was added is taken off the shelf.
pub fn group_comps(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
) -> #(Int, Json) {
  use viewer <- with_viewer(conn, cfg, sender, now)
  case group_comps_store.list(conn) {
    Error(_) -> web.error(500, "Couldn't read the group's comps.")
    Ok(ids) -> {
      let ids = list.filter(ids, web.valid_id)
      // Public comps and the player's own come back in one read, guides
      // included; only link-only comps are then asked for one at a time.
      let batch = case ids {
        [] -> Ok([])
        _ ->
          fetch_rows(
            sender,
            viewer,
            "comps?id=in.("
              <> string.join(ids, ",")
              <> ")&is_hidden=eq.false&"
              <> web.select
              <> ","
              <> string.replace(creator_select, "!inner", ""),
          )
      }
      let rows = {
        use listed_rows <- result.try(batch)
        list.try_map(ids, fn(id) {
          case list.find(listed_rows, fn(row) { row.comp.id == id }) {
            Ok(row) -> Ok([row])
            Error(Nil) -> {
              use rows <- result.map(shared_rows(sender, viewer, id))
              // The comp service says it is gone or private: drop the
              // code so it stops taking up room on the shelf. A visitor
              // (signed out, or a session that could not refresh) cannot
              // see the player's own private comps, so only a signed-in
              // read may drop a code.
              case rows, viewer.session {
                [], Some(_) -> {
                  let _ = group_comps_store.remove(conn, id)
                  Nil
                }
                _, _ -> Nil
              }
              rows
            }
          }
        })
      }
      case rows {
        Error(failure) -> failure
        Ok(rows) ->
          case listings(conn, sender, viewer, list.flatten(rows)) {
            Error(failure) -> failure
            Ok(items) -> listed(items)
          }
      }
    }
  }
}

/// Adds a comp to the group shelf by its share code. The comp has to be
/// one this player can open.
pub fn add_group_comp(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  comp_id: String,
  now: Int,
) -> #(Int, Json) {
  case web.valid_id(comp_id) {
    False -> web.error(400, "That isn't a comp share code.")
    True -> {
      use viewer <- with_viewer(conn, cfg, sender, now)
      let full = case group_comps_store.list(conn) {
        Ok(ids) ->
          Ok(
            list.length(ids) >= group_comps_store.max_comps
            && !list.contains(ids, comp_id),
          )
        Error(_) -> Error(web.error(500, "Couldn't read the group's comps."))
      }
      case full, shared_rows(sender, viewer, comp_id) {
        Error(failure), _ -> failure
        Ok(True), _ ->
          web.error(409, "The group shelf is full. Remove a comp first.")
        _, Error(failure) -> failure
        _, Ok([]) ->
          web.error(
            404,
            "No comp with that share code. It may be private or deleted.",
          )
        _, Ok(_) ->
          case group_comps_store.add(conn, comp_id, now) {
            Ok(Nil) -> #(200, json.object([#("on", json.bool(True))]))
            Error(_) -> web.error(500, "Couldn't save the comp to the group.")
          }
      }
    }
  }
}

pub fn remove_group_comp(conn: Connection, comp_id: String) -> #(Int, Json) {
  case web.valid_id(comp_id), group_comps_store.remove(conn, comp_id) {
    False, _ -> web.error(400, "That isn't a comp share code.")
    True, Ok(Nil) -> #(200, json.object([#("on", json.bool(False))]))
    True, Error(_) -> web.error(500, "Couldn't remove the comp.")
  }
}

pub fn handle_group_comps(conn: Connection, cfg: Config) -> Response {
  web.reply(group_comps(conn, cfg, supabase.live_sender, now_unix()))
}

pub fn handle_add_group_comp(
  conn: Connection,
  cfg: Config,
  comp_id: String,
) -> Response {
  web.reply(add_group_comp(conn, cfg, supabase.live_sender, comp_id, now_unix()))
}

pub fn handle_remove_group_comp(conn: Connection, comp_id: String) -> Response {
  web.reply(remove_group_comp(conn, comp_id))
}

pub fn handle_browse(req: Request, conn: Connection, cfg: Config) -> Response {
  web.reply(browse(
    conn,
    cfg,
    supabase.live_sender,
    filters_from_query(wisp.get_query(req)),
    now_unix(),
  ))
}

pub fn handle_bookmarks(conn: Connection, cfg: Config) -> Response {
  web.reply(bookmarks(conn, cfg, supabase.live_sender, now_unix()))
}

pub fn handle_mark(
  conn: Connection,
  cfg: Config,
  mark: Mark,
  comp_id: String,
  on: Bool,
) -> Response {
  web.reply(set_mark(
    conn,
    cfg,
    supabase.live_sender,
    mark,
    comp_id,
    on,
    now_unix(),
  ))
}
