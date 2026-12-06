-- Host regressions for the guardians' arrows (Guardians.lua) on the frame
-- stand-in: straight up is the way the hero last walked, not the facing the
-- game reports, which stays the camera's way as the hero walks.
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
	check(name, got and math.abs(got - want) < 0.06, "got=" .. tostring(got) .. " want=" .. tostring(want))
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

-- The game's facing: the camera's way, the same whichever way the hero walks.
local CAMERA = 1.6
local hero = { x = 1000, y = 2000 }
function SurvivorUI_HeroWorld() return hero.x, hero.y, -CAMERA end
function SurvivorUI_WorldWay(px, py, x, y) return py - y, px - x end

local runTime = 30
function AZS_GetPhase() return "playing" end
function AZS_GetRunTime() return runTime end
-- One lair 60 yards north of where the hero starts (in the world, x runs north).
local lairs = { { index = 1, state = "asleep", name = "Guardian", id = 7, x = 1060, y = 2000 } }
function AZS_GetLairs() return lairs end

local regionsBefore = #Frames.regions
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

Tick(1)
near("standing at the start, the game's facing stands in", SurvivorUI_GuardianHeading(), -CAMERA)

Walk(0, 10)
near("walked east: straight ahead is east", SurvivorUI_GuardianHeading(), math.pi / 2)
near("walked east: the guardian to the north points left", Angle(), Bearing() - math.pi / 2)

Tick(3)
near("standing still keeps the way last walked", Angle(), Bearing() - math.pi / 2)

Walk(10, 0)
near("walked north: straight ahead is north", SurvivorUI_GuardianHeading(), 0)
near("walked north: the guardian ahead points by its bearing", Angle(), Bearing())
check("walked straight at it: the guardian is ahead", SurvivorUI_GuardianCompass()[1].ahead == true)

Walk(0, -10)
near("walked west: the guardian to the north points right", Angle(), Bearing() + math.pi / 2)

hero.x = hero.x - 100
Tick(1)
near("a 100-yard jump is no walk", SurvivorUI_GuardianHeading(), -math.pi / 2)

SurvivorUIDB.guardiansNorth = true
hero.x, hero.y = 1000, 2000
Tick(0.2)
Walk(0, 10)
near("North up: the arrow keeps the guardian's bearing whichever way walked", Angle(), Bearing())
check("North up: nothing is ahead", not SurvivorUI_GuardianCompass()[1].ahead)

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
