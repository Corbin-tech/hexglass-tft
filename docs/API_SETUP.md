# Hexglass Live API Setup (Riot Games API & CommunityDragon)

## 0. Local-First Development Workflow

Hexglass runs local-first: with no configuration at all it binds `127.0.0.1:4180`,
seeds a Set 19 demo database, and only accepts loopback browser origins.
Everything is controlled by environment variables (copy `.env.example` to `.env`):

| Variable | Default | Purpose |
| --- | --- | --- |
| `HEXGLASS_HOST` | `127.0.0.1` | Bind interface. `0.0.0.0` only for LAN/public, together with trusted origins. |
| `HEXGLASS_PORT` | `4180` | API port (the client dev proxy assumes the default). |
| `HEXGLASS_TRUSTED_ORIGINS` | *(empty = local-only)* | Comma-separated browser origins allowed to call the API, e.g. `http://192.168.1.50:1234` or `https://hexglass.gg`. |
| `HEXGLASS_RIOT_KEY` | *(unset = demo mode)* | Riot Developer Portal key; enables `/api/sync/live`. |

One command for the full local stack:

```bash
make dev            # sources .env, starts API (:4180) + dev client (:1234)
make smoke          # 12 end-to-end API checks against the running server
```

**Testing on a LAN device** (phone/tablet against your dev machine):

```bash
HEXGLASS_HOST=0.0.0.0 HEXGLASS_TRUSTED_ORIGINS="http://192.168.1.50:1234" make dev
```

**Deployment mode** (public site): bind `0.0.0.0` and set
`HEXGLASS_TRUSTED_ORIGINS=https://hexglass.gg` — the same binary and origin
guard move from local-only to public with zero code changes. Non-browser
callers (curl, the desktop overlay) never send `Origin` and are unaffected.

**Serving the SPA in deployment mode** (pre-launch audit note): the Wisp
server is API-only by design — `GET /api/*` plus `GET /rss.xml`. The client
shell is built separately (`cd client && gleam run -m lustre/dev build`,
output in `client/dist/`). A public deployment therefore fronts the API
with a static host or reverse proxy that serves `client/dist/` (including
`robots.txt` and `/img/icon.png`, which the build copies from
`client/assets/`) and proxies `/api/*` plus `/rss.xml` to this server. The
feed and news links are the only deploy-mode surfaces; hash routes
(`#/…`) need no server-side routing.

## 1. Riot Games API Configuration
Hexglass uses official Riot Games endpoints only:
- **Account-v1** (`americas` / `europe` / `asia` / `sea`): resolves `GameName#TAG` to `puuid`.
- **TFT-Match-v1** (regional): fetches recent match IDs and post-game match payloads for reconciliation and match history.
- **TFT-League-v1** (platform `na1`, `euw1`, `kr`, etc.): fetches Challenger/GM leaderboards and player rank/LP entries.

Export your Riot Developer Portal key into `HEXGLASS_RIOT_KEY` before starting the backend (never commit it to git):

```bash
export HEXGLASS_RIOT_KEY="<your-riot-developer-key>"
make dev-server
```

When `HEXGLASS_RIOT_KEY` is unset, Hexglass runs in offline demo mode using your local SQLite database and Set 19 demo seed without crashing.

## 2. Live CommunityDragon Set 19 Catalog Sync
Hexglass pulls static Set 19 champion, trait, item, and augment metadata from CommunityDragon with ETag conditional caching (`If-None-Match` -> `304 Not Modified`):

```bash
curl -s http://localhost:4180/api/status
curl -s -X POST http://localhost:4180/api/sync/cdragon
```

`GET /api/status` reports `riot_api_configured` and `cdragon_cached` — use it to
confirm which mode the server is in.

## 3. Verification
Run the full local suite:

```bash
make check
```

## Packaged desktop overlay (T-103)
The packaged overlay loads from `tauri://localhost` (macOS/Linux) or `http://tauri.localhost` (Windows). The client detects these origins and calls the API at `http://127.0.0.1:4180`. The server answers CORS and preflight only for origins that pass the origin guard.
**Required launch step (the sidecar bundle is deferred):** start the API before opening the overlay: `cd server && gleam run` (or `make dev-server`). A packaged overlay without a running server shows "API OFFLINE".
