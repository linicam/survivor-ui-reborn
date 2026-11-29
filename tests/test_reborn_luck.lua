-- Reborn Luck odds: the 0.8.3 rarity weights for spell cards, rings and
-- trinkets, and no amulet or hoard odds, on the XP bar, its Luck card and the
-- Guide's Luck page, with their layout in enUS and zhCN at a normal and a
-- larger font. Run: lua tests/test_reborn_luck.lua
local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		print("PASS " .. name)
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail and (": " .. detail) or ""))
	end
end
local function near(name, got, want)
	check(name, got and math.abs(got - want) < 1e-9, "got=" .. tostring(got) .. " want=" .. tostring(want))
end

local Scene = dofile("tests/luck_card_scene.lua")
local GuideScene = dofile("tests/guide_luck_scene.lua")

-- cards.toml (0.8.3): 60 : 25x : 10x^2 : 4x^3 : x^4, x = 1 + luck + min(level/100, 0.3).
local function Expected(x)
	local weights = { 60, 25 * x, 10 * x ^ 2, 4 * x ^ 3, x ^ 4 }
	local total = weights[1] + weights[2] + weights[3] + weights[4] + weights[5]
	for index = 1, 5 do weights[index] = weights[index] / total end
	return weights
end

local scene = Scene({ reborn = true, luck = 1.09, level = 30 })
local odds = SurvivorUI_CardOdds(30, 1.09)
check("reborn odds: available", odds ~= nil)
local want = Expected(2.39)
for index = 1, 5 do near("reborn odds: rarity " .. index, odds and odds[index], want[index]) end
near("reborn odds: the level bonus stops at 30%", SurvivorUI_CardOdds(45, 0)[5], Expected(1.3)[5])
near("reborn odds: no luck at level 1", SurvivorUI_CardOdds(1, 0)[1], Expected(1.01)[1])

scene.Update()
check("reborn bar: odds beside the bar for spells and jewelry", scene.sides[1]:IsShown())
check("reborn bar: no amulet odds beside the bar", not scene.sides[2]:IsShown())
check("reborn bar: the side title fits its 90-unit side", scene.sides[1].head:GetStringWidth() <= scene.sides[1]:GetWidth(),
	tostring(scene.sides[1].head:GetStringWidth()))
local large = Scene({ reborn = true, bump = 2 })
large.Update()
check("reborn bar: the side title fits at a larger font", large.sides[1].head:GetStringWidth() <= large.sides[1]:GetWidth(),
	tostring(large.sides[1].head:GetStringWidth()))

local card = scene.card
scene.HoverBar()
check("reborn card: shown", card:IsShown())
check("reborn card: single column width", card:GetWidth() >= 210 and card:GetWidth() < 330, tostring(card:GetWidth()))
check("reborn card: the title fits", card.title:GetStringWidth() + 20 <= card:GetWidth())
check("reborn card: spell, ring and trinket column", card.heads[1]:IsShown() and card.rows[5].cells[1].text:IsShown())
check("reborn card: legendary share", card.rows[5].cells[1].text:GetText() == string.format("%.1f%%", want[5] * 100),
	tostring(card.rows[5].cells[1].text:GetText()))
check("reborn card: no amulet column", not card.heads[2]:IsShown() and not card.rows[5].cells[2].bar:IsShown())
check("reborn card: no luck sources from the original game", not card.sourceHead:IsShown() and not card.sources[1]:IsShown())
check("reborn card: no hoard bonus", not card.hoard:IsShown() and not card.amulets:IsShown())
check("reborn card: three-card legendary", card.three:IsShown())
check("reborn card: version note", card.reborn:IsShown() and string.find(card.reborn:GetText(), "0.8.3", 1, true) ~= nil)
local _, noteBottom = scene.frames.Rect(card.reborn)
local _, cardBottom = scene.frames.Rect(card)
check("reborn card: note inside the card", noteBottom and cardBottom and noteBottom >= cardBottom + 4,
	tostring(noteBottom) .. " vs " .. tostring(cardBottom))
scene.HoverSide(2)
check("reborn card: an amulet hover still shows one column", not card.heads[2]:IsShown() and card.reborn:IsShown())

local original = Scene({ reborn = false, luck = 0.2, level = 10 })
original.Update()
check("original bar: both sides", original.sides[1]:IsShown() and original.sides[2]:IsShown())
local originalCard = original.card
original.HoverBar()
check("original card: two columns", originalCard:GetWidth() == 330 and originalCard.heads[2]:IsShown())
check("original card: amulets roll with half again", originalCard.rows[5].cells[2].text:GetText()
	== string.format("%.1f%%", Expected(1 + 0.2 + 0.1 + 0.5)[5] * 100))
check("original card: sources and hoards", originalCard.sourceHead:IsShown() and originalCard.hoard:IsShown())
check("original card: no Reborn note", not originalCard.reborn:IsShown())

-- The first shown region under `root` outside `box` (default: root), as laid
-- out; `across` checks the width only.
local function Outside(frames, root, box, across)
	local left, bottom, right, top = frames.Rect(box or root)
	for _, item in ipairs(frames.Dump(root)) do
		local x, y = left + item.x, top - item.y
		if x < left - 0.5 or x + item.w > right + 0.5 or not across and (y > top + 0.5 or y - item.h < bottom - 0.5) then
			return item.text or item.kind
		end
	end
end
local function Texts(frames, root)
	local all = {}
	for _, item in ipairs(frames.Dump(root)) do table.insert(all, item.text or "") end
	return table.concat(all, "\n")
end

local REBORN_NOTE = "Reborn 0.8.3: upgrade, ring and trinket cards; new spells roll one rarity lower. Amulets have fixed rarities; a hoard's bonus is excluded. Luck's effect on gear drops is not established."
check("reborn bar: the side odds carry the Legendary chance, so the center shows the character's Luck alone",
	scene.panel.luck:GetText() == "|cff59e68cLuck +109%|r", scene.panel.luck:GetText())

check("reborn card: the level's part named apart", card.title:GetText() == "Luck 109% + level 30% (Lv. 30)", card.title:GetText())
check("reborn card: the shared scope note", card.reborn:GetText() == REBORN_NOTE)
check("reborn bar: the side named as the card's column", scene.sides[1].head:GetText() == "SPELLS, RINGS, TRINKETS")
check("original bar: the hero's and the level's Luck summed", original.panel.luck:GetText() == "|cff59e68cLuck +30%|r",
	original.panel.luck:GetText())

dofile("SurvivorUI/Locale_zh.lua")
for _, locale in ipairs({ "enUS", "zhCN" }) do
	for _, bump in ipairs({ 0, 2 }) do
		local label = locale .. " +" .. bump
		local luck = Scene({ reborn = true, locale = locale, bump = bump })
		luck.Update()
		luck.HoverBar()
		check(label .. " card: everything inside the card", not Outside(luck.frames, luck.card), Outside(luck.frames, luck.card))
		-- The side's title stands a little over its top on purpose.
		check(label .. " bar: the side's odds as wide as it", not Outside(luck.frames, luck.sides[1], nil, true),
			Outside(luck.frames, luck.sides[1], nil, true))
		local cardText = Texts(luck.frames, luck.card) .. Texts(luck.frames, luck.sides[1])
		local guide = GuideScene({ reborn = true, locale = locale, bump = bump, luck = 1.09 })
		local frames, page = guide.frames, guide.page
		check(label .. " guide: the Luck page opens", page and guide.ladder and page:IsShown())
		check(label .. " guide: the page inside the window", not Outside(frames, guide.window, guide.window), Outside(frames, guide.window))
		check(label .. " guide: everything inside the page", not Outside(frames, page), Outside(frames, page))
		check(label .. " guide: the ladder holds its rows", not Outside(frames, guide.ladder), Outside(frames, guide.ladder))
		check(label .. " guide: the words end above the page's foot", -page.y <= page:GetHeight(), tostring(page.y))
		local lines = {}
		for _, region in ipairs(frames.regions) do
			if region.parent == page and region.kind == "FontString" and region.width and region:IsVisible() then table.insert(lines, region) end
		end
		local apart = true
		for index = 2, table.getn(lines) do
			local _, bottom = frames.Rect(lines[index - 1])
			local _, _, _, top = frames.Rect(lines[index])
			if top > bottom + 0.5 then apart = lines[index].text end
		end
		check(label .. " guide: the page's lines do not overlap", apart == true, apart)
		local guideText = Texts(frames, page)
		local words = locale == "zhCN" and SurvivorUI_WORDS.zh or {}
		check(label .. " guide: the card's scope note", string.find(guideText, words[REBORN_NOTE] or REBORN_NOTE, 1, true) ~= nil)
		check(label .. " guide: the shared odds", string.find(guideText, string.format("%.0f%%",
			(1 - (1 - SurvivorUI_CardOdds(30, 1.09)[5]) ^ 3) * 100), 1, true) ~= nil)
		check(label .. " guide: no amulet or hoard odds", not string.find(guideText, "+50%", 1, true) and not string.find(guideText, "+25%", 1, true))
		if locale == "zhCN" then
			check(label .. ": amulets are 护符, as the game says", not string.find(guideText .. cardText, "项链", 1, true))
		end
	end
end

-- The shared outlook. cards.toml (0.8.3) lines 71, 17/28/39/50/61: a damage
-- line of 18, 25, 34, 46, 65 and a jewelry pick of 1, 1.4, 1.8, 2.4, 3.2.
local DAMAGE_LINE, JEWEL_GAIN = { 18, 25, 34, 46, 65 }, { 1, 1.4, 1.8, 2.4, 3.2 }
local function Weighted(odds, values)
	local sum = 0
	for index = 1, 5 do sum = sum + odds[index] * values[index] end
	return sum
end
local outlook = SurvivorUI_LuckOutlook(1.09, 30, 3)
for index = 1, 5 do near("outlook: rarity " .. index, outlook.probabilities[index], want[index]) end
near("outlook: a card's Legendary", outlook.legendary, want[5])
near("outlook: a hand of 3", outlook.legendaryHand, 1 - (1 - want[5]) ^ 3)
near("outlook: Opening Hand's 4", SurvivorUI_LuckOutlook(1.09, 30, 4).legendaryHand, 1 - (1 - want[5]) ^ 4)
near("outlook: a hand of 3 by default", SurvivorUI_LuckOutlook(1.09, 30).legendaryHand, outlook.legendaryHand)
near("outlook: one damage line", outlook.skillDamage, Weighted(want, DAMAGE_LINE))
near("outlook: jewelry growth", outlook.jewelryGrowth, Weighted(want, JEWEL_GAIN))
local exampleText = string.format("%.1f %.1f %.1f %.1f %.2f", 100 * outlook.legendary, 100 * outlook.legendaryHand,
	100 * SurvivorUI_LuckOutlook(1.09, 30, 4).legendaryHand, outlook.skillDamage, outlook.jewelryGrowth)
check("outlook: example numbers at +109%, level 30", exampleText == "12.4 32.7 41.0 34.6 1.82", exampleText)
local zero = SurvivorUI_LuckOutlook(0, 30, 3)
local zeroText = string.format("%.1f %.1f %.1f %.2f", 100 * zero.legendary, 100 * zero.legendaryHand, zero.skillDamage, zero.jewelryGrowth)
check("outlook: example numbers at +0%, level 30", zeroText == "2.4 6.9 25.3 1.37", zeroText)
local previous, bounded, rising = 0, true, true
for _, luck in ipairs({ 0, 0.25, 0.5, 1, 2, 3, 5, 10, 100, 1000, 1e6 }) do
	local each = SurvivorUI_LuckOutlook(luck, 1, 3)
	bounded = bounded and each.skillDamage >= 18 and each.skillDamage <= 65 and each.jewelryGrowth >= 1
		and each.jewelryGrowth <= 3.2 and each.legendaryHand <= 1
	rising = rising and each.skillDamage >= previous
	previous = each.skillDamage
end
check("outlook: one damage line stays within +18% and +65%", bounded)
check("outlook: one damage line grows with Luck", rising)
check("outlook: it nears +65% at a vast Luck, never past it", previous > 64.9 and previous <= 65, tostring(previous))
near("outlook: the level's part stops at 30%", SurvivorUI_LuckOutlook(0, 60).skillDamage, SurvivorUI_LuckOutlook(0, 30).skillDamage)

-- The Luck card provider: recorded wire cards, the AZSSTATS feed and the
-- card command.
local handlers, hooked = {}, {}
AZS = { On = function(prefix, fn) handlers[prefix] = fn end }
hooksecurefunc = function(name, fn) hooked[name] = fn end
SendAddonMessage = function() end
local runId = "azs:r00000001"
SurvivorUI_RebornRunId = function() return runId end
dofile("SurvivorUI/RebornAnalysisModel.lua")
Scene({ reborn = true, luck = 1.09, level = 30 })
AZS_RUN.ph = "choosing"
local function Sheet(luck) AZS_RUNSTATS = { luck = luck }; handlers.AZSSTATS() end
local function Pick(kind) AZS_CARDS = { kind = kind }; hooked.SendAddonMessage("AZSCMD", "pick 1") end
local jewel, spell = { kind = "jewel" }, { kind = "spell" }
-- Session 037 seq 1740: Mark of the Chosen, Legendary, 48.1% to 65.3%.
local grow = { mode = "grow", rarity = 4, slot = "trinket", name = "天选者印记", effect = "幸运+17.2%", detail = "幸运=48.1%=65.3%=+" }
local result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: no sheet yet", result == nil and reason == "character_sheet", tostring(reason))
check("provider: the hooks are in place", handlers.AZSSTATS ~= nil and hooked.SendAddonMessage ~= nil)
Sheet(88)
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: a fresh sheet", result ~= nil, tostring(reason))
if result then
	near("provider: Luck before, percent", result.luckBefore, 88)
	near("provider: Luck after, percentage points added", result.luckAfter, 88 + 65.3 - 48.1)
	near("provider: Legendary before", result.legendaryBefore, 100 * Expected(1 + 0.88 + 0.3)[5])
	near("provider: Legendary after", result.legendaryAfter, 100 * Expected(1 + result.luckAfter / 100 + 0.3)[5])
	near("provider: damage line before", result.skillBefore, SurvivorUI_LuckOutlook(0.88, 30).skillDamage)
	near("provider: damage line after", result.skillAfter, SurvivorUI_LuckOutlook(result.luckAfter / 100, 30).skillDamage)
	near("provider: jewelry growth after", result.jewelryAfter, SurvivorUI_LuckOutlook(result.luckAfter / 100, 30).jewelryGrowth)
	check("provider: a damage line never past +65%", result.skillAfter <= 65 and result.skillBefore <= result.skillAfter)
end
Pick("spell")
check("provider: a spell pick carries no Luck", SurvivorUI_RebornLuckOffer(jewel, grow) ~= nil)
Pick("jewel")
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: a jewelry pick waits for its sheet", result == nil and reason == "pending_choice", tostring(reason))
Sheet(105)
check("provider: the next sheet counts", SurvivorUI_RebornLuckOffer(jewel, grow) ~= nil)
AZS_RUN.lvl = 31
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: a sheet of the last level", result == nil and reason == "sheet_level", tostring(reason))
Sheet(105)
check("provider: a sheet of this level", SurvivorUI_RebornLuckOffer(jewel, grow) ~= nil)
runId = "azs:r00000002"
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: a sheet of the last run", result == nil and reason == "character_sheet", tostring(reason))
Sheet(40)
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: a sheet under the worn total", result == nil and reason == "sheet_mismatch", tostring(reason))
Sheet(88)
AZS_RUN.ph = "ready"
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: out of a run", result == nil and reason == "run_scope", tostring(reason))
AZS_RUN.ph = "paused"
result, reason = SurvivorUI_RebornLuckOffer(spell, grow)
check("provider: jewelry hands only", result == nil and reason == "jewel_card", tostring(reason))
result, reason = SurvivorUI_RebornLuckOffer(jewel, { mode = "grow", rarity = 2, effect = "伤害+17%", detail = "伤害=241.2%=258.2%=+" })
check("provider: a card without Luck", result == nil and reason == "no_luck", tostring(reason))
result, reason = SurvivorUI_RebornLuckOffer(jewel, { mode = "grow", detail = "幸运=10%=20%=+^幸运=20%=30%=+" })
check("provider: two Luck lines read two ways", result == nil and reason == "no_luck", tostring(reason))
result, reason = SurvivorUI_RebornLuckOffer(jewel, { mode = "grow", effect = "幸运+5%", detail = "" })
check("provider: a proc piece's growth moves no Luck", result == nil and reason == "no_luck", tostring(reason))
-- Session 037 seq 2516: a new amulet in the Kelp's place takes its 30% away,
-- from a sheet of the character's 40% and the worn 98.8%.
Sheet(139)
result = SurvivorUI_RebornLuckOffer(jewel, { mode = "amulet", rarity = 2, effect = "伤害减免+10%",
	detail = "金币=25%=0%=-^幸运=98.8%=68.8%=-" })
check("provider: an amulet that replaces Luck", result and math.abs(result.luckAfter - 109) < 1e-9
	and result.legendaryAfter < result.legendaryBefore, result and tostring(result.luckAfter))
-- Session 037 seq 2562: the Kelp's empowering, 98.8% to 116.8%.
result = SurvivorUI_RebornLuckOffer(jewel, { mode = "empower", rarity = 0, effect = "幸运+48%, 金币+40%",
	detail = "等级=1=2=+^金币=25%=40%=+^幸运=98.8%=116.8%=+" })
check("provider: an empowering among other lines", result and math.abs(result.luckAfter - 157) < 1e-9,
	result and tostring(result.luckAfter))
-- Session 037 seq 1201: a new Mark of the Chosen, no totals on the wire.
for _, effect in ipairs({ "幸运+22.5%", "Luck +22.5%", "+22.5% Luck" }) do
	result = SurvivorUI_RebornLuckOffer(jewel, { mode = "new", rarity = 0, effect = effect, detail = "" })
	check("provider: a new piece adds its effect: " .. effect, result and math.abs(result.luckAfter - 161.5) < 1e-9)
end
-- Session 035 seq 913-917 (0.8.2): Luck 70 on the sheet, the Kelp's
-- empowering takes the worn 30% to 48%, and the next sheet says 88.
Sheet(70)
result = SurvivorUI_RebornLuckOffer(jewel, { mode = "empower", effect = "幸运+48%, 金币+40%",
	detail = "等级=1=2=+^金币=25%=40%=+^幸运=30%=48%=+" })
check("provider: the recorded sheet after the pick", result and math.abs(result.luckAfter - 88) < 1e-9)
SurvivorUI_RebornActive = function() return false end
result, reason = SurvivorUI_RebornLuckOffer(jewel, grow)
check("provider: Reborn only", result == nil and reason == "reborn", tostring(reason))
AZS, hooksecurefunc, SendAddonMessage = nil, nil, nil

-- Layout of the bar's Luck line and the card's averages.
local function Overlap(frames, one, two)
	local l1, b1, r1, t1 = frames.Rect(one)
	local l2, b2, r2, t2 = frames.Rect(two)
	return l1 < r2 - 0.5 and l2 < r1 - 0.5 and b1 < t2 - 0.5 and b2 < t1 - 0.5
end
for _, locale in ipairs({ "enUS", "zhCN" }) do
	for _, bump in ipairs({ 0, 2 }) do
		local label = locale .. " +" .. bump
		for _, stored in ipairs({ 0, 3 }) do
			SurvivorUI_StoredLevels = function() return stored end
			local bar = Scene({ reborn = true, locale = locale, bump = bump })
			bar.Update()
			local panel = bar.panel
			check(label .. " bar, " .. stored .. " stored: the Luck line clear of the level and the share",
				not Overlap(bar.frames, panel.luck, panel.level) and not Overlap(bar.frames, panel.luck, panel.amount),
				panel.luck:GetText() .. " | " .. panel.level:GetText())
			check(label .. " bar, " .. stored .. " stored: the Legendary chance shown once, in the side odds",
				string.find(Texts(bar.frames, bar.sides[1]), "12.4%", 1, true) ~= nil
					and string.find(panel.luck:GetText(), "12.4%", 1, true) == nil)
			SurvivorUIDB.xpBarOddsSide = false
			bar.Update()
			check(label .. " bar, " .. stored .. " stored: without side odds the center shows the Legendary chance",
				string.find(panel.luck:GetText(), "12.4%", 1, true) ~= nil
					and not Overlap(bar.frames, panel.luck, panel.level) and not Overlap(bar.frames, panel.luck, panel.amount))
		end
		SurvivorUI_StoredLevels = nil
		local luck = Scene({ reborn = true, locale = locale, bump = bump })
		luck.Update()
		luck.HoverBar()
		local card = luck.card
		check(label .. " card: the averages shown", card.outlook:IsShown() and card.outlookValues:IsShown() and card.outlookNote:IsShown())
		check(label .. " card: the averages' names clear of their values", not Overlap(luck.frames, card.outlook, card.outlookValues))
		check(label .. " card: the averages' values", card.outlookValues:GetText() == string.format("+%.1f%%\nx%.2f",
			outlook.skillDamage, outlook.jewelryGrowth), card.outlookValues:GetText())
		local _, valuesBottom = luck.frames.Rect(card.outlookValues)
		local _, _, _, noteTop = luck.frames.Rect(card.outlookNote)
		check(label .. " card: the note under the values", noteTop <= valuesBottom + 0.5)
	end
end
local originalCard = Scene({ reborn = false, luck = 0.2, level = 10 })
originalCard.Update()
originalCard.HoverBar()
check("original card: no Reborn averages", not originalCard.card.outlook:IsShown() and not originalCard.card.outlookNote:IsShown())
check("original bar: no Legendary chance beside the Luck", not string.find(originalCard.panel.luck:GetText(), "Legendary", 1, true))

-- The Reborn Guide's pages: inside the window, the character sheet's
-- numbers, every word translated in zhCN, and none of the original game's
-- rules that 0.8.3 does not keep.
local LEGACY = { "0.25 sec", "neither has a cap", "jumps into Crit Dmg", "from level 15", "DO NOTHING FOR DOTS",
	"Past 100%", "3% a level", "Battle Shout", "+50% Luck", "+25%" }
local HERO = { [2] = "x2.37", [3] = "x1.22", [4] = "58%" }
-- Critical ticks are documented for DoT spells and for DoTs that talents add to a hit, not for every
-- periodic source; copies follow each spell's cap (Lacerate 5, not Rend).
local SCOPED = {
	enUS = {
		[3] = { "DoT spells' ticks and DoTs that talents add to a hit roll Crit", "Ground beats, summons" },
		[5] = { "The ticks of DoT spells, such as Corruption and Drain Life, roll Crit and Crit Dmg", "DoTs that talents add to a hit",
			"Spells set never to crit and some set effects are exceptions",
			"Ground spells' beats and summons' attacks", "Lacerate 5" },
	},
	zhCN = {
		[3] = { "持续伤害法术的跳动，以及天赋随命中附加的持续伤害都会判定暴击", "地面法术的节拍、召唤物" },
		[5] = { "持续伤害法术（如腐蚀术、吸取生命）", "被设定为不会暴击的法术和部分套装效果除外", "地面法术的节拍和召唤物的攻击", "割伤5层" },
	},
}
local OVERBROAD = { "like your other hits", "Your spells' hits and their DoT ticks", "Rend 5",
	"像其他命中一样", "持续伤害的每次跳动都会判定暴击" }
for _, locale in ipairs({ "enUS", "zhCN" }) do
	for _, bump in ipairs({ 0, 2 }) do
		for page = 1, 6 do
			local label = locale .. " +" .. bump .. " guide page " .. page
			local guide = GuideScene({ reborn = true, locale = locale, bump = bump, luck = 1.09, page = page })
			local frames, root = guide.frames, guide.page
			check(label .. ": opens", root and root:IsShown())
			check(label .. ": inside the window", not Outside(frames, guide.window, guide.window), Outside(frames, guide.window))
			check(label .. ": everything inside the page", not Outside(frames, root), Outside(frames, root))
			check(label .. ": the words end above the page's foot", -root.y <= root:GetHeight(), tostring(root.y))
			local text = Texts(frames, root)
			for _, legacy in ipairs(LEGACY) do
				check(label .. ": no original-game rule '" .. legacy .. "'", not string.find(text, legacy, 1, true))
			end
			for _, words in ipairs(SCOPED[locale][page] or {}) do
				check(label .. ": scoped wording '" .. words .. "'", string.find(text, words, 1, true) ~= nil)
			end
			for _, words in ipairs(OVERBROAD) do
				check(label .. ": no over-broad wording '" .. words .. "'", not string.find(text, words, 1, true))
			end
			if HERO[page] then
				check(label .. ": the character sheet's numbers", string.find(text, HERO[page], 1, true) ~= nil)
			end
			if locale == "zhCN" then
				local plain = string.gsub(string.gsub(text, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
				plain = string.gsub(plain, "Reborn", "")
				check(label .. ": every word in Chinese", not string.find(plain, "%a%a%a"), string.match(plain, "[^\n]*%a%a%a[^\n]*"))
			end
		end
		local tabs = GuideScene({ reborn = true, locale = locale, bump = bump, luck = 1.09 })
		check(locale .. " +" .. bump .. " guide: six Reborn pages",
			string.find(Texts(tabs.frames, tabs.window), locale == "zhCN" and "共6页" or "of 6", 1, true) ~= nil)
	end
end
local originalGuide = GuideScene({ reborn = false, luck = 0.2 })
local originalText = Texts(originalGuide.frames, originalGuide.window)
check("original guide: its eleven pages", string.find(originalText, "(page 1 of 11)", 1, true) ~= nil)
check("original guide: its amulet and hoard rule", string.find(originalText, "+50% Luck", 1, true) ~= nil)
check("original guide: no Reborn outlook", not string.find(originalText, "Opening Hand", 1, true))

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
