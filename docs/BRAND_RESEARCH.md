# Hexglass Brand Personality, Mascot & Visual System Research (Phase 12)

## 1. Brand Personality Foundation: Competence + Sophistication
Grounded in Jennifer Aaker's Brand Personality framework (*Competence* = reliable, intelligent, analytical, precise; *Sophistication* = refined, crafted, restrained, high-taste), Hexglass occupies the **Swiss Precision Instrument + Quiet Editorial Craft** lane — the antithesis of ad-heavy, neon-slop gaming overlays.

- **Competence cues**: Tabular monospace numerals (`.num`), Bayesian-shrunk honesty (`n < 50` dimming), zero clutter, crisp 1px hairlines, instant keyboard ergonomics (`⌘K`, `Alt+E`, `Alt+A`).
- **Sophistication cues**: Deep obsidian-slate surfaces, warm champagne brass accents (instead of cliché gamer neon green/cyan), faceted geometric framing (inspired by optical lenses and watchmaking bezels), and restrained motion/character.

## 2. Mascot Research (Our Answer to DPM.LOL's Alien)
DPM.LOL's floating green alien gives a data-heavy dashboard immediate memorability and warmth without sacrificing scannability. For Hexglass, a mascot must reinforce **Competence + Sophistication** (clever, observant, tactile — never loud or cartoonish).

### Candidate A: **Lumen — The Prism Owl** *(Recommended)*
- **Concept**: A minimalist geometric owl crafted from obsidian slate and a single champagne-brass hexagonal monocle/aperture eye.
- **Why it fits**: Owls universally signal nocturnal focus, analytical foresight, and quiet mastery (*Competence*); the faceted crystal lens ties directly to the name **Hexglass** (*Sophistication*).
- **Micro-surfaces**: Peeking calmly beside the `⌘K` Omnibox search bar, perched on empty-state cards, wearing a tiny brass crown on a 1st-place win streak in `PROFILE`, and sleeping in `[LOCKED]` click-through HUD mode.

### Candidate B: **Vexel — The Optical Automaton**
- **Concept**: A floating brass-and-glass hexagonal lens sprite with two expressive aperture shutters for eyes.
- **Why it fits**: Pure geometric silhouette that scales cleanly down to a `16px` macOS menu-bar/favicon mark; feels like a precision TFT tactical instrument.

### Candidate C: **Kite — The Faceted Glass Fox**
- **Concept**: Origami-faceted slate fox with a warm brass ear tip and optical glint.
- **Why it fits**: Communicates agility, flex play, and clever pivoting — slightly sportier energy than Lumen.

## 3. Custom Geometric Iconography System
Rather than mixing generic rounded icon packs, Hexglass icons follow one strict optical specification:
- **Grid**: `24×24` viewBox, `1.5px` stroke weight, `miter` / `45°` hex-chamfered joins (matching our `<= 4px` border radius and hexagonal TFT board geometry).
- **Tier Crests**: Custom faceted shield SVGs (`S+ / S / A / B / C`) with outer stroke + inner optical bevel (implemented in `client/src/ui/icons.gleam`).
- **Signature Glyph Set (T-036)**: Custom SVGs for Comps (Hex Grid), Off-Meta (Refracted Prism), Collab (Linked Hexes), Ladder (Faceted Crown), Profile (Lens Aperture), Study Hall (Sealed Ledger), Explorer (Crosshair Filter), and Click-Through Lock (Padlock).

## 4. Color Scheme Exploration (Zero-Gradient, High-Contrast)
| Direction | Canvas / Panel | Primary Accent | Positive Delta | Mood |
| :--- | :--- | :--- | :--- | :--- |
| **A. Obsidian & Champagne Brass *(Recommended)*** | `#090B10` / `#111621` | Champagne Brass `#D4AF5A` | Optical Teal `#2DD4BF` | Horology / Bloomberg-meets-TFT craft |
| **B. Nocturne Ink & Prism Violet** | `#0A0A12` / `#131322` | Silver-Gold `#E5C878` + Amethyst `#A78BFA` | Mint `#34D399` | Set 19 Prismatic Tour nightlife |
| **C. Architectural Graphite & Verdigris** | `#0D0F12` / `#161A20` | Alabaster `#F1F5F9` + Verdigris `#2DD4BF` | Sage `#4ADE80` | Ultra-calm Swiss editorial |

All palettes enforce **>= 7:1 WCAG AAA contrast** for primary tabular numerals and **zero CSS gradients** per our un-slop invariant.
