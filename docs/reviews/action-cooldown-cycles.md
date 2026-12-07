# Action button cooldowns between spell lines

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `bca52e4`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [PR-016](PR-016.md), which drives Reborn spell buttons from `AZS_SPELLS`.

## Revisions

1. `59dc20c` (base `bca52e4`): in play, a spent line ran on whole `cdmax` cycles.
2. This revision measures each spell's recast period, because recasts can come a 0.1 s step after `cdmax`.
   - Sessions 076-078 were recorded on `abb1698`, which has neither revision. In them, Immolate at 1.4 s recast every 1.5 s, and Shadow Bolt at 0.8 s every 0.9 s.
   - The user had also reported Soul Fire and Shadow Bolt.

## Report

Immolate's button showed the wrong cooldown. The spell recasts every 1.4 s, but the button read 0.6 at times and 1.2 at others.

## Cause

`SurvivorUI_RebornActionCooldown` counted each entry's `cd` down from `AZS_SPELLS_AT` and cleared the sweep once it ran out.

- The native spell line comes about once a second. In Session 018 (private diagnostics repository), `searing_pain` at a 0.9 s interval read `cd` 0.7, 0.6, 0.5, 0.4 on consecutive lines, one second apart.
- A spell that comes off cooldown in a fight recasts at once.
- So a spell faster than the line ran out of `cd` before the next line came. Its button then sat ready, or showed a stale number, until that line restarted the count partway through a cycle.
- What the button showed was the remainder of whichever cycle the line happened to catch, such as 0.6 or 1.2 out of 1.4.

## Recast period

Every consecutive pair of casts in Sessions 001-078 was compared: 2345 pairs, each in play with the same `cdmax`. The cast time is `at + cd − cdmax`. Each pair's gap minus `cdmax`, rounded to 0.1 s:

| Gap − `cdmax` | Pairs |
|---|---|
| 0.0 s | 1246 |
| +0.1 s | 838 |
| −0.1 s | 56 |
| +0.2 s | 53 |
| longer (waiting for a target) | 152 |

Per spell, the median is 0.0 for Drain Life, Shadow Bolt, Curse of Agony, Corruption and Unstable Affliction. It is +0.1 for Searing Pain, Metamorphosis, Immolate and Demonic Empowerment.

Recasts land on 0.1 s steps. `cdmax` is rounded, so the period is either `cdmax` or one step more, depending on the unrounded cooldown. One line cannot show which.

## Change

`SurvivorUI/SurvivorUI.lua`:

- `SurvivorUI_RebornActionCooldown` keeps, for each spell key, the last line's cast time and `cdmax`:
  - When a later line shows a new cast, the gap between the two casts sets the spell's period. Only gaps from `cdmax − 0.05` to `cdmax + 0.25` count, rounded to 0.1 s.
  - A new `cdmax` drops the measured period.
- When the line's `cd` has run out, the count continues on whole periods counted from the line's cast, if all of these hold:
  - the run is in play (`AZS_RUN.ph == "playing"`);
  - the line said the spell was cooling (`cd > 0`);
  - the line is at most 2 s old.

  - Before a period is measured, `cdmax` is used.
  - Between the end of a cooldown and the recast, the button reads ready.

  Otherwise the behavior is unchanged:
  - a ready line (`cd = 0`) stays ready;
  - a card choice or pause, and a line that stalls, still run out and clear.
- The function's fourth return value is when the button next changes: the end of its sweep, or its next cast.
- The repaint frame repaints at that time as well as when a new line arrives. The client repaints buttons only on its own cooldown events.
- The state is a local in its own `do` block, because the file's main chunk is at Lua 5.1's 200-local limit.

## Limitations

- A spell that comes off cooldown with no target in reach waits instead of recasting. Its button shows one projected cycle until the next line, about a second later, reports `cd` 0.
- Until two lines have shown casts of a spell, the projection uses `cdmax`. When a recast comes later than the period, the next line corrects the count.

## Validation

- `tests/test_run_history.lua`, with a 1.4 s Immolate:
  - With the line at t = 100 reading 0.6, at t = 101 in play, before any period is measured, the button reads 1.0 s left of 1.4, the next cycle.
  - The line at t = 101 reads 1.1. Its cast is 1.5 s after the last, which sets the period.
  - At t = 102.15 the button reads ready, and its next change is at 102.2.
  - At t = 102.5 the sweep starts at 102.2.
  - At t = 103.1, with the line over 2 s old, it clears.
  - A ready line stays ready, and during a card choice the count clears as before.
  - A new `cdmax` of 1.2 uses its own `cdmax` until a period is measured.
  - The existing PR-016 checks run out of play and pass unchanged.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Syntax checks pass.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_run_history` and `test_reborn_compat` pass, and `SurvivorUI.lua` loads.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.
- The repaint frame runs only in the client and is not covered by tests.

## In-game checklist (pending)

- In a fight, watch a spell that recasts faster than about once a second and a half, such as Immolate at 1.4 s. Its number should count down from its full interval each cycle and should not stop at zero or jump to another value. Check Immolate, Soul Fire and Shadow Bolt.
