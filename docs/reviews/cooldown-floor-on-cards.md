# Cooldown cap on rank cards

- Repository: linicam/survivor-ui-reborn, pushed directly to `main`, no PR.
- Topic report: the direct-to-main workflow assigns no PR number.

## Revisions

1. `1f31019` (base `d4e14f0`): the skill total seconds ended with the floor, as in `Skill total 2.3 → 2 s (floor 1.4 s)`.
2. This revision replaces that parenthesis with a line under the cooldown row: how much more skill total the line can take before the cooldown reaches its floor.
   - The user asked for the remaining reduction, in the card's own percent units, rather than the floor in seconds.

## Request

On a Classic skill card, the user wants to see how much more cooldown reduction the spell can take before it reaches the maximum. Once that point is reached, no more cooldown lines are offered. The card's own line ("Cooldown −13%") stays as the game writes it.

## What the card shows

Under a cooldown rank line, right below its skill total:

- enUS: `Left to the cooldown cap  19.7%`
- zhCN: `距冷却上限还差  19.7%`

The value is the cap minus the skill total after this pick. It is in the same units as the card's "Cooldown −X%" lines, which add up into the skill total (Reborn 0.8.9).

- When the pick reaches the floor, the line is left out (below 0.05%). The existing note "Cooldown floor: 20% of the base" says so.
- Demonic Knowledge's line has its own cap and its own note, so it gets no cap line.

## Formula

The final cooldown keeps 20% of the base. This comes from the Addon API: `AZS_CAPS.cdr` is 80. Soul Fire (1 s) and Divine Shield (12 s) have higher minimum intervals from the class content, and those are used instead. Rank lines multiply the remaining cooldown (`cards.toml` in 0.8.9).

`RebornDamage.CooldownCap(card, before, heroReduction)` returns the skill total at which the line reaches the floor:

- **From the rank-aligned description**, when one is known. This is the unhasted interval from `Intervals`, which carries every talent and the sheet:
  - `cap = 1 − (1 − before) × floor / interval`
  - Pyroblast at 51% with 2.3 s and a 1.4 s floor: 70.2%.
- **Otherwise, from the hero's reduction alone**:
  - `cap = 1 − (floor / base) / (1 − reduction)`, with the reduction held to 80%.
  - At a 59% sheet this is 51.2%, matching the threshold derived in chat from the user's sessions.
  - This path does not see talents that shorten a single spell beyond the sheet (Sessions 047–051). Where such a talent applies, the real cap is lower than shown.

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
  - Searing Pain at 31% → 47% leaves 19.7%.
  - The pick that reaches the floor has no cap line.
  - Metamorphosis at 10% → 22% leaves 44.7%.
  - All 8 checks fail against `main`'s `CardsNotice.lua` (`1f31019`). The file passes 34408 checks with the change.
- `tests/test_reborn_progression.lua`:
  - The description path gives 70.2% for Pyroblast whatever the sheet says.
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

- Open a level-up with a cooldown rank card. Under "冷却时间 −X%", the line "距冷却上限还差 Y%" should appear.
  - For a spell without a per-spell talent and at a 59% sheet, Y + the skill total after the pick should come to about 51.2%.
- Once the skill total passes that value, no further cooldown line should be offered for the spell.
