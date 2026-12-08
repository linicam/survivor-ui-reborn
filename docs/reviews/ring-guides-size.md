# Larger, glowing ring icons

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `3934e6a`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number. It follows [ring-guides-edges](ring-guides-edges.md).

## Request

The user found the range ring's icons and distances too faint. They asked for:
- a size setting, defaulting to 1.5 times the current size;
- a glow to make each icon stand out.

The display, the size and the glow should each be a setting that can be turned on or off, or adjusted.

## Change

`SurvivorUI/WorldMarks.lua`:

- Size (`worldGuidesScale`):
  - a share of the first size, 1.5 by default, clamped from 0.5 to 3;
  - it scales the icon, the distance's font (9 points at the first size, 14 at 1.5) and the edge layout: the 24-pixel margin, the 26-pixel floor, the 34 pixels kept under the hero and the 34-pixel gap between neighbours.
- Glow (`worldGuidesGlow`, on by default): `Art\PaceGlow`, additive, behind each icon, 2.3 to 2.6 times its size, breathing at an alpha of 0.55 to 0.9. The colour follows the target:
  - chests and the goblin treasury: gold;
  - the cursed chest and the rift's altar: violet;
  - the open portal: magenta;
  - a crystal: lilac;
  - a guardian: orange;
  - a friend down: red;
  - bosses: the boss colours.
- Display: the existing "On the ring" switch (`worldGuides`).

`SurvivorUI/Options.lua`, World markers, under "Row line":
- "Icon size", 75 to 300 % in steps of 5, 150 % by default;
- the switch "Glow on the ring" with its note.

`SurvivorUI/Locale_zh_Options.lua` has the zhCN text. "Icon size" was already translated.

## Validation

- `tests/test_range_ring.lua` passes 34 checks (6 new):
  - by default a chest is 30 pixels across and its distance 14 points;
  - a chest glows gold, and the cursed chest glows violet;
  - with the glow off, there is no glow;
  - at twice the first size, a chest is 40 across and its distance 18 points.

  The placement checks run at the first size.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Lua 5.1: `test_range_ring` and `test_reborn_core_ui` pass. `test_hud_layout` (Lua 5.1) passes 137823 checks.
- `python3 scripts/validate_addon.py` passes. Every addon file passes `luac -p` on 5.4 and 5.1.

## Visual evidence

![Ring icons at the first size (left) and the default 150 % (right)](assets/ring-guides-size/first-and-default.png)

- Host render, flat projection.
- The renderer draws textures as boxes and leaves additive glows out, so the glow is not shown.
- The small "60 yd" at the right is the chest's own world marker.

## In-game checklist (pending)

- The ring's icons and distances are clearly larger than before, each over a soft breathing light in its colour.
- In `/sui opt`, World markers:
  - "Icon size" changes them at once;
  - "Glow on the ring" turns the light off;
  - "On the ring" hides them all.
