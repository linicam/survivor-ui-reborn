# Marks on the plates of large enemies

> Superseded: Reborn's client has no plate unit events, so this change had no effect in the game. See [`plate-claim-by-line.md`](plate-claim-by-line.md).

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `06e7bec`), no PR.

## Request

An in-game screenshot (Blackwing Lair, Simplified Chinese client) shows a lair guardian, a large dragon, with its Survivor Plates plate at the middle of the model and Survivor UI's drawn mark (a red cross with its name) far above it, at its overhead point. From many camera angles the mark is out of sight. Lower the marks, or drop them since the plates name these enemies.

## Findings

- The plates and World markers already share the work: an enemy whose plate shows (`SurvivorPlates_PlateShows`) is left to the plate, which wears the drawn mark beside its bar.
- A plate counted as an anchor's only when the anchor's overhead point projected within 24 points (`NEAR`) of the plate. A large model's overhead point stands far above the client's nameplate, so no plate was claimed: the plate drew no mark and World markers drew it overhead. The screenshot shows exactly that.
- Reborn's client names each plate's unit (`NAME_PLATE_UNIT_ADDED`, `C_NamePlate.GetNamePlateForUnit`; the bundled `AzerothSurvivorsUI` uses them, PR-010), and Survivor Plates already keeps each plate's unit id from its GUID for its kind.

## Change

- `SurvivorPlates.lua` `Claim`: an anchor first claims the plate of its own unit, whatever the distance on the screen; only the anchors left are projected and matched by distance, as before. The elite coverage sample counts the anchors claimed either way.
- So a boss's or guardian's mark moves onto its plate as soon as the plate shows, and its overhead mark goes.
- Unchanged: an enemy with no plate shown (beyond the client's 20 yards, or a kind whose plates are off, elites by default) keeps its mark overhead. "Draw the enemies' marks" (World markers) turns the drawn marks off.

## Validation

- `tests/test_reborn_core_ui.lua`: with no unit known, an overhead point 400 points from the plate claims nothing; with the plate's unit known, the plate is claimed, the anchor is not projected, and `SurvivorPlates_PlateShows` hands the enemy to the plate.
- All CI mocked suites (also `test_reborn_core_ui.lua` under Lua 5.1), replay fixtures, `test_hud_layout` (Lua 5.1, 137823 checks), `validate_addon.py` on the tree and the ZIP.

## Pending in game

- A large boss or guardian with its plate shown: its mark beside the plate's bar, none overhead.
