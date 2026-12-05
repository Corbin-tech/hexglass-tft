# Public Lookups vs. Private Data — Storage & Identity Research Report
*Research date: 2026-12-02. All findings from primary sources (Riot developer docs, product help centers/privacy policies/ToS, SQLite/DuckDB docs, inkandswitch) plus corroborating secondary sources.*

## Executive summary

The pattern across every real product studied is the same: **the public-stats surface is a stateless cache; "youness" is a separate, explicit, locally- or account-scoped concept that is never inferred from a lookup.** OP.GG literally keeps two favorites stores (browser-cache store for guests, account store for the logged-in) and warns users "the list of favorites may differ between logged-in and logged-out states." lolchess started as pure cookie favorites; MetaTFT lets you use the site with no account at all and keys your data to your Riot ID; tactics.tools has no user accounts, only a Patreon OAuth check for premium gating.

For Hexglass the right model is: **local `profiles` + `connected_accounts` (verified PUUIDs), a single active-profile pointer, `owner_profile_id` scoping columns on every private table, and public lookups that only ever write `public_riot` rows owned by nobody.** Riot gives us no OAuth (RSO is restricted to Production-key holders), so verification is done locally: LCU lockfile identity (strong), a BYO personal dev key + account-v1 resolve (the tftsense.gg pattern), and a profile-icon challenge when stronger proof is needed.

For storage: keep **one WAL-mode SQLite DB for user data**, split the volatile `cdragon_meta` cache into a separate attached DB (ATTACH + WAL has a documented cross-DB atomicity caveat — acceptable precisely because the cache is derived data), run **`PRAGMA user_version` versioned migrations in-transaction**, back up with **`VACUUM INTO`**, and graduate hot analytical queries to **DuckDB via the `sqlite_scanner` extension** (read the same file, or export to Parquet) when scan-shaped queries outgrow SQLite — behind an adapter so `make check` stays green throughout.

## Implementation status (reconciled 2026-12-04)

- **E.0–E.2 (Versioned migrations, local profiles, owner scoping — DONE):** `server/src/db/migrate.gleam` runs a `PRAGMA user_version` ladder (`v1`–`v7`) in transactions with checksum verification (`schema_migrations`) and downgrade refusal. `profiles`, `connected_accounts`, `scoped_queries.gleam`, `bookmarks_store.gleam`, `augment_store.gleam`, `player_profile_sql.gleam`, and match-ownership triggers enforce profile isolation across all private reads/writes.
- **E.3 (Riot identity plumbing — DONE, revised in `0f3a313`):** LCU lockfile auto-detection (`desktop/src-tauri/src/lib.rs` → `POST /api/identity/connect {source: "lcu"}`) and server-configured `HEXGLASS_RIOT_KEY` connect flows are live, with a 30-day Riot ID display-cache refresh triggered by `GET /api/identity` and run in a background process (`account-v1 by-puuid`; the response never waits on Riot) and GDPR `rtbf(...)` auto-forget wired in `identity_store.gleam`, `riot_account.gleam`, and `handlers.gleam`. Pasted BYO dev keys, OS keychain storage, and the profile-icon challenge were intentionally removed in commit `0f3a313` (v7 dropped `icon_challenges`) to simplify local UX and avoid handling user-pasted 24h keys.
- **E.4 (Cache split, connection PRAGMAs, backups — DONE):** `hexglass-cache.db` is attached as `cache` with `cdragon_meta` moved there (v4); `migrate.configure` applies per-connection WAL tuning including `PRAGMA synchronous = NORMAL`; startup runs `quick_check` + `foreign_key_check`; pre-migration and weekly `VACUUM main INTO` snapshots keep the 4 newest backups.
- **E.5 (Study-group privacy — DONE):** HKDF + HMAC-SHA256 per-group `member_id`, v2 `BundleHeader` (`secret_version`, `prev_bundle_hash` chain), raw identity field rejection, `retired_member_ids`, `profile_groups` visibility scoping, and config-only group secrets are implemented in `group_store.gleam` and `signed_sync.gleam`.
- **E.6 (DuckDB analytics adapter — OPTIONAL/DEFERRED):** `server/src/db/duckdb_adapter.gleam` holds the `AnalyticsBackend` interface with SQLite as the active default; DuckDB remains opt-in until scan queries outgrow SQLite.
- **Client identity decoupling — DONE:** `PublishPlaybook` and `AddMatchStageNote` use the verified `local_profile_name` rather than the last publicly looked-up `player_riot_id` (`hexglass_profile_id` remains purely a last-searched input convenience).

---

## (A) Per-product evidence: public lookup vs. private data

| Product | Accounts? | Public lookup behavior | Where "your" private data lives | How "you" are identified | Key evidence |
|---|---|---|---|---|---|
| **tactics.tools** | **No user accounts.** Patreon OAuth only gates the Advanced Explorer; no login for core site | Stateless; anyone can look up any profile; no per-user state | **Client-side only** — no native favorites/saved queries; a 3rd-party Chrome extension fills the gap using `chrome.storage.sync` | Patreon identity for premium; nothing for core features | tactics.tools/patreon; /explorer footer; reddit r/CompetitiveTFT (bookmarking extension) |
| **OP.GG** | **Optional** accounts ("Integrated Login Platform"); Riot account linking via RSO | Anyone can look up anyone; lookups never touch your account | **Two stores, explicitly separate:** logged-out favorites/search history = browser cache data (lost on cookie clear); logged-in favorites = account store, synced web+mobile. "The list of favorites may differ between logged-in and logged-out states" | OP.GG account; optional Riot RSO link unlocks features (more favorites, match notes) | help.op.gg articles (search history/favorites reset; favorites sync) |
| **MetaTFT** | **"You can use MetaTFT without creating an account"** (ToS §4.1) | Site fully public; desktop app uploads your match summaries to their servers | Server-side, keyed to Riot ID; website settings in cookies/localStorage | **Riot ID**; deletion requires emailing support, who "may ask you to confirm that the Riot account is yours" (out-of-band ownership proof) | metatft.com/tos §4.1; /privacy; /patreon; /accounts |
| **lolchess.gg** | **Optional** "Sign with Riot" (RSO); historically none | Fully public; favorites are a **shareable public page** | **Cookie/localStorage:** "Deleting cookies will reset your favorites"; sign-in additive, not required | Cookie for guests; Riot sign-in optional | lolchess.gg homepage; en.namu.wiki/w/lolchess.gg |
| **Mobalytics** | **Required** for the GPI product ("GPI is locked" → signup wall) | Public profile pages; personal analytics gated behind account | Server-side, account-centric | Mobalytics account + game identity | mobalytics.gg/gpi; support articles |
| **tftsense.gg** | **Required** account gate for the app: sign-in instead of license keys; free 24-hour trial, one per machine (machine-locked); unlocks on up to 3 machines | N/A (coach, not a lookup site) | App is Tauri 2 + Rust; watches **only your own screen**, "does not use the Riot API" for coaching; settings local; plan validated online | **BYO Riot identity:** connect Riot account (Game name, Tag, region, + free dev API key) to unlock My Profile/Review/Player Lookup; BYO Anthropic key for AI chat | tftsense.gg/docs (Quick start); /pricing |
| **tracker.gg** | **Required** own accounts; Valorant Tracker additionally offers Riot sign-in via RSO | Public trackers | Server-side per account | Tracker account; RSO (production-key partner) for Riot-linked features | account.tracker.gg; reddit |
| **League client (LCU)** | n/a — **local identity**: the running client exposes a per-session HTTPS API on 127.0.0.1 | Local only; CORS-blocked; "unsupported" by Riot, may change anytime; must register your product even for LCU-only apps; may not be used to bypass Riot API rate limits | Local machine | `lockfile` (`LeagueClient:PID:Port:Password:https`) or `LeagueClientUx --app-port/--remoting-auth-token` args → `GET /lol-summoner/v1/current-summoner` = **proof of the locally logged-in player** | hextechdocs.dev LCU getting-started; league-link (Rust crate) |
| **Obsidian** (analog) | **No account**; paid Sync/Publish optional | n/a | **Local vault = folder of files (source of truth)**; SQLite used as a *derived cache* for graph/backlinks/search | Local vault; no identity at all | obsidian.md/help data-storage; obsyncian.com; SQLite-backed cache hybrid writeups |
| **Syncthing** (analog for group sync) | **No accounts, no server**: device-to-device TLS; "certificate fingerprint of each device is compared to a preset list of acceptable devices at connection time" | n/a | Each device's files; **secret possession = cluster membership** | Device ID = TLS cert fingerprint | docs.syncthing.net/users/security.html |

**The cross-product rule:** no product makes a public lookup a login. Identity is either (a) an explicit account, (b) an explicit optional link, (c) local-only state, or (d) local machine evidence (LCU). Hexglass should be (c) + (d), with (b)-style "connect" flows done locally.

---

## (B) Recommended identity model for Hexglass

### B.1 The constraint: Riot has no OAuth for us

- **RSO is production-key-only**: "This access is only available to developers with Production Level API Keys" (developer.riotgames.com/docs/tft). Production keys require an approved, registered product; Riot explicitly lists "training tools that allow players to view their own match histories" as RSO-requiring use cases they approve — but only as an approved developer.
- The LCU `third-party-code` verification endpoint (generate a UUID, user pastes into client Settings→Verification) **was removed March 7, 2022**, with users "encouraged to migrate over to RSO."
- So a local-first, unapproved product has exactly three verification tools: **LCU local identity**, **BYO personal dev key**, and **profile-modification challenge** (the ChallengerMode pattern: "change your icon to X, the system detects the changed icon and verifies you are the owner").

### B.2 PUUID vs. Riot ID (Riot's stated model)

- Riot ID (`gameName#tagLine`) is an authoritative *lookup* handle; `account-v1 by-riot-id → PUUID` and `by-puuid → current Riot ID` are the conversion pair; by-name endpoints are deprecated.
- **PUUID is the stable key** (globally unique); **Riot ID is a volatile display name**: it can change freely, and Riot's anonymization tools (Streamer Mode: "not allowing third-party apps to retrieve your Riot ID"; account deletion renames to `rtbf(...)`-style markers) mean **you must re-resolve and must not hoard historic Riot IDs**. Riot's GDPR guidance to API developers: when you see an `rtbf(...)` name, "remove any associations with the account," and "update the accounts of players at least once every 30 days."
- **Recommendation:** store PUUID as the only durable player key; keep `game_name`/`tag_line` as a display cache with `last_resolved_at`, refreshed via account-v1 with a TTL; never expose old names from our own history tables.

### B.3 The model: local profiles + verified connected accounts

```sql
-- Who is "me" locally. Purely local; no server, no account.
CREATE TABLE profiles (
  id            TEXT PRIMARY KEY,            -- local UUID
  display_name  TEXT NOT NULL,
  created_at    TEXT NOT NULL,
  is_active     INTEGER NOT NULL DEFAULT 0   -- exactly one true = "active profile pointer"
);

-- Verified claims that a given Riot PUUID belongs to a profile.
CREATE TABLE connected_accounts (
  profile_id          TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  puuid               TEXT NOT NULL,
  route               TEXT NOT NULL,          -- americas|europe|asia
  platform            TEXT NOT NULL,          -- na1, euw1, ...
  game_name           TEXT,                   -- display cache only
  tag_line            TEXT,
  last_resolved_at    TEXT,
  verification_method TEXT NOT NULL CHECK (verification_method IN
                        ('lcu','dev_key','icon_challenge','manual')),
  verified_at         TEXT,
  PRIMARY KEY (profile_id, puuid)
);
```

**Verification ladder** (all local; nothing leaves the machine except calls to Riot's API with the user's own key):

1. **LCU (preferred, zero-friction):** detect the lockfile / `LeagueClientUx` args, call `/lol-summoner/v1/current-summoner`, take the PUUID. This proves the human at this machine controls the logged-in client — the strongest evidence available without RSO. Best UX: "Hexglass found `Player#NA1` on your League client — connect this account?"
2. **BYO dev key (tftsense pattern):** user pastes their free dev key + `gameName#tag` + region; resolve via account-v1. Caveat: dev keys **expire every 24h**, so the key field needs a "last worked / needs refresh" state and the UI must say why lookups stopped working — not silently degrade. The key proves *access to an API key* — an identity claim, not ownership proof; pair with (3) when it matters.
3. **Icon challenge (upgrade to strong):** generate a code, ask the user to set their profile icon to a specific icon, confirm via `profileIconId`, then let them revert. Use once, at connect time, to stamp `verified_at`; never needed again because PUUIDs don't change.
4. **Manual claim (unverified):** allowed for lookups-only convenience, but **manual claims never unlock private scopes** — only a PUUID match against a verified `connected_accounts` row does.

**Active profile pointer.** One `profiles.is_active = 1`. This is what the hardcoded `local_player` becomes: on first run after migration, create a profile, seed it with the current hardcoded PUUID as a `connected_accounts` row with method `lcu` (if detectable) or `manual`, set it active. All private features key off the active profile.

**Hard rules — "a public lookup is never a login":**

1. **Every private table gets `owner_profile_id`** (`bookmarks`, saved explorer queries, `staged_augment_picks`, `local_augment_sessions`, HUD prefs…).
2. **`/api/player` (and every lookup endpoint) splits by scope, not by guesswork:**
   - Requested PUUID ≠ any verified PUUID of the active profile → return only `source_scope IN ('public_riot','group_synced')` rows (and `group_synced` only for groups the active profile belongs to).
   - Requested PUUID = a verified account PUUID → additionally return that profile's `local_personal` rows.
   - **A public lookup writes `source_scope = 'public_riot'` rows with `owner_profile_id = NULL`. Never `local_personal`. Never with an owner.** (This kills today's bug: `/api/player` returns all `local_personal` rows regardless of the requested Riot ID — see player_profile_sql.gleam:33-38.)
3. **No inference from Riot ID.** Profiles are keyed by PUUID; a Riot ID typed into search resolves to a PUUID via account-v1 and is treated as public unless an explicit Connect flow succeeded.
4. **The connect flow is a distinct UI gesture** ("Connect to this profile"), never triggered by viewing/searching a profile.
5. **Enforcement lives in one place:** a `scoped_queries` module (every private read passes the active profile id; the module refuses queries with no profile scope). Add a regression test per endpoint (see E.5).

**What we deliberately do NOT do:**

- No central Hexglass accounts for core features (inkandswitch local-first framing: local storage is the primary, authoritative copy; sync is a quiet background process; privacy by default because there is no server-side honeypot).
- No Riot ID stored as a key anywhere.
- No implicit "last searched = mine" state (today's `hexglass_profile_id` localStorage pref is exactly this conflation).

---

## (C) Storage architecture: SQLite (system of record) + DuckDB (analytics)

### C.1 One user DB + one cache DB

```
<app_data>/hexglass/
  hexglass.db      -- user data: profiles, connected_accounts, matches*, ledgers,
                    bookmarks, groups, hud prefs. System of record. WAL.
  cache.db         -- cdragon_meta + derived/resumable artifacts. Rebuildable.
  backups/         -- VACUUM INTO snapshots
```

Rationale: the Obsidian hybrid — source of truth vs. derived cache — is the proven local-first split. A cache you can `rm` and rebuild must not bloat, block, or corrupt the file you back up. WAL mode caveat: "transactions involving multiple attached databases are atomic, assuming that the main database is not `:memory:` and the journal_mode is not WAL" (sqlite.org/lang_attach.html) — ATTACHed DBs lose cross-file atomicity under WAL. That's acceptable here: cache writes (cdragon refresh) and user-data writes (bookmarks) never need to commit atomically together. It would *not* be acceptable to split *user* data across files.

### C.2 Connection settings (run on every connection)

```sql
PRAGMA journal_mode = WAL;             -- persistent; harmless per-conn
PRAGMA synchronous = NORMAL;           -- fsync at checkpoint, not every commit; ~40-60% faster writes
PRAGMA busy_timeout = 5000;            -- readers+writer coexist; don't error instantly
PRAGMA foreign_keys = ON;              -- per-connection; must be set every time
PRAGMA cache_size = -65536;            -- 64 MiB page cache
PRAGMA temp_store = MEMORY;            -- sorts/hash in RAM
PRAGMA wal_autocheckpoint = 1000;      -- default; tune down (e.g. 256) if slow commits appear
PRAGMA mmap_size = 268435456;         -- 256 MiB; helps read-heavy scans (optional)
ATTACH 'cache.db' AS cache;           -- never in the same txn as user-data writes
```

Plus: `PRAGMA optimize;` before closing long-lived connections; **prepare statements once and rebind** (1–2× throughput); **batch inserts in one transaction** — per-statement implicit transactions are the #1 insert-performance trap (85 → 96,000 inserts/sec just from batching + PRAGMAs in published benchmarks).

### C.3 Migrations: `PRAGMA user_version`, in-transaction, verified

```sql
BEGIN;
-- ...DDL + backfill DML for version N...
PRAGMA user_version = N;   -- only after the changes succeed, inside the same txn
COMMIT;
```

Ordered scripts `001_x.sql, 002_y.sql…`, embedded as resources, applied strictly N→N+1; record each migration's checksum + the app release that ran it. **Startup verification:** `PRAGMA quick_check;` must return `ok` and `PRAGMA foreign_key_check;` zero rows before serving; full `integrity_check` for periodic/offline audits. If `user_version` > the app's max, **refuse to open** (no downgrade). Gleam ecosystem: `sqlight` (lpil) for access; `migrant` (aosasona) is a SQLite migration runner for Gleam — adopt it or keep a ~40-line hand-rolled runner with the same user_version semantics.

### C.4 Search: FTS5

If/when explorer or player search needs fuzzy text search, use an **external-content FTS5 table** (`content='bookmarks'`, index-only, kept in sync by triggers); **trigram tokenizer** for substring/partial matching ("kais" → Kaisa), `porter` + `unicode61` for natural-language over static names. Low priority today; noted so the schema doesn't preclude it.

### C.5 Backup, export, corruption resilience

- **`VACUUM INTO 'backups/hexglass-YYYYMMDD.db'`** — single, consistent, compact snapshot while live ("cp on a live SQLite database gives you a file that may not open, and in WAL mode it silently drops recent commits… Use .backup or VACUUM INTO"). Run weekly + on schema migration. Never ship `-wal`/`-shm` files as "backup."
- Export path is our NDJSON bundles — the user-ownable format.
- Recovery: `quick_check` on open; on failure, restore latest snapshot and replay bundles; SQLite 3.29+ `.recover` for salvage.

### C.6 When/how to graduate analytics to DuckDB

Division of labor: SQLite for point lookups, single-row writes, small scans; DuckDB for scan-shaped queries ("reads a lot of rows to answer one question": GROUP BYs/joins/window functions over large row counts). A season of `matches` + `match_units/items/traits/augments` is easily 10⁵–10⁶+ rows; set-vs-set augment winrates and trait pairings are scan-shaped.

**Graduation triggers:** p95 of an analytical query > ~100–200 ms; queries forcing large temp-sorts/joins per keystroke; or Parquet exports wanted for the group. **Mechanism (no data copy):** the `sqlite_scanner` extension reads SQLite files directly: `INSTALL sqlite; LOAD sqlite; ATTACH 'hexglass.db' AS hg (TYPE SQLITE);` with filter pushdown — DuckDB as a **read-side analytical engine over the same WAL file** (attach read-only while Wisp writes), or periodic `COPY (SELECT …) TO 'season.parquet'` for immutable group-shareable archives. On the BEAM: `educkdb` (Erlang NIF) or `duckling` (Gleam bindings). Keep it behind an `Analytics` adapter so the SQLite path remains the tested default and `make check` never depends on DuckDB being installed.

### C.7 Multi-profile: one DB + owner columns (recommended)

| Option | Pros | Cons | Verdict |
|---|---|---|---|
| **1. One DB, `owner_profile_id` scoping columns** | Single backup/migration; cross-profile analytics trivial; matches dedupe naturally by `(match_id, puuid)`; no cross-file atomicity issues | Every private query must carry the scope; a forgotten `WHERE` is a leak | ✅ **Recommended** |
| **2. Per-profile DB files** (browser model) | Hard isolation; delete profile = delete file; corruption blast radius per profile | WAL cross-ATTACH transactions not atomic; migrations per file; public match data duplicated or split; backup story multiplies | ❌ Right for browsers, wrong for a stats app whose hot data (matches, cdragon) is shared |
| **3. Hybrid: shared public/cache DB + per-profile private DBs** | Private data physically isolated | Same WAL caveat spanning both; two lifecycles; the interesting queries become cross-file | ❌ Worst of both for us |

The nuance that makes Option 1 safe: **`matches` is mostly not private data.** Only `local_personal` rows (and ledgers/bookmarks/prefs) are. The scoping surface is small and testable: `owner_profile_id` (NULL for `public_riot`; the profile for `local_personal`), `group_id` for `group_synced` rows, enforced via the scoped-query module + tests.

---

## (D) Study-group privacy: secret-based membership, salted member hashes, no Riot IDs over the wire

### D.1 The trust model we already have is the right one

Our HMAC-SHA256-signed NDJSON bundles with a shared group secret are the Syncthing model: **possession of the key material is membership.** No accounts, no server, no identity provider; the secret *is* the access control. Make its properties explicit in code:

- `bundle.header = { group_id, secret_version, created_at, member_id, prev_bundle_hash }` — version the secret so rotation is possible; chain/hash bundles for replay/order protection.
- **Secret rotation = ejection.** Publish `secret_version N+1` out-of-band to remaining members; old bundles fail HMAC verify. This is the only "kick a member" primitive — document it.
- Nothing about members is ever sent to any server — group sync stays peer-to-peer file exchange.

### D.2 Anonymize members: keyed hash, per-group salt

```
member_id = HMAC-SHA256(key = HKDF(group_secret, salt="hexglass-member-id", info=group_id),
                        message = puuid)
```

- **Keyed, per-group, salted** — the standard irreversible identifier transform for linking records; the UK ICO's GDPR pseudonymisation guidance explicitly blesses salted hashes for linking a person's records and demands the salt be protected — our salt derives from the group secret, already the crown jewel; HKDF-deriving the member-id key keeps one secret to protect.
- **Unlinkability across groups:** the same PUUID hashes differently in every group, so bundles can't be correlated into cross-group movement profiles.
- **No brute-force risk:** PUUIDs are ~78-char random strings, not low-entropy identifiers; dictionary attacks are infeasible even without the salt — the salt is for correlation resistance.
- **Riot IDs never travel.** If members want a human-readable label, each member picks a display label locally (a pen name); recipients can rename locally. Never include `game_name`/`tag_line` in bundle payloads — Riot ships Streamer Mode "not allowing third-party apps to retrieve your Riot ID"; a bundle leaking a member's current Riot ID would defeat exactly that.

### D.3 Payload contents

- Match rows: `match_id`, patch, placement, units/items/traits/augments — facts about matches already fetchable from Riot's public API by anyone with the match id; tagging them with `member_id` (not PUUID) attributes them within the group only.
- `source_scope = 'group_synced'` + `group_id` on receipt; visible only to profiles in that group.
- Deletion/withdrawal: bundles are append-only; a leaving member publishes a tombstone row — or, more honestly, document that **group data, once shared, is on other people's disks**. Honor local deletion: drop all rows for that `member_id` and never re-import (a persistent `retired_member_ids` table).

### D.4 Do we need CRDTs? No.

LWW sync "silently destroys" concurrent edits of the *same* record; CRDTs exist for when "two devices genuinely edit the same data concurrently and no edit may be lost." Our group data is **append-mostly, disjoint by member** (each member's picks/ledgers are theirs; matches are immutable facts keyed by `match_id`). Disjoint-writer append-only data converges trivially — the NDJSON merge is fine. If we ever add shared mutable state (a group-authored comp doc), reach for **`cr-sqlite`** (vlcn-io): "adds multi-master replication and partition tolerance to SQLite via CRDTs… you do not have to change your schema," or Automerge/Yjs. Don't pull one in until a feature demands it.

---

## (E) Migration plan sketch (keeping `make check` green)

Sequenced, each step shippable and tested independently. Every step: migration → test → `make check` → merge.

**E.0 — Baseline.** Add a fixture `hexglass.db` at `user_version = 0` (a copy of the current schema); migration-runner test that runs all migrations on the fixture and asserts `user_version` and table shapes.

**E.1 — profiles + connected_accounts (additive only).**
- `001_profiles.sql`: create `profiles`, `connected_accounts`; `PRAGMA user_version = 1`.
- Backfill in the same migration: insert the default profile (`'local'`, `is_active = 1`), insert the hardcoded `local_player` PUUID as its first `connected_accounts` row (`verification_method = 'manual'` until LCU detection upgrades it).
- Replace the hardcoded PUUID constant with `SELECT puuid FROM connected_accounts WHERE profile_id = (SELECT id FROM profiles WHERE is_active = 1)`. No behavior change yet.

**E.2 — Scope the private tables (the actual fix).**
- `002_owner_scoping.sql`: `ALTER TABLE bookmarks ADD COLUMN owner_profile_id` (nullable; migration sets all existing rows to the default profile; later migration tightens to NOT NULL); same for `staged_augment_picks`, `local_augment_sessions`, saved-query/HUD-prefs tables; `ALTER TABLE matches ADD COLUMN owner_profile_id` (NULL) and `group_id` (NULL).
- `matches.owner_profile_id` backfill: existing `local_personal` rows → default profile; `public_riot` rows stay NULL.
- API layer: introduce the `scoped_queries` module; switch `/api/player` and every private read to it. **Regression tests:** (i) `/api/player` for a PUUID that is not a connected account of the active profile returns zero `local_personal` rows (this test codifies "lookup ≠ login"); (ii) bookmarks list shows only the active profile's; (iii) a foreign Riot ID lookup writes only `public_riot` rows with NULL owner.

**E.3 — Riot identity plumbing (BYO key + LCU).**
- New endpoints: `POST /api/identity/connect` (Riot ID + region + optional dev key → account-v1 resolve → `connected_accounts` row), `POST /api/identity/verify-icon` (challenge state machine), background LCU watcher (lockfile → current-summoner → offer connect).
- Store the dev key **in the OS keychain via Tauri, not in SQLite** (never ship keys in binaries; keys expire every 24h anyway — model `key_state: ok|expired`).
- PUUID→Riot-ID display cache refresh (TTL + on-view); `rtbf(...)`-marker handling (drop associations).

**E.4 — Split the cache + backups.**
- `003_cache_split.sql` + code: create `cache.db`, move `cdragon_meta` there, `ATTACH` per C.1; weekly `VACUUM INTO` backup + "Back up now / Restore" in settings; startup `quick_check`.
- Tests: cache.db deletion → app rebuilds it; backup file passes `quick_check`.

**E.5 — Group privacy hardening.**
- `member_id` = HKDF/HMAC per D.2; bundle writer stops emitting PUUIDs/Riot IDs; reader accepts v1 (legacy) and v2 (`member_id`) during one transition window.
- `004_group_columns.sql`: `groups(id, name, secret_version, created_at)`, `group_members(group_id, member_id, display_label)`; `matches.group_id` backfill.
- Tests: HMAC verification fails on tampered bundle; wrong `secret_version` rejected; import of a bundle containing a raw PUUID field is refused.

**E.6 (optional, later) — DuckDB analytics adapter.**
- `hexglass/analytics` interface with SQLite implementation today; DuckDB implementation (`ATTACH ... TYPE SQLITE` read-only, or Parquet export) behind the same interface, gated by config. `make check` keeps running the SQLite path; DuckDB gets its own opt-in test tier.

**Test discipline throughout:** every migration ships with (1) an upgrade test from the previous fixture version, (2) a `user_version` assertion, (3) API-level scope-leak regression tests, and (4) an end-to-end test creating a *second* profile to prove isolation.

---

## Codebase gaps this research confirms (verified in our code)

1. `Context.local_puuid = "local_player"` hardcoded (`server/src/hexglass_server.gleam:21`); seed data uses it too.
2. `/api/player` queries `WHERE source_scope = 'local_personal'` with **no PUUID filter** (`player_profile_sql.gleam:33-38`) — any lookup returns the same local rows.
3. `bookmarks` has no owner column; single implicit user.
4. Client `hexglass_profile_id` localStorage pref doubles as "last looked-up Riot ID" and de-facto identity — the exact conflation to remove.
5. Study-group state is seed/demo data; bundles today would carry PUUIDs/Riot IDs; verify endpoint takes the secret in the body (security candidate C-1).
6. Single idempotent migration block (`migrate.gleam`) — cannot ALTER existing DBs; needs the `user_version` ladder.

## Sources (primary ones consulted)

- **Riot:** developer.riotgames.com/docs/tft (Developer API Policy, RSO); riotgames.com/en/DevRel/summoner-names-to-riot-id; riotgames.com/en/DevRel/gdpr-right-to-be-forgotten-compliance; developer.riotgames.com/docs/portal (key tiers/24h expiry); support.riotgames.com anonymizing/streamer-mode pages.
- **Verification workarounds:** hextechdocs.dev (third-party-code obsolescence; LCU lockfile); help.challengermode.com (icon verification); tftsense.gg/docs + pricing (BYO dev key, machine-locked trial).
- **Products:** help.op.gg (search history/favorites articles); metatft.com/tos, /privacy, /patreon, /accounts; lolchess.gg + en.namu.wiki; mobalytics.gg/gpi; account.tracker.gg; tactics.tools/patreon + /explorer.
- **Local-first:** inkandswitch.com/essay/local-first (seven ideals); obsidian.md/help (data storage); cr-sqlite (github.com/vlcn-io/cr-sqlite); CRDT/LWW comparisons.
- **SQLite/DuckDB:** sqlite.org/wal.html, /lang_attach.html, /howtocorrupt.html, /fts5.html; WAL tuning (productionhardening.org); embedded-schema-migration guides; VACUUM INTO (backupdata.io, sqlite.repair); github.com/duckdb/sqlite_scanner; DuckDB vs SQLite comparisons.
- **Sync/privacy:** docs.syncthing.net/users/security.html; ico.org.uk pseudonymisation guidance; salted-hash pseudonymization surveys; PPRL primer; Gleam ecosystem: github.com/lpil/sqlight, github.com/aosasona/migrant, github.com/mmzeeman/educkdb, github.com/r-bar/duckling.
