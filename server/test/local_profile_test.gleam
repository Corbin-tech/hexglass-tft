//// T-100: the local player is a stored, real PUUID, not "local_player".

import config
import db/augment_store
import db/local_profile
import db/migrate
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import hexglass/domain.{Stage21, StagedAugmentPick}
import http_testing as testing
import sqlight
import web/handlers.{Context}
import web/router

const match_json =
  "{\"match_id\": \"NA1_ME_1\", \"patch\": \"19.1\", \"game_end_unix\": 1795702400,
  \"participants\": [{\"puuid\": \"real_me\", \"placement\": 2,
    \"units\": [{\"character_id\": \"TFT19_Ahri\", \"tier\": 2, \"itemNames\": []}],
    \"traits\": [{\"name\": \"TFT19_KDA\", \"tier_current\": 1}]}]}"

pub fn stored_profile_drives_reconcile_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  local_profile.get(conn) |> should.equal(Ok(None))
  let assert Ok(Nil) =
    local_profile.set(
      conn,
      local_profile.LocalProfile("real_me", "Me", "NA1", "NA1"),
      1,
    )
  let assert Ok(Some(p)) = local_profile.get(conn)
  p.game_name |> should.equal("Me")

  let pick =
    StagedAugmentPick(
      session_id: "sess_me",
      stage: Stage21,
      picked_augment_id: "tft19_augment_spoilsofwari",
      offered_augment_ids: ["tft19_augment_spoilsofwari"],
      captured_at_unix: 1_795_700_600,
    )
  let assert Ok(_) = augment_store.stage_pick(conn, "real_me", pick)

  // The context still carries the seed default; the handler must use the
  // stored identity instead.
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())
  let resp =
    router.handle_request(testing.post("/api/reconcile", [], match_json), ctx)
  resp.status |> should.equal(200)
  testing.string_body(resp)
  |> string.contains("\"reconciled\":1")
  |> should.be_true
}
