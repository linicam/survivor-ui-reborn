#!/usr/bin/env python3
"""Render the host visual matrix from the production Lua renderers.

Usage: python3 scripts/render_visuals.py [--out DIR] [--lua LUA]

Runs each tests/render_*.lua dump in enUS and zhCN at normal and +2 text size
and draws it with scripts/render_frames.py. The HUD scenes load the whole
addon and need Lua 5.1 (--lua51); without it they are skipped. Needs Pillow
(scripts/requirements-visual.txt). Output defaults to dist/visual, which is
not committed; copy reviewed images to docs/reviews/assets/ by hand.
"""
import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

from render_frames import render

ROOT = Path(__file__).resolve().parent.parent
LOCALES = ("enUS", "zhCN")
SCALES = (("normal", 0), ("large", 2))
REBORN_GUIDE_PAGES = ("luck", "damage", "crit", "cooldown", "dots", "ground")


def run(lua, *args):
    subprocess.run([lua, *args], cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(ROOT / "dist/visual"))
    parser.add_argument("--lua", default="lua")
    parser.add_argument("--lua51", default="lua5.1", help="Lua 5.1 for the whole-addon HUD scenes")
    args = parser.parse_args()
    lua51 = shutil.which(args.lua51) or (args.lua51 if Path(args.lua51).is_file() else None)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for locale in LOCALES:
            for scale, bump in SCALES:
                hands, closeups = tmp / f"hands-{locale}-{scale}.json", tmp / f"closeups-{locale}-{scale}.json"
                design = tmp / f"design-{locale}-{scale}.json"
                run(args.lua, "tests/render_cards.lua", locale, str(bump), str(hands), str(closeups), str(design))
                note = f"{locale} · text +{bump} · production CardsNotice.lua on the native 0.8.3 card stand-in · host render"
                for kind, dump in (("hands", hands), ("closeups", closeups), ("design", design)):
                    target = out / f"cards-{locale}-{scale}-{kind}.png"
                    render(json.loads(dump.read_text(encoding="utf-8")), target, note)
                    print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)
                progression = tmp / f"progression-{locale}-{scale}.json"
                run(args.lua, "tests/render_progression.lua", locale, str(bump), str(progression))
                target = out / f"progression-{locale}-{scale}.png"
                render(json.loads(progression.read_text(encoding="utf-8")), target,
                       f"{locale} · text +{bump} · production RebornProgressionView.lua · host render")
                print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)
                luck = tmp / f"luck-{locale}-{scale}.json"
                run(args.lua, "tests/render_luck_card.lua", "reborn", locale, str(bump), str(luck))
                target = out / f"luck-{locale}-{scale}.png"
                render(json.loads(luck.read_text(encoding="utf-8")), target,
                       f"{locale} · text +{bump} · production XpBar.lua · host render")
                print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)
                for page, name in enumerate(REBORN_GUIDE_PAGES, 1):
                    guide = tmp / f"guide-{name}-{locale}-{scale}.json"
                    run(args.lua, "tests/render_guide_luck.lua", "reborn", locale, str(bump), str(guide), str(page))
                    target = out / f"guide-{name}-{locale}-{scale}.png"
                    render(json.loads(guide.read_text(encoding="utf-8")), target,
                           f"{locale} · fonts +{bump} · production Guide.lua Reborn {name} page · host render")
                    print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)
                if not lua51:
                    continue
                hud = tmp / f"hud-{locale}-{scale}.json"
                run(lua51, "tests/render_hud.lua", locale, str(bump), str(hud))
                dump = json.loads(hud.read_text(encoding="utf-8"))
                for name, group in zip(hud_scene_names(lua51), dump["groups"]):
                    target = out / f"hud-{locale}-{scale}-{name}.png"
                    render(dict(dump, groups=[group]), target,
                           f"{locale} · text +{bump} · whole production addon, synthetic native state · host render")
                    print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)
    if not lua51:
        print(f"Skipped the HUD scenes: {args.lua51} not found (they need Lua 5.1).")


def hud_scene_names(lua):
    listing = subprocess.run([lua, "-e", 'for _, s in ipairs(dofile("tests/hud_scenes.lua")("enUS")) do print(s.name) end'],
                             cwd=ROOT, check=True, capture_output=True, text=True)
    return listing.stdout.split()


if __name__ == "__main__":
    main()
