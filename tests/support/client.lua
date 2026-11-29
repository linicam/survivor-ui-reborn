-- Client API stand-ins for loading SurvivorUI's production modules on the
-- host frame stand-in (tests/support/frames.lua): the unit, spell, chat,
-- slash and timing functions they read at load or draw time, the stock frames
-- they adjust, and SavedVariables. Units answer as a level-30 Warlock with
-- full health; spells, auras, cooldowns and chat are empty. A global the
-- stand-ins do not name and a module only checks for (`if X then`) is absent.
-- Stock frames exist but are not parented to UIParent, so they never draw.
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
	GetSpellInfo = function(id) return tostring(id), nil, "Interface\\Icons\\INV_Misc_QuestionMark" end
	GetSpellName, GetSpellTexture = Noop, Noop
	GetActionTexture, GetActionCooldown, IsUsableAction, HasAction = Noop, function() return 0, 0, 0 end, Noop, Noop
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
	DEFAULT_CHAT_FRAME = Stock("ChatFrame1")
	DEFAULT_CHAT_FRAME.AddMessage = Noop
	for _, name in ipairs({ "Minimap", "MinimapCluster", "WorldFrame", "PlayerFrame", "TargetFrame", "PartyMemberFrame1",
		"MainMenuBar", "MainMenuExpBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
		"BuffFrame", "TemporaryEnchantFrame", "CastingBarFrame", "GameMenuFrame", "ChatFrame2", "ChatFrameEditBox",
		"CharacterFrame", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ComboFrame" }) do
		_G[name] = Stock(name)
	end
	Minimap:SetWidth(140)
	Minimap:SetHeight(140)
	Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -16, -16)
	WorldFrame:SetAllPoints(UIParent)
	ToggleGameMenu = function() if GameMenuFrame:IsShown() then GameMenuFrame:Hide() else GameMenuFrame:Show() end end
	GameFontNormal, GameFontHighlight, GameFontNormalSmall, GameFontHighlightSmall, GameFontDisableSmall, GameFontNormalLarge =
		CreateFont("GameFontNormal"), CreateFont("GameFontHighlight"), CreateFont("GameFontNormalSmall"),
		CreateFont("GameFontHighlightSmall"), CreateFont("GameFontDisableSmall"), CreateFont("GameFontNormalLarge")
	return Client
end
