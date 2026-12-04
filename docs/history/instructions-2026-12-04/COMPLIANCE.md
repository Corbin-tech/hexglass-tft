# Hexglass — Riot Developer Policy & Privacy Compliance

Hexglass is designed to comply strictly with Riot Games' TFT Developer Policies and Player Data Guidelines across both the web explorer and the native Tauri v2 desktop overlay.

## 1. Zero Memory Reads or Client Injection
- `desktop/src-tauri/src/` contains **zero** memory-reading APIs (`ReadProcessMemory`, `mach_vm_read`, `process_vm_readv`), DLL injection, or `unsafe` blocks.
- Enforced automatically on every build via `scripts/check_invariants.sh` (`[1/6] Checking Riot compliance`).

## 2. Public Augment Statistics Restriction
- Per Riot's Set 13+ policy removing augment telemetry from public Match-v1 endpoints, Hexglass never scrapes, reconstructs, or displays public augment win rates.
- The `public_riot` scope in SQLite contains **zero** rows in `match_augments`.
- Augment tracking is limited strictly to the player's own local ledger (`local_personal`) or an explicit opt-in study group (`group_synced`).

## 3. Opt-In Pure-Pixel OCR Only
- Live screen capture for Collab champion detection (`Alt+Shift+C`) and Augment logging (`Alt+A`) defaults to **OFF** (`ocr_opt_in: False`).
- When enabled by the user, it operates solely on user-initiated pixel captures without interacting with game memory or game inputs.

## 4. Decision Diversity (No Single-Command Prescriptions)
- Recommended Comp Positioning always presents multiple viable layouts (`STANDARD` and `CORNER`) rather than a single rigid command.
- Post-game Game Review (`shared/src/hexglass/game_review.gleam`) surfaces **2–3 viable pivot lines** aligned with the player's slammed items rather than dictating one forced comp.

## 5. Local-First Privacy & Security
- All personal match ledgers and bookmarks are stored locally in SQLite on `127.0.0.1:4180` with loopback `Host`/`Origin` enforcement (`local_origin_allowed`).
- Riot API keys (`HEXGLASS_RIOT_KEY`) are read only from server environment variables and are never serialized to client storage or responses.

## In-game augment selection (T-106, decided 2026-12-03)
While the player chooses an augment, the overlay is a **logger only**: it shows the offered augments' names and rarity and a LOG PICK button. It shows no tier crest, no editorial note and no personal or group stats, so it never makes a real-time "pick this now" recommendation (AGENTS.md Hard Invariant #1). Curated tiers and ledger stats are shown only after the game, on the AUGMENTS page.

## Public trust page (T-153, 2026-12-04)
`#/trust` (`client/src/views/trust.gleam`) states this posture to users: no memory reads, data sources, post-game only, augment stats from the local ledger or an opt-in group only, and local-only storage. It summarizes (does not quote) Riot's developer policies and points to developer.riotgames.com. It also explains the stats method (EB shrinkage, LOW below n=50, the B-tier cap below n=20, RULE vs HEURISTIC recap leaks) and shows a dated feature matrix taken from `docs/research/COMPETITOR_LANDSCAPE.md` (research date 2026-12-02). Update the matrix and its date together.
