# Marks on the plates of large enemies, second round

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `c04dfe2`), no PR.
- Follows [`plate-claim-by-unit.md`](plate-claim-by-unit.md), whose change had no effect in the game.

## Request

A new in-game screenshot with the build of `c04dfe2` installed (Simplified Chinese client) shows a lair guardian, a large dragon. Its plate is at the middle of the model with the plate's own skull, and Survivor UI's drawn mark, a red cross with the enemy's name, is still far above it at its overhead point. The name appears twice, and the mark is not beside the plate as the previous round said it would be.

## Findings

- The previous round claimed a plate by its unit through `NAME_PLATE_UNIT_ADDED` and `C_NamePlate.GetNamePlateForUnit`. Reborn's client does not have them. It is a 3.3.5a port whose plates are anonymous `WorldFrame` children: the 0.8.8 bundled `AzerothSurvivorsUI` says so in `NamePlatesClassic.lua` and runs only when `C_NamePlate` is absent, and the 0.8.15 `AzerothSurvivorsGame.exe` contains neither string. The listener was never registered, no plate had a unit, and every claim fell back to the overhead distance, as before. PR-010's statement that the bundled UI uses these events described the modern path of that addon, not the path this client runs.
- `AzerothSurvivorsAPI/Anchors.lua` (0.8.15) computes the `overhead` attachment as the unit's position plus its model height. The client seats a plate on the unit's vertical axis: at the overhead point for a man-sized unit (4 points off at most, seen 2026-11-02), and well under it for a dragon. On the screen that axis is the line from the projected feet (`position`) to the projected `overhead` point.

## Change

- `SurvivorPlates.lua` `Claim`: an anchor claims the plate of its name nearest the line from its feet to its overhead point, within 24 points (`NEAR`), one plate each. Only anchors whose name a visible plate shows are projected, two requests each (at most 256 requests a call, the API's limit).
- Removed the unit listener and what fed on it (`plateUnits`, `unitPlates`, `anchorUnits`, the unit branch of `EnemyKind`, the unit id in `SurvivorPlates_Elites`). A plate's kind comes from its claim, then the anchors' names, as it did in the game all along.
- Effect: once a boss's, guardian's or rift boss's plate shows, the plate wears the drawn mark beside its bar and World markers stop drawing the overhead mark with its name, so the name shows once.
- Unchanged: an enemy with no plate shown (beyond the client's 20 yards, or a kind whose plates are off, elites by default) keeps its overhead mark with its name.

## Validation

- `tests/test_reborn_core_ui.lua`:
  - A dragon's feet at y 300, overhead at 900 and plate at 500: the plate is claimed; a plate of the same name 50 points off the line and a plate of another name are not.
  - Only anchors with a plate of their name are projected, two requests each; none when no plate matches.
  - `SurvivorPlates_PlateShows` hands the claimed enemy to the plate.
  - Kinds by name and claim, mixed names, stale claims, rift bosses, and no plate unit listener.
- Every `tests/test_*.lua` under Lua 5.1 and the CI Lua, the replay fixtures, `validate_addon.py` on the tree and the ZIP.
- Plates are not drawn by the host renderer, so there are no renders.

## Pending in game

- A large boss or guardian with its plate shown: the red cross beside the plate's bar, nothing overhead, the name once.
- A crowd of same-named elites with elite plates on: each plate's mark stays on its own enemy.
