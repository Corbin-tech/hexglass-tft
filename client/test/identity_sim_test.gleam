//// T-131: connected-accounts card, League-client offer, icon challenge and
//// key messages on the profile page.

import api/client as api
import app/model as app_model
import gleam/string
import gleeunit/should
import hexglass/domain
import hexglass_client
import lustre/dev/simulate
import lustre/element

fn identity(accounts) {
  domain.LocalIdentity("local", "Local", accounts)
}

fn manual(name) {
  domain.IdentityAccount(name, "NA1", "NA1", domain.ManualClaim, False)
}

fn profile_sim() {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(app_model.PlayerProfile))
}

fn html(sim) -> String {
  simulate.view(sim) |> element.to_string
}

pub fn accounts_card_shows_method_and_private_badge_test() {
  let page =
    profile_sim()
    |> simulate.message(
      app_model.IdentityLoaded(
        Ok(
          identity([
            domain.IdentityAccount(
              "Hex",
              "NA1",
              "NA1",
              domain.VerifiedByDevKey,
              True,
            ),
            manual("Smurf"),
          ]),
        ),
      ),
    )
    |> html
  string.contains(page, "CONNECTED ACCOUNTS") |> should.be_true
  string.contains(page, "PRIVATE DATA ON") |> should.be_true
  string.contains(page, "LOOKUPS ONLY") |> should.be_true
  string.contains(page, "identity-verify-icon") |> should.be_true
  string.contains(page, "MY PROFILE · Hex#NA1") |> should.be_true
  // The lookup button no longer says CONNECT.
  string.contains(page, ">LOOK UP<") |> should.be_true
}

pub fn league_client_account_is_offered_until_connected_test() {
  let offered =
    profile_sim()
    |> simulate.message(app_model.IdentityLoaded(Ok(identity([]))))
    |> simulate.message(app_model.LcuSummonerFound("Desk", "NA1", "p-desk"))
  string.contains(html(offered), "Hexglass found Desk#NA1") |> should.be_true
  offered
  |> simulate.message(app_model.DismissLcuOffer)
  |> html
  |> string.contains("lcu-offer")
  |> should.be_false
  // An account that is already connected is not offered again.
  profile_sim()
  |> simulate.message(app_model.IdentityLoaded(Ok(identity([manual("Desk")]))))
  |> simulate.message(app_model.LcuSummonerFound("Desk", "NA1", "p-desk"))
  |> html
  |> string.contains("lcu-offer")
  |> should.be_false
}

pub fn icon_challenge_shows_the_icon_to_set_test() {
  profile_sim()
  |> simulate.message(app_model.IdentityLoaded(Ok(identity([manual("Hex")]))))
  |> simulate.message(app_model.IconStepDone("Hex#NA1", Ok(api.IconStarted(12))))
  |> html
  |> string.contains("Set your League profile icon to #12")
  |> should.be_true
}

pub fn rejected_dev_key_explains_the_24h_expiry_test() {
  api.identity_error_from_body(
    "{\"error\":\"Riot key rejected\",\"key_state\":\"expired\"}",
    "fallback",
  )
  |> string.contains("Dev keys expire every 24 hours")
  |> should.be_true
  api.identity_error_from_body("{\"expected_icon\":7}", "fallback")
  |> string.contains("Set icon #7")
  |> should.be_true
  api.identity_error_from_body("not json", "fallback")
  |> should.equal("fallback")
}

// A dev key loaded from the OS keychain (desktop) shows as saved with
// FORGET; an expired one says so; forgetting clears it.
pub fn saved_dev_key_states_test() {
  let saved =
    profile_sim()
    |> simulate.message(app_model.DevKeyLoaded(
      "RGAPI-12345678-abcd-ef01-2345-6789abcdef01",
      False,
    ))
  let page = html(saved)
  string.contains(page, "Saved in your OS keychain") |> should.be_true
  string.contains(page, "dev-key-forget") |> should.be_true
  simulate.model(saved).identity_dev_key
  |> should.equal("RGAPI-12345678-abcd-ef01-2345-6789abcdef01")

  profile_sim()
  |> simulate.message(app_model.DevKeyLoaded("RGAPI-x", True))
  |> html
  |> string.contains("dev-key-expired")
  |> should.be_true

  let forgotten = saved |> simulate.message(app_model.DevKeyForgotten)
  simulate.model(forgotten).identity_dev_key |> should.equal("")
  html(forgotten) |> string.contains("dev-key-forget") |> should.be_false
  // The browser build has no keychain, so it never offers REMEMBER.
  profile_sim()
  |> simulate.message(app_model.IdentityDevKeyChanged("RGAPI-typed"))
  |> html
  |> string.contains("dev-key-remember")
  |> should.be_false
}
