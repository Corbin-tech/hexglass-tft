# Brand Research & Hexglass Brand Expansion Plan
*Research date: 2026-12-02. Sources: live homepage fetches (tftsense.gg, tactics.tools, dpm.lol, op.gg, u.gg, mobalytics.gg, linear.app, vercel.com, metatft.com/about), web search on brand systems/design breakdowns, and Riot Developer Portal policy text.*

# PART 1 — PER-BRAND ANALYSIS

## 1. tftsense.gg (TFT overlay coach — closest competitor pattern)
- **Color system:** near-black canvas, **white-to-gold wordmark** (gradient text on the huge "TFTSense" hero letters), **gold CTAs**, one **purple** Discord button. Gold reads "premium coach"; purple is reserved exclusively for Discord so it doesn't dilute the accent.
- **Typography/wordmark:** oversized display wordmark dominating the hero; heavy sans.
- **Hero composition:** giant wordmark → tagline → CTA row → trust line. Tagline (confirmed): **"Stop blaming the RNG. Start blaming us."** CTAs: **"Try Now"**, **"Download for Windows"**, **"Join the Discord"**. Trust line: **"Windows 10/11 · Reads Your Screen / No Memory · No Overwolf · Updated Every Set."**
- **Below-fold sections:** "Live in game — Watch the overlay play" (video/panel); "We back it up — We play the live set ourselves" (companion account **TFTSense#888 EUW**, match history cross-linked to OP.GG — social proof via transparency); "Some of our features — A coach in your overlay"; "What players say — Verified reviews, 4.9/5 from 7 verified reviews"; a **live set countdown** ("Set 18 ends in 7D:15H:44M — 92.7%") driving urgency; closing CTA "Get TFTSense — Join the community."
- **Tone:** cheeky, confident, gamer-native ("blame us" humor), compliance-forward phrasing ("reads only your screen and never game memory", "no Overwolf", "standalone Windows 10/11").
- **Takeaway for Hexglass:** the trust-line-under-CTAs pattern and the "we play it ourselves" proof loop are the two highest-converting ideas; but the gradient wordmark violates the zero-gradient rule (see Part 2 translation).

## 2. tactics.tools (data-first TFT stats)
- **Model:** no marketing hero at all — **data above the fold**. Homepage opens with a region selector (NA), a "Set Wrapped" promo banner, "Bookmarks", "Top Trends" (champion avg place + delta, e.g. 3.08 (−0.78)), and "Top Comps" cards with Play Rate / Place / Top 4 % / Win % / tempo tags.
- **Aesthetic:** dark, dense, table-like; numbers everywhere; scannable.
- **Takeaway:** the "show the product immediately" philosophy + dense stat cards; also the "wrapped"/set-recap banner as a recurring hook.

## 3. MetaTFT (web app + desktop overlay)
- **Nav structure (captured live):** grouped mega-nav — **Comps** (Double Up, Early Comps, PBE Comps, Pro Comps), **Stats** (Augments, Units, Data Explorer: Items/Traits/Trends, Wisp Tier List, Collab Variations, Tacticians), **Players** (Match History, Leaderboard, Pro Circuit, Rising, One Tricks, Spectate), **Tools** (In Game App, Vod Library, Replay Library, Tournament Data, Boardle, Stream Overlay), **Info** (Tables, Set Info, Guides, Patreon), **Team Builder**.
- **Hero/CTA pattern:** sticky banner "Want To Win More Games? Download the free MetaTFT in-game App — Download Now!" plus ad-block plea. Tagline: "Discover the TFT meta with stats and data."
- **Footer (captured verbatim):** link columns, then **exact Riot boilerplate**: *"MetaTFT isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing League of Legends. League of Legends™ and Riot Games are trademarks or registered trademarks of Riot Games, Inc."* plus Privacy / ToS / Advertise / Sitemap and © line.
- **Takeaway:** the grouped-nav + footer compliance boilerplate are directly reusable; MetaTFT is purple-accented — exactly what Hexglass must avoid.

## 4. dpm.lol (LoL stats — the "terminal clarity" reference)
- **Measured style:** **dense neutral-black data UI, translucent hairline borders, ONE periwinkle accent, small saturated "data colors" (cyan LP, lavender KDA, gold CTA)**, Plus Jakarta Sans, **small radii, no gradients**, Ctrl+K search, glass header card, tier-list/leaderboard tables, stat strip, news rail, "REMOVE ADS" pattern, and an app upsell card: **"DPM APP — Win more, think less. Live overlay, draft assistant & auto-clips. Included with Premium."**
- **Homepage:** tier list + player leaderboard immediately, then Recent News, then "most popular champions."
- **Takeaway:** this is the closest legal model for the flat dark HUD — one accent + semantic data colors + dense tables + an app-upsell card instead of ads.

## 5. lolchess.gg (dak.gg network)
- Dark theme, blue-ish accent, heavy SEO title pattern, pages per set (e.g. /tft/11), builder/meta/favorites, og-image per set. JS-gated behind bot check. Lower brand distinctiveness; purely utilitarian.

## 6. OP.GG
- **Dark-first by default**, multi-game hub with game-picker chips ("New"/"Beta" badges), persistent **"Get OP.GG for Desktop"** CTA + **"Remove ads"** upsell, footer organized as **Services / Apps / Language / Theme** columns. Red/coral accent, dense tables. Takeaway: game-picker chips with badges + persistent desktop-CTA + structured footer columns.

## 7. U.GG
- Minimal dark landing: kicker **"NEVER MISS YOUR HIGHLIGHTS"**, one product line, game grid, **"Download Now"**, **"Log In / Try PLUS Free"**. Tagline: **"Best Builds from the Best Data. Riot-approved."** Takeaway: one kicker + one product line + download CTA — extreme restraint.

## 8. Mobalytics
- Hero: all-caps **"JOIN OVER 10 MILLION GAMERS RANKING UP EVERYDAY"**, sub "…all-in-one companion that makes mastering your favorite games easier", CTA **"Download desktop app for Windows"**, game chips with "New" badges. Sections: benefit trio, **"users win more… It's science!"** claim, "The Mobalytics Improvement Loop" diagram. **Has a mascot** (commissioned via 99designs). Green/red score semantics. Cookie banner. Takeaway: numeric social proof in the headline + mascot + a named framework ("Improvement Loop") — directly analogous to Lumen.

## 9. Linear (dev-tool marketing polish)
- Tokens: bg ~#08090a, **accent #5e6ad2 (indigo)**, Inter, subtitle 18px/1.6 #8a8f98, CTA 6px radius, ghost buttons rgba(255,255,255,.02)+1px border, hairline card borders rgba(255,255,255,.08).
- Hero: **one headline + one subline + product screenshot filling the lower ~40% of viewport, cropped by the fold**, behind a subtle radial gradient glow (⚠️ Linear *does* use glow gradients — forbidden for Hexglass). Slim 64px nav, centered links, "Log in" + white pill CTA. Social proof line: "Linear powers over 50,000 product teams." Closing CTA row.
- Takeaway: headline-names-the-category, product-under-fold, hairline borders, tight line-height (~1.05) — all adoptable; the glow is not.

## 10. Vercel
- **Pure #000/#FFF**, ▲ triangle mark, **Geist Sans + Geist Mono**, **4–6px radius**, 64px sticky nav w/ backdrop blur, subtle **grid-pattern background**, mono uppercase 11–13px labels for metadata, sharp dual CTAs (solid + outlined). Takeaway: monochrome discipline + geometric mark + grid pattern + mono-caps labels — the grid pattern is a **flat, non-gradient** background device Hexglass can legally use.

## 11. Bloomberg Terminal (the "telemetry" reference)
- **Black ground, amber (#FFA028) as base font color** — Bloomberg UX: "amber and black has really become who we are." Green/red (or CVD-safe blue/red) for up/down, **monospace, data-dense grid layouts, flat, zero decoration**, function over form. Takeaway: amber-on-black + mono + dense tables = the exact ancestor of the Obsidian & Champagne Brass HUD.

### Cross-brand pattern summary
| Pattern | Who does it | Hexglass? |
|---|---|---|
| Huge wordmark hero + tagline + CTA row + trust line | tftsense | ✅ (flat two-tone wordmark instead of gradient) |
| Trust line: OS · data-source/compliance · no Overwolf · updated every patch/set | tftsense | ✅ adapt to "Riot-API compliant, no memory reads" |
| Product/data above the fold, no marketing hero | tactics.tools, dpm.lol | ✅ in-app; marketing site gets HUD mock |
| Persistent download CTA + ad-free/premium upsell | OP.GG, dpm.lol, MetaTFT | ✅ |
| Set countdown / "updated every set" freshness signal | tftsense | ✅ patch/set badge in nav + footer |
| Grouped nav + Riot boilerplate footer | MetaTFT | ✅ verbatim boilerplate |
| Numeric social proof headline | Mobalytics ("10M gamers") | ✅ |
| Mascot | Mobalytics | ✅ Lumen |
| Hairline borders, 4–6px radius, mono labels, grid bg | Linear/Vercel/dpm | ✅ all legal under the rules |
| Radial glow / gradient wordmark / neon | Linear, tftsense | ❌ translate to flat equivalents |
| Purple accent | MetaTFT, tftsense Discord btn | ❌ keep Discord button neutral-dark |

# PART 2 — HEXGLASS BRAND EXPANSION PLAN

## 2.1 Hard constraints → design tokens (the "flat terminal" system)

| Token | Value | Rule |
|---|---|---|
| Canvas (obsidian) | `--bg-canvas` page, `--bg-panel` / `--bg-elevated` raised panels | flat fills only; separation via **1px hairline borders** — never shadows-as-glow (Bloomberg/Linear pattern) |
| Accent (champagne brass) | `--accent-brass` primary, brighter on hover | used for: primary CTA fill, active tab underline, set/patch badge, key numbers. **Never as text-glow.** |
| Wordmark treatment | `HEX` in warm white, `GLASS` in flat brass — a **hard two-tone split, no gradient** (translates tftsense's white→gold letters into the zero-gradient rule). Suffix `// TAB` in mono, muted. | |
| Text | `--ink-primary`, `--ink-secondary`, muted | avoid pure #FFF |
| Data/semantic colors | delta gain/loss tokens, small doses | saturated but small; no neon |
| Radius | **max 4px** (panels/buttons 4px, chips/inputs 2px) | hard rule |
| Numbers | **mono with `font-variant-numeric: tabular-nums` everywhere a number appears** | Bloomberg rule |
| Backgrounds | flat obsidian; optional 1px hex/blueprint grid pattern at low opacity (Vercel-style, *not* a gradient); optional 1px brass top rule on the hero | no radial glows, no gradients, no noise textures |

**Typography scale:** Hero display 44–88px, weight 600–700, letter-spacing −0.03em; H1 40–48px/1.05; H2 28–32px; H3/card title 18–20px; Body 16px/1.6 secondary; Small 13px; **HUD label (mono, uppercase, 9–12px, tracking 0.08–0.12em)** — kickers, nav tabs, badges, trust line, footer legal: the Bloomberg/Vercel signature that sells "telemetry HUD".

## 2.2 Homepage hero composition (flat, dark, HUD) — shipped as T-059

Layout: 36px topbar (hairline bottom border) → hero = **centered column (max 860px)**, flat obsidian.

1. **Kicker (mono caps, brass dot):** `TFT SET 19 · PRISMATIC TOUR · PATCH 19.1 · TELEMETRY LIVE`
2. **Wordmark:** `HEX` (warm white) + `GLASS` (brass) two-tone, hard split, `//` optional, with **Lumen the Prism Owl** perched beside the lockup (flat vector, hex-pupils, 2-color).
3. **Headline:** **"Precision TFT telemetry, zero bloat."**
4. **Subhead (max ~62ch):** "Comps, augments, items and post-game review — Bayesian-shrunk honest stats, served as a flat tactical HUD. Reads only official Riot APIs; never your game memory."
5. **CTA trio (2–4px radius):** **BROWSE COMPS** (solid brass fill) · **OPEN EXPLORER** (hairline border) · **SET UP PROFILE** (hairline border).
6. **Trust line (mono 10px, muted, `·` separators):** `RIOT-API COMPLIANT · NO MEMORY READS · NO OVERWOLF · UPDATED EVERY PATCH`
7. **Live KPI strip (4 tiles, tabular mono):** `GAMES TRACKED · BASELINE AVG PLACE · BASELINE TOP 4 · COMPS INDEXED` — pulled from the live local API, so the hero is always honest data (tactics.tools "data above the fold" philosophy).
8. **Data grid below:** `TOP COMPS · SET 19` card (tier crest, name, AVG/TOP4/N, click → comp detail) + `TOP TRENDS · LARGEST DELTAS` card (delta badges, N) — both fed by the live comps/explorer responses.

Below-fold roadmap: stat strip (big tabular numbers), feature grid as hairline-divided cells (Bloomberg table look), "we play the live set ourselves" proof module (tftsense pattern), verified-reviews module, comparison table vs overlay tools, set countdown, closing CTA block.

## 2.3 Nav re-organization for 9 tabs — shipped as T-059

Single 36px topbar with **visual groups separated by 1px hairline dividers** (Bloomberg terminal-tab feel, no second row wasting vertical space):

- `HEXGLASS // TAB` brand lockup (fixed 176px, zero nav shift — T-038 contract kept)
- **HOME**
- ▏**COMPS · OFF-META · COLLAB** (meta group)
- ▏**LADDER · PROFILE · STUDY** (players group)
- ▏**NEWS · EXPLORER** (data group)
- right cluster: **PATCH 19.1 badge** (live from `/api/status`) · **SEARCH · ⌘K** · theme cycle · **HUD** · `Alt+T` hint

Rules: mono uppercase 10–11px labels, 2px radius hover, active = brass text + brass border (`hg-tab--active`), every nav button carries a `data-test-id="nav-<label>"` for UI tests. HUD mode keeps its dedicated topbar (no footer, no nav groups).

## 2.4 Footer spec — shipped as T-059

- **Link columns (mono-caps headers):** META (Comps, Off-Meta, Collab Builder) · PLAYERS (Ladder, Profile, Study Group) · DATA (News & Patches, Explorer) · COMPLIANCE (Official Riot API only, No memory reads, No Overwolf).
- **Riot boilerplate (verbatim, 9px muted):** *"Hexglass isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing League of Legends. League of Legends™ and Teamfight Tactics™ are trademarks or registered trademarks of Riot Games, Inc."* Plus: *"Hexglass uses the official Riot Games API and opt-in pixel capture of your own screen only. It performs no memory reads and does not modify the game client."*
- **Bottom bar:** `© 2026 HEXGLASS // SET 19 · PATCH 19.1` (live patch badge) · `DATA REFRESHED LOCALLY · 127.0.0.1 ONLY`.
- Never rendered in the Compact HUD.

## 2.5 Mascot — Lumen the Prism Owl (usage rules)
- Flat vector only, strictly 2-color (obsidian + champagne brass) with warm-white eyes; **hex-shaped pupils** tie to the TFT board + "Hexglass" name.
- Use in exactly 4 places: **topbar wordmark mark** (existing), **HOME hero lockup** (shipped), **empty/loading states** (existing `lumen_empty_state`), and the **STUDY** header. Never animated with glow. No purple anywhere on the owl.

## 2.6 Tone of voice
Terse, terminal-like, confident; sentences short; numbers always tabular; humor dry but restrained. Micro-copy bank:
- Buttons: `BROWSE COMPS` / `OPEN EXPLORER` / `SET UP PROFILE` / `VIEW ALL` / `EXPLORE`
- Empty state: `No comps indexed yet — Lumen is listening.`
- Freshness: `PATCH 19.1` badge + `TELEMETRY LIVE` kicker
- Error: `TELEMETRY OFFLINE` (kicker dims)
- Nav brand context: `HEXGLASS // HOME`, `HEXGLASS // COMPS`, … (existing `//` contract kept)

## 2.7 Keeping "Tactical Telemetry HUD" while adding marketing polish — do/don't
**Do:** hairline-divided grids (Bloomberg), mono-caps labels (Vercel), live-data hero (tactics.tools), trust line under CTAs (tftsense), live patch badge, two-tone wordmark, grouped nav with hairline dividers, Riot boilerplate footer (MetaTFT), mascot lockup (Mobalytics).
**Don't:** any `linear-gradient`/`radial-gradient` (including on text — the hard HEX|GLASS split replaces it), any glow/`box-shadow` with color, purple/violet anywhere, radius > 4px, non-tabular numbers, gray-on-gray low contrast, emoji in UI copy (use `■`, `//`, `·` glyphs).

## 2.8 Page map
`HOME` (hero + KPI + top comps + trends) → COMPS → OFF-META → COLLAB → LADDER → PROFILE → STUDY → NEWS → EXPLORER, all sharing the same topbar, footer, tokens, mono numbers, 4px radius, zero gradients. Marketing-site extras (pricing, comparison page, study-hall compliance articles, "Wrapped") are roadmap items T-063+.
