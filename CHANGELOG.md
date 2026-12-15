# Changes

English | [简体中文](CHANGELOG.zh-CN.md)

Each release of Survivor UI Reborn, newest first. A release's notes on GitHub are its entry here.

## Unreleased

- The Set Effect and Trinket keys (the game's 0.8.20, Q and E at first) show as buttons right of the Shift button, in its look, while a set, a pack or a trinket wants a press: dim until ready, the cooldown darkening them, Darkness's time left in gold, the key under each. Click one or press its key. The game shows them only on a touch screen. On or off in Modules (Effect keys); they move with the Shift button.
- Diagnostics record each change of the Set Effect and Trinket keys' state (`effect_key`).

## v1.1.0, 2026-12-14

The test build v1.0.1 (2026-12-14) carried the same changes.

- No more Lua error at login from the game's interface (`SurvivorsBossBar.lua:63: attempt to call field 'GetConfig'`, again on every run tracker refresh). The game's interface stands aside for Survivor UI but left behind the boss bar builders the game's run tracker, goblin treasury and passage call; Survivor UI removes them, and the game draws its own bars.
- The Shift button (Divine Steed, or the dash): Survivor UI draws its own, square in the action bar's look, the time to the next charge darkening it and the charges as small bars under it, low on the left where the game's own stands. It moves on its own (move mode, Shift button); off in Modules, the game's round button comes back.
- Survivor Plates: a guardian and elites of one name ("Spire Frostwyrm", "Plague-born Abomination") each get their own color. A guardian's plate is told by its max health, which the game's lair gives to the point; the others are its elites. Such plates always show, and your target's plate takes the kind the game gives it.
- A drawn mark over a large enemy whose plate does not show (out of the plates' reach) sits at most 5 yards over its feet, instead of high over its model.
- Rift bosses: from the game's 0.8.15 a rift boss is a kind of its own. Survivor Plates gives it a boss's plate on a switch of its own (`/splates rifts`, Rift bosses in Nameplates), on by default; the range ring, the minimap, auto marks and the loot log count it as a boss again.
- A boss's or guardian's drawn mark sits on its plate as soon as the plate shows, however large the model, instead of high over its head with its name again.
- Survivor Plates: elites' plates are on by default too. A plate whose enemy was briefly not matched keeps its kind instead of going out. A boss's plate shows the game's health, as the boss bars do.
- Survivor Plates: a boss's or guardian's plate over the top of the screen (a large one as Festergut, the camera close) is pinned to the top edge over it, with the game's health, while it stands on the screen.
- Twenty of the run's own messages the game leaves in English on a Chinese client are shown in Chinese: being pulled back to the enemies, the miniboss, the ritual, the bomb and pillar mechanics, the sealed frost, and a few more.
- The rift's marks on the range ring: placed from your own map position outdoors, as the game's minimap does (the portal no longer shows thousands of yards off), and ahead of the chests, so a portal is not crowded off the ring where many chests lie.
- Survivor Plates: an elite's or guardian's kind is kept for 30 seconds after the game stops listing it, so plates no longer go out as level-up cards or the goblin treasury come.
- The rift's portal, the goblin treasury and the crystals show on the range ring in dungeons and raids too (the Black Temple), and on the minimap where the game's own minimap cannot place them; a portal off the zone's map is no longer dropped.
- The bosses' and arenas' objective cues the game sends only in English (Deathwing's lava rain, Frostfall, the Pandaria relays and others) are shown in Chinese on a Chinese client.
- Mythic, the game's difficulty past Heroic V, is named so in the run tracker, its dial, Run History and kill pace, in gold ("M" on the tag). Reborn analysis and the gear check read its numbers.
- Skill cards' cooldown floors follow the game's 0.8.15 cooldowns.
- The Guide's Cooldown page: cooldown reduction no longer shortens the saves from a killing blow, and one save locks the others out for 30 sec.
- The hourglass at a spell's cooldown floor follows the game's 0.8.16 immunities, which can no longer be chained: Shield Wall, Ice Block, Dispersion, Aspect of the Turtle and Icebound Fortitude bottom out at 6 sec, Cloak of Shadows, Blur and Divine Shield at 7 sec (Divine Shield's was 4).
- Map signs: the game's 0.8.16 signs show while Survivor UI is on. The game's interface steps aside for Survivor UI, and the game then drew its plain icons on discs: now the caches, rift crystals, portals and the goblin treasury are the game's signs in a stone ring, a guardian's mark is a skull badge (red awake, gold asleep), a downed friend a grey skull, on the minimap and on the run map (M). The run map has Survivor UI's look: a thin gold edge, the panels' colors, the addon's font. Off in Modules (Map signs) for the game's plain ones.
- Co-op: a shield on a friend shows over their health in the party frames, as yours does over your own (the game's 0.8.16 sends each hero's shield).
- Big numbers are written with a capital K for thousands (4.9K, 26.7K), as the game writes them everywhere from 0.8.17.
- The Stats panel and the character pane show Multi-Strike (the game's 0.8.17) once a hero has some, under Echo, with its cap and its gear share on hover. Its tooltip tells how it differs from Echo: extra hits on the enemy already struck, the first for 75% of the hit and each next one 70% of the one before, not the spell cast again.
- A creature of a boss's rank that the game does not list as a boss no longer looks like a boss: Survivor Plates gives it no boss plate (none pinned to the top edge either), and the minimap and the range ring give it no boss pin or arrow. One named Maloriak came with Blackwing Descent's Nefarian, could not be struck and went away. The game's own boss bars never showed it.
- The run tracker's rift line: once the rift crystals are in, it tells the step left to the rift boss instead of "4 / 4": Portal coming, Enter the portal, Summoning; the rift boss's own line takes over when it comes. The game does not say when the portal will come, so no time or share is shown. A run without a rift no longer shows "0 / 4".
- The chat's corner on Reborn's client: the friends button and the scroll arrows by the chat are gone, as they are on the original game; the Achievements, PvP and Dungeon Finder buttons hide with the other micro buttons until the mouse reaches the lower left corner; and the typing box under the chat takes Survivor UI's flat look instead of the game's metal-ended bar, while typing too.
- The range ring's icons with a high camera: a chest, guardian, boss or other mark within the ring but off the screen (the ring's far side out of sight) now shows too, at the screen's edge toward it, as one beyond the ring does. One within the ring and on the screen still gets no icon.

## v1.0.0, 2026-12-08

The first release, forked from Survivor UI v3.0.68.

- The run tracker shows one boss line under a thicker progress bar: the boss alive, else the next, with its place among the zone's bosses ("Ragnaros 2/5"); once none is left, how many fell. Its lines are further apart.
- The guardians in the run tracker are tiles, as the Tracker Ring's compass: a tile a lair with an arrow toward its guardian and how far.
- The range ring marks what the minimap marks: chests (a cursed chest with the game's curse icon, a boss's chest in gold), guardians, bosses, the rift's altar and portal, the goblin treasury, crystals and friends down. Each is its icon in its direction with how far, large and glowing.
  - A target low on the screen sits in a row under your character. One off the screen, behind the camera or below the row's line sits where the line from your character toward it leaves the screen.
  - The row's line, the icons' size and the glow are set in World markers. The icons have their own switch, apart from the range ring's.
- Survivor Plates: the guardians' and bosses' plates are on by default, every other kind off. Back to default in Nameplates does the same.
- The meter, its tooltips and Run History's loot show the game's names in your language, Reborn's own spells, jewels, amulets and talents included.
