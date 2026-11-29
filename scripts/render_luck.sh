#!/usr/bin/env bash
# Host renders of the Reborn Luck card and the Guide's Luck page, enUS and
# zhCN at a normal and a larger (+2) font, from the production Lua on the
# frame stand-in. Run from the repository root:
#   bash scripts/render_luck.sh [output directory]
# Needs Lua 5.1 or later and Python 3 with Pillow (PYTHON=... to pick one).
set -euo pipefail
out="${1:-docs/reviews/assets/PR-011/polish}"
python="${PYTHON:-python3}"
lua="${LUA:-lua}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
for locale in enUS zhCN; do
  for size in normal large; do
    bump=0
    [ "$size" = large ] && bump=2
    "$lua" tests/render_luck_card.lua reborn "$locale" "$bump" "$work/luck.json"
    "$python" scripts/render_frames.py "$work/luck.json" "$out/luck-$locale-$size.png" \
      --title "Reborn Luck card - $locale - font +$bump - host render"
    "$lua" tests/render_guide_luck.lua reborn "$locale" "$bump" "$work/guide.json"
    "$python" scripts/render_frames.py "$work/guide.json" "$out/guide-luck-$locale-$size.png" \
      --title "Reborn Guide Luck page - $locale - fonts +$bump - host render"
  done
done
