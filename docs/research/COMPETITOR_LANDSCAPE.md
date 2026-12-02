# Competitive Landscape Research — TFT Stat Sites, Trackers & Overlays (2026-12-02)

*Research date: 2026-12-02 — Set 19 "Prismatic Tour" launch day (PBE Nov 17; patch 19.1). Full per-site profiles, feature matrix, UI/UX patterns to emulate, user complaints, and recommendations for Hexglass.*

## 0. Landscape snapshot & key Reddit sentiment signals
- **GM+ consensus (r/TeamfightTactics, r/CompetitiveTFT):** *tactics.tools* is the most-used site "to study what's good" (poll of 100 GM+ players); *MetaTFT* is the "quick glance" comps site and the most-downloaded overlay; *TFT Academy* for "why" behind builds (curated by Dishsoap); *lolchess* preferred for **historic/previous-set** data; *Metasrc* called "the most inaccurate stats site"; comp average-placement numbers on stat sites are distrusted ("really fake" — raw end-board data vs. curated); "every TFT meta site has a different list of top comps right now" (189 votes).
- **Fairness backlash:** "Meta websites completely kill flex play and ruin TFT" (442 votes); "biggest issue with TFT right now: tier lists + in-game overlays → mindless S-tier slamming"; a CompetitiveTFT hot take argues overlays should be forbidden while augment stats are gone.
- **Ban fear vs. reassurance:** "metatft is Bannable?" → "MetaTFT is in compliance with Riot's third-party app policies" (stated on metatft.com/download). Overlays that only show public info are widely considered safe ("you can go to a website and see it in-game anyway; just QoL, no alt-tab").
- **Overwolf resentment:** repeated threads ask for overlays that don't use Overwolf (Mobalytics/TFT Academy/MetaTFT-Overwolf route through it; Blitz, OP.GG, U.GG, MetaTFT-standalone, TFTSense don't).
- **Reliability complaints:** lolchess.gg 404 errors for weeks; TFT Academy 404s; set-launch black screens; sites slow to update at patch/set launch (Blitz still showing Set 18 guides on Set 19 launch day; tactics.tools still pushing "Set 18 Wrapped").

## 1. Per-site profiles

### 1.1 tactics.tools — the challenger favorite for raw stats
- **URLs:** https://tactics.tools/ · /explorer · /tier-list (champions/items/augments/traits) · /player/{region}/{name} · /patreon · beta rewrite at https://tft.tools/
- **Core features:** "In depth stats, analytics, match history, team builder"; **Explorer** — compare units, traits, augments, items by adding filters (free tier limited; **Advanced Explorer with unlimited filters is patron-only**); Top Comps/Units/Items/Traits/Trends; Tools (Tables, Perfect Synergies); player pages with match history; ranked & Double Up leaderboards; per-set info (Units/Traits/Items/Augments/Encounters/Synergy Grid); "Set 18 Wrapped" seasonal recap.
- **UI/UX:** dark theme; top-left **region selector** (NA default); homepage modules: "Bookmarks", NEW banner ("Set 18 Wrapped"), **Top Trends** = compact rows (unit icon, avg placement, green/red delta like `3.08 (-0.78)`), **Top Comps** = cards with stat grid (Play Rate / Place / Top 4% / Win %) plus **tag chips** (Core·Flex, "Level 7 Reroll", "Fast Level 8", "Items Dependent", "Consistent", "High Win %"), "View All" links; inline patron CTA banners in explorer.
- **Complaints/gaps:** ads (mitigated by Patreon); explorer filter limit paywalled; comp placement stats distrusted by some; augment stats gone since Set 13.
- **Monetization:** ads + **Patreon from US$2/month** (ad-free sitewide + Advanced Explorer); gift memberships.
- **Compliance:** Riot API (match-v1 etc.) for public match data; no overlay; standard "not endorsed by Riot" disclaimer.

### 1.2 MetaTFT (metatft.com) — biggest overlay + comps brand
- **URLs:** https://www.metatft.com/ · /comps · /units · /augments · /team-builder · /match-history · /download · /guides/how-to-use-the-metatft-app
- **Core features:** nav = **Augment Tier List · Comps · Guides · Leaderboards · Champions · Traits · Items · Portals · Rewards/Odds · Best Items · Trends · Builder/Tool**; plus **Data Explorer, TFT Vod Library, TFT Drop Tables, Replay Library, Tournament Data, Boardle, Stream Overlay**; **desktop app** (Overwolf **and** standalone Windows build): lobby scouting, win chance, matchup tracking, comp tracker, round-by-round match history, in-game comps overlay; website match history with LP tracking and "personalised playstyle tags".
- **Compliance note (big one):** MetaTFT's own guide states: *"Due to a recent policy change by Riot, we aren't allowed to display Augment stats any more. The Augments page is now a tier list maintained by our Meta Expert (SpencerTFT)."* Download page states compliance with Riot's third-party policies.
- **UI/UX:** persistent top nav; JS SPA; ad-blocker nag bar ("Ads help us keep MetaTFT free — please consider disabling it, or become a supporter!"); "Download Now!" banner; footer disclaimer + Patreon/Discord/X links.
- **Complaints:** comp avg placements called "fake"; ads; Overwolf version resented; augment stats removal reduced trust in its augment page.
- **Monetization:** ads + **Patreon** (supporter = ad-free + app perks); overlay free.

### 1.3 lolchess.gg — the "historic data" utilitarian
- **URLs:** https://lolchess.gg/ · /meta · /my-builder · /favorites · /profile/{region}/{id}/set18 · Google Play/iOS app.
- **Core features:** nav = Home, Comps, Guides, Leaderboards, Champions, Traits, Items, Augments, Portals, Rewards/Odds, Best Items, Trends, Masters, Favorites, Builder; team builder with import from Meta Trends; synergy calculators, cheat sheet, loaded dice, augment probability; challenger/GM cutoffs; event-mode leaderboards; mobile apps with offline access.
- **UI/UX:** dense utilitarian dark UI, Korean-origin design, favorites via cookie, per-set profile URLs.
- **Complaints:** intermittent **404 errors**; older design; mobile web blocked for bots.
- **Monetization:** ads; free mobile app.
- **Compliance:** standard disclaimer; API-based.

### 1.4 dpm.lol — LoL-first now; TFT legacy
- **URL:** https://dpm.lol/ (LoL tier lists, esports roster pages like /Major-TFT; "DPM APP" overlay = LoL draft assistant, win probability, auto-clips — Premium-gated).
- Historically a top-tier TFT stats site (Sets 11–14 era); in late 2026 its TFT surface is minimal — mostly pro-player profile aggregation. Treat as a **cautionary tale**: generalist sites let the TFT vertical decay. Monetization: ads ("REMOVE ADS") + DPM App Premium.

### 1.5 OP.GG TFT — the giant's polished entry
- **URLs:** https://op.gg/tft · /tft/tier-list · /tft/summoners/{region}/{id} · /tft/leaderboards/ranked · https://op.gg/desktop/en
- **Core features:** **tier list of comps/items/augments curated by Challenger players "with TFT Labs"** (S/A/B/C letter-grouped comp names); summoner profiles with match history per season (ranked/hyper roll/double up), win rate, avg placement, top synergies, most-used champions; ranked leaderboards by region/tier; **desktop app** (Windows/macOS, own runtime — no Overwolf; v2.5 added "Augment information to the TFT Comp Details page"); mobile app; coaching marketplace ("Rank Up in 3 Days"); TalkG community feed.
- **UI/UX:** region picker modal grid (15 regions); "AD / Remove Ads" CTA; latest-news rail; tier list with curation credit + "Watch the original video"; game-switcher header across all Riot/other games.
- **Complaints:** ads unless premium; tier list is opinion-curated (TFT Labs), not raw data — differs from other sites.
- **Monetization:** ads + OP.GG Premium ("Remove Ads") + desktop app + gigs marketplace.

### 1.6 tftsense.gg — deep dive (the "screen-reading coach" newcomer)
- **URLs:** https://tftsense.gg/ · /features/ · /pricing/ · /docs/ · /faq/ · /comparison/ · /study-hall/ · Discord discord.gg/W6GycyfBfB
- **What it is:** Windows-only **live coaching overlay** (Tauri 2 + Rust + Preact — same stack family as Hexglass) that does **pure computer vision on your own screen** — never reads game memory or the process, never automates input, no Overwolf. Reads gold/level/shop/board/phase several times per second; draws comp picks, **BUY/CONSIDER/SKIP shop calls**, econ/tempo (loss streaks, 35-gold rule, roll timing), BIS item builds + component path, board-formation bubbles on real hexes (one-time 4-corner calibration), augment take/avoid, AI Coach Chat (user's own Anthropic key), lobby scouting (rank/comps via public data), post-game recap + "Leaks finder" + player lookup, team builder, sub calls, per-level boards, comp builder; two modes: standard + Choncc event. Meta stats from its own crawl of 158,000+ ranked matches. Companion account "#888 EUW" publicly plays the set with the coach on.
- **Homepage:** dark hero, huge **TFTSENSE wordmark white+gold**, tagline *"Stop blaming the RNG. Start blaming us."* / "…and climb", CTAs **Try Now · Download for Windows · Join the Discord**, trust line *"Windows 10/11 · Reads Your Screen/No Memory · No Overwolf · Updated Every Set"*; sections: video ("Watch the overlay play"), "We back it up / We play the live set ourselves", feature bullet grid, **"Verified reviews" 4.9/5 from 7 verified reviews** with plan badges ("Lifetime verified"), live countdown **"Set 18 ends in 7Days : 15Hours…"** (scarcity), "Get TFTSense / Join the community".
- **Pricing:** **24-hour free trial** (one per machine, no card) · **Lifetime $17 one-time** ("Best value", highlighted, "174 current users") · **Monthly $3/mo** ("75 current users"); "No feature gates — same app, every plan"; sold by "Sense Apps"; unlocks on up to 3 machines; sign-in gate in-app. Limits: Intel/Nvidia only (**AMD not supported yet**), tuned for 1920×1080.
- **Compliance posture (worth copying):** FAQ explicitly says it never reads memory/process/input, quotes Riot's third-party policy, says "only Riot can rule… we claim no endorsement"; /study-hall/ articles quote Riot policy verbatim and warn "treat any promise of a ban-proof tool as a red flag"; coach uses **no Riot API** — API only for your own post-game stats and manual lobby lookup; "not affiliated with or endorsed by Riot Games" disclaimers everywhere; /comparison/ feature-matrix vs Mobalytics/MetaTFT/TFT Academy/Blitz/tactics.tools/LoLChess.
- **Complaints (from its own verified reviews + Reddit):** "has some glitches — forgets you sold a unit, calls for a discarded unit, item placement doesn't always work"; "needs work but more features than any tool"; AMD unsupported; calibration burden; Windows-only; solo-dev transparency.

### 1.7 tracker.gg (Tracker Network) — leaderboards + stream widgets
- **URLs:** https://tracker.gg/tft · /tft/leaderboards · /overlays · /apps
- **Features:** global/regional TFT leaderboards, player profiles/comparison vs friends & streamers, news, **free OBS/stream overlays/widgets for TFT**, in-game overlay via desktop app (Overwolf-based per Reddit), mobile app. Monetization: ads + **Premium = ad-free**. Site blocks scrapers.

### 1.8 Mobalytics.gg TFT — the multi-game platform
- **URLs:** https://www.mobalytics.gg/tft · /tft/team-comps · /tft/tier-list · /tft/glp/app-download · /tft/glp/plus
- **Features:** in-game overlay (Overwolf) + **TFT Live Companion** desktop app ("reads your champions, items and augments in-game and recommends the best comp"), **GPI**, personal match history, meta team comps, comps builder, augments, champions, tier list, guides (Frodan/Dishsoap videos), summoner search. Footer: "Mobalytics isn't endorsed by Riot Games…". App page: "The Mobalytics Overlay is in sync with Riot's Terms of Service… allowed by Vanguard."
- **UI/UX:** left **game-switcher rail** (20+ games), hero "Know what to play" + Live Companion card, card grid, resources footer.
- **Monetization:** ads + **Mobalytics PLUS** (expert videos, unlimited team comps, overlay upgrades, in-game recommendations).
- **Complaints:** Overwolf dependency + Windows-only app (Mac users get web only); paywalled recommendations; ads.

### 1.9 Blitz.gg TFT — overlay suite + guides
- **URLs:** https://blitz.gg/tft · /tft/set19/comps · /overlays/tft · /premium
- **Features:** comps/champions/traits/items stats pages with table columns **Patch · Tier · PR · Avg · Top 4%**; in-game overlays: **comps overlay, leveling-info overlay, matchup tracking overlay**; app/web: team planner; Set 19 champion guides; 17 languages. Monetization: ads + **Blitz Premium (ad-free)**. Desktop app is standalone (no Overwolf), talks with Riot before major features.

### 1.10 Porofessor — LoL-first, TFT secondary
- porofessor.gg website has TFT stats; Windows-only app; player tags, match analysis, pro replays; Pro €9.99/mo; runs standalone now. Reddit: fine for TFT stats on web, app is LoL-centric.

### 1.11 Honorable mentions
tftactics.gg (comps + overlay, "in sync with Riot's ToS"), tftacademy.com (Dishsoap-curated, slow per-patch, 404s), tftips.app (Japanese, by world champion **Title** — praised), tftable.cc (Chinese, "goated, very complete"), metasrc (called inaccurate), tftmeta.app, dataTFT explorer, tftset.com, sologesangs comp lists.

## 2. Feature comparison table (late 2026 / Set 19 era)

| Feature | tactics.tools | MetaTFT | lolchess.gg | OP.GG TFT | Mobalytics TFT | Blitz.gg | tracker.gg | tftsense.gg | dpm.lol |
|---|---|---|---|---|---|---|---|---|---|
| Comp tier list | ✅ data-driven | ✅ (curated comps) | ✅ | ✅ TFT Labs curated | ✅ expert + data | ✅ | ❌ | ✅ own crawl (158k matches) | ⚠️ minimal now |
| Explorer / raw stats (units/items/traits/augments) | ✅✅ best-in-class (patron = unlimited) | ✅ data explorer | ✅ | partial | ✅ | ✅ | ❌ | ❌ | ⚠️ |
| Augment win-rate stats | ❌ removed by Riot (Set 13) | ❌ now expert tier list | ❌ | ❌ (augment *info* in comp details only) | ⚠️ | ✅ page exists | ❌ | ❌ (take/avoid guidance in overlay) | — |
| Match history / profile | ✅ | ✅ (+ playstyle tags, LP viz) | ✅ (best for old sets) | ✅ per-season | ✅ personal MH | ✅ | ✅ | ✅ "My Profile" dashboard + 8-axis radar | ⚠️ pro profiles |
| Post-game review | ✅ | ✅ | ✅ | ✅ | ✅ GPI analysis | ⚠️ | ⚠️ | ✅ recap + "Leaks finder" | ⚠️ app auto-clips (LoL) |
| Leaderboards | ✅ ranked + Double Up | ✅ | ✅ (+ cutoffs, event boards) | ✅ ranked by region | ✅ | ⚠️ | ✅✅ core product | ❌ | ✅ (LoL) |
| Team builder | ✅ | ✅ | ✅ my-builder | ⚠️ | ✅ | ✅ planner | ❌ | ✅ in-overlay | — |
| In-game overlay | ❌ | ✅ (Overwolf + standalone) | ❌ (mobile app) | ✅ desktop app | ✅ Overwolf/Live Companion | ✅ | ✅ (Overwolf app + OBS widgets) | ✅ screen-CV coach, no Overwolf | ✅ LoL app |
| Live in-game advice | ❌ | ✅ comp tracker/scouting | ❌ | ⚠️ comp details | ✅ recommendations | ✅ leveling/comps | ⚠️ | ✅✅ full coach (shop/econ/items/positioning) | — |
| News/guides | ⚠️ | ✅ guides/vods | ✅ | ✅ + TalkG | ✅ videos | ✅ Set 19 guides | ✅ news | ✅ study-hall | ✅ news |
| Mobile app | ❌ | ❌ | ✅ iOS/Android | ✅ | ❌ | ❌ | ✅ | ❌ Windows-only | ✅ |
| Monetization | Ads + Patreon $2/mo | Ads + Patreon | Ads | Ads + Premium + gigs | Ads + PLUS | Ads + Premium | Ads + Premium | **No ads:** 24h trial, $3/mo, $17 lifetime | Ads + App premium |
| Data source / compliance | Riot API | Riot API + LCU overlay; "compliant" statement | Riot API | Riot API | Riot API + Overwolf; ToS-sync statement | Riot-approved standalone | Riot API | **No memory, screen-CV only; API only for own post-game; policy-quoting FAQ** | Riot API |

## 3. Riot API / TOS compliance landscape (critical for Hexglass)
- **Registration & API:** products serving players must register at developer.riotgames.com; TFT endpoints: account-v1 (Riot ID), summoner-v1, **tft-league-v1**, **tft-match-v1** (routing: americas/europe/asia/sea); Data Dragon per patch (Dec 2026 notice: TFT Data Dragon asset package path changes; from 19.1 exports auto-generated per TFT patch).
- **Hard rules (developer.riotgames.com/docs/tft + General Policies):** products **cannot display win rates for Legends/Legend-based Augments — on any website, app, or overlay**; overlays during gameplay **including loading screen** may not track/predict opponents' champions/plays (incl. aggregate per-player stats) and may not reveal hidden info; no automated input; **no MMR/ELO calculator alternatives**; third-party frontends must show **Riot IDs** instead of summoner names; respect rate limits; "not endorsed by Riot" disclaimers expected.
- **Augment data is gone:** since Set 13 Riot removed augments from the post-match screen **and the API** — that's why MetaTFT/tactics.tools can't show augment stats anymore. match-v1 still returns your own match (placement, board, items, traits, units), but augment fields are stripped.
- **Memory access blocked:** **since October 6, 2026, Riot proactively blocks game-memory reads by default for unknown third-party apps across League, TFT, VALORANT**; known approved tools get a grace period **until April 2027** to migrate to official APIs. → **A no-memory-read design is now both a compliance and a technical necessity.**
- **What compliant overlays do:** LCU Live Client API (own-game state only) and/or public API data; MetaTFT, TFTactics, Mobalytics all display "in sync with Riot's ToS / will not result in bans" statements. TFTSense's alternative: pure own-screen computer vision + "only Riot decides" transparency pages.

## 4. Top 15 UI/UX patterns to emulate
1. **tftsense.gg hero:** giant wordmark (white + gold accent), provocative one-line tagline, 3 CTAs (web try / OS download / Discord), and a **trust line under the CTAs** ("Windows 10/11 · No Memory Reads · No Overwolf · Updated Every Set").
2. **Scarcity countdown:** live "Set X ends in D:H:M:S" timer on homepage (tftsense).
3. **Verified social proof:** rating summary ("4.9/5 from 7 verified reviews") + review cards with **plan badges** (Lifetime/Monthly verified) (tftsense).
4. **Pricing with trial-first:** free 24h trial card ("no card required"), highlighted "Best value" **lifetime** card with live user count ("174 current users"), monthly card, "no feature gates" reassurance, refund/ToS links (tftsense). Contrast: Patreon $2/mo ad-free (tactics.tools).
5. **Region-first IA:** region selector in header (tactics.tools top-left; OP.GG modal grid of 15 regions).
6. **Homepage "Top Trends" list:** compact rows with icon, avg placement, colored delta arrows (tactics.tools).
7. **Comp cards with stat grid + tag chips:** Play Rate / Place / Top 4% / Win % + chips like "Fast 8", "Items Dependent", "High Win %", "Consistent" (tactics.tools Top Comps).
8. **Explorer pattern:** add filter chips to compare units/traits/augments/items side-by-side; inline upgrade CTA for advanced filters (tactics.tools /explorer; tft.tools beta nav: Stats = Top Comps/Units/Items/Traits/Explorer/Trends, Tools = Tables/Perfect Synergies, Players = leaderboards).
9. **Letter-grouped tier list with curation credit:** S/A/B/C comp names + "curated with TFT Labs" + video link (OP.GG); Blitz's table columns Patch/Tier/PR/Avg/Top4%.
10. **"App/Web vs In-Game Overlay" labeling on feature cards** (Blitz) — sets expectations, markets the overlay.
11. **Game-switcher rail** for cross-game platforms (Mobalytics left rail, OP.GG top game bar).
12. **Ad-block nag bar with supporter CTA** + persistent "Remove Ads" button (MetaTFT / OP.GG / tracker.gg).
13. **Compliance as a UI element:** footer "not endorsed by Riot" disclaimer on every page (MetaTFT, Mobalytics), plus dedicated safety/policy pages (tftactics "in sync with ToS"; tftsense /study-hall/ quoting Riot policy + "ban-proof promises are a red flag" warning).
14. **Comparison/matrix pages vs named competitors** (tftsense.gg/comparison/) — SEO + trust.
15. **"Wrapped" seasonal recap** pages (tactics.tools "Set 18 Wrapped") as bookmarkable, shareable personal stats — big retention hook at set end.
16. (Bonus) **Docs/quick-start with numbered steps + sign-in gate UX** (tftsense /docs/: installer → account gate → 1080p borderless → calibrate → hotkeys) and **built-in branded auto-updater** per set.

## 5. Top 10 gaps & complaints (from Reddit r/TeamfightTactics, r/CompetitiveTFT, site reviews)
1. **Augment stats vacuum:** Riot removed augment data (Set 13) — no site can show augment win rates; MetaTFT fell back to one expert's tier list; community split on whether that's good for the game. *Gap: honest "why we can't show this" communication (MetaTFT does it well).*
2. **Distrusted comp stats:** "comp avg placements on metatft are really fake"; every site's top-8 differs (raw end-board data vs curated vs pro opinion). *Gap: transparent methodology + confidence/sample-size indicators.*
3. **Ads & paywall friction:** adblock nag bars, "Remove Ads" premiums, patron-gated Advanced Explorer (tactics.tools), PLUS (Mobalytics). *Gap: a clean, ad-free-by-default desktop product is differentiated.*
4. **Overwolf resentment & Windows-only lock-in:** Mobalytics/TFT Academy/Porofessor/MetaTFT-Overwolf all require it; Mac users excluded. *Gap: standalone Tauri app on Win/macOS/Linux.*
5. **Ban anxiety & memory-reading crackdown:** Oct 6, 2026 Riot blocks memory reads for unknown apps; approved tools must migrate by Apr 2027. Players fear tools like screen/memory readers (TFTSense markets "no memory" hard). *Gap: explicit, quotable compliance page.*
6. **Set/patch-day lag:** sites slow to update (Blitz on Set 18 guides during Set 19 launch; TFT Academy slow per-patch, 404s; lolchess 404 weeks). *Gap: automated Data Dragon version pinning + PBE support + built-in updater.*
7. **Overlay fairness backlash:** "meta sites kill flex play" (442 votes); "should just forbid overlays" threads. *Gap: post-game-only tools sidestep this entirely — a positioning opportunity.*
8. **Coach-overlay glitches:** TFTSense reviews: missed shop units, stale sold units, wrong item placement, AMD unsupported, calibration burden, Windows capture frame. *Gap: if Hexglass touches live game at all, keep it read-only display; better: post-game only.*
9. **No single tool does everything:** users juggle tactics.tools (study) + MetaTFT (quick glance) + Academy (why) + lolchess (history) — a 100+ entry mega-list exists. *Gap: one coherent post-game analytics loop.*
10. **Mobile gap:** most overlays are Windows-only; only lolchess/OP.GG/tracker.gg have real mobile apps. *Gap: companion web (Lustre) syncing from the desktop tracker.*

## 6. Ten concrete recommendations for Hexglass (Gleam + Lustre + Tauri, Riot-TOS-compliant, post-game only)
1. **Data via Riot API only, registered product:** ship with your own registered dev key (or per-user key flow like TFTSense docs suggest); poll `tft-match-v1` by PUUID and diff match IDs **after** games end; pull ranks from `tft-league-v1`; display **Riot IDs** (gameName#tagLine), never bare summoner names; honor rate limits; footer disclaimer "not endorsed by Riot Games" on every screen (copy MetaTFT/Mobalytics/tftsense language).
2. **Hard "post-game only" rule, enforced in code:** the Tauri overlay shows **nothing during live play** — no shop calls, no econ prescriptions, no opponent tracking. Trigger UI only when a *new* match ID appears (i.e., game over) or when the client is in lobby/post-game. Publish a public compliance page quoting developer.riotgames.com/docs/tft (tftsense /study-hall/ pattern), stating: no memory reads (aligned with the Oct 6, 2026 Vanguard memory block), no process injection, no input automation, no hidden/opponent info, no augment win-rate display.
3. **Auto post-game "Match Recap" card:** when a new match is detected, show placement, comp played (from final board), items, traits, units, damage/gold stats from match-v1, LP delta from league-v1 — auto-triggered in-app.
4. **Personal analytics explorer over your own history** (tactics.tools Explorer pattern, but local & free): filter your own matches by comp/trait/item/unit; avg placement per comp, item performance on your carries, first-8 rate; **do not compute or display aggregate augment win rates** (banned); since match-v1 no longer returns augments post-Set 13, show augments only if the player opts into manual entry.
5. **"Leaks" post-game report** (TFTSense's Leaks-finder idea, computed offline): econ mistakes, over/under-leveling vs lobby, slam-vs-hold item decisions — derived purely from your own match timeline; frame as learning, never as live prescriptions.
6. **Session & seasonal "Wrapped":** LP graph, rank trajectory, playstyle radar, "Set 19 Wrapped" shareable recap card (tactics.tools pattern) + live "set ends in …" countdown for urgency.
7. **Local team planner / comp builder with share codes:** store boards in local SQLite via Gleam backend; export/import via short codes; Data Dragon icons pinned to the exact patch version (handle the Dec 2026 Data Dragon path change; auto-check version on launch).
8. **UI: adopt the proven dark + gold "glass" theme:** tftsense-style hero (wordmark, tagline, trust line "No Memory Reads · Official Riot API Only · Post-Game Only · Updated Every Set"), tactics.tools homepage modules (Top Trends with delta arrows, comp cards with stat grid + tag chips), verified-review section, pricing page with 24h trial / highlighted lifetime / monthly + user counts. Lustre SSR for marketing/stats pages (SEO, shareable profile pages), Tauri webview for the app shell.
9. **Monetization without ads in-app:** free core (match history + recap + basic explorer) + optional supporter tier — either Patreon $2–3/mo (tactics.tools model) or one-time lifetime ~$15–20 (tftsense $17 model, which converts well for desktop tools); "no feature gates" messaging; Discord community as retention.
10. **Cross-platform + fast set rollouts:** Tauri gives Windows/macOS/Linux in one build (answers the "Windows-only" and "Overwolf" complaints); PBE realm support on day 1; auto-updater + patch-pinned Data Dragon; optional lightweight lobby-scouting of **public profile data only** shown in lobby — never opponent play prediction.

**Bottom line:** the market splits into (a) raw-stats sites (tactics.tools wins on depth), (b) curated meta + overlays (MetaTFT, OP.GG/TFT Labs, Mobalytics, Blitz, TFT Academy), (c) leaderboard/stream tools (tracker.gg, lolchess), and (d) the new wave of live "coaches" (tftsense.gg) whose screen-reading, no-memory positioning is exactly where Riot's Oct-2026 policy is pushing everyone. The clear white space Hexglass can own: a **beautiful, ad-free, cross-platform, strictly post-game analytics companion** built on the official Riot API — no memory reads, no live prescriptions — with tactics.tools-style explorer depth, tftsense-style trust-first marketing, and a "Wrapped"-style seasonal hook.
