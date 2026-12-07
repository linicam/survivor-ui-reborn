# Cooldown cap on rank cards

- Repository: linicam/survivor-ui-reborn, pushed directly to `main`, no PR.
- Topic report: the direct-to-main workflow assigns no PR number.

## Revisions

1. `1f31019` (base `d4e14f0`): the skill total seconds ended with the floor, as in `Skill total 2.3 → 2 s (floor 1.4 s)`.
2. `8e43a47` replaced that parenthesis with a line under the cooldown row: how much more skill total the line can take before the cooldown reaches its floor.
   - The user asked for the remaining reduction, in the card's own percent units, rather than the floor in seconds.
3. This revision makes two changes at the user's request:
   - **Source order**: the cap comes from the hero's sheet reduction first. The interval read from the descriptions is used only without a sheet, because its 0.1 s rounding moves the result by points.
   - **Format**: the remaining amount reads as a change before and after the pick, like the skill total line.

## Request

On a Classic skill card, the user wants to see how much more cooldown reduction the spell can take before it reaches the maximum. Once that point is reached, no more cooldown lines are offered. The card's own line ("Cooldown −13%") stays as the game writes it.

## What the card shows

Under a cooldown rank line, right below its skill total:

- enUS: `Left to the cooldown cap  35.7% → 19.7%`
- zhCN: `距冷却上限还差  35.7% → 19.7%`

Each value is the cap minus the skill total, before and after this pick. They are in the same units as the card's "Cooldown −X%" lines, which add up into the skill total (Reborn 0.8.9).

- A pick that reaches the floor reads `… → 0%`, and the existing note "Cooldown floor: 20% of the base" follows.
- A spell already at the floor before the pick gets no line (under 0.05% left).
- Demonic Knowledge's line has its own cap and its own note, so it gets no cap line.

## Formula

The final cooldown keeps 20% of the base. This comes from the Addon API: `AZS_CAPS.cdr` is 80. Soul Fire (1 s) and Divine Shield (12 s) have higher minimum intervals from the class content, and those are used instead. Rank lines multiply the remaining cooldown (`cards.toml` in 0.8.9).

`RebornDamage.CooldownCap(card, before, heroReduction)` returns the skill total at which the line reaches the floor:

- **From the hero's sheet reduction** (`AZS_RUNSTATS.cdr`), whenever it is known:
  - `cap = 1 − (floor / base) / (1 − reduction)`, with the reduction held to 80%.
  - At a 59% sheet this is 51.2%, matching the threshold derived in chat from the user's sessions.
  - The sheet is exact, so it leads.
  - It does not see talents that shorten a single spell beyond the sheet (Sessions 047–051). Where such a talent applies, the real cap is lower than shown.
- **Without a sheet, from the rank-aligned description**: the unhasted interval from `Intervals`.
  - `cap = 1 − (1 − before) × floor / interval`
  - Pyroblast at 51% with 2.3 s and a 1.4 s floor: 70.2%.
  - The description's 0.1 s rounding makes this approximate. With a 30% sheet, the same pick reads 71.4%.
- **With neither**: no line.

The floor rule (20% of the base, or the spell's minimum interval) moved into `CooldownFloor(key)`. `Intervals` uses it, and its behavior is unchanged.

## Changed files

- `SurvivorUI/RebornDamage.lua`:
  - `CooldownFloor`;
  - `Intervals` also returns the unhasted interval;
  - `Damage.CooldownCap`.
- `SurvivorUI/CardsNotice.lua`:
  - the cap line, placed first among the cooldown row's notes;
  - the floor parenthesis from `1f31019` removed.
- `SurvivorUI/Locale_zh.lua`: `Left to the cooldown cap` → `距冷却上限还差`.
- `tests/card_scene.lua` loads the real `RebornSpellReference.lua`. This came in with `1f31019`.

## Validation

- `tests/test_card_layout.lua` checks both locales at both text sizes, with a 40% hero reduction, so the cap is 66.7%:
  - Searing Pain at 31% → 47% reads `35.7% → 19.7%`.
  - The pick that reaches the floor (60% → 69%) reads `6.7% → 0%`.
  - Metamorphosis at 10% → 22% reads `56.7% → 44.7%`.
  - All 12 checks fail against `main`'s `CardsNotice.lua` (`8e43a47`). The file passes 34360 checks with the change.
- `tests/test_reborn_progression.lua`:
  - With a 30% sheet, Pyroblast reads 71.4% from the sheet, not 70.2% from its 2.3 s.
  - Without a sheet, the description path gives 70.2%.
  - Neither a sheet nor a description gives no cap.
  - The sheet path gives 51.2% at 59%.
  - Demonic Knowledge gives none.
- Lua 5.4: every CI mocked suite and every replay fixture pass.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_card_layout`, `test_reborn_progression` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the ZIP validates.

## Visual check

These are host renders of the production `CardsNotice.lua` on the native 0.8.3 card stand-in. They use Noto fonts, not the client's. The scenes are "Cooldown cards and the floor", "Haste, area, duration and absorb" and "Haste above the floor".

- [zhCN, normal text](assets/cooldown-floor-on-cards/cards-zhCN-normal.png)
- [zhCN, text +2](assets/cooldown-floor-on-cards/cards-zhCN-large.png)
  - The line fits on one row.
- [enUS, text +2](assets/cooldown-floor-on-cards/cards-enUS-large.png)
  - The value wraps under its label, like the card's other label-and-value lines.

## In-game checklist (pending)

- Open a level-up with a cooldown rank card. Under "冷却时间 −X%", the line "距冷却上限还差 A% → B%" should appear.
  - At a 59% sheet, for a spell without a per-spell talent, B plus the skill total after the pick should come to 51.2%.
- Once the skill total passes that value, no further cooldown line should be offered for the spell.
