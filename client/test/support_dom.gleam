//// Shared DOM-string helpers for the TOOLS-cluster sim tests (un-slop
//// round 4). Not a test module: gleeunit only runs `*_test` functions.

import gleam/list
import gleam/string

/// The chunk of `html` between the first occurrence of `start` and the first
/// occurrence of `end` after it. Empty when `start` is absent.
pub fn segment_between(html: String, start: String, end: String) -> String {
  case string.split_once(html, start) {
    Ok(#(_, rest)) ->
      case string.split_once(rest, end) {
        Ok(#(segment, _)) -> segment
        Error(_) -> rest
      }
    Error(_) -> ""
  }
}

/// How many times `needle` occurs in `haystack` (non-overlapping).
pub fn count_occurrences(haystack: String, needle: String) -> Int {
  list.length(string.split(haystack, needle)) - 1
}
