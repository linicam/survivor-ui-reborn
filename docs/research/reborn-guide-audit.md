# Reborn Guide audit (0.8.3)

The Guide (`SurvivorUI/Guide.lua`) was written for the original game. Until this audit it registered the same calculators in Reborn. This page classifies every player-facing quantitative statement on the pages Reborn showed. It then records what the Reborn Guide now says. The original game's path is unchanged: the same eleven pages, in the same order, with the same text.

## Classes and sources

| Class | Meaning |
| --- | --- |
| Verified Reborn | Stated by the 0.8.3 configuration, the 0.8.3 native client, the official Reborn guides, or recorded 0.8.3 sessions |
| Version-specific | True in Reborn 0.8.3 with a value or rule that differs from the original game, or that changed in 0.8.3 |
| Legacy | Read from the original game's executables (0.119 to 0.143), and contradicted by or absent from Reborn sources |
| Unsupported | No Reborn source establishes it either way |

Sources, cited below by letter:

- **C**: the 0.8.3 content tables embedded in the game executable (`base/*.toml`; `cards.toml` SHA-256 `a9232e96…`). Their extraction is in the private bundle `research/PR-011-083`.
- **N**: the native 0.8.3 interface files: `Inspect.lua` (the character sheet's lines and tooltips), `Cards.lua`, and `Generated/Content_*.lua`.
- **A**: the official [Addon API](https://azreborn.com/guides/addon-api) (`AZSCAPS`, `AZS_RUNSTATS`, `AZS_STATS`).
- **R**: the official [Content reference](https://azreborn.com/guides/content-reference) (`no_crit`, `Run::tick_dots`, `caps.rs`, `GROUND_AREAS_PER_SPELL`, `min_cast_interval`).
- **G**: the official [Runs and zones guide](https://azreborn.com/guides/runs-and-zones), section "Damage over time".
- **S**: recorded sessions. 036 and 037 are 0.8.3, and 033 to 035 are 0.8.2. See [Damage model](damage-model.md) and the private bundles `research/PR-011` and `research/PR-011-luck`.
- **L**: the 0.8.3 changelog, as summarized in [Damage model](damage-model.md), "Reborn 0.8.3 boundaries".

Scheduling formulas (how cooldown bonuses combine, when a cast or tick lands) are left to `docs/research/combat-scheduling.md`. The Guide states only caps and rules that the sources above give.

## Luck

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Rarity weights 60 : 25x : 10x² : 4x³ : x⁴, `x = 1 + Luck + min(level/100, 0.3)` | Verified | C `cards.toml` lines 5–6, 15/26/37/48/59. S: 239 rolls on 0.8.2, χ² 5.93 with 4 df | Kept. All Luck surfaces read `SurvivorUI_CardOdds` |
| Each card rolls its color on its own | Verified | C line 5 ("A card's rarity is rolled") | Kept |
| Luck never removes Commons; the rarer, the faster | Verified | C weights | Kept |
| A level adds 1%, up to 30% at level 30, apart from Luck | Verified | C line 5 | Kept, and the Luck card shows the two apart |
| Luck has no cap | Verified (documented) | A and R list the stat caps (`cdr`, `crit`, `red`, `echo`, `haste`), with no Luck cap. The C formula has no clamp | Kept |
| A legendary among 3 cards | Verified | C line 103 (a level-up hand draws three) | Kept, with Opening Hand's 4 added (C `account/tree.toml` line 85) |
| Amulets roll with +50% Luck | Legacy | C `jewelry/amulets.toml`: each amulet has a fixed rarity | Hidden (since PR 11) |
| A guardian hoard adds +25% | Unsupported | C line 5 names a hoard bonus, but its value is compiled | Hidden. The hoard's bonus is labeled as excluded |
| "Permanent gear drops have odds of their own" | Unsupported as worded | No 0.8.3 drop table has a Luck term, and the compiled code is not established | Reworded: Luck's effect on permanent gear drops is not established |

## Damage

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Four boxes, added inside and multiplied across | Partly verified | S: `D = B × (1 + G) × (1 + S)` and `E = D × (1 + C × (M − 1))` fit the captured ratios. The enemy box is unsupported | Replaced by the verified factors |
| Damage box: "3% a level" | Legacy | No Reborn source. S suggests level growth sits in the spell's base | Removed |
| Gear, jewelry and talents add into Damage | Verified for jewelry and passives | N `Inspect.lua`: "More damage for every spell, from jewelry and passives". S: 84 → 112 for +28.3 | Kept as "jewelry and passives", with the recorded example |
| Buffs: Battle Shout 40%, Slice and Dice 32%, Arcane Power 35%, Blood Fury 35%, Perception 15% | Legacy | Original game's exe. C `rogue/spells.toml`: Slice and Dice is a 60% haste buff in Reborn | Removed |
| Buffs add to Damage; +95% and +40% make +135% | Unsupported | S: a Metamorphosis +35 overlay is only a candidate fit | Removed. Temporary buffs are listed as not calculated |
| Buff Power: +25% makes a +40% buff +50% | Unsupported | N names Buff strength without a formula | Removed |
| The same buff twice counts once | Unsupported | None | Removed |
| Talents that name a spell multiply with the rest | Partly verified | S: a skill card's damage line multiplies with the sheet (370 → 495 at +34%). Talents are not tested | Restated for upgrade cards only |
| Enemy bonuses add up with each other | Unsupported | `AZS_STATS` carries `big`, `exe`, `cc` and `dotd`, but no rule for combining them | Listed as not established |
| "Your hero: 100 × Damage × average" | Verified for eligible hits | A, N: `AZS_RUNSTATS.dmg`, `crit` and `critd` in whole percent. S formula | Kept as a line from the 0.8.3 sheet |

## Crit

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Crit Dmg 200% counts double | Version-specific | N, S: `critd` is the bonus over a normal hit (+80 means ×1.8) | Restated in Reborn units |
| Crit stops at 100% | Verified | A, S: `AZSCAPS.crit` 100 in 036 and 037. The sheet is shown already held to the cap | Kept |
| Past 100%, every point jumps into Crit Dmg | Unsupported | No Reborn source. The sheet's Crit is already capped | Removed: "Reborn documents no conversion" |
| Sliders and the best of +10 Damage, Crit or Crit Dmg | Supported math, incomplete scope | S: the expected-hit model fits the captured cases. Which hits are eligible is open (summons) | Replaced by the recorded example (+10 Crit 7.7%, +30 Crit Dmg 6.9%) |
| Under 100%, Crit always beats Crit Dmg | Unsupported as a rule | It depends on the sheet, and the units changed | Removed |
| Spell hits and DoT ticks roll Crit | Verified for named categories | R: "A `dot` spell's ticks always did (`Run::tick_dots`)"; `crit_bleed` and `hit_dot` bleeds roll "as the hero's hits do" (`Run::tick_bleeds`); `no_crit` spells and a set's `field_burn` never crit. Ground beats and summons are not documented. S: no session records a hit-level critical flag | Narrowed: "Your spells' hits, DoT spells' ticks and DoTs that talents add to a hit roll Crit. Ground beats, summons and other effects are not covered here." See [critical eligibility](damage-model.md#critical-eligibility-by-damage-category) |

## Haste and Echo (Reborn tab: Cooldown)

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Neither Haste nor Echo has a cap | Legacy | A, S: `AZSCAPS` `cdr` 80, `haste` 60, `echo` 100 (036 and 037 seq 31). N: "at most 80%", "at most 100%" | Corrected: both are capped |
| No spell comes back faster than 0.25 sec | Legacy | A: a cooldown keeps at least 20% of its base. R: `min_cast_interval` per spell. S: the floor is observed only with `cdr` at its cap of 80; no capture shows whether it binds below the cap ([cap and floor](combat-scheduling.md#cooldown-cap-and-final-floor)) | Corrected: at least 20% of base. Some spells have their own shortest interval |
| A cooldown × 1 / (1 + bonuses); the game shows 1 − 1/(1 + bonuses); Haste 50% is twice as often | Legacy | N shows "Cooldown reduction" as how much sooner. How bonuses combine in 0.8.3 is the scheduling research's subject | Removed, and listed as not calculated |
| Two −50% make half | Legacy (formula) | As above | Removed |
| Echo from 100%: one more strike each 100% past it | Legacy | A: "at 100 every cast is twice, never a third" | Corrected |
| Mage capstone: echoes roll again, up to 3 more | Verified | C `mage/talents.toml` lines 196–199 (`cascade = 3`) | Kept as a talent of its own |
| Each strike is a whole spell with its own Crit | Unsupported in detail | R: echoes use the same cast path for novas | Not stated |
| Cooldown reduction shortens every wait | Reborn 0.8.15 | N (0.8.15 notes): cooldown reduction no longer shortens the saves from a killing blow, and after one saves you no other can for 30 sec. C 0.8.15 `meta/limits.toml` lists `save_lockout_secs` among the run limits; its value is in the game's code | Added as a tip under the Cooldown page |
| Demons echo only through Master Demonologist | Legacy wording | N: "Your demons' attacks have a {v}% chance to Echo… their only Echo source" (talent text) | Not stated (left to the talent tooltip) |

## DoTs

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Crit and Crit Dmg do nothing for DoTs | Legacy | R: a `dot` spell's ticks roll Crit (`Run::tick_dots`) unless it is `no_crit` (Pestilence); talent `crit_bleed`/`hit_dot` bleeds roll Crit (`Run::tick_bleeds`; a set's `hit_dot` is the same play, by inference); a set's `field_burn` and a poison pool never crit. C: no spell in the nine extracted class configurations is `no_crit` (the Death Knight, Monk and Demon Hunter configurations were not extracted). S: no tick recorded | Corrected and scoped: "The ticks of DoT spells, such as Corruption and Drain Life, roll Crit and Crit Dmg, and so do DoTs that talents add to a hit. Spells set never to crit and some set effects are exceptions." A tip adds that ground beats and summons follow rules not covered |
| Copies: 1, then 2 from 15, 3 from 30, 4 from 45; a new one replaces the copy with the fewest ticks | Legacy | C: each `dot` shape has its own `cap` (Corruption, Immolate, Curse of Agony and Unstable Affliction 3, Lacerate 5, the rest 1). Lacerate (`druid/spells.toml`, `cap = 5`) is the only five-copy `dot`; Rend (`warrior/spells.toml`) has `cap = 1`, so a summary naming Rend as the five-copy spell is wrong. R: a DoT stacks to its shape's cap. G: a spell that does not stack is refreshed | Corrected |
| Spell × Damage is set as it lands | Unsupported in 0.8.3 | No Reborn source | Removed |
| Each tick goes through the enemy box | Unsupported | No Reborn source | Removed |
| Tick math: base ticks × duration × (1 + DoT Haste) | Legacy | C gives each DoT its `ticks` and `secs`. The 0.8.3 tick rule is compiled | Removed |
| DoT Haste adds ticks of the same size | Unsupported as a formula | N: "Damage over time ticks this much faster" | Restated in the game's words, no formula |
| Reapplying no longer delays the next tick | Version-specific (0.8.3) | L | Added |
| A cast prefers enemies without the DoT, then the nearest | Verified | G | Added |

## Not DoTs (Reborn tab: Ground)

| Statement | Class | Evidence | Reborn Guide |
| --- | --- | --- | --- |
| Every tick rolls Crit for every enemy inside | Unsupported in Reborn | The original game's test run (2026-10-31). No Reborn source | Listed as not established |
| Two at once both tick, each with its own clock | Verified | R: each cast's area is kept and strikes on every beat, up to 48 per spell (`GROUND_AREAS_PER_SPELL`). Past that, the soonest-fading area hands on its damage | Kept, with the 48 limit |
| Spell list: Consecration 8 yd every 1 sec for 11 sec, Flamestrike, Blizzard, … and Hellfire 7 yd | Legacy | Original game's rank-1 tooltips. 0.8.3 spells are configured separately in C | Removed |
| DoT Haste and DoT Stacks do nothing here | Unsupported | No Reborn source | Removed |
| Area makes the circle wider | Verified | N: "Larger areas for every spell that has one" | Kept in the game's words |
| Set when it lands; the enemy box counts every tick | Unsupported | No Reborn source | Removed |

## Reduction and Speed

These cover defense, pickup and movement, which are outside the analysis scope. Reborn no longer shows them. For the record: the 60% reduction cap and Titan's raise are verified (A, S `red` 60). The talents, the "5 or more enemies" gear line, the speed cap of 2.2, the 7 yd base speed, multiplicative pickup and the area soft cap past 70 yd come from the original game and were not audited for 0.8.3.

## Runtime and tests

- Reborn registers Luck, Damage, Crit, Cooldown, DoTs and Ground under new read keys, so each shows as unread once. The Reborn pages other than Luck are short fact pages (`REBORN.Page` in `Guide.lua`). Damage, Crit and Cooldown add a line computed from the 0.8.3 sheet (`AZS_RUNSTATS`) and caps (`AZS_CAPS`), and say so when the sheet has not arrived.
- `tests/test_reborn_luck.lua` opens every Reborn page in enUS and zhCN at fonts +0 and +2. It checks bounds and the page foot, the sheet line, full translation in zhCN, the absence of the corrected legacy statements, and the scoped critical-tick and copy wording on the Crit and DoTs pages. It also checks that the original game's Guide keeps eleven pages and its amulet rule.
- Host renders: `guide-<page>-<locale>-<scale>.png` from `scripts/render_visuals.py` ([Host visual tests](../VISUAL_TESTING.md)). They use the Noto stand-in fonts. Native wrapping, including Chinese line-start punctuation, needs the client.
