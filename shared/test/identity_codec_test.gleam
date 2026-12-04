//// T-130: the local identity payload round-trips through the codec.

import gleam/json
import gleeunit/should
import hexglass/codec
import hexglass/domain

pub fn local_identity_round_trips_test() {
  let identity =
    domain.LocalIdentity(profile_id: "local", display_name: "Local", accounts: [
      domain.IdentityAccount(
        game_name: "Hex",
        tag_line: "NA1",
        platform: "NA1",
        verification_method: domain.VerifiedByDevKey,
        unlocks_private: True,
      ),
      domain.IdentityAccount(
        game_name: "Smurf",
        tag_line: "EUW",
        platform: "EUW1",
        verification_method: domain.ManualClaim,
        unlocks_private: False,
      ),
    ])
  codec.encode_local_identity(identity)
  |> json.to_string
  |> json.parse(codec.local_identity_decoder())
  |> should.equal(Ok(identity))
  ["lcu", "dev_key", "icon_challenge", "manual"]
  |> list_map_round_trip
  |> should.equal(["lcu", "dev_key", "icon_challenge", "manual"])
}

fn list_map_round_trip(names: List(String)) -> List(String) {
  case names {
    [] -> []
    [n, ..rest] -> {
      let assert Ok(m) = domain.verification_method_from_string(n)
      [domain.verification_method_to_string(m), ..list_map_round_trip(rest)]
    }
  }
}
