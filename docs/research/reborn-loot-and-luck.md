# Reborn loot and Luck (0.8.3, with 0.8.4 and 0.8.6–0.8.8 changes)

## Version boundary and sources

These rules describe Reborn 0.8.3, release serial 1795892367 (a release timestamp of 2026-11-28 18:59 UTC). Sessions 036 and 037 and the user's reported missing set drops were all on 0.8.3. Earlier versions are covered only where noted. The values come from the public update host's 0.8.3 release manifest and the content tables embedded in that release's game executable. The values below are configuration. The compiled simulation combines them, and this document describes the combination only where the configuration's own comments or the official content reference state it. The private bundle pins the manifest, the executable hash and the extraction script, and records the exact values. [Private 0.8.3 evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/cebdeab1c4363456370bcfe1ff6e0acf37ac1838/research/PR-011-083) · [Content reference](https://azreborn.com/guides/content-reference)

The earlier 0.7.4 extract and the historical zone "boss gear rarity" tables are superseded for the rules below.

### Reborn 0.8.4

Reborn 0.8.4 is release serial 1795979932 (2026-11-29 19:18:52 UTC). Its configuration changes only the set chances of four drop sources, each by exactly half again, and adds an empowerment threshold. Every other value in this document is unchanged in 0.8.4, read from the same tables: the card rarity weights and formula, the level term, the damage lines and jewelry growth, jewels, amulets, every source's drop chance, item count and rarity weights, the Campaign victory chests and Hunt bonus (`hunt_set_bonus` 0.25), the difficulty loot factors and the Torghast floor tables. [0.8.4 version delta](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/6664cf63451996ffadb19c16cc6b262a541e4925/research/PR-011-084)

| Source | 0.8.3 set chance | 0.8.4 set chance |
| --- | --- | --- |
| Elite (after its 8% drop chance) | 0.4% | 0.6% |
| Boss | 5% | 7.5% |
| Final boss (2 items) | 12% | 18% |
| Rift boss | 8% | 12% |
| Torghast floor bosses, premium shares, shop chests | unchanged | unchanged |

- `cards.toml` adds `min_gain = 0.01` to the amulet empowering card: it is dealt only while the next rank adds at least 1% of the amulet's numbers. The table's comment puts that at "a legendary to rank 30, a Common amulet to rank 13". The changelog wording ("from rank 3" for legendary amulets) does not match this comment. The rank curve is compiled, so neither reading is verified. SurvivorUI does not model which cards the server deals.
- The Luck odds give a card's rarity when that card is dealt. Whether a given upgrade is available at all (an amulet past its threshold, Dragonslayer's Ring at the 100% critical cap, a cooldown line for a spell at its floor) is decided by the server first and is not part of the rarity probability.

### Reborn 0.8.6 to 0.8.8

Reborn 0.8.8 is release serial 1796315237, compared with 0.8.5 (serial 1796045131). The card rarity weights and formula (`cards.toml`) and every drop source (`drops.toml`) are byte-identical to 0.8.5, so the Luck odds and the per-source chances above still hold. The campaign's item levels, difficulty factors and set rules changed. [0.8.8 version delta](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/39cc233cf40c7b98515ef189ec438b445170f146/research/PR-011-088)

- **Item level comes from the difficulty.** The campaign mode sets `[campaign_loot] ilvl = 210, set_ilvl = 234, level_step_scale = 6`: one Normal baseline for every campaign zone and a fixed Normal set item level. The Content reference says each higher difficulty adds the item rules' `heroic_step` (6) to both and that "the zone still names the set pool". The zone's own `ilvl` remains in its table but no longer sets the campaign's item level. Observed on 0.8.8: a tier is 36 levels, the heroic step times `level_step_scale` (Normal 210, Heroic I 246, … Heroic V 390; sets 234 … 414, matching `ilvl_cap = 414` and the compact scale's conversion, `legacy_item_levels`: old level L reads as 150 + 6L). Sessions 010 and 011 (addon `ac064d4`, the first with drop recording) record 23 drops: Naxxramas Heroic II gave 271–296 with both set pieces at 306 (baseline 282, set 282 + 24), and Borean Tundra Heroic III gave 307–337 with its set piece at 342 (baseline 318). The spread and source bonuses keep every drop inside its tier's 36-level band.
- **Item strength.** `units = 0.083333333 + ilvl × 0.0027777778`, which equals the old `0.5 + L / 60` at L = (ilvl − 150) / 6, so the Normal-to-Heroic V stat budgets carry over.
- **Set pool by zone position.** Each pair of zones keeps its class set rarity (Common or Uncommon, Uncommon, Rare, Epic, PvP, Legendary), and the last pair adds the expansion's tier (Exotic, Mythic, Elementium). The big bonus needs six armor pieces at 3 stars (`set_rules.pieces = [4, 6]`) and is empowered ×1.5 when those six reach 5 stars. Mythic now uses the Legendary scales.
- **Difficulty.** Health `[1.0, 1.79, 2.2, 2.7, 3.3, 4.0]` and damage `[1.0, 1.65, 1.9, 2.15, 2.45, 2.8]` from Normal to Heroic V (Heroic II–V were 1.97–2.72 and 1.77–2.16). The loot factors `[1.0, 1.3, 1.4, 1.5, 1.6, 1.7]`, marks, experience and star caps `[2, 2, 3, 3, 4, 5]` are unchanged. Normal and Heroic I are open; `heroic_progression` unlocks each further tier for the account with a finale victory, on the highest unlocked tier, in a campaign that has not counted yet.
- **Bags.** Each class bag starts at 500 (max 600) and the bank at 1,000 (max 1,250); `legacy_start` keeps bought space. Boss trophies are declared but disabled.

### Reborn 0.8.9

Reborn 0.8.9 is release serial 1796335842, compared with 0.8.8. `cards.toml` and the drop chances are unchanged, so the Luck odds above still hold. [0.8.9 version delta](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/950329cc077a69403ab2a996db65ed0329b88323/research/PR-011-089)

- **Difficulty.** Health and damage factors are unchanged. `enemy_damage_reduction = [0, 2, 4, 6, 8, 10]` and `boss_damage_reduction = [0, 6, 11, 16, 21, 28]` cut the damage ordinary enemies and bosses take from Normal to Heroic V, so their effective health factor is `health / (1 − reduction)`: 4.44 and 5.56 at Heroic V. The gear planner's demand uses these factors.
- **Heroic V drop floor.** `tier_minimum` (from tier 5) gives each item at least Uncommon from elites and Rare from bosses; the final boss's two items are at least Epic and Rare.
- **Item strength.** `units = 1.0 + ilvl × 0.0025`, plus 0.014 per level above 270 (0.0075 for health and armor). Affix `per_unit` rises for area (1.6), cooldown (1.0), critical chance (0.7) and critical damage (2.6), and gear critical chance is capped at 50. SurvivorUI reads observed item values, not these constants.

### Reborn 0.8.10

Reborn 0.8.10 (serial 1796346358) changes only the drop floors and the sell and salvage returns among the loot rules. `tier_minimum` now gives elites and bosses at least Rare from Heroic III, bosses Epic from Heroic V, the final boss Epic, and rifts Epic from Heroic V; `sell_and_salvage_percent = 110` matches the notes' +10% gold and dust. `cards.toml` and the drop chances are unchanged. [0.8.10 version delta](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/950329cc077a69403ab2a996db65ed0329b88323/research/PR-011-0810)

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

## Luck growth outlook

Luck changes what a card is worth through its rarity. The 0.8.3 `cards.toml` (SHA-256 `a9232e96…`) gives the per-rarity values, Common to Legendary:

| Value | Common | Uncommon | Rare | Epic | Legendary | `cards.toml` |
| --- | --- | --- | --- | --- | --- | --- |
| Weight | 60 | 25x | 10x² | 4x³ | x⁴ | lines 15, 26, 37, 48, 59 (comment lines 5–6) |
| Damage line on a rank card | +18% | +25% | +34% | +46% | +65% | line 71 (`card_line` "damage") |
| Ring or trinket pick, times its Common pick | 1.0 | 1.4 | 1.8 | 2.4 | 3.2 | lines 17, 28, 39, 50, 61 (`jewel_gain`) |
| Lines on a rank card | 1 | 1 | 1 | 1 | 2 | lines 16, 27, 38, 49, 60 (`lines`) |

- Rings and trinkets take this rarity roll and these multipliers. Line 1 says the file deals the level-up hands and the jewelry offers. Line 7 defines `jewel_gain` as a ring's or trinket's pick times its base. In 70 same-state comparisons across Sessions 033, 035 and 037, the offered growth of one piece at one worn total follows the `jewel_gain` ratios. The largest deviation is 0.06, from gains printed to 0.1. Mark of the Chosen at a worn 48.1% offered +5.4 (Common), +12.9 (Epic) and +17.2 (Legendary) in Session 037. Amulets keep their fixed rarity and are not part of this outlook.
- A new spell's card carries one line a step lower (line 66). A Common new spell has none, and a Legendary new spell has +46%. Session 037 shows this on every new-spell card by rarity.
- A Legendary rank card's extra line is a second line, not a second +65% damage. Of six distinct Legendary rank cards in Sessions 036 and 037, four carry two lines and two carry one. None carries two damage lines. Three carry the +65% damage line (for example `d65 u60`, `d65 t2`, and `d65` alone). Another type (targets, cooldown, duration) takes the other slot. Which line the game draws is compiled. The outlook therefore counts at most one damage line per card.

`SurvivorUI_LuckOutlook(luck, level, handSize)` in `XpBar.lua` is the one shared calculation. `luck` is the sheet's share (1.09 for +109%), and `handSize` is 3 by default, 4 for Opening Hand's first level-up (`account/tree.toml` line 85). It returns:

- `probabilities`: the five odds.
- `legendary`: a card's Legendary chance.
- `legendaryHand`: `1 − (1 − legendary)^handSize`. Each card is rolled on its own.
- `skillDamage`: `E_skill = Σ P(r) × damage_line(r)`, the expected strength of one damage line. It lies between 18 and 65 and grows with Luck toward 65.
- `jewelryGrowth`: `E_jewelry = Σ P(r) × jewel_gain(r)`, the expected ring or trinket pick as a multiple of its Common pick.

These are rarity-weighted averages of one card. They are not DPS, the value of the best card in a hand, or long-term damage. They also leave out the hoard bonus.

| Sheet Luck | Level | Legendary a card | In 3 cards | In 4 cards | `E_skill` | `E_jewelry` |
| --- | --- | --- | --- | --- | --- | --- |
| +0% | 1 | 1.0% | 3.1% | 4.1% | +23.0% | ×1.26 |
| +0% | 30+ | 2.4% | 6.9% | 9.1% | +25.3% | ×1.37 |
| +50% | 30+ | 6.1% | 17.3% | 22.4% | +29.6% | ×1.58 |
| +109% | 30+ | 12.4% | 32.7% | 41.0% | +34.6% | ×1.82 |
| +200% | 30+ | 23.1% | 54.5% | 65.0% | +41.2% | ×2.13 |

The XP bar, its Luck card and the Guide's Luck page read this function. The bar shows the Luck the cards roll with, the sheet's Luck plus the level's share (1% a level, 30% from level 30), and beside it a card's Legendary chance. The Reborn character sheet leaves the level's share out, so the bar reads higher than the sheet. When stored levels or a larger font leave no room, it shows the Legendary chance alone. The ribbon, the side odds and their stored settings (`SurvivorUIDB.xpBar*`) are unchanged. The hover card keeps the full table and names the level's share apart. It adds the average damage line and jewelry growth, with a note that they are rarity-weighted averages, not DPS. The Guide's Luck page gives the same numbers at the slider's Luck, level 30 and up. The page's "?" explains the Legendary card's second line.

## Luck card provider

`SurvivorUI_RebornLuckOffer(hand, card)` in `XpBar.lua` serves `CardsNotice.lua`. For a jewelry card that moves Luck, it returns, when reliable:

```
{ luckBefore, luckAfter,           -- character sheet Luck, percent (88 = +88%)
  legendaryBefore, legendaryAfter, -- a card's Legendary chance, percent
  skillBefore, skillAfter,         -- E_skill, percent
  jewelryBefore, jewelryAfter }    -- E_jewelry, a multiplier
```

Otherwise it returns `nil` and one of `reborn`, `jewel_card`, `no_luck`, `run_scope`, `character_sheet`, `sheet_level`, `pending_choice` or `sheet_mismatch`. Both sides use the run's current level, and the hoard bonus is excluded.

- **Additivity.** The character sheet's Luck (`AZS_RUNSTATS.luck`, whole percent) is the character's own Luck plus the worn jewelry's Luck, in percentage points. In 22 confirmed choices on 0.8.2 (Sessions 033 and 035), the sheet minus the card's worn-jewelry total stays between 39.6 and 40.5. That is the character's own 40% within whole-percent rounding. For example, Session 035 seq 913–917: the sheet read 70, the Kelp's empowering took the worn 30% to 48%, and the next sheet read 88. The 0.8.3 recorder build keeps no sheet Luck, so 0.8.3 additivity is carried over, not observed.
- **Mapping.** The wire `detail` totals (`幸运=78.1%=96.1%=+`) are worn-jewelry totals, not the sheet. The pick moves the sheet by `after − before` percentage points: `luckAfter = sheet + after − before`. An amulet that replaces the Kelp shows `幸运=98.8%=68.8%=-` and lowers it. A new piece or a first amulet carries no totals and adds the Luck in its effect (`幸运+22.5%`, `Luck +22.5%` or `+22.5% Luck`). A growth card with no totals moves no stat. A card with two Luck lines, or with none, returns `no_luck`.
- **Freshness.** The sheet must arrive (`AZSSTATS`) in the same run (`SurvivorUI_RebornRunId`), at the current level, while the run is choosing, playing or paused. It must also arrive after the last jewelry pick (an `AZSCMD` `pick` on a jewelry hand). Spell cards carry no Luck line in 0.8.3 (`cards.toml` line types), so a spell pick does not block. As a sanity check, the sheet must hold at least the card's worn total, within a point. In Session 037 all 26 Luck offers met these gates. That session is truncated, so this is a lower bound on gaps, not a guarantee.
- **Limits.** A sheet that arrives after a jewelry pick but before the server applies it would pass. The recorded order (pick, then the changed sheet) has not shown this. The provider adds no polling.

Reproduction: [private calibration bundle](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/9e78ecbaa63aef7edb19b5f13fda984dbb520da5/research/PR-011-luck). `tests/test_reborn_luck.lua` covers the values, the per-hand chances, the bound on `E_skill` and every provider gate.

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
- The XP bar, its Luck card and the Guide's Luck page read one odds function, `SurvivorUI_CardOdds`, and one outlook, `SurvivorUI_LuckOutlook`, both in `XpBar.lua`. The bar shows the sheet's Luck plus the level's share and a card's Legendary chance. The card names the level's share apart (`Luck 109% + level 30% (Lv. 30)`). Both surfaces carry the same 0.8.3 note: the odds cover spell, ring and trinket cards, amulets have fixed rarities, the hoard bonus is not included, and Luck's effect on permanent gear drops is not established. `tests/test_reborn_luck.lua` checks the odds, the outlook, the provider, the wording and the layout in enUS and zhCN at a normal and a larger font. The other Reborn Guide pages are audited in [Reborn Guide audit](reborn-guide-audit.md). `scripts/render_visuals.py` writes the host renders ([Host visual tests](../VISUAL_TESTING.md)). They use the shipped Noto fonts in place of the client fonts, so the legend spacing and wrapping can differ from the client.
- The addon's equipment observations copy every scalar field of the native armor rows, so the 0.8.3 additions (item level, kind, affixes and set counts) do not break them. No addon feature reads class bags, the bank, salvage or forge prices.

For a future comparison with another release, use its manifest and `fetch_release.py` to extract the same tables, then compare `cards.toml`, `items/drops.toml`, `items/rules.toml`, `gear/set_rules.toml` and the mode tables. Record the world, tier, class, difficulty, source, collection and reward eligibility for each observed drop.
