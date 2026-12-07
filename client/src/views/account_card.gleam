//// The Hexglass community account: sign in by emailed link, code or Discord, pick
//// a handle, sign out. The card is hidden when accounts are not set up.

import gleam/option.{type Option, None, Some}
import hexglass/domain.{type AccountStatus}
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import ui/primitives

pub type AccountStep {
  /// Asking for an email address (or Discord).
  EnterEmail
  /// A code was sent to this address.
  EnterCode(email: String)
  /// The browser was opened for Discord; waiting for the player to return.
  WaitingForBrowser
}

pub type AccountConfig(msg) {
  AccountConfig(
    account: Option(AccountStatus),
    step: AccountStep,
    email_input: String,
    code_input: String,
    handle_input: String,
    name_input: String,
    editing: Bool,
    busy: Bool,
    notice: Option(String),
    on_email_input: fn(String) -> msg,
    on_code_input: fn(String) -> msg,
    on_handle_input: fn(String) -> msg,
    on_name_input: fn(String) -> msg,
    on_send_code: msg,
    on_verify_code: msg,
    on_use_other_email: msg,
    on_discord: msg,
    on_check_signed_in: msg,
    on_edit: msg,
    on_save_profile: msg,
    on_sign_out: msg,
  )
}

pub fn view(cfg: AccountConfig(msg)) -> Element(msg) {
  case cfg.account {
    Some(account) if account.configured ->
      html.div(
        [
          attribute.class("hg-detail-card"),
          attribute.attribute("data-test-id", "account-card"),
          attribute.attribute("aria-busy", case cfg.busy {
            True -> "true"
            False -> "false"
          }),
        ],
        [
          html.div([attribute.class("hg-hud-card-head")], [
            html.span([attribute.class("num hg-section-label")], [
              html.text("HEXGLASS ACCOUNT"),
            ]),
            html.span([attribute.class("num hg-muted")], [
              html.text(case account.signed_in {
                True -> "SIGNED IN"
                False -> "SIGNED OUT"
              }),
            ]),
          ]),
          case account.signed_in {
            False -> view_sign_in(cfg)
            True ->
              case account.needs_handle || cfg.editing {
                True -> view_profile_form(cfg, account)
                False -> view_signed_in(cfg, account)
              }
          },
          case cfg.notice {
            Some(text) ->
              html.p(
                [
                  attribute.class("hg-muted"),
                  attribute.attribute("data-test-id", "account-notice"),
                  attribute.attribute("role", "status"),
                ],
                [html.text(text)],
              )
            None -> element.none()
          },
        ],
      )
    _ -> element.none()
  }
}

fn note(text: String) -> Element(msg) {
  html.p([attribute.class("hg-muted")], [html.text(text)])
}

fn view_sign_in(cfg: AccountConfig(msg)) -> Element(msg) {
  case cfg.step {
    EnterEmail ->
      element.fragment([
        note(
          "Sign in to create and save comps. No password: we email you a sign-in link.",
        ),
        html.form(
          [
            attribute.class("hg-profile-connect-form"),
            event.on_submit(fn(_) { cfg.on_send_code }),
          ],
          [
            primitives.text_field(
              primitives.TextField(
                label: "Email address",
                test_id: "account-email",
                placeholder: "you@example.com",
                value: cfg.email_input,
                on_input: cfg.on_email_input,
              ),
              "",
            ),
            primitives.submit_button("EMAIL ME A LINK", "account-send-code"),
            primitives.action_button(
              "CONTINUE WITH DISCORD",
              primitives.QuietAction,
              "account-discord",
              cfg.on_discord,
            ),
          ],
        ),
      ])
    EnterCode(email) ->
      element.fragment([
        note(
          "We sent a sign-in email to "
          <> email
          <> ". Open its link on this computer, then press I'VE SIGNED IN. If the email shows a code, enter it instead.",
        ),
        html.form(
          [
            attribute.class("hg-profile-connect-form"),
            event.on_submit(fn(_) { cfg.on_verify_code }),
          ],
          [
            primitives.text_field(
              primitives.TextField(
                label: "Sign-in code",
                test_id: "account-code",
                placeholder: "123456",
                value: cfg.code_input,
                on_input: cfg.on_code_input,
              ),
              "",
            ),
            primitives.submit_button("SIGN IN", "account-verify-code"),
            primitives.action_button(
              "I'VE SIGNED IN",
              primitives.QuietAction,
              "account-check-link",
              cfg.on_check_signed_in,
            ),
            primitives.action_button(
              "USE A DIFFERENT EMAIL",
              primitives.QuietAction,
              "account-other-email",
              cfg.on_use_other_email,
            ),
          ],
        ),
      ])
    WaitingForBrowser ->
      element.fragment([
        note(
          "Finish signing in with Discord in your browser, then come back here.",
        ),
        html.div([attribute.class("hg-profile-connect-form")], [
          primitives.action_button(
            "I'VE SIGNED IN",
            primitives.PrimaryAction,
            "account-check",
            cfg.on_check_signed_in,
          ),
          primitives.action_button(
            "CANCEL",
            primitives.QuietAction,
            "account-other-email",
            cfg.on_use_other_email,
          ),
        ]),
      ])
  }
}

fn view_profile_form(
  cfg: AccountConfig(msg),
  account: AccountStatus,
) -> Element(msg) {
  element.fragment([
    note(case account.needs_handle {
      True ->
        "Pick a handle. It is shown on comps you publish: 3–24 letters, numbers or underscores."
      False -> "Handles are 3–24 letters, numbers or underscores."
    }),
    html.form(
      [
        attribute.class("hg-profile-connect-form"),
        event.on_submit(fn(_) { cfg.on_save_profile }),
      ],
      [
        primitives.text_field(
          primitives.TextField(
            label: "Handle",
            test_id: "account-handle",
            placeholder: "handle",
            value: cfg.handle_input,
            on_input: cfg.on_handle_input,
          ),
          "",
        ),
        primitives.text_field(
          primitives.TextField(
            label: "Display name",
            test_id: "account-name",
            placeholder: "Display name",
            value: cfg.name_input,
            on_input: cfg.on_name_input,
          ),
          "",
        ),
        primitives.submit_button("SAVE", "account-save-profile"),
        primitives.action_button(
          "SIGN OUT",
          primitives.QuietAction,
          "account-sign-out",
          cfg.on_sign_out,
        ),
      ],
    ),
  ])
}

fn view_signed_in(
  cfg: AccountConfig(msg),
  account: AccountStatus,
) -> Element(msg) {
  html.div([attribute.class("hg-profile-connect-form")], [
    html.span(
      [
        attribute.class("hg-detail-title"),
        attribute.attribute("data-test-id", "account-handle-label"),
      ],
      [html.text("@" <> account.handle)],
    ),
    html.span([attribute.class("hg-muted")], [
      html.text(case account.email {
        "" -> account.display_name
        email -> account.display_name <> " · " <> email
      }),
    ]),
    primitives.action_button(
      "EDIT",
      primitives.QuietAction,
      "account-edit",
      cfg.on_edit,
    ),
    primitives.action_button(
      "SIGN OUT",
      primitives.QuietAction,
      "account-sign-out",
      cfg.on_sign_out,
    ),
  ])
}
