import config
import db/augment_store
import db/local_profile
import db/migrate
import db/seed
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import hexglass/codec
import hexglass/domain.{LocalPersonal, MasterPlus, Stage21, StagedAugmentPick}
import http_testing as testing
import ingest/riot_match
import sqlight
import web/handlers.{Context}
import web/router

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

pub fn stage_correction_replaces_only_its_offers_and_rolls_back_on_error_test() {
  assert_stage_correction("corrected")
  assert_stage_correction("session_live_1")
}

fn assert_stage_correction(session_id: String) {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let pick =
    StagedAugmentPick(
      session_id,
      Stage21,
      "original",
      ["original", "stale"],
      1_795_700_600,
    )
  let assert Ok(_) = augment_store.stage_pick(conn, "local_player", pick)
  let assert Ok(_) =
    augment_store.stage_pick(
      conn,
      "local_player",
      StagedAugmentPick(
        ..pick,
        stage: domain.Stage32,
        picked_augment_id: "other_stage",
        offered_augment_ids: [],
      ),
    )
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_pick BEFORE INSERT ON staged_augment_picks
     WHEN NEW.augment_id = 'rejected' BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      conn,
    )
  let offers = fn() {
    let row = {
      use id <- decode.field(0, decode.string)
      use picked <- decode.field(1, decode.int)
      decode.success(#(id, picked))
    }
    sqlight.query(
      "SELECT augment_id, was_picked FROM staged_augment_picks ORDER BY stage, augment_id",
      on: conn,
      with: [],
      expecting: row,
    )
  }
  let assert Error(_) =
    augment_store.stage_pick(
      conn,
      "local_player",
      StagedAugmentPick(..pick, picked_augment_id: "new", offered_augment_ids: [
        "new",
        "rejected",
      ]),
    )
  offers()
  |> should.equal(Ok([#("original", 1), #("stale", 0), #("other_stage", 1)]))
  let assert Ok(_) =
    augment_store.stage_pick(
      conn,
      "local_player",
      StagedAugmentPick(
        ..pick,
        picked_augment_id: "corrected",
        offered_augment_ids: ["original", "corrected"],
      ),
    )
  offers()
  |> should.equal(
    Ok([#("corrected", 1), #("original", 0), #("other_stage", 1)]),
  )
}

pub fn connecting_riot_adopts_the_open_fallback_augment_session_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let ctx =
    Context(conn: conn, local_puuid: "local_player", config: config.local())
  let pick = StagedAugmentPick("session_live_1", Stage21, "first", [], 1000)
  let stage = fn(pick) {
    router.handle_request(
      testing.post(
        "/api/augments/stage",
        [],
        codec.encode_staged_augment_pick(pick) |> json.to_string,
      ),
      ctx,
    ).status
  }
  stage(pick) |> should.equal(200)

  let assert Ok(Nil) =
    local_profile.set(
      conn,
      local_profile.LocalProfile("riot-puuid", "Player", "NA1", "NA1"),
      1001,
    )
  stage(
    StagedAugmentPick(
      ..pick,
      stage: domain.Stage32,
      picked_augment_id: "second",
    ),
  )
  |> should.equal(200)
  augment_store.find_matching_open_sessions(conn, "local_player", 2000)
  |> should.equal(Ok([]))
  augment_store.find_matching_open_sessions(conn, "riot-puuid", 2000)
  |> should.equal(
    Ok([augment_store.OpenSession("session_live_1", "riot-puuid", 1000)]),
  )

  sqlight.query(
    "SELECT augment_id FROM staged_augment_picks WHERE session_id = 'session_live_1' ORDER BY stage",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
  |> should.equal(Ok(["first", "second"]))
}

pub fn legacy_alias_isolates_verified_accounts_and_reconciles_both_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let pick =
    StagedAugmentPick("session_live_1", Stage21, "account-a", ["a-offer"], 1000)
  let connect = fn(puuid, verified_at) {
    let assert Ok(Nil) =
      local_profile.set(
        conn,
        local_profile.LocalProfile(puuid, "Player", "NA1", "NA1"),
        verified_at,
      )
    local_profile.puuid_or(conn, "local_player")
  }
  let a = connect("riot-a", 1)
  a |> should.equal("riot-a")
  augment_store.stage_pick(conn, a, pick) |> should.equal(Ok(pick.session_id))

  let b = connect("riot-b", 2)
  b |> should.equal("riot-b")
  let b_pick =
    StagedAugmentPick(
      ..pick,
      picked_augment_id: "account-b",
      offered_augment_ids: [],
    )
  augment_store.stage_pick(conn, b, b_pick) |> should.equal(Ok(pick.session_id))
  augment_store.stage_pick(
    conn,
    b,
    StagedAugmentPick(..b_pick, picked_augment_id: "corrected-b"),
  )
  |> should.equal(Ok(pick.session_id))

  let assert Ok([a_session]) =
    augment_store.find_matching_open_sessions(conn, a, 2000)
  let assert Ok([b_session]) =
    augment_store.find_matching_open_sessions(conn, b, 2000)
  b_session.session_id |> should.not_equal(a_session.session_id)
  let assert Error(_) =
    augment_store.stage_pick(
      conn,
      b,
      StagedAugmentPick(..b_pick, session_id: b_session.session_id),
    )
  staged_offers(conn, a_session.session_id)
  |> should.equal(Ok([#("a-offer", 0), #("account-a", 1)]))
  staged_offers(conn, b_session.session_id)
  |> should.equal(Ok([#("corrected-b", 1)]))

  reconcile_augment_match(conn, "match-b", b, 2000) |> should.equal(Ok(1))
  reconcile_augment_match(conn, "match-a", a, 2000) |> should.equal(Ok(1))
  matched_offers(conn, "match-a", a)
  |> should.equal(Ok([#("a-offer", 0), #("account-a", 1)]))
  matched_offers(conn, "match-b", b)
  |> should.equal(Ok([#("corrected-b", 1)]))
}

pub fn reusing_legacy_alias_preserves_reconciled_offers_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let puuid = "riot-a"
  let pick =
    StagedAugmentPick("session_live_1", Stage21, "first", ["declined"], 1000)
  augment_store.stage_pick(conn, puuid, pick)
  |> should.equal(Ok(pick.session_id))
  let assert Ok([first]) =
    augment_store.find_matching_open_sessions(conn, puuid, 2000)
  reconcile_augment_match(conn, "match-first", puuid, 2000)
  |> should.equal(Ok(1))

  augment_store.stage_pick(
    conn,
    puuid,
    StagedAugmentPick(
      ..pick,
      picked_augment_id: "second",
      offered_augment_ids: [],
      captured_at_unix: 5000,
    ),
  )
  |> should.equal(Ok(pick.session_id))
  let assert Ok([second]) =
    augment_store.find_matching_open_sessions(conn, puuid, 6000)
  second.session_id |> should.not_equal(first.session_id)
  staged_offers(conn, second.session_id) |> should.equal(Ok([#("second", 1)]))
  reconcile_augment_match(conn, "match-second", puuid, 6000)
  |> should.equal(Ok(1))

  staged_offers(conn, first.session_id)
  |> should.equal(Ok([#("declined", 0), #("first", 1)]))
  matched_offers(conn, "match-first", puuid)
  |> should.equal(Ok([#("declined", 0), #("first", 1)]))
  matched_offers(conn, "match-second", puuid)
  |> should.equal(Ok([#("second", 1)]))
}

pub fn explicit_session_rejects_cross_account_reuse_and_writes_after_reconcile_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let pick =
    StagedAugmentPick("explicit-session", Stage21, "original", [], 1000)
  let other = StagedAugmentPick(..pick, picked_augment_id: "other")
  augment_store.stage_pick(conn, "riot-a", pick)
  |> should.equal(Ok(pick.session_id))
  let assert Error(_) = augment_store.stage_pick(conn, "riot-b", other)
  reconcile_augment_match(conn, "match-a", "riot-a", 2000)
  |> should.equal(Ok(1))
  let assert Error(_) = augment_store.stage_pick(conn, "riot-a", other)
  staged_offers(conn, pick.session_id) |> should.equal(Ok([#("original", 1)]))
  matched_offers(conn, "match-a", "riot-a")
  |> should.equal(Ok([#("original", 1)]))
}

fn reconcile_augment_match(conn, match_id, puuid, match_end_unix) {
  riot_match.ingest_and_reconcile(
    conn,
    riot_match.RiotMatchPayload(match_id, "19.1", match_end_unix, 1100, [
      riot_match.RiotParticipant(
        puuid,
        1,
        [],
        [],
        riot_match.unknown_participant_stats(),
      ),
    ]),
    puuid,
    MasterPlus,
    LocalPersonal,
  )
}

fn augment_offer_decoder() -> decode.Decoder(#(String, Int)) {
  use id <- decode.field(0, decode.string)
  use picked <- decode.field(1, decode.int)
  decode.success(#(id, picked))
}

fn staged_offers(conn, session_id) {
  sqlight.query(
    "SELECT augment_id, was_picked FROM staged_augment_picks WHERE session_id = ? ORDER BY augment_id",
    on: conn,
    with: [sqlight.text(session_id)],
    expecting: augment_offer_decoder(),
  )
}

fn matched_offers(conn, match_id, puuid) {
  sqlight.query(
    "SELECT augment_id, was_picked FROM match_augments WHERE match_id = ? AND puuid = ? ORDER BY augment_id",
    on: conn,
    with: [sqlight.text(match_id), sqlight.text(puuid)],
    expecting: augment_offer_decoder(),
  )
}

pub fn reconcile_retry_does_not_claim_a_second_open_session_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let older =
    StagedAugmentPick("older", Stage21, "older_pick", [], 1_795_700_500)
  let newer =
    StagedAugmentPick("newer", Stage21, "newer_pick", [], 1_795_700_600)
  let assert Ok(_) = augment_store.stage_pick(conn, "local_player", older)
  let assert Ok(_) = augment_store.stage_pick(conn, "local_player", newer)
  let assert Ok(payload) = riot_match.decode_match_json(sample_match_json)
  let reconcile = fn() {
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )
  }
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_augment BEFORE INSERT ON match_augments
     BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      conn,
    )
  let assert Error(_) = reconcile()
  let assert Ok([first, second]) =
    augment_store.find_matching_open_sessions(
      conn,
      "local_player",
      payload.game_end_unix,
    )
  [first.session_id, second.session_id] |> should.equal(["newer", "older"])
  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER reject_augment", conn)
  reconcile() |> should.equal(Ok(1))
  reconcile() |> should.equal(Ok(0))
  let assert Ok([open]) =
    augment_store.find_matching_open_sessions(
      conn,
      "local_player",
      payload.game_end_unix,
    )
  open.session_id |> should.equal("older")
  sqlight.query(
    "SELECT augment_id FROM match_augments WHERE was_picked = 1",
    on: conn,
    with: [],
    expecting: decode.at([0], decode.string),
  )
  |> should.equal(Ok(["newer_pick"]))
}

pub fn riot_ingest_rolls_back_a_failed_board_and_can_retry_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(payload) = riot_match.decode_match_json(sample_match_json)
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER reject_item BEFORE INSERT ON match_unit_items
       WHEN NEW.slot_idx = 1 BEGIN SELECT RAISE(ABORT, 'test failure'); END;",
      conn,
    )
  let ingest = fn() {
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )
  }
  let counts = fn() {
    sqlight.query(
      "SELECT COUNT(*) FROM matches
       UNION ALL SELECT COUNT(*) FROM match_units
       UNION ALL SELECT COUNT(*) FROM match_unit_items",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  }
  let assert Error(_) = ingest()
  counts() |> should.equal(Ok([0, 0, 0]))
  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER reject_item", conn)
  ingest() |> should.equal(Ok(0))
  ingest() |> should.equal(Ok(0))
  counts() |> should.equal(Ok([1, 1, 3]))
}

/// T-082: forward-compatible fixture mirroring
/// `server/test/fixtures/match_with_positions.json`. Riot Match-v1 units carry
/// NO `position` field today (long-open feature request
/// RiotGames/developer-relations#186); the decode layer must work whether or
/// not Riot ships it. Canonical mapping when present: `position.x` ->
/// board_col 0-6, `position.y` -> board_row 0-3 on the player's own half
/// (row 0 = back row nearest the own bench); out-of-range or absent -> NULL.
const position_match_json =
  "
{
  \"metadata\": {\"match_id\": \"NA1_POS_1\"},
  \"info\": {
    \"game_datetime\": 1795702400000,
    \"game_version\": \"Version 19.1.543.2100 (Dec 01 2026)\",
    \"queue_id\": 1100,
    \"tft_set_number\": 19,
    \"participants\": [
      {
        \"puuid\": \"local_player\",
        \"placement\": 1,
        \"units\": [
          {\"character_id\": \"TFT19_Ahri\", \"tier\": 2, \"itemNames\": [\"shojin\"], \"position\": {\"x\": 0, \"y\": 0}},
          {\"character_id\": \"TFT19_Leona\", \"tier\": 2, \"itemNames\": [], \"position\": {\"x\": 3, \"y\": 3}},
          {\"character_id\": \"TFT19_Gragas\", \"tier\": 2, \"itemNames\": [], \"position\": {\"x\": 4, \"y\": 2}},
          {\"character_id\": \"TFT19_Neeko\", \"tier\": 3, \"itemNames\": [\"warmog\"], \"position\": {\"x\": 99, \"y\": 99}},
          {\"character_id\": \"TFT19_Lillia\", \"tier\": 2, \"itemNames\": []}
        ],
        \"traits\": [{\"name\": \"TFT19_KDA\", \"tier_current\": 4}]
      }
    ]
  }
}
"

pub fn decode_position_bearing_match_test() {
  let assert Ok(#(set, payload)) =
    riot_match.decode_riot_v1_match_json(position_match_json)
  set |> should.equal(19)
  payload.match_id |> should.equal("NA1_POS_1")
  let assert Ok(participant) =
    list.find(payload.participants, fn(p) { p.puuid == "local_player" })
  let assert [ahri, leona, gragas, neeko, lillia, ..] = participant.units
  // y -> board_row (0 = back row), x -> board_col (0-6).
  ahri.position |> should.equal(option.Some(#(0, 0)))
  leona.position |> should.equal(option.Some(#(3, 3)))
  gragas.position |> should.equal(option.Some(#(2, 4)))
  // Out-of-range coordinates are normalized to unknown (NULL), never stored.
  neeko.position |> should.equal(option.None)
  // Units Riot reports without a position (bench / unplaced) stay unknown.
  lillia.position |> should.equal(option.None)
}

pub fn decode_legacy_payload_without_positions_test() {
  // The pre-T-082 fixture (sample_match_json above) carries no positions;
  // decoding must succeed with position None for every unit.
  let assert Ok(payload) = riot_match.decode_match_json(sample_match_json)
  let assert Ok(participant) =
    list.find(payload.participants, fn(p) { p.puuid == "local_player" })
  let assert [unit, ..] = participant.units
  unit.character_id |> should.equal("ahri")
  unit.position |> should.equal(option.None)
}

pub fn ingest_position_bearing_match_writes_board_cells_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(#(_set, payload)) =
    riot_match.decode_riot_v1_match_json(position_match_json)

  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )

  let cell_dec = {
    use unit_id <- decode.field(0, decode.string)
    use board_row <- decode.field(1, decode.optional(decode.int))
    use board_col <- decode.field(2, decode.optional(decode.int))
    decode.success(#(unit_id, board_row, board_col))
  }
  let assert Ok(rows) =
    sqlight.query(
      "SELECT unit_id, board_row, board_col FROM match_units
       WHERE match_id = 'NA1_POS_1' AND puuid = 'local_player'
       ORDER BY unit_id ASC",
      on: conn,
      with: [],
      expecting: cell_dec,
    )

  rows
  |> should.equal([
    #("TFT19_Ahri", option.Some(0), option.Some(0)),
    #("TFT19_Gragas", option.Some(2), option.Some(4)),
    #("TFT19_Leona", option.Some(3), option.Some(3)),
    #("TFT19_Lillia", option.None, option.None),
    #("TFT19_Neeko", option.None, option.None),
  ])
}

pub fn ingest_legacy_match_writes_null_positions_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(payload) = riot_match.decode_match_json(sample_match_json)
  let assert Ok(0) =
    riot_match.ingest_and_reconcile(
      conn,
      payload,
      "local_player",
      MasterPlus,
      LocalPersonal,
    )

  let null_dec = {
    use board_row <- decode.field(0, decode.optional(decode.int))
    decode.success(board_row)
  }
  let assert Ok(rows) =
    sqlight.query(
      "SELECT board_row FROM match_units
       WHERE match_id = 'NA1_9999' AND puuid = 'local_player'",
      on: conn,
      with: [],
      expecting: null_dec,
    )
  rows |> should.equal([option.None])
}

/// Additive migration: an existing local DB (pre-T-082 match_units schema,
/// with data) upgrades in place; re-running the migration is idempotent and
/// the data survives untouched.
pub fn board_position_migration_upgrades_legacy_db_idempotently_test() {
  let assert Ok(conn) = sqlight.open(":memory:")

  // Build a legacy DB exactly as pre-T-082 schema.sql created it.
  let assert Ok(Nil) =
    sqlight.exec(
      "
      CREATE TABLE matches (
        match_id     TEXT NOT NULL,
        puuid        TEXT NOT NULL,
        patch        TEXT NOT NULL,
        rank_tier    INTEGER NOT NULL,
        placement    INTEGER NOT NULL CHECK (placement BETWEEN 1 AND 8),
        source_scope TEXT NOT NULL,
        played_at    INTEGER NOT NULL,
        queue_id     INTEGER NOT NULL DEFAULT 1100,
        PRIMARY KEY (match_id, puuid)
      );
      CREATE TABLE match_units (
        match_id   TEXT NOT NULL,
        puuid      TEXT NOT NULL,
        unit_id    TEXT NOT NULL,
        star_level INTEGER NOT NULL,
        item_count INTEGER NOT NULL
      );
      INSERT INTO matches (match_id, puuid, patch, rank_tier, placement, source_scope, played_at) VALUES
        ('LEGACY_1', 'local_player', '19.1', 3, 2, 'local_personal', 100);
      INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count) VALUES
        ('LEGACY_1', 'local_player', 'ahri', 2, 3),
        ('LEGACY_1', 'local_player', 'leona', 2, 0);
      ",
      conn,
    )

  // First migration run adds the columns in place.
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok([2, 2]) =
    sqlight.query(
      "SELECT star_level FROM match_units ORDER BY unit_id ASC",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.int),
    )
  let assert Ok([None, None]) =
    sqlight.query(
      "SELECT board_col FROM match_units ORDER BY unit_id ASC",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.optional(decode.int)),
    )

  // A fresh position write round-trips through the upgraded table.
  let assert Ok(Nil) =
    sqlight.exec(
      "INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, board_row, board_col)
       VALUES ('LEGACY_1', 'local_player', 'sett', 2, 0, 3, 3)",
      conn,
    )

  // Second migration run is a no-op (idempotent, no duplicate columns).
  let assert Ok(Nil) = migrate.up(conn)
  let count_dec = decode.at([0], decode.int)
  let assert Ok([1]) =
    sqlight.query(
      "SELECT COUNT(*) FROM match_units WHERE unit_id = 'sett'",
      on: conn,
      with: [],
      expecting: count_dec,
    )
  let assert Ok([Some(3)]) =
    sqlight.query(
      "SELECT board_row FROM match_units WHERE unit_id = 'sett'",
      on: conn,
      with: [],
      expecting: decode.at([0], decode.optional(decode.int)),
    )
}

/// Seed layout determinism (T-082): the final-board layout generator is a pure
/// function of comp archetype + match id — identical across two independent
/// seed runs, non-NULL, in range, and role-correct (carry back corner,
/// frontline rows 2-3 center-weighted).
pub fn seed_positions_deterministic_across_runs_test() {
  let assert Ok(conn_a) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn_a)
  let assert Ok(_) = seed.seed_demo_if_empty(conn_a)

  let assert Ok(conn_b) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn_b)
  let assert Ok(_) = seed.seed_demo_if_empty(conn_b)

  let cell_dec = {
    use match_id <- decode.field(0, decode.string)
    use puuid <- decode.field(1, decode.string)
    use unit_id <- decode.field(2, decode.string)
    use board_row <- decode.field(3, decode.optional(decode.int))
    use board_col <- decode.field(4, decode.optional(decode.int))
    decode.success(#(#(match_id, puuid, unit_id), board_row, board_col))
  }
  let sql =
    "SELECT match_id, puuid, unit_id, board_row, board_col FROM match_units
     ORDER BY match_id ASC, puuid ASC, unit_id ASC"
  let assert Ok(rows_a) =
    sqlight.query(sql, on: conn_a, with: [], expecting: cell_dec)
  let assert Ok(rows_b) =
    sqlight.query(sql, on: conn_b, with: [], expecting: cell_dec)

  // Identical layouts across two independent seed runs.
  rows_a |> should.equal(rows_b)

  // Every seeded unit carries an in-range position (rows 0-3, cols 0-6).
  rows_a
  |> list.all(fn(row) {
    case row.1, row.2 {
      Some(r), Some(c) -> r >= 0 && r <= 3 && c >= 0 && c <= 6
      _, _ -> False
    }
  })
  |> should.be_true
}

pub fn seed_positions_role_layout_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(_) = seed.seed_demo_if_empty(conn)

  let cell_dec = {
    use unit_id <- decode.field(0, decode.string)
    use item_count <- decode.field(1, decode.int)
    use board_row <- decode.field(2, decode.int)
    use board_col <- decode.field(3, decode.int)
    decode.success(#(unit_id, item_count, board_row, board_col))
  }
  // NA1_S19_01 is the K/DA board with carry TFT19_Ahri.
  let assert Ok(rows) =
    sqlight.query(
      "SELECT unit_id, item_count, board_row, board_col FROM match_units
       WHERE match_id = 'NA1_S19_01' AND puuid = 'local_player'",
      on: conn,
      with: [],
      expecting: cell_dec,
    )

  let assert Ok(#(_, _, carry_row, carry_col)) =
    list.find(rows, fn(r) { r.0 == "TFT19_Ahri" })
  // Carry sits in a back corner (rows 0-1, outer two columns).
  { carry_row <= 1 && { carry_col == 0 || carry_col == 6 } }
  |> should.be_true

  // Zero-item units are frontline: rows 2-3, center-weighted columns.
  rows
  |> list.filter(fn(r) { r.1 == 0 })
  |> list.all(fn(r) { r.2 >= 2 && r.3 >= 1 && r.3 <= 5 })
  |> should.be_true
}

// T-095: a failure halfway through a board must leave no partial rows, and
// a retry must then ingest the full board (before T-095 the retry saw the
// `matches` row and skipped the board forever).
pub fn participant_ingest_is_atomic_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(#(_, payload)) =
    riot_match.decode_riot_v1_match_json(position_match_json)
  let assert Ok(Nil) =
    sqlight.exec(
      "CREATE TRIGGER fail_neeko BEFORE INSERT ON match_units
       WHEN NEW.unit_id = 'TFT19_Neeko'
       BEGIN SELECT RAISE(ABORT, 'forced failure'); END;",
      conn,
    )
  let count = fn(sql) {
    let assert Ok([n]) =
      sqlight.query(
        sql,
        on: conn,
        with: [],
        expecting: decode.at([0], decode.int),
      )
    n
  }
  let assert Error(_) =
    riot_match.ingest_public_match(conn, payload, fn(_) { domain.AllRanks })
  count("SELECT COUNT(*) FROM matches WHERE match_id = 'NA1_POS_1'")
  |> should.equal(0)
  count("SELECT COUNT(*) FROM match_units WHERE match_id = 'NA1_POS_1'")
  |> should.equal(0)

  let assert Ok(Nil) = sqlight.exec("DROP TRIGGER fail_neeko", conn)
  let assert Ok(1) =
    riot_match.ingest_public_match(conn, payload, fn(_) { domain.AllRanks })
  count("SELECT COUNT(*) FROM match_units WHERE match_id = 'NA1_POS_1'")
  |> should.equal(5)
}

pub fn an_unreconciled_legacy_game_does_not_take_the_next_games_picks_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let game_a = StagedAugmentPick("session_live_1", Stage21, "game-a", [], 1000)
  let assert Ok(_) = augment_store.stage_pick(conn, "riot-puuid", game_a)
  // Game A is never reconciled. Game B starts two hours later.
  let game_b =
    StagedAugmentPick(
      ..game_a,
      picked_augment_id: "game-b",
      captured_at_unix: 8200,
    )
  let assert Ok(_) = augment_store.stage_pick(conn, "riot-puuid", game_b)

  sqlight.query(
    "SELECT s.started_at, p.augment_id FROM staged_augment_picks p
     JOIN local_augment_sessions s ON s.session_id = p.session_id
     ORDER BY s.started_at",
    on: conn,
    with: [],
    expecting: {
      use started_at <- decode.field(0, decode.int)
      use augment_id <- decode.field(1, decode.string)
      decode.success(#(started_at, augment_id))
    },
  )
  |> should.equal(Ok([#(1000, "game-a"), #(8200, "game-b")]))
}
