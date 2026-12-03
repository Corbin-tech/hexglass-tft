//// T-103 / T-109: API base per origin, and percent-encoded query values.

import api/client
import gleeunit/should

pub fn api_base_is_relative_on_web_origins_test() {
  client.api_base_for("http://localhost:1234") |> should.equal("")
  client.api_base_for("https://hexglass.gg") |> should.equal("")
  client.api_base_for("") |> should.equal("")
}

pub fn api_base_targets_local_server_in_tauri_test() {
  // macOS / Linux packaged overlay
  client.api_base_for("tauri://localhost")
  |> should.equal("http://127.0.0.1:4180")
  // Windows packaged overlay
  client.api_base_for("http://tauri.localhost")
  |> should.equal("http://127.0.0.1:4180")
  client.api_base_for("https://tauri.localhost")
  |> should.equal("http://127.0.0.1:4180")
}

pub fn query_values_are_percent_encoded_test() {
  client.query_value("A&B+C#NA1") |> should.equal("A%26B%2BC%23NA1")
  client.query_value("Hide on bush") |> should.equal("Hide%20on%20bush")
  client.query_value("19.1") |> should.equal("19.1")
}
