# Ring icons for what is within the ring but off the screen

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `553dcac`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [ring-guides-size](ring-guides-size.md) and [ring-guides-edges](ring-guides-edges.md).

## Report

With a high camera, close to looking straight down, the range ring's far side leaves the screen. A chest, guardian or boss can then be within the ring yet out of sight. The ring's icons covered only what lay beyond the ring, so nothing pointed to it. The maintainer saw this at the top of the screen.

## Rule (agreed with the maintainer, 2026-12-14)

A target gets an icon when it is beyond the ring, or within it and off the screen:
- where the way to it crosses the ring inside the room (the screen less its margins, above the row line), the icon stands there, as before;
- else, at the room's edge where the line from the hero toward it leaves the room, as before. Upward that is the screen's top edge.

"On the screen" is the game's own projection of the target's spot: `onScreen` with a place. A target under the row line but on the screen counts as seen and gets no icon.

A target within the ring and off the screen always takes the edge: its spot on the ring lies further along the same line, so it is off the screen too.

## Change

`SurvivorUI/WorldMarks.lua`, `DrawGuides`:
- Targets split into those beyond the ring and those within it (a target exactly at the hero is skipped: it has no way).
- The first projection call asks for the hero's spot and the own spot of each target within the ring. Those off the screen join the ones beyond.
- The sort (friends down, bosses and the rift's marks first, then the nearest), the `GUIDE_MOST` cap and the placement are unchanged. The second call asks for each chosen target's spot on the ring and its way, as the one call did before.

`SurvivorUI/Options.lua` and `Locale_zh_Options.lua`: the "On the ring" note says "beyond your range ring or off the screen".

## Code quality review

- **Reused.** The candidate list, the priority sort, the cap, the edge placement and the spreading along an edge are the existing ones; the in-ring targets only feed the same list.
- **Efficiency.**
  - The in-ring targets are projected before the cap. On-screen ones do not take slots from targets beyond the ring.
  - The cost is a second projection call per frame, with one point per target within the ring (a few). The ring itself asks for 48 points per frame.
  - With no target at all, no call is made, as before. With targets only within the ring, all on the screen, the first call is made and the second is not.
- **Kept as is.** The `state == "onScreen" and x` test stays inline. The file writes it that way about a dozen times, and a helper for this change alone would be a file-wide refactor.

## Validation

- `tests/test_range_ring.lua`: 50 checks pass on Lua 5.1 and 5.4.
  - The stand-in's "far off the screen" switch became a distance, so a high camera can be modelled.
  - New checks:
    - with a high camera, a chest 15 yards up within the ring stands at the top edge;
    - one 14 yards down stands on the row line;
    - one 10 yards off and on the screen gets no icon;
    - seven icons in all;
    - with the camera close in, those within the ring and on the screen get none.
  - Against the previous `WorldMarks.lua`, 3 of these fail.
- Every `tests/test_*.lua` passes on Lua 5.1.5 and Lua 5.4, `test_hud_layout.lua` included (5.1).
- Every replay fixture passes, as do the four PowerShell tests that run off Windows.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.

## Visual evidence

![Before (left) and after (right), high camera](assets/ring-guides-camera/before-after.png)

- Host render of `WorldMarks.lua` on the frame stand-in, before and after, from the same scene.
  - The projection is flat and stretched (10 px a yard across, 18 up), so the ring's top and bottom are off the screen; the hero is at 640, 300.
  - The renderer draws textures as boxes and leaves additive glows out.
- Targets:
  - a chest 26 yards up, within the ring and off the screen: missing before, at the top edge after;
  - a guardian 22 yards off, on the screen: its own world marker ("Ironbound 22 yd"), no ring icon, in both;
  - a boss 60 yards east and the cursed chest 71 yards off: on the ring, in both.

## In-game checklist (pending)

1. **High camera.** Zoom out until the ring's far side leaves the top of the screen, with a chest or guardian ahead within the ring.
   - Expected: its icon at the top edge, toward it, with how far. Walking until it comes onto the screen, the icon goes and its own world marker remains.
   - Evidence: a screenshot with the icon at the top.
2. **Normal camera.** Nothing changes: what is within the ring and seen has no ring icon. No evidence needed unless it does.
