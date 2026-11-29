-- Dumps the Classic card scenes as laid out by the production CardsNotice.lua
-- on the host stand-ins, for scripts/render_frames.py.
-- Usage: lua tests/render_cards.lua <enUS|zhCN> <font bump> <hands.json> <closeups.json> [design.json]
-- design.json holds the two cards of docs/design/classic-cards side by side.
local locale, bump, handsPath, closeupsPath, designPath = arg[1], tonumber(arg[2]) or 0, arg[3], arg[4], arg[5]
assert(closeupsPath, "usage: lua tests/render_cards.lua <enUS|zhCN> <font bump> <hands.json> <closeups.json> [design.json]")
local scene = dofile("tests/card_scene.lua")({ locale = locale, bump = bump })

local hands, closeups = {}, {}
for _, spec in ipairs(scene.scenes) do
	scene.Show(spec.name)
	table.insert(hands, scene.Group(spec.label, scene.native.frame, spec.hover ~= nil))
	for _, slot in ipairs(spec.closeups or {}) do
		local button = scene.native.buttons[slot]
		table.insert(closeups, scene.Group(spec.label .. " · " .. slot, button))
	end
end
local design = {}
scene.Show("spell-upgrades")
table.insert(design, scene.Group("1", scene.native.buttons[1]))
scene.Show("jewelry-upgrades")
table.insert(design, scene.Group("2", scene.native.buttons[1]))
scene.Show("jewelry-upgrades", false)
table.insert(hands, scene.Group(locale == "zhCN" and "原生样式（Classic 关闭）" or "Native style (Classic off)", scene.native.frame))

local function Write(path, groups, columns)
	local file = assert(io.open(path, "w"))
	file:write(scene.frames.Encode({ locale = locale, bump = bump, columns = columns, groups = groups }))
	file:close()
end
Write(handsPath, hands, 1)
Write(closeupsPath, closeups, 3)
if designPath then Write(designPath, design, 2) end
