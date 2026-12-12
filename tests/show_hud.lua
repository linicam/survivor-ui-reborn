-- Loads the addon fresh (tests/hud_scene.lua), applies one scene from
-- tests/hud_scenes.lua and runs three seconds of frames; a scene with popups then
-- opens the native pause menu, Run History and the Guide, and a scene with
-- `hover` shows that Build row's tooltip. Returns the scene.
return function(locale, bump, spec)
	local scene = dofile("tests/hud_scene.lua")({ locale = locale, bump = bump, characterPane = spec.characterPane, db = spec.db and (function()
		local db = {}
		for key, value in pairs(spec.db) do db[key] = value end
		return db
	end)() })
	scene.Fire("PLAYER_ENTERING_WORLD")
	local chain, earlier = {}, spec.before
	while earlier do
		table.insert(chain, 1, earlier)
		earlier = earlier.before
	end
	for _, state in ipairs(chain) do
		scene.Set(state)
		for _ = 1, 10 do scene.Tick(0.1) end
	end
	scene.Set(spec)
	for _ = 1, 30 do scene.Tick(0.1) end
	if spec.hover then
		for _, region in ipairs(scene.frames.regions) do
			if region.abilityKey == spec.hover and region:IsVisible() then
				this = region
				region.scripts.OnEnter()
			end
		end
	end
	if spec.popups then
		ToggleGameMenu()
		SurvivorUI_ShowLastRuns()
		SurvivorUI_ToggleGuide()
		scene.Tick(0.1)
	end
	return scene
end
