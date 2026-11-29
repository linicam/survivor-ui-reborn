# Classic cards — product design reference

**Status:** approved direction for PR #11 refinement, not a shipped UI or proof of native acceptance. This is a durable visual reference recreated from the two card examples in the product discussion. It is independent of any agent's local files.

## Target reference

### Simplified Chinese

![Chinese Classic card design target](classic-target-zhCN.svg)

### English

![English Classic card design target](classic-target-enUS.svg)

Each card is drawn on a 238 × 328 logical-unit frame (the inspected native Reborn 0.8.3 size), shown enlarged for legibility. These editable SVGs are design drawings, not screenshots from Lua or the game. The icons are original schematic placeholders; use actual native icons in production. The example rarity is illustrative, not an assertion about the recorded offer. Fonts, button shape, spacing and colors are representative; use the native palette, actual runtime frame dimensions, supported fonts and control ownership.

## Required hierarchy

1. **Selected incremental upgrade**: the largest, easiest-to-scan modifier text, colored by the card's native rarity. Use the same hierarchy for structured new-item offers and upgrades.
2. **Identity**: readable rarity, actual name/icon, rank or acquisition/upgrade mode, and native keyboard shortcut. Rank transitions use an arrow.
3. **Cumulative modifier / item total**: muted, smaller type. Prefer stacking directly below the relevant primary modifier when columns get crowded.
4. **Derived values**: secondary effective skill damage or aggregated character attribute and relative benefit, only when supported by the verified model. Positive predictions may use restrained green. Never let them outweigh the primary upgrade.
5. **Controls and metadata**: native Banish, capacity, replacement warnings and special effects remain legible and actionable. Do not invent controls or show Banish when unavailable.

## Semantic examples

- Searing Pain: selected +34% damage and -23% cooldown; cumulative damage 86% → 149%, cooldown reduction 10% → 31%; estimated damage per projectile 608 → 815 (rounded prediction). Cooldown is not part of the damage estimate.
- Band of Accuria: selected damage increase +10.3 percentage points, item total 184.3% → 194.6%, hero damage bonus 251% → 261.3%, relative direct damage gain +2.93% under the verified same-context assumptions. The numbers are an illustrative research example, not a reason to bypass freshness gates.
- Demonic Knowledge: make the selected demon damage upgrade primary and show the cumulative demon bonus once, as a secondary value. It is not an actual summon hit prediction.
- Critical jewelry: distinguish conditional expected damage from a direct damage gain. Do not show per-skill forecasts on jewelry.
- Non-damage modifiers: retain reliable attribute changes, no damage or DPS estimate. Amulet next-rank totals are not necessarily deltas. Preserve special effects and replacements without inventing a formula.

## Layout and interaction acceptance

- The two drawings demonstrate the visual hierarchy, not fixed coordinates or a requirement to fill all vertical space. Use shared production layout helpers; adapt to native card dimensions, long names, multiple affixes and different text/UI scales. Keep primary rows and related totals visually associated across a hand.
- Do not use a tiny label, overlapping side columns, hard truncation, a giant secondary forecast or a large empty forecast panel as a fallback. Unsupported or stale values remain absent, while native offer information remains readable.
- Use consistent localized compact values with at most two decimal places and no unnecessary trailing zeroes (zhCN 万/亿, enUS K/M/B/T); preserve exact values where supported by hover.
- Keep the selected offer visible in Classic mode during Shift wherever technically safe. Provide worn-item details via hover. Native mode retains its native interaction; do not interfere with native input or selection.
- Preserve keyboard/mouse, Banish, frame ownership, tooltip routing and style switches. Never change native game mechanics.

## Reproducible review

Compare the **production-rendered** whole hands and close-ups against these targets at native 0.8.3 dimensions, enUS and zhCN, normal and increased text scale. Cover new, grow, replace, empower, special-effect, long-name, multi-affix, high-magnitude and missing-forecast cases. Include native controls and hover behavior. Assert bounds, text fitting and hierarchy where practical. Publish actual renderer output separately under `docs/reviews/assets/PR-011/` and link it from the canonical PR report. Document deviations and tradeoffs rather than attempting a pixel-identical comparison with the conceptual SVGs.

The SVGs are not test fixtures for combat formulas and are not evidence that the renderer passes. Native font metrics, input, animation and packet timing still require actual gameplay acceptance.
