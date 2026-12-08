# Survivor UI Reborn

English | [简体中文](README.zh-CN.md)

[![Latest release](https://img.shields.io/github/v/release/linicam/survivor-ui-reborn?label=download&color=2ea44f)](https://github.com/linicam/survivor-ui-reborn/releases/latest)

Interface addons for [Azeroth Survivors Reborn](https://azreborn.com/) (AZ Reborn): **Survivor UI**, a flat and dark HUD, and **Survivor Plates**, nameplates. In English and Simplified Chinese.

Survivor UI Reborn is forked from [Survivor UI](https://github.com/morderous/survivor-ui) v3.0.68 by morderous, written for the original Azeroth Survivors, and continues as a project of its own for Reborn. It is fan-made and not affiliated with the game or its authors.

> **It cannot be installed together with the original Survivor UI.** Both use the folders `SurvivorUI` and `SurvivorPlates`, so installing one replaces the other.

## Install

1. Download `SurvivorUI-Reborn-vX.Y.Z.zip` from the [latest release](https://github.com/linicam/survivor-ui-reborn/releases/latest).
2. Close the game. If you have Survivor UI already, back up the `SurvivorUI` and `SurvivorPlates` folders in AZ Reborn's `Interface\AddOns\` and delete them.
3. Unzip the download into `Interface\AddOns\`. You should end up with `AddOns\SurvivorUI` and `AddOns\SurvivorPlates`.
4. Start the game. The addon list shows **Survivor UI Reborn** and **Survivor Plates Reborn**.

To remove it, delete the two folders. To go back, put your backed-up folders in their place.

## Survivor UI

**Click the S button** by the minimap, or type `/sui opt`, for the options: every piece on or off, its look and size, and **Move UI**, a grid to line every piece up. **Hold Alt** at any time to see every piece that can be moved, and drag it.

### The run

- **Run tracker** under the minimap, like a Mythic+ timer: the zone, lives left, the time against the zone's length, a thick progress bar with a tick for each boss, and one line for the boss alive or next with its place among the zone's bosses ("Kazzak 3/5"). Heroic difficulty, the week's affixes and endless mode too.
- **Guardians** as tiles under the bosses: one tile per lair, with an arrow toward its guardian and how far, asleep, awake or back in so many seconds. A list or a count instead, in the options.
- **Range ring** around your character, as far as your build's longest spell reaches.
- **Markers on the range ring** for what the minimap marks: chests (a cursed chest with the game's curse icon, a boss's chest in gold), guardians, bosses, the rift's altar and portal, the goblin treasury, crystals and friends down. Each is an icon in its direction with how far, larger and glowing by default.
  - A target low on the screen sits in a row under your character; the row's height is yours to set.
  - A target off the screen or behind the camera sits where the line from your character toward it leaves the screen.
  - The ring and its markers each have their own switch, and the markers their own size and glow.
- **Boss bars** at the top of the screen: every boss alive and every awake guardian, with health and debuffs, at any distance. Click one to target it.
- **Kill pace**, an orb by the tracker's clock: how fast enemies die, held against your own runs on the same zone and modifiers.
- **Minimap pins** for chests and lairs; one out of range waits on the minimap's edge, pointing the way.

### Your build

- **Build list**: every spell slot with its icon, rank and share of the damage, passives and the racial included; then your jewelry, each piece in its quality color with what it gives.
- **Upgrade cards** in a Classic look. With **Reborn analysis** on (options, Level Up!), each offer shows what it changes: a skill you have shows the server's damage preview, and a piece of jewelry the difference on each line.
- **Experience bar** with your Luck and the chance of each card rarity.
- **Run History** (`/sui history`): each run as it ended, with the tracker, the numbers, the build, the damage, the crits and the loot.
- **Jewelry Collection** (`/sui collection`): every amulet, ring and trinket of the game's codex, found or still to find.
- **The Guide** (`/sui guide`): how Luck, Damage, Crit, Haste and Speed work in Reborn, and what marks, sets and jewels give.

### Combat

- **Damage meter**: one bar per source with its damage and share; hover for damage per second and crits. Pages for damage per second, the last 30 seconds, healing, the boss fight, and in co-op each hero's damage. Names follow your game's language, Reborn's own spells, jewels, amulets and talents included.
- **Combat numbers** beside your character, each hit with its source's icon in its meter color, crits on the right, heals rising, hits taken falling. Or the game's own, or none.
- **Run panel**: the numbers of the game's victory screen, live; and the **Biggest Crits** box.
- **DoT and fear counters** over the action bar: how many enemies each damage over time spell or fear holds now.

### Frames

- Player and target frames, the action bar, buffs and debuffs in one row under your character.
- A square minimap, a flat chat panel, a flat character pane in your class's color, and flat tooltips with abilities laid out again.
- Co-op: a frame for each friend in your party.
- Each piece can be moved, resized and given its own font; the game's own piece comes back when one is switched off.

## Survivor Plates

- A thin bar per enemy, its name over it and its health inside, each kind in its own color: the rank and file red, elites green, lair guardians blue, bosses purple, the final boss orange. A skull over elites, guardians and bosses.
- **On by default for guardians and bosses**; elites, the rank and file, and friendly plates are off. Each kind is switched on its own in the options (Nameplates) or with `/splates`.
- In a crowd, a boss's plate is in front, then a guardian's, then an elite's. The target's plate has a gold line and its debuffs; the plate under the mouse glows and takes the click.
- Friendly plates for your pets, summons and totems, and your co-op friends in their class's color.

## Commands

| Command | What it does |
|---|---|
| `/sui opt` | The options |
| `/sui` | Lists every command in the chat |
| `/sui layout` | Puts every piece back in its first place |
| `/sui scale 0.85` | Size of the whole interface, 0.6 to 1.4 |
| `/sui center` | Puts the frames and action bar back under your character |
| `/sui tracker` | Run tracker on or off |
| `/sui guardians` | Guardians on or off; `/sui guardians bar` switches tiles and list; `/sui guardians north` turns their arrows north up |
| `/sui bosses` | Boss bars on or off; `/sui bosses elites` lists elites too |
| `/sui meter` | Survivor UI's damage meter or the game's; `/sui meter now` opens the meter now |
| `/sui damage` | Survivor UI's combat numbers or the game's; `/sui damage side` beside your character or over the enemies |
| `/sui run` | Run panel on or off |
| `/sui build` | Build list on or off |
| `/sui pace` | Kill pace on or off |
| `/sui history` | Run History |
| `/sui collection` | Jewelry Collection |
| `/sui guide` | The Guide |
| `/sui reborn` | Reborn diagnostics; `/sui reborn probe` prints the full report |
| `/sui chat 10` | Chat text size, 8 to 18 |
| `/splates guardians`, `bosses`, `elites`, `normal` | Each enemy kind's plates on or off |
| `/splates pets`, `totems`, `party` | Each friendly kind's plates on or off |
| `/splates none` | All plates off, or back on |
| `/splates scale 1.3` | Plate size, 0.5 to 2 |

## Limits

These come from the game client and cannot be worked around by an addon:

- Nameplates only exist within 20 yards of your character.
- Inside an instance the game gives no position for your character: the minimap shows no chests or lairs, and the guardians no direction or distance.
- Debuffs can only be read from the current target, so only the target's plate shows them.
- Reborn does not tell addons which upgrade a card gave or each jewel's exact effect; Survivor UI shows ranks and the game's own totals, and invents nothing.

## Diagnostics

Survivor UI can record a run for bug reports: `/sui reborn record auto on`, then play. The diagnostics helper (`SurvivorUI-Reborn-Diagnostics-Helper-vX.Y.Z.zip` in each release) uploads the newest session. See [`DIAGNOSTICS.md`](DIAGNOSTICS.md).

## Versions

`MAJOR.MINOR.PATCH`, the same in both `.toc` files. A release raises MAJOR or MINOR; a test build raises PATCH and is published as a prerelease. See [`docs/RELEASING.md`](docs/RELEASING.md).

## Development

- [`REBORN_COMPATIBILITY.md`](REBORN_COMPATIBILITY.md): how the addon reads Reborn's addon API, and what Reborn does not expose.
- [`docs/reviews`](docs/reviews): a report for each change, with its tests and renders.
- [`docs/VISUAL_TESTING.md`](docs/VISUAL_TESTING.md): rendering the HUD outside the game.
- Tests run with Lua 5.1: `lua tests/test_reborn_compat.lua` and the other `tests/test_*.lua`; `python3 scripts/validate_addon.py`; `bash scripts/package.sh` builds the ZIP.

## Changes

### v1.1.0, 2026-12-08

- Survivor Plates: the guardians' and bosses' plates are on by default, once for everyone; every other kind keeps its choice. Back to default in Nameplates does the same.
- The range ring marks what the minimap marks: the rift's altar and portal, the goblin treasury, crystals and friends down. A target off the screen, behind the camera or below the row's line sits where the line from your character toward it leaves the screen, with no arrow; the old arrows away from the ring are gone.
- The ring's icons are half again as large, with a glow; their size and the glow are set in World markers. They have their own switch, apart from the range ring's.
- The meter, its tooltips and Run History's loot show the game's names in your language, Reborn's own spells, jewels, amulets and talents included.
- The run tracker's progress bar is thicker and its lines further apart.

### v1.0.0, 2026-12-08

The first version under its own name, forked from Survivor UI v3.0.68.

- The run tracker shows one boss line under its progress bar: the boss alive, else the next, with its place among the zone's bosses ("Ragnaros 2/5"); once none is left, how many fell.
- The guardians in the run tracker are tiles, as the Tracker Ring's compass: a tile a lair with an arrow toward its guardian and how far.
- On the range ring: chests, guardians and bosses beyond it, each its icon in its direction with how far (a cursed chest with the game's curse icon, a boss's chest in gold); those low on the screen in a row under your character, the row's line set in World markers.

## Credits and license

Survivor UI and Survivor Plates were written by morderous ([morderous/survivor-ui](https://github.com/morderous/survivor-ui)). Survivor UI Reborn is maintained by linicam. Licensed under the [GNU GPL v3](LICENSE), as the original.
