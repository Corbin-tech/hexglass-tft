//// Community account card on the profile page.

import app/model as app_model
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass_client
import lustre/dev/simulate
import lustre/element

fn profile_sim() {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(app_model.PlayerProfile))
}

fn html(sim) -> String {
  simulate.view(sim) |> element.to_string
}

fn signed_in(handle: String, needs_handle: Bool) -> domain.AccountStatus {
  domain.AccountStatus(
    configured: True,
    signed_in: True,
    email: "a@example.com",
    handle:,
    display_name: "Lumen",
    needs_handle:,
  )
}

pub fn card_is_hidden_until_accounts_are_set_up_test() {
  let page = profile_sim() |> html
  string.contains(page, "account-card") |> should.be_false
  let page =
    profile_sim()
    |> simulate.message(
      app_model.AccountLoaded(Ok(domain.signed_out_account(False))),
    )
    |> html
  string.contains(page, "account-card") |> should.be_false
}

pub fn signed_out_offers_email_code_and_discord_test() {
  let page =
    profile_sim()
    |> simulate.message(
      app_model.AccountLoaded(Ok(domain.signed_out_account(True))),
    )
    |> html
  string.contains(page, "HEXGLASS ACCOUNT") |> should.be_true
  string.contains(page, "account-email") |> should.be_true
  string.contains(page, "EMAIL ME A LINK") |> should.be_true
  string.contains(page, "CONTINUE WITH DISCORD") |> should.be_true
  string.contains(page, "assword\"") |> should.be_false
}

pub fn code_step_names_the_address_and_can_go_back_test() {
  let sim =
    profile_sim()
    |> simulate.message(
      app_model.AccountLoaded(Ok(domain.signed_out_account(True))),
    )
    |> simulate.message(app_model.AccountCodeSent(Ok("a@example.com")))
  let page = html(sim)
  string.contains(page, "We sent a sign-in email to a@example.com.")
  |> should.be_true
  string.contains(page, "account-code") |> should.be_true
  let back = sim |> simulate.message(app_model.AccountUseOtherEmail) |> html
  string.contains(back, "account-email") |> should.be_true
}

pub fn new_account_is_asked_for_a_handle_test() {
  let page =
    profile_sim()
    |> simulate.message(
      app_model.AccountLoaded(Ok(signed_in("player_abc123", True))),
    )
    |> html
  string.contains(page, "Pick a handle.") |> should.be_true
  string.contains(page, "account-handle") |> should.be_true
  // The placeholder handle is not offered as a starting value.
  string.contains(page, "player_abc123") |> should.be_false
}

pub fn signed_in_shows_handle_edit_and_sign_out_test() {
  let sim =
    profile_sim()
    |> simulate.message(app_model.AccountLoaded(Ok(signed_in("Lumen", False))))
  let page = html(sim)
  string.contains(page, "@Lumen") |> should.be_true
  string.contains(page, "account-sign-out") |> should.be_true
  string.contains(page, "account-save-profile") |> should.be_false
  let editing = sim |> simulate.message(app_model.AccountEdit) |> html
  string.contains(editing, "account-save-profile") |> should.be_true
}
