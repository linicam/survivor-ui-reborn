-- Forecasts from observed native values and verified card semantics.
if SurvivorUI_Standby then return end

local Damage = {}
SurvivorUI_RebornDamage = Damage

local Model = SurvivorUI_RebornAnalysisModel
local function ParseAmount(text, patterns)
	for _, pattern in ipairs(patterns) do
		local value = Model.Number(string.match(text, pattern))
		if value then return value end
	end
end

local semantics = {
	searing_pain = {
		spell = 5676,
		unit = "projectile",
		patterns = {
			"每枚造成(%d+)点火焰伤害", "每枚(%d+)点火焰伤害",
			"[Ee]ach deals (%d+) [Ff]ire damage", "for (%d+) [Ff]ire damage each",
		},
		-- The captured damage, cooldown and extra-projectile combinations
		-- change the displayed amount by the damage factor alone.
		independent = { c = true, t = true },
	},
	demonic_knowledge = {
		spell = 35691,
		unit = "demon",
		independent = { c = true, t = true },
	},
	drain_life = {
		spell = 689,
		unit = "channel",
		patterns = {
			"在%d+秒内造成(%d+)点暗影伤害",
			"for (%d+) Shadow damage over [%d.]+ sec", "deals (%d+) Shadow damage over [%d.]+ sec",
		},
	},
}

-- Spell IDs of the native 0.8.3 strike shape, whose observed zhCN text
-- states one hit on the nearest enemy or on each of several enemies.
-- No co-affix is verified as independent, so these need the offered text.
local strikePatterns = { "最近的敌人造成(%d+)点", "个敌人各造成(%d+)点" }
for key, spell in pairs({ shadow_bolt = 686, death_coil = 6789, fear = 5782, soul_fire = 6353,
	chaos_bolt = 50796, haunt = 48181 }) do
	semantics[key] = { spell = spell, unit = "hit", patterns = strikePatterns }
end

local sheetFields = { "dmg", "crit", "critd" }
-- Validated apart from the damage sheet, so they can never suppress it.
local growthFields = { "cdr", "xp" }
local jewelryStats = {
	["damage"] = "dmg", ["伤害"] = "dmg",
	["critical strike"] = "crit", ["critical strike chance"] = "crit", ["critical chance"] = "crit",
	["crit chance"] = "crit", ["暴击几率"] = "crit", ["暴击率"] = "crit",
	["critical damage"] = "critd", ["crit damage"] = "critd", ["暴击伤害"] = "critd",
	["cooldown reduction"] = "cdr", ["冷却缩减"] = "cdr",
	["experience"] = "xp", ["experience gain"] = "xp", ["经验值"] = "xp",
}
-- Sessions 035 and 037 show a worn cooldown piece as "冷却时间-18.9%" and its
-- growth total as "冷却缩减=18.9%=27.2%=+". English wording is unrecorded.
local reducingStats = { ["cooldown"] = "cdr", ["cooldowns"] = "cdr", ["冷却时间"] = "cdr" }

local function Trim(label)
	return string.lower((string.match(label or "", "^%s*(.-)%s*$")))
end

local function JewelryStat(label)
	return jewelryStats[Trim(label)]
end


-- The character sheet field a jewelry line names ("伤害", "冷却缩减", "冷却时间").
function Damage.SheetStat(label)
	return JewelryStat(label) or reducingStats[Trim(label)]
end

local function PositiveEffect(line)
	line = line or ""
	local label, sign, number = string.match(line, "^(.-)%s*([%+%-])([%d.]+)%%%s*$")
	if not label then sign, number, label = string.match(line, "^%s*([%+%-])([%d.]+)%%%s+(.+)$") end
	local key = sign == "+" and JewelryStat(label) or sign == "-" and reducingStats[Trim(label)]
	local value = Model.Number(number)
	if key and value and value > 0 then return key, value, label end
end

-- Serial numbers track observed changes, including a transition away from
-- a baseline and back. Repeated native packets carry no new state change.
local scope, revision, visibleDirty, earlyEquipment, earlyBuffs, earlyCaps = nil, 0, false, {}, {}
local function Reset()
	scope, visibleDirty = nil, true
	earlyEquipment, earlyBuffs, earlyCaps = {}, {}, nil
	revision = revision + 1
end
SurvivorUI_RebornRegisterReset(Reset)

local function Invalidate()
	revision = revision + 1
	visibleDirty = true
end

local function InvalidateStats(current)
	current.stats = nil
	Invalidate()
end

local function Context()
	local live = SurvivorUI_RebornProgression.Live()
	local run = live and live.run
	if not (run and AZS_RUN) then
		if scope then Reset() end
		return
	end
	local level, endless = Model.Number(AZS_RUN.lvl), tonumber(AZS_RUN.endless) == 1
	local active = AZS_RUN.ph == "playing" or AZS_RUN.ph == "choosing" or AZS_RUN.ph == "paused"
	if not scope or scope.run ~= run then
		scope = { run = run, endless = endless, level = level, active = active, tips = {}, ranks = {},
			pendingSkills = {}, pendingJewelry = {} }
		Invalidate()
	elseif scope.endless ~= endless or scope.active ~= active then
		-- Endless continues the same hero, and a victory or death screen
		-- changes no value. The native resends descriptions, gear and the
		-- sheet only when they change: in Session 038 none of Metamorphosis'
		-- 19 Endless upgrades would otherwise have had a description.
		scope.endless, scope.level, scope.active = endless, level, active
		Invalidate()
	elseif scope.level ~= level then
		-- Level can change the effective spell description. The native
		-- character sheet's additive percentages come from the build.
		scope.level = level
		Invalidate()
	end
	return scope
end

local function RefreshCards()
	local analysis = SurvivorUI_RebornAnalysis
	if visibleDirty and analysis and analysis.RefreshCardDisplay and AZSCardsFrame and AZSCardsFrame:IsShown()
		and SurvivorUI_ClassicCardsOn and SurvivorUI_ClassicCardsOn() then
		visibleDirty = false
		analysis.RefreshCardDisplay()
	end
end

local function Research(event, stats)
	if not (scope and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording()) then return end
	SurvivorUI_RebornRecord("damage_context", {
		event = event, revision = revision, run = scope.run, endless = scope.endless, level = scope.level,
		phase = event == "run" and AZS_RUN.ph or nil, buffs = scope.buffs, playerBuffs = scope.playerBuffs,
		hunt = event == "run" and AZS_RUN.hunt or nil, bk = event == "run" and AZS_RUN.bk or nil,
		bo = event == "run" and AZS_RUN.bo or nil, bs = event == "run" and AZS_RUN.bs or nil,
		dmg = stats and Model.Number(stats.dmg), buff = stats and Model.Number(stats.buff),
		crit = stats and Model.Number(stats.crit), critd = stats and Model.Number(stats.critd), cap = scope.critCap,
		cdr = stats and Model.Number(stats.cdr), xp = stats and Model.Number(stats.xp), cdrCap = scope.cdrCap,
		sheet = event == "stats" and (scope.stats and "accepted" or "waiting") or nil,
		pendingSkill = next(scope.pendingSkills) ~= nil or nil,
		pendingJewelry = next(scope.pendingJewelry) ~= nil or nil,
	})
end

local function Pack(row, fields)
	local parts = {}
	for index, field in ipairs(fields) do
		local value = tostring(row[field] or "")
		parts[index] = string.len(value)..":"..value
	end
	return table.concat(parts)
end

local jewelryFields = { "slot", "name", "bonus", "amount", "text", "icon" }
local itemFields = { "slot", "name", "icon" }
local armorFields = { "slot", "name", "rarity", "stars", "set", "stats" }
local skillOfferFields = { "key", "spell", "rank", "new" }
local jewelryOfferFields = { "slot", "name", "icon", "mode", "detail", "effect" }
local handFields = { "kind", "lvl", "rr", "bn", "src", "sl" }
local function OfferSignature(hand)
	local parts = { Pack(hand, handFields) }
	local fields = hand.kind == "spell" and skillOfferFields or jewelryOfferFields
	for _, card in ipairs(hand.cards or {}) do
		table.insert(parts, Pack(card, fields))
		table.insert(parts, Pack(card, { "rarity", "lines" }))
	end
	return table.concat(parts, "|")
end

local function Pending(current)
	return next(current.pendingJewelry) or next(current.pendingSkills)
end

function Damage.Equipment(kind, rows)
	local current = Context()
	if not current then
		-- Compat already validated the zone and run identity for this packet.
		earlyEquipment[kind] = rows
		return
	end
	local parts, items, bonuses = {}, {}, { dmg = 0, crit = 0, critd = 0, cdr = 0, xp = 0 }
	for _, row in ipairs(rows) do
		if row then
			local value = Pack(row, kind == "jewelry" and jewelryFields or armorFields)
			table.insert(parts, value)
			if kind == "jewelry" then
				items[Pack(row, itemFields)] = value
				for line in string.gmatch(string.gsub(row.text or "", " · ", "\n"), "[^\n]+") do
					local stat, amount = PositiveEffect(line)
					if stat then bonuses[stat] = bonuses[stat] + amount end
				end
			end
		else
			table.insert(parts, "?")
		end
	end
	table.sort(parts)
	local signature = table.concat(parts, "|")
	local settled
	local hadPending = next(current.pendingJewelry) ~= nil
	if kind == "jewelry" then
		for key, picked in pairs(current.pendingJewelry) do
			if (items[key] and items[key] ~= picked.before) or (picked.reoffered and picked.gear == signature) then
				current.pendingJewelry[key] = nil
				settled = true
			end
		end
	end
	if current[kind] ~= signature then
		if kind == "jewelry" then
			-- A repeated pre-change sheet cannot confirm a known damage change.
			-- Keep the last eligible denominator across intermediate packets.
			if not hadPending and current.gearBaselineMatched then
				current.gearBaseline, current.gearBaselineMatched = nil, nil
			end
			current.bonuses, current.jewelryItems, current.jewelryRows = bonuses, items, rows
		end
		InvalidateStats(current)
		current[kind] = signature
		Research(kind)
		if kind == "armor" and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
			SurvivorUI_RebornRecord("native_armor", { rows = rows })
		end
		RefreshCards()
	elseif settled then
		Research("jewelry_reobserved")
	end
end

function Damage.Abilities(rows, observed, complete)
	local current = Context()
	if not current then return end
	local ranks, count, changed = {}, 0, false
	for _, row in ipairs(rows) do
		if row.key and not ranks[row.key] then
			local rank = Model.Number(row.rank)
			if rank then
				ranks[row.key], count = rank, count + 1
				if current.ranks[row.key] ~= rank then changed = true end
			end
		end
	end
	local settled
	for key, picked in pairs(current.pendingSkills) do
		local rank = observed and Model.Number(observed[key])
		local currentRank = rank and rank > 0 and ranks[key] == rank
		local stillUnlearned = complete and picked.new and not picked.before and not rank and not ranks[key]
		if (currentRank and rank >= picked.rank)
			or (picked.reoffered and ((currentRank and rank == picked.before) or stillUnlearned)) then
			current.pendingSkills[key] = nil
			settled = true
		end
	end
	-- Session 038: no skill pick changed the character sheet; the server resends AZSSTATS when it does.
	if changed or current.rankCount ~= count then
		current.ranks, current.rankCount = ranks, count
		Invalidate()
		Research("abilities")
		RefreshCards()
	elseif settled then
		Research("abilities_reobserved")
	end
end

function Damage.CardPick(hand, card)
	local current = Context()
	if not (current and current.active and card) then return end
	if hand.kind == "jewel" and (card.mode == "new" or card.mode == "grow" or card.mode == "amulet" or card.mode == "empower")
		and card.slot and card.slot ~= "" and card.name and card.name ~= "" then
		local key = Pack(card, itemFields)
		local before = current.jewelryItems and current.jewelryItems[key]
		local offer = Pack(card, jewelryOfferFields)
		local picked = current.pendingJewelry[key]
		local signature = OfferSignature(hand)
		if picked and picked.offer == offer and picked.hand == signature then return end
		if current.stats then
			current.gearBaseline = current.stats
		end
		current.gearBaselineMatched = nil
		current.pendingJewelry[key] = { offer = offer, before = before, gear = current.jewelry, hand = signature }
		current.stats = nil
	elseif hand.kind == "spell" and type(card.key) == "string" and card.key ~= "" and not string.find(card.key, "^dash_") then
		local rank, before = Model.Number(card.rank), current.ranks[card.key]
		local picked = current.pendingSkills[card.key]
		if not rank or rank < 1 or rank % 1 ~= 0 or (before and rank <= before) then return end
		local signature = OfferSignature(hand)
		if picked and (rank < picked.rank or (rank == picked.rank and picked.hand == signature)) then return end
		current.pendingSkills[card.key] = { rank = rank, before = before, hand = signature,
			offer = Pack(card, skillOfferFields), new = tonumber(card.new) == 1 }
	else
		return
	end
	Invalidate()
	Research("pick")
	RefreshCards()
end

local function ObserveOffer()
	local current, hand = Context(), AZS_CARDS
	if current then current.offer, current.offerTips = hand, {} end
	if current and Pending(current) and type(hand) == "table" then
		for _, picked in pairs(current.pendingSkills) do picked.reoffered = nil end
		for _, picked in pairs(current.pendingJewelry) do picked.reoffered = nil end
		local skills = hand.kind == "spell"
		local pending = skills and current.pendingSkills or current.pendingJewelry
		if (skills or hand.kind == "jewel") and next(pending) then
			local signature = OfferSignature(hand)
			-- A close or a repeated wire hand is not a rejection. A distinct
			-- hand still offering the same outcome can corroborate a later
			-- native observation that the original state is unchanged.
			for _, card in ipairs(hand.cards or {}) do
				local key = skills and card.key or Pack(card, itemFields)
				local picked = pending[key]
				if picked and signature ~= picked.hand
					and picked.offer == Pack(card, skills and skillOfferFields or jewelryOfferFields) then
					picked.reoffered = true
				end
			end
		end
	end
	visibleDirty = true
	RefreshCards()
end

local function EffectiveContext(current)
	return current and current.active and current.level and not Pending(current)
end

-- Every observed 0.8.3 zhCN description ends with its effective recast
-- interval at a 0.1 s resolution, as AZSSPELLS cdmax does. English is unrecorded.
local intervalPatterns = { "每([%d.]+)秒施放一次。?%s*$", "[Ee]very ([%d.]+) sec" }
-- Self buffs whose description states one duration before the interval.
-- Demonic Empowerment's "持续11秒" is Session 037 seq 65-76's text; it recasts
-- when ready while a demon fights beside the hero.
local sustained = { metamorphosis = { "持续([%d.]+)秒", "for ([%d.]+) sec" },
	demonic_empowerment = { "持续([%d.]+)秒", "for ([%d.]+) sec" } }

local function Describe(key, text, spell)
	local skill = semantics[key]
	local amount = skill and skill.patterns and (not spell or Model.Number(spell) == skill.spell)
		and ParseAmount(text, skill.patterns)
	local seconds = ParseAmount(text, intervalPatterns)
	if seconds and seconds <= 0 then seconds = nil end
	local duration = seconds and sustained[key] and ParseAmount(text, sustained[key])
	if amount or seconds then return { amount = amount or nil, seconds = seconds, duration = duration or nil } end
end

function Damage.SpellTip(key, rank, text)
	local current = Context()
	if not current then return end
	local described = Describe(key, text)
	local previous = current.tips[key]
	-- This is already an effective native description. It needs the current
	-- rank and context, not a separate quiet-buff sheet.
	local eligible = EffectiveContext(current) and described and rank and current.ranks[key] == rank
	if eligible and previous and previous.rank == rank and previous.text == text then return end
	if eligible or previous then
		if eligible then described.revision, described.rank, described.text = revision, rank, text end
		current.tips[key] = eligible and described or nil
		visibleDirty = true
		RefreshCards()
	end
end

function Damage.CardTip(index, text)
	local current, hand = Context(), AZS_CARDS
	if not (EffectiveContext(current) and hand and current.offer == hand and hand.kind == "spell") then return end
	local card = hand.cards and hand.cards[index]
	local described = card and Describe(card.key, text, card.spell)
	if not described then return end
	described.revision = revision
	current.offerTips[card] = described
	visibleDirty = true
	RefreshCards()
end

-- Diagnostic tips use this observation context even for unsupported spells.
function Damage.TipContext(key)
	local current = Context()
	return revision, current and current.ranks[key]
end

local function DirectBoost(card, skill, offered)
	local found
	for _, affix in ipairs(Model.Boosts(card.lines) or {}) do
		if affix.code == "d" then
			if found then return end
			found = affix
		elseif not offered and skill.independent and skill.patterns and not skill.independent[affix.code] then
			return
		end
	end
	if not (found and found.before and found.after and found.after > found.before) then return end
	-- The cumulative demon value is already provided by the offer, even
	-- when rounding or other native factors change the implied multiplier.
	if offered or not skill.patterns then return found end
	-- Since Reborn 0.8.9 a skill's card lines add up. The wire gives integer
	-- percentages, so each of the three values can be half a point off.
	if math.abs(found.before + found.amount - found.after) <= 1.5 then return found end
end

local function SpellDamage(current, card, queued)
	local skill = semantics[card.key]
	if not (skill and Model.Number(card.spell) == skill.spell) then return nil, "skill_scope" end
	local wireTip = current.offerTips and current.offerTips[card]
	local offered = wireTip and wireTip.amount
	local new = Model.Number(card.new)
	local rank = Model.Number(card.rank)
	local observedRank = current.ranks[card.key]
	local acquisition = new == 1 and rank == 1 and not observedRank
	if acquisition and skill.patterns then
		if queued then return nil, "run_scope" end
		if offered then return { unit = skill.unit, after = offered } end
		return nil, "offer_tip"
	end
	if new ~= 0 and not (acquisition and skill.unit == "demon") then return nil, "skill_scope" end
	local boost = DirectBoost(card, skill, offered)
	if not boost then return nil, "skill_affix" end
	if not acquisition and (not rank or rank < 2 or (observedRank and rank ~= observedRank + 1)) then
		return nil, "skill_rank"
	end
	if skill.unit == "demon" then return { unit = skill.unit, before = boost.before, after = boost.after } end
	if queued then return nil, "run_scope" end
	local tip = current.tips[card.key]
	if not EffectiveContext(current) then return nil, "pending_choice" end
	if not (tip and tip.amount) or tip.rank + 1 ~= rank or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= tip.text then
		if offered then return { unit = skill.unit, after = offered } end
		return nil, "effective_tip"
	end
	if offered then return { unit = skill.unit, before = tip.amount, after = offered } end
	if not skill.independent then return nil, "offer_tip" end
	local ratio = Model.DamageRatio(boost.before, boost.after)
	return { unit = skill.unit, before = tip.amount, after = math.floor(tip.amount * ratio + 0.5) }
end

-- Skill-local wire totals are raw, so any excess above the cap is known.
local function SkillCapState(before, after, cap)
	local state = before >= cap and "at_cap" or after < cap and "effective"
		or after == cap and "reaches_cap" or "overflow"
	return { state = state, value = cap, scope = "skill",
		effectiveBefore = math.min(before, cap), effectiveAfter = math.min(after, cap) }
end

-- A character sheet arrives already held to its cap and rounded to a whole
-- percent (66.8 shows as 67), so a sheet at the cap hides how far the raw
-- total exceeds it and may sit half a point below. Such a pick is treated as
-- no gain: at most half a point of it can still apply.
local function CharacterCapState(before, gain, cap, growth)
	local after = before + gain
	local state = before >= cap and (growth and "item_growth_no_gain" or "at_cap")
		or after < cap - 1e-9 and "effective" or after <= cap + 1e-9 and "reaches_cap" or "overflow"
	return { state = state, value = cap, scope = "character",
		effectiveBefore = math.min(before, cap), effectiveAfter = math.min(after, cap) }
end

local function Boost(card, code)
	local found
	for _, boost in ipairs(Model.Boosts(card.lines) or {}) do
		if boost.code == code then
			if found then return end
			found = boost
		end
	end
	return found
end

local function SkillRank(current, card)
	local new, rank, observed = Model.Number(card.new), Model.Number(card.rank), current.ranks[card.key]
	if new == 1 and rank == 1 and not observed then return "acquisition" end
	if new == 0 and rank and rank >= 2 and (not observed or rank == observed + 1) then return "rank" end
end

-- The offered cumulative total of a capped skill-local line, such as Demonic
-- Knowledge's attack interval reduction. It never caps the final interval.
local function CappedLine(current, card)
	local skill = semantics[card.key]
	local cap = skill and Model.Number(card.spell) == skill.spell and Model.SkillCap(card.key, "c")
	local boost = cap and Boost(card, "c")
	if not (boost and boost.before and boost.after and boost.after >= boost.before and SkillRank(current, card)) then
		return
	end
	local state = SkillCapState(boost.before, boost.after, cap)
	-- Assumes "attack interval −X%" multiplies the interval by 1 − X, so the attack rate grows by this much.
	local rate = 100 * ((100 - state.effectiveBefore) / (100 - state.effectiveAfter) - 1)
	return { unit = "interval_reduction", code = "c", before = boost.before, after = boost.after, cap = state,
		gain = state.effectiveAfter - state.effectiveBefore, rate = rate, verifiedZero = state.state == "at_cap" or nil }
end

-- Recast interval, frequency and buff coverage from the rank-aligned current
-- description and the offered description, both native effective values.
-- The current description counts while it is the native's latest text for
-- the observed rank: the native resends a description whenever it changes.
local function Schedule(current, card, queued)
	local cooldown, lasting = Boost(card, "c"), sustained[card.key] and Boost(card, "u")
	local kind = SkillRank(current, card)
	local offered = current.offerTips and current.offerTips[card]
	if not ((cooldown or sustained[card.key]) and kind) or queued or not (offered and offered.seconds) then
		return
	end
	local tip
	if kind == "rank" then
		tip = current.tips[card.key]
		if not EffectiveContext(current) or not (tip and tip.seconds)
			or tip.rank + 1 ~= Model.Number(card.rank) or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= tip.text then
			return
		end
	end
	local before, after, results = tip and tip.seconds, offered.seconds, {}
	-- A self buff's duration, recast interval and coverage read together under its change.
	local code = lasting and "u" or cooldown and "c" or nil
	local lasts = sustained[card.key] and offered.duration and (not tip or tip.duration)
	if lasts then
		table.insert(results, { unit = "duration", code = code, before = tip and tip.duration, after = offered.duration })
	end
	table.insert(results, { unit = "cooldown", code = code, before = before, after = after })
	-- Both intervals are rounded to 0.1 s. Show a ratio only when that
	-- rounding can move it by two percent at most.
	if cooldown and before and 0.05 / before + 0.05 / after <= 0.02 then
		table.insert(results, { unit = "frequency", code = "c", gain = 100 * (before / after - 1) })
	end
	-- Valid while the buff recasts as soon as it is ready and a recast resets
	-- it to its full duration, as observed in Sessions 036 and 037.
	if lasts then
		table.insert(results, { unit = "coverage", code = code,
			before = tip and math.min(1, tip.duration / before), after = math.min(1, offered.duration / after) })
	end
	if results[1] then return results end
end

local function Spell(current, card, queued)
	local damage, reason = SpellDamage(current, card, queued)
	local extras = Schedule(current, card, queued) or {}
	local line = CappedLine(current, card)
	if line then table.insert(extras, 1, line) end
	local primary = damage or table.remove(extras, 1)
	if not primary then return nil, reason end
	if damage and Boost(card, "d") then damage.code = "d" end
	if extras[1] then primary.extras = extras end
	return primary
end

-- Every effect of a jewelry line ("伤害+20%, 暴击几率+5%", worn as
-- "伤害+115% · 暴击几率+34%") as a sheet stat, or nil when any is not one.
local function Effects(text)
	local found = {}
	for part in string.gmatch(string.gsub(text or "", " \194\183 ", ", ")..", ", "(.-),%s+") do
		local stat, value, label = PositiveEffect(part)
		if not stat then return end
		table.insert(found, { stat = stat, gain = value, label = label })
	end
	if found[1] then return found end
end

-- The stat gains a ring or trinket offer adds, each confirmed against the
-- worn jewelry where the card states a total: a growth, and since Session
-- 039 a new piece too ("伤害=57.6%=104.4%=+" beside "伤害+46.8%").
local function JewelryGain(current, card)
	if (card.slot ~= "ring" and card.slot ~= "trinket")
		or (card.mode ~= "grow" and card.mode ~= "new") then return end
	local gear = SurvivorUI_RebornJewelry()
	local rows = gear.complete and gear.items or nil
	-- The Run History isolates Endless gear until Endless's first AZSGEAR line,
	-- while the hero keeps it (Session 038 s02 seq 393-451): the rows last
	-- received in this run stand for it until then.
	if not rows and current.endless and current.jewelryRows then
		rows = {}
		for _, row in ipairs(current.jewelryRows) do
			if not row then return end
			table.insert(rows, { slotRaw = row.slot, name = row.name, icon = row.icon, effect = row.text })
		end
	end
	if not rows then return end
	local worn, count = nil, 0
	for _, row in ipairs(rows) do
		if row.slotRaw == card.slot then
			count = count + 1
			if row.name == card.name then
				if worn then return end
				worn = row
			end
		end
	end
	local effects = Effects(card.effect)
	if not effects then return end
	local stated = card.detail and card.detail ~= ""
	if card.mode == "new" then
		local used, capacity = string.match(card.note or "", " · (%d+)[ /]+(%d+)$")
		if worn or tonumber(used) ~= count or tonumber(capacity) ~= 2 or count >= 2 then return end
		if not stated then return effects end
	else
		local icon = worn and string.match(worn.icon or "", "([^\\]+)$")
		local old = worn and Effects(worn.effect)
		if not icon or icon ~= card.icon or not old or table.getn(old) ~= table.getn(effects) or not stated then return end
		for index, effect in ipairs(effects) do
			if old[index].stat ~= effect.stat then return end
		end
	end
	-- The preview totals are for the whole stat, so each change must start
	-- at the worn total and add what the card says it adds.
	local changes = Model.JewelryChanges(card.detail)
	if not changes or table.getn(changes) ~= table.getn(effects) then return end
	local gains = {}
	for index, change in ipairs(changes) do
		local effect = effects[index]
		local before = Model.Number(string.match(change.before, "^([%d.]+)%%$"))
		local after = Model.Number(string.match(change.after, "^([%d.]+)%%$"))
		if change.way ~= "+" or JewelryStat(change.label) ~= effect.stat or not (before and after)
			or math.abs(before - current.bonuses[effect.stat]) > 0.21 or math.abs((after - before) - effect.gain) > 0.21 then
			return
		end
		gains[index] = { stat = effect.stat, gain = after - before, label = change.label }
	end
	return gains
end

-- A growth stat on the native sheet: character cooldown reduction or
-- experience gain, validated against the worn jewelry like the damage sheet.
local function GrowthGain(current, card, stat, gain, label)
	local stats = current.stats
	local before = stats.growth and stats[stat]
	if not before or before < 0 then return nil, "growth_sheet" end
	local forecast = { stat = stat, statBefore = before, label = label }
	if stat == "xp" then
		forecast.unit, forecast.statAfter = "xp", before + gain
		forecast.gain = 100 * ((100 + before + gain) / (100 + before) - 1)
		return forecast
	end
	local cap = current.cdrCap
	if current.cdrAwaitingStats or not cap or before > cap or cap >= 100 then return nil, "cooldown_cap" end
	forecast.cap = CharacterCapState(before, gain, cap, card.mode == "grow")
	forecast.unit, forecast.statAfter = "frequency", forecast.cap.effectiveAfter
	if before >= cap then
		forecast.gain, forecast.verifiedZero = 0, true
		return forecast
	end
	-- The theoretical change of every cooldown still above its 20% floor.
	local function Frequency(base)
		return 100 * ((100 - base) / (100 - math.min(base + gain, cap)) - 1)
	end
	-- The sheet's whole-percent rounding moves the ratio. Show it, as a whole
	-- percent, only while that spread stays within two points or a tenth of it;
	-- otherwise the hero's reduction and its cap state still show.
	local rate = Frequency(before)
	local low = math.max(0, before - 0.5, math.min(current.bonuses.cdr, cap))
	local spread = math.abs(Frequency(math.min(low, before)) - Frequency(math.min(cap, before + 0.5)))
	if spread <= math.max(2, 0.1 * rate) then forecast.gain = rate end
	return forecast
end

-- Several damage and critical stats on one piece (image 6 of Session 039's
-- feedback: "伤害+20%, 暴击几率+5%"): one expected gain per hit that can crit.
local function Combined(current, card, gains)
	local stats = current.stats
	if current.critAwaitingStats then return nil, "critical_sheet" end
	local chance, bonus = stats.crit, stats.critd
	if not (chance and chance >= 0 and chance <= 100 and bonus and bonus >= 0) then return nil, "critical_sheet" end
	local direct, afterChance, afterBonus = 1, chance, bonus
	for _, gain in ipairs(gains) do
		if gain.stat == "dmg" then
			direct = Model.DamageRatio(stats.dmg, stats.dmg + gain.gain)
			if not direct then return nil, "no_gain" end
		elseif gain.stat == "crit" then
			if not current.critCap or chance > current.critCap then return nil, "critical_cap" end
			afterChance = CharacterCapState(chance, gain.gain, current.critCap, card.mode == "grow").effectiveAfter
		elseif gain.stat == "critd" then
			afterBonus = bonus + gain.gain
		else
			return nil, "jewelry_mixed"
		end
	end
	local relative = 100 * (Model.ExpectedHitRatio(direct, chance, bonus, afterChance, afterBonus) - 1)
	if relative <= 0 then return nil, "no_gain" end
	return { unit = "expected", gain = relative, label = gains[1].label }
end

local function Jewelry(current, card)
	if card.slot ~= "ring" and card.slot ~= "trinket" then return nil, "jewelry_scope" end
	if not EffectiveContext(current) then return nil, "pending_choice" end
	if not current.jewelry then return nil, "worn_jewelry" end
	local gains = JewelryGain(current, card)
	if not gains then return nil, "jewelry_delta" end
	if not current.stats then return nil, "character_sheet" end
	local stats = current.stats
	if gains[2] then return Combined(current, card, gains) end
	local stat, gain, label = gains[1].stat, gains[1].gain, gains[1].label
	if stat == "cdr" or stat == "xp" then return GrowthGain(current, card, stat, gain, label) end
	if stat == "dmg" then
		local ratio = Model.DamageRatio(stats.dmg, stats.dmg + gain)
		local relative = ratio and 100 * (ratio - 1)
		-- A tiny positive gain stays a forecast; presentation decides its rounding.
		if relative and relative > 0 then
			return { unit = "direct", gain = relative, stat = stat, statBefore = stats.dmg, statAfter = stats.dmg + gain,
				label = label }
		end
		return nil, "no_gain"
	end

	-- The chance is already capped on the sheet. A chance upgrade needs
	-- the separate cap packet to bound the change at this hero's limit.
	if current.critAwaitingStats then return nil, "critical_sheet" end
	local chance, bonus = stats.crit, stats.critd
	if not (chance and chance >= 0 and chance <= 100 and bonus and bonus >= 0) then return nil, "critical_sheet" end
	local afterChance, afterBonus, cap = chance, bonus, nil
	if stat == "crit" then
		if not current.critCap or chance > current.critCap then return nil, "critical_cap" end
		cap = CharacterCapState(chance, gain, current.critCap, card.mode == "grow")
		afterChance = cap.effectiveAfter
	else
		afterBonus = bonus + gain
	end
	local relative = 100 * (Model.ExpectedHitRatio(1, chance, bonus, afterChance, afterBonus) - 1)
	if relative > 0 or (cap and afterChance == chance) then
		local before, after = chance, afterChance
		if stat == "critd" then before, after = bonus, afterBonus end
		return { unit = "expected", gain = relative, stat = stat, statBefore = before, statAfter = after, label = label,
			cap = cap, verifiedZero = relative == 0 or nil }
	end
	return nil, "no_gain"
end

-- 60 run seconds: long enough for slow cooldowns, short enough to reflect the current build.
-- The API keeps 125 seconds of history and allows windows of 5 to 120.
local SHARE_WINDOW = 60

-- A skill's share of the hero's damage over the recent window, or over the run while
-- the window is unavailable (the run's first seconds, a /reload). Demonic Knowledge
-- raises its demons' damage, so its share is the summons' lines.
function Damage.SkillShare(key)
	if not (key and AZS_GetMeterContext and AZS_GetMeterSnapshot) then return end
	local ok, context = pcall(AZS_GetMeterContext)
	if not (ok and type(context) == "table" and context.runId) then return end
	local function Read(window)
		local read, snap = pcall(AZS_GetMeterSnapshot, { apiVersion = 1, runId = context.runId, metric = "damage",
			scope = "self", period = "run", groupBy = "source", windowSeconds = window })
		if read and type(snap) == "table" and type(snap.rows) == "table" and type(snap.totals) == "table" then return snap end
	end
	local snap, field = Read(SHARE_WINDOW), "windowAmount"
	local rate = snap and snap.totals.recentRate
	if not (rate and rate.status == "ready") then snap, field = Read(0), "displayAmount" end
	local total = snap and Model.Number(snap.totals[field])
	if not (total and total > 0) then return end
	local demons, own = key == "demonic_knowledge", 0
	if demons and not SurvivorUI_MeterIsSummon then return end
	for _, row in ipairs(snap.rows) do
		local source = type(snap.sources) == "table" and snap.sources[row.sourceKey]
		if row.sourceKey == "ability:"..key or demons and source and SurvivorUI_MeterIsSummon(source.name) then
			own = own + (Model.Number(row[field]) or 0)
		end
	end
	return own / total
end

-- A cooldown line's gain in casts, and so in the skill's damage, from the card's raw totals.
-- Rank lines multiply the remaining cooldown (cards.toml in 0.8.9: "Cooldown reduces the
-- remaining time"); the hero's reduction is assumed to multiply it as well, and the final
-- cooldown keeps 20% of the base (the Addon API). The second result is whether the pick ends
-- at that floor. Self buffs gain coverage rather than damage, and Demonic Knowledge's line is
-- its demons' attack interval (CappedLine), so neither has one.
function Damage.CooldownGain(key, before, after, heroReduction)
	if sustained[key] or Model.SkillCap(key, "c") or not (before and after) or before >= 100 or after >= 100 then return end
	local hero = 1 - math.min(math.max(heroReduction or 0, 0), 80) / 100
	local from, to = math.max((1 - before / 100) * hero, 0.2), math.max((1 - after / 100) * hero, 0.2)
	return 100 * (from / to - 1), to <= 0.2
end

function Damage.Preview(hand, card)
	if not card or (SurvivorUIDB and SurvivorUIDB.rebornDamagePreview == false) then return end
	local current = Context()
	local level = Model.Number(hand.lvl)
	if not current or not current.active then return nil, "run_scope" end
	-- Level-ups queued during one fight keep their own hand level. Only
	-- level-dependent native descriptions need it to match the run.
	local queued = level and level ~= current.level
	if hand.kind == "spell" then return Spell(current, card, queued) end
	if queued then return nil, "run_scope" end
	if hand.kind == "jewel" then return Jewelry(current, card) end
end

local function MatchingSheet(current, stats, legacy, fields)
	local baseline = current.gearBaseline
	if not baseline then return true end
	-- An unchanged resend under the same worn sheet effects repeats values
	-- that already passed this check, possibly through the paired legacy sheet.
	local accepted = current.acceptedSheet
	-- A sheet accepted for damage alone has not passed the growth check.
	local resent = accepted ~= nil and (fields ~= growthFields or accepted.growth)
	for _, stat in ipairs(fields) do
		resent = resent and accepted[stat] == stats[stat] and accepted.bonuses[stat] == stats.bonuses[stat]
	end
	if resent then return true end
	for _, stat in ipairs(fields) do
		local change = current.bonuses[stat] - baseline.bonuses[stat]
		local before, after = baseline[stat], stats[stat]
		if change ~= 0 or (before and after) then
			if not before or not after then return false end
			local expected = before + change
			if (stat == "crit" or stat == "cdr") and change ~= 0 then
				local cap = stat == "crit" and current.critCap or current.cdrCap
				if not cap or (before >= cap and change < 0) then return false end
				expected = math.min(expected, cap)
			end
			if math.abs(after - expected) > 1 then
				-- A paired legacy sheet can attest the same whole-percent
				-- damage and the exact worn contribution if another source
				-- changed the remainder of the aggregate: in Session 038 each
				-- of 17 guardian kills added 5 points with the jewelry unchanged.
				local paired = stat == "dmg" and math.abs(after - before) > 1
					and legacy and legacy.dmg and legacy.gdmg
					and math.abs((legacy.dmg - 1) * 100 - after) <= 0.51
					and math.abs(legacy.gdmg * 100 - current.bonuses.dmg) <= 0.21
				if not paired then return false end
			end
		end
	end
	return true
end

local function ObserveLegacy()
	local current = Context()
	if not current or type(AZS_STATS) ~= "table" or not GetTime then return end
	current.legacy = { at = GetTime(), dmg = Model.Number(AZS_STATS.dmg), gdmg = Model.Number(AZS_STATS.gdmg) }
end

local function ObserveStats()
	local current = Context()
	if not current or type(AZS_RUNSTATS) ~= "table" then return end
	local stats = { bonuses = current.bonuses }
	for _, field in ipairs(sheetFields) do stats[field] = Model.Number(AZS_RUNSTATS[field]) end
	for _, field in ipairs(growthFields) do stats[field] = Model.Number(AZS_RUNSTATS[field]) end
	local legacy = current.legacy
	current.legacy = nil
	if legacy and GetTime() - legacy.at > 0.25 then legacy = nil end
	local eligible = EffectiveContext(current) and current.jewelry ~= nil and stats.dmg ~= nil
		and MatchingSheet(current, stats, legacy, sheetFields)
	stats.growth = eligible and MatchingSheet(current, stats, nil, growthFields) or nil
	local previous = current.stats
	local damageChanged = current.observedDamage ~= nil and current.observedDamage ~= stats.dmg
	current.observedDamage = stats.dmg
	current.stats = eligible and stats or nil
	if eligible then
		current.acceptedSheet = stats
		current.critAwaitingStats, current.cdrAwaitingStats = nil, nil
		current.gearBaselineMatched = current.gearBaseline ~= nil or nil
	end
	if damageChanged then
		Invalidate()
	elseif (previous ~= nil) ~= (current.stats ~= nil)
		or previous and (stats.crit ~= previous.crit or stats.critd ~= previous.critd
			or stats.cdr ~= previous.cdr or stats.xp ~= previous.xp or stats.growth ~= previous.growth) then
		visibleDirty = true
	end
	Research("stats", AZS_RUNSTATS)
	RefreshCards()
end

local function ObserveCaps()
	local caps = {}
	for _, stat in ipairs({ "crit", "cdr" }) do
		local cap = type(AZS_CAPS) == "table" and Model.Number(AZS_CAPS[stat]) or nil
		if cap and cap >= 0 and cap <= 100 then caps[stat] = cap end
	end
	local current = Context()
	if not current then
		if SurvivorUI_RebornActive() and AZS_ZONE and tonumber(AZS_ZONE.hub) ~= 1 then earlyCaps = caps end
		return
	end
	if current.critCap ~= caps.crit or current.cdrCap ~= caps.cdr then
		if current.critCap and current.critCap ~= caps.crit then current.critAwaitingStats = true end
		if current.cdrCap and current.cdrCap ~= caps.cdr then current.cdrAwaitingStats = true end
		current.critCap, current.cdrCap = caps.crit, caps.cdr
		visibleDirty = true
		Research("caps")
		RefreshCards()
	end
end

local function ObserveBuffs(field, rows, id)
	if type(rows) ~= "table" then return end
	local current = Context()
	if not current then
		if SurvivorUI_RebornActive() and AZS_ZONE and tonumber(AZS_ZONE.hub) ~= 1 then earlyBuffs[field] = rows end
		return
	end
	local parts = {}
	for _, row in ipairs(rows) do table.insert(parts, Pack(row, { id, "stacks" })) end
	table.sort(parts)
	local signature = table.concat(parts, "|")
	-- Buff edges keep the sheet and tips: Session 038's 292 edges left the
	-- character sheet unchanged, and the server resends AZSSTATS and
	-- AZSSPELLTIPS whenever their values change.
	if current[field] ~= signature then
		current[field] = signature
		Research(field)
	elseif SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() and not current[field.."Repeat"] then
		current[field.."Repeat"] = true
		Research(field.."_repeat")
	end
end

local function ObserveRun()
	local current = Context()
	if current then
		if earlyCaps then current.critCap, current.cdrCap, earlyCaps = earlyCaps.crit, earlyCaps.cdr, nil end
		if next(earlyEquipment) or next(earlyBuffs) then
			if earlyEquipment.jewelry then Damage.Equipment("jewelry", earlyEquipment.jewelry) end
			if earlyEquipment.armor then Damage.Equipment("armor", earlyEquipment.armor) end
			if earlyBuffs.buffs then ObserveBuffs("buffs", earlyBuffs.buffs, "spell") end
			if earlyBuffs.playerBuffs then ObserveBuffs("playerBuffs", earlyBuffs.playerBuffs, "key") end
			earlyEquipment, earlyBuffs = {}, {}
		end
		Research("run")
	end
	RefreshCards()
end

if AZS and type(AZS.On) == "function" then
	AZS.On("AZSZONE", function() Reset(); RefreshCards() end)
	AZS.On("AZS", ObserveLegacy)
	AZS.On("AZSSTATS", ObserveStats)
	AZS.On("AZSCAPS", ObserveCaps)
	AZS.On("AZSBUFFS", function() ObserveBuffs("buffs", AZS_BUFFS, "spell") end)
	AZS.On("AZSPLAYERBUFFS", function() ObserveBuffs("playerBuffs", AZS_PLAYER_BUFFS, "key") end)
	AZS.On("AZSRUN", ObserveRun)
	AZS.On("AZSCARDS", ObserveOffer)
	AZS.On("AZSCARDTIP", function(message)
		local slot, description = string.match(message or "", "^i=(%d+);text=(.*)$")
		if slot then Damage.CardTip(tonumber(slot), description) end
	end)
end
