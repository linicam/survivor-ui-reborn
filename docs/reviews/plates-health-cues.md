# Elite plates on, steadier plates, boss plate health, objective cues in Chinese

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `9a19d73`), no PR.

## Requests

1. Deathwing's plate and his boss bar disagree: 72% on the plate, 5.29M | 36% on the boss bar (in-game screenshot, Simplified Chinese client, Azure Dragonshrine).
2. Turn the elites' plates on by default.
3. Plates still go out now and then.
4. Deathwing's cue ("Lava rain! Leave the impact circles…") shows in English on a Chinese client.

## Findings

- **Health.** The plate draws the client unit's own health; the boss bar draws `AZS_UNITS`' `hp`/`hpm`, the game's boss list, which the native run line also shows. The plate's 72% is exactly twice the list's 36%. `cata/bosses/deathwing.toml` carries him between dragonshrines at 75%, 50% and 25%, so the world unit shown at 36% is not the unit he started as. The likely reading (not confirmed): the unit made at a carry has the health left as its maximum. Either way the game's list is the boss's health.
- **Plates going out.** A plate's kind comes from its anchor's claim, which lapses 0.6 s after the last match. When a match is missed (an overhead point off the screen, a plate moved in a crowd) the plate falls back to its name's kind. For an elite, and for a guardian named as its zone's elites, that is the rank and file's or the elites' kind, both off by default, so the plate went out until the next match. Also, `Claim` did nothing at all while more than 256 anchors were alive on the map.
- **Cues.** These texts are the game's own. The 0.8.15 content gives 56 objective lines in English and German only (`cue`, `dodge`, `landed`, and the relays' `collected`, `grounded`, `expired`), with no Chinese. The server sends them as `AZSBANNER` with `kind=objective`, which native `Banner.lua` shows in a frame local to it, or as a raid warning.

## Change

- `SurvivorPlates.lua`:
  - Elites' plates on by default (settings version 8, on once for everyone). The reset text and both READMEs say so.
  - `EnemyKind` keeps a plate's claimed kind while the plate keeps its name and maximum health. Another name or another maximum drops it.
  - `Claim` no longer stops above 256 anchors; it projects only anchors whose name a plate shows, at most 256 requests.
  - A boss's, final boss's or rift boss's plate shows the health from `AZS_UNITS`: by its claimed unit, else by its name when only one boss has that name.
- `RebornCompat.lua`, `Locale_zh.lua`:
  - The 56 objective lines translated. A raid warning gets the Chinese before the native call, as the curse warnings already do.
  - A handler registered after `Banner.lua`'s finds the objective line by the text just shown, writes the translation, and sizes the frame as `Banner.lua` does.
  - Other languages and texts not on the list stay as the game sent them.
- `REBORN_COMPATIBILITY.md`: rows for the client's anonymous plates and boss health, and for the objective cues.

## Validation

- `tests/test_reborn_core_ui.lua`:
  - Defaults version 8 with elites on, once; turning them off afterwards sticks.
  - A missed claim keeps the kind; another maximum or name drops it.
  - A claim with 301 anchors alive.
  - Boss health by unit and by unique name, and none for a shared name.
- `tests/test_reborn_compat.lua`:
  - The lava rain cue as a raid warning in Chinese, other warnings untouched.
  - The native objective line rewritten and sized (376 × 38 for a 500-wide line).
  - An unknown cue and an English client unchanged.
- Every `tests/test_*.lua` under Lua 5.1 and the CI Lua, the replay fixtures, `validate_addon.py` on the tree and the ZIP.
- The host renderer draws neither plates nor the native objective frame, so there are no renders.

## Pending in game

- Deathwing after a carry: his plate shows the boss bar's percentage.
- Elite plates on after the update; plates of elites and guardians no longer drop out in a fight.
- Deathwing's lava rain and breath cues in Chinese, in the native frame, fully inside it.
