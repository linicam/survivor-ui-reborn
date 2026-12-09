-- Loads XpBar.lua on the host frame stand-in and returns the Luck card's
-- parts, for tests/test_reborn_luck.lua and tests/render_luck_card.lua.
-- Run from the repository root.
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod

return function(options)
	local Frames = dofile("tests/support/frames.lua").Install()
	Frames.UseFontMetrics(options.locale)
	local words = options.locale == "zhCN" and SurvivorUI_WORDS and SurvivorUI_WORDS.zh or {}
	SurvivorUI_T = function(text) return words[text] or text end
	SurvivorUI_TF = function(text, ...)
		local out, values = SurvivorUI_T(text), { ... }
		for index = 1, 4 do
			out = string.gsub(out, "{" .. index .. "}", function() return tostring(values[index]) end)
		end
		return out
	end
	SurvivorUI_FONT = "SurvivorUI font"
	SurvivorUI_FONT_BUMP = options.bump or 0
	SurvivorUIDB = { xpBar = true, xpBarOddsSide = true }
	SurvivorUI_RebornActive = function() return options.reborn end
	AZS_GetPhase = function() return "playing" end
	AZS_RUN = { t = 100, lvl = options.level or 30, xp = 40, xpn = 100 }
	AZS_STATS = { luck = options.luck or 1.09 }

	local first = #Frames.regions + 1
	dofile("SurvivorUI/Format.lua")
	dofile("SurvivorUI/XpBar.lua")
	local scene = { frames = Frames, card = SurvivorUILuckCard, panel = SurvivorUIXpBar, sides = {} }
	for index = first, #Frames.regions do
		local region = Frames.regions[index]
		if region.scripts.OnUpdate and not region.parent and not region.name then scene.watcher = region end
		if region.parent == scene.panel and region.noHoverOutline then
			if region.index then scene.sides[region.index] = region else scene.hover = region end
		end
	end
	scene.panel:ClearAllPoints()
	scene.panel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 120)

	function scene.Update()
		arg1 = 1
		scene.watcher.scripts.OnUpdate()
	end
	function scene.HoverBar()
		scene.hover.scripts.OnEnter()
	end
	function scene.HoverSide(index)
		this = scene.sides[index]
		this.scripts.OnEnter()
	end
	return scene
end
