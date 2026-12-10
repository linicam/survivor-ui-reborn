-- Host regressions for the guardians' Tiles in the run tracker's Classic
-- lines: Tracker.lua, Guardians.lua and Dial.lua on the frame stand-in. A
-- tile a lair under the bosses, its arrow turning with the camera and how far,
-- the default; the list, a count and the Tracker Ring's compass in its place
-- when chosen.
-- Run from the repository root: lua tests/test_guardian_tiles.lua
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
local now = 500
function GetTime() return now end
function time() return now end
function getglobal(key) return _G[key] end
function SurvivorUI_T(text) return text end
function SurvivorUI_TF(text, ...)
	local values = { ... }
	return (string.gsub(text, "{(%d)}", function(i) return tostring(values[tonumber(i)]) end))
end
-- A new install's guardians (SurvivorUI.lua's DEFAULTS).
SurvivorUIDB = { tracker = true, guardiansDocked = true }
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
GameTooltip = Frames.CreateFrame("GameTooltip", "GameTooltip")
AZS_RequestAbilities = function() end
AZS_SCHEDULE, AZS_ZONE, AZS_UNITS = {}, { zname = "Arena" }, {}
AZS_RUN, AZS_RUN_UPDATED = { ph = "playing", t = 300, left = -1 }, now
function SurvivorUI_IsHyper() return false end
function AZS_GetPhase() return AZS_RUN.ph end
function AZS_GetRunTime() return AZS_RUN.t end

-- The hero in world yards (x north, y west); Reborn's facing is always 0.
local hero = { x = 1000, y = 2000 }
function SurvivorUI_HeroWorld() return hero.x, hero.y, 0 end
function SurvivorUI_WorldWay(px, py, x, y) return py - y, px - x end
-- A camera looking `camera.way` (radians, clockwise from north), tilted.
local camera = { way = 0.9 }
function AZS_ProjectWorldAnchors(requests)
	local entries = {}
	for index, request in ipairs(requests) do
		local north, east = request.offset.x, -request.offset.y
		local ahead = north * math.cos(camera.way) + east * math.sin(camera.way)
		local right = -north * math.sin(camera.way) + east * math.cos(camera.way)
		entries[index] = { state = "onScreen", x = 640 + 20 * right, y = 360 + 11 * ahead }
	end
	return { entries = entries }
end
-- A guardian 60 yards north, one 80 east, and an empty lair back in 47 s.
AZS_LAIRS = {
	{ index = 1, state = "asleep", name = "Ironbound Guardian", id = 7, x = 1060, y = 2000 },
	{ index = 2, state = "asleep", name = "Frostbrood Guardian", id = 8, x = 1000, y = 1920 },
	{ index = 3, state = "empty", name = "", id = 0, x = 900, y = 2000, left = 47 },
}
function AZS_GetLairs() return AZS_LAIRS end
function SurvivorUI_RebornActive() return true end
function SurvivorUI_RebornGuardianLeft(lair) return lair.left end

if _VERSION ~= "Lua 5.1" then arg = { 10, 9 } end
dofile("SurvivorUI/Format.lua")
dofile("SurvivorUI/RebornCompat.lua")
dofile("SurvivorUI/Tracker.lua")
dofile("SurvivorUI/Guardians.lua")
dofile("SurvivorUI/Dial.lua")
AZS_RUN.t = 300
local head = SurvivorUITracker
head:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -200)

-- Every shown OnUpdate, a frame of `seconds`.
local function Frame(seconds)
	now = now + seconds
	arg1 = seconds
	for _, region in ipairs(Frames.regions) do
		if region.scripts.OnUpdate and region:IsVisible() then
			this = region
			region.scripts.OnUpdate()
		end
	end
end
local function Settle()
	for _ = 1, 12 do Frame(0.1) end
end

-- Inside root and shown.
local function Under(region, root)
	local node = region
	while node do
		if node == root then return region:IsVisible() end
		node = node.parent
	end
	return false
end
local function Words(root)
	local texts = {}
	for _, item in ipairs(Frames.regions) do
		if item.kind == "FontString" and Under(item, root) and item.text and item.text ~= "" then
			table.insert(texts, item.text)
		end
	end
	return " | " .. table.concat(texts, " | ") .. " | "
end
-- The shown tiles (Buttons with a backdrop) under root, by their lair's place.
local function Tiles(root)
	local tiles = {}
	for _, item in ipairs(Frames.regions) do
		if item.backdrop and item.place and Under(item, root) then
			tiles[item.place] = item
		end
	end
	return tiles
end
local function Count(map)
	local n = 0
	for _ in pairs(map) do n = n + 1 end
	return n
end
-- The arrow sheet's cell (8 x 8, clockwise from up) for an angle.
local function Cell(angle)
	local k = math.mod(math.floor(angle / (2 * math.pi) * 64 + 0.5), 64)
	return k < 0 and k + 64 or k
end

Settle()
local tiles = Tiles(head)
check("tiles: one a lair in the tracker", Count(tiles) == 3, Count(tiles))
check("tiles: how far the guardian to the north is", tiles[1] and string.find(Words(tiles[1]), "| 60 yd |", 1, true), tiles[1] and Words(tiles[1]))
check("tiles: how far the guardian to the east is", tiles[2] and string.find(Words(tiles[2]), "| 80 yd |", 1, true), tiles[2] and Words(tiles[2]))
check("tiles: the empty lair's wait", tiles[3] and string.find(Words(tiles[3]), "| 0:47 |", 1, true), tiles[3] and Words(tiles[3]))
check("tiles: a living guardian's arrow shown", tiles[1] and tiles[1].arrow:IsVisible())
check("tiles: no arrow on the empty lair", tiles[3] and not tiles[3].arrow:IsVisible())
check("tiles: the bar's title is not shown", not string.find(Words(head), "| Guardians |", 1, true), Words(head))
local north = tiles[1]
check("tiles: the arrow points by the camera", north and north.arrow.cell == Cell(SurvivorUI_GuardianAngle(1)),
	north and tostring(north.arrow.cell) .. " want " .. Cell(SurvivorUI_GuardianAngle(1)))
check("tiles: north less the camera's way", north and north.arrow.cell == Cell(-0.9), north and north.arrow.cell)

camera.way = -1.2
Frame(0.016)
check("tiles: one frame after the camera turns, the arrow has turned", north.arrow.cell == Cell(1.2), north.arrow.cell)

-- The list, chosen: out of the tracker.
SurvivorUIDB.guardiansDocked = false
Settle()
check("list: no tile in the tracker", Count(Tiles(head)) == 0, Count(Tiles(head)))
check("list: the list shows the guardians' distances", SurvivorUIGuardians:IsVisible()
	and string.find(Words(SurvivorUIGuardians), "60 yd", 1, true), Words(SurvivorUIGuardians))
SurvivorUIDB.guardiansDocked = true

-- A count stands in for the tiles too.
SurvivorUIDB.guardiansCount = "count"
Settle()
check("count: no tile shown", Count(Tiles(head)) == 0, Count(Tiles(head)))
check("count: the count shown", string.find(Words(head), "2 / 3 alive", 1, true), Words(head))
SurvivorUIDB.guardiansCount = nil
Settle()
check("tiles again: back in the tracker", Count(Tiles(head)) == 3, Count(Tiles(head)))

-- The Tracker Ring: its own compass, the Classic lines' tiles away.
SurvivorUIDB.trackerLook = "dial"
Settle()
local classicShown = 0
for _, tile in pairs(tiles) do
	if tile:IsVisible() then classicShown = classicShown + 1 end
end
check("ring: the Classic lines' tiles away", classicShown == 0, classicShown)
local ring = Tiles(head)
local others = 0
for place, tile in pairs(ring) do
	if tile ~= tiles[place] then others = others + 1 end
end
check("ring: three tiles, its compass's own", others == 3, others)
SurvivorUIDB.trackerLook = nil
Settle()
check("classic again: its tiles back", tiles[1]:IsVisible() and Count(Tiles(head)) == 3, Count(Tiles(head)))

-- Off with the guardians.
SurvivorUIDB.guardians = false
Settle()
check("off: no tile shown", Count(Tiles(head)) == 0, Count(Tiles(head)))

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
