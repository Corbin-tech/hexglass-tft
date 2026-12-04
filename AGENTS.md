# AGENTS.md — Hexglass Control Plane

## Stack
- Shared/Backend/Frontend: Gleam (multi-target: BEAM + JS), Lustre v5, Wisp/Mist, SQLite (`sqlight`)
- Desktop Overlay: Tauri v2 (Rust) — transparent, click-through, zero memory reads

## Commands (run from repo root)
- Full gate:        `make check` (runs `scripts/check_invariants.sh` + all package tests)
- Format all:       `make fmt`
- Format check:     `make fmt-check`
- Shared tests:     `(cd shared && gleam test --target erlang && gleam test --target javascript)`
- Server tests:     `(cd server && gleam test)`
- Client sim tests: `(cd client && gleam test)`
- Desktop check:    `cargo check --manifest-path desktop/src-tauri/Cargo.toml`

## Progressive Disclosure Map (read ONLY what your task touches)
- Current progress & task queue:      `STATE.md` (short; read first)
- One task's spec & file ownership:   `docs/ROADMAP.md` — read ONLY that task's block (`grep -n "#### T-1NN" docs/ROADMAP.md`)
- Current audit findings (B-xx/C-xx): `docs/AUDIT_SITEWIDE_2026-12-03.md` — read only the finding your task names
- History (skip unless needed):       `docs/history/` (old roadmaps, state log, superseded audits)
- System boundaries & data flow:      `docs/ARCHITECTURE.md`
- Visual tokens & anti-slop rules:    `docs/DESIGN_SYSTEM.md`
- Package-local rules:                `<package>/AGENTS.md`

## Hard Invariants (#1–#3 are grep-enforced by `scripts/check_invariants.sh`; #4 is enforced by client sim tests)
1. **Riot Compliance**: NEVER read/hook/inject Riot/League/TFT process memory (`ReadProcessMemory`, `OpenProcess`, `vm_read`, DLL injection). NEVER add live opponent scouting or real-time "pick this now" prescriptions.
2. **Dependency Direction**: `shared/` -> zero sibling deps. `server/` and `client/` depend ONLY on `shared/`. `desktop/` communicates ONLY over local HTTP/Tauri events. Never reverse.
3. **Un-Slop UI**: NEVER write raw hex colors, gradients, purple/neon slop (the `--cost-4` purple and the Nocturne theme tokens in `tokens.css` are allowed, see DESIGN_SYSTEM), inline layout `attribute.style(...)`, or `border-radius` > `4px` inside `client/src/**`. Use `tokens.css`, `surface.css`, and `client/src/ui/primitives.gleam`.
4. **Numeric Discipline**: Every stat cell MUST carry class `num` (`tabular-nums` monospace). Rows with `sample_size < 50` MUST carry `hg-row--low-sample`.

## Agent Execution Loop
1. Read `STATE.md`, take the next task in its Queue, and read only that task's block in `docs/ROADMAP.md`.
2. Respect `Owns Files` and `Non-Goals` strictly. Stop and ask before crossing a package boundary or adding an unlisted dependency.
3. Write failing tests for the task's Acceptance Criteria first, then implement.
4. Run `make check` and the task's `Verification Gate`. All checks must pass verbatim.
5. Mark the task DONE in `docs/ROADMAP.md` (result, changed files, contract deltas go there) and add ≤ 3 lines to `STATE.md` Recent.

## Live Data
- Riot API key: `HEXGLASS_RIOT_KEY` in `.env` (gitignored). Never print or log it. Start the stack with `make dev`.
