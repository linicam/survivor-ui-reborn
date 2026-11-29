#!/usr/bin/env python3
"""Render the host visual matrix from the production Lua renderers.

Usage: python3 scripts/render_visuals.py [--out DIR] [--lua LUA]

Runs each tests/render_*.lua dump in enUS and zhCN at normal and +2 text size
and draws it with scripts/render_frames.py. Needs Lua 5.1+ and Pillow
(scripts/requirements-visual.txt). Output defaults to dist/visual, which is
not committed; copy reviewed images to docs/reviews/assets/ by hand.
"""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

from render_frames import render

ROOT = Path(__file__).resolve().parent.parent
LOCALES = ("enUS", "zhCN")
SCALES = (("normal", 0), ("large", 2))


def run(lua, *args):
    subprocess.run([lua, *args], cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(ROOT / "dist/visual"))
    parser.add_argument("--lua", default="lua")
    args = parser.parse_args()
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
                guide = tmp / f"guide-{locale}-{scale}.json"
                run(args.lua, "tests/render_guide_luck.lua", "reborn", locale, str(bump), str(guide))
                target = out / f"guide-luck-{locale}-{scale}.png"
                render(json.loads(guide.read_text(encoding="utf-8")), target,
                       f"{locale} · fonts +{bump} · production Guide.lua Luck page · host render")
                print(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target)


if __name__ == "__main__":
    main()
