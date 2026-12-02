import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

/// App-wide footer (T-059): quick nav links, compliance columns, and the Riot
/// legal boilerplate required of registered Riot API products. Flat surfaces,
/// hairline borders only, rendered only in full-app mode (never in the HUD).
pub type FooterConfig(msg) {
  FooterConfig(
    active_patch: String,
    on_open_comps: msg,
    on_open_off_meta: msg,
    on_open_collab: msg,
    on_open_ladder: msg,
    on_open_profile: msg,
    on_open_study: msg,
    on_open_news: msg,
    on_open_explorer: msg,
  )
}

pub fn view(cfg: FooterConfig(msg)) -> Element(msg) {
  html.footer(
    [
      attribute.class("hg-footer"),
      attribute.attribute("data-test-id", "app-footer"),
    ],
    [
      html.div([attribute.class("hg-footer-cols")], [
        footer_col("META", [
          #("comps", "Comps", cfg.on_open_comps),
          #("off-meta", "Off-Meta", cfg.on_open_off_meta),
          #("collab", "Collab Builder", cfg.on_open_collab),
        ]),
        footer_col("PLAYERS", [
          #("ladder", "Ladder", cfg.on_open_ladder),
          #("profile", "Profile", cfg.on_open_profile),
          #("study", "Study Group", cfg.on_open_study),
        ]),
        footer_col("DATA", [
          #("news", "News & Patches", cfg.on_open_news),
          #("explorer", "Explorer", cfg.on_open_explorer),
        ]),
        footer_col("COMPLIANCE", [
          #("riot-api", "Official Riot API only", cfg.on_open_news),
          #("no-memory", "No memory reads", cfg.on_open_news),
          #("no-overwolf", "No Overwolf", cfg.on_open_news),
        ]),
      ]),
      html.p([attribute.class("hg-footer-legal")], [
        html.text(
          "Hexglass isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing League of Legends. League of Legends™ and Teamfight Tactics™ are trademarks or registered trademarks of Riot Games, Inc.",
        ),
      ]),
      html.p([attribute.class("hg-footer-legal hg-footer-legal--sub")], [
        html.text(
          "Hexglass uses the official Riot Games API and opt-in pixel capture of your own screen only. It performs no memory reads and does not modify the game client.",
        ),
      ]),
      html.div([attribute.class("hg-footer-bottom")], [
        html.span([attribute.class("num")], [
          html.text("© 2026 HEXGLASS // SET 19 · PATCH " <> cfg.active_patch),
        ]),
        html.span([attribute.class("num hg-footer-fresh")], [
          html.text("DATA REFRESHED LOCALLY · 127.0.0.1 ONLY"),
        ]),
      ]),
    ],
  )
}

fn footer_col(
  title: String,
  links: List(#(String, String, msg)),
) -> Element(msg) {
  html.div([attribute.class("hg-footer-col")], [
    html.span([attribute.class("hg-footer-col-title num")], [html.text(title)]),
    html.div(
      [attribute.class("hg-footer-links")],
      list.map(links, fn(link) {
        let #(test_id, label, msg) = link
        html.button(
          [
            attribute.class("hg-footer-link"),
            attribute.attribute("data-test-id", "footer-link-" <> test_id),
            event.on_click(msg),
          ],
          [html.text(label)],
        )
      }),
    ),
  ])
}
