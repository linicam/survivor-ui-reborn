# Guardian arrows turn with the camera

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `60cb39d`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It replaces the heading [PR-021](PR-021.md) chose.

## Report

The guardian arrows in the run tracker treated the way the hero walked as straight up. The user asked for straight up to be the way the camera looks.

## Native evidence (game 0.8.14)

- `!AzerothSurvivorsCompat/Compat.lua` defines `GetPlayerFacing` as `return 0` when the client lacks it ("Not in this client yet").
  - `AzerothSurvivorsAPI/Api.lua` builds `AZS_GetPlayerPosition().facing` from `GetPlayerFacing()` first. In Reborn, the facing it reports therefore says nothing about the camera.
  - This probably explains the original PR-021 report, where the arrows kept each lair's map bearing.
- The camera turns on its own: `Controller.lua` says the right stick turns it. No API reports the camera's yaw.
- `AZS_ProjectWorldAnchors` (`AzerothSurvivorsAPI/Anchors.lua`) projects an anchor plus an offset in yards to WorldFrame coordinates. `"player"` is the hero's own unit.
  - `WorldMarks.lua` already projects points beside the hero this way for its edge arrows.

## Change

`SurvivorUI/Guardians.lua`:

- New `CameraWay()`. It projects three points: the hero, 5 yards north and 5 yards east (`PROBE`).
  - The camera's way is the ground direction straight up the screen, `atan2(-nx, ex)`, where `n` and `e` are the screen vectors to the north and east points. Under the camera's tilt, two vectors are needed: north's screen angle alone is foreshortened.
  - It returns nil when the projection API is missing, when any point is not on screen, or when the answer is flat or mirrored (`ex·ny − nx·ey ≤ 0`).
- Straight up is now `CameraWay() or facing`. The way-walked tracker from PR-021 (`Walked`, `STEP`, `JUMP`) is removed.
  - The original game's facing follows the camera (`MapPins.lua`, read in its 0.139), so its fallback stays camera-relative.
- The list, the tracker bar, the Tracker Ring compass and the options' preview all read the same heading (`wanted`, `SurvivorUI_GuardianHeading`), so all four change together.
- The gold highlight now marks a living guardian within 15° of straight up the screen.
- "North up" is unchanged.

`SurvivorUI/Options.lua`, `SurvivorUI/Locale_zh_Options.lua`: the North up description, in both places it appears, now reads "Off: they turn with the camera, straight up the way it looks." In zhCN: "关闭：箭头随镜头转动，正上方即镜头朝向。"

The minimap marker (`MapPins.lua`) still points the way the hero walks. The request covered the guardian arrows only.

## Validation

- `tests/test_guardian_arrows.lua` was rewritten.
  - It stands in a projection with a camera way and a 0.55 tilt, and a game facing fixed at 0 as in Reborn.
  - Checks:
    - Straight up is the camera's way, and walking east does not change it.
    - Turning the camera turns the arrows.
    - A camera looking at the guardian points its arrow straight up and marks it ahead.
    - Off screen, and with a mirrored answer, the game's facing stands in.
    - North up keeps the map bearing and marks nothing ahead.
  - Against `main`'s `Guardians.lua`, 10 of the 12 checks fail.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Every addon file passes `luac -p` on 5.4 and 5.1.
- Lua 5.1: `test_guardian_arrows`, `test_reborn_diagnostics`, `test_hud_layout` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.
- No visual change. The arrows' art, size and placement are untouched; only their angle differs.
- Lua 5.0: `Draw` reaches one upvalue fewer than before (`CameraWay` in place of `Walked` and `walked`).

## Limitations

- While the hero or either probe point is off screen, such as when spectating a friend, the game's facing stands in. In Reborn that facing is 0, so the arrows show the map bearing until the hero is back on screen.
- The heading is read at the list's 10 Hz refresh. A fast camera turn is followed within a tenth of a second, and the arrows' smooth turn covers the step.

## In-game checklist (pending)

- In a run with the guardians shown, turn the camera. Each arrow should turn so that up is where the camera looks, whichever way the hero walks or faces.
