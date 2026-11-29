-- A Reborn 0.8.3 Warlock build in the native wire shapes, for the HUD scenes
-- (tests/hud_scenes.lua). Sanitized from private Session 037 (zhCN): the
-- AZSABILITIES snapshot and AZSSPELLS bar of abilities_update seq 1186
-- ("campaign") and seq 2337 ("late"), the AZSSPELLTIP of seq 2341, and the
-- AZSGEAR rows of native_gear seq 2998. Only ability, spell and item fields
-- are kept; no run, player or account identifiers.
-- The enUS names and texts are host translations of the recorded zhCN text,
-- except the racial texts, which are the native 0.8.3 English keys.
-- "endless" is a stress variant of "late": Demonic Knowledge at snapshot rank
-- 99 and bar rank 100, past every recorded rank (the highest is 31, Session
-- 002), with its tip scaled to match. Its other values are as recorded.
-- Every recorded full build (Sessions 001-037) has six class rows, five
-- actives and the class passive, the native card tray's slm=6.
local ICONS = "Interface\\Icons\\"

local function Rows(zh, cast)
	local function T(en, cn) return zh and cn or en end
	local every = function(seconds) return T(" Casts every " .. seconds .. " sec.", "每" .. seconds .. "秒施放一次。") end
	local servant = T(" Requires the Demonic Servant talent.", "需要天赋「恶魔仆从」。")
	return {
		{ key = "shadow_bolt", spell = 686, kind = "class", passive = false, icon = ICONS .. "Spell_Shadow_ShadowBolt",
			name = T("Shadow Bolt", "暗影箭"),
			text = T("Deals " .. cast.bolt .. " Shadow damage to the nearest enemy within 30 yd.",
				"对30码范围内最近的敌人造成" .. cast.bolt .. "点暗影伤害。") .. every(cast.boltEvery) },
		{ key = "demonic_empowerment", spell = 47193, kind = "class", passive = false,
			icon = ICONS .. "Ability_Warlock_DemonicEmpowerment", name = T("Demonic Empowerment", "恶魔增效"),
			text = T("Increases your demons' damage by 20% and attack speed by 30% for 11 sec. Cast while one fights at your side.",
				"你的恶魔造成的伤害提高20%，攻击速度提高30%，持续11秒。当有一个在你身边作战时施放。") .. servant
				.. every(cast.empowerEvery) },
		{ key = "metamorphosis", spell = 47241, kind = "class", passive = false, icon = ICONS .. "Spell_Shadow_DemonForm",
			name = T("Metamorphosis", "恶魔变形"),
			text = T("Increases all damage you deal by 35% for 12 sec.", "使你造成的所有伤害提高35%，持续12秒。")
				.. every(cast.metaEvery) },
		{ key = "drain_life", spell = 689, kind = "class", passive = false, icon = ICONS .. "Spell_Shadow_LifeDrain02",
			name = T("Drain Life", "吸取生命"),
			text = T("Affects the nearest enemy within 22 yd: deals " .. cast.drain .. " Shadow damage over 3 sec. Does not stack on the same enemy. Heals you for 60% of the damage dealt.",
				"影响22码范围内的最近的敌人：在3秒内造成" .. cast.drain .. "点暗影伤害。不会在同一个敌人身上叠加。为你恢复相当于所造成伤害60%的生命值。")
				.. every(cast.drainEvery) },
		{ key = "fear", spell = 5782, kind = "class", passive = false, icon = ICONS .. "Spell_Shadow_Possession",
			name = T("Fear", "恐惧术"),
			text = T("Deals " .. cast.fear .. " Shadow damage to up to 3 enemies within 20 yd. Makes them flee in fear for 4 sec.",
				"对20码范围内最多3个敌人各造成" .. cast.fear .. "点暗影伤害。使敌人恐惧逃跑，持续4秒。") .. every(cast.fearEvery) },
		{ key = "demonic_knowledge", spell = 35691, kind = "class", passive = true,
			icon = ICONS .. "Spell_Shadow_ImprovedVampiricEmbrace", name = T("Demonic Knowledge", "恶魔知识"),
			text = T("Always active. Your demons deal " .. cast.knowledge .. "% more damage. Attack interval "
				.. cast.interval .. "% shorter (up to 20%); each attack hits up to " .. cast.extra .. " more enemies.",
				"始终生效。你的恶魔造成的伤害提高" .. cast.knowledge .. "%。攻击间隔缩短" .. cast.interval
				.. "%（上限20%），每次攻击最多可额外命中" .. cast.extra .. "名敌人。") .. servant },
		{ key = "the_human_spirit", spell = 0, kind = "racial", passive = true, icon = ICONS .. "INV_Enchant_ShardBrilliantSmall",
			name = T("The Human Spirit", "人类精神"), text = T("+20% experience", "经验值+20%") },
		{ key = "war_stomp", spell = 20549, kind = "racial", passive = false, icon = ICONS .. "Ability_WarStomp",
			name = T("War Stomp", "战争践踏"), text = T("every 15 sec, stuns nearby enemies for 2 sec", "每15秒，使附近的敌人昏迷2秒") },
	}
end

-- Per row of Rows: snapshot rank, cd, cdmax; then the bar's rank, cd, cdmax
-- for the class rows (the bar carries no racial).
local VARIANTS = {
	campaign = {
		cast = { bolt = 228, boltEvery = 0.6, empowerEvery = 12.3, metaEvery = 13.9, drain = 642, drainEvery = 1.8,
			fear = 45, fearEvery = 2.6, knowledge = 299, interval = 0, extra = 6 },
		snapshot = { { 1, 0.5, 0.6 }, { 1, 12.2, 12.3 }, { 1, 13.8, 13.9 }, { 1, 1.7, 1.8 }, { 1, 2.5, 2.6 }, { 10, 0, 0 },
			{ 1, 0, 0 }, { 1, 14.7, 15 } },
		bar = { { 1, 0.5, 0.6 }, { 1, 11.5, 12.3 }, { 1, 2.1, 13.9 }, { 1, 1, 1.8 }, { 1, 1.8, 2.6 }, { 10, 0, 0 } },
	},
	late = {
		cast = { bolt = 554, boltEvery = 0.3, empowerEvery = 6, metaEvery = 7, drain = 1557, drainEvery = 0.8,
			fear = 110, fearEvery = 1.2, knowledge = 2873, interval = 20, extra = 11 },
		snapshot = { { 1, 0.2, 0.3 }, { 1, 0.3, 6 }, { 1, 1.6, 7 }, { 1, 0.7, 0.8 }, { 1, 1.1, 1.2 }, { 21, 0, 0 },
			{ 1, 0, 0 }, { 1, 12.3, 15 } },
		bar = { { 1, 0, 0.3 }, { 1, 3, 6 }, { 1, 5.3, 7 }, { 1, 0, 0.8 }, { 1, 0, 1.2 }, { 22, 0, 0 } },
		knowledgeTip = 4241,
	},
	endless = {
		cast = { bolt = 554, boltEvery = 0.3, empowerEvery = 6, metaEvery = 7, drain = 1557, drainEvery = 0.8,
			fear = 110, fearEvery = 1.2, knowledge = 31650, interval = 20, extra = 11 },
		snapshot = { { 1, 0.2, 0.3 }, { 1, 0.3, 6 }, { 1, 1.6, 7 }, { 1, 0.7, 0.8 }, { 1, 1.1, 1.2 }, { 99, 0, 0 },
			{ 1, 0, 0 }, { 1, 12.3, 15 } },
		bar = { { 1, 0, 0.3 }, { 1, 3, 6 }, { 1, 5.3, 7 }, { 1, 0, 0.8 }, { 1, 0, 1.2 }, { 100, 0, 0 } },
		knowledgeTip = 32150,
	},
}

local function Gear(zh)
	local function T(en, cn) return zh and cn or en end
	return {
		{ slot = "ring", bonus = "accuria", icon = "INV_Jewelry_Ring_15", rarity = 4, amount = 524,
			name = T("Band of Accuria", "埃库利亚指环"), text = T("Damage +524%", "伤害+524%") },
		{ slot = "ring", bonus = "quick_strike", icon = "INV_Jewelry_Ring_07", rarity = 3, amount = 59,
			name = T("Quick Strike Ring", "迅击之戒"), text = T("Cooldown -58.6%", "冷却时间-58.6%") },
		{ slot = "trinket", bonus = "chosen", icon = "INV_Jewelry_Talisman_08", rarity = 4, amount = 69,
			name = T("Mark of the Chosen", "天选者印记"), text = T("Luck +68.8%", "幸运+68.8%") },
		{ slot = "trinket", bonus = "insignia", icon = "INV_Jewelry_TrinketPVP_02", rarity = 3, amount = 55,
			name = T("Insignia of the Horde", "部落徽记"), text = T("Experience +54.8%", "经验值+54.8%") },
		{ slot = "amulet", bonus = "south_seas_kelp", icon = "INV_Jewelry_Necklace_26", rarity = 0, amount = 6,
			name = T("Pristine Enchanted South Seas Kelp", "原始的附魔南海海藻"),
			text = T("Luck +79.9% · Gold +66.6%", "幸运+79.9% · 金币+66.6%") },
	}
end

-- { abilities = AZS_ABILITIES rows, spells = AZS_SPELLS rows, tips = { key = AZSSPELLTIP text }, gear = AZS_GEAR rows }
return function(locale, name)
	local zh = locale == "zhCN"
	local variant = VARIANTS[name]
	local abilities, spells, tips = Rows(zh, variant.cast), {}, {}
	for index, row in ipairs(abilities) do
		local values = variant.snapshot[index]
		row.rank, row.cd, row.cdmax = values[1], values[2], values[3]
		local bar = variant.bar[index]
		if bar then
			table.insert(spells, { key = row.key, spell = row.spell, rank = bar[1], cd = bar[2], cdmax = bar[3] })
			tips[row.key] = row.text
		end
	end
	if variant.knowledgeTip then
		tips.demonic_knowledge = string.gsub(tips.demonic_knowledge, tostring(variant.cast.knowledge), tostring(variant.knowledgeTip))
	end
	return { abilities = abilities, spells = spells, tips = tips, gear = Gear(zh) }
end
