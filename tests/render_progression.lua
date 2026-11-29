-- Dumps the production skill upgrade viewer (RebornProgressionView.lua) in both
-- modes for a saved Warlock Campaign on the host frame stand-in, for
-- scripts/render_frames.py. The snapshot is synthetic in the saved schema;
-- the gold buttons, rarity colors and scroll clipping are host stand-ins.
-- Usage: lua tests/render_progression.lua <enUS|zhCN> <font bump> <output.json>
local locale, bump, output = arg[1], tonumber(arg[2]) or 0, arg[3]
assert(output, "usage: lua tests/render_progression.lua <enUS|zhCN> <font bump> <output.json>")
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
unpack = unpack or table.unpack
local Frames = dofile("tests/support/frames.lua").Install()
Frames.UseFontMetrics(locale)
if locale == "zhCN" then dofile("SurvivorUI/Locale_zh.lua") end
local words = locale == "zhCN" and SurvivorUI_WORDS and SurvivorUI_WORDS.zh or {}
SurvivorUI_T = function(text) return words[text] or text end
SurvivorUI_TF = function(text, ...)
	local out, values = SurvivorUI_T(text), { ... }
	for index = 1, 4 do out = string.gsub(out, "{" .. index .. "}", function() return tostring(values[index]) end) end
	return out
end
SurvivorUI_Language = function() return locale == "zhCN" and "zh" or "en" end
SurvivorUI_FONT, SurvivorUIDB = "SurvivorUI font", {}
SurvivorUI_RebornActive = function() return true end
SurvivorUI_PieceTextStep = function() return bump end
local RARITY = { [0] = { 0.8, 0.8, 0.8 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
SurvivorUI_RunRarityColor = function(rarity) return unpack(RARITY[rarity] or RARITY[0]) end
SurvivorUI_GoldButton = function(parent, width, _, _, label)
	local button = CreateFrame("Button", nil, parent)
	button:SetWidth(width)
	button:SetHeight(22)
	button:SetBackdrop({ edgeSize = 1 })
	button:SetBackdropColor(0.10, 0.08, 0.05, 1)
	button:SetBackdropBorderColor(0.61, 0.50, 0.27, 1)
	button.text = button:CreateFontString(nil, "OVERLAY")
	button.text:SetFont("SurvivorUI font", 11 + bump)
	button.text:SetTextColor(1, 0.82, 0.3)
	button.text:SetText(label)
	return button
end
SurvivorUI_RebornAnalysisModel = nil
dofile("SurvivorUI/RebornAnalysisModel.lua")
SurvivorUI_RebornProgression = { Live = function() end, Skill = function() end }
dofile("SurvivorUI/RebornProgressionView.lua")

local zh = locale == "zhCN"
local function T(en, cn) return zh and cn or en end
local function Skill(name, rank, count, totals, rarities, extra)
	local skill = { name = name, icon = "icon", rank = rank, kind = "class", complete = true, count = count,
		totals = totals, offered = {}, unknown = {}, rarities = rarities }
	for key, value in pairs(extra or {}) do skill[key] = value end
	return skill
end
local skills = {
	searing_pain = Skill(T("Searing Pain", "灼热之痛"), 6, 5, { d = 149, c = 31 }, { [1] = 2, [2] = 2, [3] = 1 }),
	shadow_bolt = Skill(T("Shadow Bolt", "暗影箭"), 4, 3, { d = 86 }, { [0] = 1, [2] = 2 }, { offered = { c = 7, u = 12 } }),
	drain_life = Skill(T("Drain Life", "吸取生命"), 3, 2, { d = 34, u = 25 }, { [1] = 1, [2] = 1 }),
	demonic_knowledge = Skill(T("Demonic Knowledge", "恶魔知识"), 8, 7, { d = 309, c = 20, t = 3 }, { [1] = 4, [3] = 2, [4] = 1 },
		{ offered = { c = 28 } }),
	corruption = Skill(T("Corruption", "腐蚀术"), 2, 1, { d = 18, t = 1 }, { [0] = 1 }, { historyPartial = true }),
	rain_of_fire = Skill(T("Rain of Fire", "火焰之雨"), 1, 0, {}, {}),
	the_human_spirit = Skill(T("The Human Spirit", "人类精魂"), 1, 0, {}, {}, { kind = "racial" }),
	war_stomp = Skill(T("War Stomp", "战争践踏"), 1, 0, {}, {}, { kind = "racial" }),
}
local choices, order = {}, 0
local function Choice(key, level, time, rarity, affixes)
	order = order + 1
	table.insert(choices, { kind = "spell", key = key, type = "enhance", order = order, level = level, time = time,
		rarity = rarity, affixes = affixes })
end
Choice("searing_pain", 4, 95, 1, { { code = "d", amount = 25 } })
Choice("demonic_knowledge", 6, 170, 1, { { code = "d", amount = 25 }, { code = "c", amount = 10 } })
Choice("shadow_bolt", 7, 214, 2, { { code = "d", amount = 34 } })
Choice("searing_pain", 9, 301, 2, { { code = "d", amount = 34 }, { code = "c", amount = 13 } })
Choice("drain_life", 10, 344, 1, { { code = "d", amount = 25 }, { code = "u", amount = 25 } })
Choice("demonic_knowledge", 12, 430, 3, { { code = "d", amount = 46 }, { code = "t", amount = 1 } })
Choice("searing_pain", 14, 512, 3, { { code = "d", amount = 46 }, { code = "c", amount = 17 } })
Choice("corruption", 15, 560, 0, { { code = "d", amount = 18 }, { code = "t", amount = 1 } })
Choice("demonic_knowledge", 17, 655, 4, { { code = "d", amount = 65 }, { code = "c", amount = 23 } })
Choice("the_human_spirit", 18, 700, 2, {})
local run = { zone = T("Durotar", "杜隆塔尔"), time = 1264, result = "victory",
	progression = { version = 1, complete = true, skills = skills, choices = choices } }

local groups = {}
local function Capture(label)
	local window = SurvivorUIProgression
	window.content:ClearAllPoints()
	window.content:SetPoint("TOPLEFT", window.scroll, "TOPLEFT", 0, 0)
	local _, scrollBottom = Frames.Rect(window.scroll)
	local _, windowBottom, _, windowTop = Frames.Rect(window)
	local regions = {}
	for _, region in ipairs(Frames.Dump(window)) do
		if region.y + region.h <= windowTop - scrollBottom + 1 or region.y < 58 + 6 * bump then table.insert(regions, region) end
	end
	table.insert(groups, { label = label, w = window:GetWidth(), h = windowTop - windowBottom, regions = regions })
end
SurvivorUI_RebornProgression.ShowHistory(run, run)
Capture(T("Grouped by skill", "按技能分组"))
SurvivorUIProgression.sort.scripts.OnClick()
Capture(T("Ordered by time", "按时间排序"))

local file = assert(io.open(output, "w"))
file:write(Frames.Encode({ locale = locale, bump = bump, columns = 2, groups = groups }))
file:close()
