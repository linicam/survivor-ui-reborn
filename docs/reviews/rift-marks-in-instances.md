# Rift marks in dungeons and raids

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `25696ba`), no PR.

## Report

In the Black Temple (`shadowmoon`, map 564, Heroic V, session `2026-12-09-182122-104`, build `25696ba`) the rift portal stood on the screen. Neither the game's minimap nor Survivor UI's range ring marked it.

## Findings

- The game sent the sealed portal once, at 478 s: `AZS_RIFT.m = "p:-0.06739:-0.23075"`.
- These are shares of the zone's map. The zone's content (`tbc/zones/shadowmoon.toml`) says the raid lies off its map: `map_bounds = [1150.0, 366.67, 950.0, 427.08]`, WorldMapArea's left, right, top and bottom.
- Inverted with those bounds, the portal stands at world (1070.7, 1202.8), 61 yards from the Ata'mal Terrace arena's centre (1010, 1200, radius 75). So the shares are sound.
- The game's `Rift.lua` places marks from the hero's map position (`AZS_MinimapView`), and an instance gives none. So the game's minimap shows nothing there.
- Survivor UI's ring did the same, from `SurvivorUI_HeroPlace`. It also read the shares through `Share`, which drops negative values (it was written for the original game's percentages). A portal off the map was lost even outdoors.

## Change

- `MapPins.lua`:
  - `SurvivorUI_RiftPlaces` turns each rift mark into a world point. It uses a cache or lair the game gives both on the map and in the world, and the map's yards (`AZS_ZONE.mw`/`mh`, else the span the pins work out). Shares are read as they come, outside 0 to 1 too.
  - The minimap gets rift pins (portal, goblin treasury, crystal, in the game's icons) wherever the hero has no map position, so where the game's minimap draws none. Elsewhere the game's own marks stay, with no duplicates.
- `WorldMarks.lua`: the ring's rift marks come from `SurvivorUI_RiftPlaces`, measured from the hero's world position, which the game gives in raids too.
- `Locale_zh.lua`: the pins' titles (裂隙传送门, 地精宝库, 裂隙水晶).

## Validation

- `tests/test_range_ring.lua`:
  - The real `RiftPlaces` on the Black Temple's numbers. A lair at (505, 172) and the portal's shares give (1070.66, 1202.79).
  - No marks, or no place known both ways, give none.
  - The ring test now stubs the new helper.
- Every `tests/test_*.lua` under Lua 5.1 and the CI Lua, the replay fixtures, `validate_addon.py` on the tree and the ZIP.
- The minimap pins are not rendered on the host.

## Pending in game

- A rift in the Black Temple: the portal on the range ring, and a portal pin on the minimap (on its rim when far).
- An outdoor zone: the game's own minimap marks as before, no second pin.
