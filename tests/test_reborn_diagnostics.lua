-- Regressions for the combat and growth calibration observations in
-- SurvivorUI/RebornDiagnostics.lua: character sheet and caps changes,
-- level-ups, buff and cooldown edges, summons, opt-in combat research
-- windows and their completeness, raw cooldown samples, observed aura events,
-- payload bounds and segment retention.
--
-- Run: lua tests/test_reborn_diagnostics.lua (Lua 5.1 or 5.4). Native lines
-- are mocked from the 0.8.3 parsers' field lists (Units.lua, Run.lua,
-- Spells.lua, AzerothSurvivorsAPI/Api.lua) and the combat text feed from the
-- contract in AzerothSurvivorsAPI/CombatText.lua: a ring of 512 events kept
-- 3 s, pages of 1 to 256, `gap` for a cursor older than the ring.

if not table.getn then table.getn = function(t) return #t end end
-- The WoW client's bit library, for the combat log's affiliation flags.
bit = bit or { band = function(a, b)
	local result, place = 0, 1
	while a > 0 and b > 0 do
		if a % 2 == 1 and b % 2 == 1 then result = result + place end
		a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
	end
	return result
end }

local passed, failed = 0, 0
local function check(name, cond, extra)
	if cond then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (extra and (" -- " .. tostring(extra)) or ""))
	end
end
local function eq(name, got, want)
	check(name, got == want, "got=" .. tostring(got) .. " want=" .. tostring(want))
end

local clock = 1000
function GetTime() return clock end
function time() return clock end
local tickers = {}
function CreateFrame()
	local frame = { GetScript = function() end, events = {} }
	frame.RegisterEvent = function(self, name) self.events[name] = true end
	frame.UnregisterEvent = function(self, name) self.events[name] = nil end
	frame.SetScript = function(self, name, fn) self[name] = fn end
	table.insert(tickers, frame)
	return frame
end
function UnitGUID() return "Player-0001" end
SurvivorUIDB = {}
local runId = "azs:r00000001"
function SurvivorUI_RebornRunId() return runId end
local handlers = {}
AZS = { On = function(prefix, fn) handlers[prefix] = fn end, PROTO = 1, ServerProto = 1, ServerBuild = "0.8.3" }
local function fire(prefix, msg)
	if handlers[prefix] then handlers[prefix](msg) end
end
local runClock = 0
AZS_RUN = { ph = "playing", lvl = 1, xp = 0, xpn = 20, t = 0 }
function AZS_GetRunTime() return runClock end

local scriptDir = arg and arg[0] or "tests/test_reborn_diagnostics.lua"
local repoRoot = string.gsub(scriptDir, "tests/test_reborn_diagnostics%.lua$", "")
if repoRoot == "" then repoRoot = "." end
assert(loadfile(repoRoot .. "/SurvivorUI/RebornAnalysisModel.lua"))()
assert(loadfile(os.getenv("DIAG_RECORDER") or (repoRoot .. "/SurvivorUI/RebornDiagnostics.lua")))()
local ticker = tickers[1]

local function current()
	local db = SurvivorUIRebornDiagnostics
	return db.sessions[db.order[table.getn(db.order)]]
end
local function lastEvent(kind)
	local events = current().events
	for i = table.getn(events), 1, -1 do
		if not kind or events[i].type == kind then return events[i] end
	end
end
local function count(kind)
	local n = 0
	for _, segment in pairs(SurvivorUIRebornDiagnostics.sessions) do
		for _, event in ipairs(segment.events) do
			if event.type == kind then n = n + 1 end
		end
	end
	return n
end
local function bytesOf(kind, data)
	local before = current().bytes
	SurvivorUI_RebornRecord(kind, data)
	return current().bytes - before
end
local function tick(seconds)
	clock = clock + seconds
	ticker.OnUpdate()
end
-- One client frame: buff edges wait for the forecast's event of the same frame.
local function nextFrame()
	clock = clock + 0.02
	ticker.OnUpdate()
end
local function split(text, sep)
	local out = {}
	for part in string.gmatch(text .. sep, "(.-)" .. sep) do table.insert(out, part) end
	return out
end
local function contains(list, value)
	for _, item in ipairs(list or {}) do
		if item == value then return true end
	end
	return false
end
local function serialize(value, out)
	if type(value) == "table" then
		for k, v in pairs(value) do serialize(k, out); serialize(v, out) end
	else
		table.insert(out, tostring(value))
	end
	return out
end
-- Each group reports an error as a failure so every field and trigger is
-- checked independently, including against a recorder without them.
local function group(name, body)
	local ok, err = pcall(body)
	check("group " .. name .. " completes", ok, err)
end
local stats, caps, level, edge, edges, summons, window, sizes, enabled, available
local second, third, final, guard, maxBytes, maxEvents, pets

SurvivorUI_RebornRecordStart()
eq("start: combat text is off by default", current().events[1].data.combatText, false)

-- Character sheet: whole-percent AZSSTATS fields, recorded on change only.
group("sheet", function()
	AZS_RUNSTATS = { dmg = 64, buff = 0, crit = 23, critd = 72, cdr = 24, echo = 0, double = 0, dot = 15, area = 24, tgt = 0,
		luck = 15, xp = 0, gold = 44, hpm = 429, red = 16 }
	fire("AZSSTATS")
	stats = lastEvent("native_stats")
	eq("stats: cooldown reduction", stats and stats.data.stats.cdr, 24)
	eq("stats: extra-cast chance", stats and stats.data.stats.echo, 0)
	eq("stats: damage-over-time tick haste", stats and stats.data.stats.dot, 15)
	eq("stats: Luck", stats and stats.data.stats.luck, 15)
	eq("stats: experience gain", stats and stats.data.stats.xp, 0)
	eq("stats: area for coverage", stats and stats.data.stats.area, 24)
	eq("stats: critical damage", stats and stats.data.stats.critd, 72)
	eq("stats: unrelated sheet fields stay out", stats and stats.data.stats.gold, nil)
	eq("stats: run clock provenance", stats and stats.data.runTime, 0)
	eq("stats: phase provenance", stats and stats.data.phase, "playing")
	eq("stats: the first observation has no previous values", stats and stats.data.previous, nil)
	fire("AZSSTATS")
	AZS_RUNSTATS.gold = 99
	fire("AZSSTATS")
	eq("stats: unchanged and unrelated packets add nothing", count("native_stats"), 1)
	AZS_RUNSTATS.cdr, AZS_RUNSTATS.luck = 31, 40
	runClock = 50.04
	fire("AZSSTATS")
	stats = lastEvent("native_stats")
	eq("stats: a change records the new value", stats.data.stats.cdr, 31)
	eq("stats: a change keeps the prior cooldown reduction", stats.data.previous.cdr, 24)
	eq("stats: a change keeps the prior Luck", stats.data.previous.luck, 15)
	eq("stats: unchanged fields are not repeated as previous", stats.data.previous.crit, nil)
	eq("stats: run time is rounded to a tenth", stats.data.runTime, 50)
	AZS_RUNSTATS.dot = 30
	fire("AZSSTATS")
	eq("stats: a tick haste change is recorded", lastEvent("native_stats").data.previous.dot, 15)
end)

-- Caps: AZSCAPS records on arrival, AZSCARDS with the same caps adds nothing.
group("caps", function()
	AZS_CAPS = { cdr = 80, crit = 100, red = 60, echo = 100, haste = 60 }
	fire("AZSCAPS")
	caps = lastEvent("card_caps")
	eq("caps: haste cap", caps and caps.data.caps.haste, 60)
	eq("caps: AZSCAPS is the trigger", caps and caps.data.trigger, "AZSCAPS")
	AZS_CARDS = { kind = "none", cards = {} }
	fire("AZSCARDS")
	eq("caps: an offer with unchanged caps adds no caps event", count("card_caps"), 1)
	AZS_CAPS = { cdr = 80, crit = 100, red = 75, echo = 100, haste = 60 }
	fire("AZSCAPS")
	caps = lastEvent("card_caps")
	eq("caps: a moved cap keeps its prior value", caps.data.previous.red, 60)
	eq("caps: unchanged caps are not listed as previous", caps.data.previous.cdr, nil)
end)

-- Level-ups: XP pickups add nothing; the level change keeps both sides.
group("level", function()
	AZS_RUNSTATS.xp = 20
	for xp = 1, 19 do
		AZS_RUN = { ph = "playing", lvl = 1, xp = xp, xpn = 20, t = 60 + xp, sl = 0 }
		fire("AZSRUN")
	end
	eq("level: XP pickups are not recorded", count("level_up"), 0)
	AZS_RUN = { ph = "choosing", lvl = 2, xp = 3, xpn = 31, t = 80.5, sl = 1 }
	fire("AZSRUN")
	level = lastEvent("level_up")
	eq("level: from", level and level.data.from, 1)
	eq("level: to", level and level.data.to, 2)
	eq("level: native run time of the level-up", level and level.data.runTime, 80.5)
	eq("level: overflow XP after", level and level.data.xp, 3)
	eq("level: requirement after", level and level.data.xpn, 31)
	eq("level: requirement before", level and level.data.before.xpn, 20)
	eq("level: XP before", level and level.data.before.xp, 19)
	eq("level: run time of the last sample before", level and level.data.before.runTime, 79)
	eq("level: stored level-ups", level and level.data.stored, 1)
	eq("level: experience gain context", level and level.data.xpGain, 20)
	fire("AZSRUN")
	eq("level: a repeated line is not a second level-up", count("level_up"), 1)
	runId = "azs:r00000002"
	AZS_RUN = { ph = "playing", lvl = 1, xp = 0, xpn = 20, t = 0 }
	fire("AZSRUN")
	AZS_RUN = { ph = "playing", lvl = 3, xp = 0, xpn = 40, t = 1 }
	runId = "azs:r00000003"
	fire("AZSRUN")
	eq("level: a new run never pairs with the previous run", count("level_up"), 1)
	runId = "azs:r00000001"
	AZS_RUN = { ph = "playing", lvl = 2, xp = 3, xpn = 31, t = 81 }
	fire("AZSRUN")

	AZS_END = { result = "victory", t = 1200, endl = 0, lvl = 41, txp = 98765 }
	fire("AZSEND")
	eq("end: final level", lastEvent("native_end").data.level, 41)
	eq("end: total experience", lastEvent("native_end").data.txp, 98765)

	-- Reborn 0.8.6+: every drop toast, the run's end items and the whole end line.
	AZS_ZONE = { zone = "shadowmoon", dt = 1, heroic = 1, run = runId }
	AZS_RUN = { ph = "playing", lvl = 30, xp = 0, xpn = 40, t = 700, endless = 0 }
	runClock = 700
	function AZS_Fields(msg)
		local fields = {}
		for key, value in string.gmatch(msg, "([%w_]+)=([^;]*)") do fields[key] = tonumber(value) or value end
		return fields
	end
	fire("AZSLOOT", "rarity=3;set=1;ilvl=270;slot=2;stars=1;name=Robe;stats=+2% area^!+1% crit;up=1;use=1")
	local loot = lastEvent("native_loot")
	eq("loot: item level", loot and loot.data.fields.ilvl, 270)
	eq("loot: stats kept as sent", loot and loot.data.fields.stats, "+2% area^!+1% crit")
	eq("loot: zone context", loot and loot.data.context.zone, "shadowmoon")
	eq("loot: difficulty tier", loot and loot.data.context.tier, 1)
	eq("loot: run time", loot and loot.data.context.runTime, 700)
	fire("AZSLOOT", "stats=" .. string.rep("x", 400))
	eq("loot: a long field is cut", string.len(lastEvent("native_loot").data.fields.stats), 240)
	AZS_END_LOOT = { { rarity = 4, icon = "INV_Staff_01", name = "Staff",
		detail = { i = 1, ilvl = 276, kind = "Staff", slot = 8, power = 12.5, wornpower = 10.1 } } }
	fire("AZSENDITEM", "i=1;ilvl=276;kind=Staff;slot=8;power=12.5;wornpower=10.1")
	eq("end item: recorded on its own", lastEvent("native_end_item").data.fields.power, 12.5)
	AZS_END = { result = "defeat", t = 900, endl = 0, lvl = 38, txp = 4000, bosswipe = 1, restartboss = 1, diff = 1 }
	fire("AZSEND")
	local ending = lastEvent("native_end")
	eq("end: wipe flag kept", ending.data.fields.bosswipe, 1)
	eq("end: restart flag kept", ending.data.fields.restartboss, 1)
	eq("end: loot row", ending.data.loot[1].name, "Staff")
	eq("end: loot item level", ending.data.loot[1].detail.ilvl, 276)
	eq("end: worn power beside the drop's", ending.data.loot[1].detail.wornpower, 10.1)
	AZS_Fields, AZS_END_LOOT, AZS_ZONE = nil, nil, nil
end)

-- Buff edges keyed by spell ID on the run clock. Without a forecast event in
-- the same frame they are recorded alone on the next frame.
group("buffs", function()
	runClock = 100
	AZS_BUFFS = { { spell = 642, left = 5, stacks = 1 } }
	fire("AZSBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("buffs: the first packet in a run reports what is present", edge and edge.data.edges[1].edge, "present")
	eq("buffs: source", edge and edge.data.source, "AZS_BUFFS")
	AZS_BUFFS = {}
	runClock = 101
	fire("AZSBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("buffs: removal", edge.data.edges[1].edge, "end")
	eq("buffs: removal keeps the expected remainder", edge.data.edges[1].expected, 4)
	runClock = 322.5
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("buffs: Metamorphosis activation", edge.data.edges[1].edge, "start")
	eq("buffs: activation spell ID", edge.data.edges[1].spell, 47241)
	eq("buffs: activation remaining seconds", edge.data.edges[1].left, 12)
	eq("buffs: activation run clock", edge.data.runTime, 322.5)
	edges = count("effect_edge")
	runClock = 323.5
	AZS_BUFFS = { { spell = 47241, left = 11, stacks = 1 } }
	fire("AZSBUFFS")
	nextFrame()
	eq("buffs: a countdown packet is not an edge", count("effect_edge"), edges)
	AZS_RUN.ph = "paused"
	clock = clock + 30
	fire("AZSBUFFS")
	nextFrame()
	AZS_RUN.ph = "playing"
	eq("buffs: a pause is not a refresh", count("effect_edge"), edges)
	runClock = 328.5
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("buffs: a recast while active is a refresh", edge.data.edges[1].edge, "refresh")
	AZS_BUFFS = { { spell = 47241, left = 11, stacks = 3 } }
	runClock = 329.5
	fire("AZSBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("buffs: a stack change", edge.data.edges[1].edge, "stacks")
	eq("buffs: a stack change keeps the prior stacks", edge.data.edges[1].priorStacks, 1)
	AZS_PLAYER_BUFFS = { { key = "fel_rush", stacks = 1, ends = 340, duration = 10, icon = "x", name = "Localized" } }
	fire("AZSPLAYERBUFFS")
	nextFrame()
	AZS_PLAYER_BUFFS = {}
	fire("AZSPLAYERBUFFS")
	nextFrame()
	AZS_PLAYER_BUFFS = { { key = "fel_rush", stacks = 1, ends = 345, duration = 10, icon = "x", name = "Localized" } }
	fire("AZSPLAYERBUFFS")
	nextFrame()
	edge = lastEvent("effect_edge")
	eq("player buffs: keyed by key", edge.data.edges[1].key, "fel_rush")
	eq("player buffs: start", edge.data.edges[1].edge, "start")
	eq("player buffs: native full duration", edge.data.edges[1].duration, 10)
	eq("player buffs: no localized name", edge.data.edges[1].name, nil)
end)

-- The forecast's buff signature (RebornDamage, registered after the recorder)
-- and the buff edges of the same line become one event: the replay input
-- keeps its fields, and the edges keep their run clock and remaining time.
group("buff consolidation", function()
	runClock = 360
	AZS_BUFFS = {}
	fire("AZSBUFFS")
	SurvivorUI_RebornRecord("damage_context", { event = "buffs", revision = 40, run = runId, buffs = "" })
	nextFrame()
	edges = count("effect_edge")
	local contexts = count("damage_context")
	runClock = 361.5
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	SurvivorUI_RebornRecord("damage_context", { event = "buffs", revision = 41, run = runId, buffs = "5:472411:1" })
	nextFrame()
	local merged = lastEvent("damage_context")
	eq("consolidation: no separate edge event", count("effect_edge"), edges)
	eq("consolidation: one forecast event", count("damage_context"), contexts + 1)
	eq("consolidation: the replay signature is kept", merged.data.buffs, "5:472411:1")
	eq("consolidation: the edge joins it", merged.data.edges and merged.data.edges[1].edge, "start")
	eq("consolidation: with its remaining time", merged.data.edges and merged.data.edges[1].left, 12)
	eq("consolidation: on the run clock", merged.data.runTime, 361.5)
	runClock = 366
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	SurvivorUI_RebornRecord("damage_context", { event = "buffs", revision = 41, run = runId, buffs = "5:472411:1" })
	nextFrame()
	eq("consolidation: a refresh without a signature change stays an edge event", count("effect_edge"), edges + 1)
	eq("consolidation: the refresh is kept", lastEvent("effect_edge").data.edges[1].edge, "refresh")
end)

-- Cooldown-start edges for long cooldowns, on the client clock for spells.
group("cooldowns", function()
	runClock = 400
	AZS_SPELLS_AT = clock
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 0, cdmax = 24.9 },
		{ key = "shadow_bolt", spell = 686, rank = 1, cd = 0, cdmax = 1.1 } }
	edges = count("effect_edge")
	fire("AZSSPELLS")
	eq("cooldowns: the first observation seeds without an edge", count("effect_edge"), edges)
	runClock = 401
	clock = clock + 1
	AZS_SPELLS_AT = clock
	local castClient = clock - 0.5 - 1000
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 24.4, cdmax = 24.9 },
		{ key = "shadow_bolt", spell = 686, rank = 1, cd = 1.0, cdmax = 1.1 } }
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	eq("cooldowns: a start is recorded", edge and edge.data.edges[1].edge, "cooldown")
	eq("cooldowns: one edge for the long cooldown only", edge and table.getn(edge.data.edges), 1)
	eq("cooldowns: effective cooldown", edge and edge.data.edges[1].cdmax, 24.9)
	check("cooldowns: estimated cast on the client clock",
		edge and math.abs(edge.data.edges[1].cast - castClient) < 0.011, edge and edge.data.edges[1].cast)
	eq("cooldowns: source", edge and edge.data.source, "AZS_SPELLS")
	edges = count("effect_edge")
	for step = 1, 10 do
		runClock = 401 + step
		clock = clock + 1
		AZS_SPELLS_AT = clock
		AZS_SPELLS[1].cd = 24.4 - step
		fire("AZSSPELLS")
	end
	eq("cooldowns: a ticking cooldown adds nothing", count("effect_edge"), edges)
	-- A pause holds the run clock while the client clock and cd keep running.
	AZS_RUN.ph = "paused"
	for _ = 1, 14 do
		clock = clock + 1
		AZS_SPELLS_AT = clock
		AZS_SPELLS[1].cd = math.max(0, AZS_SPELLS[1].cd - 1)
		fire("AZSSPELLS")
	end
	-- A server that freezes cd while held repeats it on later lines.
	for _ = 1, 5 do
		clock = clock + 1
		AZS_SPELLS_AT = clock
		fire("AZSSPELLS")
	end
	eq("cooldowns: a hold is never a restart", count("effect_edge"), edges)
	AZS_RUN.ph = "playing"
	runClock = runClock + 0.2
	clock = clock + 0.2
	AZS_SPELLS_AT = clock
	AZS_SPELLS[1].cd = 24.9
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	check("cooldowns: the recast after a hold is measured on the client clock",
		edge and math.abs(edge.data.edges[1].sinceLast - (clock - 1000 - 24.9 + 24.9 - castClient)) < 0.011,
		edge and edge.data.edges[1].sinceLast)
	-- The first line after a cast arrives while a pause holds the run clock:
	-- the cast is 0.9 client seconds before the line, whatever the run clock did.
	runClock, clock = runClock + 30, clock + 30
	AZS_SPELLS_AT = clock
	AZS_SPELLS[1].cd = 0
	fire("AZSSPELLS")
	runClock, clock = runClock + 0.3, clock + 0.3
	AZS_RUN.ph = "paused"
	clock = clock + 0.6
	AZS_SPELLS_AT = clock
	AZS_SPELLS[1].cd = 24.0
	fire("AZSSPELLS")
	AZS_RUN.ph = "playing"
	edge = lastEvent("effect_edge")
	check("cooldowns: a line read in a hold places the cast 0.9 s before it",
		edge and math.abs(edge.data.edges[1].cast - (clock - 1000 - 0.9)) < 0.011, edge and edge.data.edges[1].cast)
	eq("cooldowns: the hold is flagged", edge and edge.data.edges[1].hold, true)
	AZS_TIMERS = { { name = "demonic_pact", icon = "i", kind = "talent", ready = 420, wait = 12 },
		{ name = "quick_proc", icon = "i", kind = "talent", ready = 426, wait = 2 } }
	runClock = 426
	fire("AZSTIMERS")
	edges = count("effect_edge")
	runClock = 430
	AZS_TIMERS[1].ready, AZS_TIMERS[2].ready = 441.5, 431
	fire("AZSTIMERS")
	edge = lastEvent("effect_edge")
	eq("timers: a talent clock restart is an edge", count("effect_edge"), edges + 1)
	eq("timers: keyed by the clock name", edge.data.edges[1].name, "demonic_pact")
	eq("timers: one edge for the long clock only", table.getn(edge.data.edges), 1)
	eq("timers: source", edge.data.source, "AZS_TIMERS")
	eq("timers: estimated start on the run clock", edge.data.edges[1].cast, 429.5)
end)

-- Summons and totems through the native API functions, and each summon
-- through AZSPETS rows with run-local numbers.
group("summons", function()
	pets = { { key = "imp", kind = "demon", name = "Imp", icon = "i", count = 2, permanent = 1, temporary = 1, remaining = 4.26 } }
	function AZS_GetSummonGroups() return pets, 2 end
	function AZS_GetTotems() return { { key = "searing", spell = 3599, name = "Totem", icon = "t", count = 1, cap = 2, duration = 30, remaining = 12 } } end
	runClock = 450
	-- Without AZSPETS rows the groups are the only summon evidence.
	AZS_PETS = nil
	fire("AZSPETS")
	summons = lastEvent("summon_state")
	eq("summons: total", summons and summons.data.total, 2)
	eq("summons: group count", summons and summons.data.groups[1].count, 2)
	eq("summons: remaining", summons and summons.data.groups[1].remaining, 4.3)
	eq("summons: names are omitted", summons and summons.data.groups[1].name, nil)
	eq("summons: totem cap", summons and summons.data.totems[1].cap, 2)
	AZS_PETS = { { id = 9001, entry = 416, key = "imp", kind = "demon", ends = -1, dur = 0, icon = "i", name = "Imp" },
		{ id = 9002, entry = 416, key = "imp", kind = "demon", ends = 454.26, dur = 15, icon = "i", name = "Imp" } }
	fire("AZSPETS")
	eq("summons: with AZSPETS rows the groups give way to summon edges", lastEvent("summon_state").data.groups[1], nil)
	eq("summons: totems are still recorded", lastEvent("summon_state").data.totems[1].cap, 2)
	local states = count("summon_state")
	local first = lastEvent("summon_edge")
	eq("summon edges: the line's total", first and first.data.total, 2)
	eq("summon edges: the first line lists what is present", first and first.data.edges[1].edge, "present")
	eq("summon edges: run-local numbers", first and first.data.edges[2].n, 2)
	eq("summon edges: no unit id", first and first.data.edges[1].id, nil)
	eq("summon edges: no name", first and first.data.edges[1].name, nil)
	local summonEdges = count("summon_edge")
	pets[1].remaining = 3
	runClock = 451
	fire("AZSPETS")
	fire("AZSTOTEMS")
	eq("summons: a remaining countdown adds nothing", count("summon_state"), states)
	eq("summon edges: a countdown is never an edge", count("summon_edge"), summonEdges)
	-- The temporary imp expires and another replaces the permanent one: the
	-- group count stays two.
	runClock = 455
	AZS_PETS = { { id = 9003, entry = 416, key = "imp", kind = "demon", ends = 470, dur = 15 },
		{ id = 9004, entry = 17252, key = "felguard", kind = "demon", ends = -1, dur = 0 } }
	fire("AZSPETS")
	local changed = lastEvent("summon_edge")
	local byEdge = {}
	for _, row in ipairs(changed and changed.data.edges or {}) do byEdge[row.edge .. ":" .. row.n] = row end
	check("summon edges: a new summon appears with the next number", byEdge["appear:3"] ~= nil)
	eq("summon edges: its remaining time", byEdge["appear:3"] and byEdge["appear:3"].left, 15)
	check("summon edges: the temporary one expires at its end", byEdge["expire:2"] ~= nil)
	eq("summon edges: the permanent one is gone early and replaced by its kind",
		byEdge["gone:1"] and byEdge["gone:1"].replaced, true)
	runClock = 460
	AZS_PETS[1].ends = 480
	AZS_PETS[2].ends = 470
	fire("AZSPETS")
	byEdge = {}
	for _, row in ipairs(lastEvent("summon_edge").data.edges) do byEdge[row.edge .. ":" .. row.n] = row end
	check("summon edges: a later end is an extension", byEdge["extend:3"] ~= nil)
	check("summon edges: a permanent summon becoming temporary", byEdge["temporary:4"] ~= nil)
	runId = "azs:r00000004"
	fire("AZSPETS")
	eq("summon edges: a new run numbers summons afresh", lastEvent("summon_edge").data.edges[1].n, 1)
	runId = "azs:r00000001"
end)

-- Combat research: a native-contract feed, frames of 0.05 s and scripted hits.
local feed = { ring = {}, seq = 0, calls = 0 }
function feed.push(source, spell, periodic, target, amount, crit, kind)
	feed.seq = feed.seq + 1
	feed.ring[feed.seq] = { seq = feed.seq, at = clock, runSeconds = runClock, kind = kind or "damage", anchorId = target,
		targetName = "Mob", amount = amount, overkill = 0, critical = crit == true, periodic = periodic == true,
		spellId = spell, abilityName = "Name", school = 32, sourceId = source, sourceName = "Source", sourceGuid = source }
	feed.ring[feed.seq - 512] = nil
end
local function feedEvents(cursor, limit)
	feed.calls = feed.calls + 1
	limit = math.min(limit or 256, 256)
	local after = cursor and tonumber(string.match(cursor, "^ct:(%d+)$"))
	if after and after > feed.seq then after = nil end
	local oldest = math.max(1, feed.seq - 511)
	while feed.ring[oldest] and clock - feed.ring[oldest].at > 3 do oldest = oldest + 1 end
	local from, gap = nil, false
	if after then
		from = after + 1
		if from < oldest then gap, from = true, oldest end
	else
		from = feed.seq + 1
		while from > oldest and feed.ring[from - 1] and clock - feed.ring[from - 1].at <= 1 do from = from - 1 end
	end
	local events, last = {}, from - 1
	for n = from, feed.seq do
		if table.getn(events) >= limit then break end
		local copy = {}
		for k, v in pairs(feed.ring[n]) do copy[k] = v end
		table.insert(events, copy)
		last = n
	end
	return { apiVersion = 1, cursor = "ct:" .. math.max(last, 0), events = events, hasMore = last < feed.seq, gap = gap }
end
local HERO, DEMON_A, DEMON_B = "Player-0001", "Creature-0-0-0-0-17252-0000AAAA", "Creature-0-0-0-0-17252-0000BBBB"
local MOBS = {}
for i = 1, 12 do MOBS[i] = string.format("Creature-0-0-0-0-99-%08X", i) end
local function Stream(series)
	for _, s in ipairs(series) do s.next, s.n = runClock + (s.offset or 0), 0 end
	return function()
		for _, s in ipairs(series) do
			while runClock >= s.next do
				s.n = s.n + 1
				for _, target in ipairs(s.targets) do
					feed.push(s.source, s.spell, s.periodic, target, s.amount + s.n % 3, s.critEvery and s.n % s.critEvery == 0)
				end
				s.next = s.next + s.period
			end
		end
	end
end
local maxCallsPerTick = 0
local function play(seconds, emit)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		clock = clock + 0.05
		if AZS_RUN.ph == "playing" then runClock = runClock + 0.05 end
		if emit then emit() end
		local calls = feed.calls
		ticker.OnUpdate()
		if feed.calls - calls > maxCallsPerTick then maxCallsPerTick = feed.calls - calls end
	end
end
local function light()
	return Stream({
		{ source = HERO, spell = 686, period = 0.5, targets = { MOBS[1] }, amount = 9000, offset = 0.01 },
		{ source = DEMON_A, period = 1.0, targets = { MOBS[2] }, amount = 500, offset = 0.02 },
	})
end
local function findRow(rows, prefix)
	for _, row in ipairs(rows or {}) do
		if string.sub(row, 1, string.len(prefix)) == prefix then return split(row, ",") end
	end
end
local function lastWindow()
	return lastEvent("combat_window")
end
local function ensure(research)
	if not SurvivorUI_RebornRecordStatus().active then SurvivorUI_RebornRecordStart() end
	if research ~= nil then SurvivorUI_RebornRecordCombat(research) end
	AZS_GetCombatTextEvents = feedEvents
	AZS_RUN.ph = "playing"
end

-- Combat text: off by default, then bounded research windows around edges.
group("combat", function()
	AZS_GetCombatTextEvents = feedEvents
	runClock = 500
	AZS_RUN = { ph = "playing", lvl = 5, t = 500 }
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 1 })
	play(4, light())
	eq("combat: no window while research is off", count("combat_window"), 0)
	eq("combat: the native feed is not read while off", feed.calls, 0)
	enabled, available = SurvivorUI_RebornRecordCombat(true)
	eq("combat: opt-in persists", SurvivorUIDB.rebornRecordCombat, true)
	eq("combat: the native feed is detected", available, true)
	eq("combat: the toggle is noted in the capture", lastEvent("capture_note").data.combatText, true)
	eq("combat: status reports the preference", SurvivorUI_RebornRecordStatus().combatText, true)

	-- Two demons with the same melee attack, one cleaving three targets per
	-- blow, the hero's strikes with critical hits, and Corruption on two targets.
	local stream = Stream({
		{ source = DEMON_A, period = 1.0, targets = { MOBS[1], MOBS[2], MOBS[3] }, amount = 500, offset = 0.02 },
		{ source = DEMON_B, period = 1.5, targets = { MOBS[1] }, amount = 520, offset = 0.27 },
		{ source = HERO, spell = 686, period = 1.0, targets = { MOBS[1] }, amount = 9000, critEvery = 4, offset = 0.11 },
		{ source = HERO, spell = 172, periodic = true, period = 1.0, targets = { MOBS[1] }, amount = 1500, offset = 0.31 },
		{ source = HERO, spell = 172, periodic = true, period = 1.0, targets = { MOBS[2] }, amount = 1500, offset = 0.61 },
	})
	play(10, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 2 })
	local pickSeq = lastEvent("card_action").seq
	local at = runClock
	play(3, stream)
	SurvivorUI_RebornRecord("rank_change", { key = "shadow_bolt", from = 1, to = 2 })
	play(6, stream)
	window = lastWindow()
	eq("combat: one window", count("combat_window"), 1)
	eq("combat: trigger", window and window.data.trigger, "pick")
	eq("combat: trigger sequence", window and window.data.triggerSeq, pickSeq)
	check("combat: a later edge inside the window is listed",
		window and window.data.triggers and string.find(window.data.triggers[1], "^rank:shadow_bolt@3") ~= nil)
	eq("combat: complete", window and window.data.status, "complete")
	eq("combat: no completeness reasons", window and window.data.reasons, nil)
	eq("combat: the half before covers 8 s", window and window.data.before.from, math.floor((at - 8) * 100 + 0.5) / 100)
	eq("combat: the half after covers 8 s", window and window.data.after.to, math.floor((at + 8) * 100 + 0.5) / 100)
	eq("combat: the window's run", window and window.data.run, runId)
	local before, after = window.data.before, window.data.after
	local cleave, single
	for _, row in ipairs(before.series) do
		local f = split(row, ",")
		if f[2] == "melee" and f[14] == "3" then cleave = f elseif f[2] == "melee" then single = f end
	end
	check("combat: the cleaving demon has its own series", cleave ~= nil)
	check("combat: the other demon has its own series", single ~= nil)
	check("combat: two summon sources are not merged", cleave and single and cleave[1] ~= single[1] and cleave[1] ~= "0")
	eq("combat: each cleave blow hits three targets", cleave and tonumber(cleave[4]), cleave and 3 * tonumber(cleave[13]))
	eq("combat: the cleave reaches three distinct targets", cleave and cleave[12], "3")
	local cleaveAfter = cleave and findRow(after.series, cleave[1] .. ",melee,0,")
	eq("combat: a summon keeps its number in the half after", cleaveAfter and cleaveAfter[14], "3")
	local times = cleave and findRow(before.times, cleave[1] .. ",melee,0:")
	local blowTimes = times and split(string.match(table.concat(times, ","), ":(.*)$"), " ")
	eq("combat: one time per blow", blowTimes and table.getn(blowTimes), cleave and tonumber(cleave[13]))
	check("combat: a blow time carries its target count", blowTimes and string.find(blowTimes[1], "/3$") ~= nil, blowTimes and blowTimes[1])
	check("combat: blow times are window-relative and ascending", blowTimes
		and tonumber(string.match(blowTimes[1], "^[-%d.]+")) < tonumber(string.match(blowTimes[2], "^[-%d.]+"))
		and tonumber(string.match(blowTimes[1], "^[-%d.]+")) < 0)
	local strike = findRow(before.series, "0,686,0,")
	check("combat: critical hits are counted apart", strike and tonumber(strike[6]) >= 1)
	check("combat: non-critical minimum and maximum", strike and tonumber(strike[8]) >= 9000 and tonumber(strike[9]) <= 9002)
	check("combat: critical minimum", strike and tonumber(strike[10]) >= 9000)
	eq("combat: a sample of non-critical amounts", strike and table.getn(split(strike[15], " ")), 3)
	local ticks = 0
	for _, row in ipairs(before.ticks or {}) do
		if string.find(row, "^0,172,1,") then ticks = ticks + 1 end
	end
	eq("combat: Corruption ticks per target", ticks, 2)
	local text = table.concat(serialize(window.data, {}), " ")
	check("combat: no GUIDs are recorded", not string.find(text, "Creature", 1, true) and not string.find(text, "Player-", 1, true))
	check("combat: no names are recorded", not string.find(text, "Mob", 1, true) and not string.find(text, "Source", 1, true))

	-- Within the spacing an edge opens no window.
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 3 })
	play(12, stream)
	eq("combat: an edge within the spacing opens no window", count("combat_window"), 1)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 4 })
	play(9, stream)
	eq("combat: a second window after the spacing", count("combat_window"), 2)
	eq("combat: suppressed edges are counted", lastWindow().data.counters.suppressed, 1)
end)

-- A native ring overflow inside the half after: 900 hits in one frame.
group("overflow", function()
	ensure(true)
	play(25, light())
	local lost = lastWindow() and lastWindow().data.counters.lost or 0
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 5 })
	play(1)
	for i = 1, 900 do feed.push(HERO, 1949, false, MOBS[1 + i % 10], 800, false) end
	play(9)
	window = lastWindow()
	eq("overflow: the window is partial", window.data.status, "partial")
	check("overflow: the reason is a native gap", contains(window.data.reasons, "gap"))
	eq("overflow: the lost count is exact", window.data.loss and window.data.loss.lost, 388)
	check("overflow: the gap keeps its window-relative range",
		window.data.loss and window.data.loss.gaps and string.find(window.data.loss.gaps[1], ",388$") ~= nil)
	eq("overflow: capture counters keep the loss", window.data.counters.lost, lost + 388)
end)

-- Twelve overflows inside one window: the lost count sums every gap, not
-- only the ranges written.
group("many gaps", function()
	ensure(true)
	play(25, light())
	local lost = lastWindow().data.counters.lost
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 12 })
	for _ = 1, 12 do
		for i = 1, 900 do feed.push(HERO, 1949, false, MOBS[1 + i % 10], 800, false) end
		play(0.6)
	end
	play(2)
	window = lastWindow()
	eq("many gaps: the lost count covers every gap in the window", window.data.loss and window.data.loss.lost,
		window.data.counters.lost - lost)
	check("many gaps: more native loss than the written ranges show", window.data.counters.lost - lost > 8 * 388)
	eq("many gaps: eight ranges are written", window.data.loss and table.getn(window.data.loss.gaps or {}), 8)
	check("many gaps: the gap count is kept", window.data.loss and (window.data.loss.gapCount or 0) > 8)
	eq("many gaps: still partial while fewer hits were lost than observed", window.data.status, "partial")
end)

-- Adaptive draining at 300 hits a second from the hero and three demons on
-- ten targets: no loss, at most two native calls per tick, and no reads at
-- all once research is off.
group("dense feed", function()
	local series = {}
	for i = 1, 10 do
		table.insert(series, { source = HERO, spell = 172, periodic = true, period = 0.5, targets = { MOBS[i] }, amount = 1500, offset = i / 20 })
		table.insert(series, { source = HERO, spell = 980, periodic = true, period = 0.5, targets = { MOBS[i] }, amount = 1300, offset = i / 25 })
	end
	table.insert(series, { source = HERO, spell = 1949, period = 0.04, targets = { MOBS[1], MOBS[2], MOBS[3], MOBS[4], MOBS[5],
		MOBS[6], MOBS[7], MOBS[8], MOBS[9], MOBS[10] }, amount = 800 })
	for _, demon in ipairs({ DEMON_A, DEMON_B, "Creature-0-0-0-0-416-0000CCCC" }) do
		table.insert(series, { source = demon, period = 0.25, targets = { MOBS[1], MOBS[2], MOBS[3], MOBS[4] }, amount = 500 })
	end
	ensure(true)
	local before = feed.seq
	local counters = lastWindow().data.counters
	local lost, fast = counters.lost, counters.fast
	maxCallsPerTick = 0
	local cpu = os.clock()
	play(30, Stream(series))
	cpu = os.clock() - cpu
	local rate = (feed.seq - before) / 30
	check("dense: the stream is at least 300 hits a second", rate >= 300, rate)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 6 })
	play(9, Stream(series))
	window = lastWindow()
	eq("dense: no hit is lost", window.data.counters.lost, lost)
	check("dense: fast draining is used", window.data.counters.fast > fast)
	check("dense: at most two native calls a tick", maxCallsPerTick <= 2, maxCallsPerTick)
	eq("dense: the window is complete", window.data.status, "complete")
	check("dense: summon blows beyond the time cap are counted, not silent",
		window.data.loss and (window.data.loss.times or 0) > 0)
	if os.getenv("DIAG_PRINT_SIZES") then print("dense feed cpu (s per 30 s)", cpu, "rate", rate) end
	SurvivorUI_RebornRecordCombat(false)
	local calls = feed.calls
	play(10, Stream(series))
	eq("dense: research off reads nothing", feed.calls, calls)
	SurvivorUI_RebornRecordCombat(true)
end)

-- The local ring for the half before an edge holds 5,120 hits: at 800 hits
-- a second it covers less than 8 s, which is reported, not hidden. A rise
-- through 300 hits a second switches to fast draining without loss.
group("local ring", function()
	ensure(true)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 7 })
	play(25, light())
	local lost = lastWindow().data.counters.lost
	local function Burst(count, period)
		local series = {}
		for i = 1, count do
			table.insert(series, { source = HERO, spell = 1949, period = period, targets = { MOBS[i] }, amount = 800, offset = 0.001 * i })
		end
		return Stream(series)
	end
	play(2, Burst(6, 0.02))
	play(8, Burst(8, 0.01))
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 8 })
	play(9, light())
	window = lastWindow()
	check("ring: the truncated half is reported", contains(window.data.reasons, "ring"), table.concat(window.data.reasons or {}, ","))
	check("ring: the half before starts where the ring does", window.data.before.from > window.data.runTime - 8)
	check("ring: no native loss was involved", not contains(window.data.reasons, "gap") and window.data.counters.lost == lost)
	eq("ring: the window is partial", window.data.status, "partial")
end)

-- Partial and terminal windows: each boundary records the open window over
-- what it observed and never claims the full 8 s after the edge.
group("settlement and Endless", function()
	ensure(true)
	local stream = light()
	play(25, stream)
	-- Run ends (AZSEND) during a window, then Endless continues in the same run.
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 9 })
	local at = runClock
	play(4, stream)
	AZS_END = { result = "victory", t = runClock, endl = 0, lvl = 30, txp = 1 }
	fire("AZSEND")
	local endAt = runClock
	window = lastWindow()
	local events = current().events
	eq("end: the window precedes the result", events[table.getn(events)].type, "native_end")
	eq("end: the window is cut by the settlement", window.data.reasons and window.data.reasons[1], "cut:end")
	eq("end: partial", window.data.status, "partial")
	check("end: the half after ends where observation ended", math.abs(window.data.after.to - (at + 4)) < 0.06, window.data.after.to)
	AZS_RUN.endless = 1
	play(5, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 10 })
	play(9, stream)
	window = lastWindow()
	check("Endless: the half before never reaches into Campaign", window.data.before.from >= endAt - 0.001, window.data.before.from)
	check("Endless: a later observation start is a reason", contains(window.data.reasons, "start"))
	AZS_RUN.endless = nil
end)

group("stop", function()
	ensure(true)
	local stream = light()
	play(25, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 11 })
	at = runClock
	play(3, stream)
	local stopped = current()
	SurvivorUI_RebornRecordStop()
	local stopWindow
	for i = table.getn(stopped.events), 1, -1 do
		if stopped.events[i].type == "combat_window" then stopWindow = stopped.events[i]; break end
	end
	eq("stop: the open window is recorded", stopWindow and stopWindow.data.reasons and stopWindow.data.reasons[1], "cut:stop")
	check("stop: its half after ends at the stop", stopWindow and math.abs(stopWindow.data.after.to - (at + 3)) < 0.06,
		stopWindow and stopWindow.data.after.to)
	eq("stop: partial", stopWindow and stopWindow.data.status, "partial")
	eq("stop: the stop is last", stopped.events[table.getn(stopped.events)].type, "session_stop")
end)

-- One buffs line with an ordinary and a research edge is a research trigger;
-- edges flushed at a settlement never open a window the settlement cuts.
group("boundary edges", function()
	ensure(true)
	AZS_BUFFS = {}
	fire("AZSBUFFS")
	play(25, light())
	AZS_BUFFS = { { spell = 642, left = 5, stacks = 1 }, { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	play(10, light())
	eq("boundary: a mixed line is labelled by its research edge", lastWindow().data.trigger, "start:47241")
	play(20, light())
	AZS_SPELLS_AT = clock
	AZS_SPELLS = { { key = "demonic_empowerment", spell = 47193, rank = 1, cd = 0, cdmax = 22 } }
	fire("AZSSPELLS")
	play(1, light())
	AZS_SPELLS_AT = clock
	AZS_SPELLS = { { key = "demonic_empowerment", spell = 47193, rank = 1, cd = 21.5, cdmax = 22 } }
	fire("AZSSPELLS")
	play(10, light())
	local context = lastWindow().data.context
	check("boundary: a long Demonic Empowerment cooldown dates its cast in the window context",
		context and context.deAgo and math.abs(context.deAgo - 0.5) < 0.06, context and context.deAgo)
	play(20, light())
	local windows = count("combat_window")
	AZS_BUFFS = {}
	fire("AZSBUFFS")
	AZS_END = { result = "victory", t = runClock, endl = 0, lvl = 30, txp = 1 }
	fire("AZSEND")
	eq("boundary: no window is opened and cut by the settlement", count("combat_window"), windows)
	check("boundary: the flushed edge is still recorded", lastEvent("effect_edge") and lastEvent("effect_edge").data.edges[1].edge == "end")
end)

-- A run id change during a window, through RebornCompat's run_transition
-- and seen first by the drain.
group("run change", function()
	ensure(true)
	local stream = light()
	play(25, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 12 })
	play(3, stream)
	local oldRun = runId
	runId = "azs:r0000000a"
	runClock = 0
	SurvivorUI_RebornRecord("run_transition", { to = runId, first = false })
	window = lastWindow()
	eq("run change: the window is cut", window.data.reasons and window.data.reasons[1], "cut:run")
	eq("run change: it names its own run", window.data.run, oldRun)
	eq("run change: the transition follows it", lastEvent().type, "run_transition")
	play(3, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 13 })
	play(9, stream)
	window = lastWindow()
	eq("run change: the new run's first window opens without the old spacing", window.data.run, runId)
	check("run change: it holds no hit of the old run", window.data.before.from >= 0 and window.data.before.from < 3.1)
	check("run change: its later start is a reason", contains(window.data.reasons, "start"))
	play(25, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 14 })
	play(2, stream)
	runId = "azs:r0000000b"
	play(1, stream)
	window = lastWindow()
	eq("run change: the drain also cuts the window", window.data.reasons and window.data.reasons[1], "cut:run")
	runId = "azs:r00000001"
end)

group("segmentation", function()
	ensure(true)
	local stream = light()
	play(25, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 15 })
	play(3, stream)
	local segment = current()
	guard = 0
	while current() == segment and guard < 4000 do
		guard = guard + 1
		SurvivorUI_RebornRecord("stress_sample", { order = guard })
	end
	local nextSegment = current()
	local segmentWindow
	for _, event in ipairs(nextSegment.events) do
		if event.type == "combat_window" then segmentWindow = event end
	end
	eq("segment: the window is recorded in the new part", segmentWindow and segmentWindow.data.reasons
		and segmentWindow.data.reasons[1], "cut:segment")
	eq("segment: right after the event that opened it", nextSegment.events[2] and nextSegment.events[2].type, "combat_window")
end)

group("research off", function()
	ensure(true)
	local stream = light()
	play(25, stream)
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 16 })
	play(3, stream)
	SurvivorUI_RebornRecordCombat(false)
	local events2 = current().events
	eq("research off: the note is last", events2[table.getn(events2)].type, "capture_note")
	window = lastWindow()
	eq("research off: the window is cut", window.data.reasons and window.data.reasons[1], "cut:research_off")
	SurvivorUI_RebornRecordCombat(true)
end)

-- Raw short-cooldown samples (research mode), the observed aura log, the
-- hero's damage over time on bosses, the census and cooldown floor evidence.
group("cooldown samples", function()
	ensure(true)
	local unpack = unpack or table.unpack
	local aura = { "Metamorphosis", nil, "icon", 1, nil, 12, nil, "player", nil, nil, 47241 }
	function UnitAura(unit, index)
		if unit == "player" and index == 1 then
			aura[7] = clock + 11.5
			return unpack(aura)
		end
	end
	function UnitExists() return false end
	runClock = 600
	AZS_RUN = { ph = "playing", lvl = 9, t = 600 }
	AZS_SPELLS_AT = clock
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 0, cdmax = 24.9 },
		{ key = "corruption", spell = 172, rank = 1, cd = 0, cdmax = 2 },
		{ key = "drain_life", spell = 689, rank = 1, cd = 0, cdmax = 3.2 },
		{ key = "fear", spell = 5782, rank = 1, cd = 0, cdmax = 3.0 } }
	fire("AZSSPELLS")
	runClock = 640
	AZS_SPELLS[1].cd = 24.9
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	eq("auras: a Metamorphosis cooldown edge snapshots the client aura", edge and edge.data.edges[1].auras
		and edge.data.edges[1].auras[1].spell, 47241)
	eq("auras: the aura's time left", edge and edge.data.edges[1].auras and edge.data.edges[1].auras[1].left, 11.5)

	-- Drain Life casts: once a second the line shows the channel's cooldown.
	local function line(dt, held)
		clock = clock + dt
		if not held then runClock = runClock + dt end
		AZS_SPELLS_AT = clock
		fire("AZSSPELLS")
	end
	line(1)
	AZS_SPELLS[3].cd, AZS_SPELLS[4].cd = 3.0, 2.8
	local lineAt = clock + 1 - 1000
	line(1)
	AZS_SPELLS[3].cd, AZS_SPELLS[4].cd = 2.0, 1.8
	line(1)
	AZS_SPELLS[3].cd, AZS_SPELLS[4].cd = 1.0, 0.8
	line(1)
	AZS_SPELLS[3].cd, AZS_SPELLS[4].cd = 0, 0
	line(1)
	line(1)
	-- A cast just before a choice hold, then the hold: the run clock stops
	-- while the cd first stays frozen, then counts down.
	AZS_RUN.ph = "choosing"
	AZS_SPELLS[3].cd = 2.5
	line(0.4)
	for _ = 1, 4 do line(1, true) end
	AZS_SPELLS[3].cd = 1.5
	line(1, true)
	AZS_SPELLS[3].cd = 0.5
	line(1, true)
	AZS_RUN.ph = "playing"
	AZS_SPELLS[3].cd = 3.1
	line(0.3)
	-- An echo recasts within half a second.
	AZS_SPELLS[3].cd = 3.2
	line(0.3)
	SurvivorUI_RebornRecordStop()
	local samples
	for _, segment in pairs(SurvivorUIRebornDiagnostics.sessions) do
		for _, event in ipairs(segment.events) do
			if event.type == "spell_cd" then samples = event end
		end
	end
	local rows = samples and samples.data.rows or {}
	local kinds = {}
	for _, row in ipairs(rows) do
		local f = split(row, ",")
		table.insert(kinds, f[1] .. ":" .. f[2])
	end
	eq("samples: the format names the fields", samples and samples.data.format, "key,edge,cd,cdmax,at,prev,t,runTime,phase,cast")
	eq("samples: every spell's casts and readies, none in the hold", table.concat(kinds, " "),
		"drain_life:cast fear:cast drain_life:ready fear:ready drain_life:cast drain_life:cast")
	local cast = rows[1] and split(rows[1], ",")
	check("samples: the cast estimate is on the client clock, from the line's stamp",
		cast and math.abs(tonumber(cast[10]) - (tonumber(cast[5]) - 0.2)) < 0.011, cast and cast[10])
	eq("samples: raw cd and cdmax", cast and (cast[3] .. "/" .. cast[4]), "3/3.2")
	eq("samples: the phase", cast and cast[9], "playing")
	local ready = rows[3] and split(rows[3], ",")
	check("samples: the previous line's stamp bounds a ready", ready and math.abs(tonumber(ready[5]) - tonumber(ready[6]) - 1) < 0.011)
	local held = rows[5] and split(rows[5], ",")
	eq("samples: a cast before the hold keeps its phase", held and held[9], "choosing")
	eq("samples: rate limited within half a second", samples and samples.data.dropped and samples.data.dropped.spacing, 1)
	UnitAura, UnitExists = nil, nil
end)

-- Observed aura and cast events from the combat log while research records.
group("aura log", function()
	ensure(true)
	local rows
	local frame
	for _, f in ipairs(tickers) do
		if f.events.COMBAT_LOG_EVENT_UNFILTERED and f.OnEvent and not f.census then frame = frame or f end
	end
	check("aura log: listens while research records", frame ~= nil)
	runClock = 700
	play(12, light())
	frame.OnEvent(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_CAST_SUCCESS", "Player-0001", "Hero", 0x511,
		"", "", 0, 47193, "Demonic Empowerment")
	frame.OnEvent(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_AURA_APPLIED", "Player-0001", "Hero", 0x511,
		DEMON_A, "Felguard", 0x1111, 47193, "Demonic Empowerment")
	frame.OnEvent(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Player-0001", "Hero", 0x511,
		DEMON_A, "Felguard", 0x1111, 47193, "Demonic Empowerment")
	frame.OnEvent(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_AURA_APPLIED", "Player-0001", "Hero", 0x511,
		MOBS[1], "Mob", 0xa48, 172, "Corruption")
	play(11, light())
	frame.OnEvent(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_AURA_REMOVED", "Player-0001", "Hero", 0x511,
		DEMON_A, "Felguard", 0x1111, 47193, "Demonic Empowerment")
	window = lastWindow()
	eq("aura log: an observed Demonic Empowerment opens a research window", window and window.data.trigger, "aura:47193:cast")
	SurvivorUI_RebornRecordStop()
	local auraLog
	for _, segment in pairs(SurvivorUIRebornDiagnostics.sessions) do
		for _, event in ipairs(segment.events) do
			if event.type == "aura_log" then auraLog = event end
		end
	end
	rows = auraLog and auraLog.data.rows or {}
	eq("aura log: only the tracked spells' aura and cast events", table.getn(rows), 3)
	local applied = rows[2] and split(rows[2], ",")
	eq("aura log: the event", applied and applied[1], "applied")
	eq("aura log: the hero is source 0", applied and applied[3], "0")
	eq("aura log: the demon is a run-local number with the mine flag", applied and applied[4], "1m")
	eq("aura log: removal keeps the same number", rows[3] and split(rows[3], ",")[4], "1m")
	local text = table.concat(serialize(auraLog and auraLog.data or {}, {}), " ")
	check("aura log: no GUIDs or names", not string.find(text, "Creature", 1, true) and not string.find(text, "Felguard", 1, true))
	check("aura log: stops listening with the recording", not frame.events.COMBAT_LOG_EVENT_UNFILTERED)
end)

-- The hero's damage over time on bosses: ends on the run clock and copies.
group("boss debuffs", function()
	ensure(true)
	AZS_SPELLS = { { key = "corruption", spell = 172, rank = 1, cd = 0, cdmax = 2 } }
	AZS_DEBUFFS = { { id = 900001, spell = 172, stacks = 1, secs = 9, name = "Corruption", duration = 12, ends = 712 },
		{ id = 900001, spell = 5, stacks = 1, secs = 10, name = "Not the hero's", duration = 12, ends = 712 } }
	runClock = 702
	SurvivorUI_RebornRecordCombat(false)
	edges = count("effect_edge")
	fire("AZSDEBUFFS")
	eq("debuffs: nothing without combat text opted in", count("effect_edge"), edges)
	SurvivorUI_RebornRecordCombat(true)
	fire("AZSDEBUFFS")
	edge = lastEvent("effect_edge")
	eq("debuffs: the first observation is present", edge and edge.data.edges[1].edge, "present")
	eq("debuffs: keyed by a run-local unit and the spell", edge and edge.data.edges[1].key, "1:172")
	eq("debuffs: only the hero's spells", edge and table.getn(edge.data.edges), 1)
	eq("debuffs: source", edge and edge.data.source, "AZS_DEBUFFS")
	eq("debuffs: remaining time from the run-clock end", edge and edge.data.edges[1].left, 10)
	runClock = 705
	AZS_DEBUFFS[1].secs, AZS_DEBUFFS[1].ends = 12, 717
	fire("AZSDEBUFFS")
	edge = lastEvent("effect_edge")
	eq("debuffs: a reapplication is a refresh", edge and edge.data.edges[1].edge, "refresh")
	eq("debuffs: no unit name or id leaks", edge and (edge.data.edges[1].name or edge.data.edges[1].id), nil)
	table.insert(AZS_DEBUFFS, { id = 900001, spell = 172, stacks = 1, secs = 6, name = "Corruption", duration = 12, ends = 711 })
	fire("AZSDEBUFFS")
	edge = lastEvent("effect_edge")
	eq("debuffs: a second copy on the same unit", edge and edge.data.edges[1].edge, "copies")
	eq("debuffs: the copy count", edge and edge.data.edges[1].copies, 2)
end)

group("frame pacing", function()
	ensure(true)
	SurvivorUI_RebornRecordStop()
	runId = "azs:r0000000d"
	SurvivorUI_RebornRecordStart()
	gcinfo = function() return 20480.6 end
	tick(0.02)
	for _ = 1, 100 do tick(0.02) end
	tick(0.4)
	tick(2.5)
	for _ = 1, 5 do SurvivorUI_RebornZeroHit("Imp's Firebolt hits Kobold for 0 Fire damage.") end
	for _ = 1, 3000 do tick(0.02) end
	local pace = lastEvent("frame_pacing")
	check("pacing: a sample once a minute", pace ~= nil)
	eq("pacing: the longest frame", pace and pace.data.worstMs, 2500)
	eq("pacing: frames of a quarter second or more", pace and pace.data.hitches, 2)
	eq("pacing: frames of a second or more", pace and pace.data.stalls, 1)
	eq("pacing: Lua memory in whole KB", pace and pace.data.memoryKb, 20480)
	eq("pacing: lines without an amount are counted per minute", pace and pace.data.zeroHits, 5)
	eq("pacing: the first three such lines are kept", count("zero_hit"), 3)
	eq("pacing: a kept line is whole", lastEvent("zero_hit").data.line, "Imp's Firebolt hits Kobold for 0 Fire damage.")
	local samples = count("frame_pacing")
	for _ = 1, 100 do tick(0.02) end
	eq("pacing: the next sample waits for its minute", count("frame_pacing"), samples)
	gcinfo = nil
	SurvivorUI_Perf = { on = true, Report = function() SurvivorUIDB.perf = { fps = 41, worst = 2512, spikes = { { at = 12, ms = 2512 } } } end }
	SurvivorUI_RebornRecordStop()
	local report = lastEvent("perf_report")
	eq("perf: a running monitor's report rides with the session", report and report.data.worst, 2512)
	SurvivorUI_Perf = nil
end)

group("rift steps", function()
	ensure(true)
	SurvivorUI_RebornNextBoss = function() return { mode = "rift", state = "known", number = 3 } end
	AZS_RIFT = { st = "seek", got = 3, need = 4 }
	tick(2.5)
	local before = count("boss_transition")
	for _, step in ipairs({ { "seek", 4 }, { "sealed", 4 }, { "sealed", 4 }, { "open", 4 } }) do
		AZS_RIFT = { st = step[1], got = step[2], need = 4 }
		tick(2.5)
	end
	eq("rift: each change of its state or crystals is a boss transition, the same state not again",
		count("boss_transition") - before, 3)
	eq("rift: the record carries the rift", lastEvent("boss_transition").data.rift.st, "open")
	SurvivorUI_RebornNextBoss, AZS_RIFT = nil, nil
end)

group("effect keys", function()
	ensure(true)
	function AZS_Fields(msg)
		local fields = {}
		for key, value in string.gmatch(msg, "([%w_]+)=([^;]*)") do fields[key] = tonumber(value) or value end
		return fields
	end
	local before = count("effect_key")
	fire("AZSSET", "has=1;ready=1;on=0;cd=0;cdmax=30;left=0;auto=0")
	fire("AZSSET", "has=1;ready=1;on=0;cd=0;cdmax=30;left=0;auto=0")
	fire("AZSSET", "has=1;ready=0;on=1;cd=30;cdmax=30;left=8;auto=0")
	fire("AZSSET", "has=1;ready=0;on=1;cd=29;cdmax=30;left=7;auto=0")
	fire("AZSTRINKET", "has=1;ready=1;on=0;cd=0;cdmax=60;left=0;auto=0")
	eq("effect keys: each change of a key's state once, not each line of its cooldown", count("effect_key") - before, 3)
	local last = lastEvent("effect_key").data
	eq("effect keys: the record names the key", last.key, "AZSTRINKET")
	eq("effect keys: and carries its line", last.fields.cdmax, 60)
	AZS_Fields = nil
end)

group("census", function()
	ensure(true)
	local frames = table.getn(tickers)
	SurvivorUI_RebornRecordStop()
	runId = "azs:r0000000c"
	SurvivorUI_RebornRecordStart()
	fire("AZSRUN")
	local census = tickers[table.getn(tickers)]
	eq("census: armed once combat text is on while playing", table.getn(tickers), frames + 1)
	eq("census: listens to the combat log", census.events.COMBAT_LOG_EVENT_UNFILTERED, true)
	census.census = true
	for _ = 1, 3 do census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Player-0001", "Hero", 0x511) end
	census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Player-0001", "Hero", 0x511,
		"Creature-0-2", "Kobold", 0xa48, 686, "Shadow Bolt", 32, 1234, 0, 32, nil, nil, nil, true)
	census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_AURA_APPLIED", "Player-0001", "Hero", 0x511)
	census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Creature-0-1", "Enemy", 0xa48)
	clock = clock + 61
	fire("AZSRUN")
	local result = lastEvent("combat_log_census")
	eq("census: closes after a minute", result and result.data.counts.SPELL_DAMAGE, 4)
	eq("census: aura subevents are counted", result and result.data.counts.SPELL_AURA_APPLIED, 1)
	eq("census: other sources are ignored", result and result.data.total, 5)
	local shapes = result and result.data.shapes or {}
	eq("census: the hero's damage events record their argument shape", table.getn(shapes), 4)
	eq("census: a shape keeps types and numbers, never GUIDs or names",
		shapes[4], "SPELL_DAMAGE n=18 9:686 10:string 11:32 12:1234 13:0 14:32 15:nil 16:nil 17:nil 18:true")
	check("census: a shape without the amount says so", shapes[1] == "SPELL_DAMAGE n=5")
	eq("census: stops listening", census.events.COMBAT_LOG_EVENT_UNFILTERED, nil)
	fire("AZSRUN")
	eq("census: once per run", count("combat_log_census"), 1)
end)

-- Cooldown floor evidence on every effective cooldown change.
group("cooldown floor", function()
	ensure(true)
	AZS_RUNSTATS = { cdr = 48 }
	AZS_CAPS = { cdr = 80, haste = 60 }
	AZS_BUFFS = { { spell = 47241, left = 8, stacks = 1 } }
	AZS_PLAYER_BUFFS = {}
	AZS_SPELLTIPS = { metamorphosis = "持续12秒。每16.4秒施放一次。" }
	AZS_CARDS = { kind = "spell", cards = { { key = "metamorphosis", spell = 47241, rank = 3, new = 0, lines = "c10:19:27" } } }
	fire("AZSCARDS")
	local rowsBefore = { { key = "metamorphosis", spell = 47241, cdmax = 18.9, text = "x" }, { key = "fear", spell = 5782, cdmax = 3 } }
	SurvivorUI_RebornRecord("abilities_update", { normalized = rowsBefore })
	eq("floor: the first observation is no change", lastEvent("abilities_update").data.cooldowns, nil)
	SurvivorUI_RebornRecord("abilities_update", { normalized = { { key = "metamorphosis", spell = 47241, cdmax = 16.4 },
		{ key = "fear", spell = 5782, cdmax = 3 } } })
	local floor = lastEvent("abilities_update").data.cooldowns
	eq("floor: one changed cooldown", floor and table.getn(floor.changes), 1)
	eq("floor: native cdmax, the learned interval and the skill line from the offer", floor and floor.changes[1],
		"metamorphosis,18.9,16.4,16.4,19:offer")
	eq("floor: sheet cooldown reduction", floor and floor.cdr, 48)
	eq("floor: caps", floor and (floor.capCdr .. "/" .. floor.capHaste), "80/60")
	eq("floor: buffs at the change", floor and floor.buffs, "47241")
	eq("floor: run clock", floor and floor.runTime ~= nil, true)
	SurvivorUI_RebornRecordCombat(false)
	runId = "azs:r00000001"
end)

-- A representative research window for the payload and retention groups.
local SAMPLE_WINDOW = { trigger = "pick", triggerSeq = 812, run = "azs:r00000001", runTime = 640.25, window = 8,
	status = "complete", sources = 3, targets = 10, before = { from = 632.25, to = 640.25, hits = 1600, series = {} },
	after = { from = 640.25, to = 648.25, hits = 1600, series = {} } }
for i = 1, 12 do
	table.insert(SAMPLE_WINDOW.before.series, "0," .. (100 + i) .. ",0,120,1080000,30,420000,9000,9002,14000,16000,10,12,10,9000 9001 9002")
	table.insert(SAMPLE_WINDOW.after.series, "0," .. (100 + i) .. ",0,120,1080000,30,420000,9000,9002,14000,16000,10,12,10,9000 9001 9002")
end

group("payload", function()
	sizes = {
		native_stats = bytesOf("native_stats", { stats = { dmg = 264, buff = 35, crit = 63, critd = 172, cdr = 54, echo = 20,
			double = 0, dot = 10, area = 44, tgt = 2, luck = 115, xp = 30 }, previous = { cdr = 48 }, runTime = 812.3, phase = "playing", level = 31 }),
		card_caps = bytesOf("card_caps", { caps = { cdr = 80, crit = 100, red = 60, echo = 100, haste = 60 }, previous = { red = 60 },
			trigger = "AZSCAPS", runTime = 812.3, phase = "playing" }),
		level_up = bytesOf("level_up", level.data),
		effect_edge = bytesOf("effect_edge", { source = "AZS_BUFFS", runTime = 812.3, phase = "playing",
			edges = { { edge = "start", spell = 47241, stacks = 1, left = 12 } } }),
		summon_state = bytesOf("summon_state", summons.data),
		combat_window = bytesOf("combat_window", window and window.data or SAMPLE_WINDOW),
	}
	check("payload: native_stats stays under 700 bytes", sizes.native_stats < 700, sizes.native_stats)
	check("payload: card_caps stays under 500 bytes", sizes.card_caps < 500, sizes.card_caps)
	check("payload: level_up stays under 500 bytes", sizes.level_up < 500, sizes.level_up)
	check("payload: effect_edge stays under 400 bytes", sizes.effect_edge < 400, sizes.effect_edge)
	check("payload: summon_state stays under 700 bytes", sizes.summon_state < 700, sizes.summon_state)
	check("payload: combat_window stays under 8000 bytes", sizes.combat_window < 8000, sizes.combat_window)
	if os.getenv("DIAG_PRINT_SIZES") then
		for kind, size in pairs(sizes) do print(kind, size) end
	end
	SurvivorUI_RebornRecordStop()
end)

-- Retention: a long run past the segment cap, a terminal event on a full
-- segment, Campaign followed by Endless, bulk observations giving way first
-- and optional research never using the terminal reserve.
group("retention", function()
	SurvivorUI_RebornRecordClear()
	local segs
	local function mix(order)
		local kind = order % 5
		if kind == 0 then
			SurvivorUI_RebornRecord("effect_edge", { source = "AZS_BUFFS", runTime = order, phase = "playing",
				edges = { { edge = order % 2 == 0 and "start" or "end", spell = 47241, stacks = 1, left = 12 } } })
		elseif kind == 1 then
			SurvivorUI_RebornRecord("guardian_lairs", { rows = { { index = 1, state = "empty", left = order } } })
		elseif kind == 2 then
			SurvivorUI_RebornRecord("combat_window", SAMPLE_WINDOW)
		elseif kind == 3 then
			SurvivorUI_RebornRecord("level_up", level.data)
		else
			SurvivorUI_RebornRecord("summon_state", summons.data)
		end
	end
	local function fill(segmentsWanted)
		guard = 0
		while (current().segment or 1) < segmentsWanted and guard < 60000 do
			guard = guard + 1
			mix(guard)
		end
	end
	SurvivorUI_RebornRecordStart()
	segs = SurvivorUIRebornDiagnostics
	fill(2)
	local firstPart = segs.sessions[segs.order[1]]
	check("bulk: earlier parts still fill to the ordinary share",
		table.getn(firstPart.events) >= 2699 or firstPart.bytes >= 2097152 * 0.89, table.getn(firstPart.events))
	second = current()
	while table.getn(second.events) < 3000 and second.bytes < 2097152 * 0.999 and current() == second do
		SurvivorUI_RebornRecord("mark", { text = "terminal reserve" })
	end
	AZS_END = { result = "victory", t = 1200, endl = 0, lvl = 40, txp = 1 }
	fire("AZSEND")
	third = current()
	check("stress: a terminal event on a full segment opens the next part", third ~= second and third.events[1].type == "native_end")
	eq("stress: the next part continues the offsets", third.seqBase, second.seqBase + second.seq)
	runId = "azs:r00000001"
	AZS_RUN = { ph = "playing", lvl = 40, xp = 0, xpn = 900, t = 1201, endless = 1 }
	fire("AZSRUN")
	AZS_RUN = { ph = "playing", lvl = 41, xp = 5, xpn = 950, t = 1230, endless = 1 }
	fire("AZSRUN")
	eq("stress: Endless level-ups continue in the same capture", lastEvent("level_up").data.endless, 1)
	eq("stress: Endless shares the capture identity", current().captureId, segs.sessions[segs.order[1]].captureId)
	fill(10)
	final = current()
	eq("stress: ten parts", final.segment, 10)
	guard = 0
	while not final.dropped.guardian_lairs and guard < 10000 do guard = guard + 1; mix(1) end
	check("bulk: lair observations drop first in the last part", final.dropped.guardian_lairs ~= nil)
	eq("bulk: research windows are still kept", final.dropped.combat_window, nil)
	SurvivorUI_RebornRecord("combat_window", SAMPLE_WINDOW)
	eq("bulk: a research window after the bulk limit is recorded", lastEvent().type, "combat_window")
	guard = 0
	while not final.dropped.combat_window and guard < 10000 do guard = guard + 1; mix(2) end
	check("stress: ordinary new events drop next in the last part", final.dropped.combat_window ~= nil)
	SurvivorUI_RebornRecord("boss_transition", { nextBoss = { mode = "endless", state = "arrived", number = 3 } })
	eq("stress: a critical event survives ordinary drops", lastEvent().type, "boss_transition")
	SurvivorUI_RebornRecord("native_stats", { stats = { cdr = 50 }, runTime = 2000 })
	eq("stress: a sheet change is priority evidence", lastEvent().type, "native_stats")
	-- An open research window at the stop must not use the terminal reserve.
	SurvivorUIDB.rebornRecordCombat = true
	SurvivorUI_RebornRecordCombat(false)
	SurvivorUI_RebornRecordCombat(true)
	AZS_GetCombatTextEvents = feedEvents
	runClock = 3000
	play(10, light())
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 20 })
	local droppedWindows = final.dropped.combat_window
	fire("AZSEND")
	eq("stress: the terminal result survives", lastEvent().type, "native_end")
	check("stress: the cut window was dropped, not written into the reserve", final.dropped.combat_window > droppedWindows)
	SurvivorUI_RebornRecordStop()
	eq("stress: the stop survives in the reserve", lastEvent().type, "session_stop")
	eq("stress: no eleventh part", table.getn(segs.order), 10)
	maxBytes, maxEvents = 0, 0
	for _, segment in pairs(segs.sessions) do
		if segment.bytes > maxBytes then maxBytes = segment.bytes end
		if table.getn(segment.events) > maxEvents then maxEvents = table.getn(segment.events) end
	end
	check("stress: every part stays within 2 MiB", maxBytes <= 2097152, maxBytes)
	check("stress: every part stays within 3,000 events", maxEvents <= 3000, maxEvents)
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
