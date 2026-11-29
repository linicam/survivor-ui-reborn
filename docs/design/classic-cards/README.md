# Classic cards — product design reference

**Status:** accepted direction for PR #11, refined for modifier-associated forecasts, worn-jewelry totals, caps and Luck. Not a shipped UI or proof of native acceptance. It is independent of any agent's local files.

## Target reference

### Simplified Chinese

![Chinese Classic card design target](classic-target-zhCN.svg)

### English

![English Classic card design target](classic-target-enUS.svg)

Each card is drawn on a 238 × 328 logical-unit frame (the inspected native Reborn 0.8.3 size), shown enlarged for legibility. The four cards show a multi-affix skill upgrade with its forecast under the damage change, a ring growth with worn-jewelry and character totals, a skill reaching its own cap, and a Luck growth. These editable SVGs are design drawings, not screenshots from Lua or the game. The icons are original schematic placeholders; use actual native icons in production. The example rarity is illustrative, not an assertion about the recorded offer. Fonts, button shape, spacing and colors are representative; use the native palette, actual runtime frame dimensions, supported fonts and control ownership.

## Required hierarchy

1. **Selected incremental upgrade**: the largest, easiest-to-scan modifier text, colored by the card's native rarity. Use the same hierarchy for structured new-item offers and upgrades.
2. **Identity**: readable rarity, actual name/icon, rank or acquisition/upgrade mode, and native keyboard shortcut. Rank transitions use an arrow.
3. **Cumulative modifier / worn-jewelry total**: muted, smaller type, stacked directly below its change. Keep the native totals visible; do not move them into hover or repeat them elsewhere.
4. **Derived values, under the change they belong to**: an effective skill value (per projectile, per hit), a character-wide before/after, a relative benefit, an effective cooldown or coverage, or a cap state. Each sits directly under its change and total, not in a separate panel at the foot of the card. Positive predictions may use restrained green and may be prominent, but never larger than the selected change. An unavailable prediction is omitted on its own, without a placeholder or a change to the rest of the layout.
5. **Controls and metadata**: native Banish, capacity, replacement warnings and special effects remain legible and actionable. Do not invent controls or show Banish when unavailable.

## Semantic examples

- Searing Pain: selected +34% damage and -23% cooldown; cumulative damage 86% → 149%, cooldown reduction 10% → 31%; estimated damage per projectile 608 → 815 (rounded prediction). Cooldown is not part of the damage estimate.
- Band of Accuria: selected damage increase +10.3 percentage points, worn-jewelry total 184.3% → 194.6%, hero damage bonus 251% → 261.3%, relative direct damage gain +2.93% under the verified same-context assumptions. The native comparison totals combine every worn piece for that stat (Session 033: a trinket growth starts from 115.1% Luck, its own 67.1% plus the amulet's 48%), so they are labelled Jewelry total / 首饰累计, not item totals. The numbers are an illustrative research example, not a reason to bypass freshness gates.
- Demonic Knowledge: make the selected demon damage upgrade primary and show the cumulative demon bonus once, as its total. It is not an actual summon hit prediction. Its attack-interval lines have a native skill-local cap (`haste_cap = 20`): the native preview total is the raw compounded value and stays visible, and a short line says when the skill reaches or has reached its own cap ("Own cap 20%: 13% → 20% applies"). Other abilities and buffs can still shorten the demons' interval; never present the skill's cap as a cap on the final interval.
- Caps and zero gains: distinguish already at cap, reaches cap after this pick, overflow, unknown raw excess, and jewelry growth without character gain. A verified zero gain caused by a known cap is shown (0% with its cap), unlike an unavailable calculation, which is omitted.
- Luck: on a reliable Luck change, show the hero's Luck and the per-card Legendary chance before and after under the change; expected modifier strength and jewelry growth multiplier belong in hover or the Guide. The guardian hoard bonus stays excluded.
- Critical jewelry: distinguish conditional expected damage from a direct damage gain. Do not show per-skill forecasts on jewelry.
- Non-damage modifiers: retain reliable attribute changes, no damage or DPS estimate. Defensive, health, gold and pickup stats get no new benefit forecasts. Amulet next-rank totals are not necessarily deltas. Preserve special effects and replacements without inventing a formula.

## Layout and interaction acceptance

- The two drawings demonstrate the visual hierarchy, not fixed coordinates or a requirement to fill all vertical space. Use shared production layout helpers; adapt to native card dimensions, long names, multiple affixes and different text/UI scales. Keep primary rows and related totals visually associated across a hand.
- Do not use a tiny label, overlapping side columns, hard truncation, a giant secondary forecast or a large empty forecast panel as a fallback. Unsupported or stale values remain absent, while native offer information remains readable.
- Use consistent localized compact values with at most two decimal places and no unnecessary trailing zeroes (zhCN 万/亿, enUS K/M/B/T); preserve exact values where supported by hover.
- Keep the selected offer visible in Classic mode during Shift wherever technically safe. Provide worn-item details via hover. Native mode retains its native interaction; do not interfere with native input or selection.
- Preserve keyboard/mouse, Banish, frame ownership, tooltip routing and style switches. Never change native game mechanics.

## Reproducible review

Compare the **production-rendered** whole hands and close-ups against these targets at native 0.8.3 dimensions, enUS and zhCN, normal and increased text scale. Cover new, grow, replace, empower, special-effect, long-name, multi-affix, high-magnitude and missing-forecast cases. Include native controls and hover behavior. Assert bounds, text fitting and hierarchy where practical. Publish actual renderer output separately under `docs/reviews/assets/PR-011/` and link it from the canonical PR report. Document deviations and tradeoffs rather than attempting a pixel-identical comparison with the conceptual SVGs.

The SVGs are not test fixtures for combat formulas and are not evidence that the renderer passes. Native font metrics, input, animation and packet timing still require actual gameplay acceptance.
