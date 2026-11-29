-- Reborn Luck odds: the 0.8.3 rarity weights for spell cards, rings and
-- trinkets, and no amulet or hoard odds. Run: lua tests/test_reborn_luck.lua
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

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
