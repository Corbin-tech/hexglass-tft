# Set 19 "Prismatic Tour" — Set Overview Article: Production Plan

Status: DRAFTING (content only — no code changes in this task)
Owner: content session · 2026-12-02 (launch day)

## 1. Goal

A high-value, evergreen set overview page for TFT Set 19 **Prismatic Tour**, in the
spirit of Mobalytics' "new set release" page but true to Hexglass' honest-data voice.
It is the canonical reference the rest of the site links to when Set 19 mechanics,
units, traits, or encounters are mentioned.

Audience: returning TFT players (know Set 18 "Enchanted Wilds") + lapsed players
coming back for launch. Assume rules knowledge; explain everything set-specific.

## 2. Verified set facts (sourced)

| Fact | Value | Source |
| :--- | :--- | :--- |
| Set number / name | Set 19 — Prismatic Tour | Blitz.gg, OP.GG, EmblemComp.gg, Mobalytics, repo catalog |
| Replaces | Set 18 — Enchanted Wilds | EmblemComp.gg |
| Dev reveal | Prismatic Tour Dev Drop, Nov 15 2026 | Blitz.gg |
| PBE | Nov 17 2026 | multiple |
| Live | **Dec 2 2026, patch 19.1** (some regions Dec 1 evening) | Riot via Mobalytics/EmblemComp |
| Roster | 94 champions: 15×1g, 18×2g, 16×3g, 22×4g, 19×5g, 4×7g capstones (Smeech, Sona, Baron Nashor, Rakan). No 6-costs. Akali appears twice (K/DA + True Damage) as separate champions | repo `collab_solver.gleam` + Blitz.gg |
| Traits | 47 total: 14 bands (genres) + 14 classes + 19 single-champion "Solo Artist" traits | Blitz.gg; repo lists 28 multi-unit traits |
| Locked champions | 32 of 94 start locked (1×1g, 5×2g, 2×3g, 9×4g, 11×5g, 4×7g); complete the quest → unit appears in next shop. Bands built on unlocks: Hyperpop (only Ziggs open), Gu Feng (only Xayah open) | Blitz.gg, MetaTFT |
| Key mechanics | Music Mixer (comp plays its own music; 3 layers; 10,000+ combos; A-Side/B-Side), Prismatic Quests (replace emblem stacking; Heartsteel, K/DA, Pentakill, True Damage, Ionic Spark), champion-unlock system, item refresh, standalone TFT client + missions, level 11 possible via Gu Feng's Scroll of the Beast | Riot overview, OP.GG, Blitz.gg |
| Augments | ~100 new augments; pool totals 382 (104 Silver / 152 Gold / 126 Prismatic); repo curates 54 with editorial tiers | Blitz.gg, Riot overview, repo `augment_tiers.gleam` |
| Encounters | 25 Opening Encounters; every game now always has an Opening Encounter | tft-boost.net, tftips.app, 19.1 patch notes |
| Augments | ~100 new augments; repo curates 54 with editorial tiers | repo `augment_tiers.gleam`, Riot overview |
| Emblems | 22 emblems with recipes; Prismatic traits come from quests, not stacked emblems | EmblemComp.gg |

## 3. Deliverables (this task)

All under `content/set-19-prismatic-tour/` — markdown drafts, no code touched.

| File | Section | Owner |
| :--- | :--- | :--- |
| `PLAN.md` | this plan | orchestrator |
| `STYLE.md` | voice + entry templates + honesty rules | orchestrator |
| `01-overview.md` | hero intro, quick-facts, what's new, TOC | orchestrator |
| `02-mechanics.md` | Music Mixer, Prismatic Quests, unlock system + full 32-quest table, 7-cost capstones, client/missions, item refresh | agent |
| `03-traits.md` | all 47 traits, grouped, with breakpoints + effects | agent |
| `04-units-1-2-cost.md` | 33 units (15×1g, 18×2g) | agent |
| `05-units-3-4-cost.md` | 38 units (16×3g, 22×4g) | agent |
| `06-units-5-7-cost.md` | 23 units (19×5g, 4×7g) + Producer Sona deep dive | agent |
| `07-encounters.md` | all 25 Opening Encounters + encounter system + 19.1 patch-notes highlights | agent |
| `08-augments-items.md` | augment catalog (curated tiers + full list), emblems + recipes, artifacts, radiant items | agent |
| `09-day-one-strategy-faq.md` | comp archetypes, openers, unlock priority, ranked/reset notes, FAQ | agent |
| `INDEX.md` | assembled order + reading notes | orchestrator, at end |

## 4. Publication/integration plan (FUTURE code task — do not implement now)

1. New content view `SetGuideView` in `client/src/views/` (route hash `set-guide`),
   rendered from the markdown sections converted to Lustre elements — follows the
   FUNDAMENTALS view pattern (TOC anchor chips, `hg-fund-*`-style classes, tokens only).
2. Nav: link chip in HOME hero CTA row ("SET 19 GUIDE") + entry in NEWS tab + footer.
3. Unit/trait names in the article link to EXPLORER (`#/explorer`) and COMPS
   (`#/comps`); portraits available at `/img/units/<slug>.png` (89 bundled Set 19
   assets already shipped with T-041).
4. SEO/meta: title "TFT Set 19 Prismatic Tour: Every Unit, Trait & Encounter — 19.1
   Set Guide"; description "All 94 Set 19 champions with abilities, all 47 traits
   with breakpoints, all 25 opening encounters, augments, emblems and day-one
   strategy for TFT Prismatic Tour (patch 19.1)."; slug `/set-19-prismatic-tour`.
5. Update path: keep as living doc — mid-set update (19.2+ / "Encore" content) gets
   an appended changelog section, never a rewrite.

## 5. Honesty & compliance rules (hard)

- Launch day: **no win rates / pick rates exist.** Never state or imply stats-based
  tier claims. Editorial strength claims only where the repo's curated catalog has
  them (`S/A/B/C` augment tiers, comp archetypes) and always attributed as editorial.
- Every number cross-checked across ≥2 sources or marked `[VERIFY]` inline.
- Numbers are 19.1 PBE numbers; note "numbers may shift in launch hotfixes" once.
- Riot boilerplate line at page footer (match `views/footer.gleam` wording intent):
  Hexglass isn't endorsed by Riot Games; TFT/League are Riot property.
- No live-scouting/prescription framing anywhere (Riot compliance posture of the app):
  advice is decision-support ("what this mechanic changes"), never "pick this now."

## 6. Source provenance

- In-repo canonical: `shared/src/hexglass/{set19_catalog,collab_solver,unit_intel,augment_tiers}.gleam`,
  `server/src/db/comp_guides.gleam` (curated names, costs, traits, breakpoints, unlock
  conditions, items, augments, comp archetypes).
- Extracted sources: `_sources/repo_unit_roster.txt` (raw pool from repo),
  `_sources/blitz_set19_article.txt` (full Blitz.gg article text).
- Web (verified readable): blitz.gg article, op.gg/tft/set/19, emblemcomp.gg/set-19,
  tftips.app/en/set19/encounters, tft-boost.net/tierlist/encounters,
  metatft.com/new-set, mobalytics patch-notes-rundown (snippets via search).
- Not readable: mobalytics.gg/tft/new-set-release and Riot's official overview page
  (both block automated access — use secondary quotes of them from search snippets).
- CommunityDragon `cdragon/tft/en_us.json` (pbe + latest) does **not** contain Set 19
  data yet — do not rely on it; Set 19 art is already bundled in `client/assets/img/units/`.

## 7. Verification gate (before "done")

1. Every unit in `04–06` appears in `unit_intel.all_set19_units()` with matching cost.
2. Every trait in `03` appears in `set19_catalog.all_set19_trait_names()` or the
   Blitz single-champion trait list; breakpoints match `collab_solver.trait_breakpoints`.
3. `07` lists 25 encounters, each with effect + stage impact.
4. No stat claims beyond editorial tiers; all `[VERIFY]` flags resolved or explicitly kept.
5. Independent review agent pass (fact cross-check + style check) returns no HIGH issues.
