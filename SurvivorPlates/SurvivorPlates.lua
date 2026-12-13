-- Survivor Plates - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor Plates: nameplates for Azeroth Survivors, in the manner of the old
-- plates (SurvivorUI Classic's, brought here in v3.0.53 with its corners less
-- round, Lucas 2026-11-02): a thin black line round the bar, the name over it,
-- the health's share small inside. The rank and file in red; the elites, the
-- lair guardians, the bosses and the final boss in the item qualities' colors
-- (uncommon, rare, epic, legendary), each a little larger, with a skull over
-- the name, each meaner. The bosses' plates in front, then the guardians',
-- then the elites', the rank and file a little faded behind. Your target's
-- line is gold, its debuffs over it; the boss bar under the mouse (Survivor
-- UI's) lines its enemy's in white. The plate under the mouse glows, comes to
-- the front of the others and takes the click: with clicks going through the
-- plates it is the only one that does. A friend's plate is thinner, in a gold
-- rim: a member of a co-op run's party in the class's color, told by its name
-- among party1 to party4, every other friend (pets, summons, totems) in mint.
-- A friend down has no plate: the client gives a fallen hero none (seen
-- 2026-10-23), and Survivor UI's party frames say DOWN.
--
-- Each enemy's kind is the game's: the world anchors of the elites, lair
-- guardians and bosses alive (the game's 0.139.2), read four times a second
-- and put on the screen ten times, each claiming the nearest plate of its
-- name (the client seats a plate's middle on its unit's overhead spot, 4
-- points off at most, seen 2026-11-02, but a dragon's far under it, seen
-- 2026-12-09); and the target's from AZS_UnitKind. A
-- lair guardian is named as its zone's elites, so the name alone can't tell
-- the two. A plate no anchor claims (the layout Stacking moves plates apart)
-- goes by its name: the anchors', the game's list of the run's units
-- (AZS_UNITS, a guardian by its health against an elite of the same name),
-- and the lists below.
--
-- The 1.12 client owns the nameplate frames: they are unnamed children of
-- WorldFrame, recognized by their border texture. Each one is skinned once,
-- its stock art blanked and our own drawn on it from the stock health bar's
-- values. The client keeps a pool of plates and hands them from unit to unit
-- as the enemies come within 20 yards, go and die: in a crowd, every moment.
-- So each plate is read again every frame (its name, its bar's color and
-- health), else one handed on shows its last unit's look for a moment.
--
-- The bars sit exactly where the client seats its plates: position and
-- stacking are the client's own, its Nameplate Layout (the game's 0.131,
-- Options, Nameplates) set to Overlapping once for everyone, and from then on
-- as chosen there or here.
--
-- A raid mark (the game's 0.115; Survivor UI's Raid marks put them on their
-- own) is the client's own icon, the plate's last region, left of the bar: the
-- client hangs it off its wider stock plate's edge, far from the bar. The
-- marks Survivor UI draws on the enemies (its Raid marks, "Draw the enemies'
-- marks") go there too, on a plate its anchor claimed; its World markers then
-- leave that enemy to the plate (SurvivorPlates_PlateShows).
--
-- Each kind is chosen on its own (/splates, or Survivor UI's options): the
-- enemies' four, normal, elites, guardians and bosses (in this Reborn
-- edition only the guardians and bosses on by default, and the friends' off;
-- a kind left out shows as your target only with /splates target: the game
-- moves the target on its own, and with the rank and file left out its plate jumps from one to the next,
-- asked for by Klopp), and the friends' three, your pets and summons and your
-- totems (asked for on Discord by Sedz and Amarolk, with a warlock's many
-- demons about) and the members of a co-op run's party (the game's 0.113;
-- asked for by Klopp and ChaoticBon), all on by default. A plate left out has
-- its bar hidden, the plate itself untouched: the client keeps it, and its
-- target's light (the target's plate the one at full alpha).
--
-- Slash commands:
--   /splates none       no nameplates at all, or back (the default)
--   /splates normal | elites | guardians | bosses | rifts     each enemy kind, on or off
--   /splates pets | totems | party                    each friend's, on or off
--   /splates target     the target's plate though its kind is left out, or not (the default)
--   /splates names      names on every plate (the default), or only on elites, guardians, bosses and friends
--   /splates keys       V and Shift+V ignored (default), or let them work as the game has them
--   /splates click      clicks go through the plates but the one under the mouse (default), or every plate takes them
--   /splates overlap    plates stay right over their enemies (default), or move apart in a crowd
--   /splates count      the plates on screen now, by kind (a check)
--   /splates scale N    plate size, 0.5 to 2 (default 1)
--
-- A key of one's own turns all the plates on and off as /splates none does
-- (Key Bindings, Survivor Plates; or Survivor UI's options, Nameplates).

-- With SurvivorUI Classic chosen (its choice panel), the plates stand aside
-- with Survivor UI: the file ends here. SurvivorUI Classic loads first (the
-- .toc's OptionalDeps), so its choice is known; without it nothing changes.
SurvivorPlates_Standby = SurvivorUIClassicDB and SurvivorUIClassicDB.use == "classic" or nil
if SurvivorPlates_Standby then return end

BINDING_HEADER_SURVIVORPLATES = "Survivor Plates"
BINDING_NAME_SURVIVORPLATES_TOGGLE = "Nameplates on or off"

-- Leave the preference accessible to Options even when the plate engine is off.
function SurvivorPlates_UsesNative()
	return SurvivorPlatesDB and SurvivorPlatesDB.nativePresentation == true
end

function SurvivorPlates_SetNative(on)
	SurvivorPlatesDB = SurvivorPlatesDB or {}
	SurvivorPlatesDB.nativePresentation = on and true or nil
end

if SurvivorPlates_UsesNative() then
	function SurvivorPlates_Toggle()
		-- Only an explicit binding press changes the game's visibility here.
		local shown = NAMEPLATES_ON
		if AZS_RequestAbilities and GetCVar then shown = GetCVar("nameplateShowEnemies") == "1" end
		if shown then HideNameplates() else ShowNameplates() end
		NAMEPLATES_ON = not shown and 1 or nil
	end
	return
end

local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local ART = "Interface\\AddOns\\SurvivorPlates\\Art\\"
-- Our rounded bar (bot\ferramentas\make_plate_round.py --plates), drawn in
-- three pieces: the left end, the middle, the right end.
local ROUND = ART.."PlateRound"
local END = 0.25                 -- each round end's share of the art across
-- Survivor UI's face when it is installed: a player's own Expressway, else its
-- Barlow Condensed, else Friz Quadrata. This addon loads first, so it tries
-- them itself, each on a probe, since a face that does not load leaves none.
-- Survivor UI's global font, once it is there, takes the place of all three.
local FONT = "Fonts\\FRIZQT__.TTF"
local FONT_BUMP = 0              -- Barlow Condensed reads small: one point up
local FACES = {
	{ path = "Interface\\AddOns\\SurvivorUI\\Fonts\\Expressway.ttf", mark = "expressway" },
	{ path = "Interface\\AddOns\\SurvivorUI\\Media\\BarlowCondensed-Medium.ttf", mark = "barlow", bump = 1 },
}
for index = 1, table.getn(FACES) do
	local face = FACES[index]
	local probe = UIParent:CreateFontString(nil, "OVERLAY")
	probe:SetFont(face.path, 12)
	local got = probe:GetFont()
	if got and string.find(string.lower(got), face.mark, 1, true) then
		FONT = face.path
		FONT_BUMP = face.bump or 0
		break
	end
end
local BORDER_TEXTURE = "Interface\\Tooltips\\Nameplate-Border"

-- Each kind's plate, SurvivorUI Classic's: the enemies' names a fifth smaller
-- and their bars a tenth than its first ones (Lucas, 2026-11-02). A skull over
-- the name, three of them, each meaner: our plain bone one over an elite's,
-- the horned one Survivor UI's minimap pins put on the lairs over a
-- guardian's (Art\MinimapSkull, a copy of its Art\PinLair: the plates run
-- without Survivor UI too; v3.0.56, Lucas), our infernal one over a boss's.
-- Each kind's plate raised over the rest by `rise` frame levels (Lucas: the
-- bosses in front, then the guardians, then the elites).
local KINDS = {
	normal   = { width = 81,  height = 8,  name = 8,  share = 7, color = { 0.77, 0.12, 0.12 } },
	elite    = { width = 95,  height = 9,  name = 9,  share = 7, color = { 0.12, 0.72, 0.12 },
		skull = "EliteSkull", skullSize = 14, rise = 10 },
	guardian = { width = 106, height = 10, name = 9,  share = 8, color = { 0.00, 0.44, 0.87 },
		skull = "MinimapSkull", skullSize = 19, rise = 20 },
	boss     = { width = 119, height = 11, name = 10, share = 8, color = { 0.64, 0.21, 0.93 },
		skull = "BossSkull", skullSize = 22, rise = 30 },
	final    = { width = 128, height = 11, name = 10, share = 8, color = { 1.00, 0.50, 0.00 },
		skull = "BossSkull", skullSize = 22, rise = 30 },
	-- The friends' bars 30% thinner and their names a fifth smaller, in a
	-- gold rim (Lucas, 2026-11-02): the party in the class's color (this one
	-- only with the class unknown), the pets, summons and totems in mint,
	-- apart from the elites' green.
	party    = { width = 81,  height = 5.5, name = 6.4, share = 5, rim = true, color = { 0.45, 0.78, 1.00 } },
	pet      = { width = 81,  height = 5.5, name = 6.4, share = 5, rim = true, color = { 0.30, 0.88, 0.62 } },
	totem    = { width = 81,  height = 5.5, name = 6.4, share = 5, rim = true, color = { 0.30, 0.88, 0.62 } },
}
-- A rift boss (its own kind from the game's 0.8.15) looks as a boss, on a switch of its own.
KINDS.rift = KINDS.boss
local FRIEND_KINDS = { pet = true, totem = true, party = true }
local FADE = 0.75                -- the rank and file's colors, behind the rest
-- Each enemy kind's switch (the final boss's is the bosses'), and its mark's
-- in Survivor UI's Raid marks.
local SWITCH = { normal = "normal", elite = "elite", guardian = "guardian", boss = "boss", final = "boss", rift = "rift" }
local MARKED = { elite = "elite", guardian = "guardian", boss = "boss", final = "boss", rift = "boss" }
-- The kinds as the anchors, AZS_UNITS and AZS_UnitKind name them.
local KIND_OF = { elite = "elite", guardian = "guardian", boss = "boss", finalBoss = "final", final = "final",
	riftBoss = "rift", rift = "rift", normal = "normal" }
local QUERY = { kinds = { "elite", "guardian", "boss", "finalBoss", "riftBoss" }, states = { "alive" } }
local READ_EVERY = 0.25          -- the anchors' catalog
local CLAIM_EVERY = 0.1          -- their spots on the screen
local CLAIM_LASTS = 0.6          -- a plate's claim, unclaimed since
local NEAR = 24                  -- the farthest a plate sits from its unit's feet-to-overhead line
local HOVER_RISE = 40            -- the plate under the mouse, over the others

-- The line round the bar: black, your target's gold, the one the boss bar
-- lines white. A friend's a rim of gold in its place (PlateGold), to tell
-- them from the enemies: the rim RIM of its art's height on each side, the
-- bar in its hollow.
local EDGES = { none = { 0, 0, 0 }, target = { 1, 0.82, 0 }, lit = { 1, 1, 1 } }
local RIM = 5 / 32

local function ClassColor(class)
	if SurvivorUI_ClassColor then
		local r, g, b = SurvivorUI_ClassColor(class)
		return r and { r, g, b } or nil
	end
	if class == "SHAMAN" then
		return { 0.00, 0.44, 0.87 }
	end
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return color and { color.r, color.g, color.b } or nil
end

-- A party member's class by its name (party1 to party4), nil for anyone else.
local function PartyClass(name)
	if not name then
		return nil
	end
	for index = 1, 4 do
		local unit = "party"..index
		if UnitExists(unit) and UnitName(unit) == name then
			local _, class = UnitClass(unit)
			return class or "?"
		end
	end
end

-- The five bosses of each zone.
local BOSSES = {
	-- Elwynn Forest
	"Hogger", "Mother Fang", "Rhahk'Zor", "Mr. Smite", "Edwin VanCleef",
	-- Duskwood
	"Naraxis", "Mor'Ladim", "Stitches", "Lupos", "Morbent Fel",
	-- Warsong Gulch
	"Doomguard Commander", "Mannoroth's Herald", "Varimathras", "Lord Hel'nurath", "Lord Kazzak",
	-- Arathi Basin
	"Patchwerk", "Lord Blackwood", "Baron Rivendare", "Anub'Rekhan", "Kel'Thuzad",
	-- Feralas
	"Zevrim Thornhoof", "Alzzin the Wildshaper", "Tendris Warpwood", "Immol'thar", "King Gordok",
	-- Gurubashi Arena
	"High Priestess Jeklik", "High Priest Venoxis", "Bloodlord Mandokir", "Jin'do the Hexxer", "Hakkar the Soulflayer",
	-- Alterac Valley
	"Korrak the Bloodrager", "Ivus the Forest Lord", "Lokholar the Ice Lord", "Glacius the Frozen Titan", "Azuregos",
	-- Blackrock Mountain
	"General Angerforge", "Warchief Rend Blackhand", "Emperor Dagran Thaurissan", "Majordomo Executus", "Nefarian",
	-- Gates of Ahn'Qiraj
	"Kurinnaxx", "General Rajaxx", "Princess Huhuran", "Ossirian the Unscarred", "C'Thun",
}

-- The elites of each zone's horde: the three enemies the game's own tables
-- flag as elite in every zone.
local ELITES = {
	"Kobold Taskmaster", "Gruff Swiftbite", "Bellygrub",
	"Nightbane Worgen Alpha", "Carrion Recluse", "Flesh Eating Abomination",
	"Felguard Elite", "Infernal", "Doomguard",
	"Crypt Fiend", "Bone Golem", "Death Knight Captain",
	"Gordunni Brute", "Warpwood Treant", "Ironbark Protector",
	"Gurubashi Berserker", "Zulian Crocolisk", "Gurubashi Champion",
	"Alterac Yeti Lord", "Mountain Giant", "Winterax Warlord",
	"Core Hound", "Black Drake", "Molten Giant",
	"Qiraji Champion", "Anubisath Sentinel", "Obsidian Destroyer",
}

local kindByName = {}
for index = 1, table.getn(ELITES) do
	kindByName[ELITES[index]] = "elite"
end
for index = 1, table.getn(BOSSES) do
	kindByName[BOSSES[index]] = "boss"
end

-- The elites and bosses the game lists right now, by name, rebuilt when the
-- list changes; its guardians apart, with their health, since a zone's
-- guardians are named as its elites (Elwynn's three). kindsVersion tells the
-- plates to look again.
local liveKind = {}
local bossHealth = {}             -- [unit id or name] = { hp, hpm } of each the game lists; a shared name false
local guardians = {}              -- [name] = { { id, hpm }, ... } of each one alive
local guardiansSeen = ""
local liveUpdated
local kindsVersion = 0

local function Field(entry, name, index)
	if entry[name] ~= nil then
		return entry[name]
	end
	return entry[index]
end

local function RefreshLiveKinds()
	if not AZS_UNITS or AZS_UNITS_UPDATED == liveUpdated then
		return
	end
	liveUpdated = AZS_UNITS_UPDATED
	local changed = false
	bossHealth = {}
	for index = 1, table.getn(AZS_UNITS) do
		local unit = AZS_UNITS[index]
		local name = Field(unit, "name", 3)
		local kind = Field(unit, "kind", 1)
		local health = { tonumber(Field(unit, "hp", 4)) or 0, tonumber(Field(unit, "hpm", 5)) or 0 }
		local id = Field(unit, "id", 2)
		if id then bossHealth[tostring(id)] = health end
		if name then bossHealth[name] = bossHealth[name] == nil and health or false end
		if name and kind ~= "guardian" and not kindByName[name] then
			kind = (kind == "final" or kind == "boss" or kind == "rift") and kind or "elite"
			if liveKind[name] ~= kind then
				liveKind[name] = kind
				changed = true
			end
		end
	end
	if changed then
		kindsVersion = kindsVersion + 1
	end
end

-- The guardians alive by name, with their max health: the lairs' (AZSLAIRS
-- hp and hpm, the game's 0.8.15), and any the game's list of units holds.
-- A guardian's plate shows its real max health, the lair's hpm to the point
-- (Icecrown's 疫生憎恶: the guardian 191377, its two elite namesakes 79107;
-- 189692 against 106586 in the next run; sessions 108 and 109, 2026-12-10).
local function RefreshGuardians()
	local found, seen = {}, ""
	local function Add(name, id, most)
		if name and name ~= "" and most and most > 0 then
			found[name] = found[name] or {}
			table.insert(found[name], { id = id and tostring(id), hpm = most })
			seen = seen..name..most..";"
		end
	end
	for index = 1, table.getn(AZS_LAIRS or {}) do
		local lair = AZS_LAIRS[index]
		if lair.state ~= "empty" and (tonumber(lair.id) or 0) > 0 then
			Add(lair.name, lair.id, tonumber(lair.hpm))
		end
	end
	for index = 1, table.getn(AZS_UNITS or {}) do
		local unit = AZS_UNITS[index]
		if Field(unit, "kind", 1) == "guardian" then
			Add(Field(unit, "name", 3), Field(unit, "id", 2), tonumber(Field(unit, "hpm", 5)))
		end
	end
	if seen ~= guardiansSeen then
		guardians, guardiansSeen = found, seen
		kindsVersion = kindsVersion + 1
	end
end

-- The guardian of `name` whose max health a plate's `high` is, and that
-- name's guardians; a share of 100 tells nothing.
local function GuardianOf(name, high)
	local lairs = name and guardians[name]
	if not (lairs and high and high > 1 and high ~= 100) then
		return nil, lairs
	end
	for index = 1, table.getn(lairs) do
		if math.abs(lairs[index].hpm - high) <= 1 then
			return lairs[index], lairs
		end
	end
	return nil, lairs
end

-- An enemy's kind by its name, and its max health when the client knows it
-- (most): a guardian the game lists, by its health against an elite of the
-- same name.
local function Classify(name, most)
	if not name then
		return "normal"
	end
	local named = kindByName[name] or liveKind[name]
	local guardian, lairs = GuardianOf(name, most)
	if guardian or (lairs and not named) then
		return "guardian"
	end
	return named or "normal"
end

-- Reborn's defaults: the elites', guardians', bosses' and rift bosses' plates, every other kind off.
local function ShowDefault(show)
	show.normal, show.elite, show.guardian, show.boss, show.rift = false, true, true, true, true
	show.pet, show.totem, show.party = false, false, false
end

local function Settings()
	SurvivorPlatesDB = SurvivorPlatesDB or {}
	local db = SurvivorPlatesDB
	-- The defaults: a plate on every enemy, a name only on elites, guardians and
	-- bosses. Settings saved under the earlier defaults start over once.
	if (db.defaults or 0) < 2 then
		db.important = false
		db.names = false
	end
	-- From v2.8 no plates by default: Survivor UI's boss bars show the bosses,
	-- guardians and elites. Once for everyone; whoever wants plates turns them on.
	if (db.defaults or 0) < 3 then
		db.defaults = 3
		db.hidden = true
	end
	-- Each kind on its own (v3.0.18), from what was chosen before: "only the
	-- dangerous ones" leaves the rank and file out, and the pets' plates are
	-- as /splates friends had them.
	if not db.show then
		db.show = { normal = not db.important, elite = true, guardian = true, boss = true,
			pet = db.friends == true, totem = false }
		db.friendsChosen = db.friends ~= nil
	end
	-- The companions had plates of their own for a day: the game gives them none.
	db.show.companion = nil
	-- From v3.0.53 the new plates, on once for everyone with SurvivorUI
	-- Classic's defaults (Lucas, 2026-11-02): the rank and file off; elites,
	-- guardians, bosses and every friend on; a name on every plate; a target
	-- of a kind left out without one.
	if db.defaults < 4 then
		db.defaults = 4
		db.hidden = nil
		db.show.normal = false
		db.show.elite, db.show.guardian, db.show.boss = true, true, true
		db.show.pet, db.show.totem, db.show.party = true, true, true
		db.friendsChosen = true
		db.names = true
		db.targetPlate = false
	end
	-- SurvivorUI Reborn shows no plates by default (asked by its user,
	-- 2026-12-03): the boss bars list the bosses, guardians and nearby elites.
	-- Once for everyone; whoever wants plates turns their kinds on.
	if db.defaults < 5 then
		db.defaults = 5
		ShowDefault(db.show)
		db.friendsChosen = true
	end
	-- Then the guardians' and bosses' plates on by default (asked by its user,
	-- 2026-12-08), once for everyone; the other kinds stay as chosen.
	if db.defaults < 6 then
		db.defaults = 6
		db.show.guardian, db.show.boss = true, true
	end
	-- The rift bosses' plates, a kind of their own (asked by its user,
	-- 2026-12-09), on once for everyone.
	if db.defaults < 7 then
		db.defaults = 7
		db.show.rift = true
	end
	-- The elites' plates too (asked by its user, 2026-12-09), on once for everyone.
	if db.defaults < 8 then
		db.defaults = 8
		db.show.elite = true
	end
	db.scale = db.scale or 1
	-- From v3.0.36 clicks go through the plates, as asked on Discord.
	if db.clickThrough == nil then
		db.clickThrough = true
	end
	return db
end

local overlays = {}
local visible, shownCount = {}, 0 -- the plates on the screen, this frame
local anchors, named = {}, {}    -- the anchors alive; their kinds by name
local lit, litId, litOverlay     -- the enemy to line: its name, its unit's id, its plate
local hovered                    -- the plate under the mouse
local targetName, targetKind
local plateSampleAt, plateSampleKey = 0, nil
-- Research samples of namesakes on the plates (plate_namesakes): every 3
-- seconds while two units of one name are projected, at most 60 a run.
local namesake = { at = 0, count = 0 }

-- Other addons find the plates here: the art a plate is recognized by is
-- blanked once it is skinned. Each entry has .plate and .stock.name.
SurvivorPlatesRegistry = overlays

-- A name's kind in a list; for a name two kinds share, the lesser. A plate
-- of that name no anchor claims shows in its look rather than going out:
-- two frost wyrm elites and a guardian of their name had no plates at all
-- until one was claimed (2026-12-10). The game's list of units holds only
-- the bosses, so nothing else tells the elites' kind.
local RANK = { elite = 1, guardian = 2, boss = 3, rift = 3, final = 4 }
local function Mark(list, name, kind)
	if not list[name] or (RANK[kind] or 0) < (RANK[list[name]] or 0) then
		list[name] = kind
	end
end

-- A name's kind outlasts its anchors by this many seconds: the elites' kind
-- comes from their anchors alone (the game lists only bosses), and plates
-- went out as level-up cards or the goblin treasury came (2026-12-10).
local NAMES_LAST = 30
local namesSeen = {}             -- [name] = { kind, at } of each name the anchors gave

local function ReadAnchors()
	local found, kinds, cursor = {}, {}, nil
	for page = 1, 4 do
		local ok, result = pcall(AZS_GetWorldAnchors, QUERY, cursor, 256)
		if not ok or not result or not result.entries then
			return
		end
		for index = 1, table.getn(result.entries) do
			local entry = result.entries[index]
			local kind = KIND_OF[entry.kind or ""]
			local unit = entry.unitId and tostring(entry.unitId)
			-- The anchors call any creature of a boss's rank a boss. One the
			-- game does not list (named as Blackwing Descent's Maloriak, it
			-- came with Nefarian, could not be struck and went, 2026-12-12) is
			-- the rank and file here, or its name, a listed boss's earlier in
			-- the run, would dress it as one.
			if kind == "boss" and AZS_UNITS and not bossHealth[unit or ""] then
				kind = "normal"
				if SurvivorUI_UnlistedBoss then
					SurvivorUI_UnlistedBoss(entry) -- Survivor UI records its first sight
				end
			end
			if kind and entry.name and entry.anchorId then
				table.insert(found, { id = entry.anchorId, kind = kind, name = entry.name, unit = unit })
				Mark(kinds, entry.name, kind)
			end
		end
		if not result.hasMore or not result.nextCursor then
			break
		end
		cursor = result.nextCursor
	end
	local now = GetTime()
	for name, kind in pairs(kinds) do
		namesSeen[name] = { kind = kind, at = now }
	end
	for name, seen in pairs(namesSeen) do
		if kinds[name] == nil then
			if now - seen.at < NAMES_LAST then
				kinds[name] = seen.kind
			else
				namesSeen[name] = nil
			end
		end
	end
	anchors, named = found, kinds
end

-- Whether a plate's bar holds its unit's real health rather than a share of 100.
local function RealHealth(low, high)
	return low and high and high - low ~= 100 and high > 1
end

local function EnemyKind(overlay, name, isTarget, now)
	-- A guardian's name: its plate by its max health, whatever the spots
	-- said. Its namesakes' plates stood over each other and took each
	-- other's kinds (2026-12-10); a guardian's claim on a plate of other
	-- health was an elite's.
	local guardian, lairs = GuardianOf(name, overlay.lastHigh)
	if guardian then
		overlay.claim, overlay.claimName, overlay.claimAt, overlay.unit = "guardian", name, now, guardian.id
		return "guardian", true
	elseif lairs and overlay.lastHigh and overlay.lastHigh > 1 and overlay.lastHigh ~= 100 then
		if overlay.claim == "guardian" then
			overlay.claim = nil
		end
		if overlay.keptKind == "guardian" then
			overlay.keptKind, overlay.keptName = nil, nil
		end
	end
	local claimed = overlay.claim and overlay.claimName == name and now - overlay.claimAt < CLAIM_LASTS
	-- The game names the target's kind itself: a claim that says otherwise
	-- took a namesake's plate (a guardian's, by an elite of its name).
	if claimed and isTarget and targetKind and targetKind ~= overlay.claim then
		overlay.claim, claimed = nil, false
	end
	if claimed then
		overlay.keptKind, overlay.keptName, overlay.keptHigh = overlay.claim, name, overlay.lastHigh
		return overlay.claim, true
	end
	if isTarget and targetKind then return targetKind, false end
	-- A claim missed for a moment (its spot off the screen, a plate moved by
	-- the crowd) keeps its kind while the plate keeps its name and max
	-- health; else it fell back to its name's kind, often the rank and file's,
	-- and the plate went out.
	if overlay.keptName == name and overlay.keptHigh == overlay.lastHigh then return overlay.keptKind, false end
	if name and named[name] then return named[name], false end
	return overlay.baseKind, false
end

local function Round(value)
	return value and math.floor(value * 10 + 0.5) / 10
end

-- Two frost wyrms and a guardian of their name stood over each other and all
-- three plates came out an elite's (2026-12-10): the plates, the units'
-- projected spots, the game's health of them and the target, for a sample of
-- what tells namesakes apart. Diagnostics only.
local function SampleNamesakes(open, entries, served, world, now)
	if now < namesake.at or not (SurvivorUI_RebornRecording and SurvivorUI_RebornRecording()) then
		return
	end
	local run = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId()
	if run ~= namesake.run then
		namesake.run, namesake.count = run, 0
	end
	if namesake.count >= 60 then
		return
	end
	local seen, name = {}, nil
	for index = 1, table.getn(open) do
		local anchor = open[index]
		if seen[anchor.name] then
			name = anchor.name
			break
		end
		seen[anchor.name] = true
	end
	if not name then
		return
	end
	namesake.at, namesake.count = now + 3, namesake.count + 1
	local plates, units, list = {}, {}, {}
	for each = 1, shownCount do
		local overlay = visible[each]
		if overlay.lastName == name then
			local x, y = overlay.plate:GetCenter()
			local scale = overlay.plate:GetEffectiveScale() / world
			local low, high = overlay.stock.health:GetMinMaxValues()
			table.insert(plates, { x = Round(x and x * scale), y = Round(y and y * scale), low = low, high = high,
				value = overlay.stock.health:GetValue(), alpha = Round(overlay.plate:GetAlpha()),
				claim = overlay.claimName == name and overlay.claim or nil, unit = overlay.claimName == name and overlay.unit or nil,
				kind = overlay.kind })
		end
	end
	for index = 1, table.getn(open) do
		local anchor = open[index]
		if anchor.name == name then
			local feet, head = entries[2 * index - 1] or {}, entries[2 * index] or {}
			table.insert(units, { kind = anchor.kind, unit = anchor.unit, served = served[anchor] and true or false,
				feetX = Round(feet.x), feetY = Round(feet.y), headX = Round(head.x), headY = Round(head.y),
				state = head.state, yards = Round(head.playerDistance) })
		end
	end
	for index = 1, table.getn(AZS_UNITS or {}) do
		local unit = AZS_UNITS[index]
		if unit.name == name then
			table.insert(list, { id = unit.id, kind = unit.kind, hp = unit.hp, hpm = unit.hpm })
		end
	end
	local guid = UnitExists("target") and UnitGUID and UnitGUID("target")
	SurvivorUI_RebornRecord("plate_namesakes", { name = name, plates = plates, units = units, list = list,
		spread = GetCVar and GetCVar("spreadnameplates"),
		target = guid and { unit = tostring(tonumber(string.sub(guid, -6), 16)), name = UnitName("target"),
			kind = AZS_UnitKind and AZS_UnitKind("target"), hp = UnitHealth("target"), hpm = UnitHealthMax("target") } or nil })
end

-- Each anchor claims the plate of its name nearest the line from its feet to
-- its overhead spot on the screen, one plate each, in WorldFrame's units (the
-- plates are its children). The client sets a plate somewhere on that line: at
-- the overhead spot for a man, far under it for a dragon. Reborn's client is a
-- 3.3.5a port whose plates are anonymous frames (no NAME_PLATE_UNIT_ADDED nor
-- C_NamePlate in its 0.8.15 exe), so nothing names a plate's unit.
local function Claim()
	local count = table.getn(anchors)
	if count == 0 or shownCount == 0 then
		return
	end
	local now, taken, onPlates = GetTime(), {}, {}
	local eliteAnchors, eliteMisses = 0, 0
	for each = 1, shownCount do
		onPlates[visible[each].lastName or ""] = true
	end
	local requests, open = {}, {}
	for index = 1, count do
		local anchor = anchors[index]
		if onPlates[anchor.name] and table.getn(requests) < 256 then
			table.insert(open, anchor)
			table.insert(requests, { anchorId = anchor.id, attachment = "position", offset = { x = 0, y = 0, z = 0 } })
			table.insert(requests, { anchorId = anchor.id, attachment = "overhead", offset = { x = 0, y = 0, z = 0 } })
		end
	end
	if table.getn(open) == 0 then
		return
	end
	local ok, result = pcall(AZS_ProjectWorldAnchors, requests)
	local entries = ok and result and result.entries
	if not entries then
		return
	end
	local world = WorldFrame:GetEffectiveScale()
	-- Every anchor's plates in reach, nearest pair first: an anchor taking
	-- its nearest in the list's order took a namesake's plate whose line
	-- passed by (two frost wyrms, seen 2026-12-10).
	local matches, aimed = {}, {}
	for index = 1, table.getn(open) do
		local feet, head, anchor = entries[2 * index - 1], entries[2 * index], open[index]
		if head and head.state == "onScreen" and head.x then
			if anchor.kind == "elite" then eliteAnchors = eliteAnchors + 1 end
			aimed[anchor] = true
			if not (feet and feet.state == "onScreen" and feet.x) then feet = head end
			local ax, ay = feet.x, feet.y
			local lx, ly = head.x - ax, head.y - ay
			local long = lx * lx + ly * ly
			for each = 1, shownCount do
				local overlay = visible[each]
				if overlay.lastName == anchor.name then
					local x, y = overlay.plate:GetCenter()
					if x then
						local scale = overlay.plate:GetEffectiveScale() / world
						local px, py = x * scale - ax, y * scale - ay
						local along = long > 0 and math.max(0, math.min(1, (px * lx + py * ly) / long)) or 0
						local dx, dy = px - along * lx, py - along * ly
						local far = dx * dx + dy * dy
						if far <= NEAR * NEAR then
							table.insert(matches, { anchor = anchor, overlay = overlay, far = far })
						end
					end
				end
			end
		end
	end
	table.sort(matches, function(a, b) return a.far < b.far end)
	local served = {}
	for index = 1, table.getn(matches) do
		local pair = matches[index]
		local anchor, best = pair.anchor, pair.overlay
		if not served[anchor] and not taken[best] then
			served[anchor], taken[best] = true, true
			best.claim, best.claimName, best.claimAt, best.unit = anchor.kind, anchor.name, now, anchor.unit
		end
	end
	for anchor in pairs(aimed) do
		if anchor.kind == "elite" and not served[anchor] then
			eliteMisses = eliteMisses + 1
		end
	end
	SampleNamesakes(open, entries, served, world, now)
	if now >= plateSampleAt and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
		plateSampleAt = now + 5
		local run = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId()
		local key = tostring(run).."|"..eliteAnchors.."|"..eliteMisses
		if key ~= plateSampleKey then
			plateSampleKey = key
			if eliteMisses > 0 then
				SurvivorUI_RebornRecord("elite_plate_coverage", { anchors = eliteAnchors, unmatched = eliteMisses, frames = shownCount })
			end
		end
	end
end

-- Whether a unit's plate is on the screen with its bar drawn, by its unit's
-- id (an anchor's unitId, as a string): Survivor UI's World markers leave
-- that enemy to the plate.
function SurvivorPlates_PlateShows(unit)
	local now = GetTime()
	for index = 1, shownCount do
		local overlay = visible[index]
		if overlay.unit == unit and overlay.shown and overlay.claimName == overlay.lastName
				and now - overlay.claimAt < CLAIM_LASTS then
			return true
		end
	end
	return false
end

-- The enemy Survivor UI's boss bar under the mouse is, by its name and its
-- unit's id; nil for none.
function SurvivorPlates_Light(name, id)
	lit = name
	litId = name and id and tostring(id) or nil
end

-- Three pieces of the rounded art: the left end, the middle, the right end.
local function Strip(parent, layer, art)
	local strip = {}
	for index = 1, 3 do
		strip[index] = parent:CreateTexture(nil, layer)
		strip[index]:SetTexture(art or ROUND)
	end
	strip[2]:SetTexCoord(END, 1 - END, 0, 1)
	return strip
end

local function Tint(strip, r, g, b, a)
	for index = 1, 3 do
		strip[index]:SetVertexColor(r, g, b, a)
	end
end

-- Every piece's color at the plate's own alpha: the rank and file a little
-- faded behind the rest, your target never. The client dims every plate but
-- the target's with the plate's alpha, and in this game a frame's alpha takes
-- the place of its children's, not multiplied: so the fading is in the colors.
local function Paint(overlay)
	local a, edge = overlay.fade, EDGES[overlay.edge]
	local color = overlay.color or overlay.style.color
	Tint(overlay.line, edge[1], edge[2], edge[3], a)
	-- The rim a little dull, bright on your target.
	local shine = overlay.edge == "target" and 1 or 0.85
	Tint(overlay.gold, shine, shine, shine, a)
	Tint(overlay.back, 0.06, 0.06, 0.06, a)
	Tint(overlay.fill, color[1], color[2], color[3], a)
	overlay.name:SetTextColor(1, 1, 1, a)
	overlay.share:SetTextColor(1, 1, 1, a)
	overlay.skull:SetVertexColor(1, 1, 1, a)
	overlay.painted = true
end

local function Piece(piece, holder, left, width, height, from, to)
	if width < 0.5 then
		piece:Hide()
		return
	end
	piece:ClearAllPoints()
	piece:SetPoint("LEFT", holder, "LEFT", left, 0)
	piece:SetWidth(width)
	piece:SetHeight(height)
	if from then
		piece:SetTexCoord(from, to, 0, 1)
	end
	piece:Show()
end

-- A strip `width` across and `height` tall, `left` from its holder's left
-- edge, drawn `filled` across from its left: the ends as the art has them, a
-- fill short of the right end cut square.
local function Lay(strip, holder, left, width, height, filled)
	local cap = math.min(height, width) / 2
	local first = math.min(filled, cap)
	local middle = math.min(math.max(filled - cap, 0), width - 2 * cap)
	local last = math.max(filled - (width - cap), 0)
	Piece(strip[1], holder, left, first, height, 0, END * first / cap)
	Piece(strip[2], holder, left + cap, middle, height)
	Piece(strip[3], holder, left + width - cap, last, height, 1 - END, 1 - END + END * last / cap)
end

-- Debuffs on the target's plate, with their stacks. The 1.12 client only tells
-- an addon about the debuffs of a unit it can name, and of all the plates on
-- screen only the target's can be told apart (it alone keeps full alpha).
-- On an elite, a guardian or a boss they sit inside its bar instead, small,
-- left to right, clear of the health's share (Lucas, 2026-11-03): a
-- guardian's and a boss's from the game by its unit's id (AZS_GetDebuffs, as
-- Survivor UI's boss bars read them), whether it is your target or not; an
-- elite's while it is your target or under the mouse.
local PLATE_DEBUFFS = 8
local DEBUFF_SIZE = 15
local INSIDE_KINDS = { elite = true, guardian = true, boss = true, final = true, rift = true }
local BOSS_KINDS = { boss = true, final = true, rift = true }
local INSIDE_EVERY = 0.2
local INSIDE_ROOM = 24          -- the health's share, at the bar's right end

-- The bosses' plates over the guardians', theirs over the elites', and those
-- over the rest: in a crowd the plate that matters is in front; the one under
-- the mouse over them all. The game draws every frame by its own strata and
-- level, and a frame's level does not carry down to its children, so each one
-- is raised.
local function Raise(overlay)
	local rise = overlay.level + (overlay.style.rise or 0) + (overlay == hovered and HOVER_RISE or 0)
	overlay.plate:SetFrameLevel(rise)
	overlay:SetFrameLevel(rise + 1)
	overlay.bar:SetFrameLevel(rise + 2)
	local icons = overlay.debuffs
	if icons then
		for index = 1, PLATE_DEBUFFS do
			if icons[index] then
				icons[index]:SetFrameLevel(rise + 3)
			end
		end
	end
end

-- The soft glow round the bar of the plate under the mouse, as far out as
-- the bar is tall (the art's hollow is half its height).
local function Glow(overlay, on)
	if on then
		local width, height = overlay.width, overlay.height
		Lay(overlay.glow, overlay.bar, -height / 2, width + height, height * 2, width + height)
	else
		for index = 1, 3 do
			overlay.glow[index]:Hide()
		end
	end
end

-- The client's raid icon and the mark Survivor UI draws, left of the bar, as
-- tall as the bar and a little more. The client sets its icon's anchor again
-- when the window changes size, so it is put back each time a mark shows.
local function PlaceMarks(overlay)
	local size = math.max(14, (overlay.style.height + 8) * Settings().scale)
	local raid = overlay.stock.raid
	if raid then
		raid:ClearAllPoints()
		raid:SetPoint("RIGHT", overlay.bar, "LEFT", -3, 0)
		raid:SetWidth(size)
		raid:SetHeight(size)
	end
	overlay.mark:SetWidth(size)
	overlay.mark:SetHeight(size)
end

local function Dress(overlay, kind)
	local style = KINDS[kind]
	local settings = Settings()
	local scale = settings.scale
	local width, height = style.width * scale, style.height * scale
	overlay.kind, overlay.style = kind, style
	overlay.width, overlay.height = width, height
	overlay.bar:SetWidth(width)
	overlay.bar:SetHeight(height)
	local face = SurvivorUI_FONT or FONT
	overlay.name:SetFont(face, style.name * scale + FONT_BUMP, "OUTLINE")
	if style.rim then
		local tall = height / (1 - 2 * RIM)
		local out = (tall - height) / 2
		Lay(overlay.gold, overlay.bar, -out, width + 2 * out, tall, width + 2 * out)
		Lay(overlay.line, overlay.bar, -1, width + 2, height + 2, 0)
	else
		Lay(overlay.gold, overlay.bar, 0, width, height, 0)
		Lay(overlay.line, overlay.bar, -1, width + 2, height + 2, width + 2)
	end
	Lay(overlay.back, overlay.bar, 0, width, height, width)
	-- In the bar's middle up and down: the digits sit low in their line, an
	-- eighth of the font's size (seen 2026-11-02, the friends' thin bars).
	local share = style.share * scale + FONT_BUMP
	overlay.share:SetFont(face, share, "OUTLINE")
	overlay.share:ClearAllPoints()
	overlay.share:SetPoint("RIGHT", overlay.bar, "RIGHT", -3 * scale, share * 0.12)
	overlay.named = settings.names or kind ~= "normal"
	if overlay.named then
		overlay.name:Show()
	else
		overlay.name:Hide()
	end
	if style.skull and overlay.named then
		local size = style.skullSize * scale
		overlay.skull:SetTexture(ART..style.skull)
		overlay.skull:SetWidth(size)
		overlay.skull:SetHeight(size)
		overlay.skull:Show()
	else
		overlay.skull:Hide()
	end
	Raise(overlay)
	Glow(overlay, overlay == hovered)
	PlaceMarks(overlay)
	overlay.across, overlay.percent, overlay.painted = nil, nil, nil
end

local function DebuffIcon(overlay, index)
	local icons = overlay.debuffs
	local icon = icons[index]
	if icon then
		return icon
	end
	icon = CreateFrame("Frame", nil, overlay.bar)
	icon:SetFrameLevel(overlay.bar:GetFrameLevel() + 1)
	icon.edge = icon:CreateTexture(nil, "BACKGROUND")
	icon.edge:SetTexture(FLAT)
	icon.edge:SetVertexColor(0, 0, 0, 1)
	icon.texture = icon:CreateTexture(nil, "ARTWORK")
	icon.texture:SetAllPoints(icon)
	icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon.count = icon:CreateFontString(nil, "OVERLAY")
	icons[index] = icon
	return icon
end

-- An icon's size, edge and stacks: over the plate (15, its stacks 9) or inside.
local function SizeIcon(icon, size, edge, font)
	if icon.size == size then
		return
	end
	icon.size = size
	icon:SetWidth(size)
	icon:SetHeight(size)
	icon.edge:ClearAllPoints()
	icon.edge:SetPoint("TOPLEFT", icon, "TOPLEFT", -edge, edge)
	icon.edge:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", edge, -edge)
	icon.count:SetFont(SurvivorUI_FONT or FONT, font, "OUTLINE")
	icon.count:ClearAllPoints()
	icon.count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", edge == 1 and 1 or 2, -1)
end

local function DebuffArt(art)
	art = art or ""
	if art ~= "" and not string.find(art, "\\", 1, true) then
		art = "Interface\\Icons\\"..art
	end
	return art ~= "" and art or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function InsideList(overlay, isTarget)
	if overlay.kind ~= "elite" and overlay.unit and overlay.claimName == overlay.lastName and AZS_GetDebuffs then
		local ok, list = pcall(AZS_GetDebuffs, tonumber(overlay.unit) or overlay.unit)
		if ok and type(list) == "table" then
			return list
		end
	end
	local token
	if isTarget then
		token = "target"
	elseif UnitExists("mouseover") and UnitName("mouseover") == overlay.lastName then
		token = "mouseover"
	end
	local list = {}
	if token then
		for index = 1, PLATE_DEBUFFS do
			local texture, count = UnitDebuff(token, index)
			if not texture then
				break
			end
			list[index] = { icon = texture, stacks = count }
		end
	end
	return list
end

local function UpdateInside(overlay, isTarget, settings)
	local now = GetTime()
	if overlay.insideAt and now - overlay.insideAt < INSIDE_EVERY then
		return
	end
	overlay.insideAt = now
	overlay.debuffs = overlay.debuffs or {}
	overlay.debuffsShown = true
	local size = overlay.height - 1
	local font = math.max(6, math.floor(7 * settings.scale + 0.5))
	local room = math.min(PLATE_DEBUFFS, math.floor((overlay.width - INSIDE_ROOM * settings.scale - 2) / (size + 1)))
	local list = InsideList(overlay, isTarget)
	local count = math.max(0, math.min(room, table.getn(list)))
	for index = 1, count do
		local debuff = list[index]
		local icon = DebuffIcon(overlay, index)
		SizeIcon(icon, size, 0.5, font)
		icon:ClearAllPoints()
		icon:SetPoint("LEFT", overlay.bar, "LEFT", 2 + (index - 1) * (size + 1), 0)
		icon.texture:SetTexture(DebuffArt(debuff.icon))
		local stacks = tonumber(debuff.stacks) or 0
		icon.count:SetText(stacks > 1 and stacks or "")
		icon:Show()
	end
	for index = count + 1, PLATE_DEBUFFS do
		if overlay.debuffs[index] then
			overlay.debuffs[index]:Hide()
		end
	end
end

local function UpdatePlateDebuffs(overlay, isTarget, settings)
	local icons = overlay.debuffs
	local inside = settings.insideDebuffs ~= false and INSIDE_KINDS[overlay.kind]
	if inside ~= overlay.inside then
		overlay.inside, overlay.insideAt = inside, nil
	end
	if inside then
		UpdateInside(overlay, isTarget, settings)
		return
	end
	if not isTarget then
		if icons and overlay.debuffsShown then
			for index = 1, PLATE_DEBUFFS do
				if icons[index] then
					icons[index]:Hide()
				end
			end
			overlay.debuffsShown = nil
		end
		return
	end

	if not icons then
		icons = {}
		overlay.debuffs = icons
	end
	overlay.debuffsShown = true

	-- Over the name and its skull.
	local style, scale = overlay.style, settings.scale
	local lift = 4
	if overlay.named then
		lift = lift + style.name * scale + 3
		if style.skull then
			lift = lift + style.skullSize * scale
		end
	end
	for index = 1, PLATE_DEBUFFS do
		local texture, count = UnitDebuff("target", index)
		local icon = icons[index]
		if texture and index <= 6 then
			icon = DebuffIcon(overlay, index)
			SizeIcon(icon, DEBUFF_SIZE, 1, 9 + FONT_BUMP)
			icon:ClearAllPoints()
			icon:SetPoint("BOTTOMLEFT", overlay.bar, "TOPLEFT", (index - 1) * (DEBUFF_SIZE + 2), lift)
			icon.texture:SetTexture(texture)
			icon.count:SetText(count and count > 1 and count or "")
			icon:Show()
		elseif icon then
			icon:Hide()
		end
	end
end

-- Crowd control (Cheef, 2026-11-06): an enemy stunned, rooted, slowed or
-- feared, which the game's "Vs Controlled" damage and the PvP set's bonus
-- hit harder. The game puts each on the enemy as a debuff (read in its
-- 0.141): known by its icon, or on a guardian's and a boss's by the spell
-- the game names. Like the debuffs, only where the client tells them: your
-- target, the enemy under the mouse, every guardian and boss.
local CC_ICONS = {
	-- Stuns.
	spell_holy_sealofmight = true, ability_rogue_kidneyshot = true, ability_gouge = true, ability_warstomp = true,
	ability_thunderbolt = true, spell_frost_stun = true, ability_coldblood = true,
	-- Roots and freezes.
	spell_nature_stranglevines = true, spell_frost_frostnova = true, spell_frost_chainsofice = true,
	-- Slows.
	spell_frost_frostbolt02 = true, spell_frost_frostshock = true, spell_frost_glacier = true,
	spell_frost_freezingbreath = true, ability_rogue_trip = true,
	-- Fears.
	spell_shadow_psychicscream = true, spell_shadow_possession = true, spell_shadow_deathcoil = true,
}
-- AZS_GetDebuffs names a spell by its id (Frost Nova 122, seen 2026-11-08)
-- and its name.
local CC_SPELLS = {
	[853] = true, [408] = true, [1776] = true, [20549] = true, [339] = true, [122] = true, [5116] = true,
	[8056] = true, [116] = true, [120] = true, [13810] = true, [5782] = true, [8122] = true, [6789] = true,
	["hammer of justice"] = true, ["kidney shot"] = true, ["gouge"] = true, ["war stomp"] = true,
	["entangling roots"] = true, ["frost nova"] = true, ["concussive shot"] = true, ["frost shock"] = true,
	["frostbolt"] = true, ["cone of cold"] = true, ["frost trap aura"] = true, ["fear"] = true,
	["psychic scream"] = true, ["death coil"] = true,
}
local CC_COLOR = { 0.45, 0.82, 1 }
local CC_EVERY = 0.2

-- The icons the game gives those spells, as Survivor UI's meter has them
-- (SurvivorUI_MeterIcon, from the build's buttons once the spell is picked),
-- looked at every few seconds: a debuff wears its spell's icon.
local ccIconsAt = -10
local function LearnIcons()
	if not SurvivorUI_MeterIcon or GetTime() - ccIconsAt < 5 then
		return
	end
	ccIconsAt = GetTime()
	for name in pairs(CC_SPELLS) do
		if type(name) == "string" then
			local title = string.gsub(name, "(%a)(%a*)", function(a, b) return string.upper(a)..b end)
			local ok, icon = pcall(SurvivorUI_MeterIcon, title)
			if ok and icon then
				local _, _, file = string.find(string.lower(tostring(icon)), "([^\\]+)$")
				if file and file ~= "inv_misc_questionmark" then
					CC_ICONS[file] = true
				end
			end
		end
	end
end

local function IsCC(icon, spell, name)
	LearnIcons()
	if (spell and CC_SPELLS[tonumber(spell) or 0]) or (name and CC_SPELLS[string.lower(SurvivorUI_English and SurvivorUI_English(tostring(name)) or tostring(name))]) then
		return true
	end
	if not icon then
		return false
	end
	local _, _, file = string.find(string.lower(tostring(icon)), "([^\\]+)$")
	return file and CC_ICONS[file] or false
end

local function Controlled(overlay, isTarget)
	if overlay.kind ~= "elite" and INSIDE_KINDS[overlay.kind] and overlay.unit and overlay.claimName == overlay.lastName and AZS_GetDebuffs then
		local ok, list = pcall(AZS_GetDebuffs, tonumber(overlay.unit) or overlay.unit)
		if ok and type(list) == "table" then
			for index = 1, table.getn(list) do
				if IsCC(list[index].icon, list[index].spell, list[index].name) then
					return true
				end
			end
			return false
		end
	end
	local token
	if isTarget then
		token = "target"
	elseif UnitExists("mouseover") and UnitName("mouseover") == overlay.lastName then
		token = "mouseover"
	end
	if not token then
		return false
	end
	for index = 1, 16 do
		local texture = UnitDebuff(token, index)
		if not texture then
			return false
		end
		if IsCC(texture) then
			return true
		end
	end
	return false
end

local function UpdateCC(overlay, isTarget, settings)
	if settings.ccMark == false or FRIEND_KINDS[overlay.kind] then
		if overlay.ccShown then
			overlay.ccShown = nil
			overlay.cc:Hide()
		end
		return
	end
	local now = GetTime()
	if overlay.ccAt and now - overlay.ccAt < CC_EVERY then
		return
	end
	overlay.ccAt = now
	local on = Controlled(overlay, isTarget)
	if on then
		local size = math.max(7, math.floor(overlay.style.share * settings.scale + FONT_BUMP + 0.5))
		if overlay.ccSize ~= size then
			overlay.ccSize = size
			overlay.cc:SetFont(SurvivorUI_FONT or FONT, size, "OUTLINE")
			overlay.cc:SetText(SurvivorUI_T and SurvivorUI_T("CC") or "CC")
		end
		overlay.cc:Show()
	else
		overlay.cc:Hide()
	end
	overlay.ccShown = on or nil
end

-- A friend's plate, told by the color the client gives its stock bar: green
-- for a friendly creature (seen 2026-10-20: the warlock's demons, 0 1 0; the
-- enemies 1 0 0), blue for a friendly player.
local function IsFriend(stock)
	local r, g, b = stock.health:GetStatusBarColor()
	return r and g and b and r < 0.2 and (g > 0.8 or b > 0.8)
end

-- A name in English, the game in any language (Survivor UI's, when there).
local function English(name)
	return SurvivorUI_English and SurvivorUI_English(name) or name
end

-- A friend's kind: a member of the party (a co-op run's), a totem (the game
-- names every one plainly "Totem", seen 2026-10-20; "Searing Totem" too,
-- should it name them), or (all the rest) a pet or summon.
local function FriendKind(name)
	if PartyClass(name) then
		return "party"
	end
	local english = English(name or "")
	if english == "Totem" or string.find(english, " Totem$") then
		return "totem"
	end
	return "pet"
end

local function Update(overlay, settings, hasTarget, now)
	local stock = overlay.stock

	-- The client fills a plate in over a frame or two as it hands it to
	-- another unit: its name, then its bar's color and health. So the kind is
	-- read again whenever any of them changes, not the name alone: a totem
	-- read while its bar was still the last enemy's red stayed an enemy (and
	-- hidden with the rank and file), until the game's list of units changed.
	local name = stock.name:GetText()
	local low, high = stock.health:GetMinMaxValues()
	local friend = IsFriend(stock) and true or false
	if name ~= overlay.lastName or friend ~= overlay.lastFriend or high ~= overlay.lastHigh
		or overlay.kindsVersion ~= kindsVersion then
		overlay.lastName, overlay.lastFriend, overlay.lastHigh = name, friend, high
		overlay.kindsVersion = kindsVersion
		overlay.name:SetText(name)
		local known = RealHealth(low, high)
		overlay.baseKind = friend and FriendKind(name) or Classify(name, known and high or nil)
		overlay.color = overlay.baseKind == "party" and ClassColor(PartyClass(name)) or nil
		overlay.painted = nil
	end

	-- The target's plate: the one at full alpha, the others dimmed. With the
	-- target out of the plates' reach the client leaves them all at full
	-- alpha (seen 2026-11-02), so it takes being the only one, and its name.
	local isTarget = hasTarget and overlay.plate:GetAlpha() == 1 and name == targetName
	-- An enemy's kind: its anchor's, else the target's as the game tells it,
	-- else its name's.
	local kind, sure = overlay.baseKind, false
	if not FRIEND_KINDS[kind] then
		kind, sure = EnemyKind(overlay, name, isTarget, now)
	end
	if kind ~= overlay.kind then
		Dress(overlay, kind)
	end

	-- A kind left out goes without its bar; an enemy's still shows as the
	-- target if asked, and always as the one the boss bar under the mouse lines.
	local switch = SWITCH[kind]
	local shown
	if switch then
		shown = settings.show[switch] or overlay == litOverlay or (isTarget and settings.targetPlate ~= false)
	else
		shown = settings.show[kind]
	end
	shown = shown and true or false
	if shown ~= overlay.shown then
		overlay.shown = shown
		if shown then
			overlay.bar:Show()
		else
			overlay.bar:Hide()
		end
		if stock.raid then
			stock.raid:SetAlpha(shown and 1 or 0)
		end
	end
	if not shown then
		return
	end

	-- A boss's health as the game's list of units (the boss bars') has it:
	-- Deathwing's plate stood at twice the share of his (seen 2026-12-09).
	local game = BOSS_KINDS[kind] and (sure and bossHealth[overlay.unit] or bossHealth[name])
	local share = 0
	if game and game[2] > 0 then
		share = math.max(0, math.min(1, game[1] / game[2]))
	elseif low and high and high > low then
		share = math.max(0, math.min(1, (stock.health:GetValue() - low) / (high - low)))
	end
	local across = math.floor(share * overlay.width * 2 + 0.5) / 2
	if across ~= overlay.across then
		overlay.across = across
		Lay(overlay.fill, overlay.bar, 0, overlay.width, overlay.height, across)
	end
	local percent = math.floor(share * 100 + 0.5)
	if percent == 0 and share > 0 then
		percent = 1
	end
	if percent ~= overlay.percent then
		overlay.percent = percent
		overlay.share:SetText(percent.."%")
	end

	local edge = (overlay == litOverlay and "lit") or (isTarget and "target") or "none"
	local fade = (kind == "normal" and not isTarget and overlay ~= litOverlay) and FADE or 1
	if edge ~= overlay.edge or fade ~= overlay.fade or not overlay.painted then
		overlay.edge, overlay.fade = edge, fade
		Paint(overlay)
	end

	local marked = stock.raid and stock.raid:IsShown() and true or false
	if marked and not overlay.marked then
		PlaceMarks(overlay)
	end
	overlay.marked = marked
	-- The mark Survivor UI draws on this kind, on a plate its anchor claimed
	-- (its World markers leave that enemy to the plate then), unless the
	-- client's own shows.
	local drawn = sure and not marked and MARKED[kind] and SurvivorUI_MarksDrawn and SurvivorUI_MarksDrawn()
		and SurvivorUI_AutoMarkOn(MARKED[kind]) and SurvivorUI_AutoMarkIcon(MARKED[kind]) or nil
	if drawn ~= overlay.drawn then
		overlay.drawn = drawn
		if drawn and SurvivorUI_SetRaidMarkTexture then
			SurvivorUI_SetRaidMarkTexture(overlay.mark, drawn)
			overlay.mark:Show()
		else
			overlay.mark:Hide()
		end
	end
	UpdatePlateDebuffs(overlay, isTarget, settings)
	UpdateCC(overlay, isTarget, settings)
end

local function IsNameplate(frame)
	local region = frame:GetRegions()
	return region and region.GetObjectType and region:GetObjectType() == "Texture"
		and region:GetTexture() == BORDER_TEXTURE
end

local function Blank(object)
	local kind = object:GetObjectType()
	if kind == "Texture" then
		object:SetTexture("")
		object:SetTexCoord(0, 0, 0, 0)
	elseif kind == "FontString" then
		object:SetWidth(0.001)
	end
end

local BuildOverlay

local function SkinPlate(plate)
	local stock = {}
	stock.health = plate:GetChildren()
	if not stock.health or not stock.health.GetMinMaxValues then
		return
	end

	-- Stock regions: border, glow, name, level, level icon, raid icon. The two
	-- font strings come in that order; the raid icon is the last texture, kept.
	local regions = { plate:GetRegions() }
	local count = table.getn(regions)
	if count > 0 and regions[count]:GetObjectType() == "Texture" then
		stock.raid = regions[count]
	end
	for index = 1, count do
		local region = regions[index]
		if region:GetObjectType() == "FontString" then
			if not stock.name then
				stock.name = region
			else
				stock.level = region
			end
			Blank(region)
		elseif index < count then
			Blank(region)
		end
	end
	if not stock.name then
		return
	end
	stock.health:SetStatusBarTexture("")
	local overlay = BuildOverlay(plate, stock)
	plate.survivorOverlay = overlay
	table.insert(overlays, overlay)
end

-- A plate's look on `plate`, a client plate or a frame of ours (a pinned
-- plate): its bar, name, share, skull and marks, dressed as the rank and file.
BuildOverlay = function(plate, stock)
	local overlay = CreateFrame("Frame", nil, plate)
	overlay:SetAllPoints(plate)
	overlay.plate = plate
	overlay.stock = stock
	overlay.level = plate:GetFrameLevel()

	overlay.bar = CreateFrame("Frame", nil, overlay)
	overlay.bar:SetPoint("CENTER", overlay, "CENTER", 0, -4)
	overlay.line = Strip(overlay.bar, "BACKGROUND")
	overlay.back = Strip(overlay.bar, "BORDER")
	overlay.fill = Strip(overlay.bar, "ARTWORK")
	-- Under the bar (on the frame below it), its light added
	-- (make_plate_glow.py --plates).
	overlay.glow = Strip(overlay, "BACKGROUND", ART.."PlateGlow")
	for index = 1, 3 do
		overlay.glow[index]:SetBlendMode("ADD")
		overlay.glow[index]:SetVertexColor(1, 0.92, 0.70, 0.9)
		overlay.glow[index]:Hide()
	end
	-- Over the bar's edge, the bar in its hollow (make_plate_gold.py --plates).
	overlay.gold = Strip(overlay.bar, "OVERLAY", ART.."PlateGold")

	overlay.name = overlay.bar:CreateFontString(nil, "OVERLAY")
	overlay.name:SetPoint("BOTTOM", overlay.bar, "TOP", 0, 2)
	overlay.share = overlay.bar:CreateFontString(nil, "OVERLAY")
	overlay.share:SetShadowOffset(0, 0)
	overlay.skull = overlay.bar:CreateTexture(nil, "OVERLAY")
	overlay.skull:SetPoint("BOTTOM", overlay.name, "TOP", 0, 0)
	overlay.skull:Hide()
	-- The mark Survivor UI draws, where the client's raid icon goes.
	overlay.mark = overlay.bar:CreateTexture(nil, "OVERLAY")
	overlay.mark:SetPoint("RIGHT", overlay.bar, "LEFT", -3, 0)
	overlay.mark:Hide()
	-- "CC" right of the bar while the enemy is stunned, rooted, slowed or feared.
	overlay.cc = overlay.bar:CreateFontString(nil, "OVERLAY")
	overlay.cc:SetPoint("LEFT", overlay.bar, "RIGHT", 3, 0)
	overlay.cc:SetTextColor(CC_COLOR[1], CC_COLOR[2], CC_COLOR[3])
	overlay.cc:Hide()

	overlay.shown, overlay.edge, overlay.fade, overlay.claimAt = true, "none", 1, 0
	Dress(overlay, "normal")
	return overlay
end

-- The plate to line: the one its unit's anchor claimed, else the first of
-- its name.
local function Lit()
	if not lit then
		return nil
	end
	local first
	for index = 1, shownCount do
		local overlay = visible[index]
		if litId and overlay.unit == litId and overlay.claimName == overlay.lastName then
			return overlay
		end
		if not first and overlay.lastName == lit then
			first = overlay
		end
	end
	return first
end

-- The plate under the mouse, read by hand: with clicks going through the plates
-- none of them hears it. The nearest to the mouse, of those with their bar
-- drawn whose bar or name it is on; none with the mouse on a window. Asked 20
-- times a second.
local hoverWait = 0

local function PlateUnderMouse()
	local focus = GetMouseFocus and GetMouseFocus()
	if focus and focus ~= WorldFrame and not focus.survivorOverlay then
		return nil
	end
	local x, y = GetCursorPosition()
	local best, bestGap
	for index = 1, shownCount do
		local overlay = visible[index]
		if overlay.shown then
			local scale = overlay.bar:GetEffectiveScale()
			local atX, atY = x / scale, y / scale
			local left, right = overlay.bar:GetLeft(), overlay.bar:GetRight()
			local bottom, top = overlay.bar:GetBottom(), overlay.bar:GetTop()
			if left and bottom then
				if overlay.named then
					top = overlay.name:GetTop() or top
				end
				if atX >= left - 2 and atX <= right + 2 and atY >= bottom - 2 and atY <= top + 2 then
					local gap = math.abs(atX - (left + right) / 2) + math.abs(atY - (top + bottom) / 2)
					if not bestGap or gap < bestGap then
						best, bestGap = overlay, gap
					end
				end
			end
		end
	end
	return best
end

local function SetHovered(overlay)
	if overlay == hovered then
		return
	end
	local was = hovered
	hovered = overlay
	if was then
		Glow(was, false)
		Raise(was)
		if Settings().clickThrough then
			was.plate:EnableMouse(false)
		end
	end
	if overlay then
		Glow(overlay, true)
		Raise(overlay)
		overlay.plate:EnableMouse(true)
	end
end

-- The game's Nameplate Layout (its 0.131): nil on a game without it.
local function Layout()
	local known, value = pcall(GetCVar, "nameplateLayout")
	return known and value or nil
end

function SurvivorPlates_Overlapping()
	return Layout() == "overlap"
end

function SurvivorPlates_LayoutThere()
	return Layout() ~= nil
end

function SurvivorPlates_SetOverlapping(on)
	if Layout() then
		SetCVar("nameplateLayout", on and "overlap" or "stack")
	end
end

-- New plates only ever get appended to WorldFrame's children.
local scanned = 0
local partyCount = 0
local readWait, claimWait = READ_EVERY, CLAIM_EVERY
local scanner = CreateFrame("Frame")
scanner:SetScript("OnUpdate", function()
	RefreshLiveKinds()
	RefreshGuardians()

	-- The party changed (a friend joined or left): every plate looks again, a
	-- friend's plate read before the party knew them was a pet's.
	local members = GetNumPartyMembers and GetNumPartyMembers() or 0
	if members ~= partyCount then
		partyCount = members
		kindsVersion = kindsVersion + 1
	end

	local count = WorldFrame:GetNumChildren()
	if count ~= scanned then
		local children = { WorldFrame:GetChildren() }
		for index = scanned + 1, count do
			local child = children[index]
			if child and IsNameplate(child) then
				SkinPlate(child)
			end
		end
		scanned = count
	end

	shownCount = 0
	local bright = 0
	for index = 1, table.getn(overlays) do
		local plate = overlays[index].plate
		if plate:IsVisible() then
			shownCount = shownCount + 1
			visible[shownCount] = overlays[index]
			if plate:GetAlpha() == 1 then
				bright = bright + 1
			end
		end
	end
	if AZS_GetWorldAnchors and AZS_ProjectWorldAnchors then
		readWait = readWait + arg1
		if readWait >= READ_EVERY then
			readWait = 0
			ReadAnchors()
		end
		claimWait = claimWait + arg1
		if claimWait >= CLAIM_EVERY then
			claimWait = 0
			Claim()
		end
	end
	local hasTarget = UnitExists("target") and bright == 1
	targetName = hasTarget and UnitName("target") or nil
	targetKind = hasTarget and AZS_UnitKind and KIND_OF[AZS_UnitKind("target") or ""] or nil
	litOverlay = Lit()
	local settings, now = Settings(), GetTime()
	for index = 1, shownCount do
		Update(visible[index], settings, hasTarget, now)
	end

	hoverWait = hoverWait + arg1
	if hoverWait >= 0.05 then
		hoverWait = 0
		SetHovered(PlateUnderMouse())
	end
end)

-- The elites whose plates are up, in their plates' order, for Survivor UI's
-- boss bars in Reborn, whose game sends no elite health: hp and hpm where the
-- plate holds the real health, else only its share.
function SurvivorPlates_Elites()
	local list = {}
	for index = 1, shownCount do
		local overlay = visible[index]
		local stock = overlay.stock
		local low, high = stock.health:GetMinMaxValues()
		if overlay.kind == "elite" and low and high and high > low then
			local name = stock.name:GetText()
			local value = stock.health:GetValue() - low
			local real = RealHealth(low, high)
			table.insert(list, { kind = "elite", name = name, order = index, share = value / (high - low),
				id = overlay.claimName == name and overlay.unit or nil,
				hp = real and value or nil, hpm = real and high - low or nil })
		end
	end
	return list
end

-- Whether any kind of the enemies' (friends false) or the friends' is on.
local function AnyShown(friends)
	for kind, on in pairs(Settings().show) do
		if on and (FRIEND_KINDS[kind] == true) == friends then
			return true
		end
	end
	return false
end

-- The client's enemy plates wanted: while any enemy kind is on; with every
-- one off, while an enemy is your target and Your target always is on, so
-- its plate is there to show (the rest stay hidden, their kinds being off).
-- None for whoever chose no plates at all, /splates none.
local function EnemiesWanted()
	local settings = Settings()
	if settings.hidden then
		return false
	end
	if AnyShown(false) or (SurvivorUI_BossBarsWantElites and SurvivorUI_BossBarsWantElites()) then
		return true
	end
	return settings.targetPlate ~= false and UnitExists("target") and UnitCanAttack("player", "target") and true or false
end

-- The client's enemy plates as wanted; its friendly plates while any
-- friend's is, and left as the game has them until one was chosen.
local function ApplyShown()
	local settings = Settings()
	if not EnemiesWanted() then
		HideNameplates()
		NAMEPLATES_ON = nil
	else
		ShowNameplates()
		NAMEPLATES_ON = 1
	end
	if not settings.hidden and AnyShown(true) and ShowFriendNameplates then
		ShowFriendNameplates()
		FRIENDNAMEPLATES_ON = 1
	elseif settings.friendsChosen and HideFriendNameplates then
		HideFriendNameplates()
		FRIENDNAMEPLATES_ON = nil
	end
end

-- A large enemy's plate stood over the top of the screen (Festergut's: the
-- camera had to go far up to see it, 2026-12-10). While such an enemy's feet
-- are on the screen, its overhead spot over the top and no plate of its name
-- shows, its plate is pinned to the top edge over it, in its kind's look,
-- with the game's health (the bosses' list, a guardian's lair). Every frame,
-- after the camera (the anchor API's frame handler), so it does not trail.
local PIN_KINDS = { boss = true, final = true, rift = true, guardian = true }
local PIN_TOP, PIN_MOST = 70, 4  -- the pins' middle under the top edge, in UIParent units; how many
local pins = {}

local function PinShare(anchor)
	local game = bossHealth[anchor.unit or ""] or bossHealth[anchor.name]
	if game and game[2] > 0 then
		return game[1] / game[2]
	end
	for index = 1, table.getn(AZS_LAIRS or {}) do
		local lair = AZS_LAIRS[index]
		local most = tonumber(lair.hpm) or 0
		if tostring(lair.id) == anchor.unit and most > 0 then
			return (tonumber(lair.hp) or 0) / most
		end
	end
end

local function PlacePins()
	local settings, wanted, requests = Settings(), {}, {}
	if not settings.hidden then
		local onPlates = {}
		for index = 1, shownCount do
			if visible[index].shown then
				onPlates[visible[index].lastName or ""] = true
			end
		end
		for index = 1, table.getn(anchors) do
			local anchor = anchors[index]
			if PIN_KINDS[anchor.kind] and not onPlates[anchor.name] and settings.show[SWITCH[anchor.kind]]
					and table.getn(wanted) < PIN_MOST then
				table.insert(wanted, anchor)
				table.insert(requests, { anchorId = anchor.id, attachment = "position", offset = { x = 0, y = 0, z = 0 } })
				table.insert(requests, { anchorId = anchor.id, attachment = "overhead", offset = { x = 0, y = 0, z = 0 } })
			end
		end
	end
	local placed = {}
	if table.getn(requests) > 0 then
		local ok, result = pcall(AZS_ProjectWorldAnchors, requests)
		local entries = ok and result and result.entries or {}
		local ratio = WorldFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local top = UIParent:GetHeight()
		for index = 1, table.getn(wanted) do
			local feet, head = entries[2 * index - 1], entries[2 * index]
			local over = head and (head.state ~= "onScreen" or not head.x or head.y * ratio > top)
			if feet and feet.state == "onScreen" and feet.x and over then
				table.insert(placed, { anchor = wanted[index], x = (head.x or feet.x) * ratio })
			end
		end
	end
	table.sort(placed, function(a, b) return a.x < b.x end)
	local right, width = nil, UIParent:GetWidth()
	for index = 1, table.getn(placed) do
		local anchor, pin = placed[index].anchor, pins[index]
		if not pin then
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:SetWidth(1)
			holder:SetHeight(1)
			holder:SetFrameStrata("LOW")
			pin = BuildOverlay(holder, {})
			pins[index] = pin
		end
		if pin.kind ~= anchor.kind then
			Dress(pin, anchor.kind)
		end
		-- Side by side when two stand close, inside the screen.
		local half = pin.width / 2 + 4
		local x = math.max(half, math.min(width - half, placed[index].x))
		if right and x - half < right then
			x = right + half
		end
		right = x + half
		pin.plate:ClearAllPoints()
		pin.plate:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, UIParent:GetHeight() - PIN_TOP)
		pin.name:SetText(anchor.name)
		local share = PinShare(anchor)
		local across = math.floor((share or 1) * pin.width * 2 + 0.5) / 2
		if across ~= pin.across then
			pin.across = across
			Lay(pin.fill, pin.bar, 0, pin.width, pin.height, across)
		end
		pin.share:SetText(share and (math.max(share > 0 and 1 or 0, math.floor(share * 100 + 0.5)) .. "%") or "")
		if not pin.painted then
			Paint(pin)
		end
		pin.plate:Show()
	end
	for index = table.getn(placed) + 1, table.getn(pins) do
		pins[index].plate:Hide()
	end
end

if AZS_RegisterWorldAnchorFrameHandler and AZS_ProjectWorldAnchors then
	AZS_RegisterWorldAnchorFrameHandler(PlacePins)
end

-- Plates went out as level-up cards or the goblin treasury came (2026-12-10):
-- what the client and these plates showed then, and 2 seconds on, to tell
-- the client's plates gone from ours hidden. Diagnostics only.
local function RecordPlates(moment)
	if not (SurvivorUI_RebornRecording and SurvivorUI_RebornRecording()) then
		return
	end
	local kinds, drawn = {}, 0
	for index = 1, shownCount do
		local overlay = visible[index]
		local kind = overlay.kind or "none"
		kinds[kind] = (kinds[kind] or 0) + 1
		if overlay.shown then
			drawn = drawn + 1
		end
	end
	local names = 0
	for _ in pairs(named) do
		names = names + 1
	end
	SurvivorUI_RebornRecord("plate_snapshot", { moment = moment, plates = shownCount, drawn = drawn, kinds = kinds,
		anchors = table.getn(anchors), names = names, phase = AZS_GetPhase and AZS_GetPhase() })
end

if AZS and type(AZS.On) == "function" and AZS_Fields then
	local later, laterAt = nil, nil
	local follow = CreateFrame("Frame")
	follow:SetScript("OnUpdate", function()
		if later and GetTime() >= laterAt then
			RecordPlates(later .. "+2s")
			later = nil
		end
	end)
	local function Moment(moment)
		RecordPlates(moment)
		later, laterAt = moment, GetTime() + 2
	end
	local vaultState, cardsUp
	AZS.On("AZSCARDS", function(message)
		local kind = AZS_Fields(message).kind
		local up = kind == "spell" or kind == "jewel"
		if up and not cardsUp then
			Moment("cards")
		end
		cardsUp = up
	end)
	AZS.On("AZSVAULT", function(message)
		local state = AZS_Fields(message).st
		if state ~= vaultState then
			vaultState = state
			Moment("vault:" .. tostring(state))
		end
	end)
end

scanner:RegisterEvent("PLAYER_ENTERING_WORLD")
scanner:RegisterEvent("PARTY_MEMBERS_CHANGED")
scanner:RegisterEvent("PLAYER_TARGET_CHANGED")
scanner:SetScript("OnEvent", function()
	if event == "PARTY_MEMBERS_CHANGED" then
		kindsVersion = kindsVersion + 1
		return
	end
	-- A new target: the enemy plates on or off for it (EnemiesWanted), unless
	-- V and Shift+V are left to the player.
	if event == "PLAYER_TARGET_CHANGED" and Settings().keysAllowed then
		return
	end
	ApplyShown()
	-- Overlapping for everyone, once; after that it is whoever's choice.
	if not Settings().layoutSet and Layout() then
		Settings().layoutSet = true
		SurvivorPlates_SetOverlapping(true)
	end
end)

-- V and Shift+V are the client's own keys, out of any addon's reach. With
-- them ignored (the default; /splates keys, or Options, Nameplates), the
-- plates are put back as chosen here every half second; the friends' plates
-- only once a friend's kind was chosen.
local guardWait = 0
local guard = CreateFrame("Frame")
guard:SetScript("OnUpdate", function()
	guardWait = guardWait + arg1
	if guardWait < 0.5 then
		return
	end
	guardWait = 0
	if Settings().keysAllowed then
		return
	end
	-- Said again every time, not only when it seems to differ: this engine has
	-- no plate CVar and no way to ask whether its plates are on, and it clears
	-- them itself as the world is entered (a game opened with the plates
	-- chosen showed none until a setting was switched, 2026-10-26). The same
	-- word twice changes nothing on its side.
	ApplyShown()
end)

-- Clicks through the plates (the default from v3.0.36): the camera turns
-- from over a plate, and a click goes to the world, where it targets what
-- it lands on. The client lets no addon start the camera's turn
-- (TurnOrActionStart is its own) nor let one button through and not the
-- other, and it gives every plate its mouse back as a camera turn ends: taken
-- away again every frame, but from the plate the mouse is on, which targets.
local mouseWatch = CreateFrame("Frame")
mouseWatch:SetScript("OnUpdate", function()
	if not Settings().clickThrough then
		return
	end
	for index = 1, table.getn(overlays) do
		local plate = overlays[index].plate
		if plate:IsMouseEnabled() and overlays[index] ~= hovered then
			plate:EnableMouse(false)
		end
	end
end)

local function Restyle()
	for index = 1, table.getn(overlays) do
		Dress(overlays[index], overlays[index].kind or "normal")
	end
end

local function Say(text)
	DEFAULT_CHAT_FRAME:AddMessage("Survivor Plates: "..text)
end

-- Each kind's command (all, friends: the earlier ones) and its name.
local COMMAND_KINDS = { normal = "normal", all = "normal", elites = "elite", guardians = "guardian", bosses = "boss",
	rifts = "rift", rift = "rift",
	pets = "pet", friends = "pet", totems = "totem", party = "party", coop = "party" }
local KIND_NAMES = { normal = "The rank and file", elite = "Elites", guardian = "Guardians", boss = "Bosses",
	rift = "Rift bosses",
	pet = "Your pets and summons", totem = "Your totems", party = "Co-op members" }

SLASH_SURVIVORPLATES1 = "/splates"
SlashCmdList["SURVIVORPLATES"] = function(msg)
	local settings = Settings()
	local _, _, command, argument = string.find(msg or "", "^(%S*)%s*(.*)$")
	local number = tonumber(argument)

	local kind = COMMAND_KINDS[command]
	if kind then
		settings.show[kind] = not settings.show[kind]
		if FRIEND_KINDS[kind] then
			settings.friendsChosen = true
		end
		ApplyShown()
		Say(KIND_NAMES[kind]..(settings.show[kind] and ": plates on." or ": plates off."))
	elseif command == "suggested" then
		-- The setup Survivor UI's options once suggested: the friends' plates
		-- only, the boss bars following the bosses, elites and guardians.
		for enemy in pairs(KIND_NAMES) do
			settings.show[enemy] = FRIEND_KINDS[enemy] == true
		end
		settings.friendsChosen = true
		settings.hidden = nil
		ApplyShown()
		Say("the suggested setup: your totems, pets and summons and co-op members' plates on, the enemies' off (the boss bars follow the bosses, elites and guardians).")
	elseif command == "keys" then
		settings.keysAllowed = not settings.keysAllowed
		Say(settings.keysAllowed and "V and Shift+V turn the plates on and off again, as the game has them."
			or "V and Shift+V ignored: the plates stay as chosen here.")
		ApplyShown()
		return
	elseif command == "click" then
		settings.clickThrough = not settings.clickThrough
		-- Off: each plate takes the mouse again at once.
		if not settings.clickThrough then
			for index = 1, table.getn(overlays) do
				overlays[index].plate:EnableMouse(true)
			end
		end
		Say(settings.clickThrough and "clicks go through the plates: the camera turns from over one, and a click on one goes to the world."
			or "a click on a plate targets its enemy again; the camera does not turn from over one.")
		return
	elseif command == "overlap" then
		SurvivorPlates_SetOverlapping(not SurvivorPlates_Overlapping())
		Say(SurvivorPlates_Overlapping() and "plates stay right over their enemies, on top of each other in a crowd."
			or "plates move apart in a crowd.")
		return
	elseif command == "count" then
		-- The plates the client has on screen now, by kind, and how many of them
		-- are drawn: a check of whether it holds back plates past some number.
		local total, drawn, byKind = 0, 0, {}
		for index = 1, table.getn(overlays) do
			local overlay = overlays[index]
			if overlay.plate:IsVisible() then
				total = total + 1
				local kind = overlay.kind or "?"
				byKind[kind] = (byKind[kind] or 0) + 1
				if overlay.shown then
					drawn = drawn + 1
				end
			end
		end
		local parts = {}
		for kind, count in pairs(byKind) do
			table.insert(parts, kind.." "..count)
		end
		Say(total.." plates on screen, "..drawn.." drawn: "..(table.getn(parts) > 0 and table.concat(parts, ", ") or "none")..".")
		return
	elseif command == "target" then
		settings.targetPlate = settings.targetPlate == false
		ApplyShown()
		Say(settings.targetPlate and "your target's plate shows, whatever its kind."
			or "your target's plate only when its kind is on.")
	elseif command == "names" then
		settings.names = not settings.names
		Say("names on "..(settings.names and "every plate" or "elites, guardians, bosses and friends only")..".")
	elseif command == "none" then
		settings.hidden = not settings.hidden
		ApplyShown()
		Say(settings.hidden and "no nameplates." or "nameplates back.")
	elseif command == "scale" and number then
		settings.scale = math.max(0.5, math.min(2, number))
		Say("scale "..settings.scale..".")
	else
		Say("/splates none | normal | elites | guardians | bosses | rifts | pets | totems | party | suggested | target | names | keys | click | count | scale 0.5-2")
		return
	end
	Restyle()
end

-- For Survivor UI's options: whether a kind's plates show (normal, elite,
-- guardian, boss, rift, pet, totem, party), the plates' size, quietly.
function SurvivorPlates_Shown(kind)
	return Settings().show[kind] == true
end

-- The key (Bindings.xml): all the plates off, or back, as /splates none.
function SurvivorPlates_Toggle()
	SlashCmdList["SURVIVORPLATES"]("none")
end

function SurvivorPlates_TargetPlate()
	return Settings().targetPlate ~= false
end

function SurvivorPlates_KeysAllowed()
	return Settings().keysAllowed == true
end

function SurvivorPlates_ClickThrough()
	return Settings().clickThrough == true
end

function SurvivorPlates_GetScale()
	return Settings().scale or 1
end

function SurvivorPlates_SetScale(value)
	value = tonumber(value)
	if value then
		Settings().scale = math.max(0.5, math.min(2, math.floor(value * 100 + 0.5) / 100))
		Restyle()
	end
end

-- For Survivor UI's options, its preview: a kind's plate as drawn here, a
-- copy (its size, color, name and share sizes, skull, the rank and file's
-- fade, whether its debuffs go inside), with the art, the face, your
-- target's gold and the inside debuffs' room.
function SurvivorPlates_Look(kind)
	local style = KINDS[kind]
	if not style then
		return nil
	end
	local color, gold = style.color, EDGES.target
	return { width = style.width, height = style.height, name = style.name, share = style.share,
		color = { color[1], color[2], color[3] }, rim = style.rim, skull = style.skull and ART..style.skull,
		skullSize = style.skullSize, fade = kind == "normal" and FADE or 1, inside = INSIDE_KINDS[kind] == true,
		round = ROUND, gold = ART.."PlateGold", ends = END, rimShare = RIM, target = { gold[1], gold[2], gold[3] },
		font = SurvivorUI_FONT or FONT, bump = FONT_BUMP, room = INSIDE_ROOM, debuffSize = DEBUFF_SIZE }
end

-- Survivor UI's Reset this page: the plates as first installed, quietly:
-- the guardians', bosses' and rift bosses' plates, every other kind off; a name on every
-- plate; a target of a kind left out without one; the debuffs inside; clicks through; V and Shift+V ignored;
-- overlapping; the first size. The key stays.
function SurvivorPlates_Defaults()
	local settings = Settings()
	settings.hidden = nil
	ShowDefault(settings.show)
	settings.friendsChosen = true
	settings.names = true
	settings.targetPlate = false
	settings.insideDebuffs = nil
	settings.ccMark = nil
	settings.clickThrough = true
	settings.keysAllowed = nil
	settings.scale = 1
	if Layout() then
		settings.layoutSet = true
		SurvivorPlates_SetOverlapping(true)
	end
	ApplyShown()
	Restyle()
end
