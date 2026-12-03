# Fundamentals Field Manual — Research & Content Spec
*Authored 2026-12-02 alongside the FUNDAMENTALS view (`client/src/views/fundamentals.gleam`). Set 19 · Prismatic Tour examples throughout.*

## Part 1 — How to explain game concepts well (research summary)

Sources: docs/research/COMPETITOR_LANDSCAPE.md (top UI/UX patterns + player complaints), docs/research/BRAND_EXPANSION.md (voice/tone), docs/BRAND_IDENTITY.md + docs/DESIGN_SYSTEM.md (locked visual contract), plus web research on guide-writing best practice.

1. **Progressive disclosure, one mechanic at a time.** Introduce concepts in dependency order; never use an advanced concept before its prerequisite is established. Our order: econ → tempo/streaks → leveling → archetypes → rolling → augments → max cap → contest/pivot → positioning → items.
2. **What / Why / How per concept.** Every section answers: what it is (one line), why it matters (one line — usually in HP/placement terms), how to apply it (imperative bullets with numbers).
3. **Decision rules, not prescriptions.** Give thresholds and conditions ("roll when HP < ~25", "don't roll on a win streak"), never "always do X". This mirrors Riot's decision-diversity policy already enforced in T-062/T-064 and keeps the page evergreen across patches.
4. **Worked examples from the live set.** Abstract rules stick when anchored to something concrete: K/DA Ahri Fast 8, Jazz Smeech Fast 9, Ezreal Lvl 6 reroll, Collab Sona Lvl 10, EDM Vi vertical.
5. **Numbers over adjectives.** Bloomberg rule: every threshold is a number in tabular mono (`.num`): interest cap 50g, roll floor ~25 HP, odds table L5–L10, pool sizes 10×4-cost / 9×5-cost.
6. **Scannable structure = the brand.** Dense but flat: mono-caps section labels, numbered sections (01–10), hairline-divided cards, tip lists, small tables. High information density, razor hairlines — the "Tactical Telemetry HUD" north star. No marketing hero, no exclamation marks, no gradients, radius ≤ 4px, zero inline styles.
7. **Honesty markers.** Where we state approximate odds/thresholds, label them as approximations ("approx shop odds") — same philosophy as Bayesian-shrunk stats and `n < 50` dimming.
8. **Close the loop.** End by pointing back into the product: PROFILE's 6-axis review (Economy / Items / Flex / Execution / Consistency / Tempo) tells you which principle you personally leak; COMPS shows the archetypes live; EXPLORER lets you verify item/unit claims against your own matches.

## Part 2 — Page IA (implemented in `views/fundamentals.gleam`)

```
FUNDAMENTALS hero (kicker · title · sub · golden-rules strip)
TOC anchor chips (01..10)
01 ECONOMY & INTEREST        — interest breakpoints, spend rules, HP as resource
02 TEMPO, STREAKS & HP       — streak gold, lobby tempo, HP thresholds
03 LEVELING PATTERNS         — standard / fast / slow-roll timings + deviations
04 COMP ARCHETYPES · SET 19  — archetype table + approx shop-odds table
05 ROLLING: WHEN & HOW FAR   — stabilize-not-zero, per-archetype roll depth, streak rules
06 AUGMENTS: ECON VS COMBAT  — 2-1 / 3-2 / 4-2 decision framework
07 MAX CAP & BOARD SHAPE     — per-archetype caps, 5-cost chase odds, tank/damage balance
08 CONTESTED & PIVOTS        — pool sizes, out-tempo, when to pivot
09 POSITIONING & BACKLINE    — scouting cadence, wrap/corner, counter-positioning
10 ITEM ECONOMY              — AD vs AP, shred/anti-heal, slamming, holders, late transfers
Footer CTA chips → COMPS · EXPLORER · PROFILE
```

## Part 3 — Voice rules for this page (from BRAND_IDENTITY.md §2)

- ALL-CAPS mono labels for section headers and chips; Title Case for comp/unit names (`Jazz Smeech Fast 9`).
- Imperative, calm tips. No exclamation marks, no hype words, no emoji (use `·`, `//`, `■`).
- Signed two-decimal numbers where deltas; plain integers for gold/HP/levels, all in `.num`.
- Set 19 anchors: Ahri (4g K/DA), Ezreal (2g Encore), Seraphine (holder), Vi (5g EDM), Smeech/Sona/Baron Nashor/Rakan (7-cost), Jazz, Collab, EDM, K/DA traits; items: Spear of Shojin, Guinsoo's Rageblade, Infinity Edge, Last Whisper, Jeweled Gauntlet, Morellonomicon, Ionic Spark, Warmog's Armor, Titan's Resolve, Gargoyle Stoneplate, Crownguard, Redemption.
