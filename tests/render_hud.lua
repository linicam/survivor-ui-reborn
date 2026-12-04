-- Dumps the in-run HUD scenes (tests/hud_scenes.lua) as the production addon
-- lays them out on the host stand-ins, one 1280x720 screen per scene, for
-- scripts/render_frames.py. Needs Lua 5.1 (see tests/hud_scene.lua).
-- Usage: lua5.1 tests/render_hud.lua <enUS|zhCN> <font bump> <output.json> [scene]
local locale, bump, output, only = arg[1], tonumber(arg[2]) or 0, arg[3], arg[4]
assert(output, "usage: lua5.1 tests/render_hud.lua <enUS|zhCN> <font bump> <output.json> [scene]")
local show = dofile("tests/show_hud.lua")

local groups, Encode = {}, nil
for _, spec in ipairs(dofile("tests/hud_scenes.lua")(locale)) do
	if not only or only == spec.name then
		local scene = show(locale, bump, spec)
		for file, err in pairs(scene.errors) do io.stderr:write(spec.name, " ", file, ": ", err, "\n") end
		Encode = scene.frames.Encode
		table.insert(groups, { label = spec.label, w = scene.frames.width, h = scene.frames.height,
			regions = scene.frames.Dump(UIParent) })
	end
end
local file = assert(io.open(output, "w"))
file:write(Encode({ locale = locale, bump = bump, columns = 1, groups = groups }))
file:close()
