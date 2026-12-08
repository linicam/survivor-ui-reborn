# Ring icons off the screen stand where the hero's line leaves it

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `379ba95`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [ring-guides-minimap](ring-guides-minimap.md).

## Report

The user's screenshot showed a guardian's icon centred under the hero, with a small arrow over it. The goblin treasury was missing from the ring. Targets behind the camera were bunched in the middle of the bottom row.

The user confirmed that the installed build was not `379ba95`. In the screenshot, the row is the one from `v1.0.0` (`72f80c6`), centred with an arrow, and the goblin treasury arrived only in `379ba95`.

The screenshot also shows a close camera. The range ring, a dotted arc on the right, lies mostly off the screen, so the ring spots of targets ahead and to the sides are off the screen too, not only those below.

The user asked for no arrow: an icon's place on the line from the hero should show its direction.

## Change

`SurvivorUI/WorldMarks.lua`, `DrawGuides`:

- The room is the screen less 24 pixels at its sides and top, above the row line.
- An icon whose ring spot is in the room stands on the ring, as before.
- Any other icon stands where the line from the hero along its on-screen direction leaves the room. This covers a spot off the screen, behind the camera, or under the row line.
  - Down, the icon lands on the row line, kept at least 34 pixels under the hero.
  - Up, it lands on the top edge; to the sides, on the side edges.
  - The direction comes from a point 2 yards toward the target.
  - On one edge, two icons closer than 34 pixels are moved apart along that edge.
- The arrow over an icon is gone, together with its texture. The icon's place shows the direction.
- The deciding line and the landing line are separate. A ring spot is in the room while it is above the row line itself. An icon heading down lands on that line, or 34 pixels under the hero if that is lower, so at 100 % it never lands on the hero.
- No `math.huge`, which Lua 5.0 lacks.

`SurvivorUI/Options.lua` and `Locale_zh_Options.lua`: the "Row line" note describes the edge placement, in English and zhCN.

## Validation

- `tests/test_range_ring.lua` has 28 checks. The projection stand-in can now put every point more than 20 yards from the hero off the screen, as with a close camera. With the hero at 340,300 on a 1280 by 720 screen:
  - a cache to the right lands at 1256,300;
  - a boss chest to the left lands at 24,300;
  - the cursed chest above lands at 340,696;
  - the lair straight below lands at 340,266;
  - the boss below and to the right lands at 374,266.

  Against `379ba95`, these five checks fail.
- The earlier checks still pass: the icons on the ring, the row at 100 %, the goblin treasury, a friend down, and the option turned off.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Lua 5.1: `test_range_ring` and `test_reborn_core_ui` pass. `test_hud_layout` (Lua 5.1) passes 137823 checks.
- `python3 scripts/validate_addon.py` passes. Every addon file passes `luac -p` on 5.4 and 5.1.

## Pending

- The user will test `379ba95`'s successor in the game and upload a session. Check:
  - the session's `addonCommit`;
  - that the goblin treasury shows when its portal is open (`AZS_RIFT.m` kind `v`);
  - that icons off the screen stand at the edges in their direction.

## In-game checklist (pending)

- With the camera close, so the range ring runs off the screen: a target ahead shows at the screen's top edge, one to the side at that side's edge, and one behind on the row line, each along the line from the character toward it, with no arrow.
- With the goblin treasury's portal open beyond the ring: its coin icon shows on the ring or at the edge.
