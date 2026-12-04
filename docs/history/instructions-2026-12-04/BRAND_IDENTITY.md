# Hexglass Brand Identity & Visual Language Spec

## 1. Brand Positioning
- **Name:** Hexglass
- **Tagline:** *Precision TFT telemetry, zero bloat.*
- **Archetype:** Tactical Telemetry HUD — Bloomberg Terminal x Linear x DPM.LOL clarity, tuned specifically for Teamfight Tactics.
- **Core Differentiators:**
  1. **Zero-Overwolf, Native Speed:** Lightweight Gleam + Tauri v2 desktop overlay and web explorer with zero ad clutter.
  2. **Riot-Compliant by Construction:** Pure official APIs + opt-in user-triggered pixel OCR; never reads game memory.
  3. **Honest Statistics:** Always shows Bayesian-shrunk placement alongside raw placement and dims low-sample rows (`n < 50`).
  4. **Built for Competitive Study Groups:** Private playbooks, pooled augment ledgers, and collaborative match review.

## 2. Voice & Copy Discipline
- **Direct, analytical, and calm.** Let numbers, deltas, and clear tags carry the hierarchy.
- **Never use** marketing hype, exclamation marks in UI labels, or decorative filler paragraphs.
- **Micro-copy rules:**
  - Navigation tabs & status pills: ALL-CAPS mono (`COMPS`, `EXPLORER`, `LEADERBOARD`, `PROFILE`, `GROUP`, `HUD`).
  - Comp names & tips: Title Case for names (`Jazz Smeech Fast 9`), concise imperative sentences for tips (`Hold Jazz units on bench; push 9 on 5-1`).
  - Statistical deltas: Always signed (`-0.42`, `+0.18`) with two decimal places.

## 3. Wordmark & Mark Lockup
- **Primary Wordmark:** `HEXGLASS` in `JetBrains Mono` 700, uppercase, `0.10em` tracking, paired with a sharp `//` view separator (`HEXGLASS // COMPS`).
- **Geometric Mark:** Crisp hexagonal prism reticle (`1px` brass stroke `#c8a253` on obsidian `#0a0c10`), zero glow or drop-shadow halos.

## 4. DPM.LOL-Inspired Visual Hierarchy (Zero-Slop Adaptation)
Hexglass adapts the cleanest visual patterns from DPM.LOL while staying 100% compliant with our flat-surface, zero-gradient contract:
1. **Elevated Surface Ladder (No Gradients):**
   - Level 0 Canvas: `--bg-canvas` (`#0a0c10`)
   - Level 1 Panel / Card: `--bg-panel` (`#11151c`)
   - Level 2 Elevated Hover / Drawer / Omnibox: `--bg-elevated` (`#171d27`)
   - Inset Input / Well: `--bg-inset` (`#0d1016`)
   - Translucent Overlay HUD: `--bg-hud` (`rgba(10, 12, 16, 0.84)`)
2. **Crisp Cropped Champion Portraits:**
   - Tight square crops (`34px` in Comps/Leaderboard, `22px` in Explorer rows, `2px` radius).
   - `1.5px` cost-coded outer hairline (`--cost-1`..`--cost-5`, plus `--cost-7` Prismatic Tour platinum + subtle inner inset ring).
   - Clean `1px` inner bevel (`--portrait-bevel`) so icons pop crisply against dark graphite rows without neon glow.
   - `2*` / `3*` star pills anchored top-center; up to 3 stacked `16px` BiS item icons directly beneath carries.
3. **High-Contrast Tier Badges (`S+ / S / A / B / C`):**
   - `S+`: `--tier-s-plus` (`#f5d061` bright brass) with `--accent-brass-dim` fill & `1px` border.
   - `S`: `--tier-s` (`#c8a253` muted Hextech brass) with `--accent-brass-dim` fill.
   - `A`: `--tier-a` (`#2dd4bf` teal).
   - `B`: `--tier-b` (`#94a3b8` cool slate).
   - `C`: `--tier-c` (`#64748b` muted steel).
4. **Global Omnibox (`Ctrl+K` / `Cmd+K`):**
   - Always reachable from the top bar; searches comps, units, items, traits, augments, and connected Riot IDs in one keyboard-first modal.
5. **Scannable News & Patch Feed:**
   - Compact right-rail or top-strip feed (DPM.LOL Recent News style): date pill + single-line title + category tag (`PATCH`, `HOTFIX`, `SET 19`, `ESPORTS`).

## 5. Locked Guardrails (Enforced Mechanically)
- Zero `linear-gradient` or `radial-gradient` in CSS or Lustre views.
- Zero inline `attribute.style(...)` in `client/src/views/` or `client/src/hexglass_client.gleam`.
- Maximum border radius `4px` (`--radius-sm`); `2px` (`--radius-xs`) for dense badges, pills, and portraits.
- All numeric telemetry rendered in `.num` (`tabular-nums`).
