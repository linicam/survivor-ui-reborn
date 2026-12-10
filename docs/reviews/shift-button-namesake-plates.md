# Shift button, namesake plates, capped world marks and the GetConfig error

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `2b2e01a` (#24).

| Round | Commit | CI |
| --- | --- | --- |
| 1: Shift button, namesake plates, capped marks | `07a00d4` | [48448000015](https://github.com/linicam/survivor-ui-reborn/actions/runs/48448000015), success |
| 2: the `GetConfig` error's cause and fix | `a734d65` | [48449797859](https://github.com/linicam/survivor-ui-reborn/actions/runs/48449797859), success |
| 3: the Shift button's default place, bottom left | `3a6f1db` | [48454464793](https://github.com/linicam/survivor-ui-reborn/actions/runs/48454464793), success |
| 4: namesake plates shown, and sampled for research | `722b6dd` | [48455298737](https://github.com/linicam/survivor-ui-reborn/actions/runs/48455298737), success |
| 5: plates through cards and treasury, rift marks on the ring | `ee50b00` | [48456416115](https://github.com/linicam/survivor-ui-reborn/actions/runs/48456416115), success |
| 6: pinned plates, untranslated run sentences, the 10875-yard portal explained | `65426c1` | [48457736922](https://github.com/linicam/survivor-ui-reborn/actions/runs/48457736922), success |
| 7: namesake guardians by max health; the research samples read | the commit carrying this revision | its own run |

## Reported (shared test document and session 2026-12-10-005432-105, ICC, Mage, zhCN, addon `2b2e01a`, game 0.8.15)

1. A Lua error at login: `AzerothSurvivorsUI\Components\Misc\SurvivorsBossBar.lua:63: attempt to call field 'GetConfig' (a nil value)`.
2. The round Shift button (Divine Steed, an account talent) should be redrawn in Survivor UI's style, movable with Alt, switchable back to the game's, and kept apart from the action bar.
3. A lair guardian, Spire Frostwyrm (unit 1278, asleep at 330 s, awake 342 to 388 s), showed no plate; an elite of the same name did.
4. Marks (and, with bars, names) were drawn very high over that guardian and over bosses.

## 1. The `GetConfig` error: the game's interface standing aside for Survivor UI

Round 1 (`07a00d4`) suspected a damaged installation. Round 2 refutes that and fixes the cause.

Installation check on the game device (Codex, no game launch):
- `.azs\installed.json` is version 0.8.15, serial 1796781109.
- The five key files of `AzerothSurvivorsUI` match the official sizes and SHA-256.
- The folder has 415 files, as listed, none missing or extra. `Layouts.lua` line 35 defines `ns.GetConfig`.
- `Interface\AddOns` holds only the game's six folders and Survivor UI's two.

Cause (native source, 0.8.15):
- `AzerothSurvivorsUI/Core/Conflicts.lua` stands the interface aside when SurvivorUI is enabled and loadable. It hooks `IsAddOnLoaded("AzerothSurvivorsUI")` to return nil, turns its modules' functions into no-ops, and at `PLAYER_ENTERING_WORLD` sets every field of its namespace to nil, `GetConfig` included.
- The globals it lends the game are left in place: `AZS_BuildBossChargeBar`, `AZS_BuildBossStyleBar` and `AZS_NextBossProgress`.
- `AzerothSurvivors/Tracker.lua` `Refresh` calls `AZS_BuildBossChargeBar` without `pcall` while its `charge` is unset. The build fails at `ns.GetConfig("TargetFrame")` (`SurvivorsBossBar.lua:63`), `charge` stays unset, and every refresh errors again: the count of 45.
- `Vault.lua` and `Passage.lua` call `AZS_BuildBossStyleBar` in `pcall` and fall back to their own status bars.
- So every player with Survivor UI enabled gets the error, whatever the installation.

Fix (`SurvivorUI/SurvivorUI.lua`, before the standby check, so it also applies when SurvivorUI Classic is chosen): at load, if `AZS_BuildBossChargeBar` exists and `IsAddOnLoaded("AzerothSurvivorsUI")` is nil, set `AZS_BuildBossChargeBar` and `AZS_BuildBossStyleBar` to nil. AzerothSurvivorsUI loads before SurvivorUI by name, so its stand-aside hook is already in place. The native callers then draw their own bars, as without that interface. `AZS_NextBossProgress` uses only native globals and `AZS_L`, and stays.

Test: `tests/test_reborn_core_ui.lua` keeps the builders while the interface is loaded and removes them when it stands aside.

## 2. The Shift button (`SurvivorUI/DashButton.lua`, new)

Native contract (`AzerothSurvivors/Dash.lua`, 0.8.15): `AZSDashButton` is a 32 px round button shown on every `AZSDASH` line and hidden on `off=1`, `AZSEND` and `PLAYER_ENTERING_WORLD`. `AZS_DASH` holds `n`/`m` charges, `cd` seconds to the next charge at `GetTime()` `at`, `rc`, `lg`, `k` (`steed` or `dash`), `rd`. Its own hold (paused, choosing, a spell or jewel hand up) freezes the countdown and moves `AZS_DASH.at` on release. Shift is watched by a separate native frame, not by the button.

Implementation:
- A 36 px square button like the bar's slots: black 1 px edge, dark backing, icon cropped 0.08 to 0.92 (the steed's `Ability_Mount_RidingHorse`, else the native jump icon `Ability_Rogue_Sprint`; class dashes are off in 0.8.15). The time to the next charge darkens it from the top and is written as the bar's numbers are (tenths under 10 s, red for the last 2 s). The charges are small gold or dark bars under it (at most 4, as native `PIPS`), and the key text is the native button's own (`Shift`, `Shift / <binding>`, or empty on a gamepad). The edge turns gold while riding and orange for a legendary dash, as the native glow does.
- Visibility follows `AZSDashButton:IsShown()`. While on, the native button is set to alpha 0 and `EnableMouse(false)`; it keeps running, so visibility, the server lines and Shift are unchanged. Off restores alpha 1 and the mouse.
- Click calls `AZS_Dash()`. Hover calls the native `OnEnter` with this button as owner, so the tooltip is the game's own localized text.
- The hold is mirrored from the moment the `AZSRUN` or `AZSCARDS` line says so.
- Place: bottom left at (456, 48), near the native button's own (440, 48) and clear of the default chat (430 wide from x 8), until moved. Round 1 put it over the action row's right end, by the hero; the tester found that too central (round 3); Alt or move mode drags it (`Shift button`), with a sample of two charges while placing. Saved as `dashLeft`/`dashTop`.
- Modules, Run: `Shift button` (key `dashButton`, on by default) with a paired "The game's" tick. Chat confirmation and Options text in enUS and zhCN.

## 3. Namesake plates (`SurvivorPlates/SurvivorPlates.lua`)

Cause (source evidence; no plate data in the session): `Claim` went through the anchors in the game's list order, and each took the nearest unclaimed plate of its name within 24 px of its feet-to-overhead line. Two frost wyrms are large and close, so an elite listed first could take the guardian's plate, whose line passed within reach. The guardian's plate then showed the elite's kind and unit, and the guardian's own anchor found nothing, so World markers drew its mark at its overhead spot (item 4).

Fix:
- Every anchor/plate pair within reach is collected and served nearest first. Each anchor and plate is used once.
- On the target's plate, the game's `AZS_UnitKind("target")` overrides a claim that disagrees; that claim is dropped, so the plate stops answering for the other unit's id.

### Round 4: the round 1 fix did not hold

Reported on `a734d65`: two elite Spire Frostwyrms and the guardian of that name in ICC. At first none of the three had a plate. Later all three showed in the elite's green. The tester confirms plates are right whenever no names are shared. No session was uploaded for this.

Findings:
- The anchors' names match the plates'. Native `AzerothSurvivorsAPI/Anchors.lua` names a guardian by its `AZSLAIRS` row and an elite by `UnitName`, both localized. A name mismatch is ruled out.
- `AZS_UNITS` holds only the bosses up (native `Units.lua`). `RefreshLiveKinds` therefore learns no elite or guardian, and `Classify` gives a shared elite and guardian name "normal".
- `ReadAnchors` marked such a name "mixed", and an unclaimed plate of it fell back to that "normal". This plate is hidden by default, which explains the plates missing at first.
- In the screenshot the three plates stand in an evenly spaced column over the overlapping models. This is the layout of plates spread apart, not plates at their units' spots. So no geometric rule can tell which plate is whose, and the plates that showed got their kind from an elite's claim or a kept claim.

Changes:
- A name two kinds share now resolves to the lesser kind (elite under guardian under boss), so an unclaimed plate of it shows in that look instead of going out.
- `plate_namesakes` diagnostics: every 3 s, at most 60 a run, while two units of one name are projected. Each sample holds the plates of that name (center, stock health, alpha, claim), the units (kind, id, projected feet and overhead, yards, claimed or not), the game's list entries of that name, the target (GUID low 24 bits, kind, health) and `spreadnameplates`.
- This is evidence for a later choice among health matching, the target as calibration and any client hint. Not decided yet.

Tests: an unclaimed shared name gives the elite's kind. The sampling test checks one sample, then a 3-second gap, plus every field above.

### Round 5: plates through cards and treasury, rift marks on the ring

Reported on `a734d65` or earlier, all from the tester's play (no session uploaded):
- **An elite and a guardian of one name, together, had no plates until the guardian died.** This is the "mixed" fallback that round 4 (`722b6dd`) already fixed; that build was not installed yet.
- **Plates sometimes went out as level-up cards or the goblin treasury came.** The elites' kind comes only from their anchors. Suspected: the anchors stop listing them for a moment, and the plates fall back to the rank and file's kind. Change: each name's kind outlasts its anchors by 30 s (`NAMES_LAST`). `plate_snapshot` diagnostics at each card hand and treasury stage, and 2 s later, separate that from the client dropping its plates. At the treasury the native `Vault.lua` swaps the horde for goblins, so plates going out there can be expected.
- **The rift portal showed on the minimap but not on the ring.** The ring shows the 12 nearest marks (`GUIDE_MOST`), only bosses and friends down ahead of them. Icecrown Citadel had 39 chests in session 105, so the portal fell behind the chests. Rift marks now go ahead too.
- **Later the portal showed on the ring at 10887 yards.** Icecrown's map is 6270.8 by 4181.3 yards (`icc.toml` `map_bounds`, the same bounds the server's `mw`/`mh` come from), so no correct reckoning reaches that far. The marks agreed with the game's minimap, which reckons from the hero's map place. Ours reckoned from the first cache or lair with both places. The exact bad reference is not recorded; empty lairs (world 0, 0) are one candidate. Change: outdoors, where `GetPlayerMapPosition` gives a place, the marks are reckoned from the hero, as the game's minimap does. In an instance, from the cache or lair nearest the hero, skipping 0, 0. `rift_places` records each new set of marks and its reckoning.

Tests: names keep their kind for 30 s, then lose it. Snapshot moments, once per hand and per treasury stage, with the 2 s follow-up. The portal still on the ring behind 14 nearer chests (fails with the old priority). An empty lair skipped. Outdoors reckoned from the hero. Each set of marks recorded once.

### Round 6: pinned plates, run sentences, the 10875-yard portal

Reported with sessions 2026-12-10-020528-106 and -107 (addon `a734d65`, ICC) and two screenshots.

- **The portal at 10875 yards** (screenshot, on `a734d65`): the cause is now confirmed from native data.
  - `AZS_LAIRS` (native `Lairs.lua`) lists an empty lair with x, y, mx and my all 0. With no chest in `AZS_CHESTS`, the old `RiftPlaces` took it as the reference.
  - For the hero at (6326, 2287) and a portal near the hero's map place (0.503, 0.742), that places the portal at about (-3100, -3154): 10 880 yards off, as shown.
  - Round 5 (`ee50b00`) already reckons from the hero outdoors and skips 0, 0 lairs. No new change.
- **English raid warnings** ("Enemies cannot walk to where you are standing. Move back, or you will be pulled back!").
  - The server translates the run's sentences through `content/base/phrases/<lang>.toml`. The sim's English-German string pairs in the 0.8.15 exe were extracted (sim region, an English sentence followed directly by its German one) and checked against the 419 keys of `zh.toml`.
  - 20 gameplay and system sentences have no Chinese. They are added to `GAME_CUES` with translations.
  - One (`has the bomb! Run to a glowing pillar.`) follows a hero's name. `NAMED_CUES` keeps the name and appends the translation, as `zh.toml` does for `fixes its gaze on you!`.
  - The extraction is heuristic. A sentence it missed stays English until seen.
- **Large plates over the top of the screen** (Festergut; the tester chose option B, pin to the top edge).
  - The plate's look is now built by `BuildOverlay`, shared by client plates and pins.
  - Every frame (the anchor API's frame handler), each boss, final boss, rift boss or guardian anchor qualifies when no plate of its name shows, its kind is switched on, its feet are on the screen, and its overhead spot is off the screen or over its top.
  - Such an anchor gets a pin 70 UI units under the top edge over it, at most 4, side by side when close.
  - Health comes from `AZS_UNITS` (bosses) or `AZS_LAIRS` `hp`/`hpm` (guardians).
  - Pins take no mouse. Click the boss bars to target.
- Session 107 (`a734d65`) carries no `plate_namesakes`, `plate_snapshot` or `rift_places` events: those came with `722b6dd` and `ee50b00`.

Tests:
- `tests/test_plate_pins.lua` (new), which loads the whole plates module on the frame stand-in: a boss pinned at the top over it with the game's 75%; a guardian fitting under the top not pinned, then pinned at its lair's 50% once its overhead spot leaves the screen; an elite never; two close ones side by side; a kind switched off not pinned; none once the enemies go.
- `tests/test_reborn_compat.lua`: a pull-back warning in Chinese; a named bomb warning keeps the name; the bare sentence is left alone.

### Round 7: the research samples read

Sessions 2026-12-10-041617-108 (with `-s02`) and -043024-109 (with `-s02`), addon `65426c1`, Icecrown: 109 `plate_namesakes`, 465 `plate_snapshot`, 14 `rift_places`. A screenshot showed the boss bars' guardian 疫生憎恶 at 47.8k (25%) and the three plates of its name all green.

**Namesakes.**
- Samples cover 疫生憎恶 with two elites (55), with two elites and its guardian (44), with one elite and its guardian (7), and two 堕落的瓦格里 guardians (3).
- The spots do not tell them apart. A plate stands about straight above its unit's projected feet, not on the feet-to-overhead line: at 106.5 s the plates stood 57 and 86 WorldFrame units off the lines of their likely units, and two of the same name stood over each other.
- The plates' max health does tell them apart. The plates carry real health (`high` 66616, 126571, 306204...), and every sample with a guardian holds two max-health values:
  - 79107 (six plates) and 191377 in run 108;
  - 106586 (64) and 189692 (32) in run 109, with 126571 against 306204 in another of its runs.
- The screenshot's guardian at 47.8k for 25% has an `hpm` near 191k, which is its plate's 191377. One of the "elite" bars, 38.2k at 20%, was that plate: the boss bars list elites from Survivor Plates' kinds.

**Change.**
- `RefreshGuardians` builds the guardians by name from `AZS_LAIRS`, whose rows have been read but unused, giving each guardian's id and `hpm` (plus any guardian in `AZS_UNITS`). `AZS_UNITS` holds only bosses, so the old guardian list was always empty.
- `EnemyKind` checks a guardian's name first. A plate whose real max health equals a live guardian's `hpm` (within 1) is that guardian's, and wears its unit id for marks and the boss bars. A guardian's claim or kept kind on a plate of other real health is dropped, so it reads as its name's elite.
- A plate of 100 (no real health) keeps the old rules.

**Plates at cards and the treasury.**
- In all 465 snapshots, the plates drawn of elite, guardian, boss and rift kinds follow the anchors listed. When they drop between a card hand and 2 s later, the anchors drop with them and so do the rank and file's plates (for example 27 to 16 plates at 487.8 s): the enemies were gone, killed or removed by the game.
- At 709.5 s two elite plates stayed drawn with no anchor listed, from the 30 s name memory.
- At the treasury (`vault:enter`, `vault:open`) the plates left are the rank and file's, the horde swapped for goblins.
- No change.

**Rift marks.**
- All 14 reckonings are from the hero's map place, with 6270.8 by 4181.3 map yards.
- Each mark lies 1 to 116 yards from the hero: an open portal stepped on reads 1, a sealed portal before it 69 to 116.

Tests: in `tests/test_reborn_core_ui.lua`, a plate at the lair's 191377 is the guardian's whatever an elite's spot claimed, and wears unit 1752. A plate at 79107 with a guardian's claim and kept kind reads elite. A plate of 100 keeps the claim.

## 4. Capped world marks (`SurvivorUI/WorldMarks.lua`)

A unit mark asked for the `overhead` attachment plus 0.4 yards. For a large model that spot stands far over the body. Each `overhead` spot now also asks for `position` plus 5 yards (`OVERHEAD_MOST`), and the mark takes whichever is lower on the screen. A man's overhead spot (about 2 yards) stays as before.

## Tests

- `tests/test_reborn_core_ui.lua`: namesake claim (the guardian's plate 15 px from the elite's line, 5 px from its own, the elite listed first) and two namesakes each taking their own; the target's kind overriding a disagreeing claim, and a matching claim standing. Fails on `2b2e01a`.
- `tests/test_range_ring.lua`: a 30-yard model's mark at 5 yards over its feet, a 2-yard one's at its overhead spot. Fails on `2b2e01a` (604 vs 350).
- `tests/test_dash_button.lua` (new): native hidden and deaf, time text, icon, charges, key, hold during cards and pause, red last 2 s, no time at full charges, click, native tooltip, follows native visibility, off restores the native button, on again hides it.
- `tests/hud_scene.lua`: a native `AZSDashButton` and `AZS_DASH` stand-in, so every HUD scene draws the button.
- Full suite under Lua 5.1 and 5.4, all replay fixtures, `validate_addon.py`, `package.sh`, and `validate_addon.py --zip`: pass.

## Renders (host renderer, synthetic state, not in-game)

Production HUD scene "campaign", steed with one charge of two, Noto fonts on the frame stand-in. Icons are drawn as initials (`RH`). The darkening share is not visible on the stand-in's flat icon.

| enUS normal | enUS +2 | zhCN normal | zhCN +2 |
| --- | --- | --- | --- |
| ![](assets/shift-button/shift-button-enUS-normal.png) | ![](assets/shift-button/shift-button-enUS-large.png) | ![](assets/shift-button/shift-button-zhCN-normal.png) | ![](assets/shift-button/shift-button-zhCN-large.png) |

Whole HUD: [hud-zhCN-normal-campaign.png](assets/shift-button/hud-zhCN-normal-campaign.png).

## In-game checks pending

- Shift button: shows with the steed's icon, charges and countdown. Hover shows the game's tooltip, a click rides, and Shift still rides. Alt drags it. Off in Modules brings the round button back.
- Festergut or another large boss, camera close: its plate pinned at the top edge over it while it stands on the screen, with its health. No pin while its own plate shows.
- The pull-back and other run warnings in Chinese.
- A guardian with elites of its name (疫生憎恶, 尖塔冰霜巨龙): the guardian's plate blue, the elites' green, the boss bars' guardian at the same percent as its plate.
- A boss or guardian out of plate reach: its mark low over the body, not high over the model.
- No `GetConfig` error at login or during a run. Where the game's own run tracker or goblin treasury bar shows, it is the game's plain bar, not the purple boss-style one.

## Limits

- The hold mirrors the native rules. If the game adds a hold reason, the number may run during it, until the next `AZSDASH` line.
- The 5-yard cap is a choice, not the client's plate height. The client's rule for a large model's plate height is unknown.
