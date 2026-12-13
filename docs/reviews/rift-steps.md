# The rift's steps in the run tracker

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `56a920c` ([unlisted bosses report](unlisted-bosses.md)).

| Round | Commit | CI |
| --- | --- | --- |
| 1: the rift line tells the step left after the crystals; rift state changes recorded | the commit carrying this revision | its own run |

## Request

The maintainer asked whether the progress to the rift boss can be read. If it can, the tracker should show it once the rift crystals are in.

## What the client has

`AZS_RIFT` (the game's `Rift.lua`, `AZSRIFT` line) carries four fields: `st`, `got`, `need` and `m` (map marks).

The states, from the private recordings to 2026-12-10 (881 rift snapshots, diagnostics repository `81c0fc6`):

| `st` | `got/need` seen | Meaning |
| --- | --- | --- |
| `off` | 0/4 | No rift this run |
| `wait` | 0/4 | Crystals not out yet |
| `seek` | 0/4 to 4/4 | Finding crystals; at 4/4 the portal is still to come (the game's "All rift crystals gathered! The rift portal will tear open soon.") |
| `sealed` | 1/4, 3/4, 4/4 | The portal stands; it can come before the crystals are in ("Gather the rift crystals to open it") |
| `open` | 4/4 | Summoning (the mode's `emerge_seconds`, 6 s) |
| `boss`, `done` | 4/4 | The rift boss is out; over |

**When the portal comes is not sent.** The standard mode (embedded in the 0.8.17 game executable) sets the time: the portal opens at a drawn share of the run, `portal_share = [0.25, 0.55]`, "counted on the bosses' minutes the rift bar has reached", never before `portal_earliest = 120` s. The drawn share stays on the server.

The rule is also not confirmed by the recordings. Reading "the bosses' minutes" as the schedule minute the rift bar has reached, several runs show `seek` at 4/4 with four of five bosses past (a share near 0.8). The snapshots are taken only at boss transitions, too sparse to say whether that reading, a later tuning or something else explains it.

So no time or percentage is shown: anything shown would be invented.

## Change

`Tracker.lua`, the rift line:
- The crystals' count (`Rift crystals  3 / 4`) shows while `got < need`, as before, but not for `st = "off"`. Such a run showed "0 / 4" before.
- Once `got >= need`, the line names the step left. Each step comes from `RIFT_STEPS` by `st`:
  - `seek`: Rift boss, Portal coming (等待传送门);
  - `sealed`: Enter the portal (进入传送门);
  - `open`: Summoning (召唤中).
- At `boss` and `done` the line goes. The rift boss's own tracker line (`SurvivorUI_RebornRiftBosses`) takes over.
- The line also goes once `AZS_RIFT` is gone. It used to keep its last text.

`RebornDiagnostics.lua`: the `boss_transition` key gains the rift's state and crystal count, so each change records `AZS_RUN` and `AZS_RIFT` as a boss transition does.
- This reuses the existing 2-second observation and record. There is no new event type.
- Those records are what the portal rule can be fitted from.

Documentation:
- `REBORN_COMPATIBILITY.md`: a row for `AZS_RIFT.st`, `got`, `need`.
- `DIAGNOSTICS.md`: "Rift steps".
- `CHANGELOG(.zh-CN).md`: an entry.

## Code quality review

The diff was reviewed after the tests passed, for concision, efficiency and reuse:
- **Reuse.**
  - The line is the tracker's existing `riftLine` (a `BossLine`), with its colors and place.
  - The rift boss itself stays with the existing rift boss lines.
  - The recording extends the existing `boss_transition` key instead of adding an observer or event type.
- **State.** No new state is kept. The tracker reads `AZS_RIFT` at draw time, as before. `RebornCompat.lua`'s `portalState` (rift boss generations) was not needed for this.
- **Efficiency.** One table lookup and two comparisons per draw. One short string concatenation per 2-second tick.
- **Simplified during the review.** The render scene first also gave the portal a map mark (`m`). The scene has no minimap, so the mark drew nothing; it was removed.
- **Kept as is.**
  - The step texts pass through a table (`RIFT_STEPS`), not literals at the call. One `SurvivorUI_T(step)` call replaces three branches.
  - The Chinese words are in `Locale_zh.lua` and checked by the tracker test.

## Renders

Production renderer on the host stand-in, the whole addon (Lua 5.1), synthetic state: the "campaign" scene with `st = "sealed"` at 4/4. Noto substitute fonts; not client captures.

- enUS: [normal](assets/rift-steps/tracker-enUS-normal.png) · [+2 text](assets/rift-steps/tracker-enUS-large.png)
- zhCN: [normal](assets/rift-steps/tracker-zhCN-normal.png) · [+2 text](assets/rift-steps/tracker-zhCN-large.png)

![Tracker, zhCN, normal text](assets/rift-steps/tracker-zhCN-normal.png)

The line fits at both text sizes in both languages, under the next boss's line, in the rift's violet.

## Automated results

- `tests/test_reborn_tracker.lua`:
  - each state and count as recorded: `off`; `wait` 0/4; `seek` 3/4 and 4/4; `sealed` 1/4 and 4/4; `open`, `boss`, `done`;
  - no rift at all;
  - the Chinese step.
  - Against the previous `Tracker.lua`, 8 of these fail.
- `tests/test_reborn_diagnostics.lua`: each change of the rift's state or crystals records one boss transition, the same state not again, and the record carries the rift. Both checks fail against the previous `RebornDiagnostics.lua`.
- Lua 5.1.5 and Lua 5.4: every `tests/test_*.lua` passes, including `test_hud_layout.lua`.
- Every replay fixture passes, as do the four PowerShell tests that run off Windows.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.

## In-game checklist (pending)

1. **A run with a rift.**
   - Expected: "裂隙水晶 n / 4" while finding crystals, then "裂隙首领 等待传送门". When the portal stands: "进入传送门". After stepping in: "召唤中". When the boss comes, its own line takes over.
   - Evidence: a screenshot at "等待传送门" or "进入传送门", and a session upload. The new `boss_transition` records time each step, for fitting when the portal comes.
2. **The portal before the crystals.** If the portal stands while crystals are missing, the line still shows the count. No evidence needed unless it does not.
