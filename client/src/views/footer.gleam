import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

/// Compact app-wide footer (T-059 / T-067): single-row quick nav links +
/// compact Riot legal boilerplate so workspace views keep maximum vertical
/// height. Hidden in Compact HUD mode.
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
  let nav_links = [
    #("comps", "Comps", cfg.on_open_comps),
    #("off-meta", "Off-Meta", cfg.on_open_off_meta),
    #("collab", "Collab", cfg.on_open_collab),
    #("ladder", "Ladder", cfg.on_open_ladder),
    #("profile", "Profile", cfg.on_open_profile),
    #("study", "Study", cfg.on_open_study),
    #("news", "News", cfg.on_open_news),
    #("explorer", "Explorer", cfg.on_open_explorer),
  ]

  html.footer(
    [
      attribute.class("hg-footer"),
      attribute.attribute("data-test-id", "app-footer"),
    ],
    [
      html.div([attribute.class("hg-footer-bar")], [
        html.span([attribute.class("num hg-footer-brand")], [
          html.text("© 2026 HEXGLASS // SET 19 · PATCH " <> cfg.active_patch),
        ]),
        html.div(
          [attribute.class("hg-footer-links")],
          list.map(nav_links, fn(link) {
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
        html.span([attribute.class("num hg-footer-fresh")], [
          html.text("RIOT API ONLY · NO MEMORY READS · 127.0.0.1"),
        ]),
      ]),
      html.p([attribute.class("hg-footer-legal")], [
        html.text(
          "Hexglass isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing League of Legends. League of Legends™ and Teamfight Tactics™ are trademarks or registered trademarks of Riot Games, Inc.",
        ),
      ]),
    ],
  )
}
