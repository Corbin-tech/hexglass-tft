# TFT Post-Game Match Review & Coaching — Research Report
*Date of research: 2026-12-02 (UTC) · Live set: Set 18 "Enchanted Wilds" (patch 18.6/18.7), Set 19 "Prismatic Tour" launching ~Dec 2, 2026.*

## 0. Data foundation: what Riot's APIs actually give you

### 0.1 Endpoints (developer.riotgames.com)

| Purpose | Endpoint | Routing |
|---|---|---|
| Riot ID → PUUID | `GET /riot/account/v1/accounts/by-riot-id/{gameName}/{tagLine}` | regional (`americas`/`europe`/`asia`) |
| PUUID → summoner | `GET /lol/summoner/v4/summoners/by-puuid/{puuid}` (shared) / TFT summoner-v1 | platform (`na1`, `euw1`, …) |
| Rank/LP (official) | `GET /tft/league/v1/entries/by-summoner/{encryptedSummonerId}` → `{tier, rank, leaguePoints, wins, losses, queueType}`; plus `/tft/league/v1/challenger|grandmaster|master` | platform |
| Match IDs | `GET /tft/match/v1/matches/by-puuid/{puuid}/ids?start=0&count=100[&queue=1100][&startTime][&endTime][&type]` | regional |
| Match detail | `GET /tft/match/v1/matches/{matchId}` | regional |
| Static data | Data Dragon `cdn/{ver}/data/en_US/tft-*.json` (items, traits, augments, queues, regalia) + CommunityDragon `raw.communitydragon.org` for full set JSON | CDN |

Rate limits: personal keys ≈ 20 req/min & 100 req/2 min; production keys higher. Riot docs note the match service is optimized for **fresh data** — recent matches are cheaper; don't backfill old sets.

### 0.2 match-v5 schema (what a review view is built on)

`info`: `game_datetime`, `game_length` (s), `game_version`, `queue_id`, `tft_set_number`, `tft_game_type`, `participants[]`.
Each `participant`:
- `puuid`, `placement` (1–8), `level` (final), `gold_left`, `last_round`, `total_damage_to_players`, `players_eliminated`, `time_eliminated`, `companion`
- `traits[]`: `{name, num_units, style, tier_current, tier_total}`
- `units[]`: `{character_id, name, itemNames[], rarity (cost), tier (stars)}` — **active board only, no bench, no per-round snapshots**
- **`augments[]` was removed in Set 13 (patch 14.23, Nov 2024)** — Mortdog: "removing Augments from the end of game and match history, and, therefore, from stats sites." It is gone from match-v5 and cannot be re-derived from the API.

Round decoding: `last_round` encodes stage×10 + sub-round (e.g. `32` ≈ 3-2); `stage = floor(last_round/10)`. There is **no TFT timeline endpoint** — match-v5 is end-of-game state only. Round-by-round data exists only if the player's own client captured it (MetaTFT overlay stores board/gold/HP/level per round for the *own* player only).

### 0.3 What the top tools present (presentation patterns to imitate)

- **tactics.tools** — profile header stat row: LP graph, games, avg place, Top4%, win%, avg final level, avg player damage, avg elimination round, avg star level, avg team cost, **"Contested" = % of your units also used by other players (a flexibility indicator)**, most-played units; per-game rows with placement badge, final board, items, traits; **Explorer** slices unit/item/augment stats with filters (placement delta, win rate, play rate, patch).
- **MetaTFT** — "Review your games in detail" match-history page; app-captured **round-by-round own-game timeline** (board, gold, HP, level, bench, W/L), comp detection, lobby scouting / win-chance / matchmaking tracking (app-side, in-game — note: lobby scouting *during* gameplay is what Riot's policy prohibits for overlays; post-game lobby review from match-v5 is fine).
- **tftsense** — post-game **"Recap"** card (peak gold, final level, round-by-round gold chart, augments taken read from *own screen via CV*, coaching takeaways) and **"Review / Leak finder"**: rules run over *your own* match history via your own Riot dev key, comparing against your own baseline with a "What to fix" list; My Profile has a Playstyle Radar. Post-Oct-2026 it reads only the player's own screen (shop/gold/level/bag) — never memory, never opponent boards.
- **Mobalytics** — **GPI (Gamer Performance Index)**: ML skill scores per category rendered as a playstyle "fingerprint"/radar, plus per-game advice ("what to do with your match history").
- **TopMETA** — per-player match rows: placement, level, gold left, board value, final board with items; loss-review heuristic: "losing with 30 gold left = held too long; losing at 0 gold from stage 4 = rolled too early."

## 1. Insight categories — data, computation, UI, phrasing

### 1.1 Pivot suggestions when contested
- **Data needed:** match-v5 `participants[].units[]` (character_id, rarity, tier) + `traits[]` for all 8 players; static comp database (cores, carries, item needs) from DataDragon/CommunityDragon (pre-game metadata — allowed anytime).
- **Computation:** build each player's carry set `C_p = {units with rarity ≥ 4}` and top traits by `style`. For the user u₀: `overlap(u₀,p) = |C_u0 ∩ C_p|` plus shared 5-costs. Contest flag: `overlap ≥ 2` (or any shared 2★ 5-cost). Pool math makes this concrete: **10 copies per 4-cost, 9 per 5-cost** in a shared pool of 1,227 champions — one contested opponent removes a fixed fraction of your carry. Cluster the lobby into comps by ≥3 shared units or same top-2 traits → "3 of 8 players ended on your carry X". Alternative scoring: comp c gets `itemFit(c) = |components(user's equipped items, via item.from decomposition) ∩ c.itemNeeds|` and `contest(c) = 0 if no other participant has ≥3 units of c.core`; rank and show **top 3 alternatives with reasons** (policy: give multiple choices, don't dictate).
- **UI:** lobby "comp map" — 8 mini-boards colored by cluster; your cluster highlighted; a "Contested ⚠" badge with overlap count; side panel "Pivot options" cards (core units, item fit icons, contested=none).
- **Example phrasing:** *"3 other players ended boards sharing your 4-cost carry (only 10 copies exist). Pivot options that fit your items and were uncontested this lobby: [Comp A — fits Shojin+Rod], [Comp B — uses your tank items]."*

### 1.2 Item slam timing & priority (slam vs greed)
- **Data needed:** `units[].itemNames[]` (equipped only — bench items are *not* in match-v5); DataDragon `tft-item.json` to decompose completed items into components (`item.from`), flag radiant/artifact items; static BiS tables per champion; `gold_left`, `last_round`.
- **Computation:** equipped-item count vs `last_round` (proxy for slam timing — caveat: can't see bench/timing from API); per carry: compare equipped items vs static BiS → `BiS score`; classify each equipped item flexible (e.g., Sunfire, Warmog's, Statikk) vs committed; leftover items on low-cost units at exit = holder items never transferred. Component priority order (static rule): tank item if frontline unstarred → carry item if 2★ carry → utility; slam when holding components is costing HP/streak; by 3-2 target ~6 completed items.
- **UI:** item grid on your board with ✓/⚠ vs BiS; "Slam log" card: items built, holder→carry transfer suggestions ("IE still on your 2-cost — move to your 2★ carry"); greed flag when `gold_left` high + few equipped items late.
- **Example phrasing:** *"You exited 4-6 with 2 completed items on a 3-cost and 41 gold — you greeded components through stage 4. Flexible slams (Sunfire/Shiv) preserve streak gold that out-earns the BiS gap."*

### 1.3 Roll vs level decisions
- **Data needed:** own `level`, `last_round`, `gold_left`, `placement`; lobby `participants[].level/last_round` (tempo); static tables: XP costs (L8→9 = 68 XP = 68 gold; cumulative L9 = 202), shop odds by level, standard timings (L7 @ 3-5 keeping 30g+ / 40g+ if losing; L8 @ 4-1/4-2; roll a bit at 8 on 4-2 to stabilize; L9 @ 5-2), roll levels (1-cost L4-5, 2-cost L6, 3-cost L7, 4-cost L8, 5-cost L9+). HP is **not** in match-v5 — use `last_round`/`time_eliminated`/`players_eliminated` as proxies.
- **Computation:** `expectedLevel(round)` from timing table → `levelDelta = level − expected(last_round)`; heuristics: `gold_left ≥ 30 && levelDelta < 0` → "held gold / leveled late"; `gold_left < 10 && last_round ≥ 4-x && placement ≥ 5` → "rolled everything, no stabilization"; lobby tempo = % of lobby at level ≥ 9 by your exit round; roll efficiency for your comp type = (stars on board) vs cost rolled at (peak-odds level per cost).
- **UI:** stage timeline strip (2-1 → exit) with your level curve markers vs standard timings; lobby tempo bar ("5/8 players hit 9 by 5-1 — high tempo lobby"); verdict chips per stage ("3-5: you stayed 6 with 52g — missed L7 spike").
- **Example phrasing:** *"You hit level 8 at 4-5 with 12 gold — 3 rounds later than the 4-2 standard in a lobby where 6/8 were already 8. Leveling 68g to 9 on 5-2 was available but you rolled at 8 instead."*

### 1.4 Augment evaluation — ⚠ hardest compliance category
- **Data needed:** **match-v5 no longer returns augments (removed Set 13 / patch 14.23).** Only paths: (a) user self-reports via a post-game journal form; (b) optional own-screen OCR of the *player's own* post-game screen (reading your own screen ≠ memory read; TFTSense does this with CV). Never from the API, never opponent augments.
- **Computation:** categorize each logged augment via static metadata tags (combat / econ / artifact / support / trait) from DataDragon; align with game state proxies at the pick stage (stage ≈ from pick order 1/2/3 → 2-1/3-2/4-2 etc.; streak state inferred from §1.5); **do not compute or display win rates** — Riot policy bans win-rate display for Legends/Legend-based augments on *all* surfaces, and since Set 13 Riot deliberately removed augment data so stats can't drive picks. Own-journal placement averages are your own stats (allowed) but show small-sample caveats and no population win rates.
- **UI:** "Augment journal" row (pick #, stage, your pick, category tag, what you passed — self-entered); insight cards like "combat augment taken while loss-streaking" framed as trade-off explanation, not win-rate claims.
- **Example phrasing:** *"Pick 2 at ~3-2: you logged a combat augment. With an inferred loss streak, econ/HP augments usually convert better — this is a pattern, not a stat."*

### 1.5 Loss-streak / open-fort decisions
- **Data needed:** `placement`, `last_round`, `gold_left`, `level`; streak gold table (win & loss streaks identical: **2–4 → +1g, 5 → +2g, 6+ → +3g**; a win also pays +1); interest (1g per 10 held, cap 5 at 50+).
- **Computation (inference — flag confidence):** `placement ≥ 7 && last_round ≤ 3-x && gold_left ≥ 40 && level ≤ 6` → consistent with open-fort/loss-streak econ; `gold_left ≥ 50` at exit = sat on interest cap all game. What the API *cannot* show: round-by-round W/L — label these "inferred". Max income context: 5 base + 5 interest + 3 streak + 1 win = 14g/round vs 5g floor.
- **UI:** econ card with "inferred play pattern" chip (Open fort / Streak econ / Tempo) + confidence %; streak-gold table tooltip; "what it cost" = HP proxy via exit round vs lobby.
- **Example phrasing:** *"You exited 8th at 3-4 with 52 gold and level 6 — consistent with a full open fort (streak gold +3/round at 6+, interest capped). It paid econ but left you level 6 vs a lobby averaging 7."*

### 1.6 Max-cap & level 9/10 transitions
- **Data needed:** own + lobby `level`, `units[]` (rarity/tier), `traits[]` (`tier_current`/`tier_total`/`style`); static trait breakpoint tables, shop odds (5-cost: **L8 3%, L9 15%/slot (~56% any 5-cost per shop; 1.5%/slot for a *specific* 5-cost), L10 25%**), pool (9 copies per 5-cost).
- **Computation:** board value `BV = Σ cost × 3^(stars−1)`; compare to lobby mean BV at exit → "your board was X% weaker than lobby average"; cap analysis: did you reach 9 by ~5-2? 2★ 5-cost count; expected rolls to 2★ a specific 5-cost at L9 ≈ `2 / (5 × 0.015)` ≈ 27 rolls ≈ 54g (vs L10 25%/10 = 2.5%/slot); trait audit: active breakpoints (`tier_current == tier_total` with style ≥ 1) vs "dead" traits (no next breakpoint within 1 unit) → drop candidates; adds = strong 5-costs whose copies aren't held by others (contested check from §1.1).
- **UI:** "Cap board" graphic vs lobby average; trait breakpoint steppers (e.g., "Bruiser 4/6 — adding 1 unit activates 6"); drop/add list with reasons; roll-cost calculator chip.
- **Example phrasing:** *"You capped at level 9 with a 1★ 5-cost and a dead trait (trait X 2/4, no breakpoint at 3). Dropping the 1-cost for the uncontested 5-cost Y and breaking trait Z→W would have raised board value ~18%."*

### 1.7 Early-game item holders per comp
- **Data needed:** static per-set holder tables (comp → early holders → final carry transfer chain) — pre-game metadata, allowed; own `units[]` to detect items left on low-cost units at exit.
- **Computation:** match user's final comp (cluster from §1.1) to holder table; `leftover = units with rarity ≤ 2 and itemNames.length ≥ 1` → items never transferred off holders; recommend the transfer chain.
- **UI:** holder-chain diagram (2-cost holder → 4-cost carry) with the items that should move; warning badge on un-transferred items.
- **Example phrasing:** *"Shojin sat on your 2★ 2-cost all game — in this comp it belongs on your 2★ 4-cost carry; that alone is most of a round's damage."*

### 1.8 Best openers by delta
- **Data needed:** static per-patch opener tier lists (aggregate stats — allowed pre-game as static recommendations); own match history for "delta": `avg(placement) grouped by final-board comp / by self-logged opener`. **API limitation:** match-v5 has no stage-2 board, so true opener deltas can't come from the API — use (a) static opener guidance, (b) own-history aggregates on final comps, (c) optional self-logged openers (pairs, early 3/4-cost hits, spat/emblem, true-damage openers).
- **Computation:** `delta(comp) = avgPlacement(games ending on comp) − avgPlacement(all games)` over own history (N shown); opener archetypes keyed to item slams (Shojin/Guinsoo/Spark slams), early pairs, emblem/spat, True Damage-style openers.
- **UI:** "Your openers" card: archetype chips with your avg placement and sample size; static "best openers this patch" list (clearly labeled pre-game static data).
- **Example phrasing:** *"In your last 20 games, ending on comp X averaged 3.2 (n=8) vs your 4.6 overall — X is your reliable line; opener archetype that feeds it: early AD pair + Shojin slam."*

### 1.9 "Best comps to force" lists per patch + force conditions
- **Data needed:** per-patch aggregate comp stats (placement/win/play rate from crawled match-v5 data — aggregate stats allowed post-game); lobby contest data from the specific match (§1.1); static comp DB for item fit.
- **Computation:** tier list sorted by avg placement with play-rate and "force conditions" checklist per comp: uncontested (post-game lobby check), items fit, carry hits (self-logged), HP/exit-round proxy. Always present as a **menu of options with conditions**, never "always force X" (policy: increase decision diversity, don't remove decisions).
- **UI:** tier list (S/A/B) with per-comp "force when…" chips; in a specific game review, a "was this comp forceable here?" verdict using that lobby's contest data.
- **Example phrasing:** *"Comp A was S-tier this patch (avg place 3.1, 12% play rate). In this lobby it was taken by 2 others — forcing it here drops its expected value; comp B (A-tier, uncontested, fits your items) was the better line."*

## 2. Riot API / TOS compliance checklist (as of Dec 2026)

| # | Rule | Source | Hexglass status |
|---|---|---|---|
| 1 | Product must be registered on the Developer Portal; display the required legal boilerplate ("not endorsed by Riot Games…") | developer.riotgames.com/policies/general | Required |
| 2 | Approved use cases include **"training tools that allow players to view their own match histories and aggregate stats"** and **"pre-game best practices or post-game analysis are great spaces"**; overlays may show **static data available prior to the game** | support-developer.riotgames.com TFT policy | Post-game Game Review = explicitly approved space |
| 3 | **In-game overlays (incl. loading screen): no real-time data that immediately alters play; no tracking opponent champions/plays or predicting their next plays, incl. aggregate lobby stats; no dynamic suggestions based on current game state; unapproved use cases: scouting opponent boards, real-time info, dictating decisions** | TFT game policy | Hexglass shows **nothing in-game**; all lobby boards/insights only after match end from match-v5 |
| 4 | **"Post-game only"** is the safe pattern: compute insights when the match is over | policy + community practice | Game Review triggers on completed matches via match-v5 |
| 5 | **No memory reads / process injection since Oct 6, 2026**: Riot "begins proactively preventing game memory access by default for all unknown third-party applications" across LoL/TFT/VALORANT; known approved tools have grace until **April 2027** to move to official APIs | support.riotgames.com "Game Memory Access Removed for Third Party Apps" (Sep 29, 2026) | Hexglass = **API-only**; no memory, no injection, no LCU live-game scraping; optional own-screen CV only for self-journal (never opponent data) |
| 6 | **No augment data from the API since Set 13** (patch 14.23): augments removed from end-of-game screen, match history, and thus match-v5/stats sites | Mortdog X post 1856785428852216007; r/CompetitiveTFT | Augment features = manual/OCR self-journal only; show no augment data sourced from Riot match data |
| 7 | **Never display win rates for Legends / Legend-based augments** on any website, app, or overlay; static augment *metadata* available pre-game is allowed, but no win-rate claims | TFT game policy (Set 9 policy, still in force) | Journal shows categories/tags only, no win rates |
| 8 | No MMR/ELO calculators or alternative skill rankings; use official LP/rank from tft-league-v1 | General policies | Use league-v1 `leaguePoints/tier/rank` only |
| 9 | No de-anonymizing players beyond visible info; **don't expose historic Riot IDs** | General policies | Show current gameName#tagLine only |
| 10 | Respect rate limits; cache matches; fresh data cheaper; one product per key; HTTPS | developer portal | Standard |
| 11 | Highlight important decisions and **give multiple choices**; don't remove game decisions or bypass skill tests; protect the learning curve | TFT game policy | Every insight card shows 2–3 options + reasoning, never a single command |
| 12 | If monetized: registered product, free tier, transformative content | General policies | N/A design note |
| 13 | Use only official APIs for game data; Data Dragon/CommunityDragon for static assets with attribution | developer portal | match-v5/account-v1/league-v1 + DataDragon only |

**Key verbatim policy lines worth embedding in the compliance doc:** *"Apps and overlays during gameplay (including the loading screen) may not track your opponent's champions/plays or predict their next plays… including aggregate stats for both individual players and the lobby"*; *"Apps and overlays during the game may not include any real-time data that would improve a player's performance immediately"*; *"Products may not provide information that was not available prior to the game… cannot make suggestions based on the player's current game state"*; *"Pre-game best practices or post-game analysis are great spaces for this."*

## 3. Ten prioritized feature specs — "Game Review" view in Hexglass (compliant tracker)

Flow: profile → click a past game → **Game Review** page. All data from `tft-match-v1` (ids by-puuid → match) + `tft-league-v1` (LP) + DataDragon static data; everything computed post-game.

| Pri | Feature | What it does | Data & computation | Compliance notes |
|---|---|---|---|---|
| **P0-1** | **Game Review shell (match page)** | Header: placement badge, LP delta (league-v1 vs previous), duration (`game_length`), exit round (`last_round` → stage decode), level, gold left, damage, players eliminated; your final board w/ items & trait breakpoints; **lobby scoreboard with all 8 final boards** (click to expand any player) | `match-v5` match by id; static icons from DataDragon | Lobby boards shown **only post-game** — allowed (own match history use case); no in-game display |
| **P0-2** | **Econ discipline debrief** | Verdict chips: "held too long" (`gold_left ≥ 30` at exit with `level < expected`), "rolled too early" (`gold_left < 10` from 4-x, placement ≥5), "interest discipline" (gold-left histogram); compares your gold/level/exit-round vs lobby means | Heuristics on `gold_left`, `level`, `last_round`, `placement`; TopMETA-style phrasing | Pure post-game own+lobby aggregate from match-v5 |
| **P1-3** | **Contested & pivot analysis** | Lobby comp clustering (carry-set overlap, trait overlap), contest score with pool-size context (10×4-cost/9×5-cost), "Pivot options" cards: 2–3 alternative comps scored by item fit (decompose `itemNames` via `item.from`) and zero contest | §1.1 computation; static comp DB | Multiple options presented (diversity policy); no win-rate claims on augments |
| **P1-4** | **Board strength & max-cap review** | Board value vs lobby average at exit; level 9/10 attainment vs stage; 2★ 5-cost chase outcome with roll-cost math (L9 15%/slot vs L10 25%); trait breakpoint audit → drop/add suggestions; trait steppers | §1.6 computation | Post-game only |
| **P1-5** | **Item audit (slam vs greed)** | Equipped items vs static BiS per carry; flexible-vs-committed classification; un-transferred holder items flagged (items on ≤2-cost units at exit); component priority order guidance; caveat label that bench/timing isn't in match-v5 | §1.2 + §1.7 computation | Static BiS = pre-game metadata, allowed |
| **P2-6** | **Roll vs level timeline** | Stage strip 2-1→exit with your level markers vs standard timings (L7@3-5, L8@4-2, L9@5-2); level delta per stage; lobby tempo (% at L9+ by your exit round); per-cost roll-efficiency (rolled at peak-odds level?) | §1.3 computation; static XP/odds tables | Post-game |
| **P2-7** | **Streak / open-fort inference** | Inferred pattern chip (win-streak / loss-streak / open-fort / tempo) with confidence %, from placement+exit round+gold+level; streak-gold table (2–4:+1, 5:+2, 6+:+3); "what it cost" HP proxy vs lobby exit rounds | §1.5 computation | Explicitly labeled inference — no round-by-round W/L exists in API |
| **P2-8** | **Own-history "Leaks" panel (across games)** | Mines your match history: per-comp avg placement & delta, econ habit frequencies (held-too-long rate), contest rate, exit-stage distribution; "What to fix" top-3 list vs your own baseline | Aggregate over `matches/by-puuid` list | Explicitly approved: "training tools… own match histories and aggregate stats" (tftsense leak-finder analog) |
| **P3-9** | **Augment journal (self-reported)** | Post-game form/OCR of your own recap screen to log the 3 offered + your pick per stage; category tags (combat/econ/artifact) from static metadata; trade-off explanations vs inferred game state; **no win rates, no legend-augment stats** | Manual/own-screen OCR only — match-v5 has no augments since Set 13 | TOS-critical: never display augment win rates (esp. Legend-based); never source from API |
| **P3-10** | **Patch force-list + per-game forceability verdict** | Static per-patch tier list of comps (avg place/play rate from aggregate crawl) with "force when…" condition chips; in a game review, "was comp X forceable in this lobby?" verdict using that lobby's contest data + your item fit | §1.9 + static aggregates | Static pre-game recommendations allowed; always show alternatives; no dictating |

**Suggested build order:** P0-1 → P0-2 (core loop: click game → see what happened + econ verdict) → P1-3/4/5 (the three "why did I lose/win" panels) → P2-6/7/8 (trend mining) → P3-9/10 (optional self-journal + meta lists).

## 4. Key sources
- Riot Developer Portal — General policies (May 29, 2025): developer.riotgames.com/policies/general · TFT docs: developer.riotgames.com/docs/tft
- Riot Developer Relations — Teamfight Tactics Developer API Policy (full game policy incl. in-game overlay prohibitions, approved use cases): support-developer.riotgames.com/hc/en-us/articles/22698732381587
- Riot Support — "Game Memory Access Removed for Third Party Apps" (Sep 29, 2026; effective **Oct 6, 2026**; approved-tool grace to **April 2027**): support.riotgames.com/en-us/riot/performance/game-memory-access-removed-for-third-party-apps
- Mortdog on X (Nov 2024) — augments removed from end-of-game/match history (Set 13, patch 14.23) · r/CompetitiveTFT "Update on Augments on End of Game Screen"
- Riot DevRel on X (Jun 2023) — Legend/Legend-augment win-rate display ban
- Mechanics (Set 18, verified Nov 2026): shop odds/XP/pool/streaks — noxutft.com/tft-shop-odds; tftsense.gg/study-hall fundamentals & leveling guides; tft.ninja roll-odds & 4-cost econ; streaks 2–4:+1, 5:+2, 6+:+3 (patch 14.1/14.8, unchanged through 18.6)
- Tool presentation: tactics.tools (player stat row incl. "Contested", explorer), metatft.com (match history, round-by-round own-game capture), tftsense.gg (Recap + Leak finder via own Riot key; senseos.gg guide), mobalytics.gg (GPI), topmeta.gg (gold-left vs level loss heuristic)
