# Hexglass brand research

This is design rationale, not a roadmap or policy document. [AGENTS.md](../AGENTS.md) defines the product boundaries. The dated Set 19 competitive landscape snapshot (`docs/research/COMPETITOR_LANDSCAPE.md`) now lives in git history; the trust page's comparison table carries its 2026-12-02 date.

## What Hexglass can own

Players in the landscape research used different tools for different jobs: tactics.tools for deep comparisons, MetaTFT for a quick scan, TFT Academy for the reasoning behind builds, and lolchess for history. The same research records distrust of unexplained rankings and frustration with clutter. The opportunity is a coherent study loop: scan for a pattern, check the sample behind it, and use match review to put it in context. Local-first workflow and explicit limits matter more than claiming to have every feature competitors offer.

| Reference | What fits Hexglass | What we leave behind |
| --- | --- | --- |
| tactics.tools, MetaTFT, TFT Academy | Quick comparisons, scannable stats, and explanations where a player needs them | Unexplained rankings or card layouts that hide the sample |
| DPM.LOL | Compact portraits, grouped hierarchy, and a recognizable companion in a dense interface | Its mascot, colors, and decorative treatments |
| Bloomberg Terminal and Linear | Aligned numbers, flat layers, readable density, and direct controls | Terminal jargon and enterprise styling for its own sake |
| TFTSense | An easy-to-find explanation of what the app does and doesn't do | Copying its visual identity or assuming its game features belong here |

## Why this visual language

Earlier research used Aaker's **competence** and **sophistication** dimensions as a starting point. In Hexglass those become reliability and restraint: aligned numerals for fast comparisons, visible sample sizes, quiet surfaces, and one clear accent. Lumen's watchful owl silhouette and lens connect the name to the idea of examining a result. The alternate lens automaton fit the geometry but added less warmth; the faceted fox suggested speed more than observation.

Default Obsidian/Brass gives the product a recognizable warm accent without washing out the data. Nocturne/Violet and Graphite/Verdigris vary the mood without changing the hierarchy or the meaning of a cost, tier, or delta. The app's own geometric glyphs fit its TFT vocabulary without another icon dependency.

Uizze's public screen/flow examples and ThinkUI's component, type, and icon examples did not offer a better fit than Hexglass's existing glyphs, local font stacks, and dense keyboard-first layouts; no assets or services were added.

## Resolutions from the previous specs

- Live tokens win over historical swatches: champagne brass is `#d4af5a`, C-tier is `#74879e`, and Violet is a supported flat palette. The accent is not limited to tabs and S-tier; it also supports primary actions, focus, and the mark.
- Keep the shipped Lumen mark, theme-aware lens, and contextual uses rather than imposing a four-surface limit or requiring a fixed brass lens.
- Keep the explicit `LOW` badge rather than dimming low-sample rows. Explain adjusted numbers without requiring the player to know the math. The Home hero is an intentional exception to the working views' denser presentation.
- Separate what works today from the motion, request-state, and keyboard changes in the milestones. Use the current product boundaries rather than historical competitor recommendations about disabling every in-game surface or adding scouting.
