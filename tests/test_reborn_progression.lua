-- Run the shipped observer, provider, history watcher and progression viewer.
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
local Load = loadstring or load
local function Noop() end
local function Read(path)
	local file = assert(io.open(path, "rb"))
	local source = file:read("*a")
	file:close()
	return source
end

local now = 100
function GetTime() return now end
time, date = os.time, os.date
function getglobal(key) return _G[key] end
function UnitName() return "Test hero" end
function UnitClass() return "Warlock", "WARLOCK" end
function UnitRace() return "Human" end
function GetZoneText() return "Test zone" end
function GetSpellInfo(id) return id == 686 and "Shadow Bolt" or tostring(id), nil, "test_icon" end
UIParent, UISpecialFrames = {}, {}
SurvivorUI_FONT = "Mock font"
SurvivorUIDB = { runHistory = {}, historyKeep = 10 }
local frameList = {}
local function Frame(kind, name, parent)
	local frame = { kind = kind, shown = true, scripts = {}, width = 1, height = 1 }
	function frame:SetScript(event, fn) self.scripts[event] = fn end
	function frame:Show() self.shown = true end
	function frame:Hide() self.shown = false end
	function frame:IsShown() return self.shown end
	function frame:SetPoint(...) self.point = { ... } end
	function frame:SetWidth(width) self.width = width end
	function frame:SetHeight(height) self.height = height end
	function frame:GetWidth() return self.width end
	function frame:GetHeight() return self.kind == "ScrollFrame" and 175 or self.height end
	function frame:SetText(text) self.text = text end
	function frame:GetText() return self.text end
	function frame:SetFont(_, size) self.size = size end
	function frame:GetStringWidth()
		local text = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		local ascii = #text:gsub("[\128-\255]", "")
		local glyphs = #text:gsub("[\128-\191]", "")
		return self.size * (ascii * 0.58 + glyphs - ascii)
	end
	function frame:GetStringHeight()
		local height = 0
		for line in (self.text or ""):gmatch("[^\n]+") do
			local text = self.text
			self.text = line
			height = height + math.ceil(self:GetStringWidth() / self.width) * (self.size + 2)
			self.text = text
		end
		return height
	end
	function frame:CreateFontString() return Frame("FontString", nil, self) end
	function frame:CreateTexture() return Frame("Texture", nil, self) end
	function frame:GetHighlightTexture() return Frame("Texture", nil, self) end
	function frame:SetScrollChild(child) self.child = child end
	function frame:SetVerticalScroll(value) self.position = value end
	function frame:GetVerticalScroll() return self.position or 0 end
	function frame:SetValue(value)
		self.value = value
		if self.scripts.OnValueChanged then self.scripts.OnValueChanged() end
	end
	function frame:GetValue() return self.value or 0 end
	function frame:EnableMouse(value) self.mouse = value end
	setmetatable(frame, { __index = function(_, key)
		if key:match("^Set") or key:match("^Register") or key:match("^Enable") or key == "ClearAllPoints" or key == "Raise" then
			return Noop
		end
	end })
	if name then _G[name] = frame end
	if kind ~= "FontString" and kind ~= "Texture" then table.insert(frameList, frame) end
	frame.parent = parent
	return frame
end
CreateFrame = Frame
local language = "en"
dofile("SurvivorUI/Locale_zh.lua")
function SurvivorUI_T(key) return language == "zh" and SurvivorUI_WORDS.zh[key] or key end
function SurvivorUI_TF(key, ...)
	local args = { ... }
	return (SurvivorUI_T(key):gsub("{(%d)}", function(index) return tostring(args[tonumber(index)] or "") end))
end

local listeners, sends, requests = {}, 0, 0
AZS = { On = function(event, fn)
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], fn)
end }
local function Emit(event, message)
	for _, fn in ipairs(listeners[event] or {}) do fn(message) end
end
function SendAddonMessage() sends = sends + 1 end
function hooksecurefunc(name, fn)
	if name ~= "SendAddonMessage" then return end
	local before = SendAddonMessage
	SendAddonMessage = function(...) before(...); fn(...) end
end
function AZS_RequestAbilities() requests = requests + 1 end
function AZS_GetRunTime() return AZS_RUN.t end
function AZS_GetPhase() return AZS_RUN.ph end
function AZS_GetRunSummary() return AZS_END end
dofile("SurvivorUI/Format.lua")
dofile("SurvivorUI/RebornCompat.lua")
dofile("SurvivorUI/RebornDiagnostics.lua")
dofile("SurvivorUI/RebornAnalysisModel.lua")
dofile("SurvivorUI/RebornProgression.lua")
local progress = SurvivorUI_RebornProgression
local rawHistory = Read("SurvivorUI/RunHistory.lua")
local startUI = assert(rawHistory:find('local talent = CreateFrame("Frame")', 1, true))
assert(Load(rawHistory:sub(1, startUI - 1), "@RunHistory watcher"))()
local watcher
for _, frame in ipairs(frameList) do
	if frame.scripts.OnUpdate then watcher = frame.scripts.OnUpdate end
end
assert(watcher)
local function Tick() arg1 = 0.7; watcher() end
function SurvivorUI_GearSnapshot() return {}, "observed" end
function SurvivorUI_ArmorSnapshot() return {}, nil, "unavailable" end
function SurvivorUI_RebornFinalLootSnapshot() return {}, "unavailable" end

local function Start(id, at, level, endless)
	AZS_ZONE = { run = id, zname = "Test zone" }
	AZS_ABILITIES, AZS_SPELLS, AZS_SPELLTIPS, AZS_CARDS = {}, {}, {}, {}
	AZS_ABILITIES_UPDATED, AZS_SPELLS_UPDATED, AZS_END = nil, nil, nil
	Emit("AZSZONE")
	AZS_RUN = { ph = "playing", t = at, lvl = level, endless = endless }
	Emit("AZSRUN")
end
local function Advance(level)
	now = now + 2
	AZS_RUN.t, AZS_RUN.lvl = AZS_RUN.t + 2, level
	Emit("AZSRUN")
end
local function Offer(kind, card, rerolls)
	AZS_CARDS = { kind = kind or "none", lvl = AZS_RUN.lvl, rr = rerolls, cards = card and { card } or {} }
	Emit("AZSCARDS")
end
local function Pick(command) SendAddonMessage("AZSCMD", command or "pick 1", "PARTY") end
local function Tip(key, value)
	AZS_SPELLTIPS[key] = value
	Emit("AZSSPELLTIP", "key="..key..";text="..value)
end
local function Learned(rows, active)
	if active then
		AZS_SPELLS, AZS_SPELLS_UPDATED = rows, now
		Emit("AZSSPELLS")
	else
		AZS_ABILITIES, AZS_ABILITIES_UPDATED = rows, now
		Emit("AZSABILITIES")
	end
end
local function Gear(...)
	AZS_GEAR = { ... }
	Emit("AZSGEAR")
end
local function Skill(key, spell, level, rarity, affixes, new)
	return { key = key, spell = spell, rank = level, rarity = rarity, lines = affixes, new = new or 0 }
end
local function Bond(rank, description)
	return { key = "demonic_knowledge", spell = 35691, rank = rank, passive = true,
		name = "恶魔知识", icon = "bond_icon", text = description }
end
local function NativeSpell(rank)
	return { key = "shadow_bolt", spell = 686, rank = rank, cd = 0, cdmax = 1.1 }
end
local fixture = dofile("tests/fixtures/session033_progression.lua")
Start("azs:r00000001", 0, 1)
Offer()
local starter = NativeSpell(1)
starter.cdmax = 1.2
AZS_RUN.t = fixture.startup[1]
Emit("AZSRUN")
Learned({ starter }, true)
assert(progress.Skill("shadow_bolt").complete and progress.Skill("shadow_bolt").count == 0)
local startingRows = {
	starter,
	{ key = "the_human_spirit", spell = 0, rank = 1, kind = "racial", passive = true },
	{ key = "war_stomp", spell = 20549, rank = 1, kind = "racial", cdmax = 15 },
}
AZS_RUN.t = fixture.startup[2]
Learned(startingRows, false)
AZS_RUN.t = fixture.startup[3]
Emit("AZSRUN")
Learned(startingRows, false)
assert(progress.Skill("the_human_spirit").complete and progress.Skill("war_stomp").complete)
Gear()
assert(not SurvivorUI_RebornRecording() and progress.Live().complete)
local bondText
for rank, row in ipairs(fixture.bond) do
	Advance(rank + 1)
	SurvivorUIDB.rebornClassicCards = rank % 2 == 0
	Offer("spell", Skill("demonic_knowledge", 35691, rank, row[2], row[1], rank == 1 and 1))
	Pick()
	Pick()
	bondText = string.format("伤害提高%d%%。攻击间隔缩短%d%%（上限20%%），额外命中%d名敌人。", row[3], row[4], row[5])
	Tip("demonic_knowledge", bondText)
	assert(#progress.Live().choices == rank - 1)
	Offer()
	Learned({ Bond(rank, bondText) }, false)
	Emit("AZSABILITIES")
	assert(#progress.Live().choices == rank)
end
local bond = progress.Skill("demonic_knowledge")
assert(bond.rank == 10 and bond.count == 10 and bond.acquisitions == 1 and bond.complete)
assert(bond.totals.d == 255 and bond.totals.c == 20 and bond.totals.t == 4 and not next(bond.unknown))
assert(bond.rarities[0] == 3 and bond.rarities[1] == 1 and bond.rarities[2] == 3
	and bond.rarities[3] == 3 and not bond.rarities[4])
assert(progress.Live().choices[1].rarity == 3 and progress.Live().choices[1].type == "acquire")
assert(progress.Live().choices[1].affixes[1].applied == 34)
local cap = progress.Live().choices[10].affixes[1]
assert(cap.amount == 17 and cap.before == 13 and cap.after == 28 and cap.applied == 20)
assert(progress.Live().choices[10].level == 11 and math.abs(progress.Live().choices[10].time - 25.546) < 0.001)
local currentLines = SurvivorUI_RebornAbilityTooltipLines({ key = "demonic_knowledge", rank = 10,
	passive = true, snapshotRank = 9, text = "Older interval 13%" })
assert(currentLines[2].text == bondText and currentLines[1].kind == "current_label")
assert(requests == 0)

-- A lost selection, unselected offers and actions like banish never count.
Offer("spell", Skill("shadow_bolt", 686, 2, 1, "d25:0:25"))
Pick()
Offer()
now = now + 16
Offer("spell", Skill("shadow_bolt", 686, 2, 4, "d65:0:65a40:0:40"))
Pick("banish 1")
Offer("spell", Skill("shadow_bolt", 686, 2, 4, "d65:0:65a40:0:40"))
Pick("reroll")
Offer("spell", Skill("shadow_bolt", 686, 2, 4, "d65:0:65a40:0:40"))
Pick("skip")
assert(#progress.Live().choices == 10)
Offer("spell", Skill("shadow_bolt", 686, 2, 4, "d65:0:65a40:0:40"))
Pick()
Offer("spell", Skill("shadow_bolt", 686, 3, 0, "c7:0:7u12:0:12"))
Learned({ NativeSpell(2) }, true)
Pick()
Learned({ NativeSpell(3) }, true)
Tip("shadow_bolt", "Deals 140 damage to the nearest enemy.")
assert(progress.Skill("shadow_bolt").count == 2 and progress.Skill("shadow_bolt").acquisitions == 0)
assert(progress.Skill("shadow_bolt").unknown.c and progress.Skill("shadow_bolt").totals.c == nil)
assert(progress.Skill("shadow_bolt").unknown.u and progress.Skill("shadow_bolt").totals.u == nil)
assert(progress.Skill("shadow_bolt").offered.c == 7 and progress.Skill("shadow_bolt").offered.u == 12)
assert(#progress.Live().choices[11].affixes == 2)

local function Jewel(def, mode, effect, detail, rarity)
	return { slot = def.slot, icon = def.icon, name = def.name, mode = mode,
		effect = effect, detail = detail, rarity = rarity }
end
local function Row(def, values)
	local row = Jewel(def, nil, nil, nil, values[3])
	row.bonus, row.amount, row.text = def.bonus, values[1], values[2]
	return row
end
local ring, amulet = fixture.ring, fixture.amulet
local oldRing = Row(ring, fixture.ringFirst)
local other = { name = "屠龙大师之戒", slot = "ring", bonus = "dragonslayer", icon = "INV_Jewelry_Ring_41" }
local otherRow = Row(other, { 8, "暴击几率+8.4%", 1 })
Offer("jewel", Jewel(ring, "new", oldRing.text, "", 1))
Pick()
Gear(oldRing)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 0 and progress.Live().jewelry["gear:ring:accuria"].complete)
Offer("jewel", Jewel(other, "new", otherRow.text, "", 1))
Pick()
Offer()
Gear(oldRing, otherRow)
local newRing = Row(ring, { 64, "伤害+64%", 2 })
Offer("jewel", Jewel(ring, "grow", "伤害+28.3%", "伤害=35.7%=64%=+", 2))
Pick()
Gear(oldRing, otherRow)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 0)
Gear(otherRow, newRing)
Gear(newRing, otherRow)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 1 and progress.Live().jewelry["gear:ring:dragonslayer"].count == 0)
local amuletRow = Row(amulet, fixture.amuletFirst)
Offer("jewel", Jewel(amulet, "amulet", "幸运+30%, 金币+25%", "幸运=48.1%=78.1%=+", 0))
Pick()
Gear(amuletRow, newRing, otherRow)
Offer("jewel", Jewel(amulet, "empower", "幸运+48%, 金币+40%", "等级=1=2=+^金币=25%=40%=+^幸运=97.1%=115.1%=+", 0))
Pick()
Gear(newRing, otherRow, Row(amulet, fixture.amuletEmpower))
local amuletChoice = progress.Live().choices[#progress.Live().choices]
assert(amuletChoice.appliedEffect == "幸运+48% · 金币+40%" and #amuletChoice.affixes == 3)
assert(progress.Live().jewelry["gear:amulet:south_seas_kelp"].count == 1)

-- Finish Campaign, continue the same run, and settle both observations via
-- the real Run History watcher after the World has changed.
AZS_END = { result = "victory", t = AZS_RUN.t }
Emit("AZSEND")
local ending = SurvivorUI_RebornEndObservation()
AZS_RUN.endless = 1
Emit("AZSRUN")
Advance(15)
local better = Row(ring, fixture.ringLater)
Offer("jewel", Jewel(ring, "grow", "伤害+232.2%", "伤害=64%=296.2%=+", 4))
Pick()
Gear(better, otherRow)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 2)
assert(ending.progression.jewelry["gear:ring:accuria"].count == 1)
AZS_END = { result = "defeat", t = AZS_RUN.t, endl = 1 }
Emit("AZSEND")
AZS_ZONE, AZS_RUN = { hub = 1 }, {}
Emit("AZSZONE")
Tick()
local saved = SurvivorUIDB.runHistory[1]
assert(saved and saved.progression.jewelry["gear:ring:accuria"].count == 1)
assert(saved.endless.progression.jewelry["gear:ring:accuria"].count == 2)
assert(saved.progression.skills.demonic_knowledge.totals.c == 20 and not progress.Live())

-- Late attachment, replacement and a same-identity duplicate.
Start("azs:r00000002", 57, 7)
Learned({ NativeSpell(4) }, true)
Gear(oldRing)
assert(not progress.Live().complete and progress.Skill("shadow_bolt").count == 0)
assert(not progress.Live().jewelry["gear:ring:accuria"].complete)
Offer("jewel", Jewel(ring, "grow", "伤害+28.3%", "伤害=35.7%=64%=+", 2))
Pick()
Gear(newRing)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 1 and not progress.Live().jewelry["gear:ring:accuria"].complete)
Offer("jewel", Jewel(other, "new", otherRow.text, "", 1))
Pick()
Gear(otherRow)
assert(not progress.Live().jewelry["gear:ring:accuria"])
assert(progress.Live().jewelry["gear:ring:dragonslayer"].count == 0 and progress.Live().jewelry["gear:ring:dragonslayer"].complete)
Gear(otherRow, otherRow)
assert(not progress.Live().jewelry["gear:ring:dragonslayer"])

-- Distinct hands may arrive before the first fresh gear observation.
Gear(oldRing, otherRow)
Offer("jewel", Jewel(ring, "grow", "伤害+28.3%", "伤害=35.7%=64%=+", 2))
Pick()
Offer("jewel", Jewel(ring, "grow", "伤害+35.2%", "伤害=64%=99.2%=+", 3))
Pick()
Gear(newRing, otherRow)
Gear(Row(ring, { 99, "伤害+99.2%", 3 }), otherRow)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 2)
Offer("jewel", Jewel(ring, "grow", "伤害+2%", "伤害=99.2%=101.2%=+", 0))
Pick()
Gear(Row(ring, { 110, "伤害+110%", 3 }), otherRow)
assert(progress.Live().jewelry["gear:ring:accuria"].count == 2, "unrelated native change cannot confirm the offered delta")

-- Run the actual shared renderer, including old records, localization and
-- sizing at an increased font step with host-provided text metrics.
local function GoldButton(parent, width, _, _, label)
	local button = CreateFrame("Button", nil, parent)
	button:SetWidth(width)
	button.text = button:CreateFontString()
	button.text:SetText(label)
	return button
end
SurvivorUI_GoldButton = GoldButton
function SurvivorUI_RunRarityColor() return 0.8, 0.8, 0.8 end
function SurvivorUI_PieceTextStep() return 3 end
dofile("SurvivorUI/RebornProgressionView.lua")
-- Earlier snapshots can recover the preview from their saved choices.
saved.progression.skills.shadow_bolt.offered = nil
local inherited = saved.progression.skills.the_human_spirit
assert(inherited and inherited.kind == "racial")
table.insert(saved.progression.choices, { kind = "spell", key = "the_human_spirit", type = "enhance", order = 999 })
progress.ShowHistory(saved, saved)
local window = SurvivorUIProgression
assert(window and UISpecialFrames[1] == "SurvivorUIProgression")
assert(window.heading:GetText() == "Skill upgrades" and window.status:GetText():find("Campaign", 1, true))
assert(window.content.rows[1].title:GetText():find("35691", 1, true) == nil)
local bondHeader, shadowHeader
for _, row in ipairs(window.content.rows) do
	if row.key == "demonic_knowledge" then bondHeader = row end
	if row.key == "shadow_bolt" then shadowHeader = row end
	assert(row.key ~= "the_human_spirit" and row.key ~= "war_stomp")
end
assert(bondHeader and bondHeader.detail:GetText():find("-20% attack interval", 1, true))
assert(not bondHeader.detail:GetText():find("28%", 1, true))
assert(shadowHeader.detail:GetText():find("-7% cooldown (last offer)", 1, true))
assert(shadowHeader.detail:GetText():find("+12% duration (last offer)", 1, true))
if bondHeader.closed then bondHeader.scripts.OnClick() end
local foundCap
for _, row in ipairs(window.content.rows) do
	if row:IsShown() and row.cells and row.cells[4]:IsShown()
		and row.cells[4]:GetText() == "-17% attack interval" then foundCap = true end
end
assert(foundCap and window.range > 0)
window.sort.scripts.OnClick()
assert(window.sort.text:GetText() == "Group by skill")
assert(window.content.rows[2].cells[3]:GetText() == "Shadow Bolt")
assert(window.content.rows[2].cells[5]:GetText():find("+12% duration", 1, true))
arg1 = -1
window.scroll.scripts.OnMouseWheel()
assert(window.scroll:GetVerticalScroll() > 0)
language = "zh"
progress.ShowHistory(saved.endless, saved)
assert(window.heading:GetText() == "技能强化记录" and window.status:GetText():find("无尽", 1, true))
local old = { zone = "Old run", time = 99 }
progress.ShowHistory(old, old)
assert(window.status:GetText():find("无技能强化记录", 1, true))
assert(not window.content.rows[1]:IsShown())
local lines = SurvivorUI_RebornAbilityTooltipLines({ key = "shadow_bolt", rank = 4, text = "Current text" })
assert(lines[#lines].text:find("记录不完整", 1, true))
progress.Toggle()
assert(not window:IsShown() and not progress.Enabled() and progress.Live())

-- A level-1 reload without the beginning sample stays partial, as does an
-- unobserved acquisition once this run has offered its first skill hand.
Start("azs:r00000003", fixture.startup[3], 1)
Learned({ starter }, true)
assert(not progress.Live().complete and not progress.Skill("shadow_bolt").complete)
Start("azs:r00000004", 0, 1)
Learned({ starter }, true)
Offer("spell", Skill("searing_pain", 5676, 1, 0, "", 1))
Offer()
Learned({ starter, { key = "searing_pain", spell = 5676, rank = 1 } }, true)
assert(not progress.Live().complete and not progress.Skill("searing_pain").complete)

language = "en"
Start("azs:r00000005", 80, 16)
local searing = fixture.searingPain
Learned({ { key = "searing_pain", spell = 5676, rank = searing[3] - 1 } }, true)
Offer("spell", Skill("searing_pain", 5676, searing[3], searing[2], searing[1]))
Pick()
local current = "Deals 245 damage."
Tip("searing_pain", current)
Learned({ { key = "searing_pain", spell = 5676, rank = searing[3], cdmax = 1.4 } }, true)
local pain = progress.Skill("searing_pain")
assert(pain.totals.c == nil and pain.offered.c == 67)
local tip = {}
for _, line in ipairs(SurvivorUI_RebornAbilityTooltipLines({
	key = "searing_pain", rank = searing[3], cdmax = 1.4, text = "Base description."
})) do table.insert(tip, line.text) end
tip = table.concat(tip, "\n")
assert(tip:find("-67% cooldown (last offer)", 1, true))
assert(tip:find(current, 1, true) and tip:find("Current cooldown: 1.4 s", 1, true))

dofile("SurvivorUI/RebornSpellReference.lua")
dofile("SurvivorUI/RebornDamage.lua")
local damage = SurvivorUI_RebornDamage
local function Preview(hand, card)
	local p = damage.Preview(hand, card)
	if not p then return end
	if p.gain then return p.unit.." "..string.format("%.1f", p.gain) end
	return p.unit.." "..p.before.." → "..p.after
end
Start("azs:r00000006", 200, 16)
local function Stats(dmg, crit, critd)
	AZS_RUNSTATS = { dmg = dmg, buff = 0, crit = crit, critd = critd }
	Emit("AZSSTATS")
end
AZS_BUFFS, AZS_PLAYER_BUFFS = {}, {}
Emit("AZSBUFFS")
Gear(Row(ring, { 36, "伤害+35.7%", 2 }))
Learned({ { key = "searing_pain", spell = 5676, rank = 5, cdmax = 1.2 } }, true)
Stats(84)
local actualTip = "向26码范围内的随机敌人发射2枚飞弹，每枚造成608点火焰伤害。每1.2秒施放一次。"
Tip("searing_pain", actualTip)
local spellHand = { kind = "spell", lvl = 16 }
local card = Skill("searing_pain", 5676, 6, 4, "c23:10:31 d34:86:120")
assert(Preview(spellHand, card) == "projectile 608 → 719", "effective damage does not require an unrelated buff feed")
Emit("AZSPLAYERBUFFS")
Tip("searing_pain", actualTip)
assert(Preview(spellHand, card) == "projectile 608 → 719", "a fresh effective tooltip does not require a subsequent sheet")
Stats(84)
Tip("searing_pain", actualTip)
assert(Preview(spellHand, card) == "projectile 608 → 719")
Tip("searing_pain", "Launch two missiles. Each deals 608 Fire damage.")
assert(Preview(spellHand, card) == "projectile 608 → 719")
assert(Preview(spellHand, Skill("searing_pain", 5676, 6, 4, "c23:10:31")) == nil)
assert(Preview(spellHand, Skill("searing_pain", 5676, 6, 4, "c23:10:31 d34:86:149")) == nil,
	"Reborn 0.8.9 adds a skill's card lines, so a compounded total no longer matches the card")
assert(Preview(spellHand, Skill("searing_pain", 5676, 6, 4, "d34:86:120", 1)) == nil)
assert(Preview(spellHand, Skill("searing_pain", 5676, 7, 4, "d34:86:120")) == nil)
assert(Preview(spellHand, Skill("searing_pain", 5676, 6, 4, "d34:86:120 u30:0:30")) == nil)
assert(Preview(spellHand, Skill("searing_pain", 5676, 6, 4, "d34:86:120 d25:86:133")) == nil)
assert(Preview(spellHand, Skill("demonic_knowledge", 35691, 8, 0, "d18:227:286"))
	== "demon 227 → 286")
assert(Preview(spellHand, Skill("demonic_knowledge", 35691, 8, 0, "d65:569:1004 t2:6:8"))
	== "demon 569 → 1004", "Session 037 seq 1650 carries authoritative cumulative totals")
assert(Preview(spellHand, Skill("demonic_knowledge", 35691, 8, 0, "d25:88310000:110390000"))
	== "demon 88310000 → 110390000", "large native totals do not depend on absolute residual")
local queuedHand = { kind = "spell", lvl = 15 }
assert(Preview(queuedHand, Skill("demonic_knowledge", 35691, 8, 0, "d34:12762:17135")) == "demon 12762 → 17135",
	"Session 037 seq 2769: queued hands carry level-independent cumulative totals")
assert(Preview(queuedHand, card) == nil, "effective tips still require the hand's level")
assert(Preview(spellHand, Skill("demonic_knowledge", 35691, 1, 3, "d46:0:46", 1)) == "demon 0 → 46",
	"Session 036 seq 118-127: the acquisition total matches the learned description")
assert(Preview(spellHand, Skill("demonic_knowledge", 35691, 1, 0, "", 1)) == nil)
local drainNew = Skill("drain_life", 689, 1, 3, "d34:0:34", 1)
Offer("spell", drainNew)
Emit("AZSCARDTIP", "i=1;text=在3秒内造成276点暗影伤害。")
local offeredDrain = assert(damage.Preview(AZS_CARDS, drainNew))
assert(offeredDrain.unit == "channel" and offeredDrain.after == 276 and offeredDrain.before == nil,
	"Session 037 seq 130 already includes the first acquisition affix")
Offer("spell", drainNew)
assert(not damage.Preview(AZS_CARDS, drainNew), "a new offer must receive its own native tooltip")
local jewelCard = Jewel(ring, "grow", "伤害+28.3%", "伤害=35.7%=64%=+", 2)
assert(Preview({ kind = "jewel" }, jewelCard) == "direct 15.4")
assert(Preview({ kind = "jewel" },
	Jewel(ring, "grow", "伤害+28.3%, 暴击几率+5%", "伤害=35.7%=64%=+", 2)) == nil)
assert(Preview({ kind = "jewel" },
	Jewel(ring, "grow", "伤害+28.3%", "伤害=64%=92.3%=+", 2)) == nil)
assert(Preview({ kind = "jewel" }, Jewel(amulet, "empower", "伤害+5%", "伤害=42%=47%=+", 0)) == nil)
assert(Preview({ kind = "jewel" }, Jewel(ring, "grow", "", "暴击=25%=50%=+", 2)) == nil)
AZS_BUFFS = { { spell = 47241, stacks = 1 } }
local refreshed = 0
SurvivorUI_RebornAnalysis = { RefreshCardDisplay = function() refreshed = refreshed + 1 end }
function SurvivorUI_ClassicCardsOn() return true end
AZSCardsFrame = { IsShown = function() return true end }
Emit("AZSBUFFS")
Emit("AZSBUFFS")
assert(refreshed == 0, "a buff edge changes no forecast input")
assert(Preview(spellHand, card) == "projectile 608 → 719" and Preview({ kind = "jewel" }, jewelCard) == "direct 15.4",
	"Session 038: 292 buff edges left the sheet unchanged, so an edge keeps the sheet and the latest tip")
AZS_PLAYER_BUFFS = { { key = "temporary_damage", stacks = 1 } }
Emit("AZSPLAYERBUFFS")
assert(Preview(spellHand, card) == "projectile 608 → 719")
AZS_BUFFS, AZS_PLAYER_BUFFS = {}, {}
Emit("AZSBUFFS")
Emit("AZSPLAYERBUFFS")
AZS_SPELLTIPS.searing_pain = "向26码范围内的随机敌人发射2枚飞弹，每枚造成640点火焰伤害。每1.2秒施放一次。"
assert(Preview(spellHand, card) == nil, "a description the native has since replaced is stale until observed")
language = "zh"
local beforeTip = refreshed
Tip("searing_pain", actualTip)
assert(refreshed == beforeTip + 1, "a newly observed description refreshes the displayed cards")
assert(Preview(spellHand, card) == "projectile 608 → 719")
Advance(17)
assert(Preview(spellHand, card) == nil and Preview({ kind = "jewel" }, jewelCard),
	"a hand of an earlier level cannot use the current tip; the aggregate percentage sheet stays")
Stats(84)
assert(Preview({ kind = "jewel" }, jewelCard) and not SurvivorUI_RebornRecording())

language = "en"
local nextSpell = Skill("searing_pain", 5676, 7, 4, "d34:120:154")
Offer("spell", card)
Pick()
Tip("searing_pain", actualTip) -- Native effective text can precede the new rank.
Stats(84)
Learned({ { key = "searing_pain", spell = 5676, rank = 6 } }, true)
Offer("spell", nextSpell)
assert(Preview(AZS_CARDS, nextSpell) == nil)
Stats(84)
assert(Preview(AZS_CARDS, nextSpell) == nil)
Tip("searing_pain", actualTip)
assert(Preview(AZS_CARDS, nextSpell) == "projectile 608 → 702")

local jewelHand = { kind = "jewel" }
local first = Jewel(ring, "grow", "伤害+50%", "伤害=50%=100%=+", 2)
local nextCard = Jewel(ring, "grow", "伤害+50%", "伤害=100%=150%=+", 2)
local function WornDamage(amount)
	Gear(Row(ring, { amount, "伤害+"..amount.."%", 2 }))
end
WornDamage(50)
Stats(100)
Offer("jewel", first)
assert(Preview(jewelHand, first) == "direct 25.0")
Pick()
Offer("jewel", nextCard)
Stats(150) -- The newer sheet arrived first.
assert(Preview(jewelHand, nextCard) == nil)
WornDamage(100)
assert(Preview(jewelHand, nextCard) == nil)
Stats(100) -- A late old sheet cannot certify this known +50-point pick.
assert(Preview(jewelHand, nextCard) == nil)
Stats(150)
assert(Preview(jewelHand, nextCard) == "direct 20.0")
Stats(100)
assert(Preview(jewelHand, nextCard) == nil, "a late old sheet cannot replace the confirmed denominator")
Stats(150)
assert(Preview(jewelHand, nextCard) == "direct 20.0")
Pick()
WornDamage(100) -- A duplicate reply still describes the state before the pick.
assert(Preview(jewelHand, nextCard) == nil)
WornDamage(150)
local third = Jewel(ring, "grow", "伤害+50%", "伤害=150%=200%=+", 2)
Offer("jewel", third)
assert(Preview(jewelHand, third) == nil)
Stats(200)
assert(Preview(jewelHand, third) == "direct 16.7")

-- Session 035 uses item bonus points in offers and capped sheet values.
-- A stale crit-only sheet is rejected even when global damage is identical.
local critRing = { slot = "ring", bonus = "dragonslayer", name = "Dragon Ring", icon = "INV_Jewelry_Ring_41" }
local critDamageTrinket = { slot = "trinket", bonus = "blackhand", name = "Blackhand", icon = "INV_Misc_ArmorKit_09" }
local function WornCrit(chance, bonus)
	Gear(Row(critRing, { chance, "暴击几率+"..chance.."%", 2 }),
		Row(critDamageTrinket, { bonus, "暴击伤害+"..bonus.."%", 3 }))
end
local chanceCard = Jewel(critRing, "grow", "暴击几率+10%", "暴击几率=20%=30%=+", 2)
local bonusCard = Jewel(critDamageTrinket, "grow", "暴击伤害+30%", "暴击伤害=100%=130%=+", 3)
WornCrit(20, 100)
Stats(200, 30, 100)
assert(Preview(jewelHand, chanceCard) == nil, "unobserved critical chance cap")
assert(Preview(jewelHand, bonusCard) == "expected 6.9")
AZS_CAPS = { crit = 100 }
Emit("AZSCAPS")
assert(Preview(jewelHand, chanceCard) == "expected 7.7")
AZS_CAPS = { crit = 90 }
Emit("AZSCAPS")
assert(Preview(jewelHand, chanceCard) == nil and Preview(jewelHand, bonusCard) == nil)
Stats(200, 30, 100)
assert(Preview(jewelHand, chanceCard) == "expected 7.7")
AZS_CAPS = { crit = 100 }
Emit("AZSCAPS")
Stats(200, 30, 100)
Offer("jewel", chanceCard)
Pick()
Stats(200, 40, 100)
WornCrit(30, 100)
Offer("jewel", bonusCard)
Stats(200, 30, 100)
assert(Preview(jewelHand, bonusCard) == nil)
Stats(200, 40, 100)
assert(Preview(jewelHand, bonusCard) == "expected 8.6")
Pick()
WornCrit(30, 130)
Offer("jewel", Jewel(critDamageTrinket, "grow", "暴击伤害+30%", "暴击伤害=130%=160%=+", 3))
Stats(200, 40, 100)
assert(Preview(AZS_CARDS, AZS_CARDS.cards[1]) == nil)
Stats(200, 40, 130)
assert(Preview(AZS_CARDS, AZS_CARDS.cards[1]) == "expected 7.9")
local lateChance = Jewel(critRing, "grow", "暴击几率+10%", "暴击几率=30%=40%=+", 2)
WornCrit(31, 130)
Stats(200, 98, 130)
lateChance.detail = "暴击几率=31%=41%=+"
assert(Preview(jewelHand, lateChance) == "expected 1.1")
local overflowing = damage.Preview(jewelHand, lateChance)
assert(overflowing.cap.state == "overflow" and overflowing.cap.scope == "character" and overflowing.cap.value == 100
	and overflowing.statAfter == 100 and overflowing.label == "暴击几率" and not overflowing.verifiedZero)
Stats(200, 100, 130)
local capped = damage.Preview(jewelHand, lateChance)
assert(capped and capped.cap.state == "item_growth_no_gain" and capped.gain == 0 and capped.verifiedZero,
	"a whole-percent sheet at the cap counts as no gain: at most half a point could still apply")
local cappedNew = damage.Preview(jewelHand, { mode = "new", slot = "trinket", name = "Spare crit trinket",
	effect = "暴击几率+5%", note = "占用一个饰品栏位 · 1 2" })
assert(cappedNew and cappedNew.cap.state == "at_cap" and cappedNew.gain == 0)
Stats(200, 90, 130)
assert(damage.Preview(jewelHand, Jewel(critRing, "grow", "暴击几率+10%", "暴击几率=31%=41%=+", 2)).cap.state
	== "reaches_cap")
assert(damage.Preview(jewelHand, Jewel(critRing, "grow", "暴击几率+5%", "暴击几率=31%=36%=+", 2)).cap.state
	== "effective")
Stats(200, 0, 130)
local _, zeroReason = damage.Preview(jewelHand,
	Jewel(critDamageTrinket, "grow", "暴击伤害+30%", "暴击伤害=130%=160%=+", 3))
assert(zeroReason == "no_gain", "a zero gain without a cap stays unavailable")
assert(Preview(jewelHand, Jewel(critRing, "grow", "暴击几率+10%, 伤害+5%", "暴击几率=31%=41%=+^伤害=20%=25%=+", 2)) == nil)
WornDamage(150)
Stats(200)

local acquisition = { mode = "new", slot = "trinket", name = "Test damage trinket", effect = "Damage +50%",
	note = "占用一个饰品栏位 · 0 2" }
assert(Preview(jewelHand, acquisition) == "direct 16.7")
acquisition.note = "Replaces another trinket for good"
assert(Preview(jewelHand, acquisition) == nil)
acquisition.note = "Takes a trinket slot · 0/2"
assert(Preview(jewelHand, acquisition) == "direct 16.7")
SurvivorUIDB.rebornDamagePreview = false
assert(Preview(jewelHand, acquisition) == nil)
SurvivorUIDB.rebornDamagePreview = nil

-- Real native state, rather than an elapsed UI lock or a repeated hand,
-- is required to retire a pick that was never observed to apply.
local function KnownRank(rank)
	Learned({ { key = "searing_pain", spell = 5676, rank = rank } }, true)
end
KnownRank(6)
Stats(200)
Offer("spell", Skill("searing_pain", 5676, "bad rank", 4, "d34:120:154"))
Pick()
assert(Preview(jewelHand, acquisition), "a malformed rank cannot create a pending intent")
Offer("spell", card)
Pick()
assert(Preview(jewelHand, acquisition), "a pick replayed for a learned rank cannot create a new intent")
Offer("spell", nextSpell, 1)
Pick()
Pick()
Offer()
KnownRank(6)
Stats(200)
assert(not Preview(jewelHand, acquisition), "closure does not identify a failed pick")
Offer("spell", nextSpell, 1)
KnownRank(6)
Stats(200)
assert(not Preview(jewelHand, acquisition), "an identical offer packet is not independent confirmation")
Offer("spell", nextSpell, 0)
assert(SurvivorUI_RebornRequestAbilities(true)) -- Existing Build request and its normal native reply.
Learned({ Bond(8, "Updated metadata") })
Stats(200)
assert(not Preview(jewelHand, acquisition), "a cached bar rank is not a new observation")
KnownRank(6)
assert(not Preview(jewelHand, acquisition), "a stats packet preceding confirmation must not be reused")
Stats(200)
assert(Preview(jewelHand, acquisition), "distinct reoffer and later unchanged rank allow a fresh sheet")

local newSpell = Skill("fear", 5782, 1, 1, "", 1)
Offer("spell", newSpell, 1)
Pick()
Offer("spell", newSpell, 0)
KnownRank(6)
Stats(200)
assert(not Preview(jewelHand, acquisition), "the active bar alone does not prove an acquisition failed")
Learned({ Bond(8, "Current full snapshot"), { key = "searing_pain", spell = 5676, rank = 6 } })
Stats(200)
assert(Preview(jewelHand, acquisition), "the reoffer and full snapshot confirm the spell is still unlearned")

-- Reborn 0.8.4 replaces a stored upgrade's cards that it no longer deals (a
-- cooldown line for a spell at its floor) when the hand opens, before any
-- pick. The replacement is a new hand: no choice, no pending intent, and the
-- forecast follows the cards shown.
-- Earlier unapplied picks of this rank expire first (15 s), as in play.
now = now + 16
local choicesBefore = #progress.Live().choices
local function StoredHand(lines)
	AZS_CARDS = { kind = "spell", lvl = AZS_RUN.lvl, sl = 2, cards = { Skill("searing_pain", 5676, 7, 2, lines) } }
	Emit("AZSCARDS")
end
StoredHand("c10:20:28")
StoredHand("d34:120:154")
assert(#progress.Live().choices == choicesBefore, "a replaced stored card is not a selection")
assert(Preview(jewelHand, acquisition), "a replacement leaves no pending intent")
Pick()
assert(not Preview(jewelHand, acquisition), "a pick from the replacement is pending until native state")
KnownRank(7)
Stats(200)
assert(Preview(jewelHand, acquisition), "the replacement's pick settles on the learned rank")
local storedChoice = progress.Live().choices[choicesBefore + 1]
assert(#progress.Live().choices == choicesBefore + 1 and storedChoice.key == "searing_pain" and storedChoice.rank == 7
	and storedChoice.affixes[1].code == "d", "only the replacement card is recorded")

Offer("spell", nextSpell)
Pick()
Offer("spell", newSpell)
Pick()
Offer()
Learned({ { key = "searing_pain", spell = 5676, rank = 8 } }, true)
Stats(200)
assert(not Preview(jewelHand, acquisition), "confirming one intent must not retire another")
Learned({ { key = "searing_pain", spell = 5676, rank = 8 }, { key = "fear", spell = 5782, rank = 1 } }, true)
Stats(200)
assert(Preview(jewelHand, acquisition), "a later known rank can settle an older target")

Offer("jewel", third, 1)
Pick("banish 1")
assert(Preview(jewelHand, third), "non-pick commands do not arm the damage gate")
Pick()
Offer()
WornDamage(150)
Stats(200)
assert(not Preview(jewelHand, third), "closing a jewelry hand is not proof of a rejection")
Offer("jewel", third, 0)
Pick() -- Retrying the offer starts a new observation window.
WornDamage(150)
Stats(200)
assert(not Preview(jewelHand, third), "a retry cannot reuse the previous reoffer")
Offer("jewel", third, 1)
Stats(200)
assert(not Preview(jewelHand, third), "the reoffer requires a later gear observation")
WornDamage(150)
assert(not Preview(jewelHand, third), "the repeated loadout requires a later sheet")
Stats(250)
assert(not Preview(jewelHand, third), "an advanced sheet must not be combined with unchanged gear")
Stats(200)
assert(Preview(jewelHand, third) == "direct 16.7")

Start("azs:r00000009", 210, 21)
AZS_BUFFS = { { spell = 47241, stacks = 1 } }
Emit("AZSBUFFS")
Gear(Row(ring, { 184, "伤害+184.3%", 4 }))
Stats(251, 20, 80)
AZS_BUFFS = { { spell = 47241, stacks = 1 }, { spell = 642, stacks = 1 } }
Emit("AZSBUFFS")
local observedRing = Jewel(ring, "grow", "伤害+10.4%", "伤害=184.3%=194.6%=+", 0)
local observedGain = assert(damage.Preview(jewelHand, observedRing), "Session 037 seq 1755")
assert(math.abs(observedGain.gain - 2.9344729) < 0.0001 and observedGain.statBefore == 251)
assert(math.abs(observedGain.statAfter - 261.3) < 0.0001)
AZS_BUFFS = {}
Emit("AZSBUFFS")
assert(damage.Preview(jewelHand, observedRing), "Session 038: a buff edge keeps the accepted sheet")
Stats(251, 20, 80)
Offer("jewel", observedRing)
Pick()
Gear(Row(ring, { 195, "伤害+194.6%", 4 }))
local pairedRing = Jewel(ring, "grow", "伤害+15%", "伤害=194.6%=209.6%=+", 1)
AZS_STATS = { dmg = 3.74, gdmg = 1.843 }
Emit("AZS")
Stats(274, 20, 80)
assert(not damage.Preview(jewelHand, pairedRing), "aggregate has changed but the paired jewelry share is still stale")
AZS_STATS = { dmg = 3.51, gdmg = 1.946 }
Emit("AZS")
Stats(251, 20, 80)
assert(not damage.Preview(jewelHand, pairedRing), "a repeated pre-pick aggregate cannot settle a known upgrade")
AZS_STATS = { dmg = 3.74, gdmg = 1.946 }
Emit("AZS")
Stats(274, 20, 80)
assert(damage.Preview(jewelHand, pairedRing).statBefore == 274, "both native sheets and worn jewelry agree")
Stats(274, 20, 80)
assert(damage.Preview(jewelHand, pairedRing), "Session 037 seq 1425-1443: an unchanged resend stays current")
Stats(251, 20, 80)
assert(not damage.Preview(jewelHand, pairedRing), "the pre-pick aggregate is still rejected after confirmation")
AZS_BUFFS = { { spell = 47241, stacks = 1 } }
Emit("AZSBUFFS")
assert(not damage.Preview(jewelHand, pairedRing))
Stats(274, 20, 80)
assert(damage.Preview(jewelHand, pairedRing).statBefore == 274, "a fresh unchanged sheet follows a buff edge")
-- Each lair guardian killed adds 5 points to the sheet's damage (Sessions 052-059: 65 of 68
-- steps without a jewelry change). Session 059 rejected the first one and every later sheet
-- of the run with it, so no jewelry card showed a gain again.
Stats(279, 20, 80)
assert(damage.Preview(jewelHand, pairedRing).statBefore == 279,
	"Session 059 seq 611: a guardian kill's 5 points with the jewelry unchanged")
Stats(282, 20, 80)
assert(not damage.Preview(jewelHand, pairedRing), "a step that is not a guardian's still needs its own evidence")
local luckTrinket = { slot = "trinket", bonus = "chosen", name = "Chosen", icon = "INV_Jewelry_Talisman_08" }
Offer("jewel", Jewel(luckTrinket, "new", "幸运+30%", "", 1))
Pick()
Gear(Row(ring, { 195, "伤害+194.6%", 4 }), Row(luckTrinket, { 30, "幸运+30%", 1 }))
Stats(279, 20, 80)
assert(damage.Preview(jewelHand, pairedRing), "Session 037 seq 1478-1483: a non-damage pick keeps the sheet current")
Stats(284, 20, 80)
assert(damage.Preview(jewelHand, pairedRing).statBefore == 284, "every later kill as well")
Stats(291, 20, 80)
assert(not damage.Preview(jewelHand, pairedRing), "an unpaired seven-point step stays unexplained")
AZS_STATS = { dmg = 3.91, gdmg = 1.946 }
Emit("AZS")
Stats(291, 20, 80)
assert(damage.Preview(jewelHand, pairedRing).statBefore == 291,
	"Session 038: a legacy sheet attesting the unchanged worn share explains another source's step")
-- Session 059 seq 659-666 shape: a damage pick, with a kill before its sheet.
Offer("jewel", pairedRing)
Pick()
Gear(Row(ring, { 210, "伤害+209.6%", 4 }), Row(luckTrinket, { 30, "幸运+30%", 1 }))
local laterRing = Jewel(ring, "grow", "伤害+15%", "伤害=209.6%=224.6%=+", 1)
assert(not damage.Preview(jewelHand, laterRing), "a damage pick waits for a sheet of its own")
Stats(291, 20, 80)
assert(not damage.Preview(jewelHand, laterRing), "the pre-pick sheet still cannot settle a known upgrade")
Stats(311, 20, 80)
assert(damage.Preview(jewelHand, laterRing).statBefore == 311, "the upgrade's 15 points and a kill's 5 together")
-- Session 059 seq 614: a legendary amulet remakes one spell. Its damage is that spell's,
-- left out of the sheet and of the card's jewelry total.
local remade = { slot = "amulet", bonus = "legendary:pyroblast", name = "裂天之眼: 炎爆术", icon = "INV_Jewelry_Necklace_16" }
Offer("jewel", Jewel(remade, "amulet", "重塑：炎爆术, 目标+1, 伤害+20%", "", 4))
Pick()
Gear(Row(ring, { 210, "伤害+209.6%", 4 }), Row(luckTrinket, { 30, "幸运+30%", 1 }),
	Row(remade, { 1, "重塑：炎爆术 · 目标+1 · 伤害+20% · 攻击以30%的伤害额外跳跃至2个目标", 4 }))
assert(damage.Preview(jewelHand, laterRing).statBefore == 311,
	"Session 069 seq 1326-1335: a legendary amulet brings no sheet, and the pick's sheet stands")
Stats(311, 20, 80)
assert(damage.Preview(jewelHand, laterRing).statBefore == 311, "a remade spell's damage is not the hero's")
local remadeTwice = { 2, "重塑：炎爆术 · 目标+1 · 伤害+20% · 攻击以30%的伤害额外跳跃至2个目标", 4 }
Offer("jewel", Jewel(remade, "empower", "等级+1", "等级=1=2=+", 4))
Pick()
Gear(Row(ring, { 210, "伤害+209.6%", 4 }), Row(luckTrinket, { 30, "幸运+30%", 1 }), Row(remade, remadeTwice))
assert(damage.Preview(jewelHand, laterRing).statBefore == 311, "Session 069 seq 1491-1499: nor does its empowering")
Offer("jewel", Jewel(remade, "empower", "等级+1", "等级=2=3=+", 4))
Pick()
Stats(316, 20, 80)
Gear(Row(ring, { 210, "伤害+209.6%", 4 }), Row(luckTrinket, { 30, "幸运+30%", 1 }),
	Row(remade, { 3, remadeTwice[2], 4 }))
assert(not damage.Preview(jewelHand, laterRing), "a sheet seen while the pick was pending is not the pick's")
Stats(316, 20, 80)
assert(damage.Preview(jewelHand, laterRing).statBefore == 316, "the guardian's five points then settle as before")

AZS_RUN.endless = 1
Emit("AZSRUN")
assert(Preview(jewelHand, acquisition) == nil)
Start("azs:r00000007", 0, 1)
assert(Preview(jewelHand, acquisition) == nil)

-- Fresh gear or buffs can precede the first run-state line after a zone sync.
AZS_ZONE = { run = "azs:r00000008", zname = "Test zone" }
Emit("AZSZONE")
Gear()
Emit("AZSBUFFS")
Emit("AZSPLAYERBUFFS")
Stats(150)
AZS_RUN = { ph = "playing", t = 0, lvl = 1 }
Emit("AZSRUN")
assert(Preview(jewelHand, acquisition) == nil, "stats received before the level are unscoped")
SurvivorUI_RebornAnalysis.ClearCapture = Noop
local recorded = assert(SurvivorUI_RebornRecordStart())
Stats(100)
assert(Preview(jewelHand, acquisition) == "direct 25.0")
Tip("shadow_bolt", "Deals 91 Shadow damage.")
Tip("shadow_bolt", "Deals 91 Shadow damage.")
Advance(2)
Stats(100)
Tip("shadow_bolt", "Deals 91 Shadow damage.")
SurvivorUI_RebornRecordStop()
local observations = {}
for _, event in ipairs(SurvivorUIRebornDiagnostics.sessions[recorded].events) do
	if event.type == "native_spell_tip" and event.data.key == "shadow_bolt" then
		table.insert(observations, event.data.revision)
	end
end
assert(#observations == 2 and observations[1] ~= observations[2],
	"diagnostics deduplicate within a context and retain a matching reobservation")
language = "zh"

local drain = { key = "drain_life", spell = 689, rank = 1, cdmax = 3.2 }
Learned({ drain, Bond(10, bondText) }, true)
Tip("drain_life", "持续造成291点暗影伤害。")
Tip("demonic_knowledge", bondText)
local function TooltipText(ability)
	local text = {}
	for _, line in ipairs(SurvivorUI_RebornAbilityTooltipLines(ability)) do table.insert(text, line.text) end
	return table.concat(text, "\n")
end
local drainTip = TooltipText({ key = "drain_life", rank = 1, snapshotRank = 1, cdmax = 3.2, text = "持续造成363点暗影伤害。" })
assert(drainTip:find("291", 1, true) and not drainTip:find("363", 1, true))
assert(TooltipText({ key = "drain_life", rank = 1, snapshotRank = 1, cdmax = 1.078, text = "持续造成363点暗影伤害。" })
	:find("当前冷却：1.08 秒", 1, true), "the cooldown uses the shared number formatter")
local demonTip = TooltipText({ key = "demonic_knowledge", rank = 10, passive = true, text = bondText })
assert(demonTip:find("累计强化", 1, true) and demonTip:find("当前效果", 1, true))
assert(demonTip:find("伤害+255%", 1, true) and demonTip:find("攻击间隔-20%", 1, true))

-- Strike spells share one per-hit grammar. Their forecast pairs the
-- rank-aligned native description with the offered native description.
Start("azs:r00000010", 0, 12)
Learned({ { key = "fear", spell = 5782, rank = 1 }, { key = "shadow_bolt", spell = 686, rank = 1 } }, true)
Tip("fear", "对20码范围内最多3个敌人各造成54点暗影伤害。使敌人恐惧逃跑，持续4秒。每4.7秒施放一次。")
local fearRank = Skill("fear", 5782, 2, 2, "d34:46:80")
Offer("spell", fearRank)
assert(not damage.Preview(AZS_CARDS, fearRank), "per-hit damage is never extrapolated without the offer")
Emit("AZSCARDTIP", "i=1;text=对20码范围内最多3个敌人各造成73点暗影伤害。使敌人恐惧逃跑，持续4秒。每4.7秒施放一次。")
assert(Preview(AZS_CARDS, fearRank) == "hit 54 → 73", "Session 037 seq 1138-1141")
Tip("shadow_bolt", "对30码范围内最近的敌人造成116点暗影伤害。每1.2秒施放一次。")
local boltRank = Skill("shadow_bolt", 686, 2, 0, "d18:0:18")
Offer("spell", boltRank)
Emit("AZSCARDTIP", "i=1;text=对30码范围内最近的敌人造成137点暗影伤害。每1.2秒施放一次。")
assert(Preview(AZS_CARDS, boltRank) == "hit 116 → 137", "Session 033 seq 71-75")
assert(Preview({ kind = "spell", lvl = 11 }, boltRank) == nil, "a queued hand needs level-aligned descriptions")
local soulNew = Skill("soul_fire", 6353, 1, 1, "d25:0:25", 1)
Offer("spell", soulNew)
Emit("AZSCARDTIP", "i=1;text=对35码范围内最近的敌人造成3907点火焰伤害。每3.4秒施放一次。")
local offeredSoul = assert(damage.Preview(AZS_CARDS, soulNew))
assert(offeredSoul.unit == "hit" and offeredSoul.after == 3907 and offeredSoul.before == nil,
	"Session 036 seq 543-552: the offered acquisition equals the learned description")
local novaNew = Skill("hellfire", 1949, 1, 0, "d18:0:18", 1)
Offer("spell", novaNew)
Emit("AZSCARDTIP", "i=1;text=对你周围12码范围内的所有敌人造成50点火焰伤害。每4秒施放一次。")
assert(not damage.Preview(AZS_CARDS, novaNew), "nova damage has no paired rank evidence")

-- Scheduling forecasts and skill-local caps (docs/research/combat-scheduling.md).
Start("azs:r00000011", 0, 20)
Learned({ { key = "demonic_knowledge", spell = 35691, rank = 12 }, { key = "metamorphosis", spell = 47241, rank = 1 },
	{ key = "searing_pain", spell = 5676, rank = 4 } }, true)
local function Line(card)
	return damage.Preview({ kind = "spell", lvl = 20 }, card)
end
local overflowLine = Line(Skill("demonic_knowledge", 35691, 13, 0, "c7:17:23"))
assert(overflowLine.unit == "interval_reduction" and overflowLine.code == "c" and overflowLine.before == 17
	and overflowLine.after == 23 and overflowLine.cap.state == "overflow" and overflowLine.cap.scope == "skill"
	and overflowLine.cap.value == 20 and overflowLine.cap.effectiveAfter == 20 and overflowLine.gain == 3,
	"Session 037 seq 1451-1457: the learned description then reads 20%")
assert(Line(Skill("demonic_knowledge", 35691, 13, 0, "c3:17:20")).cap.state == "reaches_cap")
assert(Line(Skill("demonic_knowledge", 35691, 13, 0, "c10:0:10")).cap.state == "effective")
local atCapLine = Line(Skill("demonic_knowledge", 35691, 13, 0, "c7:20:26"))
assert(atCapLine.cap.state == "at_cap" and atCapLine.gain == 0 and atCapLine.verifiedZero)
assert(Line(Skill("demonic_knowledge", 35691, 14, 0, "c7:17:23")) == nil, "the rank gate still applies")
local demonBoth = Line(Skill("demonic_knowledge", 35691, 13, 0, "d65:68:177 c23:10:31"))
assert(demonBoth.unit == "demon" and demonBoth.code == "d" and demonBoth.extras[1].unit == "interval_reduction"
	and demonBoth.extras[1].cap.effectiveAfter == 20, "Session 035 seq 412-416")
assert(math.abs(demonBoth.extras[1].rate - 12.5) < 1e-9, "the demons attack 90 / 80 as often: the interval held at its 20% cap")
assert(SurvivorUI_RebornAnalysisModel.SkillCap("demonic_knowledge", "c") == 20
	and SurvivorUI_RebornAnalysisModel.SkillCap("demonic_knowledge", "d") == nil)

local metaText = "使你造成的所有伤害提高35%%，持续12秒。每%s秒施放一次。"
Tip("metamorphosis", string.format(metaText, "24.9"))
local metaRank = Skill("metamorphosis", 47241, 2, 2, "c13:10:22")
Offer("spell", metaRank)
assert(not damage.Preview(AZS_CARDS, metaRank), "the offered interval needs its own native description")
Emit("AZSCARDTIP", "i=1;text="..string.format(metaText, "21.6"))
local meta = damage.Preview(AZS_CARDS, metaRank)
assert(meta.unit == "duration" and meta.code == "c" and meta.before == 12 and meta.after == 12,
	"a self buff's duration leads its schedule")
assert(meta.extras[1].unit == "cooldown" and meta.extras[1].code == "c" and meta.extras[1].before == 24.9
	and meta.extras[1].after == 21.6)
assert(meta.extras[2].unit == "frequency" and math.abs(meta.extras[2].gain - 100 * (24.9 / 21.6 - 1)) < 1e-9)
assert(meta.extras[3].unit == "coverage" and math.abs(meta.extras[3].before - 12 / 24.9) < 1e-9
	and math.abs(meta.extras[3].after - 12 / 21.6) < 1e-9, "Sessions 036-037: recast every cdmax, 12 s each")
local queuedMeta = damage.Preview({ kind = "spell", lvl = 19 }, metaRank)
assert(queuedMeta and queuedMeta.unit == "duration" and queuedMeta.extras[1].after == 21.6
	and math.abs(queuedMeta.extras[3].after - 12 / 21.6) < 1e-9,
	"Session 051 seq 756 (hand level 12, run level 11): a hand at another level still reads seconds and coverage")
AZS_BUFFS = { { spell = 47241, stacks = 1 } }
Emit("AZSBUFFS")
Offer("spell", metaRank)
Emit("AZSCARDTIP", "i=1;text="..string.format(metaText, "21.6"))
assert(damage.Preview(AZS_CARDS, metaRank).extras[1].after == 21.6,
	"Session 038: the native's latest description stays current across buff edges")
AZS_SPELLTIPS.metamorphosis = string.format(metaText, "20")
assert(damage.Preview(AZS_CARDS, metaRank) == nil, "a description the native has since replaced is stale")
Tip("metamorphosis", string.format(metaText, "24.9"))
local lastingText = "使你造成的所有伤害提高35%%，持续%s秒。每7秒施放一次。"
Tip("metamorphosis", string.format(lastingText, "12"))
local lastingRank = Skill("metamorphosis", 47241, 2, 2, "u40:0:40")
Offer("spell", lastingRank)
Emit("AZSCARDTIP", "i=1;text="..string.format(lastingText, "16.8"))
local lasting = damage.Preview(AZS_CARDS, lastingRank)
assert(lasting.unit == "duration" and lasting.code == "u" and lasting.before == 12 and lasting.after == 16.8
	and lasting.extras[1].unit == "cooldown" and lasting.extras[1].before == 7 and lasting.extras[1].after == 7
	and lasting.extras[2].unit == "coverage" and lasting.extras[2].before == 1 and lasting.extras[2].after == 1
	and not lasting.extras[3], "Session 038 from seq 1751: a duration pick at full coverage shows its schedule unchanged")
Tip("metamorphosis", string.format(metaText, "27.7"))
Offer("spell", lastingRank)
Emit("AZSCARDTIP", "i=1;text=使你造成的所有伤害提高35%，持续16.8秒。每27.7秒施放一次。")
local partial = damage.Preview(AZS_CARDS, lastingRank)
assert(partial.before == 12 and partial.after == 16.8 and math.abs(partial.extras[2].before - 12 / 27.7) < 1e-9
	and math.abs(partial.extras[2].after - 16.8 / 27.7) < 1e-9, "Session 038 seq 1184 (image 2): coverage 43% to 61%")
Tip("metamorphosis", string.format(metaText, "24.9"))
local empowerNew = Skill("demonic_empowerment", 47193, 1, 1, "c7:0:7", 1)
Offer("spell", empowerNew)
Emit("AZSCARDTIP", "i=1;text=你的恶魔造成的伤害提高20%，攻击速度提高30%，持续11秒。当有一个在你身边作战时施放。需要天赋「恶魔仆从」。每22秒施放一次。")
local empower = damage.Preview(AZS_CARDS, empowerNew)
assert(empower.unit == "duration" and empower.before == nil and empower.after == 11
	and empower.extras[1].unit == "cooldown" and empower.extras[1].after == 22
	and empower.extras[2].unit == "coverage" and empower.extras[2].after == 0.5,
	"Session 037 seq 65-76: an acquisition shows the offered duration, interval and coverage")
local empowerText = "你的恶魔造成的伤害提高20%%，攻击速度提高30%%，持续%s秒。当有一个在你身边作战时施放。需要天赋「恶魔仆从」。每22秒施放一次。"
local learnedBefore = AZS_SPELLS
Learned({ { key = "demonic_empowerment", spell = 47193, rank = 1 } }, true)
Tip("demonic_empowerment", string.format(empowerText, "11"))
local empowerRank = Skill("demonic_empowerment", 47193, 2, 2, "u30:0:30")
Offer("spell", empowerRank)
Emit("AZSCARDTIP", "i=1;text="..string.format(empowerText, "14.3"))
local lastingEmpower = damage.Preview(AZS_CARDS, empowerRank)
assert(lastingEmpower and lastingEmpower.unit == "duration" and lastingEmpower.before == 11 and lastingEmpower.after == 14.3
	and lastingEmpower.extras[2].unit == "coverage" and math.abs(lastingEmpower.extras[2].after - 14.3 / 22) < 1e-9,
	"Session 039 image 1: a Demonic Empowerment duration pick shows duration, interval and coverage")
Learned(learnedBefore, true)
local painText = "向26码范围内的随机敌人发射1枚飞弹，每枚造成%d点火焰伤害。每%s秒施放一次。"
Tip("searing_pain", string.format(painText, 300, "1.2"))
local painRank = Skill("searing_pain", 5676, 5, 4, "c23:10:31 d65:234:451")
Offer("spell", painRank)
Emit("AZSCARDTIP", "i=1;text="..string.format(painText, 495, "0.9"))
local pain = damage.Preview(AZS_CARDS, painRank)
assert(pain.unit == "projectile" and pain.code == "d" and pain.before == 300 and pain.after == 495)
assert(#pain.extras == 1 and pain.extras[1].unit == "cooldown" and pain.extras[1].before == 1.2
	and pain.extras[1].after == 0.9, "Session 033 seq 1016-1017: 0.1 s rounding gives no reliable ratio here")

local quick = { slot = "ring", bonus = "quick_strike", name = "迅击之戒", icon = "INV_Jewelry_Ring_07" }
local insignia = { slot = "trinket", bonus = "insignia", name = "部落徽记", icon = "INV_Jewelry_TrinketPVP_02" }
local function Sheet(cdr, xp, dmg)
	AZS_RUNSTATS = { dmg = dmg or 42, buff = 0, crit = 19, critd = 80, cdr = cdr, xp = xp }
	Emit("AZSSTATS")
end
local function WornGrowth(cdr, xp)
	Gear(Row(quick, { cdr, "冷却时间-"..cdr.."%", 1 }), Row(insignia, { xp, "经验值+"..xp.."%", 1 }))
end
AZS_BUFFS, AZS_PLAYER_BUFFS = {}, {}
Emit("AZSBUFFS")
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
WornGrowth(18.9, 25.2)
Sheet(40, 25)
local cdrGrow = Jewel(quick, "grow", "冷却时间-8.3%", "冷却缩减=18.9%=27.2%=+", 0)
local faster = damage.Preview(jewelHand, cdrGrow)
assert(faster.unit == "frequency" and faster.stat == "cdr" and faster.statBefore == 40
	and math.abs(faster.statAfter - 48.3) < 1e-9 and faster.cap.state == "effective" and faster.label == "冷却缩减"
	and math.abs(faster.gain - 100 * (60 / 51.7 - 1)) < 1e-9, "Session 035 seq 772-775: the sheet moved from 40 to 48")
local xpGrow = Jewel(insignia, "grow", "经验值+7%", "经验值=25.2%=32.2%=+", 0)
local wiser = damage.Preview(jewelHand, xpGrow)
assert(wiser.unit == "xp" and wiser.statBefore == 25 and math.abs(wiser.statAfter - 32) < 1e-9
	and math.abs(wiser.gain - 5.6) < 1e-9, "Session 035 seq 654-658: the sheet moved from 25 to 32")
local damageNew = { mode = "new", slot = "trinket", name = "Test damage trinket", effect = "伤害+10%",
	note = "占用一个饰品栏位 · 1 2" }
Offer("jewel", cdrGrow)
Pick()
WornGrowth(27.2, 25.2)
Sheet(40, 25)
local nextCdr = Jewel(quick, "grow", "冷却时间-18.6%", "冷却缩减=27.2%=45.8%=+", 0)
local _, staleReason = damage.Preview(jewelHand, nextCdr)
assert(staleReason == "growth_sheet", "a pre-pick cooldown sheet cannot certify the pick")
assert(Preview(jewelHand, damageNew) == "direct 7.0", "a stale growth field never suppresses the damage sheet")
Sheet(40, 25)
local _, resentReason = damage.Preview(jewelHand, nextCdr)
assert(resentReason == "growth_sheet", "an unchanged resend of a sheet that failed the growth check stays rejected")
Sheet(48, 25)
assert(damage.Preview(jewelHand, nextCdr).statBefore == 48)

Start("azs:r00000012", 0, 20)
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
WornGrowth(63.3, 25.2)
Sheet(80, 25)
local roundedCdr = damage.Preview(jewelHand, Jewel(quick, "grow", "冷却时间-17.4%", "冷却缩减=63.3%=80.7%=+", 0))
assert(roundedCdr.cap.state == "item_growth_no_gain" and roundedCdr.gain == 0 and roundedCdr.statAfter == 80,
	"a sheet at 80 counts as capped: if it is 79.5 rounded up, at most half a point applies")
WornGrowth(80.7, 25.2)
Sheet(80, 25)
local cappedCdr = damage.Preview(jewelHand, Jewel(quick, "grow", "冷却时间-6%", "冷却缩减=80.7%=86.7%=+", 0))
assert(cappedCdr.gain == 0 and cappedCdr.verifiedZero and cappedCdr.cap.state == "item_growth_no_gain"
	and cappedCdr.statAfter == 80, "worn jewelry alone at the cap proves a zero gain")
local newCdr = damage.Preview(jewelHand, { mode = "new", slot = "trinket", name = "Spare cooldown trinket",
	effect = "冷却时间-9%", note = "占用一个饰品栏位 · 1 2" })
assert(newCdr.verifiedZero and newCdr.cap.state == "at_cap")
WornGrowth(63.3, 25.2)
Sheet(67, 25)
local overflowCdr = damage.Preview(jewelHand, Jewel(quick, "grow", "冷却时间-17.4%", "冷却缩减=63.3%=80.7%=+", 0))
assert(overflowCdr.cap.state == "overflow" and overflowCdr.statAfter == 80
	and math.abs(overflowCdr.gain - 65) < 1e-9, "Session 035 seq 937-940: 66.8 + 17.4 is held at 80")
AZS_CAPS = { cdr = 90, crit = 100 }
Emit("AZSCAPS")
assert(damage.Preview(jewelHand, Jewel(quick, "grow", "冷却时间-17.4%", "冷却缩减=63.3%=80.7%=+", 0)) == nil,
	"a moved cap needs a later sheet")
Sheet(1000000, 25, 1000000)
local tiny = damage.Preview(jewelHand, { mode = "new", slot = "trinket", name = "Tiny damage trinket",
	effect = "伤害+0.01%", note = "占用一个饰品栏位 · 1 2" })
assert(tiny and tiny.gain > 0 and tiny.gain < 0.005 and not tiny.verifiedZero, "a tiny positive gain is not a zero")

-- Session 039 images 6 and 10: a two-stat ring, and a new piece that states its stat's jewelry total.
Start("azs:r00000015", 300, 20)
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
local ashen = { slot = "ring", bonus = "ashen", name = "灰烬强效毁灭指环", icon = "INV_Jewelry_Ring_Ashen" }
local earth = { slot = "trinket", bonus = "earthstrike", name = "大地打击", icon = "Spell_Nature_AbolishMagic" }
Gear(Row(ashen, { 15, "伤害+15% · 暴击几率+14%", 2 }))
Stats(115, 34, 80)
local twoStat = damage.Preview(jewelHand, Jewel(ashen, "grow", "伤害+20%, 暴击几率+5%", "伤害=15%=35%=+^暴击几率=14%=19%=+", 2))
local expected = 100 * ((235 / 215) * (1 + 0.39 * 0.8) / (1 + 0.34 * 0.8) - 1)
assert(twoStat and twoStat.unit == "expected" and math.abs(twoStat.gain - expected) < 1e-6,
	"a two-stat ring combines its direct and critical gains")
assert(damage.Preview(jewelHand, Jewel(ashen, "grow", "伤害+20%, 暴击几率+5%", "伤害=15%=35%=+^暴击几率=14%=20%=+", 2)) == nil,
	"each stated total must match its effect")
assert(damage.Preview(jewelHand, Jewel(ashen, "grow", "伤害+20%, 所有法术目标+1", "伤害=15%=35%=+", 2)) == nil,
	"an effect that is not a sheet stat keeps the forecast out")
local earthCard = Jewel(earth, "new", "伤害+46.8%", "伤害=15%=61.8%=+", 3)
earthCard.note = "占用一个饰品栏位 · 0 2"
local acquired = damage.Preview(jewelHand, earthCard)
assert(acquired and acquired.unit == "direct" and math.abs(acquired.gain - 100 * (261.8 / 215 - 1)) < 1e-6
	and acquired.statBefore == 115, "Session 039 seq 1031: a new piece with its stat's total is forecast")
earthCard.detail = "伤害=20%=66.8%=+"
assert(damage.Preview(jewelHand, earthCard) == nil, "a total that does not start at the worn jewelry is rejected")

-- December 5 Sessions 038 and 039: the tiered Ashen Band adds its pick rules to every line, and
-- its growth already names and draws the next tier.
local TIER_RULES = "每次选择提升一阶, 最多选择4次"
local unmatched = { slot = "ring", bonus = "ashen_band", name = "灰烬无双毁灭指环", icon = "INV_Jewelry_Ring_85" }
local endless = { slot = "ring", name = "灰烬无尽毁灭指环", icon = "INV_Jewelry_Ring_83" }
Start("azs:r00000016", 700, 30)
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
Gear(Row(unmatched, { 126, "伤害+126.3% · 暴击几率+31.6% · 每次选择提升一阶 · 最多选择4次", 4 }))
Stats(226.3, 47.6, 80)
local tierGrowth = damage.Preview(jewelHand,
	Jewel(endless, "grow", "伤害+13.5%, 暴击几率+3.4%, "..TIER_RULES, "伤害=126.3%=139.8%=+^暴击几率=31.6%=35%=+", 1))
expected = 100 * ((339.8 / 326.3) * (1 + 0.51 * 0.8) / (1 + 0.476 * 0.8) - 1)
assert(tierGrowth and tierGrowth.unit == "expected" and math.abs(tierGrowth.gain - expected) < 1e-6,
	"a tiered growth forecasts against the worn tier under its previous name and icon")
assert(damage.Preview(jewelHand, Jewel(endless, "grow", "伤害+13.5%, 暴击几率+3.4%, "..TIER_RULES,
	"伤害=120%=133.5%=+^暴击几率=31.6%=35%=+", 1)) == nil, "the tiered growth still starts at the worn totals")
assert(damage.Preview(jewelHand, Jewel(endless, "grow", "伤害+13.5%, 暴击几率+3.4%",
	"伤害=126.3%=139.8%=+^暴击几率=31.6%=35%=+", 1)) == nil, "only a tiered line grows a differently named piece")

local firstTier = { slot = "ring", name = "灰烬毁灭指环", icon = "INV_Jewelry_Ring_84" }
local critTrinket = { slot = "trinket", bonus = "chosen", name = "天选者印记", icon = "INV_Jewelry_Talisman_12" }
Start("azs:r00000017", 550, 20)
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
Gear(Row(other, { 18, "暴击几率+17.9%", 4 }), Row(critTrinket, { 68, "幸运+68.2%", 4 }))
Stats(45, 34, 70)
local newBand = Jewel(firstTier, "new", "伤害+57.6%, 暴击几率+14.4%, "..TIER_RULES, "暴击几率=17.9%=32.3%=+", 4)
newBand.note = "占用一个戒指栏位 · 1 2"
local acquiredBand = damage.Preview(jewelHand, newBand)
expected = 100 * ((202.6 / 145) * (1 + 0.484 * 0.7) / (1 + 0.34 * 0.7) - 1)
assert(acquiredBand and acquiredBand.unit == "expected" and math.abs(acquiredBand.gain - expected) < 1e-6,
	"Session 038 seq 1407: the native states only the stat the worn jewelry already has")
newBand.detail = "伤害=0%=57.6%=+^暴击几率=17.9%=32.3%=+^经验值=0%=5%=+"
assert(damage.Preview(jewelHand, newBand) == nil, "a stated total the card does not explain is rejected")
newBand.detail = "暴击几率=17.9%=32.3%=+"
Gear(Row(other, { 18, "暴击几率+17.9% · 伤害+5%", 4 }), Row(critTrinket, { 68, "幸运+68.2%", 4 }))
Stats(50, 34, 70)
assert(damage.Preview(jewelHand, newBand) == nil, "an omitted total needs no worn jewelry of that stat")

-- Session 038 s02 seq 391-444: Endless continues the same hero, and the native
-- resends no unchanged description, gear or sheet at the transition.
Start("azs:r00000013", 600, 40)
AZS_CAPS = { cdr = 80, crit = 100 }
Emit("AZSCAPS")
Gear(Row(ring, { 599, "伤害+598.6%", 4 }))
Learned({ { key = "metamorphosis", spell = 47241, rank = 2, cdmax = 7 } }, true)
Stats(691, 20, 80)
local endlessText = "使你造成的所有伤害提高35%%，持续%s秒。每7秒施放一次。"
Tip("metamorphosis", string.format(endlessText, "13.8"))
local endlessMeta = Skill("metamorphosis", 47241, 3, 3, "u40:15:61")
local endlessRing = Jewel(ring, "grow", "伤害+9%", "伤害=598.6%=607.6%=+", 2)
Offer("spell", endlessMeta)
Emit("AZSCARDTIP", "i=1;text="..string.format(endlessText, "19.3"))
assert(damage.Preview(AZS_CARDS, endlessMeta).unit == "duration" and damage.Preview(jewelHand, endlessRing),
	"the Campaign forecasts before the victory")
AZS_RUN.ph = "victory"
Emit("AZSRUN")
AZS_RUN.ph, AZS_RUN.endless = "playing", 1
Emit("AZSRUN")
Offer("spell", endlessMeta)
Emit("AZSCARDTIP", "i=1;text="..string.format(endlessText, "19.3"))
local endlessSchedule = damage.Preview(AZS_CARDS, endlessMeta)
assert(endlessSchedule and endlessSchedule.unit == "duration" and endlessSchedule.before == 13.8
	and endlessSchedule.after == 19.3, "an Endless upgrade still has the Campaign's current description")
assert(damage.Preview(jewelHand, endlessRing), "the first Endless ring keeps the worn jewelry and the sheet")
Start("azs:r00000014", 0, 1)
assert(damage.Preview(jewelHand, endlessRing) == nil, "a new run starts without them")

-- Every class's spell from its zhCN description (Sessions 047-051, mage, Reborn 0.8.13):
-- self buffs, shields, ground spells, distances, durations and the haste of Icy Veins.
-- A function of its own: its locals would exceed the main chunk's limit of 200.
;(function()
	local function near(a, b, tolerance) return a and math.abs(a - b) < (tolerance or 1e-9) end
	Start("azs:r00000016", 0, 30)
	AZS_CAPS = { cdr = 80, crit = 100, haste = 60 }
	Emit("AZSCAPS")
	AZS_BUFFS = {}
	Emit("AZSBUFFS")
	Learned({ { key = "pyroblast", spell = 11366, rank = 10 }, { key = "icy_veins", spell = 12472, rank = 3 },
		{ key = "arcane_power", spell = 12042, rank = 1 }, { key = "ice_barrier", spell = 11426, rank = 1 },
		{ key = "blizzard", spell = 10, rank = 4 }, { key = "fireball", spell = 133, rank = 2 },
		{ key = "soul_fire", spell = 6353, rank = 2 }, { key = "corruption", spell = 172, rank = 2 } }, true)
	local function Card(key, spell, rank, lines, offered)
		local card = Skill(key, spell, rank, 2, lines)
		Offer("spell", card)
		Emit("AZSCARDTIP", "i=1;text="..offered)
		return card, damage.Preview(AZS_CARDS, card)
	end
	local function Find(forecast, unit)
		for _, part in ipairs(forecast and { forecast, (unpack or table.unpack)(forecast.extras or {}) } or {}) do
			if part.unit == unit then return part end
		end
	end

	Tip("arcane_power", "使你造成的所有伤害提高35%，持续12秒。每10.9秒施放一次。")
	local power, powerForecast = Card("arcane_power", 12042, 2, "u30:0:30", "使你造成的所有伤害提高35%，持续15.6秒。每10.9秒施放一次。")
	assert(powerForecast.unit == "duration" and powerForecast.before == 12 and powerForecast.after == 15.6
		and Find(powerForecast, "coverage").before == 1 and Find(powerForecast, "coverage").after == 1,
		"image 1: Arcane Power already covers the fight, so its duration buys nothing")
	assert(damage.CooldownGain(power, 0, 10) == nil, "a self buff of any class gains coverage, not damage")

	Tip("icy_veins", "你的冷却时间加快40%，持续13.8秒。每12.2秒施放一次。")
	local veins, veinsForecast = Card("icy_veins", 12472, 4, "c10:7:16", "你的冷却时间加快40%，持续13.8秒。每11秒施放一次。")
	assert(veinsForecast.unit == "duration" and Find(veinsForecast, "coverage").after == 1
		and Find(veinsForecast, "cooldown").before == 12.2 and Find(veinsForecast, "cooldown").after == 11,
		"image 2: Icy Veins' cooldown line reads as coverage")
	assert(damage.CooldownGain(veins, 7, 16) == nil, "image 2: no damage gain for a haste buff")

	Tip("ice_barrier", "吸收相当于你最大生命值50%的伤害。护盾破碎后立即重新施放。每6.6秒施放一次。")
	local barrier, barrierForecast = Card("ice_barrier", 11426, 2, "b14:12:26",
		"吸收相当于你最大生命值57%的伤害。护盾破碎后立即重新施放。每6.6秒施放一次。")
	local absorb = Find(barrierForecast, "absorb")
	assert(absorb and absorb.code == "b" and absorb.before == 50 and absorb.after == 57,
		"image 3: the shield's final share of maximum health")
	assert(damage.CooldownGain(barrier, 0, 17) == nil, "a shield deals no damage")

	local blizzardText = "落在30码范围内敌人最密集的地方：该处周围%s码范围内的所有敌人每1秒受到145点冰霜伤害，持续%s秒。使目标减速40%%，持续%s秒。每2.7秒施放一次。"
	Tip("blizzard", string.format(blizzardText, "9", "11.2", "2.4"))
	local wider, widerForecast = Card("blizzard", 10, 5, "a35:0:35", string.format(blizzardText, "12", "11.2", "2.4"))
	local radius = Find(widerForecast, "radius")
	assert(radius and radius.code == "a" and radius.before == 9 and radius.after == 12,
		"Session 049: an area line widens the spot, not the cast range")
	local longer, longerForecast = Card("blizzard", 10, 5, "u40:60:100 a50:35:85", string.format(blizzardText, "13", "14", "3"))
	local lasting = Find(longerForecast, "duration")
	assert(lasting and lasting.code == "u" and lasting.before == 11.2 and lasting.after == 14
		and Find(longerForecast, "radius").after == 13, "image 6: the area's own seconds and yards, not the slow's")
	local faster = Card("blizzard", 10, 5, "c23:0:23", string.format(blizzardText, "9", "11.2", "2.4"))
	assert(damage.CooldownGain(faster, 0, 23) == nil, "a ground spell's faster recast stacks areas on one spot")

	local corruptionText = "影响30码范围内的最多3个敌人：在%s秒内造成1502点暗影伤害。同一个敌人身上最多可叠加3次。每%s秒施放一次。"
	Tip("corruption", string.format(corruptionText, "7.1", "1.2"))
	local plague, plagueForecast = Card("corruption", 172, 3, "u22:0:22", string.format(corruptionText, "8.7", "1.2"))
	assert(Find(plagueForecast, "duration").before == 7.1 and Find(plagueForecast, "duration").after == 8.7)
	local dot = Card("corruption", 172, 3, "c10:0:10", string.format(corruptionText, "7.1", "1.1"))
	local dotGain = damage.CooldownGain(dot, 0, 10)
	assert(near(dotGain, 100 * (1 / 0.9 - 1)), "a targeted damage over time still gains casts")

	-- Haste: Pyroblast's base is 7 s, so it stops at 1.4 s.
	local pyroText = "对35码范围内最多3个敌人各造成994点火焰伤害。每%s秒施放一次。"
	Tip("pyroblast", string.format(pyroText, "2.3"))
	AZS_BUFFS = { { spell = 12472, left = 12, stacks = 1 } }
	Emit("AZSBUFFS")
	Tip("pyroblast", string.format(pyroText, "1.4"))
	local pyro = Card("pyroblast", 11366, 11, "c13:51:57", string.format(pyroText, "1.4"))
	local gain, floored, during = damage.CooldownGain(pyro, 51, 57)
	assert(near(gain, 100 * (2.3 / (2.3 * 43 / 49) - 1)) and not floored,
		"image 4: without Icy Veins the cast rate still grows")
	assert(during and during.key == "icy_veins" and during.gain == 0 and during.floored and during.coverage == 1,
		"image 4: while Icy Veins runs, Pyroblast already casts every 1.4 s")
	Tip("fireball", "对30码范围内最近的敌人造成100点火焰伤害。每0.5秒施放一次。")
	local ball = Card("fireball", 133, 3, "c10:0:10", "对30码范围内最近的敌人造成100点火焰伤害。每0.5秒施放一次。")
	gain, floored, during = damage.CooldownGain(ball, 0, 10)
	assert(near(gain, 100 * (1 / 0.9 - 1)) and near(during.gain, gain) and not during.floored,
		"a hasted description above the floor gives the unhasted interval")
	AZS_BUFFS = {}
	Emit("AZSBUFFS")
	Tip("pyroblast", string.format(pyroText, "2.3"))
	pyro = Card("pyroblast", 11366, 11, "c13:51:57", string.format(pyroText, "2"))
	gain, floored, during = damage.CooldownGain(pyro, 51, 57)
	assert(near(gain, 100 * (2.3 / (2.3 * 43 / 49) - 1)) and during.floored,
		"the same pick, offered while Icy Veins is down")
	assert(near(damage.CooldownCap(pyro, 51, 30), 100 * (1 - 0.2 / 0.7)),
		"the sheet leads over the described seconds: 71.4% at 30%, not 2.3 s's 70.2%")
	assert(near(damage.CooldownCap(pyro, 51), 100 * (1 - 0.49 * 1.4 / 2.3)),
		"without a sheet, the described 2.3 s at 51% reaches 1.4 s at 70.2%")
	assert(damage.CooldownCap({ key = "searing_pain" }, 31) == nil, "neither a sheet nor a description: no cap")
	assert(near(damage.CooldownCap({ key = "searing_pain" }, 31, 59), 100 * (1 - 0.2 / 0.41)),
		"without a description, a 59% hero reduction leaves the floor at 51.2%")
	assert(damage.CooldownCap({ key = "demonic_knowledge" }, 10, 40) == nil, "Demonic Knowledge's line has its own cap")

	-- Both haste states of one pick: the hero's from the descriptions, the other modelled.
	AZS_BUFFS = { { spell = 12472, left = 12, stacks = 1 } }
	Emit("AZSBUFFS")
	Tip("pyroblast", string.format(pyroText, "1.4"))
	local interval = Find(select(2, Card("pyroblast", 11366, 11, "c13:51:57", string.format(pyroText, "1.4"))), "cooldown")
	assert(interval.before == 2.3 and interval.after == 2 and interval.hasted.before == 1.4
		and interval.hasted.after == 1.4 and interval.hasted.key == "icy_veins",
		"image 4: 2.3 → 2 s at the descriptions' 0.1 s, and 1.4 s during Icy Veins")
	-- The description received without Icy Veins at this rank, not the hasted one divided by 0.6.
	AZS_BUFFS = {}
	Emit("AZSBUFFS")
	local coneText = "对你面前12码锥形范围内的所有敌人造成37点冰霜伤害。使目标减速60%%，持续3秒。每%s秒施放一次。"
	do
		local learned = {}
		for index, row in ipairs(AZS_SPELLS) do learned[index] = row end
		table.insert(learned, { key = "cone_of_cold", spell = 120, rank = 2 })
		Learned(learned, true)
	end
	Tip("cone_of_cold", string.format(coneText, "2.9"))
	AZS_BUFFS = { { spell = 12472, left = 12, stacks = 1 } }
	Emit("AZSBUFFS")
	Tip("cone_of_cold", string.format(coneText, "1.7"))
	local cone = Find(select(2, Card("cone_of_cold", 120, 3, "c10:0:10", string.format(coneText, "1.6"))), "cooldown")
	assert(cone.before == 2.9 and cone.after == 2.6 and cone.hasted.before == 1.7 and cone.hasted.after == 1.6,
		"Cone of Cold: 2.9 → 2.6 s as its own descriptions read, not 2.83 → 2.55 s")
	Tip("cone_of_cold", string.format(coneText, "1.4"))
	cone = Find(select(2, Card("cone_of_cold", 120, 3, "c10:0:10", string.format(coneText, "1.3"))), "cooldown")
	assert(cone.before == 2.3, "a hasted description the kept one no longer fits (a sheet change) is divided instead")
	Tip("arcane_power", "使你造成的所有伤害提高35%，持续12秒。每10.9秒施放一次。")
	local _, hastedPower = Card("arcane_power", 12042, 2, "u30:0:30", "使你造成的所有伤害提高35%，持续15.6秒。每10.9秒施放一次。")
	local cover = Find(hastedPower, "coverage")
	assert(near(cover.before, 12 / 18.2) and near(cover.after, 15.6 / 18.2)
		and cover.hasted.before == 1 and cover.hasted.after == 1,
		"Arcane Power covers 66% → 86% without Icy Veins and all of the fight with it")
	assert(Find(hastedPower, "cooldown").before == 18.2 and Find(hastedPower, "cooldown").hasted.before == 10.9,
		"10.9 / 0.6 at 0.1 s; the 10.9 s received without Icy Veins no longer fits the hasted 10.9 s")
	AZS_BUFFS = {}
	Emit("AZSBUFFS")

	-- A duration line adds damage when the damage lasts longer, not a slow's.
	plague = Card("corruption", 172, 3, "u22:0:22", string.format(corruptionText, "8.7", "1.2"))
	assert(near(damage.DurationGain(plague), 100 * (8.7 / 7.1 - 1)), "a targeted damage over time deals its total over longer")
	Tip("blizzard", string.format(blizzardText, "9", "11.2", "2.4"))
	assert(near(damage.DurationGain(Card("blizzard", 10, 5, "u40:60:100", string.format(blizzardText, "9", "14", "3"))), 25),
		"a ground spell keeps striking for longer")
	power = Card("arcane_power", 12042, 2, "u30:0:30", "使你造成的所有伤害提高35%，持续15.6秒。每10.9秒施放一次。")
	assert(damage.DurationGain(power) == nil, "a buff's duration buys coverage")
	do
		local learned = {}
		for index, row in ipairs(AZS_SPELLS) do learned[index] = row end
		table.insert(learned, { key = "frost_nova", spell = 122, rank = 1 })
		Learned(learned, true)
		local novaText = "对你周围10码范围内的所有敌人造成17点冰霜伤害。将目标定身，持续%s秒。每5.1秒施放一次。"
		Tip("frost_nova", string.format(novaText, "3"))
		assert(damage.DurationGain(Card("frost_nova", 122, 2, "u15:0:15", string.format(novaText, "3.5"))) == nil,
			"a root's seconds add no damage")
	end

	-- Soul Fire's 1 s minimum interval stops it above 20% of its 4.29 s base.
	local soulText = "对35码范围内最近的敌人造成3907点火焰伤害。每%s秒施放一次。"
	Tip("soul_fire", string.format(soulText, "1.2"))
	local soul = Card("soul_fire", 6353, 3, "c23:0:23", string.format(soulText, "1"))
	gain, floored = damage.CooldownGain(soul, 0, 23)
	assert(near(gain, 20) and floored, "the content's 1 s minimum interval")
	-- 0.1 s rounding alone is no later stop: 1.149 s reads 1.1 and 1.068 s also reads 1.1.
	Tip("fireball", "对30码范围内最近的敌人造成100点火焰伤害。每1.1秒施放一次。")
	gain, floored = damage.CooldownGain(Card("fireball", 133, 3, "c7:0:7", "对30码范围内最近的敌人造成100点火焰伤害。每1.1秒施放一次。"), 0, 7)
	assert(near(gain, 100 * (1 / 0.93 - 1)) and not floored, "a rounded offer above the prediction is not a floor")
	assert(damage.CooldownGain(Skill("pyroblast", 11366, 13, 2, "c13:57:63"), 57, 63) == nil,
		"a rank the descriptions have not reached gives no forecast")
end)()

do
	local function near(a, b) return a and math.abs(a - b) < 1e-9 end
	local gain, floored = damage.CooldownGain("searing_pain", 10, 31)
	assert(near(gain, 100 * (0.9 / 0.69 - 1)) and not floored, "a cooldown line multiplies the remaining cooldown: casts grow by its inverse")
	assert(near(damage.CooldownGain("searing_pain", 31, 47, 40), 100 * (0.69 / 0.53 - 1)), "the hero's reduction alone leaves the ratio")
	gain, floored = damage.CooldownGain("searing_pain", 60, 69, 40)
	assert(near(gain, 20) and floored, "0.4 × 0.6 = 0.24 stops at 20% of the base")
	gain, floored = damage.CooldownGain("searing_pain", 70, 77, 40)
	assert(gain == 0 and floored, "already at the floor: no gain")
	assert(near(damage.CooldownGain("searing_pain", 0, 23, 95), 0), "the hero's reduction is held to its 80% cap: 0.2 already")
	assert(damage.CooldownGain("metamorphosis", 10, 22) == nil, "a self buff's cooldown buys coverage")
	assert(damage.CooldownGain("demonic_knowledge", 10, 22) == nil, "Demonic Knowledge's line is its demons' attack interval")
	assert(damage.CooldownGain("searing_pain", nil, 22) == nil and damage.CooldownGain("searing_pain", 10, 100) == nil)
end

AZS_RequestAbilities = nil
Start("original", 0, 1)
Offer("spell", Skill("shadow_bolt", 686, 2, 4, "d65:0:65"))
Pick()
Learned({ NativeSpell(2) }, true)
assert(not progress.Live() and not progress.Enabled() and sends > 0)
print("PASS: progression native events, diagnostics-off choices, Session 033 caps, jewelry identities, history and host viewer")
