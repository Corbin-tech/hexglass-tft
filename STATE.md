# Hexglass State Ledger

Updated: 2026-12-04 · Active milestone: **Phase 17 — Screenshot Audit Remediation & Competitive Wedge** (`docs/ROADMAP.md`; audit: `docs/AUDIT_SITEWIDE_2026-12-03.md`)
History: `docs/history/` (`STATE_ARCHIVE.md`, `ROADMAP_ARCHIVE.md`, old audits in `audits/`). Do not read it unless you need history.

## Rules for this file
- Keep it short. Each finished task adds **≤ 3 lines** under "Recent". When Recent has more than 8 entries, move the oldest to `docs/history/STATE_ARCHIVE.md`.
- The queue below is the execution order. Read only the task's block in `docs/ROADMAP.md` (`grep -n "#### T-1NN" docs/ROADMAP.md`).
- Do not record running dev servers here: they do not outlive a session.

## Queue (execution order)
1. M9 mobile P0s: T-141 (explorer ≤980px collapse) → T-142 (comps + off-meta cards ≤700px) → T-143 (narrow-width polish).
2. M10: T-145 (error/retry parity), T-146 (terminology/regions), T-147 (nav completeness), T-148 (honesty polish).
3. M11 share/deep links: T-149 (explorer URL sync) → T-150 (comps deep links) → T-151 (collab codes).
4. M12: T-152 (match recap), T-153 (trust page), T-154 (DU/Hyper Roll real data).
5. Backlog T-130..T-138 (identity flows, SQLite hardening, statistics engine). Not started.

## Blocked (needs the user)
- **T-144** (hotkeys): on hold by the user's request (2026-12-04). Do not start it.

## Environment facts
- Desktop: `HEXGLASS_LOCKFILE` overrides the League lockfile path (default Windows/macOS install).
- Riot key: `HEXGLASS_RIOT_KEY` in `.env` (works; never print it). Apex ladders were empty at set launch. The crawler cascades down to division tiers.
- Live IDs use the `DA_` scheme. `shared/src/hexglass/riot_ids.gleam` maps them at decode time. Authoritative names: Riot Data Dragon 16.23.1 (`tft-*.json`). CommunityDragon has no Set 19 yet.
- Live `game_version` has no numbers (`"TFT Unreal Version ?.?.?.?"`), so the patch comes from `domain.set19_active_patch`. Units carry no `position`.
- The local dev DB `server/hexglass.db` holds demo seed rows plus live `public_riot` rows (209 matches on 2026-12-03). It is git-ignored.

## Recent
- **Explorer Holders** (DONE 2026-12-04, PR #14): `holders` pivot (HUD key 5) counts each champion holding a single board-wide item filter once per board; drill-down binds the item to the unit.
- **HUD Explorer drawer** (DONE 2026-12-04, PR #8): Alt/Option+E focuses carry search, 1–5 switch pivots outside text fields; Backspace undoes HUD refinements.
- **T-151** (DONE 2026-12-04): collab boards share as #/collab?code=HC1|… links with COPY SHARE LINK.
- **T-150** (DONE 2026-12-04): comp deep links (#/comps?comp=…&scope=…) and COPY LINK on the comp detail.
- **T-149** (DONE 2026-12-04): Explorer views are URLs (HG2 code in #/explorer?code=…), with COPY CODE/LINK.
- **T-148** (DONE 2026-12-04): DEMO badge on the seeded study roster; Lumen loading on news and augments; artifact image regression test.
- **T-147** (DONE 2026-12-04): topbar MORE menu for the 5 secondary routes; footer adds Home and Augments.
- **T-146** (DONE 2026-12-04): one axis count, one manual name, one region list (NA1/EUW1/KR/OC1).
- **Gate at last update**: `make check` PASS after merging main into PR #9 (shared 37+37, server 147, client 164).
