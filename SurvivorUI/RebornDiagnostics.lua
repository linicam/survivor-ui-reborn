-- RebornDiagnostics.lua: opt-in diagnostic recording for SurvivorUI
-- Reborn. Disabled by default; nothing is recorded until the user
-- runs /sui reborn record start. Sessions persist in the dedicated
-- SurvivorUIRebornDiagnostics SavedVariables database and are
-- exported by the Windows helper (Upload-Diagnostics.ps1), never by
-- the addon itself. Raw observations and normalized addon results
-- are recorded as separate fields so replay can distinguish game
-- behavior from addon decisions.

local SCHEMA = 1
local MAX_EVENTS = 3000
local MAX_BYTES = 2097152
local MAX_SESSIONS = 10
local MAX_SEGMENTS = 10
local MAX_COPY_DEPTH = 8
local MAX_COPY_BREADTH = 128
local TERMINAL = { session_stop = true, run_transition = true, native_revive = true, native_end = true, mark = true }
local CRITICAL = {
	session_start = true, session_stop = true, run_transition = true,
	rank_change = true, tooltip = true, curse_banner = true,
	jewelry_update = true, error = true, mark = true,
	boss_unit = true, boss_transition = true, guardian_lairs = true, card_offer = true, card_action = true,
	analysis_pick_before = true, analysis_pick_result = true,
	progression_choice = true,
	damage_context = true, native_spell_tip = true, native_gear = true, native_armor = true,
	native_revive = true, native_end = true, native_hello = true,
}

-- Character sheet fields (AZSSTATS, whole percent) that calibrate damage,
-- cooldown, extra-cast, coverage, Luck and experience models.
local STAT_FIELDS = { "dmg", "buff", "crit", "critd", "cdr", "echo", "double", "area", "tgt", "luck", "xp" }
-- AZSBUFFS `left` arrives in whole seconds and AZS_GetRunTime interpolates
-- between lines, so an expiry must move by more than this to be a refresh.
local EXPIRY_TOLERANCE = 1.5
-- Cooldown-start edges are kept for long cooldowns only: Metamorphosis
-- (24.9 s) and Demonic Empowerment (22 s) in Session 037 qualify, while
-- per-second attack spells would add an edge every few seconds.
local COOLDOWN_EDGE_MIN = 10
local MAX_EDGES = 16
local MAX_SUMMON_ROWS = 16
-- Combat text sampling (opt-in). The native ring keeps 512 hits for 3 s, so
-- the 2 s observation tick drains it in at most four 128-hit pages. Windows
-- are run seconds before and after an edge; a new window opens at most once
-- per COMBAT_SPACING run seconds, which bounds a run to one window per 20 s.
local COMBAT_WINDOW = 8
local COMBAT_SPACING = 20
local COMBAT_RING = 512
local COMBAT_PAGE, COMBAT_PAGES = 128, 4
local COMBAT_SKILLS = 24
local COMBAT_TARGETS = 255
local COMBAT_SAMPLE = 8
local COMBAT_TRIGGERS = 8
local COMBAT_FORMAT = "spell,pet,hits,sum,min,max,crits,critSum,periodic,targets"
-- Metamorphosis and Demonic Empowerment: whether their buffs exist as client
-- auras, and with what expiry, is unestablished (docs/research/combat-scheduling.md).
local AURA_SPELLS = { [47241] = true, [47193] = true }
-- One combat log census per run while combat text is opted in: 60 seconds of
-- subevent counts for the hero's and pets' events, counts only.
local CENSUS_SECONDS, CENSUS_NAMES = 60, 32
local SAMPLE_FORMAT = "dt,spell,pet,amount,crit,periodic,target"

local recording = false
local session = nil
local sessionStart = 0
local pendingTooltips = {}
local pendingBuffs = {}
local tooltipBaselines = {}
local tooltipLegacyInvalid = {}
local lastExtraButtonSignature = nil
local lastDamageContext = {}
local lastCaptureNote = nil
local guardianSignature, guardianDeadlines, guardianPositions
local nativeSeen, nativeLast, nativeRun = {}, {}, nil
local lastRun, lastLevel, lastXp, lastXpn, lastClock, lastStored
local effectRun, effectState = nil, {}
local combatEnabled, combat = false, nil
local censusFrame, census, censusRun = nil, nil, nil
local CensusClose
local debuffUnits, debuffRun = {}, nil
local gearSeen = {}
local nativeSpellTips
local pseudonyms = {}
local pseudonymCount = 0

local function Now()
	return GetTime and GetTime() or 0
end

-- The server build from the native AZSHELLO handshake (Core.lua keeps it in
-- AZS.ServerProto/ServerBuild). It describes the session's own server, unlike
-- the installation manifest the upload helper reads later. gameBuild stays the
-- first observation; gameBuilds lists every distinct build in arrival order.
local function StampGameBuild(target)
	if type(AZS) ~= "table" then return end
	target.interfaceProto = tonumber(AZS.PROTO)
	if AZS.ServerBuild == nil then return end
	local build = tostring(AZS.ServerBuild)
	if target.gameBuild == nil then
		target.gameBuild, target.gameProto = build, tonumber(AZS.ServerProto)
	end
	target.gameBuilds = target.gameBuilds or { target.gameBuild }
	for i = 1, table.getn(target.gameBuilds) do
		if target.gameBuilds[i] == build then return end
	end
	target.gameBuildChanged = true
	-- Session metadata sits outside the event budget. Handshakes arrive once
	-- per login, so eight builds is far beyond a real session; every
	-- handshake is still recorded as a native_hello event.
	if table.getn(target.gameBuilds) < 8 then table.insert(target.gameBuilds, build) end
end

local function DB()
	if type(SurvivorUIRebornDiagnostics) ~= "table" then
		SurvivorUIRebornDiagnostics = { schema = SCHEMA, sessions = {}, order = {} }
	end
	return SurvivorUIRebornDiagnostics
end

local function SanitizeKey(key)
	local k = string.lower(tostring(key))
	if string.find(k, "owner", 1, true) or string.find(k, "token", 1, true)
		or string.find(k, "password", 1, true) or string.find(k, "secret", 1, true) then
		return true
	end
	return false
end

local function CurrentRunId()
	return SurvivorUI_RebornRunId and SurvivorUI_RebornRunId() or nil
end

local function ObserveGuardianLairs()
	if not recording or type(AZS_LAIRS) ~= "table" then return end
	local zone = AZS_ZONE or {}
	local area = GetRealZoneText and GetRealZoneText() or nil
	local runTime = AZS_GetRunTime and AZS_GetRunTime()
	local signature = { tostring(CurrentRunId()), tostring(zone.map), tostring(area) }
	local rows, deadlines, positions = {}, {}, {}
	for _, lair in ipairs(AZS_LAIRS) do
		local left = tonumber(lair.left)
		if runTime and lair.state == "empty" and left and left >= 0 and lair.index then
			deadlines[lair.index] = runTime + left
		end
		table.insert(signature, table.concat({ tostring(lair.index), tostring(lair.state),
			tostring(lair.id), tostring(lair.flag) }, "|"))
		if lair.index and tonumber(lair.x) and tonumber(lair.y) then
			positions[lair.index] = { x = tonumber(lair.x), y = tonumber(lair.y) }
		end
		table.insert(rows, { index = lair.index, state = lair.state, id = lair.id, name = lair.name,
			x = lair.x, y = lair.y, z = lair.z, left = left })
	end
	signature = table.concat(signature, ";")
	local changed = signature ~= guardianSignature
	if not changed then
		for index, deadline in pairs(deadlines) do
			if not guardianDeadlines[index] or math.abs(deadline - guardianDeadlines[index]) > 2 then changed = true; break end
		end
		for index in pairs(guardianDeadlines) do if not deadlines[index] then changed = true; break end end
		for index, spot in pairs(positions) do
			local before = guardianPositions[index]
			if not before or (spot.x - before.x)^2 + (spot.y - before.y)^2 >= 12^2 then changed = true; break end
		end
		for index in pairs(guardianPositions) do if not positions[index] then changed = true; break end end
	end
	if changed then
		guardianSignature, guardianDeadlines, guardianPositions = signature, deadlines, positions
		SurvivorUI_RebornRecord("guardian_lairs", { map = zone.map, area = area, runTime = runTime, rows = rows })
	end
end

local function StoreSession(db, entry)
	db.sessions[entry.id] = entry
	table.insert(db.order, entry.id)
	while table.getn(db.order) > MAX_SESSIONS do
		local old = table.remove(db.order, 1)
		db.sessions[old] = nil
		db.droppedSessions = (db.droppedSessions or 0) + 1
	end
end

local function ContinueSession()
	local previous = session
	local segment = (previous.segment or 1) + 1
	if segment > MAX_SEGMENTS then return false end
	previous.status = previous.truncated and "truncated" or "completed"
	previous.endedAt = time and time() or nil
	previous.captureId = previous.captureId or previous.id
	previous.segment = previous.segment or 1
	previous.seqBase = previous.seqBase or 0
	session = {
		id = previous.captureId..string.format("-s%02d", segment), captureId = previous.captureId,
		segment = segment, seqBase = previous.seqBase + previous.seq, previous = previous.id,
		schema = previous.schema, status = "active", addonVersion = previous.addonVersion, addonCommit = previous.addonCommit,
		gameLanguage = previous.gameLanguage, class = previous.class, startedAt = previous.endedAt,
		captureStartedAt = previous.captureStartedAt or previous.startedAt,
		gameBuild = previous.gameBuild, gameProto = previous.gameProto, interfaceProto = previous.interfaceProto,
		gameBuildChanged = previous.gameBuildChanged,
		seq = 0, runs = {}, truncated = false, bytes = 0, dropped = {}, events = {},
	}
	-- Copied, not shared: a later build must not rewrite a sealed segment.
	if previous.gameBuilds then
		session.gameBuilds = {}
		for i = 1, table.getn(previous.gameBuilds) do session.gameBuilds[i] = previous.gameBuilds[i] end
	end
	StoreSession(DB(), session)
	return true
end

local function BaselineKey(key, run)
	return tostring(run) .. "\0" .. tostring(key)
end

local function ValidTooltipRead(read, run)
	return type(read) == "table" and read.ok == true and read.run == run
		and type(read.lines) == "table" and table.getn(read.lines) > 0
end

-- Bounded deep copy: recorded values must not alias mutable game
-- tables. Depth and breadth are capped; truncation is explicit.
local function CopyValue(value, depth)
	local t = type(value)
	if t ~= "table" then
		if t == "function" or t == "userdata" or t == "thread" then
			return "<" .. t .. ">"
		end
		return value
	end
	if depth >= MAX_COPY_DEPTH then
		return "<truncated>"
	end
	local out = {}
	local count = 0
	for k, v in pairs(value) do
		count = count + 1
		if count > MAX_COPY_BREADTH then
			out.__truncated = true
			break
		end
		if SanitizeKey(k) then
			local raw = tostring(v)
			if not pseudonyms[raw] then
				pseudonymCount = pseudonymCount + 1
				pseudonyms[raw] = "player-" .. pseudonymCount
			end
			out[k] = pseudonyms[raw]
		else
			out[k] = CopyValue(v, depth + 1)
		end
	end
	return out
end

local function EstimateSize(value, depth)
	local t = type(value)
	if t == "string" then return string.len(value) + 8 end
	if t ~= "table" then return 16 end
	if depth >= MAX_COPY_DEPTH then return 32 end
	local total = 16
	for k, v in pairs(value) do
		total = total + EstimateSize(k, depth + 1) + EstimateSize(v, depth + 1)
	end
	return total
end

local function Round(value)
	return value and math.floor(value * 10 + 0.5) / 10 or nil
end

local function RunClock()
	return tonumber(AZS_GetRunTime and AZS_GetRunTime()), type(AZS_RUN) == "table" and AZS_RUN.ph or nil
end

-- The prior value of every field that changed; false marks a field that was absent.
local function Previous(last, current)
	if type(last) ~= "table" then return nil end
	local previous = {}
	for key, value in pairs(current) do
		if last[key] ~= value then
			local was = last[key]
			if was == nil then was = false end
			previous[key] = was
		end
	end
	for key, value in pairs(last) do
		if current[key] == nil then previous[key] = value end
	end
	return previous
end

local function CombatReset()
	combat = { head = 0, count = 0, t = {}, spell = {}, pet = {}, amount = {}, crit = {}, periodic = {}, target = {},
		seen = 0, gaps = 0, backlog = 0, errors = 0, suppressed = 0, abandoned = 0, windows = 0 }
end

local function NewAggregate()
	return { hits = 0, kinds = 0, other = 0, otherSum = 0, skills = {} }
end

local function Accumulate(acc, spell, pet, amount, crit, periodic, target)
	acc.hits = acc.hits + 1
	local key = tostring(spell) .. (pet and "p" or "")
	local row = acc.skills[key]
	if not row then
		if acc.kinds >= COMBAT_SKILLS then
			acc.other, acc.otherSum = acc.other + 1, acc.otherSum + amount
			return
		end
		acc.kinds = acc.kinds + 1
		row = { spell = spell, pet = pet, n = 0, sum = 0, min = amount, max = amount, crits = 0, critSum = 0, periodic = 0,
			targets = {}, targetCount = 0 }
		acc.skills[key] = row
	end
	row.n, row.sum = row.n + 1, row.sum + amount
	if amount < row.min then row.min = amount end
	if amount > row.max then row.max = amount end
	if crit then row.crits, row.critSum = row.crits + 1, row.critSum + amount end
	if periodic then row.periodic = row.periodic + 1 end
	if target and not row.targets[target] and row.targetCount < COMBAT_TARGETS then
		row.targets[target], row.targetCount = true, row.targetCount + 1
	end
end

-- Lua 5.1 writes numbers with %.14g; the same format keeps the compact rows
-- identical under the Lua 5.4 test runner.
local function Csv(values)
	for i = 1, table.getn(values) do
		if type(values[i]) == "number" then values[i] = string.format("%.14g", values[i]) end
	end
	return table.concat(values, ",")
end

local function EncodeAggregate(acc, from, to)
	local skills = {}
	for _, row in pairs(acc.skills) do
		table.insert(skills, Csv({ row.spell, row.pet and 1 or 0, row.n, row.sum, row.min, row.max,
			row.crits, row.critSum, row.periodic, row.targetCount }))
	end
	table.sort(skills)
	return { from = Round(from), to = Round(to), hits = acc.hits, skills = skills,
		other = acc.other > 0 and acc.other or nil, otherSum = acc.other > 0 and acc.otherSum or nil }
end

-- Reads the native combat text ring with this recorder's own cursor. The
-- native GetEvents only reads its ring and returns copies, so other readers
-- and their cursors are unaffected.
local function CombatDrain()
	if type(AZS_GetCombatTextEvents) ~= "function" then return end
	local run = CurrentRunId()
	if combat.run ~= run then
		if combat.window then combat.abandoned = combat.abandoned + 1 end
		combat.run, combat.head, combat.count, combat.window = run, 0, 0, nil
	end
	local hero = UnitGUID and UnitGUID("player")
	for _ = 1, COMBAT_PAGES do
		local ok, result = pcall(AZS_GetCombatTextEvents, combat.cursor, COMBAT_PAGE)
		if not ok or type(result) ~= "table" then
			combat.errors = combat.errors + 1
			return
		end
		if result.gap then combat.gaps = combat.gaps + 1 end
		combat.cursor = result.cursor or combat.cursor
		local events = type(result.events) == "table" and result.events or {}
		for i = 1, table.getn(events) do
			local ev = events[i]
			local t, amount = tonumber(ev.runSeconds), tonumber(ev.amount)
			if ev.kind == "damage" and t and amount then
				combat.seen = combat.seen + 1
				local slot = combat.head == COMBAT_RING and 1 or combat.head + 1
				local spell, pet = tonumber(ev.spellId) or "melee", hero ~= nil and ev.sourceGuid ~= hero
				combat.head, combat.count = slot, combat.count + 1
				combat.t[slot], combat.spell[slot], combat.pet[slot], combat.amount[slot] = t, spell, pet, amount
				combat.crit[slot], combat.periodic[slot], combat.target[slot] = ev.critical == true, ev.periodic == true, ev.anchorId
				local window = combat.window
				if window and t > window.at and t <= window.closeAt then
					Accumulate(window.after, spell, pet, amount, ev.critical == true, ev.periodic == true, ev.anchorId)
				end
			end
		end
		if not result.hasMore then return end
	end
	combat.backlog = combat.backlog + 1
end

local function CombatCounters()
	return { seen = combat.seen, gaps = combat.gaps, backlog = combat.backlog, errors = combat.errors,
		suppressed = combat.suppressed, abandoned = combat.abandoned, windows = combat.windows }
end

local function CombatClose()
	local window = combat.window
	if not window then return end
	if window.run ~= CurrentRunId() then
		combat.window, combat.abandoned = nil, combat.abandoned + 1
		return
	end
	local runTime = RunClock()
	if not runTime or runTime < window.closeAt then return end
	combat.window = nil
	SurvivorUI_RebornRecord("combat_window", {
		trigger = window.trigger, triggerSeq = window.seq, triggers = window.triggers[1] and window.triggers or nil,
		runTime = window.at, window = COMBAT_WINDOW, format = COMBAT_FORMAT, sampleFormat = SAMPLE_FORMAT,
		before = window.before, after = EncodeAggregate(window.after, window.at, window.closeAt),
		sample = window.sample, counters = CombatCounters(),
	})
end

local function CombatEdge(trigger, seq)
	if not combatEnabled or type(AZS_GetCombatTextEvents) ~= "function" then return end
	CombatDrain()
	CombatClose()
	local runTime = RunClock()
	if not runTime then return end
	local window = combat.window
	if window then
		if table.getn(window.triggers) < COMBAT_TRIGGERS then
			table.insert(window.triggers, trigger .. "@" .. Csv({ Round(runTime - window.at) }) .. "#" .. seq)
		end
		return
	end
	if combat.opened and combat.openedRun == combat.run and runTime - combat.opened < COMBAT_SPACING then
		combat.suppressed = combat.suppressed + 1
		return
	end
	local before, sample, targets, targetCount = NewAggregate(), {}, {}, 0
	local index, from, complete = combat.head, runTime, false
	for _ = 1, math.min(combat.count, COMBAT_RING) do
		local t = combat.t[index]
		if t < runTime - COMBAT_WINDOW then
			complete = true
			break
		end
		if t <= runTime then
			from = t
			Accumulate(before, combat.spell[index], combat.pet[index], combat.amount[index],
				combat.crit[index], combat.periodic[index], combat.target[index])
			if table.getn(sample) < COMBAT_SAMPLE then
				local anchor = combat.target[index]
				if anchor ~= nil and not targets[anchor] then
					targetCount = targetCount + 1
					targets[anchor] = targetCount
				end
				table.insert(sample, Csv({ Round(t - runTime), combat.spell[index], combat.pet[index] and 1 or 0,
					combat.amount[index], combat.crit[index] and 1 or 0, combat.periodic[index] and 1 or 0,
					anchor ~= nil and targets[anchor] or 0 }))
			end
		end
		index = index == 1 and COMBAT_RING or index - 1
	end
	before = EncodeAggregate(before, from, runTime)
	-- A full local ring that never reached the window start lost older hits.
	before.truncated = not complete and combat.count >= COMBAT_RING or nil
	combat.opened, combat.openedRun, combat.windows = runTime, combat.run, combat.windows + 1
	combat.window = { run = combat.run, at = runTime, closeAt = runTime + COMBAT_WINDOW, trigger = trigger, seq = seq,
		triggers = {}, before = before, sample = sample, after = NewAggregate() }
end

local function CombatTrigger(eventType, data)
	if eventType == "card_action" then
		return data.action == "pick" and "pick" or nil
	elseif eventType == "rank_change" then
		return "rank:" .. tostring(data.key)
	elseif eventType == "effect_edge" and type(data.edges) == "table" then
		for _, edge in ipairs(data.edges) do
			if edge.edge ~= "present" then return edge.edge .. ":" .. tostring(edge.spell or edge.key or edge.name) end
		end
	end
end

function SurvivorUI_RebornRecord(eventType, data)
	if not recording or not session then
		return
	end
	-- Consecutive identical observations are one state, not new
	-- evidence: dedup extra-button states and capture notes so a
	-- per-draw caller cannot exhaust the recording budget.
	if eventType == "extra_button" and type(data) == "table" then
		local signature = tostring(data.button) .. "|" .. tostring(data.spell) ..
			"|" .. tostring(data.pendingSpell) .. "|" .. tostring(data.visible) ..
			"|" .. tostring(data.ownedBinding) .. "|" .. tostring(data.deferred)
		if signature == lastExtraButtonSignature then
			return
		end
		lastExtraButtonSignature = signature
	elseif eventType == "damage_context" then
		local signature
		if data.event == "run" then
			signature = table.concat({ tostring(data.run), tostring(data.endless), tostring(data.level), tostring(data.phase),
				tostring(data.hunt), tostring(data.bk), tostring(data.bo), tostring(data.bs) }, "|")
		else
			signature = tostring(data.revision).."|"..tostring(data.dmg).."|"..tostring(data.buff)
				.."|"..tostring(data.crit).."|"..tostring(data.critd).."|"..tostring(data.cap).."|"..tostring(data.sheet)
				.."|"..tostring(data.buffs).."|"..tostring(data.playerBuffs)
		end
		if signature == lastDamageContext[data.event] then return end
		lastDamageContext[data.event] = signature
	elseif eventType == "capture_note" and type(data) == "table" then
		if data.text == lastCaptureNote then
			return
		end
		lastCaptureNote = data.text
	end
	local copied = CopyValue(data, 0)
	local size = EstimateSize(copied, 0)
	-- Keep a terminal reserve even when the last allowed segment fills.
	local share = TERMINAL[eventType] and 1 or (CRITICAL[eventType] and 0.95 or 0.9)
	local byteLimit = math.floor(MAX_BYTES * share)
	local eventLimit = math.floor(MAX_EVENTS * share)
	if session.bytes + size > byteLimit or table.getn(session.events) >= eventLimit then
		if size > byteLimit or not ContinueSession() then
			session.truncated = true
			session.dropped[eventType] = (session.dropped[eventType] or 0) + 1
			return
		end
	end
	session.bytes = session.bytes + size
	session.seq = session.seq + 1
	if eventType == "curse_banner" and type(data) == "table" and data.effect then
		local capture = session.captureId or session.id
		table.insert(pendingBuffs, { at = Now() + 1, sessionId = capture, run = CurrentRunId() })
		table.insert(pendingBuffs, { at = Now() + 3, sessionId = capture, run = CurrentRunId() })
	end
	table.insert(session.events, {
		seq = session.seq,
		t = math.floor((Now() - sessionStart) * 1000) / 1000,
		run = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId() or nil,
		type = eventType,
		data = copied,
	})
	if combatEnabled and type(data) == "table" then
		local trigger = CombatTrigger(eventType, data)
		if trigger then CombatEdge(trigger, session.seqBase and session.seqBase + session.seq or session.seq) end
	end
end

function SurvivorUI_RebornRecording()
	return recording
end

-- Only selection fields cross the analyzer diagnostic boundary. Keep raw
-- wire values separate from the native parsed globals and discard free text.
local GEAR_ZONE_FIELDS = {
	run = true, zone = true, map = true, dt = true, diff = true, heroic = true,
	hub = true, class = true, mode = true, aff = true, affixes = true, challenge = true,
}
local GEAR_CVARS = { "azsZone", "azsMenuMapZone", "azsDifficulty", "azsMode", "azsModeShown" }

local function GearScalar(key, value)
	local kind = type(value)
	if kind == "nil" then return end
	if kind == "number" then return math.abs(value) < 10000000000 and value or "<number>" end
	if kind == "boolean" then return value end
	if kind ~= "string" then return "<" .. kind .. ">" end
	if key == "run" then
		if string.match(value, "^r%x%x%x%x%x%x%x%x$") or string.match(value, "^azs:r%x%x%x%x%x%x%x%x$")
			or value == "1" or value == "" then return value end
		return "<non-stable run>"
	end
	if string.len(value) <= 96 and string.match(value, "^[%w_., %+-]*$") then return value end
	return "<text omitted>"
end

local function GearExtraField(key)
	if type(key) ~= "string" or not string.match(key, "^[%a][%w_]*$") or string.len(key) > 32
		or SanitizeKey(key) then return false end
	local name = string.lower(key)
	if string.find(name, "player", 1, true) or string.find(name, "account", 1, true)
		or string.find(name, "session", 1, true) or string.find(name, "credential", 1, true) then return false end
	for _, word in ipairs({ "zone", "map", "difficulty", "heroic", "campaign", "tier", "mode", "challenge", "affix", "modifier" }) do
		if string.find(name, word, 1, true) then return true end
	end
	return false
end

local function GearZoneFields(values)
	if type(values) ~= "table" then return end
	local safe, extra, candidates = {}, {}, {}
	for key in pairs(GEAR_ZONE_FIELDS) do safe[key] = GearScalar(key, values[key]) end
	local count = 0
	for key in pairs(values) do
		count = count + 1
		if count > 64 then break end
		if not GEAR_ZONE_FIELDS[key] and GearExtraField(key) then table.insert(extra, key) end
	end
	table.sort(extra)
	for i = table.getn(extra), 17, -1 do extra[i] = nil end
	for _, key in ipairs(extra) do
		local value = values[key]
		local map = type(value) == "string" and SurvivorUI_RebornMapReference and SurvivorUI_RebornMapReference[value]
		candidates[key] = (tonumber(value) or map) and GearScalar(key, value) or "<" .. type(value) .. ">"
	end
	return { fields = safe, extraKeys = extra, candidates = candidates, capped = count > 64 }
end

local function GearZoneWire(msg)
	if type(msg) ~= "string" then return end
	local fields = {}
	-- Read the native line without using its parser so spelling, empty
	-- entries and numeric strings remain distinguishable in the capture.
	for entry in string.gmatch(string.sub(msg, 1, 4096), "[^;]+") do
		local key, value = string.match(entry, "^([%a][%w_]*)=(.*)$")
		if key and (GEAR_ZONE_FIELDS[key] or GearExtraField(key)) then fields[key] = value end
	end
	local result = GearZoneFields(fields)
	result.capped = result.capped or string.len(msg) > 4096
	return result
end

local function GearArmorRows()
	local result = { source = "AZS_ARMOR", present = type(AZS_ARMOR) == "table", rows = {} }
	if not result.present then return result end
	for i = 1, 11 do
		local row = AZS_ARMOR[i]
		if type(row) == "table" then
			table.insert(result.rows, { index = i, slot = tonumber(row.slot), rarity = tonumber(row.rarity),
				stars = tonumber(row.stars), slotType = type(row.slot), rarityType = type(row.rarity), starsType = type(row.stars) })
		elseif row ~= nil then
			table.insert(result.rows, { index = i, rowType = type(row) })
		end
	end
	local entries = 0
	for _ in pairs(AZS_ARMOR) do
		entries = entries + 1
		if entries > 11 then break end
	end
	result.entryCount, result.capped = entries, entries > 11
	return result
end

local function GearSignature(value, parts)
	if type(value) ~= "table" then
		local item = tostring(value)
		table.insert(parts, type(value) .. string.len(item) .. ":" .. item)
		return
	end
	local keys = {}
	for key in pairs(value) do
		if key ~= "ordering" then table.insert(keys, key) end
	end
	table.sort(keys)
	table.insert(parts, "{")
	for _, key in ipairs(keys) do
		GearSignature(key, parts)
		GearSignature(value[key], parts)
	end
	table.insert(parts, "}")
end

function SurvivorUI_RebornRecordGearState(data, zone, wire)
	if not recording then return end
	data.rawZone = GearZoneFields(AZS_ZONE)
	data.wireZone = GearZoneWire(wire)
	data.context = GearZoneFields(zone)
	data.armor = GearArmorRows()
	local rawHub = data.rawZone and tonumber(data.rawZone.fields.hub) == 1
	if ((zone and zone.hub) or rawHub or data.trigger == "open" or data.trigger == "sync_request")
		and GetCVar and data.resolution
		and (data.resolution.map ~= "ready" or data.resolution.difficulty ~= "ready") then
		local cvars = {}
		for _, name in ipairs(GEAR_CVARS) do
			local ok, value = pcall(GetCVar, name)
			cvars[name] = { status = not ok and "query_error" or value == nil and "absent" or "read",
				value = ok and GearScalar(name, value) or nil }
		end
		data.cvarCandidates = cvars
	end
	local parts = {}
	GearSignature(data, parts)
	local signature = table.concat(parts)
	if gearSeen[data.trigger] == signature then return end
	gearSeen[data.trigger] = signature
	SurvivorUI_RebornRecord("gear_analyzer", data)
end

local function NewSessionId(db)
	db.counter = (db.counter or 0) + 1
	local stamp = date and date("%Y-%m-%d-%H%M%S") or ("t" .. tostring(math.floor(Now())))
	return stamp .. "-" .. string.format("%03d", db.counter)
end

function SurvivorUI_RebornRecordStart()
	if recording and session then
		return session.id
	end
	lastDamageContext = {}
	local db = DB()
	pendingTooltips = {}
	pendingBuffs = {}
	tooltipBaselines = {}
	lastExtraButtonSignature = nil
	lastCaptureNote = nil
	guardianSignature, guardianDeadlines, guardianPositions = nil, nil, nil
	nativeSeen, nativeLast, nativeRun = {}, {}, nil
	lastRun, lastLevel, lastXp, lastXpn, lastClock, lastStored = nil, nil, nil, nil, nil, nil
	effectRun, effectState = nil, {}
	combatEnabled = type(SurvivorUIDB) == "table" and SurvivorUIDB.rebornRecordCombat == true
	CombatReset()
	gearSeen = {}
	pseudonyms = {}
	pseudonymCount = 0
	session = {
		id = NewSessionId(db),
		schema = SCHEMA,
		status = "active",
		addonVersion = "3.0.68",
		addonCommit = SurvivorUI_RebornBuildCommit or "dev",
		gameLanguage = GetLocale and GetLocale() or nil,
		class = UnitClass and select(2, UnitClass("player")) or nil,
		startedAt = time and time() or nil,
		endedAt = nil,
		seq = 0,
		runs = {},
		truncated = false,
		bytes = 0,
		dropped = {},
		events = {},
	}
	StampGameBuild(session)
	sessionStart = Now()
	recording = true
	if SurvivorUI_RebornAnalysis then SurvivorUI_RebornAnalysis.ClearCapture() end
	StoreSession(db, session)
	SurvivorUI_RebornRecord("session_start", { run = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId() or nil,
		combatText = combatEnabled })
	if SurvivorUI_RebornAbilities then
		local data = SurvivorUI_RebornAbilities()
		SurvivorUI_RebornRecord("abilities_initial", {
			rawAbilities = AZS_ABILITIES, rawSpells = AZS_SPELLS,
			normalized = data.all, source = data.source,
		})
		if SurvivorUI_RebornTooltipRead and not (nativeSpellTips and type(AZS_SPELLTIPS) == "table") then
			local run = CurrentRunId()
			for i = 1, table.getn(data.all) do
				-- The native tooltip source is established legacy
				-- text for Reborn abilities; once a key reads
				-- invalid, stop rescanning it automatically.
				if not tooltipLegacyInvalid[data.all[i].key] then
					local read = SurvivorUI_RebornTooltipRead(data.all[i].key)
					if ValidTooltipRead(read, run) then
						tooltipBaselines[BaselineKey(data.all[i].key, run)] = read
					else
						tooltipLegacyInvalid[data.all[i].key] = true
					end
					SurvivorUI_RebornRecord("tooltip", { phase = "baseline", read = read })
				end
			end
		end
	end
	if nativeSpellTips and type(AZS_SPELLTIPS) == "table" and next(AZS_SPELLTIPS) then
		SurvivorUI_RebornRecord("native_spell_tips_initial", { tips = AZS_SPELLTIPS })
	end
	ObserveGuardianLairs()
	if SurvivorUI_RebornJewelry then
		local jew = SurvivorUI_RebornJewelry(true)
		SurvivorUI_RebornRecord("jewelry_initial", { source = jew.source, items = jew.items })
	end
	return session.id
end

function SurvivorUI_RebornRecordStop()
	if not recording or not session then
		return nil
	end
	CensusClose()
	SurvivorUI_RebornRecord("session_stop", {})
	pendingTooltips = {}
	pendingBuffs = {}
	session.status = session.truncated and "truncated" or "completed"
	session.endedAt = time and time() or nil
	recording = false
	if SurvivorUI_RebornAnalysis then SurvivorUI_RebornAnalysis.ClearCapture() end
	local id = session.id
	session = nil
	return id
end

function SurvivorUI_RebornRecordStatus()
	local db = DB()
	local runs = 0
	local events = 0
	if session then
		events = table.getn(session.events)
		local seen = {}
		for i = 1, events do
			local r = session.events[i].run
			if r and not seen[r] then
				seen[r] = true
				runs = runs + 1
			end
		end
	end
	return {
		active = recording,
		sessionId = session and session.id or nil,
		events = events,
		runs = runs,
		truncated = session and session.truncated or false,
		storedSessions = table.getn(db.order),
		combatText = type(SurvivorUIDB) == "table" and SurvivorUIDB.rebornRecordCombat == true,
	}
end

function SurvivorUI_RebornRecordCombat(enabled)
	SurvivorUIDB = SurvivorUIDB or {}
	SurvivorUIDB.rebornRecordCombat = enabled == true
	if recording and combatEnabled ~= SurvivorUIDB.rebornRecordCombat then
		combatEnabled = SurvivorUIDB.rebornRecordCombat
		CombatReset()
		if not combatEnabled then CensusClose() end
		SurvivorUI_RebornRecord("capture_note", { text = combatEnabled and "combat text on" or "combat text off",
			combatText = combatEnabled })
	end
	return SurvivorUIDB.rebornRecordCombat, type(AZS_GetCombatTextEvents) == "function"
end

function SurvivorUI_RebornRecordClear()
	SurvivorUIRebornDiagnostics = { schema = SCHEMA, sessions = {}, order = {} }
	recording = false
	session = nil
	pendingTooltips = {}
	pendingBuffs = {}
	tooltipBaselines = {}
end

function SurvivorUI_RebornRecordMark(text)
	SurvivorUI_RebornRecord("mark", { text = text })
end

-- Bounded follow-up tooltip captures after an ability change: the
-- native tooltip may update after the rank does.
function SurvivorUI_RebornRecordTooltipSoon(key, phase)
	if not recording or not session then
		return
	end
	if tooltipLegacyInvalid[key] or (nativeSpellTips and type(AZS_SPELLTIPS) == "table") then
		return
	end
	local run = CurrentRunId()
	local baseline = tooltipBaselines[BaselineKey(key, run)]
	if phase ~= "baseline" and baseline then
		SurvivorUI_RebornRecord("tooltip", { phase = "pre", read = baseline })
	end
	for i = 1, table.getn(pendingTooltips) do
		if pendingTooltips[i].key == key and pendingTooltips[i].run == run then
			return
		end
	end
	table.insert(pendingTooltips, {
		key = key, at = Now() + 1, tries = 0, phase = phase or "post",
		sessionId = session.captureId or session.id,
		run = run,
	})
end

local diagnosticsInitialized = false
local autoStartDone = false
local initDeadline = nil
local nextInitCheck = 0

local function InitializeDiagnostics()
	if diagnosticsInitialized then
		return
	end
	diagnosticsInitialized = true
	-- SavedVariables are populated after addon files execute, so
	-- interrupted-session recovery and the auto-start preference
	-- are read here, on an initialization event, not at file load.
	local db = DB()
	for id, s in pairs(db.sessions) do
		if type(s) == "table" and s.status == "active" then
			s.status = "interrupted"
		end
	end
	if SurvivorUIDB and SurvivorUIDB.rebornRecordAuto == true and not autoStartDone then
		autoStartDone = true
		local sessionId = SurvivorUI_RebornRecordStart()
		if sessionId then
			local message = "SurvivorUI Reborn diagnostics recording started: " .. tostring(sessionId)
			if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
				DEFAULT_CHAT_FRAME:AddMessage(message)
			elseif print then
				print(message)
			end
		end
	end
end

local timer = CreateFrame and CreateFrame("Frame") or nil
if timer then
	local observeAt = 0
	local lastBossKey = nil
	initDeadline = Now() + 60
	timer:SetScript("OnUpdate", function()
		local now = Now()
		if not diagnosticsInitialized then
			-- Bounded fallback: if no initialization event arrives,
			-- retry for up to 60 seconds after load.
			if now >= nextInitCheck and now <= initDeadline then
				nextInitCheck = now + 2
				if SurvivorUIDB ~= nil or SurvivorUIRebornDiagnostics ~= nil then
					InitializeDiagnostics()
				end
			end
			if not diagnosticsInitialized then
				return
			end
		end
		if not recording or not session then
			return
		end
		for i = table.getn(pendingTooltips), 1, -1 do
			local p = pendingTooltips[i]
			local currentRun = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId() or nil
			if p.sessionId ~= (session.captureId or session.id) or p.run ~= currentRun then
				table.remove(pendingTooltips, i)
			elseif now >= p.at then
				if SurvivorUI_RebornTooltipRead then
					local ok, read = pcall(SurvivorUI_RebornTooltipRead, p.key)
					if ok then
						if ValidTooltipRead(read, p.run) then
							tooltipBaselines[BaselineKey(p.key, p.run)] = read
							SurvivorUI_RebornRecord("tooltip", { phase = p.phase or "post", read = read })
						else
							SurvivorUI_RebornRecord("tooltip", { phase = p.phase or "post", key = p.key, ok = false, error = "failed or stale tooltip read", read = read })
						end
					else
						SurvivorUI_RebornRecord("tooltip", { phase = p.phase or "post", key = p.key, ok = false, error = tostring(read) })
					end
				end
				p.tries = p.tries + 1
				if p.tries >= 2 then
					if not tooltipBaselines[BaselineKey(p.key, p.run)] then tooltipLegacyInvalid[p.key] = true end
					table.remove(pendingTooltips, i)
				else
					p.at = now + 2
				end
			end
		end
		for i = table.getn(pendingBuffs), 1, -1 do
			local p = pendingBuffs[i]
			local currentRun = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId() or nil
			if p.sessionId ~= (session.captureId or session.id) or p.run ~= currentRun then
				table.remove(pendingBuffs, i)
			elseif now >= p.at then
				SurvivorUI_RebornRecord("buff_observation", { buffs = AZS_BUFFS })
				table.remove(pendingBuffs, i)
			end
		end
		-- UI-independent observation: refresh shared caches and
		-- boss transitions even when no panel is visible.
		if now >= observeAt then
			observeAt = now + 2
			if SurvivorUI_RebornCheckRun then SurvivorUI_RebornCheckRun() end
			if SurvivorUI_RebornAbilities then SurvivorUI_RebornAbilities() end
			if SurvivorUI_RebornJewelry then SurvivorUI_RebornJewelry() end
			if SurvivorUI_RebornRiftBosses then SurvivorUI_RebornRiftBosses() end
			ObserveGuardianLairs()
			if combatEnabled then
				CombatDrain()
				CombatClose()
			end
			if SurvivorUI_RebornNextBoss then
				local nb = SurvivorUI_RebornNextBoss()
				local key = nb and (tostring(nb.mode) .. "|" .. tostring(nb.state) .. "|" .. tostring(nb.number)) or "none"
				if key ~= lastBossKey then
					lastBossKey = key
					SurvivorUI_RebornRecord("boss_transition", { nextBoss = nb, run = AZS_RUN, rift = AZS_RIFT })
				end
			end
		end
	end)
end

-- Native listeners are registered after the game's snapshot parsers.
local function ObserveNative(key, value, eventType, data, snapshot)
	if not recording then return end
	local run = CurrentRunId()
	if nativeRun ~= run then nativeSeen, nativeLast, nativeRun = {}, {}, run end
	if nativeSeen[key] == value then return end
	nativeSeen[key] = value
	if snapshot then
		data.previous = Previous(nativeLast[key], snapshot)
		nativeLast[key] = snapshot
	end
	SurvivorUI_RebornRecord(eventType, data)
end

local function ObserveCaps(trigger)
	if not recording or type(AZS_CAPS) ~= "table" then return end
	local parts, caps = {}, {}
	GearSignature(AZS_CAPS, parts)
	for key, value in pairs(AZS_CAPS) do caps[key] = value end
	local runTime, phase = RunClock()
	ObserveNative("caps", table.concat(parts), "card_caps",
		{ caps = caps, trigger = trigger, runTime = Round(runTime), phase = phase }, caps)
end

local function ObserveStats()
	if not recording or type(AZS_RUNSTATS) ~= "table" then return end
	local stats, parts = {}, {}
	for i, field in ipairs(STAT_FIELDS) do
		stats[field] = tonumber(AZS_RUNSTATS[field])
		parts[i] = tostring(stats[field])
	end
	local runTime, phase = RunClock()
	ObserveNative("stats", table.concat(parts, "|"), "native_stats", { stats = stats, runTime = Round(runTime), phase = phase,
		level = type(AZS_RUN) == "table" and tonumber(AZS_RUN.lvl) or nil }, stats)
end

local function ObserveLevel()
	if not recording or type(AZS_RUN) ~= "table" then return end
	local run, level = CurrentRunId(), tonumber(AZS_RUN.lvl)
	local xp, xpn, clock, stored = tonumber(AZS_RUN.xp), tonumber(AZS_RUN.xpn), tonumber(AZS_RUN.t), tonumber(AZS_RUN.sl)
	if run == lastRun and level and lastLevel and level > lastLevel then
		SurvivorUI_RebornRecord("level_up", { from = lastLevel, to = level, runTime = clock, phase = AZS_RUN.ph,
			xp = xp, xpn = xpn, stored = stored, endless = tonumber(AZS_RUN.endless),
			xpGain = type(AZS_RUNSTATS) == "table" and tonumber(AZS_RUNSTATS.xp) or nil,
			before = { runTime = lastClock, xp = lastXp, xpn = lastXpn, stored = lastStored } })
	end
	lastRun, lastLevel, lastXp, lastXpn, lastClock, lastStored = run, level, xp, xpn, clock, stored
end

local function EffectState(source)
	local run = CurrentRunId()
	if effectRun ~= run then effectRun, effectState = run, {} end
	effectState[source] = effectState[source] or { rows = {} }
	return effectState[source]
end

local function RecordEdges(source, edges, runTime, phase)
	if edges[1] then
		SurvivorUI_RebornRecord("effect_edge", { source = source, runTime = Round(runTime), phase = phase, edges = edges })
	end
end

-- Player and pet auras of the tracked spells, as the client sees them.
local function TrackedAuras()
	if type(UnitAura) ~= "function" or not GetTime then return nil end
	local found = {}
	for _, unit in ipairs({ "player", "pet" }) do
		if unit == "player" or (UnitExists and UnitExists(unit)) then
			for index = 1, 40 do
				local name, _, _, count, _, duration, expires, _, _, _, spell = UnitAura(unit, index, "HELPFUL")
				if not name then break end
				if AURA_SPELLS[tonumber(spell)] and table.getn(found) < 8 then
					table.insert(found, { unit = unit, spell = tonumber(spell), stacks = tonumber(count),
						duration = tonumber(duration), left = tonumber(expires) and Round(tonumber(expires) - GetTime()) or nil })
				end
			end
		end
	end
	return found
end

-- AZSBUFFS rows carry `left` seconds and AZSPLAYERBUFFS rows `ends` on the
-- run clock. Both become an expiry on the run clock, which stops while the
-- run is paused, so a pause is not mistaken for a refresh.
local function ObserveBuffEdges(source, rows, idField)
	if not recording or type(rows) ~= "table" then return end
	local state, seen, edges = EffectState(source), {}, {}
	local runTime, phase = RunClock()
	for _, row in ipairs(rows) do
		local id = type(row) == "table" and row[idField] or nil
		if id ~= nil and not seen[id] then
			seen[id] = true
			local expiry = tonumber(row.ends)
			if idField == "spell" then expiry = runTime and tonumber(row.left) and runTime + tonumber(row.left) end
			local stacks = tonumber(row.stacks) or 1
			local prior = state.rows[id]
			local edge
			if not state.primed then
				edge = "present"
			elseif not prior then
				edge = "start"
			elseif expiry and prior.expiry and expiry > prior.expiry + EXPIRY_TOLERANCE then
				edge = "refresh"
			elseif stacks ~= prior.stacks then
				edge = "stacks"
			end
			if edge and table.getn(edges) < MAX_EDGES then
				table.insert(edges, { edge = edge, [idField] = id, stacks = stacks, priorStacks = prior and prior.stacks or nil,
					left = expiry and runTime and Round(expiry - runTime) or nil, duration = tonumber(row.duration),
					auras = edge ~= "present" and idField == "spell" and AURA_SPELLS[tonumber(id)] and TrackedAuras() or nil })
			end
			prior = prior or {}
			prior.expiry, prior.stacks = expiry, stacks
			state.rows[id] = prior
		end
	end
	for id, prior in pairs(state.rows) do
		if not seen[id] then
			if table.getn(edges) < MAX_EDGES then
				table.insert(edges, { edge = "end", [idField] = id, stacks = prior.stacks,
					expected = prior.expiry and runTime and Round(prior.expiry - runTime) or nil })
			end
			state.rows[id] = nil
		end
	end
	state.primed = true
	RecordEdges(source, edges, runTime, phase)
end

-- A cooldown starts when its expiry on the run clock jumps forward. AZSSPELLS
-- rows carry `cd` seconds left of `cdmax`; AZSTIMERS rows (talent and jewelry
-- clocks) carry the run second `ready` of a `wait`.
local function ObserveCooldowns(source, rows)
	if not recording or type(rows) ~= "table" then return end
	local runTime, phase = RunClock()
	if not runTime then return end
	local state, edges, spells = EffectState(source), {}, source == "AZS_SPELLS"
	for _, row in ipairs(rows) do
		local id, expiry, duration
		if type(row) == "table" and spells then
			id, duration, expiry = tonumber(row.spell), tonumber(row.cdmax), tonumber(row.cd)
			expiry = expiry and runTime + expiry
		elseif type(row) == "table" then
			id, duration, expiry = row.name, tonumber(row.wait), tonumber(row.ready)
		end
		if id ~= nil and expiry and duration and duration >= COOLDOWN_EDGE_MIN then
			local prior = state.rows[id]
			if prior and expiry > runTime and expiry > prior.expiry + EXPIRY_TOLERANCE then
				local cast = expiry - duration
				if table.getn(edges) < MAX_EDGES then
					table.insert(edges, { edge = "cooldown", [spells and "spell" or "name"] = id, key = spells and row.key or nil,
						kind = not spells and row.kind or nil, cd = Round(expiry - runTime), cdmax = duration,
						cast = Round(cast), sinceLast = prior.cast and Round(cast - prior.cast) or nil,
						auras = spells and AURA_SPELLS[id] and TrackedAuras() or nil })
				end
				prior.cast = cast
			end
			prior = prior or {}
			prior.expiry = expiry
			state.rows[id] = prior
		end
	end
	RecordEdges(source, edges, runTime, phase)
end

-- The hero's damage over time on bosses and lair guardians (AZSDEBUFFS), as
-- edges with session-local unit numbers. Opt-in with combat text: a boss
-- fight refreshes these every few seconds.
local function ObserveBossDebuffs()
	if not (recording and combatEnabled) or type(AZS_DEBUFFS) ~= "table" then return end
	local runTime = RunClock()
	if not runTime then return end
	local run = CurrentRunId()
	if debuffRun ~= run then debuffRun, debuffUnits = run, {} end
	local mine = {}
	for _, spell in ipairs(type(AZS_SPELLS) == "table" and AZS_SPELLS or {}) do
		if type(spell) == "table" and tonumber(spell.spell) then mine[tonumber(spell.spell)] = true end
	end
	local rows = {}
	for _, row in ipairs(AZS_DEBUFFS) do
		local spell, secs = type(row) == "table" and tonumber(row.spell), type(row) == "table" and tonumber(row.secs)
		if spell and mine[spell] and row.id ~= nil then
			local unit = debuffUnits[row.id]
			if not unit then
				unit = table.getn(debuffUnits.order or {}) + 1
				debuffUnits.order = debuffUnits.order or {}
				table.insert(debuffUnits.order, row.id)
				debuffUnits[row.id] = unit
			end
			table.insert(rows, { key = unit .. ":" .. spell, stacks = row.stacks,
				ends = secs and secs >= 0 and runTime + secs or nil, duration = row.duration })
		end
	end
	ObserveBuffEdges("AZS_DEBUFFS", rows, "key")
end

function CensusClose()
	if not census then return end
	if censusFrame then censusFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
	if recording then
		SurvivorUI_RebornRecord("combat_log_census", { seconds = Round(GetTime() - census.started), total = census.total,
			counts = census.counts, other = census.other })
	end
	census = nil
end

-- 3.3.5a OnEvent arguments: frame, event, then the combat log's timestamp,
-- subevent, source GUID, source name and source flags.
local function CensusEvent(_, _, _, subevent, sourceGuid, _, sourceFlags)
	if not census then return end
	if GetTime() - census.started >= CENSUS_SECONDS then return CensusClose() end
	local mine = sourceGuid == census.hero or (bit and bit.band and tonumber(sourceFlags)
		and bit.band(tonumber(sourceFlags), 1) == 1)
	if not mine or type(subevent) ~= "string" then return end
	census.total = census.total + 1
	if census.counts[subevent] then
		census.counts[subevent] = census.counts[subevent] + 1
	elseif census.names < CENSUS_NAMES then
		census.counts[subevent], census.names = 1, census.names + 1
	else
		census.other = census.other + 1
	end
end

-- Closes a census that has run its course, or starts the run's census on its
-- first playing observation while combat text is opted in.
local function CensusTick()
	local run = CurrentRunId()
	if census and (GetTime() - census.started >= CENSUS_SECONDS or census.run ~= run) then CensusClose() end
	if not (recording and combatEnabled) or census or not run or censusRun == run or not CreateFrame then return end
	local _, phase = RunClock()
	if phase ~= "playing" then return end
	censusFrame = censusFrame or CreateFrame("Frame")
	censusFrame:SetScript("OnEvent", CensusEvent)
	censusFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	censusRun = run
	census = { run = run, started = GetTime(), hero = UnitGUID and UnitGUID("player") or nil, counts = {}, names = 0,
		total = 0, other = 0 }
end

local function ObserveSummons()
	if not recording then return end
	local parts, groups, totems, total = {}, {}, {}, nil
	if type(AZS_GetSummonGroups) == "function" then
		local ok, rows, count = pcall(AZS_GetSummonGroups)
		if ok and type(rows) == "table" then
			total = tonumber(count)
			for i = 1, math.min(table.getn(rows), MAX_SUMMON_ROWS) do
				local g = rows[i]
				groups[i] = { key = g.key, kind = g.kind, count = g.count, permanent = g.permanent, temporary = g.temporary,
					remaining = Round(tonumber(g.remaining)) }
				table.insert(parts, tostring(g.key) .. ":" .. tostring(g.count) .. ":" .. tostring(g.permanent))
			end
		end
	end
	table.insert(parts, "/")
	if type(AZS_GetTotems) == "function" then
		local ok, rows = pcall(AZS_GetTotems)
		if ok and type(rows) == "table" then
			for i = 1, math.min(table.getn(rows), MAX_SUMMON_ROWS) do
				local row = rows[i]
				totems[i] = { key = row.key, spell = tonumber(row.spell), count = tonumber(row.count), cap = tonumber(row.cap),
					duration = tonumber(row.duration), remaining = Round(tonumber(row.remaining)) }
				table.insert(parts, tostring(row.key) .. ":" .. tostring(row.count) .. ":" .. tostring(row.cap))
			end
		end
	end
	local runTime, phase = RunClock()
	ObserveNative("summons", table.concat(parts, "|"), "summon_state",
		{ total = total, groups = groups, totems = totems, runTime = Round(runTime), phase = phase })
end

if AZS and type(AZS.On) == "function" then
	nativeSpellTips = true
	AZS.On("AZSSPELLTIP", function(msg)
		if not recording or type(msg) ~= "string" then return end
		local key, value = string.match(msg, "^key=([^;]+);text=(.*)$")
		if key then
			local revision, rank
			if SurvivorUI_RebornDamage then revision, rank = SurvivorUI_RebornDamage.TipContext(key) end
			ObserveNative("spell:" .. key, tostring(revision).."|"..value, "native_spell_tip",
				{ key = key, text = value, revision = revision, rank = rank })
		end
	end)
	AZS.On("AZSCARDS", function()
		local hand = AZS_CARDS
		if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.Offer(hand) end
		if not recording or type(hand) ~= "table" then return end
		local stats = AZS_RUNSTATS
		ObserveCaps("AZSCARDS")
		SurvivorUI_RebornRecord("card_offer", { hand = hand, stats = stats and {
			dmg = stats.dmg, buff = stats.buff, crit = stats.crit, critd = stats.critd,
		} })
	end)
	AZS.On("AZSCARDTIP", function(msg)
		if recording then SurvivorUI_RebornRecord("native_card_tip", { payload = msg }) end
	end)
	AZS.On("AZSGEAR", function(msg)
		if recording then ObserveNative("gear", msg, "native_gear", { source = "AZS_GEAR", rows = AZS_GEAR }) end
	end)
	AZS.On("AZS", function()
		local stats = AZS_STATS
		if not recording or type(stats) ~= "table" or stats.gdmg == nil then return end
		ObserveNative("gear_damage", tostring(stats.gdmg).."|"..tostring(stats.dmg), "native_gear_damage",
			{ gdmg = stats.gdmg, dmg = stats.dmg })
	end)
	AZS.On("AZSREVIVE", function()
		if not recording or type(AZS_REVIVE) ~= "table" then return end
		local down, out = AZS_REVIVE.down, AZS_REVIVE.out
		ObserveNative("revive", tostring(down).."|"..tostring(out), "native_revive", { down = down, out = out })
	end)
	AZS.On("AZSEND", function()
		if not recording or type(AZS_END) ~= "table" then return end
		SurvivorUI_RebornRecord("native_end", { result = AZS_END.result, time = AZS_END.t, endless = AZS_END.endl,
			level = tonumber(AZS_END.lvl), txp = tonumber(AZS_END.txp) })
	end)
	AZS.On("AZSSTATS", ObserveStats)
	AZS.On("AZSCAPS", function() ObserveCaps("AZSCAPS") end)
	AZS.On("AZSRUN", function()
		ObserveLevel()
		CensusTick()
	end)
	AZS.On("AZSBUFFS", function() ObserveBuffEdges("AZS_BUFFS", AZS_BUFFS, "spell") end)
	AZS.On("AZSPLAYERBUFFS", function() ObserveBuffEdges("AZS_PLAYER_BUFFS", AZS_PLAYER_BUFFS, "key") end)
	AZS.On("AZSSPELLS", function() ObserveCooldowns("AZS_SPELLS", AZS_SPELLS) end)
	AZS.On("AZSTIMERS", function() ObserveCooldowns("AZS_TIMERS", AZS_TIMERS) end)
	AZS.On("AZSPETS", ObserveSummons)
	AZS.On("AZSDEBUFFS", ObserveBossDebuffs)
	AZS.On("AZSTOTEMS", ObserveSummons)
	AZS.On("AZSHEX", function(msg)
		if recording then ObserveNative("hex", msg, "native_hex", { rows = AZS_HEXES }) end
	end)
	AZS.On("AZSHELLO", function()
		if not recording or not session then return end
		StampGameBuild(session)
		ObserveNative("hello", tostring(AZS.ServerProto) .. "|" .. tostring(AZS.ServerBuild), "native_hello",
			{ proto = AZS.ServerProto, build = AZS.ServerBuild, interfaceProto = AZS.PROTO })
	end)
	AZS.On("AZSLAIRS", ObserveGuardianLairs)
	local function ObserveRift()
		if not SurvivorUI_RebornRiftBosses then return end
		if SurvivorUI_RebornCheckRun then SurvivorUI_RebornCheckRun() end
		SurvivorUI_RebornRiftBosses()
	end
	AZS.On("AZSUNITS", ObserveRift)
	AZS.On("AZSRIFT", ObserveRift)
end

if hooksecurefunc and SendAddonMessage then
	hooksecurefunc("SendAddonMessage", function(prefix, command)
		if prefix ~= "AZSCMD" or type(command) ~= "string" then return end
		local hand = AZS_CARDS
		if type(hand) ~= "table" or (hand.kind ~= "spell" and hand.kind ~= "jewel") then return end
		local action, index = string.match(command, "^(%a+) (%d+)$")
		if action == "pick" or action == "banish" or command == "reroll" or command == "skip" then
			index = tonumber(index)
			if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.Action(hand, action or command, index) end
			if recording then
				SurvivorUI_RebornRecord("card_action", { action = action or command, index = index, kind = hand.kind,
					remainingBanishes = hand.bn, remainingRerolls = hand.rr })
			end
			if action == "pick" and SurvivorUI_RebornDamage then
				SurvivorUI_RebornDamage.CardPick(hand, hand.cards and hand.cards[index])
			end
			if recording and action == "pick" and SurvivorUI_RebornAnalysis then
				pcall(SurvivorUI_RebornAnalysis.RecordPick, hand, index)
			end
		end
	end)
end

function SurvivorUI_RebornRecordInitialize()
	InitializeDiagnostics()
end

function SurvivorUI_RebornRecordAuto(enabled)
	SurvivorUIDB = SurvivorUIDB or {}
	SurvivorUIDB.rebornRecordAuto = enabled == true
	local stopped = false
	if enabled and not recording then
		SurvivorUI_RebornRecordStart()
	elseif not enabled and recording then
		SurvivorUI_RebornRecordStop()
		stopped = true
	end
	return SurvivorUIDB.rebornRecordAuto, stopped
end

-- Initialization runs on addon/game init events (SavedVariables
-- are available by then), with the bounded OnUpdate fallback above.
if timer and timer.RegisterEvent then
	timer:RegisterEvent("ADDON_LOADED")
	timer:RegisterEvent("PLAYER_LOGIN")
	timer:RegisterEvent("PLAYER_ENTERING_WORLD")
	timer:RegisterEvent("PLAYER_LOGOUT")
	local prior = timer.GetScript and timer:GetScript("OnEvent") or nil
	timer:SetScript("OnEvent", function(self, event, arg1)
		if event == "ADDON_LOADED" and arg1 == "SurvivorUI" then
			InitializeDiagnostics()
		elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
			InitializeDiagnostics()
		elseif event == "PLAYER_LOGOUT" and recording then
			SurvivorUI_RebornRecordStop()
		end
		if prior then prior(self, event, arg1) end
	end)
end
