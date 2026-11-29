-- Dumps the XP bar and its Luck card as laid out by the production XpBar.lua
-- on the host frame stand-in, for scripts/render_frames.py.
-- Usage: lua tests/render_luck_card.lua <reborn|original> <enUS|zhCN> <font bump> <output.json>
local mode, locale, bump, output = arg[1], arg[2], tonumber(arg[3]) or 0, arg[4]
assert(output, "usage: lua tests/render_luck_card.lua <reborn|original> <enUS|zhCN> <font bump> <output.json>")
if locale == "zhCN" then dofile("SurvivorUI/Locale_zh.lua") end
local scene = dofile("tests/luck_card_scene.lua")({ reborn = mode == "reborn", locale = locale, bump = bump, luck = 1.09, level = 30 })
scene.Update()
scene.HoverBar()

local function Group(label, root, extra)
	local left, bottom, right, top = scene.frames.Rect(root)
	for _, other in ipairs(extra or {}) do
		if other:IsShown() then
			local l, b, r, t = scene.frames.Rect(other)
			left, bottom, right, top = math.min(left, l), math.min(bottom, b), math.max(right, r), math.max(top, t)
		end
	end
	local regions = {}
	for _, item in ipairs(scene.frames.Dump(root)) do table.insert(regions, item) end
	local rl, _, _, rt = scene.frames.Rect(root)
	for _, item in ipairs(regions) do item.x, item.y = item.x + rl - left, item.y + top - rt end
	return { label = label, w = right - left, h = top - bottom, regions = regions }
end

local file = assert(io.open(output, "w"))
file:write(scene.frames.Encode({
	mode = mode, locale = locale, bump = bump,
	groups = { Group("XP bar", scene.panel, scene.sides), Group("Luck card", scene.card) },
}))
file:close()
