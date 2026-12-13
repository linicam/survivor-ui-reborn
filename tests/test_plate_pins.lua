-- Host regressions for Survivor Plates' pinned plates on the frame stand-in:
-- a large enemy whose plate stands over the top of the screen (Festergut's,
-- 2026-12-10) is pinned to the top edge over it, with the game's health.
-- Run from the repository root: lua tests/test_plate_pins.lua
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
WorldFrame = Frames.CreateFrame("Frame", "WorldFrame")
WorldFrame:SetAllPoints(UIParent)
WorldFrame.GetNumChildren = function() return 0 end
function UnitExists() return false end
function UnitName() return nil end
function UnitCanAttack() return false end
function GetNumPartyMembers() return 0 end
function ShowNameplates() end
function HideNameplates() end
function GetCVar() return "0" end
function GetCursorPosition() return 0, 0 end
function GetMouseFocus() return nil end
function IsMouseButtonDown() return false end
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SurvivorPlatesDB = { defaults = 8, show = { normal = false, elite = true, guardian = true, boss = true, rift = true } }

local catalog = {
	{ anchorId = "unit:41", unitId = 41, kind = "boss", name = "Festergut", state = "alive" },
	{ anchorId = "unit:42", unitId = 42, kind = "guardian", name = "Spire Frostwyrm", state = "alive" },
	{ anchorId = "unit:43", unitId = 43, kind = "elite", name = "Plagued Zombie", state = "alive" },
}
function AZS_GetWorldAnchors() return { entries = catalog } end
-- Feet at y 300; the overhead spot as high as `tall` says (the screen is 720 tall); x apart.
local tall = { ["unit:41"] = 900, ["unit:42"] = 500, ["unit:43"] = 900 }
local across = { ["unit:41"] = 400, ["unit:42"] = 700, ["unit:43"] = 900 }
local offscreen = {}
function AZS_ProjectWorldAnchors(requests)
	local entries = {}
	for index, request in ipairs(requests) do
		local id = request.anchorId
		if request.attachment == "overhead" and offscreen[id] then
			entries[index] = { state = "offscreen" }
		else
			entries[index] = { state = "onScreen", x = across[id], y = request.attachment == "position" and 300 or tall[id] }
		end
	end
	return { entries = entries }
end
local handler
function AZS_RegisterWorldAnchorFrameHandler(fn) handler = fn end
AZS_UNITS = { { kind = "boss", id = 41, name = "Festergut", hp = 3000, hpm = 4000 } }
AZS_UNITS_UPDATED = 1
AZS_LAIRS = { { index = 1, state = "awake", name = "Spire Frostwyrm", id = 42, hp = 500, hpm = 1000 } }

local regionsBefore = #Frames.regions
dofile("SurvivorPlates/SurvivorPlates.lua")
local updates = {}
for index = regionsBefore + 1, #Frames.regions do
	local region = Frames.regions[index]
	if region.scripts and region.scripts.OnUpdate then
		table.insert(updates, region.scripts.OnUpdate)
	end
end
local function Tick()
	now = now + 0.3
	arg1 = 0.3
	for _, run in ipairs(updates) do
		this = nil
		run()
	end
	handler()
end

local function Pins()
	local list = {}
	for _, region in ipairs(Frames.regions) do
		if region.survivorPin == nil and region.kind == "Frame" and region.parent == UIParent and region:IsVisible()
				and region.childFrames[1] and region.childFrames[1].bar then
			local overlay = region.childFrames[1]
			local _, _, _, x, y = region:GetPoint(1)
			table.insert(list, { x = x, y = y, name = overlay.name.text, share = overlay.share.text, kind = overlay.kind })
		end
	end
	table.sort(list, function(a, b) return a.x < b.x end)
	return list
end

check("the handler is registered", handler ~= nil)
Tick()
local list = Pins()
check("a boss whose overhead spot is over the top: pinned at the top edge over it",
	list[1] and list[1].name == "Festergut" and list[1].x == 400 and list[1].y == 720 - 70, list[1] and (list[1].x .. "," .. list[1].y))
check("in a boss's look, with the game's health", list[1] and list[1].kind == "boss" and list[1].share == "75%",
	list[1] and (tostring(list[1].kind) .. " " .. tostring(list[1].share)))
check("a guardian whose plate fits under the top: not pinned, and an elite never",
	table.getn(list) == 1, table.getn(list))

tall["unit:42"], offscreen["unit:42"] = nil, true
Tick()
list = Pins()
check("a guardian whose overhead spot is off the screen: pinned, with its lair's health",
	table.getn(list) == 2 and list[2].name == "Spire Frostwyrm" and list[2].share == "50%" and list[2].kind == "guardian",
	table.getn(list))

across["unit:42"] = 410
Tick()
list = Pins()
check("two close together: side by side", table.getn(list) == 2 and list[2].x - list[1].x >= 50, list[2] and (list[2].x - list[1].x))

SurvivorPlatesDB.show.boss = false
Tick()
list = Pins()
check("a kind switched off: not pinned", table.getn(list) == 1 and list[1].name == "Spire Frostwyrm", table.getn(list))
SurvivorPlatesDB.show.boss = true

-- A creature of a boss's rank the game does not list (Maloriak with
-- Nefarian, 2026-12-12): the anchors call it a boss, the plates do not.
local recorded = {}
function SurvivorUI_UnlistedBoss(entry) table.insert(recorded, entry.name) return true end
catalog = {
	{ anchorId = "unit:41", unitId = 41, kind = "boss", name = "Festergut", state = "alive" },
	{ anchorId = "unit:44", unitId = 44, kind = "boss", name = "Maloriak", state = "alive" },
}
tall["unit:44"], across["unit:44"] = 900, 900
Tick()
list = Pins()
check("a boss-ranked creature the game does not list: not pinned",
	table.getn(list) == 1 and list[1].name == "Festergut", table.getn(list))
check("its first sight handed to Survivor UI's recorder", recorded[1] == "Maloriak", recorded[1])

AZS_UNITS[2] = { kind = "boss", id = 44, name = "Maloriak", hp = 1000, hpm = 4000 }
AZS_UNITS_UPDATED = 2
Tick()
Tick()
list = Pins()
check("listed by the game: a boss's pin again, with its health",
	table.getn(list) == 2 and list[2].name == "Maloriak" and list[2].kind == "boss" and list[2].share == "25%",
	list[2] and (tostring(list[2].kind) .. " " .. tostring(list[2].share)))
SurvivorUI_UnlistedBoss = nil

catalog = {}
now = now + 1
Tick()
check("the enemies gone: no pins", table.getn(Pins()) == 0, table.getn(Pins()))

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
