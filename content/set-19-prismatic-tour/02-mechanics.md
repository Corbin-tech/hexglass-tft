# Set 19 — Prismatic Tour: Core Mechanics

`SET 19 · MECHANICS`

Prismatic Tour takes League's bands — K/DA, True Damage, Pentakill, Heartsteel — on a global
festival tour, and rebuilds how prismatic traits, champion pools, and even the set's soundtrack
work. It replaces Set 18, Enchanted Wilds, with a full roster turnover: 94 champions, 47 traits,
~100 new augments, and 22 emblems. *(Intro from `01-overview.md`.)*

## Music Mixer

Your comp plays its own music. Three layers decide what you hear:

- **Band/genre layer** — the bands and genres on your board set the track. A Beach Pop board
  sounds like Beach Pop; a Pentakill board sounds like Pentakill.
- **Trait tier layer** — when a trait reaches a new breakpoint, the mix answers it: audible
  feedback when a trait tier goes up, so you hear a Bronze trait become Silver without reading
  the tray.
- **Phase layer** — planning phase and combat phase carry different mixes; the record drops when
  the fight starts.

Riot's overview puts the mixer at more than 10,000 combinations [sourced to Riot's Set 19
overview via the production plan — not independently restated by a second source].

**True Damage: A-Side / B-Side.** True Damage is a streak trait with a switch — "an A-Side for
win streaking and a B-Side for loss streaking"; Riot compares it to a DJ flipping a record
mid-set. Both sides pay out in **Bling**, which converts into rewards every 4 rounds. At 3 True
Damage, the A-Side gives members 18% bonus true damage and pays 2 Bling per kill plus 10 for a
win; the B-Side pays Bling for losses — 14 after a loss plus 6 for each loss in a row, and at 5
you also heal 2 player Health and gain 2 XP after every combat. The B-Side has a catch: win a
combat there and you lose half your Bling. Flip to the A-Side before a fight you expect to win,
and cash out first if a conversion round is coming.

## Prismatic Quests

Prismatic trait tiers no longer come from stacking emblems. You pick one of five Prismatic
traits — **Heartsteel, K/DA, Pentakill, True Damage, Ionic Spark** — and a Prismatic Augment
offers that trait's quest. Complete the quest's in-game condition and the trait reaches its
prismatic tier.

| Trait | Quest condition |
| :--- | :--- |
| Heartsteel | Cash out a Heartsteel streak of 100+ Hearts |
| K/DA | Field 12 unique star levels of K/DA, without True Damage Akali unlocked |
| Pentakill | Reach 10 unique star levels of Pentakill |
| True Damage | Earn 350 True Damage Bling |
| Ionic Spark | Field 5 Ionic Spark units and trigger 20 Ionic Spark shocks |

Emblems still exist — the Circlet and Crown augments each hand one out with a component or item
and a champion — but they no longer open the top tier. One encounter note: **Prismatic Party**
(Rakan) changes all augments offered this game to prismatic tier.

## Champion unlocks

Unlocks return from Lore & Legends. A locked champion isn't in your shop until you finish its
quest; from then on it's in your pool for the rest of the game. 36 of the 94 champions start
locked — one 1-cost, seven 2-costs, four 3-costs, nine 4-costs, eleven 5-costs and all four
7-costs — with quests ranging from trivial (2 items on a champion) to level 10.

| Unit | Cost | Quest condition |
| :--- | :-- | :--- |
| Kobuko | 1g | Field a 2-star Ziggs holding 1 item |
| Ashe | 2g | Field a Beach Pop champion with 2 items |
| Lulu | 2g | Have Hyperpop champions cast 10 times with the trait active |
| Nasus | 2g | Equip 2 items on a Classical champion |
| Renata Glasc | 2g | Equip 2 items on a Classical or Choreographer champion |
| Samira | 2g | Equip 2 items on a Classical, Renegade or Trickshot champion |
| Seraphine | 2g | Reroll 4 times before the stage-2 carousel |
| Tristana | 2g | Get 5 kills with Hyperpop active |
| Evelynn | 3g | Field 3 unique K/DA or Renegade champions |
| Galio | 3g | Reach level 7 and have 2 Bodyguard, Juggernaut or Frontman traits active |
| Syndra | 3g | Field 5 unique star levels of Beach Pop or Choreographer champions |
| Tibbers | 3g | Field a 2-star Annie holding 1 item |
| Alistar | 4g | Reach level 7; place a Chain Vest on a Caster or Marksman |
| Alune | 4g | Reach level 7 and field 4 unique Heartsteel or Prodigy champions |
| Jinx | 4g | Reach level 7 and equip 3 items on an Ionic Spark or Hitmaker champion |
| Kayle | 4g | Reach level 7 and field 4 unique Pentakill or Swiftstriker champions |
| Vayne | 4g | Reach level 7 and field 5 unique star levels of Rock or Trickshot champions |
| Yasuo | 4g | Reach level 7 and field 6 unique star levels of True Damage or Slayer champions |
| Zac | 4g | Reach level 7 and field 5 unique Beach Pop or Juggernaut champions |
| Thresh | 4g | Enemies spend 275 seconds Captivated by Classical |
| Wukong | 4g | Allies deal 25,000 damage while you field Xayah |
| Akali (K/DA) | 5g | Field 12 unique star levels of K/DA, without True Damage Akali unlocked |
| Akali (TD) | 5g | Earn 320 True Damage Bling, without K/DA Akali unlocked |
| Aphelios | 5g | Field a 2-star Alune or Yone |
| Gwen | 5g | Have Ionic Spark fans cheer 250 times |
| Janna | 5g | Earn 25 gold of interest while fielding Xayah |
| Lee Sin | 5g | Deal 40 player damage while fielding Xayah |
| Mordekaiser | 5g | Field 9 unique star levels of Pentakill |
| Pyke | 5g | Reach level 7 and end a combat with 85 or more gold |
| Taliyah | 5g | Have a champion of each cost start in a Beach Pop hex |
| Teemo | 5g | Collect 900 Hyperpop Hype |
| Vladimir | 5g | Reach level 8 with only 1 champion in your front two rows |
| Smeech | 7g | Reach level 9 and activate 9 or more non-unique traits |
| Sona | 7g | Reach level 10 and inspire Collab champions 20 times in player combat |
| Baron Nashor | 7g | Collect all 5 Mystical Instruments and deal 60,000 damage with Malzahar |
| Rakan | 7g | At level 8 or higher, win 4 combats in a row or lose 3 in a row |

The repo's unlock list (`set19_catalog.gleam`) covers all 36 launch unlockables. Vi and
Zeri are ordinary 5-costs, not quest unlocks. Trackers still disagree on whether Rakan needs
only one streak or both streaks; the app currently uses the less restrictive "or" reading.

Riot lowers the 3-star odds of a high-cost unlock that few players in the lobby have opened.
Unlocked units have the same number of copies as other units of their tier; units above 5 gold
still count as Legendary (gold shop border) with the same pool sizes — 9 copies for Legendary
units. Once a unit is unlocked, it appears in the furthest-right slot of your shop on your next
roll.

Two bands are built almost entirely on unlocks: **Hyperpop**, where only Ziggs is open at the
start (his quest is the door to Kobuko, Lulu, Tristana and Seraphine), and **Gu Feng**, where
only Xayah is (her quest opens Wukong, Lee Sin and Janna).

## 7-cost capstones

No 6-costs this set. The four 7-costs, all locked, all quest-gated, one line each:

- **Smeech** — reach level 9 and activate 9 or more non-unique traits. The Jazz engine: every
  active trait feeds Health and Damage Amp.
- **Sona** — reach level 10 and inspire Collab champions 20 times in player combat. The
  Producer: her Producer trait can roll any of 14 board traits for a lobby.
- **Baron Nashor** — collect all 5 Mystical Instruments and deal 60,000 damage with Malzahar.
  The One Monster Band: takes 2 team slots and steals enemy stats.
- **Rakan** — at level 8 or higher, win 4 combats in a row or lose 3 in a row. The Boy Band:
  fights alongside placeable clones.

Full abilities for all four live in `06-units-5-7-cost.md`.

## Items, client, and meta systems

**Item refresh.** Set 19 refreshes the item pool: the repo catalog documents 138 items — 9 base
components, 37 completed items, 32 artifacts, 23 emblem entries and 37 Radiant counterparts.
EmblemComp documents 22 emblem recipes [VERIFY — the repo's 23 emblem entries include one with
no documented recipe]. The 19.1 notes adjust a few behaviors: **Guardian Angel** now grants
Unstoppable alongside invulnerability; **Titan's Resolve** stacks AP even when equipped after
combat start, and its timer only progresses while equipped (time on the item bench no longer
counts); the Night Harvester line is renamed **Steadfast Heart**.

**Standalone client, missions, Tour Collection.** Set 19 ships with a standalone TFT client.
From patch 19.1, the **Tour Collection** is a room you decorate that shows your progress
through the set, with keepsakes from the set's bands and more than 70 ways to customise it, and
**free missions** (appreciation missions) pay out rewards through launch.

## Level 11

One of the two scrolls from 4 Gu Feng — the **Scroll of the Beast** — grants Attack Damage,
Ability Power and Mana Regen, and comes with the Beast who Devours All waiting next to your
board. Two straight player-combat losses with it end your game; reach level 10 with it and you
unlock the way to level 11. The other scroll, the **Scroll of Heavenly Power**, is equipped by
a champion and becomes a random recommended item, turning Radiant at level 10.

*Riot boilerplate: Hexglass isn't endorsed by Riot Games and doesn't reflect the views or
opinions of Riot Games or anyone officially involved in producing or managing Riot Games
properties. Riot Games and all associated properties are trademarks or registered trademarks of
Riot Games, Inc.*
