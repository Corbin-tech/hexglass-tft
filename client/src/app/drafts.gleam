import gleam/dynamic/decode
import gleam/json
import gleam/list
import hexglass/domain.{type AugmentStage, Stage21, Stage32, Stage42}

pub const logger_key = "hexglass_logger_draft"

pub const playbook_key = "hexglass_playbook_draft"

pub const review_key = "hexglass_review_draft"

pub type LoggerDraft {
  LoggerDraft(stage: AugmentStage, query: String, unpicked: List(String))
}

pub fn encode_logger(draft: LoggerDraft) -> String {
  json.object([
    #("stage", json.string(domain.stage_to_string(draft.stage))),
    #("query", json.string(draft.query)),
    #("unpicked", json.array(draft.unpicked, json.string)),
  ])
  |> json.to_string
}

pub fn logger_decoder() -> decode.Decoder(LoggerDraft) {
  use stage <- decode.field("stage", decode.string)
  use query <- decode.field("query", decode.string)
  use unpicked <- decode.field("unpicked", decode.list(decode.string))
  let stage = case stage {
    "3-2" -> Stage32
    "4-2" -> Stage42
    _ -> Stage21
  }
  decode.success(LoggerDraft(stage, query, list.take(unpicked, 2)))
}

pub fn encode_text(first: String, second: String) -> String {
  json.object([#("first", json.string(first)), #("second", json.string(second))])
  |> json.to_string
}

pub fn text_decoder() -> decode.Decoder(#(String, String)) {
  use first <- decode.field("first", decode.string)
  use second <- decode.field("second", decode.string)
  decode.success(#(first, second))
}
