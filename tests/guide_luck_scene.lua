-- Loads XpBar.lua (the shared odds) and Guide.lua on the host frame stand-in
-- and opens a Guide page (options.page, the Luck page by default), for
-- tests/test_reborn_luck.lua and tests/render_guide_luck.lua. Run from the
-- repository root.
-- The Guide sets its text sizes itself and takes no font bump, so a bump here
-- raises every font on the stand-in to stress the page's wrapping and room.
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod

return function(options)
	local Frames = dofile("tests/support/frames.lua").Install()
	Frames.UseFontMetrics(options.locale)
	Frames.fontBump = options.bump or 0
	local words = options.locale == "zhCN" and SurvivorUI_WORDS and SurvivorUI_WORDS.zh or nil
	SurvivorUI_T = function(text) return words and words[text] or text end
	SurvivorUI_TF = function(text, ...)
		local out, values = SurvivorUI_T(text), { ... }
		for index = 1, 4 do
			out = string.gsub(out, "{" .. index .. "}", function() return tostring(values[index]) end)
		end
		return out
	end
	SurvivorUI_Translated = function() return words ~= nil end
	SurvivorUI_Native = SurvivorUI_T
	SurvivorUI_FONT = "SurvivorUI font"
	SurvivorUI_FONT_BUMP = 0
	SurvivorUIDB = {}
	SurvivorUI_RebornActive = function() return options.reborn end
	UISpecialFrames = {}
	GameTooltip = Frames.CreateFrame("GameTooltip", "GameTooltip")
	UnitLevel = function() return options.level or 30 end
	AZS_GetPhase = function() return "playing" end
	AZS_RUN = { t = 100, lvl = options.level or 30, xp = 40, xpn = 100 }
	AZS_STATS = { luck = options.luck or 1.09 }
	-- A recorded 0.8.3 character sheet's and caps' shape (whole percent).
	AZS_RUNSTATS = { dmg = 95, crit = 27, critd = 80, cdr = 58, echo = 20, luck = 109 }
	AZS_CAPS = { cdr = 80, crit = 100, echo = 100, haste = 60, red = 60 }

	dofile("SurvivorUI/Format.lua")
	dofile("SurvivorUI/XpBar.lua")
	dofile("SurvivorUI/Guide.lua")
	local window = SurvivorUIGuide
	SurvivorUI_GuidePage(options.page or 1)
	local scene = { frames = Frames, window = window }
	for _, region in ipairs(Frames.regions) do
		if region.parent == window and region.kind == "Frame" and region:IsShown() and region.y ~= nil then
			scene.page = region
		end
	end
	for _, region in ipairs(Frames.regions) do
		if region.parent == scene.page and region.kind == "Frame" and region.title and region.title.text == "" then
			scene.ladder = region
		end
	end
	return scene
end
