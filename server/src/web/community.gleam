//// The signed-in player's own comps and guides, stored in the community
//// database. Every call runs as the player, so the database's row rules
//// decide what they can read and change; this module adds early, readable
//// errors and keeps the session token on the server.

import account/supabase.{
  type AuthError, type Sender, BadResponse, Network, Rejected,
}
import config.{type Config, type Supabase}
import db/account_store.{type Session}
import gleam/dynamic/decode
import gleam/json.{type Json}
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/community.{type Comp, type Draft}
import sqlight.{type Connection}
import web/account
import wisp.{type Request, type Response}

@external(erlang, "hexglass_http_ffi", "now_unix")
fn now_unix() -> Int

pub const select = "select=*,guide:comp_guides(*)"

pub fn error(status: Int, message: String) -> #(Int, Json) {
  #(status, json.object([#("error", json.string(message))]))
}

pub fn db_error(err: AuthError) -> #(Int, Json) {
  case err {
    Network ->
      error(
        502,
        "Couldn't reach the comp service. Your draft is still here; try again.",
      )
    BadResponse -> error(502, "The comp service sent an unexpected reply.")
    Rejected(status: 401, ..) -> error(401, "Sign in again to save comps.")
    Rejected(status: 429, ..) ->
      error(429, "Too many requests. Wait a minute and try again.")
    Rejected(code: "54000", ..) ->
      error(
        429,
        "You've reached the comp limit (20 new comps a day, 200 in total).",
      )
    Rejected(code: "22023", ..) | Rejected(code: "23514", ..) ->
      error(400, "The comp didn't pass the database's checks.")
    Rejected(code: "42501", ..) ->
      error(403, "You can only change your own comps.")
    Rejected(..) -> error(400, "Couldn't save the comp.")
  }
}

pub fn db_read_error(err: AuthError) -> #(Int, Json) {
  case err {
    Network -> error(502, "Couldn't reach the comp service. Try again.")
    BadResponse -> error(502, "The comp service sent an unexpected reply.")
    Rejected(status: 401, ..) -> error(401, "Sign in again to load comps.")
    Rejected(status: 403, ..) ->
      error(403, "You don't have access to these comps.")
    Rejected(status: 429, ..) ->
      error(429, "Too many requests. Wait a minute and try again.")
    Rejected(..) -> error(502, "Couldn't load comps. Try again.")
  }
}

/// Comp ids are UUIDs; anything else never reaches a database URL.
pub fn valid_id(id: String) -> Bool {
  string.length(id) == 36
  && list.all(string.to_graphemes(id), string.contains(
    "0123456789abcdefABCDEF-",
    _,
  ))
}

fn with_session(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
  on_offline: fn(AuthError) -> #(Int, Json),
  next: fn(Supabase, Session) -> #(Int, Json),
) -> #(Int, Json) {
  case account.enabled(cfg) {
    None -> error(503, "Accounts are not set up on this install.")
    Some(sb) ->
      case account.current(conn, sender, sb, now) {
        Error(Nil) -> error(500, "Couldn't read the session on this machine.")
        Ok(account.SignedOut) -> error(401, "Sign in to create comps.")
        Ok(account.Offline(_)) -> on_offline(Network)
        Ok(account.Current(s)) -> next(sb, s)
      }
  }
}

fn one_comp(body: String) -> Result(Comp, AuthError) {
  case json.parse(body, decode.list(community.comp_decoder())) {
    Ok([c, ..]) -> Ok(c)
    _ -> Error(BadResponse)
  }
}

fn parse_draft(body: String) -> Result(Draft, #(Int, Json)) {
  case json.parse(body, community.draft_decoder()) {
    Error(_) -> Error(error(400, "Invalid comp."))
    Ok(raw) -> {
      let draft = community.tidy(raw)
      case community.problems(draft) {
        [] -> Ok(draft)
        [first, ..] -> Error(error(400, community.problem_text(first)))
      }
    }
  }
}

/// Writes the guide for a comp the player owns (insert or replace).
fn save_guide(
  sender: Sender,
  sb: Supabase,
  token: String,
  comp_id: String,
  draft: Draft,
) -> Result(Nil, AuthError) {
  let guide = community.Guide(..draft.guide, written_for_patch: draft.patch)
  supabase.rest(
    sender,
    sb,
    token,
    "POST",
    "comp_guides?on_conflict=comp_id",
    "resolution=merge-duplicates,return=minimal",
    json.to_string(
      json.object([#("comp_id", json.string(comp_id)), ..guide_columns(guide)]),
    ),
  )
  |> result.replace(Nil)
}

fn guide_columns(g: community.Guide) -> List(#(String, Json)) {
  let lines = fn(xs) { json.array(xs, json.string) }
  [
    #("tempo_window", json.string(g.tempo_window)),
    #("item_holder", json.string(g.item_holder)),
    #("starting_board", lines(g.starting_board)),
    #("item_priority", lines(g.item_priority)),
    #("tips", lines(g.tips)),
    #("unlock_notes", lines(g.unlock_notes)),
    #("opener_tips", lines(g.opener_tips)),
    #("holder_chains", lines(g.holder_chains)),
    #("max_cap_tips", lines(g.max_cap_tips)),
    #("written_for_patch", json.string(g.written_for_patch)),
  ]
}

fn fetch_one(
  sender: Sender,
  sb: Supabase,
  token: String,
  comp_id: String,
) -> Result(Comp, AuthError) {
  supabase.rest(
    sender,
    sb,
    token,
    "GET",
    "comps?id=eq." <> comp_id <> "&" <> select,
    "",
    "",
  )
  |> result.try(one_comp)
}

/// The comp was written but its guide was not: say so, and return the comp
/// so the editor keeps editing the saved row instead of creating a second.
fn guide_failed(comp: Comp) -> #(Int, Json) {
  #(
    200,
    json.object([
      #("comp", community.encode_comp(comp)),
      #(
        "warning",
        json.string("The comp was saved, but the guide wasn't. Save again."),
      ),
    ]),
  )
}

fn saved(comp: Comp) -> #(Int, Json) {
  #(200, json.object([#("comp", community.encode_comp(comp))]))
}

pub fn list_mine(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_session(conn, cfg, sender, now, db_read_error)
  case
    supabase.rest(
      sender,
      sb,
      s.access_token,
      "GET",
      "comps?owner_id=eq."
        <> s.user_id
        <> "&order=updated_at.desc&limit=200&"
        <> select,
      "",
      "",
    )
  {
    Error(e) -> db_read_error(e)
    Ok(body) ->
      case json.parse(body, decode.list(community.comp_decoder())) {
        Ok(comps) -> #(
          200,
          json.object([#("comps", json.array(comps, community.encode_comp))]),
        )
        Error(_) -> db_read_error(BadResponse)
      }
  }
}

pub fn create(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  body: String,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_session(conn, cfg, sender, now, db_error)
  case parse_draft(body) {
    Error(resp) -> resp
    Ok(draft) ->
      case
        supabase.rest(
          sender,
          sb,
          s.access_token,
          "POST",
          "comps?select=*",
          "return=representation",
          json.to_string(json.object(community.draft_columns(draft))),
        )
        |> result.try(one_comp)
      {
        Error(e) -> db_error(e)
        Ok(comp) -> finish(sender, sb, s.access_token, comp, draft)
      }
  }
}

pub fn update(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  comp_id: String,
  body: String,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_session(conn, cfg, sender, now, db_error)
  case valid_id(comp_id), parse_draft(body) {
    False, _ -> error(404, "Comp not found.")
    _, Error(resp) -> resp
    True, Ok(draft) ->
      case
        supabase.rest(
          sender,
          sb,
          s.access_token,
          "POST",
          "rpc/update_comp_and_guide",
          "",
          json.to_string(
            json.object([
              #("target", json.string(comp_id)),
              #("comp_data", json.object(community.draft_columns(draft))),
              #("guide_data", json.object(guide_columns(draft.guide))),
            ]),
          ),
        )
      {
        Error(e) -> db_error(e)
        Ok(reply) ->
          case one_comp(reply) {
            // No row came back: it is not this player's comp, or it is gone.
            Error(_) -> error(404, "Comp not found.")
            Ok(comp) ->
              saved(
                community.Comp(
                  ..comp,
                  draft: community.Draft(
                    ..comp.draft,
                    guide: community.Guide(
                      ..draft.guide,
                      written_for_patch: comp.draft.patch,
                    ),
                  ),
                ),
              )
          }
      }
  }
}

fn finish(
  sender: Sender,
  sb: Supabase,
  token: String,
  comp: Comp,
  draft: Draft,
) -> #(Int, Json) {
  let with_guide = fn(guide) {
    community.Comp(..comp, draft: community.Draft(..comp.draft, guide:))
  }
  case save_guide(sender, sb, token, comp.id, draft) {
    Error(_) ->
      // Show what is actually stored for the guide, if it can be read.
      case fetch_one(sender, sb, token, comp.id) {
        Ok(stored) -> guide_failed(stored)
        Error(_) -> guide_failed(with_guide(community.empty_guide()))
      }
    Ok(Nil) ->
      saved(with_guide(
        community.Guide(..draft.guide, written_for_patch: draft.patch),
      ))
  }
}

pub fn delete(
  conn: Connection,
  cfg: Config,
  sender: Sender,
  comp_id: String,
  now: Int,
) -> #(Int, Json) {
  use sb, s <- with_session(conn, cfg, sender, now, db_error)
  case valid_id(comp_id) {
    False -> error(404, "Comp not found.")
    True ->
      case
        supabase.rest(
          sender,
          sb,
          s.access_token,
          "DELETE",
          "comps?id=eq." <> comp_id <> "&select=id",
          "return=representation",
          "",
        )
      {
        Error(e) -> db_error(e)
        Ok(reply) ->
          case
            json.parse(reply, decode.list(decode.at(["id"], decode.string)))
          {
            Ok([_, ..]) -> #(
              200,
              json.object([#("deleted", json.string(comp_id))]),
            )
            _ -> error(404, "Comp not found.")
          }
      }
  }
}

// ── HTTP wrappers ───────────────────────────────────────────────────────────

pub fn reply(pair: #(Int, Json)) -> Response {
  pair.1 |> json.to_string |> wisp.json_response(pair.0)
}

pub fn handle_list_mine(conn: Connection, cfg: Config) -> Response {
  reply(list_mine(conn, cfg, supabase.live_sender, now_unix()))
}

pub fn handle_create(req: Request, conn: Connection, cfg: Config) -> Response {
  use body <- wisp.require_string_body(req)
  reply(create(conn, cfg, supabase.live_sender, body, now_unix()))
}

pub fn handle_update(
  req: Request,
  conn: Connection,
  cfg: Config,
  comp_id: String,
) -> Response {
  use body <- wisp.require_string_body(req)
  reply(update(conn, cfg, supabase.live_sender, comp_id, body, now_unix()))
}

pub fn handle_delete(
  conn: Connection,
  cfg: Config,
  comp_id: String,
) -> Response {
  reply(delete(conn, cfg, supabase.live_sender, comp_id, now_unix()))
}
