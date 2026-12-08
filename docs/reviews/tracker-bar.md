# A bolder progress bar and more room in the run tracker

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `72f80c6`, v1.0.0), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [tracker-simplify](tracker-simplify.md).

## Request

The user found the run tracker too cramped. They asked for slightly more room between its lines and a thicker boss progress bar. The progress bar and the guardian tiles carry the key information. The tiles already read clearly; the bar did not stand out.

## Change

`SurvivorUI/Tracker.lua`:

- New constants for the bar (`BAR_TALL`, `BAR_ABOVE`, `BAR_BELOW`) and for the line spacing (`PITCH`).

| Item | Before | After |
|---|---|---|
| Progress bar height | 6 px | 14 px (`BAR_TALL`) |
| Room above the bar | — | 3 px (`BAR_ABOVE`) |
| Room below the bar | 7 px | 6 px (`BAR_BELOW`) |
| Progress text ("62%", "in 0:43", "Boss up") | 9 pt | 10 pt, inside the bar |
| "Now" cap (original game) | 10 px | 18 px, the bar's height and 4 |
| Line pitch (boss line, next boss, Endless slain, Rift bosses, curses, Rift crystals) | 13 px | 15 px (`PITCH`); each line is still 13 px |

`SurvivorUI/Dial.lua`: the guardian tiles start 6 pixels under the last line (`LINES_GAP`, up from 4), the same as the room under the bar.

`SurvivorUI/Options.lua`: the Run tracker tab's preview uses the same bar, cap, pip centre, line pitch and tile gap.

## Validation

- Lua 5.4: every CI mocked suite and every replay fixture pass. Every changed file passes `luac -p` on 5.4 and 5.1.
- Lua 5.1: `test_reborn_tracker`, `test_guardian_tiles` and `test_reborn_core_ui` pass.
- `tests/test_hud_layout.lua` (Lua 5.1, enUS and zhCN, +0 and +2) passes 137823 checks. Every text, including the long Endless run's Jewelry list, stays on the 720-pixel screen, with no overlap between modules.
- `python3 scripts/validate_addon.py` passes.

## Visual evidence

Host renders of `tests/hud_scenes.lua` with the production addon on the frame stand-in. From left to right: enUS +0, enUS +2, zhCN +0, zhCN +2.

![Campaign: the Rift bar at 62 %, "Lord Kazzak 3/5", the tiles](assets/tracker-bar/campaign-en-zh.png)

![Long Endless run: the bar with the countdown, the Endless lines, the tiles, and the build and Jewelry lists under them](assets/tracker-bar/endless-late-en-zh.png)

## Limitations

- The tracker is about 15 pixels taller in a Campaign, and about 22 in the long Endless scene.
- No in-game capture.

## In-game checklist (pending)

- In a run, the progress bar is clearly thicker, with its percentage or countdown inside it. The lines under it sit a little apart, and the guardian tiles sit below them with the same gap.
