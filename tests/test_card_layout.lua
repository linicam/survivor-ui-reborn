-- Layout assertions for the Classic cards rendered by the production
-- CardsNotice.lua over the native 0.8.3 card stand-in (tests/card_scene.lua),
-- in enUS and zhCN at normal and +2 text size. Text metrics are the shipped
-- Noto fonts', not the client's; see tests/card_scene.lua for what is simulated.
-- With AZS_NATIVE_ROOT set to a local AzerothSurvivors addon folder, the
-- stand-in's geometry is also checked against the native Cards.lua.
local failures, checks = 0, 0
local function Check(ok, message)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL: " .. message)
	end
end

local function Plain(text)
	return (string.gsub(string.gsub(tostring(text or ""), "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
end

local function Find(regions, fragment)
	for _, region in ipairs(regions) do
		if region.kind == "FontString" and string.find(Plain(region.text), fragment, 1, true) then return region end
	end
end

local function Overlap(a, b)
	local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	return w > 1 and h > 1
end

local function Close(a, b) return math.abs(a - b) < 0.01 end

for _, locale in ipairs({ "enUS", "zhCN" }) do
	for _, bump in ipairs({ 0, 2 }) do
		local scene = dofile("tests/card_scene.lua")({ locale = locale, bump = bump })
		local W, H = scene.native.CARD_W, scene.native.CARD_H
		local zh = locale == "zhCN"
		local function Name(spec, slot) return locale .. " +" .. bump .. " " .. spec.name .. " #" .. slot end
		for _, spec in ipairs(scene.scenes) do
			scene.Show(spec.name)
			for slot, offer in ipairs(spec.hand.cards) do
				local button = scene.native.buttons[slot]
				local name = Name(spec, slot)
				local regions = scene.frames.Dump(button)
				Check(button:IsShown() and not button.art:IsShown(), name .. ": Classic skin stays on")
				local texts, rings, lights, panel = {}, 0, 0, nil
				for _, region in ipairs(regions) do
					if region.backdrop and region.border and region.w == W and region.h == H then panel = region end
				end
				for _, region in ipairs(regions) do
					if region.name == "focus light" then
						lights = lights + 1
					elseif region.border and not region.backdrop then
						rings = rings + 1
						local offset = -region.x
						local strength = offset <= 2 and 1 or region.border[4]
						Check(offset >= 1 and offset <= 10 and region.y == -offset and region.w == W + 2 * offset
							and region.h == H + 2 * offset and panel and region.border[1] == panel.border[1]
							and region.border[2] == panel.border[2] and region.border[3] == panel.border[3]
							and region.border[4] == strength and (offset <= 2 or strength < 1),
							name .. ": the focus border is two solid pixels and a fading glow in the card's rarity colour")
					else
						local inside = region.x >= -0.5 and region.y >= -0.5 and region.x + region.w <= W + 0.5 and region.y + region.h <= H + 0.5
						Check(inside, name .. ": " .. (region.name or Plain(region.text) or region.kind) .. " stays inside the card")
					end
					if region.kind == "FontString" then table.insert(texts, region) end
				end
				Check(rings == (slot == (spec.hover or 1) and 10 or 0), name .. ": only the focused card wears the focus border")
				Check(lights == 0, name .. ": the native focus light is off on a Classic card")
				Check(button.noHoverOutline, name .. ": Hover.lua leaves the Classic card to its focus ring")
				for i = 1, #texts do
					for j = i + 1, #texts do
						Check(not Overlap(texts[i], texts[j]), name .. ": '" .. Plain(texts[i].text) .. "' overlaps '" .. Plain(texts[j].text) .. "'")
					end
				end
				local banished = (spec.hand.bn or 0) > 0 and offer.mode ~= "empower"
				Check(button.banish:IsShown() == banished, name .. ": Banish follows native availability")
				if banished then
					local banish
					for _, region in ipairs(regions) do if region.name == "banish" then banish = region end end
					Check(banish and banish.y + banish.h <= H, name .. ": Banish stays inside the card")
				end
				local hasForecast = spec.forecasts and spec.forecasts[slot]
				local metric = Find(regions, scene.frames and (zh and "预计" or "Est.")) or Find(regions, zh and "伤害期望" or "Expected damage")
					or Find(regions, zh and "恶魔伤害加成" or "Demon damage bonus")
				if not hasForecast then Check(not metric, name .. ": no forecast panel without a forecast") end
			end
		end

		-- Hierarchy against the design reference: the selected change leads, in the rarity color.
		scene.Show("spell-upgrades")
		local card = scene.frames.Dump(scene.native.buttons[1])
		local primary = Find(card, zh and "伤害 +34%" or "Damage +34%")
		local cooldownRow = Find(card, zh and "冷却时间 −23%" or "Cooldown −23%")
		local total = Find(card, zh and "最终效果 1.4 → 1.1 秒" or "Skill total 1.4 → 1.1 s")
		local rarity = Find(card, zh and "史诗" or "EPIC")
		local title = Find(card, zh and "灼热之痛" or "Searing Pain")
		local epic = scene.native.RARITY_RGB[3]
		Check(primary and cooldownRow and total and rarity and title, locale .. " +" .. bump .. ": Searing Pain hierarchy regions")
		if primary and cooldownRow and total and rarity and title then
			Check(primary.size > title.size and primary.size >= total.size + 6, "primary modifier outranks name and total")
			Check(Close(primary.color[1], epic[1]) and Close(primary.color[2], epic[2]) and Close(rarity.color[3], epic[3]),
				"primary modifier and rarity use the native rarity color")
			Check(cooldownRow.y > primary.y and total.y > cooldownRow.y and Close(total.x, cooldownRow.x), "total stacks below its modifier")
		end
		local gain = Find(card, zh and "技能伤害提升" or "Skill damage gain")
		Check(gain and Find(card, "+54.28%") and not Find(card, "+18.28%") and not Find(card, "+30.43%")
			and not Find(card, "86% → 120%") and not Find(card, "719") and not Find(card, "10% → 31%"),
			locale .. ": one skill damage gain for the card, its hits 220 / 186 times its casts 0.9 / 0.69, and the cooldown in seconds")
		Check(not Find(card, zh and "有效冷却" or "Effective cooldown"), locale .. ": the effective cooldown is the cooldown line's final value")
		if gain and total then
			Check(gain.y > total.y, locale .. ": the skill damage gain reads last")
		end
		local knowledge = scene.frames.Dump(scene.native.buttons[3])
		Check(Find(knowledge, zh and "自身上限 20%：实际 13% → 20%" or "Own cap 20%: 13% → 20% applies"), locale .. ": Demonic Knowledge reaches its own cap")
		Check(Find(knowledge, zh and "最终效果 13% → 22%" or "Skill total 13% → 22%"), locale .. ": the raw native preview total is the skill's final value")
		Check(Find(knowledge, zh and "恶魔伤害 +25%" or "Demon damage +25%") and not Find(knowledge, "227% → 252%"),
			locale .. ": a demon damage card shows the damage it adds, not its total")
		Check(Find(knowledge, "+17.06%") and not Find(knowledge, "+7.65%") and not Find(knowledge, "+8.75%"),
			locale .. " +" .. bump .. ": the demons hit 352 / 327 as hard and attack 87 / 80 as often, one gain")
		Check(not Find(knowledge, "+69.23%"), locale .. ": the interval total is not a damage gain")
		local capLines = 0
		for _, region in ipairs(knowledge) do
			if region.kind == "FontString" and string.find(Plain(region.text), "20%", 1, true)
				and not string.find(Plain(region.text), "→ 22%", 1, true) then capLines = capLines + 1 end
		end
		Check(capLines == 1, locale .. ": the skill's own cap is stated once with the provider's interval payload (" .. capLines .. ")")
		Check(Find(card, zh and "等级 5 → 6" or "Rank 5 → 6"), "rank transition uses an arrow")
		Check(not Find(card, zh and "强化一个你已掌握的法术" or "Improves a spell you know"), "redundant upgrade note hidden")

		scene.Show("jewelry-upgrades")
		local ring = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(ring, zh and "伤害 +10.3%" or "Damage +10.3%"), locale .. ": ring growth shows the selected delta")
		Check(not Find(ring, zh and "首饰累计" or "Jewelry total") and Find(ring, zh and "人物伤害加成" or "Hero damage bonus"),
			locale .. ": the hero's damage bonus replaces the worn-jewelry total")
		Check(Find(ring, "251% → 261.3%") and Find(ring, "+2.93%"), locale .. ": character sheet and relative gain")
		Check(Find(ring, zh and "强化你佩戴的戒指" or "Improves your worn ring"), locale .. ": growth note as subtitle")
		local trinket = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(trinket, zh and "人物冷却缩减" or "Hero cooldown reduction") and Find(trinket, "40% → 54.7%"),
			locale .. ": an acquisition shows the hero's resulting cooldown reduction")
		Check(Find(trinket, "1/2") and not Find(trinket, "1 2"), locale .. ": occupancy uses a slash")
		Check(not Find(trinket, zh and "冷却时间" or "Cooldown -14.7%"), locale .. ": duplicate native line removed")

		scene.Show("jewelry-special")
		local brooch = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(brooch, zh and "每120秒使你在20秒内伤害+163.8%, 自动触发" or "Every 120 sec, damage +163.8% for 20 sec, triggers automatically"),
			locale .. ": special effect stays one readable sentence")
		local amulet = scene.frames.Dump(scene.native.buttons[2])
		local replaced = Find(amulet, zh and "永久替换" or "Replaces")
		Check(replaced and replaced.text:find("|cffff6020", 1, true), locale .. ": replacement warning keeps its warning color")
		local remake = Find(amulet, zh and "持续时间+100%" or "Duration +100%")
		Check(remake and remake.size <= 13 + bump, locale .. ": replacing amulet lines are effects, not selected deltas")
		local empower = scene.frames.Dump(scene.native.buttons[3])
		Check(Find(empower, zh and "冷却缩减 +6%" or "Cooldown reduction +6%"), locale .. ": empower shows the delta, not the next-rank total")
		Check(Find(empower, "40% → 46%"), locale .. ": empower shows the hero's resulting stat")

		scene.Show("jewelry-upgrades")
		local replacing = scene.frames.Dump(scene.native.buttons[3])
		local lost = Find(replacing, zh and "替换后：冷却缩减 −12%, 移动速度 −8%" or "After replacing: Cooldown reduction −12%, Movement speed −8%")
		local gained = Find(replacing, zh and "伤害 +16%" or "Damage +16%")
		Check(lost and gained and lost.size < gained.size and lost.color[1] > lost.color[2], locale .. ": replacement losses are shown, smaller and in warning color")
		Check(Find(replacing, zh and "暴击几率 +4%" or "Critical chance +4%").size < gained.size, locale .. ": replaced amulet's own line is an effect")

		scene.Show("recorded-wire")
		local kelp = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(kelp, zh and "等级 1 → 2" or "Rank 1 → 2") and not Find(kelp, zh and "首饰累计 1 → 2" or "Jewelry total 1 → 2"), locale .. ": empower rank is identity, not a row")
		Check(Find(kelp, zh and "幸运 +18%" or "Luck +18%") and not Find(kelp, zh and "首饰累计" or "Jewelry total"), locale .. ": empower delta without the worn total")
		Check(Find(kelp, zh and "等级 1 → 2  ·  强化你佩戴的护符" or "Rank 1 → 2  ·  Empowers your worn amulet"),
			locale .. ": an empower's note joins its rank in the subtitle, where a growing ring's note sits")
		local mark = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(mark, zh and "幸运 +2.2%" or "Luck +2.2%") and not Find(mark, "115.1% → 117.3%"), locale .. ": the worn Luck total moves to the hover")
		local storm = scene.frames.Dump(scene.native.buttons[3])
		local remake = Find(storm, zh and "重塑：灼热之痛, 目标+4, 伤害+20%, 30%几率再次攻击" or "Remakes: Searing Pain, Targets +4, Damage +20%, 30% chance to strike again")
		Check(remake and remake.size <= 13 + bump, locale .. ": a remade spell's lines stay one effect in native order")
		local talisman = scene.frames.Dump(scene.native.buttons[4])
		Check(Find(talisman, zh and "冷却缩减 +16.3%" or "Cooldown reduction +16.3%") and not Find(talisman, "16.4"), locale .. ": a rounded duplicate line is matched")
		Check(Find(talisman, zh and "距上限 11.4" or "11.4 pp to cap"), locale .. ": the card value hint stays visible")

		scene.Show("recorded-replacement")
		local prestor = scene.frames.Dump(scene.native.buttons[1])
		local damageRow, critRow = Find(prestor, zh and "伤害 +16%" or "Damage +16%"), Find(prestor, zh and "暴击几率 +4%" or "Critical chance +4%")
		Check(damageRow and critRow and damageRow.size == critRow.size, locale .. ": selected changes share one size")
		local losses = Find(prestor, zh and "替换后：金币 −57.9%, 幸运 −69.4%" or "After replacing: Gold −57.9%, Luck −69.4%")
		Check(losses and losses.size < damageRow.size and losses.color[1] > losses.color[2], locale .. ": replacement losses summarized in warning color")
		Check(not scene.native.buttons[1].art:IsShown(), locale .. ": four-entry replacement stays Classic")
		local steadfast = scene.frames.Dump(scene.native.buttons[2])
		local own = Find(steadfast, zh and "伤害减免 +10%" or "Damage reduction +10%")
		local lostOnly = Find(steadfast, zh and "替换后：" or "After replacing:")
		Check(own and lostOnly and lostOnly.size <= own.size, locale .. ": losses never outrank the new amulet's own lines")
		local rounded = scene.frames.Dump(scene.native.buttons[3])
		Check(Find(rounded, zh and "冷却缩减 +7.3%" or "Cooldown reduction +7.3%") and not Find(rounded, "7.4"), locale .. ": a 0.1 rounding apart is matched")
		scene.Show("recorded-acquisition")
		local hakkar = scene.frames.Dump(scene.native.buttons[1])
		local crit = Find(hakkar, zh and "暴击几率 +4.8%" or "Critical chance +4.8%")
		Check(crit and crit.size >= 18 and Find(hakkar, zh and "暴击在4秒内" or "Critical strikes burn"), locale .. ": an unscoped special clause leaves the stat a selected change")
		Check(Find(hakkar, "40% → 44.8%"), locale .. ": an acquisition without a jewelry total still shows the hero's stat")

		scene.Show("jewelry-critical")
		local capped = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(capped, zh and "已达上限" or "At cap"), locale .. ": capped stat says so")

		scene.Show("cooldown-cards")
		local open = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(open, "+30.19%") and not Find(open, zh and "冷却到下限" or "Cooldown floor"),
			locale .. ": with a 40% hero reduction, 0.69 × 0.6 to 0.53 × 0.6 is +30.19% casts")
		local floored = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(floored, "+20%") and Find(floored, zh and "冷却到下限：基础的20%" or "Cooldown floor: 20% of the base"),
			locale .. ": 0.4 × 0.6 = 0.24 stops at the 0.2 floor, +20%, and says so")
		local buff = scene.frames.Dump(scene.native.buttons[3])
		Check(not Find(buff, zh and "技能伤害提升" or "Skill damage gain"),
			locale .. ": a self buff's cooldown buys coverage, not a damage gain")
		local capLabel = zh and "距冷却上限还差" or "Left to the cooldown cap"
		-- 40% hero reduction: the floor comes at 1 - 0.2 / 0.6 = 66.7% skill total.
		Check(Find(open, capLabel) and Find(open, "19.7%"), locale .. ": 47% after the pick leaves 19.7% to 66.7%")
		Check(not Find(floored, capLabel), locale .. ": a pick that reaches the floor leaves nothing, the floor note says so")
		Check(Find(buff, "44.7%"), locale .. ": a self buff's line too, 22% to 66.7%")

		scene.Show("spell-effects")
		local hasted = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(hasted, zh and "2.3 → 2 秒" or "2.3 → 2 s") and Find(hasted, zh and "冰冷血脉期间（覆盖100%）" or "During Icy Veins (100% coverage)")
			and Find(hasted, zh and "1.4 秒" or "1.4 s") and Find(hasted, "+13.97%")
			and Find(hasted, zh and "冰冷血脉期间冷却到下限" or "Cooldown floor during Icy Veins"),
			locale .. ": image 4: both intervals and both gains of a cooldown pick, Icy Veins holding Pyroblast at its floor")
		local ground = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(ground, zh and "9.8 → 14 秒" or "9.8 → 14 s") and Find(ground, zh and "12 → 17 码" or "12 → 17 yd")
			and Find(ground, "+42.86%") and not Find(ground, "35% → 85%") and not Find(ground, "40% → 100%"),
			locale .. ": images 5 and 6: a ground spell's seconds and yards, and the damage its longer duration adds")
		local shield = scene.frames.Dump(scene.native.buttons[3])
		Check(Find(shield, zh and "吸收 +28%" or "Absorb +28%") and Find(shield, zh and "最大生命值的50% → 63%" or "50% → 63% of max health")
			and Find(shield, zh and "11 → 9.6 秒" or "11 → 9.6 s") and Find(shield, zh and "6.6 → 5.7 秒" or "6.6 → 5.7 s")
			and not Find(shield, "12% → 40%") and not Find(shield, zh and "技能伤害提升" or "Skill damage gain"),
			locale .. ": image 3: a shield's share and its two intervals, no damage gain")
		local lasting = scene.frames.Dump(scene.native.buttons[4])
		Check(Find(lasting, zh and "12 → 15.6 秒" or "12 → 15.6 s") and Find(lasting, zh and "18.2 秒" or "18.2 s")
			and Find(lasting, zh and "10.9 秒" or "10.9 s") and Find(lasting, "65.9% → ")
			and Find(lasting, zh and "冰冷血脉期间覆盖率" or "Coverage during Icy Veins")
			and not Find(lasting, zh and "技能伤害提升" or "Skill damage gain"),
			locale .. ": image 1: a buff's two intervals and two coverages")

		scene.Show("haste-even")
		local even = scene.frames.Dump(scene.native.buttons[1])
		local gains = 0
		for _, region in ipairs(even) do
			if region.kind == "FontString" and string.find(Plain(region.text), "+11.11%", 1, true) then gains = gains + 1 end
		end
		Check(Find(even, zh and "3.7 → 3.3 秒" or "3.7 → 3.3 s") and Find(even, zh and "2.2 → 2 秒" or "2.2 → 2 s")
			and Find(even, zh and "冰冷血脉期间（覆盖100%）" or "During Icy Veins (100% coverage)") and gains == 1
			and not Find(even, "Icy Veins期间"),
			locale .. ": above the floor in both states, one skill damage gain and the native spell name")

		scene.Show("large-values")
		local demon = scene.frames.Dump(scene.native.buttons[1])
		Check(not Find(demon, zh and "123.46万%" or "1.23M%") and not Find(demon, "1234567") and Find(demon, "+0.01%"),
			locale .. ": a large demon total stays off the card; its gain is stated")
		local searing = scene.frames.Dump(scene.native.buttons[2])
		Check(not Find(searing, zh and "18.77亿" or "1.88B") and not Find(searing, "1876543210"),
			locale .. ": a large damage forecast stays off the card")

		scene.Show("hit-forecasts")
		local bolt = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(bolt, zh and "伤害 +34%" or "Damage +34%") and not Find(bolt, "1221") and not Find(bolt, "86% → 120%")
			and Find(bolt, "+18.28%"), locale .. ": a per-hit damage card shows the skill damage gain, not the per-hit forecast")
		local soul = scene.frames.Dump(scene.native.buttons[2])
		scene.native.Tip(2, "Late native description")
		local late = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(late, "Late native description"),
			locale .. ": a 0.8.8 description that arrives after the hand refits under the Classic skin")
		scene.Show("hit-forecasts")
		Check(Find(soul, zh and "灵魂之火" or "Soul Fire") and not Find(soul, "2140"), locale .. ": an acquisition shows only the card's own text")
		local knowledge = scene.frames.Dump(scene.native.buttons[3])
		Check(Find(knowledge, zh and "恶魔伤害 +46%" or "Demon damage +46%") and not Find(knowledge, "0% → 46%"),
			locale .. ": a demon acquisition shows only the card's own percent")

		scene.Show("large-values")
		local capped = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(capped, zh and "自身上限 20%：已达上限" or "Own cap 20%: already reached"), locale .. ": Demonic Knowledge already at its own cap")

		scene.Show("cap-states")
		local zero = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(zero, zh and "已达上限 100%：浪费 4%" or "At cap 100%: 4% wasted") and Find(zero, "100% → 100%"),
			locale .. ": a pick at the hero's cap says how much it wastes")
		Check(Find(zero, zh and "伤害期望提升  0%" or "Expected damage gain  0%") and not Find(zero, "+0%"), locale .. ": a verified zero gain is shown as 0%, not hidden")
		local reaching = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(reaching, zh and "选择后达到上限 100%" or "Reaches cap 100% after this pick") and Find(reaching, "97% → 100%"), locale .. ": reaching the cap")

		scene.Show("recorded-caps")
		local accuria = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(accuria, "264% → 284.7%") and Find(accuria, "+5.69%"), locale .. ": Session 038 seq 1600 damage ring shows the hero and the gain")
		local quickCap = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(quickCap, "80% → 80%") and Find(quickCap, zh and "已达上限 80%：浪费 8.3%" or "At cap 80%: 8.3% wasted"),
			locale .. ": images 9 and 10, a cooldown pick at the 80% cap is wasted")
		Check(not Find(quickCap, zh and "冷却未到下限的技能施放频率" or "Cast rate of spells above their floor"), locale .. ": no rate bound from a capped, rounded sheet")
		local veknilash = scene.frames.Dump(scene.native.buttons[3])
		local luckDrop = Find(veknilash, "169% → ")
		Check(luckDrop and string.find(luckDrop.text, "|cfff56b5c108.4%|r", 1, true), locale .. ": image 7, a Luck loss is red")
		local legendaryDrop = Find(veknilash, "17.9% → ")
		Check(legendaryDrop and string.find(legendaryDrop.text, "10.8%", 1, true) and not string.find(legendaryDrop.text, "10.81", 1, true),
			locale .. ": legendary odds share one precision")
		Check(Find(veknilash, "148") == nil and Find(veknilash, zh and "人物伤害加成" or "Hero damage bonus")
			and Find(veknilash, "264% → 269%"), locale .. ": the replacing amulet's damage reads on the hero")

		scene.Show("capped-loss")
		local cappedLoss = scene.frames.Dump(scene.native.buttons[3])
		-- At +2 the English card drops its optional lines to fit.
		Check((Find(cappedLoss, zh and "已达上限 80%，替换后未知" or "At cap 80%, result unknown")
			or not Find(cappedLoss, zh and "人物冷却缩减" or "Hero cooldown reduction")) and not Find(cappedLoss, "80% → 68%"),
			locale .. " +" .. bump .. ": a loss under a capped sheet claims no result")
		Check(bump == 2 and not zh or Find(cappedLoss, zh and "已达上限 80%，替换后未知" or "At cap 80%, result unknown"),
			locale .. " +" .. bump .. ": the capped loss is stated where it fits")

		scene.Show("scheduling")
		local meta = scene.frames.Dump(scene.native.buttons[1])
		local cdRow = Find(meta, zh and "冷却时间 −13%" or "Cooldown −13%")
		local effective = Find(meta, zh and "最终效果 24.9 → 21.6 秒" or "Skill total 24.9 → 21.6 s")
		Check(cdRow and effective and effective.y > cdRow.y and not Find(meta, zh and "有效冷却" or "Effective cooldown")
			and not Find(meta, "10% → 22%"), locale .. ": the cooldown line's final value is the effective cooldown in seconds")
		local coverage = Find(meta, zh and "连续战斗覆盖率" or "Coverage in continuous play")
		local metaGain = Find(meta, zh and "技能伤害提升" or "Skill damage gain")
		Check(coverage and Find(meta, "48.2% → 55.6%") and metaGain and Find(meta, "+21.25%")
			and coverage.y > metaGain.y and metaGain.y > effective.y, locale .. ": the skill damage gain, then coverage, read last")
		Check(not Find(meta, zh and "理论施放频率" or "Theoretical cast rate") and not Find(meta, "+15%"),
			locale .. ": no theoretical cast rate beside coverage")
		scene.native.buttons[1].scripts.OnEnter(scene.native.buttons[1])
		Check(not GameTooltip:IsShown() or not Find(scene.frames.Dump(GameTooltip), "24.9"), locale .. ": no unlabelled value in the hover")
		local damageRow = Find(meta, zh and "伤害 +34%" or "Damage +34%")
		Check(damageRow and effective and damageRow.y < cdRow.y, locale .. ": the damage change keeps its place above")
		scene.Show("growth-jewelry")
		local quick = scene.frames.Dump(scene.native.buttons[1])
		Check(Find(quick, zh and "人物冷却缩减" or "Hero cooldown reduction") and Find(quick, "40% → 48.3%")
			and Find(quick, "+16%") and Find(quick, zh and "冷却未到下限的技能施放频率" or "Cast rate of spells above their floor"),
			locale .. ": cooldown jewelry shows the hero's reduction and an upper-bound cast rate")
		Check(not Find(quick, zh and "理论施放频率" or "Theoretical cast rate"), locale .. ": a character-wide rate is not presented as every spell's")
		local insignia = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(insignia, zh and "每颗经验球经验" or "Experience per orb") and Find(insignia, "+7.12%"), locale .. ": experience per orb")

		local luckOffer = SurvivorUI_RebornLuckOffer
		SurvivorUI_RebornLuckOffer = function()
			return { luckBefore = 115.1, luckAfter = 117.3, legendaryBefore = 12.4, legendaryAfter = 12.6,
				skillBefore = 34.6, skillAfter = 34.8, jewelryBefore = 1.82, jewelryAfter = 1.83 }
		end
		scene.Show("recorded-wire")
		SurvivorUI_RebornLuckOffer = luckOffer
		scene.native.buttons[2].scripts.OnEnter(scene.native.buttons[2])
		local luckTip = scene.frames.Dump(GameTooltip)
		Check(GameTooltip:IsShown() and Find(luckTip, zh and "新法术卡稀有度低一档" or "new spells roll one rarity lower"),
			locale .. ": the Luck hover states which cards its odds cover")
		scene.native.buttons[2].scripts.OnLeave(scene.native.buttons[2])

		scene.Show("shift-compare")
		Check(Find(scene.frames.Dump(scene.native.buttons[1]), "251% → 261.3%") and Find(scene.frames.Dump(scene.native.buttons[1]), "+2.93%"),
			locale .. ": images 7 and 8, Shift keeps the hero lines and forecast")
		local compared = scene.frames.Dump(scene.native.buttons[2])
		Check(Find(compared, zh and "冷却缩减 +14.7%" or "Cooldown reduction +14.7%"), locale .. ": Shift keeps the selected offer")
		Check(GameTooltip:IsShown() and GameTooltip.owner == scene.native.buttons[2], locale .. ": Shift opens worn details on the hovered card")
		local tip = scene.frames.Dump(GameTooltip)
		Check(Find(tip, zh and "天选者印记" or "Mark of the Chosen"), locale .. ": worn trinket listed in the hover")
		scene.native.ShowCompare(false)
		Check(GameTooltip:IsShown() and GameTooltip.owner == scene.native.buttons[2] and Find(scene.frames.Dump(scene.native.buttons[2]),
			zh and "冷却缩减 +14.7%" or "Cooldown reduction +14.7%"), locale .. ": releasing Shift keeps the offer and its hover")

		-- A card is laid out as the native hand shows it, before the Fit that waits for its scale-in.
		do
			local fresh = dofile("tests/card_scene.lua")({ locale = locale })
			for _, button in ipairs(fresh.native.buttons) do button.Fit = function() end end
			fresh.Show("spell-upgrades")
			local first = fresh.native.buttons[1]
			local epic = fresh.native.RARITY_RGB[3]
			local panel
			for _, region in ipairs(fresh.frames.Dump(first)) do
				if region.backdrop and region.border and region.w == fresh.native.CARD_W then panel = region end
			end
			Check(not first.art:IsShown() and not first.rim[1]:IsShown() and not first.crystalGlow:IsShown() and panel
				and Close(panel.border[1], epic[1]) and Close(panel.border[3], epic[3]),
				locale .. ": the first hand shows no native card art before its fit")
			local plain = dofile("tests/card_scene.lua")({ locale = locale })
			for _, button in ipairs(plain.native.buttons) do button.Fit = function() end end
			plain.Show("spell-upgrades", false)
			Check(plain.native.buttons[1].art:IsShown(), locale .. ": native style is not laid out early")
		end
		-- The focused card's glow breathes and its sparks fly out from the border; others stay dark.
		do
			scene.Show("spell-upgrades")
			-- The skin's focus frame is the card's child that runs every frame; its sparks are its additive textures.
			local rings = {}
			for _, region in ipairs(scene.frames.regions) do
				if region.scripts and region.scripts.OnUpdate and region.parent then rings[region.parent] = { frame = region, sparks = {} } end
			end
			for _, region in ipairs(scene.frames.regions) do
				for _, ring in pairs(rings) do
					if region.parent == ring.frame and region.blend == "ADD" then table.insert(ring.sparks, region) end
				end
			end
			local clock = GetTime
			local lit, outside, seen = 0, true, {}
			for step = 0, 40 do
				GetTime = function() return 100 + step * 0.04 end
				for slot, button in ipairs(scene.native.buttons) do
					local ring = rings[button]
					if ring then ring.frame.scripts.OnUpdate(ring.frame) end
				end
				local focused = rings[scene.native.buttons[1]]
				for _, spark in ipairs(focused.sparks) do
					if spark:IsShown() then
						lit = lit + 1
						local l, b, r, t = scene.frames.Rect(spark)
						local cx, cy = (l + r) / 2, (b + t) / 2
						local cl, cb, cr, ct = scene.frames.Rect(scene.native.buttons[1])
						outside = outside and (cx <= cl + 0.01 or cx >= cr - 0.01 or cy <= cb + 0.01 or cy >= ct - 0.01)
						seen[spark] = true
						local epic = scene.native.RARITY_RGB[3]
						Check(Close(spark.color[1], epic[1]) and Close(spark.color[2], epic[2]) and Close(spark.color[3], epic[3]),
							locale .. ": a spark is in the card's rarity colour")
					end
				end
				for slot = 2, 3 do
					for _, spark in ipairs(rings[scene.native.buttons[slot]].sparks) do
						Check(not spark:IsShown(), locale .. ": an unfocused card sheds no sparks")
					end
				end
			end
			GetTime = clock
			local count = 0
			for _ in pairs(seen) do count = count + 1 end
			Check(lit > 0 and count >= 8 and outside, locale .. ": the focused card's sparks fly out from its border ("
				.. lit .. " lit, " .. count .. " sparks)")
		end
		scene.Show("jewelry-upgrades")
		scene.native.buttons[1].aura:Show()
		scene.native.buttons[1].sparks[1]:Show()
		Check(not scene.native.buttons[1].aura:IsShown() and not scene.native.buttons[1].sparks[1]:IsShown(),
			locale .. ": the native hand's next frame of focus light stays off on a Classic card")
		scene.Show("jewelry-upgrades", false)
		Check(scene.native.buttons[1].art:IsShown() and scene.native.buttons[1].icon:GetWidth() == scene.native.ICON_SIZE,
			locale .. ": native style restores the native card")
		local ringless = true
		for _, region in ipairs(scene.frames.Dump(scene.native.buttons[1])) do
			if region.border and not region.backdrop then ringless = false end
		end
		Check(ringless, locale .. ": native style drops the focus ring")
		Check(scene.native.buttons[1].aura:IsShown(), locale .. ": native style keeps the native focus light")
		Check(not scene.native.buttons[1].noHoverOutline, locale .. ": native style gets Hover.lua's outline back")
	end
end

local root = os.getenv("AZS_NATIVE_ROOT")
if root and root ~= "" then
	local file = assert(io.open(root .. "/Cards.lua", "rb"))
	local source = file:read("*a")
	file:close()
	local native = dofile("tests/support/native_cards.lua")
	local expected = {
		{ "local CARD_W, CARD_H, CARD_GAP = (%d+), (%d+), (%d+);", { "CARD_W", "CARD_H", "CARD_GAP" } },
		{ "local NOTE_INSET, FOOT_RULE_GAP = (%d+), (%d+);", { "NOTE_INSET", "FOOT_RULE_GAP" } },
		{ "local ICON_SIZE, ICON_TOP = (%d+), (%d+);", { "ICON_SIZE", "ICON_TOP" } },
		{ "local RARITY_GAP, NAME_GAP, RULE_GAP, NAME_SIZE = (%d+), (%d+), (%d+), (%d+);", { "RARITY_GAP", "NAME_GAP", "RULE_GAP", "NAME_SIZE" } },
		{ "local BANISH_GAP, BANISH_H, BANISH_TRAY = (%-?%d+), (%d+), (%d+);", { "BANISH_GAP", "BANISH_H" } },
	}
	dofile("tests/support/frames.lua").Install()
	local stand = native({}, "enUS")
	for _, entry in ipairs(expected) do
		local values = { string.match(source, entry[1]) }
		Check(values[1], "native Cards.lua declares " .. table.concat(entry[2], ", "))
		for index, key in ipairs(entry[2]) do
			Check(tonumber(values[index]) == stand[key], "stand-in " .. key .. " matches native " .. tostring(values[index]))
		end
	end
	local fonts = {
		{ "AzFont%(number, (%d+),", "number" }, { "AzFont%(rarity, (%d+),", "rarity" }, { "AzFont%(sub, (%d+),", "sub" },
		{ "AzFont%(detail, (%d+), GameFontHighlight%);%s+detail:SetTextColor", "detail" },
		{ "AzFont%(text, (%d+), GameFontHighlight%);%s+text:SetTextColor%(1, 1, 1%)", "label" },
		{ "AzFont%(note, (%d+),", "note" }, { "AzFont%(text, (%d+), GameFontNormal%)", "banish" },
	}
	for _, entry in ipairs(fonts) do
		local size = tonumber(string.match(source, entry[1]))
		Check(size == stand.FONTS[entry[2]], "stand-in " .. entry[2] .. " font matches native " .. tostring(size))
	end
	local room, sparks = string.match(source, "local AURA_ROOM, AURA_LOW, AURA_SWING, AURA_PERIOD = (%d+),"),
		string.match(source, "local SPARKS, SPARK_LIFE, SPARK_RISE, SPARK_BAND, SPARK_STRAY = (%d+),")
	Check(tonumber(room) == stand.AURA_ROOM and tonumber(sparks) == stand.SPARKS, "stand-in focus light matches native")
	Check(string.find(source, 'b.aura = b:CreateTexture(nil, "BORDER");', 1, true), "native focus light is a BORDER texture on the card")
	local inset = tonumber(string.match(source, "b%.banish:SetWidth%(CARD_W %- (%d+)%)"))
	Check(inset == stand.BANISH_INSET, "stand-in Banish width matches native " .. tostring(inset))
	print("Checked the stand-in against " .. root .. "/Cards.lua")
end

print(string.format("%d passed, %d failed", checks - failures, failures))
if failures > 0 then os.exit(1) end
