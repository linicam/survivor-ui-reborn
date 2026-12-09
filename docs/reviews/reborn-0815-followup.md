# Following the game's 0.8.15: Mythic, cooldowns, the Guide

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `5feccbb`), no PR.

## Request

After a review of the game's 0.8.15 notes against its own data, change what the addon needs to.

## Evidence

- The 0.8.15 game executable (update manifest serial 1796781109) and the one before it (0.8.14, the manifest's delta source) embed the game's content as TOML. Their `[difficulty]` tables differ only by a new last column: `max_tier` 5 to 6, "0 Normal, 1-5 Heroic I-V, 6 Mythic". Mythic: health 6.4, `enemy_damage_reduction` 15, `boss_damage_reduction` 42, `damage` 4.2 (Heroic V: 4.0, 10, 28, 2.8). The executable's tier names are Normal, Heroic I to V, Mythic; its own content names the mythic tier 神话 in Chinese.
- `items/rules.toml`: `heroic_tiers` 5 to 6, and the star caps and trophy drops gain a sixth tier.
- The public Data API's `spells.json` (`azreborn.com/data/v1/`) gives the 0.8.15 cooldowns; 13 differ from the addon's reference (2026-12-05), each matching a dated `TUNE 2026-12-06` change in the executable's spell files.
- The 0.8.15 notes: cooldown reduction no longer shortens the saves from a killing blow, and a save locks the others out for 30 sec. The executable lists `save_lockout_secs` among the run limits; its value is in the game's code.
- The Reborn Guide has no sets page (Luck, Damage, Crit, Cooldown, DoTs, Ground); the original game's Sets page is not shown in Reborn, so the new 4- and 6-piece rules need no change there. The README said the Guide covers marks, sets and jewels in Reborn; it does not.

## Change

- `Pace.lua`: tier 6 is "Mythic" (short "M"; zhCN 神话 / 神, ruRU too). `SurvivorUI_DifficultyKind` gives each tier its look (normal, heroic, mythic) and `SurvivorUI_DIFFICULTY_COLORS` its color, Mythic in gold.
- The tags of the tracker (`Tracker.lua`), its dial (`Dial.lua`) and the options' previews (`Options.lua`), Run History's difficulty chip and the kill pace tooltip use them.
- `RebornAnalysisModel.lua`: Mythic's factors in the map and gear demand tables. `RebornGear.lua`: tier 6 is a valid difficulty for the gear check.
- `RebornSpellReference.lua`: regenerated from the 0.8.15 `spells.json` (`scripts/generate_reborn_spells.py`).
- `Guide.lua`: a tip on the Reborn Cooldown page about the saves, in English and Simplified Chinese; `docs/research/reborn-guide-audit.md` records it.
- `README.md`, `README.zh-CN.md`: what the Guide covers. `CHANGELOG.md`, `CHANGELOG.zh-CN.md`: an Unreleased section for the work since v1.0.0. `REBORN_COMPATIBILITY.md`: the difficulty fields.

## Validation

- `tests/test_reborn_core_ui.lua`: tier 6's name, short tag, look and color; tiers 0 and 5 unchanged.
- `tests/test_reborn_analysis.lua`: Mythic's map numbers (health 640 / 0.85, boss health 640 / 0.58, boss hit 420); no tier past 6.
- `tests/test_reborn_gear.lua`: tier 6 resolves as ready, tier 7 as invalid.
- All CI mocked suites, replay fixtures, `test_hud_layout` (Lua 5.1), `validate_addon.py` on the tree and the ZIP.
- Host renders (production renderer, enUS and zhCN): the Guide's Cooldown page at normal and large text, the tip wrapping under the sheet line; the run tracker with the HUD scene set to tier 6, the tag a gold "M" / "神". The tier-6 scene was a local change to the render input only, not committed.

## Pending in game

- A Mythic run: the tracker's tag reads M (神) in gold, and its tooltip Mythic. Whether the game sends `AZS_ZONE.heroic` 6 on Mythic is inferred from the difficulty table and the gear rules, not yet seen in a capture.
