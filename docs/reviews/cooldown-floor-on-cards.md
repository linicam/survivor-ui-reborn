# Cooldown floor on the card's skill total line

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `d4e14f0`), no PR
- Topic report: there is no PR number under the direct-to-main workflow

## Request

On a Classic skill card, the line SurvivorUI adds under a cooldown change ("Skill total 2.3 → 2 s", zhCN "最终效果 2.3 → 2 秒") should end with the limit in parentheses. The card's own line ("Cooldown −13%") stays as the game writes it.

## What the line shows now

- `Skill total 2.3 → 2 s (floor 1.4 s)`
- zhCN: `最终效果 2.3 → 2 秒（下限 1.4 秒）`

The limit is stated in seconds, the line's own unit. Seconds have a floor rather than a cap: no card, talent, gear or haste takes a cooldown below 20% of the spell's base (`AZS_CAPS.cdr` 80, as recorded in `RebornSpellReference.lua`). Soul Fire (1 s) and Divine Shield (12 s) have higher minimum intervals from the class content, and those are used instead.

A cooldown line's percent total ("Skill total 43% → 51%") is never shown: `CardsNotice.lua` drops it when no seconds are known. So a percent cap ("cap 51.2%") would have had no line to sit on. The percent cap still follows from the formula in the chat answer (`1 − 0.2 / (1 − hero reduction)`).

## Change

- `SurvivorUI/RebornDamage.lua`
  - `CooldownFloor(key)` holds the floor rule already inside `Intervals`: 20% of the base from the public Data API, or the spell's minimum interval when that is higher.
  - `Intervals` uses it, so its behavior is unchanged.
  - The rule is exposed as `SurvivorUI_RebornDamage.CooldownFloor`.
- `SurvivorUI/CardsNotice.lua`
  - The floor is appended when a cooldown row (`c`) takes its seconds from a cooldown result and the spell's base cooldown is known. Otherwise the line is unchanged.
  - If the line with the floor is wider than the card, the parenthesis starts the next line instead of wrapping inside it.
- `SurvivorUI/Locale_zh.lua`: `{1} (floor {2} s)` → `{1}（下限 {2} 秒）`.

## Validation

- `tests/test_card_layout.lua`:
  - The card scene now loads the real `RebornSpellReference.lua`.
  - New checks, in both locales and at both text sizes:
    - Pyroblast reads `2.3 → 2 s (floor 1.4 s)` (7 s base).
    - Ice Barrier's cooldown line reads `11 → 9.6 s (floor 3 s)` (15 s base).
  - All 8 new checks fail against `main`'s `CardsNotice.lua`; the test file passes 34152 checks with the change.
- Lua 5.4: every CI mocked suite and every replay fixture passes.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_card_layout`, `test_reborn_progression` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the ZIP validates.

## Visual check

Host renders of the production `CardsNotice.lua` on the native 0.8.3 card stand-in, with Noto fonts rather than the client's. The scene is "Haste, area, duration and absorb" plus "Haste above the floor".

- [zhCN, normal text](assets/cooldown-floor-on-cards/cards-zhCN-normal.png)
- [zhCN, text +2](assets/cooldown-floor-on-cards/cards-zhCN-large.png)
  - The second Pyroblast card's floor moves to its own line. Before the fix, only the closing parenthesis wrapped.
- [enUS, text +2](assets/cooldown-floor-on-cards/cards-enUS-large.png)

## In-game checklist (pending)

- Open a level-up with a cooldown rank card for a spell whose seconds the card shows. The "最终效果 … 秒" line should end with "（下限 X 秒）", where X is 20% of the spell's base cooldown.
