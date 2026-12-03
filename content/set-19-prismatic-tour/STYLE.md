# STYLE.md — Set 19 article voice, format, and templates

Read this before writing your section. Also read `PLAN.md` §5 (honesty rules) once.

## Voice

- Precise, data-forward, zero hype. Ban words: insane, busted, broken, busted-OP,
  "you NEED to", clickbait framings, "_meta-defining_". Say "strong opener",
  "expensive to hit", "requires 2 components", "Riot flagged this for hotfix" instead.
- Hexglass ethos: decision rules over prescriptions. Explain what a mechanic changes
  about the player's decisions; don't command builds.
- Second person for gameplay advice ("you"), neutral for catalog data.
- Mono-caps kickers for section labels, e.g. `SET 19 · MECHANICS`.
- Numbers: plain digits, no units-mania ("2 hexes", "3s", "60,000 damage"). Use
  `1,000`-style thousands separators in prose.

## Document format

- One `## ` heading per entry; `### ` for sub-parts. Start the file with the
  `# ` section title and a 1–2 sentence section intro.
- Tables for scan-able data; prose only when nuance matters.
- Internal links: `[COMPS](#/comps)`, `[EXPLORER](#/explorer)`, `[AUGMENTS](#/augments)`,
  `[OFF-META](#/off-meta)`, `[FUNDAMENTALS](#/fundamentals)` — these are the app's
  route hashes; use them for cross-links, at most 3 per section, only where useful.
- Cross-references between sections: "see `06-units-5-7-cost.md`" plain text; the
  assembler converts them to anchors.
- Uncertain numbers: append `[VERIFY]` — never silently guess. Missing data: write
  "Not yet confirmed at time of writing."

## Unit entry template (sections 04–06)

```markdown
### <Unit Name> — <cost>g · <Trait A> / <Trait B>( / <Trait C>)
**<Ability Name>** — <ability description with all scaling numbers, exactly as sourced>

**Notes:** 1–2 sentences max: what it does well, what it needs (items/board/level),
or "—" if pure reference. Never invent item recommendations beyond the repo's
BiS/role defaults; you may reference them ("sees use as an <AP CARRY> in COMPS").
```
Keep entries tight: 60–110 words each. Alphabetical within cost group. Mark locked
units with `🔒` after the name and add one line: `Locked: <quest condition —
short version>`.

## Trait entry template (section 03)

```markdown
### <Trait Name> (units: <breakpoints label>, e.g. 3/5/7) · <BAND or CLASS or SOLO>
<What the trait does at each breakpoint: Bronze/Silver/Gold/Prismatic effects as
sourced, or per-breakpoint bullet list. Solo traits: full unit + effect text.>
```
Group order: **Bands (14)** → **Classes (14)** → **Single-champion traits (19)**,
alphabetical inside each group. State breakpoint numbers from the repo
(`collab_solver.trait_breakpoints`) — if the web source disagrees, prefer the repo
and flag `[VERIFY]`.

## Encounter entry template (section 07)

```markdown
### <Encounter Name> · <category: Augments|Items|Economy|Champions|Other>
<Effect text exactly as sourced, then one line: "Impact: <what it changes about
your opening decisions>".>
```

## Naming rules

- Champion names exactly as the repo writes them (e.g. "Renata Glasc",
  "Nunu & Willump", "Akali (K/DA)", "Akali (TD)", "Dr. Mundo", "K'Sante").
- Trait names exactly as repo: "Illbeats" (one word), "Gu Feng", "Beach Pop", "R&B".
- Set naming on first mention per file: "Set 19 — Prismatic Tour"; afterwards
  "Prismatic Tour" or "Set 19".

## Do not

- Do not touch any file other than your assigned output file.
- Do not add code, Gleam, CSS, scripts, or files elsewhere (including scratch files
  inside `content/`).
- Do not copy competitor text verbatim beyond short quoted effect strings; rewrite
  everything else in Hexglass voice.
