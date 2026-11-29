#!/usr/bin/env python3
"""Draw a frame dump from tests/render_*.lua as a PNG (host render).

Usage: python3 scripts/render_frames.py <dump.json> <output.png> [--title TEXT]

Needs Pillow. zhCN uses the shipped Noto Sans SC; other locales use the
shipped Noto Sans in place of the client's FRIZQT font. Geometry comes from
the production Lua on the host stand-in, whose text metrics are approximate.
"""
import argparse
import json
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = {
    "zhCN": ROOT / "SurvivorUI/Fonts/NotoSansSC-Medium.ttf",
    "default": ROOT / "SurvivorUI/Fonts/NotoSans-Medium.ttf",
}
SCALE = 2
PAD = 12
BACKDROP = (38, 42, 48)
# A CJK character breaks on its own; other text breaks between words.
TOKENS = re.compile(r"[\u3000-\u9fff\uff00-\uffef]|\n|[^\s\u3000-\u9fff\uff00-\uffef]+[ \t]*|[ \t]+")
COLOR_CODE = re.compile(r"\|c[0-9a-fA-F]{2}([0-9a-fA-F]{6})|\|r")


def rgb(color, alpha_over=None):
    r, g, b = (int(max(0, min(1, c)) * 255) for c in color[:3])
    if alpha_over is None:
        return (r, g, b)
    a = color[3] if len(color) > 3 else 1
    return tuple(int(c * a + o * (1 - a)) for c, o in zip((r, g, b), alpha_over))


def segments(text, base):
    out, color, pos = [], base, 0
    for match in COLOR_CODE.finditer(text):
        if match.start() > pos:
            out.append((text[pos:match.start()], color))
        color = tuple(int(match.group(1)[i:i + 2], 16) for i in (0, 2, 4)) if match.group(1) else base
        pos = match.end()
    if pos < len(text):
        out.append((text[pos:], color))
    return out


def wrap(draw, font, parts, width):
    lines, line, line_width = [], [], 0
    for text, color in parts:
        for piece in TOKENS.findall(text):
            for sub in piece.split("\n") if "\n" in piece else [piece]:
                w = draw.textlength(sub, font=font)
                if line and width and line_width + w > width:
                    lines.append(line)
                    line, line_width = [], 0
                line.append((sub, color))
                line_width += w
            if "\n" in piece:
                lines.append(line)
                line, line_width = [], 0
    lines.append(line)
    return lines


def render(dump, output, title):
    font_path = FONTS.get(dump["locale"], FONTS["default"])
    groups = dump["groups"]
    width = int(max(g["w"] for g in groups) * SCALE + PAD * 2)
    height = int(sum(g["h"] * SCALE + PAD + 22 for g in groups) + PAD + 26)
    image = Image.new("RGB", (width, height), BACKDROP)
    draw = ImageDraw.Draw(image)
    caption = ImageFont.truetype(str(FONTS["default"]), 13)
    draw.text((PAD, 8), title, font=caption, fill=(200, 200, 200))
    top = 34
    for group in groups:
        draw.text((PAD, top), group["label"], font=caption, fill=(150, 150, 150))
        top += 22
        for region in group["regions"]:
            x, y = PAD + region["x"] * SCALE, top + region["y"] * SCALE
            w, h = region["w"] * SCALE, region["h"] * SCALE
            if region["kind"] == "FontString":
                size = max(6, (region.get("size") or 12) * SCALE)
                font = ImageFont.truetype(str(font_path), int(size))
                base = rgb(region.get("color") or [1, 1, 1])
                lines = wrap(draw, font, segments(region["text"], base), w if region.get("wrap") else 0)
                line_height = size * 1.25
                for index, line in enumerate(lines):
                    line_width = sum(draw.textlength(t, font=font) for t, _ in line)
                    justify = region.get("justify") or "CENTER"
                    if justify == "LEFT":
                        cx = x
                    elif justify == "RIGHT":
                        cx = x + w - line_width
                    else:
                        cx = x + (w - line_width) / 2
                    cy = y + index * line_height
                    for text, color in line:
                        draw.text((cx, cy), text, font=font, fill=color, stroke_width=1, stroke_fill=(0, 0, 0))
                        cx += draw.textlength(text, font=font)
            elif region.get("color"):
                below = image.getpixel((int(min(max(x, 0), width - 1)), int(min(max(y, 0), height - 1))))
                draw.rectangle([x, y, x + max(w, 1) - 1, y + max(h, 1) - 1], fill=rgb(region["color"], below))
        top += group["h"] * SCALE + PAD
    image.save(output)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("dump")
    parser.add_argument("output")
    parser.add_argument("--title", default="")
    args = parser.parse_args()
    render(json.loads(Path(args.dump).read_text(encoding="utf-8")), args.output, args.title)


if __name__ == "__main__":
    main()
