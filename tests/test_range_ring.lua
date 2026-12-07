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

local catalog = {}
function AZS_GetWorldAnchors() return { entries = catalog, hasMore = false } end
-- Every request, answered on screen as the anchor plus its offset, flat.
local asked = {}
function AZS_ProjectWorldAnchors(requests)
	local entries = {}
	for index = 1, table.getn(requests) do
		local request = requests[index]
		table.insert(asked, { anchorId = request.anchorId, x = request.offset.x, y = request.offset.y, z = request.offset.z })
		entries[index] = { state = "onScreen", x = 400 + request.offset.x, y = 300 + request.offset.y }
	end
	return { entries = entries, frameId = 1 }
end
local handler
function AZS_RegisterWorldAnchorFrameHandler(fn) handler = fn end

local regionsBefore = #Frames.regions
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
local heroSpot = false
for _, ask in ipairs(asked) do
	heroSpot = heroSpot or (ask.anchorId == "player" and Radius(ask, 0, 0) < 1e-6)
end
check("the hero's own spot is asked for too, for the arrows", heroSpot)

hero.x, hero.y = hero.x + 7, hero.y - 3
Tick()
ring = RingAsks()
round = table.getn(ring) == 48
for _, ask in ipairs(ring) do
	round = round and math.abs(Radius(ask, 0, 0) - 30) < 1e-6
end
check("walked: the ring stays round the hero", round)

catalog = { { anchorId = "cache:1", kind = "cache", state = "present", x = 600, y = 900, z = 10 } }
Tick()
ring = {}
for _, ask in ipairs(asked) do
	if ask.anchorId == "cache:1" and math.abs(Radius(ask, hero.x - 600, hero.y - 900) - 30) < 1e-6 then
		table.insert(ring, ask)
	end
end
check("a cache in the catalog: the ring keeps that anchor that stays put", table.getn(ring) == 48, table.getn(ring))

reborn = false
catalog = {}
Tick()
check("original game, no cache or lair: no anchor and no ring, as before", table.getn(asked) == 0, table.getn(asked))

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
