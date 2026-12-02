# server/ Agent Rules
- Target: `erlang` (Wisp + Mist + SQLite WAL via `sqlight`).
- NEVER interpolate user strings into SQL; bind every filter value via `sqlight` parameters.
- Bind HTTP listener to `127.0.0.1:4180` by default.
- Unit tests MUST run offline against in-memory SQLite (`:memory:`) and local JSON fixtures.
- Run: `gleam format --check && gleam test`
