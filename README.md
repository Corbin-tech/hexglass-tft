# Hexglass

A free, local-first companion for Teamfight Tactics: comp, item and augment
stats from public match data, plus post-game review of your own matches.

## Features

- **Comps**: meta and off-meta comps ranked by placement, with sample-size
  honesty (shrunk averages, low-sample badges).
- **Augments**: tier list, plus a personal augment logger.
- **Explorer**: slice raw stats with a small query language.
- **Review**: match history, player profiles, the ladder and TFT news.
- **Community**: collab board builder, shared comps and study groups.
- **Desktop overlay** (Tauri): a compact HUD that knows when a game ends.

## Fair-play rules

- Never reads or hooks game memory.
- Post-game only: no live opponent scouting, no real-time pick advice.
- Data comes from Riot's public APIs. Personal data stays on your machine.

Method and sources: the in-app **Trust** page (`#/trust`).

## Layout

| Package    | What it is                                        |
| ---------- | ------------------------------------------------- |
| `shared/`  | Gleam domain types and stats math (no deps)       |
| `server/`  | Gleam API, Riot ingest, SQLite                    |
| `client/`  | Gleam + Lustre web app                            |
| `desktop/` | Tauri v2 overlay                                  |
| `supabase/`| Community database schema ([README](supabase/README.md)) |

## Run locally

Needs Gleam, Erlang/OTP and Node; Rust for the desktop app. Put your Riot API
key in `.env` as `HEXGLASS_RIOT_KEY`.

```sh
make dev        # API on :4180, web app on :1234
make check      # full gate: invariants + all tests
make fmt        # format
```

## Legal

Hexglass isn't endorsed by Riot Games and doesn't reflect the views or
opinions of Riot Games or anyone officially involved in producing or managing
League of Legends. League of Legends and Teamfight Tactics are trademarks or
registered trademarks of Riot Games, Inc.
