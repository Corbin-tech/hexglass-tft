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

## 3. Interface Contracts (Frozen for v0.1)
- `GET  /api/health` — Res: `{ "status": "ok" }`
- `POST /api/explorer` — Req: `ExplorerQuery` JSON | Res: `ExplorerResponse` JSON
- `GET  /api/metadata` — Res: Current-patch CommunityDragon units, traits, items, augments
- `GET|POST|DELETE /api/bookmarks` — CRUD for `SavedBookmark` (supports `follow_live_patch`)
- `POST /api/augments/stage` — Req: `StagedAugmentPick` JSON | Res: `{ "session_id": String }`
- `POST /api/reconcile` — Triggers Riot Match-v1 fetch & join for open staged sessions
- Tauri Events -> Lustre JS: `overlay:toggle_hud`, `overlay:click_through`, `overlay:open_augment_logger`
