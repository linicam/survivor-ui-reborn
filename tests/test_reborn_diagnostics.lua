-- Regressions for the combat and growth calibration observations in
-- SurvivorUI/RebornDiagnostics.lua: character sheet and caps changes,
-- level-ups, buff and cooldown edges, summons, opt-in combat text windows,
-- payload bounds and segment retention with the new events.
--
-- Run: lua tests/test_reborn_diagnostics.lua (Lua 5.1 or 5.4). Native lines
-- are mocked from the 0.8.3 parsers' field lists (Units.lua, Run.lua,
-- Spells.lua, AzerothSurvivorsAPI/Api.lua and CombatText.lua).

if not table.getn then table.getn = function(t) return #t end end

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
local function fire(prefix)
	if handlers[prefix] then handlers[prefix]() end
end
local runClock = 0
AZS_RUN = { ph = "playing", lvl = 1, xp = 0, xpn = 20, t = 0 }
function AZS_GetRunTime() return runClock end

local scriptDir = arg and arg[0] or "tests/test_reborn_diagnostics.lua"
local repoRoot = string.gsub(scriptDir, "tests/test_reborn_diagnostics%.lua$", "")
if repoRoot == "" then repoRoot = "." end
assert(loadfile(repoRoot .. "/SurvivorUI/RebornDiagnostics.lua"))()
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
-- Each group reports an error as a failure so every field and trigger is
-- checked independently, including against a recorder without them.
local function group(name, body)
	local ok, err = pcall(body)
	check("group " .. name .. " completes", ok, err)
end
local stats, caps, level, edge, edges, summons, window, sizes, enabled, available, pickSeq
local serialized, text, second, third, final, guard, maxBytes, maxEvents, pets, ring, seq, calls

SurvivorUI_RebornRecordStart()
eq("start: combat text is off by default", current().events[1].data.combatText, false)

-- Character sheet: whole-percent AZSSTATS fields, recorded on change only.
group("sheet", function()
	AZS_RUNSTATS = { dmg = 64, buff = 0, crit = 23, critd = 72, cdr = 24, echo = 0, double = 0, area = 24, tgt = 0,
		luck = 15, xp = 0, gold = 44, hpm = 429, red = 16 }
	fire("AZSSTATS")
	stats = lastEvent("native_stats")
	eq("stats: cooldown reduction", stats and stats.data.stats.cdr, 24)
	eq("stats: extra-cast chance", stats and stats.data.stats.echo, 0)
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
end)

-- Buff edges keyed by spell ID on the run clock.
group("buffs", function()
	runClock = 100
	AZS_BUFFS = { { spell = 642, left = 5, stacks = 1 } }
	fire("AZSBUFFS")
	edge = lastEvent("effect_edge")
	eq("buffs: the first packet in a run reports what is present", edge and edge.data.edges[1].edge, "present")
	eq("buffs: source", edge and edge.data.source, "AZS_BUFFS")
	AZS_BUFFS = {}
	runClock = 101
	fire("AZSBUFFS")
	edge = lastEvent("effect_edge")
	eq("buffs: removal", edge.data.edges[1].edge, "end")
	eq("buffs: removal keeps the expected remainder", edge.data.edges[1].expected, 4)
	runClock = 322.5
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	edge = lastEvent("effect_edge")
	eq("buffs: Metamorphosis activation", edge.data.edges[1].edge, "start")
	eq("buffs: activation spell ID", edge.data.edges[1].spell, 47241)
	eq("buffs: activation remaining seconds", edge.data.edges[1].left, 12)
	eq("buffs: activation run clock", edge.data.runTime, 322.5)
	edges = count("effect_edge")
	runClock = 323.5
	AZS_BUFFS = { { spell = 47241, left = 11, stacks = 1 } }
	fire("AZSBUFFS")
	eq("buffs: a countdown packet is not an edge", count("effect_edge"), edges)
	AZS_RUN.ph = "paused"
	clock = clock + 30
	fire("AZSBUFFS")
	AZS_RUN.ph = "playing"
	eq("buffs: a pause is not a refresh", count("effect_edge"), edges)
	runClock = 328.5
	AZS_BUFFS = { { spell = 47241, left = 12, stacks = 1 } }
	fire("AZSBUFFS")
	edge = lastEvent("effect_edge")
	eq("buffs: a recast while active is a refresh", edge.data.edges[1].edge, "refresh")
	AZS_BUFFS = { { spell = 47241, left = 11, stacks = 3 } }
	runClock = 329.5
	fire("AZSBUFFS")
	edge = lastEvent("effect_edge")
	eq("buffs: a stack change", edge.data.edges[1].edge, "stacks")
	eq("buffs: a stack change keeps the prior stacks", edge.data.edges[1].priorStacks, 1)
	AZS_PLAYER_BUFFS = { { key = "fel_rush", stacks = 1, ends = 340, duration = 10, icon = "x", name = "Localized" } }
	fire("AZSPLAYERBUFFS")
	AZS_PLAYER_BUFFS = {}
	fire("AZSPLAYERBUFFS")
	AZS_PLAYER_BUFFS = { { key = "fel_rush", stacks = 1, ends = 345, duration = 10, icon = "x", name = "Localized" } }
	fire("AZSPLAYERBUFFS")
	edge = lastEvent("effect_edge")
	eq("player buffs: keyed by key", edge.data.edges[1].key, "fel_rush")
	eq("player buffs: start", edge.data.edges[1].edge, "start")
	eq("player buffs: native full duration", edge.data.edges[1].duration, 10)
	eq("player buffs: no localized name", edge.data.edges[1].name, nil)
end)

-- Cooldown-start edges for long cooldowns.
group("cooldowns", function()
	runClock = 400
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 0, cdmax = 24.9 },
		{ key = "shadow_bolt", spell = 686, rank = 1, cd = 0, cdmax = 1.1 } }
	edges = count("effect_edge")
	fire("AZSSPELLS")
	eq("cooldowns: the first observation seeds without an edge", count("effect_edge"), edges)
	runClock = 401
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 24.4, cdmax = 24.9 },
		{ key = "shadow_bolt", spell = 686, rank = 1, cd = 1.0, cdmax = 1.1 } }
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	eq("cooldowns: a start is recorded", edge and edge.data.edges[1].edge, "cooldown")
	eq("cooldowns: one edge for the long cooldown only", edge and table.getn(edge.data.edges), 1)
	eq("cooldowns: effective cooldown", edge and edge.data.edges[1].cdmax, 24.9)
	eq("cooldowns: estimated cast on the run clock", edge and edge.data.edges[1].cast, 400.5)
	eq("cooldowns: source", edge and edge.data.source, "AZS_SPELLS")
	edges = count("effect_edge")
	for step = 1, 10 do
		runClock = 401 + step
		AZS_SPELLS[1].cd = 24.4 - step
		fire("AZSSPELLS")
	end
	eq("cooldowns: a ticking cooldown adds nothing", count("effect_edge"), edges)
	runClock = 426
	AZS_SPELLS[1].cd = 24.9
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	eq("cooldowns: the interval between casts", edge.data.edges[1].sinceLast, 25.5)
	AZS_TIMERS = { { name = "demonic_pact", icon = "i", kind = "talent", ready = 420, wait = 12 },
		{ name = "quick_proc", icon = "i", kind = "talent", ready = 426, wait = 2 } }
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
	eq("timers: estimated start", edge.data.edges[1].cast, 429.5)
end)

-- Summons and totems through the native API functions.
group("summons", function()
	pets = { { key = "imp", kind = "demon", name = "Imp", icon = "i", count = 2, permanent = 1, temporary = 1, remaining = 4.26 } }
	function AZS_GetSummonGroups() return pets, 2 end
	function AZS_GetTotems() return { { key = "searing", spell = 3599, name = "Totem", icon = "t", count = 1, cap = 2, duration = 30, remaining = 12 } } end
	fire("AZSPETS")
	summons = lastEvent("summon_state")
	eq("summons: total", summons and summons.data.total, 2)
	eq("summons: group count", summons and summons.data.groups[1].count, 2)
	eq("summons: remaining", summons and summons.data.groups[1].remaining, 4.3)
	eq("summons: names are omitted", summons and summons.data.groups[1].name, nil)
	eq("summons: totem cap", summons and summons.data.totems[1].cap, 2)
	pets[1].remaining = 3
	fire("AZSPETS")
	fire("AZSTOTEMS")
	eq("summons: a remaining countdown adds nothing", count("summon_state"), 1)
	pets[1].count, pets[1].temporary = 3, 2
	fire("AZSPETS")
	eq("summons: a count change is recorded", count("summon_state"), 2)
end)

-- Combat text: off by default, then bounded windows around edges.
group("combat", function()
	ring, seq = {}, 0
	local function hit(spell, amount, crit, target, source, at)
		seq = seq + 1
		ring[seq] = { seq = seq, at = at or clock, runSeconds = runClock, kind = "damage", anchorId = target, targetName = "Mob",
			amount = amount, critical = crit, periodic = false, spellId = spell, abilityName = "Name",
			sourceGuid = source or "Player-0001", sourceName = "Hero" }
	end
	calls = 0
	function AZS_GetCombatTextEvents(cursor, limit)
		calls = calls + 1
		local after = cursor and tonumber(string.match(cursor, "^ct:(%d+)$"))
		local oldest = 1
		while ring[oldest] and clock - ring[oldest].at > 3 do oldest = oldest + 1 end
		local from, gap = (after or seq) + 1, false
		if after and from < oldest then gap, from = true, oldest end
		local events, last = {}, from - 1
		for n = from, seq do
			if table.getn(events) >= limit then break end
			local copy = {}
			for k, v in pairs(ring[n]) do copy[k] = v end
			table.insert(events, copy)
			last = n
		end
		return { apiVersion = 1, cursor = "ct:" .. last, events = events, hasMore = last < seq, gap = gap }
	end

	runClock = 500
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 1 })
	tick(2)
	eq("combat: no window while sampling is off", count("combat_window"), 0)
	eq("combat: the native feed is not read while off", calls, 0)
	enabled, available = SurvivorUI_RebornRecordCombat(true)
	eq("combat: opt-in persists", SurvivorUIDB.rebornRecordCombat, true)
	eq("combat: the native feed is detected", available, true)
	eq("combat: the toggle is noted in the capture", lastEvent("capture_note").data.combatText, true)
	eq("combat: status reports the preference", SurvivorUI_RebornRecordStatus().combatText, true)
	tick(2)
	for i = 1, 6 do
		runClock = 500 + i
		hit(686, 100 + i, i == 3, "Creature-0-1-" .. (i % 2))
		tick(1)
	end
	hit(6789, 400, false, "Creature-0-9", "Pet-0042")
	runClock = 507
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 2 })
	pickSeq = lastEvent("card_action").seq
	eq("combat: the window waits for its after half", count("combat_window"), 0)
	runClock = 510
	SurvivorUI_RebornRecord("rank_change", { key = "shadow_bolt", from = 1, to = 2 })
	for i = 1, 4 do
		runClock = 510 + i
		hit(686, 200, false, "Creature-0-7")
		tick(1)
	end
	runClock = 515.5
	tick(2)
	window = lastEvent("combat_window")
	eq("combat: one window", count("combat_window"), 1)
	eq("combat: trigger", window and window.data.trigger, "pick")
	eq("combat: trigger sequence", window and window.data.triggerSeq, pickSeq)
	eq("combat: a later edge inside the window is listed", window and window.data.triggers[1], "rank:shadow_bolt@3#" .. (pickSeq + 1))
	eq("combat: before hits", window and window.data.before.hits, 7)
	eq("combat: before keeps the hero skill aggregate", window and window.data.before.skills[2], "686,0,6,621,101,106,1,103,0,2")
	eq("combat: before keeps the pet skill separately", window and window.data.before.skills[1], "6789,1,1,400,400,400,0,0,0,1")
	eq("combat: after hits", window and window.data.after.hits, 4)
	eq("combat: after aggregate", window and window.data.after.skills[1], "686,0,4,800,200,200,0,0,0,1")
	eq("combat: the sample is bounded", window and table.getn(window.data.sample), 7)
	eq("combat: the sample is newest first with a local target index", window and window.data.sample[1], "-1,6789,1,400,0,0,1")
	eq("combat: counters are attached", window and window.data.counters.seen, 11)
	serialized = {}
	local function walk(value)
		if type(value) == "table" then for k, v in pairs(value) do walk(k); walk(v) end else table.insert(serialized, tostring(value)) end
	end
	walk(window.data)
	text = table.concat(serialized, " ")
	check("combat: no GUIDs are recorded", not string.find(text, "Creature", 1, true) and not string.find(text, "Pet-", 1, true))
	check("combat: no names are recorded", not string.find(text, "Mob", 1, true) and not string.find(text, "Hero", 1, true))
	runClock = 520
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 3 })
	runClock = 540
	tick(2)
	eq("combat: an edge within the spacing opens no window", count("combat_window"), 1)
	runClock = 530
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 4 })
	for i = 1, 600 do hit(686, 1, false, "Creature-0-1") end
	clock = clock + 5
	runClock = 541
	tick(2)
	window = lastEvent("combat_window")
	eq("combat: a second window after the spacing", count("combat_window"), 2)
	eq("combat: suppressed edges are counted", window.data.counters.suppressed, 1)
	eq("combat: a stale cursor is reported as a gap", window.data.counters.gaps, 1)
	runClock = 600
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 5 })
	runId = "azs:r00000009"
	tick(2)
	runId = "azs:r00000001"
	runClock = 630
	SurvivorUI_RebornRecord("card_action", { action = "pick", index = 6 })
	runClock = 640
	tick(2)
	eq("combat: a run change abandons the open window", count("combat_window"), 3)
	eq("combat: the abandoned window is counted", lastEvent("combat_window").data.counters.abandoned, 1)
	local windows = count("combat_window")
	runClock = runClock + 60
	AZS_TIMERS = { { name = "demonic_pact", icon = "i", kind = "talent", ready = runClock + 5, wait = 12 } }
	fire("AZSTIMERS")
	runClock = runClock + 10
	AZS_TIMERS[1].ready = runClock + 12
	fire("AZSTIMERS")
	runClock = runClock + 9
	tick(2)
	eq("combat: a talent clock opens a window", count("combat_window"), windows + 1)
	eq("combat: a talent clock window names its clock", lastEvent("combat_window").data.trigger, "cooldown:demonic_pact")
	SurvivorUI_RebornRecordCombat(false)
	eq("combat: opt-out persists", SurvivorUIDB.rebornRecordCombat, false)
end)

-- Payload bounds per event, from the recorder's own estimator.
-- The minimum observations the scheduling research lists as missing:
-- client auras at Metamorphosis edges, the hero's damage over time on bosses,
-- and one combat log census per run (docs/research/combat-scheduling.md).
group("research leads", function()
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
	AZS_SPELLS = { { key = "metamorphosis", spell = 47241, rank = 1, cd = 0, cdmax = 24.9 },
		{ key = "corruption", spell = 172, rank = 1, cd = 0, cdmax = 2 } }
	fire("AZSSPELLS")
	runClock = 640
	AZS_SPELLS[1].cd = 24.9
	fire("AZSSPELLS")
	edge = lastEvent("effect_edge")
	eq("auras: a Metamorphosis cooldown edge snapshots the client aura", edge and edge.data.edges[1].auras
		and edge.data.edges[1].auras[1].spell, 47241)
	eq("auras: the aura's time left", edge and edge.data.edges[1].auras and edge.data.edges[1].auras[1].left, 11.5)

	AZS_DEBUFFS = { { id = 900001, spell = 172, stacks = 1, secs = 10, name = "Corruption", duration = 12 },
		{ id = 900001, spell = 5, stacks = 1, secs = 10, name = "Not the hero's", duration = 12 } }
	edges = count("effect_edge")
	fire("AZSDEBUFFS")
	eq("debuffs: nothing without combat text opted in", count("effect_edge"), edges)
	SurvivorUI_RebornRecordCombat(true)
	fire("AZSDEBUFFS")
	edge = lastEvent("effect_edge")
	eq("debuffs: the first observation is present", edge and edge.data.edges[1].edge, "present")
	eq("debuffs: keyed by a session-local unit and the spell", edge and edge.data.edges[1].key, "1:172")
	eq("debuffs: only the hero's spells", edge and table.getn(edge.data.edges), 1)
	eq("debuffs: source", edge and edge.data.source, "AZS_DEBUFFS")
	runClock = 645
	AZS_DEBUFFS[1].secs = 12
	fire("AZSDEBUFFS")
	edge = lastEvent("effect_edge")
	eq("debuffs: a reapplication is a refresh", edge and edge.data.edges[1].edge, "refresh")
	eq("debuffs: no unit name or id leaks", edge and (edge.data.edges[1].name or edge.data.edges[1].id), nil)

	local frames = table.getn(tickers)
	fire("AZSRUN")
	local census = tickers[table.getn(tickers)]
	eq("census: armed once combat text is on while playing", table.getn(tickers), frames + 1)
	eq("census: listens to the combat log", census.events.COMBAT_LOG_EVENT_UNFILTERED, true)
	for _ = 1, 3 do census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Player-0001", "Hero", 0x511) end
	census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_AURA_APPLIED", "Player-0001", "Hero", 0x511)
	census.OnEvent(census, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "Creature-0-1", "Enemy", 0xa48)
	clock = clock + 61
	fire("AZSRUN")
	local result = lastEvent("combat_log_census")
	eq("census: closes after a minute", result and result.data.counts.SPELL_DAMAGE, 3)
	eq("census: aura subevents are counted", result and result.data.counts.SPELL_AURA_APPLIED, 1)
	eq("census: other sources are ignored", result and result.data.total, 4)
	eq("census: stops listening", census.events.COMBAT_LOG_EVENT_UNFILTERED, nil)
	fire("AZSRUN")
	eq("census: once per run", count("combat_log_census"), 1)
	SurvivorUI_RebornRecordCombat(false)
	UnitAura, UnitExists = nil, nil
end)

group("payload", function()
	sizes = {
		native_stats = bytesOf("native_stats", { stats = { dmg = 264, buff = 35, crit = 63, critd = 172, cdr = 54, echo = 20,
			double = 0, area = 44, tgt = 2, luck = 115, xp = 30 }, previous = { cdr = 48 }, runTime = 812.3, phase = "playing", level = 31 }),
		card_caps = bytesOf("card_caps", { caps = { cdr = 80, crit = 100, red = 60, echo = 100, haste = 60 }, previous = { red = 60 },
			trigger = "AZSCAPS", runTime = 812.3, phase = "playing" }),
		level_up = bytesOf("level_up", level.data),
		effect_edge = bytesOf("effect_edge", { source = "AZS_BUFFS", runTime = 812.3, phase = "playing",
			edges = { { edge = "start", spell = 47241, stacks = 1, left = 12 } } }),
		summon_state = bytesOf("summon_state", summons.data),
		combat_window = bytesOf("combat_window", window.data),
	}
	check("payload: native_stats stays under 700 bytes", sizes.native_stats < 700, sizes.native_stats)
	check("payload: card_caps stays under 500 bytes", sizes.card_caps < 500, sizes.card_caps)
	check("payload: level_up stays under 500 bytes", sizes.level_up < 500, sizes.level_up)
	check("payload: effect_edge stays under 400 bytes", sizes.effect_edge < 400, sizes.effect_edge)
	check("payload: summon_state stays under 700 bytes", sizes.summon_state < 700, sizes.summon_state)
	check("payload: combat_window stays under 2500 bytes", sizes.combat_window < 2500, sizes.combat_window)
	if os.getenv("DIAG_PRINT_SIZES") then
		for kind, size in pairs(sizes) do print(kind, size) end
	end
	SurvivorUI_RebornRecordStop()
end)

-- Retention with the new events: a long run past the segment cap, a
-- terminal event on a full segment and Campaign followed by Endless.
group("retention", function()
	SurvivorUI_RebornRecordClear()
	local segs
	local function mix(order)
		local kind = order % 5
		if kind == 0 then
			SurvivorUI_RebornRecord("effect_edge", { source = "AZS_BUFFS", runTime = order, phase = "playing",
				edges = { { edge = order % 2 == 0 and "start" or "end", spell = 47241, stacks = 1, left = 12 } } })
		elseif kind == 1 then
			SurvivorUI_RebornRecord("native_stats", { stats = { dmg = order, cdr = 24 }, runTime = order })
		elseif kind == 2 then
			SurvivorUI_RebornRecord("combat_window", window.data)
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
	while not final.dropped.combat_window and guard < 10000 do guard = guard + 1; mix(2) end
	check("stress: ordinary new events drop first in the last part", final.dropped.combat_window ~= nil)
	SurvivorUI_RebornRecord("boss_transition", { nextBoss = { mode = "endless", state = "arrived", number = 3 } })
	eq("stress: a critical event survives ordinary drops", lastEvent().type, "boss_transition")
	fire("AZSEND")
	eq("stress: the terminal result survives", lastEvent().type, "native_end")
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
