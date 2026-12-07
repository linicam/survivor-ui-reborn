# Action button cooldowns between spell lines

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `bca52e4`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [PR-016](PR-016.md), which drives Reborn spell buttons from `AZS_SPELLS`.

## Report

Immolate's button showed the wrong cooldown. The spell recasts every 1.4 s, but the button read 0.6 at times and 1.2 at others.

## Cause

`SurvivorUI_RebornActionCooldown` counted each entry's `cd` down from `AZS_SPELLS_AT` and cleared the sweep once it ran out.

- The native spell line comes about once a second. In Session 018 (private diagnostics repository), `searing_pain` at a 0.9 s interval read `cd` 0.7, 0.6, 0.5, 0.4 on consecutive lines, one second apart.
- A spell that comes off cooldown in a fight recasts at once.
- So a spell faster than the line ran out of `cd` before the next line came. Its button then sat ready, or showed a stale number, until that line restarted the count partway through a cycle.
- What the button showed was the remainder of whichever cycle the line happened to catch, such as 0.6 or 1.2 out of 1.4.

## Change

`SurvivorUI/SurvivorUI.lua`:

- `SurvivorUI_RebornActionCooldown`: when the line's `cd` has run out, the count continues on whole `cdmax` cycles, as `cdmax − (overrun mod cdmax)`, if all of these hold:
  - the run is in play (`AZS_RUN.ph == "playing"`);
  - the line said the spell was cooling (`cd > 0`);
  - the line is at most 2 s old.

  Otherwise the behavior is unchanged:
  - a ready line (`cd = 0`) stays ready;
  - a card choice or pause, and a line that stalls, still run out and clear.
- The repaint frame also repaints when a painted sweep ends, not only when a new line arrives. The client repaints buttons only on its own cooldown events, so without this a cycle that ended between lines would not be redrawn.

## Limitations

- A spell that comes off cooldown with no target in reach waits instead of recasting. Its button shows one projected cycle until the next line, about a second later, reports `cd` 0.
- The projection uses `cdmax`. When the next recast comes later than `cdmax`, the next line corrects the count.

## Validation

- `tests/test_run_history.lua`, with a 1.4 s Immolate whose line reads 0.6 at t = 100:
  - At t = 101 in play, the button reads 1.0 s left of 1.4, the next cycle.
  - At t = 102 it reads the cycle after that.
  - At t = 102.6, with the line over 2 s old, it clears.
  - A ready line stays ready.
  - During a card choice, the count clears as before.
  - The existing PR-016 checks run out of play and pass unchanged.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Syntax checks pass.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_run_history` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.
- The repaint frame runs only in the client and is not covered by tests.

## In-game checklist (pending)

- In a fight, watch a spell that recasts faster than about once a second and a half, such as Immolate at 1.4 s. Its number should count down from its full interval each cycle and should not stop at zero or jump to another value.
