-- Survivor UI - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor UI: the game's own map signs, and its run map (M), in their 0.8.16
-- look. The game picks that look as its files load, by
-- IsAddOnLoaded("AzerothSurvivorsUI"), and its interface answers nil for
-- itself while it stands aside for Survivor UI (its Core/Conflicts.lua): the
-- game then draws its plain ones, stock icons on coloured discs. Here, as the
-- game draws them with its interface: on the minimap the caches' and the
-- rift's signs in a stone ring (the game's Menu\minimap-*), a guardian's skull
-- badge, red awake and gold asleep, a downed friend's grey skull; on the run
-- map the same, and its window in Survivor UI's look: a thin gold edge, the
-- panels' colours, the addon's font. Off (Modules, Map signs): the plain ones.

if SurvivorUI_Standby then return end

local MENU = "Interface\\AddOns\\AzerothSurvivors\\Menu\\"
local KIT = "Interface\\AddOns\\AzerothSurvivorsUI\\Assets\\"
local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local STOCK_SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local STOCK_FRIEND = "Interface\\Icons\\Spell_Holy_Resurrection"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local TOOLTIP_BG = "Interface\\Tooltips\\UI-Tooltip-Background"

-- The kit's art ships with the game; a player may have deleted its folder.
local KIT_THERE = false
if GetAddOnInfo then
	local name, _, _, _, _, reason = GetAddOnInfo("AzerothSurvivorsUI")
	KIT_THERE = name ~= nil and reason ~= "MISSING"
end
local SKULL_AWAKE = KIT .. "icon_badges_boss"
local SKULL_ASLEEP = KIT .. "icon_classification_elite"
local SKULL_DEAD = KIT .. "icon_skull_dead"
local KILLS = KIT .. "icon_skull"

-- The game's sizes for them (Chests.lua, Rift.lua, Lairs.lua, Revive.lua and
-- RunMap.lua, 0.8.16): a badge's art fills about half of its texture, the
-- dead skull's a third, the rest soft shadow.
local CHEST_SIGNS = { [0] = MENU .. "minimap-cache", MENU .. "minimap-boss-chest", MENU .. "minimap-cursed-chest" }
local RIFT_SIGNS = { c = MENU .. "minimap-rift-crystal", p = MENU .. "minimap-portal-sealed",
	o = MENU .. "minimap-portal-open", v = MENU .. "minimap-vault" }
local CHEST_SIZE, CHEST_STOCK = 22, 18
local CRYSTAL_SIZE, PORTAL_SIZE = 20, 24
local LAIR_SIZE, LAIR_STOCK = 40, 16
local FRIEND_SIZE, FRIEND_STOCK = 38, 14
local MAP_SKULL, MAP_FRIEND = 56, 52
-- The plain pins' rim around the round icon (Chests.lua and Rift.lua's RIM).
local RIM = 2

local function On()
	local db = SurvivorUIDB
	return not db or db.mapSigns ~= false
end

function SurvivorUI_MapSignsOn()
	return On()
end

------------------------------------------------------------------------------
-- The minimap's: the game's frames on it, told apart by what the game hangs
-- on them, found again whenever the minimap gains a child.

local found = { chests = {}, rift = {}, lairs = {}, friends = {} }
local counted

local function Find()
	if not Minimap then
		return
	end
	local children = { Minimap:GetChildren() }
	if table.getn(children) == counted then
		return
	end
	counted = table.getn(children)
	found = { chests = {}, rift = {}, lairs = {}, friends = {} }
	for _, child in ipairs(children) do
		local name = type(child.iconName) == "string" and child.iconName or ""
		if string.find(name, "^AZSChestPin") then
			table.insert(found.chests, child)
		elseif string.find(name, "^AZSRiftPin") then
			table.insert(found.rift, child)
		elseif child.skull and child.arrow then
			table.insert(found.lairs, child)
		elseif child.icon and child.arrow and child.icon.GetTexture then
			local texture = string.lower(child.icon:GetTexture() or "")
			if string.find(texture, "spell_holy_resurrection", 1, true) or string.find(texture, "icon_skull_dead", 1, true) then
				table.insert(found.friends, child)
			end
		end
	end
end

local function DressChests(on)
	for _, pin in ipairs(found.chests) do
		if on then
			local sign = CHEST_SIGNS[pin.kind or 0] or CHEST_SIGNS[0]
			if pin.suiSign ~= sign then
				if not pin.suiSign then
					pin:SetWidth(CHEST_SIZE)
					pin:SetHeight(CHEST_SIZE)
					if pin.rim then pin.rim:Hide() end
					pin.icon:ClearAllPoints()
					pin.icon:SetAllPoints(pin)
				end
				pin.icon:SetTexture(sign)
				pin.suiSign = sign
			end
		elseif pin.suiSign then
			pin.suiSign = nil
			pin:SetWidth(CHEST_STOCK)
			pin:SetHeight(CHEST_STOCK)
			if pin.rim then pin.rim:Show() end
			pin.icon:ClearAllPoints()
			pin.icon:SetPoint("TOPLEFT", pin, "TOPLEFT", RIM, -RIM)
			pin.icon:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", -RIM, RIM)
			-- The game dresses it again at its next pass (its SetPinKind).
			pin.kind = nil
		end
	end
end

local function DressRift(on)
	for _, mark in ipairs(found.rift) do
		if on then
			-- The game shows the rim again on every pass, while the mark is in reach.
			if mark.rim then mark.rim:Hide() end
			-- Any other letter is a portal, as the game draws it.
			local sign = RIFT_SIGNS[mark.kind] or RIFT_SIGNS.p
			if mark.suiSign ~= sign then
				if not mark.suiSign then
					mark.icon:ClearAllPoints()
					mark.icon:SetPoint("CENTER", mark, "CENTER", 0, 0)
				end
				local size = mark.kind == "c" and CRYSTAL_SIZE or PORTAL_SIZE
				mark.icon:SetWidth(size)
				mark.icon:SetHeight(size)
				mark.icon:SetTexture(sign)
				mark.suiSign = sign
			end
		elseif mark.suiSign then
			mark.suiSign = nil
			if mark.rim then
				mark.icon:ClearAllPoints()
				mark.icon:SetPoint("TOPLEFT", mark.rim, "TOPLEFT", RIM, -RIM)
				mark.icon:SetPoint("BOTTOMRIGHT", mark.rim, "BOTTOMRIGHT", -RIM, RIM)
			end
			mark.kind = nil
		end
	end
end

local function DressLairs(on)
	for _, mark in ipairs(found.lairs) do
		if on and KIT_THERE then
			-- Awake or asleep as the game tints the arrow: red (1, 0.2, 0.15)
			-- or amber (1, 0.7, 0.2).
			local _, green = mark.arrow:GetVertexColor()
			local sign = (green or 1) < 0.45 and SKULL_AWAKE or SKULL_ASLEEP
			if mark.suiSign ~= sign then
				mark.skull:SetWidth(LAIR_SIZE)
				mark.skull:SetHeight(LAIR_SIZE)
				mark.skull:SetTexture(sign)
				mark.suiSign = sign
			end
		elseif mark.suiSign then
			mark.suiSign = nil
			mark.skull:SetWidth(LAIR_STOCK)
			mark.skull:SetHeight(LAIR_STOCK)
			-- The game sets its skull again at its next pass.
			mark.skullTexture = nil
		end
	end
end

local function DressFriends(on)
	for _, mark in ipairs(found.friends) do
		local dress = on and KIT_THERE
		if dress ~= (mark.suiSign == true) then
			mark.suiSign = dress
			mark.icon:SetTexture(dress and SKULL_DEAD or STOCK_FRIEND)
			mark.icon:SetWidth(dress and FRIEND_SIZE or FRIEND_STOCK)
			mark.icon:SetHeight(dress and FRIEND_SIZE or FRIEND_STOCK)
		end
	end
end

-- After each of the game's passes, so its plain look never shows a frame.
local function AfterChests()
	Find()
	DressChests(On())
	-- A downed friend's mark keeps the look it is given: dressed once found.
	DressFriends(On())
end

local function AfterRift()
	Find()
	DressRift(On())
end

local function AfterLairs()
	Find()
	DressLairs(On())
end

if hooksecurefunc then
	if AZS_UpdateChestPins then hooksecurefunc("AZS_UpdateChestPins", AfterChests) end
	if AZS_UpdateRiftMarks then hooksecurefunc("AZS_UpdateRiftMarks", AfterRift) end
	if AZS_UpdateLairMarks then hooksecurefunc("AZS_UpdateLairMarks", AfterLairs) end
end

------------------------------------------------------------------------------
-- The run map's points and tasks (RunMap.lua's AZS_RunMapPoints and
-- AZS_RunMapTasks, read by the map at each refresh): the plain skull and the
-- resurrection icon as the game's interface would have them.

local L = AZS_L or {}

local function Starts(text, word)
	return word ~= nil and string.sub(text or "", 1, string.len(word)) == word
end

local stockPoints = AZS_RunMapPoints
if stockPoints then
	AZS_RunMapPoints = function()
		local list = stockPoints()
		if On() and KIT_THERE then
			local awake = (L["Guardian"] or "") .. ", " .. (L["Awake"] or "")
			for _, point in ipairs(list) do
				if point.icon == STOCK_SKULL and Starts(point.key, "lair") then
					point.icon, point.size = point.detail == awake and SKULL_AWAKE or SKULL_ASLEEP, MAP_SKULL
				elseif point.icon == STOCK_FRIEND then
					point.icon, point.size = SKULL_DEAD, MAP_FRIEND
				end
			end
		end
		return list
	end
end

local stockTasks = AZS_RunMapTasks
if stockTasks then
	AZS_RunMapTasks = function()
		local list = stockTasks()
		if On() and KIT_THERE then
			for _, task in ipairs(list) do
				if task[1] == STOCK_SKULL then
					if Starts(task[2], L["Elites"]) then
						task[1] = SKULL_ASLEEP
					elseif Starts(task[2], L["Boss"]) or Starts(task[2], L["Guardians"]) then
						task[1] = SKULL_AWAKE
					else
						task[1] = KILLS
					end
				end
			end
		end
		return list
	end
end

------------------------------------------------------------------------------
-- The run map's window: its edge, the legend and its tab, and every line in
-- the addon's font. The game builds it as body, edge, deco (each at its own
-- level over the window), and the legend and its tab last in deco.

local TINTED = { bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
local THIN = { edgeFile = FLAT, edgeSize = 1 }
local STOCK_EDGE = { edgeFile = TOOLTIP_BORDER, edgeSize = 16, tile = true, insets = { left = 4, right = 4, top = 4, bottom = 4 } }
local STOCK_PANEL = { bgFile = TOOLTIP_BG, edgeFile = TOOLTIP_BORDER, edgeSize = 16, tile = true,
	insets = { left = 4, right = 4, top = 4, bottom = 4 } }

local map = {}

local function Parts()
	local win = getglobal("AZSRunMap")
	if map.win or not win then
		return map.win ~= nil
	end
	local _, edge, deco = win:GetChildren()
	local level = win:GetFrameLevel()
	if not (edge and deco and edge.SetBackdrop and edge:GetFrameLevel() == level + 20 and deco:GetFrameLevel() == level + 10) then
		return false
	end
	local _, _, legend, tab = deco:GetChildren()
	if not (legend and tab and legend.SetBackdrop and tab:GetObjectType() == "Button") then
		return false
	end
	map.win, map.edge, map.legend, map.tab = win, edge, legend, tab
	return true
end

local function Panel(frame, on)
	frame:SetBackdrop(on and TINTED or STOCK_PANEL)
	if on then
		frame:SetBackdropColor(0.04, 0.04, 0.07, 0.9)
		frame:SetBackdropBorderColor(0.3, 0.3, 0.36, 1)
	else
		frame:SetBackdropColor(0.09, 0.09, 0.1, 0.9)
		frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	end
end

-- Each line in the addon's font at the size the game gave it, its own kept
-- to give back.
local function Fonts(frame, on)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == "FontString" then
			if on and not region.suiStock then
				local path, size, flags = region:GetFont()
				if size then
					region.suiStock = { path, size, flags }
					region:SetFont(SurvivorUI_FONT or path, size, "OUTLINE")
				end
			elseif not on and region.suiStock then
				region:SetFont(region.suiStock[1], region.suiStock[2], region.suiStock[3])
				region.suiStock = nil
			end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		Fonts(child, on)
	end
end

local function DressMap()
	if not Parts() then
		return
	end
	local on = On()
	if on ~= map.dressed then
		map.dressed = on
		local edge, win = map.edge, map.win
		edge:ClearAllPoints()
		edge:SetPoint("TOPLEFT", win, "TOPLEFT", on and -1 or -6, on and 1 or 6)
		edge:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", on and 1 or 6, on and -1 or -6)
		edge:SetBackdrop(on and THIN or STOCK_EDGE)
		if on then
			edge:SetBackdropBorderColor(1, 0.82, 0, 0.6)
		else
			edge:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
		end
		Panel(map.legend, on)
		Panel(map.tab, on)
	end
	Fonts(map.win, on)
end

if Parts() then
	local since = 0
	map.win:HookScript("OnShow", DressMap)
	-- The legend's rows and the tasks' labels come as they are first needed.
	map.win:HookScript("OnUpdate", function(_, elapsed)
		since = since + (elapsed or arg1 or 0)
		if since >= 0.5 then
			since = 0
			DressMap()
		end
	end)
	map.tab:HookScript("OnClick", DressMap)
	map.tab:HookScript("OnEnter", function()
		if On() then map.tab:SetBackdropBorderColor(1, 0.82, 0, 1) end
	end)
	map.tab:HookScript("OnLeave", function()
		if On() then map.tab:SetBackdropBorderColor(0.3, 0.3, 0.36, 1) end
	end)
end

------------------------------------------------------------------------------

function SurvivorUI_ToggleMapSigns()
	local db = SurvivorUI_DB()
	db.mapSigns = not On()
	Find()
	local on = On()
	DressChests(on)
	DressRift(on)
	DressLairs(on)
	DressFriends(on)
	DressMap()
end
