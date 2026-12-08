//// Browse, likes and bookmarks, offline: the comp service is a fake sender.

import account/supabase.{type Request}
import config
import db/account_store
import db/community_stats_sql
import db/migrate
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{Some}
import gleam/string
import gleeunit/should
import hexglass/community
import sqlight
import web/browse.{Filters}

const comp_a = "0b0e7a52-5d1c-4c57-9b8e-3f6f0f0a1c11"

const comp_b = "0b0e7a52-5d1c-4c57-9b8e-3f6f0f0a1c22"

const user = "5f0c1d1e-0000-4000-8000-000000000001"

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn signed_in(conn: sqlight.Connection) -> sqlight.Connection {
  let assert Ok(Nil) =
    account_store.put(
      conn,
      account_store.Session(
        user_id: user,
        email: "a@example.com",
        access_token: "access-1",
        refresh_token: "refresh-1",
        expires_at: 100_000,
        handle: "Lumen",
        display_name: "Lumen",
      ),
    )
  conn
}

fn cfg() -> config.Config {
  config.Config(
    ..config.local(),
    supabase: Some(config.Supabase("https://project.example", "anon-key")),
  )
}

fn comp_row(id: String, name: String, core: String, likes: Int) -> String {
  "{\"id\":\""
  <> id
  <> "\",\"owner_id\":\"9f0c1d1e-0000-4000-8000-000000000009\",\"name\":\""
  <> name
  <> "\",\"set_number\":19,\"patch\":\"19.1\",\"archetype\":\"fast_8\",\"primary_trait_id\":\"TFT19_Jazz\",\"primary_carry_id\":\""
  <> core
  <> "\",\"units\":[{\"unit_id\":\""
  <> core
  <> "\",\"role\":\"carry\",\"star_target\":2,\"item_ids\":[]}],\"traits\":[],\"core_unit_ids\":[\""
  <> core
  <> "\"],\"visibility\":\"public\",\"like_count\":"
  <> string.inspect(likes)
  <> ",\"guide\":null,\"profiles\":{\"handle\":\"Bunny\",\"display_name\":\"Bunny M\"}}"
}

fn rows() -> String {
  "["
  <> comp_row(comp_a, "Jazz Ahri", "TFT19_Ahri", 9)
  <> ","
  <> comp_row(comp_b, "Neeko Reroll", "TFT19_Neeko", 2)
  <> "]"
}

/// Answers by "METHOD url-fragment" and records every call.
fn sender(
  routes: List(#(String, #(Int, String))),
  seen: fn(Request) -> Nil,
) -> supabase.Sender {
  fn(req: Request) {
    seen(req)
    list.find_map(routes, fn(route) {
      case string.split_once(route.0, " ") {
        Ok(#(method, fragment)) ->
          case req.method == method && string.contains(req.url, fragment) {
            True -> Ok(route.1)
            False -> Error(Nil)
          }
        Error(Nil) -> Error(Nil)
      }
    })
  }
}

fn quiet(_: Request) -> Nil {
  Nil
}

fn filters() -> browse.Filters {
  Filters(community.MostLiked, "", "", "", "", "")
}

fn names(reply: #(Int, json.Json)) -> List(String) {
  let assert Ok(names) =
    json.parse(
      json.to_string(reply.1),
      decode.at(
        ["comps"],
        decode.list(decode.at(["comp", "name"], decode.string)),
      ),
    )
  names
}

fn listings(reply: #(Int, json.Json)) -> List(community.Listing) {
  let assert Ok(items) =
    json.parse(
      json.to_string(reply.1),
      decode.at(["comps"], decode.list(community.listing_decoder())),
    )
  items
}

fn bearer(req: Request) -> String {
  case list.key_find(req.headers, "authorization") {
    Ok(v) -> v
    Error(Nil) -> ""
  }
}

pub fn the_query_only_asks_for_public_unhidden_comps_test() {
  let path = browse.browse_path(filters())
  string.contains(path, "visibility=eq.public") |> should.be_true
  string.contains(path, "is_hidden=eq.false") |> should.be_true
  string.contains(path, "order=like_count.desc") |> should.be_true
}

pub fn filters_are_added_and_unsafe_values_are_ignored_test() {
  let path =
    browse.browse_path(Filters(
      community.Newest,
      "TFT19_Ahri",
      "Bunny",
      "19.1",
      "fast_8",
      "jazz ahri",
    ))
  string.contains(path, "unit_ids=cs.%7BTFT19_Ahri%7D") |> should.be_true
  string.contains(path, "profiles.handle=eq.Bunny") |> should.be_true
  string.contains(path, "patch=eq.19.1") |> should.be_true
  string.contains(path, "archetype=eq.fast_8") |> should.be_true
  string.contains(path, "name=ilike.*jazz%20ahri*") |> should.be_true
  string.contains(path, "order=created_at.desc") |> should.be_true

  // Anything that could add a clause of its own never reaches the query.
  let hostile =
    browse.browse_path(Filters(
      community.MostLiked,
      "x}&visibility=eq.private",
      "a&is_hidden=eq.true",
      "19.1&select=*",
      "nonsense",
      "*)&or=(owner_id.eq.1",
    ))
  string.contains(hostile, "private") |> should.be_false
  string.contains(hostile, "is_hidden=eq.true") |> should.be_false
  string.contains(hostile, "unit_ids") |> should.be_false
  string.contains(hostile, "archetype=") |> should.be_false
  string.contains(hostile, "name=ilike.*or%20owneridq1*") |> should.be_false
  string.contains(hostile, "(owner_id") |> should.be_false
}

pub fn visitors_browse_with_the_publishable_key_test() {
  let reply =
    browse.browse(
      db(),
      cfg(),
      sender([#("GET /rest/v1/comps?", #(200, rows()))], fn(req) {
        bearer(req) |> should.equal("Bearer anon-key")
        string.ends_with(
          req.url,
          "&select=*,guide:comp_guides(*),profiles!comps_owner_id_fkey!inner(handle,display_name)",
        )
        |> should.be_true
      }),
      filters(),
      1000,
    )
  reply.0 |> should.equal(200)
  names(reply) |> should.equal(["Jazz Ahri", "Neeko Reroll"])
  let assert [first, ..] = listings(reply)
  first.creator_handle |> should.equal("Bunny")
  first.liked |> should.be_false
  first.played |> should.equal(community.never_played)
}

pub fn browse_reports_postgrest_rejections_as_read_failures_test() {
  let #(status, body) =
    browse.browse(
      db(),
      cfg(),
      sender(
        [
          #(
            "GET /rest/v1/comps?",
            #(
              300,
              "{\"code\":\"PGRST201\",\"message\":\"Could not embed because more than one relationship was found for 'comps' and 'profiles'\"}",
            ),
          ),
        ],
        quiet,
      ),
      filters(),
      1000,
    )
  status |> should.equal(502)
  json.to_string(body)
  |> should.equal("{\"error\":\"Couldn't load comps. Try again.\"}")
}

pub fn a_signed_in_player_sees_their_likes_and_bookmarks_test() {
  let reply =
    browse.browse(
      signed_in(db()),
      cfg(),
      sender(
        [
          #("GET /rest/v1/comps?", #(200, rows())),
          #(
            "GET /rest/v1/comp_likes",
            #(200, "[{\"comp_id\":\"" <> comp_b <> "\"}]"),
          ),
          #(
            "GET /rest/v1/comp_bookmarks",
            #(200, "[{\"comp_id\":\"" <> comp_a <> "\"}]"),
          ),
        ],
        fn(req) { bearer(req) |> should.equal("Bearer access-1") },
      ),
      filters(),
      1000,
    )
  listings(reply)
  |> list.map(fn(l) { #(l.comp.draft.name, l.liked, l.bookmarked) })
  |> should.equal([
    #("Jazz Ahri", False, True),
    #("Neeko Reroll", True, False),
  ])
}

fn seed_matches(conn: sqlight.Connection) -> Nil {
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at, queue_id, is_demo) VALUES
        ('M1', 'p1', '19.1', 3, 1, 'public_riot', 100, 1100, 0),
        ('M2', 'p1', '19.1', 3, 6, 'public_riot', 200, 1100, 0),
        ('M3', 'p2', '19.1', 3, 2, 'public_riot', 300, 1100, 0),
        ('D1', 'p3', '19.1', 3, 1, 'public_riot', 400, 1100, 1);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
        ('M1', 'p1', 'TFT19_Neeko', 3, 3),
        ('M1', 'p1', 'TFT19_Ahri', 2, 0),
        ('M2', 'p1', 'TFT19_Neeko', 3, 3),
        ('M3', 'p2', 'TFT19_Neeko', 2, 3),
        ('D1', 'p3', 'TFT19_Neeko', 2, 3);",
      conn,
    )
  Nil
}

pub fn a_board_counts_only_when_it_has_every_core_champion_test() {
  let conn = db()
  seed_matches(conn)
  let assert Ok(found) =
    community_stats_sql.placements(conn, [
      ["TFT19_Neeko"],
      ["TFT19_Neeko", "TFT19_Ahri"],
      ["TFT19_Sona"],
      [],
    ])
  // Demo rows never count; an empty core matches nothing.
  list.map(
    found,
    list.sort(_, fn(a, b) {
      string.compare(string.inspect(a), string.inspect(b))
    }),
  )
  |> should.equal([[1, 2, 6], [1], [], []])
}

pub fn most_played_sorts_by_synced_games_test() {
  let conn = db()
  seed_matches(conn)
  let reply =
    browse.browse(
      conn,
      cfg(),
      sender([#("GET /rest/v1/comps?", #(200, rows()))], quiet),
      Filters(..filters(), sort: community.MostPlayed),
      1000,
    )
  let assert [first, second] = listings(reply)
  first.comp.draft.name |> should.equal("Neeko Reroll")
  first.played |> should.equal(community.Played(3, 3.0, 2.0 /. 3.0, 1.0 /. 3.0))
  second.played.games |> should.equal(1)
}

pub fn trending_puts_this_weeks_likes_first_test() {
  let reply =
    browse.browse(
      db(),
      cfg(),
      sender(
        [
          #("GET /rest/v1/comps?", #(200, rows())),
          #(
            "POST /rest/v1/rpc/trending_comps",
            #(200, "[{\"comp_id\":\"" <> comp_b <> "\",\"recent_likes\":4}]"),
          ),
        ],
        quiet,
      ),
      Filters(..filters(), sort: community.Trending),
      1000,
    )
  names(reply) |> should.equal(["Neeko Reroll", "Jazz Ahri"])
}

pub fn trending_falls_back_to_most_liked_when_the_ranking_fails_test() {
  let reply =
    browse.browse(
      db(),
      cfg(),
      sender([#("GET /rest/v1/comps?", #(200, rows()))], quiet),
      Filters(..filters(), sort: community.Trending),
      1000,
    )
  names(reply) |> should.equal(["Jazz Ahri", "Neeko Reroll"])
}

pub fn liking_needs_a_signed_in_account_test() {
  let reply =
    browse.set_mark(
      db(),
      cfg(),
      sender([], fn(_) { should.fail() }),
      browse.Like,
      comp_a,
      True,
      1000,
    )
  reply.0 |> should.equal(401)
}

pub fn a_malformed_id_never_reaches_the_comp_service_test() {
  let reply =
    browse.set_mark(
      signed_in(db()),
      cfg(),
      sender([], fn(_) { should.fail() }),
      browse.Bookmark,
      "1&user_id=neq.x",
      False,
      1000,
    )
  reply.0 |> should.equal(404)
}

pub fn liking_and_unliking_run_as_the_player_test() {
  let conn = signed_in(db())
  let on =
    browse.set_mark(
      conn,
      cfg(),
      sender([#("POST /rest/v1/comp_likes", #(201, ""))], fn(req) {
        bearer(req) |> should.equal("Bearer access-1")
        string.contains(req.body, comp_a) |> should.be_true
        // The database fills in who liked it; the app never sends a user.
        string.contains(req.body, "user_id") |> should.be_false
      }),
      browse.Like,
      comp_a,
      True,
      1000,
    )
  on.0 |> should.equal(200)
  let off =
    browse.set_mark(
      conn,
      cfg(),
      sender([#("DELETE /rest/v1/comp_bookmarks", #(204, ""))], fn(req) {
        string.contains(req.url, "comp_id=eq." <> comp_a) |> should.be_true
        string.contains(req.url, "user_id=eq." <> user) |> should.be_true
      }),
      browse.Bookmark,
      comp_a,
      False,
      1000,
    )
  off.0 |> should.equal(200)
}

pub fn liking_your_own_comp_is_refused_readably_test() {
  let reply =
    browse.set_mark(
      signed_in(db()),
      cfg(),
      sender(
        [
          #(
            "POST /rest/v1/comp_likes",
            #(
              403,
              "{\"code\":\"42501\",\"message\":\"new row violates row-level security policy\"}",
            ),
          ),
        ],
        quiet,
      ),
      browse.Like,
      comp_a,
      True,
      1000,
    )
  reply.0 |> should.equal(403)
  string.contains(json.to_string(reply.1), "can't like this comp")
  |> should.be_true
}

pub fn bookmarks_come_back_newest_first_test() {
  let reply =
    browse.bookmarks(
      signed_in(db()),
      cfg(),
      sender(
        [
          #(
            "GET /rest/v1/comp_bookmarks?select=comp_id&order",
            #(
              200,
              "[{\"comp_id\":\""
                <> comp_b
                <> "\"},{\"comp_id\":\""
                <> comp_a
                <> "\"}]",
            ),
          ),
          #(
            "GET /rest/v1/comps?id=in.("
              <> comp_b
              <> ","
              <> comp_a
              <> ")&select=*,guide:comp_guides(*),profiles!comps_owner_id_fkey(handle,display_name)",
            #(200, rows()),
          ),
          #("GET /rest/v1/comp_", #(200, "[]")),
        ],
        quiet,
      ),
      1000,
    )
  names(reply) |> should.equal(["Neeko Reroll", "Jazz Ahri"])
}

pub fn browse_is_off_without_a_comp_service_test() {
  let reply =
    browse.browse(db(), config.local(), sender([], quiet), filters(), 1000)
  reply.0 |> should.equal(503)
}

pub fn a_link_only_comp_joins_the_group_shelf_by_share_code_test() {
  let conn = db()
  let shared =
    sender(
      [
        #(
          "GET /rest/v1/rpc/shared_comp?target="
            <> comp_a
            <> "&select=*,guide:comp_guides(*),profiles!comps_owner_id_fkey(handle,display_name)",
          #(200, "[" <> comp_row(comp_a, "Jazz Ahri", "TFT19_Ahri", 9) <> "]"),
        ),
        #("GET /rest/v1/rpc/shared_comp", #(200, "[]")),
        #("GET /rest/v1/comps?id=in.", #(200, "[]")),
      ],
      quiet,
    )
  browse.add_group_comp(conn, cfg(), shared, comp_a, 1000).0
  |> should.equal(200)
  // Adding it twice is fine and keeps one copy.
  browse.add_group_comp(conn, cfg(), shared, comp_a, 1001).0
  |> should.equal(200)
  // A private or deleted comp is refused and never stored.
  browse.add_group_comp(conn, cfg(), shared, comp_b, 1002).0
  |> should.equal(404)
  browse.add_group_comp(conn, cfg(), shared, "not-a-code", 1003).0
  |> should.equal(400)
  names(browse.group_comps(conn, cfg(), shared, 1004))
  |> should.equal(["Jazz Ahri"])

  browse.remove_group_comp(conn, comp_a).0 |> should.equal(200)
  names(browse.group_comps(conn, cfg(), shared, 1005)) |> should.equal([])
}

pub fn a_comp_deleted_after_sharing_drops_off_the_group_shelf_test() {
  let conn = signed_in(db())
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO group_comps (comp_id, added_at) VALUES ('"
        <> comp_a
        <> "', 1), ('"
        <> comp_b
        <> "', 2)",
      conn,
    )
  let reply =
    browse.group_comps(
      conn,
      cfg(),
      sender(
        [
          #(
            "GET /rest/v1/rpc/shared_comp?target=" <> comp_b,
            #(
              200,
              "[" <> comp_row(comp_b, "Neeko Reroll", "TFT19_Neeko", 2) <> "]",
            ),
          ),
          #("GET /rest/v1/rpc/shared_comp", #(200, "[]")),
          #("GET /rest/v1/comps?id=in.", #(200, "[]")),
        ],
        quiet,
      ),
      1000,
    )
  names(reply) |> should.equal(["Neeko Reroll"])
}

pub fn a_name_with_punctuation_still_finds_the_comp_test() {
  let path =
    browse.browse_path(Filters(
      community.MostLiked,
      "",
      "",
      "",
      "",
      "K/DA Neeko",
    ))
  string.contains(path, "name=ilike.*K*DA%20Neeko*") |> should.be_true
  // Only punctuation is no search at all.
  browse.browse_path(Filters(community.MostLiked, "", "", "", "", "//"))
  |> string.contains("name=")
  |> should.be_false
}

pub fn a_trending_comp_outside_the_most_liked_page_is_still_listed_test() {
  let rising = "0b0e7a52-5d1c-4c57-9b8e-3f6f0f0a1c33"
  let reply =
    browse.browse(
      db(),
      cfg(),
      sender(
        [
          #(
            "POST /rest/v1/rpc/trending_comps",
            #(200, "[{\"comp_id\":\"" <> rising <> "\",\"recent_likes\":4}]"),
          ),
          #(
            "GET /rest/v1/comps?id=in.(" <> rising <> ")",
            #(200, "[" <> comp_row(rising, "Rising Idea", "TFT19_Vi", 1) <> "]"),
          ),
          #("GET /rest/v1/comps?", #(200, rows())),
        ],
        quiet,
      ),
      Filters(..filters(), sort: community.Trending),
      1000,
    )
  names(reply) |> should.equal(["Rising Idea", "Jazz Ahri", "Neeko Reroll"])
}

pub fn a_link_only_comps_guide_is_read_through_its_share_code_test() {
  let conn = db()
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO group_comps (comp_id, added_at) VALUES ('"
        <> comp_a
        <> "', 10)",
      conn,
    )
  let reply =
    browse.group_comps(
      conn,
      cfg(),
      sender(
        [
          #(
            "GET /rest/v1/rpc/shared_comp_guide?target=" <> comp_a,
            #(
              200,
              "[{\"comp_id\":\""
                <> comp_a
                <> "\",\"tempo_window\":\"Roll at 4-1\"}]",
            ),
          ),
          #(
            "GET /rest/v1/rpc/shared_comp?target=" <> comp_a,
            #(200, "[" <> comp_row(comp_a, "Jazz Ahri", "TFT19_Ahri", 4) <> "]"),
          ),
          #("GET /rest/v1/comps?id=in.", #(200, "[]")),
        ],
        quiet,
      ),
      1000,
    )
  string.contains(json.to_string(reply.1), "Roll at 4-1") |> should.be_true
}

pub fn the_shelf_reads_listed_comps_at_once_and_drops_dead_codes_test() {
  let conn = signed_in(db())
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO group_comps (comp_id, added_at) VALUES ('"
        <> comp_a
        <> "', 20), ('"
        <> comp_b
        <> "', 10)",
      conn,
    )
  let shared =
    sender(
      [
        #(
          "GET /rest/v1/comps?id=in.("
            <> comp_a
            <> ","
            <> comp_b
            <> ")&is_hidden=eq.false&select=*,guide:comp_guides(*),profiles!comps_owner_id_fkey(handle,display_name)",
          #(200, "[" <> comp_row(comp_a, "Jazz Ahri", "TFT19_Ahri", 4) <> "]"),
        ),
        // Asking for the listed comp one at a time would fail the read.
        #("GET /rest/v1/rpc/shared_comp?target=" <> comp_a, #(500, "{}")),
        #("GET /rest/v1/rpc/shared_comp", #(200, "[]")),
      ],
      quiet,
    )
  names(browse.group_comps(conn, cfg(), shared, 1000))
  |> should.equal(["Jazz Ahri"])
  // The dead code no longer counts towards the shelf limit.
  sqlight.query(
    "SELECT comp_id FROM group_comps",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
  |> should.equal(Ok([comp_a]))
}

pub fn a_visitor_read_keeps_codes_it_cannot_see_test() {
  // Signed out (or a session that could not refresh): the player's own
  // private comp reads as empty, but its code must stay on the shelf.
  let conn = db()
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO group_comps (comp_id, added_at) VALUES ('"
        <> comp_a
        <> "', 1)",
      conn,
    )
  let shared =
    sender(
      [
        #("GET /rest/v1/comps?id=in.", #(200, "[]")),
        #("GET /rest/v1/rpc/shared_comp", #(200, "[]")),
      ],
      quiet,
    )
  names(browse.group_comps(conn, cfg(), shared, 1000)) |> should.equal([])
  sqlight.query(
    "SELECT comp_id FROM group_comps",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
  |> should.equal(Ok([comp_a]))
}

pub fn a_failed_shelf_read_keeps_every_code_test() {
  let conn = signed_in(db())
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO group_comps (comp_id, added_at) VALUES ('"
        <> comp_a
        <> "', 1)",
      conn,
    )
  let failing =
    sender(
      [
        #("GET /rest/v1/comps?id=in.", #(503, "{}")),
        #("GET /rest/v1/rpc/shared_comp", #(200, "[]")),
      ],
      quiet,
    )
  { browse.group_comps(conn, cfg(), failing, 1000).0 >= 500 }
  |> should.be_true
  sqlight.query(
    "SELECT comp_id FROM group_comps",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
  |> should.equal(Ok([comp_a]))
}

pub fn a_malformed_bookmarks_reply_is_an_error_not_an_empty_list_test() {
  let reply =
    browse.bookmarks(
      signed_in(db()),
      cfg(),
      sender([#("GET /rest/v1/comp_bookmarks", #(200, "{\"oops\":1}"))], quiet),
      1000,
    )
  reply.0 |> should.equal(502)
}
