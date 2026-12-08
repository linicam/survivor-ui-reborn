# Chests, guardians and bosses on the range ring

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `ab117d5`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number.

## Request

The user asked for markers on the range ring around the character:
- each chest, miniboss (guardian) and boss gets an icon in its direction, with its distance;
- a cursed chest wears a different icon from a plain chest;
- icons whose place on the ring falls in the bottom part of the screen go into a row below the character instead;
- the boundary is adjustable, from the screen's bottom to the character, and starts near a quarter of the screen.

## Native evidence (game 0.8.14)

- `AzerothSurvivorsAPI/Anchors.lua` lists the caches from `AZSCHESTS`. Each anchor carries `cacheKind`: "boss" for a boss chest, "cursed" for the cursed chest, nil for a plain cache.
- The AZSCHESTS field is described in `AzerothSurvivors/Chests.lua`: 0 a cache, 1 the boss chest, 2 the cursed chest.
- The game's own cursed-chest pin uses `Interface\Icons\Spell_Shadow_CurseOfSargeras` (`Chests.lua`, `CURSED_ICON`).
- `AZS_GetWorldAnchors` returns bosses as the kinds `boss` and `finalBoss`, and guardians as `guardianLair` with their occupant unit. `WorldMarks.lua` already reads all of these.

## Change

`SurvivorUI/WorldMarks.lua`, new switch `worldGuides` (on by default):

- `ReadAll` collects, four times a second:
  - every cache present, with its `cacheKind`;
  - every lair that is not empty, at its guardian's place once awake;
  - every boss alive.
- `DrawGuides`, each frame after the range ring:
  - picks those farther than the ring's radius, which is the build's longest reach, else 30 yards;
  - puts bosses first, then the nearest, at most 10.
- For each one it projects two points: the hero, and the spot where the way to the target crosses the ring. It also projects a point 6 yards along that way.
- When the ring spot is on screen and at or above the row line, the icon stands there with its distance under it.
- Otherwise it goes into a row on the line:
  - the row is ordered left to right by screen direction, 40 pixels apart, centred under the hero;
  - the row stays at least 34 pixels under the hero and 26 above the screen's bottom;
  - a small arrow over each icon shows its direction.
- The row line (`worldGuidesLine`) is a share of the way from the screen's bottom (0) to the hero (100), 50 by default. With the hero in the screen's middle, 50 is about a quarter of the screen.
- Icons:
  - plain cache: the chest;
  - boss chest: the chest in gold;
  - cursed chest: the game's curse icon;
  - guardian: the lair skull, orange once awake;
  - boss: the boss skull in the boss colour, orange for the final boss.
- With the switch on, the existing Arrows leave out caches and lairs, and only point at friends who are down. Otherwise both would point at the same chests.

`SurvivorUI/Options.lua`, World markers:
- the switch "On the ring";
- the "Row line" slider, 0 to 100 % in steps of 5;
- a note on what the line does.

`SurvivorUI/Locale_zh_Options.lua` has the zhCN text.

## Validation

- `tests/test_range_ring.lua` has 21 checks (14 new):
  - five icons for the five targets beyond 30 yards, and none for a cache 10 yards away;
  - a cache 60 yards east sits on the ring, 30 yards from the hero, with no direction arrow;
  - the cursed chest has the curse icon, the boss chest is gold, and the guardian and the boss have their icons, each with its distance;
  - row line at 100: the lair and the boss below the hero move to a row 34 pixels under the hero, at x 320 and 360, the lair on the left, each with its arrow;
  - row line at 0: every icon stays on the ring;
  - switch off: no icon.

  The existing check on the ring's 48 points turns the new icons off, because their ring spots are asked from the same anchor.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Every addon file passes `luac -p` on 5.4 and 5.1. `test_hud_layout` (Lua 5.1) passes 142629 checks.
- Lua 5.1: `test_range_ring`, `test_reborn_core_ui` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes.

## Visual evidence

![Ring icons with the row line at 50 % (left) and 100 % (right)](assets/ring-guides/ring-and-row.png)

- This is a host render of `WorldMarks.lua` on the frame stand-in, using the test's flat projection scaled to the screen, not the game's camera.
- The renderer draws textures as boxes, so the icons' art and the row's arrows do not show. The labels show the distances.
- The words in the middle belong to the world markers the stand-in projection places at the hero's spot, not to this change.
- The HUD scenes do not stand in the world-anchor API, so the icons are not in the HUD renders.

## Limitations

- The ring's radius follows the range ring's reach. When the range ring has no reach (no ranged spell), it is 30 yards.
- An icon's place on the ring is the projection of a ground point at the hero's height. On sloping ground it can sit a little off the drawn ring.
- A target beyond the ring but on screen gets both its world marker at its place and an icon on the ring.
- No in-game capture. The camera's projection, the icons' art and their legibility over the world need an in-game look.

## In-game checklist (pending)

- In a run with chests and lairs farther than your range ring: each shows an icon on the ring in its direction, with its distance. A cursed chest shows the curse icon, and a boss chest a gold chest. A boss alive shows the boss skull.
- Turn the camera: the icons move round the ring.
- Icons low on the ring move into a row under the character, each with a small arrow. In `/sui opt`, World markers, move "Row line" between 0 % (all on the ring) and 100 % (everything below the character in the row).
