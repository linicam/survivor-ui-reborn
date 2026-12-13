# Unlisted boss-ranked creatures

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `9d2e470` ([game 0.8.17 report](game-0.8.17.md)).

| Round | Commit | CI |
| --- | --- | --- |
| 1: diagnosis; unlisted boss-ranked creatures out of the boss look; `unlisted_boss` record | the commit carrying this revision | its own run |

## Report

The maintainer's shared document (2026-12-12), with a screenshot from the Chinese client:
- Whenever the final boss comes, a second boss's plate comes with it.
- The player cannot hit that boss, and after a while its plate goes.

The screenshot shows two plates pinned at the top edge:
- 奈法利安 (Nefarian) in the final boss's orange, at 95%.
- 马洛拉克 (Maloriak) in a boss's purple, full, with no percentage.

## Diagnosis

**What drew it.** Both plates are Survivor Plates' pinned plates (`PlacePins`), not client nameplates.
- A pin shows a percentage only when the game's list of units (`AZS_UNITS`) or a lair gives the unit's health (`PinShare`).
- Maloriak's pin has none, so `AZS_UNITS` did not list that unit then.
- A client nameplate always shows a percentage.

**Why it was a boss anyway.** The game's anchor catalog (`AzerothSurvivorsAPI/Anchors.lua`, 0.8.17) gives a unit's kind in this order:
1. its `AZS_UNITS` kind, when listed;
2. its lair's guardian;
3. `boss` for any creature of rank 3 and up;
4. `elite` for rank 1 and up.

So the client saw a living creature of a boss's rank named Maloriak that the game does not count as a boss up. The game's own boss bars, which read `AZS_UNITS`, never show such a unit. Survivor Plates, the minimap pins (`MapPins.lua`) and the range ring's boss guides (`WorldMarks.lua`) took the anchor's kind as it came.

**What the unit is (unresolved).** Blackwing Descent's data (0.8.17 content):
- Maloriak is the zone's third boss, at minute 10.
- Nefarian, the final boss, at minute 16, summons only Bone Constructs (`700210`).

Nothing in the content spawns Maloriak with Nefarian.

The recordings point the same way. In the private diagnostics repository (`81c0fc6`), `boss_transition` events carry the run line's bosses slain (`bk`); compare it between the final boss up and the next boss "none":

| Final boss | Runs | `bk` +1 | `bk` +2 |
| --- | --- | --- | --- |
| Nefarian (Blackwing Descent) | 24 | 5 | 19 |
| The other 21 final bosses recorded | 38 | 36 | 2 |

The zone bosses slain (`bs`) rise by 1 in all 62 runs. So Nefarian's fall usually counts one more boss slain on the server's side, one that is not a zone boss. This fits a second, unlisted boss-ranked unit in his fight, but does not prove it is the plate's Maloriak.

Competing explanations, none ruled out:
- an intended companion of Nefarian's encounter that cannot be struck (a cutscene or scripted unit);
- a leftover zone boss the server removes when the final boss comes;
- a server-side mistake.

The game's behavior is the game author's to explain. Survivor UI's part is not to present such a unit as a boss to fight.

## Change

`RebornCompat.lua`: `SurvivorUI_UnlistedBoss(entry)` is true for an anchor of kind `boss` whose unit id `AZS_UNITS` does not list.
- `finalBoss` and `riftBoss` come only from `AZS_UNITS`, so they are always listed.
- Without `AZS_UNITS` (the original game) nothing is judged.
- The first sight of each such unit in a run is recorded as `unlisted_boss`:
  - the id, name, state and world position;
  - the run time;
  - the game's list of units then.

`MapPins.lua`: such a unit gets no minimap pin.

`WorldMarks.lua`: such a unit gets no ring spot and no boss guide.

`SurvivorPlates.lua` (`ReadAnchors`): such an anchor is the rank and file (`normal`).
- Its plate takes the normal look, off by default in Reborn.
- It is never pinned.
- Its name's kind becomes `normal`, which overrides the name's earlier `boss` kind: the real Maloriak was listed earlier in the run, and `liveKind` keeps names.
- Survivor Plates checks the listing itself (`bossHealth` by unit id) and runs without Survivor UI. With Survivor UI loaded it also hands the anchor to `SurvivorUI_UnlistedBoss` for the record.

Documentation:
- `REBORN_COMPATIBILITY.md`: a row for the anchors' rank rule.
- `DIAGNOSTICS.md`: "Unlisted bosses".
- `CHANGELOG(.zh-CN).md`: an entry.

## Limitations

- **A targeted unit.** If the player targets such a unit, the game's `AZS_UnitKind` falls back to its classification (`worldboss`, so `boss`). Survivor Plates then takes the target's kind over the anchor's, and the plate shows as a boss while targeted. The reported unit could not be struck, and targeting it was not reported.
- **A boss arriving.** A boss that has just come, but is not yet in `AZS_UNITS`, shows in the normal look until the list names it. Both are read from the same client state at the same moment (`Anchors.lua` builds its boss kinds from `AZS_UNITS`), so the gap is at most the plates' 0.25 s read interval.
- **No visual change to render.** The change removes a misleading plate and pin. No host render shows anything new, so none is attached.

## Automated results

- `tests/test_plate_pins.lua`:
  - an unlisted boss-ranked anchor is not pinned, and its first sight is handed to the recorder;
  - once the game lists the unit, it is a boss's pin again, with the game's health.
  - Run against the previous `SurvivorPlates.lua`, the first two checks fail.
- `tests/test_reborn_compat.lua`: the helper's rule, which covers listed, unlisted, listed later, an elite and no list. One record per unit per run.
- `tests/test_range_ring.lua`: a stand-in for the helper, which `RebornCompat.lua` defines before `WorldMarks.lua` in the game.
- Lua 5.1.5 and Lua 5.4: every `tests/test_*.lua` passes.
- Every replay fixture passes, as do the four PowerShell tests that run off Windows.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.

## In-game checklist (pending)

1. **Blackwing Descent, Nefarian.**
   - Uncertain: whether the unit shows again.
   - Expected: no purple Maloriak plate, pin, minimap pin or ring arrow beside Nefarian; Nefarian's plate and bar as before.
   - Evidence: a screenshot when Nefarian comes, and a session upload. Its `unlisted_boss` event names the unit and what the game listed then, for the game author.
2. **Any other zone.** Expected: every boss, rift boss and final boss keeps its boss plate, pin and arrow. Evidence: none needed unless one is missing.
