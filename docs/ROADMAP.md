# Hexglass Active Roadmap

> **How to use (AX)**: do not read this whole file. Take the next task ID from the `STATE.md` queue, then read only its block:
> `grep -n "#### T-0NN" docs/ROADMAP.md` and read from that line to the next `####`.
> Finished phases 0–15 are in `docs/history/ROADMAP_ARCHIVE.md` (read only for history).
> Statuses: READY · BLOCKED (reason) · DONE (date). Mark DONE here and add ≤6 lines to `STATE.md`.

## Phase 16 — Sitewide Audit Remediation (`T-090`..`T-116`, Milestones `M1`..`M7`)

> Source: `docs/AUDIT_SITEWIDE_2026-12-02.md` (Pass 4). Each task names the audit finding IDs (`A-xx`) that it closes. Order of importance: correct → safe → holds under load → tested → fast → lean. **M1 and M2 block any public deploy** (the `HEXGLASS_TRUSTED_ORIGINS` flip from T-086).
>
> **Numbering note**: IDs are unique repo-wide. `T-084`..`T-086` were STATE-only work. The former duplicate Phase 14 identity block is now `T-130`..`T-138` (see Backlog).

```text
M1 Data Honesty ──► M2 Ingest Correctness ──► M3 Augment Ledger E2E
       │                                              │
       └──► M6 Client Resilience           M4 Desktop Distribution ◄┘
M5 Compliance & Guardrails (parallel, start now)
M7 Perf, Lean & Docs (parallel; T-114 commit hygiene FIRST)
```

### Milestone M1 — Data Honesty & Public-Site Blockers (P0)

#### T-090 · Player Profile Lookup by Riot ID + Real Rank (A-01, A-02, A-21)
- **Track**: A + C | **Depends On**: T-114 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/player_profile_sql.gleam`, `server/src/web/handlers.gleam` (`handle_player_profile`), `client/src/views/player_profile.gleam`, `server/test/` (new `player_profile_sql_test.gleam`)
- **Interface Contract**: Resolve `riot_id` to a PUUID with `riot_http.fetch_account_by_riot_id`. Filter `matches` by that PUUID. Get rank and LP from league-v1 `by-puuid` (`league_entries_by_puuid_url`). Delete `estimate_lp`. If there is no key or no rows, return an empty profile with `rank_label: "—"`, and the client shows an honest empty state. The `load_*` helpers return `Result`, and the handler maps a DB error to 500.
- **Non-Goals**: no new identity model (M3 owns local identity), no LP history (Riot gives no LP time series).
- **Verification Gate**: a test where two different Riot IDs return disjoint match lists. A test that an unknown ID returns 0 games and "—" rank. `make check`.
- **Result**: fetch_player_profile(conn, riot_id, region, resolve, rank_of): the Riot ID resolves to a PUUID (handler: account-v1), and matches are that PUUID's in any scope with the demo guard. Rank/LP come only from league-v1 RANKED_TFT (new riot_http.fetch_league_entries_by_puuid), else '—'. estimate_lp was deleted. An unresolvable ID returns an empty profile. Errors propagate (no more Error(_) -> []). Client: the rank pill shows UNRANKED / UNKNOWN for '—', and the graph is relabelled 'EST. LP TREND · FROM PLACEMENTS' with ~ values. Live check: a real synced player shows PLATINUM IV · 82 LP and 1 real match. Nobody#EUW shows —/0/0. Tests player_profile_sql_test (3). Gate PASS (server 93).

#### T-091 · Real Challenger Ladder from League-v1 (A-03)
- **Track**: A + C | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/leaderboard_sql.gleam`, `server/src/db/schema.sql` + `migrate.gleam` (new `ladder_cache` table), `server/src/web/handlers.gleam`, `client/src/views/leaderboard.gleam`, `client/src/views/home.gleam` (ladder card)
- **Interface Contract**: `GET /api/leaderboard?region=` reads a SQLite cache filled from `riot_http.fetch_challenger_league`, with a TTL. An unknown region returns 400. With no key, the response carries `source: "demo"`, the hard-coded roster uses placeholder names (no real players), and the UI shows a DEMO badge. Avg place and top-4 are shown only when they come from ingested matches (otherwise "—").
- **Non-Goals**: no live scouting of opponents (Hard Invariant #1).
- **Verification Gate**: a test that no real-name fixture entry exists in demo mode. A test that an unknown region returns 400. A test that the cache TTL refetches. `make check`.
- **Result**: leaderboard_sql rewritten around injected ApexFetch/NameLookup (live: Challenger+GM+Master via riot_http, account-v1 via new fetch_account_by_puuid). New tables ladder_cache (15-min TTL, stale cache on fetch failure) and riot_names (durable; at most 20 new lookups per request). Games = league wins+losses. Avg/top-4/win and top units come only from real ledger rows (avg_place 0.0 = unknown, shown as '—'). No key and no cache gives 100 'Demo Player N' rows with source 'demo' and a DEMO badge. The real-name roster was deleted. Shared: LeaderboardResponse.source (optional decode, default 'riot') with a round-trip test. Handler: unknown region 400 and alias normalization (na -> NA1). Client: DEMO badge, '—' for unknown stats on the ladder and HOME, and a 'LADDER IS EMPTY' state. Live: NA1 apex is still empty, so riot/0 entries; XYZ gives 400. Tests leaderboard_sql_test (5), router 400, shared round-trip, client demo badge. Gate PASS (server 99, client 80).

#### T-092 · Honest News Feed (A-04)
- **Track**: A + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/news_feed.gleam`, `client/src/views/news_feed.gleam`, `client/src/views/home.gleam` (news card)
- **Interface Contract**: Each item carries `as_of`. The UI labels the feed "CURATED · as of <date>". Check every URL by hand, and remove any that do not resolve. Optional: a cached fetch from an official RSS/JSON source behind a feature flag.
- **Verification Gate**: a test that every item has a non-empty `as_of` and an `https://` URL. `make check`.
- **Result**: NewsResponse.as_of (shared, optional decode, round-trip test). news_feed.as_of = 2026-12-03 with a re-check rule. All 7 URLs were verified live (HTTP 200; a made-up path on the same site returns 404, so the 200s are real). The client news header reads 'CURATED · AS OF <date>'. Deviation: as_of is feed-level, not per item (items keep date_label). Test news_feed_is_dated_and_https_test. Gate PASS (shared 27, server 100).

#### T-093 · Demo-Data Isolation (A-10)
- **Track**: A + C | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/{schema.sql,migrate.gleam,seed.gleam}`, `server/src/config.gleam`, every `server/src/db/*_sql.gleam` read path (WHERE clause only), `client/src/hexglass_client.gleam` (banner), `client/priv/static/surface.css`
- **Interface Contract**: `matches.is_demo INTEGER NOT NULL DEFAULT 0` (idempotent ALTER, same pattern as T-082). The seed writes `is_demo = 1`. The seed runs only when `trusted_origins == []` (local mode) or `HEXGLASS_SEED_DEMO=1`. Aggregates leave out demo rows as soon as any non-demo row exists in the scope. `/api/status` returns `demo_data: Bool`, and the client shows a DEMO banner and drops "TELEMETRY LIVE" while it is true.
- **Verification Gate**: a migration test on a legacy DB. A test that mixed demo and real rows aggregate only the real rows. `make check`.
- **Result**: matches.is_demo (schema + pre-schema ALTER like queue_id, idx_matches_live). NEW db/demo.gleam: live_rows_only(alias) guard (demo rows count only while their scope has no real rows) applied to explorer, comps, augment tiers, conditional comps (both queries), profile and positioning; demo_data_visible for /api/status demo_data. seed.mark_demo_rows (idempotent, seed prefixes only). config.seed_demo (HEXGLASS_SEED_DEMO; default on locally, off in trusted mode), and the server skips the seed when off. Client: StatusInfo.demo_data, and the HOME kicker reads DEMO DATA in place of TELEMETRY LIVE. Fixed alongside: comp_positioning carry subquery compared m.puuid = m.puuid (always true), so the carry was picked from all 8 players' units; now u.puuid = m.puuid. Live check: public scope now counts only the 8 real players. Tests: demo_isolation_test (3), seed_demo_defaults_test, client demo_data test. Gate PASS (server 90, client 79).

#### T-094 · Sample-Size Honesty Sitewide (A-11)
- **Track**: Shared + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/stats.gleam` (`assign_comp_tier`), `shared/test/hexglass_shared_test.gleam`, `client/src/views/{home,comps,player_profile}.gleam`, `client/test/{home,comps}_sim_test.gleam`
- **Interface Contract**: S and A tiers need `sample_size >= 20`. Below that, the tier is `TierC` with the "UNRANKED" label, or a new `Unranked` constructor with a codec round-trip. Every comp row and card on HOME, COMPS, and PROFILE carries `hg-row--low-sample` and the `LOW` badge when n < 50. HOME TOP TRENDS sorts by shrunk delta, with a floor of `n >= 5`.
- **Verification Gate**: a shared test that n = 4 with a perfect record is not S. Sim tests that assert the class on HOME and COMPS rows. `make check`.

### Milestone M2 — Ingest Correctness & Live Sync (P0/P1)
- **Result**: stats.assign_comp_tier caps n<20 at B (no new type; n<3 stays C), and the old n=12 S/A test expectations moved to n=25. New primitives.low_n_badge. hg-row--low-sample + LOW badge on HOME comp rows, HOME trend rows, COMPS cards and PROFILE played unit/trait rows. HOME TOP TRENDS sorts by |shrunk_place - baseline| with n>=5. Tests: shared tier cap, client low_sample_comps_carry_invariant_class_test. Gate PASS (client 76).

#### T-095 · Atomic Participant Ingest (A-07)
- **Track**: A | **Depends On**: T-114 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/riot_match.gleam`, `server/test/reconcile_test.gleam`
- **Interface Contract**: `insert_participant` runs inside `BEGIN IMMEDIATE` / `COMMIT` with `sqlight.exec`, and runs `ROLLBACK` on any error. The existence check moves inside the transaction. `ingest_and_reconcile` and `ingest_public_match` keep their signatures.
- **Verification Gate**: a test that a forced failure on a unit insert leaves zero rows for that `(match_id, puuid)`, and that a retry then ingests the full board. `make check`.
- **Result**: insert_participant runs in BEGIN IMMEDIATE/COMMIT with ROLLBACK on error (rows moved to insert_participant_rows). Test participant_ingest_is_atomic_test forces a failure with a SQLite trigger: 0 partial rows, then a retry writes the full board. Gate PASS (server 80).

#### T-096 · Per-Participant Rank on Crawl (A-08)
- **Track**: A | **Depends On**: T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/oce_crawler.gleam`, `server/src/ingest/riot_match.gleam` (`ingest_public_match` signature), `server/test/` crawler tests
- **Interface Contract**: Only the seed Challenger PUUIDs get `Challenger`. Other participants get a rank from a cached league `by-puuid` lookup, within the rate budget, or `rank_tier = 0` (unknown). Rank-floored queries leave out unknown ranks.
- **Verification Gate**: a fixture lobby with 1 known Challenger stores exactly 1 Challenger row. `make check`.
- **Result**: riot_match.ingest_public_match now takes rank_of: fn(puuid) -> RankTier. The crawler passes the seed tier only for its seed PUUIDs and AllRanks (stored 0 = unknown) for the rest of the lobby, so rank-floored queries no longer count Master/GM lobby members as Challenger. Test only_seed_players_get_the_seed_rank_test (real fixture: exactly 1 Challenger row). Gate PASS (server 101).

#### T-097 · Verify Live Payload, Map Patch + Live IDs (A-09, A-29, T-082 follow-up)
- **Track**: Shared + A | **Depends On**: Riot dev key | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/riot_ids.gleam` (NEW), `server/src/ingest/riot_match.gleam`, `server/test/riot_live_payload_test.gleam` (NEW), `server/test/fixtures/riot_v1_live_set19.json` (NEW, anonymized), `shared/test/hexglass_shared_test.gleam`
- **Result**: 12 live ranked Set 19 matches were sampled. `game_version` is `"TFT Unreal Version ?.?.?.?"` (no numbers), so the patch falls back to the active patch (`shortcut:` marker, upgrade at 19.2: a `game_datetime` patch calendar). Units carry no `position`. All IDs use the `DA_` scheme (`DA_KSante19`, `DA_Bodyguard19`, `DA_EdgeOfNight`, `DA_Mosher19_Emblem`). `riot_ids.{unit_id,trait_id,item_id}` maps them to catalog IDs at decode time: units 94/94, and all items in the fixture resolve to the catalog. Cost = `rarity + 1`, but 5-costs and 7-costs both report rarity 4.

#### T-117 · Reconcile the Set 19 Catalog with Live Data (A-30)
- **Track**: Shared + C | **Depends On**: T-097 | **Status**: DONE (2026-12-02)
- **Owns Files**: `shared/src/hexglass/{set19_catalog,collab_solver,riot_ids}.gleam`, `client/src/ui/icons.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Sources**: Riot Data Dragon 16.23.1 (`tft-champion.json`, `tft-trait.json`, `tft-item.json`: authoritative Set 19 names and costs, with `DA_` keys) plus 70 live ranked Set 19 matches (560 boards) for the unit → trait membership, which Data Dragon does not give.
- **Result**: Units: all 94 names and costs already matched. Traits: all 28 non-unique names already matched. 16 units had wrong trait lists: removals backed by 2–35 boards each, and additions accepted only when they explain every board's `num_units` with emblems counted. Items: 4 stale names fixed (Void Staff, Striker's Flail, Spirit Visage, Kraken's Fury, plus their Radiants). Emblems: Renegade added, and Hyperpop/Encore/Prodigy/Trickshot removed (not in Set 19). Artifacts: 6 added, 7 removed. Added Frying Pan and `special_items()` (Tactician's Cape/Crown/Shield, Chalice, Randuin's, Zeke's). `riot_ids` gained the Data Dragon trait aliases (GlitterBomb→Hyperpop, Heavenscale→GuFeng, emblem capitalization variants) and the new item aliases.
- **Live resolution (70 matches)**: units 4855/4855, items 6636/6674 (the rest are trait tokens such as Gu Feng scrolls, Bard's horn, Zz'Rot Portal, and Riot's own `TFT_Emblem_CHANGEME` placeholder), traits 6211/6257 (only Seraphine's Superstar/Rising Star form traits are unnamed).
- **Known limits**: Seraphine has 3 forms (`DA_Seraphine19_{Indie,…}`) that all collapse to `TFT19_Seraphine`, and the catalog cannot represent form-specific traits. K/DA and Collab `num_units` do not equal their member counts (special trait counting), so their membership was only checked by removal.

#### T-118 · Off-Meta Artifact Comps Use Non-Set-19 Artifacts (A-32)
- **Track**: A + Content | **Depends On**: T-117 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/{conditional_comps_sql,seed,comp_guides}.gleam`, `shared/src/hexglass/{unit_intel,collab_solver}.gleam`, `client/src/views/fundamentals.gleam`, `client/test/{comps_sim,icons}_test.gleam`, `server/test/conditional_comps_catalog_test.gleam` (NEW)
- **Replacements** (Set 19 pool per Data Dragon 16.23.1, with each artifact's mechanic matched to the comp's need): Ezreal comp: Sniper's Focus → **Rapid Firecannon** (+1 range that grows on kills, the same backline range role; comp id `cond_artifact_ezreal_rfc`). Leona comp: Unending Despair → **Mogul's Mail** (resist stacks while tanking and gold at full stacks; the artifact live players most often put on Leona and Thresh across 70 matches; comp id `cond_artifact_leona_moguls`, and the early holder Amumu → Jax because Amumu is no longer Bodyguard). `unit_intel` generic artifact suggestions: Sniper's Focus → Blighting Jewel (AP), Rapid Firecannon (AD), Lightshield Crest (utility). Seed demo rows use the same artifacts.
- **Renamed-item text**: "Guardbreaker", "Redemption" and regular-item "Statikk Shiv" were changed to Striker's Flail, Spirit Visage and Void Staff in the default BiS lists, the `unit_intel` combos, the comp guide opener, the Fundamentals tips and the seeded catalog JSON.
- **Fixed alongside**: `seed_extended_items_if_missing` ran on every boot with `INSERT OR IGNORE` on a table with no unique key, so it added a copy of all 21 demo item rows each server start. It now uses a `NOT EXISTS` guard.
- **Tests**: every artifact trigger and paired-BiS name of a conditional comp is in `set19_catalog`. Comp text does not name retired items. The seed is idempotent across 3 boots.

#### T-119 · Discovered Artifact Comps Use Placeholder Content (A-33)
- **Track**: A | **Depends On**: T-118 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`
- **Interface Contract**: The ledger-discovered artifact comps (`conditional_comps_sql.gleam:80-99`) give every holder the same `paired_bis_items: ["Spear of Shojin", "Jeweled Gauntlet"]` and `early_holders: ["Seraphine", "Lux"]` (Thresh, a tank, gets AP carry items), and their labels are `humanize_id` fragments ("OrnnHorizonFocus", "MogulsMail"). Use the catalog display names, the holder's role BiS (`collab_solver` role defaults), and the real co-holder data, or leave those fields empty.
- **Verification Gate**: a test that a discovered tank comp gets no AP-carry BiS and that its label is the catalog name. `make check`.
- **Result**: Discovered artifact/emblem comps now take the holder's name, real cost and first 2 role BiS items from unit_intel (a tank gets Warmog's/Gargoyle, not AP items), the trigger label from set19_catalog display names, and early holders from other <=3-cost units seen holding the same item (else []). The 'Seraphine, Lux' and 'Shojin + JG' placeholders and carry_cost 4 are gone. Test discovered_tank_comp_uses_real_content_test. Gate PASS (server 107).

#### T-120 · Authored Conditional-Comp Stats Are Not Measured (A-34)
- **Track**: A + C | **Depends On**: T-093 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/conditional_comps_sql.gleam`, `client/src/views/conditional_comps.gleam`
- **Interface Contract**: The authored comps hard-code `sample_size`, `avg_place`, `top4_rate`, `win_rate` and `play_rate` (for example Ezreal n=46, avg 3.41). Nothing measured these numbers. Compute them from the ledger for the comp's trigger + carry, or show "—" with an `EDITORIAL` badge when n = 0.
- **Verification Gate**: a test that an authored comp with no ledger rows reports n = 0 and no invented rates. `make check`.
- **Result**: conditional_comps_sql.measure: each authored comp takes stats from the ledger rows for its trigger item on its carry, or n=0 with zeroed rates (no more hard-coded n=46/avg 3.41 shown as data). Augment-triggered comps stay editorial until augment ledger rows exist. Client: n=0 renders an EDITORIAL badge with '—' AVG/TOP4 and hides delta/win/play. Tests authored_comps_report_measured_or_zero_stats_test, unmeasured_comp_renders_editorial_test. Gate PASS (server 108, client 82).

#### T-098 · Region Validation (A-19)
- **Track**: A | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/ingest/riot_http.gleam` (`platform_from_string` → `Result`), `server/src/web/handlers.gleam`, `server/test/router_test.gleam`
- **Interface Contract**: An unknown region returns 400 `{"error":"unknown region"}` on `/api/sync/live` and `/api/leaderboard`. The default stays `oc1` when the param is absent.
- **Verification Gate**: router tests for `region=zz` → 400. `make check`.
- **Result**: riot_http.parse_platform -> Result (NA aliases added) is the single platform table, and platform_from_string delegates to it. The handle_sync_live guard reject_unknown_region returns 400 'unknown region'. The ladder region is validated in T-091. Test sync_live_rejects_unknown_region_test. Gate PASS (server 81).

#### T-099 · Background Sync Job + Schedule (A-18)
- **Track**: A | **Depends On**: T-095, T-098 | **Status**: DONE (2026-12-02)
- **Owns Files**: new `server/src/sync/live_sync_job.gleam`, `server/src/hexglass_server.gleam`, `server/src/web/{router,handlers}.gleam`, `server/src/config.gleam`
- **Interface Contract**: `POST /api/sync/live` starts a supervised process and returns `202 {job_id}`. `GET /api/sync/status` reports progress and the last result. Only one job runs at a time (a second POST returns `409`). The optional `HEXGLASS_SYNC_INTERVAL_MIN` starts a periodic crawl. The Riot rate budget is shared across the job.
- **Verification Gate**: a test that two concurrent POSTs give 202 + 409. A smoke test with no key gives a 503 job result. `make check`.

### Milestone M3 — Augment Ledger End to End (P0)
- **Result**: NEW sync/live_sync_job.gleam over Erlang FFI (sync_start/sync_running/sync_last in hexglass_http_ffi.erl): a registered worker (atomic register/2, so the second start is refused and the worker killed), and the last result JSON in persistent_term (a crash records a failed result). POST /api/sync/live returns 503 with no key (synchronous), 202 {job_id}, or 409 while running. NEW GET /api/sync/status {running, last}. handlers.live_sync_run is the job body. config.sync_interval_min (HEXGLASS_SYNC_INTERVAL_MIN, 0 = off) with a scheduled ticker in hexglass_server that skips a tick when busy. Live check: 202, 409, then status finished with the synced report (8 participants). Tests live_sync_job_test (2), sync_interval_defaults_off_test. Gate PASS (server 104).

#### T-100 · Real Local Identity (A-05a) — supersedes old Phase 14 identity T-067/T-068 scope where they overlap
- **Track**: A + C | **Depends On**: T-090 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/hexglass_server.gleam`, `server/src/config.gleam`, new `server/src/db/local_profile.gleam`, `server/src/web/handlers.gleam`, `client/src/views/home.gleam` ("SET UP PROFILE" CTA)
- **Interface Contract**: `POST /api/profile/local {riot_id, region}` resolves and stores the PUUID. `Context.local_puuid` reads it at request time instead of the literal `"local_player"`. Seed rows keep `local_player` under `is_demo = 1` (T-093).
- **Verification Gate**: a test where reconcile with a payload that contains the stored PUUID returns `reconciled: 1`. `make check`.
- **Result**: NEW local_profile table (singleton) + db/local_profile.gleam (get/set/puuid_or). handlers.local_puuid(ctx) (stored PUUID, else the ctx default) replaces every ctx.local_puuid use: personal augment tiers, stage pick, reconcile. NEW GET/POST /api/profile/local (POST resolves the Riot ID through account-v1; 404 when not found or no key; 400 for a bad shape). Client: api.set_local_profile, SetLocalProfile/LocalProfileSaved, a 'SET AS MY PROFILE' button and a 'MY PROFILE · Name#TAG' label on the Profile view. Seed rows keep local_player (is_demo). Not done: the client does not read GET /api/profile/local at startup yet. Tests stored_profile_drives_reconcile_test (reconciled:1 while ctx still says local_player), saved_local_profile_is_shown_test. Gate PASS (server 105, client 81).

#### T-101 · Server-Side "Reconcile Latest Match" (A-05c)
- **Track**: A | **Depends On**: T-100, T-095 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/web/{router,handlers}.gleam`, `server/src/ingest/riot_match.gleam`
- **Interface Contract**: `POST /api/reconcile/latest` fetches the newest match ID for the local PUUID (`fetch_match_ids`, count 1), then `fetch_match_by_id`, then `ingest_and_reconcile`. It is idempotent (a second call reconciles 0). The old body-based `/api/reconcile` stays for tests and manual import. Note (A-31): its decoder (`decode_match_json`) expects a custom flat shape, not Riot's `metadata`/`info` envelope. The new path must use `decode_riot_v1_match_json`.
- **Verification Gate**: an offline test with an injected fetcher. `make check`.
- **Result**: riot_match.reconcile_latest(conn, puuid, fetch_latest) decodes the official Match-v1 envelope (closes A-31 for this path) and runs ingest_and_reconcile into local_personal. NEW POST /api/reconcile/latest: 503 with no key, 409 with no local profile; otherwise match-v1 by-puuid ids?count=1, then the match by id, then reconcile; 502 with a reason on fetch failure. Test reconcile_latest_is_idempotent_test (real fixture: 1 then 0, plus the error path). Gate PASS (server 106).

#### T-102 · Desktop LCU Watcher Runtime (A-05b)
- **Track**: D (desktop) | **Depends On**: T-101 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/src/lib.rs`, `desktop/src-tauri/Cargo.toml` (add a minimal HTTP client; **ask before adding the dependency**)
- **Interface Contract**: Read the official lockfile. Poll `/lol-gameflow/v1/gameflow-phase` over the LCU local HTTPS endpoint every 5 s, and only while the client runs. On the existing `observe()` → `true` edge, call `POST http://127.0.0.1:4180/api/reconcile/latest` with retry and backoff. No memory APIs, and no capture.
- **Verification Gate**: `cargo test` covers the lockfile → URL/auth build and the edge-trigger debounce. `bash scripts/check_invariants.sh`.

### Milestone M4 — Desktop Distribution (P0/P1)
- **Result**: Dependency approved by the user: reqwest 0.13 (blocking + native-tls; the OS TLS stack on macOS/Windows; rustls was rejected because it pulled aws-lc-sys/cmake and quinn). NEW src/lcu_watcher.rs started from setup(): reads the official lockfile (Windows/macOS defaults, HEXGLASS_LOCKFILE override; does nothing while the client is closed), polls https://127.0.0.1:<port>/lol-gameflow/v1/gameflow-phase every 5s with riot:<token> basic auth (self-signed LCU cert accepted for that loopback client only), and feeds the existing PhaseTracker. On the post-game edge, POST /api/reconcile/latest is retried after 45/60/120/240s until reconciled > 0. No memory APIs (invariant greps pass). Tests: 5 new cargo tests (URL, lockfile override, retry bounds, body parse, edge once per match). NOT verified: a live League client session.

#### T-103 · Release-Build API Base + Server Sidecar (A-06)
- **Track**: C + D | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/api/client.gleam` (one `api_base()` helper used by every URL), new `client/src/api_base_ffi.mjs`, `desktop/src-tauri/tauri.conf.json`, `.github/workflows/release.yml`
- **Interface Contract**: `api_base()` returns `""` on http(s) origins (the dev proxy and same-origin public deploy) and `http://127.0.0.1:4180` on `tauri:` origins. Bundle the Erlang release as a Tauri sidecar, or document a required launch step in `docs/API_SETUP.md` if the sidecar is deferred.
- **Verification Gate**: a client unit test for `api_base` on both origins. A packaged overlay loads `/api/status`.
- **Result**: client api_base_for(origin): relative on web origins, http://127.0.0.1:4180 on tauri://localhost and http(s)://tauri.localhost (new api_base_ffi.mjs current_origin). All 15 /api URLs go through api_base(). Wiring: router.gleam answers CORS (echoes allowed Origin, Vary) and OPTIONS preflight 204 for guard-passing origins only. The sidecar bundle is DEFERRED, and the launch step is documented in docs/API_SETUP.md. Tests: 2 client api_base tests, 3 router CORS tests (tauri 200+ACAO, preflight 204, evil 403 with no ACAO). Gate PASS.

#### T-104 · Tauri CSP (A-17)
- **Track**: D | **Depends On**: T-103 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/tauri.conf.json`
- **Interface Contract**: `app.security.csp` allows `'self'`, `connect-src http://127.0.0.1:4180`, and `img-src` for `'self'`, `ddragon.leagueoflegends.com`, and `raw.communitydragon.org`. No `unsafe-eval`.
- **Verification Gate**: `cargo check`. The overlay renders with images and API data and has no CSP console errors.
- **Result**: tauri.conf.json app.security.csp: default-src 'self'; img-src self/data/ddragon/raw.communitydragon (the only remote hosts the client uses, verified by grep); connect-src self, ipc:, http://ipc.localhost, http://127.0.0.1:4180; script-src 'self' (no unsafe-eval); style-src adds 'unsafe-inline' for style attributes; object-src none; frame-ancestors none. devCsp also allows the Lustre dev server http/ws://localhost:1234. cargo check validates the config (tauri-build schema). NOT verified: the packaged overlay at runtime (needs a desktop build).

#### T-105 · Windows Bundles (A-27)
- **Track**: D | **Depends On**: T-103 | **Status**: DONE (2026-12-02)
- **Owns Files**: `desktop/src-tauri/tauri.conf.json` (`bundle.targets`), `.github/workflows/release.yml`
- **Interface Contract**: Add `msi` and `nsis` targets and a `windows-latest` release job (draft release, unsigned until a cert exists).
- **Verification Gate**: the release workflow produces a Windows artifact on a tag dry-run.

### Milestone M5 — Compliance & Guardrails (P1, parallel)
- **Result**: bundle.targets 'all' (each platform bundles its own formats: dmg/app on macOS, msi/nsis on Windows). release.yml already had a windows-latest matrix job, which bundled nothing while the targets were dmg/app only. Draft release, unsigned. NOT verified: a tag dry-run of the release workflow (needs GitHub Actions).

#### T-106 · In-Game Augment Popup Policy Decision (A-13)
- **Track**: C + Docs | **Depends On**: **user decision** | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/views/augment_popup.gleam`, `client/src/views/hud_strip.gleam`, `docs/COMPLIANCE.md`
- **Interface Contract**: Option A (recommended): in game, show only the logger (name + "logged"). The tiers and stats move to the post-game AUGMENTS page. Option B: keep the tiers, with a dated, cited Riot policy note in `docs/COMPLIANCE.md` that explains why curated tiers are not a "pick this now" prescription.
- **Verification Gate**: a sim test that the popup renders no `grade_crest` (Option A). `make check`.
- **Result**: Option A chosen by the user ('do what's best'). augment_popup.gleam is now a logger only: offer name + rarity + LOG PICK. The tier crest, editorial note and personal-ledger stats were removed, the PopupConfig.personal_rows field was dropped, and the title reads 'AUGMENT LOGGER'. The popup test now asserts that no tier crest, PERSONAL LEDGER or avg stats show in game. The decision is recorded in docs/COMPLIANCE.md. Also removed an unused import left by T-121. Gate PASS.

#### T-107 · Harden `check_invariants.sh` (A-12)
- **Track**: Harness | **Depends On**: T-094 (so that the new #4 check passes) | **Status**: DONE (2026-12-02)
- **Owns Files**: `scripts/check_invariants.sh`, new `client/test/invariant_numeric_test.gleam`
- **Interface Contract**: Add these checks: `border-radius` > 4px in `client/priv/static/*.css` and `client/src/**`; unquoted `#rrggbb` in `client/src/**/*.gleam`; desktop greps for `WriteProcessMemory|CreateRemoteThread|LoadLibrary|task_for_pid|vm_read`; `server/` and `client/` `gleam.toml` path deps only to `../shared`. Invariant #4: a sim test renders each stat-bearing view from fixtures and asserts that every numeric stat cell has `num` and that every n < 50 row has `hg-row--low-sample`.
- **Verification Gate**: each new grep fails on a planted violation (manual check). `make check` is green.

### Milestone M6 — Client Resilience & UX (P1)
- **Result**: check_invariants.sh now also catches WriteProcessMemory/CreateRemoteThread/VirtualAllocEx/LoadLibrary/task_for_pid/vm_read_overwrite in desktop/, unquoted #rrggbb in client .gleam, border-radius >4px in client/src and priv/static, and sibling path deps other than ../shared (server/client) or any (shared). Each new rule was proven with a planted violation (caught, then removed). Invariant #4: NEW client/test/invariant_numeric_test.gleam (every numeric explorer <td> has num, with a >=10-cell guard, and n<50 rows carry hg-row--low-sample). AGENTS.md's enforcement claim was already corrected in T-115. Gate PASS (client 78).

#### T-108 · Per-Panel Error States (A-14)
- **Track**: C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/hexglass_client.gleam` (`*Loaded(Error(_))` branches), `client/src/ui/primitives.gleam` (one `error_state` primitive), the affected views
- **Interface Contract**: Map `rsvp.Error` to `Offline | ClientError(status) | ServerError(status)`. Each panel (ladder, news, profile, guide, bookmarks, catalog) shows its own message and a RETRY button. "API OFFLINE" appears only on network failure.
- **Verification Gate**: sim tests for 500 → "server error" and network → "API OFFLINE" on two panels. `make check`.
- **Result**: api.error_label maps rsvp errors to API OFFLINE / SERVER ERROR nnn / REQUEST ERROR nnn / BAD RESPONSE / BAD REQUEST URL, and is used in every *Loaded(Error) branch (Explorer, Comps, Conditional, Augments, Guide, Ladder, News, Profile). The guide, ladder, news and profile branches were silent before. A shell-level primitives.error_strip with RETRY (re-dispatches SelectViewMode for the current view) shows on HOME/Ladder/News/Profile, which render no error themselves. Navigation clears a stale error. CSS .hg-error-strip uses tokens only. Tests panel_error_sim_test (3). Gate PASS (client 75).

#### T-109 · Query-String Encoding (A-15)
- **Track**: C | **Depends On**: T-103 (same file) | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/api/client.gleam`
- **Interface Contract**: Every query value goes through `uri.percent_encode`.
- **Verification Gate**: a unit test where `"A&B+C#NA1"` round-trips to the expected URL. `make check`.
- **Result**: client query_value = uri.percent_encode plus '+' -> %2B (Gleam keeps '+', which query parsers read as a space; caught by the test). Applied to patch, comp_id, region, stage, riot_id (the manual '#' replace was removed) and the bookmark id. Test query_values_are_percent_encoded_test. Gate PASS (client 72).

#### T-110 · Augment Display Names Everywhere (A-16)
- **Track**: A + C | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/explorer_sql.gleam` (name lookup), `server/src/db/seed.gleam` (ID casing), `server/test/explorer_sql_test.gleam`
- **Interface Contract**: The name lookup ignores case against the CDragon and curated catalogs. A seeded augment ID matches a catalog key.
- **Verification Gate**: a test that no `ByAugment` row has `display_name == entity_id` for catalog augments. `make check`.
- **Result**: explorer_sql resolve_augment_label maps ByAugment entity IDs to the curated augment_tiers display name (exact ID, ignoring case), with the raw ID as fallback. This fixes the HOME TOP TRENDS raw IDs. Test by_augment_rows_use_display_names_test. Gate PASS (server 83).

#### T-111 · Narrow-Width HOME Hero (A-28)
- **Track**: C (CSS) | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/priv/static/surface.css`
- **Interface Contract**: The hero CTA row wraps below 960 px, and both CTAs stay visible at 800 px.
- **Verification Gate**: a manual check at 800×600 and 1440×900. `make check`.

### Milestone M7 — Performance, Lean & Docs Hygiene (P2, parallel)
- **Result**: The root cause was wider than the hero: .hg-shell (and .hg-main) had implicit grid columns sized to their widest child, so the whole app rendered 1179px wide and clipped on any window under ~1180px. Fix: grid-template-columns: minmax(0, 1fr) on both, KPI grid auto-fit, .hg-table-wrap overflow-x:auto, and the explorer baseline bar plus scope chips wrap. Verified in the browser: all 11 routes have 0 clipped controls at 800x600, and 1440x900 is unchanged. CSS only. Gate PASS.

#### T-114 · Commit Hygiene + DB Path (A-24, A-20) — do this FIRST
- **Track**: Harness | **Depends On**: none | **Status**: PARTIAL — code done 2026-12-02. The commit slices wait for the user's OK.
- **Owns Files**: `.gitignore`, `server/src/config.gleam`, `server/src/hexglass_server.gleam`
- **Interface Contract**: Commit the 93-file working tree in reviewable slices on a branch, with CI green. Add `HEXGLASS_DB_PATH` (default `hexglass.db`). `.gitignore` covers `*.db`, `*.db-shm`, and `*.db-wal`. Delete the stray empty `server/priv/hexglass.db` (after confirming with the user).
- **Verification Gate**: `git status` is clean. CI is green on the branch. `make check`.
- **Result**: `HEXGLASS_DB_PATH` (default `hexglass.db`) in `config.gleam`, used by `hexglass_server.gleam`. `.gitignore` now covers `*.db`, `*.db-shm` and `*.db-wal`, so both `server/hexglass.db` and the stray `server/priv/hexglass.db` are ignored. `.env.example` documents the variable. Test `db_path_defaults_and_overrides_test`.

#### T-112 · Profile Query Batching + Child Indexes (A-22)
- **Track**: A | **Depends On**: T-090 | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/player_profile_sql.gleam`, `server/src/db/{schema.sql,migrate.gleam}`
- **Interface Contract**: At most 4 queries for each profile (matches, units+items JOIN, traits, augments). Add `idx_units_match`, `idx_items_match`, and `idx_traits_match` on `(match_id, puuid)`.
- **Verification Gate**: the existing profile tests stay green. A migration test covers the new indexes.
- **Result**: Profile loads in 4 queries (matches, units LEFT JOIN items, traits, augments) via a shared recent_match_ids() subquery (numbered param ?1), folded in Gleam with unit and slot order kept. New indexes idx_matches_puuid, idx_units_match, idx_items_match, idx_traits_match (schema + migrate mirror). Covered by two_riot_ids_get_disjoint_profiles_test (item slot order after the join).

#### T-113 · Single-Source Shrinkage Prior (A-23)
- **Track**: A | **Depends On**: none | **Status**: DONE (2026-12-02)
- **Owns Files**: `server/src/db/explorer_sql.gleam`
- **Interface Contract**: The SQL sort binds `stats.default_prior_weight` as a parameter. The hard-coded `10.0` goes away.
- **Verification Gate**: `explorer_sql_test` is green.
- **Result**: shrunk_place_expr builds its SQL from stats.default_prior_weight, so the hard-coded 10.0 is gone. Test sort_prior_matches_shared_prior_weight_test. Gate PASS (server 82).

#### T-115 · Roadmap & Architecture Reconciliation (A-25)
- **Track**: Docs | **Status**: DONE (2026-12-02)
- **Result**: Phases 0–15 moved to `docs/history/ROADMAP_ARCHIVE.md` (statuses DONE). The duplicate identity block was renumbered to T-130..T-138 (Backlog). STATE history moved to `docs/history/STATE_ARCHIVE.md`, and `STATE.md` is now a short ledger with an execution queue. AGENTS.md now has a read-one-block loop and an accurate invariant-enforcement claim. DESIGN_SYSTEM has a Recorded Exceptions list. ARCHITECTURE §3 lists all 20 live routes. Agent-read docs went from about 172 KB to about 45 KB.

#### T-116 · Split `hexglass_client.gleam` by Job (A-26)
- **Track**: C | **Depends On**: M6 (avoid merge churn) | **Status**: DONE (2026-12-03, phase 1 of the split)
- **Owns Files**: `client/src/hexglass_client.gleam`, new `client/src/app/{route,model}.gleam` + per-hub update modules
- **Interface Contract**: Move only, with no behavior change. Keep the `Msg` and `Model` contracts stable for the tests.
- **Verification Gate**: client tests are unchanged and green. `make check`.
- **Result**: Decision ("do what's best"): extract the shared types now, and move hub logic out only when that hub is next edited. NEW `client/src/app/model.gleam` holds `ViewMode`, `Theme`, `Model` and `Msg` (247 lines, type imports only). `hexglass_client.gleam` (2658 → 2461 lines) imports them and keeps init/update/view/app. All 18 test files were migrated by script (unqualified imports from `app/model`; qualified uses via `app_model.`, because tests use local `model` variables). Pure move: 0 warnings, all 82 client tests unchanged and green, and the hubs render live. **Next steps (do when a hub is touched)**: move that hub's `update` branches and view helpers into `app/<hub>.gleam`, importing `app/model`. The 1313-line `update` case is the remaining size.


#### T-121 · Client Ladder Fabrications: OTP Score, Force Rate, Double Up Transform (A-36)
- **Track**: C | **Depends On**: T-091 | **Status**: DONE (2026-12-02)
- **Owns Files**: `client/src/views/leaderboard.gleam`, `client/test/*leaderboard*`
- **Interface Contract**: `otp_profile` makes up "OTP score", "force rate %" and "LP climbed forcing" from hard-coded per-champion constants (`"smeech" -> #("Jazz Smeech", 68, 412)` …), and the DOUBLE UP toggle rewrites the ranked rows (`lp - 140`, `top4 + 4.5`, `games / 2`). Remove the made-up metrics, or compute them from real ledger rows (share of a player's games on their most-played carry). Make DOUBLE UP read `queue=RANKED_TFT_DOUBLE_UP` from league-v1, or hide it.
- **Verification Gate**: a sim test that no OTP/force/climb number shows without ledger data, and that DOUBLE UP never changes the ranked rows. `make check`.

#### T-122 · Comps Page: Correct Traits, Key-Unit Star Targets, Data-Driven Game Plan
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request with screenshots
- **Owns Files**: `shared/src/hexglass/{comp_roles (NEW),set19_catalog,collab_solver,domain,codec}.gleam`, `server/src/ingest/riot_match.gleam`, `server/src/db/{comps_sql,schema.sql,migrate}.gleam`, `client/src/views/{comps,comp_detail}.gleam`
- **Root causes**: the primary trait was picked by the highest tier *index* (so "Bodyguard Rakan" had 1 Bodyguard). Cards showed `max(tier_level)` as if it were a unit count ("3 Choreographer" was tier 3). Names came from `humanize_id` ("UniqueTrait", "RnB", "IonicSpark"). Every unit averaging 1+ items was a carry, and every unit showed its average stars.
- **Fix**: ingest now stores Riot `num_units` (`match_traits.num_units`, guarded migration). The primary trait is the non-unique trait with the most units. Traits show the most common active breakpoint count with in-game names (`set19_catalog.trait_display_name`), and unique traits are hidden. Breakpoints were corrected from 70 live matches (`num_units` vs `tier_current`, `tier_total`): K/DA counts star levels with 3/5/7/10/13/15 (+21), and Collab is 3/5. Carries are the main carry plus at most one 2+-item holder. NEW `comp_roles.star_targets`: carries and the main tank 2★; a reroll carry and reroll targets 3★; K/DA reroll gives every ≤3-cost K/DA unit 3★ (the trait counts stars); 7-costs and filler get no badge. NEW `comp_roles.game_plan` drives the card's level label (LVL 5/6/7 REROLL from the reroll targets' cost, FAST 8/9/10) and a GAME PLAN card in the guide (upgrade targets, early units of the main trait, stage-by-stage leveling, the K/DA star-level note). Carry BiS lists carries only.
- **Research**: K/DA counts star levels ([TFT Academy K/DA reroll](https://tftacademy.com/tierlist/comps/set-19-kda-reroll), [MetaTFT Set 19](https://www.metatft.com/new-set)); the competitor guide structure is augments, final board, early units, item priority, positioning, stage-by-stage leveling.
- **Found during the live check (209 matches, 1672 boards)**: (1) a comp listed the *union* of traits over all its games, so a trait now needs to be active in at least half the comp's games. (2) Authored guides were chosen by substring ("kda" in the ID), so K/DA Gragas reroll got the fast-8 Ahri guide; they now match the carry exactly, and the header badge uses the data-driven level label. (3) Reroll leveling is staged by target cost (level 5 for 1-costs, 6 for 2-costs, 7 for 3-costs) and the label uses the cheapest group. (4) The flex guide's generic fast-8 tips are hidden in favor of GAME PLAN.
- **Live data**: a throttled multi-region ingest (na1/euw1/kr/oc1; apex ladders are empty, so it cascaded to Platinum/Emerald I) took public_riot from 8 to 209 real matches. 99% of live trait rows carry `num_units`.
- **Tests**: shared live breakpoints, trait names, star targets, staged game plan; server traits/stars, majority-of-games traits, guide matches carry not trait; client game-plan card. Gate PASS (shared 31+31, server 111, client 83).

#### T-123 · Carry BiS Rows Show Trio-Match n, Not Item Usage
- **Track**: A + C | **Status**: DONE (2026-12-02)
- **Interface Contract**: In the guide, each carry BiS row shows `n=1` and the same avg for all three items (the sample of the exact 3-item trio), even for a comp with n=41. Show per-item usage (`n` holders of that item on the carry) and keep the trio as a separate "most common build" line.
- **Verification Gate**: a server test where a carry holds item X in 5 of 6 games reports n=5 for X. `make check`.

#### T-124 · Tank BiS, No Thief's Gloves in BiS, Thief's Gloves Comp Insight
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request
- **Owns Files**: `shared/src/hexglass/{domain,codec,comp_roles}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`
- **Changes**: (1) BiS = a unit's most-built real items (built in at least 25% as many games as its top item), ranked by shrunk average placement, each with its own n. Thief's Gloves is never in BiS (Beach Pop Graves now shows Titan's Resolve / Giant Slayer / Quicksilver). (2) NEW `CompUnit.is_tank` from `comp_roles.main_tank_id`; the main tank gets a full BiS strip on the card and in the guide ("CARRY & TANK BIS ITEMS"). (3) Carries: a secondary carry needs 2+ items in at least 30% of the comp's games and must not be frontline. A frontline primary (the clustering key picks the most-itemized unit) is treated as the tank, so K/DA Gragas has Seraphine as carry and Gragas as tank. (4) NEW `MetaComp.thiefs_gloves: Option(ItemInsight)`: games where any unit held it, avg, delta vs the comp, and the most frequent holder. The guide's verdict is good (delta ≤ −0.15), avoid (≥ +0.15), neutral, or "too few games" under n=3.
- **Live**: Graves TG verdict "good, best on Pyke, n=11, −0.48"; Classical Jhin TG −0.87; K/DA Gragas TG +2.09 (avoid).
- **Tests**: server bis_skips_thiefs_gloves_and_tank_gets_items, stray_item_holder_is_not_a_secondary_carry, frontline_primary_is_treated_as_tank; shared insight round-trip; client TG verdict render. Gate PASS (shared 31+31, server 114, client 86).

#### T-125 · Comp Roles From Item Builds, Carries First, Role Colors
- **Track**: Shared + A + C | **Status**: DONE (2026-12-03), user request (Bodyguard Jax)
- **Owns Files**: `shared/src/hexglass/{set19_catalog,comp_roles,domain,codec}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`, `client/src/ui/primitives.gleam`, `client/priv/static/{tokens,surface}.css`
- **Changes**: (1) NEW `set19_catalog.item_kind` (AD / AP / defense / flex). Shojin, Giant Slayer and Red Buff are flex, so they do not decide AD versus AP. (2) NEW `comp_roles.assign_roles`: up to 2 carries (present in at least 30% of games, damage per game ≥ 1.5 and more than defense), AP or AD by item kind; the main tank is the non-carry with the most defense per game (≥ 1.0); catalog Utility units are util. This replaces the "no frontline carries" rule, so bruiser carries like Jax count. Without item data, the old item-count rule is the fallback. (3) NEW `CompUnit.role` (`ad_carry`, `ap_carry`, `tank`, `util`, or empty). The 9 most frequent units are ordered carries, tank, util, then the rest. (4) UI: role tokens `--role-ad/ap/tank/util`, a 3px colored top bar on the unit column, and an AD / AP / TANK / UTIL tag (`primitives.role_tag`), also on the guide's BiS rows.
- **Live**: Bodyguard Jax = Jax AD carry, Renata AP carry, Nasus tank. Beach Pop Graves = Graves AD, Taliyah AP, Zac tank, Yuumi util.
- **Tests**: shared roles_follow_item_builds; server roles_follow_item_builds_and_carries_lead; client comp_units_show_role_highlight (written, not run: see Open).
- **Open**: the client package did not compile during this task because other edits in progress (`app/model.gleam`, `explorer`, `hud_strip`, `home`, `leaderboard`) were incomplete. Run `(cd client && gleam test)` after those edits are complete.

## Phase 17 — Screenshot Audit Remediation & Competitive Wedge (`T-140`..`T-154`, Milestones `M8`..`M12`)

> Source: `docs/AUDIT_SITEWIDE_2026-12-03.md` (Pass 5, findings `B-01`..`B-14` + competitive research). Every task names the `B-xx`/`C-xx` items it closes. **T-140 comes first**: the in-flight UX batch is uncommitted and not green, and it is the single writer for `client/src/hexglass_client.gleam` + `client/priv/static/surface.css`, which most later tasks also touch — sequence any same-file task after it.
>
> ```text
> M8 Land In-Flight Batch ──► M9 Mobile Remediation (P0)
>         │                        │
>         └──► M10 Interaction & Consistency (P1/P2, parallel)
>                  │
>                  └──► M11 Share & Deep Links ──► M12 Competitive Wedge
> ```

### Milestone M8 — Land the In-Flight Batch (P0, FIRST)

#### T-140 · Land the In-Flight UX Batch (B-01)
- **Track**: C | **Depends On**: none | **Status**: READY
- **Owns Files**: `client/test/zz_scratch_sweep_test.gleam`, `client/src/ui/primitives.gleam` (arity fix already applied at :264), the whole uncommitted batch (`git status`: 69 files)
- **Interface Contract**: make the batch durable. (a) Fix `zz_scratch_sweep_test.gleam` — restore/rename the missing `lustre_element_to_string` helper (it was renamed in the batch) or delete the stale scratch asserts. (b) `make fmt`. (c) Full `make check` green (invariants 6/6, shared, server, client, cargo). (d) One commit on `phase-16-remediation` landing the batch with a result line here + STATE update. Do NOT start any other Phase 17 task before this lands.
- **Non-Goals**: no new features; no refactors beyond what the batch already contains.
- **Verification Gate**: `make check` PASS from a clean checkout of the commit; `git status` clean.

### Milestone M9 — Mobile Remediation (P0)

#### T-141 · Explorer Layout Collapses Below 980px (B-02)
- **Track**: C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: explorer workspace rules in `client/priv/static/surface.css` (`.hg-workspace` :304-308, sidebar, chip rows), `client/src/hexglass_client.gleam` (workspace shell + sidebar toggle state), `client/test/` (sim test asserting the ≤980px markup)
- **Interface Contract**: at ≤980px `.hg-workspace` becomes a single column; the 220px sidebar renders as a collapsible top drawer (default collapsed ≤980px, expanded on toggle; state persists in prefs); filter/scope/rank chip rows wrap; the results table is reachable without horizontal scroll at 390px. No change to desktop ≥980px rendering.
- **Non-Goals**: no touch gestures; no layout redesign.
- **Verification Gate**: Playwright/JS check at 390px: results table element visible in viewport, zero horizontal document overflow; client sim test for the toggle; `make check`.

#### T-142 · Comps + Off-Meta Card Collapse Below 700px (B-03, B-04)
- **Track**: C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `.hg-comp-row` (:1063-1066) and `.hg-cond-row` (:1499-1503) rules in `client/priv/static/surface.css`, toolbar wrap rules, `client/src/views/{comps,conditional_comps}.gleam` (class hooks only), `client/test/`
- **Interface Contract**: at ≤700px comp and conditional cards collapse to stacked rows (identity + units on top; labeled stats + actions below, wrapping; no clipped headers or overlapped badges); the kind/scope toolbars wrap. Stat labels stay legible (`SHRUNK` never truncates).
- **Non-Goals**: no card redesign above 700px.
- **Verification Gate**: 390px capture shows no clipped stat labels or buttons; zero horizontal overflow; sim tests for the stacked classes; `make check`.

#### T-143 · Narrow-Width Polish Sweep (B-14 + residual clipping)
- **Track**: C | **Depends On**: T-142 | **Status**: READY
- **Owns Files**: `client/priv/static/surface.css` (footer legal wrap, `.hg-aug-tier` delta header, collab picker cap :3635, comps list filler), `client/src/views/footer.gleam`
- **Interface Contract**: footer Riot disclaimer wraps instead of clipping ≤980px; augments `Δ VS DECLINED` label shortens or hides ≤640px; collab picker grows past 220px (or the results area fills the dead space); comps page below the card list gains a trends/module block instead of dead space (reuse explorer trends strip).
- **Non-Goals**: no new data endpoints.
- **Verification Gate**: 390px captures: footer full text visible, no dead space > 25% of viewport on comps/collab; `make check`.

### Milestone M10 — Interaction, Honesty & Consistency (P1/P2, parallel after T-140)

#### T-144 · Bind or Un-Advertise Browser Hotkeys (B-05)
- **Track**: C + D | **Depends On**: T-140 (coordinate with UX-2 desktop bridge) | **Status**: READY
- **Owns Files**: `client/src/keyboard_ffi.mjs`, advertised-key copy in `client/src/hexglass_client.gleam` (:2726, :2823), `client/src/views/{hud_strip,augment_tiers}.gleam`, `docs/DESIGN_SYSTEM.md` (rule 7)
- **Interface Contract**: every key the UI advertises works in the surface that advertises it. In-browser: bind `/` → focus DSL input (explorer) and ⌘K stays; Alt+T/Alt+X/Alt+A either get browser bindings (HUD toggle etc. where wired) or the copy gains `title="Desktop app only"` and DESIGN_SYSTEM marks them desktop-only. No dead advertised key remains.
- **Non-Goals**: no new shortcuts beyond advertised ones; no OS-global binds.
- **Verification Gate**: a client test asserting the advertised-key list matches the bound-key list; `make check`.

#### T-145 · Error/Retry Parity on Comps + Augments (B-08)
- **Track**: C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `client/src/views/{comps,augment_tiers}.gleam`, `client/src/hexglass_client.gleam` (`view_panel_error` coverage), `client/test/`
- **Interface Contract**: comps and augments render `primitives.error_strip(msg, retry)` on fetch failure (same pattern as explorer/off-meta); `view_panel_error` covers every route with a fetch; stale rows are visually disabled while an error strip shows.
- **Verification Gate**: sim tests: comps error → strip + RETRY visible; augments error → strip + RETRY; `make check`.

#### T-146 · Terminology & Region Vocabulary Unification (B-11)
- **Track**: Shared + C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `client/src/views/{player_profile,leaderboard,explorer,footer}.gleam`, `client/src/hexglass_client.gleam` (topbar "MANUAL" label), `shared/src/hexglass/player_review.gleam` (axis count single source)
- **Interface Contract**: one term per concept: review axis count comes from one constant (loading copy, card header, fundamentals CTA all agree); the manual is "Field Manual" everywhere; region chips render the canonical enum `NA1/EUW1/KR/OC1` (ladder may display the short form with the full value); route slugs unchanged.
- **Non-Goals**: no region *behavior* changes (aliases already normalize server-side).
- **Verification Gate**: grep gate — no "5-axis"/"6-AXIS" mismatch, one manual name, one region vocabulary; `make check`.

#### T-147 · Nav Completeness (B-12)
- **Track**: C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `client/src/hexglass_client.gleam` (topbar), `client/src/views/footer.gleam`, `client/test/`
- **Interface Contract**: every route is reachable from the topbar: keep the primary tabs and add the missing five (AUGMENTS, OFF-META, COLLAB, STUDY, FIELD MANUAL) — a compact secondary row or an overflow menu, matching the un-slop rules; footer gains HOME and AUGMENTS links; active states + `aria-current` (already wired) cover all routes including fundamentals.
- **Non-Goals**: no route renames; no footer redesign.
- **Verification Gate**: sim test that every `parse_route` slug is linked from topbar-or-footer; `make check`.

#### T-148 · Honesty & State Polish (B-09, B-10, B-13)
- **Track**: Shared + C | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/set19_catalog.gleam` (artifact-item image path/fallback), `client/src/views/{study_group_hub,news_feed,augment_tiers}.gleam`, `client/test/`
- **Interface Contract**: (a) `ArtifactItem` portraits render a styled glyph fallback (or the correct CDN path) — no broken image on OFF-META; (b) seeded study-group members carry the ladder-style DEMO badge; (c) news gets a Lumen loading state; augments' bare "LOADING TIER LIST…" text becomes `primitives.lumen_empty_state` consistent with other routes.
- **Non-Goals**: no data changes; no new endpoints.
- **Verification Gate**: a server/shared test that artifact items never emit a DDragon URL that 404s/ORBs (fixture list); sim tests for DEMO badge + loading states; `make check`.

### Milestone M11 — Share & Deep Links (P1; competitive gap C-01/C-06)

#### T-149 · Explorer Views Are URLs (B-06)
- **Track**: C + Shared | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: `client/src/route_hash_ffi.mjs`, `client/src/hexglass_client.gleam` (hash parse/sync), `client/src/views/explorer.gleam` (share panel), `client/test/`
- **Interface Contract**: the full Explorer view state (scope, mode, pivot, rank, min-n, patch, sort, sub-filter, region, DSL filters) encodes losslessly into the route hash (`#/explorer?code=…`); any query change syncs the hash; loading a URL restores the exact view; the share panel gains COPY (code + full URL); invalid codes show an error strip instead of a silent no-op.
- **Non-Goals**: no server-side share storage; no bookmark schema change.
- **Verification Gate**: round-trip sim test (state → hash → state equal, including patch/sort); invalid-code error test; `make check`.

#### T-150 · Comps Deep Links + Card Share (B-07)
- **Track**: C | **Depends On**: T-149 (shared hash machinery) | **Status**: READY
- **Owns Files**: `client/src/hexglass_client.gleam` (`parse_route` query support), `client/src/views/{comps,comp_detail,conditional_comps,augment_tiers}.gleam` (COPY buttons, handoff links), `client/test/`
- **Interface Contract**: `#/comps?comp=<id>` opens the comp detail directly (patch/scope context preserved or defaulted honestly); comp detail gets COPY LINK; OFF-META EXPLORE and AUGMENTS OPEN IN EXPLORER handoffs carry the comp/entity filter as a code (using T-149) instead of a generic view.
- **Non-Goals**: no server changes; no new routes.
- **Verification Gate**: sim tests for deep-link parse → detail view + copy affordances; `make check`.

#### T-151 · Collab Board Share Codes (B-07, C-01)
- **Track**: C | **Depends On**: T-149 | **Status**: READY
- **Owns Files**: `client/src/views/collab_builder.gleam`, `client/test/`
- **Interface Contract**: the current board (picks, sona unlocks, inspirations) encodes into a short code in the route hash; `#/collab?code=…` restores it; COPY SHARE button; invalid codes fall back to the empty board with a notice.
- **Non-Goals**: no persistence beyond the URL.
- **Verification Gate**: round-trip sim test; `make check`.

### Milestone M12 — Competitive Wedge (P2; after M8; M11 recommended first)

#### T-152 · Post-Game Match Recap Report (C-02)
- **Track**: Shared + A + C | **Depends On**: T-101, T-102 (DONE), T-140 | **Status**: READY
- **Owns Files**: `client/src/views/{game_review,player_profile}.gleam`, `shared/src/hexglass/{domain,codec}.gleam` (recap payload), `server/src/web/handlers.gleam` (reuse `/api/player` rows), `client/test/`
- **Interface Contract**: after a reconcile, the profile surfaces a MATCH RECAP card: placement, LP delta, final board snapshot, held items/traits, and a "leaks" list computed offline from match-v1 (econ/leveling mistakes, unlevelled carries, itemless carries, missing trait breakpoints) — strictly post-game; no live scouting, no in-game prescriptions (Hard Invariant #1). Every derived claim shows its n or is labeled heuristic.
- **Non-Goals**: no overlay changes; no live in-game analysis; no opponent data.
- **Verification Gate**: tests for each leak rule on fixtures; compliance grep clean; `make check`.

#### T-153 · Compliance, Methodology & Comparison Page (C-03/C-06)
- **Track**: C (+ content docs) | **Depends On**: T-140 | **Status**: READY
- **Owns Files**: NEW `client/src/views/trust.gleam`, route wiring in `client/src/hexglass_client.gleam`, `client/priv/static/surface.css` (rules only), content in `docs/COMPLIANCE.md` (extend)
- **Interface Contract**: a public `#/trust` page: (a) zero-memory posture quoting Riot's third-party policy (tftsense `/faq` pattern), (b) stats methodology (EB shrinkage, LOW/n<50, Wilson LB roadmap → links backlog T-134), (c) a feature-comparison matrix vs MetaTFT/tactics.tools/Mobalytics/Blitz/tftsense (factual, sourced from `docs/research/COMPETITOR_LANDSCAPE.md`, dated). Un-slop compliant.
- **Non-Goals**: no live data; no competitor trash-talk (factual matrix only).
- **Verification Gate**: content review in the task Result; sim test route renders; invariants 6/6; `make check`.

#### T-154 · Double Up / Hyper Roll Real-Data Support (C-05)
- **Track**: Shared + A + C | **Depends On**: T-140; live-ingest check first | **Status**: READY
- **Owns Files**: `shared/src/hexglass/domain.gleam` (queue labels), `server/src/db/explorer_sql.gleam` + ingest (queue filter), `client/src/views/{explorer,leaderboard}.gleam`, `client/test/`
- **Interface Contract**: first verify live `queue_id` coverage (RANKED_TFT_DOUBLE_UP / RANKED_TFT_TURBO) in the ledger. Then: explorer + ladder + profile scope honestly by queue with an explicit queue chip; queues with zero real rows render an honest empty state ("no Double Up matches synced yet") — never synthesized rows (T-121 lesson). Double Up leaderboards only if league-v1 data exists for them.
- **Non-Goals**: no fabricated transforms; no overlays.
- **Verification Gate**: a test that a queue with no rows renders the empty state and no numbers; queue-filtered explorer test; `make check`.

> **Phase 17 Backlog candidates (unspecced, do not schedule yet):** prior-set archive browsing (lolchess pattern), human curation credit layer on comps (OP.GG TFT Labs pattern), portals/rewards-odds calculators, "Wrapped" seasonal recap + set-end countdown, phone-companion packaging, pro/vod surfaces.

## Backlog — Identity, Storage & Statistics Engine (`T-130`..`T-138`, formerly the duplicate "Phase 14" `T-067`..`T-075`)

> Driven by the 2026-12-02 storage/identity and advanced-stats research (`docs/research/STORAGE_IDENTITY.md`, `docs/research/ADVANCED_STATS.md`). Core principle from the research: **a public lookup is never a login** — private data (bookmarks, saved queries, study-group membership, augment ledgers, HUD prefs) is scoped to locally-verified connected accounts, while public profile lookups only ever read/write `public_riot` scope with no owner.
- **Result**: Removed otp_profile/compute_otp_score (hard-coded per-champion 'force %', 'LP climbed forcing', 'OTP score'), the COMP OTP CLIMB sort and the DOUBLE UP tab, which rewrote ranked rows (lp-140, top4+4.5, games/2). The sort/queue types keep one variant until T-116. Cards show LP, real games, ledger avg/top-4 ('—' when unknown) and the main carry from real top_units. Search matches names and units. The t020 fixture's real player name was replaced with a placeholder. Test asserts no 'FORCE' label and that the real main carry shows. Gate PASS (client 82).
- **Result**: Fixed by T-124's BiS rewrite: each BiS item now carries its own n and avg (the most-built items, ranked by shrunk placement), not the exact-trio sample.

#### T-130 · Local Profiles, Connected Accounts & Scope Discipline (Lookup ≠ Login)
- **Track**: A (Backend) + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `server/src/db/{schema.sql,migrate.gleam,scoped_queries.gleam}`, `server/src/db/identity_store.gleam`, `server/src/web/{router,handlers}.gleam`, `shared/src/hexglass/domain.gleam` (+codec round-trips), `server/test/{identity,scoped_queries}_test.gleam`
- **Interface Contract** (see `STORAGE_IDENTITY.md` §B/E.1–E.2):
  - New `profiles` (id, display_name, is_active — exactly one active) + `connected_accounts` (profile_id, puuid, route, platform, game_name/tag_line display cache with last_resolved_at, verification_method in lcu|dev_key|icon_challenge|manual, verified_at) tables; versioned migrations via `PRAGMA user_version` ladder (migrate.gleam gains a migration runner; v1 = current schema, v2 = profiles).
  - `owner_profile_id` columns on all private tables (`bookmarks`, `staged_augment_picks`, `local_augment_sessions`) + `matches.owner_profile_id`/`matches.group_id` (NULL for public rows); backfill existing `local_personal` rows to the default profile.
  - **`scoped_queries` module**: every private read passes the active profile id; `/api/player` for a PUUID that is not a verified connected account of the active profile returns ZERO `local_personal` rows (regression test codifies "lookup ≠ login"); public lookups write only `public_riot` rows with NULL owner. Fixes the current unscoped query (player_profile_sql.gleam:33-38).
  - PUUID is the only durable player key; Riot IDs are display caches refreshed via account-v1 with TTL; `rtbf(...)` markers drop associations.
- **Verification Gate**: `make check` + migration upgrade tests from a v0 fixture + scope-leak regression tests + second-profile isolation test.

#### T-131 · Identity Connect Flows (LCU Detect, BYO Dev Key, Icon Challenge)
- **Track**: A + D (Tauri) + C | **Depends On**: T-130 | **Status**: READY
- **Owns Files**: `server/src/ingest/riot_account.gleam` (extend), `server/src/web/{router,handlers}.gleam`, `desktop/src-tauri/src/lib.rs` (LCU current-summoner), `client/src/views/player_profile.gleam` (Connect UI)
- **Interface Contract** (STORAGE_IDENTITY.md §B.1/B.3): `POST /api/identity/connect` (Riot ID + region + optional dev key → account-v1 resolve → connected_accounts row); `POST /api/identity/verify-icon` (profileIconId challenge, one-time, stamps verified_at); Tauri LCU watcher offers "Hexglass found Player#NA1 — connect?" via lockfile → `/lol-summoner/v1/current-summoner`. Dev keys stored in the OS keychain via Tauri (never in SQLite/binaries), with `key_state: ok|expired` (keys expire every 24h). Manual claims never unlock private scopes.
- **Verification Gate**: `(cd server && gleam test)` + `cargo test --manifest-path desktop/src-tauri/Cargo.toml` + `bash scripts/check_invariants.sh`.

#### T-132 · SQLite Hardening: Versioned Migrations, Cache Split, Backups, Pragmas
- **Track**: A (Infra) | **Depends On**: T-130 | **Status**: READY
- **Owns Files**: `server/src/db/{migrate.gleam,seed.gleam}`, `server/src/hexglass_server.gleam`
- **Interface Contract** (STORAGE_IDENTITY.md §C): `PRAGMA user_version` in-transaction migrations with checksums; per-connection pragmas (`busy_timeout=5000`, `cache_size=-65536`, `temp_store=MEMORY`, `mmap_size`, `wal_autocheckpoint`); split volatile `cdragon_meta` into ATTACHed `cache.db` (never in the same txn as user-data writes); weekly + pre-migration `VACUUM INTO backups/`; startup `PRAGMA quick_check` + `foreign_key_check` gates (refuse to open on newer schema); batched insert transactions in ingest paths.
- **Verification Gate**: `make check` + cache-deletion rebuild test + backup snapshot `quick_check` test.

#### T-133 · Study-Group Privacy: Salted Member IDs, No Riot IDs Over the Wire
- **Track**: Shared + A | **Depends On**: T-130 | **Status**: READY
- **Owns Files**: `server/src/sync/signed_sync.gleam` (extend), `shared/src/hexglass/study_group.gleam`, `server/src/db/group_store.gleam`, `server/test/group_privacy_test.gleam`
- **Interface Contract** (STORAGE_IDENTITY.md §D): `member_id = HMAC-SHA256(HKDF(group_secret, salt="hexglass-member-id", info=group_id), puuid)` — keyed, per-group salted, unlinkable across groups; bundle header gains `secret_version` (rotation = ejection) + `prev_bundle_hash`; bundle writer never emits PUUIDs/Riot IDs (display labels are locally-chosen pen names); reader accepts v1 legacy during one transition window; `groups`/`group_members` tables; `retired_member_ids` tombstone handling. Address security candidate C-1: move the group secret out of request bodies into local config.
- **Verification Gate**: `(cd server && gleam test)` — tampered-bundle rejection, wrong-secret_version rejection, raw-PUUID-field import refusal, member-isolation tests.

#### T-134 · Honesty Engine: Wilson Intervals, BH Chips & MDE-Aware Sample Labels
- **Track**: Shared + A + C | **Depends On**: T-060 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/stats.gleam`, `server/src/db/explorer_sql.gleam`, `client/src/ui/primitives.gleam`, `shared/test/hexglass_shared_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §5): Wilson score intervals (Evan Miller SQL form) on every rate (top4/win/pick); rank by Wilson lower bound by default with a raw toggle; Benjamini-Hochberg at q=0.05 for entity rankings ("✓ above noise" chips for survivors); MDE-aware sample labels ("n=45 → differences smaller than ±15pp top4 are indistinguishable from noise") replacing the raw n<50 dimming criterion with CI-width-driven dimming; Wilson LB shown WITH point estimate.
- **Verification Gate**: `(cd shared && gleam test --target erlang && gleam test --target javascript) && make check` + verified-number regression tests (12/30 → [0.246, 0.577] etc.).

#### T-135 · Same-Lobby Plackett-Luce Comp Ratings + EB 2.0 + TierScore
- **Track**: Shared + A + C | **Depends On**: T-134 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/ratings.gleam` (new), `server/src/db/comps_sql.gleam`, `server/src/db/ratings_store.gleam`, `client/src/views/comps.gleam`, `shared/test/ratings_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §1): Plackett-Luce MM over full lobby orders (suffix-sum SQL view; 50–100 Gleam iterations; persist converged π per patch on import) with Elo-style display (`1500 + (400/ln10)·ln π`); EB 2.0 — estimate the shrinkage prior weight from data (`k̂₀ = σ̂²/τ̂²`; verified example ≈ 36 games, not our fixed 10), play-rate-weighted μ̂, beta-binomial shrinkage for rates, patch power-prior carry-over (δ≈0.5) for day-1-of-patch stability; transparent composite TierScore `0.60·z(−shrunk_place) + 0.25·z(top4 Wilson LB) + 0.15·z(win Wilson LB)` with fixed cutoffs; Top-4 Share (popularity-adjusted strength) reported next to avg place with a "contested" flag when they disagree.
- **Verification Gate**: `make check` + MM-vs-brute-force likelihood regression test (toy 3-entity), "weak-lobby farmer" artifact test (avg place crowns comp B; BT buries it).

#### T-136 · Item Intelligence 2.0: Necessity Deltas, Pair Lift & Shapley Trios
- **Track**: Shared + A + C | **Depends On**: T-134 | **Status**: READY
- **Owns Files**: `server/src/db/comps_sql.gleam` (BiS engine), `shared/src/hexglass/stats.gleam` (Shapley, Fisher/log-gamma), `client/src/views/{comps,comp_detail,unit_intel_integrations}.gleam`, `server/test/item_stats_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §2): primary metric = within-carry conditional "Necessity" delta (`avg_place(carry games WITHOUT item) − WITH item`, restricted to same comp, n≥20, Wilson-LB'd top4 delta alongside); pair analysis = co-occurrence lift + confidence + Fisher exact (log-gamma in Gleam) + BH, displayed next to pair placement deltas; Shapley decomposition for trio attribution (exact m≤3 where support ≥ 50, 16-permutation sampling above); demote exact-trio ranking to display-only with n≥50 gate; replace the hand-curated `paired_synergy_bonus` with data-driven pair lift; label substitutable item classes (mana items etc.) to avoid split-Necessity artifacts.
- **Verification Gate**: `make check` + Shapley sum-property test (φ sums to v({ABC})) + lift/Fisher verified-number tests (N=200 example → lift 1.667).

#### T-137 · Board Strength, Cap Score & Comp Difficulty Index
- **Track**: Shared + A + C | **Depends On**: T-135 | **Status**: READY
- **Owns Files**: `shared/src/hexglass/{ratings,board_review}.gleam`, `server/src/db/comps_sql.gleam`, `client/src/views/{comps,comp_detail}.gleam`, `shared/test/board_review_test.gleam`
- **Interface Contract** (ADVANCED_STATS.md §3–4):
  - **Cap Score**: reference-class percentiles by exit level — `cap_place = E[place | comp, exit level ≥ 9]`, `cap_p90` (10th percentile), `reach9 = P(exit level ≥ 9)`; composite `0.5·z(−cap_place) + 0.3·z(−cap_p90) + 0.2·z(reach9)`; display "Cap: 2.8 avg (n=210) when it reaches L9 — happens 31% of games".
  - **Comp Difficulty Index**: `DI = 50 + 10·(0.30·z(skill_gap) + 0.25·z(item_dep) + 0.20·z(place_SD) + 0.15·z(contest_penalty) + 0.10·z(reroll_depth))` with EASY (<40) / MEDIUM / HARD (>60) badges + 5 component mini-bars + documented weights.
  - **Contest & pool toolkit**: contested flag per game, hypergeometric expected-gold-per-copy calculators (4-cost @ L8: 10.26%/shop → 19.5g uncontested → +59% at 4 copies taken), `Binomial(7, pick_share)` expected-contesters; contest-sensitivity feeds the difficulty index and pivot advice.
- **Verification Gate**: `make check` + verified-number tests (pool math, DI worked examples) + cap-score percentile tests.

#### T-138 (Research Track) · Conditional-Logit Board Ratings & Augment Offer-Conditional Analysis
- **Track**: Shared + A | **Depends On**: T-135, T-137 | **Status**: SPECCED
- **Owns Files**: `shared/src/hexglass/board_model.gleam`, `server/src/db/ratings_store.gleam`
- **Interface Contract** (ADVANCED_STATS.md §3.2/§6.4): offline conditional-logit (McFadden) Bradley-Terry with board covariates (board_value, trait-tier one-hots, item count, 5-cost density, level, gold_left) fit via IRLS in Gleam (~60 lines); serving = one SQL dot product; augment offer-conditional estimators (`pick_rate_given_offered`, `offer_conditional_delta` stratified by stage + co-offered bundle, EB-shrunk) — our staged-offer data is the differentiator almost no public site can replicate. Optional: DuckDB `sqlite_scanner` read-side adapter for scan-shaped refits (behind the analytics interface; `make check` never requires DuckDB).
- **Verification Gate**: `make check` + IRLS convergence tests + offer-conditional stratification tests.

> **Overlap**: T-100 (real local identity) supersedes the PUUID-binding part of T-130/T-131. Do T-100 first.
