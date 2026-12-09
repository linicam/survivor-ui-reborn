# Rift bosses' plates on a switch of their own

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `ec03318`), no PR.

## Request

Add plates for the rift bosses, on by default.

## Change

Before this, a rift boss's plate followed the bosses' switch (`rift-boss-kind.md`). Now:

- `SurvivorPlates.lua`:
  - A kind of its own, `rift`, for the anchors' `riftBoss` and the unit kind `rift`, also in `AZS_UNITS`' name map. It looks as a boss's plate (`KINDS.rift = KINDS.boss`: purple, the horned skull, in front with the bosses), wears the bosses' drawn mark and shows its debuffs inside like them.
  - Its switch is `show.rift`: on in a new install and in Back to default (`ShowDefault`). Settings version 7 turns it on once for an earlier install; every other kind keeps its choice.
  - `/splates rifts` (or `rift`) turns it on or off; the command list names it.
- `SurvivorUI/Options.lua`, Nameplates: a "Rift bosses" chip after Bosses; the reset confirmation names the rift bosses. Both in Simplified Chinese (`Locale_zh_Options.lua`).
- `README.md`, `README.zh-CN.md`, `REBORN_COMPATIBILITY.md`: the default and the command.

## Validation

- `tests/test_reborn_core_ui.lua`: a new install is version 7 with the guardians', bosses' and rift bosses' plates; version 5 and version 6 settings gain the rift bosses' plates once, the rest as chosen; turned off afterwards, they stay off; a `riftBoss` anchor and a `rift` unit both give the `rift` kind and its own switch.
- All CI mocked suites (`test_reborn_core_ui.lua` also under Lua 5.1), replay fixtures, `test_hud_layout` (Lua 5.1, 137823 checks), `validate_addon.py` on the tree and the ZIP.
- No host renderer draws the options window; the new chip wraps in the existing row of enemy chips (`Kit.PlateChips`).

## Pending in game

- In a rift: the rift boss's plate in purple by default; `/splates rifts` and the Nameplates chip turn it off and on.
- Options, Nameplates, in English and Simplified Chinese: the Rift bosses chip and its tooltip.
