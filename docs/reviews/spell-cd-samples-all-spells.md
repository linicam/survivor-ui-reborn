# Cooldown samples for every spell

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `3bef1dc`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [action-cooldown-cycles](action-cooldown-cycles.md).

## Report

The user reported that Rain of Fire's action button still shows the wrong cooldown. This was after the recast-period change in `60cb39d`.

## Evidence available

- The research `spell_cd` samples covered nine fixed warlock spells. Rain of Fire was not one of them, so no session in the private diagnostics repository (Sessions 001-078) records its line-by-line `cd`.
- `abilities_update` events do carry Rain of Fire's raw `cd` and `cdmax`. They are written only when a spell's signature or text changes, mostly around card picks.
  - In Session 078 (game 0.8.13, build `abb1698`) there are 50, with `cdmax` from 5.8 down to 2.6.
  - Repeated readings such as `cd` 0.9 four times across 10 s fall in choice holds, when the line's `cd` is frozen. They show no anomaly in play.
- The 0.8.13 game data defines Rain of Fire as a ground spell: 8 s duration, a tick every 1 s, an 8 s base cooldown and 30 yd range. The Amulet of the Inferno doubles its duration. Whether the server delays a recast past `cdmax`, for example while a rain is still falling or until a target cluster is in range, cannot be read from the client.
- Across the sampled spells, gaps between recorded casts give no general offset that would explain a Rain of Fire error.

The cause is therefore not established. The action button logic is unchanged.

## Change

`SurvivorUI/RebornDiagnostics.lua`: `spell_cd` samples every spell on the `AZSSPELLS` line, of any class, instead of the nine fixed keys.

- The spell id for the sample comes from the line's own `spell` field.
- The limits are unchanged:
  - samples are taken only while `cdmax` is under 10 s;
  - at most one row per key every 0.5 s;
  - at most eight casts and eight readies per key and `cdmax`;
  - at most 1,200 rows per run.
- Research windows still open only for Metamorphosis and Demonic Empowerment casts.

`DIAGNOSTICS.md` and `docs/research/combat-scheduling.md` describe the wider sample.

## Validation

- `tests/test_reborn_diagnostics.lua`: Fear, a spell outside the old list, is now sampled. The test checks its cast and ready alongside Drain Life's, and the hold check still passes. Against `main`'s `RebornDiagnostics.lua`, three checks fail.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Syntax checks pass on 5.4 and 5.1.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.

## Next step

A recorded run with Rain of Fire on the bar, with research recording on, gives its consecutive casts. From those casts, its recast period against `cdmax` can be measured, along with any wait after the cooldown ends.
