-- Client API stand-ins for loading SurvivorUI's production modules on the
-- host frame stand-in (tests/support/frames.lua): the unit, spell, chat,
-- slash and timing functions they read at load or draw time, the stock frames
-- they adjust, and SavedVariables. Units answer as a level-30 Warlock with
-- full health; auras and chat are empty. Action slots, spell names and icons
-- are what the scene lays on them (Client.SetActions, Client.SetSpell); slot
-- cooldowns are 0 and a scanning tooltip reads no lines. A global the
-- stand-ins do not name and a module only checks for (`if X then`) is absent.
-- Stock frames exist but are not parented to UIParent, so they never draw,
-- except the bar's ActionButton1-12, which SurvivorUI places in its row.
-- Requires tests/support/frames.lua to be installed first.

return function(Frames, options)
	options = options or {}
	local clock = options.time or 1000
	local Client = { frames = Frames }
	function Client.SetTime(value) clock = value end
	function Client.Advance(seconds) clock = clock + seconds end

	local function Noop() end
	local function Stock(name)
		local frame = Frames.CreateFrame("Frame", name, nil)
		frame:Hide()
		return frame
	end

	GetTime = function() return clock end
	time = os.time
	date = os.date
	getglobal = function(name) return _G[name] end
	setglobal = function(name, value) _G[name] = value end
	strlower, strupper, strlen, strsub, strfind, format = string.lower, string.upper, string.len, string.sub, string.find, string.format
	floor, ceil, abs, min, max, mod = math.floor, math.ceil, math.abs, math.min, math.max, math.fmod
	tinsert, tremove, getn = table.insert, table.remove, table.getn
	debugstack = function() return "" end
	geterrorhandler = function() return print end
	seterrorhandler = Noop
	hooksecurefunc = function(target, method, hook)
		if type(target) == "string" then target, method, hook = _G, target, method end
		local original = target[method]
		target[method] = function(...)
			local results = { original and original(...) }
			hook(...)
			return unpack(results)
		end
	end

	UnitName = function(unit) return unit == "player" and (options.hero or "Testhero") or nil end
	UnitClass = function(unit) if unit == "player" then return "Warlock", "WARLOCK" end end
	UnitRace = function(unit) if unit == "player" then return "Human", "Human" end end
	UnitSex = function() return 2 end
	UnitLevel = function() return 30 end
	UnitExists = function(unit) return unit == "player" end
	UnitIsDead, UnitIsDeadOrGhost, UnitIsGhost = function() return false end, function() return false end, function() return false end
	UnitHealth, UnitHealthMax = function() return 794 end, function() return 794 end
	UnitMana, UnitManaMax = function() return 100 end, function() return 100 end
	UnitPowerType = function() return 0 end
	UnitIsUnit = function(a, b) return a == b end
	UnitIsPlayer = function(unit) return unit == "player" end
	UnitCanAttack, UnitIsEnemy, UnitIsFriend = function() return false end, function() return false end, function() return true end
	UnitAffectingCombat = function() return false end
	UnitReaction = function() return 5 end
	UnitClassification = function() return "normal" end
	UnitBuff, UnitDebuff = Noop, Noop
	GetPlayerBuff = function() return -1 end
	GetPlayerBuffTexture, GetPlayerBuffApplications, GetPlayerBuffTimeLeft = Noop, function() return 0 end, function() return 0 end
	UnitPVPName = UnitName
	UnitGUID = Noop
	GetNumPartyMembers, GetNumRaidMembers = function() return 0 end, function() return 0 end
	-- A hidden scanning tooltip reads the stock spell text, which is not
	-- simulated: it reads no lines.
	local createFrame = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		local frame = createFrame(kind, name, parent, template)
		if kind == "GameTooltip" then frame.NumLines = function() return 0 end end
		return frame
	end
	local spells, actions = {}, {}
	function Client.SetSpell(id, name, icon) spells[id] = { name = name, icon = icon } end
	GetSpellInfo = function(id)
		local known = spells[tonumber(id)]
		if known then return known.name, nil, known.icon end
		return tostring(id), nil, "Interface\\Icons\\INV_Misc_QuestionMark"
	end
	GetSpellName, GetSpellTexture = Noop, Noop
	GetActionTexture = function(slot) return actions[slot] and actions[slot].icon end
	HasAction = function(slot) return actions[slot] ~= nil end
	GetActionInfo = function(slot) if actions[slot] then return "spell", actions[slot].book end end
	GetActionCooldown, IsUsableAction = function() return 0, 0, 0 end, Noop
	PickupAction, PlaceAction, PickupSpell, ClearCursor = Noop, Noop, Noop, Noop
	CooldownFrame_SetTimer = function(cooldown, start, duration, enable)
		cooldown.start, cooldown.duration = start, duration
		if enable and enable > 0 and duration and duration > 0 then cooldown:Show() else cooldown:Hide() end
	end
	GetActionCount, IsCurrentAction, IsAutoRepeatAction, ActionHasRange, IsActionInRange = function() return 0 end, Noop, Noop, Noop, Noop
	GetBindingKey, GetBindingText = Noop, function(key) return key end
	GetCVar = function() return "0" end
	SetCVar = Noop
	GetLocale = function() return options.locale or "enUS" end
	GetRealmName = function() return "Host" end
	GetZoneText, GetRealZoneText, GetSubZoneText, GetMinimapZoneText = function() return "" end, function() return "" end,
		function() return "" end, function() return "" end
	GetScreenWidth, GetScreenHeight = function() return Frames.width end, function() return Frames.height end
	GetCursorPosition = function() return 0, 0 end
	GetScreenResolutions = function() return Frames.width .. "x" .. Frames.height end
	GetCurrentResolution = function() return 1 end
	GetMoney = function() return 0 end
	GetFramerate = function() return 60 end
	GetNetStats = function() return 0, 0, 30 end
	GetNumAddOns = function() return 0 end
	GetAddOnInfo, GetAddOnMetadata = Noop, Noop
	IsAddOnLoaded = function() return false end
	IsAltKeyDown, IsShiftKeyDown, IsControlKeyDown = Noop, Noop, Noop
	IsMouseButtonDown = Noop
	InCombatLockdown = Noop
	MouseIsOver = Noop
	PlaySound, PlaySoundFile = Noop, Noop
	SetPortraitTexture, SetCursor, ResetCursor = Noop, Noop, Noop
	CreateFont = function(name)
		local font = Frames.CreateFrame("Font", name, nil)
		function font:SetFontObject() end
		return font
	end
	EnumerateFrames = function(after)
		local found = after == nil
		for _, region in ipairs(Frames.regions) do
			if found and region.kind ~= "FontString" and region.kind ~= "Texture" then return region end
			if region == after then found = true end
		end
	end
	SendAddonMessage, SendChatMessage = Noop, Noop
	RegisterAddonMessagePrefix = Noop
	ReloadUI = Noop
	SlashCmdList = {}
	StaticPopupDialogs = {}
	UISpecialFrames = {}
	RAID_CLASS_COLORS = { WARLOCK = { r = 0.58, g = 0.51, b = 0.79 } }
	CLASS_ICON_TCOORDS = {}
	STANDARD_TEXT_FONT, UNIT_NAME_FONT, DAMAGE_TEXT_FONT, NAMEPLATE_FONT = "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT__.TTF",
		"Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT__.TTF"
	-- The chat as the client shows it, at its stock place and size.
	DEFAULT_CHAT_FRAME = Stock("ChatFrame1")
	DEFAULT_CHAT_FRAME.AddMessage = Noop
	DEFAULT_CHAT_FRAME:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 95)
	DEFAULT_CHAT_FRAME:SetWidth(430)
	DEFAULT_CHAT_FRAME:SetHeight(120)
	DEFAULT_CHAT_FRAME:Show()
	for _, name in ipairs({ "Minimap", "MinimapCluster", "WorldFrame", "PlayerFrame", "TargetFrame", "PartyMemberFrame1",
		"MainMenuBar", "MainMenuExpBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
		"BuffFrame", "TemporaryEnchantFrame", "CastingBarFrame", "GameMenuFrame", "ChatFrame2",
		"CharacterFrame", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ComboFrame" }) do
		_G[name] = Stock(name)
	end
	-- Reborn's client is a 3.3.5a port: the chat's scroll buttons stand in each
	-- window's ButtonFrame, the friends button by them, a typing box per window
	-- with its art in three pieces; the micro buttons on the main bar's art,
	-- 3.3.5's Achievement, PVP and LFD among them. All shown, as the client has them.
	for _, name in ipairs({ "ChatFrame1ButtonFrame", "FriendsMicroButton", "ChatFrameMenuButton" }) do
		Frames.CreateFrame("Button", name, UIParent)
	end
	local edit = Frames.CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
	for _, piece in ipairs({ "Left", "Mid", "Right" }) do
		edit:CreateTexture("ChatFrame1EditBox" .. piece, "BACKGROUND"):SetTexture("Interface\\ChatFrame\\UI-ChatInputBorder-" .. piece)
		edit:CreateTexture("ChatFrame1EditBoxFocus" .. piece, "BACKGROUND"):SetTexture("Interface\\ChatFrame\\UI-ChatInputBorderFocus-" .. piece)
	end
	edit:CreateFontString("ChatFrame1EditBoxHeader", "OVERLAY")
	local art = Frames.CreateFrame("Frame", "MainMenuBarArtFrame", UIParent)
	for _, name in ipairs({ "Character", "Spellbook", "Talent", "Achievement", "QuestLog", "Socials", "PVP", "LFD",
		"MainMenu", "Help" }) do
		Frames.CreateFrame("Button", name .. "MicroButton", art)
	end
	-- The character window's page, for a scene that shows the Stats panel
	-- (CharacterPane.lua loads only with it).
	PaperDollFrame = options.characterPane and Stock("PaperDollFrame") or nil
	Minimap:SetWidth(140)
	Minimap:SetHeight(140)
	Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -16, -16)
	WorldFrame:SetAllPoints(UIParent)
	ToggleGameMenu = function() if GameMenuFrame:IsShown() then GameMenuFrame:Hide() else GameMenuFrame:Show() end end
	-- The stock bar's buttons, drawn where SurvivorUI places them: icon and
	-- cooldown from the action slot, the stock tooltip on hover.
	ActionButton_Update = function()
		local icon = getglobal(this:GetName() .. "Icon")
		local texture = GetActionTexture(this:GetID())
		icon:SetTexture(texture)
		if texture then icon:Show() else icon:Hide() end
		CooldownFrame_SetTimer(getglobal(this:GetName() .. "Cooldown"), GetActionCooldown(this:GetID()))
	end
	for id = 1, 12 do
		local name = "ActionButton" .. id
		local button = Frames.CreateFrame("CheckButton", name, UIParent)
		button:SetID(id)
		button:SetWidth(36)
		button:SetHeight(36)
		button:CreateTexture(name .. "Icon", "BACKGROUND"):SetAllPoints(button)
		button:CreateTexture(name .. "NormalTexture", "ARTWORK")
		button:CreateFontString(name .. "HotKey", "ARTWORK")
		Frames.CreateFrame("Cooldown", name .. "Cooldown", button):SetAllPoints(button)
		button:SetScript("OnEnter", function()
			GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
			GameTooltip:SetAction(this:GetID())
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	-- The server lays AZS_SPELLS on action slots 1 to n in its order (the
	-- recorded `tooltip` reads: Session 001 onwards, the sixth spell on slot 6).
	function Client.SetActions(rows)
		actions = {}
		for index, row in ipairs(rows or {}) do
			local _, _, icon = GetSpellInfo(row.spell)
			actions[index] = { icon = icon, spell = row.spell, book = index - 1 }
		end
		for id = 1, 12 do
			this = getglobal("ActionButton" .. id)
			ActionButton_Update()
		end
	end
	-- What the native Spells.lua tooltip hook makes of a hovered bar spell:
	-- its name, "Rank N" from AZS_SPELLS and its AZSSPELLTIP text.
	function GameTooltip:SetAction(slot)
		local action = actions[slot]
		if not action then return end
		local name = GetSpellInfo(action.spell)
		self:SetText(name, 1, 1, 1)
		for _, spell in ipairs(AZS_SPELLS or {}) do
			if spell.spell == action.spell then
				self:AddLine(string.format(options.locale == "zhCN" and "等级%d" or "Rank %d", spell.rank), 0.6, 0.6, 0.6)
				local tip = AZS_SPELLTIPS and AZS_SPELLTIPS[spell.key]
				if tip then self:AddLine(tip, 1, 0.82, 0, true) end
			end
		end
	end
	GameFontNormal, GameFontHighlight, GameFontNormalSmall, GameFontHighlightSmall, GameFontDisableSmall, GameFontNormalLarge =
		CreateFont("GameFontNormal"), CreateFont("GameFontHighlight"), CreateFont("GameFontNormalSmall"),
		CreateFont("GameFontHighlightSmall"), CreateFont("GameFontDisableSmall"), CreateFont("GameFontNormalLarge")
	return Client
end
