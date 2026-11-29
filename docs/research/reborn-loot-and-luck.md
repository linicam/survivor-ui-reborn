# Reborn loot and Luck (0.8.3)

## Version boundary and sources

These rules describe Reborn 0.8.3, release serial 1795892367 (a release timestamp of 2026-11-28 18:59 UTC). Sessions 036 and 037 and the user's reported missing set drops were all on 0.8.3. Earlier versions are covered only where noted. The values come from the public update host's 0.8.3 release manifest and the content tables embedded in that release's game executable. The values below are configuration. The compiled simulation combines them, and this document describes the combination only where the configuration's own comments or the official content reference state it. The private bundle pins the manifest, the executable hash and the extraction script, and records the exact values. [Private 0.8.3 evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/cebdeab1c4363456370bcfe1ff6e0acf37ac1838/research/PR-011-083) · [Content reference](https://azreborn.com/guides/content-reference)

The earlier 0.7.4 extract and the historical zone "boss gear rarity" tables are superseded for the rules below.

## Luck and offer rarity

`cards.toml` defines the rarity roll for the level-up hands and the jewelry offers. Every card's rarity is rolled on its own, with weights `60 : 25x : 10x² : 4x³ : x⁴` (Common to Legendary), where `x = 1 + Luck + min(level / 100, 0.3)` plus a guardian hoard's bonus. Luck is the share the character sheet reports (`AZS_STATS.luck`, 1.09 for +109%). These are the original game's weights, so SurvivorUI's existing odds model applies to spell cards, rings and trinkets.

| Luck, level 30 or higher | Common | Uncommon | Rare | Epic | Legendary | A Legendary among 3 cards |
| --- | --- | --- | --- | --- | --- | --- |
| +0% | 49.6% | 26.8% | 14.0% | 7.3% | 2.4% | 6.9% |
| +50% | 35.0% | 26.3% | 18.9% | 13.6% | 6.1% | 17.3% |
| +109% | 22.7% | 22.6% | 21.6% | 20.7% | 12.4% | 32.7% |
| +200% | 11.7% | 16.1% | 21.2% | 28.0% | 23.1% | 54.5% |

- Amulets are not rolled this way. Each fixed amulet in `amulets.toml` has its own rarity, so the original game's "amulets roll with +50% Luck" rule does not apply. Legendary amulets (`legends.toml`) are separate entries. How often an offer contains one is set in compiled code and is not established.
- A guardian hoard adds a bonus to `x`. Its 0.8.3 value is compiled and not configured, so the original game's +25% is not assumed.
- The 0.8.3 changelog's "Luck once again makes Legendary accessory cards more likely" agrees with this rule applying to ring and trinket offers again. Which earlier builds omitted it cannot be established from 0.8.3 material.
- 0.8.3 Luck sources: Gnome racial +20%, Blood Elf racial +10%, the account talents Lucky (`luck_pct = 3`, three ranks) and Lucky Star (+6%), the Mage, Priest, Rogue and Warlock luck talents (Arcane Subtlety, Silent Resolve, Initiative, Suppression), the Mark of the Chosen trinket (base 0.15, up to five times its base), the Pristine Enchanted South Seas Kelp amulet (+30%) and the `luck` item affix.
- Permanent drops have their own weights, set chances, star odds and difficulty loot factor (below). Their configuration has no Luck term. The compiled code could still read Luck, but no 0.8.3 source or observation indicates that it does.

## Permanent gear drops

`items/drops.toml` names five sources. Combat sources roll `chance` once per hero, then roll `count` items with the rarity `weights`. `set_chance` is the chance that a drop is a piece of the class's set. Both the weights and the set chance are stated before the difficulty loot factor.

| Source | Drop chance | Items | Set chance | Rarity weights |
| --- | --- | --- | --- | --- |
| Elite | 8% | 1 | 0.4% | Common 60, Uncommon 30, Rare 8, Epic 2, Legendary 0.2 |
| Boss | 100% | 1 | 5% | Uncommon 60, Rare 30, Epic 9, Legendary 1 |
| Final boss | 100% | 2, item level +4 | 12% | Rare 70, Epic 26, Legendary 4 |
| Rift boss | 100% | 1 | 8% | Rare 55, Epic 37, Legendary 8 |
| Shop chest | exact | 1 | 0 | The chest's own rarity |

- Difficulty loot factor, Normal to Heroic V: 1.0, 1.3, 1.4, 1.5, 1.6, 1.7. The mode table describes it as "the chance gear drops". `rules.toml` says it lifts rarities from Rare upward. The configuration does not say whether it multiplies the set chance.
- Every drop is for the class being played (`for_class = 1.0`). Set pieces are Epic. Set protection is off, so duplicates can drop.
- Star caps by tier, Normal to Heroic V: 2, 2, 3, 3, 4, 5. A Heroic tier adds a band of item levels (`heroic_step = 6`). Expansion minimums raise enemy gear to at least Uncommon (TBC), Rare (WotLK) or Epic (Cataclysm).
- Random-item set pieces wake their bonuses at two and four pieces (`rules.toml`). The original class armor rules (4 and 8 pieces, 1 and 3 stars, empowered by eight five-star pieces) remain in `gear/set_rules.toml` for legacy armor. The 0.8.3 native item tooltip counts set pieces against the two-and-four rule.

## Campaign rewards

The standard mode's `[victory_chests]` table:

- The reward window is 90 seconds, after which chests are collected automatically.
- The Hunt goal is 15 separate guardian encounters before the final boss. `hunt_set_bonus = 0.25` adds to the set drop chance of the Hunt chest.
- The time goal allows 120, 135, 150, 165, 180 or 195 seconds after the scheduled final boss, Normal to Heroic V.
- The victory chest holds the campaign's usual enemy gear. The time and Hunt chests use the boss source. The optional fourth chest uses the Rift source.

Taken at face value, a completed Hunt chest rolls with about 5% + 25% set chance before the loot factor. That makes the Hunt the most set-rich Campaign route. Exact rates still depend on how the compiled code applies the bonus and the loot factor.

## Torghast

The Torghast mode is an endless tower with a boss floor every six floors and a guardian holding the exit of regular floors from floor 9. Each floor band takes its item level and equipment pool from a reference zone. Set drops use that world's class set, or the named regular tier where the world has none. Premium set tiers roll only from floor bosses.

| From floor | Reference zone | Regular set tier | Floor boss set chance | Premium share of boss set rolls |
| --- | --- | --- | --- | --- |
| 1 | Warsong Gulch | Common | 5% | |
| 12 | Arathi Basin | Uncommon | 8% | |
| 18 | Naxxramas | Rare | 12% | |
| 24 | Eye of the Storm | Rare | 14% | |
| 30 | Shadowmoon Valley | Rare | 16% | |
| 36 | Sholazar Basin | Epic | 18% | |
| 42 | Tol Barad | Epic | 20% | Mythic 10% |
| 48 | Firelands | Epic | 25% | Mythic 8%, Elementium 8% |

The boss set chance is stated before loot bonuses.

## Bags, bank, salvage and stars

- Each class has its own bag: 100 slots, growing in steps of 10 up to 200 for 2,000 gold a step. Every class of the account shares a bank: 50 slots, growing in steps of 25 up to 300 for 1,500 gold a step. A class keeps up to five outfits.
- Salvage dust adds one rarity's worth of dust per 200 item levels, rounded down before the star multiplier. A set piece adds 4 more.
- A star upgrade at the forge costs the base forge price plus the item's salvage dust times the target star rank. The item keeps its level and affix types.

## Addon calculation audit

- The Reborn character pane reads the native character sheet. Its compatibility `AZS_STATS.dmg` is a factor and the parallel `AZS_RUNSTATS.dmg` is in whole percentage points. It does not imply a per-skill damage number. The forecast uses scoped native values and reports item contribution, worn stat projection and relative result separately.
- The legacy gear analyzer is suspended at runtime. Its model assumed deterministic class tiers and 4/8-piece sets, which describe the original armor rules rather than 0.8.3 random items. It supplies no rarity, star or set-drop chance.
- Reborn displays the 0.8.3 spell card, ring and trinket odds on the XP bar and in the Guide. It omits the original game's amulet column, hoard bonus and luck-source list, which do not match the 0.8.3 rules.
- The XP bar, its Luck card and the Guide's Luck page read one odds function, `SurvivorUI_CardOdds` in `XpBar.lua`. In Reborn the bar shows the character sheet's Luck alone, and the card names the level's share apart (`Luck 109% + level 30% (Lv. 30)`). Both surfaces carry the same 0.8.3 note: the odds cover spell, ring and trinket cards, amulets have a fixed rarity, the hoard bonus is not included and permanent gear drops have their own odds. `tests/test_reborn_luck.lua` checks the odds, the wording and the layout in enUS and zhCN at a normal and a larger font. `scripts/render_visuals.py` writes the host renders ([Host visual tests](../VISUAL_TESTING.md)). They use the shipped Noto fonts in place of the client fonts, so the legend spacing and wrapping can differ from the client.
- The addon's equipment observations copy every scalar field of the native armor rows, so the 0.8.3 additions (item level, kind, affixes and set counts) do not break them. No addon feature reads class bags, the bank, salvage or forge prices.

For a future comparison with another release, use its manifest and `fetch_release.py` to extract the same tables, then compare `cards.toml`, `items/drops.toml`, `items/rules.toml`, `gear/set_rules.toml` and the mode tables. Record the world, tier, class, difficulty, source, collection and reward eligibility for each observed drop.
