import gleam/list
import gleam/string
import gleeunit/should
import hexglass/query_parser

@external(javascript, "./storage_test_ffi.mjs", "roundtrip_filters")
fn roundtrip_filters(value: String) -> String

pub fn long_filter_queries_restore_only_whole_tokens_test() {
  let token = "+TFT19_Champion123"
  let fitting = list.repeat(token, 13) |> string.join(" ")
  let last = "+TFT19_AnotherChampion"
  let loaded = roundtrip_filters(fitting <> " " <> last)
  loaded |> should.equal(fitting)
  query_parser.parse_tokens(loaded)
  |> should.equal(query_parser.parse_tokens(fitting))
}

pub fn filter_that_cannot_fit_on_its_own_is_not_persisted_test() {
  let oversized = "+TFT19_" <> string.repeat("a", 256)
  roundtrip_filters(oversized) |> should.equal("")
}
