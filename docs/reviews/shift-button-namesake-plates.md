# Shift button, namesake plates and capped world marks

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `2b2e01a` (#24). The commit that carries this report is the implementation; its CI run builds the installable artifact.

## Reported (shared test document and session 2026-12-10-005432-105, ICC, Mage, zhCN, addon `2b2e01a`, game 0.8.15)

1. A Lua error at login: `AzerothSurvivorsUI\Components\Misc\SurvivorsBossBar.lua:63: attempt to call field 'GetConfig' (a nil value)`.
2. The round Shift button (Divine Steed, an account talent) should be redrawn in Survivor UI's style, movable with Alt, switchable back to the game's, and kept apart from the action bar.
3. A lair guardian, Spire Frostwyrm (unit 1278, asleep at 330 s, awake 342 to 388 s), showed no plate; an elite of the same name did.
4. Marks (and, with bars, names) were drawn very high over that guardian and over bosses.

## 1. The `GetConfig` error: not Survivor UI

- `SurvivorsBossBar.lua` line 63 is `BuildBar`'s `ns.GetConfig("TargetFrame")`, called from the native boss bar's `OnEnable` at login. `ns.GetConfig` is defined in `Layouts/Layouts.lua` line 35, which the native `.toc` loads (`Layouts\Layouts.xml`) before `Components\Components.xml`.
- The 0.8.15 manifest (serial 1796781109, the same as the tester's installation record) lists both files; the official copies define the function as expected.
- Survivor UI never references `AzerothSurvivorsUI`, its namespace, `GetConfig` or the boss bar globals (`AZS_BuildBossStyleBar`, `AZS_BuildBossChargeBar`).
- Inference: the tester's installed `AzerothSurvivorsUI` differs from the manifest (a partial update or a leftover file). Next step is an installation file check on the game device (no game launch). Reference SHA-256 of the official files (content hashes, not the manifest's object ids):

| File | Size | SHA-256 |
| --- | --- | --- |
| `AzerothSurvivorsUI.toc` | 1199 | `bc95b495a01940a73035387a74738fb197f86ac2e27e6663adb72287ecc49c1c` |
| `Layouts/Layouts.xml` | 1149 | `210f3f032f56a883ca50163d94137328ef281038d37f065e909fd900e1793431` |
| `Layouts/Layouts.lua` | 1354 | `bbdca3a63dc6c765e8636b5f8bf7c41cc23ed9395721d8f249a4e2d42fc78101` |
| `Components/Misc/SurvivorsBossBar.lua` | 12580 | `fd25dbaeb6cd4032f5a8b38521f6126ea0672784850d10a7ffb3794f237d857d` |
| `Core/Core.lua` | 6397 | `f2a2f22430e95f0d41552cfd2331fef7874e70858baa4a477bd0791061b226b0` |

The folder holds 415 files in the manifest.

## 2. The Shift button (`SurvivorUI/DashButton.lua`, new)

Native contract (`AzerothSurvivors/Dash.lua`, 0.8.15): `AZSDashButton` is a 32 px round button shown on every `AZSDASH` line and hidden on `off=1`, `AZSEND` and `PLAYER_ENTERING_WORLD`. `AZS_DASH` holds `n`/`m` charges, `cd` seconds to the next charge at `GetTime()` `at`, `rc`, `lg`, `k` (`steed` or `dash`), `rd`. Its own hold (paused, choosing, a spell or jewel hand up) freezes the countdown and moves `AZS_DASH.at` on release. Shift is watched by a separate native frame, not by the button.

Implementation:
- A 36 px square button like the bar's slots: black 1 px edge, dark backing, icon cropped 0.08 to 0.92 (the steed's `Ability_Mount_RidingHorse`, else the native jump icon `Ability_Rogue_Sprint`; class dashes are off in 0.8.15). The time to the next charge darkens it from the top and is written as the bar's numbers are (tenths under 10 s, red for the last 2 s). The charges are small gold or dark bars under it (at most 4, as native `PIPS`), and the key text is the native button's own (`Shift`, `Shift / <binding>`, or empty on a gamepad). The edge turns gold while riding and orange for a legendary dash, as the native glow does.
- Visibility follows `AZSDashButton:IsShown()`. While on, the native button is set to alpha 0 and `EnableMouse(false)`; it keeps running, so visibility, the server lines and Shift are unchanged. Off restores alpha 1 and the mouse.
- Click calls `AZS_Dash()`. Hover calls the native `OnEnter` with this button as owner, so the tooltip is the game's own localized text.
- The hold is mirrored from the moment the `AZSRUN` or `AZSCARDS` line says so.
- Place: right end of the action row, 28 px over it, until moved; Alt or move mode drags it (`Shift button`), with a sample of two charges while placing. Saved as `dashLeft`/`dashTop`.
- Modules, Run: `Shift button` (key `dashButton`, on by default) with a paired "The game's" tick. Chat confirmation and Options text in enUS and zhCN.

## 3. Namesake plates (`SurvivorPlates/SurvivorPlates.lua`)

Cause (source evidence; no plate data in the session): `Claim` went through the anchors in the game's list order, and each took the nearest unclaimed plate of its name within 24 px of its feet-to-overhead line. Two frost wyrms are large and close, so an elite listed first could take the guardian's plate, whose line passed within reach. The guardian's plate then showed the elite's kind and unit, and the guardian's own anchor found nothing, so World markers drew its mark at its overhead spot (item 4).

Fix:
- Every anchor/plate pair within reach is collected and served nearest first. Each anchor and plate is used once.
- On the target's plate, the game's `AZS_UnitKind("target")` overrides a claim that disagrees; that claim is dropped, so the plate stops answering for the other unit's id.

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
- Spire Frostwyrm in ICC (guardian and elite): each plate in its own color, the guardian's blue.
- A boss or guardian out of plate reach: its mark low over the body, not high over the model.
- The `GetConfig` error: pending the installation file check.

## Limits

- The hold mirrors the native rules. If the game adds a hold reason, the number may run during it, until the next `AZSDASH` line.
- The 5-yard cap is a choice, not the client's plate height. The client's rule for a large model's plate height is unknown.
