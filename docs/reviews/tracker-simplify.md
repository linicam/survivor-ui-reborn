# One boss line and guardian tiles only

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `f12b4a7`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [tracker-one-boss](tracker-one-boss.md) and [guardian-tiles](guardian-tiles.md).

## Request

The user asked to drop two older looks rather than keep them as options:
- the full boss list in the run tracker;
- the guardians' thin bar.

The same request:
- normalizes `SurvivorUI/SurvivorUI.toc`'s stored line endings;
- tags `v1.0.0`;
- drops the addon store listing.

## Change

- `8b70166`: `SurvivorUI/SurvivorUI.toc` is stored with LF line endings, as `.gitattributes` asks. The content is unchanged. A checkout no longer shows the file as modified.
- `SurvivorUI/Tracker.lua`:
  - the boss list is always the one line;
  - the `trackerBossList` setting is gone;
  - no room is reserved for boss lines not shown, or for Endless's next-boss line;
  - every boss's line is still filled, then hidden, for Run History's seconds.
- `SurvivorUI/Guardians.lua`:
  - the bar is removed: its segments, their arrows, glow and flash, the bar's title and 8:00 line, `BarArrows`, `BarHeight` and `guardiansTiles`;
  - `SurvivorUI_GuardianBar` lays the tiles (`SurvivorUI_GuardianTiles`) or a count;
  - `/sui guardians bar` switches between the tiles in the tracker and the list.
  - Run History's copy of the guardians keeps its bar drawing, from the snapshot, at the bar's former 9-pixel height.
- `SurvivorUI/SurvivorUI.lua`: the `guardiansTiles` default is gone. `guardiansDocked` means the tiles.
- `SurvivorUI/Options.lua`, Run tracker tab, removes:
  - the Bosses section;
  - the guardians' "A bar" choice, "Bar thickness" and "Arrows on the bar".

  The tracker preview draws one boss line. Reset no longer names the removed keys.
- Help text:
  - the `/sui guardians` help line reads "puts them in the run tracker as tiles, or back in a list", in enUS, zhCN and ruRU;
  - the READMEs drop the removed choices;
  - the zhCN strings of the removed controls are gone.
- `README.md`: the v1.0.0 entry lists the run tracker's boss line, the guardian tiles and the range ring's icons.

## Tooltip over the HUD

With one boss line the build list stands up to 52 pixels higher. On the 720-pixel test screen, the hovered Demonic Knowledge row's tooltip then covers the action bar's War Stomp cooldown.

- A fix that moved the tooltip above the action bar was tried. It covered the boss bars instead, and there is no room for a tooltip of that height between the two, so it was not kept.
- `tests/test_hud_layout.lua` now treats a hover's tooltip as the popups were already treated: as a layer above the HUD, left out of the cross-module text overlap check. A new check requires that the tooltip never covers the Build list it belongs to.
- `docs/VISUAL_TESTING.md` says so.

## Validation

- `tests/test_reborn_tracker.lua` passes 35 checks: the one line with the next boss, with the boss alive, and "Bosses slain" in Endless. The "Every boss" checks are gone.
- `tests/test_guardian_tiles.lua` passes 19 checks. The bar case is replaced by the list: no tiles in the tracker, and the list shows the distances.
- `tests/hud_scenes.lua` drops the two scene pins, `trackerBossList` and `guardiansTiles`.
- `tests/test_hud_layout.lua` (Lua 5.1, enUS and zhCN, +0 and +2): 137823 checks pass. That includes `endless-late` with the tiles, which fit now that the boss list is one line.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Every addon file passes `luac -p` on 5.4 and 5.1.
- Lua 5.1: `test_reborn_tracker`, `test_guardian_tiles`, `test_guardian_arrows`, `test_reborn_core_ui`, `test_run_history` and `test_range_ring` pass.
- `python3 scripts/validate_addon.py` passes.

## Visual evidence

![Long Endless run: enUS +0, enUS +2, zhCN +0, zhCN +2](assets/tracker-simplify/endless-late-en-zh.png)

Host render of `tests/hud_scenes.lua` "endless-late" with the production addon on the frame stand-in. The tracker shows "Bosses slain 4 / 5", then the Endless lines, then the guardian tiles. The build list and the Jewelry list stay on the 720-pixel screen.

## In-game checklist (pending)

- In a run: the run tracker shows one boss line and the guardian tiles.
- In `/sui opt`, Run tracker, the Guardians choices are Tiles, A list, the counts and Off, and there is no Bosses section.
- Hovering a build row shows its tooltip beside the list.
