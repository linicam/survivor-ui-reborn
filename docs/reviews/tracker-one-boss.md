# One boss line in the run tracker

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `808d569`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [guardian-tiles](guardian-tiles.md).

## Report

The user asked for a simpler boss display in the Classic tracker. Keep the shared progress bar. Under it, show only the current boss: its name and its place among the zone's bosses, such as "奥能金刚 1/5". Drop the line for every boss.

## Change

`SurvivorUI/Tracker.lua`, `Draw`:

- New setting `trackerBossList`. The default (nil) is one line; `"all"` keeps a line for every boss, as before.
- One line shows:
  - the boss alive, else the next boss due;
  - its name followed by its place in the schedule and the schedule's length ("Lord Kazzak  3/5");
  - on the right, what that boss's line showed before: its health while alive (or the health fill with Boss health on), and the Rift % or countdown while next.
- With no boss alive or due, such as after the victory and in Endless, the line reads "Bosses slain" with how many of the zone's bosses fell ("1 / 2").
- Every boss line is still filled, then hidden. `FillBossLine` records the second each boss fell, and Run History reads those seconds (`SurvivorUI_TrackerSnapshot`), so history keeps its full boss list.
- One line keeps no room for bosses not shown. It also keeps no empty line for the next boss, as Compact already does.
- The progress bar, the Endless lines, Rift bosses, curses and Rift crystals are unchanged.

`SurvivorUI/Options.lua`, Run tracker tab:

- A new Bosses section, with the choices The current one and Every boss, above Boss health.
- The preview draws one line the same way:
  - the boss alive, else the next, with its place;
  - "Bosses slain" with the count once none is left.
- Reset clears `trackerBossList`.

`SurvivorUI/Locale_zh_Options.lua`: the section and its choices in zhCN. "Bosses slain" was already translated (击杀首领).

`README.md`, `README.zh-CN.md`: the tracker's description.

The Tracker Ring look is unchanged: its boss marks already sit on one ring.

## Validation

- `tests/test_reborn_tracker.lua` (37 checks, 3 of them new) runs these cases in a Reborn Campaign then Endless, with "First" slain and "Last" due:
  - the default shows "Last  2/2", and "First" is absent;
  - with First alive, "First  1/2" shows and "Last" is absent;
  - "Every boss" shows both lines and no place;
  - in Endless, one line reads "Bosses slain" and "1 / 2";
  - "Every boss" keeps the Campaign rows.

  Against `808d569`, the three one-line checks fail.
- `tests/test_hud_layout.lua` (Lua 5.1, enUS and zhCN, +0 and +2): 142629 checks pass.
  - The `build-hover` scene keeps every boss line (`trackerBossList = "all"`). See Limitations.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Every addon file passes `luac -p` on 5.4 and 5.1.
- Lua 5.1: `test_reborn_tracker`, `test_guardian_tiles`, `test_reborn_core_ui`, `test_reborn_compat` and `test_run_history` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.

## Visual evidence

Host renders of `tests/hud_scenes.lua` with the production addon on the frame stand-in, drawn by `scripts/render_frames.py`. From left to right: enUS +0, enUS +2, zhCN +0, zhCN +2.

![Campaign, the next boss by Rift %: "Lord Kazzak 3/5", 62%](assets/tracker-one-boss/campaign-en-zh.png)

![A boss alive with a Rift boss: "Lord Kazzak 3/5", 71%, then "Gluth (Rift)"](assets/tracker-one-boss/bosses-en-zh.png)

The options page does not paint on the host stand-in. Its preview is not rendered here.

## Limitations

- The tracker is up to 52 pixels shorter, so what hangs under it moves up. In `build-hover` on the 720-pixel test screen, the Demonic Knowledge tooltip would then cover the action bar's War Stomp cooldown number while it shows. The scene keeps every boss line, and the case is recorded here. The tooltip only shows on hover.
- A boss's place is its row in the schedule (`AZS_SCHEDULE`), the zone's bosses in order, as the "Every boss" lines list them.
- No in-game capture.

## In-game checklist (pending)

- In a Campaign: under the progress bar there is one boss line, the boss due with its place ("1/5"), then the boss alive with its health. After the victory and in Endless, "Bosses slain" shows with the count. In `/sui opt`, Run tracker, Bosses, Every boss brings back the full list.
