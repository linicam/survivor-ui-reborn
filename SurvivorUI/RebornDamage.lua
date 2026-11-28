if SurvivorUI_Standby then return end

local Damage = {}
SurvivorUI_RebornDamage = Damage

local Model = SurvivorUI_RebornAnalysisModel
local statsRun, buffsRun, tips, lastVisibleContext
local function Reset()
	statsRun, buffsRun, tips, lastVisibleContext = nil, nil, {}, nil
end
Reset()
SurvivorUI_RebornRegisterReset(Reset)

local function Run()
	local live = SurvivorUI_RebornProgression.Live()
	return live and live.run
end

local function Buffs()
	local parts = {}
	for _, row in ipairs(AZS_BUFFS or {}) do
		if row.spell then table.insert(parts, tostring(row.spell)..":"..tostring(row.stacks or 1)) end
	end
	for _, row in ipairs(AZS_PLAYER_BUFFS or {}) do
		if row.key then table.insert(parts, row.key..":"..tostring(row.stacks or 1)) end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

local function Context()
	local run = Run()
	if not run then return end
	local stats = statsRun == run and AZS_RUNSTATS or nil
	return { run = run, level = Model.Number(AZS_RUN.lvl), dmg = stats and Model.Number(stats.dmg),
		buff = stats and Model.Number(stats.buff), crit = stats and Model.Number(stats.crit),
		critd = stats and Model.Number(stats.critd), buffs = buffsRun == run and Buffs() or nil }
end

local function RefreshCards(changedTip)
	local analysis = SurvivorUI_RebornAnalysis
	if not (analysis and analysis.RefreshCardDisplay and AZSCardsFrame and AZSCardsFrame:IsShown()
		and SurvivorUI_ClassicCardsOn and SurvivorUI_ClassicCardsOn()) then
		lastVisibleContext = nil
		return
	end
	local current = Context()
	local gear = SurvivorUI_RebornEquipmentObservations()
	local previous = lastVisibleContext
	if current then current.jewelry, current.armor = gear and gear.jewelry, gear and gear.armor end
	lastVisibleContext = current
	if changedTip or not current or not previous or current.run ~= previous.run or current.level ~= previous.level
		or current.dmg ~= previous.dmg or current.buffs ~= previous.buffs or current.buff ~= previous.buff
		or current.jewelry ~= previous.jewelry or current.armor ~= previous.armor then analysis.RefreshCardDisplay() end
end

local function Research()
	if not (SurvivorUI_RebornRecording and SurvivorUI_RebornRecording()) then return end
	local context = Context()
	if not context then return end
	-- The recorder deduplicates this compact context at the wire boundaries.
	SurvivorUI_RebornRecord("damage_context", context)
end

local function Projectile(text)
	return tonumber(string.match(text, "每枚(%d+)点火焰伤害")
		or string.match(text, "[Ee]ach deals (%d+) [Ff]ire damage")
		or string.match(text, "for (%d+) [Ff]ire damage each"))
end

-- Called by the existing scoped current-tooltip listener. Only the
-- verified per-projectile grammar is used for an effective forecast.
function Damage.SpellTip(key, rank, text)
	if key ~= "searing_pain" then return end
	local context = Context()
	local amount = Projectile(text)
	local gear = SurvivorUI_RebornEquipmentObservations()
	local previous = tips[key]
	tips[key] = context and rank and amount and gear and { context = context, rank = rank, amount = amount,
		text = text, jewelry = gear.jewelry, armor = gear.armor } or nil
	RefreshCards(not previous or previous.text ~= text or previous.rank ~= rank)
end
Damage.Refresh = RefreshCards

local function DirectBoost(card)
	local found
	for _, affix in ipairs(Model.Boosts(card.lines) or {}) do
		if affix.code == "d" then
			if found then return end
			found = affix
		end
	end
	if found and found.before and found.after
		and math.abs((100 + found.before) * (1 + found.amount / 100) - 100 - found.after) <= 2 then return found end
end

local function Spell(card, hand)
	if tonumber(card.new) ~= 0 then return end
	local boost = DirectBoost(card)
	if not boost then return end
	if card.key == "demonic_knowledge" and tonumber(card.spell) == 35691 then
		return SurvivorUI_TF("Demon damage bonus: +{1}% → +{2}%", boost.before, boost.after)
	end
	if card.key ~= "searing_pain" or tonumber(card.spell) ~= 5676 then return end
	local observed = tips[card.key]
	local current = observed and Context()
	local gear = current and SurvivorUI_RebornEquipmentObservations()
	if not current or not current.level or not current.dmg or current.buffs == nil
		or not gear or gear.jewelry ~= observed.jewelry or gear.armor ~= observed.armor
		or not AZS_SPELLTIPS or AZS_SPELLTIPS[card.key] ~= observed.text
		or not tonumber(card.rank) or (tonumber(hand.lvl) and tonumber(hand.lvl) ~= current.level) then return end
	local prior = observed.context
	if observed.rank + 1 ~= tonumber(card.rank) or prior.run ~= current.run or prior.level ~= current.level
		or prior.dmg ~= current.dmg or prior.buff ~= current.buff or prior.buffs ~= current.buffs then return end
	local nextDamage = math.floor(observed.amount * (1 + boost.amount / 100) + 0.5)
	return SurvivorUI_TF("Est. damage per projectile: {1} → {2}", observed.amount, nextDamage)
end

local function DamageAmount(text)
	local lower = string.lower(text or "")
	return tonumber(string.match(lower, "^damage%s*%+([%d.]+)%%$")
		or string.match(lower, "^%+([%d.]+)%%%s+damage$")
		or string.match(lower, "^伤害%s*%+([%d.]+)%%$"))
end

local function Jewelry(card)
	if (card.slot ~= "ring" and card.slot ~= "trinket")
		or (card.mode ~= "grow" and card.mode ~= "new") then return end
	local current = Context()
	if not current or not current.dmg or current.dmg <= -100 or current.buffs ~= ""
		or (current.buff and current.buff ~= 0) then return end
	local gear = SurvivorUI_RebornJewelry()
	if not gear.complete then return end
	local worn, count
	count = 0
	for _, row in ipairs(gear.items) do
		if row.slotRaw == card.slot then
			count = count + 1
			if row.name == card.name then
				if worn then return end
				worn = row
			end
		end
	end
	local gain
	if card.mode == "new" then
		-- An open ring/trinket slot establishes zero replaced damage.
		if count >= 2 or worn or (card.detail and card.detail ~= "") then return end
		gain = DamageAmount(card.effect)
	else
		local changes = Model.JewelryChanges(card.detail)
		local change = changes and changes[1]
		local icon = worn and string.match(worn.icon or "", "([^\\]+)$")
		if not icon or icon ~= card.icon or not DamageAmount(worn.effect) or not change or changes[2] or change.way ~= "+"
			or (string.lower(change.label) ~= "damage" and change.label ~= "伤害") then return end
		local before = tonumber(string.match(change.before, "^([%d.]+)%%$"))
		local after = tonumber(string.match(change.after, "^([%d.]+)%%$"))
		if before and after then gain = after - before end
	end
	if gain and gain > 0 then
		return SurvivorUI_TF("Est. direct damage increase: +{1}%", string.format("%.1f", 100 * gain / (100 + current.dmg)))
	end
end

function Damage.Preview(hand, card)
	if not card or (SurvivorUIDB and SurvivorUIDB.rebornDamagePreview == false) then return end
	if hand.kind == "spell" then return Spell(card, hand) end
	if hand.kind == "jewel" then return Jewelry(card) end
end

if AZS and type(AZS.On) == "function" then
	AZS.On("AZSZONE", Reset)
	local function Observe()
		Research()
		RefreshCards()
	end
	AZS.On("AZSSTATS", function() statsRun = Run(); Observe() end)
	AZS.On("AZSBUFFS", function() buffsRun = Run(); Observe() end)
	AZS.On("AZSPLAYERBUFFS", Observe)
	AZS.On("AZSRUN", Observe)
end
