//// T-099: the live Riot crawl runs as one background job (a registered
//// Erlang process), not inside the HTTP request. A second start while one
//// runs is refused. The last result is a JSON string for `/api/sync/status`.

import gleam/option.{type Option}

/// Starts `run` in the background. `Ok(job_id)`, or `Error(Nil)` when a job
/// is already running.
@external(erlang, "hexglass_http_ffi", "sync_start")
pub fn start(run: fn() -> String) -> Result(Int, Nil)

@external(erlang, "hexglass_http_ffi", "sync_running")
pub fn is_running() -> Bool

/// The JSON result of the last finished job, if any.
@external(erlang, "hexglass_http_ffi", "sync_last")
pub fn last_result() -> Option(String)
