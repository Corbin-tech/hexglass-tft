# Hexglass Live API Setup (Riot Games API & CommunityDragon)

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

## 3. Verification
Run the full local suite:

```bash
make check
```
