-- Host regressions for the range ring on the ground (WorldMarks.lua) on the
-- frame stand-in: in Reborn it shows from the start of a run, before any
-- cache or lair gives an anchor that stays put, by the hero's own unit.
-- Run from the repository root: lua tests/test_range_ring.lua
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
string.gfind = string.gfind or string.gmatch

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		print("PASS " .. name)
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail and (": " .. tostring(detail)) or ""))
	end
end

local Frames = dofile("tests/support/frames.lua").Install()
local now = 100
function GetTime() return now end
function getglobal(key) return _G[key] end
function SurvivorUI_T(text) return text end
function SurvivorUI_TF(text, ...)
	local values = { ... }
	return (string.gsub(text, "{(%d)}", function(i) return tostring(values[tonumber(i)]) end))
end
SurvivorUIDB = {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
WorldFrame = WorldFrame or Frames.CreateFrame("Frame", "WorldFrame")
WorldFrame:SetAllPoints(UIParent)
Minimap = Minimap or Frames.CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetWidth(140)
Minimap:SetHeight(140)
function UnitClass() return "Mage", "MAGE" end

local reborn = true
function SurvivorUI_RebornActive() return reborn end
function SurvivorUI_LongestReach() return 30 end
function SurvivorUI_MinimapYards() return 300 end
function AZS_GetPhase() return "playing" end

local hero = { x = 500, y = 800, z = 12 }
function AZS_GetPlayerPosition() return { x = hero.x, y = hero.y, z = hero.z, facing = 0 } end
-- The rift's marks in the world (MapPins.lua's SurvivorUI_RiftPlaces, from Rift.lua's AZS_RIFT.m):
-- here the hero at the map's middle, the map 1000 yards each way.
function SurvivorUI_HeroWorld() return hero.x, hero.y, 0 end
function SurvivorUI_RiftPlaces()
	local list = {}
	for kind, mx, my in string.gmatch(AZS_RIFT and AZS_RIFT.m or "", "(%a+):([^:/]+):([^:/]+)") do
		table.insert(list, { kind = kind, x = hero.x - (tonumber(my) - 0.5) * 1000, y = hero.y - (tonumber(mx) - 0.5) * 1000 })
	end
	return list
end
AZS_ZONE = { mw = 1000, mh = 1000 }
local downed = {}
function AZS_GetDownedPartyMembers() return downed end

local catalog = {}
-- As the game's: only the kinds asked for, when the query names any.
function AZS_GetWorldAnchors(query)
	if not (query and query.kinds) then return { entries = catalog, hasMore = false } end
	local wanted, entries = {}, {}
	for _, kind in ipairs(query.kinds) do wanted[kind] = true end
	for _, entry in ipairs(catalog) do
		if wanted[entry.kind] then table.insert(entries, entry) end
	end
	return { entries = entries, hasMore = false }
end
-- Every request, answered on screen as the anchor plus its offset, flat.
local asked = {}
-- offBeyond: every point more than that many yards from the hero is off the
-- screen: 20 as with a camera close in (the ring's spots all out of sight),
-- less as with a high one that leaves some within the ring out of sight too.
local offBeyond
local anchorAt = { player = function() return hero.x, hero.y end }
function AZS_ProjectWorldAnchors(requests)
	local entries = {}
	for index = 1, table.getn(requests) do
		local request = requests[index]
		table.insert(asked, { anchorId = request.anchorId, x = request.offset.x, y = request.offset.y, z = request.offset.z })
		local bx, by = 0, 0
		if anchorAt[request.anchorId] then bx, by = anchorAt[request.anchorId]() end
		local far = offBeyond and math.sqrt((bx + request.offset.x - hero.x) ^ 2 + (by + request.offset.y - hero.y) ^ 2) > offBeyond
		entries[index] = far and { state = "offscreen" } or { state = "onScreen", x = 400 + request.offset.x, y = 300 + request.offset.y }
	end
	return { entries = entries, frameId = 1 }
end
local handler
function AZS_RegisterWorldAnchorFrameHandler(fn) handler = fn end

local regionsBefore = #Frames.regions
dofile("SurvivorUI/Format.lua")
-- RebornCompat.lua's, loaded before WorldMarks.lua in the game.
function SurvivorUI_UnlistedBoss() return false end
dofile("SurvivorUI/WorldMarks.lua")
local readers = {}
for index = regionsBefore + 1, #Frames.regions do
	local region = Frames.regions[index]
	if region.scripts and region.scripts.OnUpdate then
		table.insert(readers, region.scripts.OnUpdate)
	end
end

local function Tick()
	now = now + 0.3
	arg1 = 0.3
	for _, read in ipairs(readers) do
		read()
	end
	asked = {}
	handler()
end

local function Radius(ask, centerX, centerY)
	local dx, dy = ask.x - centerX, ask.y - centerY
	return math.sqrt(dx * dx + dy * dy)
end

-- The ring's points: requests on the hero's anchor 30 yards out (the hero's
-- own spot, for the arrows, is asked for at no offset).
local function RingAsks()
	local ring = {}
	for _, ask in ipairs(asked) do
		if ask.anchorId == "player" and Radius(ask, 0, 0) > 1 then
			table.insert(ring, ask)
		end
	end
	return ring
end

Tick()
local ring = RingAsks()
check("Reborn, no cache or lair yet: the ring is asked for", table.getn(ring) == 48, table.getn(ring))
check("its anchor is the hero's own unit", ring[1] and ring[1].anchorId == "player", ring[1] and ring[1].anchorId)
local round = true
for _, ask in ipairs(ring) do
	round = round and math.abs(Radius(ask, 0, 0) - 30) < 1e-6 and math.abs(ask.z) < 1e-6
end
check("each point 30 yards round the hero, at its feet", round)

hero.x, hero.y = hero.x + 7, hero.y - 3
Tick()
ring = RingAsks()
round = table.getn(ring) == 48
for _, ask in ipairs(ring) do
	round = round and math.abs(Radius(ask, 0, 0) - 30) < 1e-6
end
check("walked: the ring stays round the hero", round)

-- The icons on the ring (below) ask for spots on it too: off here.
SurvivorUIDB.worldGuides = false
catalog = { { anchorId = "cache:1", kind = "cache", state = "present", x = 600, y = 900, z = 10 } }
Tick()
ring = {}
for _, ask in ipairs(asked) do
	if ask.anchorId == "cache:1" and math.abs(Radius(ask, hero.x - 600, hero.y - 900) - 30) < 1e-6 then
		table.insert(ring, ask)
	end
end
check("a cache in the catalog: the ring keeps that anchor that stays put", table.getn(ring) == 48, table.getn(ring))

SurvivorUIDB.worldGuides = nil

-- On the ring: the caches, the guardians and the bosses beyond the ring's 30
-- yards, each where the way to it crosses the ring. The stand-in's screen is
-- the anchor's place plus the offset, flat: x across, y up.
hero.x, hero.y, hero.z = 500, 800, 12
catalog = {
	{ anchorId = "cache:1", kind = "cache", state = "present", x = 560, y = 800, z = 12 },
	{ anchorId = "cache:2", kind = "cache", state = "present", x = 500, y = 870, z = 12, cacheKind = "cursed" },
	{ anchorId = "cache:3", kind = "cache", state = "present", x = 420, y = 800, z = 12, cacheKind = "boss" },
	{ anchorId = "cache:4", kind = "cache", state = "present", x = 510, y = 800, z = 12 },
	{ anchorId = "lair:1", kind = "guardianLair", state = "asleep", x = 500, y = 740, z = 12, name = "Ironbound" },
	{ anchorId = "unit:9", kind = "boss", state = "alive", x = 545, y = 755, z = 12, unitId = 9, name = "Kel'Thuzad" },
}
local function Guides()
	local shown = {}
	for _, region in ipairs(Frames.regions) do
		if region.guide and region:IsVisible() then
			local _, _, _, x, y = region:GetPoint(1)
			local _, points = region.yards:GetFont()
			table.insert(shown, { frame = region, icon = region.icon.texture, color = region.icon.color, yards = region.yards.text,
				x = x, y = y, size = region.icon.width, points = points, glow = region.glow:IsVisible() and region.glow.color })
		end
	end
	return shown
end
local function Find(shown, icon, yards)
	for _, guide in ipairs(shown) do
		if string.find(guide.icon or "", icon, 1, true) and (not yards or guide.yards == yards) then
			return guide
		end
	end
end
Tick()
local shown = Guides()
-- First the size and the glow, as a new install has them.
local plain = Find(shown, "PinCache", "60 yd")
check("by default half again as large: a chest 30 across", plain and plain.size == 30, plain and plain.size)
check("by default its distance half again as large: 14 points", plain and plain.points == 14, plain and plain.points)
check("by default a glow behind it, in the chest's gold", plain and plain.glow and plain.glow[1] == 1 and plain.glow[3] == 0,
	plain and plain.glow and table.concat(plain.glow, ","))
local cursedGlow = Find(shown, "Spell_Shadow_CurseOfSargeras", "70 yd")
check("the cursed chest glows violet", cursedGlow and cursedGlow.glow and cursedGlow.glow[3] == 1, cursedGlow and cursedGlow.glow and table.concat(cursedGlow.glow, ","))
SurvivorUIDB.worldGuidesGlow = false
Tick()
plain = Find(Guides(), "PinCache", "60 yd")
check("glow off: none", plain and not plain.glow)
SurvivorUIDB.worldGuidesGlow, SurvivorUIDB.worldGuidesScale = nil, 2
Tick()
plain = Find(Guides(), "PinCache", "60 yd")
check("twice the first size: a chest 40 across, its distance 18 points", plain and plain.size == 40 and plain.points == 18,
	plain and (plain.size .. " " .. plain.points))
-- The places below at the first size.
SurvivorUIDB.worldGuidesScale = 1
Tick()
shown = Guides()
check("on the ring: one icon for each beyond 30 yards, none for the cache 10 yards off", table.getn(shown) == 5, table.getn(shown))
local oldArrows = 0
for _, region in ipairs(Frames.regions) do
	if region.point and region.icon and region:IsVisible() then oldArrows = oldArrows + 1 end
end
check("the old arrows round the hero are gone", oldArrows == 0, oldArrows)
local cache = Find(shown, "PinCache", "60 yd")
check("a cache 60 yards east: its chest and how far", cache ~= nil)
-- The anchor that stays put is cache:1 at (560, 800): the hero is at 400 - 60, 300 on the screen.
check("on the ring: where the way to it crosses the ring, 30 yards from the hero", cache and math.abs(cache.x - 370) < 1e-6
	and math.abs(cache.y - 300) < 1e-6, cache and (cache.x .. "," .. cache.y))
check("the cursed chest: the game's curse icon", Find(shown, "Spell_Shadow_CurseOfSargeras", "70 yd") ~= nil)
local gold = Find(shown, "PinCache", "80 yd")
check("a boss's chest: the chest in gold", gold and gold.color and gold.color[1] == 1 and gold.color[3] == 0, gold and gold.color and table.concat(gold.color, ","))
check("a guardian in its lair: its skull", Find(shown, "PinLair", "60 yd") ~= nil)
check("a boss alive: its icon", Find(shown, "PinBoss", "64 yd") ~= nil)
catalog[6].kind = "riftBoss"
Tick()
check("a rift boss (its own kind from the game's 0.8.15): a boss's icon", Find(Guides(), "PinBoss", "64 yd") ~= nil)
catalog[6].kind = "boss"
Tick()

-- The row line at the hero: every icon under the hero leaves the ring for the row.
SurvivorUIDB.worldGuidesLine = 100
Tick()
shown = Guides()
local row, ring = {}, 0
for _, guide in ipairs(shown) do
	if math.abs(guide.y - 266) < 0.01 then
		table.insert(row, guide)
	else
		ring = ring + 1
	end
end
table.sort(row, function(a, b) return a.x < b.x end)
check("row line at the hero: the lair and the boss below it go to the row", table.getn(row) == 2 and ring == 3, table.getn(row) .. " in the row, " .. ring)
check("the row: on the line, kept 34 under the hero", row[1] and row[1].y == 266 and row[2].y == 266, row[1] and row[1].y)
-- The hero stands at x 340: the lair straight down the screen, the boss down and to the right.
check("the row: each where its way from the hero meets the line", row[2] and math.abs(row[1].x - 340) < 0.01
	and math.abs(row[2].x - 374) < 0.01, row[1] and (row[1].x .. "," .. (row[2] and row[2].x or "")))
check("the row: the lair below the hero, the boss to its right", row[1] and string.find(row[1].icon, "PinLair", 1, true) ~= nil, row[1] and row[1].icon)
-- The ring all off the screen: each where the line from the hero toward it
-- leaves the room (the screen less 24 at its sides and top, the row line 34
-- under the hero). The hero at 340, 300; the screen 1280 by 720.
anchorAt["cache:1"] = function() return 560, 800 end
offBeyond = 20
Tick()
shown = Guides()
local function At(icon, yards)
	local guide = Find(shown, icon, yards)
	return guide and (math.floor(guide.x + 0.5) .. "," .. math.floor(guide.y + 0.5)) or "none"
end
check("off the screen ahead to the right: at the right edge, level with its way", At("PinCache", "60 yd") == "1256,300", At("PinCache", "60 yd"))
check("off the screen to the left: at the left edge", At("PinCache", "80 yd") == "24,300", At("PinCache", "80 yd"))
check("off the screen up: at the top edge", At("Spell_Shadow_CurseOfSargeras", "70 yd") == "340,696", At("Spell_Shadow_CurseOfSargeras", "70 yd"))
check("off the screen down: on the row line, straight under the hero", At("PinLair", "60 yd") == "340,266", At("PinLair", "60 yd"))
check("off the screen down and right: on the row line where its way meets it", At("PinBoss", "64 yd") == "374,266", At("PinBoss", "64 yd"))
-- A high camera (the maintainer, 2026-12-14): the ring's far side off the
-- screen, and with it some within the ring. Each of those is shown where its
-- way leaves the room, as one beyond the ring; one on the screen is not.
table.insert(catalog, { anchorId = "cache:5", kind = "cache", state = "present", x = 500, y = 815, z = 12 })
table.insert(catalog, { anchorId = "cache:6", kind = "cache", state = "present", x = 500, y = 786, z = 12 })
offBeyond = 12
Tick()
shown = Guides()
check("within the ring, off the screen up: at the top edge", At("PinCache", "15 yd") == "340,696", At("PinCache", "15 yd"))
local below = Find(shown, "PinCache", "14 yd")
check("within the ring, off the screen down: on the row line", below and math.abs(below.y - 266) < 0.01, below and below.y)
check("within the ring, on the screen: none", Find(shown, "PinCache", "10 yd") == nil)
check("five beyond the ring and two within it off the screen: seven", table.getn(shown) == 7, table.getn(shown))
offBeyond = 20
Tick()
shown = Guides()
check("the camera close in: those within the ring on the screen, none", Find(shown, "PinCache", "15 yd") == nil
	and Find(shown, "PinCache", "14 yd") == nil and table.getn(shown) == 5, table.getn(shown))
table.remove(catalog)
table.remove(catalog)
offBeyond, anchorAt["cache:1"] = nil, nil

SurvivorUIDB.worldGuidesLine = 0
Tick()
shown = Guides()
local anyRow = false
for _, guide in ipairs(shown) do anyRow = anyRow or math.abs(guide.y - 266) < 0.01 end
check("row line at the screen's bottom: all on the ring", table.getn(shown) == 5 and not anyRow)

-- The goblin treasury's portal 50 yards north on the map, a friend down 90 yards south.
AZS_RIFT = { m = "v:0.5:0.45/x:0.1:0.1" }
downed = { { name = "Friend", positionAvailable = true, x = 410, y = 800, z = 12 } }
SurvivorUIDB.worldGuidesLine = nil
Tick()
shown = Guides()
check("the goblin treasury's portal from the map: the game's coin, 50 yards", Find(shown, "INV_Misc_Coin_02", "50 yd") ~= nil)
check("a mark kind the game does not name: none", table.getn(shown) == 7, table.getn(shown))
check("a friend down: the gold cross, 90 yards", Find(shown, "HealCross", "90 yd") ~= nil)
AZS_RIFT, downed = nil, {}

-- Fourteen chests nearer than the rift's portal (Icecrown Citadel had 39): the portal still on
-- the ring, ahead of the nearest chests.
local savedCatalog = catalog
catalog = {}
for index = 1, 14 do
	table.insert(catalog, { anchorId = "cache:" .. (100 + index), kind = "cache", state = "present",
		x = hero.x + 35 + index, y = hero.y, z = 12 })
end
AZS_RIFT = { m = "o:0.5:0.35" }
Tick()
shown = Guides()
check("many chests nearer: the rift's portal still on the ring", Find(shown, "PortalIronForge", "150 yd") ~= nil
	and table.getn(shown) == 12, table.getn(shown))
AZS_RIFT, catalog = nil, savedCatalog
Tick()

SurvivorUIDB.worldGuides = false
Tick()
check("off: no icon", table.getn(Guides()) == 0)
SurvivorUIDB.worldGuides, SurvivorUIDB.worldGuidesLine = nil, nil
Tick()
local withRing = table.getn(Guides())
SurvivorUIDB.rangeWorld = false
Tick()
check("the range ring off: its icons stay, on their own switch", withRing == 5 and table.getn(Guides()) == withRing,
	withRing .. " " .. table.getn(Guides()))
SurvivorUIDB.rangeWorld = nil

reborn = false
catalog = {}
Tick()
check("original game, no cache or lair: no anchor and no ring, as before", table.getn(asked) == 0, table.getn(asked))

do
	-- MapPins.lua's SurvivorUI_RiftPlaces on the Black Temple (session 104, 2026-12-09): the
	-- zone's WorldMapArea bounds are Y 1150 to 366.67 and X 950 to 427.08, so the map spans
	-- 783.33 yards across and 522.92 down. A lair in the Reliquary at (505, 172) is at map
	-- (1.24851, 0.85099), off the map as the whole raid is; the sealed portal came as
	-- "p:-0.06739:-0.23075", on the Ata'mal Terrace near (1070.7, 1202.8).
	local source = assert(io.open("SurvivorUI/MapPins.lua")):read("*a")
	local function Section(from, to)
		local a = assert(string.find(source, from, 1, true))
		local b = assert(string.find(source, to, a, true))
		return string.sub(source, a, b - 1)
	end
	RiftHero = { 600, 300 }
	local savedMap = GetPlayerMapPosition
	local mapAt = { 0, 0 }
	function GetPlayerMapPosition() return mapAt[1], mapAt[2] end
	local RiftPlaces = assert((loadstring or load)("local HeroWorld = function() return RiftHero[1], RiftHero[2] end\n"
		.. Section("local function Share(value)", "-- The pins.")
		.. Section("local riftSeen", "SurvivorUI_RiftPlaces = RiftPlaces")
		.. "return RiftPlaces"))()
	local savedZone, savedChests, savedLairs, savedRecord = AZS_ZONE, AZS_CHESTS, AZS_GetLairs, SurvivorUI_RebornRecord
	local records = {}
	SurvivorUI_RebornRecord = function(kind, data) table.insert(records, { kind = kind, data = data }) end
	AZS_CHESTS = {}
	-- An empty lair (0, 0 in the world) ahead of the Reliquary's, as the game lists them.
	function AZS_GetLairs() return { { index = 2, x = 0, y = 0, mx = 0.4, my = 0.4 },
		{ index = 1, x = 505, y = 172, mx = 1.24851, my = 0.85099 } } end
	AZS_ZONE = { zname = "Black Temple", mw = 783.33, mh = 522.92 }
	AZS_RIFT = { m = "p:-0.06739:-0.23075" }
	local list = RiftPlaces()
	check("a rift portal off the zone's map, placed in the world from a lair, an empty lair's 0, 0 left out",
		table.getn(list) == 1 and list[1].kind == "p" and math.abs(list[1].x - 1070.66) < 0.5 and math.abs(list[1].y - 1202.79) < 0.5,
		list[1] and string.format("%.2f %.2f", list[1].x, list[1].y))
	check("its reckoning recorded once", table.getn(records) == 1 and records[1].kind == "rift_places"
		and records[1].data.hero == false and records[1].data.fromX == 505, table.getn(records))
	RiftPlaces()
	check("the same marks again: not recorded again", table.getn(records) == 1, table.getn(records))
	-- Outdoors the hero is on the map: from the hero, as the game's minimap. The hero at map
	-- (0.5, 0.5), world (600, 300); the portal a tenth of the map north of it.
	mapAt[1], mapAt[2] = 0.5, 0.5
	AZS_RIFT = { m = "o:0.5:0.4" }
	list = RiftPlaces()
	check("outdoors: from the hero's own map place, whatever the caches and lairs",
		table.getn(list) == 1 and math.abs(list[1].x - (600 + 52.292)) < 0.01 and math.abs(list[1].y - 300) < 0.01,
		list[1] and string.format("%.2f %.2f", list[1].x, list[1].y))
	check("and recorded as from the hero", records[2] and records[2].data.hero == true)
	mapAt[1], mapAt[2] = 0, 0
	AZS_RIFT = { m = "" }
	check("no rift mark: none", table.getn(RiftPlaces()) == 0)
	AZS_RIFT = { m = "o:0.5:0.5" }
	function AZS_GetLairs() return {} end
	check("no place known both ways: none", table.getn(RiftPlaces()) == 0)
	AZS_ZONE, AZS_CHESTS, AZS_GetLairs, AZS_RIFT = savedZone, savedChests, savedLairs, nil
	GetPlayerMapPosition, SurvivorUI_RebornRecord, RiftHero = savedMap, savedRecord, nil
end

do
	-- A large model (a frost wyrm guardian, a boss; 2026-12-10): its overhead spot stood far over
	-- its body, and its mark with it. The mark goes no higher than 5 yards over the feet; a man's
	-- stays 0.4 over his head. The stand-in's screen: 10 points up for each yard, over y 300.
	local savedProject, savedOn, savedIcon = AZS_ProjectWorldAnchors, SurvivorUI_AutoMarkOn, SurvivorUI_AutoMarkIcon
	SurvivorUI_AutoMarkOn = function() return true end
	SurvivorUI_AutoMarkIcon = function() return 8 end
	local tall = { ["unit:31"] = 30, ["unit:32"] = 2 }
	function AZS_ProjectWorldAnchors(requests)
		local entries = {}
		for index, request in ipairs(requests) do
			local up = request.offset.z + (request.attachment == "overhead" and tall[request.anchorId] or 0)
			entries[index] = { state = "onScreen", x = 400, y = 300 + 10 * up }
		end
		return { entries = entries }
	end
	reborn = true
	catalog = {
		{ anchorId = "unit:31", unitId = 31, kind = "boss", state = "alive", x = 520, y = 800, z = 12, name = "Wyrm" },
		{ anchorId = "unit:32", unitId = 32, kind = "elite", state = "alive", x = 510, y = 800, z = 12, name = "Man" } }
	Tick()
	local heights = {}
	for _, region in ipairs(Frames.regions) do
		if region.fill and region.back and not region.guide and region:IsVisible() then
			local _, _, _, _, y = region:GetPoint(1)
			table.insert(heights, math.floor(y + 0.5))
		end
	end
	table.sort(heights)
	check("a tall model's mark at 5 yards over its feet, a man's over his head",
		table.getn(heights) == 2 and heights[1] == 324 and heights[2] == 350, table.concat(heights, ","))
	AZS_ProjectWorldAnchors, SurvivorUI_AutoMarkOn, SurvivorUI_AutoMarkIcon = savedProject, savedOn, savedIcon
	catalog = {}
end

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
