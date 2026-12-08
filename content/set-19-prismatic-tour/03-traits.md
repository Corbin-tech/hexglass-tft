# Set 19 — Prismatic Tour: All 47 Traits

`SET 19 · TRAITS`

Prismatic Tour splits its 47 traits into 14 bands (the set's genre acts), 14 classes, and 19 Solo Artist traits carried by exactly one champion each. Breakpoints below are the repo's canonical numbers (`collab_solver.trait_breakpoints`); effect text is condensed from launch-week sources, and any number or membership we could verify in only one place carries a [VERIFY] flag rather than a guess. Member lists follow the repo pool — where the web sources disagree, the delta is flagged in the entry and summarized in the table at the end. Numbers are 19.1 PBE numbers and may shift in launch hotfixes. Unit-by-unit detail lives in `04-units-1-2-cost.md`, `05-units-3-4-cost.md` and `06-units-5-7-cost.md`; the authored boards that use these traits are in [COMPS](#/comps).

## Bands (14)

### Beach Pop (units: 3/5/7) · BAND
Gain placeable instruments that empower adjacent allies — they regenerate 2% Health every 3 seconds (two sources agree). Beach Pop champions beside an instrument also gain Attack Speed and Mana regeneration, and at the top tier "an ocean breeze" periodically heals every Beach Pop champion and grants Mana. Breakpoints are 3/5/7. Members: Taric, Zoe, Ashe, Renekton, Syndra, Graves, Zac, Taliyah. Instruments reward deliberate adjacency rather than random wide boards.

### Classical (units: 2/4/6) · BAND
"Classical champions Captivate enemies in unique ways" — each member applies its own Captivate, and the band gains Damage Amp that ramps 1% per 6 seconds an enemy stays Captivated. One game-file dump reads 8% Damage Amp at 2 (Captivated enemies deal 10% less damage), 20% at 4, 35% at 6 [VERIFY — single source]. Members: Katarina, Nasus, Renata Glasc, Samira, Jhin, Thresh, Vladimir. A ramp trait: it pays the longer fights run.

### Collab (units: 3/5) · BAND
The set-signature dynamic trait: a different set of champions gains Collab each game (three sources agree), so check your lobby's carriers before committing. Collab champions become inspired after taking or dealing damage 8 times in a fight, gaining AD/AP — one dump reads 12% at 3 and 22% at 5 [VERIFY] — and every 7 inspirations during player combat grants copies of Collab champions. Breakpoints are 3/5. 7-cost Sona always carries it (Producer): deep dive in `06-units-5-7-cost.md`, quest path in `02-mechanics.md`.

### EDM (units: 2) · BAND
With two EDM on the board, "EDM Abilities become harder, better, faster, and stronger" — the members' abilities are upgraded outright (two sources agree). Concretely, op.gg's Jax text shows an EDM upgrade that fires beams at the 2 nearest enemies. Members: Jax and Vi. EDM is a two-piece upgrade package, not a four-piece vertical.

### Gu Feng (units: 2/3/4) · BAND
Gu Feng champions gain stats scaling with your player level — one dump reads 2% AD/AP, 2 Armor/MR and (from 3) 2% Health per level [VERIFY — single source]. At 4 you choose between two Scrolls; the Scroll of the Beast opens a dangerous path to Level 11, and two lost player combats in a row with it end your run (see `02-mechanics.md`). Only Xayah starts open; Wukong, Janna and Lee Sin arrive by quest. Members (repo): Wukong, Xayah, Janna, Lee Sin — leveling fast is the band.

### Heartsteel (units: 1/3/5/7) · BAND
Heartsteel members grant your team different bonuses while alive. At 3 you choose one member as your Bias, empowering that champion's ability; at 5 you choose a second Bias. At 7, Heartsteel champions gain an additional 120% of active Heartsteel bonuses. **There are no Hearts and no cashout in Set 19** — the trait is a team-stat/Bias system. Prismatic tier is a separate combat-output quest — `02-mechanics.md`. Members: Kayn, Sett, Ezreal, K'Sante, Alune, Yone, Aphelios.

### Hyperpop (units: 2/3/4/5) · BAND
Hyperpop champions gain Health and Attack Speed (one dump: 100/10% at 2 up to 350/33% [VERIFY]) and generate Hype after player combat — 3 per 1-star member, 6 per 2-star, 12 per 3-star, plus 1 per takedown; each new Hype Level pays a reward (two sources). Multipliers past 3 Hyperpop conflict between sources (2.5×/3× vs 3×/3.5×) [VERIFY]. Only Ziggs starts open — Kobuko, Lulu, Tristana and Teemo are quest unlocks. Members: Kobuko, Ziggs, Lulu, Tristana, Teemo. Zoe is Beach Pop/Arcanist and Seraphine is the Indie solo artist; neither is Hyperpop.

### Illbeats (units: 2/3/4) · BAND
The Illbeats Mixer opens each planning phase; spend Decibels across four channels — Health, Attack Damage, Ability Power, a gold-drop chance — 10 levels each [VERIFY]. Illbeats champions get the full mix; your team 50% of it (two sources). 10 Decibels at 2 and 18 at 4; sources split on the 3 tier (14 vs 15) and the 4-tier mix strength (50% vs 65%) [VERIFY]. Gold Decibels are stats you give up that fight — fits rounds you expect to win. Members (repo): Illaoi, Braum, Draven, Yuumi.

### Jazz (units: 2/3/4) · BAND
For each active trait (except uniques), your team gains bonus Health and Damage Amp — the widest board wins. Per-tier values conflict: one dump reads 1%/1% at 2, 1.5%/1.5% at 3, 2%/1.75% at 4, while Blitz cites 3.5% Health and 2% Damage Amp per trait at 4 [VERIFY]. Members: Lucian, Bard, Galio, and 7-cost Smeech. The authored Fast 9 line builds around Smeech's nine-non-unique-trait quest (see `09-day-one-strategy-faq.md`).

### K/DA (star levels: 3/5/7/10/13/15/21) · BAND
K/DA counts total star levels, not units. Songs: POP/STARS at 3 (Abilities cost 10% less Mana), DRUM GO DUM at 5, VILLAIN at 7, and I'LL SHOW YOU at 10, with further star-level releases at 13/15/21; at 21, members reach 4-star. Repo pool: Lillia, Neeko, Gragas, Evelynn, Kai'Sa, Ahri, Leona, Akali (K/DA). Starring up members is the progress bar — editorial: reroll-shaped. Prismatic tier via quest — `02-mechanics.md`.

### Pentakill (units: 3/5/7) · BAND
Pentakill members gain Attack Damage and Ability Power, and the first enemies to drop below 10% Health are executed and summon an allied ghoul in their place. One dump reads 15% AD/AP and 2 executions at 3, 30% and 3 at 5, 35% and 4 at 7, where the first death summons the Iron Maiden instead [VERIFY — single source]. Members (repo): Gnar, Olaf, Karthus, Viego, Kayle, Yorick, Mordekaiser. Prismatic tier via quest — `02-mechanics.md`.

### R&B (units: 1/2) · BAND
A two-member band with a real 1 tier: your team takes 6% less damage from Abilities [VERIFY — single source]. At 2, your strongest Mel and Rell are soul-linked — a portion of damage Mel takes is redirected to Rell (70% per the dump [VERIFY]), and Rell heals for a portion of the damage Mel deals. Members (repo): Mel, Rell. Our read: the 1 tier makes either member a cheap flex into almost any AP or tank line.

### Rock (units: 3/4/5/7) · BAND
Summons the Infernal Idol, a helper unit that grows with your Rock champions' star levels (two sources agree on the mechanic). One dump reads: it heals for 10% of damage dealt by Rock champions at 4, fires a massive blast through the most enemies at 5, and at 7 looses bolts every 3 seconds that repeat 18% of Rock damage as magic damage [VERIFY — single source]. Members: Olaf, Varus, Camille, Swain, Locke, Vayne, Pyke. Nasus is Classical/Bodyguard and Renekton is Beach Pop/Frontman; neither is Rock.

### True Damage (units: 3/5) · BAND
A two-side record, flipped during planning. A-Side: 18% bonus true damage, 2 Bling per kill plus 15 per win at 3 (two sources); 30% at 5. B-Side: 20 Bling plus 4 per consecutive loss (Blitz: 14 plus 6 [VERIFY]); at 5 also 2 player Health and 2 XP per combat (two sources). Cash Bling or Keep Rising every 4 rounds; a B-Side win cuts your bank — flip before expected wins. Prismatic tier via quest — `02-mechanics.md`. Repo pool: Kennen, Qiyana, Ekko, Senna, Yasuo, Akali (TD).

## Classes (14)

### Arcanist (units: 2/4/6) · CLASS
Your team gains Ability Power; Arcanists gain more. One dump reads 12% / 25% at 2, 18% / 50% at 4, 30% / 75% at 6 [VERIFY — single source]. Members: Ziggs, Zoe, Annie, Karthus, Swain, Mel, Vladimir. The generic AP backbone: attach 2 Arcanist to Ziggs/Annie/Zoe openers when the items are AP.

### Bodyguard (units: 2/4/6) · CLASS
"While at least one Bodyguard is alive, your team gains Armor and Magic Resist. Bodyguards gain more" — one dump reads 22 Armor/MR at 2, 55 at 4, 105 at 6 [VERIFY — single source]. Members: Kennen, Lillia, Jax, Nasus, K'Sante, Tibbers, Leona. The set's default frontline pair for band openers.

### Choreographer (units: 2/3/4/5) · CLASS
Allies who start in the front 2 rows gain Shield; all other allies gain Damage Amp; Choreographers gain double (two sources agree). One dump reads 150 Shield / 6% Damage Amp at 2, up to 550 / 18% at 5 [VERIFY — single source]. Members: Lulu, Renata Glasc, Syndra, Viego, Ahri, Garen, Nidalee, Rakan. Positioning decides the split: front-row units take Shield, back-row units take Damage Amp.

### Encore (units: 2/4) · CLASS
"When Encore champions fire projectiles with their Abilities, they fire an extra one with reduced effectiveness" (three sources agree on the mechanic). One dump reads 25% effectiveness at 2 and 50% at 4 [VERIFY — single source]. Members (repo): Neeko, Varus, Ezreal, Lucian, Jhin, Yuumi, Taliyah — matched by all web sources. Multi-projectile carries convert the extra shot into extra AoE; single-target abilities gain less.

### Frontman (units: 2/4/6) · CLASS
Your team gains Health, and Frontmen gain more, which increases after the first time they cast (two sources agree on the mechanic). One dump reads 15% Health rising to 25% at 2, 22% to 40% at 4, 35% to 60% at 6 [VERIFY — single source]. Members: Elise, Kobuko, Sett, Illaoi, Renekton, Galio, Swain, Shyvana, Thresh, Nunu & Willump. The post-cast Health bump rewards frontliners who cast early and often.

### Hitmaker (units: 2/4) · CLASS
Hitmakers gain Attack Damage, and "the Hitmakers with the most items become Big Shots, gaining even more Attack Damage" (two sources agree). One dump reads a flat 12% AD for all Hitmakers, 1 Big Shot gaining 20% AD at 2, and 2 Big Shots at 40% at 4 [VERIFY — single source]. Members (repo): Lucian, Tristana, Senna, Jinx, Xayah, Miss Fortune. Item count is the switch — the second item placed decides who becomes the Big Shot.

### Ionic Spark (units: 3/5/7/10) · CLASS
Members gain Health, cheered by fan gifts every 4 seconds (two sources). One dump: 100 Health (Letters: 2% Health, 7% AS) at 3, 225 with 22% AD-or-AP gifts at 5, 400 with gold and a consumable every 2 combats at 7, and "fans rush the stage" at 10 [VERIFY — single-source; stage rush also in Blitz]. Repo pool: Elise, Yunara, Annie, Lux, Briar, Tibbers, Aurora, Jinx, Shyvana, Gwen (all sources agree). Prismatic-quest trait — quest path in `02-mechanics.md`. Blitz/EmblemComp file it as a band/origin; we count it a class [VERIFY].

### Juggernaut (units: 2/4/6) · CLASS
Juggernauts gain Durability that increases based on their missing Health (two sources agree). One dump reads 18–25% Durability at 2, 28–35% at 4, 35–48% at 6 [VERIFY — single source]. Members (repo): Olaf, Taric, Annie, Gragas, Braum, Ekko, Yorick, Zac, Vi — matched by all web sources. Durability that grows while damaged suits long frontline fights, and it pairs naturally with the set's healing bands (Disco, Rock's Idol).

### Manager (units: 2/3) · CLASS
Gain a Spotlight hex; the ally standing in it gains bonuses at combat start and every 5 seconds (two sources agree on the mechanic). One dump reads 6% AD/AP at 2, plus 8 Mana at 3 [VERIFY — single source]. The repo caps the trait at 2/3; web sources add a 4 tier that drops 1 Gold [VERIFY]. Members: Alune, Leona, Dr. Mundo. Park your carry in the Spotlight hex and keep them there.

### Prodigy (units: 2/3/4/5) · CLASS
Your team gains Mana Regen; Prodigies gain more (two sources agree on the mechanic). One dump reads 2 Mana Regen at 2, 3 at 3, 5 at 4, and 6 at 5, where the lowest-Health ally also heals for 10% of Prodigies' ability damage [VERIFY — single source]. Members: Neeko, Lux, Ekko, Malzahar, Alune, Janna. Faster casts compound with every mana-hungry band.

### Renegade (units: 2/3/4/5) · CLASS
Renegades gain Precision — Critical Strike Chance and Critical Strike Damage (two sources agree). One dump reads 15%/12% at 2, 20%/16% at 3, 25%/20% at 4, and 35%/22% plus 10% Durability at 5 [VERIFY — single source]. Members: Qiyana, Samira, Evelynn, Aurora, Graves, Pyke. The crit curve wants its top tier, and the 5-tier Durability keeps the carry alive long enough to use it.

### Slayer (units: 2/4/6) · CLASS
Slayers gain Attack Speed and Omnivamp, which increases based on their missing Health (two sources agree; one dump caps the scaling at 100% [VERIFY]). One dump reads 20% AS / 8% Omnivamp at 2, 35% / 10% at 4, 55% / 12% at 6 [VERIFY — single source]. Members: Katarina, Kayn, Camille, Briar, Viego, Yasuo, Yone, Smeech. Low-Health scaling rewards fighters who take a hit and keep swinging.

### Swiftstriker (units: 2/3/4/5) · CLASS
Your team gains 10% Attack Speed, and Swiftstrikers stack more every 2 seconds, up to 5 times (two sources agree on the mechanic). One dump reads 5% per stack at 2, 8% at 3, 15% at 4, 22% at 5 [VERIFY — single source]. Members: Yunara, Ziggs, Ashe, Jax, Bard, Kayle, Locke, Zeri. Long fights pay: full stacks arrive around 10 seconds in.

### Trickshot (units: 2/3/4) · CLASS
"Trickshots' attacks and Abilities ricochet. Each ricochet deals a percentage of the previous bounce's damage" (two sources agree). One dump reads 1 ricochet at 22% of previous damage at 2, 30% at 3, and 2 ricochets at 30% at 4 [VERIFY — single source]. Members: Gnar, Samira, Draven, Kai'Sa, Vayne, Twisted Fate. Clumped enemy boards multiply the value; spread boards shrink it.

## Solo Artists (19)

Each Solo Artist trait belongs to one champion — though see Country, which the repo's pool shares between two. The repo's pools carry 17 of these; Indie and Composer appear only in web sources and are flagged [VERIFY]. Quest-gated carriers point to `02-mechanics.md` for the unlock path.

### 8-Bit (units: 1) · SOLO
Carrier: Miss Fortune — 5g · also Hitmaker.
"Keep score of your team's damage dealt, with Miss Fortune's damage contributing triple. When you beat a high score, get a prize" (two sources agree). A running scoreboard for your board's total damage that pays a prize on every new record — and it triple-counts its own carrier, so Miss Fortune as your main damage source feeds it directly.

### Beat Master (units: 1) · SOLO
Carrier: Rell — 5g · also R&B.
At 50% Health, Rell mounts up and fully heals over 1.5 seconds; while mounted, her max Mana is reduced by 45 and every 3rd attack deals 70%/105%/500% of her total Armor and Magic Resist as magic damage in a line [VERIFY — single source]. Blitz summarizes: mounts up and fully heals at low Health. Tank stats convert into mounted damage, so her value tracks her Armor and Magic Resist.

### Boy Band (units: 1) · SOLO
Carrier: Rakan — 7g, locked · also Choreographer (web-sourced; the repo pool doesn't cover 7-costs).
Rakan fights with placeable clones: 2/2/9 clones at 1/2/3-star with 50% of his max Health that deal 30% damage and copy his completed, Radiant and Emblem items [VERIFY — single source]. Blitz summarizes: "Fights with placeable clones." Item-copying makes every completed item count three times over — a capstone carry whose unlock path is in `02-mechanics.md`.

### Composer (units: 1) · SOLO
Carrier: Malzahar — 3g · also Prodigy and Arcanist in the repo pools [VERIFY — web sources list Composer instead].
Mystical Instruments can appear in your Shop, one of each rarity; each one you hold grants your team 3% Ability Power, and Malzahar gains double. Collect all five and deal 60,000 damage with Malzahar to unlock Baron Nashor (numbers cross-checked: repo, Blitz, and the game-file dump agree). This is the on-ramp to Baron's path — see `02-mechanics.md`.

### Country (units: 1) · SOLO
Carriers: Alistar — 4g, locked · also Bodyguard; and Samira — 2g · also Trickshot, per the repo pool [VERIFY — all web sources list Alistar only].
Combat start: if your strongest Alistar has over 500 bonus Health, he gains 15% Durability (Blitz, Mobalytics and TFT Flow agree on 500; the game-file dump reads 450 [VERIFY]). Blitz's framing is the decision rule: Health items go on Alistar. No effect text exists for a Samira-side payoff — treat Alistar as the carrier until launch data settles it. Quest in `02-mechanics.md`.

### Disco (units: 1) · SOLO
Carrier: Nunu & Willump — 5g · also Frontman.
Your team heals for 0.8% max Health per second; after 6 casts you enter Disco Fever, granting your team 125% Attack Speed [VERIFY — single source]. Blitz summarizes: team healing, then team Attack Speed. The cast counter is shared, so every caster on the board pushes the band toward its Fever.

### Emo (units: 1) · SOLO
Carrier: Amumu — 3g · also Bodyguard.
Amumu gains 25/40/55 Armor and Magic Resist if he starts combat with no adjacent allies [VERIFY — single source]. Blitz summarizes: Armor and Magic Resist with no adjacent allies. Placement is the entire trait — corner or flank him, and form the rest of your front line away from him.

### Freestyle (units: 1) · SOLO
Carrier: Akali (TD) — 5g, locked.
Akali gains a different passive on each side of the True Damage record: "A-Side prints gold. B-Side restores player health" (two sources agree). She is True Damage's payoff piece as well as its economy piece — her unlock quest runs through earned True Damage Bling (path in `02-mechanics.md`), so the band and its capstone open together.

### Goth (units: 1) · SOLO
Carrier: Zeri — 5g, locked · also Swiftstriker.
The first time your strongest Zeri damages an enemy each combat, vampiric bats steal 8% Attack Damage from them and bring it back to her [VERIFY — single source]. Blitz summarizes: steals Attack Damage from her first target. The decision it changes is target order — her opening hit converts the highest-AD enemy's stat into hers.

### Hype Man (units: 1) · SOLO
Carrier: Teemo — 5g, locked · also Hyperpop.
Whenever a Hyperpop champion deals 2,500 damage or takes 2,500 damage, store an extra Hyperpop Hype (two sources agree). He is a Hype accelerant for the Hyperpop band rather than a standalone payoff — his value tracks the band — and his unlock quest asks for 900 collected Hype (see `02-mechanics.md`).

### Indie (units: 1) · SOLO
Carrier: Seraphine — 2g, locked · also Hyperpop and Choreographer in the repo pools [VERIFY — web sources list Indie instead].
After combat, Seraphine attracts new followers, granting you a random champion; when you 3-star a champion she becomes a Rising Star, upgrading her Ability and granting a subscriber reward; after 3-starring 4 champions she becomes a Superstar (two sources agree). A reroll-line trait that pays in units, not stats — its unlock quest is in `02-mechanics.md`.

### Mariachi (units: 1) · SOLO
Carrier: Nidalee — 5g · also Choreographer.
When Nidalee casts above 75% Health, she transforms into Cougar Form and casts Pounce Party; otherwise she casts Dance of Life. Below 50% Health she leaps away and returns to Human form [VERIFY — single source]. Blitz summarizes: swaps between Human and Cougar form. Her current Health, not your items, picks the form — sustain on the board decides which Nidalee you get.

### Melodic Heart (units: 1) · SOLO
Carrier: Gwen — 5g, locked · also Ionic Spark.
For the first 12 seconds of combat, your strongest Gwen is surrounded by Mist and cannot be targeted by attacks; allies within the Mist gain 10% Durability [VERIFY — single source]. Blitz summarizes: Mist makes her untargetable by attacks. A timed immunity your backline can stand inside early, and her unlock quest runs through Ionic Spark fans (path in `02-mechanics.md`).

### One Monster Band (units: 1) · SOLO
Carrier: Baron Nashor — 7g, locked, takes 2 team slots.
Baron Nashor is unstoppable; after his first cast he envelops the board in song, stealing 5%/5%/30% of Attack Damage, Ability Power, Attack Speed and Critical Strike Chance from all enemies [VERIFY — single source]. Blitz and EmblemComp agree on the frame: takes 2 team slots, steals enemy stats. His unlock path starts from Malzahar's Composer quest — see `02-mechanics.md`.

### Producer (units: 1) · SOLO
Carrier: Sona — 7g, locked · also Collab.
When Sona is fielded, choose a band to feature, gaining their trait; Sona converts all bonus Attack Damage and Attack Speed into Ability Power (two sources agree). The repo lists 14 band/class traits her Producer pick can roll, and its solver treats the choice as +1 breakpoint on whichever board trait it completes. Her unlock asks for Level 10 and inspired Collab champions — full deep dive in `06-units-5-7-cost.md`, quest in `02-mechanics.md`.

### Record Mogul (units: 1) · SOLO
Carrier: Dr. Mundo — 5g · also Manager.
Gain a Record Contract now and every 4 rounds; the contracted champion gains 5% Damage Amp, and their kills grant Dr. Mundo 25 permanent Health [VERIFY — single source]. The contract returns when the Recording Artist is sold or benched. Blitz summarizes: Record Contracts that grant Damage Amp. Any carry can hold the contract while Mundo snowballs Health in the front.

### Synthwave (units: 1) · SOLO
Carrier: Garen — 4g · also Bodyguard in the repo pools (web sources list Choreographer instead [VERIFY]).
At 35% Health, Garen gains a 6-second Shield equal to 50% of the Healing and Shielding he has received this combat (threshold and half-share double-sourced: Blitz and the game-file dump agree). He wants a healer or shielder behind him — the Shield is only as large as what he has already received.

### Tango (units: 1) · SOLO
Carrier: Twisted Fate — 5g · also Trickshot.
Twisted Fate marks the nearest ally as his Tango Partner: they gain 15% Attack Speed, and their damage applies a 1% Burn and 33% Wound for 3 seconds [VERIFY — single source]. Blitz summarizes: a partner who gains Attack Speed, Burn and Wound. Placement picks the partner — the nearest ally carries the whole debuff engine.

### Windblessed (units: 1) · SOLO
Carrier: Janna — 5g, locked · also Gu Feng and Prodigy.
At combat start, your strongest Janna releases a tornado that travels forward, knocking up enemies in its path for 1.25/1.75/99 seconds by star level [VERIFY — single source]. Blitz summarizes: a tornado that knocks up at combat start. A free, position-independent crowd-control that always crosses the enemy front — her unlock quest runs through Xayah boards (path in `02-mechanics.md`).

## Repo vs web: roster and breakpoint deltas

Member lists above follow the repo pool (`_sources/repo_unit_roster.txt`), the canonical source for this guide. The web sources (Blitz, EmblemComp, op.gg, tft.ninja's game-file dump) agree with the repo outright on 12 of the 28 multi-unit traits; where they disagree, the delta is:

| Trait | Repo pool (this guide) | Web sources list |
| :--- | :--- | :--- |
| Classical | Katarina, Taric, Nasus, Galio, Syndra, Jhin, Thresh, Vladimir | Katarina, Nasus, Renata Glasc, Samira, Jhin, Thresh, Vladimir [VERIFY] |
| Beach Pop | Ashe, Renekton, Tristana, Graves, Vayne, Zac, Taliyah | Taric, Zoe, Ashe, Renekton, Syndra, Graves, Zac, Taliyah [VERIFY] |
| Hyperpop | Kobuko, Ziggs, Zoe, Lulu, Seraphine, Teemo | Kobuko, Ziggs, Lulu, Tristana, Teemo [VERIFY] |
| Jazz | Bard, Smeech (7g) | Lucian, Bard, Galio, Smeech [VERIFY] |
| Rock | Olaf, Camille, Nasus, Renekton, Swain, Locke, Pyke | Olaf, Varus, Camille, Swain, Locke, Vayne, Pyke [VERIFY] |
| EDM | Jax, Zac, Vi | Jax, Vi [VERIFY] |
| Arcanist | Ziggs, Annie, Karthus, Lux, Renata Glasc, Malzahar, Syndra, Mel, Vladimir | Ziggs, Zoe, Annie, Karthus, Swain, Mel, Vladimir [VERIFY] |
| Bodyguard | Kennen, Lillia, Neeko, Jax, Nasus, Amumu, K'Sante, Tibbers, Leona, Garen, Alistar | Kennen, Lillia, Jax, Nasus, K'Sante, Tibbers, Leona [VERIFY] |
| Choreographer | Seraphine, Ahri, Yasuo, Nidalee | Lulu, Renata Glasc, Syndra, Viego, Ahri, Garen, Nidalee, Rakan [VERIFY] |
| Frontman | Elise, Kobuko, Sett, Illaoi, Renekton, Galio, Swain, Shyvana, Thresh, Wukong, Nunu & Willump, Mordekaiser | same list minus Wukong and Mordekaiser [VERIFY] |
| Manager | Renata Glasc, Alune, Dr. Mundo | Alune, Leona, Dr. Mundo [VERIFY] |
| Prodigy | Zoe, Lulu, Malzahar, Alune, Janna | Neeko, Lux, Ekko, Malzahar, Alune, Janna [VERIFY] |
| Renegade | Evelynn, Aurora, Locke, Pyke, Akali (K/DA) | Qiyana, Samira, Evelynn, Aurora, Graves, Pyke [VERIFY] |
| Slayer | Katarina, Kayn, Camille, Qiyana, Briar, Viego, Graves, Yone, Lee Sin | Katarina, Kayn, Camille, Briar, Viego, Yasuo, Yone, Smeech [VERIFY] |
| Swiftstriker | Yunara, Ashe, Bard, Kai'Sa, Kayle, Vayne, Zeri | Yunara, Ziggs, Ashe, Jax, Bard, Kayle, Locke, Zeri [VERIFY] |
| Trickshot | Gnar, Varus, Samira, Draven, Aphelios, Twisted Fate | Gnar, Samira, Draven, Kai'Sa, Vayne, Twisted Fate [VERIFY] |
| Indie / Composer | not in the repo pools (Seraphine and Malzahar carry band/class traits there) | Seraphine (Indie), Malzahar (Composer) [VERIFY] |
| Country | Alistar and Samira | Alistar only [VERIFY] |

Breakpoint deltas (repo canonical, web disagreement flagged): Collab 3/5/7 in the repo vs 3/5 in all web sources [VERIFY]; K/DA 3/5/7/10 in the repo vs 3/5/7/10/13/15/21 in all web sources [VERIFY]; True Damage 3/5/6 in the repo and the game-file dump vs 3/5 in Blitz and EmblemComp [VERIFY]; Beach Pop 2/4/6/8 in the repo vs 3/5/7 in Blitz and the dump [VERIFY]; Manager 2/3 in the repo and EmblemComp vs 2/3/4 in Blitz and the dump [VERIFY]. Grouping: this guide counts Collab as a band and Ionic Spark as a class; Blitz's tables and EmblemComp's labels file them the other way around [VERIFY].

## Trait summary

| Trait | Group | Breakpoints | One-line effect |
| :--- | :--- | :--- | :--- |
| Beach Pop | Band | 2/4/6/8 | Placeable instruments heal and empower adjacent allies [VERIFY] |
| Classical | Band | 2/4/6 | Captivate enemies; Damage Amp ramps while they stay Captivated |
| Collab | Band | 3/5 | Rotating champions gain AD/AP after 8 taken/dealt damage instances; every 7 inspirations grants copies |
| EDM | Band | 2 | Upgrades Jax's and Vi's abilities |
| Gu Feng | Band | 2/3/4 | Stats per player level; Scrolls, Level 11 path |
| Heartsteel | Band | 1/3/5/7 | Team bonuses and Bias selectors; no Hearts or cashouts |
| Hyperpop | Band | 2/3/4/5 | Health/AS plus Hype rewards per star level |
| Illbeats | Band | 2/3/4 | Spend Decibels on a stat mixer |
| Jazz | Band | 2/3/4 | Health and Damage Amp per active non-unique trait |
| K/DA | Band | 3/5/7/10 | Songs released at total star levels |
| Pentakill | Band | 3/5/7 | AD/AP; executes summon ghouls |
| R&B | Band | 1/2 | Ability-damage reduction; Mel/Rell soul-link |
| Rock | Band | 3/4/5/7 | The Infernal Idol heals and blasts |
| True Damage | Band | 3/5/6 | A-Side/B-Side Bling economy with true damage |
| Arcanist | Class | 2/4/6 | Team AP, more for Arcanists |
| Bodyguard | Class | 2/4/6 | Team Armor/MR while one lives |
| Choreographer | Class | 2/3/4/5 | Front-row Shield, back-row Damage Amp |
| Encore | Class | 2/4 | Extra ability projectile at reduced effectiveness |
| Frontman | Class | 2/4/6 | Team Health, more after they cast |
| Hitmaker | Class | 2/4 | AD; itemized Big Shots gain more |
| Ionic Spark | Class | 3/5/7/10 | Fan gifts every 4 seconds; members gain Health |
| Juggernaut | Class | 2/4/6 | Durability scaling with missing Health |
| Manager | Class | 2/3 | A Spotlight hex that buffs its occupant |
| Prodigy | Class | 2/3/4/5 | Team Mana Regen |
| Renegade | Class | 2/3/4/5 | Crit Chance and Crit Damage (Precision) |
| Slayer | Class | 2/4/6 | Attack Speed and Omnivamp scaling with missing Health |
| Swiftstriker | Class | 2/3/4/5 | Team Attack Speed; stacking per Swiftstriker |
| Trickshot | Class | 2/3/4 | Attacks and abilities ricochet |
| 8-Bit | Solo | 1 | Team damage high score pays prizes (Miss Fortune) |
| Beat Master | Solo | 1 | Rell mounts up and fully heals at low Health |
| Boy Band | Solo | 1 | Rakan fights alongside item-copying clones |
| Composer | Solo | 1 | Shop instruments grant AP; unlocks Baron Nashor [VERIFY] |
| Country | Solo | 1 | Alistar gains Durability over a bonus-Health threshold |
| Disco | Solo | 1 | Team healing, then team Attack Speed (Nunu & Willump) |
| Emo | Solo | 1 | Amumu gains Armor/MR with no adjacent allies |
| Freestyle | Solo | 1 | Akali's A-Side/B-Side passives: gold or player Health |
| Goth | Solo | 1 | Zeri steals Attack Damage from her first target |
| Hype Man | Solo | 1 | Big damage swings store extra Hyperpop Hype (Teemo) |
| Indie | Solo | 1 | Seraphine recruits followers; evolves on 3-stars [VERIFY] |
| Mariachi | Solo | 1 | Nidalee swaps Human/Cougar form by Health |
| Melodic Heart | Solo | 1 | Gwen's Mist blocks targeting early |
| One Monster Band | Solo | 1 | Baron Nashor: 2 slots, unstoppable, steals stats |
| Producer | Solo | 1 | Sona gains a chosen band's trait |
| Record Mogul | Solo | 1 | Record Contracts grant Damage Amp; Mundo farms Health |
| Synthwave | Solo | 1 | Garen Shields for half the healing/shielding he receives |
| Tango | Solo | 1 | Twisted Fate's partner gains AS, Burn and Wound |
| Windblessed | Solo | 1 | Janna's opening tornado knocks up its path |
