import api/transport
import gleam/dynamic
import gleam/dynamic/decode
import gleeunit/should
import lustre/effect
import rsvp

@external(javascript, "./timeout_test_ffi.mjs", "with_request_deadline")
fn with_request_deadline(run: fn(fn() -> Nil, fn() -> Nil) -> Nil) -> Bool

pub fn expired_request_aborts_and_dispatches_network_error_once_test() {
  with_request_deadline(fn(expire, dispatched) {
    let request =
      transport.get(
        "http://localhost/api/status",
        transport.expect_json(decode.string, fn(x) { x }),
      )
    effect.perform(
      request,
      fn(result) {
        result |> should.equal(Error(rsvp.NetworkError))
        dispatched()
      },
      fn(_, _) { Nil },
      fn(_) { Nil },
      dynamic.nil,
      fn(_, _) { Nil },
      fn(_, _) { Nil },
      fn(_) { Nil },
    )
    expire()
  })
  |> should.be_true
}
