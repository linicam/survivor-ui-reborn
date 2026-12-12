-- Exercise the production history watcher before constructing its UI.
table.getn = table.getn or function(value) return #value end
local lastUpdate
local worldEvent
local historySource
function CreateFrame()
	return { RegisterEvent = function() end, SetScript = function(_, event, handler)
		if event == "OnUpdate" then lastUpdate = handler end
		if event == "OnEvent" then worldEvent = handler end
	end }
end
local file = assert(io.open("SurvivorUI/RunHistory.lua", "rb"))
historySource = file:read("*a")
file:close()
local uiStart = assert(historySource:find('local talent = CreateFrame("Frame")', 1, true))
local function LoadHistoryWatcher()
	assert((loadstring or load)(historySource:sub(1, uiStart - 1), "@SurvivorUI/RunHistory.lua"))()
	return lastUpdate
end
dofile("SurvivorUI/Format.lua")
LoadHistoryWatcher()

local function WatcherFunction(name)
	for i = 1, 50 do
		local key, value = debug.getupvalue(lastUpdate, i)
		if key == name then return value end
		if not key then break end
	end
	error("Missing watcher function: " .. name)
end

SurvivorUIDB = { historyClassKeys = true, runHistory = {} }
function GetTime() return 1000 end
time, date = os.time, os.date
local runId = "azs:r12345678"
function SurvivorUI_RebornStableRunId(candidate) return candidate or runId end
local keep, settle, endlessOf = WatcherFunction("Keep"), WatcherFunction("Settle"), WatcherFunction("EndlessOf")
local function Snapshot(id, zone)
	return { rebornRunId = id, result = "victory", zone = zone,
		hero = "Hero", time = 300, kills = 8, at = 1000 }
end

local saved = Snapshot(runId, "Arena A")
saved.build, saved.buildComplete, saved.pinned = {}, false, true
assert(keep(saved) == saved)
AZS_RUN, AZS_ZONE = { endl = 1, t = 310 }, { zname = "Arena B" }
assert(endlessOf() == saved)
saved.endless = { result = "going" }
local refresh = Snapshot(runId, "Arena B")
refresh.build, refresh.buildComplete = { { name = "Fireball" } }, true
assert(keep(refresh) == saved and #SurvivorUIDB.runHistory == 1)
assert(saved.buildComplete and saved.build[1].name == "Fireball" and saved.pinned and saved.endless)
keep(Snapshot(runId, "Arena B"))
assert(saved.build[1].name == "Fireball")
assert(settle({ runId = "azs:r12345679", result = "defeat" }) == false)

local nextRun = Snapshot("azs:r12345679", "Arena A")
assert(keep(nextRun) == nextRun and #SurvivorUIDB.runHistory == 2)
assert(endlessOf() == nil)
runId = nil
settle({ runId = nextRun.rebornRunId, result = "victory", kills = 23 })
assert(nextRun.kills == 23 and #SurvivorUIDB.runHistory == 2)
settle({ runId = "azs:r12345680", result = "victory", t = 240 })
local fromSummary = SurvivorUIDB.runHistory[1]
assert(fromSummary.rebornRunId == "azs:r12345680" and fromSummary.time == 240)
assert(fromSummary.hero == "?" and fromSummary.summaryOnly and fromSummary.buildComplete == false)
local legacy = Snapshot(nil, "Arena C")
keep(legacy)
keep(Snapshot(nil, "Arena C"))
assert(#SurvivorUIDB.runHistory == 4)
print("Run History identity and summary regression checks passed")

-- Exercise both Build List consumers with the real compatibility adapter.
-- Only the jewelry rows and inventory/tooltip APIs need host UI stand-ins.
local historyUpdate = lastUpdate
local nativeHandlers = {}
AZS = { On = function(name, handler) nativeHandlers[name] = handler end }
dofile("SurvivorUI/RebornCompat.lua")
local buildFile = assert(io.open("SurvivorUI/BuildList.lua", "rb"))
local buildSource = buildFile:read("*a")
buildFile:close()
local function ReadSection(first, nextSection, source)
	source = source or buildSource
	local start = assert(source:find(first, 1, true))
	local finish = assert(source:find(nextSection, start + 1, true))
	return source:sub(start, finish - 1)
end

local function NoOp() end
local function Color() return 1, 1, 1 end
local function FontString()
	local font = { value = "", size = 9, face = "UnitTest", flags = "OUTLINE", ClearAllPoints = NoOp,
		SetPoint = NoOp, SetTextColor = NoOp, Show = NoOp, Hide = NoOp }
	function font:SetText(value) self.value = value end
	function font:GetText() return self.value end
	function font:SetFont(face, size, flags) self.face, self.size, self.flags = face, size, flags end
	function font:GetFont() return self.face, self.size, self.flags end
	function font:SetWidth(width) self.width = width end
	function font:GetStringWidth()
		local ascii = #self.value:gsub("[\128-\255]", "")
		local glyphs = #self.value:gsub("[\128-\191]", "")
		return self.size * (ascii * 0.6 + glyphs - ascii)
	end
	return font
end
local localeFile = assert(io.open("SurvivorUI/Locale.lua", "rb"))
local localeSource = localeFile:read("*a")
localeFile:close()
assert((loadstring or load)(ReadSection("function SurvivorUI_Cut(", "-- Whether the addon", localeSource)))()
SurvivorUI_FONT = "UnitTest"
local rows = {}
local ui = { rows = rows, worn = { title = { SetText = NoOp }, SetHeight = NoOp } }
function ui.GearLine(index)
	if not rows[index] then
		rows[index] = {
			label = FontString(), tags = FontString(), icon = { SetTexture = NoOp, Show = NoOp, Hide = NoOp },
			CreateFontString = FontString,
			Show = function(row) row.shown = true end,
			Hide = function(row) row.shown = false end,
		}
	end
	return rows[index]
end
ui.GearLine(1)
local buildSetup = [[
local ui = ...
local gearLines, worn, GearLine = ui.rows, ui.worn, ui.GearLine
local GEAR_SLOTS = { {11, "Ring"} }
local GEAR_TOP, GEAR_ROW, PLAIN = 20, 18, {1, 1, 1}
local WIDTH, FONT_BUMP = 160, 0
local function Tagged(tag, value) return value .. " " .. tag end
local GEAR_PAINT = { row = {} }
local function Settings() return SurvivorUIDB end
local function ReadPiece() return {rank = 7, tags = "DMG"} end
local function PlaceGear() end
local function PaintGear() end
local function GearText(line, left, right) line.left, line.right = left, right end
local function GearWords(label, piece) return label .. "  " .. piece.rank, piece.tags end
local Quality, RarityColor = ui.Color, ui.Color
]]
ui.Color = Color
local drawGear = assert((loadstring or load)(buildSetup
	.. ReadSection("local function Letters(", "-- A spell's name fit")
	.. ReadSection("local SEPARATOR =", "-- The quality color a link")
	.. ReadSection("local JEWELRY_TAGS =", "-- For the options' preview")
	.. ReadSection("function SurvivorUI_GearSnapshot(", "-- The armor and the weapons worn")
	.. ReadSection("-- The armor and the weapons worn", "function SurvivorUI_ToggleWorn()")
	.. "return DrawGear", "@BuildList jewelry consumers"))(ui)

function SurvivorUI_T(text) return text end
function UnitName() return "Original Hero" end
function UnitClass() return "Mage", "MAGE" end
function UnitRace() return "Human" end
function getglobal(name) return _G[name] end
local meterCalls = 0
function AZS_GetMeterLoadout()
	meterCalls = meterCalls + 1
	return { runJewelry = {} }
end
local function InventoryLink(_, slot)
	if slot == 11 then return "|cffa335ee|Hitem:123:0|h[Inventory Ring]|h|r" end
end
GetInventoryItemLink = InventoryLink
AZS_RUN, AZS_ZONE = { ph = "victory", t = 600 }, { zname = "Original Arena" }
function AZS_GetPhase() return AZS_RUN.ph end
SurvivorUIDB.jewelryEmpty = false
assert(not SurvivorUI_RebornActive(), "the original Meter API alone does not detect Reborn")
drawGear()
assert(rows[1].shown and rows[1].slot == 11 and rows[1].right == "DMG",
	"original Build List must render the worn inventory ring beside an empty Meter loadout")
local originalGear = SurvivorUI_GearSnapshot()
assert(#originalGear == 1 and originalGear[1].name == "Inventory Ring")
arg1 = 0.6
historyUpdate()
local originalRun = SurvivorUIDB.runHistory[1]
assert(#SurvivorUIDB.runHistory == 5 and originalRun.rebornRunId == nil)
assert(originalRun.gear[1].item == "item:123:0" and originalRun.gear[1].name == "Inventory Ring")
assert(SurvivorUIDB.runHistory[2] == legacy and saved.pinned, "a new snapshot preserves existing history")
assert(meterCalls == 0, "original consumers must skip the Reborn Meter loadout")

-- A retained Meter loadout and an inventory ring are not current Reborn data.
AZS_RequestAbilities = NoOp
AZSGEAR = { {key = "fallback", name = "Fallback Ring", slot = "ring"} }
SurvivorUI_RebornForgetRun()
assert(SurvivorUI_RebornActive())
for _, capabilities in ipairs({ false, {}, { unknown = true }, { itemRules = {} } }) do
	AZS_GEN = capabilities or nil
	drawGear()
	local unknown, status = SurvivorUI_GearSnapshot()
	assert(not rows[1].shown and #unknown == 0 and status == "unavailable" and meterCalls == 0)
end
assert(SurvivorUI_RunJewelrySummary({ effect = "幸运+75.6% · 金币+63%" }) == "+75.6% LUCK · +63% GOLD")
assert(SurvivorUI_RunJewelrySummary({ effect = "Critical damage +245%" }) == "+245% CRIT DMG")
assert(SurvivorUI_RunJewelrySummary({ effect = "On hit, burn for 40%" }) == "On hit, burn for 40%")
local tip = {}
GameTooltip = {
	SetText = function(_, value) tip[1] = value end,
	AddLine = function(_, value) tip[2] = value end,
	Show = NoOp,
}
SurvivorUI_ShowRunJewelryTooltip({ name = "Full item name", effect = "Luck +75.6%\nSpecial effect" })
assert(tip[1] == "Full item name" and tip[2] == "Luck +75.6%\nSpecial effect")

local charFile = assert(io.open("SurvivorUI/CharacterPane.lua", "rb"))
local character = charFile:read("*a")
charFile:close()
local statsStart = assert(character:find("local function Pct(value)", 1, true))
local statsEnd = assert(character:find("local function ReadsAtMostZero", statsStart, true))
local statValue, sections = assert((loadstring or load)(character:sub(statsStart, statsEnd - 1)
	.. "return StatValue, SECTIONS", "@CharacterPane stat readers"))()
assert(statValue(sections[1].rows[1], { crit = 0 }) == "0.0%")
assert(statValue(sections[1].rows[2], {}) == "-")
assert(statValue(sections[1].rows[3], { dmg = 1.25 }) == "+25%")
assert(statValue(sections[1].rows[4], { cd = 0.85 }) == "+15%")
local contribution, rest = SurvivorUI_StatGear("Damage", { dmg = 1.5, gdmg = 0.2 })
assert(contribution == "+20%" and rest == nil)
assert(SurvivorUI_StatGear("Damage", { dmg = 1.5 }) == nil)
assert(SurvivorUI_StatGear("Damage", { dmg = 1.5, gdmg = 0 }) == "+0%")
contribution, rest = SurvivorUI_StatGear("Damage", { dmg = 1.5, gdmg = 0.2 }, false)
assert(contribution == "+20%" and rest == "+30%")
-- Multi-Strike (the game's 0.8.17), beside Echo in the same units, with its gear share.
assert(sections[1].rows[6][1] == "Multi-Strike" and statValue(sections[1].rows[6], { multi = 1.5 }) == "150%")
assert(SurvivorUI_StatGear("Multi-Strike", { multi = 1.5, gmulti = 0.4 }, true) == "+40%")
do
	-- Shown only once a hero has some, whatever "Hide the numbers at 0" says;
	-- while arranging it shows, to be hidden for good.
	local visible = assert((loadstring or load)([[
local section, ReadsAtMostZero = ...
local function Ordered() return { section } end
local function Hidden() return false end
]] .. character:sub(assert(character:find("local function Visible(", 1, true)),
		assert(character:find("-- A panel sized by its corner", 1, true)) - 1) .. "return Visible", "@CharacterPane Visible"))(
		{ title = "Offense", rows = { sections[1].rows[5], sections[1].rows[6] } }, function() return false end)
	SurvivorUIDB.statsHideZero = false
	local _, shown, counts = visible({ echo = 0.2 })
	assert(table.getn(shown[1]) == 1 and shown[1][1][1] == "Echo" and counts.fullRows == 1)
	_, shown, counts = visible({ echo = 0.2, multi = 0.3 })
	assert(table.getn(shown[1]) == 2 and counts.fullRows == 2)
	_, shown = visible({ echo = 0.2 }, true)
	assert(table.getn(shown[1]) == 2)
	SurvivorUIDB.statsHideZero = nil
end

AZS_GEN = { itemRules = {} }
AZS_ZONE = { run = "azs:r56781234" }
nativeHandlers.AZSZONE()
nativeHandlers.AZSRUN()
AZS_GEAR = { { slot = "ring", bonus = "accuria", name = "Native Ring", rarity = 4, text = "Damage +296.2%" } }
nativeHandlers.AZSGEAR()
drawGear()
assert(rows[1].label:GetText() == "Native Ring" and rows[1].tags:GetText() == "+296.2% DMG")
local gear, gearStatus = SurvivorUI_GearSnapshot()
assert(gearStatus == "observed" and gear[1].effect == AZS_GEAR[1].text and not gear[1].item)
do
	local historyUI = { measure = FontString(), gear = {}, gearTitle = FontString() }
	local function Texture()
		return { SetWidth = NoOp, SetHeight = NoOp, SetPoint = NoOp, SetTexCoord = NoOp,
			SetAllPoints = NoOp, SetVertexColor = NoOp, SetTexture = function(t, value) t.texture = value end }
	end
	function historyUI.Frame()
		return { SetWidth = NoOp, SetHeight = NoOp, EnableMouse = NoOp, CreateTexture = Texture,
			SetScript = function(frame, name, handler) frame[name] = handler end }
	end
	historyUI.Font, historyUI.Texture, historyUI.NoOp = FontString, Texture, NoOp
	local historyDraw = assert((loadstring or load)([[
local buildBox = ...
local CreateFrame, Font, Flat = buildBox.Frame, buildBox.Font, buildBox.Texture
local Edges, Tint, Aside, At, HideAll = buildBox.NoOp, buildBox.NoOp, buildBox.NoOp, buildBox.NoOp, buildBox.NoOp
local GEAR_ROW, INNER, FONT_BUMP, GEAR_TOP = 18, 220, 0, 20
local WHITE, GEAR_SLOT_NAMES = { 1, 1, 1 }, {}
]] .. ReadSection("local function GearLine(", "-- An icon of the armor", historySource)
	.. ReadSection("local function GearLines(", "local function DrawBuild", historySource)
	.. "gearDraw.DrawArmor = function() end\nreturn function(run)\n"
	.. ReadSection("\t-- The jewelry, a line a slot.", "-- The damage by source", historySource)
	, "@RunHistory jewelry rows"))(historyUI)
	local step = 2
	function SurvivorUI_PieceTextStep() return step end
	for _, case in ipairs({
		{ "Ring", "Damage +296.2%\nOn hit, burn for 40%" },
		{ "南海海藻坠饰南海海藻坠饰", "幸运+75.6% · 金币+63%\n命中时触发额外效果" },
	}) do
		AZS_GEAR = { { slot = "ring", bonus = "accuria", name = case[1], text = case[2], amount = 296 } }
		nativeHandlers.AZSGEAR()
		drawGear()
		local withoutIcon = rows[1].tagText
		AZS_GEAR[1].icon = "INV_Jewelry_Ring_41"
		nativeHandlers.AZSGEAR()
		drawGear()
		assert(rows[1].tagText ~= withoutIcon and rows[1].tags:GetText() ~= "")
		assert(rows[1].label:GetStringWidth() + rows[1].tags:GetStringWidth() <= 160 - 8 - 10 - 18)
		assert(not rows[1].tags:GetText():find("296", 1, true) or rows[1].tags:GetText():find("+296.2%", 1, true))
		local snapshot, status = SurvivorUI_GearSnapshot()
		historyDraw({ gear = snapshot, gearStatus = status })
		local row = historyUI.gear[1]
		assert(row.icon.texture and row.label:GetStringWidth() <= row.label.width and row.tags:GetStringWidth() <= row.tags.width)
		assert(row.runJewelry.tags == SurvivorUI_RunJewelrySummary(rows[1].rebornItem))
		_G.this = row
		row.OnEnter()
		assert(tip[1] == case[1] and tip[2] == case[2], "historical hover keeps the full native text")
	end
	SurvivorUI_PieceTextStep = nil
	print("Live and historical jewelry production rows fit icons and scaled enUS/zhCN text")
end
local armor, armorSet, armorStatus = SurvivorUI_ArmorSnapshot()
assert(#armor == 0 and armorStatus == "unavailable")
AZS_ARMOR = { { slot = 8, name = "Native Worn Weapon", rarity = 4 } }
nativeHandlers.AZSARMOR()
armor, armorSet, armorStatus = SurvivorUI_ArmorSnapshot()
assert(armor[1].name == "Native Worn Weapon" and not armorSet and armorStatus == "partial")
AZS_END_LOOT = { { name = "Final reward", rarity = 3 } }
nativeHandlers.AZSENDLOOT()
local loot, lootStatus = SurvivorUI_RebornFinalLootSnapshot()
assert(#loot == 0 and lootStatus == "unavailable")
AZS_END = { result = "victory", t = 600 }
nativeHandlers.AZSEND()
loot, lootStatus = SurvivorUI_RebornFinalLootSnapshot()
assert(loot[1].name == "Final reward" and lootStatus == "observed" and not loot[1].item)

local completed = Snapshot(AZS_ZONE.run, "Reborn Arena")
completed.gearStatus, completed.armorStatus, completed.lootStatus = "unavailable", "unavailable", "unavailable"
assert(keep(completed) == completed)
local late = Snapshot(AZS_ZONE.run, "Reborn Arena")
late.gear, late.gearStatus, late.armor, late.armorStatus, late.loot, late.lootStatus = gear, gearStatus, armor, armorStatus, loot, lootStatus
assert(keep(late) == completed and completed.gear[1].effect == gear[1].effect and completed.loot[1].name == loot[1].name)
local another = Snapshot(AZS_ZONE.run, "Reborn Arena")
another.gear, another.gearStatus = { { effect = "Damage +900%" } }, "observed"
assert(keep(another) == completed and completed.gear == gear, "Keep does not replace an observed snapshot")
local older = Snapshot("azs:r56781235", "Reborn Arena")
older.gear = { { label = "Preserved historic row" } }
keep(older)
local replay = Snapshot(older.rebornRunId, older.zone)
replay.gear, replay.gearStatus = gear, gearStatus
assert(keep(replay) == older and not older.gearStatus and older.gear[1].label == "Preserved historic row")

do
	local update = LoadHistoryWatcher()
	local world = worldEvent
	local a, b = "azs:r00100001", "azs:r00100002"
	local party, down
	function SurvivorUI_InParty() return party end
	function SurvivorUI_IsDown() return down end
	function AZS_GetRunSummary() return AZS_END end
	function GetZoneText() return "Zone" end
	function UnitName() return "Test Hero" end
	local function Tick() arg1 = 0.6; update() end
	local function Phase(phase, endless)
		AZS_RUN = { ph = phase, t = endless and 1210 or 1200, endless = endless and 1 or 0 }
		nativeHandlers.AZSRUN()
	end
	local function Zone(id, phase)
		AZS_ZONE = { run = id, zname = "Test Zone", hub = not id and 1 or 0 }
		nativeHandlers.AZSZONE()
		if phase then Phase(phase) end
	end
	local function Gear(name, effect)
		AZS_GEAR = name and { { slot = "ring", bonus = "accuria", name = name, amount = 296, text = effect } } or {}
		nativeHandlers.AZSGEAR()
	end
	local function Armor(name)
		AZS_ARMOR = { { slot = 8, name = name } }
		nativeHandlers.AZSARMOR()
	end
	local function Loot(name)
		AZS_END_LOOT = name and { { name = name, rarity = 4 } } or {}
		nativeHandlers.AZSENDLOOT()
	end
	local function Summary(result, seconds, id)
		AZS_END = { result = result, t = seconds, kills = seconds, runId = id,
			dealt = 9765, dmg = 50, caches = 7, chests = 1, txp = 13 }
		AZS_END_UPDATED = 1000 -- Deliberately the same stamp for adjacent notices.
		nativeHandlers.AZSEND()
	end
	local function Reset()
		party, down = nil, nil
		SurvivorUIDB.runHistory = {}
		SurvivorUI_RebornForgetRun()
		update = LoadHistoryWatcher()
		Zone(a, "playing")
	end
	local function First() return SurvivorUIDB.runHistory[1] end
	Reset()
	Gear("Initial", "Damage +100%")
	Armor("Initial armor")
	Phase("victory")
	Tick()
	assert(First().gearStatus == "observed" and First().gear[1].name == "Initial")
	Gear("Final", "Damage +296.2%")
	Armor("Final armor")
	Summary("victory", 1200)
	-- Production replaces these tables. Mutating the mocks also verifies the
	-- event copy survives clients or test hosts that reuse their references.
	AZS_GEAR[1].text, AZS_ARMOR[1].name, AZS_END.kills = "Damage +900%", "Unobserved", 99999
	Tick()
	local campaign = First()
	assert(campaign.gear[1].effect == "Damage +296.2%", "settlement refreshes an already observed end-phase snapshot")
	assert(campaign.armor[1].name == "Final armor" and campaign.kills == 1200)
	assert(campaign.dealt == 9765 and campaign.caches == 7 and campaign.talentXp == 13)
	Loot("Delayed paired reward")
	Tick()
	assert(campaign.lootStatus == "unavailable", "an orphan sidecar cannot settle a run")
	Gear("Later duplicate", "Damage +400%")
	Summary("victory", 1200)
	Tick()
	assert(campaign.gear[1].name == "Final" and campaign.loot[1].name == "Delayed paired reward")
	Loot("Conflicting reward")
	Summary("victory", 1201)
	Tick()
	assert(campaign.time == 1200 and campaign.loot[1].name == "Delayed paired reward")
	update = LoadHistoryWatcher() -- New addon state on the end screen, existing SavedVariables.
	SurvivorUI_RebornForgetRun()
	Zone(a, "victory")
	Gear("Fresh reload snapshot", "Damage +40%")
	Summary("victory", 1200)
	Tick()
	assert(#SurvivorUIDB.runHistory == 1 and First() == campaign and campaign.gear[1].name == "Final")

	Reset()
	Gear("Old", "Damage +100%")
	Phase("victory")
	Tick()
	Gear()
	Loot()
	Summary("victory", 1200)
	Tick()
	assert(First().gearStatus == "observed" and #First().gear == 0 and First().lootStatus == "observed" and #First().loot == 0)
	Reset()
	Gear("Old", "Damage +100%")
	Phase("victory")
	Tick()
	Gear("Partial", nil)
	Summary("victory", 1200)
	Tick()
	assert(First().gear[1].name == "Partial" and First().gearStatus == "partial")
	AZS_GEAR[1].text = "Damage +70%"
	nativeHandlers.AZSGEAR()
	Summary("victory", 1200)
	Tick()
	assert(First().gear[1].effect == "Damage +70%" and First().gearStatus == "observed")

	Reset()
	Gear("Campaign ring", "Damage +100%")
	Armor("Campaign armor")
	Loot("Campaign reward")
	Summary("victory", 1200) -- Native end arrives before the terminal phase.
	Phase("victory")
	Phase("playing", true) -- Continuation before the history watcher polls.
	assert(SurvivorUI_RebornEquipmentObservations().jewelry == nil)
	Loot("Rejected late Campaign reward")
	Summary("victory", 1200)
	Gear("Endless ring", "Damage +200%")
	Armor("Endless armor")
	Loot("Endless reward")
	Summary("defeat", 1210)
	Phase("dead", true)
	Tick()
	campaign = First()
	assert(campaign.result == "victory" and campaign.gear[1].name == "Campaign ring")
	assert(campaign.armor[1].name == "Campaign armor" and campaign.loot[1].name == "Campaign reward")
	assert(campaign.endless.gear[1].name == "Endless ring" and campaign.endless.armor[1].name == "Endless armor")
	assert(campaign.endless.loot[1].name == "Endless reward" and campaign.endless.result == "dead")
	Gear("Delayed Endless", "Damage +55%")
	Summary("defeat", 1210)
	Tick()
	assert(#SurvivorUIDB.runHistory == 1 and campaign.gear[1].name == "Campaign ring" and campaign.endless.gear[1].name == "Endless ring")

	Reset()
	Gear("Outgoing", "Damage +100%")
	Phase("victory")
	Tick()
	Gear("Outgoing final", "Damage +150%")
	Summary("victory", 1200)
	Zone(b)
	Tick() -- Old terminal AZS_RUN remains until the current AZSRUN.
	assert(First().rebornRunId == a and First().gear[1].name == "Outgoing final" and #SurvivorUIDB.runHistory == 1)
	Phase("playing")
	Gear("Incoming", "Damage +200%")
	Loot("Unpaired loot")
	Summary("victory", 1200, a)
	Phase("dead")
	Summary("defeat", 1211, b)
	Tick()
	assert(First().rebornRunId == b and First().gear[1].name == "Incoming" and First().lootStatus == "unavailable")
	assert(SurvivorUIDB.runHistory[2].gear[1].name == "Outgoing final")

	Reset()
	Gear("Before Hub", "Damage +100%")
	Loot("Before Hub reward")
	Summary("left", 1190)
	_G.event = "PLAYER_LEAVING_WORLD"
	world()
	_G.event = "PLAYER_ENTERING_WORLD"
	world()
	Zone(nil, "ready")
	Gear("Stale after Hub", "Damage +900%")
	Summary("left", 1191)
	Tick()
	assert(First().result == "left" and First().gear[1].name == "Before Hub" and First().loot[1].name == "Before Hub reward")
	assert(not SurvivorUI_RebornEquipmentObservations())

	Reset()
	party, down = true, true
	Phase("dead")
	Summary("defeat", 1180)
	Tick()
	assert(not First())
	down = false
	Phase("playing")
	Summary("defeat", 1180)
	Tick()
	assert(not First(), "revival drops the temporary defeat")
	Gear("Co-op final", "Luck +75.6%")
	Summary("victory", 1200)
	Tick()
	assert(not First(), "early co-op end waits for the phase")
	Phase("victory")
	Tick()
	assert(First().gear[1].name == "Co-op final")

	-- Reborn 0.8.6+: a finale wipe sends AZSEND with bosswipe=1, then Restart Boss continues the same run.
	local function Wipe(seconds)
		Summary("defeat", seconds)
		AZS_END.bosswipe, AZS_END.restartboss = 1, 1
		nativeHandlers.AZSEND()
	end
	Reset()
	Gear("Before the wipe", "Damage +100%")
	Wipe(900)
	Phase("dead")
	Tick()
	assert(First().result == "dead" and First().rebornWipe and #SurvivorUIDB.runHistory == 1)
	Phase("playing")
	Tick()
	Wipe(960)
	Tick()
	assert(First().result == "dead" and First().time == 960 and #SurvivorUIDB.runHistory == 1, "a second wipe replaces the first")
	Phase("playing")
	Tick()
	Gear("Restarted boss", "Damage +150%")
	Summary("victory", 1020)
	Phase("victory")
	Tick()
	assert(#SurvivorUIDB.runHistory == 1 and First().result == "victory" and not First().rebornWipe,
		"the restarted boss's victory replaces the wipe")
	assert(First().time == 1020 and First().gear[1].name == "Restarted boss")
	Reset()
	Wipe(900)
	Phase("dead")
	Tick()
	Zone(b, "playing")
	Tick()
	assert(SurvivorUIDB.runHistory[1].rebornRunId == a and SurvivorUIDB.runHistory[1].result == "dead",
		"returning to the menu after a wipe keeps it as the run's death")
	print("Run History native event order, final freshness, mode and world isolation passed")
end

-- Reserve room for the count even beside a long localized name and icon.
AZS_ZONE = { run = "azs:r00000007" }
AZS_RUN = { ph = "playing" }
nativeHandlers.AZSZONE()
nativeHandlers.AZSRUN()
AZS_GEAR = { { slot = "ring", bonus = "accuria", name = "埃库利亚指环的长名称用于测试换行",
	icon = "INV_Jewelry_Ring_15", text = "伤害+296.2% · 幸运+75.6%", amount = 296 } }
nativeHandlers.AZSGEAR()
SurvivorUI_RebornProgression = {
	Live = function() return "live" end,
	JewelryCount = function(_, snapshot)
		if snapshot == "live" then return 2, true end
		if snapshot == "historical" then return 1, false end
	end,
	EnhancementText = function(count, complete) return tostring(count)..":"..tostring(complete) end,
}
drawGear()
assert(rows[1].enhancements:GetText() == "+2")
assert(rows[1].label:GetStringWidth() + rows[1].tags:GetStringWidth() <= 160 - 8 - 10 - 18 - rows[1].countSpace)
local historic = SurvivorUI_GearSnapshot(SurvivorUI_RebornEquipmentObservations(), "historical")
assert(historic[1].enhancements == 1 and historic[1].enhancementsComplete == false)
assert(historic[1].effect == "伤害+296.2% · 幸运+75.6%")
local tipLines = {}
GameTooltip.AddLine = function(_, value) tipLines[#tipLines + 1] = value end
SurvivorUI_ShowRunJewelryTooltip(historic[1])
assert(tipLines[1] == historic[1].effect and tipLines[2] == "1:false")
SurvivorUI_RebornProgression = nil

AZS_RequestAbilities, GetInventoryItemLink = nil, nil
assert(not SurvivorUI_RebornActive())
drawGear()
assert(not rows[1].shown and SurvivorUI_GearSnapshot()[1].empty)
print("Original and Reborn jewelry rendering, snapshots and Run History capture passed")

-- Reborn 0.8.6 lets deep Endless totals pass a trillion: the shared abbreviation keeps them short.
do
	local file = assert(io.open("SurvivorUI/SurvivorUI.lua", "rb"))
	local source = file:read("*a")
	file:close()
	local chunk = assert(source:match("(local SIZES = %b{}.-\nfunction SurvivorUI_Abbrev.-\nend)"))
	assert((loadstring or load)(chunk))()
	assert(SurvivorUI_Abbrev(1.234e12) == "1.23T" and SurvivorUI_Abbrev("1234567890123456") == "1.23Qa")
	assert(SurvivorUI_Abbrev(9.87e18) == "9.87Qi" and SurvivorUI_Abbrev(999960) == "1M")
	print("Run History totals above a trillion stay abbreviated")
end

-- The range ring's reach on Reborn comes from the spell's description: the client's tooltip
-- is the classic spell's. Reborn's list carries no racial, so its last spell counts too.
do
	local chunk = "local Reach, Slot, SpellName, Field\n"
		.. ReadSection("-- A spell's reach now, in yards.", "function SurvivorUI_LongestReach()")
		.. "\nreturn function(reach, slot, name, field) Reach, Slot, SpellName, Field = reach, slot, name, field end"
	local wire = (loadstring or load)(chunk)()
	local scanned = {}
	wire(function(slot) scanned[slot] = true return "35 yd" end, function(index) return index end,
		function(key) return key end, function(entry, name) return entry[name] end)
	local active, spells, tips = SurvivorUI_RebornActive, AZS_SPELLS, AZS_SPELLTIPS
	SurvivorUI_RebornActive = function() return true end
	AZS_SPELLS = { { key = "fireball", rank = 3 }, { key = "arcane_explosion", rank = 2 }, { key = "ice_barrier", rank = 1 } }
	AZS_SPELLTIPS = {
		fireball = "对30码范围内最近的敌人造成92点火焰伤害。每1.1秒施放一次。",
		arcane_explosion = "对你周围13码范围内的所有敌人造成33点奥术伤害。每1.1秒施放一次。",
		ice_barrier = "吸收相当于你最大生命值50%的伤害。护盾破碎后立即重新施放。每6.6秒施放一次。",
	}
	local held, yards = SurvivorUI_SpellReach("fireball")
	assert(held and yards == 30 and not scanned[1], "Reborn's 30 yd, not the classic tooltip's 35")
	held, yards = SurvivorUI_SpellReach("arcane_explosion")
	assert(held and yards == 13, "an area card's widening is in the description")
	held, yards = SurvivorUI_SpellReach("ice_barrier")
	assert(held and yards == 35 and scanned[3], "the last spell is held on Reborn; a shield names no yards")
	SurvivorUI_RebornActive = function() return false end
	held, yards = SurvivorUI_SpellReach("fireball")
	assert(held and yards == 35, "the original game reads its tooltip")
	assert(not SurvivorUI_SpellReach("ice_barrier"), "the original game's last spell is its racial")
	SurvivorUI_RebornActive, AZS_SPELLS, AZS_SPELLTIPS = active, spells, tips
	print("Reborn spell reaches come from their descriptions")
end

-- The minimap's Spell effects switch: Reborn's own limit (azsCombatFxLimit "4" is Off),
-- the client's noSpellEffects only on the original game.
do
	local file = assert(io.open("SurvivorUI/MinimapButton.lua", "rb"))
	local source = file:read("*a")
	file:close()
	local function Between(first, nextSection)
		local start = assert(source:find(first, 1, true))
		return source:sub(start, assert(source:find(nextSection, start + 1, true)) - 1)
	end
	local chunk = Between("local function FxLimit()", "-- The sound effects' volume")
		.. Between("-- Hidden, the limit it had is kept", "-- Muted, the volume it had")
		.. "\nreturn EffectsOn, FlipEffects"
	local EffectsOn, FlipEffects = (loadstring or load)(chunk)()
	local cvars = { azsCombatFxLimit = "3.00", noSpellEffects = "0" }
	local getCVar, setCVar, db = GetCVar, SetCVar, SurvivorUIDB
	GetCVar = function(name)
		if cvars[name] == nil then error("Couldn't find CVar named '" .. name .. "'") end
		return cvars[name]
	end
	SetCVar = function(name, value) cvars[name] = value end
	SurvivorUIDB = {}
	assert(EffectsOn(), "Low is shown")
	FlipEffects()
	assert(cvars.azsCombatFxLimit == "4" and not EffectsOn() and cvars.noSpellEffects == "0", "hidden: the native's Off")
	FlipEffects()
	assert(cvars.azsCombatFxLimit == "3.00" and EffectsOn(), "back to the limit it had")
	cvars.azsCombatFxLimit = "4"
	FlipEffects()
	assert(cvars.azsCombatFxLimit == "5", "Off set in the native's own options comes back as Auto")
	cvars.azsCombatFxLimit = nil
	FlipEffects()
	assert(cvars.noSpellEffects == "1" and not EffectsOn(), "the original game keeps its CVar")
	GetCVar, SetCVar, SurvivorUIDB = getCVar, setCVar, db
	print("The Spell effects switch drives Reborn's own limit")
end

-- The action buttons' cooldowns on Reborn follow its spell line, not the client's stock spell: the
-- user's capture showed Cone of Cold sweeping its classic 10 s (4.9 s left) at a 1.7 s recast.
do
	local file = assert(io.open("SurvivorUI/SurvivorUI.lua", "rb"))
	local source = file:read("*a")
	file:close()
	local chunk = assert(source:match("\n(do\n\t%-%- By spell key.-\nend)\n"))
	assert((loadstring or load)(chunk))()
	local active, savedSpells, savedAt, savedRun = SurvivorUI_RebornActive, AZS_SPELLS, AZS_SPELLS_AT, AZS_RUN
	AZS_RUN = { ph = "choosing" }
	local function Button(name) return { GetName = function() return name end } end
	local function Near(a, b) return a and math.abs(a - b) < 1e-6 end
	SurvivorUI_RebornActive = function() return true end
	AZS_SPELLS = { { key = "frostbolt", cd = 0, cdmax = 0.9 }, { key = "cone_of_cold", cd = 1.2, cdmax = 1.7 } }
	AZS_SPELLS_AT = 100
	local start, duration, enable = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 100.5)
	assert(Near(start, 99.5) and duration == 1.7 and enable == 1,
		"Cone of Cold: 0.7 s left of its 1.7 s, counted from the line")
	start, duration, enable = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 101.3)
	assert(start == 0 and duration == 0 and enable == 0, "out of play, past its cd the sweep clears")
	start = SurvivorUI_RebornActionCooldown(Button("ActionButton1"), 100.5)
	assert(start == 0, "a ready spell clears a client sweep (no global cooldown flicker)")
	-- The user's Immolate at 1.4 s read 0.6 or 1.2: the line comes about once a second, and the
	-- spell recast between lines while the button sat ready. Sessions 076-078 recast it every 1.5 s.
	AZS_RUN = { ph = "playing" }
	AZS_SPELLS[2] = { key = "immolate", cd = 0.6, cdmax = 1.4 }
	local change
	start, duration, enable, change = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 101)
	assert(Near(start, 100.6) and duration == 1.4 and enable == 1 and Near(change, 102),
		"before a period is measured, the next cycle follows cdmax: 1.0 s left at 101")
	AZS_SPELLS[2], AZS_SPELLS_AT = { key = "immolate", cd = 1.1, cdmax = 1.4 }, 101
	start = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 101)
	assert(Near(start, 100.7), "the line's own cast, 1.5 s after the last")
	start, duration, enable, change = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 102.15)
	assert(start == 0 and enable == 0 and Near(change, 102.2), "the step between cooldown and recast reads ready")
	start, duration = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 102.5)
	assert(Near(start, 102.2) and duration == 1.4, "the next cycle starts a measured 1.5 s after the line's cast")
	assert(SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 103.1) == 0, "a line over 2 s old runs out")
	assert(SurvivorUI_RebornActionCooldown(Button("ActionButton1"), 101) == 0, "a ready line stays ready")
	AZS_RUN.ph = "choosing"
	assert(SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 102.5) == 0, "a card choice pauses the schedule")
	AZS_RUN.ph = "playing"
	AZS_SPELLS[2], AZS_SPELLS_AT = { key = "immolate", cd = 0.8, cdmax = 1.2 }, 102
	start, duration = SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 103.3)
	assert(Near(start, 102.8) and duration == 1.2, "a new cdmax measures its period afresh")
	assert(SurvivorUI_RebornActionCooldown(Button("ActionButton3"), 100.5) == nil
		and SurvivorUI_RebornActionCooldown(Button("BonusActionButton2"), 100.5) == nil,
		"a button without a Reborn spell keeps the client's cooldown")
	SurvivorUI_RebornActive = function() return false end
	assert(SurvivorUI_RebornActionCooldown(Button("ActionButton2"), 100.5) == nil, "the original game keeps the client's")
	SurvivorUI_RebornActive, AZS_SPELLS, AZS_SPELLS_AT, AZS_RUN = active, savedSpells, savedAt, savedRun
	print("Reborn spell cooldowns drive the action buttons")
end

-- Reborn 0.8.11 renames five spells and respells Soul Fire; the build list names them as the game
-- does, and the meter and run panel find each one's key from that name.
do
	local chunk = ReadSection("local NAMES = {", "-- For the hourglass")
	local SpellName = (loadstring or load)(chunk .. "\nreturn SpellName")()
	local renamed = { judgement = "Judgement of Light", frost_trap = "Freezing Trap", aspect_of_the_turtle = "Deterrence",
		soul_fire = "Soul Fire", swipe = "Swipe (Bear)", mangle = "Mangle (Bear)" }
	for _, path in ipairs({ "SurvivorUI/Meter.lua", "SurvivorUI/RunPanel.lua" }) do
		local file = assert(io.open(path, "rb"))
		local keys = (loadstring or load)("return " .. assert(file:read("*a"):match("local SPELL_KEYS = (%b{})")))()
		file:close()
		for key, name in pairs(renamed) do
			assert(SpellName(key) == name, key .. " is " .. SpellName(key))
			local lower = string.lower(name)
			local found = keys[lower] or string.gsub(string.gsub(lower, "[^%a ]", ""), " ", "_")
			assert(found == key, path .. " finds " .. found .. " for " .. name)
		end
	end
	print("Reborn 0.8.11 spell names map to their keys")
end
