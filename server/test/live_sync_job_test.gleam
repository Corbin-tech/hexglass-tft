//// T-099: one live sync at a time, run in the background, result kept.

import gleam/erlang/process
import gleam/option.{Some}
import gleeunit/should
import sync/live_sync_job

pub fn second_start_is_refused_while_running_test() {
  let slow = fn() {
    process.sleep(150)
    "{\"status\":\"synced\"}"
  }
  let assert Ok(_job_id) = live_sync_job.start(slow)
  live_sync_job.start(slow) |> should.equal(Error(Nil))
  live_sync_job.is_running() |> should.be_true
  process.sleep(400)
  live_sync_job.is_running() |> should.be_false
  live_sync_job.last_result() |> should.equal(Some("{\"status\":\"synced\"}"))
}

pub fn crashing_job_records_an_error_result_test() {
  process.sleep(50)
  let assert Ok(_) = live_sync_job.start(fn() { panic as "boom" })
  process.sleep(200)
  live_sync_job.is_running() |> should.be_false
  let assert Some(result) = live_sync_job.last_result()
  { result != "" } |> should.be_true
}
