# Game 0.8.17: capital K, Multi-Strike

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `6fe85ef` ([game 0.8.16 report](game-0.8.16.md)).

| Round | Commit | CI |
| --- | --- | --- |
| 1: 0.8.17 impact review; capital K; Multi-Strike in the stats | the commit carrying this revision | its own run |

## Sources

- The game's 0.8.17 patch notes (the maintainer's shared document).
- The live manifest (0.8.17, serial 1797102156) against 0.8.16 (serial 1797013723): 43 files changed. The game's own interface files changed are:
  - `AzerothSurvivors/{Cards,Core,Inspect,RunMap,Locale_zhCN_Run}.lua`
  - `AzerothSurvivorsAPI/Api.lua`
  - five `AzerothSurvivorsUI` files, which do not run while it stands aside for Survivor UI.
- The content embedded in `AzerothSurvivorsGame.exe`, both versions.

The native sources and game data are not redistributed.

## Impact review

| 0.8.17 change | Effect on Survivor UI | Disposition |
| --- | --- | --- |
| Shortened numbers in capitals (`Core.lua`: `{ 1e3, "K" }`) | The addon wrote `k`, so its numbers no longer matched the game's | Followed (section 1) |
| Multi-Strike: a new stat (`AZS_STATS` `multi`, `gmulti`; `AZSSTATS` `multi`; cap `multi` 300); the game's pane shows it above 0 | Not shown by the addon | Added (section 2) |
| Level-up cards take only the press that chose; the Replace confirmation answers only clicks on its named buttons | The addon never picks a card. Classic cards skin the game's card buttons, and clicks land on them | No change |
| M and the minimap's map button open the run map (native `ShowUIPanel` hook, an override binding for M) | `MapSigns.lua` dresses `AZSRunMap` by its frames, unaffected. Survivor UI's square minimap hides the map button, so M is the way in | No change; the run map check of the 0.8.16 report can now be done |
| Immunities no longer offered duration cards: their length starts at its limit | Confirms the 0.8.16 floor reckoning (the length is the cap) | Evidence for 0.8.16 section 1 |
| Seven new sentences (the Void portal, set texts), five Blood Forge messages | Chinese lines present in the data | No change |
| Blood Forge, trophies, glyphs, Paragon, item level cap 419, Beast Mastery boss damage, two health rings or trinkets, bosses back to 30 yards, enemy spells logged as spells | Nothing in the addon models or hard-codes them | No change |

The content also gains Mists of Pandaria set bonuses for the Hunter, Mage and Paladin, which the patch notes do not announce. The game sends their texts localized, so the addon's own name table (generated from 0.8.11) need not follow.

## 1. Capital K

- `SurvivorUI.lua` `SIZES`: thousands are `K`. Every number the addon shortens goes through `SurvivorUI_Abbrev`: the meter, This Run, the health, the combat numbers and the tracker.
- The option texts that show an example ("1.2K for 1234", "(1.2K x3)") follow in English and Chinese, and so do the comments' examples.
- No addon code parses the game's abbreviated numbers, so the game's change breaks no reader.

## 2. Multi-Strike

Rule, from the 0.8.17 `base/meta/limits.toml`:
- Every 100% is one guaranteed extra hit on the enemy a hit struck, and the rest is the chance of one more.
- The k-th extra hit deals `max(0.15, 0.75 * 0.70^(k-1))` of the hit.
- A damage-over-time tick gets its extra ticks at the same share, with no new duration or stack.
- The cap is 300%.

Against Echo, which casts the whole spell again (new targets, its own Crit, a new circle on the ground):

| Multi-Strike | Extra damage on the hit |
| --- | --- |
| 50% | +37.5% (expected) |
| 100% | +75% |
| 200% | +127.5% |
| 300% (cap) | +164.25% |

Inference, not stated by the game: Echo's extra casts also roll Multi-Strike on their own hits. The game does not say whether an extra hit can crit.

Change (`CharacterPane.lua`):
- A Multi-Strike row under Echo: `multi` in Echo's units, written like Echo.
- Its gear share is `gmulti`, and its cap comes from `AZS_GetStatCaps().multi` with the distance left to it.
- The tooltip tells the rule and how it differs from Echo (English and Chinese).
- A row marked `some` shows only above 0, whatever "Hide the numbers at 0" says, and does not count toward a sized panel's rows until then. While arranging it shows, so it can be hidden for good.

Tests:
- `tests/test_run_history.lua`: the row's value and gear share; shown or not by the stat, counted or not, shown while arranging.
- Host stand-in: `tests/support/frames.lua` gains scroll frames (a child at its top left, moved by the scroll, not clipped). `tests/support/client.lua` gives a scene that asks for it the character window's page, which `CharacterPane.lua` needs to load.
- A new "stats" scene shows the Stats panel with Multi-Strike.

Renders (production renderer on the host stand-in, the scene's stats synthetic):

![Stats panel, enUS, text +2](assets/game-0.8.17/hud-enUS-large-stats.png)

![Stats panel, zhCN, normal text](assets/game-0.8.17/hud-zhCN-normal-stats.png)

## Finding outside this change

The new scene first placed the Stats panel at its default place (top, right of This Run). At enUS +2 text, `tests/test_hud_layout.lua` found the XP bar's odds column ("SPELLS, RINGS, TRINKETS" and its three shares) reaching into the panel's top right corner.

This is a clash of the two default places, independent of the Multi-Strike row, which adds height, not width. The scene places the panel lower. The clash itself is left for the maintainer to decide on.

## Automated results

- Lua 5.1.5 and Lua 5.4: every `tests/test_*.lua` passes, including `test_hud_layout.lua` (210825 checks, Lua 5.1).
- Every replay fixture passes, as do the four PowerShell tests.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.
- `render_visuals.py`: the full matrix renders, 80 images, with no scene errors.

## In-game checklist (pending)

1. **Capital K.** Expected: the meter, This Run and the health read "26.7K", not "26.7k". Evidence: a screenshot.
2. **Multi-Strike.** It shows only once a hero has some, and the patch notes name no source yet. When a piece or card gives it, the row should appear under Echo with the game pane's value, and hovering it should show the cap of 300%. Evidence: a screenshot of both panes.
