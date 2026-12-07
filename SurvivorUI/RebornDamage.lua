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
			unhasted = {}, pendingSkills = {}, pendingJewelry = {} }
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
				-- A legendary amulet's lines remake its one spell ("重塑：炎爆术 · 目标+1 · 伤害+20%",
				-- bonus "legendary:pyroblast"); the sheet and the cards' jewelry totals leave them out
				-- (Session 059: totals 24, 71.4 and 104.5 matched the rings and trinkets alone).
				-- Another amulet's do count: Prestor's +16% damage and +4% crit moved the sheet by both
				-- (Session 057 seq 402).
				if not string.find(tostring(row.bonus or ""), "^legendary:") then
					for line in string.gmatch(string.gsub(row.text or "", " · ", "\n"), "[^\n]+") do
						local stat, amount = PositiveEffect(line)
						if stat then bonuses[stat] = bonuses[stat] + amount end
					end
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
				current.gearBaseline, current.gearBaselineMatched, current.sheetDrift = nil, nil, nil
			end
			current.bonuses, current.jewelryItems, current.jewelryRows = bonuses, items, rows
		end
		InvalidateStats(current)
		current[kind] = signature
		Research(kind)
		if kind == "armor" and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
			SurvivorUI_RebornRecord("native_armor", { rows = rows })
		end
	elseif settled then
		Research("jewelry_reobserved")
	end
	-- The native resends the sheet only when it changes: a legendary amulet and each of its
	-- empowerings brought none (Session 069 seq 1326-1335 and 1491-1499), and every jewelry
	-- card waited for the next sheet-changing pick. A settled pick that moved no worn sheet
	-- bonus, with no sheet seen since, keeps the sheet accepted at the pick.
	local sheet = current.pickSheet
	if settled and sheet and not current.stats and not Pending(current) and current.observedDamage == sheet.dmg then
		local unchanged = true
		for stat, value in pairs(current.bonuses) do
			unchanged = unchanged and math.abs(value - sheet.bonuses[stat]) < 1e-6
		end
		if unchanged then
			sheet.bonuses, current.stats = current.bonuses, sheet
			current.gearBaselineMatched = current.gearBaseline ~= nil or nil
			Invalidate()
		end
	end
	RefreshCards()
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
			current.gearBaseline, current.sheetDrift = current.stats, nil
		end
		current.gearBaselineMatched, current.pickSheet = nil, current.stats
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
-- English descriptions are unrecorded: only these two self buffs keep their
-- assumed English duration ("for 12 sec").
local sustained = { metamorphosis = { "for ([%d.]+) sec" }, demonic_empowerment = { "for ([%d.]+) sec" } }
-- Every number of these forms in order; a duration line changes the first
-- duration and an area line the first distance (Sessions 047-051: 9码 → 12码,
-- 持续11.2秒 → 持续14秒), while the cast range ("30码范围内") stays.
local durationPatterns = { "持续([%d.]+)秒", "在([%d.]+)秒内" }
-- A spell's own floor in seconds above 20% of its base cooldown (min_cast_interval in the
-- 0.8.11 class content; the public Data API does not carry it). Every reduction and haste
-- respects it. Soul Fire's 1 s is above its 0.86 s; no other spell of any class has one.
local minimumIntervals = { soul_fire = 1.0, divine_shield = 12.0 }

local function CooldownFloor(key)
	local base = SurvivorUI_RebornSpellCooldowns and SurvivorUI_RebornSpellCooldowns[key]
	return base and base > 0 and math.max(0.2 * base, minimumIntervals[key] or 0) or nil
end

local distancePatterns = { "([%d.]+)码" }

local function Numbers(text, patterns)
	local found = {}
	for _, pattern in ipairs(patterns) do
		local from = 1
		while true do
			local first, last, value = string.find(text, pattern, from)
			if not first then break end
			table.insert(found, { at = first, value = Model.Number(value) })
			from = last + 1
		end
	end
	table.sort(found, function(a, b) return a.at < b.at end)
	return found
end

-- The zhCN description's kind, from the 0.8.13 wording of every recorded class
-- (Sessions 033-051). A self buff states its duration at the end of its first
-- sentence with no distance or damage ("使你造成的所有伤害提高35%，持续12秒。",
-- "你的冷却时间加快40%，持续12秒。"); a ground spell strikes a spot it lands on
-- ("落在…该处周围9码范围内的所有敌人每1秒受到81点冰霜伤害，持续7秒。").
local function Kind(text, described)
	if not string.find(text, "施放一次", 1, true) then return end
	described.classified = true
	local first = string.match(text, "^(.-)。") or text
	local lasting = string.match(first, "，持续([%d.]+)秒$")
	if lasting and not string.find(first, "码", 1, true) and not string.find(first, "点", 1, true) then
		described.duration = Model.Number(lasting)
		described.haste = Model.Number(string.match(first, "冷却时间加快([%d.]+)%%"))
	end
	described.shield = Model.Number(string.match(text, "吸收相当于你最大生命值([%d.]+)%%"))
	described.ground = string.find(text, "该处周围[%d.]+码范围内的所有敌人每[%d.]+秒受到") ~= nil
	-- The seconds its damage lasts, not a slow's or a root's: a damage over time
	-- deals its total over them, and Session 002's Curse of Agony dealt 39836 in
	-- 10.6 s and 44900 in 12 s; a ground spell keeps striking for them.
	described.lasting = Model.Number(string.match(text, "在([%d.]+)秒内造成")
		or described.ground and string.match(text, "每[%d.]+秒受到.-伤害，持续([%d.]+)秒"))
	-- "造成92点火焰伤害", "受到81点冰霜伤害": a school name of at most six characters (18 bytes) between.
	local from = 1
	while not described.damage do
		local _, close = string.find(text, "%d点", from)
		if not close then break end
		described.damage = string.find(string.sub(text, close + 1, close + 18), "伤害", 1, true) ~= nil
		from = close + 1
	end
	described.durations, described.distances = Numbers(text, durationPatterns), Numbers(text, distancePatterns)
end

local function Describe(key, text, spell)
	local skill = semantics[key]
	local amount = skill and skill.patterns and (not spell or Model.Number(spell) == skill.spell)
		and ParseAmount(text, skill.patterns)
	local seconds = ParseAmount(text, intervalPatterns)
	if seconds and seconds <= 0 then seconds = nil end
	if not (amount or seconds) then return end
	local described = { amount = amount or nil, seconds = seconds, text = text }
	if seconds then Kind(text, described) end
	if seconds and not described.classified and sustained[key] then described.duration = ParseAmount(text, sustained[key]) end
	return described
end

-- The first number of a kind that differs between two descriptions of one
-- spell, when both list the same count of them.
local function Changed(before, after)
	if not (before and after) or table.getn(before) ~= table.getn(after) then return end
	for index, number in ipairs(before) do
		if number.value ~= after[index].value then return number.value, after[index].value end
	end
end

-- The strongest haste self buff among the hero's spells, held to AZS_CAPS.haste,
-- and whether it runs now. Sessions 047-051: while Icy Veins runs, every
-- description and AZS_SPELLS cdmax read 40% shorter (fireball 0.8 → 0.5 s),
-- still no shorter than 20% of the base (pyroblast 2.3 → 1.4 s).
local function Haste(current)
	local best
	for key, tip in pairs(current.tips) do
		if tip.haste and tip.haste > 0 and tip.haste < 100 then
			local cap = type(AZS_CAPS) == "table" and Model.Number(AZS_CAPS.haste)
			local share = (cap and math.min(tip.haste, cap) or tip.haste) / 100
			if not best or share > best.share then best = { key = key, share = share, tip = tip } end
		end
	end
	if not best then return end
	local spell
	for _, row in ipairs(type(AZS_SPELLS) == "table" and AZS_SPELLS or {}) do
		if type(row) == "table" and row.key == best.key then spell = Model.Number(row.spell) end
	end
	for _, buff in ipairs(type(AZS_BUFFS) == "table" and AZS_BUFFS or {}) do
		if spell and type(buff) == "table" and Model.Number(buff.spell) == spell then best.active = true end
	end
	return best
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
		if eligible then described.revision, described.rank = revision, rank end
		current.tips[key] = eligible and described or nil
		local haste = eligible and described.seconds and Haste(current)
		if eligible and described.seconds and not (haste and haste.active) then
			current.unhasted[key] = { rank = rank, seconds = described.seconds }
		end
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

-- Intervals returns the recast interval before and after a rank card without the haste
-- buff ({ before, after, gain, floored }) and while it runs (the same with key and the haste
-- buff's coverage), then the unhasted interval before the card. The state the hero is in reads
-- the native descriptions; the other is the unhasted interval times the haste's slowdown, or
-- divided by it, held to the floor.
-- Gains come from the card's raw totals, which the 0.1 s rounding of the seconds would blur.
local function Intervals(current, card)
	local floor = CooldownFloor(card.key)
	local tip = current.tips[card.key]
	local offered = current.offerTips and current.offerTips[card]
	if not (floor and tip and tip.seconds and offered and offered.seconds and EffectiveContext(current)
		and tip.rank + 1 == Model.Number(card.rank) and AZS_SPELLTIPS and AZS_SPELLTIPS[card.key] == tip.text) then
		return
	end
	local line = Boost(card, "c")
	local ratio = line and line.before and line.after and line.before < 100 and line.after < 100
		and (100 - line.after) / (100 - line.before) or 1
	local haste = Haste(current)
	local slower = haste and 1 - haste.share or 1
	local unhasted
	if not (haste and haste.active) then
		unhasted = tip.seconds
	else
		-- The description received at this rank without the haste is the native's own value.
		-- Dividing the hasted one by the slowdown multiplies its 0.05 s rounding: Icy Veins'
		-- 11 s became 18.33 s. It still has to fit the hasted description, which a sheet
		-- change since then would break.
		local kept = current.unhasted[card.key]
		if kept and kept.rank == tip.rank
			and math.abs(math.max(kept.seconds * slower, floor) - tip.seconds) <= 0.05 * slower + 0.05 + 1e-9 then
			unhasted = kept.seconds
		elseif tip.seconds > floor + 0.05 then
			unhasted = tip.seconds / slower
		end
	end
	local function Tenth(seconds) return math.floor(seconds * 10 + 0.5) / 10 end
	local function State(factor, native)
		local result = native and { before = tip.seconds, after = offered.seconds } or {}
		if unhasted then
			local from, to = math.max(unhasted * factor, floor), math.max(unhasted * ratio * factor, floor)
			result.gain, result.floored = 100 * (from / to - 1), to <= floor + 1e-9
			-- Modelled seconds at the descriptions' 0.1 s resolution.
			if not native then result.before, result.after = Tenth(from), Tenth(to) end
		elseif native then
			result.gain, result.floored = 0, true
		end
		if result.before then return result end
	end
	local active = haste and haste.active
	local plain, hasted = State(1, not active), haste and State(slower, active)
	if hasted then
		local own = haste.tip
		hasted.key = haste.key
		hasted.coverage = own.duration and own.seconds and math.min(1, own.duration / own.seconds)
	end
	return plain, hasted, unhasted
end

-- Recast interval, frequency and buff coverage from the rank-aligned current
-- description and the offered description, both native effective values.
-- The current description counts while it is the native's latest text for
-- the observed rank: the native resends a description whenever it changes.
-- Seconds, yards and shares of maximum health do not change with the level, so a hand
-- whose level differs from the run's reads too: 63 of Sessions 047-051's 194 spell hands.
local function Schedule(current, card)
	local kind = SkillRank(current, card)
	local offered = current.offerTips and current.offerTips[card]
	if not kind or not (offered and offered.seconds) then return end
	local tip
	if kind == "rank" then
		tip = current.tips[card.key]
		if not EffectiveContext(current) or not (tip and tip.seconds)
			or tip.rank + 1 ~= Model.Number(card.rank) or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= tip.text then
			return
		end
	end
	local cooldown, lasting, area, strength = Boost(card, "c"), Boost(card, "u"), Boost(card, "a"), Boost(card, "b")
	local lasts = offered.duration and (not tip or tip.duration)
	if not (cooldown or lasts or (tip and (lasting or area)) or (strength and offered.shield)) then return end
	local before, after, results = tip and tip.seconds, offered.seconds, {}
	-- A self buff's duration, recast interval and coverage read together under its change.
	local code = lasting and "u" or cooldown and "c" or nil
	if lasts then
		table.insert(results, { unit = "duration", code = code, before = tip and tip.duration, after = offered.duration })
	elseif lasting and tip then
		-- The offered description is the next rank's (Sessions 047-051: every card tip
		-- matched the description after the pick), so the duration it changed is the line's.
		local from, to = Changed(tip.durations, offered.durations)
		if from then table.insert(results, { unit = "duration", code = "u", before = from, after = to }) end
	end
	if area and tip then
		local from, to = Changed(tip.distances, offered.distances)
		if from then table.insert(results, { unit = "radius", code = "a", before = from, after = to }) end
	end
	if strength and offered.shield then
		table.insert(results, { unit = "absorb", code = "b", before = tip and tip.shield, after = offered.shield })
	end
	-- Without the haste buff and while it runs, when the floor is known.
	local plain, hasted = Intervals(current, card)
	if cooldown or lasts then
		local entry = { unit = "cooldown", code = lasts and code or "c", before = before, after = after }
		if plain or hasted then
			entry.before, entry.after, entry.hasted = plain and plain.before, plain and plain.after, hasted
		end
		table.insert(results, entry)
	end
	-- Both intervals are rounded to 0.1 s. Show a ratio only when that
	-- rounding can move it by two percent at most.
	if cooldown and before and 0.05 / before + 0.05 / after <= 0.02 then
		table.insert(results, { unit = "frequency", code = "c", gain = 100 * (before / after - 1) })
	end
	-- Valid while the buff recasts as soon as it is ready and a recast resets
	-- it to its full duration, as observed in Sessions 036 and 037.
	if lasts then
		local function Cover(duration, seconds) return duration and seconds and math.min(1, duration / seconds) end
		local entry = { unit = "coverage", code = code, before = Cover(tip and tip.duration, before), after = Cover(offered.duration, after) }
		if plain or hasted then
			entry.before, entry.after = Cover(tip and tip.duration, plain and plain.before), Cover(offered.duration, plain and plain.after)
			entry.hasted = hasted and { key = hasted.key, before = Cover(tip and tip.duration, hasted.before),
				after = Cover(offered.duration, hasted.after) }
		end
		table.insert(results, entry)
	end
	if results[1] then return results end
end

local function Spell(current, card, queued)
	local damage, reason = SpellDamage(current, card, queued)
	local extras = Schedule(current, card) or {}
	local line = CappedLine(current, card)
	if line then table.insert(extras, 1, line) end
	local primary = damage or table.remove(extras, 1)
	if not primary then return nil, reason end
	if damage and Boost(card, "d") then damage.code = "d" end
	if extras[1] then primary.extras = extras end
	return primary
end

-- A tiered jewel (the Ashen Band, whose name and icon change with every pick)
-- ends its line with its pick rules: "伤害+18%, 暴击几率+4.5%, 每次选择提升一阶,
-- 最多选择4次" (Sessions 038 and 039 of December 5). English wording is unrecorded.
local TIER_RULE = "每次选择提升一阶"
local function PickRule(part)
	part = Trim(part)
	return part == TIER_RULE or string.find(part, "^最多选择%d+次$") ~= nil
end

-- Every effect of a jewelry line ("伤害+20%, 暴击几率+5%", worn as
-- "伤害+115% · 暴击几率+34%") as a sheet stat, or nil when any is not one,
-- and whether the line is a tiered jewel's.
local function Effects(text)
	local found, tiered = {}, false
	for part in string.gmatch(string.gsub(text or "", " \194\183 ", ", ")..", ", "(.-),%s+") do
		if PickRule(part) then
			tiered = tiered or Trim(part) == TIER_RULE
		else
			local stat, value, label = PositiveEffect(part)
			if not stat then return end
			table.insert(found, { stat = stat, gain = value, label = label })
		end
	end
	if found[1] then return found, tiered end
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
	local effects, tiered = Effects(card.effect)
	if not effects then return end
	-- A tiered jewel's growth already shows the next tier's name and icon
	-- ("灰烬无尽毁灭指环" over a worn "灰烬无双毁灭指环", December 5 Session 039),
	-- so it grows the one tiered piece worn in its slot.
	local worn, count, tieredWorn = nil, 0, nil
	for _, row in ipairs(rows) do
		if row.slotRaw == card.slot then
			count = count + 1
			if row.name == card.name then
				if worn then return end
				worn = row
			elseif tiered and card.mode == "grow" and select(2, Effects(row.effect)) then
				tieredWorn = tieredWorn == nil and row or false
			end
		end
	end
	if not worn and tieredWorn then worn = tieredWorn end
	local stated = card.detail and card.detail ~= ""
	if card.mode == "new" then
		local used, capacity = string.match(card.note or "", " · (%d+)[ /]+(%d+)$")
		if worn or tonumber(used) ~= count or tonumber(capacity) ~= 2 or count >= 2 then return end
		if not stated then return effects end
	else
		local icon = worn and string.match(worn.icon or "", "([^\\]+)$")
		local old = worn and Effects(worn.effect)
		if not icon or (icon ~= card.icon and not tiered) or not old or table.getn(old) ~= table.getn(effects)
			or not stated then return end
		for index, effect in ipairs(effects) do
			if old[index].stat ~= effect.stat then return end
		end
	end
	-- The preview totals are for the whole stat, so each change must start
	-- at the worn total and add what the card says it adds. The native leaves
	-- out a stat no worn jewelry has yet: a new Ashen Band beside a crit ring
	-- states only "暴击几率=17.9%=32.3%=+" (December 5 Session 038 seq 1407).
	local changes = Model.JewelryChanges(card.detail)
	if not changes then return end
	local gains, cursor = {}, 1
	for index, effect in ipairs(effects) do
		local change = changes[cursor]
		if change and JewelryStat(change.label) == effect.stat then
			local before = Model.Number(string.match(change.before, "^([%d.]+)%%$"))
			local after = Model.Number(string.match(change.after, "^([%d.]+)%%$"))
			if change.way ~= "+" or not (before and after) or math.abs(before - current.bonuses[effect.stat]) > 0.21
				or math.abs((after - before) - effect.gain) > 0.21 then
				return
			end
			gains[index] = { stat = effect.stat, gain = after - before, label = change.label }
			cursor = cursor + 1
		elseif current.bonuses[effect.stat] <= 0.21 then
			gains[index] = { stat = effect.stat, gain = effect.gain, label = effect.label }
		else
			return
		end
	end
	if changes[cursor] then return end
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

-- A cooldown line's gain in casts, and so in the skill's damage, from the card's raw totals.
-- Rank lines multiply the remaining cooldown (cards.toml in 0.8.9: "Cooldown reduces the
-- remaining time"); the hero's reduction is assumed to multiply it as well, and the final
-- cooldown keeps 20% of the base (the Addon API). The second result is whether the pick ends
-- at that floor. Self buffs gain coverage rather than damage, and Demonic Knowledge's line is
-- its demons' attack interval (CappedLine), so neither has one.
--
-- For an offered card with a classified zhCN description, the interval comes from the
-- rank-aligned description instead, and the floor from the spell's public base cooldown:
-- Sessions 047-051 show talents shortening single spells beyond the sheet. Self buffs,
-- shields, spells that deal no damage and ground spells, whose areas a faster recast mostly
-- stacks on the same spot, return nothing. The third result is the gain while the hero's
-- haste buff runs: { key, gain, floored, coverage }.
-- A duration line's gain in the damage one cast deals: the seconds its damage lasts,
-- for a damage over time or a ground spell; none for a slow's, a root's or a buff's.
function Damage.DurationGain(card)
	local current = scope
	local tip = current and current.tips[card.key]
	local offered = current and current.offerTips and current.offerTips[card]
	if not (tip and offered and tip.lasting and offered.lasting and tip.lasting > 0 and EffectiveContext(current)
		and tip.rank + 1 == Model.Number(card.rank) and AZS_SPELLTIPS and AZS_SPELLTIPS[card.key] == tip.text) then
		return
	end
	return 100 * (offered.lasting / tip.lasting - 1)
end

function Damage.CooldownGain(card, before, after, heroReduction)
	local key = type(card) == "table" and card.key or card
	if Model.SkillCap(key, "c") or not (before and after) or before >= 100 or after >= 100 then return end
	if type(card) == "table" and scope then
		local offered = scope.offerTips and scope.offerTips[card]
		local described = offered or scope.tips[key]
		if not described and AZS_SPELLTIPS and AZS_SPELLTIPS[key] then described = Describe(key, AZS_SPELLTIPS[key]) end
		if described and described.classified then
			if described.duration or described.shield or described.ground or not described.damage then return end
			local plain, hasted = Intervals(scope, card)
			local during = hasted and { key = hasted.key, gain = hasted.gain, floored = hasted.floored, coverage = hasted.coverage }
			return plain and plain.gain, plain and plain.floored, during
		end
	end
	if sustained[key] then return end
	local hero = 1 - math.min(math.max(heroReduction or 0, 0), 80) / 100
	local from, to = math.max((1 - before / 100) * hero, 0.2), math.max((1 - after / 100) * hero, 0.2)
	return 100 * (from / to - 1), to <= 0.2
end

-- The skill total at which a rank's cooldown line reaches the floor. Rank lines multiply the
-- remaining cooldown, so the hero's reduction puts it at 1 - 0.2 / (1 - reduction). The sheet
-- leads: the descriptions round intervals to 0.1 s, which moves this by points. Without a
-- sheet, the rank-aligned unhasted interval stands in; unlike the sheet, it also carries
-- talents that shorten a single spell.
function Damage.CooldownCap(card, before, heroReduction)
	if Model.SkillCap(card.key, "c") or not before or before >= 100 then return end
	local floor = CooldownFloor(card.key)
	local remaining
	if heroReduction then
		remaining = (floor and floor / SurvivorUI_RebornSpellCooldowns[card.key] or 0.2)
			/ (1 - math.min(math.max(heroReduction, 0), 80) / 100)
	elseif floor and scope then
		local unhasted = select(3, Intervals(scope, card))
		remaining = unhasted and (1 - before / 100) * floor / unhasted
	end
	return remaining and math.max(100 * (1 - remaining), 0)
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
	local drift
	for _, stat in ipairs(fields) do
		local change = current.bonuses[stat] - baseline.bonuses[stat]
		local before, after = baseline[stat], stats[stat]
		if change ~= 0 or (before and after) then
			if not before or not after then return false end
			local expected = before + change + (stat == "dmg" and current.sheetDrift or 0)
			if (stat == "crit" or stat == "cdr") and change ~= 0 then
				local cap = stat == "crit" and current.critCap or current.cdrCap
				if not cap or (before >= cap and change < 0) then return false end
				expected = math.min(expected, cap)
			end
			if math.abs(after - expected) > 1 then
				-- Each lair guardian killed adds 5 points to the sheet's damage for the rest
				-- of the run, one resent sheet per kill (Session 038's 17 kills; Sessions
				-- 052-059: 65 of 68 damage steps without a jewelry change). Rejecting one
				-- kept every later sheet of the run waiting on a stale baseline. A sheet still
				-- at its pre-pick value is no newer one.
				local killed = stat == "dmg" and math.abs(after - expected - 5) <= 1
					and (change == 0 or math.abs(after - before) > 1)
				if killed then
					drift = after - expected
				else
					-- A paired legacy sheet can attest the same whole-percent
					-- damage and the exact worn contribution if another source
					-- changed the remainder of the aggregate.
					local paired = stat == "dmg" and math.abs(after - before) > 1
						and legacy and legacy.dmg and legacy.gdmg
						and math.abs((legacy.dmg - 1) * 100 - after) <= 0.51
						and math.abs(legacy.gdmg * 100 - current.bonuses.dmg) <= 0.21
					if not paired then return false end
					drift = after - expected
				end
			end
		end
	end
	return true, drift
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
	local eligible, drift = EffectiveContext(current) and current.jewelry ~= nil and stats.dmg ~= nil
	if eligible then eligible, drift = MatchingSheet(current, stats, legacy, sheetFields) end
	stats.growth = eligible and MatchingSheet(current, stats, nil, growthFields) or nil
	local previous = current.stats
	local damageChanged = current.observedDamage ~= nil and current.observedDamage ~= stats.dmg
	current.observedDamage = stats.dmg
	current.stats = eligible and stats or nil
	if eligible then
		current.sheetDrift = (current.sheetDrift or 0) + (drift or 0)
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
