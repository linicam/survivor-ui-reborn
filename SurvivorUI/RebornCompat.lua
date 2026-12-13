-- Survivor UI - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor UI (Reborn fork): Reborn compatibility layer.
--
-- What this file is for: AZ Reborn ships the original game's addon API on
-- top of its own server lines (AzerothSurvivorsAPI, ## Interface: 11200),
-- but several behaviours differ from the original game, and the original
-- SurvivorUI code assumes the original behaviour. This file is the one
-- place that knows about those differences. UI modules (Tracker, BuildList,
-- Jewelry) ask it questions; it never draws anything itself.
--
-- Verified against the official AZ Reborn Addon API
-- (https://azreborn.com/guides/addon-api, read 2026-11-25):
--   * AZS_RUN.nbs / nbm / nb / nbc / nbn / rift drive boss spawning.
--     nbm is "rift" (rift is 0-100; nb is then the latest minute, else -1)
--     or "time" (nb counts down). In Endless nbm is "time", nbn is empty
--     and left is -1. A missing field is missing, never 0; never derive a
--     rift percent from the run clock or from nb.
--   * AZS_ABILITIES is a *requested* snapshot (AZS_RequestAbilities() +
--     AZS.On("AZSABILITIES", ...)) of learned class abilities and selected
--     racials, *including passives*: { key, spell, rank, passive, kind,
--     cd, cdmax, name, icon, text }. kind is "class" or "racial", spell is
--     0 when there is no spell id. It starts empty, clears on AZSZONE /
--     reload, and no request is sent automatically.
--   * AZS_SPELLS ({ key, spell, rank, cd, cdmax }) keeps its action-bar
--     layout only: it is NOT the full learned-ability list.
--   * AZSGEAR updates the current AZS_GEAR rows. Native localized text
--     gives the per-item effects. Meter may report the effect amount as rank.
--   * AZS_STATS g* fields (ghp, gdmg, gcd, ...) are AGGREGATE jewelry
--     contributions, never per-item effects. They are reported as an
--     aggregate and never attributed to an individual piece.
--   * AZS_ZONE.run is the run id (azs:r<hex>), stable across reload and
--     host handover, new for each run. Run-scoped state is keyed to it.
--   * Tables are replaced on every line: re-read the global each time,
--     never keep a reference; each table has a <TABLE>_UPDATED stamp.
--
-- RebornProgression correlates observed card commands with this file's
-- learned ability and worn jewelry feeds. Rank changes alone remain
-- diagnostic observations.
--
-- NOT documented, and therefore NOT invented here:
--   * Curses from cursed chests. The word "curse" does not appear in the
--     official Addon API at all. SurvivorUI_RebornCurses() reports
--     supported = false and the probe lists candidate globals without
--     treating any of them as curse data.
--
-- Debug logging is off by default (SurvivorUIDB.rebornDebug). See
-- /sui reborn ... in SurvivorUI.lua. Nothing here sends addon messages
-- except the documented sync command, and nothing here requests server
-- data every frame: ability requests are throttled to one per 5 seconds
-- at most, loadout refreshes to one per 2 seconds at most.

if SurvivorUI_Standby then return end

local function T(text)
	if SurvivorUI_T then
		return SurvivorUI_T(text)
	end
	return text
end

-- TF(text, a, b, c): SurvivorUI_TF with {1}..{3} filled, or a local
-- substitution when the locale file has not loaded yet (RebornCompat
-- loads before Locale.lua). Only three values: enough for every
-- Reborn string this file owns.
local function TF(text, a, b, c)
	if SurvivorUI_TF then
		return SurvivorUI_TF(text, a, b, c)
	end
	local values = { a, b, c }
	return (string.gsub(T(text), "{(%d)}", function(index)
		local value = values[tonumber(index)]
		return value ~= nil and tostring(value) or ""
	end))
end

-- Run-clock seconds as m:ss, for rank-rise timestamps.
local function FormatRunTime(seconds)
	seconds = tonumber(seconds) or 0
	if seconds < 0 then seconds = 0 end
	return string.format("%d:%02d", math.floor(seconds / 60), seconds - math.floor(seconds / 60) * 60)
end

-- Adventure objectives are independent of run length and boss timing.
local campaignHunt, huntRun
local function ObserveCampaignHunt(run)
	local identity = SurvivorUI_RebornRunId and SurvivorUI_RebornRunId()
	if identity ~= huntRun then campaignHunt, huntRun = nil, identity end
	local endless = tonumber(run.endless) == 1 or tonumber(run.endl) == 1
	if identity and not endless and type(run.hunt) == "string" then campaignHunt = run.hunt end
	return endless
end
function SurvivorUI_RebornObjectiveText(run, seconds)
	if not SurvivorUI_RebornActive() or type(run) ~= "table" then return nil end
	local endless = ObserveCampaignHunt(run)
	local target = tonumber(run.target)
	local value = run.hunt
	if endless then value = campaignHunt end
	local hunted, goal = string.match(tostring(value), "^(%d+),(%d+)$")
	if not (target and target > 0 and target < math.huge) then target = nil end
	hunted, goal = tonumber(hunted), tonumber(goal)
	if not target and not (goal and goal > 0) then return nil end
	local clock, hunt
	if target then
		clock = string.format(T("Target time %s"), FormatRunTime(math.floor(target)))
		if seconds and seconds >= target then clock = "|cffff7777"..clock.."|r" end
	end
	if goal and goal > 0 and goal < math.huge and hunted < math.huge then
		hunt = string.format(T(endless and "Campaign minibosses %d/%d" or "Minibosses %d/%d"), hunted, goal)
		if hunted >= goal then hunt = "|cff80df80"..hunt.."|r" end
	end
	if clock and hunt then return clock.."  ·  "..hunt end
	return clock or hunt
end

local function Num(v)
	return tonumber(v) or 0
end

local function Field(entry, name, index)
	if type(entry) ~= "table" then
		return nil
	end
	if entry[name] ~= nil then
		return entry[name]
	end
	return entry[index]
end

-- Record the game's own AZSCMD sends so the probe can show how the
-- stock HUD triggers things the API does not describe (account
-- talent actives). Opt-in diagnostics only read this list.
local sentCommands = {}
if hooksecurefunc and SendAddonMessage then
	hooksecurefunc("SendAddonMessage", function(prefix, message)
		if prefix == "AZSCMD" and SurvivorUIDB and SurvivorUIDB.rebornDebug == true then
			table.insert(sentCommands, tostring(message))
			if table.getn(sentCommands) > 12 then
				table.remove(sentCommands, 1)
			end
		end
	end)
end

local function Now()
	if GetTime then
		return GetTime()
	end
	return 0
end

-- Shared per-run caches. Declared here, before any function that touches
-- them, so every reference below is to these locals (Lua resolves
-- upvalues lexically at the point a function is defined).
local abilitiesCache = nil      -- normalised merged ability list
local abilitiesStamp = nil     -- AZS_ABILITIES_UPDATED last seen
local spellsStamp = nil        -- AZS_SPELLS_UPDATED last seen
local abilitiesSeen = {}       -- [key] = true, keys already merged
local lastAbilityRequest = 0
local nextRacialRenderCheck = 0
local lastRequestSignature = nil
local lastRecordedSignature = nil
local lastRecordedTexts = {}
local lastRequestCardsStamp = nil
local requestRunId = nil
local blockedAbilityTable, rejectedAbilityTable, blockedSpellsTable
local rejectNextAbilityReply, requireAbilityRequest
local acceptedAbilities
local observedAbilityTable, observedSpellsTable
local abilitiesRequested = false
local rankHistory = {}  -- [key] = { rank, firstSeen, increases }
local rankEvents = {}   -- array of { key, from, to, at }
local jewelryCache = nil
local equipmentRun, equipmentReady
local equipment = {}
local endObservation, priorEndObservation
------------------------------------------------------------------------------
-- Detection and run identity

-- True when the Reborn-only signals are present. The original game also
-- exposes AZS_RUN / AZS_SPELLS, so those alone do not prove Reborn; the
-- snapshot ability API supplies the Reborn signal, with
-- nbm/rift fields as a fallback. When none of these is present the
-- helpers below return nil / empty and callers keep original behaviour.
function SurvivorUI_RebornActive()
	-- AZS_RequestAbilities is Reborn-only; AZS_GetMeterLoadout also
	-- exists in the original game and proves nothing on its own.
	if AZS_RequestAbilities then
		return true
	end
	local run = AZS_RUN
	if type(run) == "table" and (run.nbm ~= nil or run.nbs ~= nil or run.rift ~= nil) then
		return true
	end
	return false
end


-- The native run sheet and caps both use whole percentages.
function SurvivorUI_RebornStatCap(key, observedValue)
	if not SurvivorUI_RebornActive() or type(AZS_RUN) ~= "table" or not AZS_RUN.ph
		or (type(AZS_ZONE) == "table" and tonumber(AZS_ZONE.hub) == 1) then
		return nil
	end
	local cap
	if type(AZS_GetStatCaps) == "function" then
		local ok, caps = pcall(AZS_GetStatCaps)
		if ok and type(caps) == "table" then cap = tonumber(caps[key]) end
	end
	if not (cap and cap >= 0 and cap < math.huge) and type(AZS_CAPS) == "table" then
		cap = tonumber(AZS_CAPS[key])
	end
	if not (cap and cap >= 0 and cap < math.huge) then return nil end
	local value = observedValue
	if value == nil and type(AZS_RUNSTATS) == "table" then value = tonumber(AZS_RUNSTATS[key]) end
	if value and value >= 0 and value < math.huge then
		return cap, math.max(0, cap - value)
	end
	return cap
end

local CARD_STAT_KEYS = {
	["crit chance"] = "crit", ["critical chance"] = "crit", ["critical strike chance"] = "crit",
	["暴击几率"] = "crit", ["暴击率"] = "crit",
	["cooldown reduction"] = "cdr", ["冷却缩减"] = "cdr",
	["echo"] = "echo", ["回响"] = "echo",
	["damage reduction"] = "red", ["伤害减免"] = "red",
}

function SurvivorUI_RebornCardStatKey(label)
	return CARD_STAT_KEYS[string.lower(label)]
end

-- The item's before/after numbers identify an increase. The current
-- global run sheet determines whether the affected stat is capped.
function SurvivorUI_RebornCardCapLines(card, display)
	if type(card) ~= "table" or (card.mode ~= "grow" and card.mode ~= "empower")
		or type(card.detail) ~= "string" or type(display) ~= "string" then
		return display
	end
	local capped = {}
	for row in string.gmatch(card.detail, "[^%^]+") do
		local label, from, to = string.match(row, "^(.-)=([%d.]+)%%=([%d.]+)%%=%+$")
		local key = label and SurvivorUI_RebornCardStatKey(label)
		from, to = tonumber(from), tonumber(to)
		if key and from and to and to > from then
			local _, remaining = SurvivorUI_RebornStatCap(key)
			if remaining == 0 then capped[label] = true end
		end
	end
	if not next(capped) then return display end
	local suffix = " |cffffc04c(" .. T("At cap") .. ")|r"
	return (string.gsub(display, "[^\n]+", function(line)
		local plain = string.gsub(string.gsub(line, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
		local label = string.match(plain, "^(.-)  ")
		return label and capped[label] and line .. suffix or line
	end))
end

-- The run id, or nil when the game has not told it yet. Older servers
-- saying run=1 are handled by the clock-rewind fallback in callers; here
-- we only report what the game actually says.
function SurvivorUI_RebornRunId()
	if AZS_API_RunId then
		local ok, id = pcall(AZS_API_RunId)
		if ok and id and id ~= "" then
			return tostring(id)
		end
	end
	local zone = AZS_ZONE
	if type(zone) == "table" and zone.run and zone.run ~= "" then
		return tostring(zone.run)
	end
	return nil
end

-- Legacy session IDs can change after reload. Persist only server run IDs.
function SurvivorUI_RebornStableRunId(value)
	if value == nil and SurvivorUI_RebornActive() then value = SurvivorUI_RebornRunId() end
	if type(value) ~= "string" then return nil end
	local id = string.match(value, "^azs:(r%x%x%x%x%x%x%x%x)$")
		or string.match(value, "^(r%x%x%x%x%x%x%x%x)$")
	return id and "azs:" .. string.lower(id) or nil
end

local lastRunId = nil
local activeCurses = {}
local racialCooldownSample = nil
local racialSampleStamp = nil
local eventCurses = {}
local riftBosses = {}
local riftBossOrder = {}
local portalState, portalGeneration = nil, 0
local unlistedSeen = {}
local guardianSamples = {}
local seenCurseIds = {}
local curseBoundary = {}
local historyScanStamp = nil
local BannerKey
local capturedBanners = {}
local bannerHandlerRegistered = false
local EnsureBannerHandler
local captureJewelrySignature = nil
local resetWatchers = {}

-- Modules with per-run caches register here; they are called (pcall) when
-- a new run id is first seen. The compat layer's own caches reset first.
function SurvivorUI_RebornRegisterReset(fn)
	if type(fn) == "function" then
		table.insert(resetWatchers, fn)
		-- Catch-up: a watcher registered after the current run was
		-- already observed (load order) still gets its reset once.
		if lastRunId ~= nil then
			pcall(fn)
		end
	end
end

local function ResetOwnCaches()
	abilitiesCache = nil
	acceptedAbilities = nil
	observedAbilityTable, observedSpellsTable = nil, nil
	abilitiesStamp = nil
	spellsStamp = nil
	abilitiesSeen = {}
	lastAbilityRequest = 0
	nextRacialRenderCheck = 0
	lastRequestSignature = nil
	lastRecordedSignature, lastRecordedTexts = nil, {}
	lastRequestCardsStamp = nil
	requestRunId = nil
	abilitiesRequested = false
	rankHistory = {}
	rankEvents = {}
	jewelryCache = nil
	activeCurses = {}
	riftBosses = {}
	riftBossOrder = {}
	portalState, portalGeneration = nil, 0
	unlistedSeen = {}
	guardianSamples = {}
	racialCooldownSample = nil
	racialSampleStamp = AZS_ABILITIES_UPDATED
	eventCurses = {}
	seenCurseIds = {}
	historyScanStamp = nil
	-- Run boundary: banner IDs are not guaranteed monotonic across
	-- runs, so record the identity of every banner retained at the
	-- boundary instead of a numeric watermark. History scans skip
	-- those identities and any banner timestamped after the new
	-- run's clock; live handler events bypass the boundary.
	curseBoundary = {}
	if type(AZS_BANNERS) == "table" then
		for i = 1, table.getn(AZS_BANNERS) do
			curseBoundary[BannerKey(AZS_BANNERS[i])] = true
		end
	end
end

local function GuardAbilityBoundary()
	rejectNextAbilityReply = rejectNextAbilityReply or requestRunId ~= nil
	requireAbilityRequest = true
	blockedAbilityTable, blockedSpellsTable = AZS_ABILITIES, AZS_SPELLS
	rejectedAbilityTable = nil
end

-- Call on every draw / poll that already runs: cheap (one string compare).
-- Returns true when a new run started in this call.
function SurvivorUI_RebornCheckRun()
	EnsureBannerHandler()
	local id = SurvivorUI_RebornRunId()
	if id and id ~= lastRunId then
		local first = lastRunId == nil
		if not first then GuardAbilityBoundary() end
		lastRunId = id
		if SurvivorUI_RebornRecord then
			SurvivorUI_RebornRecord("run_transition", { to = id, first = first })
		end
		ResetOwnCaches()
		if not first then
			for _, fn in pairs(resetWatchers) do
				pcall(fn)
			end
			if SurvivorUI_RebornRecord then
				SurvivorUI_RebornRecord("reset_watchers", { count = table.getn(resetWatchers) })
			end
		end
		return true
	end
	-- Leaving a run: no run id and the game no longer reports a
	-- playing run. Clear run-specific state so the lobby and the
	-- next run never inherit it. A transient missing id mid-run
	-- (ph still "playing") does not reset.
	if not id and lastRunId ~= nil then
		local run = AZS_RUN
		if not (type(run) == "table" and run.ph == "playing") then
			GuardAbilityBoundary()
			lastRunId = nil
			ResetOwnCaches()
			for _, fn in pairs(resetWatchers) do
				pcall(fn)
			end
			return true
		end
	end
	return false
end

-- For tests / manual reset: forget the current run id so the next check
-- treats the run as new. Does not touch SavedVariables.
function SurvivorUI_RebornForgetRun()
	lastRunId = nil
	equipmentRun, equipmentReady, equipment = nil, nil, {}
	endObservation, priorEndObservation = nil, nil
	blockedAbilityTable, rejectedAbilityTable, blockedSpellsTable = nil, nil, nil
	rejectNextAbilityReply, requireAbilityRequest = nil, nil
	ResetOwnCaches()
end

local function EquipmentRun()
	if SurvivorUI_RebornActive() and type(AZS_ZONE) == "table" and tonumber(AZS_ZONE.hub) ~= 1 then
		return SurvivorUI_RebornRunId()
	end
end

-- Only native events establish freshness. Own the scalar rows so an in-place
-- mutation cannot change an accepted observation without a new event.
local function ObserveEquipment(kind, rows)
	if equipmentReady and equipmentRun == EquipmentRun() and type(rows) == "table" then
		local snapshot = {}
		for index, row in ipairs(rows) do
			if type(row) == "table" then
				local copy = {}
				for key, value in pairs(row) do
					if type(value) == "string" or type(value) == "number" then copy[key] = value end
				end
				snapshot[index] = copy
			else
				snapshot[index] = false
			end
		end
		equipment[kind] = snapshot
		if kind == "jewelry" then
			jewelryCache = nil
			if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.Gear(snapshot) end
		end
		if (kind == "jewelry" or kind == "armor") and SurvivorUI_RebornDamage then
			SurvivorUI_RebornDamage.Equipment(kind, snapshot)
		end
	end
end

function SurvivorUI_RebornEquipmentObservations()
	if equipmentReady and equipmentRun == EquipmentRun() then
		return equipment
	end
end

function SurvivorUI_RebornEquipmentPhase()
	local observations = SurvivorUI_RebornEquipmentObservations()
	if observations and observations.endless ~= nil then
		return SurvivorUI_RebornStableRunId(equipmentRun), observations.endless
	end
end

function SurvivorUI_RebornEndObservation()
	return endObservation, priorEndObservation
end

local function ObserveEnd()
	local summary = AZS_GetRunSummary and AZS_GetRunSummary() or AZS_END
	if type(summary) ~= "table" or (summary.result ~= "victory" and summary.result ~= "defeat"
		and summary.result ~= "dead" and summary.result ~= "left") then return end
	local run = SurvivorUI_RebornEquipmentPhase()
	local claimed = summary.runId or summary.run
	if not run then return end
	local endless = summary.result ~= "victory" and (equipment.endless == true or tonumber(summary.endl) == 1)
	if (claimed and SurvivorUI_RebornStableRunId(claimed) ~= run) or (equipment.endless and not endless) then
		equipment.pendingLoot = nil
		return
	end
	local rows = equipment
	if equipment.endless == false and endless then rows = {} end
	local copy = {}
	for key, value in pairs(summary) do
		if type(value) == "string" or type(value) == "number" then copy[key] = value end
	end
	local rewards = rows.pendingLoot
	rows.pendingLoot = nil
	local previous = endObservation
	local repeatEnd = previous and previous.run == run and previous.endless == endless
		and previous.summary.result == copy.result and tonumber(previous.summary.t) == tonumber(copy.t)
	if not rewards and repeatEnd then rewards = previous.equipment.finalLoot end
	if previous and (previous.run ~= run or previous.endless ~= endless) then
		priorEndObservation = previous
	end
	rows.finalLoot = rewards
	endObservation = { run = run, endless = endless, summary = copy,
		hero = UnitName and UnitName("player"), zone = AZS_ZONE.zname,
		down = (repeatEnd and previous.down) or (SurvivorUI_InParty and SurvivorUI_InParty()
			and SurvivorUI_IsDown and SurvivorUI_IsDown()),
		equipment = { jewelry = rows.jewelry, armor = rows.armor, finalLoot = rewards },
		progression = repeatEnd and previous.progression or (SurvivorUI_RebornProgression
			and SurvivorUI_RebornProgression.Snapshot(run, endless, copy.result == "victory")) }
end

------------------------------------------------------------------------------
-- Debug logging (opt-in, off by default, never spams chat when off)

function SurvivorUI_RebornDebugEnabled()
	return SurvivorUIDB and SurvivorUIDB.rebornDebug == true
end

function SurvivorUI_RebornDebug(...)
	if not SurvivorUI_RebornDebugEnabled() then
		return
	end
	if not DEFAULT_CHAT_FRAME then
		return
	end
	local parts = {}
	local args = { ... }
	for i = 1, table.getn(args) do
		table.insert(parts, tostring(args[i]))
	end
	DEFAULT_CHAT_FRAME:AddMessage("|cff8a8a8a[Reborn]|r "..table.concat(parts, " "))
end

function SurvivorUI_RebornSetDebug(on)
	SurvivorUIDB = SurvivorUIDB or {}
	SurvivorUIDB.rebornDebug = on and true or false
end

------------------------------------------------------------------------------
-- Boss progression: AZS_RUN.nbs / nbm / nb / rift / nbc / nbn
--
-- Returns nil when the game has told us nothing Reborn-specific about the
-- next boss (callers then keep the schedule behaviour). Otherwise a table:
--   { mode, state, name, number, rift, countdown, atLatestMinute }
-- mode is one of "rift" | "time" | "up" | "none".
-- rift is nil when the field is absent (missing is not 0); countdown is
-- nil when nb is -1 / absent. Never derive a percent from the clock.

-- Endless seconds to the next boss on the run clock, from `nbat` (Reborn
-- 0.8.3). `nb` is whole seconds as of the last AZSRUN line, so `t + nb`
-- steps back up between lines; the native Run Bar counts down to `nbat`
-- instead. Nil without `nbat` (an older server) or a run clock.
function SurvivorUI_RebornEndlessCountdown()
	local run = AZS_RUN
	if type(run) ~= "table" or Num(run.endless) ~= 1 or run.nbs ~= "unknown" then
		return nil
	end
	local at = tonumber(run.nbat)
	local now = AZS_GetRunTime and AZS_GetRunTime()
	if at and now then
		return math.max(0, at - now)
	end
end

function SurvivorUI_RebornNextBoss()
	local run = AZS_RUN
	if type(run) ~= "table" then
		return nil
	end
	local nbs = run.nbs
	local nbm = run.nbm
	if nbs == nil and nbm == nil and run.rift == nil and run.nb == nil then
		return nil
	end
	local out = {
		state = nbs,
		name = (run.nbn ~= nil and run.nbn ~= "") and run.nbn or nil,
		number = run.nbc ~= nil and Num(run.nbc) or nil,
		rift = nil,
		countdown = nil,
		atLatestMinute = nil,
	}
	if nbs == "none" then
		out.mode = "none"
		return out
	end
	if nbs == "up" then
		out.mode = "up"
		return out
	end
	if nbm == "rift" then
		out.mode = "rift"
		-- Distinguish absent from 0: rift == 0 at the start of a run is real.
		if run.rift ~= nil then
			out.rift = Num(run.rift)
		end
		if run.nb ~= nil and Num(run.nb) >= 0 then
			out.atLatestMinute = Num(run.nb)
		end
		return out
	end
	local endless = SurvivorUI_RebornEndlessCountdown()
	if nbm == "time" then
		out.mode = "time"
		if endless then
			out.countdown = endless
		elseif run.nb ~= nil and Num(run.nb) >= 0 then
			out.countdown = Num(run.nb)
		end
		return out
	end
	-- nbm empty / unknown but nb counts down: treat as time, as Endless
	-- does; if nb is -1 / absent there is nothing to count down.
	if endless or (run.nb ~= nil and Num(run.nb) >= 0) then
		out.mode = "time"
		out.countdown = endless or Num(run.nb)
		return out
	end
	-- Known boss with a name but no mode/countdown: the schedule row (if
	-- any) is the only timing source; report it as schedule-driven.
	if nbs == "known" then
		out.mode = "schedule"
		return out
	end
	return out
end

-- Display text for the next boss, for the tracker / dial. seconds is the
-- run clock (only used to sanity-check a countdown, never to invent a
-- rift percent). Returns text, isRift.
function SurvivorUI_RebornNextBossText(nextBoss)
	if not nextBoss then
		return nil, false
	end
	if nextBoss.mode == "rift" then
		if nextBoss.rift ~= nil then
			return string.format("%d%%", math.floor(nextBoss.rift + 0.5)), true
		end
		return "", true
	end
	if nextBoss.mode == "time" then
		if nextBoss.countdown ~= nil then
			local s = math.floor(nextBoss.countdown)
			return SurvivorUI_TF("in {1}", string.format("%d:%02d", math.floor(s / 60), s - math.floor(s / 60) * 60)), false
		end
		return SurvivorUI_T("Next boss"), false
	end
	if nextBoss.mode == "up" then
		return SurvivorUI_T("Boss up"), false
	end
	return nil, false
end

------------------------------------------------------------------------------
-- Abilities: AZS_ABILITIES snapshot merged with AZS_SPELLS
--
-- AZS_ABILITIES is requested, never pushed. Request at most once per 5
-- seconds, on entering the world / zone change / build change, never per
-- frame. The AZSABILITIES handler (registered below when AZS.On exists)
-- refreshes the cache; a stamp poll covers addons where AZS.On is absent.

-- The two sources have different positional schemas and must not
-- share indices: AZS_ABILITIES {key,spell,rank,passive,kind,cd,cdmax,
-- name,icon,text}; AZS_SPELLS {key,spell,rank,cd,cdmax}. Reading a
-- spells row with abilities indices reads its cd as `passive`.
local function NormaliseAbility(entry, fromSpells)
	if type(entry) ~= "table" then
		return nil
	end
	local key = Field(entry, "key", 1)
	if not key or key == "" then
		return nil
	end
	if fromSpells then
		-- Missing stays missing (nil), never zero: a spells row
		-- without a rank must not overwrite snapshot metadata.
		return {
			key = key,
			spell = tonumber(Field(entry, "spell", 2)),
			rank = tonumber(Field(entry, "rank", 3)),
			passive = false,
			kind = nil,
			cd = tonumber(Field(entry, "cd", 4)),
			cdmax = tonumber(Field(entry, "cdmax", 5)),
			name = nil, icon = nil, text = nil,
			fromSpells = true,
		}
	end
	local passive = Field(entry, "passive", 4)
	local rank = Num(Field(entry, "rank", 3))
	return {
		key = key,
		spell = Num(Field(entry, "spell", 2)),
		rank = rank,
		snapshotRank = rank,
		passive = passive == true or passive == 1,
		kind = Field(entry, "kind", 5),
		cd = Num(Field(entry, "cd", 6)),
		cdmax = Num(Field(entry, "cdmax", 7)),
		name = Field(entry, "name", 8),
		icon = Field(entry, "icon", 9),
		text = Field(entry, "text", 10),
		fromSpells = false,
	}
end

-- Rebuild the merged cache from the live globals. Field-level merge:
-- identity/name/icon/text/passive/kind from the snapshot (metadata),
-- spell/rank/cd/cdmax from AZS_SPELLS when it carries the ability
-- (the live bar line updates every second; the snapshot is a
-- requested reply and can be older). Order: snapshot order first,
-- then spells-only abilities in bar order.
local function ReadAbilitySnapshot()
	local rows = AZS_ABILITIES
	if type(rows) ~= "table" or table.getn(rows) == 0
		or rows == blockedAbilityTable or rows == rejectedAbilityTable then return nil end
	if rows == acceptedAbilities then return rows end
	if rejectNextAbilityReply or (requireAbilityRequest and (not requestRunId or requestRunId ~= SurvivorUI_RebornRunId())) then
		rejectedAbilityTable = rows
		rejectNextAbilityReply, requestRunId = nil, nil
		return nil
	end
	requestRunId, requireAbilityRequest = nil, nil
	return rows
end

local function CheckAbilityRun()
	local run = SurvivorUI_RebornRunId()
	if lastRunId and run and run ~= lastRunId then SurvivorUI_RebornCheckRun() end
end

local function RefreshAbilitiesCache(source)
	local merged = {}
	local byKey = {}
	local observed = source and {} or nil
	local function Add(entry, fromSpells)
		local a = NormaliseAbility(entry, fromSpells)
		if not a then
			return
		end
		if observed and fromSpells == (source == "spells") then observed[a.key] = a.rank end
		local keep = byKey[a.key]
		if not keep then
			byKey[a.key] = a
			table.insert(merged, a)
			return
		end
		if fromSpells then
			if a.spell ~= nil then keep.spell = a.spell end
			if a.rank ~= nil then keep.rank = a.rank end
			if a.cd ~= nil then keep.cd = a.cd end
			if a.cdmax ~= nil then keep.cdmax = a.cdmax end
		end
	end
	local abilities = ReadAbilitySnapshot()
	acceptedAbilities = abilities
	if type(abilities) == "table" then
		for i = 1, table.getn(abilities) do
			Add(abilities[i], false)
		end
	end
	local spells = AZS_SPELLS ~= blockedSpellsTable and AZS_SPELLS or nil
	if type(spells) == "table" then
		for i = 1, table.getn(spells) do
			Add(spells[i], true)
		end
	end
	abilitiesCache = merged
	abilitiesSeen = byKey
	abilitiesStamp = AZS_ABILITIES_UPDATED
	spellsStamp = AZS_SPELLS_UPDATED
	observedAbilityTable, observedSpellsTable = AZS_ABILITIES, AZS_SPELLS
	if SurvivorUI_RebornRecord and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
		local parts = {}
		local textChanges = {}
		local unmatchedText
		for i = 1, table.getn(merged) do
			local a = merged[i]
			parts[i] = tostring(a.key) .. "|" .. tostring(a.spell) .. "|" .. tostring(a.rank) ..
				"|" .. tostring(a.passive) .. "|" .. tostring(a.kind) ..
				"|" .. tostring(a.name) ..
				"|" .. tostring(a.cdmax) .. "|" .. tostring(a.icon)
			if lastRecordedTexts[a.key] ~= nil and lastRecordedTexts[a.key] ~= a.text then
				table.insert(textChanges, { key = a.key, from = lastRecordedTexts[a.key], to = a.text, rank = a.rank })
				if not AZS_SPELLTIPS or AZS_SPELLTIPS[a.key] ~= a.text then unmatchedText = true end
			end
			lastRecordedTexts[a.key] = a.text
		end
		local signature = table.concat(parts, ";")
		if signature ~= lastRecordedSignature or unmatchedText then
			lastRecordedSignature = signature
			SurvivorUI_RebornRecord("abilities_update", {
				rawAbilities = abilities, rawSpells = spells, normalized = merged,
				textChanges = textChanges,
			})
		end
	end
	TrackRanks(merged)
	if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.Abilities(merged) end
	if SurvivorUI_RebornDamage then SurvivorUI_RebornDamage.Abilities(merged, observed, source == "abilities" and abilities ~= nil) end
	-- Only a genuinely new AZS_ABILITIES snapshot may move the
	-- racial cooldown sample; AZS_SPELLS-only refreshes reuse the
	-- same stale cd and must keep the original timestamp.
	if abilities and AZS_ABILITIES_UPDATED ~= racialSampleStamp then
		racialSampleStamp = AZS_ABILITIES_UPDATED
		local preceding = racialCooldownSample
		racialCooldownSample = nil
		local passive
		for i = 1, table.getn(merged) do
			local a = merged[i]
			if a.kind == "racial" and a.passive then passive = passive or a end
			if a.kind == "racial" and not a.passive and a.spell and a.spell > 0 then
				racialCooldownSample = {
					spell = a.spell, cd = a.cd or 0, cdmax = a.cdmax or 0,
					atRun = AZS_GetRunTime and AZS_GetRunTime() or 0,
				}
				local sample = racialCooldownSample
				local corrected = not preceding or preceding.spell ~= sample.spell or preceding.cdmax ~= sample.cdmax
					or (preceding.cd > 0) ~= (sample.cd > 0)
					or (sample.cd > 0 and math.abs(preceding.atRun + preceding.cd - sample.atRun - sample.cd) > 1.5)
				if corrected and SurvivorUI_RebornRecord then
					SurvivorUI_RebornRecord("racial_cooldown", {
						spell = a.spell, cd = a.cd, cdmax = a.cdmax,
						stamp = AZS_ABILITIES_UPDATED,
						runTime = racialCooldownSample.atRun,
						clientTime = GetTime and GetTime() or nil,
					})
				end
			end
		end
		if SurvivorUI_SetRacialPassive then SurvivorUI_SetRacialPassive(passive) end
	end
	return merged
end

-- Returns { actives, passives, racials, all, source, complete }.
-- source is "abilities" when the snapshot contributed, "spells" when only
-- the action-bar list was available, "none" when neither has data.
-- complete is true only when the AZS_ABILITIES snapshot is non-empty.
-- Reborn has no racial section: genuine kind="racial" entries are
-- re-homed below by passive/cooldown, never dropped, and `racials` is
-- always empty here (kept only so diagnostics keep their shape).
-- Classification order is deliberate: `passive` first (the boolean
-- signal, cross-checked by cd == 0), then `kind`. Never hit == 0:
-- Demonic Empowerment and Metamorphosis deal no direct hit yet are
-- active (cd 30 / 35). A class passive takes one of the six class slots
-- (every recorded full build is five actives and the passive); racial and
-- account abilities take none.
-- For a re-homed racial, "has a cooldown" is judged by cdmax (the
-- cooldown the ability has), not cd (the cooldown remaining).
function SurvivorUI_RebornAbilities()
	CheckAbilityRun()
	-- The snapshot table is replaced on every line: re-read it when its
	-- stamp moved, and re-request (throttled) when it is still empty.
	if AZS_ABILITIES_UPDATED ~= abilitiesStamp or AZS_SPELLS_UPDATED ~= spellsStamp
		or AZS_ABILITIES ~= observedAbilityTable or AZS_SPELLS ~= observedSpellsTable or not abilitiesCache then
		RefreshAbilitiesCache()
	end
	if (not abilitiesCache or table.getn(abilitiesCache) == 0 or requireAbilityRequest) and AZS_RequestAbilities then
		SurvivorUI_RebornRequestAbilities(false)
	end
	local all = abilitiesCache or {}
	local actives, passives, racials = {}, {}, {}
	local fromAbilities = acceptedAbilities and true or false
	for i = 1, table.getn(all) do
		local a = all[i]
		if a.passive then
			-- A passive is a passive whatever else the snapshot says
			-- about it: Demonic Knowledge (passive, cd 0) lands here
			-- even if a server ever also tagged it racial.
			table.insert(passives, a)
		elseif a.kind == "racial" then
			-- A selected racial, re-homed by cooldown: one with a
			-- cooldown behaves as an active, a cooldown-0 one as a
			-- passive. It is never dropped and never shown in a
			-- dedicated racial section. cdmax is the test, not cd:
			-- cd is the cooldown *remaining* (0 while ready), cdmax
			-- is the cooldown the ability has — Berserking reads
			-- cd 0 / cdmax 60 while ready and is an active.
			if (a.cdmax and a.cdmax > 0) or (a.cd and a.cd > 0) then
				table.insert(actives, a)
			else
				table.insert(passives, a)
			end
		else
			table.insert(actives, a)
		end
	end
	local source = "none"
	if fromAbilities then
		source = "abilities"
	elseif table.getn(all) > 0 then
		source = "spells"
	end
	return {
		actives = actives, passives = passives, racials = racials, all = all,
		source = source, complete = fromAbilities,
	}
end

-- The bar's extra buttons in Reborn: button 7 carries an
-- account-talent active (Divine Steed) and button 12 (the "=" key)
-- the racial active, as the original game places its racial.
-- Reborn's AZS_SPELLS layout leaves both empty, so put the
-- snapshot's extra actives there — only while a button is empty
-- and out of combat, never over the player's own placement.
-- A spellbook entry by its (localized) name: spell id and book
-- index, or nil. The snapshot's racial actives can carry spell 0,
-- while the spellbook always knows the spell itself.
local function SpellbookSpell(name)
	if not name or name == "" or not (GetNumSpellTabs and GetSpellTabInfo and GetSpellName) then
		return nil
	end
	for tab = 1, GetNumSpellTabs() do
		local _, _, offset, numSpells = GetSpellTabInfo(tab)
		for i = 1, numSpells or 0 do
			local index = offset + i
			if GetSpellName(index, "spell") == name then
				local spellId
				if GetSpellLink then
					local link = GetSpellLink(index, "spell")
					spellId = link and tonumber(string.match(link, "spell:(%d+)"))
				end
				return spellId, index
			end
		end
	end
	return nil
end

local lastPlaceAt = 0
function SurvivorUI_RebornPlaceRacialButton()
	if not SurvivorUI_RebornActive() then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	if not (GetActionInfo and PickupSpell and PlaceAction and ClearCursor) then
		return
	end
	local now = GetTime and GetTime() or 0
	if now - lastPlaceAt < 0.25 then
		return
	end
	lastPlaceAt = now
	local data = SurvivorUI_RebornAbilities()
	if not data.complete then
		return
	end
	local onBar = {}
	for i = 1, table.getn(AZS_SPELLS or {}) do
		onBar[Field(AZS_SPELLS[i], "key", 1)] = true
	end
	local racial
	for i = 1, table.getn(data.actives) do
		local a = data.actives[i]
		if not onBar[a.key] and a.kind == "racial" then
			racial = racial or a
		end
	end
	local function Place(ability, button)
		if not ability then
			return
		end
		local spellId, bookIndex = ability.spell, ability.bookIndex
		if not (spellId and spellId > 0) and not bookIndex then
			spellId, bookIndex = SpellbookSpell(ability.name)
		end
		local icon = ability.icon
		if not icon and bookIndex and GetSpellTexture then
			icon = GetSpellTexture(bookIndex, "spell")
		end
		if SurvivorUI_SetExtraButton then
			SurvivorUI_SetExtraButton(button, (spellId and spellId > 0) and spellId or ability.name, icon)
		end
	end
	if not racial and SurvivorUI_SetExtraButton then
		SurvivorUI_SetExtraButton(12, nil)
	end
	Place(racial, 12)
end

function SurvivorUI_RebornAbilityByKey(key)
	if not key then
		return nil
	end
	local data = SurvivorUI_RebornAbilities()
	for i = 1, table.getn(data.all) do
		if data.all[i].key == key then
			return data.all[i]
		end
	end
	return nil
end

-- Throttled snapshot request. force bypasses the throttle (use only
-- for an explicit user action such as /sui reborn abilities).
-- Build-change detection uses a stable signature of the bar line
-- (key, spell, rank per entry): AZS_SPELLS_UPDATED also moves on
-- cooldown-only lines, which are not build changes. Passive and
-- unslotted upgrades cannot move the bar signature, so a card-line
-- change (AZS_CARDS_UPDATED, when the game sends it) also triggers a
-- request, plus a slow 60s safety refresh while a run is active.
local function BuildSignature()
	local parts = {}
	local spells = AZS_SPELLS
	if type(spells) == "table" then
		for i = 1, table.getn(spells) do
			parts[i] = tostring(Field(spells[i], "key", 1)) .. "|" ..
				tostring(Field(spells[i], "spell", 2)) .. "|" ..
				tostring(Field(spells[i], "rank", 3))
		end
	end
	return table.concat(parts, ";")
end

function SurvivorUI_RebornRequestAbilities(force)
	if not AZS_RequestAbilities then
		return false
	end
	local now = Now()
	local snapshotEmpty = requireAbilityRequest or type(AZS_ABILITIES) ~= "table" or table.getn(AZS_ABILITIES) == 0
	local signature = BuildSignature()
	local changed = signature ~= lastRequestSignature
		or (AZS_CARDS_UPDATED ~= nil and AZS_CARDS_UPDATED ~= lastRequestCardsStamp)
	local safetyDue = now - lastAbilityRequest >= 60
	-- Adaptive racial sync: while an off-bar racial active exists
	-- in an active run, resync near predicted readiness so a
	-- 15-second cooldown is not stranded by the 60-second safety
	-- refresh. Coalesced through this same request path (5s floor).
	local racialDue = false
	if racialCooldownSample and racialCooldownSample.cdmax and racialCooldownSample.cdmax > 0 then
		local phase = type(AZS_RUN) == "table" and AZS_RUN.ph or nil
		if phase == "playing" then
			local runNow = AZS_GetRunTime and AZS_GetRunTime() or 0
			local predicted = racialCooldownSample.cd - (runNow - racialCooldownSample.atRun)
			if predicted <= 1 then
				racialDue = true
			end
		end
	end
	if not force and not snapshotEmpty and not changed and not safetyDue and not racialDue then
		return false
	end
	if not force and now - lastAbilityRequest < 5 then
		return false
	end
	local ok, err = pcall(AZS_RequestAbilities)
	if not ok then
		-- A failed request stays retryable: neither the signature
		-- nor the timestamp advances.
		SurvivorUI_RebornDebug("RequestAbilities failed:", tostring(err))
		return false
	end
	lastAbilityRequest = now
	lastRequestSignature = signature
	lastRequestCardsStamp = AZS_CARDS_UPDATED
	requestRunId = SurvivorUI_RebornRunId()
	abilitiesRequested = true
	if SurvivorUI_RebornRecord then
		SurvivorUI_RebornRecord("abilities_request", { signature = signature, forced = force == true, racialDue = racialDue or nil })
	end
	return true
end

-- Register the AZSABILITIES handler as soon as the router exists; if it
-- does not exist yet at load time, the stamp poll in
-- SurvivorUI_RebornAbilities() still picks the snapshot up.
local nativeSpellTips = {}
SurvivorUI_RebornRegisterReset(function()
	nativeSpellTips = {}
	if SurvivorUI_SetRacialPassive then SurvivorUI_SetRacialPassive(nil) end
end)

local function RegisterAbilitiesHandler()
	if AZS and AZS.On then
		local ok, err = pcall(AZS.On, "AZSABILITIES", function()
			CheckAbilityRun()
			RefreshAbilitiesCache("abilities")
			SurvivorUI_RebornDebug("AZSABILITIES received:", AZS_ABILITIES and table.getn(AZS_ABILITIES) or 0, "abilities")
		end)
		if ok then
			-- The documented zone line is a reliable run-boundary
			-- signal: drive the reset check from it as well as
			-- from draws.
			pcall(AZS.On, "AZSZONE", function()
				local run = EquipmentRun()
				if not run or run ~= equipmentRun then
					equipment, jewelryCache = {}, nil
				end
				equipmentRun, equipmentReady = run, run ~= nil
				SurvivorUI_RebornCheckRun()
				if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.Zone() end
			end)
			pcall(AZS.On, "AZSSPELLS", function()
				if SurvivorUI_RebornProgression and SurvivorUI_RebornProgression.Live() then
					CheckAbilityRun()
					RefreshAbilitiesCache("spells")
				end
			end)
			pcall(AZS.On, "AZSGEAR", function() ObserveEquipment("jewelry", AZS_GEAR) end)
			pcall(AZS.On, "AZSARMOR", function() ObserveEquipment("armor", AZS_ARMOR) end)
			pcall(AZS.On, "AZSENDLOOT", function() ObserveEquipment("pendingLoot", AZS_END_LOOT) end)
			pcall(AZS.On, "AZSEND", ObserveEnd)
			pcall(AZS.On, "AZSRUN", function()
				if AZS_RUN and SurvivorUI_RebornActive() then ObserveCampaignHunt(AZS_RUN) end
				if equipmentReady and equipmentRun == EquipmentRun() and AZS_RUN and not equipment.endless then
					local endless = tonumber(AZS_RUN.endless) == 1
					if endless and equipment.endless == false then
						equipment = {}
						jewelryCache = nil
					end
					equipment.endless = endless
				end
			end)
			pcall(AZS.On, "AZSSPELLTIP", function(message)
				if not SurvivorUI_RebornActive() or type(message) ~= "string" then return end
				CheckAbilityRun()
				local key, description = string.match(message, "^key=([^;]+);text=(.*)$")
				local runId = SurvivorUI_RebornRunId()
				if not key or not runId then return end
				if SurvivorUI_RebornProgression then SurvivorUI_RebornProgression.SpellTip(key, description) end
				local rank
				for _, spell in ipairs((AZS_SPELLS ~= blockedSpellsTable and AZS_SPELLS) or {}) do
					if Field(spell, "key", 1) == key then
						rank = tonumber(Field(spell, "rank", 3))
						break
					end
				end
				local known = abilitiesSeen[key]
				if not rank and known and known.passive then rank = tonumber(known.rank) end
				if SurvivorUI_RebornDamage then SurvivorUI_RebornDamage.SpellTip(key, rank, description) end
				nativeSpellTips[key] = description ~= "" and { run = runId, rank = rank,
					text = description, baseText = known and known.text } or nil
			end)
		end
		if not ok then
			SurvivorUI_RebornDebug("AZS.On(AZSABILITIES) failed:", tostring(err))
		end
	end
end
RegisterAbilitiesHandler()

------------------------------------------------------------------------------
-- Ability rank history (the honest part of "upgrade tracking")
--
-- The API exposes only `rank`. When a rank rises during a run we record
-- it: { key, from, to, at } where `at` is the run clock in seconds.
-- This is NOT an upgrade identity: it cannot say which card was picked,
-- what the upgrade's effect text was, or how bonuses stack, and the UI
-- must say so. Rank history resets with the run id.

function TrackRanks(merged)
	if type(merged) ~= "table" then
		return
	end
	local seconds = 0
	if AZS_GetRunTime then
		local ok, t = pcall(AZS_GetRunTime)
		if ok then seconds = Num(t) end
	end
	if seconds == 0 and type(AZS_RUN) == "table" then
		seconds = Num(AZS_RUN.t)
	end
	for i = 1, table.getn(merged) do
		local a = merged[i]
		if a and a.key then
			local prev = rankHistory[a.key]
			if not prev then
				rankHistory[a.key] = { rank = a.rank, firstSeen = seconds, increases = 0 }
				if SurvivorUI_RebornRecordTooltipSoon then
					SurvivorUI_RebornRecordTooltipSoon(a.key, "baseline")
				end
			elseif a.rank > prev.rank then
				table.insert(rankEvents, { key = a.key, from = prev.rank, to = a.rank, at = seconds })
				if SurvivorUI_RebornRecord then
					SurvivorUI_RebornRecord("rank_change", { key = a.key, from = prev.rank, to = a.rank, at = seconds })
					if SurvivorUI_RebornRecordTooltipSoon then
						SurvivorUI_RebornRecordTooltipSoon(a.key)
					end
				end
				prev.rank = a.rank
				prev.increases = prev.increases + 1
			elseif a.rank < prev.rank then
				-- A lower rank than seen before (new run the reset missed,
				-- or a respec): restart this ability's history, do not
				-- count it as an upgrade.
				rankHistory[a.key] = { rank = a.rank, firstSeen = seconds, increases = 0 }
			end
		end
	end
end

function SurvivorUI_RebornRankEvents()
	return rankEvents
end

function SurvivorUI_RebornRankIncreases(key)
	local h = key and rankHistory[key]
	return h and h.increases or 0
end

-- The rank rises observed for one ability this run, in order:
-- { key, from, to, at } with `at` the run clock in seconds. Only rises
-- the addon actually saw are returned; after a /reload the history
-- before the reload is gone and cannot be recovered.
function SurvivorUI_RebornRankEventsFor(key)
	local out = {}
	if not key then
		return out
	end
	for i = 1, table.getn(rankEvents) do
		if rankEvents[i].key == key then
			table.insert(out, rankEvents[i])
		end
	end
	return out
end

-- Build tooltip lines use the native description and confirmed progression.
function SurvivorUI_RebornAbilityTooltipLines(ability)
	local lines = {}
	if not ability then
		return lines
	end
	local live = ability.key and nativeSpellTips[ability.key]
	local progress = SurvivorUI_RebornProgression
	local skill = progress and progress.Skill(ability.key)
	local current = skill and skill.tipRank == tonumber(ability.rank) and skill.tip
	if progress and progress.TooltipLines then
		local rank = tonumber(ability.rank)
		local text = current
		if not text and live and live.run == SurvivorUI_RebornRunId() and live.rank == rank
			and AZS_SPELLTIPS and AZS_SPELLTIPS[ability.key] == live.text then text = live.text end
		if not text and (not ability.snapshotRank or ability.snapshotRank == rank) then text = ability.text end
		local labels = TF("Rank {1}", ability.rank or 0)
		if ability.passive then labels = labels.."  ·  "..T("Passive") end
		table.insert(lines, { text = labels, kind = "rank" })
		local effective = {}
		if text and text ~= "" then table.insert(effective, { text = text, kind = "current" }) end
		local cd = tonumber(ability.cdmax)
		if cd and cd > 0 and not ability.passive then
			local period = tonumber(string.match(text or "", "[Ee]very ([%d.]+) sec")
				or string.match(text or "", "每([%d.]+)秒"))
			if period ~= cd then
				table.insert(effective, { text = TF("Current cooldown: {1} s", SurvivorUI_RebornAnalysisModel.FormatNumber(cd)), kind = "current" })
			end
		end
		progress.TooltipLines(ability, lines, effective)
		return lines
	end
	-- Reborn descriptions can contain live numbers. The ability-list
	-- description can lag a rank behind the explicit current spell tip.
	local olderBase = current and ability.snapshotRank and ability.snapshotRank < tonumber(ability.rank)
	if ability.text and ability.text ~= "" and not olderBase then
		table.insert(lines, { text = ability.text, kind = "base" })
	end
	if current and (current ~= ability.text or olderBase) then
		table.insert(lines, { text = T("Current effect"), kind = "current_label" })
		table.insert(lines, { text = current, kind = "current" })
	elseif live and live.run == SurvivorUI_RebornRunId() and type(AZS_SPELLTIPS) == "table"
		and AZS_SPELLTIPS[ability.key] == live.text then
		if not live.rank and AZS_SPELLS ~= blockedSpellsTable then
			for _, spell in ipairs(AZS_SPELLS or {}) do
				if Field(spell, "key", 1) == ability.key then
					live.rank = tonumber(Field(spell, "rank", 3))
					break
				end
			end
		end
		if live.baseText == nil then live.baseText = ability.text end
		if live.baseText == ability.text and live.rank and live.rank > 0
			and live.rank == tonumber(ability.rank) and live.text ~= ability.text then
			table.insert(lines, { text = T("Current effect"), kind = "current_label" })
			table.insert(lines, { text = live.text, kind = "current" })
		end
	end
	local cd = tonumber(ability.cdmax)
	if cd and cd > 0 and not ability.passive and skill and skill.rank == tonumber(ability.rank) then
		local description = skill.tip or ability.text or ""
		local period = tonumber(string.match(description, "[Ee]very ([%d.]+) sec")
			or string.match(description, "每([%d.]+)秒"))
		if period ~= cd then
			table.insert(lines, { text = TF("Current cooldown: {1} s", SurvivorUI_RebornAnalysisModel.FormatNumber(cd)), kind = "current" })
		end
	end
	if ability.passive then
		table.insert(lines, { text = T("Passive"), kind = "passive" })
	end
	table.insert(lines, { text = TF("Rank {1}", ability.rank or 0), kind = "rank" })
	return lines
end

-- Build tooltip plan for a Reborn ability: the API description is
-- primary. A lines table without a base description is not proof
-- of a meaningful description; missing text is reported as such
-- and never replaced by an unverified legacy tooltip.
function SurvivorUI_RebornBuildTooltipPlan(ability)
	local lines = SurvivorUI_RebornAbilityTooltipLines(ability)
	local hasBase = false
	for i = 1, table.getn(lines) do
		if (lines[i].kind == "base" or lines[i].kind == "current") and lines[i].text and lines[i].text ~= "" then
			hasBase = true
		end
	end
	return { mode = "reborn", lines = lines, hasBase = hasBase }
end

------------------------------------------------------------------------------
-- The Meter loadout is available only to the explicit raw diagnostics probe.
local function LoadoutOwner()
	if AZS_GetMeterContext then
		local ok, context = pcall(AZS_GetMeterContext)
		if ok and type(context) == "table" then
			return context.runId, context.localOwnerId or context.ownerId or context.heroId or context.owner
		end
	end
	return nil, nil
end

local function SlotLabelOf(raw)
	if raw and raw ~= "" then
		local s = string.lower(tostring(raw))
		if string.find(s, "neck") or string.find(s, "amulet") then return T("Amulet") end
		if string.find(s, "ring") then return T("Ring") end
		if string.find(s, "trinket") then return T("Trinket") end
	end
	return T("Jewelry")
end

-- A jewelry icon as a texture path. The loadout's source icon is a
-- table (seen in game 2026-11-26), not a path string; read the path
-- out of it defensively, and only accept a string that looks like a
-- texture path.
local function IconTextureOf(icon)
	if type(icon) == "string" then
		return icon
	end
	if type(icon) ~= "table" then
		return nil
	end
	-- Deterministic field lookup: a candidate array with nil holes
	-- would make table.getn() stop before later valid fields.
	local function Candidate(value)
		if type(value) == "string" and (string.find(value, "\\", 1, true) or string.find(value, "^Interface")) then
			return value
		end
		return nil
	end
	return Candidate(icon.texture) or Candidate(icon.path) or Candidate(icon.icon)
		or Candidate(icon.file) or Candidate(icon[1])
end

-- Identity: itemInstanceKey identifies a distinct owned piece
-- (verified in-game payloads carry one per runJewelry entry), so
-- distinct instances always stay distinct rows — a shared meter
-- sourceKey (jewel:<slot>) is attribution. Rows without a verified
-- identity remain separate.
-- Returns the merged list and the number of entries merged away.
local function DedupJewelryItems(items)
	local seen, out, merged = {}, {}, 0
	for i = 1, table.getn(items) do
		local item = items[i]
		local key
		if item.instanceKey then
			key = "inst:" .. tostring(item.instanceKey)
		end
		if key and seen[key] then
			local keep = seen[key]
			if not keep.icon and item.icon then keep.icon = item.icon end
			if not keep.rarity and item.rarity then keep.rarity = item.rarity end
			merged = merged + 1
		else
			if key then seen[key] = item end
			table.insert(out, item)
		end
	end
	return out, merged
end

function SurvivorUI_RebornJewelryIdentity(row)
	local slot, bonus = row.slot, row.bonus
	if type(slot) == "string" and slot ~= "" and type(bonus) == "string" and bonus ~= "" then
		return "gear:" .. slot .. ":" .. bonus
	end
end

local function NativeJewelry(rows)
	local items, complete = {}, true
	for _, row in ipairs(rows) do
		if type(row) == "table" then
			local key = type(row.bonus) == "string" and row.bonus ~= "" and row.bonus or nil
			local slot = type(row.slot) == "string" and row.slot ~= "" and row.slot or nil
			local icon = row.icon ~= "" and IconTextureOf(row.icon) or nil
			local text = type(row.text) == "string" and row.text ~= "" and row.text or nil
			if icon and not string.find(icon, "\\", 1, true) then
				icon = "Interface\\Icons\\" .. icon
			end
			-- Meter.lua constructs this item identity from the same two fields.
			-- Multiple rows with the same identity remain separate observations.
			local identity = SurvivorUI_RebornJewelryIdentity(row)
			table.insert(items, {
				key = key, slot = SlotLabelOf(slot), slotRaw = slot, instanceKey = identity,
				name = type(row.name) == "string" and row.name ~= "" and row.name or nil,
				icon = icon, rarity = row.rarity, amount = tonumber(row.amount), effect = text, native = true,
			})
			if not (identity and type(row.name) == "string" and row.name ~= "" and text) then complete = false end
		else
			complete = false
		end
	end
	return items, complete
end

-- Explicit observations are used for an end message's frozen equipment.
-- Live callers only see native rows accepted in the current run.
function SurvivorUI_RebornJewelry(force, observations)
	if not observations and not SurvivorUI_RebornActive() then
		return { items = {}, source = "none", duplicates = 0 }
	end
	local observed = observations or SurvivorUI_RebornEquipmentObservations()
	local native = observed and observed.jewelry
	if not observations and not force and jewelryCache and jewelryCache.native == native then
		return jewelryCache
	end
	local items, complete = {}, false
	if native then items, complete = NativeJewelry(native) end
	local snapshot = { items = items, source = native and "gear" or "none", duplicates = 0,
		complete = complete, native = native }
	if observations then return snapshot end
	local stats = AZS_STATS
	if type(stats) == "table" then
		for _, key in ipairs({ "ghp", "gdmg", "gcd", "gcrit", "gcm", "garm", "garea", "gcnt", "gecho", "gspd", "greg", "gpick", "ggold" }) do
			local value = tonumber(stats[key])
			if value and value ~= 0 then
				snapshot.aggregate = snapshot.aggregate or {}
				snapshot.aggregate[key] = value
			end
		end
	end
	jewelryCache = snapshot
	if SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
		local parts = { tostring(EquipmentRun()), snapshot.source }
		for _, item in ipairs(items) do
			table.insert(parts, tostring(item.instanceKey) .. ":" .. tostring(item.effect)
				.. ":" .. tostring(item.name) .. ":" .. tostring(item.rarity) .. ":" .. tostring(item.icon))
		end
		local signature = table.concat(parts, ";")
		if signature ~= captureJewelrySignature then
			captureJewelrySignature = signature
			SurvivorUI_RebornRecord("jewelry_update", {
				source = snapshot.source, items = items,
				aggregate = snapshot.aggregate, duplicates = 0,
			})
		end
	end
	return snapshot
end

------------------------------------------------------------------------------
-- Curses (verified in game 2026-11-26): a curse effect arrives as a
-- banner with kind="curse" whose text is Russian server text
-- ("Проклятие тяготеет над тобой: <effect> (<N> с)!"), and the effect
-- itself sits in AZS_BUFFS (spell + left) while it runs. The chest
-- announcement shares kind="curse" but carries no effect. Track the
-- latest effect banner, translate its effect, and count down from
-- the buff when one is present.
-- Stable internal effect identifiers: acquisitions and endings are
-- matched by ID, never by localized display text.
-- First match wins: { id, patterns, pct, event-based, verified }. A pattern
-- given as a table matches when all of its parts are found. pct "first" is
-- the text's first N%, "capture" the matched pattern's own capture.
local CURSE_EFFECTS = {
	{ "horde_surge", { "^орда накатывает волной$", "орда накатывает волной %(" }, nil, false, true },
	{ "damage_taken", { "^ты получаешь на %d+%% больше урона$" }, "first", false, true },
	{ "enemy_speed", { "^враги движутся на %d+%% быстрее$" }, "first", false, true },
	-- Session 038 records the server text with the possessive: "твоё исцеление снижено на 60%".
	{ "healing_reduced", { "^исцеление снижено на %d+%%$", "^твоё исцеление снижено на %d+%%$" }, "first", false, true },
	{ "elite_ambush", { "精英正在伏击" }, nil, true },
	-- Session 038 seq 558: an instant horde with no duration and no hex row.
	{ "horde_rush", { "怪潮蜂拥而至" }, nil, true },
	-- The server's own zhCN curse texts, recorded in earlier sessions.
	{ "damage_taken", { "受到伤害增加(%d+)%%", "受到的伤害提高(%d+)%%" }, "capture", false },
	{ "enemy_speed", { "敌人移动速度提高(%d+)%%" }, "capture", false },
	{ "healing_reduced", { "受到的治疗降低(%d+)%%" }, "capture", false },
	{ "horde_surge", { "潮涌动" }, nil, false },
	{ "damage_taken", { { "ты получаешь на", "больше урона" }, "получаемый урон", "урон по вам" }, "first", false },
	{ "healing_reduced", { "исцеление", "лечение" }, "first", false },
	{ "enemy_speed", { "скорость врагов", "враги быстрее", "враги движутся на %d+%% быстрее" }, "first", false },
	{ "horde_surge", { "орда" }, "first", false },
	{ "damage_reduced", { "урон снижен на (%d+)%%" }, "capture", false },
	{ "movement_reduced", { "скорость снижена на (%d+)%%" }, "capture", false },
	{ "cooldown_increased", { "перезарядка увеличена на (%d+)%%" }, "capture", false },
}

local function CurseEffectId(text)
	for _, effect in ipairs(CURSE_EFFECTS) do
		for _, pattern in ipairs(effect[2]) do
			local found
			if type(pattern) == "table" then
				found = string.find(text, pattern[1]) and string.find(text, pattern[2])
			else
				found = string.find(text, pattern)
			end
			if found then
				local pct
				if effect[3] == "first" then
					pct = string.match(text, "(%d+)%%")
				elseif effect[3] == "capture" then
					pct = string.match(text, pattern)
				end
				return effect[1], pct, effect[4], effect[5]
			end
		end
	end
	return nil, nil, false
end

local CURSE_DISPLAY = {
	horde_surge = "Horde surges ",
	damage_taken = "Damage taken increased ",
	healing_reduced = "Healing reduced ",
	enemy_speed = "Enemy speed increased ",
	damage_reduced = "Damage reduced ",
	movement_reduced = "Movement speed reduced ",
	cooldown_increased = "Cooldowns increased ",
	elite_ambush = "Elite ambush",
	horde_rush = "Horde rush",
}

-- AZSHEX keys (native Tracker.lua HEX_NAME) and the curse effects they hold.
local HEX_EFFECTS = { frenzy = "enemy_speed", surge = "horde_surge", frailty = "damage_taken", wither = "healing_reduced" }

local function CurseEffectDisplay(id, pct)
	local key = id and CURSE_DISPLAY[id] or nil
	if not key then
		return nil
	end
	return T(key) .. (pct and (pct .. "%") or "")
end

-- Native Banner.lua shows the server's Russian curse text through
-- RaidNotice_AddMessage. Rewriting a slot after it was shown lost to the
-- native slot shuffle on the next banner (images 11 and 18 of the 2026-11-30
-- feedback), so the text is translated before the native call. The raw
-- banner event keeps the server text.
local function LocalizedCurseWarning(text)
	if type(text) ~= "string" or not SurvivorUI_RebornActive() then return end
	if SurvivorUIDB and SurvivorUIDB.rebornCurseWarnings == false then return end
	local plain = string.gsub(string.gsub(text, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
	local effect, seconds = string.match(plain, "^Проклятие тяготеет над тобой: (.-) %((%d+) с%)!$")
	if not seconds then return end
	local id, pct, _, verified = CurseEffectId(effect)
	if not verified then return end
	local label = string.gsub(CurseEffectDisplay(id, pct), "%s+$", "")
	return string.format(T("Curse: %s (%d sec)!"), label, tonumber(seconds)), id
end

-- The bosses' and arenas' objective cues (AZSBANNER, kind=objective in the
-- native frame, else a raid warning): the game's content gives them in English
-- and German only (0.8.15: cue, dodge, landed and the relays' collected,
-- grounded and expired), so a Chinese client read them in English.
local GAME_CUES = {
	["Lava rain! Leave the impact circles and save room to dodge the breath."] = true,
	["Deathwing draws breath. Step out of the cone and keep clear of the lava!"] = true,
	["Frostfall! Hide behind a pillar, away from the impact in the center."] = true,
	["Double Frostfall! Hide behind a pillar. When the second meteor falls, move to its sheltered side!"] = true,
	["Illidan takes to the sky! Slay both Flames of Azzinoth to bring him down."] = true,
	["The Flames of Azzinoth are slain. Illidan lands. Dodge his charges!"] = true,
	["Shrine Keeper: Step into the center circle to collect a charge. Carry it to the nearby socket."] = true,
	["Carry the charge to the marked socket."] = true,
	["Jade Charge grounded."] = true,
	["The charge faded. Start again in the center."] = true,
	["Collect a Jade Charge at the center, then enter an outer circle. Ground both sockets."] = true,
	["Jade Charge ready. Carry it to an outer circle."] = true,
	["The practice circuit is complete."] = true,
	["The circuit faded. It will reopen shortly."] = true,
	["Draw power from the lattice and ground both vault nodes."] = true,
	["Lattice charge ready. Move to a marked node."] = true,
	["Node activated."] = true,
	["Lattice charge lost. The source will reopen."] = true,
	["Break through the hatch guard to open the next safe sector."] = true,
	["The chamber is surging. Move to a marked safe sector."] = true,
	["Collect lightning from the tower and ground both conductors."] = true,
	["Tower charge ready. Move to a marked conductor."] = true,
	["Conductor activated."] = true,
	["Tower charge lost. The source will reopen."] = true,
	["Realm of Doubt: take faith from the Heart to both seals."] = true,
	["Faith kindled. Carry it to an unlit seal."] = true,
	["Faith restored to the seal."] = true,
	["Doubt returns. Gather faith at the Heart."] = true,
	["Realm of Fear: get behind a marked pillar before Annihilation strikes."] = true,
	["Realm of Despair: destroy Embodied Despair to break the Heart's protection."] = true,
	["Carry a seed from the junction to each irrigation gate."] = true,
	["Seed ready. Move to a marked gate."] = true,
	["Gate activated."] = true,
	["Seed lost. The source will reopen."] = true,
	["The gates are open. Take shelter in a marked circle before the seed strikes."] = true,
	["Draw from the basin and charge both marked pools in either order."] = true,
	["Basin charge ready. Move to a marked pool."] = true,
	["Pool activated."] = true,
	["Basin charge lost. The source will reopen."] = true,
	["Move to a marked refuge before the first avalanche."] = true,
	["Two avalanches are coming from opposite sides. Follow the marked refuges."] = true,
	["Take the signal from the center to either pin to divert the ram."] = true,
	["Ram signal ready. Move to a marked pin."] = true,
	["Pin activated."] = true,
	["Ram signal lost. The source will reopen."] = true,
	["Carry a channel marker to each bank before the water rises."] = true,
	["Channel marker ready. Move to a marked bank."] = true,
	["Bank activated."] = true,
	["Channel marker lost. The source will reopen."] = true,
	["Clear the scout guarding the last crossing."] = true,
	["Defeat the runner in the molting lane before the brood hatches."] = true,
	["A second runner is sealing the return lane. Clear it."] = true,
	["Lift the spring ward from the center and carry it to the marked lantern."] = true,
	["Spring ward collected."] = true,
	["The spring seal is open."] = true,
	["The lantern faded. Return to the spring."] = true,
	-- The run's own sentences the game's phrases (content/base/phrases/zh.toml,
	-- 0.8.15) leave in English: the sim's, in English and German only.
	["Enemies cannot walk to where you are standing. Move back, or you will be pulled back!"] = true,
	["Enemies cannot walk up to you. Come down, or you will be pulled down!"] = true,
	["The run ended after too many falls off the battlefield."] = true,
	["The miniboss fell. Your party moves faster!"] = true,
	["Defeat the optional miniboss to grant the party a speed boost."] = true,
	["Defeat the guardian to open the exit."] = true,
	["Ritual interrupted! Finish the boss!"] = true,
	["Reach the marked circle before the ritual completes!"] = true,
	["The bomb missed. Wait for the next bomb beside a pillar."] = true,
	["The encounter has reset. Your build is still intact."] = true,
	["The pillars blocked the blast. Attack!"] = true,
	["Guardian defeated. Attack the boss!"] = true,
	["Defeat the guardian to claim this rift crystal."] = true,
	["You have the bomb! Run to a glowing pillar."] = true,
	["Aim the beam through the glowing socket, then dodge."] = true,
	["The seals are broken! Attack and leave the frost at the edge."] = true,
	["The pillars are shattered! Attack and leave the frost at the edge."] = true,
	["Items that did not fit were sent to your mailbox."] = true,
	["Open the hero menu to reforge legendary effects."] = true,
	["Only the host can remove players."] = true,
}
-- Those that follow a name ("<hero> has the bomb! ..."), as the phrases
-- write them: the name, then the sentence.
local NAMED_CUES = {
	"has the bomb! Run to a glowing pillar.",
}

local function GameCue(text)
	if type(text) ~= "string" or not SurvivorUI_RebornActive() then
		return
	end
	if GAME_CUES[text] then
		local translated = T(text)
		if translated ~= text then return translated end
		return
	end
	for index = 1, table.getn(NAMED_CUES) do
		local cue = NAMED_CUES[index]
		local name = string.len(text) > string.len(cue) + 1 and string.sub(text, -string.len(cue) - 1) == " " .. cue
			and string.sub(text, 1, -string.len(cue) - 2)
		local translated = name and T(cue)
		if translated and translated ~= cue then
			return name .. translated
		end
	end
end

if RaidNotice_AddMessage then
	local ShowNotice = RaidNotice_AddMessage
	RaidNotice_AddMessage = function(frame, text, ...)
		local localized, id
		if frame and frame == RaidWarningFrame then localized, id = LocalizedCurseWarning(text) end
		if localized and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
			SurvivorUI_RebornRecord("curse_warning", { effectId = id, displayed = true, text = localized })
		end
		return ShowNotice(frame, localized or GameCue(text) or text, ...)
	end
end

-- Native Banner.lua shows an objective cue in a frame of its own, local to
-- it: its line is found by the text it was just given, and written again.
if AZS and type(AZS.On) == "function" then
	local objectiveLine
	local function ObjectiveLine(text)
		if objectiveLine and objectiveLine:GetText() == text then return objectiveLine end
		local frames = { UIParent:GetChildren() }
		for index = 1, table.getn(frames) do
			local inner = { frames[index]:GetChildren() }
			for each = 1, table.getn(inner) do
				local regions = { inner[each]:GetRegions() }
				for region = 1, table.getn(regions) do
					local line = regions[region]
					if line.GetObjectType and line:GetObjectType() == "FontString" and line:GetText() == text then
						objectiveLine = line
						return line
					end
				end
			end
		end
	end
	-- Registered after Banner.lua's handler (AzerothSurvivors loads first), so
	-- the native line already holds the text.
	AZS.On("AZSBANNER", function(msg)
		if not string.find(msg or "", ";kind=objective;", 1, true) then return end
		local text = string.match(msg, ";text=(.*)$")
		local translated = GameCue(text)
		local line = translated and ObjectiveLine(text)
		if not line then return end
		line:SetText(translated)
		-- As Banner.lua sizes it: 352 points across at most.
		local width = math.max(1, math.ceil(math.min(line:GetStringWidth(), 352)))
		line:SetWidth(width)
		line:GetParent():GetParent():SetSize(width + 24, math.ceil(line:GetStringHeight()) + 8)
	end)
end

-- Explicit ending banners observed in game: "涌动平息了。" ends the
-- horde surge; "你的脆弱消退了。" ends damage taken. Endings clear
-- the matching tracked curse immediately; the duration estimate is
-- only a fallback when no ending banner is observed.
local CURSE_ENDINGS = {
	{ "涌动平息", "horde_surge" },
	{ "脆弱消退", "damage_taken" },
	{ "凋零消退", "healing_reduced" },
	{ "狂乱消退了。", "enemy_speed" },
}

local function CurseEndingId(text)
	for i = 1, table.getn(CURSE_ENDINGS) do
		if string.find(text, CURSE_ENDINGS[i][1], 1, true) then
			return CURSE_ENDINGS[i][2]
		end
	end
	return nil
end

local function CurseDuration(text)
	local minutes = tonumber(string.match(text, "%((%d+)%s*мин"))
	if minutes then
		return minutes * 60
	end
	return tonumber(string.match(text, "%((%d+)") or string.match(text, "（(%d+)秒")) or 0
end

local function DumpBannerValue(value, depth)
	if type(value) ~= "table" then
		return tostring(value)
	end
	if depth >= 2 then
		return "{...}"
	end
	local parts = {}
	for k, v in pairs(value) do
		table.insert(parts, tostring(k) .. "=" .. DumpBannerValue(v, depth + 1))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

BannerKey = function(banner)
	-- IDs are not guaranteed unique across runs: identity is the
	-- composite of id, kind, timestamp, and text.
	return tostring(Field(banner, "id", 1)) .. "|" .. tostring(Field(banner, "kind", 2)) ..
		"|" .. tostring(Field(banner, "time", 6)) .. "|" .. tostring(Field(banner, "text", 5))
end

local function LatchCurseBanner(banner, fromHistory)
	if type(banner) ~= "table" then
		return
	end
	local key = BannerKey(banner)
	if fromHistory and curseBoundary[key] then
		return
	end
	local isCurseKind = Field(banner, "kind", 2) == "curse"
	-- Dedup every curse-kind banner identity (acquisitions, endings,
	-- announcements) before recording or processing it again.
	if isCurseKind and seenCurseIds[key] then
		return
	end
	local text = Field(banner, "text", 5) or ""
	local effectId, pct, eventBased = CurseEffectId(text)
	local isAcquisition = isCurseKind and (string.find(text, "Проклятие", 1, true)
		or string.find(text, "诅咒降临", 1, true))
	if isAcquisition or SurvivorUI_RebornDebugEnabled() then
		table.insert(capturedBanners, DumpBannerValue(banner, 0))
		if table.getn(capturedBanners) > 20 then
			table.remove(capturedBanners, 1)
		end
	end
	if not isAcquisition then
		if isCurseKind then
			seenCurseIds[key] = true
			local endingId = CurseEndingId(text)
			if endingId then
				local endingAt = tonumber(Field(banner, "time", 6))
				local remaining = {}
				for i = 1, table.getn(activeCurses) do
					local curse = activeCurses[i]
					local beforeEnding = not endingAt or not curse.atBanner or curse.atBanner <= endingAt
					if curse.effectId ~= endingId or not beforeEnding then
						table.insert(remaining, curse)
					end
				end
				activeCurses = remaining
				if SurvivorUI_RebornRecord then
					SurvivorUI_RebornRecord("curse_banner", { raw = banner, decision = "ending", effect = CurseEffectDisplay(endingId), effectId = endingId })
				end
				return
			end
			if SurvivorUI_RebornRecord then
				SurvivorUI_RebornRecord("curse_banner", { raw = banner, decision = "announcement" })
			end
		end
		return
	end
	seenCurseIds[key] = true
	local duration = CurseDuration(text)
	-- An unrecognized curse with no duration is a notice, not a lasting effect.
	if eventBased or (not effectId and duration == 0) then
		eventBased, duration = true, nil
	end
	local runNow = AZS_GetRunTime and AZS_GetRunTime() or nil
	local left0 = duration
	local uncertain = nil
	if fromHistory and duration and duration > 0 then
		-- Historical observation: estimate elapsed time only from
		-- same-domain banner timestamps (latest banner time minus
		-- this banner's time), then decay on the run clock. An
		-- already-elapsed historical curse is not latched fresh.
		local atBanner = tonumber(Field(banner, "time", 6))
		local latestBanner = nil
		if type(AZS_BANNERS) == "table" then
			for i = 1, table.getn(AZS_BANNERS) do
				local t = tonumber(Field(AZS_BANNERS[i], "time", 6))
				if t and (not latestBanner or t > latestBanner) then
					latestBanner = t
				end
			end
		end
		if atBanner and latestBanner then
			left0 = duration - (latestBanner - atBanner)
			if left0 <= 0 then
				return
			end
			-- The newest banner may itself be old: only trust the
			-- estimate when the banner stream is demonstrably
			-- recent on the session clock. Otherwise the curse is
			-- shown without a fabricated countdown.
			if GetTime and (GetTime() - latestBanner) > 5 then
				uncertain = true
				left0 = nil
			end
		end
	end
	if SurvivorUI_RebornRecord then
		SurvivorUI_RebornRecord("curse_banner", {
			raw = banner, buffs = AZS_BUFFS, effect = CurseEffectDisplay(effectId, pct),
			effectId = effectId, duration = duration,
		})
	end
	-- Banner timestamps live on the session (GetTime) clock, while
	-- AZS_GetRunTime is the run clock excluding pauses; never
	-- subtract across domains. Countdowns measure run time from
	-- the moment the banner is latched.
	if eventBased then
		-- Event curses are notifications, not persistent statuses:
		-- shown briefly as UI notices, never as effect durations.
		table.insert(eventCurses, {
			text = text, effectId = effectId, pct = pct,
			shownUntilRun = (runNow or 0) + 10,
		})
		return
	end
	if effectId then
		local kept = {}
		for i = 1, table.getn(activeCurses) do
			if activeCurses[i].effectId ~= effectId then
				table.insert(kept, activeCurses[i])
			end
		end
		activeCurses = kept
	end
	table.insert(activeCurses, {
		id = Field(banner, "id", 1), text = text, effectId = effectId, pct = pct,
		atRun = runNow or 0,
		atBanner = tonumber(Field(banner, "time", 6)),
		duration = duration,
		left0 = left0,
		uncertain = uncertain,
	})
end

EnsureBannerHandler = function()
	if bannerHandlerRegistered then
		return
	end
	if AZS_RegisterBannerHandler then
		local ok = pcall(AZS_RegisterBannerHandler, LatchCurseBanner)
		if ok then
			bannerHandlerRegistered = true
		end
	end
end

function SurvivorUI_RebornCurses()
	local items = {}
	if SurvivorUI_RebornActive() then
		EnsureBannerHandler()
		local now = AZS_GetRunTime and AZS_GetRunTime() or nil
		if type(AZS_BANNERS) == "table" then
			-- Skip rescanning unchanged history: the stamp is the
			-- table identity, length, and last banner identity.
			local n = table.getn(AZS_BANNERS)
			local stamp = tostring(AZS_BANNERS) .. ":" .. n .. ":" ..
				(n > 0 and BannerKey(AZS_BANNERS[n]) or "")
			if stamp ~= historyScanStamp then
				historyScanStamp = stamp
				for i = 1, n do
					LatchCurseBanner(AZS_BANNERS[i], true)
				end
			end
		end
		if now then
			-- The native hexes carry each running curse's end on the run clock;
			-- they outlast a reload, which the banners do not.
			local hexLeft, hexPct, covered = {}, {}, {}
			for _, hex in ipairs(type(AZS_HEXES) == "table" and AZS_HEXES or {}) do
				local id = HEX_EFFECTS[Field(hex, "key", 1)]
				local ends = tonumber(Field(hex, "until", 2))
				if id and ends and ends > now then
					hexLeft[id], hexPct[id] = ends - now, tonumber(Field(hex, "pct", 4))
				end
			end
			local alive = {}
			for i = 1, table.getn(activeCurses) do
				local curse = activeCurses[i]
				local left = nil
				local expired = false
				if curse.effectId and hexLeft[curse.effectId] then
					left, covered[curse.effectId] = hexLeft[curse.effectId], true
				elseif curse.uncertain then
					if now - (curse.atRun or now) > 300 then
						expired = true
					end
				elseif curse.duration and curse.duration > 0 then
					left = (curse.left0 or curse.duration) - (now - (curse.atRun or now))
					if left > curse.duration then
						left = curse.duration
					end
					if left <= 0 then
						expired = true
					end
				elseif now - (curse.atRun or now) > 300 then
					-- Unknown-duration curses are removed by ending
					-- banners, replacement, or run reset; this stale
					-- cap only prevents indefinite display.
					expired = true
				end
				if not expired then
					table.insert(alive, curse)
					-- Unknown effects keep their original text
					-- rather than a generic label.
					table.insert(items, { text = CurseEffectDisplay(curse.effectId, curse.pct) or curse.text, left = left, raw = curse.text, effectId = curse.effectId })
				end
			end
			activeCurses = alive
			for id, left in pairs(hexLeft) do
				if not covered[id] then
					local pct = hexPct[id] and hexPct[id] > 0 and hexPct[id] or nil
					table.insert(items, { text = CurseEffectDisplay(id, pct), left = left, effectId = id })
				end
			end
			local aliveEvents = {}
			for i = 1, table.getn(eventCurses) do
				if now < eventCurses[i].shownUntilRun then
					table.insert(aliveEvents, eventCurses[i])
					local notice = string.gsub(string.gsub(eventCurses[i].text, "^诅咒降临：", ""), "！$", "")
					table.insert(items, { text = CurseEffectDisplay(eventCurses[i].effectId, eventCurses[i].pct) or notice, left = nil, raw = eventCurses[i].text, effectId = eventCurses[i].effectId, event = true })
				end
			end
			eventCurses = aliveEvents
		end
	end
	return {
		supported = true,
		items = items,
		reason = "Curse effects arrive as kind=\"curse\" banners (AZS_RegisterBannerHandler, verified in game 2026-11-26). Banners are not retold after a reload, so curses taken before a reload cannot be reconstructed.",
	}
end

-- The world anchors call every creature of a boss's rank a boss, whether the
-- game lists it or not (its Anchors.lua: rank 3 and up). With Blackwing
-- Descent's Nefarian came one named as the zone's Maloriak that could not be
-- struck and went, while the game's own boss bars showed Nefarian alone
-- (2026-12-12). True for such an anchor; its first sight in a run is recorded.
function SurvivorUI_UnlistedBoss(entry)
	if not (type(entry) == "table" and entry.kind == "boss" and type(AZS_UNITS) == "table") then
		return false
	end
	local id = tonumber(entry.unitId)
	for i = 1, table.getn(AZS_UNITS) do
		if tonumber(Field(AZS_UNITS[i], "id", 2)) == id then
			return false
		end
	end
	if id and not unlistedSeen[id] then
		unlistedSeen[id] = true
		if SurvivorUI_RebornRecord then
			local listed = {}
			for i = 1, table.getn(AZS_UNITS) do
				local unit = AZS_UNITS[i]
				table.insert(listed, { kind = Field(unit, "kind", 1), id = Field(unit, "id", 2), name = Field(unit, "name", 3) })
			end
			SurvivorUI_RebornRecord("unlisted_boss", { id = id, name = entry.name, state = entry.state,
				x = entry.x, y = entry.y, z = entry.z, listed = listed, runTime = AZS_GetRunTime and AZS_GetRunTime() or nil })
		end
	end
	return true
end

-- Summoned Rift Portal bosses: AZS_UNITS entries with kind="rift"
-- (documented), independent of AZS_SCHEDULE. Identity is the unit
-- id. Death is confirmed only by observed hp<=0 or a boss-kill
-- tally increase after disappearance; a transient missing unit
-- is not death.
function SurvivorUI_RebornRiftBosses()
	if not SurvivorUI_RebornActive() then
		return {}
	end
	local runNow = AZS_GetRunTime and AZS_GetRunTime() or 0
	local riftState = type(AZS_RIFT) == "table" and AZS_RIFT.st
	if riftState == "boss" and portalState ~= "boss" then
		portalGeneration = portalGeneration + 1
	end
	if riftState then portalState = riftState end
	local present = {}
	if type(AZS_UNITS) == "table" then
		for i = 1, table.getn(AZS_UNITS) do
			local unit = AZS_UNITS[i]
			if Field(unit, "kind", 1) == "rift" then
				local id = Field(unit, "id", 2)
				local key = id and ("id:" .. tostring(id)) or ("name:" .. tostring(Field(unit, "name", 3)))
				present[key] = true
				local boss = riftBosses[key]
				if not boss then
					boss = { id = id, name = Field(unit, "name", 3), state = "up" }
					riftBosses[key] = boss
					table.insert(riftBossOrder, key)
					if SurvivorUI_RebornRecord then
						SurvivorUI_RebornRecord("boss_unit", { transition = "appeared", kind = "rift", id = id, name = boss.name, hp = Field(unit, "hp", 4), hpm = Field(unit, "hpm", 5), rift = AZS_RIFT })
					end
				end
				boss.hp = tonumber(Field(unit, "hp", 4))
				boss.hpm = tonumber(Field(unit, "hpm", 5))
				boss.healthShare = boss.hp and boss.hpm and boss.hpm > 0
					and math.max(0, math.min(1, boss.hp / boss.hpm)) or nil
				boss.enraged = tonumber(Field(unit, "state", 6)) == 1 or nil
				if boss.hp and boss.hp > 0 then
					if (boss.missing or boss.state == "dead") and SurvivorUI_RebornRecord then
						SurvivorUI_RebornRecord("boss_unit", { transition = "reappeared", kind = "rift", id = id, hp = boss.hp, hpm = boss.hpm, rift = AZS_RIFT, runTime = runNow })
					end
					boss.state, boss.fell = "up", nil
				end
				if riftState == "boss" and boss.state ~= "dead" then boss.portalGeneration = portalGeneration end
				boss.missing = nil
				if boss.hp == 0 and boss.state ~= "dead" then
					boss.state = "dead"
					boss.fell = runNow
					if SurvivorUI_RebornRecord then
						SurvivorUI_RebornRecord("boss_unit", { transition = "died", kind = "rift", id = id, name = boss.name, via = "unit_hp", hp = boss.hp, rift = AZS_RIFT, runTime = runNow })
					end
				end
			end
		end
	end
	local out = {}
	local portalBoss
	local portalCandidates = 0
	for _, boss in pairs(riftBosses) do
		if portalGeneration > 0 and boss.portalGeneration == portalGeneration then
			portalBoss = boss
			portalCandidates = portalCandidates + 1
		end
	end
	for i = 1, table.getn(riftBossOrder) do
		local boss = riftBosses[riftBossOrder[i]]
		if boss then
			if not present[riftBossOrder[i]] and boss.state == "up" then
			if riftState == "done" and portalCandidates == 1 and boss == portalBoss then
					boss.state = "dead"
					boss.fell = runNow
					if SurvivorUI_RebornRecord then
					SurvivorUI_RebornRecord("boss_unit", { transition = "died", kind = "rift", id = boss.id, name = boss.name, via = "portal_done", rift = AZS_RIFT, runTime = runNow })
					end
			elseif not boss.missing then
					boss.missing = true
				if SurvivorUI_RebornRecord then
					SurvivorUI_RebornRecord("boss_unit", { transition = "missing", kind = "rift", id = boss.id, hp = boss.hp, hpm = boss.hpm, rift = AZS_RIFT, runTime = runNow })
				end
				end
			end
			table.insert(out, boss)
		end
	end
	return out
end

-- Shared guardian respawn countdown model: AZS_LAIRS.left is the
-- documented remaining time until an empty lair fills. Samples
-- resync on AZS_LAIRS_UPDATED and decay on the run clock (which
-- excludes pauses). Zero is a valid value; missing or negative
-- values are unsupported. Identity includes run/map/space when
-- the API provides them; stale identities are rejected.
function SurvivorUI_RebornGuardianLeft(lair)
	if type(lair) ~= "table" then
		return nil
	end
	local index = tonumber(Field(lair, "index", 1))
	if not index then
		return nil
	end
	local runId = Field(lair, "runId", 15)
	local currentRun = SurvivorUI_RebornRunId()
	if runId and currentRun and tostring(runId) ~= tostring(currentRun) then
		return nil
	end
	local identity = table.concat({
		tostring(runId or currentRun or ""), tostring(Field(lair, "mapId", 16) or ""),
		tostring(Field(lair, "spaceId", 17) or ""), tostring(index),
	}, "|")
	local stamp = AZS_LAIRS_UPDATED
	local runNow = AZS_GetRunTime and AZS_GetRunTime() or 0
	local sample = guardianSamples[identity]
	if not sample or sample.stamp ~= stamp then
		local rawLeft = tonumber(Field(lair, "left", 5))
		sample = {
			stamp = stamp, atRun = runNow,
			left = (rawLeft and rawLeft >= 0) and rawLeft or nil,
			state = Field(lair, "state", 2),
		}
		guardianSamples[identity] = sample
	end
	if sample.left == nil then
		return nil
	end
	local left = sample.left - (runNow - sample.atRun)
	if left < 0 then
		left = 0
	end
	return left
end

-- Racial active cooldown from verified Reborn snapshot data
-- (cd/cdmax in AZS_ABILITIES; sessions 002/003 show cd as the
-- remaining cooldown at sample time). GetSpellCooldown does not
-- cover the auto-cast racial (it is not a spellbook spell), so the
-- overlay interpolates locally from the latest sample on the run
-- clock. Activation between snapshots resyncs at the next snapshot.
function SurvivorUI_RebornRacialCooldown(spell, refresh)
	local sample = racialCooldownSample
	if not sample or (spell and sample.spell ~= spell) then
		return nil, nil
	end
	if not sample.cdmax or sample.cdmax <= 0 then
		return nil, nil
	end
	local now = AZS_GetRunTime and AZS_GetRunTime() or sample.atRun
	local remaining = sample.cd - (now - sample.atRun)
	if remaining < 0 then
		remaining = 0
	end
	if remaining > sample.cdmax then
		remaining = sample.cdmax
	end
	if refresh and remaining <= 1 and type(AZS_RUN) == "table" and AZS_RUN.ph == "playing" then
		local at = Now()
		if at >= nextRacialRenderCheck and at - lastAbilityRequest >= 5 then
			nextRacialRenderCheck = at + 5
			SurvivorUI_RebornRequestAbilities(false)
		end
	end
	return remaining, sample.cdmax
end

------------------------------------------------------------------------------
-- Diagnostics / probe

-- Native tooltip capture (upgrade investigation): the original game
-- wrote selected upgrades into the button tooltip itself. Dump the
-- raw native lines for slotted abilities (and spellbook lines where
-- the client supports them) so a capture before/after an upgrade
-- choice shows whether Reborn's tooltips carry upgrade sections.
local tooltipScan = nil
local tooltipCaptures = {}

local function ResolveActionSlot(key)
	local spells = AZS_SPELLS or {}
	local count = table.getn(spells)
	for index = 1, count do
		if Field(spells[index], "key", 1) == key then
			return index
		end
	end
	local ability = SurvivorUI_RebornAbilityByKey(key)
	if ability and not ability.passive and ability.kind == "racial" then
		return 12, true
	end
	return nil
end

-- Structured native tooltip reader shared by the manual diagnostic
-- command and the automated recorder. Returns complete snapshots;
-- formatting for chat happens in SurvivorUI_RebornTooltipCapture.
function SurvivorUI_RebornDedupJewelry(items)
	return DedupJewelryItems(items)
end

function SurvivorUI_RebornTooltipRead(key)
	local ability = SurvivorUI_RebornAbilityByKey(key)
	if not ability then
		return { key = key, ok = false, error = "unknown ability" }
	end
	local slot, overlay = ResolveActionSlot(key)
	local out = {
		key = ability.key, spell = ability.spell, rank = ability.rank,
		slot = slot, overlay = overlay == true, ok = false,
		run = SurvivorUI_RebornRunId(), lines = {},
	}
	if not CreateFrame then
		out.error = "CreateFrame unavailable"
		return out
	end
	if not tooltipScan then
		tooltipScan = CreateFrame("GameTooltip", "SurvivorUIRebornTooltipScan", nil, "GameTooltipTemplate")
	end
	local scan = tooltipScan
	local function ReadLines(source)
		local name = scan:GetName()
		local count = scan.NumLines and scan:NumLines() or 0
		out.numLines = count
		out.source = source
		for i = 1, count do
			local left = _G[name .. "TextLeft" .. i]
			local right = _G[name .. "TextRight" .. i]
			local lt = left and left:GetText()
			local rt = right and right:GetText()
			if (lt and lt ~= "") or (rt and rt ~= "") then
				local entry = { left = lt, right = rt }
				if left and left.GetTextColor then
					local r, g, b = left:GetTextColor()
					entry.color = { r, g, b }
				end
				table.insert(out.lines, entry)
			end
		end
	end
	if slot and not overlay and scan.SetAction then
		if GetActionInfo then
			local actionType, actionId = GetActionInfo(slot)
			out.actionType = actionType
			out.actionId = actionId
		end
		local ok, err = pcall(function()
			scan:SetOwner(UIParent, "ANCHOR_NONE")
			scan:ClearLines()
			scan:SetAction(slot)
		end)
		if ok then
			ReadLines("action")
			if table.getn(out.lines) == 0 then
				out.error = "empty action tooltip"
			elseif out.actionId and ability.spell and ability.spell > 0 and out.actionId ~= ability.spell then
				out.error = "action identity mismatch"
			else
				out.ok = true
			end
		else
			out.error = tostring(err)
		end
	elseif ability.spell and ability.spell > 0 and scan.SetSpellByID then
		local ok, err = pcall(function()
			scan:SetOwner(UIParent, "ANCHOR_NONE")
			scan:ClearLines()
			scan:SetSpellByID(ability.spell)
		end)
		if ok then
			ReadLines("spell")
			if table.getn(out.lines) == 0 then
				out.error = "empty spell tooltip"
			else
				out.ok = true
			end
		else
			out.error = tostring(err)
		end
	else
		out.error = overlay and "overlay button has no native action tooltip" or "no tooltip API available"
	end
	scan:Hide()
	return out
end

function SurvivorUI_RebornTooltipCapture(target)
	local lines = {}
	local function Add(text)
		table.insert(lines, text)
	end
	local data = SurvivorUI_RebornAbilities()
	local ability
	local numeric = tonumber(target)
	for i = 1, table.getn(data.all) do
		if data.all[i].key == target or (numeric and ResolveActionSlot(data.all[i].key) == numeric) then
			ability = data.all[i]
			break
		end
	end
	if not ability then
		Add("tooltip: no ability matches '" .. tostring(target) .. "'")
		return lines
	end
	local slot, overlay = ResolveActionSlot(ability.key)
	Add(string.format("tooltip ability: key=%s spell=%s rank=%s passive=%s slot=%s overlay=%s",
		tostring(ability.key), tostring(ability.spell), tostring(ability.rank),
		tostring(ability.passive), tostring(slot), tostring(overlay == true)))
	if not CreateFrame then
		Add("tooltip: CreateFrame unavailable")
		return lines
	end
	if not tooltipScan then
		tooltipScan = CreateFrame("GameTooltip", "SurvivorUIRebornTooltipScan", nil, "GameTooltipTemplate")
	end
	local scan = tooltipScan
	local captured = {}
	local function DumpLines(tag)
		local name = scan:GetName()
		local count = scan.NumLines and scan:NumLines() or 30
		Add(string.format("  %s: NumLines=%s", tag, tostring(count)))
		for i = 1, count do
			local left = _G[name .. "TextLeft" .. i]
			local right = _G[name .. "TextRight" .. i]
			local lt = left and left:GetText()
			local rt = right and right:GetText()
			if (lt and lt ~= "") or (rt and rt ~= "") then
				local color = ""
				if left and left.GetTextColor then
					local r, g, b = left:GetTextColor()
					color = string.format(" color=%.2f,%.2f,%.2f", r or 0, g or 0, b or 0)
				end
				local line = string.format("  %s L%d: %s | %s%s", tag, i, tostring(lt), tostring(rt), color)
				Add(line)
				table.insert(captured, line)
			end
		end
	end
	if slot and not overlay then
		if GetActionInfo then
			local kind, id = GetActionInfo(slot)
			Add(string.format("  action info: kind=%s id=%s matchesSpell=%s",
				tostring(kind), tostring(id), tostring(id ~= nil and ability.spell ~= nil and id == ability.spell)))
		else
			Add("  action info: GetActionInfo unavailable")
		end
		if scan.SetAction then
			local ok, err = pcall(function()
				scan:SetOwner(UIParent, "ANCHOR_NONE")
				scan:ClearLines()
				scan:SetAction(slot)
			end)
			if ok then
				DumpLines("action" .. slot)
			else
				Add("  action tooltip read failed: " .. tostring(err))
			end
		else
			Add("  action tooltip: SetAction unavailable")
		end
	elseif overlay then
		Add("  action tooltip: overlay button, no native action tooltip")
	else
		Add("  action tooltip: no action slot")
	end
	if ability.spell and ability.spell > 0 then
		if scan.SetSpellByID then
			local ok, err = pcall(function()
				scan:SetOwner(UIParent, "ANCHOR_NONE")
				scan:ClearLines()
				scan:SetSpellByID(ability.spell)
			end)
			if ok then
				DumpLines("spell" .. ability.spell)
			else
				Add("  spell tooltip read failed: " .. tostring(err))
			end
		else
			Add("  spell tooltip: SetSpellByID unavailable in this client")
		end
	end
	scan:Hide()
	-- Before/after comparison against the previous capture of the
	-- same ability in this session.
	local previous = tooltipCaptures[ability.key]
	if previous then
		local seen = {}
		for i = 1, table.getn(previous) do
			seen[previous[i]] = true
		end
		local added = 0
		for i = 1, table.getn(captured) do
			if not seen[captured[i]] then
				added = added + 1
				Add("  changed/new: " .. captured[i])
			end
		end
		if added == 0 then
			Add("  compare: no tooltip line changes since previous capture")
		end
	else
		Add("  compare: first capture stored; run again after an upgrade choice")
	end
	tooltipCaptures[ability.key] = captured
	return lines
end

function SurvivorUI_RebornTooltipDump()
	local lines = {}
	local data = SurvivorUI_RebornAbilities()
	for i = 1, table.getn(data.all) do
		local part = SurvivorUI_RebornTooltipCapture(data.all[i].key)
		for j = 1, table.getn(part) do
			table.insert(lines, part[j])
		end
	end
	return lines
end

-- One line per fact, safe to copy out of chat. No credentials, tokens, or
-- personal data are ever included.
function SurvivorUI_RebornProbe()
	local lines = {}
	local function Add(text)
		table.insert(lines, text)
	end
	Add("Reborn compat: active=" .. tostring(SurvivorUI_RebornActive()))
	Add("runId=" .. tostring(SurvivorUI_RebornRunId()))
	local run = AZS_RUN
	if type(run) == "table" then
		Add(string.format("AZS_RUN: ph=%s t=%s endless=%s nbs=%s nbm=%s nb=%s nbc=%s nbn=%s rift=%s left=%s",
			tostring(run.ph), tostring(run.t), tostring(run.endless),
			tostring(run.nbs), tostring(run.nbm), tostring(run.nb), tostring(run.nbc),
			tostring(run.nbn), tostring(run.rift), tostring(run.left)))
	else
		Add("AZS_RUN: (absent)")
	end
	local nextBoss = SurvivorUI_RebornNextBoss()
	if nextBoss then
		Add(string.format("nextBoss: mode=%s state=%s name=%s number=%s rift=%s countdown=%s",
			tostring(nextBoss.mode), tostring(nextBoss.state), tostring(nextBoss.name),
			tostring(nextBoss.number), tostring(nextBoss.rift), tostring(nextBoss.countdown)))
	else
		Add("nextBoss: (no Reborn boss fields)")
	end
	Add("AZS_SCHEDULE: " .. (type(AZS_SCHEDULE) == "table" and tostring(table.getn(AZS_SCHEDULE)) .. " rows" or "(absent)"))
	Add("AZS_UNITS: " .. (type(AZS_UNITS) == "table" and tostring(table.getn(AZS_UNITS)) .. " rows" or "(absent)"))
	Add("AZS_SPELLS: " .. (type(AZS_SPELLS) == "table" and tostring(table.getn(AZS_SPELLS)) .. " rows" or "(absent)"))
	Add("AZS_ABILITIES: " .. (type(AZS_ABILITIES) == "table" and tostring(table.getn(AZS_ABILITIES)) .. " rows" or "(absent)")
		.. " requestFn=" .. tostring(AZS_RequestAbilities ~= nil)
		.. " requested=" .. tostring(abilitiesRequested))
	local data = SurvivorUI_RebornAbilities()
	Add(string.format("abilities merged: %d actives, %d passives, %d racials, source=%s complete=%s",
		table.getn(data.actives), table.getn(data.passives), table.getn(data.racials),
		data.source, tostring(data.complete)))
	for i = 1, table.getn(data.all) do
		local a = data.all[i]
		Add(string.format("  ability: key=%s spell=%s rank=%s passive=%s kind=%s name=%s",
			tostring(a.key), tostring(a.spell), tostring(a.rank), tostring(a.passive), tostring(a.kind), tostring(a.name)))
	end
	Add("rankEvents this run: " .. tostring(table.getn(rankEvents)))
	for i = 1, table.getn(rankEvents) do
		local e = rankEvents[i]
		Add(string.format("  rank: %s %s -> %s at %ss", tostring(e.key), tostring(e.from), tostring(e.to), tostring(e.at)))
	end
	local jew = SurvivorUI_RebornJewelry(true)
	Add("jewelry source=" .. tostring(jew.source) .. " items=" .. tostring(table.getn(jew.items))
		.. " complete=" .. tostring(jew.complete))
	for i = 1, table.getn(jew.items) do
		local item = jew.items[i]
		Add(string.format("  jewelry: slot=%s name=%s amount=%s rarity=%s key=%s icon=%s",
			tostring(item.slot), tostring(item.name), tostring(item.amount), tostring(item.rarity), tostring(item.key), tostring(item.icon)))
	end
	if jew.duplicates and jew.duplicates > 0 then
		Add("  jewelry duplicates merged this snapshot: " .. tostring(jew.duplicates))
	end
	if jew.aggregate then
		local parts = {}
		for k, v in pairs(jew.aggregate) do
			table.insert(parts, k .. "=" .. tostring(v))
		end
		Add("jewelry aggregate (AZS_STATS g*, whole character, NOT per-item): " .. table.concat(parts, " "))
	else
		Add("jewelry aggregate: (none / AZS_STATS absent or all zero)")
	end
	-- Rift crystals / altar hunt: the API documents no crystal or
	-- altar table, kind, or field, so probe the plausible carriers —
	-- chests (boss flag), banners (kind/text), world-anchor kinds,
	-- and candidate globals — before claiming either feature.
	if type(AZS_CHESTS) == "table" then
		for i = 1, table.getn(AZS_CHESTS) do
			local c = AZS_CHESTS[i]
			Add(string.format("  chest: id=%s boss=%s x=%s y=%s mx=%s my=%s",
				tostring(Field(c, "id", 1)), tostring(Field(c, "boss", 7)),
				tostring(Field(c, "x", 2)), tostring(Field(c, "y", 3)),
				tostring(Field(c, "mx", 5)), tostring(Field(c, "my", 6))))
		end
	end
	if type(AZS_BANNERS) == "table" then
		for i = 1, table.getn(AZS_BANNERS) do
			local b = AZS_BANNERS[i]
			Add(string.format("  banner: kind=%s boss=%s name=%s time=%s text=%s",
				tostring(Field(b, "kind", 2)), tostring(Field(b, "boss", 3)),
				tostring(Field(b, "name", 4)), tostring(Field(b, "time", 6)),
				tostring(Field(b, "text", 5))))
		end
	end
	Add("banner handler: register=" .. tostring(AZS_RegisterBannerHandler ~= nil) .. " registered=" .. tostring(bannerHandlerRegistered))
	for i = 1, table.getn(capturedBanners) do
		Add("  captured banner: " .. capturedBanners[i])
	end
	local tooltipLines = SurvivorUI_RebornTooltipDump()
	for i = 1, table.getn(tooltipLines) do
		Add(tooltipLines[i])
	end
	if AZS_GetWorldAnchors then
		local kinds = { "cache", "guardianLair", "guardian", "elite", "boss", "finalBoss", "riftBoss", "enemy", "ping" }
		local ok, answer = pcall(AZS_GetWorldAnchors, { kinds = kinds }, nil, 256)
		if ok and type(answer) == "table" and type(answer.entries) == "table" then
			local census = {}
			for i = 1, table.getn(answer.entries) do
				local kind = tostring(answer.entries[i].kind)
				census[kind] = (census[kind] or 0) + 1
			end
			local parts = {}
			for kind, n in pairs(census) do
				table.insert(parts, kind .. "=" .. tostring(n))
			end
			table.sort(parts)
			Add("world anchors: " .. table.concat(parts, " "))
			for i = 1, table.getn(answer.entries) do
				local e = answer.entries[i]
				if e.kind == "cache" then
					Add(string.format("  anchor cache: name=%s state=%s x=%s y=%s",
						tostring(e.name), tostring(e.state), tostring(e.x), tostring(e.y)))
				elseif e.kind == "guardianLair" then
					Add(string.format("  anchor lair: name=%s state=%s x=%s y=%s occupant=%s",
						tostring(e.name), tostring(e.state), tostring(e.x), tostring(e.y), tostring(e.occupantUnitId)))
				end
			end
		else
			Add("world anchors: (query failed)")
		end
	end
	if type(AZS_BUFFS) == "table" then
		for i = 1, table.getn(AZS_BUFFS) do
			local b = AZS_BUFFS[i]
			local spell = tonumber(Field(b, "spell", 1))
			Add(string.format("  buff: spell=%s name=%s left=%s",
				tostring(spell), tostring(spell and GetSpellInfo and GetSpellInfo(spell)), tostring(Field(b, "left", 2))))
		end
	end
	if type(AZS_DEBUFFS) == "table" then
		for i = 1, table.getn(AZS_DEBUFFS) do
			local d = AZS_DEBUFFS[i]
			Add(string.format("  debuff: id=%s spell=%s stacks=%s secs=%s name=%s",
				tostring(Field(d, "id", 1)), tostring(Field(d, "spell", 2)),
				tostring(Field(d, "stacks", 3)), tostring(Field(d, "secs", 4)),
				tostring(Field(d, "name", 5))))
		end
	end
	Add("crystal candidates: AZS_CRYSTALS=" .. (type(AZS_CRYSTALS) == "table" and tostring(table.getn(AZS_CRYSTALS)) or "absent")
		.. " AZS_ALTAR=" .. (type(AZS_ALTAR) == "table" and "present" or "absent")
		.. " AZS_PORTAL=" .. (type(AZS_PORTAL) == "table" and "present" or "absent")
		.. " AZS_RIFT=" .. (type(AZS_RIFT) == "table" and "present" or "absent"))
	if type(AZS_RIFT) == "table" then
		local keys = {}
		for k in pairs(AZS_RIFT) do table.insert(keys, k) end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for i = 1, table.getn(keys) do
			local k = keys[i]
			local v = AZS_RIFT[k]
			if type(v) == "table" then
				Add("  rift." .. tostring(k) .. " = {" .. tostring(table.getn(v)) .. " rows}")
				for j = 1, math.min(table.getn(v), 8) do
					local row = v[j]
					if type(row) == "table" then
						local parts = {}
						for rk, rv in pairs(row) do
							if type(rv) ~= "table" then
								table.insert(parts, tostring(rk) .. "=" .. tostring(rv))
							end
						end
						table.sort(parts)
						Add("    rift." .. tostring(k) .. "[" .. tostring(j) .. "]: " .. table.concat(parts, " "))
					else
						Add("    rift." .. tostring(k) .. "[" .. tostring(j) .. "] = " .. tostring(row))
					end
				end
			else
				Add("  rift." .. tostring(k) .. " = " .. tostring(v))
			end
		end
	end
	local curses = SurvivorUI_RebornCurses()
	Add("curses: supported=" .. tostring(curses.supported) .. " - " .. curses.reason)
	Add("candidate globals: AZS_CHESTS=" .. (type(AZS_CHESTS) == "table" and tostring(table.getn(AZS_CHESTS)) or "absent")
		.. " AZS_BANNER=" .. (type(AZS_BANNER) == "table" and "present" or "absent")
		.. " AZS_BUFFS=" .. (type(AZS_BUFFS) == "table" and tostring(table.getn(AZS_BUFFS)) or "absent")
		.. " AZS_DEBUFFS=" .. (type(AZS_DEBUFFS) == "table" and tostring(table.getn(AZS_DEBUFFS)) or "absent")
		.. " AZS_CURSES=" .. (type(AZS_CURSES) == "table" and "present" or "absent"))
	Add("debug=" .. tostring(SurvivorUI_RebornDebugEnabled()))
	if GetSpellInfo then
		local name = GetSpellInfo(190784)
		local known = IsPlayerSpell and IsPlayerSpell(190784) or false
		local nameZh = GetSpellInfo("神圣战马")
		Add(string.format("  steed candidate: id190784 name=%s known=%s nameZh=%s",
			tostring(name), tostring(known), tostring(nameZh)))
	end
	if UnitBuff then
		for i = 1, 40 do
			local name, _, _, _, _, _, _, _, _, _, spellId = UnitBuff("player", i)
			if not name then
				break
			end
			Add(string.format("  player buff: name=%s spell=%s", tostring(name), tostring(spellId)))
		end
	end
	if EnumerateFrames then
		local frame = EnumerateFrames()
		while frame do
			if frame.GetAttribute then
				local spell = frame:GetAttribute("spell")
				local macro = frame:GetAttribute("macrotext")
				if spell or macro then
					Add(string.format("  spell frame: name=%s spell=%s macro=%s", tostring(frame:GetName()), tostring(spell), tostring(macro)))
				end
			end
			frame = EnumerateFrames(frame)
		end
	end
	if type(AZS_TIMERS) == "table" then
		for i = 1, table.getn(AZS_TIMERS) do
			local t = AZS_TIMERS[i]
			Add(string.format("  timer: name=%s kind=%s ready=%s wait=%s icon=%s",
				tostring(Field(t, "name", 1)), tostring(Field(t, "kind", 3)), tostring(Field(t, "ready", 4)), tostring(Field(t, "wait", 5)), tostring(Field(t, "icon", 2))))
		end
	end
	for i = 1, table.getn(sentCommands) do
		Add("  cmd: " .. sentCommands[i])
	end
	if GetNumSpellTabs and GetSpellTabInfo and GetSpellName then
		for tab = 1, GetNumSpellTabs() do
			local _, _, offset, numSpells = GetSpellTabInfo(tab)
			for i = 1, numSpells or 0 do
				local index = offset + i
				local name = GetSpellName(index, "spell")
				if name and (string.find(name, "马", 1, true) or string.find(name, "Steed", 1, true)) then
					local link = GetSpellLink and GetSpellLink(index, "spell")
					Add(string.format("  spellbook: name=%s link=%s", tostring(name), tostring(link)))
				end
			end
		end
	end
	return lines
end

-- Raw jewelry payload dump, for /sui reborn jewelry raw. Prints every
-- field name and value of each runJewelry entry and its sources entry,
-- and of each AZSGEAR row — the normalised view cannot answer what a
-- number like 55/63/1 is, whether a rarity/icon/level field exists
-- under another name, or whether sourceKey is jewel:<slot>. Diagnostics
-- only: call it explicitly, never on a timer. Output is capped so a
-- pathological payload cannot flood chat.
function SurvivorUI_RebornJewelryRawLines()
	local lines = {}
	local function Add(text)
		table.insert(lines, text)
	end
	local function DumpValue(v, depth)
		if type(v) == "table" then
			if depth > 0 then
				return "{...}"
			end
			local parts = {}
			for k2, v2 in pairs(v) do
				table.insert(parts, tostring(k2) .. "=" .. tostring(v2))
			end
			table.sort(parts)
			return "{ " .. table.concat(parts, ", ") .. " }"
		end
		return tostring(v)
	end
	local function DumpTable(label, t)
		if type(t) ~= "table" then
			Add(label .. " = " .. tostring(t))
			return
		end
		local keys = {}
		for k in pairs(t) do table.insert(keys, k) end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		if table.getn(keys) == 0 then
			Add(label .. " = {}")
			return
		end
		for i = 1, table.getn(keys) do
			local k = keys[i]
			Add("  " .. label .. "." .. tostring(k) .. " = " .. DumpValue(t[k], 1))
			-- One level into table values (the source icon is a table):
			-- its scalar fields, so the next probe shows the shape.
			if type(t[k]) == "table" then
				local subkeys = {}
				for sub in pairs(t[k]) do table.insert(subkeys, sub) end
				table.sort(subkeys, function(a, b) return tostring(a) < tostring(b) end)
				for j = 1, table.getn(subkeys) do
					local sub = subkeys[j]
					if type(t[k][sub]) ~= "table" then
						Add("    " .. label .. "." .. tostring(k) .. "." .. tostring(sub) .. " = " .. tostring(t[k][sub]))
					end
				end
			end
		end
	end
	Add("Survivor UI (Reborn): jewelry raw payload")
	if AZS_GetMeterLoadout then
		local runId, ownerId = LoadoutOwner()
		local request = { apiVersion = 1 }
		if runId then request.runId = runId end
		if ownerId then request.ownerId = ownerId end
		local ok, loadout, loadoutErr = pcall(AZS_GetMeterLoadout, request)
		if ok and type(loadout) == "table" then
			DumpTable("loadout", loadout)
			local runJewelry = loadout.runJewelry
			rawJewelry = { runJewelry = runJewelry, sources = loadout.sources }
			if type(runJewelry) == "table" then
				for i = 1, table.getn(runJewelry) do
					DumpTable("runJewelry[" .. tostring(i) .. "]", runJewelry[i])
					local entry = runJewelry[i]
					if type(loadout.sources) == "table" and entry and entry.sourceKey then
						DumpTable("sources[" .. tostring(entry.sourceKey) .. "]", loadout.sources[entry.sourceKey])
					end
				end
			end
		elseif ok then
			Add("loadout = nil, error code=" .. tostring(loadoutErr and loadoutErr.code) .. " message=" .. tostring(loadoutErr and loadoutErr.message))
		else
			Add("loadout call failed: " .. tostring(loadout))
		end
	else
		Add("AZS_GetMeterLoadout: (absent)")
	end
	local rawGear = type(AZS_GEAR) == "table" and AZS_GEAR or AZSGEAR
	local gearName = rawGear == AZS_GEAR and "AZS_GEAR" or "AZSGEAR"
	if type(rawGear) == "table" then
		for i = 1, table.getn(rawGear) do
			DumpTable(gearName .. "[" .. tostring(i) .. "]", rawGear[i])
		end
	else
		Add("AZSGEAR: (absent)")
	end
	if table.getn(lines) > 200 then
		local capped = {}
		for i = 1, 200 do table.insert(capped, lines[i]) end
		table.insert(capped, "... (truncated at 200 lines)")
		return capped
	end
	return lines
end

-- Entering the world (including after /reload): a new run id resets
-- caches, and the ability snapshot must be re-requested because the game
-- clears AZS_ABILITIES on AZSZONE and sends no request automatically.
local rebornLoader = CreateFrame("Frame")
rebornLoader:RegisterEvent("PLAYER_ENTERING_WORLD")
rebornLoader:RegisterEvent("PLAYER_LEAVING_WORLD")
rebornLoader:SetScript("OnEvent", function()
	equipmentRun, equipmentReady, equipment, jewelryCache = nil, nil, {}, nil
	if event == "PLAYER_LEAVING_WORLD" then return end
	SurvivorUI_RebornCheckRun()
	SurvivorUI_RebornRequestAbilities(false)
end)

------------------------------------------------------------------------------
-- Slash diagnostics: /sui reborn ... (wired in SurvivorUI.lua)
--
-- All of these are opt-in and print only when asked. /sui reborn probe
-- prints the full probe; copy it out of chat when reporting a problem.
-- No line here contains credentials, tokens, or personal data.

function SurvivorUI_RebornSlash(argument)
	local arg = argument or ""
	local function Say(text)
		if DEFAULT_CHAT_FRAME then
			DEFAULT_CHAT_FRAME:AddMessage(text)
		end
	end
	if arg == "debug on" then
		SurvivorUI_RebornSetDebug(true)
		Say("Survivor UI: Reborn debug logging on.")
		return
	elseif arg == "debug off" then
		SurvivorUI_RebornSetDebug(false)
		Say("Survivor UI: Reborn debug logging off.")
		return
	elseif arg == "probe" or arg == "dump" then
		local ok, lines = pcall(SurvivorUI_RebornProbe)
		if not ok then
			Say("Survivor UI (Reborn): probe failed: " .. tostring(lines))
			return
		end
		for i = 1, table.getn(lines) do
			Say(lines[i])
		end
		return
	elseif arg == "boss" then
		local nextBoss = SurvivorUI_RebornNextBoss()
		if not nextBoss then
			Say("Survivor UI (Reborn): no Reborn boss fields (nbm/nbs/nb/rift) in AZS_RUN; using the schedule.")
			return
		end
		local text = SurvivorUI_RebornNextBossText(nextBoss)
		Say(string.format("Survivor UI (Reborn): next boss mode=%s state=%s name=%s number=%s rift=%s countdown=%s (%s)",
			tostring(nextBoss.mode), tostring(nextBoss.state), tostring(nextBoss.name),
			tostring(nextBoss.number), tostring(nextBoss.rift), tostring(nextBoss.countdown),
			tostring(text)))
		return
	elseif arg == "abilities" then
		SurvivorUI_RebornRequestAbilities(true)
		local data = SurvivorUI_RebornAbilities()
		Say(string.format("Survivor UI (Reborn): abilities source=%s complete=%s (%d actives, %d passives, %d racials)",
			data.source, tostring(data.complete),
			table.getn(data.actives), table.getn(data.passives), table.getn(data.racials)))
		for i = 1, table.getn(data.all) do
			local a = data.all[i]
			Say(string.format("  %s rank %s passive=%s kind=%s name=%s",
				tostring(a.key), tostring(a.rank), tostring(a.passive), tostring(a.kind), tostring(a.name)))
		end
		if not data.complete then
			Say("  The AZS_ABILITIES snapshot has not arrived yet; it is requested again automatically (throttled). Try again in a few seconds, in a run.")
		end
		return
	elseif arg == "jewelry raw" then
		local lines = SurvivorUI_RebornJewelryRawLines()
		for i = 1, table.getn(lines) do
			Say(lines[i])
		end
		return
	elseif arg == "jewelry" then
		local jew = SurvivorUI_RebornJewelry(true)
		Say(string.format("Survivor UI (Reborn): jewelry source=%s items=%d complete=%s", tostring(jew.source), table.getn(jew.items), tostring(jew.complete)))
		for i = 1, table.getn(jew.items) do
			local item = jew.items[i]
			Say(string.format("  %s name=%s amount=%s rarity=%s key=%s icon=%s",
				tostring(item.slot), tostring(item.name), tostring(item.amount), tostring(item.rarity), tostring(item.key), tostring(item.icon)))
		end
		if jew.aggregate then
			local parts = {}
			for k, v in pairs(jew.aggregate) do
				table.insert(parts, k .. "=" .. tostring(v))
			end
			Say("  aggregate (whole character, NOT per-item): " .. table.concat(parts, " "))
		end
		if jew.source == "none" then
			Say("  No current run jewelry snapshot is available.")
		end
		return
	elseif arg == "upgrades" then
		local events = SurvivorUI_RebornRankEvents()
		Say("Survivor UI (Reborn): rank increases this run: " .. tostring(table.getn(events)))
		for i = 1, table.getn(events) do
			local e = events[i]
			Say(string.format("  %s: rank %s -> %s at %ss", tostring(e.key), tostring(e.from), tostring(e.to), tostring(e.at)))
		end
		Say("  Individual upgrade choices are not exposed by the AZ Reborn API; only rank is tracked.")
		return
	elseif string.sub(arg, 1, 8) == "tooltip " then
		local target = string.sub(arg, 9)
		local ok, lines = pcall(SurvivorUI_RebornTooltipCapture, target)
		if not ok then
			Say("Survivor UI (Reborn): tooltip capture failed: " .. tostring(lines))
			return
		end
		for i = 1, table.getn(lines) do
			Say(lines[i])
		end
		return
	elseif arg == "capture" or arg == "capture start" or arg == "capture stop" then
		Say(T("Use /sui reborn record start, stop or status to manage diagnostics."))
		return
	elseif arg == "record start" then
		local id = SurvivorUI_RebornRecordStart and SurvivorUI_RebornRecordStart()
		Say("Survivor UI (Reborn): diagnostic recording started, session " .. tostring(id) .. ". Play normally; stop with /sui reborn record stop.")
		return
	elseif arg == "record stop" then
		local id = SurvivorUI_RebornRecordStop and SurvivorUI_RebornRecordStop()
		Say(string.format(T("Reborn diagnostics stopped (%s). Exit the game to save the recording locally."), tostring(id)))
		return
	elseif arg == "record status" then
		local st = SurvivorUI_RebornRecordStatus and SurvivorUI_RebornRecordStatus() or {}
		Say(string.format("Survivor UI (Reborn): recording=%s session=%s events=%s runs=%s truncated=%s stored=%s combat=%s",
			tostring(st.active), tostring(st.sessionId), tostring(st.events), tostring(st.runs), tostring(st.truncated), tostring(st.storedSessions),
			tostring(st.combatText)))
		return
	elseif arg == "record combat on" or arg == "record combat off" then
		local on, available = false, false
		if SurvivorUI_RebornRecordCombat then on, available = SurvivorUI_RebornRecordCombat(arg == "record combat on") end
		if on and not available then
			Say(T("Reborn diagnostics: combat damage summaries are on, but this client has no combat text feed."))
		else
			Say(T(on and "Reborn diagnostics: combat damage summaries on. Recordings keep bounded damage totals around card picks, rank changes, buff edges and long cooldowns."
				or "Reborn diagnostics: combat damage summaries off."))
		end
		return
	elseif arg == "record auto on" then
		if SurvivorUI_RebornRecordAuto then SurvivorUI_RebornRecordAuto(true) end
		Say("Survivor UI (Reborn): automatic diagnostic recording on (starts every session).")
		return
	elseif arg == "record auto off" then
		local stopped = false
		if SurvivorUI_RebornRecordAuto then
			local _, wasStopped = SurvivorUI_RebornRecordAuto(false)
			stopped = wasStopped == true
		end
		Say(stopped and "Survivor UI (Reborn): automatic diagnostic recording off; current recording stopped." or "Survivor UI (Reborn): automatic diagnostic recording off.")
		return
	elseif arg == "record clear" then
		if SurvivorUI_RebornRecordClear then SurvivorUI_RebornRecordClear() end
		Say("Survivor UI (Reborn): diagnostic sessions cleared.")
		return
	elseif string.sub(arg, 1, 12) == "record mark " then
		if SurvivorUI_RebornRecordMark then SurvivorUI_RebornRecordMark(string.sub(arg, 13)) end
		Say("Survivor UI (Reborn): mark recorded.")
		return
	elseif arg == "curses" then
		local curses = SurvivorUI_RebornCurses()
		Say("Survivor UI (Reborn): curses supported=" .. tostring(curses.supported) .. ". " .. curses.reason)
		return
	end
	Say(T("Reborn diagnostics: /sui reborn probe | record status | record auto on/off | record combat on/off"))
	Say(T("Manual checks: boss | abilities | jewelry raw | upgrades | curses | tooltip <key-or-slot>"))
	Say("Survivor UI (Reborn): active=" .. tostring(SurvivorUI_RebornActive()) .. " runId=" .. tostring(SurvivorUI_RebornRunId()))
end
