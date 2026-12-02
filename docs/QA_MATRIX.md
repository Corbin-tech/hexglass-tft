# Hexglass End-to-End QA Matrix (T-032)

Run automated checks first:
```bash
make check
cargo test --manifest-path desktop/src-tauri/Cargo.toml
bash scripts/smoke_test.sh http://localhost:4180
```

## 1. Backend & Data Integrity
| Check | Method | Expected Result |
| :--- | :--- | :--- |
| Set 19 Seed Auto-Upgrade | Delete `server/hexglass.db*`, run `make dev-server` | Boots cleanly on Patch `19.1` with zero Set 18 rows |
| Live Riot & CDragon Status | `GET /api/status` | Returns `active_patch: "19.1"`, `riot_api_configured`, `cdragon_cached` |
| CDragon ETag Sync | `POST /api/sync/cdragon` | Returns `synced` or `not_modified` without crashing offline |
| Explorer SQL Filtering | `POST /api/explorer` | Accurate baseline + delta + Bayesian shrunk placement |
| Signed NDJSON Verification | `POST /api/group/verify-sync` | `200` for valid HMAC-SHA256, `403` for tampered/unsigned payloads |

## 2. Web & Explorer Views
| View | Verification Steps | Expected Result |
| :--- | :--- | :--- |
| **COMPS** | Click a comp card -> `GUIDE` -> `EXPLORE` | Opens Comp Detail (opener, item priority, tips, 7g unlock notes) & jumps to Explorer |
| **OFF-META** | Filter `ARTIFACT / SPAT / HERO / TRAIT` | Shows high-delta conditional lines; `EXPLORE` pre-loads trigger filter |
| **COLLAB** | Search `Yuumi`, filter `4g`, select 3 Collab units, tap `+5` x4 | All 90 Set 19 1g–5g units searchable; Ezreal=2g, Yuumi=4g; Sona hits `20/20` |
| **LADDER** | Switch `ALL / NA / EUW / KR` + click News link | Filters Challenger ladder & displays Patch `19.1` news feed |
| **PROFILE** | Enter `GameName#TAG`, switch region, click `CONNECT` | Renders 5-axis Player Review, SVG LP Climb Graph, Most-Played Units/Traits & Match History |
| **STUDY** | Publish playbook, add stage note `5-1`, click `OPEN GROUP LEDGER` | Appends playbook & stage note, shows `SIGNED NDJSON VERIFIED`, jumps to `GroupSynced` Explorer |
| **OMNIBOX** | Press `⌘K` (macOS) / `Ctrl+K` (Windows) -> type `Ahri` -> `Esc` | Opens globally from any tab, jumps to comp/unit, closes on `Esc` |

## 3. Desktop Overlay, Hotkeys & Riot TOS Compliance
| Check | Platform | Expected Result |
| :--- | :--- | :--- |
| HUD Sizing | macOS & Windows | `HUD` mode shows compact `340px` header (no nav tab overflow), widens to `460px` with Explorer drawer |
| Opacity Presets | macOS & Windows | `100% / 85% / 70%` pills adjust HUD opacity cleanly |
| `Alt/Option+T` | macOS & Windows | Toggles overlay visibility across Spaces (`visibleOnAllWorkspaces`) |
| `Alt/Option+X` | macOS & Windows | Toggles click-through lock (`[LOCKED]` / `[INTERACTIVE]`) |
| `Alt/Option+A` | macOS & Windows | Unlocks click-through & opens 1.5s keyboard Augment Logger |
| `Alt/Option+E` | macOS & Windows | Toggles In-Overlay Data Explorer Drawer (`Esc` closes) |
| Opt-In Pixel OCR | macOS & Windows | Defaults to `OCR: OFF`; `Alt/Option+Shift+A/C` only runs when user opts in |
| Riot TOS Invariant | CI (`check_invariants.sh`) | Zero process-memory or hook APIs in `desktop/`; zero global scraped augment stats |
