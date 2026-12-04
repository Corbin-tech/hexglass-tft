//// T-131: connected-accounts card, League-client offer and error messages
//// on the profile page.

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
  string.contains(page, "RIOT API") |> should.be_true
  string.contains(page, "identity-dev-key") |> should.be_false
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

pub fn identity_error_shows_the_server_message_test() {
  api.identity_error_from_body(
    "{\"error\":\"No Riot key: set HEXGLASS_RIOT_KEY\"}",
    "fallback",
  )
  |> should.equal("No Riot key: set HEXGLASS_RIOT_KEY")
  api.identity_error_from_body("not json", "fallback")
  |> should.equal("fallback")
}
