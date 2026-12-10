-- Host regressions for the guardians' arrows (Guardians.lua) on the frame
-- stand-in: straight up is the way the camera looks, read from the hero and
-- two points beside them projected to the screen, whichever way the hero walks.
-- Run from the repository root: lua tests/test_guardian_arrows.lua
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
local function near(name, got, want)
	local off = got and math.abs(math.mod(got - want + 3 * math.pi, 2 * math.pi) - math.pi)
	check(name, off and off < 0.06, "got=" .. tostring(got) .. " want=" .. tostring(want))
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
GameTooltip = Frames.CreateFrame("GameTooltip", "GameTooltip")
function SurvivorUI_RebornActive() return true end

-- Reborn's GetPlayerFacing stand-in: always 0, whichever way the camera looks.
local hero = { x = 1000, y = 2000 }
function SurvivorUI_HeroWorld() return hero.x, hero.y, 0 end
function SurvivorUI_WorldWay(px, py, x, y) return py - y, px - x end

-- A camera looking `camera.way` (radians, clockwise from north) and tilted, so
-- the ground's depth shows at `camera.tilt` of its width. Offsets from the
-- hero in yards: x north, y west. `camera.off` puts every point off the
-- screen, `camera.mirror` flips the screen.
local camera = { way = 0.9, tilt = 0.55 }
function AZS_ProjectWorldAnchors(requests)
	local entries = {}
	for index, request in ipairs(requests) do
		local north, east = request.offset.x, -request.offset.y
		local ahead = north * math.cos(camera.way) + east * math.sin(camera.way)
		local right = -north * math.sin(camera.way) + east * math.cos(camera.way)
		if camera.mirror then
			right = -right
		end
		entries[index] = camera.off and { state = "offscreen" }
			or { state = "onScreen", x = 640 + 20 * right, y = 360 + 20 * camera.tilt * ahead }
	end
	return { entries = entries }
end

local runTime = 30
function AZS_GetPhase() return "playing" end
function AZS_GetRunTime() return runTime end
-- One lair 60 yards north of where the hero starts (in the world, x runs north).
local lairs = { { index = 1, state = "asleep", name = "Guardian", id = 7, x = 1060, y = 2000 } }
function AZS_GetLairs() return lairs end

local regionsBefore = #Frames.regions
dofile("SurvivorUI/Format.lua")
dofile("SurvivorUI/Guardians.lua")
local updaters = {}
for index = regionsBefore + 1, #Frames.regions do
	local region = Frames.regions[index]
	if region.scripts and region.scripts.OnUpdate then
		table.insert(updaters, region.scripts.OnUpdate)
	end
end

local function Tick(seconds)
	for _ = 1, math.floor(seconds / 0.1 + 0.5) do
		now, runTime = now + 0.1, runTime + 0.1
		arg1 = 0.1
		for _, update in ipairs(updaters) do
			update()
		end
	end
end

-- Walks from where the hero is, yards north and east, in steps of 0.7 yards
-- a tenth of a second, then stands for a second while the arrow settles.
local function Walk(north, east)
	local steps = math.ceil(math.sqrt(north * north + east * east) / 0.7)
	for _ = 1, steps do
		hero.x, hero.y = hero.x + north / steps, hero.y - east / steps
		Tick(0.1)
	end
	Tick(1.5)
end

-- The guardian's bearing from where the hero stands now, clockwise from north.
local function Bearing()
	return math.atan2(hero.y - lairs[1].y, lairs[1].x - hero.x)
end

local function Angle()
	local compass = SurvivorUI_GuardianCompass()
	return compass and compass[1] and compass[1].angle
end

Tick(1.5)
near("the camera's way is straight up", SurvivorUI_GuardianHeading(), 0.9)
near("the guardian to the north points by its bearing less the camera's way", Angle(), Bearing() - 0.9)

Walk(0, 10)
near("walking east keeps the camera's way", SurvivorUI_GuardianHeading(), 0.9)
near("walking east: the arrow still turns by the camera", Angle(), Bearing() - 0.9)

camera.way = -2.0
Tick(1.5)
near("the camera turned: straight up turns with it", SurvivorUI_GuardianHeading(), -2.0)
near("the camera turned: the arrow turns with it", Angle(), Bearing() + 2.0)

-- One frame of 16 ms, short of the list's next read.
local function Frame()
	now, runTime = now + 0.016, runTime + 0.016
	arg1 = 0.016
	for _, update in ipairs(updaters) do
		update()
	end
end

camera.way = 0.3
Frame()
near("one frame after the camera turns, the arrow has turned with it", Angle(), Bearing() - 0.3)
near("the Tracker Ring's angle has too", SurvivorUI_GuardianAngle(1), Bearing() - 0.3)
camera.way = 0.5
Frame()
near("and on the next frame, again", Angle(), Bearing() - 0.5)

Tick(1.5)
local settled = Angle()
hero.x, hero.y = lairs[1].x, lairs[1].y + 60
Tick(0.1)
check("the hero moved round the lair: its own way turns smoothly, not at once",
	math.abs(Angle() - (Bearing() - 0.5)) > 0.3, "angle=" .. tostring(Angle()) .. " was " .. tostring(settled))
Tick(1.5)
near("and then settles", Angle(), Bearing() - 0.5)

camera.way = Bearing()
Tick(1.5)
near("the camera looking at the guardian: its arrow points straight up", Angle(), 0)
check("the camera looking at the guardian: it is ahead", SurvivorUI_GuardianCompass()[1].ahead == true)

camera.off = true
Tick(1.5)
near("the hero off the screen: the game's facing stands in", SurvivorUI_GuardianHeading(), 0)
camera.off = nil

camera.mirror = true
Tick(0.2)
near("a mirrored answer: the game's facing stands in", SurvivorUI_GuardianHeading(), 0)
camera.mirror = nil

SurvivorUIDB.guardiansNorth = true
camera.way = 2.4
Frame()
near("North up: the arrow keeps the guardian's bearing whichever way the camera looks", Angle(), Bearing())
check("North up: nothing is ahead", not SurvivorUI_GuardianCompass()[1].ahead)

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
