# Guardians as tiles in the run tracker

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `1ad95e0`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [guardian-camera-heading](guardian-camera-heading.md).

## Report

The user found the guardian arrows in the run tracker too small and without a distance. They shared a reference: a row of square tiles, each with a green arrow and the distance under it ("119 yd").

## Evidence

- A new install shows the guardians in the run tracker as the bar (`SurvivorUI.lua` `DEFAULTS`: `guardiansDocked = true`).
  - The bar is a 9-pixel stretch a lair, with a 12-pixel arrow (15 for the nearest) and no distance. That matches the report.
- The Tracker Ring's compass (`Dial.lua`) already draws what the reference shows:
  - a tile a lair, green-edged while its guardian is up;
  - an arrow and "N yd" under it;
  - orange with its health in a fight;
  - grey with a red emptying clock while slain.
- The compass is only shown in the Tracker Ring look. The Classic lines had no tile view.

## Change

`SurvivorUI/Dial.lua`:

- The compass's tiles belong to a set with its own parent:
  - the dial's compass (`S.compass`);
  - the Classic lines' tiles (`S.lines`).
- `LayTiles` lays a set's tiles, and `TurnTiles` turns its arrows each frame. Both are the former `Compass` and `OnUpdate` code, unchanged apart from the set.
- New `SurvivorUI_GuardianTiles(tracker, y)` lays the Classic lines' tiles under the bosses at the tracker's width, always with the distance. With no tracker, it hides them.
  - Their parent frame turns their arrows every frame, as the dial does its own.
- Tall tiles are 32 pixels high, down from 34. The arrow is 11 from the top and the distance 7 from the foot. Both the Ring and the tracker use this size.
  - The Classic lines' tiles start 4 pixels under the last line (`LINES_GAP`), as close as the lines sit. The Ring keeps its 8.

`SurvivorUI/Guardians.lua`:

- A new way, Tiles (`guardiansTiles`): in the tracker, without a count, `SurvivorUI_GuardianBar` hides the bar and returns `SurvivorUI_GuardianTiles(head, y)`.
  - Every other way hides the tiles.
  - The Tracker Ring look still gives way to its own compass.
- `/sui guardians bar` sets `guardiansTiles = false`, so it brings the bar.
- The `/sui guardians north` message now reads "turn with the camera", following `3bef1dc`.

`SurvivorUI/SurvivorUI.lua`: `DEFAULTS` adds `guardiansTiles = true`.

- Defaults fill only unset keys. A saved profile that has never chosen Tiles therefore gets them on its next load, whether it showed the bar or not.
  - The bar, the list and the counts stay one click away in the options.
  - Choosing the bar stores `false`, so it holds.
- Profiles on the list or a count keep it: the list has `guardiansDocked` off, and a count comes first.

`SurvivorUI/Options.lua`, Run tracker tab:

- "Tiles" is the first of the Guardians choices, and the section's description explains it.
  - `TR.Way` reads `tiles` from `guardiansDocked` and `guardiansTiles`. `TR.SetWay` stores `guardiansTiles` for every choice.
  - Reset restores Tiles.
- The tab's preview draws the tiles with the Tracker Ring tab's own tile preview (`DL.Compass`, now `TR.Tiles`), always with the distance.
  - `DL.Compass` takes whether to show the distance and the gap above, and returns its foot.
  - The preview's word pool moved into `TR.Begin`, so the tracker tab clears it on every paint.
- `Kit.NarrowSegments` moved next to `Kit.Segments`, unchanged, and now also narrows the seven Guardians choices to the page.
  - Measured with the shipped font metrics: enUS at 12 point is 524 pixels in a 516-pixel row; zhCN is 376.

`SurvivorUI/Locale_zh_Options.lua`: "Tiles" is "方块", and the description has its zhCN text.

`README.md`, `README.zh-CN.md`: the guardians' tiles default, and "turning with the camera" for `/sui guardians north`.

## Validation

- New `tests/test_guardian_tiles.lua` (in CI) loads `Tracker.lua`, `Guardians.lua` and `Dial.lua` on the frame stand-in. It uses a projection camera and three lairs: 60 yards north, 80 east, and one empty with 47 s left. It checks:
  - three tiles in the tracker, reading "60 yd", "80 yd" and "0:47";
  - an arrow on the living lairs and none on the empty one;
  - the bar's title gone;
  - each arrow's sheet cell matching `SurvivorUI_GuardianAngle`;
  - one 16 ms frame after the camera turns, the arrow turned;
  - the bar chosen: no tiles and the bar's title back;
  - a count: no tiles;
  - Tiles again;
  - the Tracker Ring look: the Classic lines' tiles hidden and the compass's own three shown, then back;
  - the guardians off: none.

  On `main`, the first nine checks fail and the script stops with an error.
- `tests/hud_scenes.lua`: the scene's AZSRUN carries `px` and `py`, and the lairs carry world `x` and `y`, as AZSLAIRS sends them. The renders therefore show distances.
- `tests/test_hud_layout.lua` (Lua 5.1, enUS and zhCN, +0 and +2): 150437 checks pass.
  - The `endless-late` scene, the tallest stack, keeps the bar (`db = { guardiansTiles = false }`). See Limitations.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Every addon file passes `luac -p` on 5.4 and 5.1.
- Lua 5.1: `test_guardian_tiles`, `test_guardian_arrows`, `test_reborn_tracker`, `test_reborn_core_ui`, `test_reborn_diagnostics` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.

## Visual evidence

![The run tracker's campaign scene with the guardians as tiles: enUS and zhCN, +0 and +2](assets/guardian-tiles/tracker-tiles-en-zh.png)

- Host render of `tests/hud_scenes.lua` "campaign" with the production `Tracker.lua`, `Guardians.lua` and `Dial.lua` on the frame stand-in, drawn by `scripts/render_frames.py`. From left to right: enUS +0, enUS +2, zhCN +0, zhCN +2.
- The stand-in draws the arrow sheet whole, as a square, because it ignores `SetTexCoord`. The arrow's cell is checked by `test_guardian_tiles.lua` instead.
- In the scene, the second lair is `awake` but unhurt, so its tile is orange with an arrow and a distance, as Reborn reports every spawned guardian. The fourth lair's `slain` is not a Reborn state, so it shows as up.
- The options page does not paint on the host stand-in. The Run tracker tab's preview reuses the Tracker Ring tab's tile drawing and is not rendered here.

## Limitations

- The tiles take 9 pixels more than the bar: 4 + 32 against 6 + 12 + 9.
  - In `endless-late` at +2 on the 720-pixel test screen, the build and jewelry list hung under the tracker had 5 pixels to spare. With Tiles, its last jewelry row would fall off that screen. The scene keeps the bar, and the case is recorded here.
  - The client's UI is about 768 pixels tall at scale 1. A long Endless run with large text and a full jewelry list is the case to watch. The tracker's Size or the bar are the remedies.
- Run History's copy of the tracker's guardians is still the bar's, as it was for the bar.
- No in-game capture. Arrow turning in the client follows the camera code from `3bef1dc`, which awaits its own in-game check.

## In-game checklist (pending)

- In a run with lairs, after installing: the run tracker shows a tile a lair under the bosses. Each tile has an arrow toward its guardian and the distance under it; a slain lair has a red clock and its wait. Turning the camera turns the arrows. A profile on the bar switches to Tiles on its own; one on the list or a count keeps it.
