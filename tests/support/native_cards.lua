-- A host stand-in for the native Reborn level-up and jewelry cards
-- (AzerothSurvivors/Cards.lua): the AZSCardsFrame and AZSCard1..4 regions,
-- sizes, anchors, font sizes, colors and text that SurvivorUI's Classic skin
-- reads, plus the native Fit, fill and Shift comparison behaviour it hooks.
-- The geometry was recorded from the 0.8.3 interface file and is unchanged in
-- 0.8.11; tests/test_card_layout.lua checks it when AZS_NATIVE_ROOT points at a
-- local copy of that addon. The fill follows 0.8.8: it marks each offered
-- card's Fit pending, and the fade-in (FadeCardText) shows the card's text
-- regions and then runs that Fit. A spell description that arrives later is
-- written only when it differs and refits on the next fade step. No native
-- code or art is included: textures are named placeholders, fonts are the
-- frame stand-in's, and the input, focus, staggered animation and tray
-- behaviour are not simulated. The 0.8.11 focus light is built (hidden) but
-- not animated; tests/card_scene.lua lights the focused card.
-- Requires tests/support/frames.lua to be installed first.

local Native = {
	CARD_W = 238, CARD_H = 328, CARD_GAP = 26,
	ICON_SIZE = 54, ICON_TOP = 65,
	RARITY_GAP = 9, NAME_GAP = 3, RULE_GAP = 6, NAME_SIZE = 18,
	NOTE_INSET = 32, FOOT_RULE_GAP = 5,
	HEADER_H = 118, BANISH_GAP = -10, BANISH_H = 52, BANISH_INSET = 60,
	-- Font sizes of the number, rarity, sub, detail, bonus label, note and Banish text.
	FONTS = { number = 13, rarity = 11, sub = 13, detail = 13, label = 15, note = 12, banish = 15 },
	MAX_CARDS = 4,
	AURA_ROOM = 28, SPARKS = 10,
}

local OFFWHITE, GRAY, TITLE = { 196 / 255, 196 / 255, 196 / 255 }, { 128 / 255, 128 / 255, 128 / 255 }, { 1, 234 / 255, 137 / 255 }
local TITLE_CODE = "fff2d79d"
Native.RARITY_RGB = { [0] = { 192 / 255, 192 / 255, 192 / 255 }, { 0.28, 0.66, 0.41 }, { 0.34, 0.57, 0.83 },
	{ 0.66, 0.40, 0.79 }, { 0.88, 0.60, 0.26 } }
Native.RARITY_CODE = { [0] = "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }

-- The native strings the cards show, English key to zhCN text (the 0.8.3 locale).
local STRINGS = {
	zhCN = {
		["New spell"] = "新法术", ["Rank %d  »  %d"] = "等级%d  ·  %d",
		["Takes a spell slot · %d/%d"] = "占用一个法术栏位 · %d/%d", ["Improves a spell you know"] = "强化一个你已掌握的法术",
		["New amulet"] = "新护符", ["Empower"] = "强化", ["Upgrade"] = "强化", ["New piece"] = "新部件",
		["Banish %d"] = "放逐%d", ["(max)"] = "（最高）", ["You wear now:"] = "你现在穿戴的：",
		["Your rings now:"] = "你现在的戒指：", ["Your trinkets now:"] = "你现在的饰品：", ["Your amulets now:"] = "你现在的护符：",
		["You wear no ring yet."] = "你还没有佩戴戒指。", ["You wear no trinket yet."] = "你还没有佩戴饰品。",
		["You wear no amulet yet."] = "你还没有佩戴护符。", ["Rank %d"] = "等级%d",
		["Common"] = "普通", ["Uncommon"] = "优秀", ["Rare"] = "稀有", ["Epic"] = "史诗", ["Legendary"] = "传说",
		["+%d%% damage"] = "伤害+%d%%", ["-%d%% cooldown"] = "冷却时间-%d%%", ["+%d targets"] = "目标+%d",
		["+%d%% area"] = "范围+%d%%", ["+%d%% duration"] = "持续时间+%d%%", ["+%d%% critical strike"] = "暴击+%d%%",
		["+%d%% absorb"] = "吸收+%d%%",
	},
}
local BOOST_TEXT = { d = "+%d%% damage", c = "-%d%% cooldown", t = "+%d targets", a = "+%d%% area", u = "+%d%% duration",
	k = "+%d%% critical strike", b = "+%d%% absorb" }
local RARITY = { [0] = "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local SLOT_NAME = {
	ring = { "You wear no ring yet.", "Your rings now:" },
	trinket = { "You wear no trinket yet.", "Your trinkets now:" },
	amulet = { "You wear no amulet yet.", "Your amulets now:" },
}

local function Spaced(text)
	return (string.gsub(string.upper(text or ""), "([%z\1-\127\194-\244][\128-\191]*)", "%1 ")):sub(1, -2)
end

local function Font(region, size)
	region:SetFont("AzeriteFont", size, "OUTLINE")
end

return function(Frames, locale)
	local words = STRINGS[locale] or {}
	local function L(key) return words[key] or key end
	local cards = CreateFrame("Frame", "AZSCardsFrame", UIParent)
	cards:SetWidth(3 * Native.CARD_W + 2 * Native.CARD_GAP)
	cards:SetHeight(Native.CARD_H + 80)
	cards:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	Native.frame, Native.buttons = cards, {}

	for i = 1, Native.MAX_CARDS do
		local b = CreateFrame("Button", "AZSCard" .. i, cards)
		b:SetWidth(Native.CARD_W)
		b:SetHeight(Native.CARD_H)
		b:SetPoint("TOPLEFT", cards, "TOPLEFT", (i - 1) * (Native.CARD_W + Native.CARD_GAP), 0)
		b.id = i
		b.banish = CreateFrame("Button", "AZSCard" .. i .. "Banish", b)
		b.banish:SetWidth(Native.CARD_W - Native.BANISH_INSET)
		b.banish:SetHeight(Native.BANISH_H)
		b.banish:SetPoint("TOP", b, "BOTTOM", 0, -Native.BANISH_GAP)
		b.banish:SetBackdrop({ edgeSize = 32 })
		b.banish:SetBackdropColor(0.02, 0.02, 0.02, 1)
		b.banish:SetBackdropBorderColor(192 / 255, 192 / 255, 192 / 255, 1)
		b.banish.dumpName = "banish"
		b.banishText = b.banish:CreateFontString(nil, "OVERLAY")
		Font(b.banishText, Native.FONTS.banish)
		b.banishText:SetPoint("CENTER", b.banish, "CENTER", 0, 0)
		b.banishText:SetTextColor(229 / 255, 178 / 255, 38 / 255)
		b.banish:Hide()
		b.art = b:CreateTexture(nil, "BACKGROUND")
		b.art:SetAllPoints(b)
		b.art.dumpName = "native card art"
		b.rim, b.rimGlow = {}, {}
		for pass = 1, 3 do
			local edge = b:CreateTexture(nil, "BORDER")
			edge:SetAllPoints(b)
			table.insert(pass == 3 and b.rimGlow or b.rim, edge)
		end
		b.glow = b:CreateTexture(nil, "BORDER")
		b.glow:SetAllPoints(b)
		b.glow:Hide()
		-- 0.8.11 focus light: the frame band's glow round the card and its sparks, eased in with the rim.
		b.aura = b:CreateTexture(nil, "BORDER")
		b.aura:SetTexture("Interface\\AddOns\\AzerothSurvivors\\Media\\card-rim-light")
		b.aura:SetPoint("TOPLEFT", b, "TOPLEFT", -Native.AURA_ROOM, Native.AURA_ROOM)
		b.aura:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", Native.AURA_ROOM, -Native.AURA_ROOM)
		b.aura:SetBlendMode("ADD")
		b.aura.dumpName = "focus light"
		b.aura:Hide()
		b.sparks = {}
		for n = 1, Native.SPARKS do
			local spark = b:CreateTexture(nil, "BORDER")
			spark:SetTexture("Interface\\AddOns\\AzerothSurvivors\\Media\\card-spark")
			spark:SetBlendMode("ADD")
			spark:Hide()
			b.sparks[n] = spark
		end
		b.crystalGlow = b:CreateTexture(nil, "BORDER")
		b.crystalGlow:SetWidth(100)
		b.crystalGlow:SetHeight(104)
		b.crystalGlow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
		b.crystalGlow:Hide()
		b.pennant = b:CreateTexture(nil, "ARTWORK")
		b.pennant:SetWidth(46)
		b.pennant:SetHeight(60)
		b.pennant:SetPoint("TOPLEFT", b, "TOPLEFT", 19, 0)
		local face = CreateFrame("Frame", nil, b)
		face:SetWidth(Native.CARD_W)
		face:SetHeight(Native.CARD_H)
		face:SetPoint("CENTER", b, "CENTER", 0, 0)
		face:SetFrameLevel(b:GetFrameLevel() + 1)
		local number = b:CreateFontString(nil, "OVERLAY")
		Font(number, Native.FONTS.number)
		number:SetTextColor(unpack(OFFWHITE))
		number:SetPoint("CENTER", b.pennant, "CENTER", 0, 5)
		number:SetText(i)
		b.icon = face:CreateTexture("AZSCard" .. i .. "Icon", "ARTWORK")
		b.icon:SetWidth(Native.ICON_SIZE)
		b.icon:SetHeight(Native.ICON_SIZE)
		b.icon:SetPoint("CENTER", face, "TOP", 0, -Native.ICON_TOP)
		b.icon.dumpName = "icon"
		local rarity = face:CreateFontString(nil, "OVERLAY")
		Font(rarity, Native.FONTS.rarity)
		rarity:SetPoint("TOP", b.icon, "BOTTOM", 0, -Native.RARITY_GAP)
		b.rarityText = rarity
		local title = face:CreateFontString(nil, "OVERLAY")
		Font(title, Native.NAME_SIZE)
		title:SetPoint("TOP", rarity, "BOTTOM", 0, -Native.NAME_GAP)
		title:SetWidth(Native.CARD_W - 32)
		b.title = title
		local sub = face:CreateFontString(nil, "OVERLAY")
		Font(sub, Native.FONTS.sub)
		sub:SetTextColor(unpack(GRAY))
		sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
		b.sub = sub
		b.rule = face:CreateTexture(nil, "ARTWORK")
		b.rule:SetHeight(1)
		b.rule:SetWidth((Native.CARD_W - 50) / 2)
		b.rule:SetPoint("TOPRIGHT", sub, "BOTTOM", 0, -Native.RULE_GAP)
		b.ruleRight = face:CreateTexture(nil, "ARTWORK")
		b.ruleRight:SetHeight(1)
		b.ruleRight:SetWidth((Native.CARD_W - 50) / 2)
		b.ruleRight:SetPoint("TOPLEFT", sub, "BOTTOM", 0, -Native.RULE_GAP)
		local detail = face:CreateFontString(nil, "OVERLAY")
		Font(detail, Native.FONTS.detail)
		detail:SetTextColor(unpack(OFFWHITE))
		detail:SetPoint("TOP", sub, "BOTTOM", 0, -(2 * Native.RULE_GAP + 1))
		detail:SetWidth(Native.CARD_W - 58)
		detail:SetSpacing(3)
		b.detail = detail
		local label = face:CreateFontString(nil, "OVERLAY")
		Font(label, Native.FONTS.label)
		label:SetTextColor(1, 1, 1)
		label:SetPoint("TOP", detail, "BOTTOM", 0, -8)
		label:SetWidth(Native.CARD_W - 58)
		label:SetSpacing(2)
		b.label = label
		local note = face:CreateFontString(nil, "OVERLAY")
		Font(note, Native.FONTS.note)
		note:SetTextColor(unpack(GRAY))
		note:SetPoint("BOTTOM", face, "BOTTOM", -26, Native.NOTE_INSET)
		note:SetWidth(Native.CARD_W - 104)
		b.note = note
		local footRule = face:CreateTexture(nil, "ARTWORK")
		footRule:SetVertexColor(1, 1, 1, 0.12)
		footRule:SetHeight(1)
		footRule:SetPoint("BOTTOMLEFT", note, "TOPLEFT", 0, Native.FOOT_RULE_GAP)
		footRule:SetPoint("BOTTOMRIGHT", note, "TOPRIGHT", 0, Native.FOOT_RULE_GAP)
		-- Shrinks the bonus and detail, then the name, then packs the gaps, as the native Fit does.
		b.Fit = function()
			local tight = false
			local function H(region) return region:GetStringHeight() end
			local function Set(nameSize, detailSize, labelSize)
				Font(title, nameSize)
				Font(detail, detailSize)
				Font(label, labelSize)
				detail:SetSpacing(tight and 0 or detailSize >= 12 and 3 or 2)
				label:SetSpacing(tight and 0 or labelSize >= 13 and 2 or 1)
				label:ClearAllPoints()
				label:SetPoint("TOP", detail, "BOTTOM", 0, tight and -4 or -8)
			end
			local function Fits()
				local top = Native.ICON_TOP + Native.ICON_SIZE / 2 + Native.RARITY_GAP + H(rarity) + Native.NAME_GAP
				local used = H(title) + 4 + H(sub) + 2 * Native.RULE_GAP + 1 + H(detail) + (tight and 4 or 8) + H(label)
				local foot = Native.NOTE_INSET + H(note) + Native.FOOT_RULE_GAP + (tight and 2 or 6)
				return top + used <= Native.CARD_H - foot
			end
			local nameSize, detailSize, labelSize = Native.NAME_SIZE, 13, 15
			Set(nameSize, detailSize, labelSize)
			while not Fits() do
				if labelSize > 11 or detailSize > 11 then
					labelSize, detailSize = math.max(11, labelSize - 1), math.max(11, detailSize - 1)
				elseif nameSize > 16 then
					nameSize = nameSize - 1
				elseif not tight then
					tight = true
				elseif nameSize > 14 then
					nameSize = nameSize - 1
				else
					break
				end
				Set(nameSize, detailSize, labelSize)
			end
		end
		b.texts = { number, rarity, title, sub, b.rule, b.ruleRight, detail, label, note, footRule }
		b:Hide()
		Native.buttons[i] = b
	end

	local function BonusLine(text)
		local amount, rest = string.match(text, "^(%S+)%s+(.+)$")
		if not amount then return text end
		return "|cff1eff00" .. amount .. "|r " .. rest
	end

	local function ChangeLine(name, before, after, way)
		if way == "=" then return "|cff999999" .. name .. "  " .. before .. " " .. L("(max)") .. "|r" end
		return "|cff999999" .. name .. "|r  " .. before .. " » |c" .. (way == "-" and "ffff4040" or "ff1eff00") .. after .. "|r"
	end

	local function CompareText(offer)
		local slot = SLOT_NAME[offer.slot]
		if not slot then return nil end
		local lines = {}
		for _, worn in ipairs(AZS_GEAR or {}) do
			if worn.slot == offer.slot and (offer.mode ~= "grow" or worn.name == offer.name) then
				local text = "|c" .. (Native.RARITY_CODE[worn.rarity] or "ffffffff") .. worn.name .. "|r"
				if worn.slot == "amulet" then text = text .. "\n|cff999999" .. string.format(L("Rank %d"), worn.amount or 1) .. "|r" end
				table.insert(lines, text .. "\n" .. string.gsub(worn.text or "", " · ", "\n"))
			end
		end
		if #lines == 0 then return "|cff999999" .. L(slot[1]) .. "|r" end
		return "|cffffd100" .. L(offer.mode == "new" and slot[2] or "You wear now:") .. "|r\n" .. table.concat(lines, "\n\n")
	end

	-- Fills the cards from an AZS_CARDS-shaped hand as the native FillCards does.
	function Native.Fill(hand)
		AZS_CARDS = hand
		local list, jewel = hand.cards or {}, hand.kind == "jewel"
		local count = math.max(1, math.min(Native.MAX_CARDS, #list))
		cards:SetWidth(count * Native.CARD_W + (count - 1) * Native.CARD_GAP)
		for i, b in ipairs(Native.buttons) do
			local c = list[i]
			b.saved, b.rimFocus = nil, nil
			if c and (hand.bn or 0) > 0 and (not jewel or (c.mode ~= "gold" and c.mode ~= "empower")) then
				b.banish:Show()
				b.banishText:SetText(string.format(L("Banish %d"), hand.bn) .. (i == 1 and "   |cff808080[B]|r" or ""))
			else
				b.banish:Hide()
			end
			local rgb = Native.RARITY_RGB[c and c.rarity or 0] or Native.RARITY_RGB[0]
			b.rarityText:SetTextColor(rgb[1], rgb[2], rgb[3])
			if c and not jewel then b.crystalGlow:Show() else b.crystalGlow:Hide() end
			if c then
				b.icon:SetTexture("Interface\\Icons\\" .. (c.icon or "INV_Misc_QuestionMark"))
				b.icon.rarity = c.rarity
				b.rarityText:SetText(c.mode == "gold" and "" or Spaced(L(RARITY[c.rarity] or "")))
				b.title:SetText("|c" .. TITLE_CODE .. (c.name or c.key or "") .. "|r")
			end
			if c and jewel then
				local kind = c.mode == "amulet" and "New amulet" or c.mode == "empower" and "Empower"
					or c.mode == "grow" and "Upgrade" or c.mode == "gold" and "" or "New piece"
				b.sub:SetText(L(kind))
				local shade = (c.mode ~= "grow" and c.mode ~= "empower" and c.mode ~= "gold") and TITLE or GRAY
				b.sub:SetTextColor(shade[1], shade[2], shade[3])
				local lines = {}
				if c.mode ~= "grow" or (c.detail or "") == "" then
					for part in string.gmatch(c.effect or "", "[^,]+") do
						table.insert(lines, BonusLine((string.gsub(part, "^%s+", ""))))
					end
				end
				b.label:SetText(table.concat(lines, "\n"))
				local changes = {}
				for entry in string.gmatch(c.detail or "", "[^%^]+") do
					local name, before, after, way = string.match(entry, "^(.-)=(.-)=(.-)=(.)$")
					if name then table.insert(changes, ChangeLine(name, before, after, way)) end
				end
				b.detail:SetText(table.concat(changes, "\n"))
				b.note:SetText(string.gsub(c.note or "", "^Replaces (.-) for good$",
					"|cffff6020Replaces|r |cffffffff%1|r |cffff6020for good|r"))
				b.compare = CompareText(c)
				b.hasOffer = true
				b:Show()
			elseif c then
				local rank = tonumber(c.rank) or 1
				b.sub:SetText(c.new == 1 and L("New spell") or string.format(L("Rank %d  »  %d"), rank - 1, rank))
				local shade = c.new == 1 and TITLE or GRAY
				b.sub:SetTextColor(shade[1], shade[2], shade[3])
				local lines = {}
				for code, n in string.gmatch(tostring(c.lines or ""), "(%a)(%d+):?%d*:?%d*") do
					table.insert(lines, BonusLine(string.format(L(BOOST_TEXT[code] or (code .. " %d")), tonumber(n))))
				end
				b.label:SetText(table.concat(lines, "\n"))
				b.detail:SetText(c.new == 1 and hand.tips and hand.tips[i] or "")
				b.compare = nil
				b.note:SetText(c.new == 1 and string.format(L("Takes a spell slot · %d/%d"), (hand.sl or 0) + 1, hand.slm or 0)
					or L("Improves a spell you know"))
				b.hasOffer = true
				b:Show()
			else
				b.compare = nil
				b.hasOffer = false
				b:Hide()
			end
			b.fitPending = b.hasOffer
			Native.Fade(b, 0)
		end
		cards:Show()
		for _, b in ipairs(Native.buttons) do
			if b.hasOffer then Native.Fade(b, 1) end
		end
	end

	-- FadeCardText: the text regions follow the card's fade, and a pending Fit runs once it shows.
	function Native.Fade(b, alpha)
		local visible = alpha > 0
		if visible ~= b.textVisible then
			b.textVisible = visible
			for _, region in ipairs(b.texts) do
				if visible then region:Show() else region:Hide() end
			end
		end
		if visible and b.fitPending then
			b.Fit()
			b.fitPending = false
		end
	end

	-- AZSCARDTIP on the hand up: ShowNewSpellTip writes a changed description, refit on the next step.
	function Native.Tip(i, text)
		local b, c = Native.buttons[i], AZS_CARDS.cards and AZS_CARDS.cards[i]
		AZS_CARDS.tips = AZS_CARDS.tips or {}
		AZS_CARDS.tips[i] = text
		if AZS_CARDS.kind ~= "jewel" and c and c.new == 1 and text ~= "" and b.detail:GetText() ~= text then
			b.detail:SetText(text)
			b.fitPending = true
		end
		Native.Fade(b, 1)
	end

	function Native.ShowCompare(on)
		for _, b in ipairs(Native.buttons) do
			if b.compare and on then
				b.saved = b.saved or { b.detail:GetText(), b.note:GetText() }
				b.detail:SetText(b.compare)
				b.note:SetText("")
			elseif b.saved then
				b.detail:SetText(b.saved[1])
				b.note:SetText(b.saved[2])
				b.saved = nil
			end
			if b:IsShown() then b.Fit() end
		end
	end

	return Native
end
