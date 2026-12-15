-- Loads the whole production SurvivorUI addon in .toc order on the host frame
-- stand-in, as a Reborn client would, and drives its in-run HUD with
-- synthetic native state, for tests/test_hud_layout.lua and
-- tests/render_hud.lua. Run from the repository root with Lua 5.1: the
-- addon uses Lua 5.0's implicit `arg` vararg table, which Lua 5.4 lacks.
-- Simulated: the client API (tests/support/client.lua), GameTooltip, glyph
-- metrics (shipped Noto fonts), the native addon's globals and messages
-- (scene values modelled on recorded AZSRUN, AZSUNITS, AZSLAIRS and AZSRIFT
-- shapes, and recorded AZSABILITIES, AZSSPELLS, AZSSPELLTIP and AZSGEAR rows
-- with the native API's handling of them), events (fired once in load order)
-- and frame time (fixed steps). The native HUD itself is not drawn.
table.getn = table.getn or function(t) return #t end
unpack = unpack or table.unpack
math.mod = math.mod or math.fmod
string.gfind = string.gfind or string.gmatch

return function(options)
	local locale, bump = options.locale or "enUS", options.bump or 0
	-- A fresh client: no native table or stamp of an earlier scene in this
	-- process (the clock restarts, so a stale stamp could equal a new one).
	for key in pairs(_G) do
		if string.find(key, "^AZS_") then _G[key] = nil end
	end
	local Frames = dofile("tests/support/frames.lua").Install()
	Frames.UseFontMetrics(locale)
	GameTooltip = dofile("tests/support/tooltip.lua")()
	local client = dofile("tests/support/client.lua")(Frames, { locale = locale, characterPane = options.characterPane })

	local listeners = {}
	AZS = { On = function(name, fn)
		listeners[name] = listeners[name] or {}
		table.insert(listeners[name], fn)
	end }
	local phase, runTime = "playing", 0
	AZS_GetPhase = function() return phase end
	AZS_GetRunTime = function() return runTime end
	AZS_GetRunLength = function() return AZS_RUN and tonumber(AZS_RUN.fin) or 0 end
	-- The server answers a request with the AZSABILITIES line on the next frame.
	local requested, build = false, nil
	AZS_RequestAbilities = function() requested = true end
	AZS_GetLairs = function() return AZS_LAIRS end
	AZS_IsHudShown = function() return true end
	AZS_SetHudShown = function() end
	AZS_GetDebuffs = function() return {} end
	-- The game's Shift button (its Dash.lua): shown, the steed with one charge of two, the other
	-- back in 3.2 seconds; never drawn (no place on the screen).
	local dash = CreateFrame("Button", "AZSDashButton")
	dash.key = dash:CreateFontString(nil, "OVERLAY")
	dash.key:SetText("Shift")
	AZS_DASH = { n = 1, m = 2, cd = 3.2, at = GetTime(), rc = 6, lg = 0, off = 0, k = "steed", rd = 0, seen = true }
	AZS_Dash = function() end
	-- The game's Set Effect and Trinket keys (its Keys.lua, 0.8.20): Darkness on with 6 seconds
	-- left, the trinket 12 seconds from ready of 30.
	AZS_SetKeyState = function() return true, false, true, 20, 30, 6 end
	AZS_TrinketKeyState = function() return true, false, false, 12, 30, 0 end
	AZS_SetKey, AZS_TrinketKey = function() end, function() end
	local KEYS_BOUND = { AZS_SET = "Q", AZS_TRINKET = "E" }
	GetBindingKey = function(action) return KEYS_BOUND[action] end

	-- SavedVariables are in place before ADDON_LOADED.
	SurvivorUIDB = options.db or {}
	SurvivorUIDB.language = locale == "zhCN" and "zh" or "en"
	local files = {}
	for line in io.lines("SurvivorUI/SurvivorUI.toc") do
		line = string.gsub(line, "\r", "")
		if string.find(line, "%.lua$") then table.insert(files, line) end
	end
	-- The larger text step is the font bump a face can carry (SurvivorUI.lua
	-- FACES); every later file reads it as it loads.
	for _, file in ipairs(files) do
		dofile("SurvivorUI/" .. file)
		if file == "SurvivorUI.lua" then SurvivorUI_FONT_BUMP = bump end
	end

	local scene = { frames = Frames, client = client, locale = locale, bump = bump, errors = {} }
	-- A handler that fails on a missing client stand-in is recorded, not fatal,
	-- so one module's gap does not hide the others; tests assert on the list.
	local function Record(ok, err)
		if not ok then
			local where = string.match(tostring(err), "([%w_]+%.lua):%d+") or "?"
			scene.errors[where] = scene.errors[where] or tostring(err)
		end
	end
	local function Run(region, handler, ...)
		this = region
		Record(pcall(handler, region, ...))
	end
	function scene.Fire(name, ...)
		event = name
		arg1, arg2, arg3 = unpack({ ... })
		for _, region in ipairs(Frames.regions) do
			if region.events and region.events[name] and region.scripts.OnEvent then
				Run(region, region.scripts.OnEvent, name, ...)
			end
		end
	end
	function scene.Emit(name, message)
		for _, fn in ipairs(listeners[name] or {}) do Record(pcall(fn, message)) end
	end
	local function Rows(source)
		local out = {}
		for index, row in ipairs(source or {}) do
			out[index] = {}
			for key, value in pairs(row) do out[index][key] = value end
		end
		return out
	end
	-- Each line's globals are set first, as the native AzerothSurvivorsAPI
	-- handlers run before any addon's.
	local function Answer()
		if not (requested and build) then return end
		requested = false
		AZS_ABILITIES, AZS_ABILITIES_UPDATED = Rows(build.abilities), GetTime()
		scene.Emit("AZSABILITIES", "")
	end
	local function SendBuild(next)
		build = next
		for _, ability in ipairs(build.abilities) do client.SetSpell(ability.spell, ability.name, ability.icon) end
		AZS_SPELLS, AZS_SPELLS_UPDATED, AZS_SPELLS_AT = Rows(build.spells), GetTime(), GetTime()
		client.SetActions(AZS_SPELLS)
		scene.Emit("AZSSPELLS", "")
		AZS_SPELLTIPS = {}
		for _, spell in ipairs(build.spells) do
			local text = build.tips[spell.key]
			if text then
				AZS_SPELLTIPS[spell.key] = text
				scene.Emit("AZSSPELLTIP", "key=" .. spell.key .. ";text=" .. text)
			end
		end
		AZS_GEAR, AZS_GEAR_UPDATED = Rows(build.gear), GetTime()
		scene.Emit("AZSGEAR", "")
	end
	-- One frame: every visible frame's OnUpdate, after the native clock moves.
	function scene.Tick(seconds)
		seconds = seconds or 0.1
		client.Advance(seconds)
		if phase == "playing" then runTime = runTime + seconds end
		if AZS_RUN then AZS_RUN.t = runTime end
		Answer()
		arg1 = seconds
		for index = 1, table.getn(Frames.regions) do
			local region = Frames.regions[index]
			if region.scripts.OnUpdate and region.kind ~= "FontString" and region.kind ~= "Texture"
				and region:IsVisible() then
				Run(region, region.scripts.OnUpdate, seconds)
			end
		end
	end
	function scene.Set(state)
		phase = state.phase or phase
		-- A state minutes later stands for the snapshot requests the addon made
		-- meanwhile (its racial resync asks every cooldown): one is answered.
		if build and AZS_ABILITIES_UPDATED and state.time and math.abs(state.time - runTime) > 5 then requested = true end
		if state.time then runTime = state.time end
		-- Only the native tables a state names are replaced, as each arrives on its own line.
		local zoned = state.zone and state.zone ~= AZS_ZONE
		AZS_RUN, AZS_ZONE, AZS_SCHEDULE = state.run or AZS_RUN, state.zone or AZS_ZONE, state.schedule or AZS_SCHEDULE
		AZS_UNITS, AZS_LAIRS = state.units or AZS_UNITS, state.lairs or AZS_LAIRS
		AZS_RIFT, AZS_STATS = state.rift or AZS_RIFT, state.stats or AZS_STATS
		AZS_HEXES, AZS_BANNERS = state.hexes or AZS_HEXES, state.banners or AZS_BANNERS
		AZS_LAIRS_UPDATED = (AZS_LAIRS_UPDATED or 0) + 1
		AZS_UNITS_UPDATED = (AZS_UNITS_UPDATED or 0) + 1
		if state.run then state.run.t = runTime end
		-- A co-op party: party1 on as the client tells a friend, and the shields
		-- the game sends (AZS_GetShield, 0.8.16), the hero's its run line's sh.
		if state.party then
			local party = state.party
			local function Friend(unit) return party[tonumber(string.match(unit or "", "^party(%d)$")) or 0] end
			local name, class, exists, health, most = UnitName, UnitClass, UnitExists, UnitHealth, UnitHealthMax
			GetNumPartyMembers = function() return table.getn(party) end
			UnitExists = function(unit) return Friend(unit) ~= nil or exists(unit) end
			UnitName = function(unit) local f = Friend(unit); if f then return f.name end; return name(unit) end
			UnitClass = function(unit) local f = Friend(unit); if f then return f.className, f.class end; return class(unit) end
			UnitHealth = function(unit) local f = Friend(unit); if f then return f.hp end; return health(unit) end
			UnitHealthMax = function(unit) local f = Friend(unit); if f then return f.hpm end; return most(unit) end
			UnitIsConnected = function() return true end
			AZS_GetShield = function(who)
				for _, f in ipairs(party) do if f.name == who then return f.shield end end
				return tonumber(AZS_RUN and AZS_RUN.sh) or 0
			end
		end
		if zoned then
			AZS_ABILITIES, AZS_ABILITIES_UPDATED = {}, nil
			scene.Emit("AZSZONE", "")
		end
		if state.run then scene.Emit("AZSRUN", "") end
		if state.build and state.build ~= build then SendBuild(state.build) end
	end
	function scene.Phase() return phase end
	function scene.RunTime() return runTime end

	scene.Fire("ADDON_LOADED", "SurvivorUI")
	scene.Fire("VARIABLES_LOADED")
	scene.Fire("PLAYER_LOGIN")
	return scene
end
