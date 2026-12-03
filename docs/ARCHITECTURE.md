# Hexglass Architecture Baseline

## 1. Module Dependency DAG

```text
                ┌───────────────────────────┐
                │   shared/ (BEAM + JS)     │
                │ domain · stats · dsl ·    │
                │ json codecs               │
                └─────────────┬─────────────┘
              ┌───────────────┴───────────────┐
              ▼                               ▼
┌───────────────────────────┐   ┌───────────────────────────┐
│   server/ (BEAM / Wisp)   │   │  client/ (JS / Lustre v5) │
│ SQLite WAL · CTE Explorer │◄──┤ Explorer · HUD · Logger   │
│ CDragon · Riot Reconciler │HTTP│ tokens.css · primitives  │
└─────────────▲─────────────┘   └─────────────▲─────────────┘
              │ LCU match-end event           │ Tauri IPC / Shortcuts
              └───────────────┬───────────────┘
                ┌─────────────┴─────────────┐
                │  desktop/ (Tauri v2 Rust) │
                │ Frameless · Click-Through │
                │ Alt+T / Alt+X / Alt+A     │
                └───────────────────────────┘
```

## 2. Core Data Flows

### A. Explorer Query Pipeline (Sub-50ms Local Target)
1. User enters DSL tokens (`+ahri:2+ !item:bt trait:arcanist:4 aug:2-1:pandoras item:shojin@ahri`) or clicks filter pills in `client/src/views/explorer.gleam`.
2. `shared/src/hexglass/query_parser.gleam` parses into `List(ExplorerFilter)` inside `ExplorerQuery`.
3. `client/src/api/client.gleam` sends JSON-encoded `ExplorerQuery` to `POST /api/explorer`.
4. `server/src/db/explorer_sql.gleam` compiles the full AST (including `patch`, `rank_floor`, `scope`, unit star/item bounds, required/excluded holder items, and `sort_by`) into a single parameterized CTE SQL query (`filtered -> baseline -> pivot_join`).
5. `shared/src/hexglass/stats.gleam` computes Empirical Bayes shrinkage (`bayesian_shrunk_place`) and `rate_pct` so low-sample personal augment rows remain honest.

### B. Policy-Safe Augment Placement Telemetry (Zero Memory Access)
1. **In-Game Capture**: At 2-1, 3-2, 4-2, player hits `Alt+A` (keyboard fuzzy picker) or triggers opt-in screen-region OCR on their own pixels. Client posts `StagedAugmentPick` (`picked_augment_id` + `offered_augment_ids`) to `POST /api/augments/stage`, persisted in `staged_augment_picks`.
2. **Match End Detection**: `desktop/src-tauri/src/lcu_watcher.rs` watches only the official local Riot LCU lockfile/state for transition to end-of-game (no memory reads).
3. **Post-Game Reconciliation**: `server/src/ingest/riot_match.gleam` fetches official Riot Match-v1 payload (placement, units, items, traits, patch) and `augment_store.gleam` joins staged augment rows by `(puuid, match_end_window)` into `match_augments`.
4. **Display Separation**:
   - **Live Overlay HUD (`hud_strip.gleam`)**: Static reference only (pinned comps, item cheat-sheet, passive logger). No live win-rate prescriptions or lobby scouting.
   - **Post-Game Explorer (`explorer.gleam`)**: Full Augment Placement Explorer (`LocalPersonal` and opt-in `GroupSynced` scopes).

## 3. Interface Contracts (source of truth: `server/src/web/router.gleam`)
All routes sit behind the origin guard (loopback by default, `HEXGLASS_TRUSTED_ORIGINS` for deploys).
- Health/status: `GET /api/health`, `GET /api/status`
- Sync: `POST /api/sync/cdragon`, `POST /api/sync/live?region=&players=&matches=&tier=` (202 + job_id, 409 while running), `GET /api/sync/status`
- Explorer: `POST /api/explorer?mode=` (`ExplorerQuery` → `ExplorerResponse`)
- Comps: `GET /api/comps`, `GET /api/comps/guide?comp_id=`, `GET /api/comps/positioning?comp_id=&patch=`, `GET /api/comps/conditional?scope=&kind=`
- Augments: `GET /api/augments/tiers?scope=&patch=&stage=`, `POST /api/augments/stage` (`StagedAugmentPick`)
- Players: `GET /api/leaderboard?region=`, `GET /api/player?riot_id=&region=`
- Content: `GET /api/news`, `GET /api/metadata`
- Bookmarks: `GET|POST /api/bookmarks`, `DELETE /api/bookmarks/:id`
- Ledger: `POST /api/reconcile` (custom flat match JSON), `POST /api/reconcile/latest` (fetches the local player's newest official match), `POST /api/group/verify-sync`
- Local identity: `GET|POST /api/profile/local` (`{riot_id, region}`)
- Tauri events → Lustre JS: `overlay:toggle_hud`, `overlay:click_through`, `overlay:open_augment_logger`
