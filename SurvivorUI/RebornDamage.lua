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
local jewelryStats = {
	["damage"] = "dmg", ["伤害"] = "dmg",
	["critical strike"] = "crit", ["critical strike chance"] = "crit", ["critical chance"] = "crit",
	["crit chance"] = "crit", ["暴击几率"] = "crit", ["暴击率"] = "crit",
	["critical damage"] = "critd", ["crit damage"] = "critd", ["暴击伤害"] = "critd",
}

local function JewelryStat(label)
	return jewelryStats[string.lower((string.match(label or "", "^%s*(.-)%s*$")))]
end

local function PositiveEffect(line)
	line = line or ""
	local label, number = string.match(line, "^(.-)%s*%+([%d.]+)%%%s*$")
	if not label then number, label = string.match(line, "^%s*%+([%d.]+)%%%s+(.+)$") end
	local key, value = JewelryStat(label), Model.Number(number)
	if key and value and value > 0 then return key, value end
end

-- Serial numbers track observed changes, including a transition away from
-- a baseline and back. Repeated native packets carry no new state change.
local scope, revision, visibleDirty, earlyEquipment, earlyBuffs, earlyCap = nil, 0, false, {}, {}
local function Reset()
	scope, visibleDirty = nil, true
	earlyEquipment, earlyBuffs, earlyCap = {}, {}, nil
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
	if not scope or scope.run ~= run or scope.endless ~= endless then
		-- Caps describe the same hero build across Campaign and Endless.
		-- The native stream separately announces changes to these limits.
		local cap = scope and scope.run == run and scope.critCap or nil
		scope = { run = run, endless = endless, level = level, active = active, tips = {}, ranks = {},
			pendingSkills = {}, pendingJewelry = {}, critCap = cap }
		Invalidate()
	elseif scope.active ~= active then
		scope.level, scope.active = level, active
		InvalidateStats(scope)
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
	local parts, items, bonuses = {}, {}, { dmg = 0, crit = 0, critd = 0 }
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
			current.bonuses, current.jewelryItems = bonuses, items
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
	if changed or current.rankCount ~= count then
		current.ranks, current.rankCount = ranks, count
		InvalidateStats(current)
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
	current.stats = nil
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

function Damage.SpellTip(key, rank, text)
	local current = Context()
	local skill = semantics[key]
	if not (current and skill and skill.patterns) then return end
	local amount = ParseAmount(text, skill.patterns)
	local previous = current.tips[key]
	-- This is already an effective native damage description. It needs
	-- the current rank and context, not a separate quiet-buff sheet.
	local eligible = EffectiveContext(current) and amount and rank and current.ranks[key] == rank
	if eligible and previous and previous.revision == revision and previous.rank == rank and previous.text == text then return end
	if eligible or previous then
		current.tips[key] = eligible and { revision = revision, rank = rank, text = text, amount = amount } or nil
		visibleDirty = true
		RefreshCards()
	end
end

function Damage.CardTip(index, text)
	local current, hand = Context(), AZS_CARDS
	if not (EffectiveContext(current) and hand and current.offer == hand and hand.kind == "spell") then return end
	local card = hand.cards and hand.cards[index]
	local skill = card and semantics[card.key]
	if not (skill and skill.patterns and Model.Number(card.spell) == skill.spell) then return end
	local amount = ParseAmount(text, skill.patterns)
	if not amount then return end
	current.offerTips[card] = { amount = amount, revision = revision }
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
	local expected = (100 + found.before) * (1 + found.amount / 100) - 100
	-- The wire gives integer percentages, including the offered factor.
	local tolerance = 0.5 + 0.5 * (1 + found.amount / 100) + (100 + found.before + 0.5) * 0.005
	if math.abs(expected - found.after) <= tolerance then return found end
end

local function Spell(current, card, queued)
	local skill = semantics[card.key]
	if not (skill and Model.Number(card.spell) == skill.spell) then return nil, "skill_scope" end
	local wireTip = current.offerTips and current.offerTips[card]
	local offered = wireTip and wireTip.revision == revision and wireTip.amount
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
	if not tip or tip.revision ~= revision or tip.rank + 1 ~= rank
		or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= tip.text then
		if offered then return { unit = skill.unit, after = offered } end
		return nil, "effective_tip"
	end
	if offered then return { unit = skill.unit, before = tip.amount, after = offered } end
	if not skill.independent then return nil, "offer_tip" end
	local ratio = Model.DamageRatio(0, boost.amount)
	return { unit = skill.unit, before = tip.amount, after = math.floor(tip.amount * ratio + 0.5) }
end

local function JewelryGain(current, card)
	if (card.slot ~= "ring" and card.slot ~= "trinket")
		or (card.mode ~= "grow" and card.mode ~= "new") then return end
	local gear = SurvivorUI_RebornJewelry()
	if not gear.complete then return end
	local worn, count = nil, 0
	for _, row in ipairs(gear.items) do
		if row.slotRaw == card.slot then
			count = count + 1
			if row.name == card.name then
				if worn then return end
				worn = row
			end
		end
	end
	if card.mode == "new" then
		local used, capacity = string.match(card.note or "", " · (%d+)[ /]+(%d+)$")
		if worn or (card.detail and card.detail ~= "") or tonumber(used) ~= count or tonumber(capacity) ~= 2 or count >= 2 then return end
		return PositiveEffect(card.effect)
	end
	local changes = Model.JewelryChanges(card.detail)
	local change = changes and changes[1]
	local icon = worn and string.match(worn.icon or "", "([^\\]+)$")
	local old = worn and PositiveEffect(worn.effect)
	local stat, gain = PositiveEffect(card.effect)
	if not icon or icon ~= card.icon or not stat or old ~= stat or not change or changes[2] or change.way ~= "+"
		or JewelryStat(change.label) ~= stat then return end
	local before = Model.Number(string.match(change.before, "^([%d.]+)%%$"))
	local after = Model.Number(string.match(change.after, "^([%d.]+)%%$"))
	-- The preview totals are for the whole stat, so verify the delta
	-- against the single positive effect the card says it adds.
	if before and after and math.abs(before - current.bonuses[stat]) <= 0.21
		and math.abs((after - before) - gain) <= 0.21 then return stat, after - before end
end

local function Jewelry(current, card)
	if card.slot ~= "ring" and card.slot ~= "trinket" then return nil, "jewelry_scope" end
	if not EffectiveContext(current) then return nil, "pending_choice" end
	if not current.jewelry then return nil, "worn_jewelry" end
	local stat, gain = JewelryGain(current, card)
	if not stat then return nil, "jewelry_delta" end
	if not current.stats then return nil, "character_sheet" end
	local stats = current.stats
	if stat == "dmg" then
		local ratio = Model.DamageRatio(stats.dmg, stats.dmg + gain)
		local relative = ratio and 100 * (ratio - 1)
		if relative and relative >= 0.005 then
			return { unit = "direct", gain = relative, stat = stat, statBefore = stats.dmg, statAfter = stats.dmg + gain }
		end
		return nil, "no_gain"
	end

	-- The chance is already capped on the sheet. A chance upgrade needs
	-- the separate cap packet to bound the change at this hero's limit.
	if current.critAwaitingStats then return nil, "critical_sheet" end
	local chance, bonus = stats.crit, stats.critd
	if not (chance and chance >= 0 and chance <= 100 and bonus and bonus >= 0) then return nil, "critical_sheet" end
	local afterChance, afterBonus = chance, bonus
	if stat == "crit" then
		if not current.critCap or chance > current.critCap then return nil, "critical_cap" end
		afterChance = math.min(chance + gain, current.critCap)
	else
		afterBonus = bonus + gain
	end
	local relative = 100 * (Model.ExpectedHitRatio(1, chance, bonus, afterChance, afterBonus) - 1)
	if relative >= 0.005 then
		local before, after = chance, afterChance
		if stat == "critd" then before, after = bonus, afterBonus end
		return { unit = "expected", gain = relative, stat = stat, statBefore = before, statAfter = after }
	end
	return nil, "no_gain"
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

local function MatchingSheet(current, stats, legacy)
	local baseline = current.gearBaseline
	if not baseline then return true end
	-- An unchanged resend under the same worn sheet effects repeats values
	-- that already passed this check, possibly through the paired legacy sheet.
	local accepted = current.acceptedSheet
	local resent = accepted ~= nil
	for _, stat in ipairs(sheetFields) do
		resent = resent and accepted[stat] == stats[stat] and accepted.bonuses[stat] == stats.bonuses[stat]
	end
	if resent then return true end
	for _, stat in ipairs(sheetFields) do
		local change = current.bonuses[stat] - baseline.bonuses[stat]
		local before, after = baseline[stat], stats[stat]
		if change ~= 0 or (before and after) then
			if not before or not after then return false end
			local expected = before + change
			if stat == "crit" and change ~= 0 then
				local cap = current.critCap
				if not cap or (before >= cap and change < 0) then return false end
				expected = math.min(expected, cap)
			end
			if math.abs(after - expected) > 1 then
				-- A paired legacy sheet can attest the same whole-percent
				-- damage and the exact new worn contribution if another
				-- source changed the remainder of the aggregate.
				local paired = stat == "dmg" and change ~= 0 and math.abs(after - before) > 1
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
	local legacy = current.legacy
	current.legacy = nil
	if legacy and GetTime() - legacy.at > 0.25 then legacy = nil end
	local eligible = EffectiveContext(current) and current.jewelry ~= nil and stats.dmg ~= nil
		and MatchingSheet(current, stats, legacy)
	local previous = current.stats
	local damageChanged = current.observedDamage ~= nil and current.observedDamage ~= stats.dmg
	current.observedDamage = stats.dmg
	current.stats = eligible and stats or nil
	if eligible then
		current.acceptedSheet = stats
		current.critAwaitingStats = nil
		current.gearBaselineMatched = current.gearBaseline ~= nil or nil
	end
	if damageChanged then
		Invalidate()
	elseif (previous ~= nil) ~= (current.stats ~= nil)
		or previous and (stats.crit ~= previous.crit or stats.critd ~= previous.critd) then
		visibleDirty = true
	end
	Research("stats", AZS_RUNSTATS)
	RefreshCards()
end

local function ObserveCaps()
	local cap = type(AZS_CAPS) == "table" and Model.Number(AZS_CAPS.crit) or nil
	if cap and (cap < 0 or cap > 100) then cap = nil end
	local current = Context()
	if not current then
		if SurvivorUI_RebornActive() and AZS_ZONE and tonumber(AZS_ZONE.hub) ~= 1 then earlyCap = cap end
		return
	end
	if current.critCap ~= cap then
		if current.critCap then current.critAwaitingStats = true end
		current.critCap = cap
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
	local parts, sheetParts = {}, {}
	for _, row in ipairs(rows) do
		local part = Pack(row, { id, "stacks" })
		table.insert(parts, part)
		-- Divine Shield changes incoming damage only.
		if field == "buffs" and tonumber(row.spell) ~= 642 then table.insert(sheetParts, part) end
	end
	table.sort(parts)
	local signature = table.concat(parts, "|")
	if current[field] ~= signature then
		current[field] = signature
		table.sort(sheetParts)
		local statSignature = table.concat(sheetParts, "|")
		local prior = current.statBuffs
		if field == "buffs" then current.statBuffs = statSignature end
		if field == "playerBuffs" or (prior or "") ~= statSignature then InvalidateStats(current) end
		Research(field)
		RefreshCards()
	elseif SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() and not current[field.."Repeat"] then
		current[field.."Repeat"] = true
		Research(field.."_repeat")
	end
end

local function ObserveRun()
	local current = Context()
	if current then
		if earlyCap then current.critCap, earlyCap = earlyCap, nil end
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
