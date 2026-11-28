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
}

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
		scope = { run = run, endless = endless, level = level, active = active, tips = {}, ranks = {}, critCap = cap }
		Invalidate()
	elseif scope.level ~= level or scope.active ~= active then
		scope.level, scope.active = level, active
		InvalidateStats(scope)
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
		dmg = stats and Model.Number(stats.dmg), buff = stats and Model.Number(stats.buff),
		crit = stats and Model.Number(stats.crit), critd = stats and Model.Number(stats.critd), cap = scope.critCap,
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

local jewelryFields = { "slot", "bonus", "amount", "text", "icon" }
local itemFields = { "slot", "name", "icon" }
local armorFields = { "slot", "name", "rarity", "stars", "set", "stats" }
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
	if current[kind] ~= signature then
		if kind == "jewelry" then
			-- A repeated pre-change sheet cannot confirm a known damage change.
			-- Keep the last eligible denominator across intermediate packets.
			local picked = current.pendingJewelry
			local baseline = picked and current.gearBaseline
			if picked and items[picked.key] and items[picked.key] ~= picked.before then
				current.pendingJewelry = nil
			end
			current.gearBaseline = nil
			if baseline then
				for _, stat in ipairs(sheetFields) do
					if current.pendingJewelry or baseline.bonuses[stat] ~= bonuses[stat] then
						current.gearBaseline = baseline
						break
					end
				end
			end
			current.bonuses, current.jewelryItems = bonuses, items
			current.stats = nil
			Invalidate()
		else
			InvalidateStats(current)
		end
		current[kind] = signature
		Research(kind)
		if kind == "armor" and SurvivorUI_RebornRecording and SurvivorUI_RebornRecording() then
			SurvivorUI_RebornRecord("native_armor", { rows = rows })
		end
		RefreshCards()
	end
end

function Damage.Abilities(rows)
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
	if changed or current.rankCount ~= count then
		current.ranks, current.rankCount = ranks, count
		if current.pendingSkill and ranks[current.pendingSkill.key] == current.pendingSkill.rank then
			current.pendingSkill = nil
		end
		InvalidateStats(current)
		Research("abilities")
		RefreshCards()
	end
end

function Damage.CardPick(hand, card)
	local current = Context()
	if not current or not card then return end
	if hand.kind == "jewel" and card.mode ~= "gold" then
		current.gearBaseline = current.stats or current.gearBaseline
		local key = Pack(card, itemFields)
		current.pendingJewelry = { key = key, before = current.jewelryItems and current.jewelryItems[key] }
	elseif hand.kind == "spell" and card.key and not string.find(card.key, "^dash_") then
		current.pendingSkill = { key = card.key, rank = Model.Number(card.rank) }
	else
		return
	end
	current.stats = nil
	Invalidate()
	Research("pick")
	RefreshCards()
end

local function Fresh(current)
	return current and current.active and current.level and current.stats and current.jewelry
		and current.buffs == "" and current.playerBuffs == "" and current.stats.buff == 0
		and not current.pendingJewelry and not current.pendingSkill
end

function Damage.SpellTip(key, rank, text)
	local current = Context()
	local skill = semantics[key]
	if not (current and skill and skill.patterns) then return end
	local amount = ParseAmount(text, skill.patterns)
	local previous = current.tips[key]
	local eligible = Fresh(current) and amount and rank and current.ranks[key] == rank
	if eligible and previous and previous.revision == revision and previous.rank == rank and previous.text == text then return end
	if eligible or previous then
		current.tips[key] = eligible and { revision = revision, rank = rank, text = text, amount = amount } or nil
		visibleDirty = true
		RefreshCards()
	end
end

-- Diagnostic tips use this observation context even for unsupported spells.
function Damage.TipContext(key)
	local current = Context()
	return revision, current and current.ranks[key]
end

local function DirectBoost(card, skill)
	local found
	for _, affix in ipairs(Model.Boosts(card.lines) or {}) do
		if affix.code == "d" then
			if found then return end
			found = affix
		elseif not skill.independent[affix.code] then
			return
		end
	end
	if found and found.before and found.after
		and math.abs((100 + found.before) * (1 + found.amount / 100) - 100 - found.after) <= 2 then return found end
end

local function Spell(current, card)
	local skill = semantics[card.key]
	if not (skill and Model.Number(card.spell) == skill.spell and Model.Number(card.new) == 0) then return end
	local boost = DirectBoost(card, skill)
	if not boost then return end
	local rank = Model.Number(card.rank)
	local observedRank = current.ranks[card.key]
	if not rank or rank < 2 or (observedRank and rank ~= observedRank + 1) then return end
	if skill.unit == "demon" then return { unit = skill.unit, before = boost.before, after = boost.after } end
	local tip = current.tips[card.key]
	if not Fresh(current) or not tip or tip.revision ~= revision or tip.rank + 1 ~= rank
		or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= tip.text then return end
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
		and math.abs((after - before) - gain) <= 0.21 then return stat, gain end
end

local function Jewelry(current, card)
	if not Fresh(current) then return end
	local stat, gain = JewelryGain(current, card)
	if not stat then return end
	local stats = current.stats
	if stat == "dmg" then
		local ratio = Model.DamageRatio(stats.dmg, stats.dmg + gain)
		local relative = ratio and 100 * (ratio - 1)
		if relative and relative >= 0.05 then return { unit = "direct", gain = relative } end
		return
	end

	-- The chance is already capped on the sheet. A chance upgrade needs
	-- the separate cap packet to bound the change at this hero's limit.
	if current.critAwaitingStats then return end
	local chance, bonus = stats.crit, stats.critd
	if not (chance and chance >= 0 and chance <= 100 and bonus and bonus >= 0) then return end
	local afterChance, afterBonus = chance, bonus
	if stat == "crit" then
		if not current.critCap or chance > current.critCap then return end
		afterChance = math.min(chance + gain, current.critCap)
	else
		afterBonus = bonus + gain
	end
	local relative = 100 * (Model.ExpectedHitRatio(1, chance, bonus, afterChance, afterBonus) - 1)
	if relative >= 0.05 then return { unit = "expected", gain = relative } end
end

function Damage.Preview(hand, card)
	if not card or (SurvivorUIDB and SurvivorUIDB.rebornDamagePreview == false) then return end
	local current = Context()
	local level = Model.Number(hand.lvl)
	if not current or not current.active or (level and level ~= current.level) then return end
	if hand.kind == "spell" then return Spell(current, card) end
	if hand.kind == "jewel" then return Jewelry(current, card) end
end

local function MatchingSheet(current, stats)
	local baseline = current.gearBaseline
	if not baseline then return true end
	for _, stat in ipairs(sheetFields) do
		local change = current.bonuses[stat] - baseline.bonuses[stat]
		if change ~= 0 then
			local before, after = baseline[stat], stats[stat]
			if not before or not after then return false end
			local expected = before + change
			if stat == "crit" then
				local cap = current.critCap
				if not cap or (before >= cap and change < 0) then return false end
				expected = math.min(expected, cap)
			end
			if math.abs(after - expected) > 1 then return false end
		end
	end
	return true
end

local function ObserveStats()
	local current = Context()
	if not current or type(AZS_RUNSTATS) ~= "table" then return end
	local stats = { buff = Model.Number(AZS_RUNSTATS.buff), bonuses = current.bonuses }
	for _, field in ipairs(sheetFields) do stats[field] = Model.Number(AZS_RUNSTATS[field]) end
	local eligible = not current.pendingJewelry and not current.pendingSkill and current.buffs ~= nil
		and current.playerBuffs ~= nil and current.jewelry ~= nil and stats.dmg ~= nil
		and MatchingSheet(current, stats)
	local previous = current.stats
	current.stats = eligible and stats or nil
	if eligible then current.critAwaitingStats = nil end
	if (previous ~= nil) ~= eligible or (previous and (stats.dmg ~= previous.dmg or stats.buff ~= previous.buff)) then
		Invalidate()
	elseif previous and (stats.crit ~= previous.crit or stats.critd ~= previous.critd) then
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
	local parts = {}
	for _, row in ipairs(rows) do
		table.insert(parts, Pack(row, { id, "stacks" }))
	end
	table.sort(parts)
	local signature = table.concat(parts, "|")
	if current[field] ~= signature then
		current[field] = signature
		InvalidateStats(current)
		Research(field)
		RefreshCards()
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
	AZS.On("AZSSTATS", ObserveStats)
	AZS.On("AZSCAPS", ObserveCaps)
	AZS.On("AZSBUFFS", function() ObserveBuffs("buffs", AZS_BUFFS, "spell") end)
	AZS.On("AZSPLAYERBUFFS", function() ObserveBuffs("playerBuffs", AZS_PLAYER_BUFFS, "key") end)
	AZS.On("AZSRUN", ObserveRun)
	AZS.On("AZSCARDS", RefreshCards)
end
