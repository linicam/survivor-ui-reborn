# Lua errors from the language pass over the game UI's spin bars

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `260e605`), no PR.

## Report

In game the client showed "Your AddOns are experiencing a large number of errors". With Lua errors displayed, the error is:

```
...thSurvivorsUI\Libs\LibSpinBar-1.0\LibSpinBar-1.0.lua:745: attempt to index field '?' (a nil value)
```

## Cause

- Line 745 of the game UI's `LibSpinBar-1.0` (`AzerothSurvivorsUI`, 0.8.15, fetched from the game's update manifest) is `SpinBar.GetParent`: `return Bars[self].scaffold:GetParent()`.
- The library's prototype `SpinBar` is a real frame (`CreateFrame("Frame")`). It overrides about sixty stock methods, `GetParent`, `GetObjectType`, `IsShown` and `GetScript` among them, with functions that work only on registered bars. On the prototype itself `Bars[self]` is nil.
- Survivor UI's language pass (`Locale.lua`) walks every frame with `EnumerateFrames` and climbs each one's parents (`Ours`) to find its own. It reaches the prototype, calls its `GetParent`, and the error is raised in the library's file. The pass runs whenever the zone data or the language changes, so the errors pile up. Each one also ended that pass early, leaving the frames after it untranslated.
- `/sui perf`'s frame labels climb parents the same way.
- The error is not from the changes of `9a19d73` or `260e605`; it shows whenever `AzerothSurvivorsUI` is enabled together with Survivor UI.

## Change

- `Locale.lua`: each frame's check runs under `pcall`; a frame that throws is skipped and the pass goes on.
- `Perf.lua`: `GetParent` and `GetObjectType` in the frame labels run under `pcall`.

## Validation

- `tests/test_locale_names.lua`: a frame whose `GetParent` throws, ahead of one of Survivor UI's. The pass completes and reaches the later frame. With the previous `Locale.lua` the test fails with the same message as the game ("attempt to index field '?' (a nil value)").
- Every `tests/test_*.lua` under Lua 5.1 and the CI Lua, the replay fixtures, `validate_addon.py` on the tree and the ZIP.

## Pending in game

- With `AzerothSurvivorsUI` enabled and `/console scriptErrors 1`, play a run through a zone change: no LibSpinBar error.
