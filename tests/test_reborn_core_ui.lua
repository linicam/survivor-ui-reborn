-- Host tests for the presentation boundary. Native game actions are represented
-- by unchanged handler identities, and this suite sends no game commands.
table.getn = table.getn or function(t) return #t end
unpack = unpack or table.unpack
do
	local function Popup(strata, level)
		local p = { scripts = {}, strata = strata, level = level }
		function p:HookScript(event, fn) self.scripts[event] = fn end
		function p:IsShown() return self.visible end
		function p:GetFrameStrata() return self.strata end
		function p:SetFrameStrata(value) self.strata = value end
		function p:GetFrameLevel() return self.level end
		function p:SetFrameLevel(value) self.level = value end
		function p:Show()
			if self.visible then return end
			self.visible = true
			if self.scripts.OnShow then self.scripts.OnShow() end
		end
		function p:Hide()
			if not self.visible then return end
			self.visible = false
			if self.scripts.OnHide then self.scripts.OnHide() end
		end
		return p
	end
	GameMenuFrame = Popup("FULLSCREEN_DIALOG", 60)
	function ToggleGameMenu() if GameMenuFrame:IsShown() then GameMenuFrame:Hide() else GameMenuFrame:Show() end end
	function SurvivorUI_RebornActive() return true end
	function hooksecurefunc(target, method, hook)
		local original = target[method]
		target[method] = function(...) original(...); hook(...) end
	end
	dofile("SurvivorUI/Popups.lua")
	local history, upgrades = Popup("DIALOG", 2), Popup("DIALOG", 2)
	SurvivorUI_RegisterPopup(history)
	SurvivorUI_RegisterPopup(upgrades)
	ToggleGameMenu()
	history:Show()
	upgrades:Show()
	assert(upgrades:GetFrameStrata() == "FULLSCREEN_DIALOG" and upgrades.level > history.level and history.level > GameMenuFrame.level)
	ToggleGameMenu()
	assert(not upgrades:IsShown() and history:IsShown() and GameMenuFrame:IsShown())
	ToggleGameMenu()
	assert(not history:IsShown() and GameMenuFrame:IsShown())
	ToggleGameMenu()
	assert(not GameMenuFrame:IsShown())
	ToggleGameMenu()
	history:Show()
	upgrades:Show()
	history:Show()
	assert(history.level > upgrades.level, "reopening a shown popup raises it")
	GameMenuFrame:SetFrameStrata("TOOLTIP")
	GameMenuFrame:SetFrameLevel(100)
	assert(upgrades.strata == "TOOLTIP" and upgrades.level > 100 and history.level > upgrades.level)
	upgrades:Hide()
	ToggleGameMenu()
	assert(not history:IsShown() and GameMenuFrame:IsShown())
	upgrades:Show()
	local alreadyOpen = Popup("DIALOG", 2)
	local shade = Popup("FULLSCREEN_DIALOG", 3)
	alreadyOpen:Show()
	SurvivorUI_RegisterPopup(alreadyOpen, shade)
	assert(shade.strata == alreadyOpen.strata and shade.level > upgrades.level and shade.level < alreadyOpen.level)
	ToggleGameMenu()
	assert(not alreadyOpen:IsShown() and upgrades:IsShown() and GameMenuFrame:IsShown())
	local installedToggle = ToggleGameMenu
	function SurvivorUI_RebornActive() return false end
	local original = Popup("DIALOG", 2)
	SurvivorUI_RegisterPopup(original)
	original:Show()
	assert(ToggleGameMenu == installedToggle and original.strata == "DIALOG" and original.level == 2)
	GameMenuFrame, ToggleGameMenu, SurvivorUI_RegisterPopup, hooksecurefunc = nil, nil, nil, nil
end
local Load = loadstring or load
local function Read(path)
	local file = assert(io.open(path, "rb"))
	local source = file:read("*a")
	file:close()
	return source
end

local function Section(source, first, last)
	local a = assert(source:find(first, 1, true))
	local b = assert(source:find(last, a + 1, true))
	return source:sub(a, b - 1)
end

local function Noop() end
do
	local source = Read("SurvivorUI/BossBars.lua")
	dofile("SurvivorUI/Format.lua")
	local wanted = assert(Load(Section(source, "local KINDS =", "local function Settings()")
		..Section(source, "local Field = SurvivorUI_Field", "local function Playing()")
		..Section(source, "local function Wanted(", "-- The kinds in their order")
		.."return Wanted"))()
	local shape = { kinds = { Boss = { on = true } } }
	assert(wanted({ kind = "boss", hp = 100 }, shape))
	assert(wanted({ kind = "rift", hp = 12270960 }, shape))
	shape.kinds.Boss.on = false
	assert(not wanted({ kind = "rift", hp = 12270960 }, shape))
end
do
	local db = {}
	local neither, game = assert(Load("local DB = ...\n" .. Section(Read("SurvivorUI/Options.lua"), "local GAME = {", "-- Ticked on:")
		.. "return NeitherShown, GAME"))(function() return db end)
	local off, on = function() return false end, function() return true end
	assert(not neither(game.bosses, off), "the game's boss bars show by default")
	db.noGameBosses = true
	assert(neither(game.bosses, off) and not neither(game.bosses, on), "module off and the game's hidden: no boss bars")
	db.trackerHealth = true
	assert(not neither(game.bosses, off), "the run tracker's boss health stands in")
	assert(db.noGameBosses and db.trackerHealth and db.bossBars == nil, "the warning changes no setting")
	print("PASS: boss bars settings warn when neither SurvivorUI's nor the game's bars show")
end
local function Frame()
	-- Reborn 0.8.3 native Cards.lua: CARD_W, CARD_H = 238, 328 (0.8.2: 248, 342).
	local self = { points = {}, shown = true, width = 238, height = 328, scripts = {}, registrations = {}, spacing = 3 }
	function self:SetScript(event, fn) self.scripts[event] = fn end
	function self:HookScript(event, after)
		local before = self.scripts[event]
		self.scripts[event] = function(...)
			if before then before(...) end
			after(...)
		end
	end
	function self:RegisterEvent(event) self.registrations[event] = true end
	function self:Show() self.shown = true end
	function self:Hide() self.shown = false end
	function self:IsShown() return self.shown end
	function self:SetWidth(value) self.width = value end
	function self:SetHeight(value) self.height = value end
	function self:GetWidth() return self.width end
	function self:GetHeight() return self.height end
	function self:SetText(value) self.text = value end
	function self:GetText() return self.text end
	function self:SetAlpha(value) self.alpha = value end
	function self:ClearAllPoints() self.points = {} end
	function self:SetPoint(...) table.insert(self.points, { ... }) end
	function self:GetNumPoints() return #self.points end
	function self:GetPoint(i) return unpack(self.points[i]) end
	function self:SetFont(...) self.font = { ... } end
	function self:GetFont() return unpack(self.font or { "Game font", 14, "OUTLINE" }) end
	function self:GetSpacing() return self.spacing end
	function self:SetSpacing(value) self.spacing = value end
	function self:GetStringHeight() return self.text and self.text ~= "" and (self.stringHeight or 16) or 0 end
	function self:GetStringWidth() return #(self.text or "") * 6 end
	function self:GetTextColor() return 0.7, 0.3, 0.9 end
	function self:SetTextColor() end
	function self:GetJustifyH() return self.justify or "CENTER" end
	function self:SetJustifyH(value) self.justify = value end
	function self:SetTexture() end
	function self:SetVertexColor() end
	function self:CreateFontString() local node = Frame(); table.insert(self, node); return node end
	function self:CreateTexture() local node = Frame(); table.insert(self, node); return node end
	function self:GetFrameLevel() return 2 end
	function self:SetFrameLevel() end
	function self:SetBackdrop() end
	function self:SetBackdropColor() end
	function self:SetBackdropBorderColor(...) self.border = { ... } end
	function self:SetAllPoints() end
	return self
end

local frames = {}
function CreateFrame()
	local frame = Frame()
	table.insert(frames, frame)
	return frame
end

function getglobal(key) return _G[key] end
function SurvivorUI_T(key) return key end
function SurvivorUI_TF(key, ...)
	local values = { ... }
	return (key:gsub("{(%d)}", function(index) return tostring(values[tonumber(index)]) end))
end
function hooksecurefunc(object, key, after)
	local before = object[key]
	object[key] = function(...) before(...); after(...) end
end

local reborn = true
function SurvivorUI_RebornActive() return reborn end
function SurvivorUI_RebornCardCapLines(card, text)
	return card and card.mode == "grow" and text .. " (addon cap)" or text
end
SurvivorUI_FONT = "Addon font"
SurvivorUIDB = {}
AZSCardsFrame = Frame()
for slot = 1, 4 do
	local card = Frame()
	for _, key in ipairs({ "art", "glow", "pennant", "crystalGlow", "icon", "title", "rarityText", "sub", "label", "detail", "note", "rule", "ruleRight" }) do
		card[key] = Frame()
		card[key]:SetPoint("CENTER", card, "CENTER", 0, 0)
	end
	card.rim, card.rimGlow = { Frame() }, { Frame() }
	card.texts = {}
	-- Reborn 0.8.8 lists ten text regions; Banish fades separately.
	for index = 1, 10 do card.texts[index] = Frame() end
	card.texts[1]:SetPoint("CENTER", card.pennant, "CENTER", 0, 5)
	card.banish, card.scripts.OnClick, card.scripts.OnKeyDown = Frame(), Noop, Noop
	card.banish:SetHeight(24)
	card.banish:SetPoint("TOP", card, "BOTTOM", 0, -5)
	card.icon:SetWidth(60)
	card.icon:SetHeight(60)
	card.Fit = function()
		-- Native Fit measures the current text and resets these fonts and the
		-- bonus anchor. The other region anchors and sizes come from creation.
		local tight = card.detail:GetStringHeight() > 100
		card.label:ClearAllPoints()
		card.label:SetPoint("TOP", card.detail, "BOTTOM", 0, tight and -4 or -8)
		card.label:SetFont("Game font", tight and 11 or 15, "OUTLINE")
		card.title:SetFont("Game title", tight and 14 or 20, "OUTLINE")
		card.detail:SetFont("Game detail", tight and 11 or 13, "OUTLINE")
		card.detail:SetSpacing(tight and 0 or 3)
	end
	_G["AZSCard"..slot] = card
end

dofile("SurvivorUI/RebornAnalysisModel.lua")
SurvivorUI_RebornAnalysis = { WantsCardHints = function() return false end }
dofile("SurvivorUI/CardsNotice.lua")
local card = AZSCard1
local function Hand(kind, count, label, detail, offer)
	AZS_CARDS = { kind = kind, cards = {} }
	for slot = 1, 4 do
		local button = _G["AZSCard"..slot]
		button.saved = nil
		if slot <= count then
			AZS_CARDS.cards[slot] = offer or {}
			button:Show()
			button.label:SetText(label)
			button.detail:SetText(detail)
			if kind == "spell" then button.crystalGlow:Show() else button.crystalGlow:Hide() end
			button.Fit()
		else
			button:Hide()
		end
	end
end

local spellLabel = "+65% damage\n+2 targets"
Hand("spell", 3, spellLabel, "Native first-acquisition description", { lines = "d65:0:65t2:0:2", new = 1 })
assert(SurvivorUI_ClassicCardsOn() and not card.art:IsShown() and card.icon:GetWidth() == 38)
assert(card.texts[1]:GetPoint(1) == "TOPRIGHT" and card.banish:GetPoint(1) == "BOTTOM")
local function Skin(button) return button.texts[table.getn(button.texts)] end
local function VisibleCardText(button, fragment)
	for _, region in ipairs(Skin(button)) do
		if Skin(button):IsShown() and region:IsShown()
			and (region:GetText() or ""):find(fragment, 1, true) then return region end
	end
end
assert(VisibleCardText(card, "Damage +65%") and VisibleCardText(card, "Targets +2"))
assert(not VisibleCardText(card, "0% → 65%"), "a newly acquired spell's total repeats its bonus and is omitted")
assert(VisibleCardText(card, "Damage +65%"):GetJustifyH() == "LEFT")
assert(card.detail:GetText() == "Native first-acquisition description" and card.detail:GetFont() == "Addon font")
assert(not AZSCard4:IsShown() and card:GetWidth() == 238 and card:GetHeight() == 328)
assert(card.banish:GetWidth() == 238 - 32, "the Classic layout follows the native 0.8.3 card width")
card.Fit()
local regionCount = #Skin(card)
card.Fit()
assert(card.label:GetText() == spellLabel and #Skin(card) == regionCount, "repeated Fit must reuse the same rows")
local hiddenLabel = not card.label:IsShown()
for _, region in ipairs(card.texts) do region:Hide() end
for _, region in ipairs(card.texts) do region:Show() end
card.Fit()
assert(Skin(card):IsShown() and card.label:IsShown() == not hiddenLabel and VisibleCardText(card, "Damage +65%"),
	"a native 0.8.8 fade-in followed by its pending Fit restores the Classic skin's own visibility")
SurvivorUI_ToggleClassicCards()
assert(not SurvivorUI_ClassicCardsOn() and SurvivorUIDB.rebornClassicCards == false and card.art:IsShown())
assert(card.label:GetText() == spellLabel and card.label:GetFont() == "Game font" and card.icon:GetWidth() == 60)
assert(card.crystalGlow:IsShown() and card.scripts.OnClick == Noop and card.scripts.OnKeyDown == Noop)
assert(card.texts[1]:GetPoint(1) == "CENTER" and card.banish:GetPoint(1) == "TOP")
-- Reborn 0.8.8 FadeCardText hides every b.texts region at alpha 0 and shows them all as the
-- card fades in, then runs the pending Fit: the switched-off skin must not come back with them.
local function FadeIn(button)
	for _, region in ipairs(button.texts) do region:Hide() end
	for _, region in ipairs(button.texts) do region:Show() end
	button.Fit()
end
FadeIn(card)
assert(not Skin(card):IsShown() and card.label:IsShown(), "a native fade-in keeps the switched-off Classic skin hidden")

Hand("jewel", 4, "Luck +75.6%\nGold +63%", "Luck 20% » 75.6%", { mode = "grow", detail = "Luck 20% » 75.6%" })
assert(card.art:IsShown() and AZSCard4:IsShown() and not card.crystalGlow:IsShown())
SurvivorUI_ToggleClassicCards()
assert(not card.art:IsShown() and not AZSCard4.art:IsShown())
card.saved = { card.detail:GetText() }
card.detail:SetText("Native Shift comparison")
card.Fit()
SurvivorUI_ToggleClassicCards()
assert(card.art:IsShown() and card.detail:GetText() == "Native Shift comparison" and not card.crystalGlow:IsShown())
card.saved = nil
SurvivorUI_ToggleClassicCards()
card.detail.stringHeight = 1000
card.Fit()
assert(card.art:IsShown() and card.label:GetFont() == "Game font", "overflow returns the card to its native presentation")
assert(SurvivorUI_ClassicCardsOn())
reborn = false
assert(not SurvivorUI_ClassicCardsAvailable(), "original clients do not opt into the style")
reborn = true
do
	-- A part that follows another (Jewelry worn follows the build list) reads
	-- the size it is drawn at, so the edit card's slider shows it.
	local saved = SurvivorUIDB
	SurvivorUIDB = { partScale = { build = 1.25 } }
	assert(Load(Section(Read("SurvivorUI/Mover.lua"), "local PARTS = {", "-- A part's size on screen, the whole interface's times its own.")))()
	assert(SurvivorUI_GetScale("worn") == 1.25, "a following part reads its leader's size")
	SurvivorUIDB.partScale.worn = 0.8
	assert(SurvivorUI_GetScale("worn") == 0.8, "a part's own size wins once set")
	assert(SurvivorUI_GetScale("unknown") == 1, "an unknown part reads 1")
	SurvivorUIDB = saved
end
print("PASS: spell and jewelry card geometry, native restoration, controls, multiple affixes and overflow fallback")

do
	local picks = 0
	local pick = function() picks = picks + 1 end
	card.scripts.OnClick, card.scripts.OnKeyDown = pick, pick
	local function NativeChrome(spell, label, size, y)
		assert(card.art:IsShown() and card.glow:IsShown() and card.rim[1]:IsShown())
		assert(card.pennant:IsShown() and card.texts[10]:IsShown() and card.crystalGlow:IsShown() == spell)
		assert(card.icon:GetWidth() == 60 and card.icon:GetHeight() == 60 and card.icon:GetPoint(1) == "CENTER")
		local face, points = card.label:GetFont()
		local point, relative, anchor, _, offset = card.label:GetPoint(1)
		assert(face == "Game font" and points == size and card.label:GetText() == label)
		assert(point == "TOP" and relative == card.detail and anchor == "BOTTOM" and offset == y)
		assert(card.scripts.OnClick == pick and card.scripts.OnKeyDown == pick)
	end
	card.detail.stringHeight = nil
	Hand("spell", 3, spellLabel, "First spell description", { lines = "d65:0:65t2:0:2", new = 1 })
	card.scripts.OnClick()
	Hand("jewel", 4, "Jewelry bonus", "Current jewelry before and after", { mode = "grow" })
	assert(SurvivorUI_ClassicCardsOn() and not card.art:IsShown())
	assert(card.detail:GetText() == "Current jewelry before and after (addon cap)")
	card.saved = { card.detail:GetText(), "Current note" }
	card.detail:SetText("Current jewelry Shift comparison")
	card.detail.stringHeight = 130
	card.Fit()
	SurvivorUI_ToggleClassicCards()
	NativeChrome(false, "Jewelry bonus", 11, -4)
	assert(card.detail:GetText() == "Current jewelry Shift comparison")
	assert(card.saved[1] == "Current jewelry before and after")
	card.detail:SetText(card.saved[1])
	card.saved, card.detail.stringHeight = nil, nil
	card.Fit()
	NativeChrome(false, "Jewelry bonus", 15, -8)

	SurvivorUI_ToggleClassicCards()
	Hand("jewel", 4, "Different jewelry", "Different comparison", { mode = "grow" })
	card.scripts.OnKeyDown()
	Hand("spell", 3, spellLabel, "Next spell description", { lines = "d65:0:65t2:0:2", new = 1 })
	assert(not AZSCard4:IsShown() and not card.art:IsShown())
	SurvivorUI_ToggleClassicCards()
	NativeChrome(true, spellLabel, 15, -8)
	assert(card.detail:GetText() == "Next spell description" and not card.saved and picks == 2)
	print("PASS: successive spell and jewelry hands restore their own native fit after selection in both directions")
end

do
	local forecast = { unit = "projectile", before = 608, after = 815 }
	SurvivorUI_RebornDamage = { Preview = function()
		if SurvivorUIDB.rebornDamagePreview ~= false then return forecast end
	end }
	Hand("spell", 3, spellLabel, "Native damage text", { lines = "d65:0:65t2:0:2" })
	SurvivorUI_ToggleClassicCards()
	assert(VisibleCardText(card, "65%") and not VisibleCardText(card, "815") and not VisibleCardText(card, "34.05%"),
		"a skill card's own percent is its damage gain; the forecast stays off the card")
	forecast = { unit = "direct", gain = 2.93, stat = "dmg", statBefore = 251, statAfter = 261.3 }
	Hand("jewel", 3, "Damage +10.3%", "Native damage text", { mode = "new", rarity = 2 })
	assert(VisibleCardText(card, "+2.93%") and VisibleCardText(card, "Est. direct damage gain"))
	assert(card.detail:GetText() == "Native damage text")
	GameTooltip = Frame()
	function GameTooltip:SetOwner(owner) self.owner = owner end
	function GameTooltip:IsOwned(owner) return self.owner == owner end
	function GameTooltip:AddLine() end
	local nativeIcon = Frame()
	GameTooltip:SetOwner(nativeIcon)
	GameTooltip:SetText("Original native spell description")
	card.scripts.OnEnter()
	assert(GameTooltip:IsOwned(nativeIcon) and GameTooltip:GetText() == "Original native spell description")
	GameTooltip:Hide()
	card.scripts.OnEnter()
	assert(GameTooltip:IsShown() and GameTooltip:IsOwned(card))
	local _, _, _, _, metricY = VisibleCardText(card, "+2.93%"):GetPoint(1)
	local _, _, _, _, rowY = VisibleCardText(card, "10.3%"):GetPoint(1)
	card.Fit()
	assert(VisibleCardText(card, "+2.93%"):GetText():find("|cff85e8a8+2.93%", 1, true))
	card.saved = { card.detail:GetText() }
	card.detail:SetText("Native Shift comparison")
	card.Fit()
	assert(not GameTooltip:IsShown(), "Shift dismisses the card's supplemental hover")
	SurvivorUIDB.rebornDamagePreview = false
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	assert(card.detail:GetText() == "Native Shift comparison")
	card.detail:SetText(card.saved[1])
	card.saved = nil
	card.Fit()
	assert(card.detail:GetText() == "Native damage text")
	assert(not VisibleCardText(card, "+2.93%"))
	SurvivorUIDB.rebornDamagePreview = true
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	assert(VisibleCardText(card, "+2.93%") and select(5, VisibleCardText(card, "+2.93%"):GetPoint(1)) == metricY)
	assert(select(5, VisibleCardText(card, "10.3%"):GetPoint(1)) == rowY)
	card.scripts.OnEnter()
	SurvivorUIDB.rebornDamagePreview = false
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	assert(not GameTooltip:IsShown() and not VisibleCardText(card, "+2.93%"), "invalidation dismisses a visible forecast")
	SurvivorUIDB.rebornDamagePreview = true
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	card.scripts.OnEnter()
	AZS_CARDS = { kind = "none" }
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	assert(not GameTooltip:IsShown(), "a new wire hand invalidates the outgoing hover even before the hand animates")
	Hand("spell", 3, spellLabel, "Native damage text", { lines = "d65:0:65t2:0:2" })
	card.detail.stringHeight = 1000
	card.Fit()
	assert(card.art:IsShown() and card.detail:GetText() == "Native damage text" and not VisibleCardText(card, "65%"),
		"the native overflow fallback omits Classic-only text")
	card.detail.stringHeight = nil
	SurvivorUI_ToggleClassicCards()
	assert(card.detail:GetText() == "Native damage text")
	GameTooltip, SurvivorUI_RebornDamage = nil, nil
end

do
	local translate = SurvivorUI_T
	function SurvivorUI_Language() return "zh" end
	function SurvivorUI_T(text) return text == "Rare" and "稀有" or text end
	card.note:SetText("占用一个饰品栏位 · 1 2")
	card.rarityText:SetText("稀 有")
	Hand("jewel", 3, "Luck +8.4%", "", { mode = "new", rarity = 2 })
	SurvivorUI_ToggleClassicCards()
	assert(VisibleCardText(card, "稀有") and not card.rarityText:IsShown())
	assert(VisibleCardText(card, "1/2") and not card.note:IsShown())
	assert(card.note:GetText() == "占用一个饰品栏位 · 1 2" and card.rarityText:GetText() == "稀 有")
	card.saved = { "", card.note:GetText() }
	card.note:SetText("原生对比")
	card.Fit()
	assert(not card.note:IsShown() and VisibleCardText(card, "1/2"), "Shift keeps the offer's occupancy in Classic")
	SurvivorUI_ToggleClassicCards()
	assert(card.rarityText:IsShown() and card.note:IsShown() and card.note:GetText() == "原生对比")

	SurvivorUI_RebornDamage = { Preview = function()
		if SurvivorUIDB.rebornDamagePreview ~= false then return { unit = "demon", before = 227, after = 245 } end
	end }
	Hand("spell", 3, "Damage +18%\nCooldown −10%", "", { key = "demonic_knowledge", lines = "d18:227:245 c10:11:20" })
	SurvivorUI_ToggleClassicCards()
	assert(VisibleCardText(card, "Demon damage +18%") and not VisibleCardText(card, "227%")
		and VisibleCardText(card, "Skill damage gain") and VisibleCardText(card, "+5.5"),
		"Reborn 0.8.9: a demon damage card shows the damage its additive total adds, 345 / 327, not the total")
	assert(VisibleCardText(card, "11% → 20%"), "other totals remain visible")
	SurvivorUIDB.rebornDamagePreview = false
	SurvivorUI_RebornAnalysis.RefreshCardDisplay()
	assert(VisibleCardText(card, "Demon damage +18%") and VisibleCardText(card, "Skill damage gain"),
		"the gain comes from the native totals, not from the damage preview")
	SurvivorUI_ToggleClassicCards()
	SurvivorUIDB.rebornDamagePreview, SurvivorUI_RebornDamage, SurvivorUI_Language, SurvivorUI_TF = nil, nil, nil, nil
	SurvivorUI_T = translate
end

do
	local plates = Read("SurvivorPlates/SurvivorPlates.lua")
	local gate = assert(Load(Section(plates, "SurvivorPlates_Standby =", "local FLAT =") .. "return 'addon'"))
	local options = Read("SurvivorUI/Options.lua")
	local controls = assert(Load("local needsReload = false\n"
		.. Section(options, "local function PlatesPresentationOn()", "-- The parts the game")
		.. Section(options, "local function GameShown(", "-- The Default's tick")
		.. "return PlatesPresentationOn, TogglePlatesPresentation, GameShown, GameToggle, function() return needsReload end"))
	SurvivorPlatesDB = { hidden = true, show = { elite = true, normal = false }, keysAllowed = true }
	local settings, changes = SurvivorPlatesDB, 0
	AZS_RequestAbilities = function() end
	function GetCVar(key) assert(key == "nameplateShowEnemies"); return "0" end
	function ShowNameplates() changes = changes + 1 end
	function HideNameplates() changes = changes + 1 end
	assert(gate() == "addon" and changes == 0)
	local on, switch, nativeShown, nativeClick, reload = controls()
	local game = { paired = true }
	assert(on() and not nativeShown(game, on), "hidden addon plates still belong to the addon presentation")
	nativeClick(game, on, switch)
	assert(nativeShown(game, on) and reload() and SurvivorPlatesDB == settings and settings.hidden)
	local frameCount = #frames
	SlashCmdList = {}
	dofile("SurvivorPlates/SurvivorPlates.lua")
	assert(#frames == frameCount and changes == 0 and not SlashCmdList.SURVIVORPLATES and not SurvivorPlates_PlateShows,
		"native reload installs no plate engine, visibility writes or world marker claims")
	on, switch, nativeShown, nativeClick, reload = controls()
	assert(not on() and nativeShown(game, on) and not reload())
	SurvivorPlates_Toggle()
	assert(changes == 1, "existing binding can explicitly switch native visibility")
	switch()
	assert(on() and reload() and settings.hidden and settings.keysAllowed and settings.show.elite and not settings.show.normal)
	assert(gate() == "addon")
	print("PASS: Modules native plate selection survives reload and returns to preserved preferences")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	function AZS_GetWorldAnchors()
		return { entries = {
			{ anchorId = "a1", unitId = 4, kind = "elite", name = "Shared name" },
			{ anchorId = "a2", unitId = 5, kind = "guardian", name = "Shared name" },
			{ anchorId = "a3", unitId = 6, kind = "guardian", name = "Frost Guardian" },
			{ anchorId = "a4", unitId = 7, kind = "finalBoss", name = "Kel'Thuzad" },
			{ anchorId = "a5", unitId = 8, kind = "riftBoss", name = "Rift Lord" } } }
	end
	local frameCount = #frames
	local resolve, refresh, switches, aim, lairsRead = assert(Load(
		"local guardians, guardiansSeen, kindsVersion = {}, \"\", 0\n"
		.. "local function Field(entry, name, index) if entry[name] ~= nil then return entry[name] end return entry[index] end\n"
		.. Section(source, "local function RefreshGuardians()", "-- An enemy's kind by its name")
		.. Section(source, "local SWITCH =", "local HOVER_RISE")
		.. Section(source, "local overlays =", "-- Each anchor")
		.. "return EnemyKind, ReadAnchors, SWITCH, function(kind) targetKind = kind end, RefreshGuardians"))()
	assert(#frames == frameCount, "Reborn's 3.3.5a plates name no unit: no plate unit listener")
	local savedTime, savedAnchors, clock = GetTime, AZS_GetWorldAnchors, 100
	GetTime = function() return clock end
	refresh()
	local enabled = { normal = false, elite = true, guardian = true, boss = true }
	local function Kind(name, extra)
		local overlay = { baseKind = "normal" }
		for key, value in pairs(extra or {}) do overlay[key] = value end
		return resolve(overlay, name, false, 100)
	end
	assert(Kind("Frost Guardian") == "guardian" and enabled[switches[Kind("Frost Guardian")]])
	assert(Kind("Kel'Thuzad") == "final" and enabled[switches[Kind("Kel'Thuzad")]])
	assert(Kind("Rift Lord") == "rift" and switches.rift == "rift", "a rift boss's anchor (riftBoss, the game's 0.8.15): its own kind and switch")
	assert(Kind("Shared name") == "elite", "a name two kinds share, unclaimed: the lesser kind's plate, shown rather than out")
	assert(Kind("Shared name", { claim = "elite", claimName = "Shared name", claimAt = 99.8 }) == "elite",
		"a claimed plate takes its anchor's kind")
	assert(Kind("Shared name", { claim = "guardian", claimName = "Shared name", claimAt = 99 }) == "elite", "a stale claim lapses")
	local held = { baseKind = "normal", claim = "guardian", claimName = "Shared name", claimAt = 99.9, lastHigh = 100 }
	assert(resolve(held, "Shared name", false, 100) == "guardian")
	held.claimAt = 90
	assert(resolve(held, "Shared name", false, 100) == "guardian", "a missed claim keeps the plate's kind, so it stays shown")
	held.lastHigh = 4800
	assert(resolve(held, "Shared name", false, 100) == "elite", "another unit's max health drops the kept kind for its name's")
	held.lastHigh = 100
	assert(resolve(held, "Ghoul", false, 100) == "normal", "another name drops it")
	assert(Kind("Ghoul") == "normal" and not enabled[switches[Kind("Ghoul")]])
	assert(resolve({ baseKind = "elite" }, "Known fallback name", false, 100) == "elite")
	aim("guardian")
	local taken = { baseKind = "normal", claim = "elite", claimName = "Shared name", claimAt = 99.9, unit = "4" }
	assert(resolve(taken, "Shared name", true, 100) == "guardian" and not taken.claim,
		"the target's kind as the game names it outweighs a namesake's claim on its plate")
	local agreed = { baseKind = "normal", claim = "guardian", claimName = "Shared name", claimAt = 99.9 }
	local kind, sure = resolve(agreed, "Shared name", true, 100)
	assert(kind == "guardian" and sure, "a claim the target's kind agrees with stands")
	aim(nil)
	-- Icecrown's 疫生憎恶 (sessions 108 and 109): the guardian's plate 191377, the lair's hpm the same;
	-- its elite namesakes' 79107.
	AZS_LAIRS = { { index = 1, state = "awake", name = "Shared name", id = 1752, hp = 47800, hpm = 191377 },
		{ index = 2, state = "empty", name = "", id = 0 } }
	lairsRead()
	local wyrm = { baseKind = "normal", lastHigh = 191377, claim = "elite", claimName = "Shared name", claimAt = 99.9, unit = "4" }
	local kind, sure = resolve(wyrm, "Shared name", false, 100)
	assert(kind == "guardian" and sure and wyrm.unit == "1752",
		"a plate with the guardian's max health is the guardian's, whatever an elite's spot claimed, and wears its unit")
	local elite = { baseKind = "normal", lastHigh = 79107, claim = "guardian", claimName = "Shared name", claimAt = 99.9,
		keptKind = "guardian", keptName = "Shared name", keptHigh = 79107 }
	assert(resolve(elite, "Shared name", false, 100) == "elite" and not elite.claim,
		"a guardian's claim, or kept kind, on a plate of other health was an elite's")
	local share = { baseKind = "normal", lastHigh = 100, claim = "guardian", claimName = "Shared name", claimAt = 99.9 }
	assert(resolve(share, "Shared name", false, 100) == "guardian", "a plate of 100 tells nothing: the claim stands")
	AZS_LAIRS = nil
	lairsRead()
	clock = 200
	refresh()
	AZS_GetWorldAnchors = function() return { entries = {} } end
	clock = 220
	refresh()
	assert(Kind("Frost Guardian") == "guardian" and Kind("Shared name") == "elite",
		"anchors gone for a while (level-up cards, the treasury): each name keeps its kind")
	clock = 260
	refresh()
	assert(Kind("Frost Guardian") == "normal", "gone past 30 seconds: the name's kind goes")
	GetTime, AZS_GetWorldAnchors = savedTime, savedAnchors
	print("PASS: anchor kinds by name and claim, mixed names, rift bosses and normal suppression")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local refresh, health = assert(Load("local kindByName = {}\n"
		.. Section(source, "local liveKind = {}", "-- An enemy's kind by its name")
		.. "return RefreshLiveKinds, function() return bossHealth end"))()
	AZS_UNITS = { { kind = "final", id = 9001, name = "Deathwing", hp = 5290000, hpm = 14700000 },
		{ kind = "boss", id = 9002, name = "Twin", hp = 1, hpm = 2 }, { kind = "boss", id = 9003, name = "Twin", hp = 2, hpm = 2 } }
	AZS_UNITS_UPDATED = 1
	refresh()
	local list = health()
	assert(list["9001"][1] == 5290000 and list["9001"][2] == 14700000 and list.Deathwing == list["9001"],
		"a boss's health from the game's list, by its unit and its name")
	assert(list.Twin == false and list["9003"][1] == 2, "a name two bosses share gives no health; each unit's still does")
	AZS_UNITS, AZS_UNITS_UPDATED = nil, nil
	print("PASS: a boss plate's health comes from the game's list of units, as the boss bars'")
end

do
	local source = Read("SurvivorUI/Pace.lua")
	local savedT, savedTF = SurvivorUI_T, SurvivorUI_TF
	SurvivorUI_T = function(text) return text end
	SurvivorUI_TF = function(text, value) return (string.gsub(text, "{1}", tostring(value))) end
	assert(Load(Section(source, "local HEROIC_NUMERALS", "-- Hyper Mode (the game's 0.143)")))()
	assert(SurvivorUI_HeroicName(0) == "Normal" and SurvivorUI_HeroicName(5) == "Heroic V")
	assert(SurvivorUI_HeroicName(6) == "Mythic" and SurvivorUI_HeroicShort(6) == "@short:M", "tier 6 is Mythic (the game's 0.8.15)")
	assert(SurvivorUI_HeroicShort(5) == "V" and SurvivorUI_HeroicShort(0) == "@short:N")
	assert(SurvivorUI_DifficultyKind(0) == "normal" and SurvivorUI_DifficultyKind(5) == "heroic" and SurvivorUI_DifficultyKind(6) == "mythic")
	assert(SurvivorUI_DIFFICULTY_COLORS[SurvivorUI_DifficultyKind(6)], "each look has its color")
	SurvivorUI_T, SurvivorUI_TF = savedT, savedTF
	print("PASS: Mythic, the game's tier 6, has its own name, short tag and color")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local savedTime, savedWorld, savedProject = GetTime, WorldFrame, AZS_ProjectWorldAnchors
	GetTime = function() return 100 end
	WorldFrame = { GetEffectiveScale = function() return 1 end }
	local projected = 0
	-- A dragon: its feet at y 300, its overhead spot at 900, its plate at 500 between them.
	AZS_ProjectWorldAnchors = function(requests)
		projected = projected + table.getn(requests)
		local entries = {}
		for index = 1, table.getn(requests) do
			local feet = requests[index].attachment == "position"
			entries[index] = { state = "onScreen", x = 500, y = feet and 300 or 900 }
		end
		return { entries = entries }
	end
	local claim, set = assert(Load(Section(source, "local CLAIM_LASTS", "local HOVER_RISE")
		.. Section(source, "local overlays =", "-- A name's kind in a list")
		.. Section(source, "local function Round(value)", "-- The enemy Survivor UI's boss bar under")
		.. "return Claim, function(v, n, a) visible, shownCount, anchors = v, n, a end"))()
	local function Plate(x, y)
		return { GetCenter = function() return x, y end, GetEffectiveScale = function() return 1 end }
	end
	local horror = { plate = Plate(510, 500), lastName = "Black Horror", shown = true }
	local aside = { plate = Plate(560, 500), lastName = "Black Horror", shown = true }
	local ghoul = { plate = Plate(500, 500), lastName = "Ghoul", shown = true }
	local anchors = {
		{ id = "unit:7", kind = "guardian", name = "Black Horror", unit = "7" },
		{ id = "unit:9", kind = "elite", name = "Not on a plate", unit = "9" } }
	set({ aside, horror, ghoul }, 3, anchors)
	claim()
	assert(horror.claim == "guardian" and horror.unit == "7" and horror.claimName == "Black Horror",
		"a plate on the line from the feet to the overhead spot is claimed however far under that spot it sits")
	assert(not aside.claim and not ghoul.claim, "a plate off the line, or of another name, is not")
	assert(projected == 2, "only an anchor whose name a plate shows is projected, at its feet and overhead")
	assert(SurvivorPlates_PlateShows("7"), "World markers leave that enemy to its plate")
	set({ ghoul }, 1, anchors)
	projected = 0
	claim()
	assert(projected == 0, "no plate of an anchor's name: nothing projected")
	local crowd = {}
	for index = 1, 300 do crowd[index] = { id = "unit:" .. (1000 + index), kind = "elite", name = "Far elite", unit = tostring(1000 + index) } end
	table.insert(crowd, anchors[1])
	horror.claim = nil
	set({ horror }, 1, crowd)
	claim()
	assert(horror.claim == "guardian", "hundreds of anchors elsewhere on the map still let a plate be claimed")
	GetTime, WorldFrame, AZS_ProjectWorldAnchors = savedTime, savedWorld, savedProject
	print("PASS: a large model's plate is claimed along its feet-to-overhead line, so its mark sits on the plate")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local listeners, records, clock = {}, {}, 50
	local savedTime, savedAzs, savedFields, savedPhase = GetTime, AZS, AZS_Fields, AZS_GetPhase
	GetTime = function() return clock end
	AZS = { On = function(name, fn) listeners[name] = fn end }
	AZS_Fields = function(message)
		local fields = {}
		for key, value in string.gmatch(message, "(%w+)=([^;]*)") do fields[key] = value end
		return fields
	end
	AZS_GetPhase = function() return "choosing" end
	SurvivorUI_RebornRecording = function() return true end
	SurvivorUI_RebornRecord = function(kind, data) table.insert(records, { kind = kind, data = data }) end
	local follow
	local tick = assert(Load("local visible, shownCount, named, anchors = ...\n"
		.. "local made\nlocal CreateFrame = function() made = { SetScript = function(self, _, fn) self.run = fn end } return made end\n"
		.. Section(source, "-- Plates went out as level-up cards", "scanner:RegisterEvent(\"PLAYER_ENTERING_WORLD\")")
		.. "return made"))
	local shown = { { kind = "elite", shown = true }, { kind = "normal", shown = false } }
	follow = tick(shown, 2, { Wyrm = "elite" }, { {}, {} })
	listeners.AZSCARDS("kind=spell")
	listeners.AZSCARDS("kind=spell")
	assert(table.getn(records) == 1 and records[1].kind == "plate_snapshot" and records[1].data.moment == "cards",
		"a hand of cards coming up: one snapshot")
	local first = records[1].data
	assert(first.plates == 2 and first.drawn == 1 and first.kinds.elite == 1 and first.kinds.normal == 1
		and first.anchors == 2 and first.names == 1 and first.phase == "choosing")
	clock = 52
	follow.run()
	assert(table.getn(records) == 2 and records[2].data.moment == "cards+2s", "and again 2 seconds on")
	listeners.AZSVAULT("st=entry;left=5")
	listeners.AZSVAULT("st=entry;left=4")
	assert(table.getn(records) == 3 and records[3].data.moment == "vault:entry", "each treasury stage once")
	GetTime, AZS, AZS_Fields, AZS_GetPhase = savedTime, savedAzs, savedFields, savedPhase
	SurvivorUI_RebornRecording, SurvivorUI_RebornRecord = nil, nil
	print("PASS: plate snapshots as level-up cards and the goblin treasury come")
end

do
	local source = Read("SurvivorUI/SurvivorUI.lua")
	local drop = Section(source, "-- AzerothSurvivorsUI stands aside", "-- With SurvivorUI Classic chosen")
	local savedLoaded = IsAddOnLoaded
	local function Builder() end
	AZS_BuildBossChargeBar, AZS_BuildBossStyleBar = Builder, Builder
	IsAddOnLoaded = function(name) assert(name == "AzerothSurvivorsUI"); return 1 end
	assert(Load(drop))()
	assert(AZS_BuildBossChargeBar == Builder and AZS_BuildBossStyleBar == Builder, "the game's interface in place: its builders stay")
	IsAddOnLoaded = function() return nil end
	assert(Load(drop))()
	assert(AZS_BuildBossChargeBar == nil and AZS_BuildBossStyleBar == nil,
		"the game's interface standing aside for Survivor UI: its emptied builders go, and the game draws its own bars")
	IsAddOnLoaded = savedLoaded
	print("PASS: AzerothSurvivorsUI's bar builders go when it stands aside, so the game's tracker no longer errors")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local savedTime, savedWorld, savedProject = GetTime, WorldFrame, AZS_ProjectWorldAnchors
	GetTime = function() return 100 end
	WorldFrame = { GetEffectiveScale = function() return 1 end }
	-- Two frost wyrms of one name (2026-12-10), each a line from y 300 to 900: the elite's at
	-- x 520, the guardian's at x 500. The guardian's plate at 505 lies 15 from the elite's line,
	-- within reach of it, and the elite comes first in the game's list.
	local lineX = { ["unit:4"] = 520, ["unit:5"] = 500 }
	AZS_ProjectWorldAnchors = function(requests)
		local entries = {}
		for index = 1, table.getn(requests) do
			local request = requests[index]
			entries[index] = { state = "onScreen", x = lineX[request.anchorId], y = request.attachment == "position" and 300 or 900 }
		end
		return { entries = entries }
	end
	local claim, set = assert(Load(Section(source, "local CLAIM_LASTS", "local HOVER_RISE")
		.. Section(source, "local overlays =", "-- A name's kind in a list")
		.. Section(source, "local function Round(value)", "-- The enemy Survivor UI's boss bar under")
		.. "return Claim, function(v, n, a) visible, shownCount, anchors = v, n, a end"))()
	local function Plate(x, y)
		return { GetCenter = function() return x, y end, GetEffectiveScale = function() return 1 end }
	end
	local anchors = {
		{ id = "unit:4", kind = "elite", name = "Spire Frostwyrm", unit = "4" },
		{ id = "unit:5", kind = "guardian", name = "Spire Frostwyrm", unit = "5" } }
	local guardian = { plate = Plate(505, 500), lastName = "Spire Frostwyrm", shown = true }
	set({ guardian }, 1, anchors)
	claim()
	assert(guardian.claim == "guardian" and guardian.unit == "5",
		"a plate goes to the anchor whose line it lies nearest, not the first of its name in reach")
	local elite = { plate = Plate(521, 520), lastName = "Spire Frostwyrm", shown = true }
	guardian.claim = nil
	set({ elite, guardian }, 2, anchors)
	claim()
	assert(guardian.claim == "guardian" and guardian.unit == "5" and elite.claim == "elite" and elite.unit == "4",
		"each namesake takes its own plate")
	local records = {}
	SurvivorUI_RebornRecording = function() return true end
	SurvivorUI_RebornRecord = function(kind, data) table.insert(records, { kind = kind, data = data }) end
	SurvivorUI_RebornRunId = function() return "run:1" end
	AZS_UNITS = { { id = 4, kind = "elite", name = "Spire Frostwyrm", hp = 50, hpm = 200 },
		{ id = 5, kind = "guardian", name = "Spire Frostwyrm", hp = 900, hpm = 1000 }, { id = 6, kind = "boss", name = "Other" } }
	local savedExists, savedGuid, savedCVar = UnitExists, UnitGUID, GetCVar
	GetCVar = function(key) assert(key == "spreadnameplates"); return "1" end
	UnitExists = function() return true end
	UnitGUID = function() return "0xF130000505000005" end
	UnitName = UnitName or function() return "Spire Frostwyrm" end
	UnitHealth = function() return 900 end
	UnitHealthMax = function() return 1000 end
	AZS_UnitKind = function() return "guardian" end
	local function Bar(low, high, value)
		return { GetMinMaxValues = function() return low, high end, GetValue = function() return value end }
	end
	elite.stock, guardian.stock = { health = Bar(0, 100, 25) }, { health = Bar(0, 100, 90) }
	elite.plate.GetAlpha = function() return 0.6 end
	guardian.plate.GetAlpha = function() return 1 end
	claim()
	claim()
	local sample = records[1] and records[1].data
	assert(table.getn(records) == 1 and records[1].kind == "plate_namesakes" and sample.name == "Spire Frostwyrm",
		"namesakes projected together: one sample, then none for 3 seconds")
	assert(table.getn(sample.plates) == 2 and table.getn(sample.units) == 2 and table.getn(sample.list) == 2,
		"each plate, each unit and the game's health of that name")
	assert(sample.units[2].kind == "guardian" and sample.units[2].headX == 500 and sample.units[2].served,
		"a unit's projected spot and whether it took a plate")
	assert(sample.plates[2].value == 90 and sample.plates[2].claim == "guardian" and sample.list[2].hpm == 1000)
	assert(sample.target.unit == "5" and sample.target.kind == "guardian" and sample.target.hpm == 1000,
		"the target's unit (its guid's low 24 bits), kind and health")
	SurvivorUI_RebornRecording, SurvivorUI_RebornRecord, SurvivorUI_RebornRunId, AZS_UNITS = nil, nil, nil, nil
	assert(sample.spread == "1", "the client's plate layout: 1 spreads the plates apart")
	UnitExists, UnitGUID, AZS_UnitKind, GetCVar = savedExists, savedGuid, nil, savedCVar
	GetTime, WorldFrame, AZS_ProjectWorldAnchors = savedTime, savedWorld, savedProject
	print("PASS: namesakes' plates go each to the anchor nearest it, a guardian's not to an elite of its name")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local function Bar(low, high, value)
		return { GetMinMaxValues = function() return low, high end, GetValue = function() return value end }
	end
	local function Plate(kind, name, health, extra)
		local overlay = { kind = kind, plate = Frame(), stock = { health = health, name = { GetText = function() return name end } } }
		for key, value in pairs(extra or {}) do overlay[key] = value end
		return overlay
	end
	SurvivorPlatesDB = { targetPlate = false, show = { normal = false, elite = false, guardian = false, boss = false } }
	SurvivorUI_BossBarsWantElites = nil
	local elites, wanted, place = assert(Load("local function Settings() return SurvivorPlatesDB end\nlocal FRIEND_KINDS = {}\n"
		.. Section(source, "local overlays =", "-- Each anchor")
		.. Section(source, "function SurvivorPlates_Elites()", "local function ApplyShown()")
		.. "return SurvivorPlates_Elites, EnemiesWanted, function(list) for i, v in ipairs(list) do visible[i] = v end shownCount = table.getn(list) end"))()
	place({
		Plate("elite", "Scourge Abomination", Bar(0, 120000, 81234), { claimName = "Scourge Abomination", unit = "3001" }),
		Plate("normal", "Ghoul", Bar(0, 100, 50)),
		Plate("elite", "Frostwyrm Whelp", Bar(0, 100, 42), { claimName = "Another name", unit = "3002" }),
		Plate("guardian", "Frostbrood Guardian", Bar(0, 4800000, 3150000)),
	})
	local list = elites()
	assert(table.getn(list) == 2, "only the elites' plates are listed")
	assert(list[1].id == "3001" and list[1].hp == 81234 and list[1].hpm == 120000 and list[1].order < list[2].order,
		"an elite's plate with its real health keeps it, and its claimed unit's id")
	assert(list[2].id == nil and list[2].hp == nil and math.abs(list[2].share - 0.42) < 1e-9,
		"a plate of 100 gives only its share, and a claim for another name is not its id")
	assert(not wanted(), "no enemy kind shown and no boss bars wanting elites: no client plates")
	SurvivorUI_BossBarsWantElites = function() return true end
	assert(wanted(), "the boss bars' elites keep the client's plates")
	SurvivorPlatesDB.hidden = true
	assert(not wanted(), "plates turned off altogether stay off")
	SurvivorUI_BossBarsWantElites, SurvivorPlates_Elites, SurvivorPlatesDB = nil, nil, nil
	print("PASS: Survivor Plates lists the elites on its plates for the boss bars and keeps the plates they need")
end

do
	local source = Read("SurvivorPlates/SurvivorPlates.lua")
	local settings = assert(Load(Section(source, "local function ShowDefault", "local overlays =") .. "return Settings"))()
	local kinds = { normal = false, elite = true, guardian = true, boss = true, rift = true, pet = false, totem = false, party = false }
	local function DefaultShown(db)
		for kind, on in pairs(kinds) do
			if db.show[kind] ~= on then return false end
		end
		return true
	end
	SurvivorPlatesDB = nil
	local fresh = settings()
	assert(DefaultShown(fresh) and not fresh.hidden and fresh.defaults == 8, "a new install shows the elites', guardians', bosses' and rift bosses' plates only")
	SurvivorPlatesDB = { defaults = 4, show = { normal = false, elite = true, guardian = true, boss = true,
		pet = true, totem = true, party = true }, names = true, scale = 1.2 }
	local earlier = settings()
	assert(DefaultShown(earlier) and earlier.names and earlier.scale == 1.2, "earlier defaults start over once, the rest kept")
	SurvivorPlatesDB = { defaults = 5, show = { normal = false, elite = true, guardian = false, boss = false,
		pet = true, totem = false, party = false } }
	local reborn = settings().show
	assert(reborn.guardian and reborn.boss and reborn.elite and reborn.pet and not reborn.normal,
		"no plates by Reborn's first default: the guardians' and bosses' come on once, the other kinds as chosen")
	assert(reborn.rift, "the rift bosses' plates come on once")
	reborn.boss, reborn.rift = false, false
	assert(not settings().show.boss and not settings().show.rift, "a kind turned off afterwards stays off")
	SurvivorPlatesDB = { defaults = 6, show = { normal = false, elite = false, guardian = true, boss = false,
		pet = false, totem = false, party = false } }
	local six = settings()
	assert(six.defaults == 8 and six.show.rift and six.show.elite and not six.show.boss, "version 6: the rift bosses' and elites' plates on once, the rest as chosen")
	six.show.elite = false
	assert(not settings().show.elite, "elites turned off afterwards stay off")
	SurvivorPlatesDB = nil
	print("PASS: Survivor Plates shows the elites', guardians', bosses' and rift bosses' plates by default, once for earlier installs")
end

do
	local source = Read("SurvivorUI/Tracker.lua")
	local head, settings = Frame(), { tracker = true, trackerX = 24 }
	head:Hide()
	local game, drawn, nativeShown, clockUpdates = nil, 0, true, 0
	function AZS_IsHudShown(part) assert(part == "clock"); return nativeShown end
	function AZS_SetHudShown(part, shown)
		assert(part == "clock")
		nativeShown, clockUpdates = shown, clockUpdates + 1
	end
	assert(Load(Section(Read("SurvivorUI/SurvivorUI.lua"), "\tlocal MARKS = {", "\tif gameSetHud then")))()
	local apply, update = assert(Load([[
local head, Settings, Game, DrawLook = ...
]] .. Section(source, "-- Claim the Reborn clock", "local elapsed = 0") .. "return ApplyGameHud, UpdateTracker"))(
		head, function() return settings end, function() return game, "playing" end,
		function(data) if data.broken then error("fixture renderer unavailable") end; drawn = drawn + 1 end)
	apply()
	assert(nativeShown and not head:IsShown())
	game = { broken = true }
	assert(not pcall(update) and nativeShown and not head:IsShown())
	game = { target = 1320, hunt = "4,15" }
	assert(update() and drawn == 1 and head:IsShown() and not nativeShown)
	assert(update() and clockUpdates == 1 and drawn == 1)
	settings.tracker = false
	update()
	assert(nativeShown and not head:IsShown() and settings.trackerX == 24)
	settings.noGameClock = true
	apply()
	assert(not nativeShown, "persisted explicit hide keeps its meaning")
	settings.tracker, settings.noGameClock = true, nil
	update()
	game = nil
	update()
	assert(nativeShown and not head:IsShown())
	reborn = false
	apply()
	assert(not nativeShown, "original clock ownership remains driven by the setting")
	reborn = true
	print("PASS: tracker toggle, native clock restoration, display readiness and original-client isolation")
end

do
	local source = Read("SurvivorUI/Tracker.lua")
	local head = Frame()
	local dial = true
	function SurvivorUI_DrawDial() return 140 end
	function SurvivorUI_DialOn() return dial end
	function SurvivorUI_RebornObjectiveText(game) return game.target and "目标时间 22:00 · 小首领 4/15" end
	local draw = assert(Load([[
local head, Frame = ...
local WIDTH = 220
local function HeadText() local row = Frame(); row:SetHeight(12); return row end
local Num = tonumber
local function HideLines() end
]] .. Section(source, "local function Put(", "-- A boss's color") .. [[
local function Draw(game, phase) head.content = -DrawObjectives(game, phase, game.t, -20) end
]] .. Section(source, "local function DrawLook(", "-- Claim the Reborn clock") .. "return DrawLook"))(head, Frame)
	local game = { target = 1320, hunt = "4,15", t = 1200 }
	draw(game, "playing")
	assert(head.content == 154 and head.objectives:IsShown() and head.objectives:GetText():find("4/15", 1, true))
	draw({}, "playing")
	assert(head.content == 140 and not head.objectives:IsShown())
	draw(game, "victory")
	assert(not head.objectives:IsShown())
	dial = false
	head.coin, head.clock, head.shade = Frame(), Frame(), Frame()
	draw(game, "playing")
	assert(head.content == 34 and head.objectives:IsShown())
end

do
	-- The game's 0.8.16 immunities: no chaining, so their cooldown stops at
	-- their least time between casts less the capped length (spells.toml).
	assert(Load(Section(Read("SurvivorUI/FloorHourglass.lua"), "local FLOOR = 0.25", "local function On()")))()
	local At = SurvivorUI_TrueCooldown
	assert(select(2, At("ice_block", 6.0)) == 6 and select(2, At("shield_wall", 6)) == 6)
	assert(select(2, At("aspect_of_the_turtle", 6.0)) == 6 and select(2, At("icebound_fortitude", 6.0)) == 6)
	assert(select(2, At("cloak_of_shadows", 7.0)) == 7 and select(2, At("blur", 7.0)) == 7)
	assert(select(2, At("divine_shield", 7.0)) == 7)
	assert(select(2, At("divine_shield", 4.0)) == 7, "the old 4 is under the new floor: still at it")
	assert(select(2, At("ice_block", 6.1)) == nil and select(2, At("divine_shield", 7.1)) == nil)
	local seconds, floor = At("fireball", 0.2)
	assert(seconds == 0.25 and floor == 0.25)
	assert(select(2, At("soul_fire", 0.2)) == nil)
end
