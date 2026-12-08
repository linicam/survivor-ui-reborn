# Guardians' and bosses' plates on by default; the range ring's switches

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `e44cc5c`), no PR.

## Request

1. Show the bosses' and lair guardians' nameplates by default.
2. Confirm that the range ring is on by default, and that it and the icons on it (chests, guardians, bosses and the minimap's marks) have separate switches.

## Findings

- Survivor Plates showed no plates by default in this edition (`Settings`, defaults version 5, 2026-12-03): every enemy and friend kind off.
- A final boss's plate follows the boss switch (`SWITCH.final = "boss"`), so it is covered too.
- The range ring on the ground is `rangeWorld`, on by default (`WorldMarks.lua` `DEFAULTS`). The icons on the ring are `worldGuides`, also on by default.
  - `DrawGuides` checks only `worldGuides`.
  - The reader computes the icons' reach (`guideReach`) on its own, whatever `rangeWorld` and `rangeMinimap` are.
  - So the two were already independent; nothing in the code needed changing. Each has its own control: Range ring (World) and World markers (On the ring).

## Change

- `SurvivorPlates/SurvivorPlates.lua`:
  - `ShowNone` becomes `ShowDefault`: the guardians' and bosses' plates on, every other kind off.
  - New settings version 6: an earlier install has the guardians' and bosses' plates turned on once. Every other kind keeps its choice, and `/splates none` (hidden) is untouched.
  - `SurvivorPlates_Defaults` (Nameplates, Back to default) applies the same defaults.
- `SurvivorUI/Options.lua`, `Locale_zh_Options.lua`: the reset confirmation's text in English and Chinese.
- `README.md`: Survivor Plates' default, and an "Unreleased" section in Changes listing what changed since v1.0.0.
- `README.zh-CN.md`: Survivor Plates' default and `/splates none`.
- With an enemy kind on, the client's nameplates are asked for (`EnemiesWanted`), as they were under the original defaults (elites, guardians and bosses on). The rank and file's bars stay hidden.

## Validation

- `tests/test_reborn_core_ui.lua` checks:
  - a new install shows only the guardians' and bosses' plates (version 6);
  - version 4 settings start over;
  - version 5 settings gain the guardians and bosses, other kinds as chosen;
  - a kind turned off afterwards stays off.
- `tests/test_range_ring.lua`, 35 checks: the range ring is on in a new install (its points are asked for with empty settings); new check that with the range ring off the ring's icons still show, the same as with it on.
- All CI mocked suites, replay fixtures, `test_hud_layout` (Lua 5.1, 137823 checks), `validate_addon.py` (tree and ZIP) and `version.py check` pass.

## Pending in game

- Guardian and boss plates show in a new run without changing settings, and elites' and the rank and file's do not.
