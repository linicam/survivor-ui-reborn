# Jewelry forecasts after a legendary amulet pick

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `f234f26`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number.

## Report

After picking a class-spell amulet, such as Inferno amulet: Blizzard, the next few ring and trinket cards showed no damage gain. A later pick brought it back.

## Cause

A jewelry pick holds every jewelry forecast until the native character sheet (`AZSRUNSTATS`) confirms the pick. The native resends the sheet only when a value changes.

- **What the sheet leaves out.** A legendary amulet remakes one spell: its key is `legendary:<spell>` and its text starts with `重塑：…`. The sheet and the cards' jewelry totals leave it out (Session 059, already handled in `Damage.Equipment`). Its empowering raises only the amulet's level.
- **The effect.** After either pick, `AZSGEAR` arrived but no sheet followed. `current.stats` stayed empty, and every ring and trinket card returned `character_sheet` until a later pick moved the sheet.

Session 069 (private diagnostics repository, build `abb1698`, game 0.8.13) shows it twice:

| Pick | Gear | Sheet | Next jewelry offer |
|---|---|---|---|
| seq 1325, Inferno amulet: Flamestrike | seq 1330, amulet added | none | seq 1335, no forecast |
| seq 1490, empower of the same amulet | seq 1495, amulet level 1 → 2 | none | seq 1499, no forecast |

The forecasts came back at seq 1344 and seq 1508, when a ring or trinket pick changed the sheet. Every other jewelry pick in that run was followed by a sheet in the same frame.

## Change

`SurvivorUI/RebornDamage.lua`:

- `Damage.CardPick` keeps the sheet accepted at the time of the pick (`pickSheet`).
- `Damage.Equipment` restores that sheet once a jewelry pick settles, when all of these hold:
  - no skill or jewelry pick is still pending;
  - no sheet is accepted yet;
  - the worn sheet bonuses (damage, critical chance, critical damage, cooldown reduction, experience) match the pick's sheet within 1e-6;
  - the last sheet the native sent has the pick sheet's damage. A sheet seen while the pick was pending, such as a guardian kill's +5, is not replaced by the older one.

  Picks that change a sheet bonus still wait for their own sheet. This covers a damage ring, or an amulet such as Prestor's that adds damage.
- `RefreshCards` now runs at the end of `Damage.Equipment` in every case. It redraws only when something marked the cards dirty, so unchanged packets still cost nothing.

## Validation

- `tests/test_reborn_progression.lua`:
  - A legendary amulet pick with no following sheet keeps the pick's sheet (311).
  - Its empowering (level 1 → 2) also keeps it.
  - A damage ring pick still waits for its own sheet.
  - A guardian's sheet (316) seen during a pending empowering blocks the restore. The next sheet then settles as before.
  - The new legendary-amulet assertion fails against `main`'s `RebornDamage.lua`.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Syntax checks pass.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_reborn_progression`, `test_reborn_compat` and `test_card_layout` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the addon ZIP validates.
- **Not done**: Session 069 was not replayed through `RebornDamage`. The replay runner covers `RebornCompat` only. The unit test reproduces the recorded order: pick, gear, no sheet, offer.

## Limitations

- An amulet effect that moves the sheet without a line `PositiveEffect` reads would be restored to the pre-pick sheet. No such amulet is recorded: Prestor's +16% damage is parsed and changes the bonuses. The next sheet the native sends replaces the restored one either way.

## In-game checklist (pending)

- Pick a legendary class-spell amulet, then its empowering. The next ring or trinket damage card should show its gain at once.
