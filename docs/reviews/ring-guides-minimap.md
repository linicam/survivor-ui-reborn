# The range ring marks what the minimap marks

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `e231adc`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [ring-guides](ring-guides.md).

## Requests

- Put the goblin treasury on the ring.
- Put the rift altar on the ring.
- Mark on the ring everything the minimap marks.
- Remove the direction marks that are not on the ring, at least the guardians'.
- Targets behind the camera did not show in the bottom row. The user then saw them in the row, but centred.
- Each row icon should stand where the line from the hero through its ring spot meets the row line.

## Native evidence (game 0.8.14)

- `AzerothSurvivors/Rift.lua` reads `AZS_RIFT.m` as "kind:mx:my" marks split by "/", on the zone's map:
  - `p`: the sealed portal;
  - `o`: the open portal;
  - `v`: the goblin treasury's portal;
  - `c`: a crystal.

  It draws them on the minimap with `Spell_Arcane_PortalIronForge`, `INV_Misc_Coin_02` and `INV_Misc_Gem_Amethyst_02`.
- `AzerothSurvivors/Chests.lua` places the caches from their map coordinates against the hero's map position and the zone map's yards (`AZSZONE` `mw`, `mh`).
- `AzerothSurvivors/Revive.lua` marks friends down on the minimap. `Lairs.lua` marks the lairs, with an arrow on the rim.
- `AzerothSurvivors/Ping.lua` describes pings on the field. Their fields were not captured, so they are not on the ring yet.

## Change

`SurvivorUI/WorldMarks.lua`:

- New ring targets, beside the caches, guardians and bosses:
  - friends down, as a gold cross, from `AZS_GetDownedPartyMembers`;
  - the rift's marks, with the game's own icons: the altar, the open portal, the goblin treasury and a crystal.
- Each rift mark is placed in the world from its map coordinates:
  - the offset is the map difference times the zone map's yards (`AZS_ZONE.mw`, `mh`), as `Chests.lua` does;
  - without those yards, it uses `MapPins.lua`'s span;
  - the offset is taken from the hero's map position and world position, read at the same moment.
- The ellipse of arrows round the hero is removed, together with the World markers option "Arrows" (`worldArrows`). It pointed at caches, lairs and friends down out of sight; the ring now does so.
- The row:
  - a target whose ring spot is below the row line, or out of sight (for example behind the camera), stands where the line from the hero along its direction meets the row line;
  - its direction on screen comes from a point 2 yards toward it, which is on screen even behind the hero;
  - a direction that points up and off the screen meets the screen's top instead;
  - a horizontal direction meets the row line at the screen's side;
  - icons stay 20 pixels inside the screen's sides;
  - two icons closer than 34 pixels are moved apart, from the left.
- Friends down and bosses come first, then the nearest; at most 12.
- A bug found while testing: `SurvivorUI_HeroPlace and SurvivorUI_HeroPlace()` keeps only the first return value. It now calls the function on its own, so the second value is kept.

`SurvivorUI/Options.lua` and `Locale_zh_Options.lua`:
- the "Arrows" option is gone;
- the "On the ring" and "Row line" notes now name what the ring marks and how the row is placed, in English and zhCN.

## Validation

- `tests/test_range_ring.lua` has 24 checks:
  - no old arrow is shown;
  - row line at 100 %: the lair straight down the screen is at x 340, and the boss down to the right is at x 374, where their directions meet the line;
  - the goblin treasury's portal, 50 yards north on the map, shows the game's coin and "50 yd";
  - a mark kind the game does not name is left out;
  - a friend down shows the gold cross and "90 yd".

  Against `e231adc`, the four checks for row placement, the treasury, an unnamed mark kind and the friend down fail. The old check on the arrows' hero point is gone with them.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Lua 5.1: `test_range_ring`, `test_reborn_core_ui` and `test_reborn_compat` pass.
- `test_hud_layout` (Lua 5.1) passes 137823 checks.
- `python3 scripts/validate_addon.py` passes. Every addon file passes `luac -p` on 5.4 and 5.1.

## Visual evidence

![Ring icons with the row line at 50 % (left) and 100 % (right)](assets/ring-guides-minimap/ring-and-row.png)

- Host render on the frame stand-in, with a flat projection, not the game's camera.
- The renderer draws textures as boxes. The labels give the distances.
- At 100 % the icons under the hero stand where their directions meet the line, moved apart where they would touch.
- "Friend" at the bottom is the friend's own world marker.

## Limitations

- Pings are not on the ring.
- A rift mark needs the hero's map position. On a map without one, where the game sends -1, the mark is not shown.
- No in-game capture. The camera's projection, behind-the-camera answers and icon legibility need an in-game look.

## In-game checklist (pending)

- With the rift's altar, its open portal or the goblin treasury beyond the ring: each shows on the ring with its icon and distance.
- A friend down out of reach shows a gold cross on the ring.
- The ellipse of arrows round the character is gone.
- Turn the camera so a chest is behind it. Its icon stands on the row line where the line from the character toward it meets the row line, not in the middle.
