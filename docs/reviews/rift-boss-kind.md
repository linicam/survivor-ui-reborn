# Rift bosses as bosses again after the game's 0.8.15

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `c13293c`), no PR.

## Request

Review the game's 0.8.15 notes for what touches the addon, and fix what broke.

## Findings

- The bundled `AzerothSurvivorsAPI` of 0.8.15 (manifest serial 1796781109), against 0.8.9's:
  - `AZS_GetWorldAnchors` lists a rift boss as `riftBoss` (before: `boss`); `riftBoss` is a kind a query must name.
  - `AZS_UnitKind` returns `rift` for it (before: `boss`), as `AZS_UNITS` already did.
  - `AZS_GetBosses` lists rift bosses, with `rift = true`.
  - New and unused here: `AZS_EFFECTS` (projectiles, `AZSEFFECT`) and `AZS_SetModeHud` (a mode hides HUD parts for its run).
- What that broke:
  - Survivor Plates: a rift boss's plate fell back to the name map, where `AZS_UNITS`' `rift` read as an elite, so it went green under the elites' switch, off by default.
  - The range ring's markers and the minimap's pins asked for `boss` and `finalBoss` only, so a rift boss lost its icon and its pin.
- Already right: the boss bars (`KINDS.rift`) and the run tracker's rift lines (`SurvivorUI_RebornRiftBosses`) read `AZS_UNITS`' `rift`.
- Treated `AZS_UNITS`' `rift` as a non-boss before 0.8.15, fixed here as well: auto marks (`Marks.lua`) and the loot log's boss attribution (`LootLog.lua`).
- Left as they are: the fear counter's boss test and the options preview's health lookup by name, with no evidence that a rift boss resists fear, and the dial's schedule lookup, where a rift boss is not on the schedule.

## Change

- `SurvivorPlates.lua`: `riftBoss` and `rift` are a boss's plate (boss switch, boss color); the anchors' query asks for `riftBoss`; the name map reads `rift` as a boss.
- `WorldMarks.lua`: `riftBoss` is read, drawn and pointed at as a boss.
- `MapPins.lua`: `riftBoss` gets a boss's pin.
- `Marks.lua`, `LootLog.lua`: `rift` counts as a boss.
- `RebornCompat.lua`: the diagnostics census counts `riftBoss`.
- `REBORN_COMPATIBILITY.md`: the kinds and what reads them.

## Validation

- `tests/test_range_ring.lua` (36 checks): the stand-in catalog now answers only the kinds a query names, as the game's does; a `riftBoss` anchor shows a boss's icon on the ring.
- `tests/test_reborn_core_ui.lua`: a plate whose anchor is `riftBoss`, and one whose unit kind is `rift`, both take the boss kind and switch.
- All CI mocked suites, replay fixtures, `test_hud_layout` (Lua 5.1, 137823 checks), `validate_addon.py` on the tree and the ZIP.

## Pending in game

- In a rift: the rift boss's plate in purple with the boss switch, its icon on the range ring and its minimap pin.
- Mythic: whether `AZS_ZONE.heroic` is 6 there; the tracker names only Heroic I to V (a run on Mythic would show "Heroic 6"), so this waits for a capture.
