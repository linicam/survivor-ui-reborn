-- Loads the whole production SurvivorUI addon in .toc order on the host frame
-- stand-in, as a Reborn client would, and drives its in-run HUD with
-- synthetic native state, for tests/test_hud_layout.lua and
-- tests/render_hud.lua. Run from the repository root with Lua 5.1: the
-- addon uses Lua 5.0's implicit `arg` vararg table, which Lua 5.4 lacks.
-- Simulated: the client API (tests/support/client.lua), GameTooltip, glyph
-- metrics (shipped Noto fonts), the native addon's globals and messages
-- (scene values modelled on recorded AZSRUN, AZSUNITS, AZSLAIRS and AZSRIFT
-- shapes), events (fired once in load order) and frame time (fixed steps).
-- The native HUD itself is not drawn.
table.getn = table.getn or function(t) return #t end
unpack = unpack or table.unpack
math.mod = math.mod or math.fmod
string.gfind = string.gfind or string.gmatch

return function(options)
	local locale, bump = options.locale or "enUS", options.bump or 0
	local Frames = dofile("tests/support/frames.lua").Install()
	Frames.UseFontMetrics(locale)
	GameTooltip = dofile("tests/support/tooltip.lua")()
	local client = dofile("tests/support/client.lua")(Frames, { locale = locale })

	local listeners = {}
	AZS = { On = function(name, fn)
		listeners[name] = listeners[name] or {}
		table.insert(listeners[name], fn)
	end }
	local phase, runTime = "playing", 0
	AZS_GetPhase = function() return phase end
	AZS_GetRunTime = function() return runTime end
	AZS_GetRunLength = function() return AZS_RUN and tonumber(AZS_RUN.fin) or 0 end
	AZS_RequestAbilities = function() end
	AZS_GetLairs = function() return AZS_LAIRS end
	AZS_IsHudShown = function() return true end
	AZS_SetHudShown = function() end
	AZS_GetDebuffs = function() return {} end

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
	local function Run(region, handler, ...)
		this = region
		local ok, err = pcall(handler, region, ...)
		if not ok then
			local where = string.match(tostring(err), "([%w_]+%.lua):%d+") or "?"
			scene.errors[where] = scene.errors[where] or tostring(err)
		end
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
		for _, fn in ipairs(listeners[name] or {}) do fn(message) end
	end
	-- One frame: every visible frame's OnUpdate, after the native clock moves.
	function scene.Tick(seconds)
		seconds = seconds or 0.1
		client.Advance(seconds)
		if phase == "playing" then runTime = runTime + seconds end
		if AZS_RUN then AZS_RUN.t = runTime end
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
		if state.time then runTime = state.time end
		-- Only the native tables a state names are replaced, as each arrives on its own line.
		AZS_RUN, AZS_ZONE, AZS_SCHEDULE = state.run or AZS_RUN, state.zone or AZS_ZONE, state.schedule or AZS_SCHEDULE
		AZS_UNITS, AZS_LAIRS = state.units or AZS_UNITS, state.lairs or AZS_LAIRS
		AZS_RIFT, AZS_STATS = state.rift or AZS_RIFT, state.stats or AZS_STATS
		AZS_LAIRS_UPDATED = (AZS_LAIRS_UPDATED or 0) + 1
		AZS_UNITS_UPDATED = (AZS_UNITS_UPDATED or 0) + 1
		if state.run then state.run.t = runTime end
	end
	function scene.Phase() return phase end
	function scene.RunTime() return runTime end

	scene.Fire("ADDON_LOADED", "SurvivorUI")
	scene.Fire("VARIABLES_LOADED")
	scene.Fire("PLAYER_LOGIN")
	return scene
end
