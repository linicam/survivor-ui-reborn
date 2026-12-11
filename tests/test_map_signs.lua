-- Host regressions for MapSigns.lua on the frame stand-in: the game's own map
-- signs and its run map (0.8.16) in the look its interface gives them, which
-- the game leaves plain while that interface stands aside for Survivor UI.
-- The game's frames are stood in for as its Chests.lua, Rift.lua, Lairs.lua,
-- Revive.lua and RunMap.lua build them.
-- Run from the repository root: lua tests/test_map_signs.lua
table.getn = table.getn or function(t) return #t end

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
function getglobal(key) return _G[key] end
function GetAddOnInfo(name) return name, name, "", 1, 1, nil end
function hooksecurefunc(name, after)
	local before = _G[name]
	_G[name] = function(...) before(...); after(...) end
end
SurvivorUIDB = {}
function SurvivorUI_DB() return SurvivorUIDB end
SurvivorUI_FONT = "Fonts\\ARKai_T.ttf"
AZS_L = { Guardian = "Guardian", Awake = "Awake", Asleep = "Asleep", Boss = "Boss", Guardians = "Guardians", Elites = "Elites" }

local MENU = "Interface\\AddOns\\AzerothSurvivors\\Menu\\"
local KIT = "Interface\\AddOns\\AzerothSurvivorsUI\\Assets\\"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local RAISE = "Interface\\Icons\\Spell_Holy_Resurrection"

Minimap = Frames.CreateFrame("Frame", "Minimap", UIParent)
local chest = Frames.CreateFrame("Frame", nil, Minimap)
chest.iconName = "AZSChestPin1Icon"
chest.rim, chest.icon = chest:CreateTexture(), chest:CreateTexture()
chest.kind = 1
local rift = Frames.CreateFrame("Frame", nil, Minimap)
rift.iconName = "AZSRiftPin1Icon"
rift.rim, rift.icon, rift.arrow = rift:CreateTexture(), rift:CreateTexture(), rift:CreateTexture()
rift.kind = "c"
local lair = Frames.CreateFrame("Frame", nil, Minimap)
lair.skull, lair.arrow = lair:CreateTexture(), lair:CreateTexture()
lair.arrow:SetVertexColor(1, 0.2, 0.15)
lair.skullTexture = SKULL
local friend
local passes = 0
function AZS_UpdateChestPins() passes = passes + 1 end
function AZS_UpdateRiftMarks() rift.rim:Show() end
function AZS_UpdateLairMarks() end

local stockPoints = {
	{ key = "lair1", icon = SKULL, size = 22, detail = "Guardian, Awake" },
	{ key = "lair2", icon = SKULL, size = 22, detail = "Guardian, Asleep" },
	{ key = "friend1", icon = RAISE, size = 20 },
	{ key = "chest1", icon = MENU .. "minimap-cache", size = 32 },
}
function AZS_RunMapPoints()
	local list = {}
	for index, point in ipairs(stockPoints) do
		list[index] = { key = point.key, icon = point.icon, size = point.size, detail = point.detail }
	end
	return list
end
function AZS_RunMapTasks()
	return { { SKULL, "Boss 1:20" }, { SKULL, "Guardians 2" }, { SKULL, "Elites 3" }, { SKULL, "4.2K" } }
end

local win = Frames.CreateFrame("Frame", "AZSRunMap", UIParent)
win:SetFrameLevel(5)
local body = Frames.CreateFrame("Frame", nil, win)
local edge = Frames.CreateFrame("Frame", nil, win)
edge:SetFrameLevel(25)
local deco = Frames.CreateFrame("Frame", nil, win)
deco:SetFrameLevel(15)
local title = Frames.CreateFrame("Frame", nil, deco)
local zoneName = title:CreateFontString()
zoneName:SetFont("Fonts\\FRIZQT__.TTF", 20)
local tasks = Frames.CreateFrame("Frame", nil, deco)
local legend = Frames.CreateFrame("Frame", nil, deco)
local tab = Frames.CreateFrame("Button", nil, deco)
tab:SetScript("OnClick", function() end)
tab:SetScript("OnEnter", function() end)
tab:SetScript("OnLeave", function() end)
win:SetScript("OnShow", function() end)
win:SetScript("OnUpdate", function() end)

dofile("SurvivorUI/MapSigns.lua")

AZS_UpdateChestPins()
AZS_UpdateRiftMarks()
AZS_UpdateLairMarks()
check("the game's pass still runs", passes == 1)
check("a boss chest: the stone-ring sign, the game's size, no disc",
	chest.icon.texture == MENU .. "minimap-boss-chest" and chest:GetWidth() == 22 and not chest.rim:IsShown(), chest.icon.texture)
check("a rift crystal: its sign over the rim the game shows each pass",
	rift.icon.texture == MENU .. "minimap-rift-crystal" and rift.icon:GetWidth() == 20 and not rift.rim:IsShown(), rift.icon.texture)
check("an awake guardian: the red skull badge", lair.skull.texture == KIT .. "icon_badges_boss" and lair.skull:GetWidth() == 40,
	lair.skull.texture)
lair.arrow:SetVertexColor(1, 0.7, 0.2)
AZS_UpdateLairMarks()
check("asleep: the gold one", lair.skull.texture == KIT .. "icon_classification_elite", lair.skull.texture)

friend = Frames.CreateFrame("Frame", nil, Minimap)
friend.arrow, friend.icon = friend:CreateTexture(), friend:CreateTexture()
friend.icon:SetTexture(RAISE)
AZS_UpdateChestPins()
check("a downed friend found at the next pass: the grey skull", friend.icon.texture == KIT .. "icon_skull_dead"
	and friend.icon:GetWidth() == 38, friend.icon.texture)

local points = AZS_RunMapPoints()
check("run map: guardians' badges by their state, at the game's size",
	points[1].icon == KIT .. "icon_badges_boss" and points[2].icon == KIT .. "icon_classification_elite" and points[1].size == 56)
check("run map: a downed friend's skull; a chest untouched",
	points[3].icon == KIT .. "icon_skull_dead" and points[3].size == 52 and points[4].icon == MENU .. "minimap-cache")
local list = AZS_RunMapTasks()
check("run map tasks: boss and guardians red, elites gold, kills the skull",
	list[1][1] == KIT .. "icon_badges_boss" and list[2][1] == KIT .. "icon_badges_boss"
	and list[3][1] == KIT .. "icon_classification_elite" and list[4][1] == KIT .. "icon_skull")

win.scripts.OnShow()
check("run map: a thin gold edge", edge.backdrop and edge.backdrop.edgeSize == 1 and edge.borderColor[1] == 1)
check("run map: the legend and its tab as the addon's panels", legend.backdrop.edgeSize == 1 and tab.backdrop.edgeSize == 1
	and tab.borderColor[1] < 0.5)
check("run map: its lines in the addon's font, at the game's size", zoneName.fontPath == SurvivorUI_FONT and zoneName.fontSize == 20)
tab.scripts.OnEnter()
check("the tab lights gold on hover", tab.borderColor[1] == 1 and tab.borderColor[2] > 0.8)
tab.scripts.OnLeave()

SurvivorUI_ToggleMapSigns()
AZS_UpdateRiftMarks()
check("off: the chest's disc back, the game to dress it again", chest.rim:IsShown() and chest:GetWidth() == 18 and chest.kind == nil)
check("off: the rift's rim back and its kind for the game to set", rift.rim:IsShown() and rift.kind == nil)
check("off: the lair's skull for the game to set", lair.skullTexture == nil and lair.skull:GetWidth() == 16)
check("off: the friend's resurrection icon", friend.icon.texture == RAISE and friend.icon:GetWidth() == 14)
check("off: the run map's own icons", AZS_RunMapPoints()[1].icon == SKULL and AZS_RunMapTasks()[1][1] == SKULL)
check("off: its edge, panels and font back", edge.backdrop.edgeSize == 16 and legend.backdrop.edgeSize == 16
	and zoneName.fontPath == "Fonts\\FRIZQT__.TTF")
SurvivorUI_ToggleMapSigns()
chest.kind = 1
AZS_UpdateChestPins()
check("on again", chest.icon.texture == MENU .. "minimap-boss-chest" and edge.backdrop.edgeSize == 1)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
