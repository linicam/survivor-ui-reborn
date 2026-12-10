-- Survivor UI - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor UI: the Shift button, Reborn's Divine Steed (or the dash, in a
-- mode whose Shift dashes), square in the action bar's look: the icon in a
-- thin black edge, the time to the next charge darkening it from the top, the
-- charges as small bars under it and the key under them, where the game's
-- own stands. Moved on its own (move mode, Shift button); off, the game's
-- round button comes back.
--
-- The game's own (AZSDashButton, its Dash.lua 0.8.15) keeps working under it,
-- made clear and deaf to the mouse: it still shows and hides as the server
-- says, and this one follows it. Its state is the game's AZS_DASH (n charges
-- of m, cd seconds to the next at GetTime() at, rc to recharge one, lg
-- legendary, k steed or dash, rd seconds of the ride left); a click is the
-- game's AZS_Dash(), the tooltip the game's own. Shift itself is watched by
-- the game, whatever button shows.

if SurvivorUI_Standby then return end

local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local FONT_BUMP = SurvivorUI_FONT_BUMP or 0
local NAME = "Shift button"
local SIZE = 36
local PIP_HEIGHT, PIP_GAP = 4, 2
local MOST_PIPS = 4
-- The game's icons for the two (Dash.lua's STEED_ICON and JUMP_ICON; its
-- class dashes are off in 0.8.15).
local STEED_ICON = "Interface\\Icons\\Ability_Mount_RidingHorse"
local DASH_ICON = "Interface\\Icons\\Ability_Rogue_Sprint"
local GOLD = { 1, 0.82, 0 }
local LEGENDARY = { 1, 0.5, 0 }

local Settings = SurvivorUI_DB

local function On()
	return Settings().dashButton ~= false
end

local function Native()
	return getglobal("AZSDashButton")
end

------------------------------------------------------------------------------
-- The button.

local button = CreateFrame("Button", "SurvivorUIDashButton", UIParent)
button:SetWidth(SIZE)
button:SetHeight(SIZE)
button:SetFrameStrata("LOW")
button:SetMovable(true)
button:SetClampedToScreen(true)
button:RegisterForClicks("LeftButtonUp")
button:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
button:SetBackdropColor(0.09, 0.09, 0.11, 1)
button:SetBackdropBorderColor(0, 0, 0, 1)
button:Hide()

button.icon = button:CreateTexture(nil, "ARTWORK")
button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

button.shade = button:CreateTexture(nil, "OVERLAY")
button.shade:SetTexture(FLAT)
button.shade:SetVertexColor(0, 0, 0, 0.6)
button.shade:SetPoint("TOPLEFT", button.icon, "TOPLEFT", 0, 0)
button.shade:SetPoint("TOPRIGHT", button.icon, "TOPRIGHT", 0, 0)
button.shade:Hide()

button.hover = button:CreateTexture(nil, "HIGHLIGHT")
button.hover:SetTexture(FLAT)
button.hover:SetBlendMode("ADD")
button.hover:SetVertexColor(1, 1, 1, 0.12)
button.hover:SetAllPoints(button.icon)

local words = CreateFrame("Frame", nil, button)
words:SetAllPoints(button)
words:SetFrameLevel(button:GetFrameLevel() + 2)

button.time = words:CreateFontString(nil, "OVERLAY")
button.time:SetFont(SurvivorUI_FONT, 14 + FONT_BUMP, "OUTLINE")
button.time:SetPoint("CENTER", button, "CENTER", 0, 0)

button.key = words:CreateFontString(nil, "OVERLAY")
button.key:SetFont(SurvivorUI_FONT, 10 + FONT_BUMP, "OUTLINE")
button.key:SetPoint("TOP", button, "BOTTOM", 0, -(2 * PIP_GAP + PIP_HEIGHT))
button.key:SetTextColor(0.85, 0.85, 0.85)

button.pips = {}
for index = 1, MOST_PIPS do
	local pip = CreateFrame("Frame", nil, button)
	pip:SetHeight(PIP_HEIGHT)
	pip:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
	pip:SetBackdropBorderColor(0, 0, 0, 1)
	pip:Hide()
	button.pips[index] = pip
end

------------------------------------------------------------------------------
-- The time to the next charge holds while the game holds it (Dash.lua's
-- HoldCooldown): paused, choosing, or a hand of cards up, from the moment
-- the line says so. The game moves AZS_DASH.at on as it lets go, so only the
-- hold itself is kept here.

local phase, cardsUp, heldAt

local function Hold()
	local hold = phase == "paused" or phase == "choosing" or cardsUp
	if hold and not heldAt then
		heldAt = GetTime()
	elseif not hold then
		heldAt = nil
	end
end

local function Remaining(now)
	local d = AZS_DASH
	local at = tonumber(d.at) or now
	return (tonumber(d.cd) or 0) - ((heldAt and math.max(heldAt, at) or now) - at)
end

if AZS and type(AZS.On) == "function" and AZS_Fields then
	AZS.On("AZSRUN", function(message)
		phase = AZS_Fields(message).ph
		Hold()
	end)
	AZS.On("AZSCARDS", function(message)
		local kind = AZS_Fields(message).kind
		cardsUp = kind == "spell" or kind == "jewel"
		Hold()
	end)
end

local function Paint(d, now)
	local most = math.min(tonumber(d.m) or 2, MOST_PIPS)
	local have = tonumber(d.n) or 0
	button.icon:SetTexture(d.k == "steed" and STEED_ICON or DASH_ICON)
	local shade = have > 0 and 1 or 0.4
	button.icon:SetVertexColor(shade, shade, shade)

	local remaining = have < most and Remaining(now) or 0
	if remaining > 0 then
		local share = remaining / math.max(remaining, tonumber(d.rc) or remaining)
		button.shade:SetHeight(math.max(1, (SIZE - 2) * share))
		button.shade:Show()
		-- As the action bar's numbers: tenths under 10 seconds, red for the last 2.
		button.time:SetText(remaining >= 10 and math.floor(remaining) or string.format("%.1f", remaining))
		if remaining <= 2 then
			button.time:SetTextColor(1, 0.25, 0.25)
		else
			button.time:SetTextColor(1, 0.95, 0.6)
		end
	else
		button.shade:Hide()
		button.time:SetText("")
	end

	local width = math.floor((SIZE - (most - 1) * PIP_GAP) / most)
	local left = math.floor((SIZE - most * width - (most - 1) * PIP_GAP) / 2)
	for index = 1, MOST_PIPS do
		local pip = button.pips[index]
		if index <= most then
			pip:SetWidth(width)
			pip:ClearAllPoints()
			pip:SetPoint("TOPLEFT", button, "BOTTOMLEFT", left + (index - 1) * (width + PIP_GAP), -PIP_GAP)
			if index <= have then
				pip:SetBackdropColor(GOLD[1], GOLD[2], GOLD[3], 1)
			else
				pip:SetBackdropColor(0.16, 0.16, 0.18, 1)
			end
			pip:Show()
		else
			pip:Hide()
		end
	end

	local native = Native()
	button.key:SetText(native and native.key and native.key:GetText() or "")

	local edge = (d.k == "steed" and (tonumber(d.rd) or 0) > 0 and GOLD) or ((tonumber(d.lg) or 0) == 1 and LEGENDARY)
	if button.hot then
		button:SetBackdropBorderColor(1, 1, 1, 1)
	elseif edge then
		button:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
	else
		button:SetBackdropBorderColor(0, 0, 0, 1)
	end
end

button:SetScript("OnClick", function()
	if AZS_Dash then
		AZS_Dash()
	end
end)

button:SetScript("OnEnter", function()
	this.hot = true
	local native = Native()
	local show = native and native:GetScript("OnEnter")
	if show then
		show(this)
	end
end)

button:SetScript("OnLeave", function()
	this.hot = nil
	GameTooltip:Hide()
end)

------------------------------------------------------------------------------
-- The game's button made clear and deaf while this one stands in for it;
-- itself again when this one is off.

local nativeAway

local function ApplyNative()
	local native = Native()
	local away = On() and native ~= nil
	if not native or away == nativeAway then
		return
	end
	nativeAway = away
	native:SetAlpha(away and 0 or 1)
	native:EnableMouse(not away)
end

function SurvivorUI_ToggleDashButton()
	local settings = Settings()
	settings.dashButton = not On()
	ApplyNative()
	DEFAULT_CHAT_FRAME:AddMessage(SurvivorUI_T(On() and "Survivor UI: the Shift button is Survivor UI's."
		or "Survivor UI: the Shift button is the game's again."))
end

function SurvivorUI_DashButtonOn()
	return On()
end

------------------------------------------------------------------------------
-- Shown while the game's is; a sample of two charges while it is being
-- placed (move mode, Alt).

local SAMPLE = { n = 1, m = 2, cd = 4, at = 0, rc = 6, k = "steed", rd = 0, lg = 0 }

local elapsed = 0
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function()
	elapsed = elapsed + arg1
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	ApplyNative()
	local native, now = Native(), GetTime()
	if On() and native and AZS_DASH and native:IsShown() then
		Paint(AZS_DASH, now)
		button:Show()
	elseif On() and native and SurvivorUI_Placing and SurvivorUI_Placing(NAME) then
		SAMPLE.at = now
		Paint(SAMPLE, now)
		button:Show()
	else
		button:Hide()
	end
end)

------------------------------------------------------------------------------
-- Its place: about the game's own button's (Dash.lua's BOTTOMLEFT 440, 48),
-- low on the left, until moved; once moved, kept by its top left. Over the
-- action bar's end it stood by the hero, in the middle of the fight
-- (2026-12-10). 456: clear of the chat, 430 wide from 8 (Mover.lua's
-- ChatDefault and the stock ChatFrame1).

local function DefaultPlace()
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 456, 48)
end

local function RestorePlace()
	button:ClearAllPoints()
	local db = SurvivorUIDB
	if db and db.dashLeft and db.dashTop then
		button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.dashLeft, db.dashTop)
	else
		DefaultPlace()
	end
end

local function SavePlace()
	local db = Settings()
	db.dashLeft = math.floor(button:GetLeft() + 0.5)
	db.dashTop = math.floor(button:GetTop() + 0.5)
	RestorePlace()
end

DefaultPlace()
if SurvivorUI_RegisterMover then
	SurvivorUI_RegisterMover(button, NAME, SavePlace, nil, function()
		local db = Settings()
		db.dashLeft, db.dashTop = nil, nil
		RestorePlace()
	end)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", RestorePlace)
