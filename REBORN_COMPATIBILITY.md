# SurvivorUI for AZ Reborn — Compatibility Notes

Survivor UI Reborn is forked from
[morderous/survivor-ui](https://github.com/morderous/survivor-ui)
(v3.0.68, GPL-3.0, author morderous) and developed as a project of its own
for [AZ Reborn](https://azreborn.com/); see
[Relationship to the original](#relationship-to-the-original) below.

Primary reference: the official AZ Reborn Addon API,
<https://azreborn.com/guides/addon-api>, read in full on 2026-11-25.
Where this document says "verified", it means stated on that page (or on
<https://azreborn.com/guides/data-api>). Where it says "not documented",
it means no occurrence was found on that page — not proof the game lacks
it, only that no supported API exposes it. In-game verification is still
required for several items; see the [testing checklist](#in-game-testing-checklist).

## What changed, in one paragraph

The legacy Gear Analyzer and Equipment Simulator are suspended following the
Reborn 0.8.0 random-loot overhaul. The addon no longer ships the legacy
planner; `/sui gear` reports the suspension.

### Reborn 0.8.6 to 0.8.8 native contract changes

Reborn 0.8.8 is release serial 1796315237. It was compared with 0.8.5 (serial 1796045131) by full content hash: 64 changed Lua, TOC or XML files, one new script and both executables. No `AzerothSurvivorsAPI` or `!AzerothSurvivorsCompat` file changed. The `Data` packs were not compared. [Private 0.8.8 evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/39cc233cf40c7b98515ef189ec438b445170f146/research/PR-011-088) · [PR #11 review](docs/reviews/PR-011.md)

| Native change | SurvivorUI consequence |
| --- | --- |
| `Cards.lua`: an `AZSCARDS` hand is shown on the next frame; each offered card's `Fit` waits for its fade-in; `FadeCardText` hides every `b.texts` region at text alpha 0 and shows them all as the card fades in; a late spell description is written only when it differs; Banish leaves `b.texts`. Geometry and `Fit` are unchanged. | The Classic skin keeps its frame in `b.texts` for the fade, so the fade-in also showed it after Classic cards were switched off. The skin now hides itself whenever its layout is off. The card stand-in follows the 0.8.8 fill and fade (`tests/support/native_cards.lua`) and matches the 0.8.8 geometry. |
| `Spoils.lua`: `AZSEND` can carry `bosswipe=1` and `restartboss`. A campaign finale's wipe shows the death screen with Restart Boss, and the same run continues with the build intact. | Run History records the wipe as a provisional death and replaces it with the run's later end; a run left after a wipe stays a death (`tests/test_run_history.lua`). |
| Combat amounts print exactly with digit grouping, and feeds keep raw strings (`rawHp`, `rawAmount`, `rawDealt`, …) beside the numbers for values past double precision. Endless totals can pass a trillion. | SurvivorUI reads the numeric fields, which keep their meaning. Its shared abbreviation adds Qa and Qi above T. |
| `Banner.lua` adds an objective cue at the top centre, 108 px down. `PetRecall.lua` adds a button left of the Dash button. `Dash.lua` replaces the named `AZSDashCooldown` frame. | SurvivorUI references none of these. Overlap with moved HUD frames needs an in-game look. |
| Content: campaign item level by difficulty, one Normal health curve for every expansion, steeper Heroic II–V, 6-piece set bonuses, bags of 500 and a bank of 1,000, rolling talent and set bleeds, and Paragon caps. | Documentation, and the Guide's DoT page. See the [loot note](docs/research/reborn-loot-and-luck.md#reborn-086-to-088) and the [damage model](docs/research/damage-model.md#all-talent-and-set-bleeds-roll-086-to-088). |

### Reborn 0.8.4 native contract changes

Reborn 0.8.4 is release serial 1795979932 (2026-11-29 19:18:52 UTC). The update host still serves every 0.8.3 object by its full hash, so all 56 changed Interface files and both executables were compared with their 0.8.3 versions; none was unavailable. Code was compared with comment lines ignored. The 37 changed `Data` packs were not compared. [Private 0.8.4 evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/6664cf63451996ffadb19c16cc6b262a541e4925/research/PR-011-084) · [PR #11 review](docs/reviews/PR-011.md)

| Native change | SurvivorUI consequence |
| --- | --- |
| All seven `AzerothSurvivorsAPI` files, `!AzerothSurvivorsCompat` and `AzerothSurvivorsUI/Core/Conflicts.lua` change comments only. | None. Packet parsing, the combat text feed, HUD switches, anchors and the meter API are code-identical to 0.8.3. |
| `Cards.lua`, `Run.lua`, `Lairs.lua`, `Meter.lua`, `Revive.lua` and `Spoils.lua` change comments only. | Card size, controls, run and Endless timers are unchanged. |
| Not a native change: in Sessions 038 and 039 combat text went empty and its lines read "for 0" exactly while `/sui perf` ran. The monitor's script wrapper passed nine arguments, and the combat log's amount is the twelfth: the native combat text feed and `Shims.lua` lines saw a missing amount. Session 039: 21,248 feed hits and amounts at argument 12 before the monitor started, then no new hit and 567 lines a minute without an amount. | The wrapper forwards every argument on Reborn's Lua 5.1 (`tests/test_perf.lua`). Combat text still drops zero amounts, and recordings count them (`zero_hit`). |
| Observed at runtime in Session 038: `AZS_RUN.hunt` is absent in Endless, while `gk` keeps counting. `gk` equalled the Hunt count at all 19 Campaign observations in the retained sessions. | The Campaign Hunt stays as its final value; the Endless kill line adds the minibosses slain since Endless began. |
| `Spells.lua` and `Inspect.lua` show a friend's spell tooltip in the inspect window from the new `AZSPEERTIP` line. `Bag.lua` counts used places from the server's `n=`. `Chests.lua`, `LootBags.lua`, `ProvingBuild.lua` and `Generated/Content.lua` change presentation and cosmetics. | None. SurvivorUI reads none of these. `AZS_GEN.cardLines`, `rarityColor`, races and the account tree are unchanged. |
| Content: an equipment cooldown cap of 40, halved shoulder and off-hand implicit cooldown, doubled cooldown affixes, set chances × 1.5 on four sources, an amulet empowering threshold, rolling set damage over time on three set bonuses and Pyroblast 315. | Documentation only. See the [0.8.4 sections](docs/research/combat-scheduling.md#reborn-084-cooldown-changes) of the research notes. |
| The launcher's install record (`.azs\installed.json`) keeps its `version` and `serial` fields. | The upload helper's installation evidence is unchanged. |

### Reborn 0.8.3 native contract changes

Reborn 0.8.3 is release serial 1795892367. The 0.8.3 release manifest marks 175 files of the three native interface addons as changed, each with the hash of its earlier version. The update host still serves 72 of those earlier versions, and the table below compares them. Every change found matches the 0.8.3 changelog. The other 103 files, including every `AzerothSurvivorsAPI` file, could not be compared. The documented addon API is the reference for them. [Private release evidence](https://github.com/linicam/survivor-ui-reborn-diagnostics/tree/cebdeab1c4363456370bcfe1ff6e0acf37ac1838/research/PR-011-083) · [PR #11 review](docs/reviews/PR-011.md)

| Native change | SurvivorUI consequence |
| --- | --- |
| `Run.lua` counts the Endless boss down to `AZS_RUN.nbat` on the run clock. Whole-second `nb` stepped back up between lines. | Tracker, Dial and the Reborn next-boss reader use `nbat - AZS_GetRunTime()` when `nbat` is present and `nb` otherwise. `nb` is the `AzerothSurvivorsAPI` copy of the server's `nbin`. SurvivorUI never extrapolated `nb`, so nothing is corrected twice. `tests/test_reborn_tracker.lua` drives the production Tracker and Dial through lines, pauses, a boss arrival, Campaign to Endless and the `nb` fallback. |
| `Cards.lua`: cards are 238×328 (were 248×342), the crystal glow is 100×104 (was 104×108), and rarity edges are more opaque. The rarity palette is unchanged. | The Classic card skin sizes itself from the native button at runtime. Regressions now use the 0.8.3 size. |
| `Units.lua` appends `ilvl`, `kind`, `implicit`, `affixes`, `setTier`, `setCount`, `setTwo` and `setFour` to `AZSARMOR` rows. `AZSLOOT` carries item details, and `AZSENDITEM` adds each end-screen drop's tooltip. | Equipment observations copy every scalar row field. No addon feature reads the new fields. |
| `RunStats.lua` reads `AZS_RUNSTATS` instead of `AZS_STATS`, without `%d` truncation. | The damage forecast already reads `AZS_RUNSTATS` as numbers. Whether the server now sends fractional values is unverified. |
| `Tracker.lua` frames the Torghast and Random Dungeon keys like auras. `LootBags.lua` rims ground sacks in their rarity color when `AZS_RUN.sackglow` is 1. `Inspect.lua` and `Spoils.lua` show item level, affixes, set counts and class eligibility. `Spells.lua` describes racial buffs. | Presentation only. SurvivorUI does not replace these native parts. |
| The hero menu's Run History and zone list show each class's highest cleared difficulty. | No 0.8.3 in-world interface file implements them, and the documented addon API has no field for them. SurvivorUI cannot read them. |

Diagnostic sessions now carry the server handshake build (`AZSHELLO`). The upload helper separately reads `<game root>\.azs\installed.json` as the installation at upload time. It attributes that serial to a session only when the manifest has not changed since the session began. See [Diagnostics](DIAGNOSTICS.md).

The Reborn Luck odds use the 0.8.3 card weights. The [0.8.3 loot and Luck research](docs/research/reborn-loot-and-luck.md) covers drop sources, set chances, Campaign Hunt rewards, Torghast floors, class bags and salvage.

### Current jewelry and history contract

Reborn's worn panel and history use scoped native `AZSGEAR` observations.
The event populates `AZS_GEAR`, whose localized text carries each item's
current effects. A known empty list is distinct from a missing observation.
The Meter loadout remains available to the raw diagnostic. Its ranks are not
enhancement counts and do not populate live jewelry. The original client uses
its inventory slots as before.

History associates the end snapshot with the stable run ID and its Campaign or
Endless phase at the native `AZSEND` event. It accepts a final reward list only
with a matching end. An `AZSENDLOOT` line without an accompanying end cannot
identify its recipient. Generated equipment capabilities do not enable old
Reborn card projections, advice or static map references. Native card changes,
caps and measured trends remain available. See the [PR #9 review](docs/reviews/PR-009.md).

### Build progression in Reborn 0.8.0

Open **Skill picks** in Build, **Skill upgrades** in Run History, or use
`/sui upgrades`. The viewer opens grouped by skill. **Order by time**
shows the latest confirmed skill choices first. The Modules switch
controls the viewer. The Build hover and worn jewelry rows still use
the same observations when the viewer is disabled.

The shared store starts on the native run-state event and uses the
existing `AZSCARDS` and `AZSCMD` observation path. A pick records intent.
A matching learned rank or a matching change to native jewelry confirms it.
The card gain, offered totals and verified applied totals remain distinct.
The tooltip's current damage and cooldown come from native descriptions
and cooldown fields. Native effective values can also reflect changes in
character stats and buffs.

The store keeps up to 512 confirmed choices in memory and freezes a copy
with each kept run phase. Campaign victory and Endless get separate
snapshots, and Endless carries the live Campaign build forward. A late
start or mid-run reload shows partial history. Existing runs remain
readable and show progression as unavailable. Jewelry counts follow
unique native slot-plus-bonus observations. A new piece starts at zero
after acquisition is confirmed. A missing baseline or ambiguous identity
can make the count unavailable. This path sends no extra game requests
and runs with diagnostics disabled.

### Earlier compatibility work

One new file, `SurvivorUI/RebornCompat.lua`, holds everything Reborn-
specific: boss-mode detection, the `AZS_ABILITIES` snapshot merge, the
meter-loadout jewelry reader, rank history, run-id resets, curse
reporting, and diagnostics. `Tracker.lua` and `Dial.lua` prefer live
Rift/time boss data over a schedule `at`; `BuildList.lua` shows passives
and racials from the snapshot instead of assuming `AZS_SPELLS` is
"6 actives + racial last"; the Jewelry panel reads the loadout first and
falls back to inventory slots. Everything else — UI layout, settings,
localization, SurvivorPlates — is untouched.

## Differences between the original game and Reborn

| Area | Original game (what the code assumed) | AZ Reborn (verified) |
|---|---|---|
| Interface | `## Interface: 11200`, WoW 1.12.1 client | `## Interface: 11200` addons load as current on the 3.3.5a rebuild, via the `AzerothSurvivorsAPI` compat layer. Keep `11200`. |
| Install path | `benilla-config\AddOns` | `Interface\AddOns` (players install SurvivorUI themselves; Reborn does not ship it). |
| Boss spawning | `AZS_SCHEDULE` is a complete fixed list of `{at, name, final, state}`; `AZS_RUN.nb` is only read in Endless mode | `AZS_RUN.nbs` (`known`/`unknown`/`up`/`none`), `nbm` (`rift`/`time`), `nb` (countdown, or the latest minute in rift mode, else −1), `nbc` (boss number), `nbn` (name, empty in Endless), `rift` (0–100). In Endless `nbm` is `time`, `nbn` is empty, `left` is −1. A missing field is missing, never 0; never derive a rift percent from the clock or from `nb`. |
| Abilities | `AZS_SPELLS` is the full learned list: 6 slotted actives + racial last, every row's icon/tooltip from the action-bar button at the same index | `AZS_SPELLS` keeps its action-bar layout only. The full list — including passives and selected racials — is the *requested* snapshot `AZS_ABILITIES` (`{key, spell, rank, passive, kind, cd, cdmax, name, icon, text}`, `kind` = `class`/`racial`, `spell` = 0 when none). It starts empty, clears on `AZSZONE`/reload, and no request is sent automatically. |
| Jewelry | Run jewelry occupies real WoW inventory slots 2/11/12/13/14 with real item links, Roman-numeral ranks, and tooltip lines to scrape | The 0.8.0 native `AZSGEAR` feed provides per-item effects through `AZS_GEAR`. Static `jewelry.json` supplies identity and art. `AZS_STATS` `g*` fields describe aggregate jewelry contributions. |
| Run identity | Run resets detected by the run clock rewinding > 3 s (or a chat line) | `AZS_ZONE.run` is the run id (`azs:r<hex>`), stable across reload and host handover, new for each run. |
| Tables | Read once, keep a reference | The game replaces each `AZS_*` table on every line: re-read the global each time; each table has a `<TABLE>_UPDATED` stamp. After `/reload` tables start empty and are re-sent by `sync` on `PLAYER_ENTERING_WORLD`. |

## Root causes of the original issues

### Boss progression
Not a hardcoded table in the addon — a hardcoded *model*. Every boss
line, pip, and countdown assumed a schedule entry carries an absolute
spawn second `at` and a state in `{due, up, dead}`, and `game.nb` was
only read in Endless mode. A Rift-triggered boss has no meaningful `at`,
so it rendered as `0:00` or as no line at all, and nothing in the code
ever read `rift` / `nbm` / `nbs`. Boss *health* was the healthy part: it
is a live lookup in `AZS_UNITS` by name, and it is preserved unchanged.

### In-run jewelry

For the 0.8.0 random-equipment client, native `AZSGEAR` messages supply
`AZS_GEAR` as the current run's per-item snapshot. The Build List and new Run
History records preserve each row and its localized effect. An explicit empty
snapshot is authoritative. A missing or partial snapshot is shown as such.
Native item identifiers use slot plus bonus, which is also the tuple used by
the native Meter loadout. Meter source ranks can encode effect amounts.
Enhancement counts come from observed and confirmed growth choices.
The following notes describe the earlier Meter-based implementation.
Zero AZS integration. Both jewelry surfaces read WoW inventory slots
via `GetInventoryItemLink` + `GameTooltip:SetInventoryItem` scraping,
keyed by link text and Roman-numeral rank suffixes. If Reborn jewelry
is virtual (server loadout only, no inventory item), both panels
silently show "empty" — nil link is a normal "slot empty" state. The
one game source that lists run jewelry, `AZS_GetMeterLoadout().runJewelry`,
was only ever read for *other* heroes' meter tooltips, never for the
local player. `JewelryData.lua` values are original-game values
(edition `c.1017.m`) and are not used for live Reborn jewelry.

### Missing abilities (e.g. Demonic Empowerment)
The build list assumed `AZS_SPELLS` is exactly 6 slotted actives plus
the racial last, and every row's icon/tooltip came from the action-bar
button at the same index. A passive in the list displaces an active,
masquerades as the racial, or is dropped; a button-less ability renders
blank anyway. Demonic Empowerment existed in code only as a *buff*
(`LASTING` in `BuildList.lua`), never as a build row. The fix is
general — use `AZS_ABILITIES` — not a hardcoded entry for that spell.
Third-party original-game sources disagree on its numbers, so nothing
about it is hardcoded.

## APIs and events used

| API / event | Used for | Notes |
|---|---|---|
| `AZS_RUN.nbs / nbm / nb / nbc / nbn / rift` | Next-boss mode, Rift %, countdown | Missing ≠ 0. See `SurvivorUI_RebornNextBoss()` |
| `AZS_SCHEDULE` | Schedule rows (fallback) | Schedule still shown when it has real `at` values. `AZS_GetUpcomingBosses()` and `AZS_GetBosses()` are not read |
| `AZS_UNITS` | Boss health (unchanged) | By name, as before. Reborn lists only bosses here (the bundled `AzerothSurvivorsAPI` says so); no guardian or elite rows |
| `AZS_UnitKind()`, `AZS_GetWorldAnchors()` kinds | Plates, ring markers, minimap pins, auto marks | From 0.8.15 a rift boss is its own kind: `rift` (as `AZS_UNITS` has it) and the anchor kind `riftBoss`, where both were `boss` before; `AZS_GetBosses()` lists it with `rift = true`. Survivor UI shows it as a boss; Survivor Plates gives it a boss's plate on a switch of its own (`rifts`, on by default) |
| `AZS_GetWorldAnchors()` kind `boss`, unlisted | Plates, pinned plates, ring markers, minimap pins (none) | The anchors call any client creature of rank 3 and up a `boss`, listed in `AZS_UNITS` or not (`AzerothSurvivorsAPI/Anchors.lua`, 0.8.17). With Blackwing Descent's Nefarian came one named as the zone's Maloriak, out of `AZS_UNITS`, that could not be struck and went (2026-12-12). `SurvivorUI_UnlistedBoss(entry)` tells such an anchor and records its first sight in a run (`unlisted_boss`); Survivor UI skips it, Survivor Plates treats it as the rank and file |
| `AZS_API.GuardianUnits()` (from `AZS_LAIRS` `hp`, `hpm`) | Boss bars: lair guardians | Whole-map health and awake state; read at use time, deduplicated by id against `AZS_UNITS` |
| `SurvivorPlates_Elites()` (nameplate health bars, world anchors) | Boss bars: elites | The game sends no elite health; only elites with a client nameplate (about 20 yards) are listed, by plate order. Needs Survivor Plates' own presentation; while boss bar elites are on it keeps the client's enemy plates up |
| Client nameplates, `AZS_UNITS` boss health | Survivor Plates: claims, kinds, boss health | Reborn's client is a 3.3.5a port: its plates are anonymous `WorldFrame` children, and its 0.8.15 exe has no `NAME_PLATE_UNIT_ADDED` or `C_NamePlate`, so nothing names a plate's unit. A plate is claimed by the projected line from its unit's feet to its overhead point (`AZS_ProjectWorldAnchors`, `position` and `overhead`). A plate's own health can differ from the game's: Deathwing's stood at 72% with the boss list at 36% (2026-12-09), so a boss's plate shows `AZS_UNITS`' health |
| Client chat and micro buttons (3.3.5a names) | Chat: buttons hidden, typing box styled; micro buttons faded | Reborn's client is a 3.3.5a port, not the original game's 1.12: the scroll buttons stand in `ChatFrameNButtonFrame` (not `ChatFrameNUpButton` and so on), `FriendsMicroButton` stands by the chat, the typing box is `ChatFrame1EditBox` (not `ChatFrameEditBox`) with `Focus` art pieces, and the micro bar adds `AchievementMicroButton`, `PVPMicroButton` and `LFDMicroButton`. Confirmed in game 2026-12-12: a `/run` hiding exactly these names hid every stray icon. Survivor UI takes both names, and finds the micro buttons on their bar by name |
| `AZS_RIFT.st`, `got`, `need` | Run tracker: the rift line | `st` runs `wait` (no crystals out), `seek` (finding them; at `got == need` the portal is still to come), `sealed` (the portal stands; seen at 1/4 and 3/4 too, so it may come before the crystals), `open` (summoning), `boss`, `done`; `off` with no rift (recordings to 2026-12-10). When the portal comes is the server's draw and is not sent: the mode's `portal_share` (25% to 55% of the run, not before 120 s) did not match the recordings, which show `seek` at 4/4 with four of five bosses past. The tracker shows the count, then the step left, never a time |
| `AZS_RIFT.m` (`kind:mx:my`) | Range ring and minimap: the rift's portal, treasury, crystals | Shares of the zone's map (WorldMapArea bounds), which can lie outside 0 to 1: the Black Temple's sealed portal came as `p:-0.06739:-0.23075` (2026-12-09). The game's minimap places them from the hero's map position, which an instance does not give, so it shows none there. Survivor UI turns them into world points from a cache or lair the game gives both ways and the map's yards (`AZS_ZONE.mw`/`mh`), and adds minimap pins where the hero has no map position |
| `AZS_BuildBossChargeBar`, `AZS_BuildBossStyleBar` (AzerothSurvivorsUI) | None: removed | AzerothSurvivorsUI's `Core/Conflicts.lua` (0.8.15) stands aside while SurvivorUI is enabled: `IsAddOnLoaded("AzerothSurvivorsUI")` returns nil and its namespace is emptied at `PLAYER_ENTERING_WORLD`, but these two globals stay, and the native tracker (`Tracker.lua` `Refresh`, unprotected), treasury and passage (`Vault.lua`, `Passage.lua`, in `pcall`) call them. `SurvivorUI.lua` sets both to nil at load when the interface stands aside, before the standby check; the native callers then build their own bars |
| `AZS_DASH`, `AZSDashButton`, `AZS_Dash()` | The Shift button | Native `Dash.lua` (0.8.15): `AZS_DASH` holds the server's last `AZSDASH` line (`n`/`m` charges, `cd` seconds to the next at `GetTime()` `at`, `rc`, `lg`, `k` steed or dash, `rd`, `off`); the game moves `at` on when its hold ends (paused, choosing, cards up). Survivor UI's button follows the native button's visibility, makes the native one clear and mouse-disabled while it stands in, calls `AZS_Dash()` on click and borrows the native `OnEnter` tooltip. Shift itself stays the game's watcher |
| `AZS_SetKeyState()`, `AZS_TrinketKeyState()`, `AZS_SetKey()`, `AZS_TrinketKey()`, bindings `AZS_SET`, `AZS_TRINKET`; lines `AZSSET`, `AZSTRINKET` | Effect keys beside the Shift button; diagnostics `effect_key` | Native `Keys.lua` (0.8.20), replacing `Darkness.lua`'s `AZS_DarknessState()`/`AZS_Darkness()`. Each state call returns whether a button belongs on the screen (something wants a press and it is not automatic), ready, on, seconds of cooldown left, the cooldown's length and seconds of Darkness left, counted down from the line's arrival. A press sends `AZSCMD set` or `AZSCMD trinket`. The game draws buttons for them only on a touch screen (`TouchControls.lua`); the addon reads the functions at use time and hides its buttons when they are missing. In-game unverified. |
| `AZS_LAIRS` `hp`, `hpm` (`AZSLAIRS` fields 12 and 13) | Survivor Plates: a guardian's plate among namesakes; pinned guardians' health | A guardian's client plate carries its real max health, equal to its lair's `hpm`. Its elite namesakes differ: 疫生憎恶 191377 against 79107, and 189692 against 106586 (sessions 108 and 109, 2026-12-10). Plates of a guardian's name are told apart by it, ahead of the spot claims. `AZS_UNITS` holds only the bosses up |
| `AZS_GetShield(who)`, `AZS_SHIELDS` (`AZSSHIELDS`, 0.8.16) | Party frames: a friend's shield | Native `Api.lua`: the whole a hero's shield still soaks, by unit or name; 0 for none. Drawn as a share of `UnitHealthMax`, as the hero's own `AZS_RUN.sh` over `hpm` |
| `AZS_UpdateChestPins`, `AZS_UpdateRiftMarks`, `AZS_UpdateLairMarks` (hooked), `AZS_RunMapPoints`, `AZS_RunMapTasks` (wrapped), `AZSRunMap` | Map signs | Native 0.8.16 chooses the stone-ring signs and skull badges by `IsAddOnLoaded("AzerothSurvivorsUI")` as its files load, which that interface answers nil for itself while it stands aside for Survivor UI. `MapSigns.lua` gives the game's own frames that look after each native pass, by the fields native hangs on them (`iconName` `AZSChestPin`/`AZSRiftPin`, `skull`, a resurrection-icon `icon`), and restores them when off. `AZSRunMap` is found by its children's levels (edge +20, deco +10); checked against the shipped `RunMap.lua` on the host stand-in |
| `min_cast_interval`, `buff_duration_cap` (0.8.16 spell data) | Cooldown-floor hourglass | Immunities: at least the interval between casts, the buff at most its cap, whose base length already reaches it. The floor is the interval less the cap (Divine Shield's earlier exe rule, `max(10 - v, 4)`, generalized): 6 s, 7 s for Cloak of Shadows and Blur, 7 s for Divine Shield. Awaits an in-game cooldown reading |
| `AZS_STATS` `multi`, `gmulti`; `AZS_GetStatCaps().multi` (0.8.17) | Stats panel and character pane: Multi-Strike | `multi` and `gmulti` sit beside `echo` and `gecho` in the `AZS` line, in the same units (a share, 1.4 for 140%); the cap is in percent (300). Shown only above 0, as the game's own pane does. Its extra hits' shares (75%, then 70% of the one before, at least 15%) are `limits.toml`'s tuning, written into the tooltip |
| Number abbreviations (`AZS.Short`, 0.8.17) | `SurvivorUI_Abbrev` | The game writes thousands as `K` from 0.8.17; the addon follows. Nothing in the addon parses the game's abbreviated numbers |
| Run sentences (`content/base/phrases/zh.toml`) | Raid warnings in Chinese | The server translates the run's hard-wired sentences through its phrase tables. 0.8.15's `zh.toml` has 419 of them, and about twenty sentences of the sim (`survivors-sim`, English and German only in the exe) are missing: the pull-back warnings, the miniboss, the ritual, the bomb and pillars, the sealed frost, mailbox and reforge notes. Survivor UI translates those before the raid warning is shown. One that follows a hero's name ("<name> has the bomb! ...") keeps the name in front |
| `AZSBANNER` `kind=objective`, raid warnings | Objective cues in Chinese | The game's content gives the bosses' and arenas' objective cues in English and German only (0.8.15). Survivor UI translates the 56 it knows before the raid warning is shown, and rewrites native `Banner.lua`'s objective line, found by its text, right after it is shown |
| `AZS_RequestAbilities()` + `AZS.On("AZSABILITIES", …)` | Learned abilities incl. passives/racials | Snapshot; throttled to ≤ 1 request / 5 s; re-requested on entering the world |
| `AZS_ABILITIES`, `AZS_SPELLS` | Merged ability list (dedup by key) | Abilities win on conflicts; spells fill gaps while the snapshot is pending |
| `AZS_GetMeterLoadout({apiVersion=1, runId, ownerId})` | In-run jewelry | Returns answer+nil or nil+`{code, message, retryable, …}`; never raises. Refreshed ≤ 1× / 2 s. Row shape probed defensively. |
| `AZSGEAR` (global, if present) | Jewelry fallback | Shape undocumented; same defensive parser |
| `AZS_STATS` `g*` fields | Aggregate jewelry bonuses | Displayed only as a whole-character aggregate, never per item |
| `AZS_ZONE.heroic`, `AZS_ZONE.dt` | The difficulty: tag, Run History, kill pace keys, analysis tiers, gear check | 0 Normal, 1-5 Heroic I-V, and from 0.8.15 6 Mythic (the game's `[difficulty]` table, `max_tier = 6`). Mythic's factors: enemy health 6.4, damage 4.2, damage resisted 15% (bosses 42%) |
| `AZS_ZONE.run` / `AZS_API_RunId()` | Run identity / state reset | New run id clears rank history, jewelry cache, and boss seen/killed state |
| `SendAddonMessage("AZSCMD", "sync", "PARTY")` | Not sent by this addon | The game sends `sync` on every `PLAYER_ENTERING_WORLD`; the addon relies on that |

## Implemented fixes and enhancements

### Phase 1
- **Bosses** (`Tracker.lua`, `Dial.lua`, `RebornCompat.lua`): when the
  next boss is Rift-triggered, the tracker shows `Rift 42%` (the game's
  `rift` value, never a clock-derived percent) and the Dial's thin ring
  shows the remaining share; when time-triggered it shows the live
  `nb` countdown. Schedule lines with a real `at` keep working; a
  Rift boss with no `at` gets no pip and no invented `0:00`. Endless
  mode keeps its timer line, now also fed by `nbm`/`nbs`. Transitions
  (rift → time, campaign → Endless) are re-read every draw from
  `AZS_RUN`, not inferred from the schedule. Run state resets on a new
  run id as well as on clock rewind.
- **Jewelry** (`BuildList.lua`, `RebornCompat.lua`): the Jewelry panel
  reads the meter loadout first (name, icon, slot, rank, rarity where
  the API gives them), then `AZSGEAR`, then inventory slots. Repeated
  acquisitions/upgrades of the same item update one row, never
  duplicate it. Hovering a loadout piece shows its name/rank/rarity
  and states that per-item effects are not exposed. Run jewelry state
  clears on a new run; the permanent Jewelry Collection is unchanged.
- **Abilities** (`BuildList.lua`, `RebornCompat.lua`): the build list
  merges `AZS_ABILITIES` with `AZS_SPELLS`, deduped by key. Actives
  fill the 6 slots, the snapshot's racial is the racial row (not "the
  last entry"), and passives get their own rows under it, with the list
  growing to hold them. Icons fall back to the snapshot's `icon` when
  there is no action-bar button, and the tooltip falls back to the
  snapshot's `text` with a "Passive" line. Run History snapshots use
  the same merged list. Nothing requests abilities every frame.

### Phase 2
- **Ability upgrade tracking — rank history only.** The API exposes
  only `rank`; there is no per-upgrade selection table, event, or
  function in the documented API. Rank increases are tracked per
  ability per run, and a rank increase is never presented as proof
  of a particular upgrade choice. Whether Reborn's native tooltips
  carry upgrade sections (as the original game's did) is under
  investigation: `/sui reborn probe` now dumps raw native action and
  spell tooltip lines per ability for a before/after comparison. No
  stacking assumption (additive vs multiplicative) is made for these
  rank-only records, and no upgrade effect text is invented. Card
  previews carry the server's totals; since Reborn 0.8.9 a skill's card
  lines add up (see `docs/research/damage-model.md`).
- **Jewelry effects and tooltips — as far as the API allows.** Name,
  icon, slot, rank, and rarity are shown where the loadout gives them;
  per-item effect text and numeric bonuses are *not* shown, because
  neither the loadout docs nor `jewelry.json` publish them, and
  hardcoding original-game values would be wrong if Reborn rebalanced
  them. Aggregate `g*` bonuses are available in diagnostics and are
  never attributed to a single piece.
- **Curses — banner-tracked, verified in game.** Curse effects arrive
  as `kind="curse"` banners (Russian server text) and are tracked
  through `AZS_RegisterBannerHandler` with dedup by banner id, a
  per-run watermark against retained history, and per-curse expiry.
  Remaining time is banner-derived (banner duration minus elapsed
  run time) — an estimate, not an authoritative buff duration; no
  buff is associated by duration similarity. Effect text maps the
  documented categories (faster enemies, faster/thicker horde, more
  damage taken, healing cut) plus one observed exact phrase; unknown
  effects show as a plain curse, with the raw banner captured by
  `/sui reborn probe`. Banners are not retold after a reload, so
  curses taken before a reload cannot be reconstructed.
  Since Session 038 the Tracker counts each curse down from its native
  hex (`AZS_HEXES`: `key`, `until` on the run clock, `secs`, `pct`;
  keys `frenzy`, `surge`, `frailty`, `wither`), which also restores a
  running curse after a reload. A curse with no duration and no hex,
  such as "诅咒降临：怪潮蜂拥而至！", is a ten-second notice. The Russian
  raid-warning text is translated before `RaidNotice_AddMessage` shows
  it; rewriting the shown slot lost to the native slot shuffle when the
  next banner arrived.

## Static data corrections (2026-11-25, from azreborn.com/data/v1)

The addon's hardcoded spell / talent / jewelry tables were script-compared
against the official data (`spells.json` 241, `talents.json` 474,
`legends.json` 237, `amulets.json`, `jewelry.json`) and corrected where
they disagreed. All values come from those files or from `Guide.lua`'s
game-generated tables; nothing was invented.

- **Spell names**: `SpellName()` misspelled 12 of 241 names (hyphens,
  apostrophes, commas, class prefixes, dropped words). All 12 are now in
  `NAMES` (`Avenger's Shield`, `Multi-Shot`, `Death Coil`,
  `Anti-Magic Shell`, `Dragon's Breath`, `Storm, Earth, and Fire`,
  `Summon Black Ox Statue`, `Hundred-Hand Slap`,
  `Invoke Xuen, the White Tiger`, `Song of Chi-Ji`, `Demon's Bite`,
  `Metamorphosis`). No hardcoded spell ids exist anywhere; identity is
  key-based.
- **Effect classes**: HEALING gained Circle of Healing, Riptide, Wild
  Growth, Renewing Mist; LASTING gained Sacred Shield plus the
  self-buff candidates (Shield Wall, Barkskin, Ice Block, Bloodlust /
  Heroism, Arcane Power, Blur, Demon Spikes, …) — each still needs
  in-game `AZS_BUFFS` confirmation, noted in the code. Heal-with-damage
  spells (Death Strike, Penance, Drain Life, …) are deliberately not in
  HEALING: that code assumes a heal has no range.
- **Talents**: 474/474 now match on tree / row / col / ranks. Fixed
  Predatory Strikes (ranks 3 → 5) and Dire Bear Form (row 6 col 0 →
  row 5 col 1); replaced the three phantom talents (Scatter Shot,
  Stormguard, Elemental Sunder) with Ricochet Shots, Earthen Bulwark,
  Unleashed Weapons; added the missing Predatory Instincts and Rending
  Claws; added full Death Knight / Monk / Demon Hunter trees (39 each);
  fixed Priest Holy and Rogue Combat tree icons.
- **Icons**: fixed Demonic Empowerment (`Ability_Warlock_DemonicEmpowerment`,
  was the Remove Curse icon), Devouring Plague, Frost Trap, Stormstrike.
  A name-only map cannot serve both talents and spells, so the meter now
  prefers a `SurvivorUI_SPELL_ICONS` table for damage lines and Run
  History resolves Ferocity / Tranquil Spirit by the run's class.
  Metamorphosis is the one spell with two different official icons
  (Warlock vs Demon Hunter) and is left out of the spell map.
- **Jewelry**: CLASS_SPELLS 103 → 237 entries (all 12 classes, exactly
  the 237 legends), including Demonic Empowerment; the two phantom
  Shaman entries (Lightning Shield, Healing Wave) are removed. Death
  Coil and Metamorphosis are shared by two classes, so the finder's
  class now decides attribution; a leading `Vampiric ` is stripped
  when matching found amulets. `COMMON_TOTALS`: Ring 9 → 12, Trinket
  14 → 32. JewelryData: Eye of Hakkar crit 5% → 4.8%, Onyxia Tooth
  crit damage 20% → 19.5%; Star of Mystaria, Ring of the Devoured,
  Seal of the Damned, Hand of Justice, Major Soulstone take Guide.lua's
  values; the 3 missing rings and 18 missing trinkets are added with
  nil bonuses — official data carries no bonus values for them.
- **Ranges**: Options SPELLS now covers all 241 spells (was 89);
  kill_command 35 → 30 yd, searing_totem 22 → 25 yd, Fireball sample
  35 → 30 yd. Pre-existing melee 7/8 yd entries are kept: they are
  tooltip reach, not data range (official range is 10).

Still unresolved / not fixed, by design: Holy Fire's school
(`spells.json` says Fire, the addon says Holy — needs an in-game
tooltip); `call_of_flame` is flagged legendary in `spells.json` but
has no legend in `legends.json` (official-data gap, nothing invented);
the 23 added SPELLS entries with official range 0 show as "0 yd"
pills; the new DK / Monk / DH range rows do not render in the
Options picker until `CLASSES` lists those classes (extending it
also affects records / fx pickers, so it was left alone); the
"Info shows" prose still names only the original 8 lasting spells.

## Round 2 (2026-11-25): tracker, localization, tooltips, racial, jewelry

Follow-up fixes after the first Reborn build was played in-game
(Warlock run, zhCN client). Root causes were diagnosed from the
screenshot plus the official API docs (re-fetched 2026-11-25,
unchanged in substance); the full audit is in the research notes
(`research/round2-*.md` in the working repo, not shipped).

- **Boss tracker**: the fixed 4:00 / 12:00 / 16:00 / 20:00 times are
  the server's `AZS_SCHEDULE.at` values, not addon constants — and
  for a Rift boss `at` is only "the minute that brings it at the
  latest", so printing it as a spawn time is false. Round 1 had
  fixed only the next-boss line; the list, the timeline pips and the
  pip countdown still used `at`. Now: no schedule times anywhere in
  the Reborn tracker (boss list, timeline, Dial); the horizontal
  bar under the run timer is progress toward the next boss — Rift
  mode fills by `rift / 100` with the Rift % written on the bar,
  time mode fills nothing (a countdown has no published
  denominator; the bar shows `in M:SS` from `AZS_RUN.nb`), a boss
  up fills it full in orange with "Boss up". The main elapsed timer
  (e.g. 4:52 / 20:00), boss names/health, defeated indicators and
  guardian tracking are untouched. Dead rows show only the second
  the boss fell, when seen. Original-game behaviour is preserved
  behind the same Reborn gate.
- **Guardians**: the "8:00前 0/4" line is the original game's
  "Slay four guardians before 8:00" achievement (hardcoded
  `GOAL=4, GOAL_TIME=480`). The Reborn API documents no such goal
  (no field carries it; `AZS_RUN` has only guardians slain/awake
  and the lair count), so the line is no longer drawn in Reborn.
  What stays is all Reborn data: lair positions (arrows/distance)
  and guardian health while awake. The respawn countdowns at the
  fixed lair point are removed in Reborn: guardians do not come
  back at that point there (in-game report, 2026-11-26), so a
  countdown pinned to it misleads, even though `AZS_LAIRS.left`
  is documented. The
  `/20:00` in the clock is `AZS_ZONE.len` ("run seconds to the
  final boss"), a real Reborn field, and stays. The guardians'
  wake/leash rings (the dotted circles on the ground and the
  minimap) are likewise original-game constants (WAKE 20, LEASH
  97.5, read from the original's 0.139.2) with no Reborn API
  basis, and are no longer drawn in Reborn; lair pins and
  position marks stay.
- **Localization**: the zhCN translations were not missing — they
  were not delivered. Every load-time label (`This Run`, the 11 stat
  rows, `Biggest Crits`, `Reset`, `Stats`, `Build`, `Info`, `Rank`,
  `CD`) exists in `Locale_zh.lua`, but the re-translation pass
  (`languageWatch` → `Retell`, `Locale.lua`) never fired in Reborn:
  the language is answered before any zone arrives, so its gate
  (`AZS_ZONE_UPDATED` unchanged + language unchanged) sticks
  forever while the zone stamp never moves. Fixed both ways: the
  gate now also fires when the words table becomes available and
  when the zone itself arrives, and panel titles/labels are re-set
  in `Draw()` (RunPanel, CharacterPane, Meter) so translation no
  longer depends on the pass at all. Summon bar names now go
  through `SurvivorUI_Native()` for display (Felhunter, Succubus,
  Doomguard, Infernal, Dreadlord, Imp); the English name stays the
  aggregation key. Pet spells (Shadow Bite, Lash of Pain,
  Immolation) have no verified zhCN source in `LocaleData.lua` or
  the official `i18n/zhCN.json` and are left as the game gives
  them — do not guess translations for them. New Reborn strings
  (`Passive`, `Rank {1}`, `Rarity: {1}`, the per-item-effects note,
  `(passive)`) have zhCN entries; `/sui reborn` diagnostics stay
  English deliberately.
- **Ability upgrade tooltips**: the original game wrote the
  selected upgrades into the ability tooltip itself (`Upgrades:`
  line) and the addon only re-laid it out — there was never an
  addon-side upgrade store, and Reborn's API exposes no
  per-upgrade data at all (no `AZS_UPGRADES` table, no upgrade
  event; `AZS_PickCard` is an action, not a feed; only `rank` is
  exposed). Individual upgrade identity therefore cannot be
  restored; what is restored is the honest part: the tooltip
  helper (`SurvivorUI_RebornAbilityTooltipLines`, dead code in
  Round 1) is now wired into both tooltip paths, so hovering shows
  the base description, `Passive` where applicable, and the
  current rank. Rank-rise timestamps were shown briefly and then
  removed (2026-11-26): without the concrete upgrade effects they
  are clutter, not information. Rank 11 is shown as a rank, never
  as a pick count. Caveat: the slotted (action-button) path
  appends lines after `SetAction`; `AbilityTooltip.lua`'s
  re-layout watcher may strip appended lines in-game — the
  button-less (passive) path is the reliable one.
- **Meter summon names**: the Reborn meter spells the Dread Lord
  "Dreadlord" (no space), which missed the pet-name table and left
  its row English and iconless while other summons translated.
  Pet/summon matching is now loose (case/punctuation-insensitive).
- **Racial section removed (Reborn only)**: the screenshot's
  Demonic Knowledge was not in the racial row at all — it was the
  passive row directly under it, rendered without a label. The
  genuine racial row was Human Spirit, a real selected racial from
  the snapshot. Classification is now `passive` first, then
  `kind`; genuine `kind="racial"` entries are re-homed by
  cooldown (cdmax > 0 → active, else passive) and never dropped,
  and the racial row / tag / reserved 7th slot are gone in Reborn.
  Passive rows now carry the `(passive)` tag on screen and sit
  directly under the 6 actives; passives never count toward active
  slot limits. The cooldown test uses `cdmax`, not `cd`: `cd` is
  the cooldown *remaining* (0 while ready), so Berserking reads
  cd 0 / cdmax 60 while ready and is an active. Original-game
  racial behaviour (last-entry-is-the-racial, `(racial)` tag, 7th
  slot) is untouched.
- **Jewelry**: `Jewelry 55` twice was a display collision, not a
  data duplicate — two different pieces (Tribal Mark / Insignia of
  the Horde) whose slot was unknown and whose rank was 55. The
  left label was `slot + rank`, and the slot fell back to
  `Jewelry` because the payload carries no slot word. Now the slot
  is parsed from the source id (`jewel:<slot>`) first, then
  slot/kind/type fields, then a localized fallback; items are
  deduped by sourceKey first, else entry key/id, else
  (name, slot) — never name alone — with repeats merged into one
  row showing an acquisition count (`xN`) and the rank upgraded in
  place. `DrawGear` renders one row per piece in its own slot
  (a 6th piece is no longer dropped) with an icon where the
  loadout gave one; rarity colour is used only when a real rarity
  is known, never invented from the rank/level number. Per-item
  effects are still genuinely unavailable: the API documents only
  aggregate `AZS_STATS` `g*` shares. The loadout shape is now
  verified in game (2026-11-26, `/sui reborn jewelry raw`):
  `runJewelry[i] = { category, slotId, sourceKey = "jewel:<slot>",
  itemInstanceKey }`, `sources[sourceKey] = { name (localized),
  rank, icon (a table), itemKey, ... }`, and `AZSGEAR` is absent.
  So the numbers after the slot word (55/63/1, later 68/43/1) are
  the source `rank`; the slot comes from `sourceKey` (with
  `category` as fallback); the icon path is read out of the icon
  table defensively. No rarity field exists in the payload.
  Rarity for rings/trinkets does not exist in the official static
  data (`jewelry.json` has key/name/icon/slot only), so grey rows
  for those pieces mean "rarity unknown", not "common".

## Known limitations and unsupported features

- Reborn keeps defeated guardians and available respawn timers in its
  panels. Empty lairs have no world marker, minimap pin, or compass
  bearing because their last coordinates cannot locate the next spawn.
- A Rift Portal boss can be confirmed by its own zero-health sample or
  by portal completion after observing a single portal boss. A missing
  unit has no live health or target. The global boss counter is not
  encounter-specific.
- Opt-in recordings capture native card offers and the player's read-only
  action observations, native spell tips, gear and Hex changes, Guardian
  state and position changes, and Rift unit transitions. Guardian timers
  have periodic samples. Card actions are intent until corroborated by
  later server data.

### Native snapshots and Stats tooltip

- **Stat caps.** In a Reborn run, the Stats tooltip for Crit, Cooldown Reduction, Echo
  and Dmg Reduction reads the matching `crit`, `cdr`, `echo` or `red`
  cap through `AZS_GetStatCaps()` with a per-field `AZS_CAPS` fallback.
  Both caps and `AZS_RUNSTATS` use whole percentages. The remaining increase uses
  percentage points and is omitted if the current field is missing.
  The run sheet values are already capped. The original-client tooltips
  retain their descriptions. [Reborn Addon API](https://azreborn.com/guides/addon-api#5-the-azs-line-azs_stats)
- **Run jewelry.** The installed Reborn client's `AzerothSurvivors/Units.lua`
  handles the `AZSGEAR` message and assigns `AZS_GEAR` rows with
  `slot`, `rarity`, `bonus`, `amount`, `icon`, `name` and `text`.
  The existing production fallback refers to `AZSGEAR`, a distinct
  global, and the raw jewelry probe targets that legacy name. The
  production panel still prioritizes the verified meter loadout.
  Native text is a candidate for enrichment once same-run receipt and
  stable row correspondence are verified across reload and replacement.
- **Other native observations.** `AzerothSurvivors/Spells.lua` stores
  current tooltip text by spell key, `Cards.lua` handles `AZSCARDTIP`,
  and `Units.lua` builds `AZS_HEXES` from `AZSHEX` (now read for curse
  countdowns, see Curses above). Establish the
  lifecycle and identity of each feed before incorporating it into
  tooltips or history. Static spell and amulet values describe base
  data. [Reborn Data files](https://azreborn.com/guides/data-api)

- **In-game verification is still required** for: the exact `AZSGEAR` /
  loadout source fields (rarity? rank? effect text?), which campaign
  bosses are Rift- vs time-triggered, the campaign→Endless transition
  values, and whether `AZS_ABILITIES` includes every passive for every
  class. The code is written defensively for all of these, but only a
  real run can confirm them. See the checklist below.
- **Ability upgrades**: choice history starts with the addon's first
  run-scoped observation. A rank jump can reveal a gap. Unreconciled
  modifiers remain unavailable and their card previews remain visible.
- **Curses**: not exposed (above).
- **Jewelry per-item effects**: not exposed (above).
- **Treasure Goblin tracking, jewelry classifications, automation**:
  explicitly out of scope; not implemented.
- The Jewelry Collection (`Jewelry.lua`) remains inventory-based and
  permanent by design; it records pieces actually worn as WoW items.
  In Reborn, loadout-only pieces do not enter the Collection — that is
  a known gap, not a bug in the in-run panel.
- `JewelryData.lua` still holds original-game codex values for the
  Collection's "not found yet" rows; do not treat those as Reborn
  values.

## Diagnostics

Use `/sui reborn record auto on` to capture a normal run and
`/sui reborn record status` to check recording. Older `capture` commands
point to the SavedVariables recorder. `probe` remains a manual current-state
query, and `jewelry raw` reports the native gear feed alongside the loadout.

Run History uses stable Reborn server IDs when present and retains its
legacy matching for records without them. Build can show the native
current spell description after receiving it for the same run and rank.
New history records mark the Build snapshot as partial when the full
Reborn ability snapshot was unavailable at the time of capture.
After a run boundary the UI waits for a new request before admitting an
ability snapshot. If an earlier request could still reply, the first
ambiguous snapshot is discarded and the normal throttle governs a retry.
The wire reply has no request or run ID, so this protects the observed
boundary cases without providing protocol-level reply attribution.

Debug logging is **off by default** (`SurvivorUIDB.rebornDebug`).
Diagnostics never send addon messages except through the game's own
sync, never request server data every frame, and never include
credentials, tokens, or personal data. Probe output is plain text you
can copy out of chat.

| Command | What it does |
|---|---|
| `/sui reborn` | Summary + command list |
| `/sui reborn probe` | Full probe: run ID, boss fields, ability observations and rank events, native jewelry source and completeness, aggregate `g*`, curses and candidate globals |
| `/sui reborn boss` | Next-boss mode, state, name, number, rift, countdown |
| `/sui reborn abilities` | Forces one ability snapshot request, then lists merged actives/passives (racials are re-homed, never listed separately) |
| `/sui reborn jewelry` | Lists the current scoped native jewelry, its completeness and the separate `g*` aggregate |
| `/sui reborn jewelry raw` | **New in Round 2.** Dumps every raw field of each loadout `runJewelry` entry, its `sources` entry, and each `AZSGEAR` row — the one dump that answers what the 55 / 63 / 1 numbers are and whether rarity/icon/level fields exist under other names. Diagnostics only, capped at 200 lines. |
| `/sui reborn upgrades` | Rank increases recorded this run |
| `/sui reborn curses` | Curse support status + the documented blocker |
| `/sui reborn debug on` / `off` | Opt-in debug logging to chat |

## In-game testing checklist

Do these in a real AZ Reborn run, in order. For anything unexpected,
run `/sui reborn probe` in that run and keep the output.

### Setup
- [ ] Close the game. Back up existing `SurvivorUI` / `SurvivorPlates`
      folders. Extract `SurvivorUI-Reborn.zip` into `Interface\AddOns\`
      so you have `Interface\AddOns\SurvivorUI` and
      `Interface\AddOns\SurvivorPlates`. Start the game, enable both
      addons if asked, and confirm SurvivorUI loads (minimap S button,
      `/sui` lists commands including `/sui reborn …`).
- [ ] `/sui reborn probe` out of a run: note `active=`, `runId=`,
      and whether `AZS_ABILITIES` / loadout functions exist.

### Bosses
- [ ] Start a run. In the tracker, the next boss line shows either a
      countdown (`in 1:23`) or `Rift NN%` — never `0:00` for a boss
      that has not spawned.
- [ ] If a boss is Rift-triggered: the Rift % rises during the run and
      the Dial's thin ring shrinks as it fills. Note the % at the
      moment the boss spawns.
- [ ] Kill a boss: its line turns slain, its health showed while alive
      (tracker line / boss bar), and the next boss line updates.
- [ ] Reach Endless: the tracker shows the Endless timer line and the
      "Endless bosses slain" count; no Rift % is shown.
- [ ] `/reload` mid-run: boss lines, Rift % / countdown, and slain
      counts come back (via sync). Start a *new* run: no boss from the
      previous run is shown.

### Abilities
- [ ] Learn abilities. The build list shows all of them; compare with
      the game's own build row. No ability is missing, none appears
      twice, and the racial is the row tagged `(racial)`.
- [ ] Warlock: learn Demonic Empowerment. It appears as a passive row
      (hover it: "Passive" + the API description), not as the racial
      and not displacing an active.
- [ ] `/sui reborn abilities`: `source=abilities`, `complete=true`,
      and the listed passives/racials match what you see in the list.
- [ ] Level an ability up: `/sui reborn upgrades` records one rank
      increase for diagnostics. Build's **Skill picks** shows the
      confirmed choice and distinguishes the card preview from the applied
      total. Compare the Build tooltip with the matching native tooltip.

### Jewelry
- [ ] Pick an item and upgrade it. The worn row shows its name, icon and
      current effects once the native feed updates. Each native row stays
      separate even when two names match.
- [ ] Hover live and saved rows. Both show the full native name and effects,
      including decimals and special effects. Check the enhancement count
      after a new acquisition, a confirmed upgrade, and a replacement.
- [ ] Compare `/sui reborn jewelry` before and after a fresh native observation.
      Expect `source=none` before receipt and `source=gear` after receipt,
      including when the game sends an empty list.
- [ ] `/reload` mid-run, then start a new run: the previous run's
      jewelry does not leak into the new run.

### Curses / upgrades (limitations)
- [ ] Open a cursed chest. `/sui reborn curses` still reports
      `supported=false` (expected until Reborn documents curse data).
      If any curse UI appears anywhere, note exactly what it says and
      run `/sui reborn probe` immediately afterwards — that payload is
      what a future implementation needs.
- [ ] Confirm nothing in the addon claims a specific upgrade or curse
      effect that the game did not tell it.

### Regression
- [ ] Existing settings survive the update (panel positions, options).
      Unrelated features (meter, run panel, tracker, plates) behave as
      before. No Lua errors on load, on run start, or on `/reload`.

## Packaging and releases

Reproducible build, no dev tools needed to *use* the result:

```sh
bash scripts/package.sh        # -> dist/SurvivorUI-Reborn.zip
python3 scripts/validate_addon.py                 # working tree
python3 scripts/validate_addon.py --zip dist/SurvivorUI-Reborn.zip
lua tests/test_reborn_compat.lua                  # mocked tests
```

The ZIP contains exactly:

```
SurvivorUI-Reborn.zip
├── LICENSE
├── SurvivorUI/        (SurvivorUI.toc, Lua, Art, Fonts, Sounds, Bindings.xml)
└── SurvivorPlates/    (SurvivorPlates.toc, Lua, Art, Bindings.xml)
```

No parent directory inside the archive, no `.git`, tests, scripts, CI
config, or docs. `dist/` is git-ignored; CI rebuilds it.

GitHub Actions (`.github/workflows/reborn.yml`) runs on pushes to
`main` / `reborn-compat`, pull requests to `main`, and manual dispatch:
Lua syntax check, mocked tests, manifest validation, packaging, archive
validation, and upload of the ZIP as the `SurvivorUI-Reborn` artifact
(90 days). Only a push of a `v*` tag publishes the ZIP as a release
asset — never create a tag or a release without explicit approval.

## Installation and rollback

1. Download `SurvivorUI-Reborn-vX.Y.Z.zip` from a GitHub Release, or
   `SurvivorUI-Reborn.zip` from a workflow run's `SurvivorUI-Reborn`
   artifact (Actions tab → the run → Artifacts).
2. Close AZ Reborn completely.
3. Back up `Interface\AddOns\SurvivorUI` and
   `Interface\AddOns\SurvivorPlates` (copy them elsewhere).
4. Delete those two folders, then extract the ZIP into
   `Interface\AddOns\` so the two folders reappear there.
5. Start the game; enable the addons in the game's addon list if asked.
6. Verify: the minimap S button appears and `/sui reborn` prints the
   Reborn summary.
7. Settings live in the game's SavedVariables and are preserved by
   replacing the addon folders (they are not inside them). To roll
   back, close the game, delete the two folders, and restore your
   backup copies.

## Relationship to the original

Survivor UI Reborn has its own name and version line from 1.0.0
(`docs/RELEASING.md`). The original's later releases are not merged in;
a change worth taking is ported on its own, with its tests. Reborn-only
behaviour (loadout parsing, Rift-mode UI, the native card and gear feeds)
is never sent to `morderous/survivor-ui`.

- Reborn logic lives in `RebornCompat.lua`; the call sites in
  `Tracker.lua`, `Dial.lua`, `BuildList.lua`, and `SurvivorUI.lua` degrade
  gracefully when the compat functions are absent (every call is guarded
  with `SurvivorUI_Reborn… and …`).
- If Reborn documents new APIs (notably curse data, `AZSGEAR` rows, or
  per-ability upgrade selections), update `RebornCompat.lua` and the
  "Known limitations" section here first, then the UI — and re-run the
  mocked tests with the newly documented shapes as VERIFIED fixtures.

## Validation performed (2026-11-25)

- Lua syntax: `luac -p` on every `SurvivorUI/*.lua` and
  `SurvivorPlates/*.lua` — pass.
- Mocked tests: `lua tests/test_reborn_compat.lua` — 79 checks pass,
  0 fail. Fixtures are labelled VERIFIED (documented API shapes) vs
  DEFENSIVE (undocumented shapes, e.g. `AZSGEAR` rows) in the test
  file header. These prove logic against the documented contract;
  they are **not** in-game verification.
- **Round 2 (2026-11-25)**: `luac -p` on every `SurvivorUI/*.lua`
  and `SurvivorPlates/*.lua` — pass. Mocked tests now 107 checks,
  0 fail, including new round-2 assertions: racial re-homing
  (Berserking cd 0 / cdmax 60 → active, Human Spirit cdmax 0 →
  passive, Demonic Knowledge → passive), rank-history tooltip
  lines with timestamps, jewelry dedup (same sourceKey twice → 1
  row, count 2; two rank-55 pieces stay distinct; slots from
  sourceKey), and the raw jewelry dump. The locale Retell fix was
  also verified in a mocked-Lua harness reproducing the screenshot
  (language `zh` answered pre-zone, `AZS_ZONE_UPDATED` frozen):
  the load-time label goes `Level` → `等级` after zone arrival.
  Packaging re-validated: `SurvivorUI-Reborn.zip` (357 entries)
  passes `validate_addon.py --zip`.
- Packaging: `bash scripts/package.sh` produces a valid
  `SurvivorUI-Reborn.zip` (357 entries) that passes
  `validate_addon.py --zip`.
- **Not verified in-game** (no AZ Reborn runtime was available):
  boss Rift/time behaviour, `AZSGEAR`/loadout field shapes, passive
  coverage for all classes, curse data. See the checklist above.
