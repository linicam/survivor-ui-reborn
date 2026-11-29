# Reborn damage forecast model

The original calibration used Sessions 033, 034 and 035 on Reborn 0.8.2, installation serial 1795825851, with addon revision [`3c68d57`](https://github.com/linicam/survivor-ui-reborn/commit/3c68d5789f27c23490127a5dfe8b43a38d4c4d95). Sessions 036 and 037 were recorded on Reborn 0.8.3, serial 1795892367, with addon `03137fe`. They are 0.8.3 observations, not 0.8.2 evidence. The official 0.8.3 release manifest carries that serial, a release timestamp of 2026-11-28 18:59 UTC, and the launcher updates before every start. Both sessions began after 01:30 UTC on 2026-11-29. The "Native acceptance correction" section below re-validates each supported category on those 0.8.3 sessions. The restricted bundle pins the original manifests and contains the source windows, extracted events, formulas and residuals. [Private evidence index](https://github.com/linicam/survivor-ui-reborn-diagnostics/blob/2c17ce6d9889bc8b77e11b8d8784f447990b01b4/research/PR-011/README.md) · [PR #11 review](../reviews/PR-011.md)

## Native contracts and source provenance

The native installation manifest identifies the client revision. The client-side Lua handlers and the documented addon API establish field units, data ownership and delivery boundaries. The captured outcomes establish the empirical scope of the formulas. Server grouping and combat implementation remain inference beyond the observed controls. [Reborn Addon API](https://azreborn.com/guides/addon-api) · [Content reference](https://azreborn.com/guides/content-reference)

| Source | What it establishes |
| --- | --- |
| `AzerothSurvivors/Units.lua` and `Inspect.lua` | `AZSSTATS` becomes `AZS_RUNSTATS`. `dmg` is a whole-percent general damage bonus. `crit` is effective critical chance in whole percent. `critd` is bonus damage above a normal hit and uses the same percentage-point unit. `critd=80` means a total multiplier of 1.8. The equipment and two buff feeds have separate callbacks. |
| `AzerothSurvivorsAPI/Api.lua` | `AZSCAPS` supplies the current build's effective chance cap. The compatibility `AZS` sheet has different units, including factor-form `dmg` and fractional `crit`. Keep those fields separate from the whole-percent sheet. |
| `AzerothSurvivors/Cards.lua` | `AZSCARDS` carries offers and cumulative previews. Item growth totals describe worn jewelry effects, while `AZSSTATS` describes the character's aggregated fields. `AZSCARDTIP` supplies offer descriptions separately. |
| `AzerothSurvivors/Spells.lua` and `Run.lua` | `AZSSPELLTIP` carries a skill key and text. `AZSSPELLS` reports learned ranks separately. `AZSZONE` provides run identity and `AZSRUN` carries run level and phase. These feeds supply no common stat or equipment generation. |
| `AzerothSurvivors/Revive.lua` and `Spoils.lua` | Revive and end are separate client observations. The available sessions leave the 0.8.2 automatic-resurrection sequence and full final settlement trace open for native acceptance. |

## Verified calculation scope

Confidence labels below apply to the captured conditions. The formulas describe observable behavior and the addon's projections.

| Category | Calculation | Evidence and confidence |
| --- | --- | --- |
| Searing Pain | Multiply the rank-aligned non-critical damage per projectile by `1 + skill card gain`. | High for the captured ordinary rank adjustments, including separately displayed cooldown and additional-projectile affixes. A +34% observation produces 370→495 and another produces 608→814. The latter projects 814.72 from the rounded input, so the card displays 815. A +65% case with more projectiles gives 3183→5252 per projectile. |
| Ordinary direct-damage jewelry | The relative increase is `ΔG / (1 + G)`, using the current character sheet and an additive jewelry effect. | High in the captured acquisition and growth cases. +28.3 points on a +84% sheet gives about +15.4% relative direct damage. The observed sheet goes 84→112 within whole-point display precision. Contemporaneous ordinary spell tips move by roughly 15%, with small residuals and incomplete buff timing. |
| Demonic Knowledge | Use the offered cumulative demon bonus. The observed rank rule is `1 + Snew = (1 + Sold) × (1 + rank gain)`. | High for the cumulative modifier. At +227%, a +18% gain projects `3.27 × 1.18 = 3.8586`, equivalent to about +286% cumulative bonus. Actual summon hits, interval, target count and inheritance remain separate. |
| Ordinary critical chance and critical-damage jewelry | For eligible hits, `E = D × (1 + C × (M − 1))`. Divide the projected expected hit by the current expected hit and subtract one. The chance projection uses the verified current cap. | High for the captured additive sheet effects. +4 chance points give 40→44, +35.5 critical-damage points give 221→256, and a +2.5-point chance card reaches the observed cap of 100 from 99. The ratio is a mathematical deduction for eligible hits. The captures contain no individual normal and critical hits paired under controlled conditions. |

Here `G` is the fractional global bonus, `S` is the fractional cumulative skill bonus, `C` is effective chance from 0 to 1, `M` is the total critical-hit multiplier and `D` is the effective non-critical damage of one eligible instance. The compatible relative model is:

```text
D = B(level) × (1 + G) × (1 + S)
Dnew / Dold = ((1 + Gnew) / (1 + Gold)) × ((1 + Snew) / (1 + Sold))
Enew / Eold = (Dnew / Dold) × (1 + Cnew × (Mnew − 1)) / (1 + Cold × (Mold − 1))
```

The absolute base damage `B(level)` cancels when level and other relevant inputs match. This factorization is a supported hypothesis across the calibrated changes and conditions. The evidence supports the relative ratios above for the eligible production categories. The general interaction of simultaneous temporary buffs, character growth and skill-specific effects remains open.

Two critical-only windows contain repeated identical effective descriptions at matched high states, with common lower values in between. For example, the Searing Pain tip returns to 3078 across a sheet critical bonus change from 307 to 325. An expected-hit-weighted tooltip would change with that factor. These observations support the non-critical interpretation of the calibrated descriptions. For a sanitized example with 30% initial chance and a total multiplier of 2.0, +10 chance points gives `1.4 / 1.3 − 1 ≈ 7.7%`. A +30-point critical bonus gives `1.39 / 1.3 − 1 ≈ 6.9%`.

## Observation freshness

### Native acceptance correction

Sessions 036 and 037 retain 21 and 115 `AZSSTATS` observations. The old shared gate rejected all of them because neither session retained an authored `AZSPLAYERBUFFS` packet. Native Lua initializes that table empty and resets it on run changes. Initialization is not a received snapshot. The public API scopes this feed to authored buffs. The captures establish absence in these runs, and leave its server emission policy and unchanged-feed cadence unverified.

The production forecast now uses separate evidence per category. Effective skill text uses current rank and a matching observation context. A hand's `AZSCARDTIP` is its own native prospective value, including first-choice affixes. Session 036 seq 150–160 gives 150 both on Searing Pain's offer and immediately after acquisition. The same session gives 303→357 per projectile at seq 793–798. Session 037 gives Drain Life 276 on both offer and acquisition, and 285→336 with unchanged 3-second duration for a later offer. This supports the labeled full-channel result. Tick count and cadence remain open. Demonic Knowledge uses native cumulative totals directly, independent of the nominal affix reconstruction.

Ordinary jewelry needs a current aggregate sheet and corroborated worn effects. It can use a sheet received during the active buff state. A known damage-relevant or unclassified buff edge invalidates the sheet. The documented defensive Divine Shield observation may change without changing outgoing totals. Native `buff` is buff strength, so a zero there does not certify a quiet state. After a pick, a known additive change still rejects the prior sheet. When the outgoing aggregate changes by more than expected, a newly paired `AZS` and `AZSSTATS` may settle the damage sheet only if the scale-converted aggregates match and `AZS.gdmg` independently confirms the updated observed worn damage contribution. The prior aggregate, outdated worn contribution, delayed pair and uncorroborated critical effects remain gated. The addon does not read the card event's cached sheet as a new observation.

The earlier rules below document historical assumptions before this correction. Use the category-specific rules above for the current runtime. [Pinned reproducible evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/9e6e7871f397ce15b82848f1d0d3355cdabf866a/research/PR-011-native)

- Establish the active run, Campaign or Endless phase, level, observed rank, equipment and both quiet buff feeds. Treat pre-observation and missing snapshots as unavailable. Stats, gear, learned ranks and text can arrive in different orders. Identical text can be a new native observation after a context change.
- For a known jewelry change, corroborate the new sheet with the selected stat and updated worn record. Display formatting allows about a whole sheet point of rounding in that check. A stale sheet, a changing cap, ambiguous replacement, a full slot or unmatched gear can prevent a forecast. A stats-first packet may need another matching sheet after the equipment observation.
- A UI timeout or closed hand carries no outcome evidence. An observed rank at or beyond the intended upgrade or a matching worn-item change can settle a pending selection. A distinct native hand that still offers the same selection can corroborate a later unchanged rank or worn loadout. A requested complete ability reply can confirm an acquisition is still absent. Wait for a fresh sheet after those observations, and for a rank-matched native tip when the formula depends on it.
- Critical chance growth needs the observed chance cap. Critical-damage growth uses the already-effective observed chance. Buff transitions and incomplete inputs can temporarily suppress the estimate. The implementation adds no polling or native requests.
- The original sessions expose card-time sheet snapshots and some buff observations. They are enough to bracket several state changes and insufficient to reconstruct every raw packet order, both buff lifetimes, or an exact transition into Endless. The native client replaces separate snapshots on receipt. Routine resend of unchanged stats and buffs remains unverified. The opt-in recorder now identifies sheet receipt and eligibility, relevant reobservations and an unchanged observation of each buff feed per damage-context revision. The private windows preserve sequence and relative time so reviewers can check the timing themselves. [Native Addon API](https://azreborn.com/guides/addon-api)

## Reborn 0.8.3 boundaries

These items come from the 0.8.3 changelog and a comparison of the native client files with the previous release. They do not change the formulas above.

- Damage over time. The changelog says reapplying a damage-over-time spell no longer delays the next tick on an enemy that already has it. The change is in the compiled simulation, so no client file shows its implementation. It changes when ticks land and therefore uptime and DPS, which the forecast excludes. It does not change the per-hit, per-tick or full-duration values the tooltips state. Drain Life stays labeled as a full channel. Moonfire, Shadow Word: Pain, the Death Knight diseases and the Warlock periodic spells need paired refresh observations before any per-second model uses them.
- Character sheet display. The native 0.8.3 `RunStats.lua` Stats panel reads `AZS_RUNSTATS` instead of the compatibility `AZS_STATS`. It also prints a value as received rather than through `%d`. The retained 0.8.3 sessions do not establish whether the server now sends fractional whole-percent fields. The forecast already parses the field as a number. Whole-point rounding remains the conservative assumption for the Session 037 seq 1755 comparison, where the card's nominal `+10.4%` differs from a `10.3`-point worn-total change.
- Equipment feed. 0.8.3 appends `ilvl`, `kind`, `implicit`, `affixes`, `setTier`, `setCount`, `setTwo` and `setFour` to `AZSARMOR` rows. The addon copies every scalar row field, so the existing armor observation is unaffected. The forecast does not use permanent armor.

## Production limits and open questions

| Status | Mechanic and next evidence |
| --- | --- |
| Supported production | Searing Pain per projectile, Demonic Knowledge's cumulative demon bonus, and single-stat ordinary ring or trinket estimates for direct damage, critical chance or critical damage. Critical outcomes are conditional on eligibility. |
| Candidate | Metamorphosis may add to the observed global group. A +35-point overlay on a +42% baseline projects +24.65%, close to the control tips. An exact form edge with both buff feeds, both stat sheets and stable ranks would separate this from other overlapping effects. |
| Candidate | Coordinated ordinary skill increases with a stable damage sheet suggest level-dependent base growth. Controlled rank, gear and buff observations across levels are needed to resolve the growth rule. |
| Unresolved | Shadow Bolt needs a trained damage-only rank change with paired native tips. Drain Life's description measures a full duration. Separate tick count, tick interval and damage controls are needed. Pyroblast needs isolated impact and secondary-effect observations. |
| Unresolved | Mixed direct and critical effects need an isolated pick with all changed fields and equipped effects recorded. Amulet replacement and the later South Seas Kelp +5-point movements require both buff feeds, both sheets, all worn gear and an earlier-rank or unequipped control. Confirmed earlier Kelp growth leaves the sampled sheet unchanged. |
| Unresolved | Permanent gear and talent contributions, summon critical eligibility and inheritance, and target-specific effects need controlled comparisons. Current forecasts exclude cooldown, attack frequency, duration, target count, area, uptime and DPS. |

When research extends this model, preserve the original observations and their manifests in the private diagnostics repository. Update this document with the supported conditions and link the verification command and pinned evidence. [Reproducible private bundle](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/2c17ce6d9889bc8b77e11b8d8784f447990b01b4/research/PR-011)
