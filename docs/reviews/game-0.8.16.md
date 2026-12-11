# Game 0.8.16: immunity cooldown floors, map signs, party shields

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `c5f70b4`.

| Round | Commit | CI |
| --- | --- | --- |
| 1: 0.8.16 impact review; immunity floors, map signs and the run map, party shields | the commit carrying this revision | its own run |

## Sources

- The game's 0.8.16 patch notes (the maintainer's shared document).
- The live update manifest (version 0.8.16, serial 1797013723) against 0.8.15 (serial 1796781109): 69 files changed, among them `AzerothSurvivors/{Cards,Chests,Controller,Lairs,Ping,Revive,Rift}.lua`, a new `RunMap.lua` with `Locale_*_Map.lua`, seven new `Menu/minimap-*.tga`, and `AzerothSurvivorsAPI/{Api,CombatText}.lua`.
- The content embedded in `AzerothSurvivorsGame.exe`, both versions (`base/`, `tbc/`, `wotlk/`, `cata/`, `mop/` TOML).

The native sources and game data are not redistributed. Reviewers can fetch the same files from the public manifest.

## Impact review

| 0.8.16 change | Effect on Survivor UI | Disposition |
| --- | --- | --- |
| Immunities can no longer be chained (`min_cast_interval`, `buff_duration_cap` on eight spells) | The cooldown-floor hourglass knew only 0.25 s, Hellfire 0.5 s and Divine Shield 4 s | Fixed (section 1) |
| Minimap marks and the new run map (M) in the game interface's look | Chosen by `IsAddOnLoaded("AzerothSurvivorsUI")` at load. That interface answers nil for itself while it stands aside for Survivor UI (`Core/Conflicts.lua`), so with Survivor UI on the game drew its plain look | Fixed (section 2) |
| `AZS_SHIELDS`, `AZS_GetShield(who)` | New: every hero's shield | Used for party frames (section 3) |
| Combat text: the server sends a budget of damage logs a second, the rest as `kind = "summary"` events | The meter reads `AZS_GetMeter` totals, unaffected. `SurvivorUI.lua`'s hit feed keeps only `kind == "damage"`, so summaries are skipped. Small hits kept back cannot anchor their numbers or name their meter line | No change; noted |
| Heals carry `origin`; heal-over-time ticks are periodic | Not read today | No change; available for later |
| Catch-up hands (`AZS_CARDS.x`): a pick counts as several level-ups | Classic cards skin the card buttons only, so the game's "Catching up" subheader stays. The "At next rank" preview shows the card's own text | Needs a co-op late-join capture |
| Mythic zone hazards: 19 new warning sentences | Each has its Chinese line in the zone data (`say.zh`) | No change |
| New card phrases (`+%d%% healing`, `+%d%% absorb`, `(kept)`) | Chinese lines present in `phrases/zh.toml` | No change |
| Pad Back opens the run map, no longer the minimap zoom | Nothing depends on it | No change |
| Set spells at 10 talent points, Mythic and class tuning, Illidan's health | Nothing hard-coded | No change |

## 1. Immunity cooldown floors

Data, 0.8.16 `spells.toml`:

| Spell | `min_cast_interval` | `buff_duration_cap` | Base length |
| --- | --- | --- | --- |
| Shield Wall, Ice Block, Dispersion, Aspect of the Turtle, Icebound Fortitude | 10 | 4 | 4 |
| Cloak of Shadows, Blur | 10 | 3 | 3 |
| Divine Shield | 12 | 5 (was 10) | 4; 5.6 at a run's start |

Rule:
- The hourglass's earlier exe reading gave Divine Shield's floor as `max(10 - v, 4)`, `v` the shield's length: the least time between casts less the time the shield is up.
- 0.8.16 moves that rule into data for every immunity. The data comments say "at least 10 s between two casts" and, for Divine Shield, "at most 5 s, then at least 7 s open before the next".
- The base length already reaches the cap, so `v` is the cap. The floor is the interval less the cap: 6 s, 7 s for Cloak of Shadows and Blur, 7 s for Divine Shield.

Change:
- `FloorHourglass.lua` `FLOORS` gains the eight spells.
- The Counters option's text names the new floors (English and Chinese).
- `tests/test_reborn_core_ui.lua` checks each floor and the 0.25 s rounding, and that Soul Fire (its own way, `min_cast_interval` 1) stays without one.

Uncertainty:
- No session holds an immunity's cooldown as the game sends it (`AZS_SPELLS` field 5), and no disassembler was at hand to read the 0.8.16 exe.
- If the game instead holds the cooldown at the whole interval (10 s), the hourglass never shows for these spells. Nothing else is affected.

## 2. Map signs and the run map

Cause (native 0.8.16):
- `Chests.lua`, `Rift.lua`, `Lairs.lua`, `Revive.lua` and `RunMap.lua` each set `HAS_AZERITE = IsAddOnLoaded("AzerothSurvivorsUI")` as they load.
- `AzerothSurvivors` lists `AzerothSurvivorsUI` as an optional dependency, so that interface loads first. When it stands aside it hooks `IsAddOnLoaded` to answer nil for itself.
- With Survivor UI on, every one of those files takes the plain branch: stock icons on coloured discs, the plain targeting skull, the resurrection icon, and the tooltip border and game fonts on the run map.

Change (`SurvivorUI/MapSigns.lua`, new; Modules, "Map signs", on unless switched off):
- Minimap:
  - Hooks run after the game's global `AZS_UpdateChestPins`, `AZS_UpdateRiftMarks` and `AZS_UpdateLairMarks` passes.
  - The game's own frames are found among the minimap's children by what native hangs on them: `iconName` `AZSChestPin*`/`AZSRiftPin*`, `skull` with `arrow`, a resurrection-icon `icon` with `arrow`.
  - Those frames take the look the game gives them with its interface: the `Menu\minimap-*` stone-ring signs at 22, 20 and 24 px; the skull badges at 40 px, red or gold by the arrow's awake or asleep tint; the grey skull at 38 px. The rift rim the game shows on every pass is hidden after it.
- Run map:
  - `AZS_RunMapPoints` and `AZS_RunMapTasks` are wrapped. Their plain skull and resurrection icon become the badges, the dead skull and the kills skull, at the game's sizes. The legend crops a badge, as native does for sizes of 50 and up.
  - `AZSRunMap` is found by its children's frame levels (edge +20, deco +10), and the legend and tab by their order in deco.
  - The window takes Survivor UI's look: a 1 px gold edge as the Guide's, panels in the Guide's colours with a gold hover on the tab, and every line in the addon's font at the game's size, outlined.
- Off:
  - The plain look comes back at once. Sizes, anchors and rims are reset, and the game's own cached kind and skull are cleared so its next pass dresses them again.
  - The run map's edge, panels and fonts return to the plain branch's values.
- The interface's art is used only when its folder is present (`GetAddOnInfo` not `MISSING`). The `Menu` signs ship with the game's own folder.

Validation:
- `tests/test_map_signs.lua` (20 checks): stand-ins built as the native files build their frames; on, off and on again.
- Local only, not committed: the shipped 0.8.16 `RunMap.lua`, `Chests.lua`, `Rift.lua`, `Lairs.lua` and `Revive.lua` were loaded on the host frame stand-in with Survivor UI's file, with `IsAddOnLoaded` answering nil for the interface.
  - The run map's edge, legend and tab were found.
  - The points and tasks carried the badges ("Guardian, Awake" told from "Guardian, Asleep").
  - The minimap's chest, rift, lair and friend frames took the signs and returned to the native icons when switched off.

## 3. Party shields

- `SurvivorUI.lua`: the player frame's shield overlay is now `SurvivorUI_NewShield(bar)` and `SurvivorUI_PaintShield(shield, bar, width, health, held, r, g, b)`. The player's frame draws exactly as before.
- `Party.lua`:
  - Each row has the overlay. It is painted from `AZS_GetShield(name)` over `UnitHealthMax`, and hidden while the friend is down or offline.
  - One placing sample (the Priest) carries a shield.
- `tests/hud_scenes.lua` adds a "party" scene: three friends, two shielded, one past full health, and the hero shielded.

Renders (production renderer on the host stand-in; party units, shields and health stubbed; the host renderer draws no status-bar fill, so the health colour under a shield is not shown, as for the player frame):

![Party scene, enUS, normal text](assets/game-0.8.16/hud-enUS-normal-party.png)

![Party scene, zhCN, text +2](assets/game-0.8.16/hud-zhCN-large-party.png)

## Automated results

- Lua 5.1.5 and Lua 5.4: every `tests/test_*.lua` passes, and all addon files pass a syntax check.
- `lua tests/replay_runner.lua` passes for every fixture.
- The four PowerShell tests pass.
- `python3 scripts/validate_addon.py` passes.
- `bash scripts/package.sh` builds the zip, and `--zip` validation passes; `MapSigns.lua` is in it.
- `scripts/render_visuals.py`: the full matrix renders with the new scene in enUS and zhCN, normal and +2 text, with no scene errors.

## In-game checklist (pending)

1. **Immunity floor.** Uncertain: whether the game's cooldown for an immunity bottoms out at 6 or 7 s. Action: a run with Ice Block or Divine Shield and much cooldown reduction. Expected: the Build list's cooldown stops at 6.0 s (Ice Block) or 7.0 s (Divine Shield), with the gold hourglass. Evidence: a screenshot, or a session upload with `AZS_SPELLS`.
2. **Map signs.** Uncertain: the real client's look. Action: in a run, look at the minimap around caches, the rift and a downed friend, and press M. Expected: stone-ring signs and skull badges; the run map with a thin gold edge and the addon's font; Modules > "Map signs" off brings the plain ones back without a reload. Evidence: screenshots of both states.
3. **Party shields.** Uncertain: party units' health as the client reports it. Action: co-op with a shielding class (Power Word: Shield, Ice Barrier). Expected: the friend's row shows the striped blue shield after their health. Evidence: a screenshot.
