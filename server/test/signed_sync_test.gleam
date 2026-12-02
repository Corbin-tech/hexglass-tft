import gleeunit/should
import sync/signed_sync

pub fn hmac_sha256_ndjson_sign_and_verify_test() {
  let payload = "{\"match_id\":\"NA1_S19_001\",\"placement\":1}\n"
  let env =
    signed_sync.sign_ndjson("HG-S19-TOUR", "group-shared-secret", payload)

  env.algorithm |> should.equal("HMAC-SHA256")
  signed_sync.verify_envelope("group-shared-secret", env) |> should.be_true

  // Tampered payload or wrong secret must fail verification
  let tampered =
    signed_sync.SignedEnvelope(..env, ndjson_payload: payload <> "extra\n")
  signed_sync.verify_envelope("group-shared-secret", tampered)
  |> should.be_false
  signed_sync.verify_envelope("wrong-secret", env) |> should.be_false
  signed_sync.verify_envelope("", env) |> should.be_false
}
