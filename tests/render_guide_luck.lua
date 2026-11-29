-- Dumps the Guide window on its Luck page as laid out by the production
-- Guide.lua on the host frame stand-in, for scripts/render_frames.py.
-- Usage: lua tests/render_guide_luck.lua <reborn|original> <enUS|zhCN> <font bump> <output.json>
local mode, locale, bump, output = arg[1], arg[2], tonumber(arg[3]) or 0, arg[4]
assert(output, "usage: lua tests/render_guide_luck.lua <reborn|original> <enUS|zhCN> <font bump> <output.json>")
if locale == "zhCN" then dofile("SurvivorUI/Locale_zh.lua") end
local scene = dofile("tests/guide_luck_scene.lua")({ reborn = mode == "reborn", locale = locale, bump = bump, luck = 1.09, level = 30 })

local file = assert(io.open(output, "w"))
file:write(scene.frames.Encode({ mode = mode, locale = locale, bump = bump, groups = { scene.frames.Group("Guide: Luck", scene.window) } }))
file:close()
