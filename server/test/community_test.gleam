//// The player's own comps, offline: the comp service is a fake sender.

import account/supabase.{type Request}
import config
import db/account_store
import db/migrate
import gleam/json
import gleam/option.{Some}
import gleam/string
import gleeunit/should
import hexglass/community.{CompUnit, Draft}
import sqlight
import web/community as web

const comp_id = "0b0e7a52-5d1c-4c57-9b8e-3f6f0f0a1c11"

fn db() -> sqlight.Connection {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  conn
}

fn signed_in_db() -> sqlight.Connection {
  let conn = db()
  let assert Ok(Nil) =
    account_store.put(
      conn,
      account_store.Session(
        user_id: "5f0c1d1e-0000-4000-8000-000000000001",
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

fn draft() -> community.Draft {
  Draft(
    name: "Jazz Ahri",
    set_number: 19,
    patch: "19.1",
    archetype: "fast_8",
    primary_trait_id: "TFT19_Jazz",
    primary_carry_id: "TFT19_Ahri",
    units: [CompUnit("TFT19_Ahri", "carry", 2, ["TFT_Item_JeweledGauntlet"])],
    traits: [#("TFT19_Jazz", 1)],
    core_unit_ids: ["TFT19_Ahri"],
    visibility: community.Public,
    guide: community.Guide(..community.empty_guide(), tips: ["Roll at 8."]),
  )
}

fn body(d: community.Draft) -> String {
  json.to_string(community.encode_draft(d))
}

fn row() -> String {
  "[{\"id\":\""
  <> comp_id
  <> "\",\"owner_id\":\"5f0c1d1e-0000-4000-8000-000000000001\",\"name\":\"Jazz Ahri\",\"set_number\":19,\"patch\":\"19.1\",\"archetype\":\"fast_8\",\"primary_trait_id\":\"TFT19_Jazz\",\"primary_carry_id\":\"TFT19_Ahri\",\"units\":[{\"unit_id\":\"TFT19_Ahri\",\"role\":\"carry\",\"star_target\":2,\"item_ids\":[\"TFT_Item_JeweledGauntlet\"]}],\"traits\":[{\"trait_id\":\"TFT19_Jazz\",\"units\":1}],\"core_unit_ids\":[\"TFT19_Ahri\"],\"visibility\":\"public\",\"like_count\":0}]"
}

/// Answers by "METHOD url-fragment"; anything else is a network failure.
fn sender(routes: List(#(String, #(Int, String)))) -> supabase.Sender {
  fn(req: Request) { find(routes, req.method <> " " <> req.url) }
}

fn find(
  routes: List(#(String, #(Int, String))),
  call: String,
) -> Result(#(Int, String), Nil) {
  case routes {
    [] -> Error(Nil)
    [#(pattern, answer), ..rest] ->
      case string.split_once(pattern, " ") {
        Ok(#(method, fragment)) ->
          case
            string.starts_with(call, method <> " ")
            && string.contains(call, fragment)
          {
            True -> Ok(answer)
            False -> find(rest, call)
          }
        Error(Nil) -> find(rest, call)
      }
  }
}

pub fn saving_needs_a_signed_in_account_test() {
  let #(status, _) = web.create(db(), cfg(), sender([]), body(draft()), 1000)
  status |> should.equal(401)
  let #(off, _) =
    web.create(signed_in_db(), config.local(), sender([]), body(draft()), 1000)
  off |> should.equal(503)
}

pub fn invalid_drafts_never_reach_the_service_test() {
  let #(status, reply) =
    web.create(
      signed_in_db(),
      cfg(),
      sender([]),
      body(Draft(..draft(), core_unit_ids: [])),
      1000,
    )
  status |> should.equal(400)
  json.to_string(reply)
  |> string.contains("Mark at least one core champion")
  |> should.be_true
}

pub fn create_saves_the_comp_then_its_guide_test() {
  let #(status, reply) =
    web.create(
      signed_in_db(),
      cfg(),
      sender([
        #("POST /rest/v1/comps?", #(201, row())),
        #("POST /rest/v1/comp_guides", #(201, "")),
      ]),
      body(draft()),
      1000,
    )
  status |> should.equal(200)
  let text = json.to_string(reply)
  text |> string.contains(comp_id) |> should.be_true
  text |> string.contains("Roll at 8.") |> should.be_true
  text |> string.contains("\"written_for_patch\":\"19.1\"") |> should.be_true
  text |> string.contains("warning") |> should.be_false
  text |> string.contains("access-1") |> should.be_false
}

pub fn a_failed_guide_save_is_reported_with_the_saved_comp_test() {
  let #(status, reply) =
    web.create(
      signed_in_db(),
      cfg(),
      sender([#("POST /rest/v1/comps?", #(201, row()))]),
      body(draft()),
      1000,
    )
  status |> should.equal(200)
  let text = json.to_string(reply)
  text |> string.contains("the guide wasn't") |> should.be_true
  text |> string.contains(comp_id) |> should.be_true
}

pub fn the_comp_limit_is_explained_test() {
  let #(status, reply) =
    web.create(
      signed_in_db(),
      cfg(),
      sender([
        #("POST /rest/v1/comps?", #(
          400,
          "{\"code\":\"54000\",\"message\":\"comp limit reached\"}",
        )),
      ]),
      body(draft()),
      1000,
    )
  status |> should.equal(429)
  json.to_string(reply)
  |> string.contains("20 new comps a day")
  |> should.be_true
}

pub fn update_and_delete_only_touch_real_owned_ids_test() {
  let conn = signed_in_db()
  // Not a UUID: never sent anywhere.
  let #(bad, _) =
    web.update(conn, cfg(), sender([]), "1&owner_id=neq.x", body(draft()), 1000)
  bad |> should.equal(404)
  let #(bad_delete, _) = web.delete(conn, cfg(), sender([]), "abc", 1000)
  bad_delete |> should.equal(404)
  // The database returned no row: someone else's comp, or deleted.
  let #(missing, _) =
    web.update(
      conn,
      cfg(),
      sender([#("POST /rest/v1/rpc/update_comp_and_guide", #(200, "[]"))]),
      comp_id,
      body(draft()),
      1000,
    )
  missing |> should.equal(404)
  let #(gone, _) =
    web.delete(
      conn,
      cfg(),
      sender([#("DELETE /rest/v1/comps?id=eq." <> comp_id, #(200, "[]"))]),
      comp_id,
      1000,
    )
  gone |> should.equal(404)
  let #(ok, _) =
    web.delete(
      conn,
      cfg(),
      sender([
        #("DELETE /rest/v1/comps?id=eq." <> comp_id, #(
          200,
          "[{\"id\":\"" <> comp_id <> "\"}]",
        )),
      ]),
      comp_id,
      1000,
    )
  ok |> should.equal(200)
}

pub fn publishing_sends_the_comp_and_guide_in_one_request_test() {
  let conn = signed_in_db()
  let #(status, reply) =
    web.update(
      conn,
      cfg(),
      fn(req) {
        req.method |> should.equal("POST")
        string.ends_with(req.url, "/rest/v1/rpc/update_comp_and_guide")
        |> should.be_true
        string.contains(req.body, "\"target\":\"" <> comp_id <> "\"")
        |> should.be_true
        string.contains(req.body, "\"visibility\":\"public\"")
        |> should.be_true
        string.contains(req.body, "\"tips\":[\"Roll at 8.\"]")
        |> should.be_true
        Ok(#(200, row()))
      },
      comp_id,
      body(draft()),
      1000,
    )
  status |> should.equal(200)
  json.to_string(reply) |> string.contains("Roll at 8.") |> should.be_true
}

pub fn my_comps_lists_rows_with_their_guides_test() {
  let guide =
    "\"guide\":{\"comp_id\":\"" <> comp_id <> "\",\"tips\":[\"Roll at 8.\"]}"
  let embedded_guide = string.drop_end(row(), 2) <> "," <> guide <> "}]"
  let #(status, reply) =
    web.list_mine(
      signed_in_db(),
      cfg(),
      fn(req) {
        string.ends_with(req.url, "&select=*,guide:comp_guides(*)")
        |> should.be_true
        Ok(#(200, embedded_guide))
      },
      1000,
    )
  status |> should.equal(200)
  json.to_string(reply) |> string.contains("Jazz Ahri") |> should.be_true
  json.to_string(reply) |> string.contains("Roll at 8.") |> should.be_true
}

pub fn my_comps_uses_read_errors_for_rejected_requests_test() {
  let #(status, reply) =
    web.list_mine(
      signed_in_db(),
      cfg(),
      sender([
        #("GET /rest/v1/comps?owner_id=", #(400, "{\"code\":\"PGRST100\"}")),
      ]),
      1000,
    )
  status |> should.equal(502)
  json.to_string(reply)
  |> string.contains("Couldn't load comps")
  |> should.be_true
}
