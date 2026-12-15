# The Set Effect and Trinket keys beside the Shift button

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `9291b91`, v1.1.0), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [shift-button-namesake-plates](shift-button-namesake-plates.md), which added the Shift button.

## Request

The game's 0.8.20 replaced the Darkness key (`AZS_DARKNESS`, key 1) with two keys:
- the Set Effect key (`AZS_SET`, Q at first), for the rogue's Darkness and every set or pack effect triggered by hand;
- the Trinket key (`AZS_TRINKET`, E at first), for trinkets used by hand.

The game draws buttons for them only on a touch screen. On a PC nothing shows whether one is ready or cooling down. The maintainer asked for buttons for them by the action bar, and for their state messages to be recorded in diagnostics.

## The game's contract

From the game's `Keys.lua` and `TouchControls.lua` (0.8.20, unchanged in 0.8.21):
- `AZS_SetKeyState()` and `AZS_TrinketKeyState()` return, in order:
  - whether a button belongs on the screen (something wants a press and it is not automatic);
  - ready;
  - on;
  - seconds of cooldown left;
  - the cooldown's length;
  - seconds of Darkness left.

  The times count down from the arrival of the server's line.
- `AZS_SetKey()` and `AZS_TrinketKey()` press the key: `AZSCMD set` or `AZSCMD trinket` to the server, at most once per 0.15 s.
- The server's lines `AZSSET` and `AZSTRINKET` carry `has`, `ready`, `on`, `cd`, `cdmax`, `left` and `auto`. `AZSEND` clears `has`.
- The touch buttons wear `Spell_Shadow_NetherCloak` and `INV_Jewelry_Trinket_04`, show only in the `ready` and `playing` phases, and are dimmed until ready or on.

## Change

`SurvivorUI/DashButton.lua`:
- **One look for three buttons.** The Shift button's square (the icon in a thin black edge, the shade, the hover, the time, the key) became `Square(name)`. Its countdown became `Countdown(square, remaining, whole)` and its edge colour `Edge(square, color)`. The Shift button and both keys use them.
- **The keys.**
  - Each shows while the game's state says a button belongs on the screen, in a run (`ready`, `playing`, `paused` or `choosing`).
  - Dim until ready or on.
  - The cooldown darkens it from the top by its share of the whole, with the seconds.
  - Darkness on: its time left in gold, with a gold edge.
  - The bound key under it (`GetBindingKey`).
  - A click calls `AZS_SetKey()` or `AZS_TrinketKey()`, as the key does.
  - The tooltip gives the game's own name for the binding ("Trigger Set Effect", "Use Trinket") and the key.
- **Place.** Each shown key stands right of the one before, the first right of the Shift button, 6 px apart. They move with it (move mode, Shift button), and show a sample of each while it is being placed.
- **Switch.** Modules, "Effect keys" (`effectKeys`), on by default. There is no game button on a PC to give back, so off only hides them.
- **Missing functions.** On a game without `Keys.lua`, the state functions are missing and nothing shows. They are read at use time.

`SurvivorUI/RebornDiagnostics.lua`:
- `effect_key` is recorded at each change of a key's `has`, `ready`, `on` or `auto`, not on each line: the cooldown counts down in every one.
- Each record holds the key, the line's fields, the run time and the phase.
- It reuses `ObserveNative`'s change detection and `Loot.Scalars`.
- The listener sits in the existing registration function, which adds no file-level local: the file is near Lua 5.1's limit.

Text and documentation:
- `Options.lua`, `Locale_zh_Options.lua`, `Locale_zh.lua`: the switch, its note and its chat messages in both languages, and "Set Effect" (套装效果). "Trinket" was already translated.
- `DIAGNOSTICS.md`: "Effect keys".
- `REBORN_COMPATIBILITY.md`: the `Keys.lua` contract.
- `CHANGELOG(.zh-CN).md`: Unreleased.

## Code quality review

The diff was reviewed after the tests passed:
- **Merged.** Three things are now shared by the Shift button and both keys instead of being repeated for each:
  - the square's look (about 40 lines);
  - the countdown;
  - the edge colour.
- **Simplified during the review.**
  - The seconds' format (tenths under 10) was written twice, for the countdown and for Darkness's time left. It is now one `Seconds()`.
  - A one-call `KeyState()` helper was folded into `PlaceKeys`.
  - The handlers capture their key instead of keeping a back reference on the frame (`square.spec`).
  - The placing samples are unpacked from one table each, instead of assigned field by field.
  - In diagnostics, a loop-local copy of the prefix was removed: each iteration already has its own.
- **Reused.**
  - The Shift button's mover, place and watcher (one 0.1 s tick for all three buttons).
  - The game's binding names for the tooltip.
  - `ObserveNative`, `RunClock`, `Round` and `Loot.Scalars` in diagnostics.
- **Efficiency.** Two state calls and at most two repaints per 0.1 s tick. Diagnostics record on state edges only.

## Validation

- `tests/test_dash_button.lua`: 38 checks pass on Lua 5.1 and 5.4.
  - The 17 Shift button checks still pass after the refactor.
  - 21 are new:
    - a game without the functions shows nothing, nor does nothing to press;
    - the Set Effect key right of the Shift button, with the touch button's icon, bright while ready, its key under it;
    - the Trinket key right of it, dim while cooling down, darkened by 12 of 30 s, with the seconds;
    - Darkness on: 5.0 in gold, bright, with a gold edge;
    - only the trinket: right of the Shift button;
    - a click presses the key;
    - the tooltip with the game's name and the key, and ours for a key the game does not name;
    - none out of a run;
    - switched off and on, with the chat's message;
    - samples while the Shift button is being placed, and back after.
  - Against the previous `DashButton.lua`, the new part stops at its first check: no key buttons exist.
- `tests/test_reborn_diagnostics.lua`: "effect keys". Five lines, three state changes, three records; the record names the key and carries its line. Fails against the previous `RebornDiagnostics.lua` (0 records).
- `tests/hud_scene.lua`: the game's key states (Darkness on with 6 s left, the trinket 12 s from ready of 30), with Q and E bound, so every HUD scene draws the keys.
- Every `tests/test_*.lua` passes on Lua 5.1.5 and Lua 5.4. `test_hud_layout.lua` (5.1) passes 222317 checks, its overlap checks included.
- Every replay fixture passes, as do the four PowerShell tests that run off Windows.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.
- `render_visuals.py`: 80 images, no scene errors.

## Renders (host renderer, synthetic state, not in-game)

Production HUD scene "campaign", the whole addon (Lua 5.1), Noto substitute fonts. Icons are drawn as initials (`RH` the steed, `NC` Nether Cloak, `T` the trinket).

| enUS normal | enUS +2 | zhCN normal | zhCN +2 |
| --- | --- | --- | --- |
| ![](assets/effect-keys/keys-enUS-normal.png) | ![](assets/effect-keys/keys-enUS-large.png) | ![](assets/effect-keys/keys-zhCN-normal.png) | ![](assets/effect-keys/keys-zhCN-large.png) |

Left to right:
- the Shift button: one charge of two;
- the Set Effect key: Darkness on, 6.0 in gold with a gold edge, Q;
- the Trinket key: dimmed, darkened from the top, 12 s left, E.

The keys line up under the three. Nothing overlaps them in the whole HUD: [hud-zhCN-normal-campaign.png](assets/effect-keys/hud-zhCN-normal-campaign.png).

## In-game checklist (pending)

1. **A run with a hand-triggered set effect or trinket** (the rogue's Path of Darkness set, or a trinket used by hand).
   - Expected: its button right of the Shift button, with Q or E under it; dim until ready.
   - A click or the key triggers it. The cooldown darkens it with the seconds. Darkness's time shows in gold while it lasts.
   - Evidence: a screenshot with a key on or cooling down, and a session upload: `effect_key` records time each change.
2. **A run with nothing to press.** No key buttons. No evidence needed unless they show.
3. **Options.** Modules, "Effect keys" off hides them, on brings them back. Alt or move mode shows samples beside the Shift button, and they move with it.
