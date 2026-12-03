# Hexglass Design System ("Tactical Telemetry HUD" — Zero-Slop Spec)

## Visual North Star
Bloomberg Terminal x Linear x muted Hextech HUD. High information density, razor hairlines, instant scannability at peripheral vision.

## Locked Rules (Enforced by `scripts/check_invariants.sh`)
1. **Surface Palette**: Obsidian canvas (`--bg-canvas: #0a0c10`), graphite panels (`--bg-panel: #11151c`), inset inputs (`--bg-inset: #0d1016`), translucent HUD (`--bg-hud: rgba(10,12,16,0.84)`).
2. **Single Accent Discipline**: Muted Hextech brass (`--accent-brass: #c8a253`) is reserved ONLY for keyboard focus rings, active pivot tabs, and S-tier markers.
3. **Banned Slop**:
   - NO purple/indigo/cyan-pink gradients (`linear-gradient`, `radial-gradient`).
   - NO glowing neon `box-shadow` halos.
   - NO `border-radius` larger than `4px` (`--radius-sm`).
   - NO inline `attribute.style(...)` inside Lustre view files.
   - NO decorative hero cards, marketing copy, or unrequested empty-state illustrations.
4. **Typography & Tabular Math**:
   - UI labels: `Inter`, `12px`, `line-height: 1.4`.
   - Every number, delta, percentage, sample count, and DSL token: `JetBrains Mono` / `IBM Plex Mono` with `font-variant-numeric: tabular-nums` via class `.num`.
5. **Delta Semantics (TFT Convention: Lower Placement = Better)**:
   - `<= -0.35` -> `--delta-strong-gain` (`#2dd4bf`)
   - `<= -0.10` -> `--delta-gain` (`#4ade80`)
   - `-0.10..0.10` -> `--delta-neutral` (`#94a3b8`)
   - `>= +0.10` -> `--delta-loss` (`#fb923c`)
   - `>= +0.35` -> `--delta-heavy-loss` (`#f87171`)
6. **Honest Sample Sizes**: Any row with `sample_size < 50` carries `.hg-row--low-sample` and renders the crisp `LOW` badge (`.hg-low-n-badge`) beside `n` at full contrast — never whole-row greyscale dimming (T-068 parity) — and displays Bayesian-shrunk placement alongside raw placement.
7. **Keyboard-First Interaction**:
   - `/` focuses Explorer DSL input.
   - `Enter` applies token(s); `Backspace` on empty input removes last filter pill.
   - `Alt+T` toggles Overlay / Compact HUD; `Alt+X` toggles mouse click-through; `Alt+A` summons the 1.5s Augment Logger.
8. **Cost, Tier & Placement Bar Tokens**:
   - Champion cost hairlines: `--cost-1` (`#6b7280`), `--cost-2` (`#22c55e`), `--cost-3` (`#3b82f6`), `--cost-4` (`#a855f7`), `--cost-5` (`#eab308`), `--cost-7` (`#e2e8f0` Prismatic Tour).
   - Meta comp tiers: `--tier-s-plus` (`#f5d061`), `--tier-s` (`#c8a253`), `--tier-a` (`#2dd4bf`), `--tier-b` (`#94a3b8`), `--tier-c` (`#64748b`).
   - Portrait framing: `1.5px` cost border + `1px` inset `--portrait-bevel` (see `docs/BRAND_IDENTITY.md`).
   - Placement distribution micro-bars (`.hg-pbar`) use 10 quantized 4px segments (`--accent-brass` for Win%, `--delta-strong-gain` for Top-4%, `--border-subtle` for Bot-4%) with zero inline styles.

## Recorded Exceptions (approved decisions; do not flag them in review)
- **HOME landing hero + below-fold marketing** (T-059, T-063): the HOME view is the one place where hero and marketing sections are allowed. Every other view follows rule 3.
- **Violet theme + 4-cost purple**: `--cost-4` purple is the TFT game convention for 4-cost units, and the "Nocturne / Prism Violet" palette is one of the 3 user-selectable themes (T-037). Both use flat tokens only, with no gradients and no glow.

