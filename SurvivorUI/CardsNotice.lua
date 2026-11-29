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
local PAPER, MUTED = { 0.92, 0.90, 0.87 }, { 0.68, 0.66, 0.64 }
local rarities = { [0] = "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local forecastLabels = {
	projectile = "Est. damage per projectile",
	channel = "Estimated full-channel damage",
	demon = "Demon damage bonus",
	direct = "Est. direct damage gain",
	expected = "Expected damage gain",
}
local sheetLabels = { dmg = "Hero damage bonus", crit = "Hero critical chance", critd = "Hero critical damage" }
local forecastHelp = {
	projectile = "Estimated non-critical damage for one projectile.",
	channel = "Estimated non-critical damage over the full channel.",
	demon = "Offered cumulative bonus to demon damage.",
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

local function ForecastValue(forecast, shorten, coarse)
	if forecast.gain then return "|cff85e8a8+"..Percent(forecast.gain).."|r" end
	local suffix = forecast.unit == "demon" and "%" or ""
	local function Format(n)
		return Number(n, shorten, coarse and 0 or 2)..suffix
	end
	if not forecast.before then return Format(forecast.after) end
	local gap = shorten and " " or "  "
	return Format(forecast.before)..gap.."|cff99958e→|r"..gap.."|cff85e8a8"..Format(forecast.after).."|r"
end

-- Use the localized native descriptions for unfamiliar modifiers. The right
-- column shows the native offer, with the same precision as its wire values.
local function ModifierRows(hand, card, label, detail, comparison, omitDemonTotal)
	if not card or comparison then return end
	local model = SurvivorUI_RebornAnalysisModel
	if hand.kind == "spell" then
		local boosts, labels = model.Boosts(card.lines), Lines(label)
		if not boosts or table.getn(boosts) ~= table.getn(labels) then return end
		local rows = {}
		for index, boost in ipairs(boosts) do
			local name = Plain(labels[index])
			if card.key == "demonic_knowledge" and boost.code == "d" then
				name = SurvivorUI_TF("Demon damage +{1}%", boost.amount)
			elseif card.key == "demonic_knowledge" and boost.code == "c" then
				name = SurvivorUI_TF("Attack interval −{1}%", boost.amount)
			end
			local total, unit
			local repeatedDemon = omitDemonTotal and card.key == "demonic_knowledge" and boost.code == "d"
			if boost.before and boost.after and not repeatedDemon then
				unit = string.find(name, "%", 1, true) and "%" or ""
				total = boost.before..unit.." → "..boost.after..unit
			end
			rows[index] = { name = name, total = total, before = boost.before, after = boost.after, unit = unit,
				improved = boost.amount > 0 }
		end
		return rows, false
	end
	if hand.kind ~= "jewel" or (card.mode ~= "grow" and card.mode ~= "empower" and card.mode ~= "amulet") then return end
	local changes, descriptions = model.JewelryChanges(card.detail), Lines(detail)
	if not changes or table.getn(changes) ~= table.getn(descriptions) then return end
	local rows = {}
	for index, change in ipairs(changes) do
		local name = change.label
		local before = model.Number(string.match(change.before, "^([%d.]+)%%$"))
		local after = model.Number(string.match(change.after, "^([%d.]+)%%$"))
		local total = change.before.." → "..change.after
		if change.way == "=" then
			total = change.before.."  ·  "..SurvivorUI_T("At cap")
		elseif before and after then
			local delta = after - before
			name = name.." "..(delta >= 0 and "+" or "−")..Percent(math.abs(delta))
		end
		if change.way ~= "=" and string.find(Plain(descriptions[index]), "("..SurvivorUI_T("At cap")..")", 1, true) then
			total = total.."  ·  "..SurvivorUI_T("At cap")
		end
		rows[index] = { name = name, total = total, before = before, after = after,
			unit = before and after and "%" or nil, improved = change.way == "+" }
	end
	local special
	if label and label ~= "" then
		local remaining = {}
		for _, line in ipairs(Lines(label)) do
			local duplicates
			local plain = Plain(line)
			for _, change in ipairs(changes) do
				local stat = string.match(plain, "^(.-)%s*[%+%-][%d.]+%%$")
					or string.match(plain, "^[%+%-][%d.]+%%%s+(.+)$")
				if stat == change.label then duplicates = true; break end
			end
			if not duplicates then table.insert(remaining, plain) end
		end
		special = table.concat(remaining, "\n")
	end
	return rows, true, special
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
	local skin = { panel = panel, contents = contents, chrome = chrome, rows = {}, Text = Text,
		headerRule = Rule(), forecastRule = Rule(), columnLabel = Text(), metricLabel = Text(), metricValue = Text(),
		rarity = Text(), note = Text(), rank = Text(), sheetLabel = Text(), sheetValue = Text(), special = Text() }
	Cards.skins[button] = skin
	if button.rim[1] then
		hooksecurefunc(button.rim[1], "SetAlpha", function()
			local c = skin.color
			if skin.original and c then
				skin.panel:SetBackdropBorderColor(c[1], c[2], c[3], 0.50 + 0.50 * (button.rimFocus or 0))
			end
		end)
	end
	local function HideTip()
		if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
	end
	if button.HookScript then
		button:HookScript("OnEnter", function()
			local forecast = skin.forecast
			if not (GameTooltip and (not button.saved or skin.replaceComparison)
				and (forecast or skin.fullTotals or skin.equipped)) then return end
			if GameTooltip:IsShown() and not GameTooltip:IsOwned(button) then return end
			GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
			GameTooltip:SetText(forecast and SurvivorUI_T(forecastLabels[forecast.unit]) or button.title:GetText())
			if forecast then
				if forecast.after then GameTooltip:AddLine(ForecastValue(forecast), 1, 1, 1) end
				if forecast.stat then
					GameTooltip:AddLine(SurvivorUI_T(sheetLabels[forecast.stat]).."  "..
						Transition(forecast.statBefore, forecast.statAfter, "%"), 0.82, 0.82, 0.82, true)
				end
				GameTooltip:AddLine(SurvivorUI_T(forecastHelp[forecast.unit]), 0.82, 0.82, 0.82, true)
			end
			if skin.fullTotals then GameTooltip:AddLine(skin.fullTotals, 0.82, 0.82, 0.82, true) end
			if skin.equipped then GameTooltip:AddLine(skin.equipped, 0.82, 0.82, 0.82, true) end
			GameTooltip:Show()
		end)
		button:HookScript("OnLeave", HideTip)
		button:HookScript("OnHide", HideTip)
	end
	skin.HideTip = HideTip
	return skin
end

-- Reposition native regions and paint supplemental rows inside their card.
local function ClassicLayout(button, enabled, hand, card, forecast, nativeBody, omitDemonTotal)
	local skin = Cards.skins[button]
	if not enabled and not (skin and skin.original) then return end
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
		skin.equipped, skin.replaceComparison = nil, nil
		skin.panel:Hide()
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
	local replaceComparison = not nativeBody and hand and hand.kind == "jewel" and card
		and (card.mode == "grow" or card.mode == "empower" or card.mode == "amulet")
		and SurvivorUI_RebornAnalysisModel.JewelryChanges(card.detail) ~= nil
	local comparison = button.saved ~= nil and not replaceComparison
	local noteText = button.saved and replaceComparison and button.saved[2] or button.note:GetText()
	local hasBanish = banish and banish:IsShown()
	local footer = math.max(46, hasBanish and banish:GetHeight() + 18 or 0)
	Place(button.icon, "TOPLEFT", 16, 16, 40)
	button.icon:SetHeight(40)
	Place(shortcut, "TOPRIGHT", -13, 14, 22)
	Font(shortcut, 12, "RIGHT")
	if hasBanish then Place(banish, "BOTTOM", 0, -12, width - 56) end
	local zh = SurvivorUI_Language and SurvivorUI_Language() == "zh"
	local localizedRarity = zh and card and rarities[tonumber(card.rarity)] and card.mode ~= "gold"
	local rarity = localizedRarity and skin.rarity or button.rarityText
	local r, g, b = button.rarityText:GetTextColor()
	if localizedRarity then skin.rarity:SetText(SurvivorUI_T(rarities[tonumber(card.rarity)])) end
	On(skin.rarity, localizedRarity)
	On(button.rarityText, not localizedRarity and skin.original[3].shown)
	Place(rarity, "TOPLEFT", 67, 13, width - 104)
	Font(rarity, 15, "LEFT", { r, g, b })
	Place(button.title, "TOPLEFT", 67, 34, width - 81)
	Font(button.title, 16, "LEFT")
	local subtitle = 37 + Height(button.title)
	local rank = spell and card and tonumber(card.new) == 0 and tonumber(card.rank)
	local subtitleRegion = rank and rank > 1 and skin.rank or button.sub
	if subtitleRegion == skin.rank then skin.rank:SetText(SurvivorUI_TF("Rank {1} → {2}", rank - 1, rank)) end
	On(skin.rank, subtitleRegion == skin.rank)
	On(button.sub, subtitleRegion == button.sub and skin.original[4].shown)
	Place(subtitleRegion, "TOPLEFT", 67, subtitle, width - 87)
	Font(subtitleRegion, 11, "LEFT", subtitleRegion == skin.rank and MUTED or nil)
	local bump = math.max(0, SurvivorUI_FONT_BUMP or 0)
	local bodyY = math.max(88 + 4 * bump, subtitle + Height(subtitleRegion) + 15)
	Place(skin.headerRule, "TOPLEFT", 16, bodyY - 11, width - 32)

	local note = not (spell and card and tonumber(card.new) == 0)
	local displayNote, normalized = button.note, 0
	if zh and note and card and not comparison and (tonumber(card.new) == 1 or card.mode == "new") then
		local display
		display, normalized = string.gsub(noteText or "", "( · %d+) (%d+)$", "%1/%2")
		if normalized > 0 then
			displayNote = skin.note
			skin.note:SetText(display)
			skin.note:SetTextColor(button.note:GetTextColor())
		end
	end
	if note and button.saved and replaceComparison then
		displayNote = skin.note
		skin.note:SetText(noteText)
		skin.note:SetTextColor(button.note:GetTextColor())
	end
	Place(displayNote, "BOTTOMLEFT", 16, -footer, width - 32)
	Font(displayNote, 10, "LEFT")
	On(button.note, note and displayNote == button.note)
	On(skin.note, note and displayNote == skin.note)
	local noteHeight = note and Height(displayNote) or 0
	local available = height - footer - noteHeight - 10
	Font(button.label, 16, "LEFT")
	Font(button.detail, 12, "LEFT")
	button.label:SetSpacing(3)
	button.detail:SetSpacing(4)
	local rows, replacesDetail, special
	if not nativeBody then
		local detailText = button.saved and replaceComparison and button.saved[1] or button.detail:GetText()
		rows, replacesDetail, special = ModifierRows(hand, card, button.label:GetText(), detailText, comparison, omitDemonTotal)
	end
	local maxRows = rows and table.getn(rows) or 0
	local hasTotals
	for _, row in ipairs(rows or {}) do if row.total then hasTotals = true; break end end
	Place(skin.columnLabel, "TOPRIGHT", -16, bodyY - 3, width - 32)
	Font(skin.columnLabel, 9, "RIGHT", MUTED)
	skin.columnLabel:SetText(SurvivorUI_T(spell and "Offered totals"
		or card and card.slot == "amulet" and "Offered comparison" or "Jewelry totals"))
	On(skin.columnLabel, hasTotals)
	if not nativeBody and not comparison then bodyY = bodyY + 14 end
	Place(button.label, "TOPLEFT", 16, bodyY, width - 32)
	local fullTotals = {}
	for index = 1, maxRows do
		local spec = rows[index]
		local row = skin.rows[index]
		if not row then
			row = { label = skin.Text(), total = skin.Text() }
			skin.rows[index] = row
		end
		local rarityColor = card and tonumber(card.rarity) == 0 and PAPER or { r, g, b }
		Font(row.label, 18, "LEFT", spec.improved and rarityColor or PAPER)
		Font(row.total, 11, "RIGHT", MUTED)
		row.label:SetText(spec.name)
		row.label:SetWidth(0)
		row.total:SetText(spec.total)
		row.total:SetWidth(0)
		local limit = width - 124
		if spec.unit and (row.total:GetStringWidth() > limit or math.max(spec.before, spec.after) >= 10000) then
			local function Abbreviate(coarse)
				row.total:SetText(Transition(spec.before, spec.after, spec.unit, true, coarse and 0 or 2))
			end
			Abbreviate()
			if row.total:GetStringWidth() > limit then Abbreviate(true) end
			table.insert(fullTotals, spec.name.."  "..spec.total)
		end
		local totalWidth = spec.total and math.min(limit, math.ceil(row.total:GetStringWidth()) + 1) or 0
		local labelWidth = width - 32 - totalWidth - (spec.total and 6 or 0)
		local stacked = spec.total and row.label:GetStringWidth() > labelWidth
		if stacked then labelWidth = width - 32 end
		Place(row.label, "TOPLEFT", 16, bodyY, labelWidth)
		Place(row.total, "TOPRIGHT", -16, bodyY + (stacked and Height(row.label) or 3), totalWidth)
		row.label:Show()
		On(row.total, spec.total)
		bodyY = bodyY + (stacked and Height(row.label) + Height(row.total)
			or math.max(Height(row.label), Height(row.total) + (spec.total and 3 or 0))) + 5
	end
	for index = maxRows + 1, table.getn(skin.rows) do
		skin.rows[index].label:Hide()
		skin.rows[index].total:Hide()
	end
	On(button.label, not rows and not comparison)
	if not rows and not comparison and Height(button.label) > 0 then bodyY = bodyY + Height(button.label) + 9 end
	Place(button.detail, "TOPLEFT", 16, bodyY, width - 32)
	On(button.detail, not replacesDetail)
	local used = bodyY + (not replacesDetail and Height(button.detail) or 0)
	On(skin.special, special and special ~= "")
	if special and special ~= "" then
		skin.special:SetText(special)
		Place(skin.special, "TOPLEFT", 16, used + 3, width - 32)
		Font(skin.special, 11, "LEFT", MUTED)
		used = used + Height(skin.special) + 3
	end
	if used > available and not replacesDetail then
		Font(button.detail, 11, "LEFT")
		used = bodyY + Height(button.detail)
	end
	if used > available then
		if rows then return ClassicLayout(button, true, hand, card, nil, true) end
		return ClassicLayout(button, false, hand, card)
	end

	-- Optional values never move modifiers or force the native fallback.
	local forecastY = used + 12
	local forecastHeight = forecast and forecast.stat and (73 + 3 * bump) or (55 + 2 * bump)
	forecast = not comparison and forecastY + forecastHeight <= available and forecast or nil
	if forecast and not forecastLabels[forecast.unit] then forecast = nil end
	if forecast and forecast.unit == "demon" and rows and not omitDemonTotal then
		return ClassicLayout(button, enabled, hand, card, forecast, nativeBody, true)
	end
	local previous = skin.forecast
	local expanded = fullTotals[1] and table.concat(fullTotals, "\n") or nil
	if comparison or skin.fullTotals ~= expanded or (previous and (not forecast or previous.unit ~= forecast.unit
		or previous.gain ~= forecast.gain or previous.before ~= forecast.before or previous.after ~= forecast.after
		or previous.statBefore ~= forecast.statBefore or previous.statAfter ~= forecast.statAfter)) then
		skin.HideTip()
	end
	skin.forecast, skin.fullTotals = forecast, expanded
	skin.replaceComparison = replaceComparison and rows ~= nil
	skin.equipped = skin.replaceComparison and button.compare or nil
	for _, region in ipairs({ skin.forecastRule, skin.metricLabel, skin.metricValue }) do On(region, forecast) end
	On(skin.sheetLabel, forecast and forecast.stat)
	On(skin.sheetValue, forecast and forecast.stat)
	if forecast then
		Place(skin.forecastRule, "TOPLEFT", 16, forecastY, width - 32)
		if forecast.stat then
			Font(skin.sheetLabel, 10, "LEFT", MUTED)
			Font(skin.sheetValue, 12, "RIGHT", PAPER)
			skin.sheetLabel:SetText(SurvivorUI_T(sheetLabels[forecast.stat]))
			skin.sheetValue:SetText(Transition(forecast.statBefore, forecast.statAfter, "%", true))
			skin.sheetLabel:SetWidth(0)
			skin.sheetValue:SetWidth(0)
			local valueWidth = math.ceil(skin.sheetValue:GetStringWidth())
			local labelWidth = width - 40 - valueWidth
			if skin.sheetLabel:GetStringWidth() > labelWidth then Font(skin.sheetLabel, 9, "LEFT", MUTED) end
			Place(skin.sheetLabel, "TOPLEFT", 16, forecastY + 11, labelWidth)
			Place(skin.sheetValue, "TOPRIGHT", -16, forecastY + 9, valueWidth + 1)
			forecastY = forecastY + 22 + bump
		end
		Place(skin.metricLabel, "TOP", 0, forecastY + 11, width - 32)
		Place(skin.metricValue, "TOP", 0, forecastY + 28 + bump, width - 32)
		Font(skin.metricLabel, 11, "CENTER", MUTED)
		Font(skin.metricValue, 16, "CENTER", PAPER)
		skin.metricLabel:SetText(SurvivorUI_T(forecastLabels[forecast.unit]))
		skin.metricValue:SetText(ForecastValue(forecast, true))
		skin.metricValue:SetWidth(0)
		if skin.metricValue:GetStringWidth() > width - 38 then
			skin.metricValue:SetText(ForecastValue(forecast, true))
		end
		if skin.metricValue:GetStringWidth() > width - 38 then
			skin.metricValue:SetText(ForecastValue(forecast, true, true))
		end
		if skin.metricValue:GetStringWidth() > width - 38 then Font(skin.metricValue, 14, "CENTER", PAPER) end
		skin.metricValue:SetWidth(width - 32)
	end
	for _, piece in ipairs(skin.chrome) do piece:Hide() end
	button.crystalGlow:Hide()
	skin.color = { r, g, b }
	skin.panel:SetBackdropColor(0.042 + r * 0.048, 0.040 + g * 0.048, 0.047 + b * 0.048, 1)
	skin.panel:SetBackdropBorderColor(r, g, b, 0.50 + 0.50 * (button.rimFocus or 0))
	skin.headerRule:SetVertexColor(r, g, b, 0.26)
	skin.forecastRule:SetVertexColor(0.71, 0.62, 0.49, 0.23)
	skin.panel:Show()
	skin.contents:Show()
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
			refreshAnalysis[slot] = function()
				if paintedHand and paintedHand == AZS_CARDS and AZSCardsFrame:IsShown() and button:IsShown() then
					Decorate()
				elseif Cards.skins[button] then
					local skin = Cards.skins[button]
					skin.HideTip()
					skin.forecast, skin.fullTotals = nil, nil
					skin.equipped, skin.replaceComparison = nil, nil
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
