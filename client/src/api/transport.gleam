import gleam/dynamic/decode
import gleam/http/response
import gleam/json
import gleam/result
import lustre/effect.{type Effect}
import rsvp

type Handler(msg) =
  fn(Result(response.Response(String), rsvp.Error)) -> msg

@external(javascript, "../api_base_ffi.mjs", "fetch_with_timeout")
fn fetch_with_timeout(
  url: String,
  method: String,
  body: String,
  on_response: fn(Int, String, String) -> Nil,
  on_network_error: fn() -> Nil,
  on_bad_body: fn() -> Nil,
  on_bad_url: fn() -> Nil,
) -> Nil

pub fn expect_json(
  decoder: decode.Decoder(a),
  on_response: fn(Result(a, rsvp.Error)) -> msg,
) -> Handler(msg) {
  fn(received: Result(response.Response(String), rsvp.Error)) {
    let decoded = {
      use response <- result.try(received)
      case response.status, response.get_header(response, "content-type") {
        status, Ok("application/json")
        | status, Ok("application/json;" <> _)
          if status >= 200 && status < 300
        ->
          json.parse(response.body, decoder) |> result.map_error(rsvp.JsonError)
        status, _ if status >= 400 && status < 600 ->
          Error(rsvp.HttpError(response))
        _, _ -> Error(rsvp.UnhandledResponse(response))
      }
    }
    on_response(decoded)
  }
}

pub fn get(url: String, handler: Handler(msg)) -> Effect(msg) {
  send(url, "GET", "", handler)
}

pub fn post(
  url: String,
  body: json.Json,
  handler: Handler(msg),
) -> Effect(msg) {
  send(url, "POST", json.to_string(body), handler)
}

pub fn delete(
  url: String,
  body: json.Json,
  handler: Handler(msg),
) -> Effect(msg) {
  send(url, "DELETE", json.to_string(body), handler)
}

fn send(
  url: String,
  method: String,
  body: String,
  handler: Handler(msg),
) -> Effect(msg) {
  use dispatch <- effect.from
  fetch_with_timeout(
    url,
    method,
    body,
    fn(status, content_type, body) {
      response.new(status)
      |> response.set_header("content-type", content_type)
      |> response.set_body(body)
      |> Ok
      |> handler
      |> dispatch
    },
    fn() { dispatch(handler(Error(rsvp.NetworkError))) },
    fn() { dispatch(handler(Error(rsvp.BadBody))) },
    fn() { dispatch(handler(Error(rsvp.BadUrl(url)))) },
  )
}
