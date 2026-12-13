-- End-to-end host regressions for the Endless boss countdown: the production
-- RebornCompat.lua, Tracker.lua and Dial.lua on the frame stand-in, driven by
-- synthetic AZSRUN lines. AZS_GetRunTime and the AzerothSurvivorsAPI `nbin`
-- to `nb` copy follow native 0.8.3 Run.lua and Api.lua.
-- Run from the repository root: lua tests/test_reborn_tracker.lua
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
string.gfind = string.gfind or string.gmatch

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		print("PASS " .. name)
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail and (": " .. tostring(detail)) or ""))
	end
end
local function eq(name, got, want)
	check(name, got == want, "got=" .. tostring(got) .. " want=" .. tostring(want))
end

local Frames = dofile("tests/support/frames.lua").Install()
local now = 500
function GetTime() return now end
function time() return now end
function getglobal(key) return _G[key] end
local words = {}
function SurvivorUI_T(text) return words[text] or text end
function SurvivorUI_TF(text, ...)
	local values = { ... }
	return (string.gsub(SurvivorUI_T(text), "{(%d)}", function(i) return tostring(values[tonumber(i)]) end))
end
SurvivorUIDB = { tracker = true }
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
GameTooltip = Frames.CreateFrame("GameTooltip", "GameTooltip")
AZS_RequestAbilities = function() end
AZS_RUN, AZS_SCHEDULE, AZS_ZONE, AZS_UNITS = {}, {}, { zname = "Arena" }, {}
function SurvivorUI_IsHyper() return false end

function AZS_GetPhase() return AZS_RUN.ph end
function AZS_GetRunTime()
	local t = AZS_RUN.t
	if t and AZS_RUN.ph == "playing" and AZS_RUN_UPDATED then
		t = t + (GetTime() - AZS_RUN_UPDATED)
	end
	return t
end
local function Line(fields)
	fields.nb = fields.nbin
	AZS_RUN, AZS_RUN_UPDATED = fields, GetTime()
end

dofile("SurvivorUI/Format.lua")
dofile("SurvivorUI/RebornCompat.lua")
dofile("SurvivorUI/Tracker.lua")
dofile("SurvivorUI/Dial.lua")
local head = SurvivorUITracker
head:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -200)
local watcher
for _, region in ipairs(Frames.regions) do
	if region ~= head and region.scripts.OnUpdate and not region.parent and not region.name then watcher = region end
end

local function Draw(seconds)
	now = now + (seconds or 0)
	arg1 = 1
	watcher.scripts.OnUpdate()
	head.scripts.OnUpdate()
end

local function Shown(region)
	local texts = {}
	for _, item in ipairs(Frames.regions) do
		local node, inside = item, false
		while node do
			if node == region then inside = true end
			node = node.parent
		end
		if inside and item.kind == "FontString" and item:IsVisible() and item.text and item.text ~= "" then
			table.insert(texts, (string.gsub(string.gsub(item.text, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")))
		end
	end
	return table.concat(texts, " | ")
end
local function Has(region, text) return string.find(Shown(region), text, 1, true) ~= nil end
local function DialNext(clock) return Has(head, "Next boss") and Has(head, "in " .. clock) end
local function NextTime() return head.nextBoss and head.nextBoss:IsShown() and Shown(head.nextBoss.time) or nil end

local function Endless(t, fields)
	local line = { ph = "playing", t = t, endl = 1, endless = 1, nbs = "unknown", nbm = "time", nbc = 6, nbn = "",
		left = -1, bk = 5, bt = 5 }
	for key, value in pairs(fields or {}) do line[key] = value end
	Line(line)
end

-- Classic lines.
SurvivorUIDB.trackerLook = nil
Endless(1000, { nbin = 29, nbat = 1029.6 })
Draw()
eq("classic: next boss on the run clock", NextTime(), "in 0:29")
Draw(2.35)
eq("classic: counts down between lines", NextTime(), "in 0:27")
check("classic: timeline label agrees", Has(head.bossProgress, "in 0:27"), Shown(head.bossProgress))
-- The whole-second `nbin` steps back up: 1002.4 + 28 = 1030.4.
Endless(1002.4, { nbin = 28, nbat = 1029.6 })
Draw(0.05)
eq("classic: a new line does not step it back up", NextTime(), "in 0:27")
Endless(1005, { ph = "paused", nbin = 24, nbat = 1029.6 })
Draw()
eq("classic: paused at the line", NextTime(), "in 0:24")
Draw(30)
eq("classic: no countdown while paused", NextTime(), "in 0:24")
check("classic: paused shows", Has(head, "Paused"), Shown(head))
Endless(1005, { nbin = 24, nbat = 1029.6 })
Draw(10)
eq("classic: resumes from where it stood", NextTime(), "in 0:14")
Draw(20)
eq("classic: never below zero", NextTime(), "in 0:00")
Endless(1031, { nbs = "up", nbin = -1, nbat = 1029.6 })
Draw()
eq("classic: a boss up hides the countdown", NextTime(), nil)
check("classic: boss up on the timeline", Has(head.bossProgress, "Boss up"), Shown(head.bossProgress))
Endless(1100, { nbin = 45 })
Draw()
eq("classic: an older server falls back to nb", NextTime(), "in 0:45")
Draw(5)
eq("classic: nb is never extrapolated", NextTime(), "in 0:45")

-- Tracker Ring.
SurvivorUIDB.trackerLook = "dial"
Endless(2000, { nbin = 59, nbat = 2059.2 })
Draw()
check("dial: next boss on the run clock", DialNext("0:59"), Shown(head))
Draw(4)
check("dial: counts down between lines", DialNext("0:55"), Shown(head))
Endless(2004.3, { nbin = 55, nbat = 2059.2 })
Draw(0.05)
check("dial: a new line does not step it back up", DialNext("0:54"), Shown(head))
Endless(2010, { ph = "paused", nbin = 49, nbat = 2059.2 })
Draw(60)
check("dial: no countdown while paused", DialNext("0:49") and Has(head, "Paused"), Shown(head))
Endless(2010, { nbin = 49, nbat = 2059.2 })
Draw(9)
check("dial: resumes", DialNext("0:40"), Shown(head))
Endless(2060, { nbs = "up", nbin = -1, nbat = 2059.2 })
Draw()
check("dial: a boss up hides the countdown", not Has(head, "Next boss"), Shown(head))
Endless(2100, { nbin = 33 })
Draw(3)
check("dial: an older server falls back to nb", DialNext("0:33"), Shown(head))

-- Campaign to Endless, on the lines.
SurvivorUIDB.trackerLook = nil
now = now + 10000
AZS_SCHEDULE = { { at = 300, name = "First", final = 0, state = "dead" }, { at = 900, name = "Last", final = 1, state = "due" } }
Line({ ph = "playing", t = 5, endl = 0, endless = 0, nbs = "known", nbm = "time", nbin = 895, nbc = 2, nbn = "Last",
	nbat = 900, bk = 1, bt = 2 })
Draw()
eq("campaign: no Endless line", NextTime(), nil)
check("campaign: the schedule's next boss counts on nb", Has(head, "Last") and Has(head, "in 14:55"), Shown(head))
Draw(3)
check("campaign: nbat is not read outside Endless", Has(head, "in 14:55"), Shown(head))
-- One line, the default: the boss alive, else the next, with its place.
check("one line: the next boss with its place among the zone's", Has(head, "Last  2/2") and not Has(head, "First"), Shown(head))
AZS_SCHEDULE[1].state, AZS_SCHEDULE[2].state = "up", "due"
Draw()
check("one line: the boss alive comes first", Has(head, "First  1/2") and not Has(head, "Last"), Shown(head))
AZS_SCHEDULE[1].state = "dead"
Line({ ph = "playing", t = 905, endl = 1, endless = 1, nbs = "unknown", nbm = "time", nbin = 120, nbc = 3, nbn = "",
	nbat = 1025, bk = 2, bt = 2, left = -1 })
Draw(1.5)
eq("endless: the Endless line takes over", NextTime(), "in 1:58")
check("endless, one line: how many of the Campaign's fell", Has(head, "Bosses slain") and Has(head, "1 / 2")
	and not Has(head, "First"), Shown(head))
check("endless: no Campaign countdown left", not Has(head, "in 14:"), Shown(head))
Draw(60)
eq("endless: counts down", NextTime(), "in 0:58")

-- The rift: the crystals' count until they are in, then the step left, until
-- the rift boss's own line; states and counts as the recordings carry them.
local function RiftLine() return head.riftLine and head.riftLine:IsShown() and Shown(head.riftLine) or nil end
local rebornActive = SurvivorUI_RebornActive
SurvivorUI_RebornActive = function() return true end
for _, case in ipairs({
	{ "off", 0, nil }, { "wait", 0, "Rift crystals | 0 / 4" }, { "seek", 3, "Rift crystals | 3 / 4" },
	{ "sealed", 1, "Rift crystals | 1 / 4" }, { "seek", 4, "Rift boss | Portal coming" },
	{ "sealed", 4, "Rift boss | Enter the portal" }, { "open", 4, "Rift boss | Summoning" },
	{ "boss", 4, nil }, { "done", 4, nil },
}) do
	AZS_RIFT = { st = case[1], got = case[2], need = 4, m = "" }
	Draw()
	eq("rift " .. case[1] .. " " .. case[2] .. "/4", RiftLine(), case[3])
end
AZS_RIFT = nil
Draw()
eq("rift: no rift, no line", RiftLine(), nil)
SurvivorUI_RebornActive = rebornActive

-- Simplified Chinese.
dofile("SurvivorUI/Locale_zh.lua")
words = SurvivorUI_WORDS.zh
Endless(3000, { nbin = 10, nbat = 3010 })
Draw(2)
eq("zhCN: next boss line", NextTime(), "0:08后")
check("zhCN: the timeline label is localized", Shown(head.bossProgress) == "0:08后", Shown(head.bossProgress))
Endless(3011, { nbs = "up", nbin = -1, nbat = 3010 })
Draw()
eq("zhCN: boss up is localized", Shown(head.bossProgress), "首领已出现")
SurvivorUI_RebornActive = function() return true end
AZS_RIFT = { st = "sealed", got = 4, need = 4, m = "" }
Draw()
eq("zhCN: the rift's step is localized", RiftLine(), "裂隙首领 | 进入传送门")
AZS_RIFT, SurvivorUI_RebornActive = nil, rebornActive

-- Session 038: Reborn's Hunt stops at the victory, while the run's guardian kills (gk) go on in Endless.
SurvivorUIDB.trackerLook = nil
Line({ ph = "playing", t = 5, endl = 0, endless = 0, nbs = "known", nbm = "time", nbin = 895, nbc = 2, nbn = "Last",
	nbat = 900, bk = 1, bt = 2, gk = 9, hunt = "9,15" })
Draw()
check("minibosses: no Endless count in the Campaign", not Has(head, "无尽模式击杀"), Shown(head))
Endless(4000, { nbin = 60, nbat = 4060, bk = 6, gk = 9 })
Draw()
check("minibosses: Endless starts from the Campaign's guardian kills", Has(head, "无尽模式击杀")
	and Has(head, "首领 0 · 小首领 0"), Shown(head))
Endless(4010, { nbin = 50, nbat = 4060, bk = 7, gk = 11 })
Draw()
check("minibosses: Endless guardian kills count beside the bosses", Has(head, "首领 1 · 小首领 2"), Shown(head))

-- Only a move the move key started saves the tracker's place; a plain drag
-- would otherwise pin it away from its place under the minimap.
local moveKey = false
SurvivorUI_MoveKeyDown = function() return moveKey end
SurvivorUIDB.trackerRight, SurvivorUIDB.trackerTop = nil, nil
head:GetScript("OnDragStart")()
head:GetScript("OnDragStop")()
eq("drag without the move key: no place saved", SurvivorUIDB.trackerRight, nil)
moveKey = true
head:GetScript("OnDragStart")()
head:GetScript("OnDragStop")()
check("drag with the move key: place saved", SurvivorUIDB.trackerRight ~= nil)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
