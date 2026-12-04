//// Request builders with the wisp 1.x `wisp/testing` signatures, on top of
//// `wisp/simulate`. The request carries only the headers that the test
//// gives. `simulate.request` adds `host: wisp.example.com`, and the router
//// host guard rejects that host.

import gleam/bit_array
import gleam/http
import gleam/http/request
import wisp.{type Request, type Response}
import wisp/simulate

pub fn request(
  method: http.Method,
  path: String,
  headers: List(#(String, String)),
  body: BitArray,
) -> Request {
  let req = simulate.request(method, path) |> simulate.bit_array_body(body)
  request.Request(..req, headers: headers)
}

pub fn get(path: String, headers: List(#(String, String))) -> Request {
  request(http.Get, path, headers, <<>>)
}

pub fn post(
  path: String,
  headers: List(#(String, String)),
  body: String,
) -> Request {
  request(http.Post, path, headers, bit_array.from_string(body))
}

pub fn delete(
  path: String,
  headers: List(#(String, String)),
  body: String,
) -> Request {
  request(http.Delete, path, headers, bit_array.from_string(body))
}

pub fn string_body(response: Response) -> String {
  simulate.read_body(response)
}
