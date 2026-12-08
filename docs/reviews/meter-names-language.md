# Game names in the player's language

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `f3decf4`), no PR.
- Topic report: the direct-to-main workflow assigns no PR number.

## Report

The user's zhCN damage meter showed "The Eye of Hakkar" in English. The rows above it, such as 邪能余烬 and 邪能陨石, read in Chinese. The user asked for a careful check that every text shows in the right language.

## Findings

- The meter shows each row's name as the game's meter line sends it. Only the white damage and summons went through `SurvivorUI_Native`.
  - In the zhCN client, the game sends most sources in Chinese and some, such as this amulet's proc, in English.
  - The diagnostics do not record meter lines, so the full list of English sources cannot be read from sessions.
- `SurvivorUI_Native` (Locale.lua) translates through the original game's table, `LocaleData.lua`. That table has 哈卡之眼, but not most of Reborn's names.
- Reborn's content tables in the game's executable (0.8.11) give a Chinese name for:

| Kind | Total | Missing from `LocaleData.lua` |
|---|---|---|
| Spells | 242 | 137 |
| Jewels | 44 | 21 |
| Talents | 474 | 468 |
| Set bonuses | 11 | 11 |

- Session 078 (zhCN, game 0.8.13) was searched for every text field without Chinese. The game still sends these in English:
  - gear names, stat lines, implicit stats and set names (`AZSARMOR`, `AZSENDLOOT`);
  - a lair's area name.

  The game's own data has no Chinese for gear names (`zh` equals the English). The addon does not display those gear lines.
- The addon's own words: every `SurvivorUI_T`, `SurvivorUI_TF`, `SurvivorUI_OT` and `SurvivorUI_OTF` literal in `SurvivorUI/*.lua` has a zhCN entry. That is 0 missing, by a scan of the source.

## Change

- New `scripts/generate_reborn_names.py`:
  - reads the game's executable, which is not committed;
  - writes `SurvivorUI/RebornNames.lua`, 784 English-to-Chinese names of spells, jewels, amulets, legendary amulets, talents and set bonuses, from 0.8.11's content tables.
  - It follows `LocaleData.lua`, which was written the same way from the original game's tables. Loaded after it (`SurvivorUI.toc`).
- `SurvivorUI/Locale.lua`:
  - `SurvivorUI_Native` falls back to Reborn's names in the player's language;
  - `SurvivorUI_English` reads them back to English, so matching by name works for a Reborn name in Chinese too.
- `SurvivorUI/Meter.lua`:
  - every row's name shows through `SurvivorUI_Native`, except the party view's heroes;
  - so do the names in the Others tooltip and the title of a healing or boss-damage row's tooltip;
  - `name` stays the line's key.

  This covers the meter, Meter now and the extra meter windows, which share the row painter.
- `SurvivorUI/RunHistory.lua`: a saved run's loot names show through `SurvivorUI_Native`. A jewel there reads in Chinese; gear has no Chinese name and stays as the game named it.

## Validation

- New `tests/test_locale_names.lua` (in CI), 10 checks:
  - in zhCN: The Eye of Hakkar becomes 哈卡之眼, Elementium Signet becomes 源质图章戒指, Starfall becomes 星辰坠落, Improved Moonfire becomes 强化月火术, and Hunger of the Void becomes 虚空之饥;
  - a Chinese name and an unknown gear name stay as they are;
  - both tables read back to English;
  - in English: the English name.
- Lua 5.4: every CI mocked suite and every replay fixture pass. Lua 5.1: `test_locale_names`, `test_reborn_compat`, `test_run_history` and `test_reborn_core_ui` pass.
- `tests/test_hud_layout.lua` (Lua 5.1, enUS and zhCN, +0 and +2) passes 137823 checks, including its check for English left in zhCN.
- `python3 scripts/validate_addon.py` passes.

## Limitations

- The names come from 0.8.11's executable; the current game is 0.8.14. A name added or renamed since then is missing until the table is generated again.
- Only Simplified Chinese is generated, the addon's second language.
- A meter source named by neither table stays as the game sends it.

## In-game checklist (pending)

- On a zhCN client with an amulet or jewel that procs, such as The Eye of Hakkar, its meter row and tooltip read in Chinese.
- A saved run's loot in Run History shows its jewels in Chinese.
