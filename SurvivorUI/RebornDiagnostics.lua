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
	boss_unit = true, boss_transition = true, card_offer = true, card_action = true,
	analysis_pick_before = true, analysis_pick_result = true,
	progression_choice = true,
	damage_context = true, native_spell_tip = true, native_gear = true, native_armor = true,
	native_revive = true, native_end = true, native_hello = true, native_loot = true, native_end_item = true,
	native_stats = true, card_caps = true, level_up = true, native_card_tip = true, perf_report = true,
}
-- Frequent observations that no calibration depends on. In the last segment
-- they stop at 80% of the budget so selections, sheets, descriptions,
-- scheduling edges and research windows keep the room.
local BULK = {
	guardian_lairs = true, abilities_request = true, racial_cooldown = true, buff_observation = true,
	extra_button = true, gear_analyzer = true, reset_watchers = true, native_gear_damage = true, native_hex = true,
}

-- Character sheet fields (AZSSTATS, whole percent) that calibrate damage,
-- cooldown, extra-cast, damage-over-time, coverage, Luck and experience models.
local STAT_FIELDS = { "dmg", "buff", "crit", "critd", "cdr", "echo", "double", "dot", "area", "tgt", "luck", "xp" }
-- AZSBUFFS `left` arrives in whole seconds and AZS_GetRunTime interpolates
-- between lines, so an expiry must move by more than this to be a refresh.
local EXPIRY_TOLERANCE = 1.5
-- Cooldown-start edges are kept for long cooldowns only: Metamorphosis
-- (24.9 s) and Demonic Empowerment (22 s) in Session 037 qualify, while
-- per-second attack spells would add an edge every few seconds.
local COOLDOWN_EDGE_MIN = 10
local MAX_EDGES = 16
local MAX_SUMMON_ROWS = 16
local SUMMON_RUN_EDGES = 600
-- Combat text research (opt-in). The native ring keeps 512 hits for at most
-- 3 s. Two 256-hit pages a drain, every second, or every 0.5 s while a window
-- is open or the feed is dense, keep up with about 1,000 hits a second; the
-- slow interval alone survives a sudden rise to 512 a second. Fast mode holds
-- for FAST_HOLD client seconds after a drain read more than FAST_RATE hits a
-- second (a quarter of the slow capacity), left hits unread or met a gap.
local COMBAT_PAGE, COMBAT_PAGES = 256, 2
local DRAIN_SLOW, DRAIN_FAST, FAST_HOLD, FAST_RATE = 1, 0.5, 10, 128
-- Local ring of recent hits for the half before an edge: 8.5 s at 600 hits a second.
local COMBAT_RING = 5120
-- Windows are run seconds before and after an edge. One opens at most once per
-- COMBAT_SPACING run seconds, or RESEARCH_SPACING after a research edge
-- (Demonic Knowledge rank, Metamorphosis or Demonic Empowerment), and at most
-- COMBAT_BUDGET times in any COMBAT_BUDGET_SECONDS of run time: four a minute,
-- however long an Endless run lasts.
local COMBAT_WINDOW = 8
local COMBAT_SPACING, RESEARCH_SPACING, COMBAT_BUDGET, COMBAT_BUDGET_SECONDS = 20, 12, 20, 300
local COMBAT_SERIES, COMBAT_SOURCES, COMBAT_TARGETS, COMBAT_TRIGGERS, COMBAT_GAPS = 32, 15, 64, 8, 8
-- Gaps are kept for a whole window span (one per 0.5 s drain under sustained
-- overflow is 32 per 16 s), so a window's lost count stays exact; only the
-- first COMBAT_GAPS ranges are written.
local GAP_KEEP, GAP_SECONDS = 64, 2 * COMBAT_WINDOW + 1
-- Per series and half: summon blow times (24 cover a third-of-a-second beat
-- for 8 s), a non-critical amount sample, and the tick times of the first
-- four targets of Drain Life, Corruption and Curse of Agony (16 cover a
-- half-second tick for 8 s).
local COMBAT_TIMES, COMBAT_AMOUNTS, COMBAT_TICK_TARGETS, COMBAT_TICKS = 24, 3, 4, 16
local TICK_SPELLS = { [689] = true, [172] = true, [980] = true }
-- A multi-target blow arrives in one frame, so its hits share one runSeconds.
local BLOW_TOLERANCE = 0.005
local SERIES_FORMAT = "src,spell,periodic,hits,sum,crits,critSum,min,max,critMin,critMax,targets,blows,maxTargets,amounts"
-- Metamorphosis and Demonic Empowerment: whether their buffs exist as client
-- auras, and with what expiry, is unestablished (docs/research/combat-scheduling.md).
local AURA_SPELLS = { [47241] = true, [47193] = true }
local AURA_EVENTS = { SPELL_AURA_APPLIED = "applied", SPELL_AURA_REFRESH = "refresh", SPELL_AURA_REMOVED = "removed",
	SPELL_CAST_SUCCESS = "cast" }
local AURA_FORMAT, AURA_RUN_ROWS = "event,spell,src,dst,t,runTime,phase", 400
-- Raw cooldown samples for short cooldowns (research mode): casts and readies
-- of these keys while their cdmax is below COOLDOWN_EDGE_MIN, at most one per
-- key every SAMPLE_SPACING client seconds and SAMPLE_PER_CDMAX of each edge per
-- effective cooldown.
local SAMPLE_KEYS = { drain_life = 689, corruption = 172, curse_of_agony = 980, shadow_bolt = 686, searing_pain = 5676,
	immolate = 348, unstable_affliction = 30108, metamorphosis = 47241, demonic_empowerment = 47193 }
local SAMPLE_SPACING, SAMPLE_PER_CDMAX, SAMPLE_RUN_ROWS = 0.5, 8, 1200
-- cd arrives in tenths and the run clock interpolates between lines.
local CAST_TOLERANCE = 0.25
local CD_FORMAT = "key,edge,cd,cdmax,at,prev,t,runTime,phase,cast"
local BATCH_ROWS, BATCH_AGE = 32, 30
-- One combat log census per run while combat text is opted in: 60 seconds of
-- subevent counts for the hero's and pets' events, counts only.
local CENSUS_SECONDS, CENSUS_NAMES = 60, 32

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
local batches, pendingEdges = {}, {}
local sampleRun, sampleState, sampleRows
local summonRun, summonState
local auraFrame, auraRun, auraUnits, auraRows
local cooldownRun, cooldownSeen, skillCuts = nil, {}, {}
local ResearchBoundary, FlushBuffEdges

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

local function Round2(value)
	return value and math.floor(value * 100 + 0.5) / 100 or nil
end

-- Lua 5.1 writes numbers with %.14g; the same format keeps the compact rows
-- identical under the Lua 5.4 test runner.
local function Csv(values)
	for i = 1, table.getn(values) do
		if type(values[i]) == "number" then values[i] = string.format("%.14g", values[i]) end
	end
	return table.concat(values, ",")
end

-- Research rows are buffered per kind and recorded as one event of up to
-- BATCH_ROWS rows, or older rows after BATCH_AGE client seconds, a run change
-- or a boundary.
local function BatchFlush(kind)
	local batch = batches[kind]
	if not batch then return end
	batches[kind] = nil
	SurvivorUI_RebornRecord(kind, { format = batch.format, rows = batch.rows, run = batch.run,
		dropped = next(batch.dropped) and batch.dropped or nil })
end

local function Batch(kind, format)
	local run, batch = CurrentRunId(), batches[kind]
	if batch and batch.run ~= run then
		BatchFlush(kind)
		batch = nil
	end
	if not batch then
		batch = { format = format, rows = {}, dropped = {}, at = Now(), run = run }
		batches[kind] = batch
	end
	return batch
end

local function BatchAdd(kind, format, row)
	local batch = Batch(kind, format)
	table.insert(batch.rows, row)
	if table.getn(batch.rows) >= BATCH_ROWS then BatchFlush(kind) end
end

local function BatchDrop(kind, format, reason)
	local dropped = Batch(kind, format).dropped
	dropped[reason] = (dropped[reason] or 0) + 1
end

local function BatchFlushAll(age)
	for kind, batch in pairs(batches) do
		if not age or Now() - batch.at >= age then BatchFlush(kind) end
	end
end

local function CombatReset()
	local runTime = RunClock()
	combat = { head = 0, count = 0, t = {}, src = {}, code = {}, amount = {}, target = {},
		run = CurrentRunId(), since = runTime or 0, sinceAt = Now(), gaps = {}, nextDrain = 0, fastUntil = Now() + FAST_HOLD,
		opens = {},
		counters = { seen = 0, lost = 0, gaps = 0, backlog = 0, fast = 0, calls = 0, errors = 0, heals = 0, suppressed = 0,
			cut = 0, windows = 0 } }
end

-- A new run or a settlement starts the local ring over: the next window's
-- half before its edge never reaches back across it.
local function CombatRestart()
	combat.head, combat.count, combat.gaps, combat.opened, combat.opens = 0, 0, {}, nil, {}
	combat.run, combat.since, combat.sinceAt, combat.empowerAt = CurrentRunId(), RunClock() or 0, Now(), nil
end

local function NewHalf()
	return { hits = 0, kinds = 0, other = 0, otherSum = 0, heals = 0, rows = {} }
end

-- Window-local pseudonyms, stable across both halves of one window: 0 is the
-- hero, summons count up from 1 and targets from 1 in order of first sight.
local function Pseudonym(map, guid, cap, loss, field)
	local n = map[guid]
	if n then return n end
	if map.count >= cap then
		loss[field] = loss[field] + 1
		return "x"
	end
	map.count = map.count + 1
	map[guid] = map.count
	return map.count
end

local function Accumulate(window, half, guid, spell, amount, crit, periodic, anchor, t)
	local loss = window.loss
	local src = guid and Pseudonym(window.sources, guid, COMBAT_SOURCES, loss, "sources") or 0
	local target = anchor and Pseudonym(window.targets, anchor, COMBAT_TARGETS, loss, "targets") or "x"
	half.hits = half.hits + 1
	local key = spell * 2 + (periodic and 1 or 0)
	local bySource = half.rows[src]
	if not bySource then
		bySource = {}
		half.rows[src] = bySource
	end
	local row = bySource[key]
	if not row then
		if half.kinds >= COMBAT_SERIES then
			half.other, half.otherSum, loss.series = half.other + 1, half.otherSum + amount, loss.series + 1
			return
		end
		half.kinds = half.kinds + 1
		row = { src = src, spell = spell, periodic = periodic, n = 0, sum = 0, crits = 0, critSum = 0, targets = {},
			targetCount = 0, blows = 0, blow = 0, maxBlow = 0, amounts = {},
			times = src ~= 0 and {} or nil, counts = src ~= 0 and {} or nil,
			ticks = src == 0 and periodic and TICK_SPELLS[spell] and { count = 0 } or nil }
		bySource[key] = row
	end
	row.n, row.sum = row.n + 1, row.sum + amount
	if crit then
		row.crits, row.critSum = row.crits + 1, row.critSum + amount
		if not row.critMin or amount < row.critMin then row.critMin = amount end
		if not row.critMax or amount > row.critMax then row.critMax = amount end
	else
		if not row.min or amount < row.min then row.min = amount end
		if not row.max or amount > row.max then row.max = amount end
		if table.getn(row.amounts) < COMBAT_AMOUNTS then table.insert(row.amounts, amount) end
	end
	if target ~= "x" and not row.targets[target] then
		row.targets[target], row.targetCount = true, row.targetCount + 1
	end
	local same = row.last and math.abs(t - row.last) < BLOW_TOLERANCE
	if same then
		row.blow = row.blow + 1
	else
		row.blows, row.blow, row.last = row.blows + 1, 1, t
	end
	if row.blow > row.maxBlow then row.maxBlow = row.blow end
	local dt = t - window.at
	if row.times then
		if same and row.timed then
			row.counts[table.getn(row.counts)] = row.blow
		elseif not same then
			row.timed = table.getn(row.times) < COMBAT_TIMES
			if row.timed then
				table.insert(row.times, dt)
				table.insert(row.counts, 1)
			else
				loss.times = loss.times + 1
			end
		end
	elseif row.ticks and target ~= "x" then
		local list = row.ticks[target]
		if not list and row.ticks.count < COMBAT_TICK_TARGETS then
			list = {}
			row.ticks[target], row.ticks.count = list, row.ticks.count + 1
		end
		if not list then
			loss.omitted = loss.omitted + 1
		elseif table.getn(list) < COMBAT_TICKS then
			table.insert(list, dt)
		else
			loss.times = loss.times + 1
		end
	end
end

local function Times(list, counts)
	if not counts then table.sort(list) end
	local parts = {}
	for i = 1, table.getn(list) do
		parts[i] = string.format("%.2f", list[i])
		if counts and counts[i] > 1 then parts[i] = parts[i] .. "/" .. counts[i] end
	end
	return table.concat(parts, " ")
end

local function EncodeHalf(half, from, to)
	local series, times, ticks = {}, {}, {}
	for _, bySource in pairs(half.rows) do
		for _, row in pairs(bySource) do
			local spell = row.spell == 0 and "melee" or row.spell
			local id = Csv({ row.src, spell, row.periodic and 1 or 0 })
			table.insert(series, id .. "," .. Csv({ row.n, row.sum, row.crits, row.critSum, row.min or "", row.max or "",
				row.critMin or "", row.critMax or "", row.targetCount, row.blows, row.maxBlow, table.concat(row.amounts, " ") }))
			if row.times and row.times[1] then
				-- Blow counts follow the arrival order, which sorting would break;
				-- the before half arrives newest first.
				if row.times[2] and row.times[1] > row.times[2] then
					local n = table.getn(row.times)
					for i = 1, math.floor(n / 2) do
						row.times[i], row.times[n + 1 - i] = row.times[n + 1 - i], row.times[i]
						row.counts[i], row.counts[n + 1 - i] = row.counts[n + 1 - i], row.counts[i]
					end
				end
				table.insert(times, id .. ":" .. Times(row.times, row.counts))
			elseif row.ticks then
				for target, list in pairs(row.ticks) do
					if target ~= "count" then table.insert(ticks, id .. "," .. target .. ":" .. Times(list)) end
				end
			end
		end
	end
	table.sort(series)
	table.sort(times)
	table.sort(ticks)
	return { from = Round2(from), to = Round2(to), hits = half.hits, series = series, times = times[1] and times or nil,
		ticks = ticks[1] and ticks or nil, other = half.other > 0 and half.other or nil,
		otherSum = half.other > 0 and half.otherSum or nil, heals = half.heals > 0 and half.heals or nil }
end

local function CombatContext()
	local context = { summons = type(AZS_PETS) == "table" and table.getn(AZS_PETS) or nil }
	for _, row in ipairs(type(AZS_BUFFS) == "table" and AZS_BUFFS or {}) do
		if type(row) == "table" and tonumber(row.spell) == 47241 then context.meta = tonumber(row.left) end
	end
	for _, row in ipairs(type(AZS_SPELLS) == "table" and AZS_SPELLS or {}) do
		if type(row) == "table" and row.key == "demonic_knowledge" then context.dk = tonumber(row.rank) end
	end
	if combat.empowerAt then context.deAgo = Round2(Now() - sessionStart - combat.empowerAt) end
	return context
end

-- Completeness of a window over what was actually observed. Missing hits are
-- never zero damage: native gaps keep their lost count and the run-clock range
-- between the hits around them, so an interval across a gap can be discarded.
local function CombatRecord(window, to, cut)
	local loss, reasons, before = window.loss, {}, window.before
	local from = window.from
	if window.ring then table.insert(reasons, "ring") elseif from > window.at - COMBAT_WINDOW + 0.05 then
		table.insert(reasons, "start")
	end
	if cut then table.insert(reasons, "cut:" .. cut) end
	local gaps, lost, gapCount = {}, 0, 0
	for _, gap in ipairs(combat.gaps) do
		local gapFrom, gapTo = gap.from or combat.since, gap.to or to
		if gapTo > from and gapFrom < to then
			lost, gapCount = lost + (gap.lost or 0), gapCount + 1
			if gapCount <= COMBAT_GAPS then
				table.insert(gaps, Csv({ Round2(gapFrom - window.at), Round2(gapTo - window.at), gap.lost or "" }))
			end
		end
	end
	if gaps[1] then table.insert(reasons, "gap") end
	if window.gapsDropped then
		lost = nil
		table.insert(reasons, "gaps_dropped")
	end
	if window.behind then table.insert(reasons, "backlog") end
	for _, field in ipairs({ "series", "sources", "targets" }) do
		if loss[field] > 0 then table.insert(reasons, field) end
	end
	local errors = combat.counters.errors - window.errors
	if errors > 0 then table.insert(reasons, "errors") end
	local observed = before.hits + window.after.hits
	local status = (errors > 0 or to - window.at < COMBAT_WINDOW / 4 or window.at - from < COMBAT_WINDOW / 4
		or (lost or math.huge) > observed) and "unsuitable" or reasons[1] and "partial" or "complete"
	loss.lost, loss.gaps, loss.errors = lost ~= 0 and lost or nil, gaps[1] and gaps or nil, errors > 0 and errors or nil
	loss.gapCount = gapCount > COMBAT_GAPS and gapCount or nil
	for field, value in pairs(loss) do
		if value == 0 then loss[field] = nil end
	end
	SurvivorUI_RebornRecord("combat_window", {
		trigger = window.trigger, triggerSeq = window.seq, triggers = window.triggers[1] and window.triggers or nil,
		run = window.run, runTime = Round2(window.at), window = COMBAT_WINDOW, format = SERIES_FORMAT,
		status = status, reasons = reasons[1] and reasons or nil, sources = window.sources.count, targets = window.targets.count,
		before = EncodeHalf(before, from, window.at), after = EncodeHalf(window.after, window.at, to),
		loss = next(loss) and loss or nil, context = window.context, counters = combat.counters,
	})
end

-- A cut (stop, run change, settlement, segment or research off) ends the half
-- after the edge where observation ended, never at its planned end.
local function CombatFinalize(cut)
	local window = combat and combat.window
	if not window then return end
	combat.window = nil
	if cut then combat.counters.cut = combat.counters.cut + 1 end
	CombatRecord(window, cut and math.max(window.at, math.min(window.closeAt, combat.drainRun or window.at))
		or window.closeAt, cut)
end

local function CombatStore(ev, hero, window)
	local t, amount = tonumber(ev.runSeconds), tonumber(ev.amount)
	if ev.kind == "heal" then
		combat.counters.heals = combat.counters.heals + 1
		if window and t and t > window.at then window.after.heals = window.after.heals + 1 end
		return
	end
	if ev.kind ~= "damage" or not t or not amount or (tonumber(ev.at) or combat.sinceAt) < combat.sinceAt then return end
	combat.counters.seen = combat.counters.seen + 1
	local slot = combat.head == COMBAT_RING and 1 or combat.head + 1
	local spell = tonumber(ev.spellId) or 0
	local guid = ev.sourceGuid ~= hero and ev.sourceGuid or false
	local crit, periodic = ev.critical == true, ev.periodic == true
	combat.head, combat.count = slot, combat.count + 1
	combat.t[slot], combat.src[slot], combat.amount[slot], combat.target[slot] = t, guid, amount, ev.anchorId or false
	combat.code[slot] = spell * 4 + (periodic and 2 or 0) + (crit and 1 or 0)
	combat.lastT = t
	if window and t > window.at and t <= window.closeAt then
		Accumulate(window, window.after, guid or nil, spell, amount, crit, periodic, ev.anchorId, t)
	end
end

-- Reads the native combat text ring with this recorder's own cursor. The
-- native GetEvents only reads its ring and returns copies, so other readers
-- and their cursors are unaffected. Event sequence numbers make every native
-- gap's lost count exact.
local function CombatDrain()
	-- A boundary sets closing around its flush; clear it here too, so an error
	-- inside that flush cannot suppress every later window.
	combat.closing = nil
	if type(AZS_GetCombatTextEvents) ~= "function" then return end
	if combat.run ~= CurrentRunId() then
		CombatFinalize("run")
		CombatRestart()
	end
	local counters, hero, now = combat.counters, UnitGUID and UnitGUID("player"), Now()
	local read = 0
	for page = 1, COMBAT_PAGES do
		counters.calls = counters.calls + 1
		local ok, result = pcall(AZS_GetCombatTextEvents, combat.cursor, COMBAT_PAGE)
		if not ok or type(result) ~= "table" then
			counters.errors = counters.errors + 1
			return
		end
		local events = type(result.events) == "table" and result.events or {}
		if result.gap then
			local after = combat.cursor and tonumber(string.match(combat.cursor, "^ct:(%d+)$"))
			local first = events[1] and tonumber(events[1].seq)
				or tonumber(string.match(tostring(result.cursor), "^ct:(%d+)$"))
			local lost = after and first and first - after - (events[1] and 1 or 0) or nil
			counters.gaps, counters.lost = counters.gaps + 1, counters.lost + (lost or 0)
			table.insert(combat.gaps, { from = combat.lastT, to = events[1] and tonumber(events[1].runSeconds) or RunClock(),
				lost = lost, behind = combat.behind })
			local keepFrom = (RunClock() or 0) - GAP_SECONDS
			while combat.gaps[1] and (combat.gaps[1].to or keepFrom) < keepFrom do table.remove(combat.gaps, 1) end
			if table.getn(combat.gaps) > GAP_KEEP then
				table.remove(combat.gaps, 1)
				if combat.window then combat.window.gapsDropped = true end
			end
			combat.fastUntil = now + FAST_HOLD
		end
		combat.cursor = result.cursor or combat.cursor
		local window = combat.window
		for i = 1, table.getn(events) do CombatStore(events[i], hero, window) end
		read = read + table.getn(events)
		combat.behind = result.hasMore == true
		if not combat.behind then break end
		if page == COMBAT_PAGES then
			counters.backlog = counters.backlog + 1
			combat.fastUntil = now + FAST_HOLD
		end
	end
	if combat.drainedAt and read > FAST_RATE * math.max(now - combat.drainedAt, DRAIN_FAST) then
		combat.fastUntil = now + FAST_HOLD
	end
	combat.drainedAt, combat.drainRun = now, RunClock()
end

-- Closes a window once the run clock passed its end and the native reader
-- has caught up, or two slow intervals later with a backlog reason.
local function CombatClose()
	local window = combat.window
	if not window then return end
	local runTime = RunClock()
	if not runTime or runTime < window.closeAt or (combat.behind and runTime < window.closeAt + 2 * DRAIN_SLOW) then return end
	combat.window, window.behind = nil, combat.behind
	CombatRecord(window, window.closeAt)
end

local function CombatEdge(trigger, seq, research)
	if not combatEnabled or combat.closing or type(AZS_GetCombatTextEvents) ~= "function" then return end
	CombatDrain()
	CombatClose()
	local runTime = RunClock()
	if not runTime then return end
	local window = combat.window
	if window then
		if table.getn(window.triggers) < COMBAT_TRIGGERS then
			table.insert(window.triggers, trigger .. "@" .. Csv({ Round2(runTime - window.at) }) .. "#" .. tostring(seq or ""))
		end
		return
	end
	while combat.opens[1] and runTime - combat.opens[1] >= COMBAT_BUDGET_SECONDS do table.remove(combat.opens, 1) end
	if (combat.opened and runTime - combat.opened < (research and RESEARCH_SPACING or COMBAT_SPACING))
		or table.getn(combat.opens) >= COMBAT_BUDGET then
		combat.counters.suppressed = combat.counters.suppressed + 1
		return
	end
	window = { run = combat.run, at = runTime, closeAt = runTime + COMBAT_WINDOW, trigger = trigger, seq = seq,
		triggers = {}, sources = { count = 0 }, targets = { count = 0 }, before = NewHalf(), after = NewHalf(),
		loss = { series = 0, sources = 0, targets = 0, times = 0, omitted = 0 }, errors = combat.counters.errors,
		context = CombatContext() }
	local index, oldest, reached = combat.head, nil, false
	for _ = 1, math.min(combat.count, COMBAT_RING) do
		local t = combat.t[index]
		if t <= runTime - COMBAT_WINDOW then
			reached = true
			break
		end
		if t <= runTime then
			oldest = t
			local code = combat.code[index]
			Accumulate(window, window.before, combat.src[index] or nil, math.floor(code / 4), combat.amount[index],
				code % 2 == 1, math.floor(code / 2) % 2 == 1, combat.target[index] or nil, t)
		end
		index = index == 1 and COMBAT_RING or index - 1
	end
	window.ring = not reached and combat.count > COMBAT_RING or nil
	window.from = reached and runTime - COMBAT_WINDOW or window.ring and oldest
		or math.max(runTime - COMBAT_WINDOW, math.min(combat.since, runTime))
	combat.opened = runTime
	table.insert(combat.opens, runTime)
	combat.counters.windows = combat.counters.windows + 1
	combat.window = window
end

local RESEARCH_TRIGGER = { [47241] = true, [47193] = true, metamorphosis = true, demonic_empowerment = true }

local function CombatTrigger(eventType, data)
	if eventType == "card_action" then
		return data.action == "pick" and "pick" or nil
	elseif eventType == "rank_change" then
		return "rank:" .. tostring(data.key), data.key == "demonic_knowledge"
	elseif (eventType == "effect_edge" or eventType == "damage_context") and type(data.edges) == "table" then
		local first
		for _, edge in ipairs(data.edges) do
			if edge.edge ~= "present" then
				local id = edge.spell or edge.key or edge.name
				local label = edge.edge .. ":" .. tostring(id)
				if RESEARCH_TRIGGER[id] then return label, true end
				first = first or label
			end
		end
		return first, false
	end
end

-- Short-cooldown cast and ready samples. A cast is a cd above the previous
-- line's cd less the run seconds since: a pause or choice hold stops the run
-- clock, so a held or frozen cd can never pass for a cast. The cast estimate
-- stays on the client clock, where AZS_SPELLS cd counts from AZS_SPELLS_AT.
local function SampleSpells(rows)
	if not (recording and combatEnabled) or type(rows) ~= "table" then return end
	local run = CurrentRunId()
	if sampleRun ~= run then sampleRun, sampleState, sampleRows = run, {}, 0 end
	local runTime, phase = RunClock()
	if not runTime then return end
	local now = Now() - sessionStart
	local at = (tonumber(AZS_SPELLS_AT) or Now()) - sessionStart
	for _, row in ipairs(rows) do
		local key = type(row) == "table" and row.key
		local spell, cd, cdmax = SAMPLE_KEYS[key], key and tonumber(row.cd), key and tonumber(row.cdmax)
		if spell and cd and cdmax then
			local prior, edge = sampleState[key], nil
			if prior and cdmax < COOLDOWN_EDGE_MIN then
				if cd > math.max(0, prior.cd - math.max(0, runTime - prior.runTime)) + CAST_TOLERANCE then
					edge = "cast"
				elseif cd == 0 and prior.cd > 0 then
					edge = "ready"
				end
			end
			prior = prior or { counts = {} }
			if edge then
				local counts = prior.counts[cdmax] or { cast = 0, ready = 0 }
				prior.counts[cdmax] = counts
				if edge == "cast" and key == "demonic_empowerment" then combat.empowerAt = at + cd - cdmax end
				if prior.sampled and now - prior.sampled < SAMPLE_SPACING then
					BatchDrop("spell_cd", CD_FORMAT, "spacing")
				elseif counts[edge] >= SAMPLE_PER_CDMAX or sampleRows >= SAMPLE_RUN_ROWS then
					BatchDrop("spell_cd", CD_FORMAT, "cap")
				else
					local cast = edge == "cast" and at + cd - cdmax or nil
					counts[edge], sampleRows, prior.sampled = counts[edge] + 1, sampleRows + 1, now
					BatchAdd("spell_cd", CD_FORMAT, Csv({ key, edge, cd, cdmax, Round2(at), Round2(prior.at) or "", Round2(now),
						Round2(runTime), phase or "", Round2(cast) or "" }))
					if cast and RESEARCH_TRIGGER[key] then CombatEdge("cast:" .. spell, nil, true) end
				end
			end
			prior.cd, prior.runTime, prior.at = cd, runTime, at
			sampleState[key] = prior
		end
	end
end

-- Run-local pseudonyms for combat log units: 0 is the hero, then 1, 2, ...
-- in order of first sight, with "m" for the "mine" affiliation flag.
local function AuraUnit(guid, flags)
	if type(guid) ~= "string" or guid == "" then return "" end
	if guid == (UnitGUID and UnitGUID("player")) then return 0 end
	local n = auraUnits[guid]
	if not n then
		auraUnits.count = auraUnits.count + 1
		n = auraUnits.count
		auraUnits[guid] = n
	end
	local mine = bit and bit.band and tonumber(flags) and bit.band(tonumber(flags), 1) == 1
	return mine and n .. "m" or n
end

-- 3.3.5a OnEvent arguments: frame, event, then the combat log's timestamp,
-- subevent, source GUID, name and flags, destination GUID, name and flags,
-- and the spell ID. Observed aura and cast events of Metamorphosis and
-- Demonic Empowerment, as distinct from casts estimated from cooldowns.
local function AuraEvent(_, _, _, subevent, sourceGuid, _, sourceFlags, destGuid, _, destFlags, spellId)
	local edge = AURA_EVENTS[subevent]
	local spell = edge and tonumber(spellId)
	if not (spell and AURA_SPELLS[spell] and recording and combatEnabled) then return end
	local run = CurrentRunId()
	if auraRun ~= run then auraRun, auraUnits, auraRows = run, { count = 0 }, 0 end
	if auraRows >= AURA_RUN_ROWS then return BatchDrop("aura_log", AURA_FORMAT, "cap") end
	auraRows = auraRows + 1
	local runTime, phase = RunClock()
	BatchAdd("aura_log", AURA_FORMAT, Csv({ edge, spell, AuraUnit(sourceGuid, sourceFlags), AuraUnit(destGuid, destFlags),
		Round2(Now() - sessionStart), Round2(runTime) or "", phase or "" }))
	if edge ~= "removed" then CombatEdge("aura:" .. spell .. ":" .. edge, nil, true) end
end

local function AuraLogSync()
	local on = recording and combatEnabled and CreateFrame ~= nil
	if on and not auraFrame then
		auraFrame = CreateFrame("Frame")
		auraFrame:SetScript("OnEvent", AuraEvent)
	end
	if not auraFrame then return end
	if on then
		auraFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	else
		auraFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	end
end

-- Same grammar as RebornDamage's intervalPatterns; keep the two in step.
local INTERVAL_PATTERNS = { "每([%d.]+)秒施放一次。?%s*$", "[Ee]very ([%d.]+) sec" }

local function SkillCuts()
	local run = CurrentRunId()
	if skillCuts.run ~= run then skillCuts = { run = run } end
	return skillCuts
end

-- The cumulative skill-local cooldown line (`c`) of an offered spell card:
-- its current total in the offer, the offered total once picked.
local function NoteSkillCut(card, picked)
	local model = SurvivorUI_RebornAnalysisModel
	if type(card) ~= "table" or not card.key or not (model and model.Boosts) then return end
	for _, boost in ipairs(model.Boosts(card.lines) or {}) do
		if boost.code == "c" and boost.before and boost.after then
			SkillCuts()[card.key] = picked and (boost.after .. ":pick") or (boost.before .. ":offer")
		end
	end
end

-- Every effective cooldown change within a run, with the inputs a cooldown
-- floor analysis needs beside it. Base cooldowns stay in the private research.
local function CooldownChanges(rows)
	if type(rows) ~= "table" then return end
	local run = CurrentRunId()
	if cooldownRun ~= run then cooldownRun, cooldownSeen = run, {} end
	local changes = {}
	for _, row in ipairs(rows) do
		local key, cdmax = type(row) == "table" and row.key, type(row) == "table" and tonumber(row.cdmax)
		if key and cdmax and cdmax > 0 then
			local before = cooldownSeen[key]
			if before and before ~= cdmax then
				local text = type(AZS_SPELLTIPS) == "table" and AZS_SPELLTIPS[key] or row.text
				local interval
				for _, pattern in ipairs(INTERVAL_PATTERNS) do
					interval = interval or (type(text) == "string" and tonumber(string.match(text, pattern)))
				end
				table.insert(changes, Csv({ key, before, cdmax, interval or "", SkillCuts()[key] or "" }))
			end
			cooldownSeen[key] = cdmax
		end
	end
	if not changes[1] then return end
	local runTime, phase = RunClock()
	local caps, buffs, playerBuffs = type(AZS_CAPS) == "table" and AZS_CAPS or {}, {}, {}
	for _, row in ipairs(type(AZS_BUFFS) == "table" and AZS_BUFFS or {}) do
		if type(row) == "table" then table.insert(buffs, tostring(row.spell)) end
	end
	for _, row in ipairs(type(AZS_PLAYER_BUFFS) == "table" and AZS_PLAYER_BUFFS or {}) do
		if type(row) == "table" then table.insert(playerBuffs, tostring(row.key)) end
	end
	return { format = "key,from,to,interval,skill", changes = changes, runTime = Round2(runTime), phase = phase,
		cdr = type(AZS_RUNSTATS) == "table" and tonumber(AZS_RUNSTATS.cdr) or nil, capCdr = tonumber(caps.cdr),
		capHaste = tonumber(caps.haste), buffs = table.concat(buffs, " "), playerBuffs = table.concat(playerBuffs, " ") }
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
		-- The buff edges of the same native line join the forecast's buff
		-- signature: one event carries both the replay input and the timing.
		local source = data.event == "buffs" and "AZS_BUFFS" or data.event == "playerBuffs" and "AZS_PLAYER_BUFFS"
		local pending = source and pendingEdges[source]
		if pending and pending.at == Now() then
			pendingEdges[source] = nil
			data.edges, data.runTime, data.phase = pending.edges, pending.runTime, pending.phase
		end
	elseif eventType == "capture_note" and type(data) == "table" then
		if data.text == lastCaptureNote then
			return
		end
		lastCaptureNote = data.text
	elseif eventType == "abilities_update" and type(data) == "table" then
		data.cooldowns = CooldownChanges(data.normalized)
	elseif eventType == "run_transition" then
		ResearchBoundary("run")
	end
	local copied = CopyValue(data, 0)
	local size = EstimateSize(copied, 0)
	-- Keep a terminal reserve even when the last allowed segment fills.
	local share = TERMINAL[eventType] and 1 or (CRITICAL[eventType] and 0.95 or 0.9)
	if BULK[eventType] and (session.segment or 1) >= MAX_SEGMENTS then share = 0.8 end
	local byteLimit = math.floor(MAX_BYTES * share)
	local eventLimit = math.floor(MAX_EVENTS * share)
	local segmented
	if session.bytes + size > byteLimit or table.getn(session.events) >= eventLimit then
		if size > byteLimit or not ContinueSession() then
			session.truncated = true
			session.dropped[eventType] = (session.dropped[eventType] or 0) + 1
			return
		end
		segmented = true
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
	local seq = (session.seqBase or 0) + session.seq
	if segmented then ResearchBoundary("segment") end
	if combatEnabled and type(data) == "table" then
		local trigger, research = CombatTrigger(eventType, data)
		if trigger then CombatEdge(trigger, seq, research) end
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
	batches, pendingEdges = {}, {}
	sampleRun, summonRun, auraRun, cooldownRun, skillCuts = nil, nil, nil, nil, {}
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
	AuraLogSync()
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
	ResearchBoundary("stop")
	CensusClose()
	-- With the performance monitor running, its report rides with the session.
	local perf = SurvivorUI_Perf
	if perf and perf.on and perf.Report and pcall(perf.Report, false) and type(SurvivorUIDB) == "table"
		and type(SurvivorUIDB.perf) == "table" then
		SurvivorUI_RebornRecord("perf_report", SurvivorUIDB.perf)
	end
	SurvivorUI_RebornRecord("session_stop", {})
	pendingTooltips = {}
	pendingBuffs = {}
	session.status = session.truncated and "truncated" or "completed"
	session.endedAt = time and time() or nil
	recording = false
	AuraLogSync()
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
		if combatEnabled then ResearchBoundary("research_off") end
		combatEnabled = SurvivorUIDB.rebornRecordCombat
		CombatReset()
		AuraLogSync()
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
	AuraLogSync()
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

-- Frame pacing while recording, once a minute: the longest frame, frames of
-- a quarter second and of a whole second or more, and Lua memory. Session
-- 038's stutter and multi-second freezes left no timing evidence. GetTime
-- steps once a frame, so a gap between two updates is one frame's length.
local PACING_SECONDS, HITCH, STALL = 60, 0.25, 1
local pacing

-- Combat lines that arrive without their amount ("for 0"), counted per pacing
-- minute with the first three kept whole. In Session 038 numbers showed early
-- and turned to 0 while the demon damage bonus grew to 195,219,968%; the
-- counts date the change and the lines name the source.
local ZERO_SAMPLES = 3
function SurvivorUI_RebornZeroHit(line)
	if not (recording and pacing and pacing.session == session) then return end
	pacing.zeroHits = pacing.zeroHits + 1
	if pacing.zeroSamples < ZERO_SAMPLES then
		pacing.zeroSamples = pacing.zeroSamples + 1
		SurvivorUI_RebornRecord("zero_hit", { line = line, runTime = RunClock() and Round(RunClock()) })
	end
end

local function ObservePacing(now)
	if not pacing or pacing.session ~= session then
		pacing = { session = session, last = now, since = now, frames = 0, worst = 0, hitches = 0, stalls = 0,
			zeroHits = 0, zeroSamples = 0 }
		return
	end
	local gap = now - pacing.last
	pacing.last, pacing.frames = now, pacing.frames + 1
	if gap > pacing.worst then pacing.worst = gap end
	if gap >= HITCH then pacing.hitches = pacing.hitches + 1 end
	if gap >= STALL then pacing.stalls = pacing.stalls + 1 end
	if now - pacing.since < PACING_SECONDS then return end
	local runTime, phase = RunClock()
	SurvivorUI_RebornRecord("frame_pacing", { seconds = Round(now - pacing.since), frames = pacing.frames,
		worstMs = math.floor(1000 * pacing.worst + 0.5), hitches = pacing.hitches, stalls = pacing.stalls,
		memoryKb = gcinfo and math.floor(gcinfo()) or nil, runTime = runTime and Round(runTime), phase = phase,
		zeroHits = pacing.zeroHits > 0 and pacing.zeroHits or nil })
	pacing.since, pacing.frames, pacing.worst, pacing.hitches, pacing.stalls, pacing.zeroHits = now, 0, 0, 0, 0, 0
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
		ObservePacing(now)
		FlushBuffEdges(now)
		if combatEnabled and now >= combat.nextDrain then
			CombatDrain()
			CombatClose()
			local fast = combat.window ~= nil or now < combat.fastUntil
			if fast then combat.counters.fast = combat.counters.fast + 1 end
			combat.nextDrain = now + (fast and DRAIN_FAST or DRAIN_SLOW)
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
			BatchFlushAll(BATCH_AGE)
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

-- Item drops and the run's end (Reborn 0.8.6+). One local: this chunk is near Lua's 200-local limit.
local Loot = {}

-- Wire fields as sent: numbers, and strings cut to 240 bytes (an item's stats line is the longest).
function Loot.Scalars(fields)
	local out, count = {}, 0
	for key, value in pairs(fields or {}) do
		count = count + 1
		if count > 48 then break end
		if type(key) == "string" and type(value) == "number" then
			out[key] = value
		elseif type(key) == "string" and type(value) == "string" then
			out[key] = string.sub(value, 1, 240)
		end
	end
	return out
end

-- Where and when a drop happened, for the item-level and rarity research per zone and difficulty.
function Loot.Context()
	local zone, run = type(AZS_ZONE) == "table" and AZS_ZONE or {}, type(AZS_RUN) == "table" and AZS_RUN or {}
	local runTime = RunClock()
	return { zone = zone.zone, tier = tonumber(zone.dt), heroic = tonumber(zone.heroic), endless = tonumber(run.endless),
		level = tonumber(run.lvl), runTime = Round(runTime) }
end

-- AZSENDLOOT names the run's items; AZSENDITEM adds each one's level, slot, stats and power.
function Loot.End()
	if type(AZS_END_LOOT) ~= "table" then return nil end
	local rows = {}
	for index, entry in ipairs(AZS_END_LOOT) do
		if index > 32 then break end
		if type(entry) == "table" then
			local row = Loot.Scalars(entry)
			if type(entry.detail) == "table" then row.detail = Loot.Scalars(entry.detail) end
			table.insert(rows, row)
		end
	end
	return rows
end

-- AZSENDITEM is recorded on its own as well: the client does not say whether it precedes AZSEND.
function Loot.Listen(prefix, eventType)
	AZS.On(prefix, function(msg)
		if not recording or type(msg) ~= "string" or not AZS_Fields then return end
		local ok, fields = pcall(AZS_Fields, msg)
		if not ok or type(fields) ~= "table" then return end
		SurvivorUI_RebornRecord(eventType, { fields = Loot.Scalars(fields), context = Loot.Context() })
	end)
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

-- Buff edges wait for the forecast's damage_context of the same line (same
-- client frame) and are recorded alone when none came, or before newer ones.
function FlushBuffEdges(before)
	for source, pending in pairs(pendingEdges) do
		if not before or pending.at < before then
			pendingEdges[source] = nil
			RecordEdges(source, pending.edges, pending.runTime, pending.phase)
		end
	end
end

-- Stop, run change, settlement, segmentation and research off: an open window
-- is recorded as partial over what it observed, buffered rows are written,
-- and a run change or settlement starts the local ring over.
function ResearchBoundary(reason)
	local active = combat and combatEnabled
	if active then
		if reason ~= "run" and reason ~= "segment" then CombatDrain() end
		CombatFinalize(reason)
	end
	-- Edges flushed at a boundary must not open a window that the boundary cuts at once.
	if combat then combat.closing = true end
	FlushBuffEdges()
	if combat then combat.closing = nil end
	if active and (reason == "run" or reason == "end") then CombatRestart() end
	BatchFlushAll()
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
			local stacks, copies = tonumber(row.stacks) or 1, row.copies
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
			elseif copies ~= prior.copies then
				edge = "copies"
			end
			if edge and table.getn(edges) < MAX_EDGES then
				table.insert(edges, { edge = edge, [idField] = id, stacks = stacks, priorStacks = prior and prior.stacks or nil,
					copies = copies, left = expiry and runTime and Round(expiry - runTime) or nil, duration = tonumber(row.duration),
					auras = edge ~= "present" and idField == "spell" and AURA_SPELLS[tonumber(id)] and TrackedAuras() or nil })
			end
			prior = prior or {}
			prior.expiry, prior.stacks, prior.copies = expiry, stacks, copies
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
	if edges[1] and (source == "AZS_BUFFS" or source == "AZS_PLAYER_BUFFS") then
		if pendingEdges[source] then FlushBuffEdges() end
		pendingEdges[source] = { edges = edges, runTime = Round(runTime), phase = phase, at = Now() }
	else
		RecordEdges(source, edges, runTime, phase)
	end
end

-- A cooldown starts when its expiry on the run clock jumps forward: a pause
-- or choice hold stops that clock, so a held cd never looks like a restart.
-- AZSSPELLS rows carry `cd` seconds left of `cdmax`, counted on the client
-- clock from AZS_SPELLS_AT, so their cast estimate stays on the client clock
-- (session seconds, like `t`): converted to the run clock, a line read during
-- a hold would place the cast early by the time the cd ran while held.
-- AZSTIMERS rows (talent clocks) carry the run second `ready` of a `wait`, so
-- their estimate is on the run clock.
local function ObserveCooldowns(source, rows)
	if not recording or type(rows) ~= "table" then return end
	local runTime, phase = RunClock()
	if not runTime then return end
	local state, edges, spells = EffectState(source), {}, source == "AZS_SPELLS"
	local at = (tonumber(AZS_SPELLS_AT) or Now()) - sessionStart
	for _, row in ipairs(rows) do
		local id, expiry, duration, cast
		if type(row) == "table" and spells then
			id, duration, expiry = tonumber(row.spell), tonumber(row.cdmax), tonumber(row.cd)
			cast = expiry and duration and at + expiry - duration
			expiry = expiry and runTime + expiry
		elseif type(row) == "table" then
			id, duration, expiry = row.name, tonumber(row.wait), tonumber(row.ready)
			cast = expiry and duration and expiry - duration
		end
		if id ~= nil and expiry and duration and duration >= COOLDOWN_EDGE_MIN then
			local prior = state.rows[id]
			if prior and expiry > runTime and expiry > prior.expiry + EXPIRY_TOLERANCE then
				if table.getn(edges) < MAX_EDGES then
					table.insert(edges, { edge = "cooldown", [spells and "spell" or "name"] = id, key = spells and row.key or nil,
						kind = not spells and row.kind or nil, cd = Round(expiry - runTime), cdmax = duration,
						cast = Round2(cast), sinceLast = prior.cast and Round2(cast - prior.cast) or nil,
						hold = phase ~= "playing" or nil, auras = spells and AURA_SPELLS[id] and TrackedAuras() or nil })
				end
				prior.cast = cast
				if spells and row.key == "demonic_empowerment" and combat then combat.empowerAt = cast end
			end
			prior = prior or {}
			prior.expiry = expiry
			state.rows[id] = prior
		end
	end
	RecordEdges(source, edges, runTime, phase)
end

-- The hero's damage over time on bosses and lair guardians (AZSDEBUFFS), as
-- edges with run-local unit numbers. Opt-in with combat text: a boss fight
-- refreshes these every few seconds. A row has no caster: "the hero's" means a
-- spell the hero knows, so another hero's copy of the same spell in a group is
-- indistinguishable. `ends` is on the run clock; `secs` counts from the line
-- on the client clock and is the fallback for a server without `ends`.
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
	local rows, byKey = {}, {}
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
			local ends = tonumber(row.ends)
			ends = ends and ends >= 0 and ends or secs and secs >= 0 and runTime + secs or nil
			local key = unit .. ":" .. spell
			local copy = byKey[key]
			if copy then
				copy.copies = copy.copies + 1
				if ends and (not copy.ends or ends > copy.ends) then copy.ends = ends end
			else
				copy = { key = key, stacks = row.stacks, ends = ends, duration = row.duration, copies = 1 }
				byKey[key] = copy
				table.insert(rows, copy)
			end
		end
	end
	ObserveBuffEdges("AZS_DEBUFFS", rows, "key")
end

function CensusClose()
	if not census then return end
	if censusFrame then censusFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
	if recording then
		SurvivorUI_RebornRecord("combat_log_census", { seconds = Round(GetTime() - census.started), total = census.total,
			counts = census.counts, other = census.other, shapes = census.shapes[1] and census.shapes or nil })
	end
	census = nil
end

-- The argument layout of a few of the hero's damage events from the ninth
-- argument on (past the GUIDs and names): each one's type, and its value when
-- a number. Session 038's native feed saw no hit at all, and later in the run
-- its 1.12 chat lines read "for 0", as they do when the amount is missing.
local DAMAGE_SHAPES = { SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true }
local function Shape(subevent, ...)
	local parts = { subevent, "n=" .. select("#", ...) }
	for index = 9, math.min(select("#", ...), 20) do
		local value = select(index, ...)
		local kind = type(value)
		table.insert(parts, index .. ":" .. (kind == "number" and tostring(value) or kind == "boolean" and tostring(value)
			or kind == "nil" and "nil" or kind))
	end
	return table.concat(parts, " ")
end

-- 3.3.5a OnEvent arguments: frame, event, then the combat log's timestamp,
-- subevent, source GUID, source name and source flags.
local function CensusEvent(_, _, ...)
	if not census then return end
	if GetTime() - census.started >= CENSUS_SECONDS then return CensusClose() end
	local _, subevent, sourceGuid, _, sourceFlags = ...
	local mine = sourceGuid == census.hero or (bit and bit.band and tonumber(sourceFlags)
		and bit.band(tonumber(sourceFlags), 1) == 1)
	if not mine or type(subevent) ~= "string" then return end
	if DAMAGE_SHAPES[subevent] and table.getn(census.shapes) < 4 then table.insert(census.shapes, Shape(subevent, ...)) end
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
		total = 0, other = 0, shapes = {} }
end

-- Totems, and summon groups only where AZSPETS rows are not available: with
-- them, summon_edge carries every summon's key, kind, end and count.
local function ObserveSummons()
	if not recording then return end
	local parts, groups, totems, total = {}, {}, {}, nil
	if type(AZS_GetSummonGroups) == "function" and type(AZS_PETS) ~= "table" then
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

-- Per-summon changes from AZSPETS rows (`id, entry, key, kind, ends, dur`;
-- `ends` on the run clock, -1 for a summon that stays) with run-local summon
-- numbers: present, appear, temporary or permanent, extend (`ends` moved
-- later), and expire (gone at its end) or gone (earlier: killed, dismissed or
-- replaced; `replaced` when one of the same key appeared in the same line). A
-- remaining time that only counts down is never an edge.
local function ObserveSummonEdges()
	if not recording or type(AZS_PETS) ~= "table" then return end
	local run, runTime, phase = CurrentRunId(), RunClock()
	if summonRun ~= run then summonRun, summonState = run, { rows = {}, count = 0, edges = 0 } end
	local state, seen, edges, appeared, total, overflow = summonState, {}, {}, {}, 0, 0
	local function Add(edge)
		if table.getn(edges) < MAX_EDGES and state.edges < SUMMON_RUN_EDGES then
			state.edges = state.edges + 1
			table.insert(edges, edge)
		else
			overflow = overflow + 1
		end
	end
	for _, row in ipairs(AZS_PETS) do
		local id = type(row) == "table" and row.id
		if id ~= nil and id ~= "" and not seen[id] then
			seen[id], total = true, total + 1
			local ends, prior, edge = tonumber(row.ends) or -1, state.rows[id], nil
			if not prior then
				state.count = state.count + 1
				prior = { n = state.count, key = row.key, kind = row.kind, entry = tonumber(row.entry) }
				edge = state.primed and "appear" or "present"
				appeared[tostring(row.key)] = true
			elseif (prior.ends < 0) ~= (ends < 0) then
				edge = ends < 0 and "permanent" or "temporary"
			elseif ends >= 0 and ends > prior.ends + EXPIRY_TOLERANCE then
				edge = "extend"
			end
			prior.ends, prior.dur = ends, tonumber(row.dur)
			state.rows[id] = prior
			if edge then
				Add({ edge = edge, n = prior.n, key = prior.key, kind = prior.kind, entry = prior.entry, dur = prior.dur,
					ends = ends >= 0 and Round(ends) or nil, left = ends >= 0 and runTime and Round(ends - runTime) or nil })
			end
		end
	end
	for id, prior in pairs(state.rows) do
		if not seen[id] then
			local expired = prior.ends >= 0 and runTime and runTime >= prior.ends - EXPIRY_TOLERANCE
			Add({ edge = expired and "expire" or "gone", n = prior.n, key = prior.key, kind = prior.kind,
				expected = prior.ends >= 0 and runTime and Round(prior.ends - runTime) or nil,
				replaced = not expired and appeared[tostring(prior.key)] or nil })
			state.rows[id] = nil
		end
	end
	state.primed = true
	if edges[1] or overflow > 0 then
		SurvivorUI_RebornRecord("summon_edge", { runTime = Round(runTime), phase = phase, total = total, edges = edges,
			overflow = overflow > 0 and overflow or nil })
	end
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
		if hand.kind == "spell" then
			for _, card in ipairs(type(hand.cards) == "table" and hand.cards or {}) do NoteSkillCut(card) end
		end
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
		ResearchBoundary("end")
		SurvivorUI_RebornRecord("native_end", { result = AZS_END.result, time = AZS_END.t, endless = AZS_END.endl,
			level = tonumber(AZS_END.lvl), txp = tonumber(AZS_END.txp), fields = Loot.Scalars(AZS_END),
			loot = Loot.End(), context = Loot.Context() })
	end)
	Loot.Listen("AZSLOOT", "native_loot")
	Loot.Listen("AZSENDITEM", "native_end_item")
	AZS.On("AZSSTATS", ObserveStats)
	AZS.On("AZSCAPS", function() ObserveCaps("AZSCAPS") end)
	AZS.On("AZSRUN", function()
		ObserveLevel()
		CensusTick()
	end)
	AZS.On("AZSBUFFS", function() ObserveBuffEdges("AZS_BUFFS", AZS_BUFFS, "spell") end)
	AZS.On("AZSPLAYERBUFFS", function() ObserveBuffEdges("AZS_PLAYER_BUFFS", AZS_PLAYER_BUFFS, "key") end)
	AZS.On("AZSSPELLS", function()
		ObserveCooldowns("AZS_SPELLS", AZS_SPELLS)
		SampleSpells(AZS_SPELLS)
	end)
	AZS.On("AZSTIMERS", function() ObserveCooldowns("AZS_TIMERS", AZS_TIMERS) end)
	AZS.On("AZSPETS", function()
		ObserveSummons()
		ObserveSummonEdges()
	end)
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
				if action == "pick" and hand.kind == "spell" then NoteSkillCut(hand.cards and hand.cards[index], true) end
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
