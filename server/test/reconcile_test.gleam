import db/augment_store
import db/migrate
import gleam/dynamic/decode
import gleam/list
import gleeunit/should
import hexglass/domain.{LocalPersonal, MasterPlus, Stage21, StagedAugmentPick}
import ingest/riot_match
import sqlight

const sample_match_json =
  "
{
  \"match_id\": \"NA1_9999\",
  \"patch\": \"18.7\",
  \"game_end_unix\": 1795702400,
  \"participants\": [
    {
      \"puuid\": \"local_player\",
      \"placement\": 2,
      \"units\": [
        {\"character_id\": \"ahri\", \"tier\": 2, \"itemNames\": [\"shojin\", \"rabadons\", \"nashors\"]}
      ],
      \"traits\": [
        {\"name\": \"arcanist\", \"tier_current\": 4}
      ]
    }
  ]
}
"

pub fn stage_and_idempotent_reconcile_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)

  let pick =
    StagedAugmentPick(
      session_id: "sess_live_1",
      stage: Stage21,
      picked_augment_id: "tft18_augment_pandorasitems",
      offered_augment_ids: [
        "tft18_augment_pandorasitems",
        "tft18_augment_cursedcrown",
        "tft18_augment_healingorbsii",
      ],
      captured_at_unix: 1_795_700_600,
    )

  let assert Ok("sess_live_1") =
    augment_store.stage_pick(conn, "local_player", pick)

  let assert Ok(payload) = riot_match.decode_match_json(sample_match_json)

  let assert Ok(1) =
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )

  // Second reconcile must be idempotent (0 newly reconciled sessions, no duplicate rows)
  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )

  let row_dec = {
    use aug_id <- decode.field(0, decode.string)
    use picked <- decode.field(1, decode.int)
    decode.success(#(aug_id, picked))
  }

  let assert Ok(rows) =
    sqlight.query(
      "SELECT augment_id, was_picked FROM match_augments WHERE match_id = 'NA1_9999' ORDER BY augment_id ASC",
      on: conn,
      with: [],
      expecting: row_dec,
    )

  list.length(rows) |> should.equal(3)
  rows
  |> should.equal([
    #("tft18_augment_cursedcrown", 0),
    #("tft18_augment_healingorbsii", 0),
    #("tft18_augment_pandorasitems", 1),
  ])
}
