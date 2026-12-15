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
--
-- Beside it, in the same look, the Set Effect and Trinket keys (the game's
-- Keys.lua, 0.8.20): each while something wants a press (a set or pack
-- effect, a trinket used by hand), dim until ready, the cooldown darkening
-- it, Darkness's time left in gold while it lasts. The game draws them only
-- on a touch screen. Their state is the game's AZS_SetKeyState() and
-- AZS_TrinketKeyState(); a click is AZS_SetKey() or AZS_TrinketKey(), as
-- the keys (AZS_SET, AZS_TRINKET) are. They follow the Shift button's place
-- and have a switch of their own (Modules, Effect keys).

if SurvivorUI_Standby then return end

local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local FONT_BUMP = SurvivorUI_FONT_BUMP or 0
local NAME = "Shift button"
local SIZE = 36
local PIP_HEIGHT, PIP_GAP = 4, 2
local MOST_PIPS = 4
local KEY_GAP = 6
-- The game's icons for the two (Dash.lua's STEED_ICON and JUMP_ICON; its
-- class dashes are off in 0.8.15).
local STEED_ICON = "Interface\\Icons\\Ability_Mount_RidingHorse"
local DASH_ICON = "Interface\\Icons\\Ability_Rogue_Sprint"
local GOLD = { 1, 0.82, 0 }
local LEGENDARY = { 1, 0.5, 0 }
-- The effect keys, with the icons the game's touch buttons wear
-- (TouchControls.lua, 0.8.20).
local KEYS = {
	{ frame = "SurvivorUISetKey", binding = "AZS_SET", name = "Set Effect", state = "AZS_SetKeyState",
		press = "AZS_SetKey", icon = "Interface\\Icons\\Spell_Shadow_NetherCloak" },
	{ frame = "SurvivorUITrinketKey", binding = "AZS_TRINKET", name = "Trinket", state = "AZS_TrinketKeyState",
		press = "AZS_TrinketKey", icon = "Interface\\Icons\\INV_Jewelry_Trinket_04" },
}

local Settings = SurvivorUI_DB

local function On()
	return Settings().dashButton ~= false
end

local function KeysOn()
	return Settings().effectKeys ~= false
end

local function Native()
	return getglobal("AZSDashButton")
end

------------------------------------------------------------------------------
-- A square in the action bar's look: the icon, a shade darkening it from
-- the top, the time over it and the key under it.

local function Square(name)
	local square = CreateFrame("Button", name, UIParent)
	square:SetWidth(SIZE)
	square:SetHeight(SIZE)
	square:SetFrameStrata("LOW")
	square:RegisterForClicks("LeftButtonUp")
	square:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
	square:SetBackdropColor(0.09, 0.09, 0.11, 1)
	square:SetBackdropBorderColor(0, 0, 0, 1)
	square:Hide()

	square.icon = square:CreateTexture(nil, "ARTWORK")
	square.icon:SetPoint("TOPLEFT", square, "TOPLEFT", 1, -1)
	square.icon:SetPoint("BOTTOMRIGHT", square, "BOTTOMRIGHT", -1, 1)
	square.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	square.shade = square:CreateTexture(nil, "OVERLAY")
	square.shade:SetTexture(FLAT)
	square.shade:SetVertexColor(0, 0, 0, 0.6)
	square.shade:SetPoint("TOPLEFT", square.icon, "TOPLEFT", 0, 0)
	square.shade:SetPoint("TOPRIGHT", square.icon, "TOPRIGHT", 0, 0)
	square.shade:Hide()

	square.hover = square:CreateTexture(nil, "HIGHLIGHT")
	square.hover:SetTexture(FLAT)
	square.hover:SetBlendMode("ADD")
	square.hover:SetVertexColor(1, 1, 1, 0.12)
	square.hover:SetAllPoints(square.icon)

	local words = CreateFrame("Frame", nil, square)
	words:SetAllPoints(square)
	words:SetFrameLevel(square:GetFrameLevel() + 2)

	square.time = words:CreateFontString(nil, "OVERLAY")
	square.time:SetFont(SurvivorUI_FONT, 14 + FONT_BUMP, "OUTLINE")
	square.time:SetPoint("CENTER", square, "CENTER", 0, 0)

	-- Under the Shift button's charges; the keys' level with it.
	square.key = words:CreateFontString(nil, "OVERLAY")
	square.key:SetFont(SurvivorUI_FONT, 10 + FONT_BUMP, "OUTLINE")
	square.key:SetPoint("TOP", square, "BOTTOM", 0, -(2 * PIP_GAP + PIP_HEIGHT))
	square.key:SetTextColor(0.85, 0.85, 0.85)
	return square
end

-- As the action bar's numbers: tenths under 10 seconds.
local function Seconds(value)
	return value >= 10 and math.floor(value) or string.format("%.1f", value)
end

-- The seconds left, darkening the icon from the top by their share of the
-- whole, red for the last 2.
local function Countdown(square, remaining, whole)
	if remaining <= 0 then
		square.shade:Hide()
		square.time:SetText("")
		return
	end
	local share = remaining / math.max(remaining, whole or remaining)
	square.shade:SetHeight(math.max(1, (SIZE - 2) * share))
	square.shade:Show()
	square.time:SetText(Seconds(remaining))
	if remaining <= 2 then
		square.time:SetTextColor(1, 0.25, 0.25)
	else
		square.time:SetTextColor(1, 0.95, 0.6)
	end
end

-- White under the mouse, else the edge's color, else black.
local function Edge(square, color)
	if square.hot then
		square:SetBackdropBorderColor(1, 1, 1, 1)
	elseif color then
		square:SetBackdropBorderColor(color[1], color[2], color[3], 1)
	else
		square:SetBackdropBorderColor(0, 0, 0, 1)
	end
end

------------------------------------------------------------------------------
-- The Shift button.

local button = Square("SurvivorUIDashButton")
button:SetMovable(true)
button:SetClampedToScreen(true)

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
	Countdown(button, have < most and Remaining(now) or 0, tonumber(d.rc))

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
	Edge(button, (d.k == "steed" and (tonumber(d.rd) or 0) > 0 and GOLD) or ((tonumber(d.lg) or 0) == 1 and LEGENDARY))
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
-- The effect keys.

for _, key in ipairs(KEYS) do
	local square = Square(key.frame)
	square.icon:SetTexture(key.icon)
	key.square = square
	square:SetScript("OnClick", function()
		local press = getglobal(key.press)
		if press then
			press()
		end
	end)
	square:SetScript("OnEnter", function()
		square.hot = true
		GameTooltip:SetOwner(square, "ANCHOR_TOP")
		GameTooltip:SetText(getglobal("BINDING_NAME_" .. key.binding) or SurvivorUI_T(key.name), 1, 1, 1)
		local bound = GetBindingKey and GetBindingKey(key.binding)
		if bound then
			GameTooltip:AddLine(bound, 0.8, 0.8, 0.8)
		end
		GameTooltip:Show()
	end)
	square:SetScript("OnLeave", function()
		square.hot = nil
		GameTooltip:Hide()
	end)
end

local function PaintKey(key, ready, on, cd, cdmax, left)
	local square = key.square
	local shade = (ready or on) and 1 or 0.4
	square.icon:SetVertexColor(shade, shade, shade)
	if on and (left or 0) > 0 then
		Countdown(square, 0)
		square.time:SetText(Seconds(left))
		square.time:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	else
		Countdown(square, cd or 0, cdmax)
	end
	square.key:SetText(GetBindingKey and GetBindingKey(key.binding) or "")
	Edge(square, on and GOLD)
	square:Show()
end

-- In a run, or while the Shift button is being placed (a sample of each:
-- the Set Effect key on, the Trinket key cooling down). The game's state of
-- each: whether it shows, ready, on, seconds of cooldown left, the
-- cooldown's length and seconds of Darkness left. Each shown one stands
-- right of the one before, the first right of the Shift button.
local RUN_PHASES = { ready = true, playing = true, paused = true, choosing = true }
local SAMPLES = { { true, false, true, 0, 0, 8 }, { true, false, false, 12, 30, 0 } }

local function PlaceKeys(placing)
	local shown = KeysOn() and (placing or RUN_PHASES[AZS_RUN and AZS_RUN.ph or ""])
	local before = button
	for index, key in ipairs(KEYS) do
		local State = getglobal(key.state)
		local has, ready, on, cd, cdmax, left
		if placing then
			has, ready, on, cd, cdmax, left = unpack(SAMPLES[index])
		elseif State then
			has, ready, on, cd, cdmax, left = State()
		end
		if shown and has then
			PaintKey(key, ready, on, cd, cdmax, left)
			key.square:ClearAllPoints()
			key.square:SetPoint("LEFT", before, "RIGHT", KEY_GAP, 0)
			before = key.square
		else
			key.square:Hide()
		end
	end
end

function SurvivorUI_ToggleEffectKeys()
	local settings = Settings()
	settings.effectKeys = not KeysOn()
	DEFAULT_CHAT_FRAME:AddMessage(SurvivorUI_T(KeysOn() and "Survivor UI: the Set Effect and Trinket keys show by the Shift button."
		or "Survivor UI: the Set Effect and Trinket keys are hidden."))
end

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
	local placing = On() and native and SurvivorUI_Placing and SurvivorUI_Placing(NAME)
	if On() and native and AZS_DASH and native:IsShown() then
		Paint(AZS_DASH, now)
		button:Show()
	elseif placing then
		SAMPLE.at = now
		Paint(SAMPLE, now)
		button:Show()
	else
		button:Hide()
	end
	PlaceKeys(placing)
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
