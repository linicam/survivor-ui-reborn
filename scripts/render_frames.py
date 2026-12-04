#!/usr/bin/env python3
"""Draw a frame dump from tests/render_*.lua as a PNG (host render).

Usage: python3 scripts/render_frames.py <dump.json> <output.png> [--title TEXT]
Backdrops are drawn flat with a one-pixel edge; textures are drawn as their
vertex color.

Needs Pillow (scripts/requirements-visual.txt). zhCN uses the shipped Noto
Sans SC; other locales use the shipped Noto Sans in place of the client's
FRIZQT font. Geometry comes from the production Lua on the host stand-in.
When a dump carries wrapped lines (Frames.UseFontMetrics), they are drawn as
laid out; otherwise text is wrapped here. Icons and native art are drawn as
placeholders.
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


MISSING = {}


def pieces(text, font, fallback):
    """Split text into runs of the font and runs of Noto Sans SC for glyphs the font lacks (→ in Noto Sans)."""
    key = (font.path, font.size)
    if key not in MISSING:
        MISSING[key] = (font.getmask("\uffff").getbbox(), {})
    notdef, cache = MISSING[key]
    out = []
    for char in text:
        if char not in cache:
            cache[char] = char.strip() != "" and font.getmask(char).getbbox() == notdef
        use = fallback if cache[char] else font
        if out and out[-1][1] is use:
            out[-1][0] += char
        else:
            out.append([char, use])
    return out


def draw_text(draw, region, x, y, w, font_path):
    size = max(6, (region.get("size") or 12) * SCALE)
    font = ImageFont.truetype(str(font_path), int(size))
    base = rgb(region.get("color") or [1, 1, 1])
    if region.get("lines") is not None:
        lines = [[(text, tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) if code else base)
                  for text, *rest in line for code in [rest[0] if rest else None]] for line in region["lines"]]
        line_height = region["lineHeight"] * SCALE
    else:
        lines = wrap(draw, font, segments(region["text"], base), w if region.get("wrap") else 0)
        line_height = size * 1.25
    fallback = ImageFont.truetype(str(FONTS["zhCN"]), int(size))

    def length(text):
        return sum(draw.textlength(t, font=f) for t, f in pieces(text, font, fallback))

    for index, line in enumerate(lines):
        line_width = sum(length(t) for t, _ in line)
        justify = region.get("justify") or "CENTER"
        # A string of its own width grows from its anchor: the host's
        # estimated width can be narrower than the drawn glyphs.
        anchor = region.get("anchor") or ""
        if not region.get("wrap") and anchor != "CENTER":
            justify = "LEFT" if anchor.endswith("LEFT") else "RIGHT" if anchor.endswith("RIGHT") else justify
        if justify == "LEFT":
            cx = x
        elif justify == "RIGHT":
            cx = x + w - line_width
        else:
            cx = x + (w - line_width) / 2
        baseline = y + index * line_height + (line_height - size) / 2 + size * 0.88
        for text, color in line:
            for piece, face in pieces(text, font, fallback):
                draw.text((cx, baseline), piece, font=face, fill=color, anchor="ls", stroke_width=1, stroke_fill=(0, 0, 0))
                cx += draw.textlength(piece, font=face)


def blend(image, box, color):
    x0, y0 = int(max(box[0], 0)), int(max(box[1], 0))
    below = image.getpixel((min(x0, image.width - 1), min(y0, image.height - 1)))
    return rgb(color, below)


FLAT = ("chatframebackground", "white8x8", "ui-statusbar")


def flat(texture):
    return not texture or any(name in texture.lower() for name in FLAT)


def opacity(region):
    return region.get("alpha") or 1


def draw_region(image, draw, region, x, y, w, h, font_path):
    if region["kind"] == "FontString":
        draw_text(draw, region, x, y, w, font_path)
        return
    name = region.get("name")
    if region.get("blend") == "ADD" and not flat(region.get("texture")):
        # Additive glows and sparks light what is under them; a placeholder would hide it.
        return
    if region.get("backdrop") or region.get("border"):
        box = [x, y, x + max(w, 1) - 1, y + max(h, 1) - 1]
        if name == "banish":
            # The native Banish frame carries transparent edge padding round its visible border.
            box = [x + 6 * SCALE, y + 12 * SCALE, x + w - 6 * SCALE - 1, y + h - 12 * SCALE - 1]
        fill = blend(image, box, region["backdrop"]) if region.get("backdrop") else None
        outline = blend(image, box, region["border"]) if region.get("border") else None
        # A one-pixel edge is SCALE render pixels wide, so adjacent edges meet as they do in the client.
        draw.rectangle(box, fill=fill, outline=outline, width=SCALE if name != "banish" else 2)
    elif name != "icon" and "interface\\icons\\" in (region.get("texture") or "").lower():
        # A game icon is not redistributed: a placeholder lettered from its file name
        # ("Spell_Shadow_ShadowBolt" SB), dimmed as its vertex color dims it.
        box = [x, y, x + max(w, 1) - 1, y + max(h, 1) - 1]
        shade = sum((region.get("color") or [1, 1, 1])[:3]) / 3 * opacity(region)
        draw.rectangle(box, fill=blend(image, box, [0.23, 0.19, 0.28, shade]),
                       outline=blend(image, box, [0.5, 0.38, 0.58, shade]), width=2)
        words = [part for part in region["texture"].replace("/", "\\").split("\\")[-1].split("_") if not part.isdigit()]
        letters = "".join(ch for ch in (words[-1] if words else "") if ch.isupper())[:3]
        if letters and h >= 10:
            # In the top-left corner, clear of a cooldown count in the middle.
            font = ImageFont.truetype(str(font_path), max(8, int(h * 0.3)))
            draw.text((x + 3, y + 2), letters, font=font, anchor="lt",
                      fill=blend(image, box, [0.84, 0.69, 0.43, shade]))
    elif region.get("color") and not flat(region.get("texture")):
        # A tinted image (an icon, glow or art) is not redistributed: a translucent tinted outline.
        box = [x, y, x + max(w, 1) - 1, y + max(h, 1) - 1]
        color = list(region["color"][:3]) + [0.25 * opacity(region)]
        draw.rectangle(box, fill=blend(image, box, color), outline=rgb(region["color"]))
    elif region.get("color"):
        box = [x, y, x + max(w, 1) - 1, y + max(h, 1) - 1]
        alpha = (region["color"][3] if len(region["color"]) > 3 else 1) * opacity(region)
        if alpha >= 1:
            draw.rectangle(box, fill=rgb(region["color"]))
        else:
            # Composited per pixel, so what lies under a translucent wash still shows.
            left, top = int(box[0]), int(box[1])
            size = (int(box[2] - box[0]) + 1, int(box[3] - box[1]) + 1)
            image.paste(rgb(region["color"]), (left, top, left + size[0], top + size[1]), Image.new("L", size, int(alpha * 255)))
    elif name == "icon":
        # Placeholder for the native spell or item icon, which is not redistributed.
        draw.rectangle([x, y, x + w - 1, y + h - 1], fill=(58, 48, 72), outline=(128, 97, 148), width=2)
        cx, cy, r = x + w / 2, y + h / 2, min(w, h) * 0.3
        draw.polygon([(cx, cy - r), (cx + r * 0.6, cy), (cx, cy + r), (cx - r * 0.6, cy)], fill=(214, 176, 110))
    elif name == "native card art":
        draw.rectangle([x, y, x + w - 1, y + h - 1], fill=(44, 40, 50), outline=(90, 84, 96))


def render(dump, output, title):
    font_path = FONTS.get(dump["locale"], FONTS["default"])
    groups = dump["groups"]
    columns = max(1, int(dump.get("columns") or 1))
    cell_w = max(g["w"] for g in groups) * SCALE + PAD
    rows = [groups[i:i + columns] for i in range(0, len(groups), columns)]
    row_heights = [max(g["h"] for g in row) * SCALE + PAD + 22 for row in rows]
    width = int(cell_w * min(columns, len(groups)) + PAD)
    height = int(sum(row_heights) + PAD + 26)
    image = Image.new("RGB", (width, height), BACKDROP)
    draw = ImageDraw.Draw(image)
    caption = ImageFont.truetype(str(font_path), 13)
    draw.text((PAD, 8), title, font=caption, fill=(200, 200, 200))
    top = 34
    for row, row_height in zip(rows, row_heights):
        for column, group in enumerate(row):
            left = PAD + column * cell_w
            draw.text((left, top), group["label"], font=caption, fill=(150, 150, 150))
            for region in group["regions"]:
                x, y = left + region["x"] * SCALE, top + 22 + region["y"] * SCALE
                draw_region(image, draw, region, x, y, region["w"] * SCALE, region["h"] * SCALE, font_path)
        top += row_height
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
