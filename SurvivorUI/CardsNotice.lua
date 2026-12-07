-- Survivor UI - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor UI: the note, once for each player, that the interface hides while
-- a level's cards are up (since v3.0.50, Mover.lua: on a small screen the
-- cards are large and the pieces stood on them). In the middle of the screen
-- as Change UI's box, some seconds into town: keep it so, everything back as
-- before, or the options' Layout tab to pick the pieces.

if SurvivorUI_Standby then return end

local Cards = { skins = {}, refresh = {} }

local function Supports(button)
	return button and button.art and button.icon and button.title and button.rarityText and button.sub
		and button.label and button.detail and button.note and button.texts and button.texts[10]
		and button.rim and button.rimGlow and button.glow and button.pennant and button.crystalGlow
		and button.rule and button.ruleRight and type(button.Fit) == "function"
end

function SurvivorUI_ClassicCardsAvailable()
	if not (SurvivorUI_RebornActive and SurvivorUI_RebornActive() and AZSCardsFrame and hooksecurefunc) then return false end
	for index = 1, 4 do
		if not Supports(getglobal("AZSCard"..index)) then return false end
	end
	return true
end

function SurvivorUI_ClassicCardsOn()
	return SurvivorUI_ClassicCardsAvailable() and (not SurvivorUIDB or SurvivorUIDB.rebornClassicCards ~= false)
end

function SurvivorUI_ToggleClassicCards()
	if not SurvivorUI_ClassicCardsAvailable() then return end
	SurvivorUIDB = SurvivorUIDB or {}
	SurvivorUIDB.rebornClassicCards = not SurvivorUI_ClassicCardsOn()
	for _, refresh in ipairs(Cards.refresh) do refresh() end
end


local FLAT_CARD = "Interface\\ChatFrame\\ChatFrameBackground"
local PAPER, MUTED, LOSS = { 0.92, 0.90, 0.87 }, { 0.68, 0.66, 0.64 }, { 0.96, 0.42, 0.36 }
-- Card-unit geometry of the shared Classic hierarchy (docs/design/classic-cards).
local MARGIN, ICON, TEXT_X = 14, 38, 62
-- Banish's native frame is 52 tall with transparent padding; this keeps its border inside the card.
local BANISH_BOTTOM, BANISH_FOOTER = 12, 70
-- The focused card's border outside its own: two solid pixels, then a glow fading over eight
-- that breathes once every GLOW_PERIOD seconds.
local FOCUS_EDGES, GLOW_PERIOD = { 1, 1 }, 2.2
for offset = 3, 10 do FOCUS_EDGES[offset] = 0.55 * ((11 - offset) / 8) ^ 2 end
-- Sparks fly out from the focused card's border: how many, the seconds each lives, how far it
-- flies and its largest size. The texture is the native card's own (0.8.11), so a card without
-- native sparks gets none.
local SPARKS, SPARK_LIFE, SPARK_FLIGHT, SPARK_SIZE = 44, 1.6, 26, 18
local SPARK_TEXTURE = "Interface\\AddOns\\AzerothSurvivors\\Media\\card-spark"
local rarities = { [0] = "Common", "Uncommon", "Rare", "Epic", "Legendary" }
-- Skill damage forecasts (projectile, hit, channel, demon) have no label and stay off the card:
-- a rank's damage gain comes from the native totals instead (see ModifierRows).
local forecastLabels = {
	direct = "Est. direct damage gain",
	expected = "Expected damage gain",
}
local sheetLabels = { dmg = "Hero damage bonus", crit = "Hero critical chance", critd = "Hero critical damage",
	cdr = "Hero cooldown reduction", xp = "Hero experience bonus" }
local extraLabels = { cooldown = "Effective cooldown", coverage = "Coverage in continuous play", frequency = "Theoretical cast rate",
	xp = "Experience per orb", duration = "Duration" }
local WARN = { 0.93, 0.72, 0.35 }
-- A spell line's final value, by the forecast unit that states it: one value, then a change.
local timedCodes = { c = "cooldown", u = "duration", a = "radius", b = "absorb" }
local timedFormats = { cooldown = { "{1} s", "{1} → {2} s" }, duration = { "{1} s", "{1} → {2} s" },
	radius = { "{1} yd", "{1} → {2} yd" }, absorb = { "{1}% of max health", "{1}% → {2}% of max health" } }
local forecastHelp = {
	direct = "Relative increase in the global direct-damage multiplier.",
	expected = "Average damage per hit that can crit using your current chance and critical damage.",
}

local function Plain(text)
	return (string.gsub(string.gsub(text or "", "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
end

local function Lines(text)
	local rows = {}
	for line in string.gmatch(text or "", "[^\n]+") do table.insert(rows, line) end
	return rows
end

local function Number(value, compact, decimals)
	return SurvivorUI_RebornAnalysisModel.FormatNumber(value, SurvivorUI_Language and SurvivorUI_Language(), compact, decimals)
end

local function Percent(value)
	return Number(value).."%"
end

local function Transition(before, after, suffix, compact, decimals)
	return Number(before, compact, decimals)..suffix.." → "..Number(after, compact, decimals)..suffix
end

-- A hero percentage before and after the pick, one precision for both, a drop in the loss color.
local function HeroLine(label, before, after)
	local decimals = math.max(math.abs(before), math.abs(after)) < 1 and 2 or 1
	local shown = Number(after, false, decimals).."%"
	if after < before - 1e-9 then shown = "|cfff56b5c"..shown.."|r" end
	return { label = label, value = Number(before, false, decimals).."% → "..shown }
end

local function ForecastValue(forecast)
	if forecast.gain == 0 then return Percent(0) end
	if forecast.gain > 0 and forecast.gain < 0.005 then return "|cff85e8a8+<0.01%|r" end
	return "|cff85e8a8+"..Percent(forecast.gain).."|r"
end

-- "+34% damage", "伤害+34%" or "Max health +23.2%" as a capitalized stat, its
-- amount with a typographic minus, and the magnitude. Lines with numbers or
-- clauses in the name are special effects, not a single structured stat.
local function StatLine(line)
	local plain = string.gsub(Plain(line), "−", "-")
	local amount, words = string.match(plain, "^([%+%-][%d.]+%%?)%s+(.+)$")
	if not amount then words, amount = string.match(plain, "^(.-)%s*([%+%-][%d.]+%%?)$") end
	if not words or words == "" or string.len(words) > 48 or string.find(words, "[%d,:;()]") then return end
	for _, mark in ipairs({ "，", "：", "；", "（", "）", "、" }) do
		if string.find(words, mark, 1, true) then return end
	end
	return string.upper(string.sub(words, 1, 1))..string.sub(words, 2), (string.gsub(amount, "^%-", "−")),
		tonumber(string.match(amount, "[%d.]+"))
end

-- The game's own name of a spell of the hero's: the native ability snapshot's, then the
-- client's, then BuildList.lua's key names through Locale.lua, which lack later spells
-- such as Icy Veins.
local function SpellLabel(key)
	local progression = SurvivorUI_RebornProgression
	local skill = progression and progression.Skill and progression.Skill(key)
	if skill and skill.name then return skill.name end
	for _, row in ipairs(type(AZS_SPELLS) == "table" and AZS_SPELLS or {}) do
		local name = type(row) == "table" and row.key == key and row.spell and GetSpellInfo and GetSpellInfo(row.spell)
		if name then return SurvivorUI_Native and SurvivorUI_Native(name) or name end
	end
	local english = SurvivorUI_SpellKeyName and SurvivorUI_SpellKeyName(key)
	return english and (SurvivorUI_Native and SurvivorUI_Native(english) or english) or key
end

local function WearsAmulet()
	for _, worn in ipairs(type(AZS_GEAR) == "table" and AZS_GEAR or {}) do
		if type(worn) == "table" and worn.slot == "amulet" then return true end
	end
end

-- The offer as primary rows (the selected change, with its cumulative or item
-- total stacked below), remaining effects as readable text, and a caption when
-- those effects describe the next rank rather than a change. Unfamiliar
-- modifiers keep the localized native descriptions.
local function ModifierRows(hand, card, label, detail)
	if not card then return end
	local model = SurvivorUI_RebornAnalysisModel
	if hand.kind == "spell" then
		local boosts, labels = model.Boosts(card.lines), Lines(label)
		if not boosts or table.getn(boosts) ~= table.getn(labels) then return end
		local rows = {}
		for index, boost in ipairs(boosts) do
			local words, amount = StatLine(labels[index])
			local name = words and words.." "..amount or Plain(labels[index])
			if card.key == "demonic_knowledge" and boost.code == "d" then
				name = SurvivorUI_TF("Demon damage +{1}%", boost.amount)
			elseif card.key == "demonic_knowledge" and boost.code == "c" then
				name = SurvivorUI_TF("Attack interval −{1}%", boost.amount)
			end
			local total, unit, capNote, gain, during
			local acquired = tonumber(card.new) == 1 and boost.before == 0
			if boost.before and boost.after and not acquired then
				unit = string.find(name, "%", 1, true) and "%" or ""
				-- Since Reborn 0.8.9 a skill's card lines add up, so a card's percent overstates its
				-- gain: 65% → 130% multiplies damage by 2.30 / 1.65, +39%. This assumes the skill's
				-- total still multiplies with the hero's damage bonus, which is unverified.
				if boost.code == "d" and unit == "%" and boost.before > -100 then
					gain = 100 * ((100 + boost.after) / (100 + boost.before) - 1)
				else
					total = SurvivorUI_TF("Skill total {1}", boost.before..unit.." → "..boost.after..unit)
					if boost.code == "c" and unit == "%" and SurvivorUI_RebornDamage and SurvivorUI_RebornDamage.CooldownGain then
						local sheet = type(AZS_RUNSTATS) == "table" and AZS_RUNSTATS or {}
						local floored
						gain, floored, during = SurvivorUI_RebornDamage.CooldownGain(card, boost.before, boost.after, model.Number(sheet.cdr))
						if floored then
							capNote = SurvivorUI_T("Cooldown floor: 20% of the base")
						elseif during and during.floored then
							capNote = SurvivorUI_TF("Cooldown floor during {1}", SpellLabel(during.key))
						end
					elseif boost.code == "u" and SurvivorUI_RebornDamage and SurvivorUI_RebornDamage.DurationGain then
						gain = SurvivorUI_RebornDamage.DurationGain(card)
					end
				end
			end
			-- Native previews are the skill's raw total; only the skill's own share is capped.
			local cap = model.SkillCap(card.key, boost.code)
			if cap and boost.before and boost.after then
				if boost.before >= cap then
					capNote = SurvivorUI_TF("Own cap {1}%: already reached", cap)
				elseif boost.after > cap then
					capNote = SurvivorUI_TF("Own cap {1}%: {2}% → {3}% applies", cap, boost.before, cap)
				end
			end
			rows[index] = { name = name, total = total, prefix = "Skill total {1}", before = boost.before, after = boost.after,
				unit = unit, improved = true, code = boost.code, capNote = capNote, gain = gain, during = during }
		end
		return rows, {}, nil, false
	end
	if hand.kind ~= "jewel" or card.mode == "gold" then return end
	local own = card.mode == "grow" or card.mode == "empower"
	local changes, descriptions = model.JewelryChanges(card.detail), Lines(detail)
	-- The native card skips malformed entries that this parser rejects; keep its text then.
	if not changes and card.detail and card.detail ~= "" then return end
	-- Each change totals that stat over all worn jewelry (Session 033: a trinket's
	-- growth starts from 115.1% Luck, its own 67.1% plus the amulet's 48%). The
	-- card leads with the hero's resulting stat; the jewelry totals stay on hover.
	local rows, losses, rank = {}, {}, nil
	for index, change in ipairs(changes or {}) do
		local before = model.Number(string.match(change.before, "^([%d.]+)%%$"))
		local after = model.Number(string.match(change.after, "^([%d.]+)%%$"))
		local delta = before and after and after - before
		local full = change.label.."  "..SurvivorUI_TF("Jewelry total {1}", change.before.." → "..change.after)
		if card.mode == "empower" and not rank and index == 1 and not delta
			and model.Number(change.before) and model.Number(change.after) then
			-- An empower's first entry is the amulet's rank ("等级=1=2=+"), which belongs with its identity.
			rank = SurvivorUI_TF("Rank {1} → {2}", change.before, change.after)
		elseif change.way == "-" and delta then
			-- A replacement's losses are its consequence, summarized on one line with full totals on hover.
			table.insert(losses, { name = change.label.." −"..Percent(math.abs(delta)), full = full,
				label = change.label, delta = delta })
		else
			local name, capNote = change.label, nil
			if change.way == "=" or descriptions[index]
				and string.find(Plain(descriptions[index]), "("..SurvivorUI_T("At cap")..")", 1, true) then
				capNote = SurvivorUI_T("At cap")
			end
			if delta and change.way ~= "=" then
				name = name.." "..(delta >= 0 and "+" or "−")..Percent(math.abs(delta))
			end
			table.insert(rows, { name = name, full = full, before = before, after = after,
				delta = change.way ~= "=" and delta or nil, label = change.label,
				improved = change.way == "+", capped = change.way == "=", capNote = capNote })
		end
	end
	local lines, parsed = Lines(label), {}
	for index, line in ipairs(lines) do
		local words, amount, value = StatLine(line)
		parsed[index] = { words = words, amount = amount, value = value }
	end
	-- Match by stat name first, then by the change's size: the native line and
	-- the change can name one stat differently (冷却时间 and 冷却缩减) and round
	-- apart by 0.1. A next rank's line may instead state the new total.
	local matched, duplicate = {}, {}
	local function Near(a, b) return math.abs(a - b) <= 0.1 + 1e-6 end
	for index, line in ipairs(parsed) do
		for row, spec in ipairs(rows) do
			if line.words and not matched[row] and line.words == spec.label then
				matched[row], duplicate[index] = true, true
				break
			end
		end
	end
	for index, line in ipairs(parsed) do
		for row, spec in ipairs(rows) do
			if not duplicate[index] and line.value and not matched[row] and spec.delta and spec.delta > 0
				and (Near(line.value, spec.delta) or own and Near(line.value, spec.after)) then
				matched[row], duplicate[index] = true, true
				break
			end
		end
	end
	-- New rings and trinkets add their lines. A next rank or a replaced amulet's
	-- lines are complete values, not deltas. A scoped clause ("重塑：…") applies
	-- the lines after it to one spell only, so they stay with it in native text.
	local increments = card.mode == "new" or (card.mode == "amulet" and not WearsAmulet())
	local effects, run, scoped = {}, {}, false
	local function Flush()
		if run[1] then table.insert(effects, table.concat(run, ", ")) end
		run = {}
	end
	for index, line in ipairs(lines) do
		local words, amount = parsed[index].words, parsed[index].amount
		local plain = Plain(line)
		if scoped or not words then
			scoped = scoped or (not words and (string.find(plain, ":", 1, true) or string.find(plain, "：", 1, true))) and true
			table.insert(run, plain)
		elseif duplicate[index] then
		elseif increments then
			Flush()
			-- The native wording, so a provider naming the effect's own label can find this row.
			local native = string.match(plain, "^%s*(.-)%s*[%+%-]") or ""
			if native == "" then native = string.match(plain, "[%d.]+%%?%s+(.-)%s*$") or words end
			table.insert(rows, { name = words.." "..amount, improved = true, label = native, delta = parsed[index].value })
		else
			Flush()
			table.insert(effects, words.." "..amount)
		end
	end
	Flush()
	return rows, effects, own and effects[1] and SurvivorUI_T("At next rank") or nil, true, rank, losses
end

-- 0..1, the same for the same pair, so a spark keeps its place and size for a life.
local function Scatter(a, b)
	local v = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - math.floor(v)
end

local function Shine(button, ring)
	if not button.rimFocus or button.rimFocus <= 0 then
		if ring.lit then
			ring.lit = false
			for _, spark in ipairs(ring.sparks or {}) do spark:Hide() end
		end
		return
	end
	ring.lit = true
	local now = GetTime()
	ring.glow:SetAlpha(0.7 + 0.3 * (0.5 - 0.5 * math.cos(now * 2 * math.pi / GLOW_PERIOD)))
	local w, h = button:GetWidth(), button:GetHeight()
	for n, spark in ipairs(ring.sparks or {}) do
		local cycle = now / SPARK_LIFE + n / SPARKS
		local life = math.floor(cycle)
		local age = cycle - life
		local swell = math.sin(math.pi * age)
		local size = (0.45 + 0.55 * Scatter(n + 31, life)) * SPARK_SIZE * swell ^ 0.7
		if size < 1 then
			spark:Hide()
		else
			-- A point on the border, from the top left clockwise, and the way out from it.
			local along = Scatter(n, life) * 2 * (w + h)
			local x, y, dx, dy
			if along < w then
				x, y, dx, dy = along, 0, 0, 1
			elseif along < w + h then
				x, y, dx, dy = w, w - along, 1, 0
			elseif along < 2 * w + h then
				x, y, dx, dy = 2 * w + h - along, -h, 0, -1
			else
				x, y, dx, dy = 0, along - 2 * (w + h), -1, 0
			end
			local flight = 2 + SPARK_FLIGHT * (0.6 + 0.4 * Scatter(n + 7, life)) * age
			spark:SetWidth(size)
			spark:SetHeight(size)
			spark:ClearAllPoints()
			spark:SetPoint("CENTER", button, "TOPLEFT", x + dx * flight, y + dy * flight)
			spark:SetAlpha(math.min(1, 1.3 * swell))
			spark:Show()
		end
	end
end

local function MakeClassicSkin(button)
	local panel = CreateFrame("Frame", nil, button)
	panel:SetAllPoints(button)
	panel:SetFrameLevel(button:GetFrameLevel())
	panel:SetBackdrop({ bgFile = FLAT_CARD, edgeFile = FLAT_CARD, edgeSize = 1 })
	-- One animation entry for all addon text and rules. The native card
	-- continues to own mouse input, focus, hit targets and transitions.
	local contents = CreateFrame("Frame", nil, button)
	contents:SetAllPoints(button)
	contents:SetFrameLevel(button:GetFrameLevel() + 2)
	table.insert(button.texts, contents)
	local function Text()
		return contents:CreateFontString(nil, "OVERLAY")
	end
	local function Rule()
		local rule = contents:CreateTexture(nil, "ARTWORK")
		rule:SetTexture(FLAT_CARD)
		rule:SetHeight(1)
		return rule
	end
	local chrome = { button.art, button.glow, button.pennant, button.rule, button.ruleRight, button.texts[10] }
	for _, group in ipairs({ button.rim, button.rimGlow }) do
		for _, piece in ipairs(group) do table.insert(chrome, piece) end
	end
	-- The focus in the card's rarity colour, outside its border, by mouse or by key alike:
	-- the skin takes the place of Hover.lua's white outline and of the native focus light (0.8.11).
	local focusRing = CreateFrame("Frame", nil, button)
	focusRing:SetAllPoints(button)
	focusRing:SetAlpha(0)
	focusRing.edges = {}
	focusRing.glow = CreateFrame("Frame", nil, focusRing)
	focusRing.glow:SetAllPoints(button)
	for offset, strength in ipairs(FOCUS_EDGES) do
		local edge = CreateFrame("Frame", nil, strength < 1 and focusRing.glow or focusRing)
		edge:SetPoint("TOPLEFT", button, "TOPLEFT", -offset, offset)
		edge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", offset, -offset)
		edge:SetBackdrop({ edgeFile = FLAT_CARD, edgeSize = 1 })
		edge.strength = strength
		focusRing.edges[offset] = edge
	end
	if button.sparks then
		focusRing.sparks = {}
		for n = 1, SPARKS do
			local spark = focusRing:CreateTexture(nil, "OVERLAY")
			spark:SetTexture(SPARK_TEXTURE)
			spark:SetBlendMode("ADD")
			spark:Hide()
			focusRing.sparks[n] = spark
		end
	end
	focusRing:SetScript("OnUpdate", function() Shine(button, focusRing) end)
	local skin = { panel = panel, contents = contents, focusRing = focusRing, chrome = chrome, rows = {}, Text = Text,
		headerRule = Rule(), notes = {},
		rarity = Text(), note = Text(), rank = Text(),
		caption = Text(), effects = Text(), detail = Text(), hint = Text(), losses = Text(), measure = Text() }
	skin.measure:Hide()
	Cards.skins[button] = skin
	if button.rim[1] then
		hooksecurefunc(button.rim[1], "SetAlpha", function()
			local c = skin.color
			if skin.original and c then
				skin.panel:SetBackdropBorderColor(c[1], c[2], c[3], 0.50 + 0.50 * (button.rimFocus or 0))
				focusRing:SetAlpha(button.rimFocus or 0)
			end
		end)
	end
	local function HideTip()
		if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
	end
	local function ShowTip()
		local forecast = skin.forecast
		if forecast and not forecastLabels[forecast.unit] then forecast = nil end
		local luck = skin.luckDetail
		if not (GameTooltip and skin.original and (forecast or luck or skin.fullTotals or skin.equipped)) then return end
		if GameTooltip:IsShown() and not GameTooltip:IsOwned(button) then return end
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText(forecast and SurvivorUI_T(forecastLabels[forecast.unit]) or button.title:GetText())
		if forecast then
			if forecast.stat then
				GameTooltip:AddLine(SurvivorUI_T(sheetLabels[forecast.stat]).."  "..
					Transition(forecast.statBefore, forecast.statAfter, "%"), 0.82, 0.82, 0.82, true)
			end
			GameTooltip:AddLine(SurvivorUI_T(forecastHelp[forecast.unit]), 0.82, 0.82, 0.82, true)
		end
		if luck and luck.skillBefore and luck.skillAfter then
			GameTooltip:AddLine(SurvivorUI_T("Expected damage modifier per card").."  "..Transition(luck.skillBefore, luck.skillAfter, "%"), 0.82, 0.82, 0.82, true)
		end
		if luck and luck.jewelryBefore and luck.jewelryAfter then
			GameTooltip:AddLine(SurvivorUI_T("Expected jewelry growth multiplier").."  ×"..Number(luck.jewelryBefore).." → ×"..Number(luck.jewelryAfter), 0.82, 0.82, 0.82, true)
		end
		if luck then
			GameTooltip:AddLine(SurvivorUI_T("Ordinary rolls of upgrade, ring and trinket cards; new spells roll one rarity lower. Averages, not damage."), 0.68, 0.66, 0.64, true)
		end
		if skin.fullTotals then GameTooltip:AddLine(skin.fullTotals, 0.82, 0.82, 0.82, true) end
		if skin.equipped then GameTooltip:AddLine(skin.equipped, 0.82, 0.82, 0.82, true) end
		GameTooltip:Show()
	end
	if button.HookScript then
		button:HookScript("OnEnter", ShowTip)
		button:HookScript("OnLeave", HideTip)
		button:HookScript("OnHide", HideTip)
	end
	skin.HideTip, skin.ShowTip = HideTip, ShowTip
	-- The native hand shows its focus light again on every frame the card has the focus.
	local function Unlit(texture)
		if skin.original then texture:Hide() end
	end
	for _, texture in ipairs(button.aura and { button.aura, unpack(button.sparks or {}) } or {}) do
		hooksecurefunc(texture, "Show", Unlit)
	end
	return skin
end

-- Reposition native regions and paint supplemental rows inside their card.
local function ClassicLayout(button, enabled, hand, card, forecast, nativeBody, compact, bare)
	local skin = Cards.skins[button]
	if not enabled and not (skin and skin.original) then
		-- Reborn 0.8.8 shows every b.texts region, this skin's frame included, as a card fades in.
		if skin then skin.contents:Hide() end
		return
	end
	local shortcut, banish = button.texts[1], button.banish
	local regions = { button.icon, button.title, button.rarityText, button.sub, button.label, button.detail, button.note, shortcut }
	if banish then table.insert(regions, banish) end
	skin = skin or MakeClassicSkin(button)
	local spell = hand and hand.kind == "spell"
	if not enabled then
		for index, region in ipairs(regions) do
			local original = skin.original[index]
			region:ClearAllPoints()
			for _, point in ipairs(original.points) do region:SetPoint(unpack(point)) end
			region:SetWidth(original.width)
			if region == button.icon then region:SetHeight(original.height) end
			if original.font[1] then region:SetFont(unpack(original.font)) end
			if original.spacing then region:SetSpacing(original.spacing) end
			if original.justify then region:SetJustifyH(original.justify) end
			-- Only these native text regions can be hidden by the skin.
			if (region == button.label or region == button.detail or region == button.note or region == button.sub
				or region == button.rarityText) and original.shown then region:Show() end
		end
		for index, piece in ipairs(skin.chrome) do
			if skin.shown[index] then piece:Show() end
		end
		if not hand then spell = skin.spell end
		if spell then button.crystalGlow:Show() else button.crystalGlow:Hide() end
		skin.HideTip()
		skin.forecast, skin.fullTotals, skin.original = nil, nil, nil
		skin.equipped, skin.comparing = nil, nil
		skin.panel:Hide()
		skin.focusRing:Hide()
		button.noHoverOutline = nil
		skin.contents:Hide()
		return true
	end
	if not skin.original then
		skin.original, skin.shown = {}, {}
		for index, region in ipairs(regions) do
			local points = {}
			for point = 1, region:GetNumPoints() do points[point] = { region:GetPoint(point) } end
			skin.original[index] = { points = points, width = region:GetWidth(), height = region:GetHeight(),
				font = region.GetFont and { region:GetFont() } or {}, spacing = region.GetSpacing and region:GetSpacing(),
				justify = region.GetJustifyH and region:GetJustifyH(), shown = region:IsShown() }
		end
		for index, piece in ipairs(skin.chrome) do skin.shown[index] = piece:IsShown() end
	end
	skin.spell = spell

	local width, height = button:GetWidth(), button:GetHeight()
	local inner = width - 2 * MARGIN
	local function Place(region, point, x, y, wide)
		region:ClearAllPoints()
		region:SetPoint(point, button, point, x, -y)
		region:SetWidth(wide)
	end
	local function Font(region, size, align, color)
		region:SetFont(SurvivorUI_FONT or region:GetFont(), size + (SurvivorUI_FONT_BUMP or 0), "OUTLINE")
		region:SetJustifyH(align)
		if color then region:SetTextColor(unpack(color)) end
	end
	local function Height(region)
		return region:GetText() and region:GetText() ~= "" and region:GetStringHeight() or 0
	end
	local function On(region, visible)
		if visible then region:Show() else region:Hide() end
	end
	-- Shift swaps a jewelry card's text for the worn piece; Classic keeps the offer and moves the worn piece to hover.
	local comparison = button.saved ~= nil
	local detailText = comparison and button.saved[1] or button.detail:GetText()
	local noteText = comparison and button.saved[2] or button.note:GetText()
	local rows, effects, caption, replaces, amuletRank, losses
	if not nativeBody then
		rows, effects, caption, replaces, amuletRank, losses = ModifierRows(hand, card, button.label:GetText(), detailText)
	end
	local hasBanish = banish and banish:IsShown()
	local footer = hasBanish and BANISH_FOOTER or MARGIN
	Place(button.icon, "TOPLEFT", MARGIN, MARGIN, ICON)
	button.icon:SetHeight(ICON)
	Place(shortcut, "TOPRIGHT", -MARGIN, MARGIN - 1, 22)
	Font(shortcut, 12, "RIGHT")
	if hasBanish then Place(banish, "BOTTOM", 0, -BANISH_BOTTOM, inner - 4) end
	local zh = SurvivorUI_Language and SurvivorUI_Language() == "zh"
	local rarityName = card and rarities[tonumber(card.rarity)] and card.mode ~= "gold" and SurvivorUI_T(rarities[tonumber(card.rarity)])
	if rarityName and not zh then rarityName = string.upper(rarityName) end
	local rarity = rarityName and skin.rarity or button.rarityText
	local r, g, b = button.rarityText:GetTextColor()
	skin.rarity:SetText(rarityName or "")
	On(skin.rarity, rarityName)
	On(button.rarityText, not rarityName and skin.original[3].shown)
	Place(rarity, "TOPLEFT", TEXT_X, MARGIN - 1, width - TEXT_X - 40)
	Font(rarity, 13, "LEFT", { r, g, b })
	local titleY = MARGIN + 2 + math.max(Height(rarity), 13)
	Font(button.title, compact and 15 or 16, "LEFT")
	button.title:SetWidth(0)
	-- A name a little too long for one line steps down before it wraps, so it does not leave an orphan.
	for size = compact and 14 or 15, 14, -1 do
		if button.title:GetStringWidth() <= width - TEXT_X - MARGIN or button.title:GetStringWidth() > 1.15 * (width - TEXT_X - MARGIN) then break end
		Font(button.title, size, "LEFT")
	end
	Place(button.title, "TOPLEFT", TEXT_X, titleY, width - TEXT_X - MARGIN)
	local rank = spell and card and tonumber(card.new) == 0 and tonumber(card.rank)
	local ownNote = hand and hand.kind == "jewel" and card and (card.mode == "grow" or card.mode == "empower")
		and noteText and noteText ~= "" and Plain(noteText)
	local subtitleRegion = (rank and rank > 1 or ownNote or amuletRank) and skin.rank or button.sub
	if rank and rank > 1 then
		skin.rank:SetText(SurvivorUI_TF("Rank {1} → {2}", rank - 1, rank))
	elseif amuletRank then
		-- The rank and the native note share the subtitle, as a growing ring's note does.
		skin.rank:SetText(ownNote and amuletRank.."  ·  "..ownNote or amuletRank)
	elseif ownNote then
		skin.rank:SetText(ownNote)
	end
	On(skin.rank, subtitleRegion == skin.rank)
	On(button.sub, subtitleRegion == button.sub and skin.original[4].shown)
	local subtitle = math.max(MARGIN + ICON + 7, titleY + Height(button.title) + 4)
	Place(subtitleRegion, "TOPLEFT", MARGIN, subtitle, inner)
	Font(subtitleRegion, 11, "LEFT", subtitleRegion == skin.rank and MUTED or nil)
	local ruleY = subtitle + math.max(Height(subtitleRegion), 11) + 7
	Place(skin.headerRule, "TOPLEFT", MARGIN, ruleY, inner)
	local bodyY = ruleY + 9

	local note = not (spell and card and tonumber(card.new) == 0) and not ownNote
	local display = string.gsub(noteText or "", "( · %d+) (%d+)$", "%1/%2")
	display = string.gsub(display, "^(永久替换：)(.+)$", "|cffff6020%1|r|cffffffff%2|r")
	local displayNote = (comparison or display ~= noteText) and skin.note or button.note
	if displayNote == skin.note then
		skin.note:SetText(display)
		skin.note:SetTextColor(button.note:GetTextColor())
	end
	Place(displayNote, "BOTTOMLEFT", MARGIN, -footer, inner)
	Font(displayNote, 11, "LEFT")
	On(button.note, note and displayNote == button.note)
	On(skin.note, note and displayNote == skin.note)
	local noteHeight = note and Height(displayNote) or 0
	local available = height - footer - (noteHeight > 0 and noteHeight + 6 or 0)

	local primary, secondary, body, gap = compact and 16 or 19, compact and 10 or 11, compact and 11 or 12, compact and 4 or 10
	local rarityColor = card and tonumber(card.rarity) == 0 and PAPER or { r, g, b }
	local fullTotals = {}
	-- All selected changes share one size, stepped down a little so the longest stays on one line.
	local rowSize = primary
	for _, spec in ipairs(rows or {}) do
		if not spec.capped then
			skin.measure:SetText(spec.name)
			while rowSize > primary - 5 and rowSize > 13 do
				Font(skin.measure, rowSize, "LEFT")
				if skin.measure:GetStringWidth() <= inner then break end
				rowSize = rowSize - 1
			end
		end
	end
	-- Optional results sit under the change they belong to (index 0: after all
	-- changes). The bare step drops them to make room before any fallback.
	local notes, luckDetail = {}, nil
	local function Owner(code, label)
		for index, spec in ipairs(rows or {}) do
			if code and spec.code == code or label and spec.label == label then return index end
		end
		for index, spec in ipairs(rows or {}) do
			if spec.code == "d" or spec.label and spec.improved then return index end
		end
		return 0
	end
	local function Attach(code, label, text, color)
		local target = Owner(code, label)
		notes[target] = notes[target] or {}
		if type(text) == "table" then
			text.color = color
			table.insert(notes[target], text)
		else
			table.insert(notes[target], { text = text, color = color })
		end
	end
	local function Line(label, value)
		return { label = label, value = value }
	end
	-- One value, or a change when it changes, in a timed unit's format.
	local function Seconds(values, format)
		return values.before and values.before ~= values.after
			and SurvivorUI_TF(format[2], Number(values.before), Number(values.after))
			or SurvivorUI_TF(format[1], Number(values.after))
	end
	local function During(hasted)
		return hasted.coverage and SurvivorUI_TF("During {1} ({2} coverage)", SpellLabel(hasted.key),
			Number(100 * hasted.coverage, false, 0).."%") or SurvivorUI_TF("During {1}", SpellLabel(hasted.key))
	end
	-- The card's results read last: one skill damage gain for all its lines (a damage line's
	-- hits and a cooldown or attack interval line's casts multiply), then the buff's coverage.
	-- With a haste buff in the build, the same lines also read while it runs: a cooldown
	-- line can reach the floor there sooner (Sessions 047-051).
	local tail, gainFactor, during, hastedFactor, unknown = {}, nil, nil, 1, false
	for _, spec in ipairs(rows or {}) do
		if spec.gain then gainFactor = (gainFactor or 1) * (1 + spec.gain / 100) end
		if spec.during then
			during = spec.during
			if not spec.gain then unknown = true end
		end
	end
	for _, spec in ipairs(rows or {}) do
		local gain = spec.during and spec.during.gain or spec.gain
		if gain then hastedFactor = hastedFactor * (1 + gain / 100) end
	end
	if unknown then gainFactor = nil end
	-- Above the floor in both states the haste divides both intervals alike, so the gains match.
	if during and gainFactor and math.abs(hastedFactor - gainFactor) < 0.00005 then during = nil end
	-- A cooldown, duration, area or absorb line's final value is the skill's effective
	-- seconds, yards or share of maximum health from the native descriptions, not its
	-- percent total; with none known it shows none.
	local absorbed = {}
	if spell and card then
		local timed = {}
		for _, extra in ipairs(forecast and { forecast, unpack(forecast.extras or {}) } or {}) do
			if (extra.after or extra.hasted) and timedFormats[extra.unit] then timed[extra.unit] = extra end
		end
		for index, spec in ipairs(rows or {}) do
			local owned = timedCodes[spec.code] and not (spec.code == "c" and card.key == "demonic_knowledge")
			local extra = owned and timed[timedCodes[spec.code]]
			if extra then
				absorbed[extra] = true
				spec.total = extra.after and SurvivorUI_TF("Skill total {1}", Seconds(extra, timedFormats[extra.unit])) or nil
				local floor = spec.code == "c" and extra.unit == "cooldown" and SurvivorUI_RebornDamage
					and SurvivorUI_RebornDamage.CooldownFloor and SurvivorUI_RebornDamage.CooldownFloor(card.key)
				if spec.total and floor then
					spec.brokenTotal = string.gsub(SurvivorUI_TF("{1} (floor {2} s)", spec.total.."\n", Number(floor)), "\n%s+", "\n")
					spec.total = SurvivorUI_TF("{1} (floor {2} s)", spec.total, Number(floor))
				end
				spec.unit = nil
				if extra.hasted then
					notes[index] = notes[index] or {}
					table.insert(notes[index], Line(During(extra.hasted), Seconds(extra.hasted, timedFormats.cooldown)))
				end
			elseif owned then
				spec.total = nil
			end
		end
	end
	for index, spec in ipairs(rows or {}) do
		if spec.capNote then
			notes[index] = notes[index] or {}
			table.insert(notes[index], { text = spec.capNote, color = WARN })
		end
	end
	-- The hero's resulting stat under each jewelry change, from the live native
	-- sheet and caps; a replacement's losses read after all changes.
	local capNotes = {}
	if not bare and card and hand and hand.kind == "jewel" and SurvivorUI_RebornDamage and type(AZS_RUNSTATS) == "table" then
		local caps, seen = type(AZS_CAPS) == "table" and AZS_CAPS or {}, {}
		local function Hero(spec, target)
			local key = spec.delta and spec.label and SurvivorUI_RebornDamage.SheetStat(spec.label)
			local validated = forecast and forecast.stat == key and forecast.statBefore
			local before = key and sheetLabels[key] and not seen[key]
				and (validated or SurvivorUI_RebornAnalysisModel.Number(AZS_RUNSTATS[key]))
			if not before then return end
			seen[key] = true
			local cap = (key == "crit" or key == "cdr") and SurvivorUI_RebornAnalysisModel.Number(caps[key]) or nil
			local raw = before + spec.delta
			notes[target] = notes[target] or {}
			if cap and spec.delta < 0 and before >= cap then
				-- A capped sheet hides how far the total exceeds the cap, so a loss there has no known result.
				table.insert(notes[target], { label = SurvivorUI_T(sheetLabels[key]),
					value = SurvivorUI_TF("At cap {1}%, result unknown", Number(cap)) })
				return
			end
			table.insert(notes[target], HeroLine(SurvivorUI_T(sheetLabels[key]), before, cap and math.min(raw, cap) or raw))
			if cap and spec.delta > 0 then
				local text
				-- A sheet at the cap is whole-percent rounded: at most half a point of the pick could still apply.
				if before >= cap then
					text = SurvivorUI_TF("At cap {1}%: {2}% wasted", Number(cap), Number(spec.delta, false, 1))
				elseif raw > cap + 1e-9 then
					text = SurvivorUI_TF("Exceeds cap {1}%: {2}% wasted", Number(cap), Number(raw - cap, false, 1))
				elseif raw >= cap - 1e-9 then
					text = SurvivorUI_TF("Reaches cap {1}% after this pick", Number(cap))
				end
				if text then table.insert(capNotes, { target = target, text = text }) end
			end
		end
		for index, spec in ipairs(rows or {}) do Hero(spec, index) end
		for _, loss in ipairs(losses or {}) do Hero(loss, "loss") end
	end
	if forecast and not bare then
		local code, label = forecast.code, forecast.label
		if forecastLabels[forecast.unit] and forecast.gain then
			Attach(code, label, Line(SurvivorUI_T(forecastLabels[forecast.unit]), ForecastValue(forecast)))
		end
		-- A scheduling or growth result can lead the payload or follow a damage result.
		local results = {}
		if extraLabels[forecast.unit] then table.insert(results, forecast) end
		for _, extra in ipairs(forecast.extras or {}) do table.insert(results, extra) end
		for _, extra in ipairs(results) do
			local value
			-- An acquisition has only the offered value; an unchanged one reads once.
			if absorbed[extra] then
				value = nil
			elseif (extra.unit == "cooldown" or extra.unit == "duration") and extra.after then
				value = extra.before and extra.before ~= extra.after
					and SurvivorUI_TF("{1} → {2} s", Number(extra.before), "|cff85e8a8"..Number(extra.after).."|r")
					or SurvivorUI_TF("{1} s", Number(extra.after))
			elseif extra.unit == "coverage" and extra.after then
				value = (extra.before and extra.before ~= extra.after and Number(100 * extra.before, false, 1).."% → " or "")
					.."|cff85e8a8"..Number(100 * extra.after, false, 1).."%|r"
			elseif extra.unit == "frequency" and extra.cap and extra.cap.effectiveBefore == extra.cap.value then
				-- At the cap the waste line says it; a rounded sheet leaves no sound upper bound here.
				value = nil
			elseif extra.gain == 0 then
				value = Percent(0)
			elseif extra.gain then
				-- Cast rates come from 0.1 s intervals or whole-percent sheets: whole percents only.
				local shown = extra.unit == "frequency" and Number(math.abs(extra.gain), false, 0).."%" or Percent(math.abs(extra.gain))
				if extra.unit == "frequency" and shown == "0%" then shown = "<1%" end
				value = extra.gain > 0 and "|cff85e8a8+"..shown.."|r" or "−"..shown
			end
			-- A character-wide reduction stops at each spell's own floor: the rate of the spells above it.
			local labelKey = extra.unit == "frequency" and forecast.stat == "cdr" and "Cast rate of spells above their floor"
				or extraLabels[extra.unit]
			-- A skill's cast rate is left to its damage gain and coverage.
			if extra.unit == "frequency" and not forecast.stat then labelKey = nil end
			if extra.unit == "interval_reduction" and extra.rate then
				gainFactor = (gainFactor or 1) * (1 + extra.rate / 100)
				labelKey = nil
			end
			if value and labelKey and extra.unit == "coverage" then
				table.insert(tail, Line(SurvivorUI_T(labelKey), value))
			elseif value and labelKey then
				Attach(extra.code or code, extra.label or label, Line(SurvivorUI_T(labelKey), value))
			end
			-- The same while the haste buff runs: a buff's interval and coverage differ there.
			if extra.hasted and extra.unit == "coverage" then
				local hasted = extra.hasted
				table.insert(tail, Line(SurvivorUI_TF("Coverage during {1}", SpellLabel(hasted.key)),
					(hasted.before and hasted.before ~= hasted.after and Number(100 * hasted.before, false, 1).."% → " or "")
					.."|cff85e8a8"..Number(100 * hasted.after, false, 1).."%|r"))
			elseif extra.hasted and extra.unit == "cooldown" and not absorbed[extra] then
				Attach(extra.code or code, extra.label or label, Line(During(extra.hasted), Seconds(extra.hasted, timedFormats.cooldown)))
			end
		end
	end
	for _, note in ipairs(capNotes) do
		notes[note.target] = notes[note.target] or {}
		table.insert(notes[note.target], { text = note.text, color = WARN })
	end
	if not bare and hand and hand.kind == "jewel" and SurvivorUI_RebornLuckOffer then
		local ok, luck = pcall(SurvivorUI_RebornLuckOffer, hand, card)
		if ok and type(luck) == "table" and luck.luckBefore and luck.luckAfter then
			-- A Luck the pick takes away reads with the replacement's losses.
			local target = luck.luckAfter < luck.luckBefore and losses and losses[1] and "loss" or 0
			for index, spec in ipairs(rows or {}) do
				if spec.label == luck.label then target = index end
			end
			notes[target] = notes[target] or {}
			table.insert(notes[target], HeroLine(SurvivorUI_T("Hero Luck"), luck.luckBefore, luck.luckAfter))
			if luck.legendaryBefore and luck.legendaryAfter then
				table.insert(notes[target], HeroLine(SurvivorUI_T("Legendary per card"), luck.legendaryBefore, luck.legendaryAfter))
			end
			luckDetail = luck
		end
	end
	local noteSize, noteGap = compact and 11 or 12, compact and 2 or 6
	local noteCount, signature = 0, ""
	local function RenderNotes(list)
		for _, note in ipairs(list or {}) do
			noteCount = noteCount + 1
			signature = signature..(note.text or note.label..note.value).."\n"
			local region = skin.notes[noteCount]
			if not region then
				region = skin.Text()
				skin.notes[noteCount] = region
			end
			Font(region, noteSize, "LEFT", note.color or PAPER)
			if note.label then
				-- A value never breaks across lines: it moves under its label instead.
				region:SetText("|cffb0aaa3"..note.label.."|r  "..note.value)
				region:SetWidth(0)
				if region:GetStringWidth() > inner then region:SetText("|cffb0aaa3"..note.label.."|r\n"..note.value) end
			else
				region:SetText(note.text)
			end
			Place(region, "TOPLEFT", MARGIN, bodyY + noteGap, inner)
			region:Show()
			bodyY = bodyY + noteGap + Height(region)
		end
	end
	for index, spec in ipairs(rows or {}) do
		local row = skin.rows[index]
		if not row then
			row = { label = skin.Text(), total = skin.Text() }
			skin.rows[index] = row
		end
		-- A capped stat is shown but does not lead.
		Font(row.label, spec.capped and rowSize - 4 or rowSize, "LEFT", spec.improved and rarityColor or PAPER)
		row.label:SetText(spec.name)
		Place(row.label, "TOPLEFT", MARGIN, bodyY, inner)
		row.label:Show()
		bodyY = bodyY + Height(row.label)
		On(row.total, spec.total)
		if spec.total then
			Font(row.total, secondary, "LEFT", MUTED)
			row.total:SetText(spec.total)
			row.total:SetWidth(0)
			-- A floor that does not fit after the seconds starts the next line instead of splitting.
			if spec.brokenTotal and row.total:GetStringWidth() > inner then row.total:SetText(spec.brokenTotal) end
			if spec.unit and (row.total:GetStringWidth() > inner or math.max(spec.before, spec.after) >= 10000) then
				local function Abbreviate(coarse)
					row.total:SetText(SurvivorUI_TF(spec.prefix, Transition(spec.before, spec.after, spec.unit, true, coarse and 0 or 2)))
				end
				Abbreviate()
				if row.total:GetStringWidth() > inner then Abbreviate(true) end
				table.insert(fullTotals, spec.name.."  "..spec.total)
			end
			Place(row.total, "TOPLEFT", MARGIN, bodyY + noteGap, inner)
			bodyY = bodyY + noteGap + Height(row.total)
		end
		if spec.full then table.insert(fullTotals, spec.full) end
		RenderNotes(notes[index])
		bodyY = bodyY + gap
	end
	RenderNotes(notes[0])
	for index = table.getn(rows or {}) + 1, table.getn(skin.rows) do
		skin.rows[index].label:Hide()
		skin.rows[index].total:Hide()
	end
	On(skin.caption, caption)
	if caption then
		skin.caption:SetText(caption)
		Font(skin.caption, 10, "LEFT", MUTED)
		Place(skin.caption, "TOPLEFT", MARGIN, bodyY, inner)
		bodyY = bodyY + Height(skin.caption) + 2
	end
	local effectText = effects and effects[1] and table.concat(effects, "\n")
	On(skin.effects, effectText)
	if effectText then
		skin.effects:SetText(effectText)
		Font(skin.effects, rows and rows[1] and body or body + 1, "LEFT", PAPER)
		skin.effects:SetSpacing(compact and 2 or 4)
		Place(skin.effects, "TOPLEFT", MARGIN, bodyY, inner)
		bodyY = bodyY + Height(skin.effects) + gap
	end
	local lossNames = {}
	for _, loss in ipairs(losses or {}) do
		table.insert(lossNames, loss.name)
		table.insert(fullTotals, loss.full)
	end
	On(skin.losses, lossNames[1])
	if lossNames[1] then
		skin.losses:SetText(SurvivorUI_TF("After replacing: {1}", table.concat(lossNames, ", ")))
		Font(skin.losses, body - 1, "LEFT", LOSS)
		Place(skin.losses, "TOPLEFT", MARGIN, bodyY, inner)
		bodyY = bodyY + Height(skin.losses)
		RenderNotes(notes.loss)
		bodyY = bodyY + gap
	end
	-- The optional card value hint (RebornAnalysis.CardText) rides on the native detail text.
	local hint = replaces and detailText and string.match(detailText, "|cff92dce5(.-)|r%s*$")
	On(skin.hint, hint)
	if hint then
		skin.hint:SetText(hint)
		Font(skin.hint, 10, "LEFT", { 0.57, 0.86, 0.90 })
		Place(skin.hint, "TOPLEFT", MARGIN, bodyY, inner)
		bodyY = bodyY + Height(skin.hint) + gap
	end
	On(button.label, not rows)
	if not rows then
		Font(button.label, compact and 13 or 15, "LEFT")
		button.label:SetSpacing(2)
		Place(button.label, "TOPLEFT", MARGIN, bodyY, inner)
		if Height(button.label) > 0 then bodyY = bodyY + Height(button.label) + gap end
	end
	local showDetail = not replaces and detailText and detailText ~= ""
	local detailRegion = comparison and skin.detail or button.detail
	On(button.detail, showDetail and detailRegion == button.detail)
	On(skin.detail, showDetail and detailRegion == skin.detail)
	if showDetail then
		if detailRegion == skin.detail then
			skin.detail:SetText(detailText)
			skin.detail:SetTextColor(button.detail:GetTextColor())
		end
		Font(detailRegion, body, "LEFT")
		detailRegion:SetSpacing(compact and 1 or 3)
		Place(detailRegion, "TOPLEFT", MARGIN, bodyY, inner)
		bodyY = bodyY + Height(detailRegion) + gap
	end
	if during then
		table.insert(tail, 1, Line(SurvivorUI_TF("During {1}", SpellLabel(during.key)), ForecastValue({ gain = 100 * (hastedFactor - 1) })))
	end
	if gainFactor then
		table.insert(tail, 1, Line(SurvivorUI_T("Skill damage gain"), ForecastValue({ gain = 100 * (gainFactor - 1) })))
	end
	if tail[1] then
		RenderNotes(tail)
		bodyY = bodyY + gap
	end
	for index = noteCount + 1, table.getn(skin.notes) do skin.notes[index]:Hide() end
	local used = bodyY - gap
	if used > available then
		if not compact then return ClassicLayout(button, true, hand, card, forecast, nativeBody, true, bare) end
		if not bare and noteCount > 0 then return ClassicLayout(button, true, hand, card, forecast, nativeBody, true, true) end
		if rows then return ClassicLayout(button, true, hand, card, nil, true) end
		return ClassicLayout(button, false, hand, card)
	end
	if bare then forecast = nil end
	skin.luckDetail = luckDetail
	local previous = skin.forecast
	local expanded = fullTotals[1] and table.concat(fullTotals, "\n") or nil
	local equipped = hand and hand.kind == "jewel" and button.compare or nil
	local changed = skin.comparing ~= comparison or skin.fullTotals ~= expanded or skin.equipped ~= equipped
		or skin.signature ~= signature
		or (previous and (not forecast or previous.unit ~= forecast.unit or previous.gain ~= forecast.gain
		or previous.before ~= forecast.before or previous.after ~= forecast.after
		or previous.statBefore ~= forecast.statBefore or previous.statAfter ~= forecast.statAfter))
	skin.forecast, skin.fullTotals, skin.equipped, skin.comparing = forecast, expanded, equipped, comparison
	skin.signature = signature
	for _, piece in ipairs(skin.chrome) do piece:Hide() end
	button.crystalGlow:Hide()
	skin.color = { r, g, b }
	skin.panel:SetBackdropColor(0.042 + r * 0.048, 0.040 + g * 0.048, 0.047 + b * 0.048, 1)
	skin.panel:SetBackdropBorderColor(r, g, b, 0.50 + 0.50 * (button.rimFocus or 0))
	skin.headerRule:SetVertexColor(r, g, b, 0.26)
	for _, edge in ipairs(skin.focusRing.edges) do edge:SetBackdropBorderColor(r, g, b, edge.strength) end
	for _, spark in ipairs(skin.focusRing.sparks or {}) do spark:SetVertexColor(r, g, b) end
	skin.focusRing:SetAlpha(button.rimFocus or 0)
	skin.focusRing:Show()
	button.noHoverOutline = true
	if button.aura then
		button.aura:Hide()
		for _, spark in ipairs(button.sparks) do spark:Hide() end
	end
	skin.panel:Show()
	skin.contents:Show()
	if changed then
		skin.HideTip()
		if MouseIsOver and MouseIsOver(button) then skin.ShowTip() end
	end
end

-- The native hand fits its content after filling the cards and changing
-- Shift comparison. Refit only when an attribute label actually changes.
local function HookCardCapHints()
	if not (AZSCardsFrame and hooksecurefunc and SurvivorUI_RebornCardCapLines) then return end
	local clearAnalysis, refreshAnalysis = {}, {}
	for index = 1, 4 do
		local button = getglobal("AZSCard" .. index)
		if button and type(button.Fit) == "function" and button.detail then
			local slot = index
			local original, annotated, paintedHand, refitting
			local capDisplay
			local loggedHand
			-- Native FillCards writes the label before fitting. Shift comparison
			-- and late card tips only write the detail, including on an outgoing hand.
			local tracksHand = button.label and pcall(hooksecurefunc, button.label, "SetText", function()
				if not refitting then
					if paintedHand ~= AZS_CARDS then original, annotated, capDisplay = nil, nil, nil end
					paintedHand = AZS_CARDS
				end
			end)
			local function SetDetail(text)
				refitting = true
				button.detail:SetText(text)
				local ok, err = pcall(button.Fit)
				refitting = false
				if not ok then error(err) end
			end
			clearAnalysis[slot] = function()
				if not annotated or annotated == capDisplay then return end
				if button.saved and button.saved[1] == annotated then
					button.saved[1] = capDisplay
				elseif button.detail:GetText() == annotated then
					SetDetail(capDisplay)
				end
				annotated = capDisplay
			end
			local function Decorate()
				if refitting then return end
				local hand = AZS_CARDS
				local modern = Supports(button) and SurvivorUI_ClassicCardsAvailable()
				local classic = modern and SurvivorUI_ClassicCardsOn()
				if modern and not classic then
					if button.saved and button.saved[1] == annotated then button.saved[1] = original end
					if not button.saved and annotated ~= original and button.detail:GetText() == annotated then
						SetDetail(original)
					end
				elseif not button.saved and (not tracksHand or paintedHand == hand) then
					local display = button.detail:GetText()
					local base = display == annotated and original or display
					local card = hand and hand.kind == "jewel" and hand.cards and hand.cards[slot]
					local caps = SurvivorUI_RebornCardCapLines(card, base)
					capDisplay = caps
					local updated = capDisplay
					local analysis = SurvivorUI_RebornAnalysis
					if tracksHand and paintedHand and analysis and analysis.WantsCardHints() then
						local ok, hint = pcall(analysis.CardText, slot)
						if ok and hint and hint ~= "" then
							updated = (updated and updated ~= "" and updated .. "\n" or "") .. "|cff92dce5" .. hint .. "|r"
						end
					end
					original, annotated = base, updated
					if updated ~= display then
						SetDetail(updated)
					end
					if card and caps ~= base and loggedHand ~= hand and SurvivorUI_RebornRecording
						and SurvivorUI_RebornRecording() then
						loggedHand = hand
						SurvivorUI_RebornRecord("card_cap_hint", { slot = slot, mode = card.mode, text = caps })
					end
				end
				if modern then
					local offer = paintedHand and paintedHand.cards and paintedHand.cards[slot]
					local forecast
					if classic and paintedHand and paintedHand == hand and offer and SurvivorUI_RebornDamage then
						forecast = SurvivorUI_RebornDamage.Preview(hand, offer)
					end
					refitting = true
					local returned = ClassicLayout(button, classic, paintedHand, offer, forecast)
					if returned then
						if classic and not button.saved and annotated ~= original and button.detail:GetText() == annotated then
							button.detail:SetText(original)
							annotated = original
						end
						if classic then capDisplay = original end
						button.Fit()
					end
					refitting = false
				end
			end
			hooksecurefunc(button, "Fit", Decorate)
			-- The native hand shows a card as its scale-in starts but fits it only once it settles,
			-- so its frame art, rim and crystal (or the last hand's Classic colours) showed until then.
			hooksecurefunc(button, "Show", function()
				if button.hasOffer and SurvivorUI_ClassicCardsOn() then Decorate() end
			end)
			refreshAnalysis[slot] = function()
				if paintedHand and paintedHand == AZS_CARDS and AZSCardsFrame:IsShown() and button:IsShown() then
					Decorate()
				elseif Cards.skins[button] then
					local skin = Cards.skins[button]
					skin.HideTip()
					skin.forecast, skin.fullTotals = nil, nil
					skin.equipped, skin.comparing = nil, nil
				end
			end
			Cards.refresh[slot] = function()
				if button:IsShown() then button.Fit() end
			end
		end
	end
	if SurvivorUI_RebornAnalysis then
		SurvivorUI_RebornAnalysis.ClearCardDisplay = function()
			for _, clear in pairs(clearAnalysis) do pcall(clear) end
		end
		SurvivorUI_RebornAnalysis.RefreshCardDisplay = function()
			for _, refresh in pairs(refreshAnalysis) do pcall(refresh) end
		end
	end
	return true
end

if not HookCardCapHints() and hooksecurefunc then
	local cardWatch = CreateFrame("Frame")
	cardWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
	cardWatch:SetScript("OnEvent", function()
		if HookCardCapHints() then this:UnregisterEvent("PLAYER_ENTERING_WORLD") end
	end)
end

local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local WIDTH = 440
local PAD = 16
local WAIT = 4                  -- seconds in town before it shows
local TEXT = { 0.9, 0.9, 0.92 }

local shade, box

local function Font(parent, size, color)
	local line = parent:CreateFontString(nil, "OVERLAY")
	line:SetFont(SurvivorUI_FONT, size + (SurvivorUI_FONT_BUMP or 0), "OUTLINE")
	line:SetTextColor(color[1], color[2], color[3])
	return line
end

local function Close()
	shade:Hide()
end

local function Button(label, width, onClick)
	local button = SurvivorUI_GoldButton(box, width, nil, nil, SurvivorUI_T(label))
	button.icon:Hide()
	button.text:ClearAllPoints()
	button.text:SetPoint("CENTER", button, "CENTER", 0, 0)
	button:SetScript("OnClick", function()
		Close()
		onClick()
	end)
	return button
end

local function Build()
	shade = CreateFrame("Frame", "SurvivorUICardsShade", UIParent)
	shade:SetFrameStrata("FULLSCREEN_DIALOG")
	shade:SetAllPoints(UIParent)
	shade:EnableMouse(true)
	shade.dark = shade:CreateTexture(nil, "BACKGROUND")
	shade.dark:SetTexture(FLAT)
	shade.dark:SetVertexColor(0, 0, 0, 0.55)
	shade.dark:SetAllPoints(shade)
	shade:Hide()

	box = CreateFrame("Frame", "SurvivorUICardsNotice", shade)
	box:SetFrameLevel(shade:GetFrameLevel() + 5)
	box:SetWidth(WIDTH)
	box:SetPoint("CENTER", UIParent, "CENTER", 0, -30)
	box:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
	box:SetBackdropColor(0.05, 0.05, 0.07, 0.98)
	box:SetBackdropBorderColor(0, 0, 0, 1)
	box:EnableMouse(true)

	local accent = SurvivorUI_ACCENT or { 1, 0.82, 0 }
	local stripe = box:CreateTexture(nil, "ARTWORK")
	stripe:SetTexture(FLAT)
	stripe:SetVertexColor(accent[1], accent[2], accent[3], 1)
	stripe:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
	stripe:SetPoint("TOPRIGHT", box, "TOPRIGHT", -1, -1)
	stripe:SetHeight(2)

	local title = Font(box, 13, TEXT)
	title:SetPoint("TOP", box, "TOP", 0, -14)
	title:SetText(SurvivorUI_T("Hidden while you choose a card"))
	local text = Font(box, 10, TEXT)
	text:SetWidth(WIDTH - 2 * PAD)
	text:SetPoint("TOP", title, "BOTTOM", 0, -8)
	text:SetText(SurvivorUI_T("Survivor UI now hides itself while you choose a card, so the cards fit on any screen. You can bring it all back as it was, or show only some pieces, such as the meter or the build list."))

	local keep = Button("Keep it hidden", 120, function() end)
	keep:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -66, 14)
	local before = Button("Show as before", 120, function()
		local shown = SurvivorUI_CardsShown()
		for index = 1, table.getn(SurvivorUI_CARD_PIECES) do
			shown[SurvivorUI_CARD_PIECES[index].key] = true
		end
		SurvivorUI_RefreshCards()
	end)
	before:SetPoint("BOTTOM", box, "BOTTOM", 0, 14)
	local choose = Button("Choose pieces", 120, function()
		if SurvivorUI_OpenOptions then
			SurvivorUI_OpenOptions("layout")
		end
	end)
	choose:SetPoint("BOTTOMLEFT", box, "BOTTOM", 66, 14)

	box:SetHeight(14 + title:GetHeight() + 8 + text:GetHeight() + 14 + 17 + 14)
end

local watch = CreateFrame("Frame")
local wait, inTown = 0, 0
watch:SetScript("OnUpdate", function()
	wait = wait + arg1
	if wait < 1 then
		return
	end
	wait = 0
	if not SurvivorUIDB then
		return
	end
	if SurvivorUIDB.cardsNoticeSeen or not AZS_SetOnTopOfScreens then
		this:SetScript("OnUpdate", nil)
		return
	end
	local change = getglobal("SurvivorUIChangeShade")
	if not AZS_GetPhase or AZS_GetPhase() ~= "ready" or (change and change:IsShown()) or not SurvivorUI_GoldButton then
		inTown = 0
		return
	end
	inTown = inTown + 1
	if inTown >= WAIT then
		SurvivorUIDB.cardsNoticeSeen = true
		this:SetScript("OnUpdate", nil)
		Build()
		AZS_SetOnTopOfScreens(shade, true)
		shade:Show()
	end
end)
