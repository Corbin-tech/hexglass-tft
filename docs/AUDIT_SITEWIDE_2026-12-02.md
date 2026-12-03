# Hexglass Sitewide Audit — 2026-12-02 (Pass 4)

**Scope**: the whole repo: `shared/`, `server/`, `client/`, `desktop/`, CI, and docs. The live UI was checked at `http://localhost:1234` against the running API on `:4180`.
**Method**: the shepherd audit flow. First map the flows. Then look for bugs, risk, scale, missing tests, speed, and lean. Each finding names a concrete case.
**Assumed load**: one local user today. The roadmap targets a public site (`docs/API_SETUP.md` §0, T-086), so "public-site blocker" marks the findings that must close before a public deploy.
**Milestones**: the findings map to Phase 16 (`M1`..`M7`, tasks `T-090`..`T-116`) in `docs/ROADMAP.md`.

## 1. Gate status (all green)

| Check | Result |
| :--- | :--- |
| `make check` | PASS, exit 0 |
| `scripts/check_invariants.sh` | 6/6 |
| shared tests | 20 Erlang + 20 JS |
| server tests | 67 passed |
| client tests | 69 passed |
| `cargo check` + `cargo test` (desktop) | PASS, 10 tests |
| Live UI, 11 routes at 1440×900 | 0 console errors, 0 broken images, 0 horizontal overflow |

**What holds up**: all SQL is parameterized (`explorer_sql`, `augment_tiers_sql`, `comp_positioning_sql`, `comps_sql`). The origin guard (`web/router.gleam`) uses exact matching in both modes. Riot URL path segments are percent-encoded, and the region is a closed enum, so there is no SSRF. The desktop crate has no memory or hook APIs. The client has no raw hex, gradients, or inline `attribute.style`.

## 2. Findings (ranked)

Severity: **P0** = wrong data shown to users, or a public-site blocker. **P1** = a robustness, security, or compliance gap. **P2** = speed, lean, or doc hygiene.

### P0 — Data honesty and broken core flows

| ID | Where | Problem | Case (verified) | Fix | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| A-01 | `server/src/db/player_profile_sql.gleam:21,36-45` | The profile query ignores `riot_id`. It always returns the local `local_personal` ledger. | `GET /api/player?riot_id=Nobody%23EUW&region=EUW1` returns the same 12 matches as `HexPlayer#NA1`, labelled "Nobody#EUW". Verified live. | Filter by the looked-up PUUID. Resolve the Riot ID with the existing `riot_http.fetch_account_by_riot_id`. If the user has no key or no rows, return an honest empty state. | M1 · T-090 |
| A-02 | `player_profile_sql.gleam:78-85` (`estimate_lp`) | Rank and LP are calculated from the average placement and shown as real values. The LP climb graph is synthetic. | 12 seeded games → "MASTER · 650 LP" for any name. | Use league-v1 `by-puuid` (the URL builder exists in `riot_http.gleam`). If there is no data, show "—". Remove `estimate_lp`. | M1 · T-090 |
| A-03 | `server/src/db/leaderboard_sql.gleam:11-60` | The ladder is a hard-coded list of 100 real player names with invented LP, games, and average placement. An unknown region filter returns all 100 rows. | `GET /api/leaderboard?region=XYZ` → 100 entries. "Dishsoap · 1642 LP · AVG 3.31" is fabricated. **Public-site blocker**: it shows real people with stats that we made up. | Back the ladder with league-v1 `challenger` (`riot_http.challenger_league_url`) and cache it in SQLite. Until then, mark it DEMO with placeholder names. Reject unknown regions. | M1 · T-091 |
| A-04 | `server/src/ingest/news_feed.gleam:4` | The news is a static list with fixed dates and external URLs that nobody verified. It does not change between patches. | The HOME and NEWS cards show "Dec 11–13" items forever. Some links can 404. | Mark the feed "curated · as of <date>". Check each URL. Or read from an official feed with a cache. | M1 · T-092 |
| A-05 | `server/src/hexglass_server.gleam:26`, `web/handlers.gleam:405-420`, `desktop/src-tauri/Cargo.toml`, `desktop/src-tauri/src/lib.rs:1-3` | The augment ledger is not wired end to end. (a) `local_puuid` is the literal `"local_player"`, and real Match-v1 payloads never contain it, so `POST /api/reconcile` returns `reconciled: 0` for every real match. (b) The desktop crate has no HTTP client, no lockfile reader, and no poll loop. `lcu_watcher` is only a parser and a state machine, although the doc comment says that it posts to `/api/reconcile`. (c) Nothing fetches the match JSON that `/api/reconcile` expects. | A real game with Alt+A picks never enters `match_augments`. PERSONAL augment tiers show only seed rows. | Bind a real local identity (old Phase 14 identity work). Add a server-side "reconcile latest match for the local PUUID" path that uses `riot_http`. Wire the desktop LCU poll to call it on EndOfGame. | M3 · T-100..T-102 |
| A-06 | `client/src/api/client.gleam:71` + `client/gleam.toml [tools.lustre.dev] proxy` + `desktop/src-tauri/tauri.conf.json` `frontendDist` | The client calls relative `/api/...`. Only the Lustre dev proxy maps that path. A release build loads from `tauri://localhost`, which has no `/api`. The server is not bundled as a sidecar. | `release.yml` builds `dist`, and every fetch in the packaged overlay fails with "API OFFLINE". | Add an API base that points to `http://127.0.0.1:4180` when the origin is Tauri (the origin guard already allows `tauri://localhost`). Bundle the server as a sidecar or document the launch step. | M4 · T-103 |
| A-07 | `server/src/ingest/riot_match.gleam:325-400` | Ingest is not atomic. It checks that the match exists, then runs many autocommit INSERTs (match → units → items → traits). `server/src` has no transaction at all (`grep BEGIN` = 0). | A failure after the `matches` row is written leaves a partial board. A retry sees `exists = True` and skips it, so the board stays partial forever and skews Explorer stats. | Wrap each participant in `BEGIN IMMEDIATE … COMMIT` with `sqlight.exec`, and roll back on error. This also makes the bulk crawl much faster. | M2 · T-095 |
| A-08 | `server/src/ingest/oce_crawler.gleam:259-263` | The crawler writes `domain.Challenger` as the rank of all 8 participants in a Challenger player's lobby. | Master and GM lobby members count as Challenger, so the `rank=challenger` filter is wrong. | Store the rank per participant (league `by-puuid`, cached), or store "unknown" and leave those rows out of rank-floored queries. | M2 · T-096 |
| A-09 | `server/src/ingest/riot_match.gleam:143-161` | The patch comes from `game_version` `major.minor`. Riot's `game_version` is the League client version, which uses year-based numbers, not `19.x`. Ingest passes only because `is_set19_match` also accepts `tft_set_number == 19`. **Not verified, because no Riot key is set.** | Live rows may get a patch like `26.x` while the UI defaults to `19.1`, so the patch filter would hide all live data. | Check this against one live payload. Map the client version to the set patch in one shared function. Add a fixture test. | M2 · T-097 |
| A-10 | `server/src/db/seed.gleam:19,845,1180` | Seeded demo rows go into the real `public_riot` and `local_personal` scopes. Live sync then adds real rows to the same scopes, and no flag separates the two. HOME says "TELEMETRY LIVE". | After the first live sync, public comp stats mix invented games with real games. | Add an `is_demo` column, or use a separate demo DB. Seed only in local mode. Show a DEMO banner while demo rows are visible. | M1 · T-093 |
| A-11 | `shared/src/hexglass/stats.gleam:140-160`, `client/src/views/home.gleam:311-372`, `client/src/views/comps.gleam` | The tier floor is `n ≥ 3`. HOME TOP COMPS shows comps with N 1–4 and no LOW marker. COMPS shows a LOW badge, but its rows do not carry `hg-row--low-sample` (invariant #4). TOP TRENDS sorts by raw `|delta|`, so 1-game noise comes first. | "K/DA Ahri · S tier · n=4 · TOP4 100%" on HOME and COMPS. Verified live: COMPS has 0 elements with `.hg-row--low-sample`. | Raise the S/A floor (for example, n ≥ 20, otherwise "UNRANKED"). Add the LOW class and badge on HOME, COMPS, and PROFILE. Sort trends by shrunk delta with a sample floor. | M1 · T-094 |

### P1 — Robustness, security, compliance

| ID | Where | Problem | Case | Fix | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| A-12 | `scripts/check_invariants.sh` | `AGENTS.md` says that all 4 invariants are "mechanically enforced". The script never checks #4 (`num` / low-sample). It does not check `border-radius` (it checks only Tailwind `rounded-*`), it finds hex only inside quotes, and its compliance grep misses `WriteProcessMemory`, `CreateRemoteThread`, `LoadLibrary`, `task_for_pid`, and `vm_read`. Dependency direction is checked only for `shared/` imports. | A `border-radius: 12px` in `surface.css`, or a `CreateRemoteThread` call, passes the gate. A-11 got through for this reason. | Add these greps. Add a client test helper that asserts `num` and low-sample classes on rendered stat rows. Check the `gleam.toml` path deps for server and client. | M5 · T-107 |
| A-13 | `client/src/views/augment_popup.gleam:98-130` | The in-game popup shows an S/A/B/C tier crest and personal stats for each offered augment while the player chooses. This conflicts with Hard Invariant #1 ("NEVER add … real-time 'pick this now' prescriptions") and probably with Riot's third-party policy on in-game augment guidance. | During a 2-1 selection, the overlay ranks the three offers. | **Decision needed.** Either remove the tiers from the in-game popup and keep only the logger, or record a policy-checked exception in `docs/COMPLIANCE.md`. | M5 · T-106 |
| A-14 | `client/src/hexglass_client.gleam:785,1542,1582,1589,1656,1666,1712` | Fetch errors are either swallowed or always shown as "API OFFLINE". | When the server returns 500, Explorer and COMPS say "API OFFLINE". When ladder, news, guide, profile, or bookmarks fail, the panel stays blank with no message. | Map each `rsvp` error to offline, 4xx, or 5xx. Show a per-panel error state with a retry button. | M6 · T-108 |
| A-15 | `client/src/api/client.gleam:191` (and comp_id/region params) | The Riot ID encoding replaces only `#`. | A Riot ID with `&`, `+`, or `%` breaks the query string (`+` becomes a space). | Use `gleam/uri.percent_encode` for every query value. | M6 · T-109 |
| A-16 | HOME TOP TRENDS (`home.gleam:365`, explorer `display_name`) | Raw augment IDs are shown to users. | Live: `tft19_augment_spoilsofwari`, `tft19_augment_pandorasitems`. | Fix the name lookup on the server (the seed IDs use different case than the catalog keys). Add a test that no row has `display_name == entity_id` for catalog augments. | M6 · T-110 |
| A-17 | `desktop/src-tauri/tauri.conf.json` | No CSP is set (`app.security` is absent). The overlay loads remote images and runs always-on-top. | Injected markup in the webview could load any script. | Set a strict CSP: self, the API origin, and the Data Dragon and CDragon image hosts. | M4 · T-104 |
| A-18 | `server/src/ingest/oce_crawler.gleam:91-92`, `web/handlers.gleam:84` | `/api/sync/live` does the whole crawl inside one HTTP request: up to 1 + 20 + 400 Riot calls. No scheduled sync exists. | `?players=20&matches=20` with a dev key (100 requests per 2 min) blocks for minutes and stops at the rate limit. | Move the crawl to a supervised background process with a job status endpoint and an interval schedule. | M2 · T-099 |
| A-19 | `server/src/ingest/riot_http.gleam:82-98`, `oce_crawler.gleam:126` | An unknown region silently becomes NA1, but the report echoes the input. | `POST /api/sync/live?region=zz` crawls NA1 and reports `"region": "zz"`. | Return 400 for an unknown region. | M2 · T-098 |
| A-20 | `server/src/hexglass_server.gleam:19`, `.gitignore` | The DB path is the relative `hexglass.db`, so the file depends on the cwd. An untracked empty `server/priv/hexglass.db` exists, and `.gitignore` covers only `server/hexglass.db*`. | If the server starts from another folder, it seeds a new empty DB. `git add .` would commit a DB file. | Add `HEXGLASS_DB_PATH` to `config.gleam`. Ignore `*.db*`. Delete the stray file. | M7 · T-114 |
| A-21 | `server/src/db/player_profile_sql.gleam` `load_*` | DB errors become empty lists (`Error(_) -> []`). | A locked or corrupt DB shows boards with no units instead of an error. | Return `Result` up the stack, and let the handler return 500. | M1 · T-090 |

### P2 — Speed, lean, docs

| ID | Where | Problem | Fix | Milestone |
| :--- | :--- | :--- | :--- | :--- |
| A-22 | `player_profile_sql.gleam` | N+1 queries: 3 per match plus 1 per unit, about 200 queries for each profile. No child-table index starts with `(match_id, puuid)`. | Use one JOIN per table. Add `idx_units_match ON match_units(match_id, puuid)` (and the same for items and traits). | M7 · T-112 |
| A-23 | `server/src/db/explorer_sql.gleam:400` | The SQL hard-codes the shrinkage prior `10.0`. `stats.default_prior_weight` holds the same value in a second place. If one changes, the sort order and the shown shrunk value disagree. | Bind the prior as a parameter from `stats.default_prior_weight`. | M7 · T-113 |
| A-24 | git working tree | 93 changed or untracked files sit on `main`, with 18 new source files. CI has never run on this work. | Commit in reviewable slices on a branch and get CI green. | M7 · T-114 |
| A-25 | `docs/ROADMAP.md`, `docs/ARCHITECTURE.md` §3 | Two "Phase 14" blocks reuse `T-067`..`T-075`. T-061..T-080 still say READY, but STATE.md says they are DONE. The "frozen" contract list has 7 endpoints, and the router has 20. | Renumber the identity block, change the statuses, and update the contract list. | M7 · T-115 |
| A-26 | `client/src/hexglass_client.gleam` (2,599 lines), `views/explorer.gleam` (1,750) | Routing, model, update, and every hub's wiring are in one module, so each feature edits the same file. | Split by job (route/model, per-hub update modules). Do not split by line count. | M7 · T-116 |
| A-27 | `desktop/src-tauri/tauri.conf.json` `bundle.targets` | Only `dmg` and `app` are built, although CI checks Windows and most TFT players use Windows. | Add `msi`/`nsis` targets and a Windows release job. | M4 · T-105 |
| A-28 | HOME hero at 800 px width | The `BROWSE COMPS` button is clipped and `OPEN EXPLORER` is pushed off the screen. | Add a wrap rule for the hero CTA row below 960 px. | M6 · T-111 |

## 2b. Addendum — live Riot payload findings (same day, after the key was configured)

| ID | Where | Problem | Status |
| :--- | :--- | :--- | :--- |
| A-09 | `riot_match.extract_patch_from_version` | Confirmed: live `game_version` is `"TFT Unreal Version ?.?.?.?"`. | Fixed in T-097 (explicit fallback + fixture test). |
| A-29 | ingest decoders | **P0.** Every live ID uses the `DA_` scheme, and no catalog, seed or icon lookup matched it, so live-synced data had no names, icons or comp joins. | Fixed in T-097 (`shared/src/hexglass/riot_ids.gleam`). |
| A-30 | `set19_catalog`, `collab_solver` | Four stale item names, a wrong emblem and artifact pool, and 16 units with wrong trait lists. | Fixed in T-117 (Data Dragon 16.23.1 + 70 live matches). |
| A-32 | `conditional_comps_sql.gleam`, `seed.gleam` | The Off-Meta artifact comps recommend Unending Despair and Sniper's Focus, which are not in Set 19. | Fixed in T-118 (Rapid Firecannon, Mogul's Mail). |
| A-33 | `conditional_comps_sql.gleam:80-99` | Discovered artifact comps give every holder the same AP BiS and early holders, and raw-ID labels. | Open: T-119. |
| A-34 | `conditional_comps_sql.gleam` | The authored comps show hard-coded sample sizes and rates that nobody measured. | Open: T-120. |
| A-35 | `seed.gleam` `seed_extended_items_if_missing` | It added a copy of 21 demo item rows on every server boot (`INSERT OR IGNORE` with no unique key), which inflates Explorer item stats over time. | Fixed in T-118. Existing dev DBs keep the old copies. |
| A-31 | `riot_match.decode_match_json` (`/api/reconcile`) | It expects a custom flat JSON shape, so a real Riot payload is rejected with 400. | Open: folded into T-101. |
| — | `oce_crawler` | Apex tiers are empty in every region at set launch. A concurrent change (23:00) adds a tier cascade (Challenger → Iron I), and division-tier rows store `rank_tier = 0`. A-08 still applies to apex lobbies. | Partly addressed. |

## 3. Debt ledger

`server/src/ingest/riot_match.gleam` `extract_patch_from_version`: every live Set 19 match is labelled with the active patch. ceiling: one patch. upgrade: patch 19.2 ships. 1 marker, 0 with no trigger (the `riot_ids` trait marker was closed by T-117). Before T-097, no markers were in the source. The deferrals that exist live only in STATE.md prose (for example, T-082 "verify position against live payload"). M2 · T-097 now tracks that one.

## 4. Not checked

- Live Riot API behavior. No `HEXGLASS_RIOT_KEY` is set, so A-09 and the T-082 `position` field stay unverified.
- The Windows overlay at runtime, and the macOS overlay with the game running.
- Accessibility in depth (keyboard paths, ARIA, contrast ratios). Widths were checked only at 1440 and 800 px.
- `server/src/sync/signed_sync.gleam` crypto (algorithm agility, constant-time compare).
- Whether the content in `fundamentals.gleam` and `content/set-19-prismatic-tour/` is correct.
- Load and concurrency behavior of the single shared `sqlight` connection under many requests.
