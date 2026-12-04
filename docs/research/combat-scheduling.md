# Reborn combat scheduling, caps and growth (0.8.3, with 0.8.4 changes)

This note covers output efficiency (cooldowns, recast intervals, extra casts, durations, coverage and summons), the caps that bound offensive and growth stats, and experience gain. It complements the [damage model](damage-model.md) and the [loot and Luck note](reborn-loot-and-luck.md). It forecasts no DPS, health, healing, defence, gold or pickup.

Sources: the native 0.8.3 client files (`AzerothSurvivorsAPI/Api.lua`, `CombatText.lua`, `Shims.lua`; `AzerothSurvivors/Spells.lua`, `Units.lua`, `Run.lua`, `Inspect.lua`), the extracted 0.8.3 content configuration (`cards.toml`, `classes/warlock/spells.toml`, `talents.toml`, `jewelry/jewels.toml`), the official [Addon API](https://azreborn.com/guides/addon-api) and [Content reference](https://azreborn.com/guides/content-reference), and Sessions 033–037. Sessions 033–035 are Reborn 0.8.2 captures that record the full `AZSSTATS` sheet with each card event. Sessions 036 and 037 are 0.8.3 captures with the forecast's `damage_context` events but only the damage fields of the sheet. All five are zhCN Warlock runs. Third-party material is cited, not redistributed. [Private calibration bundle, reproduction commands and tables](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/e91f65ebccf2481560b19bb3fca4f9f48b0d430e/research/PR-011-combat).

Evidence labels: **confirmed** is a native client or guide contract; **calibrated** is an observation in the captures, with its residual; **conditional** is a model valid only under the stated assumptions; **unknown** names the minimum observation that would settle it (see [Diagnostic observations needed](#diagnostic-observations-needed)).

## Cooldown lines and skill damage since 0.8.9

The 0.8.9 `cards.toml` says rank lines add damage, targets, area and duration to their totals and that "Cooldown reduces the remaining time" (0.8.8: every line compounded). A damage line's gain is `d / (100 + S)` on the skill's total S and shrinks as S grows. A cooldown line multiplies the remaining cooldown by `1 − c`, so the skill casts `1 / (1 − c)` times as often and deals that much more damage, the same for every card, until the final cooldown reaches 20% of the base. With the hero's reduction H assumed to multiply the skill's total C, the floor binds when `(1 − C)(1 − H) ≤ 0.2`. At equal rarity (damage 18, 25, 34, 46, 65; cooldown 7, 10, 13, 17, 23) the cooldown card overtakes the damage card once S passes about 140, 125, 128, 124 and 117%. Searing Pain's base cooldown is 1.6 s, so its floor is 0.32 s. **Conditional** on the multiplication of H and on no `min_cast_interval`; the Classic card shows this gain under a cooldown line.

## Caps

| Cap | Value and unit | Scope | Evidence | Use |
| --- | --- | --- | --- | --- |
| Character cooldown reduction `AZSCAPS.cdr` | 80, whole percent | Character sheet `AZSSTATS.cdr` | Confirmed: `Api.lua` and the Addon API ("a cooldown keeps 20 % of its base at the least"; `AZS_RUNSTATS` values arrive already held to the caps); the native stats panel says "at most 80%". Calibrated: every capture reports 80; Session 035 seq 937–940 shows 67 + 17.4 held at 80. In 0.8.3 the reduction behind `cdmax` behaves as a whole percent: `round(21 + jewelry)` fits every Session 037 snapshot, a constant fractional part does not ([cap and floor](#cooldown-cap-and-final-floor)). | Forecast |
| Critical chance `AZSCAPS.crit` | 100, whole percent | Character sheet | Confirmed (same contract). Calibrated: every capture reports 100; Session 033 reaches 100 from 99 with +2.5. | Forecast (existing) |
| Extra casts (echo) `AZSCAPS.echo` | 100, whole percent | Character sheet | Confirmed: "the chance to cast a spell again (at 100 every cast is twice, never a third)". Calibrated: reported as 100 in every capture. The sheet's `echo` was 0 throughout; no echo pick was captured. | Documented only |
| Haste `AZSCAPS.haste` | 60, whole percent | What a haste buff takes off a cooldown | Confirmed definition in `Api.lua`; reported as 60 in every capture. No Warlock spell is a haste buff, and no haste buff was captured. | Documented only |
| Damage reduction `AZSCAPS.red` | 60 | Defensive | Out of scope. | None |
| Demonic Knowledge cooldown lines | 20 percentage points of its own cumulative `c` total | Skill-local: the demons' beat between blows | Confirmed: `spells.toml` `shape = { bond = { haste_cap = 20 } }`, its comment ("20 % at the most in all") and the guide (the card stops offering the line once the cap is reached). Calibrated: wire previews exceed 20 (`c17:13:28`, `c23:10:31`, `c7:17:23`), while all 69 learned descriptions state `攻击间隔缩短X%（上限20%）` with X ≤ 20; no `c` offer starts at 20 or more. | `Model.SkillCap("demonic_knowledge", "c") == 20` |
| Cooldown floor | 20% of the spell's base cooldown | Each spell's final cooldown, after cards, talents, gear, legendary and haste | Documented as one final floor (Addon API; `shared_cooldown` rule; `Run::floored_spells`). Observed only with `cdr` at the cap: Session 035 seq 937–944 gives Metamorphosis (`c10`) 7.0 s for a raw 6.3 s and four other spells exactly 20% of base; Session 037 seq 1492 likewise. Whether it binds below the cap is not observed ([cap and floor](#cooldown-cap-and-final-floor)). | Documented; native intervals include it |
| `min_cast_interval` | Seconds | One spell | Confirmed: "cooldown reductions, resets and free casts all respect this interval". Soul Fire 1.0 s (offensive). Divine Shield's 12 s and `buff_duration_cap` 10 s are defensive. | Documented; native intervals include it |
| Summon play `floor` | Share of the base interval | Talent summons | Confirmed: the Dread Lord and Felguard capstones summon every 30 s reduced by cooldown reduction, `floor = 0.43` ("min 13 sec"), up to 2 active. | Documented only |
| Damage-over-time `cap` | Copies on one enemy | One spell | Confirmed configuration: Corruption, Immolate, Curse of Agony and Unstable Affliction 3; Drain Life 1, whose description says it does not stack on the same enemy. Outside the Warlock, the Druid's Lacerate is the only `dot` with 5 (`druid/spells.toml`); the Warrior's Rend is 1. | Documented only |

No other spell in the 0.8.3 class configuration declares `haste_cap` or another percent cap on a card line. `sets.toml` repeats the same Demonic Knowledge entry. Soul Fire's `min_cast_interval` is a floor in seconds, not a percent cap on a line, so it is not in `Model.SkillCap`.

### Cap states in the forecast

A capped sheet hides how far the raw total exceeds the cap, while skill-local wire totals are raw. The provider therefore uses these states, in `forecast.cap.state`:

| State | Meaning | Zero gain? |
| --- | --- | --- |
| `effective` | The whole increase is below the cap. | No |
| `reaches_cap` | The increase ends exactly at the cap. | No |
| `overflow` | Before is below the cap and the raw after is above it. The excess is known because the before value is not held. | No |
| `at_cap` | A skill-local raw total is already at or above its cap. | Yes, `verifiedZero` |
| `unknown_excess` | A character sheet already equals its cap and worn jewelry alone reaches it. The raw total, and so any excess, is unknown. | Yes, `verifiedZero` |
| `item_growth_no_gain` | A worn ring or trinket grows, the character sheet is at its cap and worn jewelry alone reaches it. | Yes, `verifiedZero` |

A sheet at its cap without worn jewelry reaching the cap may be a raw value up to half a point below it, rounded up; the forecast is then unavailable (`cap_rounding`) rather than a zero.

A gain that is exactly zero without a verified cap (for example critical damage with 0% chance) stays unavailable (`no_gain`). A tiny positive gain is returned as a forecast; the presentation decides how to round it. The provider never infers an exact raw overflow from a capped sheet and never clamps a combined value to a skill-local cap.

## Scheduling mechanics

### Confirmed native contracts

- **Automatic casts.** Every spell casts on its cooldown; nothing waits for a resource meter (Content reference). Card lines compound on what the spell has: damage +, cooldown −, targets +, area +, duration + (`cards.toml`). The wire `c` totals are rounded whole-percent compounded reductions, `100 − Π(100 − c)`.
- **Cooldown components.** The shared-cooldown rule lists "cards, talents, gear, haste, the floor of 20% of the base". Character cooldown reduction is the sheet's `cdr`; the legacy `AZS` line's `cd` is the share of a cooldown left (`1 − cdr/100`).
- **Clock domains.** `AZS_SPELLS` `cd` counts from `AZS_SPELLS_AT` and `AZS_BUFFS` `left` from `AZS_BUFFS_UPDATED`, both client `GetTime()`. `AZS_PLAYER_BUFFS.ends`, `AZS_PETS.ends`, `AZS_TIMERS.ready` and debuff `ends` are run seconds. `AZS_GetRunTime()` advances between lines only while the phase is `playing`. The recorder's `t` is the client wall clock.
- **Extra casts and haste.** Echo is a per-cast chance to cast again, at most once (`no_echo` excludes a spell); free casts and echoes spend nothing. Haste is what a haste buff takes off a cooldown, capped at 60.
- **Durations.** `fury` (Metamorphosis: all damage +35% for 12 s, cooldown 35 s) and `empower` (Demonic Empowerment: demons deal 20% more and their beat is 30% shorter for 11 s, cooldown 30 s) are timed buffs. Demonic Empowerment casts once a demon is at the hero's side; "a stronger buff still running holds, a weaker cast only extends it", and its strength grows with buff and duration lines. `player_buff` adds a stack per successful autocast up to its limit and refreshes the timer. `buff_duration_cap` limits a self buff's final duration.
- **Damage over time.** A dot's hit is the whole application; `ticks` and `secs` define the schedule and `cap` the copies per enemy. Critical ticks are documented per source, not for every periodic effect ([damage model](damage-model.md#critical-eligibility-by-damage-category)): a `dot` spell's ticks roll critical hits unless the spell is `no_crit` (`Run::tick_dots`), and so do `crit_bleed` and `hit_dot` bleeds (`Run::tick_bleeds`); a set's `field_burn` ticks never do. The sheet's `dot` field makes ticks faster ("Damage over time ticks this much faster"), and Seal of the Damned (`dot_haste`) feeds it. The 0.8.3 changelog says reapplication no longer delays the next tick on an enemy that already has the effect. `stacking_dot` shares one tick every `every` seconds "before DoT haste".
- **Summons.** `AZSPETS` rows are `id, entry, key, kind, ends, dur, icon, name`; `ends = -1` and `dur = 0` mark a summon that stays. The capstone summons above recur on a talent clock in `AZSTIMERS`.

### Calibrated observations

| Observation | Evidence | Residual |
| --- | --- | --- |
| **Character and skill-local reductions multiply.** `cdmax = round_0.1(max(base × (1 − skill/100) × (1 − cdr/100), 0.2 × base))`. The floor term is the documented rule; the captures exercise it only with `cdr` at 80. | 0.8.2: 43 of 46 distinct samples with the sheet's `cdr`; all 11 samples that separate it from the additive model favor it (Metamorphosis with `c10` at `cdr` 21, 40, 48 and 67 gives 24.9, 18.9, 16.4, 10.4 s; additive would give about 24.2, 17.5, 14.7 and 8.1). 0.8.3: each of seven whole ability snapshots in Session 037 is explained by one `cdr` value (21, 21, 40, 48, 56, 63, 80). | The three misses are input timing: two sheets changed between card events, and one `c` card was picked before the capture began. |
| **Native intervals equal `cdmax`, and offered intervals are prospective.** | The description's `每X秒施放一次` equals the latest `cdmax` in 1,065 of 1,071 descriptions; the six exceptions arrived just before the next `AZSSPELLS` update. The offered card's interval equals the next learned interval in 33 of 33 picks, including six cooldown rank-ups (0.8.2) and two 0.8.3 `c` acquisitions. | 0.1 s resolution: Session 033 seq 1090 (`c7:50:54`) shows 0.6 s before and after although the true value changed. |
| **The cooldown starts at the cast.** | Metamorphosis recasts exactly one `cdmax` after the previous cast in all 5 uninterrupted windows (within 0.05 s) although the buff lasts 12 s. | — |
| **Fixed buff duration, refreshed to full on recast.** | Metamorphosis ends 11.99–12.11 s after an uninterrupted cast (15 windows). With a 7.0 s cooldown, `AZSBUFFS.left` never exceeds 12 (8 observations). | Edge latency up to 0.11 s. |
| **Holds: the cooldown keeps running while the buff waits.** In recorded `choosing` and `paused` phases the recast happens at the first playing moment once the cooldown is ready, and the buff's remaining time does not drain. | 19 of 23 recasts across holds land where a running cooldown places them, none where a held one would; the other 4 follow a recast hidden inside a still-listed buff and land exactly as predicted. Every buff end (28 of 28) falls 12 s of playing time after the last cast, against 17 of 28 on the wall clock. | Interpretation unverified: the Content reference says an aura "waits with the hero's other timers" while cards or the Game Menu hold the run. |
| **A running cooldown keeps the length it started with.** | Session 037 seq 1055: Metamorphosis recasts 24.9 s after the previous cast although `cdmax` had dropped to 18.9 s in between. | One observation. |
| **Sheet additivity of `cdr` and `xp`.** | Session 035: six experience picks and three cooldown picks each move the sheet by the card's delta within whole-point rounding; the fourth cooldown pick is held at 80. | ±0.5 display rounding. |
| **Demonic Empowerment is not in `AZSBUFFS`.** | 0 occurrences in Sessions 036 and 037 while it was learned. | — |
| **Spell 642 is a short post-choice shield.** | It appears for 1.8–2.1 s at nearly every resume from `choosing`; it is not a Warlock cast. The forecast already ignores it for the sheet. | — |

### Conditional models

- **Effective cooldown of a direct automatic cast** is the calibrated formula above, with talent cuts as further factors. It needs the spell's base cooldown, which only the content configuration states. The provider does not compute it. It reads the native interval, which already includes cards, talents, gear, the floor and `min_cast_interval`.
- **Coverage of a sustained buff** is `min(1, duration / interval)` in continuous play when the buff recasts as soon as it is ready and a recast resets it to its full duration (calibrated for Metamorphosis above). Holds raise coverage per played second, because the cooldown runs while the buff waits. Not valid for Demonic Empowerment, whose cast condition, refresh rule ("a weaker cast only extends it") and edges are unobserved.
- **Character cooldown reduction** changes every cooldown above its floor by `(100 − cdr) / (100 − cdr') − 1` in frequency. Because the cap (80) equals the floor (20% of base), this is exact for spells without their own cuts and, under the documented final floor, an upper bound for spells whose combined reduction reaches the floor. It does not apply to `min_cast_interval`, to summon plays with their own `floor`, or to a cooldown already running.
- **Experience per orb** changes by `(100 + xp') / (100 + xp) − 1`. The sheet's additivity is calibrated; the application as one factor is the native contract (the legacy `AZS` line's `xp` is a factor like `dmg`, and the stats panel says "More experience from every orb"). It assumes difficulty and challenge experience factors multiply separately; that is unverified.
- **Demonic Knowledge's effective contribution** is `min(raw total, 20)`. Its interaction with Demonic Empowerment's 30% shorter beat, with `AZSCAPS.haste` and with other pet effects is unknown, so no demon frequency is derived from it.
- **Metamorphosis +35% "all damage"** may add to the global damage group (a +35-point overlay on +42% projects +24.65%, close to the control tips; [damage model](damage-model.md)). Additive versus multiplicative, and snapshot versus dynamic for damage over time, remain open.

### Unknowns

| Mechanic | Minimum observation (numbered in the next section) |
| --- | --- |
| Whether recorded holds stop the simulation, and why cooldowns run through them | 2 |
| Cooldown start for channels and casts with duration (Drain Life 3 s channel, 3.2 s `cdmax`): cast versus completion | 3 |
| Echo frequency and whether an echo starts or extends a cooldown | 9 |
| Haste composition with `cdr`, the floor and the 60 cap | 10 |
| Whether the 20% floor binds when skill-local cuts push the product below it while `cdr` is under 80 | 14 |
| Critical eligibility of damage-over-time ticks per category (`dot` spell, talent bleed, set periodic, ground beat, summon) | 12, 15 |
| Duration lines on Metamorphosis and Demonic Empowerment | 11 |
| Demonic Empowerment activation, refresh and lifetime | 2, 4, 6, 7 |
| Demon attack interval with Demonic Knowledge, Demonic Empowerment and Metamorphosis; inheritance and critical eligibility | 12 |
| Summon lifetimes, concurrency and replacement versus accumulation | 4 |
| Damage-over-time tick schedule, refresh, copies and Agony's 3 stacks | 5, 12 |
| Periodic passive and talent intervals under cooldown reduction (Dread Lord, Felguard: 30 s, floor 13 s) | 4 |
| Required experience per run level and experience rate | 8 |
| English description grammar for intervals and durations | 13 |

## Cooldown cap and final floor

Three things are kept apart: the character cooldown reduction cap (`AZSCAPS.cdr`, 80, on the sheet), the skill-local modifiers (card `c` totals, talent cuts such as Amplify Curse and Bane, a spell's legendary), and the final floor of 20% of the spell's base cooldown. [Private search, reproduction command and tables](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/5a2d341e2488558621de7ce7b7ace7839a9cee25/research/PR-011-floor)

| Question | Documented | Observed (Sessions 001–037) |
| --- | --- | --- |
| Is the final combined cooldown floored at 20% of base? | Yes. The Addon API says a cooldown keeps 20% of its base at the least; `shared_cooldown` takes the base "through the normal cooldown rules (cards, talents, gear, haste, the floor of 20% of the base)"; `caps.rs` names the cooldown cap constant `COOLDOWN_FLOOR_PCT`. | At the cap, yes: every cast spell sits at exactly 20% of base. No sample in any session lies below the floor. |
| Do character and skill-local reductions have independent caps? | The sheet `cdr` has the 80 cap. No percent cap is documented for an ordinary spell's skill-local total; the floor bounds the result. Demonic Knowledge's pet beat has its own skill-local cap of 20. `min_cast_interval` and a summon play's `floor` (0.43) are further, separate floors. | Sheet held at 80 from a raw 84.3 (035/940). Skill-local totals never exceeded 60 (Searing Pain, 033), so a separate skill cap is untested. |
| Can skill-local cuts push the final cooldown below 20% while `cdr` is under 80? | No: `Run::floored_spells` counts "its cards, the gear, the talents and the legendary" toward the floor, and a floored spell is dealt no more cooldown lines. Haste buffs and procs do not count toward that rule. | Never tested: no capture combined a large skill-local total with a high sheet below the cap. The nearest raw share below the cap is 0.297 of base (035/897, Metamorphosis `c10` at `cdr` 67). |
| Does the floor activate only at the `cdr` cap? | No (as above). | Every first snapshot at the floor (002/134, 004/211, 006/172, 035/942, 037/1492) puts all listed spells at 20% at once, right after a cooldown jewelry gain: the cap's pattern. Session 003 seq 240 passes through `cdr` ≈ 78 with every interval the raw product above the floor (Metamorphosis 20.6%, Demonic Empowerment 22% of base). |
| Exceptions by skill, talent, haste or category | `min_cast_interval` (Soul Fire 1.0 s, above its 0.86 s floor), summon play `floor` 0.43 (Dread Lord, Felguard), Demonic Knowledge `haste_cap` 20, haste capped at 60 and not counted by `floored_spells`. | None exercised: Soul Fire never above `cdr` 21; no haste buff, cooldown proc or talent cut identified. |

**Discriminating cases.** A case separates "a final floor always" from "a floor only at the cap" when `base × (1 − s)(1 − c) < 0.2 × base` with `c < 80`, beyond 0.1 s rounding. **None exists in Sessions 001–037.** The only floor-discriminating state is Session 035 seq 942/944/960 (Metamorphosis `s` 10, `cdr` 80: raw 6.3 s, native 7.0 s), which rejects independent caps without a floor but cannot separate the other two readings, because the cap holds `cdr` at 80. Session 037 seq 1492 (Metamorphosis 7 s, Demonic Empowerment 6 s) would show a floor at `cdr` ≈ 79.6 if the 0.8.3 reduction were a fractional constant plus the jewelry share, but that reading fails on the same run's earlier snapshots, while `round(21 + jewelry)` fits all of them and puts seq 1492 at 80.

**Offered lines.** Rank cards of cast spells carry a cooldown line in 53 of 144 offers above the floor (033–037) and in 0 of 60 at the floor (035 and 037, all at `cdr` 80), consistent with `Run::floored_spells`.

**Confidence.** Documented: one final floor of 20% of base. Confirmed observation: the floor at `cdr` 80 only. Calibrated: below the floor the native interval is the product at 0.1 s, and the 0.8.3 reduction is a whole percent. Unknown: whether the floor binds below the cap (item 14).

## Reborn 0.8.4 cooldown changes

Reborn 0.8.4 (serial 1795979932) changes only permanent equipment. Everything above stays pinned to 0.8.3. [0.8.4 version delta](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/6664cf63451996ffadb19c16cc6b262a541e4925/research/PR-011-084)

| Change | 0.8.3 → 0.8.4 configuration | Scope |
| --- | --- | --- |
| Equipment cap | `item_rules.gear_cooldown_cap = 40`, new | "The most cooldown reduction what a hero wears adds, items and set stat lines together (the run's overall cap of 80 still holds over all of it)." In-run jewelry, cards and talents are not worn equipment. |
| Off-hand frill implicit | `frill` cooldown `per` 1.0 → 0.5 | Orbs and other off-hand frills |
| Shoulder implicit | `item_slot.shoulders.implicit` cooldown `per` 1.0 → 0.5 | Shoulders |
| Cooldown item affix | `item_affix.cooldown.per_unit` 0.4 → 0.8 | Rolled and forged affixes |

- **Unchanged in configuration:** Demonic Knowledge's skill-local `haste_cap = 20`, every Warlock spell and talent, `min_cast_interval` and the summon play `floor`. The character caps (`AZSCAPS`: `cdr` 80, haste 60) and the 20% floor are compiled. The new comment restates the overall 80, and the live `AZSCAPS` line remains the runtime source. The 40 cap bounds only the equipment share that enters the sheet's `cdr`. It is not a character cap and must not be applied to the sheet.
- **Order:** the comment places the 40 cap on the sum of worn items and set stat lines, then the 80 cap on the whole. Whether the equipment cap applies before or after an item's own rounding, and where account talents fall, is compiled and not stated.
- **Forecast:** the cooldown forecast uses the native sheet `cdr` and `AZSCAPS.cdr`, and in-run jewelry adds on top. Neither changes, so nothing in the provider or the cards depends on the new cap.
- **Floor evidence:** the cap's comment says that at 60, "a hero stacking it on Northrend gear began a run 3 card lines from the cooldown floor". With the sheet at 60 and the floor at 20% of base, three card lines (about 49% compounded) reach the floor only if the floor applies to the combined product below the 80 cap. The 0.8.4 changelog's stored-upgrade rule (no cooldown lines for "spells that have since reached their cooldown floor") is per spell, like `Run::floored_spells`. Both are publisher statements that strengthen the documented reading. Neither is an observation, so item 14 stays open.

## Warlock interactions

| Effect | What it changes | Composition | Evidence |
| --- | --- | --- | --- |
| Demonic Knowledge `d` lines | Demon blow damage, cumulative native total | Compounding rank lines, native wire totals | Calibrated ([damage model](damage-model.md)) |
| Demonic Knowledge `c` lines | Demon beat between blows, skill-local | Compounding, effective `min(raw, 20)`; never caps the final interval | Confirmed and calibrated |
| Demonic Knowledge `t` lines | Extra targets per blow, each for the whole blow | Additive counts | Confirmed configuration |
| Demonic Empowerment | Demons +20% damage and 30% shorter beat for 11 s | Unknown against Demonic Knowledge; strength grows with buff and duration lines | Confirmed configuration; not in the buff feed |
| Metamorphosis | Hero's damage +35% for 12 s every 35 s base | Recast at cooldown, refreshed to full, cooldown runs through holds | Calibrated; damage composition candidate |
| Cooldown jewelry (Quick Strike Ring and the cooldown trinket) | Character `cdr` | Additive on the sheet, held at 80, multiplies with skill cuts | Calibrated |
| Seal of the Damned (`dot_haste`) | Damage-over-time tick rate (sheet `dot`) | Unobserved | Configuration only |
| Echo jewelry | Extra casts (sheet `echo`) | Unobserved | Configuration only |

## Experience

The native run sheet carries `AZS_RUN.xp` and `xpn` (experience and experience to the next level) and `AZSSTATS.xp` (experience gain in whole percent). Sources include Insignia of the Horde (`behavior = "xp"`), the Human and Pandaren racials (`xp_pct` 20 and 15) and the Scholar account talent (`xp_pct = 4`). The run-level experience curve is compiled code and not in the configuration (`account/levels.toml` describes account levels only), and the captures recorded neither `xp` nor `xpn`. The provider therefore forecasts the relative experience per orb from the sheet (conditional model above) and no time to level.

## Native API inventory

| Source | Native status in 0.8.3 | SurvivorUI use | Value for this research |
| --- | --- | --- | --- |
| `AZS_BUFFS`, `AZS_BUFFS_UPDATED` | Confirmed (`Units.lua`: `spell, left[, stacks]`, `left` from the stamp) | BuildList, DotCounter, RebornDamage, RebornDiagnostics, RebornCompat | Metamorphosis edges and `left`; Demonic Empowerment absent. Cadence and hold behavior need native validation. |
| `AZS_SPELLS`, `AZS_SPELLS_AT` | Confirmed (`Spells.lua`: `key, spell, rank, cd, cdmax`, `cd` from the stamp) | BuildList, RebornCompat and others; `AZS_SPELLS_AT` is unused | `cdmax` is the effective interval at 0.1 s; `cd` can time the cooldown start once recorded raw. |
| `AZS_SPELLTIPS` | Confirmed (`AZSSPELLTIP` by key) | RebornCompat → RebornDamage, RebornAnalysis | Effective interval and duration text; prospective in offers. |
| `AZS_ABILITIES` | Confirmed (requested snapshot with `cd`, `cdmax`, passives) | RebornCompat, BuildList, RebornDiagnostics | Same as `AZS_SPELLS`, plus passives. |
| `AZS_PLAYER_BUFFS` | Confirmed (authored player buffs; `ends` on the run clock; `duration` is the full refreshed duration) | RebornDamage | No such buff in the Warlock captures. |
| `AZS_DEBUFFS` (`AZSDEBUFFS`) | Confirmed (`Units.lua`: `id, spell, stacks, secs, name, duration, ends, permanent, dispel, icon`; `secs` from `AZS_DEBUFFS_AT` on the client clock, `ends` in run seconds; `Api.lua` prefers `ends`). There is no caster or owner field. | RebornCompat (diagnostic dump), RebornDiagnostics (opt-in edges) | Refresh, stacks and copies of the hero's damage over time on bosses and guardians. Ownership is inferred from the spells the hero knows, so in a group another hero's copy of the same spell on the same boss is indistinguishable. |
| `AZS_TIMERS`, `AZS_GetTimers` | Confirmed (`name, icon, kind, ready, wait`; talents only, not jewelry; `wait` is 0 after a co-op handover) | Summons, RebornCompat diagnostic dump | Talent summon intervals under cooldown reduction; needs native validation. |
| `AZS_GetSummons`, `AZS_GetSummonGroups` (`AZSPETS`) | Confirmed: per-summon `remaining = ends − run time`, `permanent` for `ends = -1`; groups give `count`, `permanent`, `temporary` and the soonest `remaining`. Sent with the once-a-second announcements when changed. `key` is the pack word (`imp`, …); there is no `pitlord`. | Summons, Meter, SurvivorUI pet attribution | Concurrency and lifetimes once recorded. Whether every relevant demon appears needs native validation. |
| `AZS_GetTotems` | Confirmed; `cap` is always 0 | DotCounter | Not relevant to the Warlock. |
| `AZS_GetCombatTextEvents(cursor, limit)` | Confirmed (`CombatText.lua`), described below | SurvivorUI hit feed | Bounded sampling only. |
| `COMBAT_LOG_EVENT_UNFILTERED` damage and heal subevents | Confirmed: the server fills them as 3.3.5a does; the native API consumes swing, range, spell and periodic damage, damage shields and splits, heals, misses, kills and deaths | Indirect, through the combat text feed | Hit amounts, critical and periodic flags, source and target GUIDs. |
| `SPELL_AURA_APPLIED`, `_REFRESH`, `_REMOVED`, `SPELL_CAST_SUCCESS` | External lead only: no native consumer, and nothing shows that the server emits them | RebornDiagnostics research mode only (`combat_log_census` counts, `aura_log` rows for 47241 and 47193) | Native validation needed before any other use; the next research session settles whether they arrive. |
| `UnitAura` / `UnitBuff` on the player | Confirmed for at least some spell buffs: `Spells.lua` reads the aura's spell ID to replace its tooltip | RebornCompat diagnostic dump only | Whether Metamorphosis and Demonic Empowerment create client auras with expiry needs native validation. |
| `GetSpellCooldown` | External lead; SurvivorUI uses it for action buttons, and it does not cover the auto-cast racial | Action-button cooldowns | Not established for class spells. |

The reference addon used as a lead derives buff timing from cooldown resets, durations parsed from English descriptions, names and icons. This research rejects all of these: identity comes from spell IDs and keys, and timing from native fields and edges.

### Combat text feed contract

`AZS_GetCombatTextEvents(cursor, limit)` reads a ring of 512 events kept for 3 s, filled from the combat log for every damage and heal whose source is the hero or carries the "mine" affiliation (pets and guardians included). A nil cursor returns the events of the last second; a cursor is `ct:<seq>`, monotonic within a session, and a cursor beyond the current count (after a reload) counts as none. `limit` is 1–256; `hasMore` continues a page and `gap` reports a cursor older than the ring. Events are copied, so independent readers do not interfere. Each event carries `seq`, `at` (`GetTime`), `runSeconds`, `kind`, `anchorId` (target GUID), `targetName`, `amount`, `overkill`/`overheal`, `critical`, `periodic`, `spellId` and `abilityName`, `school`, `meterSource`, `sourceId` (the meter owner for the hero, else the GUID), `sourceName` and `sourceGuid`. Amounts are not aggregated. There are no cast, miss, absorb or aura events.

Calibration feasibility:

| Target | Feasible from combat text? |
| --- | --- |
| Non-critical skill damage | As distributions only: amounts include target factors and the hit spread. |
| Critical multiplier | Statistically, from critical and non-critical amounts of one spell in one context. |
| Cast frequency | No: hits are not casts (targets, missiles, ticks, echoes). Use `cdmax`, `cd` and edges. |
| Demon attack intervals | Partly: bursts per anonymous source at one timestamp approximate blows, for a demon that hits something every blow. The research windows keep these blow times per summon. |
| Damage with and without a buff | Yes, with buff edges and per-spell aggregates, if the reader polls well within 3 s. |
| Damage-over-time ticks and refresh | Tick intervals per spell and target, yes; refresh needs a cast signal the feed lacks. |
| Extra casts (echo) | No: an echo is not marked. |
| Summon inheritance | Statistically, from pet hit amounts across Demonic Knowledge rank changes. |

Combat text is not a complete log and is never used for DPS.

### Summons display

SurvivorUI already shows summons and talent clocks in the Summons module (`AZS_GetSummons`, `AZS_GetTimers`), so no new summon count display is proposed. A forecast-side count adds nothing until the lifetime and concurrency observations below are recorded.

## Provider implementation

`SurvivorUI_RebornDamage.Preview(hand, offer)` keeps its contract: a forecast or `nil, reason`, with `unit, before, after, gain, stat, statBefore, statAfter`. New optional fields:

| Field | Meaning |
| --- | --- |
| `code` | The card line letter the forecast belongs to: `"d"` for damage, `"c"` for cooldown, `"u"` for duration. |
| `label` | For jewelry, the wire change label (`"伤害"`, `"暴击几率"`, `"冷却缩减"`, `"经验值"`). |
| `cap` | `{ state, value, scope = "skill" | "character", effectiveBefore, effectiveAfter }` (states above). |
| `verifiedZero` | `true` when the gain is exactly zero because of a verified cap. |
| `extras` | Further forecasts with the same schema. |

New units: `cooldown` (seconds, `before`/`after`), `frequency` (`gain` in percent), `coverage` (`before`/`after` as shares from 0 to 1), `interval_reduction` (Demonic Knowledge's cumulative raw percent, with `cap`), and `xp` (`gain` in percent). Character cooldown jewelry returns `unit = "frequency"` with `stat = "cdr"`.

Examples from the regressions:

```lua
-- Metamorphosis c13:10:22, current 24.9 s, offered 21.6 s
{ unit = "cooldown", code = "c", before = 24.9, after = 21.6, extras = {
  { unit = "frequency", code = "c", gain = 15.28 },
  { unit = "coverage", code = "c", before = 0.482, after = 0.556 } } }
-- Demonic Knowledge c7:17:23
{ unit = "interval_reduction", code = "c", before = 17, after = 23, gain = 3,
  cap = { state = "overflow", value = 20, scope = "skill", effectiveBefore = 17, effectiveAfter = 20 } }
-- Quick Strike Ring +8.3 on a 40% sheet (Session 035 seq 772)
{ unit = "frequency", stat = "cdr", statBefore = 40, statAfter = 48.3, gain = 16.05, label = "冷却缩减",
  cap = { state = "effective", value = 80, scope = "character", effectiveBefore = 40, effectiveAfter = 48.3 } }
-- Critical chance growth on a capped sheet
{ unit = "expected", stat = "crit", statBefore = 100, statAfter = 100, gain = 0, verifiedZero = true,
  cap = { state = "item_growth_no_gain", value = 100, scope = "character", effectiveBefore = 100, effectiveAfter = 100 } }
```

Rules:

- **Cooldown lines** pair the rank-aligned current native description with the offered native description, under the gates the damage forecast already uses (rank, observation revision, no pending choice, same text in `AZS_SPELLTIPS`, a level-aligned hand). An acquisition shows only the offered interval. A frequency ratio is added only when the 0.1 s rounding of both intervals can move it by at most two percent (`0.05/before + 0.05/after ≤ 0.02`). No seconds are extrapolated without the offered description.
- **Coverage** is added for Metamorphosis only, from its native duration and interval.
- **Demonic Knowledge `c` lines** use the raw wire totals with the skill-local cap. With a damage line the damage forecast stays primary and the interval reduction is an extra.
- **Cooldown and experience jewelry** read `AZSSTATS.cdr` and `xp`. They are validated against the worn jewelry with the same baseline rules as the damage sheet, but separately, so a stale growth field never suppresses a damage forecast. Cooldown needs the `AZSCAPS.cdr` cap and waits for a new sheet after the cap moves.
- **Critical chance jewelry** carries its character cap state. The sheet is held at its cap and rounded to a whole percent, so a sheet at the cap may be up to half a point below it: a zero gain is verified only when the worn jewelry alone reaches the cap, and otherwise the forecast is unavailable (`cap_rounding`). The same rule applies to cooldown reduction, whose cast-rate change is shown, as a whole percent, only while the sheet's rounding moves it by at most two points or a tenth of the change (`cooldown_rounding`).

Deliberately not implemented: DPS; cooldowns computed from base values; Demonic Empowerment coverage; any demon frequency; echo or haste forecasts; damage-over-time tick timing; summon forecasts; time to level; per-spell floor checks for character cooldown reduction.

The Classic card presentation (`CardsNotice.lua`) shows each result under the change it names (`code` or `label`), a verified zero as 0% with its cap line, and leaves skill-scope caps to the card's own cap line. On a skill card, a cooldown or duration line's final value is its effective seconds (an acquisition shows the offered value only), and a line with no known seconds shows no total. The card ends with one skill damage gain, the product of its lines' gains, and then the buff's coverage. A skill's cast rate is not shown. Cooldown jewelry still shows the cast rate of spells above their floor, as a whole percent.

## Metrics

A replay of Sessions 036 and 037 through the production modules counts each forecast table at the final state the player saw. Baseline `18eaafd`, candidate `824a081`:

| Session | Class | Baseline | Candidate |
| --- | --- | ---: | ---: |
| 036 | True before/after predictions (projectile, hit; cooldown) | 2 | 5 |
| 036 | Prospective offered values | 14 | 14 |
| 036 | Native cumulative totals (demon; interval reduction) | 2 | 4 |
| 036 | Calculated character-wide gains | 1 | 1 |
| 036 | Verified cap states / verified zeros | 0 / 0 | 2 / 0 |
| 036 | Unsupported or missing-input slots | 51 | 46 |
| 037 | True before/after predictions (hit, channel; cooldown) | 9 | 13 |
| 037 | Prospective offered values (incl. cooldown 2, coverage 1) | 15 | 18 |
| 037 | Native cumulative totals | 22 | 26 |
| 037 | Calculated character-wide gains | 25 | 25 |
| 037 | Verified cap states / verified zeros | 0 / 0 | 4 / 0 |
| 037 | Unsupported or missing-input slots | 248 | 238 |

Every baseline forecast is kept. Fifteen cooldown and experience jewelry slots now parse but lack replayable input, because the 0.8.3 captures do not record the sheet's `cdr` and `xp`. No replayed cooldown change was long enough for a frequency ratio. No verified zero occurs in these two sessions; the regressions cover each state. No strike damage rank-up was picked in either session, so the per-hit boundary of the damage model stands.

## Diagnostic observations needed

Each item is a minimal, bounded addition for the diagnostics recorder. All identifiers are session-local or run-local pseudonyms; no player or enemy names are recorded. Status in the recorder ([DIAGNOSTICS.md](../../DIAGNOSTICS.md#combat-and-growth-calibration)); "research mode" is the opt-in `record combat on`:

- Item 1 is recorded: `native_stats` with `cdr`, `echo`, `double`, `dot`, `area`, `tgt`, `luck` and `xp`, and `card_caps`. `AZS_RUNSTATS` has no haste field.
- Item 2: the run clock and phase on every new event with the client clock in `t`. Raw cooldown samples add `AZS_SPELLS_AT`, the previous line's stamp, the client and run clocks and the phase.
- Item 3: cooldowns of 10 s or longer as `effect_edge` cooldown edges, now with the cast estimate on the client clock. In research mode, shorter cooldowns of Drain Life, Corruption, Curse of Agony, Shadow Bolt, Searing Pain, Immolate, Unstable Affliction, Metamorphosis and Demonic Empowerment as `spell_cd` cast and ready samples, at most one per key per 0.5 s and eight of each edge per key and `cdmax`. Not every line is recorded, and a hold never counts as a cast.
- Item 4: per-summon `summon_edge` events from `AZSPETS` with run-local numbers (appear, expire or gone with replacement, permanent and temporary, extension). Talent clocks are `effect_edge` edges at each restart, not every change.
- Item 5: in research mode, `AZS_DEBUFFS` edges with the run-clock `ends`, stacks and copies. The rows have no caster (see the inventory above).
- Item 6: `auras` on Metamorphosis and Demonic Empowerment edges. In research mode `aura_log` also records the combat log's observed `SPELL_AURA_*` and `SPELL_CAST_SUCCESS` events for both spells, as distinct from activations estimated from cooldowns.
- Item 7: `combat_log_census` once per run, plus the `aura_log` rows above.
- Item 8: at each level-up with the previous run line, not every 30 s.
- Item 12: in research mode, ±8 s `combat_window`s around picks, rank changes, buff, cooldown and talent clock edges, short-cooldown Metamorphosis and Demonic Empowerment casts and their observed aura events, at most one per 20 s (12 s after a Demonic Knowledge, Metamorphosis or Demonic Empowerment edge) and 20 per 300 s, without the 120 s baseline. Each window has per-source series (hero, each summon), spell and periodic flag, critical and non-critical counts, sums and extremes, a non-critical amount sample, blow counts with the most targets per blow, summon blow times, per-target tick times for Drain Life, Corruption and Curse of Agony, and a completeness status with its reasons, the observed ranges and exact native loss. The drain runs every second, or every 0.5 s when dense or in a window, instead of every 0.5 s throughout. The window context names the Metamorphosis time left, the latest Demonic Empowerment cast, the Demonic Knowledge rank and the summon count; the buff list, `cdmax` values and summon rows are their own events.
- The cooldown floor (20% of base): `abilities_update` carries `cooldowns` on every effective `cdmax` change with the learned interval, the sheet's `cdr`, the caps, the skill's cumulative cooldown line from the last offer or pick, the buffs and the clocks. Base cooldowns stay in the private research.
- Item 14: the sheet's `cdr` on `native_stats` and `card_caps`, with the `cooldowns` field above. The discriminating state itself is a deliberate gameplay choice in the native session.
- Item 15: through item 12's per-spell periodic series with separate critical and non-critical counts. Whether talent and set DoTs report their own spell IDs in combat text is not known.
- Items 9–11 and 13 are opportunistic gameplay observations.

1. **Full sheet in `damage_context` stats events.** Add `cdr`, `echo`, `double`, `dot`, `xp`, `area`, `tgt` and `luck` from `AZS_RUNSTATS`, and the full `AZS_CAPS` on `caps` events. Settles replayable cooldown, experience and echo forecasts.
2. **Clock stamps with scheduling edges.** For each buff-signature change, `AZSSPELLS` update and `AZSPETS` update, record `AZS_RUN.t`, `AZS_GetRunTime()`, `AZS_RUN.ph` and the client `GetTime()`. Settles whether holds stop the simulation and which clock cooldowns use.
3. **Raw cooldown samples.** On every `AZSSPELLS` line (not deduplicated), for Metamorphosis, Demonic Empowerment, Drain Life and any spell whose `cd` jumps up: `key, cd, cdmax, AZS_SPELLS_AT`, capped at 1 sample per key per 0.5 s. Settles cooldown start (cast versus completion) and snapshotting.
4. **Summons and talent clocks.** On change: `AZSPETS` rows (`id` pseudonym, `entry, key, kind, ends, dur`) and `AZSTIMERS` rows (`name, kind, ready, wait`), at most one record per second. Settles lifetimes, concurrency, replacement versus accumulation and capstone intervals under cooldown reduction.
5. **Boss and guardian debuffs from the hero.** On change: `AZSDEBUFFS` rows (`id` pseudonym, `spell, stacks, secs, duration, ends`) for the hero's damage-over-time spells. Settles refresh, copies and Agony's stacks on single targets.
6. **Player auras at buff edges.** At each Metamorphosis or Demonic Empowerment edge and at each Demonic Empowerment `cdmax` reset: `UnitAura("player", i)` spell ID, stacks and expiry for spells 47241 and 47193. Settles whether client auras exist for Demonic Empowerment.
7. **Combat log census.** Once per run, a 60-second count of `COMBAT_LOG_EVENT_UNFILTERED` subevent names for sources that are the hero or carry the "mine" flag (counts only, no payload). Settles whether `SPELL_AURA_*` and `SPELL_CAST_SUCCESS` exist.
8. **Experience.** `AZS_RUN.lvl`, `xp` and `xpn` at each level change and every 30 s of play, with `AZSSTATS.xp`. Settles the run-level curve and the experience rate.
9. **Echo.** For an echo jewelry pick: sheet `echo` before and after and `cdmax` of all spells (no change expected). Opportunistic.
10. **Haste.** For a class with a haste buff (Mage, Hunter, Shaman, Priest or Rogue): `cdmax` and `cd` of all spells inside and outside the buff with the sheet `cdr`. Settles haste composition, the floor and the 60 cap.
11. **Duration lines.** For a picked Metamorphosis or Demonic Empowerment duration line: current and offered descriptions and the next five buff edges (with item 2). Settles duration scaling and coverage.
12. **Bounded combat-text windows.** Read `AZS_GetCombatTextEvents(cursor, 256)` at most every 0.5 s, only inside a window from 10 s before to 10 s after (a) a Metamorphosis edge, (b) a Demonic Knowledge rank change and (c) a Demonic Empowerment `cdmax` reset, plus one 10 s baseline window every 120 s of play. Per window record the run id, the phase timeline, `AZS_RUN.t` at both ends, the buff list, the known spells' `cdmax`, the Demonic Knowledge rank and the `AZSPETS` rows. Per series (anonymous source, `spellId`, `periodic`): count, critical count, and sum, minimum and maximum of non-critical and critical amounts separately; the number of distinct anonymous targets; up to 64 event times (window-relative `runSeconds`, 0.01 s); and for periodic events, up to 16 tick times per anonymous target. Caps: at most 4 windows a minute and 200 a session, 32 series a window. Record dropped counts for events past each cap, `gap = true` reads and pages with `hasMore`. Sources and targets are pseudonyms with a hero or pet flag; spell names and unit names are omitted.
13. **English descriptions.** One enUS capture of `AZSSPELLTIP` and `AZSCARDTIP` texts for cooldown and duration lines. Settles the English interval and duration grammar, which is currently a guess.
14. **Floor below the cap.** With item 1 (the sheet's `cdr` and `AZSCAPS.cdr` on 0.8.3, as 0.8.2 recorded with every card event), build one discriminating state: take every cooldown line (and the spell's legendary cooldown amulet, such as Metamorphosis's −35%) on one long-cooldown spell while keeping the sheet near 60–75. Metamorphosis at `s` 50 and `cdr` 65 is a raw 6.1 s against a 7.0 s floor; a short base such as Searing Pain cannot separate the readings at 0.1 s. Record that spell's `cdmax`, its learned description and whether later hands still offer it a cooldown line. Opportunistically, Soul Fire at `cdr` 80 (1.0 s from `min_cast_interval`, or 0.9 s) and a cooldown proc (Skull of Gul'dan) inside and outside the proc.
15. **Critical damage-over-time ticks.** Within item 12's windows, keep the periodic series of Corruption, Immolate, Curse of Agony, Unstable Affliction and Drain Life apart from Nightfall's `hit_dot`, Rain of Fire's ground beats, the set's `hit_dot` burn and each demon, with critical and non-critical counts and amount ranges per series. A lack of critical ticks in a small sample is not evidence; at the sheet's critical chance `C`, n ticks without a critical hit have probability `(1 − C)^n`.
