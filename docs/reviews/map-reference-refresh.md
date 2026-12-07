# Map reference refresh to public content 839ea406fdbb52e2

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `abb1698`), no PR
- Topic report: there is no PR number under the direct-to-main workflow

## Finding

`SurvivorUI/RebornMapReference.lua` was generated on November 27 from public zones content `21071e86fee66ca7`. The public Data API now serves content `839ea406fdbb52e2` (`https://azreborn.com/data/v1/index.json`, December 6).

Changes from the old content:

- **Pages 2–4 health and late factors.** They now repeat page 1's sequence: 0.82, 0.97 … 3.26, 6.25, and 0 … 0.32, 0.4. The old content had rising values: 6.08 to 14.17 on page 2, 17 to 39.63 on page 3, and 42.8 to 99.79 on page 4. Some examples:
  - Blackwing Descent: 92.4 → 3.26
  - Dragon Soul: 99.79 → 6.25
  - Icecrown Citadel: 39.63 → 6.25
- **Dragon Soul's final boss.** Deathwing's base health is 70000, down from 102000.
- **Thirteen new maps:**
  - page 5, the twelve Pandaria maps from Terrace of Endless Spring to Siege of Orgrimmar;
  - Torghast on page 3, "An endless climb".
- Page 1 and the boss values of pages 2–4 are otherwise unchanged. `spells.json` gives the same `RebornSpellReference.lua`.

## Evidence that the new factors match the game

Rift boss maximum health (`boss_unit` events in Sessions 033–067, private diagnostics repository) follows this formula exactly in every map and difficulty recorded:

> health factor × final boss health × 15.6 × the tier's 1, 2.2, 2.7, 3.3, 4.0

The tier values are the 0.8.9 `[difficulty]` health values already in `RebornAnalysisModel.lua`.

| Map, difficulty | Observed | New factors | Old factors |
|---|---|---|---|
| Deepholm, Normal | 588,432 | 0.82 × 46000 × 15.6 = 588,432 | 42.8 × 46000 × 15.6 = 30.7M |
| Blackwing Descent / Dragon Soul, Heroic II | 10,405,138 / 15,015,000 = 1.4431 | 1.4430 | 1.1844 |
| Icecrown Citadel / Blackwing Descent, Heroic II | 1.2369 | 1.2369 | 0.2766 |
| Grim Batol / Blackwing Descent, Heroic II | 1.2085 | 1.2085 | 0.9318 |
| Uldum / Blackwing Descent, Heroic II | 0.2482 | 0.2482 | 0.4038 |
| Blackwing Descent, Heroic III and V | 12,769,942; 18,918,432 | × 2.7 and × 4.0 of Normal's 15.6 | — |

The old values could still have been right at the time, before a game update changed them. Either way, the current game matches the new content.

## Change

- `SurvivorUI/RebornMapReference.lua` is regenerated from `839ea406fdbb52e2`, with 61 maps.
- `scripts/generate_reborn_maps.py`:
  - A page's tiers go two per map over its first twelve maps.
  - A further map on a page has no stated tier and is written as `nil`. Torghast is the only one so far.
  - Before this change, the generator failed on Torghast with an index error.
- `RebornGearPlanner.lua`: the provenance string stored with a saved gear reference now names `zones-v1 839ea406fdbb52e2`. Nothing compares it.
- `docs/REBORN_ANALYSIS.md` and `docs/REBORN_GEAR.md` now pin the new revision.

## Effect

The reference feeds the Gear & Difficulty Analyzer. `GearDemand` takes the output demand from the health factor and the survival demand from the first boss's hit. `DropTiers` takes each page's drop tiers.

- **Pressure between maps on pages 2–4 changes a lot.** Under the old factors, Dragon Soul's output demand was 2.5 times Icecrown Citadel's; it is now equal. Blackwing Descent's is now about half of Dragon Soul's.
- **Saved references are flagged as updated.** For a reference on pages 2–4, `CheckReference` finds the recomputed demand differs and reports `updated`. Its result is recomputed rather than rejected.
- **Drop tiers are unchanged** on pages 1–4. Page 5 gains its tiers, and Torghast has none.
- **The tracker and the diagnostics** read only whether a key exists.

## Limitations

- **The output demand uses the health factor alone.** Rift bosses also scale with the final boss's base health:
  - Dragon Soul and Naxxramas now have equal output demand;
  - their rift bosses differ by 70000 / 58500 = 1.20.
  - This predates the refresh. The captures hold no regular enemy health that could show whether ordinary enemies scale the same way.
- **Page 5 and Torghast are unchecked.** No session has visited them. Their values are as published: Terrace of Endless Spring has health factor 70, and Siege of Orgrimmar's final boss has 2000 health.

## Validation

- `tests/test_reborn_analysis.lua`:
  - The map count is now 61.
  - New checks pin the observed rift-boss ratios for Dragon Soul, Icecrown Citadel, Grim Batol and Uldum against Blackwing Descent, within 1e-4, and Deepholm Normal's exact 588,432.
  - The test fails against `main`'s reference.
- Lua 5.4: every CI mocked suite and every replay fixture pass.
- Lua 5.1: `test_reborn_diagnostics`, `test_hud_layout`, `test_reborn_analysis`, `test_reborn_gear` and `test_reborn_compat` pass.
- `python3 scripts/validate_addon.py` passes. `bash scripts/package.sh` builds, and the ZIP validates.
- `scripts/verify_reborn_gear.py` was not run: `lupa` is not installed on this host.
- Reproduce with `python3 scripts/generate_reborn_maps.py <zones.json> SurvivorUI/RebornMapReference.lua`, using `zones.json` from content `839ea406fdbb52e2`.

## In-game checklist (pending)

- In the Gear & Difficulty Analyzer, with a saved reference from a page 2–4 map, the reference should show as updated rather than incompatible. The pressure for Dragon Soul against Blackwing Descent should come out at about twice the output demand.
