# AGENTS.md — Hexglass

Local-first Teamfight Tactics companion app (Gleam: `shared/`, `server/`, `client/`; Tauri v2 `desktop/` overlay).
Full gate: `make check`. Format: `make fmt`.
Never read or hook game process memory; never build live opponent scouting or real-time in-game prescriptions. `shared/` has zero sibling dependencies; `server/` and `client/` depend only on `shared/`.
