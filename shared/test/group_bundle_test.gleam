//// T-133: the bundle header round-trips and carries no identity.

import gleam/list
import gleam/string
import gleeunit/should
import hexglass/study_group

pub fn bundle_header_round_trips_test() {
  let h = study_group.BundleHeader("GRP", 3, 100, "m_abc123def", "")
  let line = study_group.encode_bundle_header(h)
  study_group.decode_bundle_header(line) |> should.equal(Ok(h))
  // A header from another format version is not a v2 header.
  study_group.decode_bundle_header(string.replace(
    line,
    "\"hexglass_bundle\":2",
    "\"hexglass_bundle\":9",
  ))
  |> should.equal(Error(Nil))
  list.any(study_group.forbidden_identity_keys, fn(k) {
    string.contains(line, "\"" <> k <> "\"")
  })
  |> should.be_false
  study_group.default_member_label("m_abc123def")
  |> should.equal("Member abc123")
}
