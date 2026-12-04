import gleam/list
import gleam/string
import gleeunit/should
import hexglass/query_parser

@external(javascript, "./storage_test_ffi.mjs", "roundtrip_filters")
fn roundtrip_filters(value: String) -> String

pub fn long_filter_queries_restore_only_whole_tokens_test() {
  let token = build_filter_token()
  let fitting = list.repeat(token, 23) |> string.join(" ")
  let last = token
  let loaded = roundtrip_filters(fitting <> " " <> last)
  loaded |> should.equal(fitting)
  query_parser.parse_tokens(loaded)
  |> should.equal(query_parser.parse_tokens(fitting))
}

pub fn filter_that_cannot_fit_on_its_own_is_not_persisted_test() {
  let oversized = "+TFT19_" <> string.repeat("a", 2048)
  roundtrip_filters(oversized) |> should.equal("")
}

pub fn three_full_build_filters_survive_the_old_storage_limit_test() {
  let builds = list.repeat(build_filter_token(), 3) |> string.join(" ")
  let loaded = roundtrip_filters(builds)
  loaded |> should.equal(builds)
  query_parser.parse_tokens(loaded) |> list.length |> should.equal(3)
}

fn build_filter_token() -> String {
  "+TFT19_Champion123[TFT_Item_InfinityEdge,TFT_Item_InfinityEdge,TFT_Item_SpearOfShojin]#3"
}
